--!strict
-- Kongkoi.server.luau — กองกอย: ผีขาเดียวในนาข้าว (ผีฉากตัวแรกที่ "เห็นกันทุกคน" ผู้ใช้ 2026-12-10)
--   ตัวผีอยู่ที่ server ทุกเครื่องเห็นตัวเดียวกัน · มาเป็นฝูงตามจำนวนคนในห้อง (CountByPlayers: 1-2 คน 1 ตัว / 3-4 คน 2 ตัว / 5-6 คน 3 ตัว)
--     โผล่พร้อมกันคนละทิศ (นาหน้าร้าน / ปลายถนนฝั่งดงกล้วย / ปลายถนนฝั่งศาล: Sides) ผู้ใช้ 2026-12-10 กันห้องใหญ่ที่มีคนมองไว้ตลอดจนผีไม่ขยับ
--   · แต่ละตัวนับการมองแยกกัน: มีคนมองตัวนั้นอยู่ (client/KongkoiWatch รายงานผ่าน Remotes.KongkoiSeen) = ตัวนั้นยืนนิ่ง
--   · ไม่มีใครมองเลย = กระโดดขาเดียวเข้าหาผู้เล่นทีละช่วง เสียง "ตุบ" ทุกครั้งที่ลงพื้น
--   · ถึงตัว = ผีหลอก + คนนอกร้านล้มจนผีปั่นป่วนเสร็จ (CoreLoop.Rampage แบบผีฉากตัวอื่น)
--   · ส่องไฟฉายใส่ (client/KongkoiWatch: ส่องโดนสะสมครบ 2.5 วิแล้วส่ง Remotes.KongkoiLit ถี่ๆ ตลอดที่ยังโดน)
--     = กระโดดถอยหนีทีละครั้ง เฉพาะตอนยังโดนแสง · เลิกส่อง / หลุดระยะลำแสง = เลิกถอยทันที (หลังจบการกระโดดที่ค้างอยู่)
--     ถอยจนออกนอกเขตเล่น (แนวกำแพงล่องหน MapEnvironment.InvisibleWalls) = จมหายไป
--     (ผู้ใช้ 2026-12-10 "อยากให้ถอยได้" / "หยุดส่องหรือหลุดระยะไฟฉายเลิกถอยได้ไหม")
--   · ตัวไหนถึงตัวคนแล้ว = จบฝูงนั้น (ตัวอื่นจมหายไปด้วย ไม่หลอกซ้ำหลายรอบ)
--   · ทุกคนอยู่ในร้านและแผงปิด = จางหายไป (กติกาเดียวกับผีฉากตัวอื่น) / อยู่นานเกิน StayMax = จมหายไปในนา
--   ข้อความใบ้ประโยคเดียว "ก๊อย... ก๊อย... มันขยับตอนไม่มีใครมอง" ฝูงแรกของคืน ไม่บอกทิศ/ไฟฉาย ที่เหลือผู้เล่นเรียนจากที่เห็น (หันกลับไปแล้วมันใกล้ขึ้น / เห็นมันกระโดดตอนหันพอดี) และเสียงตุบจากข้างหลัง
--   ห้ามใส่เลือด/บาดแผล (CLAUDE.md): ตำนานดูดเลือดนิ้วเท้าตัดทิ้ง ความหลอนมาจากเงา ตาเรือง และการขยับตอนไม่มีใครมอง
--   โมเดล: ServerStorage.GhostTemplates.ghost_kongkoi (Import 3D จาก assets/models/Kongkoi/upload: mesh นิ่ง ไม่มีกระดูก)
--     ย่อขยายให้สูง Height · จุดหมุนที่เท้า · attribute FaceYaw (องศา) บนแม่แบบ = หมุนแก้ถ้าหน้าไม่หัน -Z · ใส่ตาเรือง + กระดูก head ให้เอง
--     ไม่มีแม่แบบ = ร่างชั่วคราวประกอบจาก Part (buildPlaceholder)
--   แผง admin: ServerStorage.KongkoiCmd (BindableEvent) "show" (ตามจำนวนคน) / "show1".."show3" / "hide"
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
	-- จุดโผล่ (x, z) นอกกำแพงล่องหน (เขตเล่น x -46..45, z -38..40 · เพิงร้าน x -18..18, z 5..30 หน้าร้านหัน -Z)
	--   ⚠️ ห้ามใส่จุดหลังร้านหรือหลังดงกล้วย (ผู้ใช้ 2026-12-10 "เป็นมุมที่ผู้เล่นไม่มีทางเห็น"): เดิมมี back (10,52) (-20,49)
	--      และ (54,16) (56,30) ยิงเส้นสายตาแล้วเห็น 0-33% · (16,-50) หุ่นไล่กาบัง
	--   ทุกจุดข้างล่างตรวจด้วยเส้นสายตาแล้ว: จากตู้ปั๊ม/หน้าร้าน/ถนนเห็น 100% ทั้งจุดเกิดและทุกก้าวจนถึงหน้าร้าน
	--      จากหลังเคาน์เตอร์เห็น 57-86% ของตำแหน่งที่ยืน · ห่างเคาน์เตอร์ 57-67 studs (ไกลกว่านี้หมอกกลืน)
	--   เพิ่มจุดใหม่ต้องตรวจแบบเดียวกัน
	Sides = {
		front = { { -8, -52 }, { -12, -48 }, { 4, -52 }, { 8, -48 } }, -- นาฝั่งตรงข้ามถนน
		left = { { 47, -31 }, { 47, -28 }, { 50, -31 }, { 50, -28 } }, -- ปลายถนนฝั่ง +X (ทางดงกล้วย แต่อยู่ฝั่งนา ไม่โดนกล้วยบัง)
		right = { { -48, -20 }, { -48, -17 }, { -51, -20 }, { -51, -17 } }, -- ปลายถนนฝั่ง -X (ทางศาล/ต้นไทร)
	},
	CountByPlayers = { 1, 1, 2, 2, 3, 3 }, -- จำนวนคนในห้อง -> กองกอยกี่ตัว (ผู้ใช้ 2026-12-10)
	SpawnStagger = { 0, 1.8 }, -- โผล่ไม่พร้อมกันเป๊ะ: แต่ละตัวช้ากว่ากันนิดหน่อย
	Height = 4.6, -- ความสูงตัวจริง (ผู้เล่น ~5)
	-- ตา 2 ข้างของโมเดล Hy3D ที่สูง 4.6 (tools/blender/kongkoi_prep.py EYE0/EYE1): right, up, forward
	Eyes = { { -0.116, 4.182, 0.475 }, { 0.141, 4.182, 0.474 } },
	FirstAfter = { 210, 360 }, -- หลังเปิดร้าน (วินาที) ถึงโผล่ครั้งแรก (3.5–6 นาที · กันเกิดต้นคืนเกินไป)
	Every = { 450, 660 }, -- เว้นระยะห่างระหว่างฝูง 7.5–11 นาที (หลังฝูงแรกหายจะมีช่วงพักอย่างน้อย 5.5–9 นาที ไม่ถี่จนรำคาญ)
	MinMoney = 300, -- ปลดล็อกให้เกิดได้เมื่อเก็บเงินถึง 300฿ (ผู้ใช้ 2026-12-15: เดิม MinProgress = 0.5)
	MaxPerNight = 2,
	NightChance = 0.5, -- ทอยตอนเริ่มคืน: คืนนี้มีกองกอยไหม (ผู้ใช้ 2026-12-11 "ให้สุ่มบางคืน") · 1 = ทุกคืน · สมุดหมอผี/แผง admin เรียกได้เสมอ
	-- ปรับความเร็วและความถี่ตามระดับความยากของห้อง (TeleportData.difficulty / NightMode)
	--   nightmare (คืนวันพระ): กองกอยไม่จมหายจากไฟฉาย จึงจำกัดไม่เกิน 2 ฝูง/คืนเพื่อไม่ให้รบกวนถี่เกิน
	ByDifficulty = {
		easy = { hopGap = 1.45, maxPerNight = 1 },
		normal = { hopGap = 1.25, maxPerNight = 2 },
		hard = { hopGap = 1.05, maxPerNight = 2 },
		nightmare = { hopGap = 0.95, maxPerNight = 2 },
	},
	StartDelay = 4, -- โผล่แล้วยืนนิ่งก่อนเริ่มกระโดด (ให้มีโอกาสหันไปเห็นมันตอนยังไกล)
	HopDist = 4, -- studs ต่อการกระโดด 1 ครั้ง
	HopHeight = 2.2,
	HopTime = 0.45, -- ลอยกลางอากาศนานเท่านี้
	HopGap = 1.25, -- ไม่มีใครมอง: กระโดดทุกกี่วินาที (รวมเวลาลอย)
	WatchGrace = 1.0, -- รายงานว่ามองล่าสุดเก่ากว่านี้ = ไม่นับว่ามอง (client ส่งซ้ำทุก 0.4 วิ)
	Reach = 4.5, -- ห่างผู้เล่นเท่านี้ = ถึงตัว
	Stay = { 95, 130 }, -- เวลาอยู่ในแมพเท่าผีฉากตัวอื่น (client/SceneryGhosts CONFIG.Stay): หมดเวลา = จมหายลงนาเอง
	FadeIn = 2.5,
	ThumpId = "rbxasset://sounds/action_jump_land.mp3", -- เสียงลงพื้นของ Roblox เอง (มีในทุกเครื่อง ไม่ต้องอัปโหลด)
	ThumpSpeed = 0.55, -- ช้าลง = ทุ้มหนักเหมือนตัวหนักๆ กระทืบดิน
	ThumpVolume = 3.6, -- (2.2 -> 3.6 ผู้ใช้ 2026-12-10 "เพิ่มเสียงหน่อย")
	-- เสียงเรียก "ก๊อย... ก๊อย" หลายแบบ (assets/sounds/kongkoi/upload/ ฟังเทียบที่ ../kongkoi_voices.html · สร้างด้วย tools/audio/generate_kongkoi_voices.py)
	--   อัปโหลดแบบที่ชอบแล้วใส่ "rbxassetid://..." กี่อันก็ได้ เกมสุ่มเล่นครบทุกแบบก่อนค่อยวนใหม่ · ว่าง = ไม่เล่น
	--   เล่นตอนโผล่ (ได้ยินก่อนเห็น) และทุก CallEvery ครั้งที่กระโดดเข้ามา
	CallIds = { -- อัปโหลด 2026-12-10 (queue966)
		"rbxassetid://123997140778214", -- 01 คนแก่แหบ
		"rbxassetid://139727405916559", -- 02 เด็กเรียก
		"rbxassetid://125091848677875", -- 03 กระซิบ
		"rbxassetid://85658438071974", -- 04 โหยหวน
		"rbxassetid://136170020487351", -- 05 คอแตก
		"rbxassetid://126956290800174", -- 06 สองเสียงซ้อน
		"rbxassetid://136110166133319", -- 07 รัวเร็ว
		"rbxassetid://96908570135776", -- 08 ดูดเข้าแล้วหลุดคำ
	},
	-- ข้อความใบ้ล่างจอ (LanguageModule Kongkoi_Hint) ขึ้นหลังเสียงเรียกแรกเท่านี้ · เฉพาะฝูงแรกของคืน (admin เรียก = ขึ้นทุกครั้ง)
	HintAfterCall = 1.2,
	HintTime = 30, -- (ผู้ใช้ 2026-12-11) client/HUDController ไม่ใช้เวลานี้แล้ว: ค้างข้อความจนฝูงหายหมด ไม่ให้คำพูดลูกค้าทับ (ผีใหญ่ทับได้)
	CallVolume = 1.6,
	CallEvery = 3,
	-- ไฟฉายไล่
	FlashMaxDist = 45, -- server ตรวจ: คนส่องห่างกองกอยไม่เกินนี้ (client ไล่ได้แค่ ~30 ไฟฉายกบ / ~39 ตราช้าง ผู้ใช้ 2026-12-11 · เผื่อเน็ตหน่วง)
	LitGrace = 0.4, -- รายงานส่องโดนล่าสุดเก่ากว่านี้ = เลิกส่องแล้ว (client ส่งทุก 0.25 วิระหว่างที่โดน · 0.6 แล้วยังถอยเกินมา 1 ครั้งหลังเลิกส่อง)
	-- ถอยช้าๆ ทีละช่วง (ผู้ใช้ 2026-12-10 "ถอยเร็วไป อยากให้ถอยไปช้ากว่านี้หน่อย": เดิม 0.3 + พัก 0.08 = 16 studs ใน 1.5 วิ)
	RetreatHopTime = 0.55, -- ลอยกลางอากาศตอนถอย (ช้ากว่าตอนกระโดดเข้ามา 0.45)
	RetreatGap = 0.45, -- พักระหว่างกระโดดถอยแต่ละครั้ง (~4 studs/วิ)
	RetreatPause = 2.5, -- ถอยแล้วนิ่งรอเท่านี้ก่อนกลับมากระโดดเข้าหาอีก
	MinRetreats = 3, -- ต้องถูกไล่ถอยอย่างน้อยกี่ครั้งก่อนจมหาย (กันจุดเกิดนอกกำแพงจมหายในก้าวเดียว)
	RetreatClearDist = 58, -- หรือห่างหน้าร้านเกินนี้พร้อมถอยครบ MinRetreats
	BoundsMargin = 1, -- ถอยออกนอกกำแพงล่องหนเกินเท่านี้ = จมหาย
	FlinchCooldown = 3.5, -- เว้นระยะเสียงร้องชะงักตอนโดนไฟฉาย ไม่ให้สแปมถี่เกิน
}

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
local SeenRemote = remote("KongkoiSeen") -- client -> server: true = เครื่องนี้กำลังมองกองกอย
local LitRemote = remote("KongkoiLit") -- client -> server: เครื่องนี้ส่องไฟฉายโดนกองกอยต่อเนื่อง
local TriggerJumpscare = remote("TriggerJumpscare")
local Notice = remote("Notice") -- S->C (uiKey, seconds?) กล่องข้อความล่างจอ (client/HUDController)

