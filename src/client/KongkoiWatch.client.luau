--!strict
-- KongkoiWatch.client.luau — บอก server ว่าเครื่องนี้กำลังมองกองกอยอยู่ไหม (server/Kongkoi: ไม่มีใครมองเลย = มันกระโดดเข้ามา)
--   "มอง" = ตา/ตัวของมันอยู่ค่อนไปทางกลางจอ (SEE_CENTER เท่าผีฉากตัวอื่น: client/SceneryGhosts CONFIG.SeeCenter)
--   ไม่ไกลเกิน และไม่มีของทึบบัง · อยู่แค่ขอบจอ = ไม่นับ (เลยเห็นมันกระโดดที่หางตาได้ แล้วหยุดทันทีที่หันไปมองตรงๆ)
--   ส่ง true ซ้ำทุก SEND_EVERY ระหว่างที่มอง (server ถือว่ารายงานเก่ากว่า 1 วิ = เลิกมองแล้ว) · เลิกมอง = ส่ง false ทันที
--   ไฟฉายไล่: เปิดไฟฉายส่องตัวมันกลางลำแสง (FLASH_CENTER เท่าเงากระท่อม/เงาต้นไทรใน client/SceneryGhosts) ในระยะลำแสง
--     สะสมครบ FLASH_TIME = เริ่มส่ง Remotes.KongkoiLit ทุก LIT_SEND ตลอดที่ยังโดน (server ถอยทีละครั้งเฉพาะตอนรายงานยังสด)
--     เลิกส่อง / หลุดระยะลำแสง = หยุดส่ง = มันเลิกถอย
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local SEE_CENTER = 0.28
local SEE_DIST = 140 -- ไกลกว่านี้หมอกกลืน
local CHECK_EVERY = 0.1
local SEND_EVERY = 0.4
local FLASH_CENTER = 0.36 -- รัศมีลำแสงไฟฉายกลางจอ
-- ต้องส่องสักพักมันถึงเริ่มถอย (ปรับเป็น 1.9 วิ ให้ไฟฉายกบไล่จากหน้าร้านได้โดยแบตไม่หมดกลางคัน)
--   หลุดเป้าแวบเดียวไม่เริ่มนับใหม่: ค่าที่สะสมค่อยๆ ลด (FLASH_DECAY เท่าของเวลา) · ระหว่างหลุดไม่ส่ง = ไม่ถอย
--   ส่องเกินแล้วเก็บแต้มไว้ได้อีกแค่ FLASH_KEEP: เลิกส่องแล้วกลับมาใหม่ต้องส่องสะสมใหม่
local FLASH_TIME = 1.9
local FLASH_BURN_CUE = 0.45 -- ส่องโดนถึงเท่านี้: ส่งสัญญาณ "burn" ให้ server ร้องชะงักว่าแสงได้ผล
local FLASH_DECAY = 1.2
local FLASH_KEEP = 0.4
local LIT_SEND = 0.25
-- ระยะไล่กองกอยด้วยไฟฉาย = ระยะลำแสงจริง x เท่านี้ (ผู้ใช้ 2026-12-11 "ไกลไป"): ไฟฉายกบ 46 -> ~30 · ตราช้าง 60 -> ~39
--   ต้องปล่อยให้มันเข้ามาใกล้ก่อนถึงไล่ได้ (server/Kongkoi FlashMaxDist ตรวจซ้ำ)
local FLASH_RANGE_MUL = 0.65

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local seenRemote = remotes:WaitForChild("KongkoiSeen") :: RemoteEvent
local litRemote = remotes:WaitForChild("KongkoiLit") :: RemoteEvent

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function visible(cam: Camera, p: Vector3, ghost: Instance, center: number?, maxDist: number?): boolean
	local sp, on = cam:WorldToViewportPoint(p)
	if not on or sp.Z <= 0 or sp.Z > (maxDist or SEE_DIST) then
		return false
	end
	local vs = cam.ViewportSize
	local off = Vector2.new((sp.X - vs.X / 2) / (vs.X / 2), (sp.Y - vs.Y / 2) / (vs.Y / 2)).Magnitude
	if off > (center or SEE_CENTER) then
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
		-- ใบไม้ / ต้นข้าว / ของโปร่ง ไม่นับว่าบัง
		if hit.Instance.Transparency > 0.5 or not hit.Instance.CanCollide then
			table.insert(ignore, hit.Instance)
		else
			return false
		end
	end
	return true
end

