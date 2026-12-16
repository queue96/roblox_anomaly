--!strict
-- PhiPhong.server.luau — ผีโพง: แพทเทิร์นไฟดับที่ 2 (50-50 กับหุ่นไล่กา+ทุ่งห่อศพ ใน server/Power.luau)
--   · เห็นกันทุกคน (server entity) · โผล่หลังไฟดับ ~2.5 วิ แล้วคลานต่ำหาของกินเลียบคันนา/ถนน/ข้างดงกล้วย ~35-40 วิ
--   · กติกา 1 (ไฟฉาย): เปิดไฟฉายส่องทางได้เท่าที่จำเป็น แต่ห้ามส่องโดนตัวมัน (client/PhiPhongWatch รายงานผ่าน Remotes.PhiPhongLit)
--       โดนแสง 0.4-1.2 วิ = ชะงักเงยหน้า จมูกเรืองเขียวจ้า + ขู่ฟ่อ (เตือนให้เก็บไฟทัน)
--       โดนแสงเกิน 1.2 วิ = คลั่งพุ่งชาร์จใส่เฉพาะคนส่อง -> จอผีหลอก + ล้ม (เก็บไฟฉายอัตโนมัติ) แล้วผีคลานต่อจนครบเวลา
--   · กติกา 2 (ไฟร้าน): ปั่นเครื่องปั่นไฟได้ หรือสับคัตเอาต์ลงก่อนแล้วปั่นให้ครบ 100% ได้ (Smart Play)
--       แต่ถ้า Power.LightsOn() เป็น true (ไฟร้านสว่างขึ้น) ขณะผีโพงยังอยู่ = โดน 100% ทั้งทีม + ตัดไฟกลับเหลือ 50% (Power.PunishCut) แล้วผีหนีหายไป
--   · กฎข้อ 0 (ความปลอดภัยบัญชี): ห้ามเลือด/อวัยวะ/บาดแผล — ใช้ร่างคลานผอมซูบ ใส่เสื้อผ้าชาวบ้านเก่าเปื้อนโคลน + แสงเขียวอ่อนที่จมูก
--   · โมเดลจริง (ภายหลัง): วางที่ ServerStorage.GhostTemplates.ghost_phiphong (รองรับ attribute FaceYaw) · ยังไม่มี = ร่างชั่วคราวจาก Part
--   · แผง admin / สมุดหมอผี: ServerStorage.PhiPhongCmd (BindableEvent) "show" / "powercut" / "book" / "hide"
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local AnomalyBook = require(script.Parent:WaitForChild("AnomalyBook"))
local Power = require(script.Parent:WaitForChild("Power"))
local NetSmooth = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("NetSmooth")) :: any
local SoundBank = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SoundBank")) :: any

local CONFIG = {
	-- 4 เส้นทางคลานหากินอยู่ในทุ่งนา (~140-145 studs @ 2.8 studs/วิ + หยุดดม 4-5 ครั้ง x 3.2 วิ ≈ 65-70 วิ)
	--   · แปลงนาหน้าปั๊ม (PaddyWater z -25.4..-79.8): วนหากินช่วง z -32..-44 (เห็นชัดจากหน้าร้าน ไม่โดนหมอกกลืน)
	Routes = {
		{ { -48, -34 }, { -32, -38 }, { -18, -32 }, { -2, -34 }, { 12, -42 }, { -4, -44 }, { 6, -32 }, { 20, -36 }, { 34, -32 }, { 48, -38 } }, -- ลุยนาจากฝั่งศาล -> วนหากินแปลงกลาง -> ฝั่งดงกล้วย
		{ { 48, -36 }, { 34, -32 }, { 20, -40 }, { 6, -32 }, { -6, -42 }, { 10, -44 }, { -4, -32 }, { -20, -38 }, { -34, -32 }, { -48, -36 } }, -- ลุยนาจากฝั่งดงกล้วย -> วนหากินแปลงกลาง -> ฝั่งศาล
		{ { -18, -50 }, { -16, -38 }, { -2, -32 }, { 14, -34 }, { 28, -32 }, { 16, -42 }, { 0, -38 }, { -18, -34 }, { -34, -38 }, { -46, -46 } }, -- โผล่จากกลางนาลึก -> วนหากินแปลงหน้าปั๊ม -> ถอยเข้าทุ่งฝั่งศาล
		{ { 20, -50 }, { 16, -38 }, { 4, -32 }, { -14, -34 }, { -30, -32 }, { -18, -42 }, { -2, -38 }, { 14, -34 }, { 32, -38 }, { 46, -46 } }, -- โผล่จากนาลึกฝั่งดงกล้วย -> วนหากินแปลงหน้าปั๊ม -> ถอยเข้าทุ่งฝั่งดงกล้วย
	},
	Height = 3.5, -- ความสูงร่างคลาน (ใหญ่ชัดเหนือน้ำและกอข้าว แต่ยังเตี้ยคลานต่างจากกองกอย 4.6)
	RigStandHeight = 6, -- โมเดลมีกระดูก: สูงตอนยืนตรง (ท่าคลานหลังสูง ~2.2 studs หัวเงยตอนชะงัก ~3.5)
	AppearDelay = 2.5, -- หน่วงหลังไฟดับก่อนโผล่ (ให้คนเริ่มขยับออกจากร้านก่อนเจอแสงเขียว)
	CrawlSpeed = 2.8, -- studs/วิ (คลานเนิบๆ ลุยน้ำหาของกินในนา)
	ChargeSpeed = 26, -- studs/วิ (เร็วกว่าคนเดิน WalkSpeed 10)
	SniffDur = 3.2, -- หยุดดม/คุ้ยน้ำหาของกินในนาต่อจุด (วิ)
	StayMax = 80, -- เวลาสูงสุดในฉาก (กันติดค้าง)
	FadeIn = 1.6,
	AlertHold = 1.0, -- หลังโดนเตือนไฟฉาย: ถ้าเลิกส่อง รอเท่านี้แล้วกลับไปคลานต่อ
	ChargeTimeout = 6.5, -- ไล่ชาร์จไม่ถึงในเวลานี้ = ยกเลิกกลับไปคลานต่อ
	ChargeReach = 5.4,
	ChargeCooldown = 10, -- กันคนเดิมโดนชาร์จซ้ำทันทีหลังล้ม
	FlashMaxDist = 58, -- ตรวจฝั่ง server (client ล็อกที่ 50 studs เท่ากันทั้งไฟฉายกบและตราช้าง ให้ส่องถึงกลางแปลงนาได้)
	PunishKeepProgress = 0.5, -- เปิดไฟร้านใส่ผีโพง -> ตัดไฟกลับ เหลือแถบซ่อม 50%
	-- แสงเขียวเรืองใต้จมูก (มองเห็นได้แม้ปิดไฟฉาย)
	NoseColor = Color3.fromRGB(145, 255, 115),
	LightColor = Color3.fromRGB(125, 255, 95),
	LightRest = 1.8,
	LightRestRange = 15,
	LightAlert = 4.8,
	LightAlertRange = 23,
	-- เสียง (ใช้เสียงที่มีอยู่จริงใน Roblox / SoundBank)
	StepId = "rbxasset://sounds/action_footsteps_plastic.mp3",
	SlamId = "rbxasset://sounds/action_jump_land.mp3",
	HintTime = 85,
}