local cmd = ServerStorage:FindFirstChild("KongkoiCmd") :: BindableEvent?
if not cmd then
	local b = Instance.new("BindableEvent")
	b.Name = "KongkoiCmd"
	b.Parent = ServerStorage
	cmd = b
end
local Cmd = cmd :: BindableEvent

local function rand(r: { number }): number
	return r[1] + math.random() * (r[2] - r[1])
end

local function difficultyProfile(): { hopGap: number, maxPerNight: number }
	local mode = ReplicatedStorage:GetAttribute("NightMode")
	if type(mode) == "string" and (CONFIG.ByDifficulty :: any)[mode] then
		return (CONFIG.ByDifficulty :: any)[mode]
	end
	for _, p in ipairs(Players:GetPlayers()) do
		local ok, data = pcall(function()
			return p:GetJoinData().TeleportData
		end)
		if ok and type(data) == "table" and type(data.difficulty) == "string" then
			local prof = (CONFIG.ByDifficulty :: any)[data.difficulty]
			if prof then
				return prof
			end
		end
	end
	return CONFIG.ByDifficulty.normal
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.FilterDescendantsInstances = { Workspace.Terrain }
local function groundAt(x: number, z: number): number
	local hit = Workspace:Raycast(Vector3.new(x, 60, z), Vector3.new(0, -120, 0), groundParams)
	return if hit then hit.Position.Y else 2
