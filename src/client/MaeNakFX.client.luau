--!nonstrict
-- MaeNakFX.client.luau — ผีใหญ่แม่นาค (server/MaeNakEvent) ฝั่งผู้เล่น (2026-12-13)
--   แขนเหมือนงู (ผู้ใช้วาดภาพ 2026-12-13: พันรอบเพิงเหมือนงูรัด + ดุเดือดขึ้น)
--     ArmMode (attribute กลุ่ม Workspace.AnomalyProps.BigEvent_MaeNak):
--       coil    แขนข้ามถนนมาพันรอบเพิง 3 รอบ (หัวงู = มือ วิ่งพันตามเวลา CoilDur จาก ArmModeT0 เวลา Server)
--       fill    ขดค้างรอบเพิง (รัดเป็นจังหวะ) + ปลายแขนลอดช่องเหนือแผง แล้วขดเป็นแนวพาดซ้าย-ขวาไล่เข้าหาผนังหลัง
--               (ทาง shared/MaeNakPath จาก ArmEntry + PathSide หัวงูอยู่ที่ระยะ ArmS) ชนปลายแนว = กระแทกผนัง
--       hold    ขดเต็มร้านค้างไว้ เหลือแถบปลอดภัยชิดผนังหลัง
--       out     หดกลับตามขด -> unwind คลายขดรอบเพิง · yank (คว้าได้) หดเร็ว
--     วาดด้วย Part ต่อกัน (พูลเดียว BulkMoveTo) · ตัวแขนเกลี่ยตามปลายแขนให้ลื่น
--   Remotes.BigFX:
--     nk_omen (grovePos)   ไฟเสาหน้าร้านดับวูบ + เด็กร้องไกลๆ จากดงกล้วย (ถ้ามีไฟล์)
--     nk_rattle (dur)      แผงสังกะสีสั่น/ยุบเข้ามา (โคลนแผงบนเครื่องนี้ แผงจริงไม่ขยับ)
--     nk_scrape (pos, dur) เล็บขูดสังกะสีที่ช่องเหนือแผง
--     nk_squeeze (แรง)     รัดเพิง: ขดหดแนบผนัง สังกะสีลั่น/บุบ จอสั่น ฝุ่นร่วง หลอดไส้เหวี่ยง
--     nk_heart (on)        หัวใจเต้น (เสียงบนเครื่องนี้ ตลอดช่วงหลบ)
--     nk_lunge (pos)       ฉก: เสียงพุ่ง + จอสั่น
--     nk_whisper (pos)     กระซิบ "อ้าย..." + เคาะเบาๆ 2 ที หลังผนังด้านหลัง
--     nk_caught / nk_end   คว้าได้ / จบ (ของที่ล้มค้างไว้ คืนที่เดิมตอนคืนใหม่ GameState)
--   ทุกอย่างอยู่บนเครื่องนี้ ไม่แตะค่าฝั่ง Server: แผงจริงปิดอยู่ตลอด กติกา (ปิดแผง + ดับไฟ) ไม่เปลี่ยน
--   เสียงจากคลังเสียง Roblox ที่เกมใช้อยู่แล้ว (ไม่อัปโหลดเพิ่ม) · เสียงเด็กร้อง: ใส่ ID ที่ BABY_CRY เมื่อมีไฟล์
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SoundBank = require(Shared:WaitForChild("SoundBank")) :: any
local MaeNakPath = require(Shared:WaitForChild("MaeNakPath"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local fxRemote = remotes:WaitForChild("BigFX") :: RemoteEvent

local ID = {
	scrape = "rbxassetid://9116892636", -- Metal Tank Scrape 3 (ขูดโลหะ) เดียวกับเสือสมิง
	flex = "rbxassetid://9116888694", -- Metal Tank Impact 3 (สังกะสีบุบ/งอ)
	creak = "rbxassetid://9113542694", -- ไม้/สังกะสีลั่น
	knock = "rbxassetid://8109376048", -- แผงสังกะสี (ShutterKnock) เล่นเบาๆ
	thud = "rbxassetid://119445319966378", -- CoinTinDrop1 ของกระทบ
	heart = "rbxassetid://9043365842", -- HEARTBEAT 02 96BPM (เดียวกับเสือสมิง)
	breath = "rbxassetid://9113586280", -- Breath Exhale (ลมพุ่งตอนฉก)
}
local BABY_CRY = "" -- เสียงเด็กร้องไกลๆ: ยังไม่มีไฟล์ (ผู้ใช้หาไฟล์เสียงกล่อมลูกอยู่ 2026-12-13)

local SKIN = Color3.fromRGB(190, 186, 170) -- ซีดอมเทา
local BANGLE = Color3.fromRGB(120, 104, 70) -- กำไลทองหม่น
local COIL_Y0, COIL_Y1 = 3.0, 9.8 -- ขดล่างสุด / บนสุด (3 รอบ ห่างกัน ~2.3 · ลอง 6 รอบแน่นทั้งแผงแล้ว ผู้ใช้ไม่เอา)
-- แขนเนียน (ผู้ใช้ 2026-12-13: "ตอนยืดทำให้เนียนกว่านี้ ไม่ต้องสนใจเรื่องงู"):
--   คำนวณทางแขนละเอียดทุก RAW_STEP แล้วรวมช่วงที่ตรงเป็นท่อนยาวท่อนเดียว (ไม่เห็นรอยต่อ ลายผิวไม่ซ้ำถี่)
--   ช่วงโค้งแบ่งท่อนสั้นพอให้โค้งลื่น (ห่างจากเส้นโค้งจริงไม่เกิน SEG_TOL) · ไม่ดิ้น/ส่าย · หนาเท่าแขนคน ไม่หนาแบบงู
local RAW_STEP = 0.5
local SEG_TOL = 0.035 -- studs: จุดกลางท่อนห่างเส้นทางจริงได้ไม่เกินนี้
local SEG_MAX = 3 -- ท่อนตรงยาวสุด (ยาวกว่านี้ลายผิวยืดต่างจากท่อนข้างๆ จนเห็นรอยต่อ)
-- รอยต่อ (ผู้ใช้ 2026-12-13 รอบ 2: "รอยต่อแขนทำให้เนียนกว่านี้"): ท่อนต่อกันพอดีไม่ซ้อน (เดิมซ้อนกัน = ฝาท่อนโผล่เป็นแผ่นที่โค้ง ลายผิวซ้อนกระพริบ)
--   แล้ววางลูกกลมเท่าแขนที่ข้อต่อที่หักมุม = ด้านนอกโค้งมนต่อเนื่องแบบหลอดเดียว · สีลูกกลม = สีเฉลี่ยลายผิวท่อนแขน
local JOINT_MIN = math.rad(1.5) -- หักน้อยกว่านี้ไม่ต้องมีลูกกลม (มองไม่เห็นรอย)
local SKIN_TEX = Color3.fromRGB(149, 133, 106) -- สีเฉลี่ยของ armseg_skin.png (ลายผิวท่อนแขน MaeNakArmSeg)
local ARM_R = 0.3 -- รัศมีแขนช่วงยาว (แขนคน ~0.25-0.3)
local ARM_R_SHOULDER = 0.21 -- รัศมีตรงไหล่ (เท่าแขนจริงของเธอ)

-- ---------------------------------------------------------------- เสียง
local function play(id: string, at: Vector3 | Instance, o: any?): Sound?
	if id == "" then
		return nil
	end
	o = o or {}
	local parent: Instance
	local att: Attachment? = nil
	if typeof(at) == "Vector3" then
		local a = Instance.new("Attachment")
		a.WorldPosition = at
		a.Parent = Workspace.Terrain
		att = a
		parent = a
	else
		parent = at :: Instance
	end
	local s = Instance.new("Sound")
	s.SoundId = id
	local vol = o.volume or 1
	s.Volume = if o.fadeIn then 0 else vol
	s.PlaybackSpeed = (o.speed or 1) * (0.97 + math.random() * 0.06)
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = o.minD or 8
	s.RollOffMaxDistance = o.maxD or 90
	s.Looped = o.loop == true
	local g = SoundService:FindFirstChild("SFX")
	if g and g:IsA("SoundGroup") then
		s.SoundGroup = g
	end
	if o.low or o.high then
		local e = Instance.new("EqualizerSoundEffect")
		e.LowGain, e.MidGain, e.HighGain = o.low or 0, o.mid or 0, o.high or 0
		e.Parent = s
	end
	s.Parent = parent
	s:Play()
	if o.fadeIn then
		TweenService:Create(s, TweenInfo.new(o.fadeIn), { Volume = vol }):Play()
	end
	if o.loop then
		return s
	end
	local life = o.dur or 6
	if o.dur then
		task.delay(math.max(0, life - 0.3), function()
			if s.Parent then
				TweenService:Create(s, TweenInfo.new(0.3), { Volume = 0 }):Play()
			end
		end)
	end
	task.delay(life + 0.4, function()
		s:Destroy()
		if att then
			att:Destroy()
		end
	end)
	return s
end

-- เสียงสังกะสี/แผง (เล็บขูด แผงลั่น ผนังบุบตอนรัด ชนปลายแนว): ปิดทั้งหมด (ผู้ใช้ 2026-12-13: "เสียงตอนมือเข้ามาในแผง พวกเสียงแผงให้เงียบเลย")
--   ภาพ (แผงยุบ จอสั่น ฝุ่น หลอดเหวี่ยง) ยังอยู่ · เปิดกลับ = TIN_SOUNDS = true
local TIN_SOUNDS = false
local function tin(id: string, at: Vector3 | Instance, o: any?): Sound?
	if not TIN_SOUNDS then
		return nil
	end
	return play(id, at, o)
end

local function group(): Model?
	local ap = Workspace:FindFirstChild("AnomalyProps")
	local g = (ap and ap:FindFirstChild("BigEvent_MaeNak")) or Workspace:FindFirstChild("BigEvent_MaeNak")
	return if g and g:IsA("Model") then g else nil
end

-- เสียงเล็บขูด 3 มิติ (ผู้ใช้ 2026-12-13: "ขูดไปซักพักจนกว่าแขนจะเข้ามาในร้าน ขูดเป็นเสียง 3 มิติ"):
--   เริ่มที่ nk_scrape (ช่องเหนือแผง) แล้วเสียงย้ายตามมือที่กำลังพันรอบเพิง = ได้ยินเสียงขูดวนรอบตัว
--   แขนลอดเข้าร้าน (ArmMode fill) / โดนจับ / จบ = ค่อยๆ เงียบ
local scrapeAtt: Attachment? = nil
local scrapeSnd: Sound? = nil
local scrapeT0 = 0
local function stopScrape(fade: number)
	local snd, att = scrapeSnd, scrapeAtt
	scrapeSnd, scrapeAtt = nil, nil
	if snd then
		TweenService:Create(snd, TweenInfo.new(fade), { Volume = 0 }):Play()
	end
	task.delay(fade + 0.1, function()
		if snd then
			snd:Destroy()
		end
		if att then
			att:Destroy()
		end
	end)
end
local function startScrape(at: Vector3)
	stopScrape(0.1)
	local att = Instance.new("Attachment")
	att.WorldPosition = at
	att.Parent = Workspace.Terrain
	scrapeAtt = att
	scrapeT0 = os.clock()
	scrapeSnd =
		play(ID.scrape, att, { volume = 0.55, speed = 0.75, minD = 6, maxD = 60, loop = true, fadeIn = 0.6, high = -6 })
end

local function door(): BasePart?
	local props = Workspace:FindFirstChild("InteractiveProps")
	local d = props and props:FindFirstChild("ShutterDoor")
	return if d and d:IsA("BasePart") then d else nil
end

-- ---------------------------------------------------------------- พูลท่อนแขน + มือ
local arm: Folder? = nil
local pool: { BasePart } = {}
local poolSize: { number } = {}
local poolCF: { CFrame } = {} -- ตำแหน่งล่าสุด: ท่อนที่วางแล้วไม่ขยับ = ไม่ต้องย้ายซ้ำทุกเฟรม
local balls: { Part } = {}
local ballR: { number } = {}
local ballCF: { CFrame } = {}
local hand: { palm: Part, fingers: { Part }, thumb: Part, bangle: Part }? = nil
local meshHand: MeshPart? = nil -- มือจริง (ถ้ามีแม่แบบ MaeNakHand)
local HAND_LEN = 3.8 -- ความยาวมือจริง (แขนท่อนล่าง + มือ) studs ตาม tools/blender/maenak_hand_prep.py
local HAND_R = 0.24 -- รัศมีรอยตัดของมือจริง (ท่อน Part สุดท้ายหนาเท่านี้ ต่อกันเนียน)
local HAND_ROLL = math.rad(-90) -- หมุนรอบแนวแขนให้ฝ่ามือคว่ำลง (มือ Hy3D หันฝ่ามือออกข้าง: +90 ฝ่ามือหงายขึ้น ผู้ใช้ 2026-12-13 ให้คว่ำ)
local shownS = 0 -- ระยะหัวงูตามขดในร้าน (เกลี่ยจาก ArmS)
local pathCache: { key: string, path: any }? = nil
-- ทางแขนในร้าน: server สุ่มทางคลำแล้วส่งจุดคุมมาใน PathCtl -> สร้างเส้นด้วยสูตรเดียวกับ server (shared/MaeNakPath)
local function pathFor(g: Model, entry: Vector3): any
	local ctl = g:GetAttribute("PathCtl")
	if type(ctl) ~= "string" then
		return nil
	end
	if not pathCache or pathCache.key ~= ctl then
		pathCache = { key = ctl, path = MaeNakPath.FromCtl(entry, ctl) }
	end
	return (pathCache :: any).path
end
local squeeze = 0 -- 1 = เพิ่งรัด (ขดแนบผนัง) ค่อยๆ คลายกลับ 0
-- มือตามล่า (server ส่ง HuntTip ช่วง hold): แขนยกข้ามร้านจากปลายขดมาที่ปลายนิ้วนี้ · reachK 0..1 = เอื้อมออก/หดกลับ
local huntShown: Vector3? = nil
local reachK = 0
local insideFrom = 0 -- index ใน pts ที่ช่วงในร้านเริ่ม (วัดระยะแขนถึงตัวเรา ไม่นับขดรอบเพิงนอกผนัง)
local nearD = math.huge -- ระยะแขนในร้านถึงหัวเรา (เฟรมล่าสุด)
local FAR = CFrame.new(0, -500, 0)

local function newPart(name: string, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = true -- ไฟฉายส่องแล้วเห็นเงาแขนพาดผนัง
	p.Material = Enum.Material.SmoothPlastic
	p.Color = SKIN
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	return p
end

-- แม่แบบมือจริง: ServerStorage.GhostTemplates.MaeNakHand -> สำเนาที่ client เห็น ReplicatedStorage.GhostModels.MaeNakHand
--   (Import 3D จาก assets/models/MaeNak/upload/MaeNakHand.fbx · มือชี้ -Z รอยตัดแขนอยู่ฝั่ง +Z ยาว HAND_LEN)
local function handTemplate(): MeshPart?
	local gm = ReplicatedStorage:FindFirstChild("GhostModels")
	local t = gm and gm:FindFirstChild("MaeNakHand")
	if not t then
		return nil
	end
	if t:IsA("MeshPart") then
		return t
	end
	return t:FindFirstChildWhichIsA("MeshPart", true)
end

local function buildArm()
	if arm then
		return
	end
	local f = Instance.new("Folder")
	f.Name = "MaeNakArm_Local"
	local palm = newPart("Palm")
	palm.Size = Vector3.new(0.5, 0.13, 0.58)
	palm.Parent = f
	local fingers = {}
	for k = 1, 4 do
		local fp = newPart("Finger" .. k)
		fp.Size = Vector3.new(0.075, 0.075, 0.82) -- นิ้วยาวผิดธรรมชาติ
		fp.Parent = f
		fingers[k] = fp
	end
	local thumb = newPart("Thumb")
	thumb.Size = Vector3.new(0.08, 0.08, 0.42)
	thumb.Parent = f
	local bangle = newPart("Bangle", Enum.PartType.Cylinder)
	bangle.Color = BANGLE
	bangle.Material = Enum.Material.Metal
	bangle.Size = Vector3.new(0.09, 0.44, 0.44)
	bangle.Parent = f
	hand = { palm = palm, fingers = fingers, thumb = thumb, bangle = bangle }
	-- มือจริง (Hy3D: แขนท่อนล่าง + มือ) ถ้ามีแม่แบบ: ใช้แทนมือ Part (ซ่อนชิ้น Part ไว้)
	meshHand = nil
	local src = handTemplate()
	if src then
		local mh = src:Clone()
		for _, ch in ipairs(mh:GetChildren()) do
			if not (ch:IsA("SurfaceAppearance") or ch:IsA("Decal") or ch:IsA("Texture")) then
				ch:Destroy()
			end
		end
		mh.Name = "MeshHand"
		mh.Anchored = true
		mh.CanCollide = false
		mh.CanQuery = false
		mh.CanTouch = false
		mh.CastShadow = true
		local longest = math.max(mh.Size.X, mh.Size.Y, mh.Size.Z)
		mh.Size = mh.Size * (HAND_LEN / math.max(longest, 1e-3)) -- Import 3D อาจใหญ่ 100 เท่า: ย่อให้ยาว HAND_LEN
		mh.Parent = f
		meshHand = mh
		for _, p in ipairs({ palm, thumb, bangle, table.unpack(fingers) }) do
			p.Transparency = 1
		end
	end
	pool = {}
	poolSize = {}
	poolCF = {}
	balls = {}
	ballR = {}
	ballCF = {}
	f.Parent = Workspace
	arm = f
end

-- ท่อนแขนลายผิวเดียวกับมือ (ผู้ใช้ 2026-12-13: ขดสีขาวเหมือนขอนไม้): ServerStorage.GhostTemplates.MaeNakArmSeg
--   -> สำเนาที่ client เห็น ReplicatedStorage.GhostModels.MaeNakArmSeg (ท่อกระบอกยาว 2 กว้าง 1 จาก tools/blender/maenak_armseg_prep.py)
--   ไม่มีแม่แบบ = ท่อน Part Cylinder สีซีดแบบเดิม · แกนยาวของ mesh หลังนำเข้า = แกนที่ Size ยาวสุด (segAxis)
local segSrc: MeshPart? = nil
local segAxis = "X"
local segChecked = false
local function segTemplate(): MeshPart?
	if segChecked then
		return segSrc
	end
	segChecked = true
	local gm = ReplicatedStorage:FindFirstChild("GhostModels")
	local t = gm and gm:FindFirstChild("MaeNakArmSeg")
	local mp = if t and t:IsA("MeshPart") then t elseif t then t:FindFirstChildWhichIsA("MeshPart", true) else nil
	if mp then
		local s = mp.Size
		segAxis = if s.X >= s.Y and s.X >= s.Z then "X" elseif s.Z >= s.Y then "Z" else "Y"
	end
	segSrc = mp
	return mp
end

local function seg(i: number): BasePart
	local p = pool[i]
	if not p then
		local src = segTemplate()
		if src then
			local mp = src:Clone()
			for _, ch in ipairs(mp:GetChildren()) do
				if not ch:IsA("SurfaceAppearance") then
					ch:Destroy()
				end
			end
			mp.Name = "Seg" .. i
			mp.Anchored = true
			mp.CanCollide = false
			mp.CanQuery = false
			mp.CanTouch = false
			mp.CastShadow = true
			p = mp
		else
			p = newPart("Seg" .. i, Enum.PartType.Cylinder)
		end
		p.CFrame = FAR
		p.Parent = arm
		pool[i] = p
		poolSize[i] = 0
	end
	return p
end

-- ขนาด/ทิศของท่อนตามแกนยาว (Part Cylinder และ mesh แกน X = ยาวตาม X)
local function segSize(len: number, r: number): Vector3
	if segSrc and segAxis == "Z" then
		return Vector3.new(r * 2, r * 2, len)
	elseif segSrc and segAxis == "Y" then
		return Vector3.new(r * 2, len, r * 2)
	end
	return Vector3.new(len, r * 2, r * 2)
end
local function segCF(p0: Vector3, p1: Vector3): CFrame
	local base = CFrame.lookAt((p0 + p1) / 2, p1)
	if segSrc and segAxis == "Z" then
		return base
	elseif segSrc and segAxis == "Y" then
		return base * CFrame.Angles(math.pi / 2, 0, 0)
	end
	return base * CFrame.Angles(0, math.pi / 2, 0)
end

local function clearArm()
	if arm then
		arm:Destroy()
	end
	segChecked = false -- แม่แบบท่อนแขนอาจเพิ่งใส่: เช็กใหม่ตอนสร้างแขนครั้งหน้า
	arm = nil
	pool = {}
	poolSize = {}
	poolCF = {}
	balls = {}
	ballR = {}
	ballCF = {}
	huntShown = nil
	reachK = 0
	hand = nil
	meshHand = nil
	shownS = 0
end

-- ---------------------------------------------------------------- เส้นทางแขน
local function cubic(a: Vector3, b: Vector3, c: Vector3, d: Vector3, u: number): Vector3
	local v = 1 - u
	return a * (v * v * v) + b * (3 * v * v * u) + c * (3 * v * u * u) + d * (u * u * u)
end

-- สี่เหลี่ยมมุมมนรอบเพิง (มองจากบน): คืนฟังก์ชัน s -> (x, z, ทิศสัมผัส) เริ่มที่ขอบหน้า x = startX วนไปทาง +X
local function roundedRect(cx: number, cz: number, hx: number, hz: number, rc: number, startX: number)
	local sx, sz = hx - rc, hz - rc
	-- ชิ้นส่วนตามลำดับ: หน้า(ไป +X) มุม ขวา(ไป +Z) มุม หลัง(ไป -X) มุม ซ้าย(ไป -Z) มุม
	local pieces = {}
	local function line(x0, z0, x1, z1)
		table.insert(pieces, {
			kind = "l",
			a = Vector2.new(x0, z0),
			b = Vector2.new(x1, z1),
			len = (Vector2.new(x1 - x0, z1 - z0)).Magnitude,
		})
	end
	local function arc(ox, oz, a0)
		table.insert(pieces, { kind = "a", o = Vector2.new(ox, oz), a0 = a0, len = rc * math.pi / 2 })
	end
	line(-sx, -hz, sx, -hz)
	arc(sx, -sz, -math.pi / 2)
	line(hx, -sz, hx, sz)
	arc(sx, sz, 0)
	line(sx, hz, -sx, hz)
	arc(-sx, sz, math.pi / 2)
	line(-hx, sz, -hx, -sz)
	arc(-sx, -sz, math.pi)
	local per = 0
	for _, p in ipairs(pieces) do
		per += p.len
	end
	local offset = math.clamp(startX, -sx, sx) + sx -- ระยะจากต้นขอบหน้าถึงจุดเริ่ม
	local function at(s: number): (number, number, Vector2)
		s = (s + offset) % per
		for _, p in ipairs(pieces) do
			if s <= p.len then
				if p.kind == "l" then
					local t = if p.len > 0 then s / p.len else 0
					local q = p.a:Lerp(p.b, t)
					return cx + q.X, cz + q.Y, (p.b - p.a).Unit
				else
					local ang = p.a0 + s / rc
					local q = p.o + Vector2.new(math.cos(ang), math.sin(ang)) * rc
					return cx + q.X, cz + q.Y, Vector2.new(-math.sin(ang), math.cos(ang))
				end
			end
			s -= p.len
		end
		return cx, cz - hz, Vector2.new(1, 0)
	end
	return at, per
end

-- รวมจุดละเอียดเป็นท่อน: ต่อท่อนไปเรื่อยๆ ตราบที่ทุกจุดในช่วงห่างเส้นตรง (จุดต้น -> จุดปลาย) ไม่เกิน SEG_TOL และยาวไม่เกิน SEG_MAX
--   ตัดสินจากจุดก่อนหน้าเท่านั้น = ท่อนที่เกิดแล้วไม่ขยับตอนแขนยืดต่อ (ไม่กระพริบ/ลายผิวไม่ไหล)
--   คืน index ของจุดหัวท่อน: ขดรอบเพิง/ทางในร้านคำนวณครั้งเดียวทั้งเส้นแล้วตัดเอาเฉพาะช่วงที่เห็น (ไม่ต้องคิดใหม่ทุกเฟรม)
local function simplifyIdx(pts: { Vector3 }): { number }
	local n = #pts
	local out = { 1 }
	local i = 1
	while i < n do
		local a = pts[i]
		local best = i + 1
		for j = i + 2, n do
			local ab = pts[j] - a
			local L = ab.Magnitude
			if L > SEG_MAX then
				break
			end
			local ok = true
			if L > 1e-4 then
				local u = ab / L
				for k = i + 1, j - 1 do
					local ap = pts[k] - a
					if (ap - u * ap:Dot(u)).Magnitude > SEG_TOL then
						ok = false
						break
					end
				end
			end
			if not ok then
				break
			end
			best = j
		end
		table.insert(out, best)
		i = best
	end
	return out
end

-- ต่อจุดเข้าท้ายเส้น (ข้ามจุดซ้ำตรงรอยต่อช่วง)
local function push(out: { Vector3 }, p: Vector3)
	local last = out[#out]
	if not last or (p - last).Magnitude > 1e-3 then
		table.insert(out, p)
	end
end
local function pushSimplified(out: { Vector3 }, pts: { Vector3 })
	for _, ix in ipairs(simplifyIdx(pts)) do
		push(out, pts[ix])
	end
end

-- แคช: ขดรอบเพิงทั้งเส้น (เปลี่ยนเมื่อแรงรัดเปลี่ยนเป็นขั้น) / ทางในร้านทั้งเส้น
local coilCache: { key: string, raw: { Vector3 }, idx: { number } }? = nil
local insideCache: { path: any, idx: { number } }? = nil

-- จุดหัวท่อนตามแขนทั้งเส้น ไหล่ -> มือ (รวมช่วงตรงเป็นท่อนยาวแล้ว)
local function armPoints(g: Model, mode: string): { Vector3 }?
	local shoulder = g:GetAttribute("ArmShoulder")
	local entry = g:GetAttribute("ArmEntry")
	local center = g:GetAttribute("CoilCenter")
	local half = g:GetAttribute("CoilHalf")
	if
		typeof(shoulder) ~= "Vector3"
		or typeof(entry) ~= "Vector3"
		or typeof(center) ~= "Vector3"
		or typeof(half) ~= "Vector3"
	then
		return nil
	end
	local turns = g:GetAttribute("CoilTurns") or 3
	local coilDur = g:GetAttribute("CoilDur") or 6
	local t0 = g:GetAttribute("ArmModeT0") or 0
	local el = Workspace:GetServerTimeNow() - t0
	-- รัด: ขดแนบผนังขึ้น (margin เล็กลง) ตามแรงรัดล่าสุด · ปัดเป็นขั้น 0.04 = คำนวณขดใหม่แค่ตอนเปลี่ยนขั้น
	local margin = math.floor((0.95 - 0.6 * squeeze) / 0.04 + 0.5) * 0.04
	local at, per = roundedRect(center.X, center.Z, half.X + margin, half.Z + margin, 2.2, entry.X)
	local total = per * turns
	-- ความยาวขดที่เห็น
	local visible = total
	if mode == "coil" then
		local k = math.clamp(el / coilDur, 0, 1)
		visible = total * (k * k * (3 - 2 * k)) -- ค่อยๆ เลื้อยพันสม่ำเสมอ
	elseif mode == "unwind" then
		visible = total * (1 - math.clamp(el / 2.6, 0, 1))
	elseif mode == "yank" then
		visible = total * (1 - math.clamp(el / 0.8, 0, 1))
	end
	-- ขดรอบเพิง: เส้นเรียบ ไม่ดิ้น (ความสูงไต่ขึ้นเป็นเส้นตรงตามระยะ = ช่วงผนังตรงเป็นท่อนยาวได้)
	local function coilPt(s: number): Vector3
		local x, z = at(s)
		local y = COIL_Y0 + (COIL_Y1 - COIL_Y0) * (s / total)
		return Vector3.new(x, y, z)
	end
	local key = string.format("%.2f|%d|%.2f|%s|%s", margin, turns, entry.X, tostring(center), tostring(half))
	local cc = coilCache
	if not cc or cc.key ~= key then
		local raw = {}
		local n = math.floor(total / RAW_STEP)
		for k = 0, n do
			raw[k + 1] = coilPt(k * RAW_STEP)
		end
		cc = { key = key, raw = raw, idx = simplifyIdx(raw) }
		coilCache = cc
	end
	insideFrom = 0
	local pts: { Vector3 } = {}
	local start = cc.raw[1]
	-- ไหล่ -> จุดเริ่มขด (เข้าขอบหน้าในแนวขนานผนัง)
	local mid = (shoulder + start) / 2
	local c1 = Vector3.new(mid.X, math.max(shoulder.Y, start.Y) + 2.5, mid.Z)
	local c1b = start - Vector3.new(4, 0, 0)
	local approach = table.create(41)
	for i = 0, 40 do
		approach[i + 1] = cubic(shoulder, c1, c1b, start, i / 40)
	end
	pushSimplified(pts, approach)
	-- ขดรอบเพิง: หัวท่อนที่อยู่ก่อนระยะ visible + จุดปลายที่ visible พอดี
	if visible > 0.1 then
		local kmax = math.floor(visible / RAW_STEP) + 1
		for _, ix in ipairs(cc.idx) do
			if ix > kmax then
				break
			end
			push(pts, cc.raw[ix])
		end
		push(pts, coilPt(visible))
	end
	local inside = (mode == "fill" or mode == "hold" or mode == "out" or mode == "yank") and shownS > 0.05
	if not inside then
		return pts
	end
	-- ปลายขด -> ช่องเหนือแผง
	local e0 = pts[#pts]
	local _, _, tanEnd = at(visible)
	local conn = table.create(17)
	for i = 0, 16 do
		conn[i + 1] =
			cubic(e0, e0 + Vector3.new(tanEnd.X, 0, tanEnd.Y) * 2.5, entry - Vector3.new(0, 0, 2.5), entry, i / 16)
	end
	pushSimplified(pts, conn)
	insideFrom = #pts
	-- ในร้าน: ขดคดเคี้ยวเต็มร้าน (shared/MaeNakPath ตัวเดียวกับ server) ตั้งแต่ช่องถึงหัวงูที่ระยะ shownS
	local path = pathFor(g, entry)
	if not path then
		return pts
	end
	local ic = insideCache
	if not ic or ic.path ~= path then
		ic = { path = path, idx = simplifyIdx(path.pts) }
		insideCache = ic
	end
	local head, lastIdx = MaeNakPath.At(path, shownS)
	for _, ix in ipairs(ic.idx) do
		if ix > lastIdx then
			break
		end
		push(pts, path.pts[ix])
	end
	push(pts, head)
	-- มือตามล่า: แขนยกโค้งข้ามขดที่พาดอยู่ (สูงไม่เกิน ~9.8 เพดาน 11.9) แล้วเอื้อมลงมาหาแนวหลังร้าน
	local ht = huntShown
	if ht and reachK > 0.01 then
		local k = reachK * reachK * (3 - 2 * reachK)
		local r1 = head:Lerp(ht, 0.3) -- ยกขึ้นพร้อมเอนไปหาเป้า (ไม่ตั้งตรงเป็นเสา)
		r1 = Vector3.new(r1.X, 9.6, r1.Z)
		local r2 = ht + Vector3.new(0, 2.2, -4.5)
		local ext = table.create(29)
		for i = 0, 28 do
			ext[i + 1] = cubic(head, r1, r2, ht, k * i / 28)
		end
		pushSimplified(pts, ext)
	end
	return pts
end

-- ---------------------------------------------------------------- วาด
local function drawChain(pts: { Vector3 }, t: number)
	buildArm()
	-- มือจริง: ตัดท่อน Part ช่วงปลาย HAND_LEN ออก แล้ววางมือจริงจากจุดนั้นชี้ไปที่ปลาย
	local mh = meshHand
	if mh and #pts >= 2 then
		local tipP = pts[#pts]
		local acc = 0
		local base = pts[1]
		local k = 1
		for i = #pts, 2, -1 do
			local l = (pts[i] - pts[i - 1]).Magnitude
			if acc + l >= HAND_LEN then
				base = pts[i]:Lerp(pts[i - 1], (HAND_LEN - acc) / math.max(l, 1e-4))
				k = i - 1
				break
			end
			acc += l
		end
		local cut = table.move(pts, 1, k, 1, {})
		table.insert(cut, base)
		pts = cut
		if (tipP - base).Magnitude > 1e-3 then
			mh.CFrame = CFrame.lookAt(base, tipP) * CFrame.new(0, 0, -HAND_LEN / 2) * CFrame.Angles(0, 0, HAND_ROLL)
		end
	end
	local n = #pts - 1
	local parts, cfs = {}, {}
	-- หนาเท่าแขนคนตลอดเส้น (ไม่หนาแบบงู): ไหล่ ARM_R_SHOULDER -> ARM_R ใน ~3 studs
	--   ปลายแขนเรียวลงเท่ารอยตัดของมือจริงใน ~2 studs สุดท้าย (เปลี่ยนเฉพาะท่อนใกล้ปลาย: ท่อนอื่นไม่ต้องตั้ง Size ใหม่ทุกเฟรม)
	local r0 = if mh then HAND_R else 0.16
	local radii = table.create(n, ARM_R)
	local fromShoulder = 0
	for i = 1, n do
		radii[i] = math.min(ARM_R, ARM_R_SHOULDER + fromShoulder * 0.03)
		fromShoulder += (pts[i + 1] - pts[i]).Magnitude
	end
	local fromTip = 0
	for i = n, 1, -1 do
		radii[i] = math.min(radii[i], r0 + fromTip * 0.03)
		fromTip += (pts[i + 1] - pts[i]).Magnitude
		if fromTip > 4 then
			break
		end
	end
	local function put(part: BasePart, cache: { CFrame }, i: number, cf: CFrame)
		if cache[i] ~= cf then
			cache[i] = cf
			table.insert(parts, part)
			table.insert(cfs, cf)
		end
	end
	for i = 1, n do
		local p0, p1 = pts[i], pts[i + 1]
		local len = (p1 - p0).Magnitude
		local part = seg(i)
		if len > 1e-3 then
			local r = radii[i]
			local want = len + 0.01 -- ต่อกันพอดี (ไม่ซ้อน)
			local sz = segSize(want, r)
			if math.abs(poolSize[i] - want) > 0.004 or (part.Size - sz).Magnitude > 0.004 then
				part.Size = sz
				poolSize[i] = want
			end
			put(part, poolCF, i, segCF(p0, p1))
		else
			put(part, poolCF, i, FAR)
		end
	end
	for i = n + 1, #pool do
		put(pool[i], poolCF, i, FAR)
	end
	-- ลูกกลมที่ข้อต่อ i (ปลายท่อน i ต่อท่อน i+1)
	local used = 0
	for i = 1, n do
		-- ข้อสุดท้าย (i = n) = รอยต่อท่อนสุดท้ายกับมือจริง: มีลูกกลมเสมอ (มือหันตามปลายนิ้ว ไม่ตรงกับท่อน = เห็นหน้าตัดแขนของมือ)
		local isHand = i == n
		local a = pts[i + 1] - pts[i]
		local b = if isHand then Vector3.zero else pts[i + 2] - pts[i + 1]
		local la, lb = a.Magnitude, b.Magnitude
		local want = if isHand
			then mh ~= nil and la > 1e-3
			else la > 1e-3 and lb > 1e-3 and math.acos(math.clamp(a:Dot(b) / (la * lb), -1, 1)) > JOINT_MIN
		if want then
			used += 1
			local ball = balls[used]
			if not ball then
				ball = newPart("Joint" .. used, Enum.PartType.Ball)
				ball.Color = if segTemplate() then SKIN_TEX else SKIN
				ball.CastShadow = false -- เงาท่อนแขนทับกันอยู่แล้ว
				ball.CFrame = FAR
				ball.Parent = arm
				balls[used] = ball
				ballR[used] = 0
			end
			local r = if isHand then HAND_R * 1.04 else math.max(radii[i], radii[i + 1]) * 0.99
			if math.abs(ballR[used] - r) > 0.002 then
				ball.Size = Vector3.one * (r * 2)
				ballR[used] = r
			end
			put(ball, ballCF, used, CFrame.new(pts[i + 1]))
		end
	end
	for i = used + 1, #balls do
		put(balls[i], ballCF, i, FAR)
	end
	if #parts > 0 then
		Workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	-- มือ: หันตามท่อนสุดท้าย นิ้วงอคลำไปมา (ฉก = กางนิ้ว)
	local h = hand
	if not h or mh or #pts < 2 then
		return
	end
	local tip = pts[#pts]
	local dir = tip - pts[#pts - 1]
	dir = if dir.Magnitude > 1e-3 then dir.Unit else Vector3.new(0, -0.3, 1).Unit
	local up = if math.abs(dir.Y) > 0.95 then Vector3.zAxis else Vector3.yAxis
	local wrist = CFrame.lookAt(tip, tip + dir, up)
	h.bangle.CFrame = wrist * CFrame.new(0, 0, 0.18) * CFrame.Angles(0, math.pi / 2, 0)
	local palmCF = wrist * CFrame.Angles(math.rad(-12), 0, 0) * CFrame.new(0, 0, -0.3)
	h.palm.CFrame = palmCF
	for k, fp in ipairs(h.fingers) do
		local x = -0.19 + (k - 1) * 0.127
		local curl = 0.25 + 0.5 * (0.5 + 0.5 * math.sin(t * 6.5 + k * 0.8))
		local base = palmCF * CFrame.new(x, 0, -0.29)
		fp.CFrame = base * CFrame.Angles(-curl, x * 0.4, 0) * CFrame.new(0, 0, -0.41)
	end
	h.thumb.CFrame = palmCF * CFrame.new(0.27, -0.03, -0.05) * CFrame.Angles(-0.3, 0.7, 0) * CFrame.new(0, 0, -0.21)
end

-- ---------------------------------------------------------------- ของล้ม (ของประดับที่ไม่ผูกระบบ)
-- ห้ามแตะ: ปี๊บเงิน กระดานชนวน วิทยุ ถาดขนม (ศาล) ไฟฉายตราช้าง (ร้านค้า) สะพานไฟ เชือก แผง
local TOPPLE_SETS = {
	{ "CompendiumBook" },
	{ "WoodenStool" },
	{ "StormLantern", "StormLantern_Glass", "StormLantern_Neon" },
}
type Toppler = { parts: { BasePart }, orig: { CFrame }, base: Vector3, size: Vector3, done: boolean }
local topplers: { Toppler }? = nil

local function findTopplers(): { Toppler }
	local list: { Toppler } = {}
	local env = Workspace:FindFirstChild("MapEnvironment")
	local shack = env and env:FindFirstChild("ShackStructure")
	local imported = shack and shack:FindFirstChild("ImportedShack")
	if not imported then
		return list
	end
	for _, set in ipairs(TOPPLE_SETS) do
		local parts: { BasePart } = {}
		for _, n in ipairs(set) do
			local p = imported:FindFirstChild(n)
			if p and p:IsA("BasePart") then
				table.insert(parts, p)
			end
		end
		if #parts > 0 then
			local main = parts[1]
			local orig = {}
			for i, p in ipairs(parts) do
				orig[i] = p.CFrame
			end
			table.insert(list, {
				parts = parts,
				orig = orig,
				base = main.Position - Vector3.new(0, main.Size.Y / 2, 0),
				size = main.Size,
				done = false,
			})
		end
	end
	return list
end

local function topple(tp: Toppler, push: Vector3)
	tp.done = true
	local dir = Vector3.new(push.X, 0, push.Z)
	dir = if dir.Magnitude > 1e-3 then dir.Unit else Vector3.zAxis
	local axis = Vector3.new(0, 1, 0):Cross(dir).Unit
	local half = math.max(tp.size.X, tp.size.Z) / 2
	local pivot = tp.base + dir * half -- ล้มรอบขอบด้านที่ถูกปัด
	local angle = math.rad(78 + math.random() * 10)
	local start = tick()
	local dur = 0.28
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local a = math.clamp((tick() - start) / dur, 0, 1)
		a = a * a -- เร่งตอนล้ม
		local rot = CFrame.new(pivot) * CFrame.fromAxisAngle(axis, angle * a) * CFrame.new(-pivot)
		for i, p in ipairs(tp.parts) do
			if p.Parent then
				p.CFrame = rot * tp.orig[i]
			end
		end
		if a >= 1 then
			conn:Disconnect()
		end
	end)
	task.delay(dur, function()
		-- (ตัดเสียงของล้มออก ผู้ใช้ 2026-12-13: ล้มเงียบๆ เหลือแค่ภาพ + จอสั่นเบาๆ)
	end)
end

local function restoreTopplers()
	if not topplers then
		return
	end
	for _, tp in ipairs(topplers) do
		for i, p in ipairs(tp.parts) do
			if p.Parent then
				p.CFrame = tp.orig[i]
			end
		end
	end
	topplers = nil
end

-- ---------------------------------------------------------------- แผงสั่น/ยุบ
local rattling = false
local function rattle(dur: number, force: number?)
	local d = door()
	if not d or rattling then
		return
	end
	rattling = true
	local f = force or 1
	local copy = d:Clone()
	for _, ch in ipairs(copy:GetChildren()) do
		if not (ch:IsA("SurfaceAppearance") or ch:IsA("Decal") or ch:IsA("Texture")) then
			ch:Destroy()
		end
	end
	copy.Name = "ShutterRattle_Local"
	copy.Anchored = true
	copy.CanCollide = false
	copy.CanQuery = false
	copy.CanTouch = false
	local base = d.CFrame
	copy.CFrame = base
	copy.Parent = Workspace
	d.LocalTransparencyModifier = 1
	-- แผงยุบเข้ามาช้าๆ เงียบๆ เหมือนมีอะไรกดอยู่ข้างนอก (ผู้ใช้ 2026-12-13: เงียบ + โทนแอบซ่อนแบบกระสือ ไม่แอ็กชัน)
	--   ไม่มีเสียง ไม่สั่นจอ ไม่สั่นกระพือ
	local t0 = tick()
	local seed = math.random() * 50
	local conn = RunService.RenderStepped:Connect(function()
		local t = tick() - t0
		local env = math.sin(math.pi * math.clamp(t / dur, 0, 1))
		local push = (0.1 + 0.05 * math.noise(t * 1.2, seed)) * f -- ยุบเข้าร้าน (+Z) ช้าๆ
		copy.CFrame = base + Vector3.new(0, 0, push * env)
	end)
	task.delay(dur, function()
		conn:Disconnect()
		copy:Destroy()
		if d.Parent then
			d.LocalTransparencyModifier = 0
		end
		rattling = false
	end)
end

-- ---------------------------------------------------------------- รัดเพิง
local function squeezeShack(p: number)
	squeeze = 0.5 + 0.4 * p
	local g = group()
	local center = g and g:GetAttribute("CoilCenter")
	local half = g and g:GetAttribute("CoilHalf")
	local cx = if typeof(center) == "Vector3" then center.X else 0
	local cz = if typeof(center) == "Vector3" then center.Z else 17.5
	local hx = if typeof(half) == "Vector3" then half.X else 17.7
	local hz = if typeof(half) == "Vector3" then half.Z else 12
	-- สังกะสีลั่นที่ผนัง 2 จุดสุ่ม + บุบ
	for _ = 1, 2 do
		local side = math.random(4)
		local wp
		if side == 1 then
			wp = Vector3.new(cx - hx, 6, cz + (math.random() - 0.5) * hz * 1.6)
		elseif side == 2 then
			wp = Vector3.new(cx + hx, 6, cz + (math.random() - 0.5) * hz * 1.6)
		elseif side == 3 then
			wp = Vector3.new(cx + (math.random() - 0.5) * hx * 1.6, 6, cz + hz)
		else
			wp = Vector3.new(cx + (math.random() - 0.5) * hx * 1.6, 7, cz - hz)
		end
		tin(ID.creak, wp, {
			volume = 0.9 + 0.6 * p,
			speed = 0.45 + math.random() * 0.15,
			minD = 10,
			maxD = 80,
			dur = 2.2,
			low = 6,
			high = -12,
		})
		tin(ID.flex, wp, { volume = 0.9 + 0.9 * p, speed = 0.7 + math.random() * 0.2, minD = 10, maxD = 80, dur = 2 })
	end
	-- (ตัดจอสั่น / ฝุ่นร่วง / หลอดไฟเหวี่ยง / แผงกระพือออก ผู้ใช้ 2026-12-13: โทนแอบซ่อนแบบกระสือ ไม่แอ็กชันแบบเสือสมิง)
	--   เหลือแค่ขดค่อยๆ แนบผนังเข้ามา (squeeze) เงียบๆ
end

-- ---------------------------------------------------------------- หัวใจเต้น
local heart: Sound? = nil
local function setHeart(on: boolean)
	if on and not heart then
		local s = Instance.new("Sound")
		s.Name = "MaeNakHeart"
		s.SoundId = ID.heart
		s.Looped = true
		s.Volume = 0
		local g = SoundService:FindFirstChild("SFX")
		if g and g:IsA("SoundGroup") then
			s.SoundGroup = g
		end
		s.Parent = SoundService
		s:Play()
		TweenService:Create(s, TweenInfo.new(2), { Volume = 0.7 }):Play()
		heart = s
	elseif not on and heart then
		local s = heart
		heart = nil
		TweenService:Create(s, TweenInfo.new(2), { Volume = 0 }):Play()
		task.delay(2.1, function()
			s:Destroy()
		end)
	end
end

-- ---------------------------------------------------------------- ไฟเสาหน้าร้านดับวูบ
local function poleDip()
	local env = Workspace:FindFirstChild("MapEnvironment")
	local road = env and env:FindFirstChild("DirtRoad")
	if not road then
		return
	end
	local lights: { Light } = {}
	local neons: { BasePart } = {}
	for _, d in ipairs(road:GetDescendants()) do
		if d:IsA("Light") and d.Enabled then
			table.insert(lights, d)
		elseif d:IsA("BasePart") and d.Name == "NeonLightPart" and d.Material == Enum.Material.Neon then
			table.insert(neons, d)
		end
	end
	-- ไฟร้านติดจริงไหม (เครื่องปั่นไฟ + สะพานไฟ): ต้องเช็กทุกจังหวะ
	--   บั๊กเดิม (ผู้ใช้ 2026-12-13 "สับคัทเอาท์แล้วไฟหน้าร้านไม่ปิด"): สับสะพานไฟระหว่างไฟวูบ -> จังหวะสุดท้ายเปิดไฟคืนบนเครื่องผู้เล่น
	--   ทั้งที่ server ดับแล้ว (server ค่าไม่เปลี่ยนอีก = ไม่ส่งค่ามาทับ ไฟติดค้างบนเครื่องนั้น)
	local function lit(): boolean
		return ReplicatedStorage:GetAttribute("PowerOn") ~= false
			and ReplicatedStorage:GetAttribute("BreakerOn") ~= false
	end
	if not lit() then
		return
	end
	local function set(on: boolean)
		on = on and lit()
		for _, l in ipairs(lights) do
			l.Enabled = on
		end
		for _, n in ipairs(neons) do
			n.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end
	end
	task.spawn(function()
		set(false)
		task.wait(0.12)
		set(true)
		task.wait(0.08)
		set(false)
		task.wait(1.6)
		set(true) -- ไฟถูกดับระหว่างนี้ = คงดับไว้ (set เช็ก lit ให้)
	end)
end

-- ---------------------------------------------------------------- แขนใกล้ตัว: ขอบจอมืด ภาพหม่น เสียงรอบตัวอื้อ (เครื่องผู้เล่นเท่านั้น)
-- ผู้ใช้ 2026-12-13 เลือกไอเดียนี้: ยิ่งแขนในร้าน (รวมมือที่เอื้อมมา) ใกล้หัวเรา ยิ่งกดดัน + ช่วยบอกระยะในความมืด
--   ไม่นับขดรอบเพิงนอกผนัง (คนชิดผนังหลังจะมืดตลอด) · ไม่ใช้สีแดง (กฎข้อ 0: ไม่ทำเอฟเฟกต์แดงเพิ่ม)
local CLOSE_FAR, CLOSE_NEAR = 5.5, 1.5
local closeK = 0
local closeBlockUntil = 0 -- โดนจับ: ปิดเอฟเฟกต์ไว้ช่วงจอผีหลอก
type CloseFx = { cc: ColorCorrectionEffect, gui: ScreenGui, frames: { Frame }, eqs: { EqualizerSoundEffect } }
local closeFx: CloseFx? = nil
local function closeEnsure(): CloseFx
	local cur = closeFx
	if cur then
		return cur
	end
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "MaeNakClose"
	cc.Parent = Lighting
	local gui = Instance.new("ScreenGui")
	gui.Name = "MaeNakClose"
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.ResetOnSpawn = false
	gui.DisplayOrder = -5 -- ใต้ HUD ทุกตัว
	local frames = {}
	-- ขอบจอ 4 ด้าน: ดำทึบที่ขอบ จางหายเข้ากลางจอ
	local spec = {
		{ UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.32), Vector2.new(0, 0), 90 },
		{ UDim2.fromScale(0, 1), UDim2.fromScale(1, 0.32), Vector2.new(0, 1), 270 },
		{ UDim2.fromScale(0, 0), UDim2.fromScale(0.26, 1), Vector2.new(0, 0), 0 },
		{ UDim2.fromScale(1, 0), UDim2.fromScale(0.26, 1), Vector2.new(1, 0), 180 },
	}
	for _, sp in ipairs(spec) do
		local f = Instance.new("Frame")
		f.Position, f.Size, f.AnchorPoint = sp[1], sp[2], sp[3]
		f.BackgroundColor3 = Color3.new(0, 0, 0)
		f.BackgroundTransparency = 1
		f.BorderSizePixel = 0
		local gr = Instance.new("UIGradient")
		gr.Rotation = sp[4]
		gr.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.45, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		})
		gr.Parent = f
		f.Parent = gui
		table.insert(frames, f)
	end
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local eqs = {}
	for _, n in ipairs({ "SFX", "Ambience" }) do
		local sg = SoundService:FindFirstChild(n)
		if sg and sg:IsA("SoundGroup") then
			local eq = Instance.new("EqualizerSoundEffect")
			eq.Name = "MaeNakMuffle"
			eq.LowGain, eq.MidGain, eq.HighGain = 0, 0, 0
			eq.Priority = 11
			eq.Parent = sg
			table.insert(eqs, eq)
		end
	end
	cur = { cc = cc, gui = gui, frames = frames, eqs = eqs }
	closeFx = cur
	return cur
end
local function closeClear()
	local cur = closeFx
	closeFx = nil
	closeK = 0
	if cur then
		cur.cc:Destroy()
		cur.gui:Destroy()
		for _, eq in ipairs(cur.eqs) do
			eq:Destroy()
		end
	end
end
RunService.RenderStepped:Connect(function(dt: number)
	local a = math.clamp((CLOSE_FAR - nearD) / (CLOSE_FAR - CLOSE_NEAR), 0, 1)
	local want = if os.clock() < closeBlockUntil then 0 else a * a * (3 - 2 * a)
	local rate = if want > closeK then 4 else 1.5
	closeK += math.clamp(want - closeK, -rate * dt, rate * dt)
	if closeK <= 0.002 then
		if closeFx then
			closeClear()
		end
		return
	end
	local k = closeK
	local cur = closeEnsure()
	cur.cc.Brightness = -0.12 * k
	cur.cc.Contrast = 0.15 * k
	cur.cc.Saturation = -0.55 * k
	cur.cc.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(205, 220, 255), k)
	for _, f in ipairs(cur.frames) do
		f.BackgroundTransparency = 1 - 0.92 * k
	end
	for _, eq in ipairs(cur.eqs) do
		eq.MidGain = -8 * k
		eq.HighGain = -24 * k
	end
end)

-- ---------------------------------------------------------------- Remote
fxRemote.OnClientEvent:Connect(function(kind: string, a: any, b: any)
	if type(kind) ~= "string" or string.sub(kind, 1, 3) ~= "nk_" then
		return
	end
	if kind == "nk_omen" then
		poleDip()
		if typeof(a) == "Vector3" then
			play(BABY_CRY, a, { volume = 0.5, minD = 20, maxD = 220, dur = 6, high = -6 })
		end
	elseif kind == "nk_rattle" then
		rattle(if type(a) == "number" then a else 2.4)
	elseif kind == "nk_scrape" then
		if typeof(a) == "Vector3" then
			startScrape(a) -- ขูดต่อเนื่องตามมือจนแขนลอดเข้าร้าน (ดูใน RenderStepped)
		end
	elseif kind == "nk_squeeze" then
		squeezeShack(if type(a) == "number" then a else 0.6)
	elseif kind == "nk_heart" then
		-- (เอาเสียงหัวใจออก ผู้ใช้ 2026-12-13: server ไม่ส่งแล้ว เหลือไว้ปิดเสียงที่ค้าง)
		setHeart(false)
	elseif kind == "nk_lunge" then
		if typeof(a) == "Vector3" then
			tin(ID.scrape, a, { volume = 1.5, speed = 1.5, maxD = 50, dur = 0.8 })
			play(ID.breath, a, { volume = 1.2, speed = 0.7, maxD = 40, dur = 1 })
		end
	elseif kind == "nk_whisper" then
		if typeof(a) == "Vector3" then
			SoundBank.PlayAtPosition("Ghost_Tani", a, 45, 4) -- เสียงกระซิบ (Passenger_Whisper)
			task.delay(1.9, function()
				play(ID.knock, a, { volume = 0.55, speed = 1.3, maxD = 40, dur = 1, low = 3, high = -10 })
			end)
			task.delay(2.6, function()
				play(ID.knock, a, { volume = 0.45, speed = 1.25, maxD = 40, dur = 1, low = 3, high = -10 })
			end)
		end
	elseif kind == "nk_caught" then
		setHeart(false)
		stopScrape(0.4)
		closeClear() -- จอผีหลอกต้องเห็นชัด
		closeBlockUntil = os.clock() + 6
		local g = group()
		local tip = g and g:GetAttribute("ArmTip")
		if typeof(tip) == "Vector3" then
			tin(ID.scrape, tip, { volume = 1.8, speed = 1.4, maxD = 60, dur = 1 })
		end
	elseif kind == "nk_end" then
		setHeart(false)
		stopScrape(0.4)
		closeClear()
		clearArm()
		-- ของที่ล้มค้างไว้ทั้งคืน (ผู้ใช้ 2026-12-14: "ของที่ล้ม พอไปมันกลับมาตั้ง") คืนที่เดิมตอนเริ่มคืนใหม่ (GameState ข้างล่าง)
	end
end)

-- คืนใหม่ / เริ่มเกมใหม่: ตั้งของที่แม่นาคปัดล้มกลับที่เดิม
local gameState = remotes:WaitForChild("GameState", 30)
if gameState and gameState:IsA("RemoteEvent") then
	gameState.OnClientEvent:Connect(function(state: any)
		if state == "Waiting" or state == "Playing" then
			restoreTopplers()
		end
	end)
end

-- ---------------------------------------------------------------- ทุกเฟรม
RunService.RenderStepped:Connect(function(dt: number)
	squeeze = math.max(0, squeeze - dt * 0.45) -- คลายช้าๆ (รัดเงียบๆ ไม่ดีดกลับ)
	nearD = math.huge
	-- เสียงขูด: แขนลอดเข้าร้านแล้ว (หรือกลุ่มหาย/นานเกิน) = เงียบ · ระหว่างขูดเร็ว-ช้าไม่เท่ากันเหมือนเล็บลากจริง
	local snd = scrapeSnd
	if snd then
		local g0 = group()
		local m0 = if g0 then g0:GetAttribute("ArmMode") else nil
		if not g0 or (m0 ~= nil and m0 ~= "off" and m0 ~= "coil") or os.clock() - scrapeT0 > 25 then
			stopScrape(1.2)
		else
			local tt = os.clock()
			snd.PlaybackSpeed = 0.72 + 0.1 * math.noise(tt * 0.8, 3.1) + 0.04 * math.sin(tt * 2.3)
		end
	end
	local g = group()
	if not g or g:GetAttribute("ArmActive") ~= true then
		if arm then
			clearArm()
		end
		return
	end
	local mode = g:GetAttribute("ArmMode") or "off"
	-- ระยะหัวงูตามขดในร้าน: เกลี่ยให้ลื่น
	local target = g:GetAttribute("ArmS")
	if mode == "fill" or mode == "hold" or mode == "out" or mode == "yank" then
		target = if type(target) == "number" then target else 0
		local k = 1 - math.exp(-(if mode == "yank" or mode == "out" then 20 else 10) * dt)
		shownS += (target - shownS) * k
	else
		shownS = 0
	end
	-- มือตามล่า: เกลี่ยตำแหน่งจาก server · เอื้อมออก ~1.8 วิ หดกลับ ~0.6 วิ
	local htA = g:GetAttribute("HuntTip")
	if mode == "hold" and typeof(htA) == "Vector3" then
		local cur = huntShown
		huntShown = if cur then cur:Lerp(htA, 1 - math.exp(-8 * dt)) else htA
		reachK = math.min(1, reachK + dt / 1.8)
	else
		reachK = math.max(0, reachK - dt / 0.6)
		if reachK <= 0 then
			huntShown = nil
		end
	end
	local t = tick()
	local pts = armPoints(g, mode)
	if not pts or #pts < 2 then
		return
	end
	drawChain(pts, t)
	-- ระยะแขนในร้านถึงหัวเรา (ขอบจอมืด/เสียงอื้อ)
	local ch = Players.LocalPlayer.Character
	local hd = ch and (ch:FindFirstChild("Head") or ch:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if hd and insideFrom > 0 and insideFrom < #pts then
		local me = hd.Position
		local best = math.huge
		for i = insideFrom, #pts - 1 do
			local a, b = pts[i], pts[i + 1]
			local ab = b - a
			local l2 = ab:Dot(ab)
			local u = if l2 > 1e-6 then math.clamp((me - a):Dot(ab) / l2, 0, 1) else 0
			local d = (a + ab * u - me).Magnitude
			if d < best then
				best = d
			end
		end
		nearD = best
	end
	-- เสียงขูดตามมือที่กำลังพันรอบเพิง
	local sa = scrapeAtt
	if sa and mode == "coil" then
		sa.WorldPosition = pts[#pts]
	end
	-- ปัดของล้ม
	local st = if shownS > 0.05 then pts[#pts] else nil
	if st and mode == "fill" then
		if not topplers then
			topplers = findTopplers()
		end
		for _, tp in ipairs(topplers :: { Toppler }) do
			if not tp.done then
				local top = tp.base.Y + tp.size.Y
				local dxz = (Vector2.new(st.X, st.Z) - Vector2.new(tp.base.X, tp.base.Z)).Magnitude
				if dxz < math.max(tp.size.X, tp.size.Z) / 2 + 0.6 and st.Y < top + 1.2 then
					topple(tp, tp.base - st)
				end
			end
		end
	end
end)