ReplicatedStorage:SetAttribute("PhiPhongActive", false)

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local function remote(name: string): RemoteEvent
	local r = remotes:FindFirstChild(name)
	if not r then
		r = Instance.new("RemoteEvent")
		r.Name = name
		r.Parent = remotes
	end
	return r :: RemoteEvent
end
local LitRemote = remote("PhiPhongLit")
local TriggerJumpscare = remote("TriggerJumpscare")
local Notice = remote("Notice")

local cmd = ServerStorage:FindFirstChild("PhiPhongCmd") :: BindableEvent?
if not cmd then
	local b = Instance.new("BindableEvent")
	b.Name = "PhiPhongCmd"
	b.Parent = ServerStorage
	cmd = b
end
local Cmd = cmd :: BindableEvent

-- ---------------------------------------------------------------- พื้นและเพิงร้าน (อ้างอิงเดียวกับ Kongkoi)
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.FilterDescendantsInstances = { Workspace.Terrain }
local function groundAt(x: number, z: number): number
	local hit = Workspace:Raycast(Vector3.new(x, 60, z), Vector3.new(0, -120, 0), groundParams)
	local y = if hit then hit.Position.Y else 2
	-- ในแอ่งนา (PaddyWater ผิวน้ำ Y≈1.26, โคลนก้นนา Y≈0.61): วางเท้าจมผิวน้ำแค่ตื้นๆ (~0.3 stud) ให้ตัวกับแสงจมูกพ้นแนวคันนามองเห็นชัดจากหน้าร้าน
	if z < -25 and y < 0.95 then
		return 0.95
	end
	return y
end

local function shutterDoor(): BasePart?
	local props = Workspace:FindFirstChild("InteractiveProps")
	return props and props:FindFirstChild("ShutterDoor") :: BasePart?
end
local function shutterClosed(): boolean
	local door = shutterDoor()
	if not door then
		return false
	end
	local openY = (door:GetAttribute("OpenY") :: number?) or 15.5
	local closedY = (door:GetAttribute("ClosedY") :: number?) or 6.0
	return door.Position.Y < (openY + closedY) / 2
end
local function shack(): Model?
	local env = Workspace:FindFirstChild("MapEnvironment")
	return env and env:FindFirstChild("ShackStructure") :: Model?
end
local function insideShop(pos: Vector3): boolean
	local s, door = shack(), shutterDoor()
	if not (s and door) then
		return false
	end
	local cf, size = s:GetBoundingBox()
	local lp = cf:PointToObjectSpace(pos)
	return math.abs(lp.X) < size.X / 2 - 0.4 and pos.Z > door.Position.Z + 0.3 and lp.Z < size.Z / 2
end
local function inShackBox(pos: Vector3): boolean
	local s = shack()
	if not s then
		return false
	end
	local cf, size = s:GetBoundingBox()
	local lp = cf:PointToObjectSpace(pos)
	return math.abs(lp.X) < size.X / 2 + 2.2 and math.abs(lp.Z) < size.Z / 2 + 2.2
end
local function pushOutShack(pos: Vector3): Vector3
	local s = shack()
	if not s then
		return pos
	end
	local cf, size = s:GetBoundingBox()
	local lp = cf:PointToObjectSpace(pos)
	local hx, hz = size.X / 2 + 2.5, size.Z / 2 + 2.5
	local inX, inZ = hx - math.abs(lp.X), hz - math.abs(lp.Z)
	if inX <= 0 or inZ <= 0 then
		return pos
	end
	if inX < inZ then
		lp = Vector3.new(if lp.X >= 0 then hx else -hx, lp.Y, lp.Z)
	else
		lp = Vector3.new(lp.X, lp.Y, if lp.Z >= 0 then hz else -hz)
	end
	local w = cf:PointToWorldSpace(lp)
	return Vector3.new(w.X, groundAt(w.X, w.Z), w.Z)