end

local function shopFront(): Vector3
	local wps = Workspace:FindFirstChild("VehicleWaypoints")
	local stop = wps and wps:FindFirstChild("StopPoint") :: BasePart?
	return if stop then stop.Position else Vector3.new(-4, 2, -7)
end

-- ---------------------------------------------------------------- ร้าน (เหมือน client/SceneryGhosts)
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
-- กรอบเพิงกว้างกว่าผนัง 2 studs: ห้ามกระโดดเข้าไปในร้าน
local function inShackBox(pos: Vector3): boolean
	local cf, size = shackBounds()
	if not (cf and size) then
		return false
	end
	local lp = cf:PointToObjectSpace(pos)
	return math.abs(lp.X) < size.X / 2 + 2 and math.abs(lp.Z) < size.Z / 2 + 2
end

-- ชนกรอบเพิง: ทิศที่จะไถลเลียบผนัง (เช่นตามคนไปหลังร้านแล้วต้องอ้อมกลับหน้าร้าน)
--   อยู่หลัง/หน้าเพิง = เลียบไปทางมุมที่ใกล้กว่า (ทางเดียวตลอด ไม่สลับซ้ายขวาจนติดอยู่ที่เดิม)
--   อยู่ข้างเพิง = เลียบไปทางเป้าหมาย (ปกติคือหน้าร้าน)
local function slideAround(pos: Vector3, target: Vector3): Vector3
	local cf, size = shackBounds()
	if not (cf and size) then
		return Vector3.zero
	end
	local lp = cf:PointToObjectSpace(pos)
	local hx, hz = size.X / 2 + 2, size.Z / 2 + 2
	-- อยู่ชิดผนังด้านไหน: ด้านที่ล้ำเข้ากรอบน้อยกว่า (ห่างขอบกรอบน้อยกว่า)
	local inX, inZ = hx - math.abs(lp.X), hz - math.abs(lp.Z)
	local d: Vector3
	if inZ <= inX then
		d = Vector3.new(if lp.X >= 0 then 1 else -1, 0, 0) -- หน้า/หลังเพิง: ไปมุมใกล้สุด
	else
		local tl = cf:PointToObjectSpace(target)
		d = Vector3.new(0, 0, if tl.Z > lp.Z then 1 else -1) -- ข้างเพิง: เลียบไปทางเป้าหมาย
	end
	local w = cf:VectorToWorldSpace(d)
	return Vector3.new(w.X, 0, w.Z).Unit
end

-- หลุดเข้ากรอบเพิงแล้ว: ทิศออกทางผนังที่ใกล้ที่สุด
local function pushOut(pos: Vector3): Vector3
	local cf, size = shackBounds()
	if not (cf and size) then
		return Vector3.zero
	end
	local lp = cf:PointToObjectSpace(pos)
	local inX, inZ = size.X / 2 + 2 - math.abs(lp.X), size.Z / 2 + 2 - math.abs(lp.Z)
	local d = if inX < inZ
		then Vector3.new(if lp.X >= 0 then 1 else -1, 0, 0)
		else Vector3.new(0, 0, if lp.Z >= 0 then 1 else -1)
	local w = cf:VectorToWorldSpace(d)
	return Vector3.new(w.X, 0, w.Z).Unit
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

-- ---------------------------------------------------------------- กองกอยที่อยู่ในฉาก + ใครมองตัวไหนอยู่
type Inst = {
	m: Model,
	alive: boolean,
	side: string,
	wave: number,
	seen: { [Player]: number }, -- ใครมองตัวนี้อยู่ (เวลารายงานล่าสุด)
	litAt: number?,
	litFrom: Vector3?,
	lastFlinch: number?,
}
local actives: { Inst } = {}
local waveId = 0
local waveRemaining = 0
local waveStruck = false
local waveCredited = false
local waveFromBook = false

local function markWaveSurvived(myWave: number)
	if myWave == waveId and not waveStruck and not waveCredited and not waveFromBook and waveRemaining <= 0 then
		waveCredited = true
		AnomalyBook.Survived("Scenery_Kongkoi")
	end
end
local function instOf(m: any): Inst?
	for _, i in ipairs(actives) do
		if i.m == m and i.alive then
			return i
		end
	end
	return nil
end

SeenRemote.OnServerEvent:Connect(function(p: Player, m: any, seeing: any)
	local i = instOf(m)
	if not i then
		return
	end
	if seeing == true then
		i.seen[p] = os.clock()
	else
		i.seen[p] = nil
	end
end)
Players.PlayerRemoving:Connect(function(p)
	for _, i in ipairs(actives) do
		i.seen[p] = nil
	end
end)
local function anyoneWatching(i: Inst): boolean
	local now = os.clock()
	for p, t in pairs(i.seen) do
		if p.Parent and now - t <= CONFIG.WatchGrace and aliveRoot(p) then
			return true
		end
	end
	return false
end

-- เขตเล่น (กำแพงล่องหน): ถูกไล่ออกนอกเขต = หายไป
local bounds: { minX: number, maxX: number, minZ: number, maxZ: number }? = nil
local function outOfBounds(pos: Vector3): boolean
	if not bounds then
		local b = { minX = -46.5, maxX = 45.3, minZ = -37.9, maxZ = 39.9 }
		local env = Workspace:FindFirstChild("MapEnvironment")
		local walls = env and env:FindFirstChild("InvisibleWalls")
		if walls then
			local cf, size = (walls :: any):GetBoundingBox()
			b = {
				minX = cf.Position.X - size.X / 2,
				maxX = cf.Position.X + size.X / 2,
				minZ = cf.Position.Z - size.Z / 2,
				maxZ = cf.Position.Z + size.Z / 2,
			}
		end
		bounds = b
	end
	local b = bounds :: any
	local k = CONFIG.BoundsMargin
	return pos.X < b.minX - k or pos.X > b.maxX + k or pos.Z < b.minZ - k or pos.Z > b.maxZ + k
end

-- ---------------------------------------------------------------- โมเดลชั่วคราว (ผู้ใช้จะปั้นตัวจริงมาให้)
-- ตัวเตี้ยหลังค่อม (~4.3 studs ผู้เล่น ~5) ขาเดียว แขนยาวห้อยเกือบถึงพื้น ขนรกเป็นกระจุก ผมปิดหน้า เหลือตาเรืองแสง 2 จุด
-- ทุกชิ้นวางเทียบจุดเท้า (RootPart) หันหน้าไปทาง -Z ของ RootPart
local FUR = Color3.fromRGB(30, 26, 22)
local FUR_DARK = Color3.fromRGB(20, 18, 15)
local EYE = Color3.fromRGB(205, 200, 110) -- เหลืองหม่น: ใต้สีจอแดงตอนผีหลอกยังเป็นตาเรือง ไม่กลายเป็นชมพู

