--!strict
-- PhiPhongWatch.client.luau — ตรวจว่าลำแสงไฟฉายของเครื่องนี้ส่องโดนผีโพงอยู่ไหม (server/PhiPhong)
--   · เปิดไฟฉายส่องทางด้านอื่นได้เท่าที่จำเป็น แต่ห้ามเอาลำแสงส่องโดนตัวผีโพง
--   · ล็อกระยะตรวจจับเท่ากันที่ FLASH_MAX_DIST (50 studs) ทั้งไฟฉายกบและไฟฉายตราช้าง (ให้ส่องถึงกลางแปลงนาได้ และไม่ให้คนซื้อ Game Pass เสียเปรียบ)
--   · จังหวะเตือน (ALERT_TIME 0.4 วิ): ส่ง "alert" ให้ผีชะงัก จมูกเรืองเขียวจ้า + ขู่ฟ่อ (รีบเก็บไฟฉายทัน = รอด)
--   · จังหวะคลั่ง (CHARGE_TIME 1.2 วิ): ส่ง "charge" ให้ผีพุ่งชาร์จใส่เฉพาะคนส่องคนนี้
--   · แสงสะท้อนน้ำ (2026-12-16): ลำแสงตกบนผิวน้ำในนา (PaddyWater*) ห่างตัวผีไม่เกิน REFLECT_RADIUS = นับเป็นส่องครึ่งเดียว (REFLECT_RATE)
--       กวาดไฟหาตัวมันกลางทุ่งไม่ได้แล้ว ต้องหาด้วยแสงจมูกเขียว/เสียง
--   · มันจำหน้าได้ (2026-12-16): ReplicatedStorage "PhiPhongAnger" (server นับครั้งที่ชะงักทั้งคืน) ครั้งที่ 2 เหลือเวลาก่อนพุ่ง CHARGE_BY_ANGER[2]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CHECK_EVERY = 0.08
local FLASH_CENTER = 0.34 -- รัศมีลำแสงไฟฉายกลางจอ
local FLASH_MAX_DIST = 50 -- คงที่เท่ากันทั้งไฟฉายกบและไฟฉายตราช้าง (ส่องจากหน้าร้านถึงแปลงนาได้)
local ALERT_TIME = 0.4
local CHARGE_TIME = 1.2
local DECAY = 1.5
local SEND_EVERY = 0.3
-- ครั้งที่มันชะงักในคืนนี้ (นับครั้งปัจจุบันด้วย) -> เวลาส่องค้างก่อนมันพุ่ง · ครั้งที่ 3 server ชาร์จทุกคนนอกร้านเอง
local CHARGE_BY_ANGER: { [number]: number } = { [0] = CHARGE_TIME, [1] = CHARGE_TIME, [2] = 0.6 }
local REFLECT_RADIUS = 9 -- ลำแสงตกน้ำห่างตัวผี (แนวราบ) ไม่เกินนี้ = แสงสะท้อนเข้าตามัน
local REFLECT_RATE = 0.5 -- นับเร็วครึ่งหนึ่งของส่องโดนตัวตรงๆ
local REFLECT_RAYS = { Vector2.new(0, 0), Vector2.new(0.17, 0), Vector2.new(-0.17, 0), Vector2.new(0, 0.17), Vector2.new(0, -0.17) } -- จุดในวงลำแสง (สัดส่วนครึ่งจอ)

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local litRemote = remotes:WaitForChild("PhiPhongLit") :: RemoteEvent

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function beamOn(): boolean
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (char and root) or root.Anchored then
		return false -- ล้ม/คัทซีนอยู่: ไม่นับว่าส่อง
	end
	local tool = char:FindFirstChild("FrogFlashlight")
	if not (tool and tool:IsA("Tool")) then
		return false
	end
	local origin = Workspace:FindFirstChild("CameraFlashlightOrigin")
	local beam = origin and origin:FindFirstChild("CameraBeamLight") :: SpotLight?
	if beam then
		return beam.Enabled
	end
	return tool:GetAttribute("On") == true
end

local function hasClearLOS(fromPos: Vector3, toPos: Vector3, extraIgnore: Instance?): boolean
	local ignore: { Instance } = {}
	if extraIgnore then
		table.insert(ignore, extraIgnore)
	end
	if player.Character then
		table.insert(ignore, player.Character)
	end
	local delta = toPos - fromPos
	if delta.Magnitude < 0.05 then
		return true
	end
	for _ = 1, 6 do
		rayParams.FilterDescendantsInstances = ignore
		local hit = Workspace:Raycast(fromPos, delta, rayParams)
		if not hit then
			return true
		end
		if hit.Instance.Transparency > 0.5 or not hit.Instance.CanCollide or string.sub(hit.Instance.Name, 1, 10) == "PaddyWater" then
			table.insert(ignore, hit.Instance)
		else
			return false
		end
	end
	return true
end

