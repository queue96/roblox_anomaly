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

local CONFIG = {
	-- 4 เส้นทางคลานหากินอยู่ในทุ่งนา (~140-145 studs @ 2.8 studs/วิ + หยุดดม 4-5 ครั้ง x 3.2 วิ ≈ 65-70 วิ)
	--   · แปลงนาหน้าปั๊ม (PaddyWater z -25.4..-79.8): วนหากินในกรอบ x -60..56, z -36..-54 ตามวงเขียวที่ผู้ใช้วาดบนภาพมุมบน (2026-12-16)
	--     (วงเขียว ~x -64..60, z -31..-56 · ขอบล่างล้ำหน้ากำแพงล่องหน z -37.9 เล็กน้อย = ช่วงใกล้สุดคนเดินเข้าไปถึงได้)
	--     หลบเถียงนา (x -38.6..-27.4, z ≤ -55.6) และหุ่นไล่กา (x 8..16.4, z -46.6..-44.5)
	--     (ประวัติ: เดิม z -32..-44 -> ลองลึก -44..-62 แล้วลึกเกินวงเขียว)
	Routes = {
		{ { -60, -40 }, { -48, -46 }, { -36, -38 }, { -22, -44 }, { -8, -50 }, { 2, -40 }, { 20, -38 }, { 24, -50 }, { 40, -44 }, { 56, -40 } }, -- ลุยนาจากฝั่งศาล -> วนหากินแปลงกลาง -> ฝั่งดงกล้วย
		{ { 56, -46 }, { 44, -38 }, { 30, -48 }, { 18, -52 }, { 2, -50 }, { -6, -38 }, { -18, -48 }, { -30, -42 }, { -44, -50 }, { -60, -44 } }, -- ลุยนาจากฝั่งดงกล้วย -> วนหากินแปลงกลาง -> ฝั่งศาล
		{ { -20, -54 }, { -14, -42 }, { 0, -36 }, { 14, -40 }, { 30, -36 }, { 36, -46 }, { 22, -50 }, { 2, -52 }, { -16, -46 }, { -36, -50 }, { -58, -48 } }, -- โผล่จากกลางนาลึก -> วนหากินแปลงหน้าปั๊ม -> ถอยเข้าทุ่งฝั่งศาล
		{ { 24, -54 }, { 20, -42 }, { 6, -36 }, { -12, -38 }, { -30, -36 }, { -24, -48 }, { -6, -46 }, { 6, -52 }, { 32, -48 }, { 54, -50 } }, -- โผล่จากนาลึกฝั่งดงกล้วย -> วนหากินแปลงหน้าปั๊ม -> ถอยเข้าทุ่งฝั่งดงกล้วย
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
	-- เสียงเท้า/ชนแผง (เสียงที่มีอยู่ใน Roblox)
	StepId = "rbxasset://sounds/action_footsteps_plastic.mp3",
	SlamId = "rbxasset://sounds/action_jump_land.mp3",
	-- เสียงตัวผีโพง: สังเคราะห์เอง tools/audio/generate_phiphong_voices.py (ฟังเทียบ assets/sounds/phiphong/phiphong_voices.html) · อัปโหลด 2026-12-16 (queue966)
	SniffId = "rbxassetid://90511793703262", -- 01 ดมฟุดฟิด (2.5 วิ) ตอนหยุดดม/คุ้ยนา
	CrawlIds = { -- ตอนคลาน สุ่มจากถุง ครบทุกแบบก่อนค่อยวนใหม่
		"rbxassetid://140120058339014", -- 02 ครางหิวในลำคอ
		"rbxassetid://83555690097396", -- 04 คลิกกลวงในคอ
		"rbxassetid://113908583787670", -- 06 คลิกรัวหาเหยื่อ
		"rbxassetid://103179654786674", -- 07 คลิกทับเสียงสำลัก
	},
	ScreechId = "rbxassetid://133350155014926", -- 08 คลิกถี่ (0-1.05 วิ) แล้วกรีดขู่ (1.05 วิ-) · ชะงัก = ช่วงคลิก / ชาร์จ = ช่วงกรีด
	ScreechAt = 0.95, -- ชาร์จ/ลงโทษ: เริ่มเล่นตรงนี้ (ก่อนกรีดนิดเดียว ได้คลิกรัวติดนำเข้า)
	AlertClickLen = 1.05, -- ชะงัก: เล่นแค่ช่วงคลิกถี่ขึ้น แล้วหยุดก่อนกรีด (เตือนให้เก็บไฟทัน)
	CallGap = { 1.5, 3.5 }, -- เว้นระหว่างเสียงคลาน (วิ) นับจากเสียงก่อนหน้าจบ (จุดหยุดดมถี่ ~ทุก 9 วิ: เว้นนานกว่านี้ = ไม่ได้ยินเสียงคลานเลย ทดสอบ Play 2026-12-16)
	VoiceVolume = 1.6,
	VoiceRollMin = 12,
	VoiceRollMax = 120, -- ได้ยินจากหน้าร้านถึงกลางนา (ผีอยู่ห่างร้าน ~50-60 studs)
	HintTime = 85,
	-- บทลงโทษไฟฉาย (ผู้ใช้ 2026-12-16 "บทลงโทษยังน้อยไป แค่ไม่ส่องผีโพง" -> เลือกข้อ 1 + 2 + 5)
	--   ข้อ 1 แสงล่อมัน: ถือไฟฉายเปิดค้างนอกร้าน (ไม่ต้องส่องโดน) ในระยะ LureRange สะสมครบ LureStart วิ = ออกจากเส้นทางคลานเข้าหาคนนั้น
	--         เก็บไฟ/เข้าร้านครบ StalkLoseAfter วิ = เสียเป้า กลับเส้นทาง · เข้าใกล้ถึง StalkChargeDist ขณะไฟยังเปิด = พุ่งชาร์จ
	--   ข้อ 2 แสงสะท้อนน้ำ: client/PhiPhongWatch (ลำแสงตกน้ำใกล้ตัว = ส่องครึ่งเดียว)
	--   ข้อ 5 จำหน้าได้: นับครั้งที่มันชะงัก/ถูกล่อจนชาร์จทั้งคืน (ReplicatedStorage "PhiPhongAnger") ครั้งที่ 2 เหลือ 0.6 วิก่อนพุ่ง + เตือนทั้งทีม
	--         ครบ AngerRampage = กรีดแล้วชาร์จใส่ทุกคนที่อยู่นอกร้าน (ในร้านที่ปิดแผงแล้วรอด) แล้วหนีหายไป · ล้างตอนเริ่มคืนใหม่
	LureRange = 70,
	LureStart = 2.0,
	LureDecay = 1.0,
	StalkSpeed = 3.6, -- เร็วกว่าคลานปกติ 2.8 แต่ช้ากว่าคนเดิน 10 (หนีทัน ถ้ารู้ตัว)
	StalkLoseAfter = 2.0,
	StalkChargeDist = 16,
	StalkMax = 30, -- ตามคนเดียวนานสุด (กันค้างตามไม่จบ) แล้วเลิก
	AngerRampage = 3,
	AngerEpisodeGap = 1.5, -- ชะงักซ้ำภายในเวลานี้ = ยังเป็นครั้งเดิม
	RampageWindup = 1.5, -- กรีดค้างก่อนพุ่ง (ให้คนวิ่งเข้าร้านปิดแผงทัน)
	ToolName = "FrogFlashlight",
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
local cachedShack: Model? = nil
local cachedShackCF: CFrame? = nil
local cachedShackSize: Vector3? = nil
local function shackBounds(): (CFrame?, Vector3?)
	if cachedShack and cachedShack.Parent and cachedShackCF and cachedShackSize then
		return cachedShackCF, cachedShackSize
	end
	local env = Workspace:FindFirstChild("MapEnvironment")
	local s = env and env:FindFirstChild("ShackStructure") :: Model?
	if not s then
		return nil, nil
	end
	local cf, size = s:GetBoundingBox()
	cachedShack, cachedShackCF, cachedShackSize = s, cf, size
	return cf, size
end
local function insideShop(pos: Vector3): boolean
	local cf, size = shackBounds()
	local door = shutterDoor()
	if not (cf and size and door) then
		return false
	end
	local lp = cf:PointToObjectSpace(pos)
	return math.abs(lp.X) < size.X / 2 - 0.4 and pos.Z > door.Position.Z + 0.3 and lp.Z < size.Z / 2
end
local function inShackBox(pos: Vector3): boolean
	local cf, size = shackBounds()
	if not (cf and size) then
		return false
	end
	local lp = cf:PointToObjectSpace(pos)
	return math.abs(lp.X) < size.X / 2 + 2.2 and math.abs(lp.Z) < size.Z / 2 + 2.2
end
local function pushOutShack(pos: Vector3): Vector3
	local cf, size = shackBounds()
	if not (cf and size) then
		return pos
	end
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
	return remotes:GetAttribute("GameOver") == true
		or remotes:GetAttribute("BigEvent") ~= nil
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

-- เสียงตัวผีโพง (ดม/คราง/คลิก/กรีด) เล่นทีละเสียง: เสียงใหม่ตัดเสียงเก่า (มีผีโพงได้ทีละตัว)
local voiceSound: Sound? = nil

local function stopVoice()
	local s = voiceSound
	voiceSound = nil
	if s then
		s:Stop()
		s:Destroy()
	end
end

local function voiceBusy(): boolean
	local s = voiceSound
	return s ~= nil and s.Parent ~= nil
end

local function newVoice(m: Model, id: string, name: string): Sound?
	local host = soundHost(m)
	if not host then
		return nil
	end
	stopVoice()
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = id
	s.Volume = CONFIG.VoiceVolume
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = CONFIG.VoiceRollMin
	s.RollOffMaxDistance = CONFIG.VoiceRollMax
	s.Parent = host
	voiceSound = s
	s.Ended:Once(function()
		if voiceSound == s then
			voiceSound = nil
		end
		s:Destroy()
	end)
	task.delay(10, function() -- กันค้าง (โหลดไม่ขึ้น / ไม่มี Ended)
		if s.Parent then
			if voiceSound == s then
				voiceSound = nil
			end
			s:Destroy()
		end
	end)
	return s
end

-- หยิบเสียงคลานจากถุง: ครบทุกแบบก่อนค่อยสับใหม่ · แบบแรกของถุงใหม่ไม่ซ้ำแบบสุดท้ายของถุงเก่า (แบบเดียวกับกองกอย)
local callBag: { string } = {}
local lastCall = ""
local function nextCallId(): string?
	if #callBag == 0 then
		callBag = table.clone(CONFIG.CrawlIds)
		for k = #callBag, 2, -1 do
			local j = math.random(k)
			callBag[k], callBag[j] = callBag[j], callBag[k]
		end
		local n = #callBag
		if n > 1 and callBag[n] == lastCall then
			callBag[n], callBag[1] = callBag[1], callBag[n]
		end
	end
	local id = table.remove(callBag)
	lastCall = id or ""
	return id
end

local function playCrawlCall(m: Model)
	local id = nextCallId()
	local s = if id then newVoice(m, id, "PhiPhongCall") else nil
	if s then
		s.PlaybackSpeed = 0.94 + math.random() * 0.1
		s:Play()
	end
end

local function playSniff(m: Model)
	local s = newVoice(m, CONFIG.SniffId, "PhiPhongSniff")
	if s then
		s.PlaybackSpeed = 0.95 + math.random() * 0.1
		s:Play()
	end
end

-- loud = พุ่งชาร์จ/ลงโทษ (กระโดดไปช่วงกรีดของ 08) · ไม่ loud = ชะงักเตือน (เล่นแค่ช่วงคลิกถี่ขึ้น แล้วหยุดก่อนกรีด)
local function playHiss(m: Model, loud: boolean?)
	local s = newVoice(m, CONFIG.ScreechId, if loud then "PhiPhongScreech" else "PhiPhongAlert")
	if not s then
		return
	end
	if loud then
		s.Volume = CONFIG.VoiceVolume * 1.25
		s.RollOffMaxDistance = CONFIG.VoiceRollMax * 1.25
		s.TimePosition = CONFIG.ScreechAt
		s:Play()
		if not s.IsLoaded then -- โหลดไม่ทันบางเครื่อง TimePosition อาจถูกรีเซ็ต: ตั้งซ้ำตอนโหลดเสร็จ
			s.Loaded:Once(function()
				if s.Parent and s.TimePosition < CONFIG.ScreechAt then
					s.TimePosition = CONFIG.ScreechAt
				end
			end)
		end
	else
		s:Play()
		task.delay(CONFIG.AlertClickLen, function()
			if voiceSound == s then
				stopVoice()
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
	-- บทลงโทษไฟฉาย (ข้อ 1 / 5)
	lure: { [Player]: number }, -- วินาทีสะสมที่ถือไฟฉายเปิดค้างนอกร้านในระยะ
	luredTold: { [Player]: boolean },
	stalkTarget: Player?,
	stalkSince: number,
	stalkLostSince: number?,
	lastAlertMsg: number,
	rampage: boolean, -- โกรธครบ: กำลังกรีดเตรียมพุ่งใส่ทุกคนนอกร้าน
	rampageAt: number,
	rampageGo: boolean,
}

local current: ActiveInst? = nil
local runToken = 0

-- ครั้งที่ผีโพงชะงัก/ถูกล่อจนชาร์จในคืนนี้ (ข้อ 5) · client/PhiPhongWatch อ่านไปย่นเวลาก่อนพุ่ง
local nightAnger = 0
local function setAnger(n: number)
	nightAnger = n
	ReplicatedStorage:SetAttribute("PhiPhongAnger", n)
end
setAnger(0)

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
	stopVoice()
	if inst.rampage then
		setAnger(0)
	end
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

-- ---------------------------------------------------------------- บทลงโทษไฟฉาย (ข้อ 1 แสงล่อ / ข้อ 5 จำหน้าได้)
-- ถือไฟฉายที่เปิดอยู่ (ไฟฉายเปิดเองตอนถือ: server/Flashlight ตั้ง attribute On) อยู่นอกร้าน และยังไม่ล้ม -> คืน root
local function lightOutside(p: Player): BasePart?
	local root = aliveRoot(p)
	local char = p.Character
	if not (root and char) or root.Anchored then
		return nil
	end
	local tool = char:FindFirstChild(CONFIG.ToolName)
	if not (tool and tool:IsA("Tool") and tool:GetAttribute("On") == true) then
		return nil
	end
	if insideShop(root.Position) then
		return nil
	end
	return root
end

-- คนที่โดนตอนผีโพงคลั่ง: ทุกคนที่ยังไม่ล้ม ยกเว้นคนที่อยู่ในร้านและแผงปิดแล้ว
local function rampageVictims(from: Vector3): { Player }
	local list: { Player } = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local root = aliveRoot(p)
		if root and not (insideShop(root.Position) and shutterClosed()) then
			table.insert(list, p)
		end
	end
	table.sort(list, function(a, b)
		local ra, rb = aliveRoot(a), aliveRoot(b)
		local da = if ra then (ra.Position - from).Magnitude else math.huge
		local db = if rb then (rb.Position - from).Magnitude else math.huge
		return da < db
	end)
	return list
end

-- ข้อความเตือนผีโพงทับข้อความใบ้ค้าง -> ขึ้นข้อความใบ้กลับมาหลังจบ (ถ้ามันยังอยู่)
local function noticeThenHint(inst: ActiveInst, key: string, seconds: number, only: Player?)
	if only then
		Notice:FireClient(only, key, seconds)
	else
		Notice:FireAllClients(key, seconds)
	end
	task.delay(seconds + 0.2, function()
		if inst.alive and not inst.rampage then
			if only then
				if only.Parent then
					Notice:FireClient(only, "PhiPhong_Hint", CONFIG.HintTime)
				end
			else
				Notice:FireAllClients("PhiPhong_Hint", CONFIG.HintTime)
			end
		end
	end)
end

-- สถิติประจำคืนให้ CoreLoop เลือกฉากจบคืนวันพระ (ServerStorage attribute "NS_*" · CoreLoop ล้างเป็น 0 ตอนเปิดร้าน)
local function bumpNightStat(key: string)
	ServerStorage:SetAttribute(key, (tonumber(ServerStorage:GetAttribute(key)) or 0) + 1)
end

-- มันโกรธเพิ่ม 1 ครั้ง · คืน true = ครบแล้ว เริ่มคลั่ง (ผู้เรียกไม่ต้องสั่งชาร์จเดี่ยวต่อ)
local function addAnger(inst: ActiveInst, why: string): boolean
	if inst.fromBook or inst.rampage or inst.punished then
		return inst.rampage
	end
	setAnger(nightAnger + 1)
	bumpNightStat("NS_PhiPhongAnger")
	print(("💚 [PhiPhong] โกรธ %d/%d (%s)"):format(nightAnger, CONFIG.AngerRampage, why))
	if nightAnger >= CONFIG.AngerRampage then
		bumpNightStat("NS_PhiPhongRampage")
		inst.rampage = true
		inst.rampageAt = os.clock() + CONFIG.RampageWindup
		inst.rampageGo = false
		inst.stalkTarget = nil
		inst.chargeTarget = nil
		inst.m:SetAttribute("Stalking", nil)
		setNoseAlert(inst.m, true)
		playHiss(inst.m, true)
		Notice:FireAllClients("PhiPhong_Rampage", CONFIG.RampageWindup + 3)
		return true
	elseif nightAnger == CONFIG.AngerRampage - 1 then
		noticeThenHint(inst, "PhiPhong_Anger2", 5)
	end
	return false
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

	local lastState = "crawl"
	local function setState(st: string)
		if lastState ~= st then
			lastState = st
			m:SetAttribute("PPState", st)
		end
	end
	place(pos, initFace, 0, 0, 0)
	fade(m, true, 0)
	m:SetAttribute("PPState", "crawl")
	m.Parent = Workspace
	NetSmooth.Track(m)
	fade(m, false, CONFIG.FadeIn)
	CollectionService:AddTag(m, "PhiPhong")
	ReplicatedStorage:SetAttribute("PhiPhongActive", true)
	if fromBook ~= true then
		bumpNightStat("NS_PhiPhongSeen") -- ฉากจบคืนวันพระ "ไม่เคยส่องมัน": ต้องเจอผีโพงจริงอย่างน้อย 1 ครั้ง
	end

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
		lure = {},
		luredTold = {},
		stalkTarget = nil,
		stalkSince = 0,
		stalkLostSince = nil,
		lastAlertMsg = -1e9,
		rampage = false,
		rampageAt = 0,
		rampageGo = false,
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
		-- เสียงคลาน: เว้น CallGap วิ นับจากเสียงตัวผีเสียงล่าสุดจบ (เสียงดมตอนโผล่ก็นับ)
		local voiceQuietSince = os.clock()
		local callGap = CONFIG.CallGap[1] + math.random() * (CONFIG.CallGap[2] - CONFIG.CallGap[1])
		local function tryCall(now: number)
			if now - voiceQuietSince >= callGap then
				playCrawlCall(m)
				voiceQuietSince = now
				callGap = CONFIG.CallGap[1] + math.random() * (CONFIG.CallGap[2] - CONFIG.CallGap[1])
			end
		end
		local function stopStalk(p: Player?)
			inst.stalkTarget = nil
			inst.stalkLostSince = nil
			m:SetAttribute("Stalking", nil)
			if p then
				inst.lure[p] = 0
			end
		end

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
			if voiceBusy() then
				voiceQuietSince = now
			end

			-- ข้อ 1 แสงล่อ: สะสมเวลาที่แต่ละคนถือไฟฉายเปิดค้างนอกร้านในระยะ
			for _, p in ipairs(Players:GetPlayers()) do
				local root = lightOutside(p)
				local near = root ~= nil
					and (root.Position - pos).Magnitude <= CONFIG.LureRange
					and (inst.chargeCooldown[p] or 0) <= now
				local v = inst.lure[p] or 0
				inst.lure[p] = if near then v + dt else math.max(0, v - dt * CONFIG.LureDecay)
			end

			-- ข้อ 5 โกรธครบ: กรีดค้าง RampageWindup วิ แล้วพุ่งใส่คนนอกร้านที่ใกล้สุด (ที่เหลือโดนตามหลังชาร์จจบ)
			if inst.rampage and not inst.rampageGo then
				if now >= inst.rampageAt then
					local victims = rampageVictims(pos)
					inst.rampageGo = true
					if #victims == 0 then
						print("💚 [PhiPhong] คลั่งแต่ทุกคนหลบในร้านปิดแผงทัน -> หนีหายไป")
						setAnger(0)
						cleanup(inst, true)
						return
					end
					inst.chargeTarget = victims[1]
				else
					setState("alert")
					place(pos, face, 0.08, math.rad(18), math.sin(now * 34) * math.rad(6))
					continue
				end
			end

			-- โหมดพุ่งชาร์จใส่เฉพาะคนส่องไฟฉาย
			local cTarget = inst.chargeTarget
			if cTarget then
				inst.chargeTarget = nil
				if inst.stalkTarget then
					stopStalk(inst.stalkTarget)
				end
				if not alertActive then
					alertActive = true
					setNoseAlert(m, true)
				end
				setState("charge")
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
				-- ข้อ 5 คลั่ง: ตัวแรกพุ่งถึงแล้ว (หรือชนแผง/หมดเวลา) -> คนนอกร้านคนอื่นโดนตามกันทีละคน แล้วหนีหายไป
				-- (ไม่ตีซ้ำเป้าหมายแรกที่วิ่งหลบหลังเพิงจนผีชนผนังไปแล้ว และเช็ก inst.alive / mustLeave ก่อนทุก callback)
				if inst.rampage then
					local k = 0
					for _, p in ipairs(rampageVictims(pos)) do
						if p ~= cTarget then
							k += 1
							task.delay(0.35 * k, function()
								if not inst.alive or mustLeave() or runToken ~= myToken then
									return
								end
								local r = aliveRoot(p)
								if r and not (insideShop(r.Position) and shutterClosed()) then
									hitLighter(inst, p)
								end
							end)
						end
					end
					print(("💚 [PhiPhong] คลั่งพุ่งใส่คนนอกร้าน %d คน แล้วหนีหาย"):format(k + (if hitDone then 1 else 0)))
					setAnger(0)
					task.delay(0.35 * k + 0.6, function()
						cleanup(inst, true)
					end)
					return
				end
				-- พักสั้นๆ หลังชาร์จหรือชนแผง แล้วลดแสงเขียวกลับไปคลานต่อ
				setState("sniff")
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

			-- ข้อ 1 แสงล่อ: เลือกคนที่เปิดไฟค้างนานสุด (ครบ LureStart) แล้วออกจากเส้นทางคลานเข้าหา
			if not inst.stalkTarget then
				local best: Player? = nil
				local bestV = CONFIG.LureStart
				for p, v in pairs(inst.lure) do
					if v >= bestV and p.Parent then
						best, bestV = p, v
					end
				end
				if best then
					inst.stalkTarget = best
					inst.stalkSince = now
					inst.stalkLostSince = nil
					sniffUntil = 0
					m:SetAttribute("Stalking", true)
					playCrawlCall(m)
					voiceQuietSince = now
					print("💚 [PhiPhong] ได้กลิ่นแสงไฟฉายของ [" .. best.Name .. "] -> คลานเข้าหา")
					if not inst.luredTold[best] then
						inst.luredTold[best] = true
						noticeThenHint(inst, "PhiPhong_Lured", 5, best)
					end
				end
			end
			local sTarget = inst.stalkTarget
			if sTarget then
				local sRoot = aliveRoot(sTarget)
				local litRoot = lightOutside(sTarget)
				if litRoot then
					inst.stalkLostSince = nil
				elseif not inst.stalkLostSince then
					inst.stalkLostSince = now
				end
				local lost = inst.stalkLostSince
				if not sRoot or (lost and now - lost >= CONFIG.StalkLoseAfter) or now - inst.stalkSince >= CONFIG.StalkMax then
					-- เก็บไฟ/เข้าร้านทัน = เสียเป้า: ดมหาสักพักแล้วกลับเส้นทางเดิม
					print("💚 [PhiPhong] เสียเป้าแสงไฟ -> กลับไปคลานหากิน")
					stopStalk(sTarget)
					sniffUntil = now + 1.6
					continue
				end
				local tPos = (sRoot :: BasePart).Position
				local gap = Vector3.new(tPos.X - pos.X, 0, tPos.Z - pos.Z)
				local dist = gap.Magnitude
				if litRoot and dist <= CONFIG.StalkChargeDist then
					stopStalk(sTarget)
					if not addAnger(inst, "ล่อจนถึงตัว " .. sTarget.Name) then
						inst.chargeTarget = sTarget
					end
					continue
				end
				if dist > 0.01 then
					face = face:Lerp(gap.Unit, math.min(1, dt * 4)).Unit
				end
				if litRoot then
					-- คลานตรงเข้าหาแสง
					setState("crawl")
					local nextPos = pos + face * (CONFIG.StalkSpeed * dt)
					if inShackBox(nextPos) then
						nextPos = pushOutShack(nextPos)
					end
					pos = Vector3.new(nextPos.X, groundAt(nextPos.X, nextPos.Z), nextPos.Z)
					local phase = (now - t0) * 7.5
					place(pos, face, math.abs(math.sin(phase)) * 0.1, math.rad(-6) + math.sin(phase) * math.rad(3), math.sin(phase) * math.rad(7))
					stepAcc += dt
					if stepAcc >= 0.5 then
						stepAcc = 0
						playStep(m)
					end
				else
					-- ไฟเพิ่งดับ: หยุดนิ่งเงยหน้าดมหาทิศทาง (ให้รู้ว่ามันยังจ้องอยู่)
					setState("sniff")
					place(pos, face, 0, math.rad(8) + math.sin(now * 5) * math.rad(4), 0)
				end
				tryCall(now)
				continue
			end

			-- โหมดหยุดดม/คุ้ยพื้นเป็นระยะ
			if now < sniffUntil then
				setState("sniff")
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
						if not voiceBusy() then -- ไม่ตัดเสียงคลานที่กำลังเล่น
							playSniff(m)
						end
					end
				end
				wpIdx += 1
				continue
			end

			setState("crawl")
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

			tryCall(now)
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
	if inst.rampage then
		return -- กำลังคลั่งใส่ทุกคนอยู่แล้ว
	end
	if kind ~= "alert" and kind ~= "charge" then
		return
	end
	-- ข้อ 5: เริ่มชะงักครั้งใหม่ (เงียบไปเกิน AngerEpisodeGap) = โกรธเพิ่ม 1 · ครบ = คลั่ง ไม่ชาร์จเดี่ยว
	local newEpisode = now - inst.lastAlertMsg >= CONFIG.AngerEpisodeGap
	inst.lastAlertMsg = now
	if newEpisode and addAnger(inst, "ส่องไฟ " .. p.Name) then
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

-- ข้อ 5: ความโกรธนับทั้งคืน ล้างตอนเริ่มคืนใหม่ (ShopOpen กลับเป็น true)
remotes:GetAttributeChangedSignal("ShopOpen"):Connect(function()
	if remotes:GetAttribute("ShopOpen") == true then
		setAnger(0)
	end
end)

-- คัทซีนฉากจบ 9 คืนวันพระ (server/Cutscene): ขอร่างผีโพงเปล่าๆ ไว้คลานผ่านหน้าร้าน (ไม่ติดตาม ไม่ไล่ ไม่นับสถิติ)
--   ผู้เรียกเป็นคนตั้ง Parent / ขยับ / ลบเอง · ใส่ tag "PhiPhong" ให้ client/PhiPhongAnim จัดท่าคลาน
local makeModelFn: BindableFunction = (ServerStorage:FindFirstChild("PhiPhongMakeModel") or Instance.new("BindableFunction")) :: any
makeModelFn.Name = "PhiPhongMakeModel"
makeModelFn.Parent = ServerStorage
makeModelFn.OnInvoke = function()
	local m = spawnModel()
	m.Name = "CutscenePhiPhong"
	m:SetAttribute("PPState", "crawl")
	m:SetAttribute("CutsceneOnly", true)
	return m
end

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
remotes:GetAttributeChangedSignal("GameOver"):Connect(onWorldInterrupt)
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