local function buildPlaceholder(): Model
	local m = Instance.new("Model")
	m.Name = "Kongkoi"
	local root = Instance.new("Part")
	root.Name = "RootPart"
	root.Size = Vector3.new(1, 1, 1)
	root.Transparency = 1
	root.Parent = m
	m.PrimaryPart = root
	local function part(
		name: string,
		shape: Enum.PartType,
		size: Vector3,
		cf: CFrame,
		color: Color3,
		mat: Enum.Material?
	): Part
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
	-- ขาเดียว: ต้นขาเอียงไปข้างหลัง หน้าแข้งตั้ง เท้าแบน
	part("Thigh", B, Vector3.new(0.6, 1.3, 0.6), CFrame.new(0, 1.95, 0.25) * CFrame.Angles(math.rad(-18), 0, 0), FUR)
	part("Shin", B, Vector3.new(0.45, 1.35, 0.45), CFrame.new(0, 0.8, 0.05), FUR_DARK)
	part("Foot", B, Vector3.new(0.6, 0.22, 0.95), CFrame.new(0, 0.11, -0.15), FUR_DARK)
	-- ลำตัวกลมค่อม โน้มไปข้างหน้า
	part("Body", Bl, Vector3.new(2.5, 2.5, 2.5), CFrame.new(0, 3.0, 0.25), FUR)
	-- ขนรกเป็นกระจุกรอบตัว
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		local tilt = CFrame.Angles(math.rad(35) * math.cos(a), 0, math.rad(35) * math.sin(a))
		part(
			"Tuft" .. i,
			B,
			Vector3.new(0.35, 1.1, 0.35),
			CFrame.new(1.05 * math.sin(a), 3.3, 0.25 + 1.05 * math.cos(a)) * tilt,
			FUR_DARK
		)
	end
	-- หัวต่ำยื่นมาข้างหน้า (หลังค่อม)
	local head = part("Head", Bl, Vector3.new(1.35, 1.35, 1.35), CFrame.new(0, 3.55, -1.15), FUR)
	-- ผมยาวปิดหน้าครึ่งล่าง ตาโผล่เหนือแนวผม
	part("Mane", B, Vector3.new(1.3, 1.15, 0.3), CFrame.new(0, 3.1, -1.72), FUR_DARK)
	for _, side in ipairs({ -1, 1 }) do
		local e = part(
			if side < 0 then "EyeL" else "EyeR",
			Bl,
			Vector3.new(0.24, 0.24, 0.24),
			CFrame.new(0.28 * side, 3.78, -1.78),
			EYE,
			Enum.Material.Neon
		)
		e:SetAttribute("KongkoiEye", true)
		-- แขนยาวห้อยเกือบถึงพื้น
		part(
			if side < 0 then "ArmL" else "ArmR",
			B,
			Vector3.new(0.32, 2.7, 0.32),
			CFrame.new(1.05 * side, 1.95, -0.75) * CFrame.Angles(math.rad(8), 0, math.rad(-6 * side)),
			FUR_DARK
		)
	end
	-- กระดูก "head" ให้จอผีหลอก (JumpscareController focus "rigged") เล็งหน้าได้ หันไปทางเดียวกับตัว
	--   วางที่ระนาบตา (หน้าหัว) ไม่ใช่กลางหัว: กล้องจอหลอกอยู่หน้ากระดูก ~1 stud ถ้าอยู่กลางหัว ตาจะชิดกล้องจนเต็มจอ
	local bone = Instance.new("Bone")
	bone.Name = "head"
	bone.CFrame = CFrame.new(0, 0.05, -0.65)
	bone.Parent = head
	m:SetAttribute("FocusBone", "head")
	return m
end

-- แม่แบบจริง (Import 3D: Model ที่มี MeshPart) -> ทำครั้งเดียว: ย่อขยายให้สูง Height, จุดหมุนที่เท้า หันหน้า -Z, ตาเรือง + กระดูก head
local prepared: Model? = nil
local function preparedTemplate(): Model?
	if prepared then
		return prepared
	end
	local templates = ServerStorage:FindFirstChild("GhostTemplates")
	local t = templates and templates:FindFirstChild("ghost_kongkoi")
	if not (t and t:IsA("Model")) then
		return nil
	end
	local m = t:Clone()
	m.Name = "Kongkoi"
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("Script") or d:IsA("LocalScript") then
			d:Destroy()
		end
	end
	local _, size = m:GetBoundingBox()
	if size.Y > 0.01 and math.abs(size.Y - CONFIG.Height) > 0.02 then
		m:ScaleTo(m:GetScale() * CONFIG.Height / size.Y)
	end
	local cf, size2 = m:GetBoundingBox()
	local yaw = math.rad((t:GetAttribute("FaceYaw") :: number?) or 0)
	local pivot = CFrame.new(cf.Position - Vector3.new(0, size2.Y / 2, 0)) * CFrame.Angles(0, yaw, 0)
	m.WorldPivot = pivot
	-- ชิ้นหลัก (ใหญ่สุด) ไว้ฝากกระดูก head
	local main: BasePart? = nil
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and (not main or d.Size.Magnitude > (main :: BasePart).Size.Magnitude) then
			main = d
		end
	end
	local k = CONFIG.Height / 4.6
	local function at(right: number, up: number, fwd: number): CFrame
		return pivot * CFrame.new(right * k, up * k, -fwd * k)
	end
	local e1, e2 = CONFIG.Eyes[1], CONFIG.Eyes[2]
	local faceAt = at((e1[1] + e2[1]) / 2, e1[2] - 0.05, e1[3])
	-- มีกระดูก (tools/blender/kongkoi_rig.py): client/KongkoiAnim ทำท่า + ตาเรืองติดหัวเอง
	--   ใส่กระดูก face_focus ใต้ head: หน้าหันทางเดียวกับตัว (จอหลอกเล็งตามนี้ · กระดูก head เองหันตามแกนกระดูก ไม่ใช่ทางหน้า)
	local headBone = m:FindFirstChild("head", true)
	if headBone and headBone:IsA("Bone") and m:FindFirstChild("hips", true) then
		local f = Instance.new("Bone")
		f.Name = "face_focus"
		f.CFrame = headBone.WorldCFrame:ToObjectSpace(faceAt)
		f.Parent = headBone
		m:SetAttribute("FocusBone", "face_focus")
		m:SetAttribute("Rigged", true)
		prepared = m
		return m
	end
	-- ตาเรือง 2 จุด (มืดๆ กลางนายังเห็นว่ามีอะไรจ้องอยู่) · แม่แบบใส่ attribute NoEyeGlow = ไม่ใส่
	if not t:GetAttribute("NoEyeGlow") then
		for i, e in ipairs(CONFIG.Eyes) do
			local eye = Instance.new("Part")
			eye.Name = "Eye" .. i
			eye.Shape = Enum.PartType.Ball
			eye.Size = Vector3.one * 0.055 * k -- จุดเรืองเล็กๆ ในเบ้าตา (0.13 ใหญ่จนตาโปนเหมือนการ์ตูนตอนจอหลอก)
			eye.Material = Enum.Material.Neon
			eye.Color = EYE
			eye.CFrame = at(e[1], e[2], e[3] + 0.03)
			eye:SetAttribute("KongkoiEye", true)
			eye.Parent = m
		end
	end
	if main and not m:FindFirstChild("head", true) then
		local bone = Instance.new("Bone")
		bone.Name = "head"
		bone.CFrame = main.CFrame:ToObjectSpace(faceAt)
		bone.Parent = main
	end
	m:SetAttribute("FocusBone", "head")
	prepared = m
	return m
end