-- จุดที่ใช้เช็ก: ตา 2 ข้าง (ร่างชั่วคราว) / กระดูก head (ตัวจริงที่ปั้นมา) + กลางตัว
local function spots(m: Model): { Vector3 }
	local out: { Vector3 } = {}
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and d:GetAttribute("KongkoiEye") then
			table.insert(out, d.Position)
		elseif d:IsA("Bone") and string.lower(d.Name) == "head" then
			table.insert(out, d.WorldPosition)
		end
	end
	local cf, size = m:GetBoundingBox()
	table.insert(out, cf.Position)
	table.insert(out, cf.Position + Vector3.new(0, size.Y * 0.3, 0))
	return out
end

-- ไฟฉายเปิดอยู่ไหม + ลำแสงไกลเท่าไหร่ (ไฟฉายกบ 46 / ตราช้าง 60: HUDController CameraBeamLight)
local function flashRange(): number?
	local char = player.Character
	local tool = char and char:FindFirstChild("FrogFlashlight")
	if not (tool and tool:IsA("Tool")) then
		return nil
	end
	local origin = Workspace:FindFirstChild("CameraFlashlightOrigin")
	local beam = origin and origin:FindFirstChild("CameraBeamLight") :: SpotLight?
	if beam then
		return if beam.Enabled then beam.Range * FLASH_RANGE_MUL else nil
	end
	local bat = tool:GetAttribute("Battery")
	return if type(bat) ~= "number" or bat > 0 then 46 * FLASH_RANGE_MUL else nil
end

-- ตัวนี้: คืน (มองอยู่, ส่องไฟฉายโดนอยู่)
local function check(cam: Camera, m: Model, range: number?): (boolean, boolean)
	local seeing, lit = false, false
	for _, p in ipairs(spots(m)) do
		if not seeing and visible(cam, p, m) then
			seeing = true
		end
		if range and not lit and visible(cam, p, m, FLASH_CENTER, range) then
			lit = true
		end
	end
	return seeing or lit, lit
end

-- รายงานแยกตัว (server/Kongkoi มาเป็นฝูง 1-3 ตัวคนละทิศ: มองตัวไหนอยู่ ตัวนั้นถึงหยุด)
type State = { seeing: boolean, lastSend: number, litFor: number, lastLit: number, burned: boolean }
local states: { [Model]: State } = {}
while true do
	local dt = task.wait(CHECK_EVERY)
	local cam = Workspace.CurrentCamera
	local range = flashRange()
	local alive: { [Model]: boolean } = {}
	for _, inst in ipairs(CollectionService:GetTagged("Kongkoi")) do
		if inst:IsA("Model") and inst:IsDescendantOf(Workspace) and not inst:GetAttribute("Leaving") then
			local m = inst :: Model
			alive[m] = true
			local st = states[m]
			if not st then
				st = { seeing = false, lastSend = 0, litFor = 0, lastLit = 0, burned = false }
				states[m] = st
			end
			local seeing, lit = false, false
			if cam then
				seeing, lit = check(cam, m, range)
			end
			st.litFor = if lit
				then math.min(st.litFor + dt, FLASH_TIME + FLASH_KEEP)
				else math.max(0, st.litFor - dt * FLASH_DECAY)
			-- ให้ client/KongkoiAnim ทำท่าทนแสง (ยกแขนบังหน้า ตัวสั่น) ผู้เล่นเห็นว่าแสงมีผลก่อนมันถอย · ตั้งบนเครื่องนี้ ไม่ replicate
			local charge = math.floor(math.clamp(st.litFor / FLASH_TIME, 0, 1) * 20 + 0.5) / 20
			if m:GetAttribute("LitCharge") ~= charge then
				m:SetAttribute("LitCharge", charge)
			end
			if lit and not st.burned and st.litFor >= FLASH_BURN_CUE then
				st.burned = true
				litRemote:FireServer(m, "burn")
			elseif st.litFor < 0.15 then
				st.burned = false
			end
			if lit and st.litFor >= FLASH_TIME and os.clock() - st.lastLit >= LIT_SEND then
				st.lastLit = os.clock()
				litRemote:FireServer(m)
			end
			if seeing then
				if not st.seeing or os.clock() - st.lastSend >= SEND_EVERY then
					seenRemote:FireServer(m, true)
					st.lastSend = os.clock()
				end
			elseif st.seeing then
				seenRemote:FireServer(m, false)
			end
			st.seeing = seeing
		end
	end
	for m in pairs(states) do
		if not alive[m] then
			states[m] = nil
		end
	end
end