end

local function aliveRoot(p: Player): BasePart?
	local char = p.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hum and root and hum.Health > 0 and not root.Anchored then
		return root
	end
	return nil
end

local function mustLeave(): boolean
	return remotes:GetAttribute("BigEvent") ~= nil
		or remotes:GetAttribute("BigOmen") ~= nil
		or ReplicatedStorage:GetAttribute("CutsceneRunning") == true
		or Lighting:GetAttribute("Cutscene") == true
		or Lighting:GetAttribute("Dawn") == true
end

-- ---------------------------------------------------------------- โมเดลชั่วคราว (ร่างคลานสี่ขา ปลอดภัยตามกฎข้อ 0)
-- หันหน้าไปทาง -Z ของ RootPart · จุดหมุนอยู่ที่พื้น (Y = 0) · มี Bone "head" สำหรับ JumpscareController
local SKIN = Color3.fromRGB(98, 96, 86) -- ซีดหม่นเปื้อนโคลน (ไม่มีเลือด)
local SHIRT = Color3.fromRGB(34, 40, 44) -- เสื้อม่อฮ่อมเก่าซีดเปื้อนดิน
local PANTS = Color3.fromRGB(26, 24, 21) -- กางเกงชาวบ้านเก่าคล้ำ
local HAIR = Color3.fromRGB(16, 15, 14)
local EYE_HOLLOW = Color3.fromRGB(10, 10, 12)