local function spawnModel(): Model
	local t = preparedTemplate()
	local m = if t then t:Clone() else buildPlaceholder()
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- กันมือถือ stream กองกอยหายตอนถอยไกล 55+ studs
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.CastShadow = false
			d:SetAttribute("BaseTransparency", d.Transparency)
		end
	end
	return m
end

local function fade(m: Model, out: boolean, time: number)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			local base = (d:GetAttribute("BaseTransparency") :: number?) or 0
			local goal = if out then 1 else base
			if time > 0 then
				TweenService:Create(d, TweenInfo.new(time), { Transparency = goal }):Play()
			else
				d.Transparency = goal
			end
		end
	end
end

-- ที่เกาะเสียง: แม่แบบจริง (Import 3D) ไม่มี PrimaryPart/RootPart -> ใช้ชิ้นแรกที่เจอ
--   (เดิมหา PrimaryPart/RootPart อย่างเดียว = โมเดลจริงไม่มีเสียงตุบเลย ผู้ใช้ 2026-12-10 "เอาเสียงกระโดดกลับมา")
local function soundPart(m: Model): BasePart?
	return m.PrimaryPart or (m:FindFirstChild("RootPart") :: BasePart?) or m:FindFirstChildWhichIsA("BasePart", true)
end

-- หยิบเสียงจากถุง: ครบทุกแบบก่อนค่อยสับใหม่ · แบบแรกของถุงใหม่ไม่ซ้ำแบบสุดท้ายของถุงเก่า
local callBag: { string } = {}
local lastCall = ""
local function nextCall(): string?
	if #callBag == 0 then
		callBag = table.clone(CONFIG.CallIds)
		for k = #callBag, 2, -1 do
			local j = math.random(k)
			callBag[k], callBag[j] = callBag[j], callBag[k]
		end
		local n = #callBag -- หยิบจากท้ายถุง
		if n > 1 and callBag[n] == lastCall then
			callBag[n], callBag[1] = callBag[1], callBag[n]
		end
	end
	local id = table.remove(callBag)
	lastCall = id or ""
	return id
end

local function call(m: Model)
	local root = soundPart(m)
	local id = if root then nextCall() else nil
	if not (root and id) then
		return
	end
	local s = Instance.new("Sound")
	s.Name = "KongkoiCall"
	s.SoundId = id
	s.PlaybackSpeed = 0.95 + math.random() * 0.1
	s.Volume = CONFIG.CallVolume
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 14
	s.RollOffMaxDistance = 180 -- ได้ยินไกลกว่าเสียงตุบ: ได้ยินก่อนเห็น
	s.Parent = root
	s:Play()
	task.delay(8, function()
		s:Destroy()
	end)
end

-- เสียงชะงัก/ขู่ตอนโดนไฟฉายส่อง (ใช้ไฟล์เสียงเรียกเดิมปรับ pitch สูงและเร็วขึ้น ให้ผู้เล่นรู้ทันทีว่าแสงได้ผล)
local function flinch(i: Inst)
	local now = os.clock()
	if i.lastFlinch and now - i.lastFlinch < CONFIG.FlinchCooldown then
		return
	end
	local root = soundPart(i.m)
	local id = if root then nextCall() else nil
	if not (root and id) then
		return
	end
	i.lastFlinch = now
	local s = Instance.new("Sound")
	s.Name = "KongkoiFlinch"
	s.SoundId = id
	s.PlaybackSpeed = 1.32 + math.random() * 0.14
	s.Volume = CONFIG.CallVolume * 1.1
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 12
	s.RollOffMaxDistance = 150
	s.Parent = root
	s:Play()
	task.delay(5, function()
		s:Destroy()
	end)
end

local function thump(m: Model)
	local root = soundPart(m)
	if not root then
		return
	end
	local s = Instance.new("Sound")
	s.Name = "KongkoiThump"
	s.SoundId = CONFIG.ThumpId
	s.PlaybackSpeed = CONFIG.ThumpSpeed * (0.92 + math.random() * 0.16)
	s.Volume = CONFIG.ThumpVolume
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 10
	s.RollOffMaxDistance = 170
	s.Parent = root
	s:Play()
	task.delay(3, function()
		s:Destroy()
	end)
end

-- ---------------------------------------------------------------- โผล่ / กระโดด / หาย
local shownTonight = 0

local function canShow(): boolean
	return remotes:GetAttribute("ShopOpen") == true
		and remotes:GetAttribute("GameOver") ~= true
		and ReplicatedStorage:GetAttribute("TestMode") ~= true
		and ReplicatedStorage:GetAttribute("PhiPhongActive") ~= true
		and ReplicatedStorage:GetAttribute("PowerOutPattern") ~= "PhiPhong"
		and remotes:GetAttribute("BigEvent") == nil
		and remotes:GetAttribute("BigOmen") == nil
		and Workspace:GetServerTimeNow() >= (remotes:GetAttribute("CalmUntil") or 0)
		and ReplicatedStorage:GetAttribute("CutsceneRunning") ~= true
		and Lighting:GetAttribute("Cutscene") ~= true
		and Lighting:GetAttribute("Dawn") ~= true
end
-- ระหว่างอยู่ในฉาก: เจอเหตุการณ์พวกนี้ = หลบไปก่อน (admin เรียกตอน TestMode ได้)
local function mustLeave(): boolean
	return remotes:GetAttribute("GameOver") == true
		or remotes:GetAttribute("BigEvent") ~= nil
		or remotes:GetAttribute("BigOmen") ~= nil
		or ReplicatedStorage:GetAttribute("PhiPhongActive") == true
		or ReplicatedStorage:GetAttribute("PowerOutPattern") == "PhiPhong"
		or ReplicatedStorage:GetAttribute("CutsceneRunning") == true
		or Lighting:GetAttribute("Cutscene") == true
		or Lighting:GetAttribute("Dawn") == true
end

local function hide(i: Inst, sink: boolean?)
	if not i.alive then
		return
	end
	i.alive = false
	if i.wave == waveId then
		waveRemaining = math.max(0, waveRemaining - 1)
	end
	local idx = table.find(actives, i)
	if idx then
		table.remove(actives, idx)
	end
	local m = i.m
	CollectionService:RemoveTag(m, "Kongkoi")
	m:SetAttribute("Leaving", true)
	if sink then
		-- จมหายลงไปในนาข้าว
		local start = m:GetPivot()
		local cv = Instance.new("CFrameValue")
		cv.Value = start
		cv.Changed:Connect(function(v)
			if m.Parent then
				m:PivotTo(v)
			end
		end)
		TweenService:Create(
			cv,
			TweenInfo.new(2, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ Value = start + Vector3.new(0, -4.5, 0) }
		):Play()
		task.delay(2.1, function()
			cv:Destroy()
		end)
	end
	fade(m, true, 2)
	task.delay(2.3, function()
		m:Destroy()
	end)
end
local function hideAll(sink: boolean?)
	waveId += 1
	waveRemaining = 0
	for _, i in ipairs(table.clone(actives)) do
		hide(i, sink)
	end
end

-- เป้าหมาย: คนนอกร้านที่ใกล้ที่สุดก่อน / ทุกคนอยู่ในร้าน = หน้าร้าน (แผงเปิดอยู่ = ยังมาหลอกถึงหน้าร้านได้)
local function pickTarget(from: Vector3): (Player?, Vector3?)
	local best: Player?, bestPos: Vector3?, bestD = nil, nil, math.huge
	local anyInside: Player? = nil
	for _, p in ipairs(Players:GetPlayers()) do
		local root = aliveRoot(p)
		if root then
			if insideShop(root.Position) then
				anyInside = anyInside or p
			else
				local d = (Vector3.new(root.Position.X, 0, root.Position.Z) - Vector3.new(from.X, 0, from.Z)).Magnitude
				if d < bestD then
					best, bestPos, bestD = p, root.Position, d
				end
			end
		end
	end
	if best then
		return best, bestPos
	end
	if anyInside then
		return anyInside, shopFront()
	end
	return nil, nil
