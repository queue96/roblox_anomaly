--!strict
-- PhiPhongWatch.client.luau — ตรวจว่าลำแสงไฟฉายของเครื่องนี้ส่องโดนผีโพงอยู่ไหม (server/PhiPhong)
--   · เปิดไฟฉายส่องทางด้านอื่นได้เท่าที่จำเป็น แต่ห้ามเอาลำแสงส่องโดนตัวผีโพง
--   · ล็อกระยะตรวจจับเท่ากันที่ FLASH_MAX_DIST (50 studs) ทั้งไฟฉายกบและไฟฉายตราช้าง (ให้ส่องถึงกลางแปลงนาได้ และไม่ให้คนซื้อ Game Pass เสียเปรียบ)
--   · จังหวะเตือน (ALERT_TIME 0.4 วิ): ส่ง "alert" ให้ผีชะงัก จมูกเรืองเขียวจ้า + ขู่ฟ่อ (รีบเก็บไฟฉายทัน = รอด)
--   · จังหวะคลั่ง (CHARGE_TIME 1.2 วิ): ส่ง "charge" ให้ผีพุ่งชาร์จใส่เฉพาะคนส่องคนนี้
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
	local bat = tool:GetAttribute("Battery")
	return type(bat) ~= "number" or bat > 0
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
			if lit then
				st.litFor = math.min(st.litFor + dt, CHARGE_TIME + 0.3)
			else
				st.litFor = math.max(0, st.litFor - dt * DECAY)
			end
			local now = os.clock()
			if lit and st.litFor >= CHARGE_TIME and now - st.lastCharge >= SEND_EVERY then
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