local function buildPlaceholder(): Model
	local m = Instance.new("Model")
	m.Name = "PhiPhong"
	local root = Instance.new("Part")
	root.Name = "RootPart"
	root.Size = Vector3.new(1, 1, 1)
	root.Transparency = 1
	root.Parent = m
	m.PrimaryPart = root

	local function part(name: string, shape: Enum.PartType, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Shape = shape
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = mat or Enum.Material.Fabric
		p.Parent = m
		return p
	end
	local B, Bl = Enum.PartType.Block, Enum.PartType.Ball

	-- ลำตัวค่อมขนานพื้น (ใส่เสื้อม่อฮ่อมเก่า + กางเกงมิดชิด)
	part("Torso", B, Vector3.new(1.35, 0.85, 2.0), CFrame.new(0, 1.55, 0.05) * CFrame.Angles(math.rad(-10), 0, 0), SHIRT)
	part("Hips", B, Vector3.new(1.25, 0.8, 0.95), CFrame.new(0, 1.35, 1.15) * CFrame.Angles(math.rad(-18), 0, 0), PANTS)
	part("Hunch", Bl, Vector3.new(1.15, 0.85, 1.25), CFrame.new(0, 1.92, -0.25), SHIRT)

	-- หัวก้มต่ำยื่นไปด้านหน้า (-Z)
	local head = part("Head", Bl, Vector3.new(1.05, 1.1, 1.05), CFrame.new(0, 1.48, -1.45), SKIN, Enum.Material.SmoothPlastic)
	-- กระดูก head ให้ JumpscareController เล็งหน้าตรงๆ
	local bone = Instance.new("Bone")
	bone.Name = "head"
	bone.CFrame = CFrame.new(0, 0, 0)
	bone.Parent = head

	-- ผมยาวรกรุงรังคลุมข้างหัวและหลังคอ
	part("HairTop", Bl, Vector3.new(1.15, 0.72, 1.15), CFrame.new(0, 1.82, -1.32), HAIR)
	part("HairBack", B, Vector3.new(1.2, 0.95, 0.5), CFrame.new(0, 1.5, -0.95) * CFrame.Angles(math.rad(18), 0, 0), HAIR)
	for _, side in ipairs({ -1, 1 }) do
		part("HairSide" .. side, B, Vector3.new(0.24, 0.95, 0.55), CFrame.new(0.55 * side, 1.38, -1.35) * CFrame.Angles(0, 0, math.rad(10 * side)), HAIR)
		-- ตาโหลลึกสีดำ
		part("Eye" .. side, Bl, Vector3.new(0.2, 0.16, 0.14), CFrame.new(0.21 * side, 1.56, -1.92), EYE_HOLLOW, Enum.Material.SmoothPlastic)
		-- รูจมูกเรืองแสงสีเขียวอ่อน (เอกลักษณ์ผีโพง)
		local n = part(if side < 0 then "NostrilL" else "NostrilR", Bl, Vector3.new(0.11, 0.1, 0.12), CFrame.new(0.08 * side, 1.34, -1.97), CONFIG.NoseColor, Enum.Material.Neon)
		n:SetAttribute("PhiPhongNose", true)
	end
	-- ดั้งจมูก + ปากปิดเม้ม
	part("Nose", B, Vector3.new(0.18, 0.24, 0.16), CFrame.new(0, 1.43, -1.97), SKIN, Enum.Material.SmoothPlastic)
	part("Mouth", B, Vector3.new(0.32, 0.06, 0.08), CFrame.new(0, 1.18, -1.93), Color3.fromRGB(48, 44, 40), Enum.Material.SmoothPlastic)

	-- แสงสีเขียวอ่อนเรืองออกจากจมูก ส่องพื้นด้านหน้าให้เห็นแม้ปิดไฟฉาย
	local glowHost = part("NoseGlowHost", Bl, Vector3.new(0.16, 0.16, 0.16), CFrame.new(0, 1.32, -2.05), CONFIG.NoseColor, Enum.Material.Neon)
	glowHost.Transparency = 0.65
	glowHost:SetAttribute("PhiPhongNose", true)
	local pl = Instance.new("PointLight")
	pl.Name = "NoseGlow"
	pl.Color = CONFIG.LightColor
	pl.Brightness = CONFIG.LightRest
	pl.Range = CONFIG.LightRestRange
	pl.Shadows = false
	pl.Parent = glowHost

	-- แขนยาว 2 ข้างยันพื้นท่าคลาน + ขา 2 ข้างยองคู้ด้านหลัง
	for _, side in ipairs({ -1, 1 }) do
		local tag = if side < 0 then "L" else "R"
		part("UpperArm" .. tag, B, Vector3.new(0.34, 1.15, 0.34), CFrame.new(0.84 * side, 1.25, -0.72) * CFrame.Angles(math.rad(-22), 0, math.rad(-8 * side)), SHIRT)
		part("Forearm" .. tag, B, Vector3.new(0.28, 1.1, 0.28), CFrame.new(0.92 * side, 0.55, -1.12) * CFrame.Angles(math.rad(16), 0, 0), SKIN, Enum.Material.SmoothPlastic)
		part("Hand" .. tag, B, Vector3.new(0.34, 0.14, 0.48), CFrame.new(0.92 * side, 0.08, -1.32), SKIN, Enum.Material.SmoothPlastic)

		part("Thigh" .. tag, B, Vector3.new(0.42, 1.1, 0.42), CFrame.new(0.76 * side, 1.0, 1.25) * CFrame.Angles(math.rad(34), 0, math.rad(-6 * side)), PANTS)
		part("Shin" .. tag, B, Vector3.new(0.32, 1.05, 0.32), CFrame.new(0.8 * side, 0.48, 1.62) * CFrame.Angles(math.rad(-26), 0, 0), SKIN, Enum.Material.SmoothPlastic)
		part("Foot" .. tag, B, Vector3.new(0.34, 0.15, 0.52), CFrame.new(0.8 * side, 0.08, 1.48), SKIN, Enum.Material.SmoothPlastic)
	end
	return m
end

-- ถ้ามีแม่แบบจริงที่ ServerStorage.GhostTemplates.ghost_phiphong ให้ใช้แทนร่างชั่วคราวทันที
local function spawnModel(): Model
	local tpls = ServerStorage:FindFirstChild("GhostTemplates")
	local tpl = tpls and tpls:FindFirstChild("ghost_phiphong")
	local m: Model
	if tpl and tpl:IsA("Model") then
		m = tpl:Clone()
		m.Name = "PhiPhong"
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BaseScript") then
				d:Destroy()
			end
		end
		local cf, size = m:GetBoundingBox()
		-- มีกระดูก (tools/blender/phiphong_rig.py): แม่แบบยืนตรง client/PhiPhongAnim จัดท่าคลานเอง -> ย่อตามความสูงตอนยืน
		local tall = if tpl:GetAttribute("Rigged") then CONFIG.RigStandHeight else CONFIG.Height
		local scale = if size.Y > 0.1 then tall / size.Y else 1
		if math.abs(scale - 1) > 0.02 then
			m:ScaleTo(m:GetScale() * scale)
			cf, size = m:GetBoundingBox()
		end
		local root = Instance.new("Part")
		root.Name = "RootPart"
		root.Size = Vector3.new(1, 1, 1)
		root.Transparency = 1
		local yaw = tonumber(m:GetAttribute("FaceYaw")) or 0
		root.CFrame = CFrame.new(cf.Position.X, cf.Position.Y - size.Y / 2, cf.Position.Z) * CFrame.Angles(0, math.rad(yaw), 0)
		root.Parent = m
		m.PrimaryPart = root
		-- ถ้าแม่แบบยังไม่มีกระดูก head ให้ใส่ไว้ที่ช่วงหน้าสำหรับ JumpscareController
		local hasHead = false
		local hasGlow = false
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("Bone") and string.lower(d.Name) == "head" then
				hasHead = true
			elseif d:IsA("PointLight") and d.Name == "NoseGlow" then
				hasGlow = true
			end
		end
		if not hasHead then
			local b = Instance.new("Bone")
			b.Name = "head"
			b.CFrame = CFrame.new(0, size.Y * 0.65, -size.Z * 0.35)
			b.Parent = root
		end
		if not hasGlow then
			local glowHost = Instance.new("Part")
			glowHost.Name = "NoseGlowHost"
			glowHost.Shape = Enum.PartType.Ball
			glowHost.Size = Vector3.new(0.18, 0.18, 0.18)
			glowHost.Color = CONFIG.NoseColor
			glowHost.Material = Enum.Material.Neon
			glowHost.Transparency = 0.55
			glowHost.CFrame = root.CFrame * CFrame.new(0, size.Y * 0.56, -size.Z * 0.48)
			glowHost:SetAttribute("PhiPhongNose", true)
			glowHost.Parent = m
			local pl = Instance.new("PointLight")
			pl.Name = "NoseGlow"
			pl.Color = CONFIG.LightColor
			pl.Brightness = CONFIG.LightRest
			pl.Range = CONFIG.LightRestRange
			pl.Shadows = false
			pl.Parent = glowHost
		end
	else
		m = buildPlaceholder()
		local scale = CONFIG.Height / 2.35
		if math.abs(scale - 1) > 0.02 then
			m:ScaleTo(m:GetScale() * scale)
		end
	end
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.CastShadow = d.Transparency < 0.5 and not d:GetAttribute("PhiPhongNose")
			d:SetAttribute("BaseT", d.Transparency)
		elseif d:IsA("PointLight") and d.Name == "NoseGlow" then
			d.Brightness = CONFIG.LightRest
			d.Range = CONFIG.LightRestRange
		end
	end
	return m
end

local function fade(m: Model, hideIt: boolean, dur: number)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and d.Name ~= "RootPart" then
			local base = (d:GetAttribute("BaseT") :: number?) or 0
			local goal = if hideIt then 1 else base
			if dur <= 0 then
				d.Transparency = goal
			else
				TweenService:Create(d, TweenInfo.new(dur), { Transparency = goal }):Play()
			end
		elseif d:IsA("PointLight") and d.Name == "NoseGlow" then
			local goal = if hideIt then 0 else CONFIG.LightRest
			if dur <= 0 then
				d.Brightness = goal
			else
				TweenService:Create(d, TweenInfo.new(dur), { Brightness = goal }):Play()
			end
		end
	end
end

local function setNoseAlert(m: Model, alert: boolean)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("PointLight") and d.Name == "NoseGlow" then
			TweenService:Create(d, TweenInfo.new(0.22), {
				Brightness = if alert then CONFIG.LightAlert else CONFIG.LightRest,
				Range = if alert then CONFIG.LightAlertRange else CONFIG.LightRestRange,
			}):Play()
		end
	end
end

-- ---------------------------------------------------------------- เสียง 3D
local function soundHost(m: Model): BasePart?
	return m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
end

local function playStep(m: Model)
	local host = soundHost(m)
	if not host then
		return
	end
	local s = Instance.new("Sound")
	s.Name = "PhiPhongStep"
	s.SoundId = CONFIG.StepId
	s.PlaybackSpeed = 0.42 + math.random() * 0.14
	s.Volume = 0.75
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 10
	s.RollOffMaxDistance = 95
	s.Parent = host
	s:Play()
	task.delay(1.2, function()
		s:Destroy()
	end)
end

local function playSniff(m: Model)
	local host = soundHost(m)
	if not host then
		return
	end
	local s = SoundBank.CreateSound("Ghost_Tani", host, 75)
	if s then
		s.Name = "PhiPhongSniff"
		s.PlaybackSpeed = 0.68 + math.random() * 0.12
		s.Volume = 1.15
		s:Play()
		task.delay(2.4, function()
			if s.Parent then
				s:Stop()
				s:Destroy()
			end
		end)
	end
end

local function playHiss(m: Model, loud: boolean?)
	local host = soundHost(m)
	if not host then
		return
	end
	local s = SoundBank.CreateSound("Ghost_Pop", host, 140)
	if s then
		s.Name = "PhiPhongHiss"
		s.PlaybackSpeed = if loud then 1.28 else 1.48
		s.Volume = if loud then 1.8 else 0.95
		s:Play()
		task.delay(if loud then 1.3 else 0.6, function()
			if s.Parent then
				s:Stop()
				s:Destroy()
			end
		end)
	end
end

local function playSlam(m: Model)
	local host = soundHost(m)
	if not host then
		return
	end
	local s = Instance.new("Sound")
	s.Name = "PhiPhongSlam"
	s.SoundId = CONFIG.SlamId
	s.PlaybackSpeed = 0.55
	s.Volume = 2.6
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 14
	s.RollOffMaxDistance = 140
	s.Parent = host
	s:Play()
	task.delay(2, function()
		s:Destroy()
	end)
end

-- ---------------------------------------------------------------- สถานะผีโพงตัวปัจจุบัน
type ActiveInst = {
	m: Model,
	alive: boolean,
	fromBook: boolean,
	lightsArmed: boolean, -- true = ไฟร้านดับอยู่ ถ้าเปิดไฟร้าน (Power.LightsOn()) -> โดน 100%
	alertUntil: number,
	alertTarget: Player?,
	chargeTarget: Player?,
	lastHiss: number,
	chargedPlayers: { [Player]: boolean },
	chargeCooldown: { [Player]: number },
	punished: boolean,
}

local current: ActiveInst? = nil
local runToken = 0

local function getCoreLoop(): any
	local ok, mod = pcall(function()
		return require(script.Parent:WaitForChild("CoreLoop")) :: any
	end)
	return if ok then mod else nil
end

local function cleanup(inst: ActiveInst, sink: boolean?)
	if not inst.alive then
		return
	end
	inst.alive = false
	if current == inst then
		current = nil
		ReplicatedStorage:SetAttribute("PhiPhongActive", false)
	end
	local m = inst.m
	CollectionService:RemoveTag(m, "PhiPhong")
	m:SetAttribute("Leaving", true)
	m:SetAttribute("PPState", "flee")
	if sink and m.Parent then
		local start = m:GetPivot()
		local cv = Instance.new("CFrameValue")
		cv.Value = start
		cv.Changed:Connect(function(v)
			if m.Parent then
				m:PivotTo(v)
			end
		end)
		TweenService:Create(cv, TweenInfo.new(1.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Value = start + Vector3.new(0, -(CONFIG.Height + 0.8), 0),
		}):Play()
		task.delay(1.6, function()
			cv:Destroy()
		end)
	end
	fade(m, true, 1.5)
	task.delay(1.8, function()
		if m.Parent then
			m:Destroy()
		end
	end)
end

-- กติกา 2: เปิดไฟร้านขณะผีโพงยังอยู่ -> โดน 100% ทั้งทีม + ตัดไฟกลับเหลือ 50% + ผีหนีหาย
local function punishLightsOn(inst: ActiveInst)
	if not inst.alive or inst.punished then
		return
	end
	inst.punished = true
	local m = inst.m
	m:SetAttribute("PPState", "punish")
	setNoseAlert(m, true)
	playHiss(m, true)
	print("💚 [PhiPhong] มีคนเปิดไฟร้านขณะผีโพงยังอยู่! โดนหลอกทั้งทีม + ตัดไฟกลับเหลือ 50%")

	local CoreLoop = getCoreLoop()
	local R = CoreLoop and CoreLoop.Rampage
	for _, p in ipairs(Players:GetPlayers()) do
		if aliveRoot(p) then
			TriggerJumpscare:FireClient(p, "Scenery_PhiPhong", m)
			if R then
				task.delay(0.35, function()
					R.down(p)
				end)
			end
		end
	end

	-- ตัดไฟกลับเหลือ 50% โดยไม่สุ่มแพทเทิร์นไฟดับใหม่ (PowerOutPattern = "Punish")
	Power.PunishCut(CONFIG.PunishKeepProgress)

	task.delay(0.9, function()
		cleanup(inst, true)
	end)
end

-- กติกา 1: ชาร์จโดนเฉพาะคนส่องไฟฉาย -> จอหลอก + ล้ม (เก็บไฟฉายอัตโนมัติ) แล้วผีคลานต่อจนครบเวลา
local function hitLighter(inst: ActiveInst, lighter: Player)
	inst.chargedPlayers[lighter] = true
	inst.chargeCooldown[lighter] = os.clock() + CONFIG.ChargeCooldown
	TriggerJumpscare:FireClient(lighter, "Scenery_PhiPhong", inst.m)
	print("💚 [PhiPhong] [" .. lighter.Name .. "] ส่องไฟใส่ผีโพง -> โดนพุ่งชาร์จล้ม (ผีคลานต่อ)")
	local CoreLoop = getCoreLoop()
	local R = CoreLoop and CoreLoop.Rampage
	if R then
		task.delay(0.35, function()
			R.down(lighter)
		end)
	end
end

local function spawnPhiPhong(forced: boolean?, fromBook: boolean?)
	if current and current.alive then
		return
	end
	if not forced and mustLeave() then
		return
	end
	runToken += 1
	local myToken = runToken

	local route = CONFIG.Routes[math.random(#CONFIG.Routes)]
	local p0 = route[1]
	local pos = Vector3.new(p0[1], groundAt(p0[1], p0[2]), p0[2])
	local p1 = route[2]
	local initFace = Vector3.new(p1[1] - p0[1], 0, p1[2] - p0[2])
	initFace = if initFace.Magnitude > 0.01 then initFace.Unit else Vector3.new(0, 0, 1)

	local m = spawnModel()
	-- มีกระดูก: client/PhiPhongAnim ทำท่าคลาน/ดม/ชะงักให้แล้ว -> ไม่เอียง/ยกทั้งตัวซ้ำ (เหลือแค่ส่วนเล็กๆ ตอนพุ่งชาร์จ)
	local rigged = m:GetAttribute("Rigged") == true
	local function place(p: Vector3, look: Vector3, lift: number?, pitch: number?, roll: number?)
		local flat = Vector3.new(look.X, 0, look.Z)
		flat = if flat.Magnitude > 0.01 then flat.Unit else initFace
		if rigged then
			lift, pitch, roll = (lift or 0) * 0.3, 0, (roll or 0) * 0.3
		end
		local feet = p + Vector3.new(0, lift or 0, 0)
		m:PivotTo(CFrame.lookAt(feet, feet + flat) * CFrame.Angles(pitch or 0, 0, roll or 0))
	end

	place(pos, initFace, 0, 0, 0)
	fade(m, true, 0)
	m:SetAttribute("PPState", "crawl")
	m.Parent = Workspace
	NetSmooth.Track(m)
	fade(m, false, CONFIG.FadeIn)
	CollectionService:AddTag(m, "PhiPhong")
	ReplicatedStorage:SetAttribute("PhiPhongActive", true)

	local inst: ActiveInst = {
		m = m,
		alive = true,
		fromBook = fromBook == true,
		lightsArmed = not Power.LightsOn(),
		alertUntil = 0,
		alertTarget = nil,
		chargeTarget = nil,
		lastHiss = 0,
		chargedPlayers = {},
		chargeCooldown = {},
		punished = false,
	}
	current = inst

	print(("💚 [PhiPhong] โผล่ที่ (%.0f, %.0f) | lightsArmed=%s"):format(pos.X, pos.Z, tostring(inst.lightsArmed)))
	task.delay(0.4, function()
		if inst.alive and runToken == myToken and not mustLeave() then
			Notice:FireAllClients("PhiPhong_Hint", CONFIG.HintTime)
			playSniff(m)
		end
	end)

	task.spawn(function()
		local t0 = os.clock()
		local wpIdx = 2
		local face = initFace
		local stepAcc = 0
		local sniffUntil = 0
		local sniffedWp: { [number]: boolean } = {}
		local alertActive = false

		while inst.alive and m.Parent and runToken == myToken do
			local dt = RunService.Heartbeat:Wait()
			if dt > 0.2 then
				dt = 0.2
			end
			if mustLeave() or (not forced and remotes:GetAttribute("ShopOpen") ~= true) then
				cleanup(inst, true)
				return
			end

			-- เฝ้าสถานะไฟร้าน: ถ้าตอนเริ่มไฟติดอยู่ (เช่น Admin กด show ตอนไฟติด) รอจนไฟดับก่อนถึง arm
			if not inst.lightsArmed then
				if not Power.LightsOn() then
					inst.lightsArmed = true
				end
			elseif Power.LightsOn() then
				punishLightsOn(inst)
				return
			end

			local now = os.clock()
			if now - t0 >= CONFIG.StayMax then
				break
			end

			-- โหมดพุ่งชาร์จใส่เฉพาะคนส่องไฟฉาย
			local cTarget = inst.chargeTarget
			if cTarget then
				inst.chargeTarget = nil
				if not alertActive then
					alertActive = true
					setNoseAlert(m, true)
				end
				m:SetAttribute("PPState", "charge")
				playHiss(m, true)

				local chargeStart = os.clock()
				local hitDone = false
				local slammed = false
				while inst.alive and m.Parent and runToken == myToken and os.clock() - chargeStart < CONFIG.ChargeTimeout do
					local cdt = RunService.Heartbeat:Wait()
					if cdt > 0.15 then
						cdt = 0.15
					end
					if mustLeave() then
						cleanup(inst, true)
						return
					end
					if inst.lightsArmed and Power.LightsOn() then
						punishLightsOn(inst)
						return
					end
					local root = aliveRoot(cTarget)
					if not root then
						break
					end
					local tPos = root.Position
					local inShop = insideShop(tPos)
					local gap = Vector3.new(tPos.X - pos.X, 0, tPos.Z - pos.Z)
					local dist = gap.Magnitude
					local dir = if dist > 0.01 then gap.Unit else face
					face = dir

					-- ถึงตัวคนนอกร้าน หรือถึงหน้าร้านตอนแผงเปิด
					if dist <= CONFIG.ChargeReach or (inShop and not shutterClosed() and dist <= CONFIG.ChargeReach + 3.5 and inShackBox(pos + dir * 2.5)) then
						hitLighter(inst, cTarget)
						hitDone = true
						break
					end

					local nextPos = pos + dir * (CONFIG.ChargeSpeed * cdt)
					if inShackBox(nextPos) then
						if inShop and not shutterClosed() then
							hitLighter(inst, cTarget)
							hitDone = true
							break
						end
						-- คนส่องปิดแผงหนีทัน หรือวิ่งอ้อมหลังเพิง: ชนผนัง/แผงแล้วหยุด
						playSlam(m)
						slammed = true
						break
					end

					pos = Vector3.new(nextPos.X, groundAt(nextPos.X, nextPos.Z), nextPos.Z)
					local phase = (os.clock() - chargeStart) * 18
					place(pos, face, math.abs(math.sin(phase)) * 0.25, math.rad(-12), math.sin(phase) * math.rad(8))
					stepAcc += cdt
					if stepAcc >= 0.18 then
						stepAcc = 0
						playStep(m)
					end
				end

				if not inst.alive then
					return
				end
				-- พักสั้นๆ หลังชาร์จหรือชนแผง แล้วลดแสงเขียวกลับไปคลานต่อ
				m:SetAttribute("PPState", "sniff")
				local recoverEnd = os.clock() + (if hitDone then 1.1 elseif slammed then 0.9 else 0.5)
				while inst.alive and os.clock() < recoverEnd do
					if inst.lightsArmed and Power.LightsOn() then
						punishLightsOn(inst)
						return
					end
					task.wait(0.1)
				end
				alertActive = false
				setNoseAlert(m, false)
				inst.alertUntil = 0
				inst.alertTarget = nil
				continue
			end

			-- โหมดชะงักเตือนตอนเริ่มโดนลำแสงไฟฉาย (0.4-1.2 วิ)
			if now < inst.alertUntil then
				if not alertActive then
					alertActive = true
					setNoseAlert(m, true)
				end
				m:SetAttribute("PPState", "alert")
				local aRoot = inst.alertTarget and aliveRoot(inst.alertTarget)
				if aRoot then
					local look = Vector3.new(aRoot.Position.X - pos.X, 0, aRoot.Position.Z - pos.Z)
					if look.Magnitude > 0.01 then
						face = face:Lerp(look.Unit, math.min(1, dt * 10)).Unit
					end
				end
				-- เงยหัวขึ้นจ้องคนส่อง + ตัวสั่นขู่
				place(pos, face, 0.08, math.rad(14), math.sin(now * 28) * math.rad(4))
				continue
			elseif alertActive then
				alertActive = false
				setNoseAlert(m, false)
				inst.alertTarget = nil
			end

			-- โหมดหยุดดม/คุ้ยพื้นเป็นระยะ
			if now < sniffUntil then
				m:SetAttribute("PPState", "sniff")
				local t = now - t0
				place(pos, face, -0.06 + math.sin(t * 5) * 0.04, math.rad(-14) + math.sin(t * 6) * math.rad(6), math.sin(t * 2.4) * math.rad(5))
				continue
			end

			-- โหมดคลานตามเส้นทาง
			if wpIdx > #route then
				break
			end
			local wp = route[wpIdx]
			local targetXZ = Vector3.new(wp[1], 0, wp[2])
			local diff = targetXZ - Vector3.new(pos.X, 0, pos.Z)
			if diff.Magnitude <= 1.8 then
				-- แวะหยุดดมตามจุดกลางทางริมคันนา
				if wpIdx >= 2 and wpIdx <= #route - 1 and not sniffedWp[wpIdx] then
					sniffedWp[wpIdx] = true
					if wpIdx == 4 or math.random() < 0.5 then
						sniffUntil = now + CONFIG.SniffDur
						playSniff(m)
					end
				end
				wpIdx += 1
				continue
			end

			m:SetAttribute("PPState", "crawl")
			local dir = diff.Unit
			face = face:Lerp(dir, math.min(1, dt * 5)).Unit
			local nextPos = pos + dir * (CONFIG.CrawlSpeed * dt)
			if inShackBox(nextPos) then
				nextPos = pushOutShack(nextPos)
			end
			pos = Vector3.new(nextPos.X, groundAt(nextPos.X, nextPos.Z), nextPos.Z)

			local phase = (now - t0) * 6.5
			place(pos, face, math.abs(math.sin(phase)) * 0.09, math.rad(-4) + math.sin(phase) * math.rad(3), math.sin(phase) * math.rad(6))

			stepAcc += dt
			if stepAcc >= 0.62 then
				stepAcc = 0
				playStep(m)
			end
		end

		if not inst.alive then
			return
		end
		-- คลานผ่านไปจนจบทางโดยไม่มีใครเปิดไฟร้านใส่ -> ปลดสมุดผีให้คนที่ไม่ได้โดนชาร์จ
		print("💚 [PhiPhong] ผีโพงคลานผ่านพ้นเขตไปแล้ว")
		if not inst.punished and not inst.fromBook then
			for _, p in ipairs(Players:GetPlayers()) do
				if not inst.chargedPlayers[p] then
					AnomalyBook.SurvivedBy(p, "Scenery_PhiPhong")
				end
			end
		end
		cleanup(inst, true)
	end)
end

-- ---------------------------------------------------------------- รับสัญญาณไฟฉายจาก client/PhiPhongWatch
LitRemote.OnServerEvent:Connect(function(p: Player, m: any, kind: any)
	local inst = current
	if not (inst and inst.alive and inst.m == m and inst.m.Parent) then
		return
	end
	local root = aliveRoot(p)
	if not root then
		return
	end
	local d = (inst.m:GetPivot().Position - root.Position) * Vector3.new(1, 0, 1)
	if d.Magnitude > CONFIG.FlashMaxDist then
		return
	end
	local now = os.clock()
	if (inst.chargeCooldown[p] or 0) > now then
		return
	end
	if kind == "alert" then
		inst.alertUntil = math.max(inst.alertUntil, now + CONFIG.AlertHold)
		inst.alertTarget = p
		if now - inst.lastHiss >= 2.2 then
			inst.lastHiss = now
			playHiss(inst.m, false)
		end
	elseif kind == "charge" then
		if inst.chargeTarget == nil and inst.m:GetAttribute("PPState") ~= "charge" then
			inst.chargeTarget = p
		end
	end
end)

-- ---------------------------------------------------------------- แพทเทิร์นไฟดับอัตโนมัติ (Power.Cut สุ่ม 50-50 เป็น "PhiPhong")
local forcedOutage = false
local function onPowerChanged()
	if ReplicatedStorage:GetAttribute("PowerOn") == false and ReplicatedStorage:GetAttribute("PowerOutPattern") == "PhiPhong" then
		local capturedToken = runToken
		local isForced = forcedOutage
		forcedOutage = false
		task.delay(CONFIG.AppearDelay, function()
			-- ระหว่างหน่วง 2.5 วิ ถ้าไฟกลับมาแล้ว / เปลี่ยนแพทเทิร์น / มีผีใหญ่/คัทซีน -> ยกเลิก
			if runToken ~= capturedToken then
				return
			end
			if ReplicatedStorage:GetAttribute("PowerOn") ~= false or ReplicatedStorage:GetAttribute("PowerOutPattern") ~= "PhiPhong" then
				return
			end
			if Power.LightsOn() or mustLeave() then
				return
			end
			spawnPhiPhong(isForced, false)
		end)
	end
end
ReplicatedStorage:GetAttributeChangedSignal("PowerOn"):Connect(onPowerChanged)

-- ผีใหญ่ / คัทซีน / เช้า: สั่งผีโพงหายทันที
local function onWorldInterrupt()
	if current and current.alive and mustLeave() then
		cleanup(current, true)
	end
end
remotes:GetAttributeChangedSignal("BigOmen"):Connect(onWorldInterrupt)
remotes:GetAttributeChangedSignal("BigEvent"):Connect(onWorldInterrupt)
ReplicatedStorage:GetAttributeChangedSignal("CutsceneRunning"):Connect(onWorldInterrupt)
Lighting:GetAttributeChangedSignal("Cutscene"):Connect(onWorldInterrupt)
Lighting:GetAttributeChangedSignal("Dawn"):Connect(onWorldInterrupt)

-- ---------------------------------------------------------------- คำสั่งจากแผง Admin / สมุดหมอผี
Cmd.Event:Connect(function(c: string)
	if c == "show" then
		if current and current.alive then
			cleanup(current, false)
			task.wait(0.25)
		end
		spawnPhiPhong(true, false)
	elseif c == "powercut" then
		if current and current.alive then
			cleanup(current, false)
			task.wait(0.25)
		end
		if not Power.IsOn() then
			Power.Restore()
			task.wait(0.1)
		end
		forcedOutage = true
		Power.Cut(false, "PhiPhong")
	elseif c == "book" then
		if not (current and current.alive) and not mustLeave() then
			spawnPhiPhong(true, true)
		end
	elseif c == "hide" then
		if current and current.alive then
			cleanup(current, true)
		end
	end
end)