end

-- ถึงตัวแล้ว: ผีหลอกคนที่มันมาหา + คนนอกร้านล้มจนผีปั่นป่วนเสร็จ (เหมือนผีฉากตัวอื่น: CoreLoop.Rampage)
--   จบฝูง: ตัวอื่นจมหายไปด้วย (ไม่หลอกซ้ำๆ หลายตัวติดกัน)
local function strike(i: Inst, target: Player)
	waveStruck = true
	local m = i.m
	local ok, CoreLoop = pcall(function()
		return require(script.Parent:WaitForChild("CoreLoop")) :: any
	end)
	local R = ok and CoreLoop and CoreLoop.Rampage
	local list: { Player } = {}
	if R then
		list = R.victims(target)
	end
	if not table.find(list, target) then
		table.insert(list, target) -- คนที่มันกระโดดมาถึงตัว / ในร้านที่แผงยังเปิด โดนหลอกเสมอ
	end
	local knock = R ~= nil and os.clock() >= R.nextAt
	if knock and R then
		R.nextAt = os.clock() + R.Cooldown
		-- แผงปิดแล้ว (คนถูกขังนอกร้าน): ผีปั่นป่วนรอบร้านแบบผีฉากตัวอื่น (CoreLoop SceneryGhostHit) คนล้มนอนจนมันเสร็จ
		--   แผงยังเปิด: ล้มแค่ KnockdownTime (GhostLinger ออกแบบมาให้วนตอนแผงปิดเท่านั้น)
		if shutterClosed() and CoreLoop.Linger and not CoreLoop.Linger.Active() then
			CoreLoop.Linger.Start(true)
		end
	end
	-- กองกอยบุกถึงตัว/หน้าร้าน -> สับสะพานไฟดับไฟร้านทั้งเพิง (ต้องไปสับไฟขึ้นใหม่ในความมืด)
	if Power.BreakerOn() then
		Power.SetBreaker(false)
		print("💡 กองกอยทำให้ไฟร้านดับ!")
	end
	for _, v in ipairs(list) do
		TriggerJumpscare:FireClient(v, "Scenery_Kongkoi", m)
		local root = aliveRoot(v)
		local down = knock and R ~= nil and root ~= nil and not insideShop(root.Position)
		print("👻 [" .. v.Name .. "] โดนกองกอยหลอก" .. (if down then " ล้ม" else ""))
		if down and R then
			task.delay(0.35, function()
				R.down(v)
			end)
		end
	end
	for _, o in ipairs(table.clone(actives)) do
		if o ~= i then
			hide(o, true)
		end
	end
	task.delay(0.8, function()
		hide(i, false)
	end)
end