local function inBeam(cam: Camera, p: Vector3, ghost: Instance): boolean
	local sp, on = cam:WorldToViewportPoint(p)
	if not on or sp.Z <= 0 or sp.Z > FLASH_MAX_DIST then
		return false
	end
	local vs = cam.ViewportSize
	local off = Vector2.new((sp.X - vs.X / 2) / (vs.X / 2), (sp.Y - vs.Y / 2) / (vs.Y / 2)).Magnitude
	if off > FLASH_CENTER then
		return false
	end
	local camPos = cam.CFrame.Position
	local ignore: { Instance } = { ghost }
	if player.Character then
		table.insert(ignore, player.Character)
	end
	for _ = 1, 6 do
		rayParams.FilterDescendantsInstances = ignore
		local hit = Workspace:Raycast(camPos, p - camPos, rayParams)
		if not hit then
			return true
		end
		-- ใบไม้ / ต้นข้าว / ของโปร่ง ไม่นับว่าบัง · แต่ผนังและแผงสังกะสีที่ปิด (CanCollide=true, Transparency=0) บังแสงได้จริง
		if hit.Instance.Transparency > 0.5 or not hit.Instance.CanCollide then
			table.insert(ignore, hit.Instance)
		else
			return false
		end
	end
	return true
end

local function spots(m: Model): { Vector3 }
	local out: { Vector3 } = {}
	-- โมเดลมีกระดูก (client/PhiPhongAnim จัดท่าคลาน): กล่องขอบเขตยังเป็นท่ายืน -> ใช้ตำแหน่งกระดูกตามท่าจริงแทน
	local rigged = m:GetAttribute("Rigged") == true
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and d:GetAttribute("PhiPhongNose") then
			table.insert(out, d.Position)
		elseif d:IsA("Bone") then
			local n = string.lower(d.Name)
			if n == "head" or (rigged and (n == "chest" or n == "hips")) then
				table.insert(out, d.TransformedWorldCFrame.Position)
			end
		end
	end
	if rigged then
		return out
	end
	local cf, size = m:GetBoundingBox()
	table.insert(out, cf.Position)
	table.insert(out, cf.Position + Vector3.new(0, size.Y * 0.25, 0))
	return out
end

-- ผิวน้ำในนา: ยิงลำแสงหาเฉพาะแผ่นน้ำ (ทะลุกอข้าว/หญ้า) · เก็บรายชื่อใหม่ทุก 10 วิ
local waterParams = RaycastParams.new()
waterParams.FilterType = Enum.RaycastFilterType.Include
local waterAt = -1e9
local function refreshWater()
	if os.clock() - waterAt < 10 then
		return
	end
	waterAt = os.clock()
	local list: { Instance } = {}
	local env = Workspace:FindFirstChild("MapEnvironment")
	for _, d in ipairs((env or Workspace):GetDescendants()) do
		if d:IsA("BasePart") and string.sub(d.Name, 1, 10) == "PaddyWater" then
			table.insert(list, d)
		end
	end
	waterParams.FilterDescendantsInstances = list
end

local function reflectNear(cam: Camera, ghostPos: Vector3): boolean
	refreshWater()
	local vs = cam.ViewportSize
	for _, o in ipairs(REFLECT_RAYS) do
		local ray = cam:ViewportPointToRay(vs.X / 2 * (1 + o.X), vs.Y / 2 * (1 + o.Y))
		local hit = Workspace:Raycast(ray.Origin, ray.Direction * FLASH_MAX_DIST, waterParams)
		if hit then
			local d = (hit.Position - ghostPos) * Vector3.new(1, 0, 1)
			if d.Magnitude <= REFLECT_RADIUS and hasClearLOS(ray.Origin, hit.Position, nil) then
				return true
			end
		end
	end
	return false
end

type State = { litFor: number, lastAlert: number, lastCharge: number }
local states: { [Model]: State } = {}

while true do
	local dt = task.wait(CHECK_EVERY)
	local cam = Workspace.CurrentCamera
	local on = beamOn()
	local alive: { [Model]: boolean } = {}
	for _, inst in ipairs(CollectionService:GetTagged("PhiPhong")) do
		if inst:IsA("Model") and inst:IsDescendantOf(Workspace) and not inst:GetAttribute("Leaving") then
			local m = inst :: Model
			alive[m] = true
			local st = states[m]
			if not st then
				st = { litFor = 0, lastAlert = 0, lastCharge = 0 }
				states[m] = st
			end
			local lit = false
			if on and cam then
				for _, pt in ipairs(spots(m)) do
					if inBeam(cam, pt, m) then
						lit = true
						break
					end
				end
			end
			local rate = if lit then 1 else 0
			if not lit and on and cam and reflectNear(cam, m:GetPivot().Position) then
				lit, rate = true, REFLECT_RATE
			end
			local anger = ReplicatedStorage:GetAttribute("PhiPhongAnger")
			local chargeTime = CHARGE_BY_ANGER[math.clamp(if type(anger) == "number" then anger else 0, 0, 2)]
			if lit then
				st.litFor = math.min(st.litFor + dt * rate, CHARGE_TIME + 0.3)
			else
				st.litFor = math.max(0, st.litFor - dt * DECAY)
			end
			local now = os.clock()
			if lit and st.litFor >= chargeTime and now - st.lastCharge >= SEND_EVERY then
				st.lastCharge = now
				litRemote:FireServer(m, "charge")
			elseif lit and st.litFor >= ALERT_TIME and now - st.lastAlert >= SEND_EVERY then
				st.lastAlert = now
				litRemote:FireServer(m, "alert")
			end
		end
	end
	for m in pairs(states) do
		if not alive[m] then
			states[m] = nil
		end
	end
end