-- โผล่ 1 ตัวทางทิศ side · forced = แผง admin เรียก: ไม่ต้องรอร้านเปิด
local function show(side: string, forced: boolean?, myWave: number?): Inst?
	if myWave ~= nil and myWave ~= waveId then
		return nil
	end
	-- กันตัวที่ 2-3 ในห้อง 4-6 คน (ที่หน่วงผ่าน task.delay SpawnStagger) โผล่กลางช่วงผีใหญ่/คัทซีน
	if not forced and mustLeave() then
		if myWave ~= nil and myWave == waveId then
			waveRemaining = math.max(0, waveRemaining - 1)
		end
		return nil
	end
	local useWave = myWave
	if useWave == nil then
		waveId += 1
		useWave = waveId
		waveRemaining = 1
		waveStruck = false
		waveCredited = false
	end
	local spots = CONFIG.Sides[side]
	if not spots then
		if useWave == waveId then
			waveRemaining = math.max(0, waveRemaining - 1)
		end
		return nil
	end
	local spot = spots[math.random(#spots)]
	local pos = Vector3.new(spot[1], groundAt(spot[1], spot[2]), spot[2])
	local m = spawnModel()
	-- pitch < 0 = โน้มตัวไปข้างหน้า (หมุนรอบเท้า) · roll = เอียงซ้ายขวา
	local lastFace = Vector3.new(0, 0, 1)
	local function place(p: Vector3, look: Vector3, lift: number, pitch: number?, roll: number?)
		local flat = Vector3.new(look.X, 0, look.Z)
		flat = if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(0, 0, 1)
		lastFace = flat
		local feet = p + Vector3.new(0, lift, 0)
		m:PivotTo(CFrame.lookAt(feet, feet + flat) * CFrame.Angles(pitch or 0, 0, roll or 0))
	end
	local front = shopFront()
	place(pos, front - pos, 0)
	fade(m, true, 0)
	m:SetAttribute("Side", side)
	m.Parent = Workspace
	NetSmooth.Track(m) -- เกลี่ยจังหวะกระโดดฝั่ง Client ให้ลื่น 60 FPS บนเน็ตจริง/มือถือ (ไม่กระตุก 20 FPS)
	fade(m, false, CONFIG.FadeIn)
	CollectionService:AddTag(m, "Kongkoi")
	task.delay(CONFIG.FadeIn, call, m)
	local i: Inst = { m = m, alive = true, side = side, wave = useWave :: number, seen = {} }
	table.insert(actives, i)
	print("👣 กองกอยโผล่ทาง " .. side .. " (" .. spot[1] .. ", " .. spot[2] .. ")")

	task.spawn(function()
		local t0 = os.clock()
		local stayMax = rand(CONFIG.Stay)
		local waitEnd = t0 + CONFIG.StartDelay
		while i.alive and m.Parent and os.clock() < waitEnd do
			if mustLeave() then
				hide(i, true)
				return
			end
			task.wait(0.2)
		end
		local nextHop = os.clock()
		local hops = 0
		local retreats = 0
		-- กระโดดไป to ใช้เวลาลอย time หันหน้าไปทาง face (โมเดลไม่มีกระดูก: ทำท่าด้วยการเอน/ย่อทั้งตัวแทน
		--   ผู้ใช้ 2026-12-10 "แอนิเมชั่นแข็งไป": เดิมลอยขึ้นลงเป็นก้อนเดียว)
		--   1) ย่อตัวเตรียมกระโดด: จมลงนิด โน้มไปข้างหน้า  2) ลอย: พุ่งโน้มหน้าตอนขึ้น เงยกลับตอนลง ส่ายซ้ายขวานิดๆ
		--   3) ลงพื้น: ยุบลงแล้วเด้งกลับ ตัวสะบัดไปหน้าแล้วกลับ · backward = ถอยหลังหนีแสง (เอนไปข้างหลังแทน)
		local function anim(dur: number, fn: (number) -> ())
			local t = os.clock()
			while i.alive do
				local k = math.min(1, (os.clock() - t) / dur)
				fn(k)
				if k >= 1 then
					break
				end
				RunService.Heartbeat:Wait()
			end
		end
		local rigged = m:GetAttribute("Rigged") == true
		local function hopTo(to: Vector3, face: Vector3, time: number, backward: boolean?)
			local from = pos
			-- มีกระดูก: ท่าย่อ/พับขาอยู่ที่ client/KongkoiAnim (จังหวะ 0.16 / time / 0.22 ต้องตรงกัน) ตัวเอนแค่นิดเดียว
			m:SetAttribute("HopT0", Workspace:GetServerTimeNow())
			m:SetAttribute("HopAir", time)
			m:SetAttribute("HopBack", backward == true)
			local body = if rigged then 0.35 else 1
			local lean = (if backward then -1 else 1) * body
			local sway = (math.random() - 0.5) * 0.12
			anim(0.16, function(k) -- ย่อตัว
				local e = math.sin(k * math.pi / 2)
				place(from, face, -0.32 * e * body, -math.rad(14) * e * lean, sway * e)
			end)
			anim(time, function(k) -- ลอย
				local h = math.sin(k * math.pi) * CONFIG.HopHeight
				local pitch = (-math.rad(18) * (1 - k) + math.rad(8) * k) * lean
				place(from:Lerp(to, k), face, h - 0.32 * (1 - k) ^ 3 * body, pitch, sway * math.cos(k * math.pi))
			end)
			pos = to
			thump(m)
			anim(0.22, function(k) -- ลงพื้นยุบแล้วเด้ง
				local dip = math.sin(k * math.pi) * 0.38 * body
				local pitch = -math.sin(k * math.pi) * math.rad(10) * lean
				place(to, face, -dip, pitch, -sway * (1 - k))
			end)
		end
		while i.alive and m.Parent do
			local noBanish = (require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Difficulty")) :: any).Get(ReplicatedStorage:GetAttribute("NightMode")).kongkoiNoBanish == true
			if os.clock() - t0 >= stayMax or (not forced and remotes:GetAttribute("ShopOpen") ~= true) or mustLeave() then
				local survivedNoBanish = noBanish and (os.clock() - t0 >= stayMax or (mustLeave() and remotes:GetAttribute("GameOver") ~= true))
				hide(i, true)
				if survivedNoBanish then
					markWaveSurvived(i.wave)
				end
				return
			end
			local target, tpos = pickTarget(pos)
			if not target or not tpos then
				-- ไม่มีใครเหลือ: จางหายไป
				hide(i, true)
				return
			end
			local litFrom = i.litFrom
			if litFrom and os.clock() - (i.litAt or 0) <= CONFIG.LitGrace then
				-- วิธีไล่ทางเดียว = ส่องไฟฉาย: กระโดดถอยหนีจากคนส่องทีละครั้ง หน้ายังหันมามองคนนั้น
				local away = Vector3.new(pos.X - litFrom.X, 0, pos.Z - litFrom.Z)
				away = if away.Magnitude > 0.01 then away.Unit else Vector3.new(0, 0, -1)
				local curDist = (Vector3.new(pos.X, 0, pos.Z) - Vector3.new(shopFront().X, 0, shopFront().Z)).Magnitude
				m:SetAttribute("KState", "retreat") -- สถานะไว้ดูตอนทดสอบ
				retreats += 1
				if retreats == 1 or retreats % 3 == 0 then
					flinch(i)
				end
				-- คืนวันพระ (kongkoiNoBanish): ไม่จมหายเมื่อพ้นเขต แค่ถอยไปสุดขอบแล้วยืนคอยกลับมาใหม่จนกว่าจะหมดเวลาหรือผีใหญ่มา
				if noBanish and (outOfBounds(pos) or curDist >= CONFIG.RetreatClearDist) then
					task.wait(CONFIG.RetreatGap)
					nextHop = os.clock() + CONFIG.RetreatPause
					continue
				end
				local to = pos + away * CONFIG.HopDist
				to = Vector3.new(to.X, groundAt(to.X, to.Z), to.Z)
				hopTo(to, -away, CONFIG.RetreatHopTime, true)
				task.wait(CONFIG.RetreatGap)
				local farFromShop = (Vector3.new(pos.X, 0, pos.Z) - Vector3.new(shopFront().X, 0, shopFront().Z)).Magnitude >= CONFIG.RetreatClearDist
				if not noBanish and retreats >= CONFIG.MinRetreats and (outOfBounds(pos) or farFromShop) then
					print(
						"👣 กองกอยทาง "
							.. side
							.. " ถูกไล่ออกนอกเขต หายไป (ถอย "
							.. retreats
							.. " ครั้ง)"
					)
					hide(i, true)
					markWaveSurvived(i.wave)
					return
				end
				nextHop = os.clock() + CONFIG.RetreatPause
				continue
			end
			local root = aliveRoot(target)
			if shutterClosed() and root and insideShop(root.Position) then
				-- ปิดแผงหลบในร้าน: ไม่หายไป แค่ยืนนิ่งรออยู่ที่เดิม (ต้องเปิดออกไปส่องไฟฉายไล่เอง)
				m:SetAttribute("KState", "wait")
				task.wait(0.2)
				continue
			end
			local gap = Vector3.new(tpos.X - pos.X, 0, tpos.Z - pos.Z)
			-- ถึงตัวคนนอกร้าน / ถึงหน้าร้านตอนแผงเปิด (คนในร้านโดน)
			local atShop = root ~= nil and insideShop(root.Position)
			if gap.Magnitude <= CONFIG.Reach or (atShop and gap.Magnitude <= CONFIG.Reach + 3) then
				strike(i, target)
				return
			end
			if anyoneWatching(i) then
				m:SetAttribute("KState", "watched")
				-- มีคนมองอยู่: ไม่ขยับที่ ไม่หันตัวตาม (โยกตัว/หายใจ/หันหัวจ้องคนมอง = client/KongkoiAnim)
				nextHop = math.max(nextHop, os.clock() + 0.35) -- เพิ่งเลิกมอง: รอแป๊บก่อนกระโดด ไม่ขยับทันทีที่หลุดสายตา
				task.wait(0.1)
				continue
			end
			if os.clock() < nextHop then
				m:SetAttribute("KState", "wait")
				-- รอกระโดด (ไม่มีใครมอง): โยกตัวหายใจช้าๆ ยืนขาเดียวทรงตัว ไม่ยืนแข็งเป็นรูปปั้น
				if not rigged then -- มีกระดูก: client/KongkoiAnim โยกตัวหายใจเอง
					local t = os.clock() - t0
					place(
						pos,
						lastFace,
						-0.05 + math.sin(t * 2.1) * 0.05,
						math.sin(t * 1.3) * math.rad(3),
						math.sin(t * 0.9) * math.rad(4)
					)
				end
				task.wait(0.05)
				continue
			end
			-- กระโดด 1 ครั้ง: ไม่เข้าไปในกรอบเพิง (อยู่หลังเพิง = ไถลเลียบผนังอ้อมไปหน้าร้าน)
			local dir = gap.Unit
			local step = math.min(CONFIG.HopDist, gap.Magnitude - CONFIG.Reach + 0.5)
			local to = pos + dir * step
			if inShackBox(to) then
				if atShop and gap.Magnitude <= CONFIG.Reach + 8 then
					strike(i, target) -- ชิดหน้าร้านแล้ว
					return
				end
				to = pos + slideAround(pos, tpos) * CONFIG.HopDist
				if inShackBox(to) then
					to = pos + pushOut(pos) * CONFIG.HopDist -- ไม่ทะลุผนังเข้าไปในร้าน
				end
			end
			to = Vector3.new(to.X, groundAt(to.X, to.Z), to.Z)
			m:SetAttribute("KState", "hop")
			hopTo(to, dir, CONFIG.HopTime)
			hops += 1
			if hops % CONFIG.CallEvery == 0 then
				call(m)
			end
			nextHop = os.clock() + math.max(0.15, difficultyProfile().hopGap - CONFIG.HopTime)
		end
	end)
	return i
end

-- ฝูงหนึ่ง: count ตัว (ไม่ใส่ = ตามจำนวนคนในห้อง) คนละทิศ โผล่ห่างกันนิดหน่อย
local function wave(forced: boolean?, count: number?, fromBook: boolean?): boolean
	if #actives > 0 then
		return false
	end
	local n = count or CONFIG.CountByPlayers[math.clamp(#Players:GetPlayers(), 1, #CONFIG.CountByPlayers)]
	local sides = { "front", "left", "right" }
	for k = #sides, 2, -1 do
		local j = math.random(k)
		sides[k], sides[j] = sides[j], sides[k]
	end
	n = math.clamp(n, 1, #sides)
	waveId += 1
	local myWave = waveId
	waveRemaining = n
	waveStruck = false
	waveCredited = false
	waveFromBook = fromBook == true
	for k = 1, n do
		local side = sides[k]
		if k == 1 then
			show(side, forced, myWave)
		else
			task.delay(rand(CONFIG.SpawnStagger), show, side, forced, myWave)
		end
	end
	-- ข้อความใบ้ขึ้นทุกฝูง (ผู้ใช้ 2026-12-11 เดิมเฉพาะฝูงแรกของคืน) · client ค้างจนฝูงหาย
	do
		task.delay(CONFIG.FadeIn + CONFIG.HintAfterCall, function()
			if #actives > 0 and not mustLeave() then
				Notice:FireAllClients("Kongkoi_Hint", CONFIG.HintTime)
			end
		end)
	end
	return true
end

-- ส่องไฟฉายโดนตัวไหน:
--   kind == "burn" -> เพิ่งเริ่มโดนแสง (ส่งเสียงร้องชะงักให้รู้ว่าแสงได้ผล)
--   อื่นๆ -> ส่องสะสมครบแล้ว: จดเวลาและตำแหน่งคนส่องไว้ที่ตัวนั้น ลูปกระโดดถอยหนีทีละครั้งตราบที่รายงานยังสด (LitGrace)
LitRemote.OnServerEvent:Connect(function(p: Player, m: any, kind: any)
	local i = instOf(m)
	local root = aliveRoot(p)
	if not (i and root and i.m.Parent) then
		return
	end
	local d = (i.m:GetPivot().Position - root.Position) * Vector3.new(1, 0, 1)
	if d.Magnitude > CONFIG.FlashMaxDist then
		return
	end
	i.seen[p] = os.clock() -- ส่องอยู่ = มองอยู่
	if kind == "burn" then
		flinch(i)
		return
	end
	i.litAt = os.clock()
	i.litFrom = root.Position
end)

Cmd.Event:Connect(function(c: string)
	local n = tonumber(string.match(c, "^show(%d)$") or "")
	if c == "show" or n then
		if #actives > 0 then
			hideAll(false)
			task.wait(0.3)
		end
		wave(true, n)
	elseif c == "book" then
		-- เรียกจากสมุดหมอผี: เห็นทุกคนในห้องเหมือนกองกอยจริง แต่รอดแล้วไม่ปลดล็อกสมุดผี
		if #actives == 0 and not mustLeave() then
			wave(true, nil, true)
		end
	elseif string.match(c, "^side:%a+$") then
		show(string.sub(c, 6), true) -- ทดสอบทิศเดียว: "side:front" / "side:left" / "side:right"
	elseif c == "hide" then
		hideAll(true)
	end
end)

-- ผีใหญ่เริ่มมีลาง (BigOmen) / บุก (BigEvent) / คัทซีน / เช้า: สั่งกองกอยจมหายทันทีและยกเลิกตัวที่รอหน่วง SpawnStagger ด้วย
local function onWorldInterrupt()
	if mustLeave() then
		-- คืนวันพระ (noBanish): ถ้าบอส/คัทซีนมาไล่กองกอยหายไปโดยไม่มีใครโดนจับ นับว่ารอดฝูงนี้ (ปลดสมุดผีได้)
		local noBanish = (require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Difficulty")) :: any).Get(ReplicatedStorage:GetAttribute("NightMode")).kongkoiNoBanish == true
		if noBanish and #actives > 0 and remotes:GetAttribute("GameOver") ~= true then
			local myWave = waveId
			waveRemaining = 0
			markWaveSurvived(myWave)
		end
		hideAll(true)
	end
end
remotes:GetAttributeChangedSignal("GameOver"):Connect(onWorldInterrupt)
remotes:GetAttributeChangedSignal("ShopOpen"):Connect(function()
	if remotes:GetAttribute("ShopOpen") ~= true and #actives > 0 then
		hideAll(true)
	end
end)
remotes:GetAttributeChangedSignal("BigOmen"):Connect(onWorldInterrupt)
remotes:GetAttributeChangedSignal("BigEvent"):Connect(onWorldInterrupt)
ReplicatedStorage:GetAttributeChangedSignal("PhiPhongActive"):Connect(onWorldInterrupt)
ReplicatedStorage:GetAttributeChangedSignal("PowerOutPattern"):Connect(onWorldInterrupt)
ReplicatedStorage:GetAttributeChangedSignal("CutsceneRunning"):Connect(onWorldInterrupt)
Lighting:GetAttributeChangedSignal("Cutscene"):Connect(onWorldInterrupt)
Lighting:GetAttributeChangedSignal("Dawn"):Connect(onWorldInterrupt)

-- ---------------------------------------------------------------- ตารางเวลา: คืนละไม่เกิน MaxPerNight ครั้ง
task.spawn(function()
	while true do
		while remotes:GetAttribute("ShopOpen") ~= true do
			task.wait(1)
		end
		shownTonight = 0
		local nextAt = os.clock() + rand(CONFIG.FirstAfter)
		local isWanPhra = ReplicatedStorage:GetAttribute("NightMode") == "nightmare"
		local castInit = ReplicatedStorage:GetAttribute("NightCast")
		local chance = if isWanPhra then 1.0 else CONFIG.NightChance
		local fallbackTonight = math.random() < chance
		local function allowedByCast(): boolean
			local c = ReplicatedStorage:GetAttribute("NightCast")
			if type(c) == "string" then
				return string.find("," .. c .. ",", ",Kongkoi,", 1, true) ~= nil
			end
			return fallbackTonight
		end
		print("👣 [Kongkoi] คืนนี้" .. (if allowedByCast() then "มีกองกอย" else "ไม่มีกองกอย") .. (if type(castInit) == "string" then " (ตาม NightCast)" else " (โอกาส " .. math.floor(chance * 100 + 0.5) .. "%)"))
		while remotes:GetAttribute("ShopOpen") == true do
			task.wait(1)
			local props = Workspace:FindFirstChild("InteractiveProps")
			local tin = props and props:FindFirstChild("MoneyTin")
			local curMoney = if tin then tonumber(tin:GetAttribute("Money")) else nil
			if curMoney == nil then
				local progress = tonumber(remotes:GetAttribute("NightProgress")) or 0
				local target = (require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Difficulty")) :: any).Get(ReplicatedStorage:GetAttribute("NightMode")).targetMoney or 1000
				curMoney = progress * target
			end
			local early = (curMoney :: number) < CONFIG.MinMoney
			if
				allowedByCast()
				and #actives == 0
				and shownTonight < difficultyProfile().maxPerNight
				and os.clock() >= nextAt
				and not early
				and canShow()
			then
				if wave() then
					shownTonight += 1
					nextAt = os.clock() + rand(CONFIG.Every)
				end
			end
		end
		hideAll(false)
	end
end)
