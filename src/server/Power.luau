--!strict
-- Power.luau (ModuleScript ฝั่ง Server)
-- ไฟร้านดับ -> ต้องเดินไปสตาร์ทเครื่องปั่นไฟ (Workspace.Generator หลังดงกล้วย) ไฟถึงกลับมา
--   สตาร์ท = มินิเกม: กดปุ่มที่เครื่องแล้วยืนอยู่ใกล้ๆ วงจังหวะเด้งขึ้นมาทีละรอบ ต้องกด (Space / แตะ) ตอนเข็มอยู่ในช่อง
--     ส่วนแดง = บูสต์ (แถบขึ้นเยอะ GainGreat) / ช่องขาว = ขึ้นนิดเดียว (GainGood) / แถบเต็ม = เครื่องติด
--     ระหว่างรอวงรอบถัดไป แถบค่อยๆ ขึ้นเองทีละนิด (GainPerSecond ต่อคนที่ยืนซ่อม)
--     พลาด (นอกช่อง หรือไม่กด) = โดนไฟช็อต: กระเด็นออกจากเครื่อง ชาไปครู่หนึ่ง มินิเกมปิด
--       ต้องเดินกลับไปกดปุ่มที่เครื่องใหม่ (ความคืบหน้าที่ทำไว้ยังอยู่) กดซ้ำได้หลังพ้น ShockCooldown
--   (หน้าจอมินิเกม: client/GeneratorMinigame.client.luau)  ช่วยกันซ่อมได้หลายคน ความคืบหน้ารวมกัน
-- สถานะไฟ: ReplicatedStorage attribute "PowerOn" (client ใช้ปิดแมลงเม่า / เสียง ฯลฯ ได้)
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")

local SoundBank = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SoundBank"))

local Power = {}

Power.Config = {
	GainGreat = 0.35, -- โดนส่วนแดง: แถบขึ้นเท่านี้ (3 ครั้งเครื่องติด)
	GainGood = 0.07, -- โดนช่องขาว: ขึ้นนิดเดียว
	GainPerSecond = 0.012, -- ยืนซ่อมอยู่เฉยๆ: แถบขึ้นเองวินาทีละเท่านี้ (ต่อคน; คนเดียวไม่กดเลย ~80 วินาที)
	ShockStun = 1.4, -- โดนไฟช็อต: เดินไม่ได้กี่วินาที
	ShockCooldown = 2.5, -- โดนไฟช็อตแล้ว กดปุ่มที่เครื่องใหม่ได้หลังจากนี้ (วินาที)
	Range = 8, -- ต้องยืนห่างเครื่องไม่เกินนี้ (studs) ระหว่างซ่อม
	CutEvery = { 420, 660 }, -- ไฟดับเองหลังไฟติดมาแล้วนานเท่านี้ (วินาที, สุ่ม) ตอนร้านเปิด (เดิม 240-480 ถี่เกิน ผู้ใช้ 2026-11-05)
}

local remotes = ReplicatedStorage:FindFirstChild("Remotes") or Instance.new("Folder")
remotes.Name = "Remotes"
remotes.Parent = ReplicatedStorage
local GenRemote = remotes:FindFirstChild("Generator") or Instance.new("RemoteEvent")
GenRemote.Name = "Generator"
GenRemote.Parent = remotes

local powerOn = true
local progress = 0
local sessions: { [Player]: boolean } = {}
local shockedUntil: { [Player]: number } = {}
local saved: { { inst: Instance, prop: string, value: any } } = {}
local runSound: Sound? = nil
local prompt: ProximityPrompt? = nil
-- คืนที่ชุดผีมีแค่ผีโพงตัวเดียว (เล่นคนเดียว): ไฟดับครั้งแรกของคืนเป็นผีโพง 100% (ล้างตอนเปิดร้านคืนใหม่)
local phiPhongGuaranteedDone = false

ReplicatedStorage:SetAttribute("PowerOn", true)
ReplicatedStorage:SetAttribute("PowerOutPattern", nil)

local function generator(): Model?
	return Workspace:FindFirstChild("Generator") :: Model?
end

local function genPart(): BasePart?
	local g = generator()
	if not g then
		return nil
	end
	return (g:FindFirstChild("Generator") or g:FindFirstChild("GeneratorBody") or g.PrimaryPart or g:FindFirstChildWhichIsA("BasePart", true)) :: BasePart?
end

-- ไฟของร้าน: หลอดนีออนเสาหน้าร้าน หลอดในเพิง หลอดไส้ห้อย ตะเกียง (ไฟดับ = มืดสนิท ต้องใช้ไฟฉาย)
-- Filament = ไส้หลอดของหลอดไส้ห้อย v2 (MapBuilder.SwapHangingBulbV2: กระเปาะแก้วชื่อ Bulb)
local LIGHT_PARTS = { NeonLightPart = true, ShackLight_Neon = true, ShackLightBulb = true, Bulb = true, Filament = true, StormLantern_Neon = true }
-- ไฟดับ: ฟ้าแทบไม่ให้แสงเลย (PrayerController ยังปรับ ExposureCompensation ตอนพนมมือ "ตาทิพย์" เห็นในความมืดได้
-- แต่ผีจะมาหามากขึ้น: CoreLoop.prayerSummonLoop)
local DARK = { Ambient = Color3.fromRGB(0, 0, 0), OutdoorAmbient = Color3.fromRGB(3, 3, 5), Brightness = 0 }
local function shopLights(): { BasePart }
	local out = {}
	local env = Workspace:FindFirstChild("MapEnvironment")
	if env then
		for _, d in ipairs(env:GetDescendants()) do
			if d:IsA("BasePart") and LIGHT_PARTS[d.Name] then
				table.insert(out, d)
			end
		end
	end
	return out
end

local function setNeon(on: boolean)
	local g = generator()
	local n = g and g:FindFirstChild("Generator_Neon") :: BasePart?
	if n then
		n.Color = if on then Color3.fromRGB(80, 255, 110) else Color3.fromRGB(255, 60, 40)
	end
end

function Power.IsOn(): boolean
	return powerOn
end

-- เสียงไฟดับ = อีกหนึ่งจังหวะตกใจ (ผู้ใช้ 2026-11-08): คัตเอาต์ตัดทุ้มๆ + ไฟช็อต ดังพร้อมกัน
--   Sound อยู่ใน Folder ใต้ Workspace (ไม่ใช่ใน Part) = เสียง 2D ทุกคนได้ยินดังเท่ากันทั้งแมพ
--   สร้างไว้ล่วงหน้าให้โหลดเสร็จก่อน (สร้างตอนไฟดับ = ต้องรอโหลด เสียงมาช้ากว่าไฟดับ)
local cutFx: { Sound } = {}
local function cutSounds(): { Sound }
	if #cutFx > 0 and cutFx[1].Parent then
		return cutFx
	end
	table.clear(cutFx)
	local folder = Workspace:FindFirstChild("PowerCutFX") or Instance.new("Folder")
	folder.Name = "PowerCutFX"
	folder.Parent = Workspace
	folder:ClearAllChildren()
	-- (เอาเสียงเครื่องสะดุด GeneratorBackfire ออกแล้ว: เป็นเสียงท่อมอไซค์ ฟังเหมือนบิดเบิ้ล ผู้ใช้ 2026-11-08)
	-- ⚠️ Folder ในไฟล์ place / รอบก่อนอาจมี Cut_GeneratorBackfire ค้าง: ลบทิ้งด้านล่าง
	for _, spec in ipairs({ { "PowerOffClunk", 2.0 }, { "GeneratorShock", 0.35 } }) do
		local s = SoundBank.CreateSound(spec[1] :: string, folder)
		if s then
			s.Name = "Cut_" .. (spec[1] :: string)
			s.Volume = spec[2] :: number
			table.insert(cutFx, s)
		end
	end
	return cutFx
end
task.defer(cutSounds)

-- สะพานไฟในเพิง (InteractiveProps.CutoutSwitch): สับลง = ไฟร้านดับทั้งหมด สับขึ้น = ไฟกลับมา (ถ้าเครื่องปั่นไฟเดินอยู่)
--   ไม่เกี่ยวกับไฟดับ (เครื่องปั่นไฟ): ใช้หลบผีใหญ่ (server/BigEvents) ReplicatedStorage attribute "BreakerOn"
local breakerOn = true
local dark = false
ReplicatedStorage:SetAttribute("BreakerOn", true)

-- ไฟร้านติดอยู่จริง (เครื่องปั่นไฟเดิน + สะพานไฟสับขึ้น)
function Power.LightsOn(): boolean
	return powerOn and breakerOn
end

-- มืด: เก็บค่าเดิมของ Lighting และหลอดไฟไว้ แล้วดับ / สว่าง: คืนค่าที่เก็บไว้
local function setDark(on: boolean)
	if on == dark then
		return
	end
	dark = on
	if not on then
		for _, s in ipairs(saved) do
			local inst: any = s.inst
			if inst.Parent then
				inst[s.prop] = s.value
			end
		end
		table.clear(saved)
		return
	end
	table.clear(saved)
	local L: any = Lighting
	for prop, v in pairs(DARK) do
		table.insert(saved, { inst = Lighting, prop = prop, value = L[prop] })
		L[prop] = v
	end
	for _, part in ipairs(shopLights()) do
		table.insert(saved, { inst = part, prop = "Material", value = part.Material })
		table.insert(saved, { inst = part, prop = "Color", value = part.Color })
		part.Material = Enum.Material.SmoothPlastic
		part.Color = Color3.fromRGB(60, 58, 50)
		for _, l in ipairs(part:GetDescendants()) do
			if l:IsA("Light") then
				table.insert(saved, { inst = l, prop = "Enabled", value = l.Enabled })
				l.Enabled = false
			end
		end
	end
end

-- silent = ไม่มีเสียงคัตเอาต์ตัด (ตอนเริ่มคืน: ไฟดับรอสตาร์ทเครื่องอยู่แล้ว ไม่ให้ได้ยินเสียงกระแทกตอนโหลดเข้าเกม)
-- forcedPattern = "Scarecrow" | "PhiPhong" | "Punish" (ไม่ใส่ = สุ่ม 50-50 ระหว่างหุ่นไล่กา+ทุ่งห่อศพ กับ ผีโพง)
function Power.Cut(silent: boolean?, forcedPattern: string?)
	if not powerOn then
		return
	end
	local pattern: string? = nil
	if not silent then
		if forcedPattern == "Scarecrow" or forcedPattern == "PhiPhong" or forcedPattern == "Punish" then
			pattern = forcedPattern
		elseif #CollectionService:GetTagged("Kongkoi") > 0 then
			pattern = "Scarecrow" -- กันเกิดชนกับกองกอยที่อยู่ในฉากอยู่แล้ว
		else
			-- เช็ก NightCast ประจำคืน (ห้องมือใหม่หรือคืนที่ไม่มีผีโพงในชุดประจำคืน -> ใช้แพทเทิร์นหุ่นไล่กา)
			local cast = ReplicatedStorage:GetAttribute("NightCast")
			local allowPhiPhong = type(cast) ~= "string" or string.find("," .. cast .. ",", ",PhiPhong,", 1, true) ~= nil
			if cast == "PhiPhong" and not phiPhongGuaranteedDone then
				-- ผีพิเศษคืนนี้มีแค่ผีโพง (ปกติไฟดับคืนละ 1–2 ครั้ง × 50% = บางคืนไม่เจอผีพิเศษเลย) -> ครั้งแรกให้เป็นผีโพงแน่นอน (2026-12-16)
				phiPhongGuaranteedDone = true
				pattern = "PhiPhong"
			else
				pattern = if allowPhiPhong and math.random() < 0.5 then "PhiPhong" else "Scarecrow"
			end
		end
	end
	powerOn = false
	progress = 0
	ReplicatedStorage:SetAttribute("PowerOutPattern", pattern)
	ReplicatedStorage:SetAttribute("PowerOn", false)
	if runSound then
		runSound:Stop()
	end
	if silent then
		setDark(true)
		setNeon(false)
	else
		-- เสียงดังก่อน แล้วไฟดับตามใน 0.08 วิ (ชดเชยเวลาที่เสียงเริ่มเล่นช้ากว่าแสงเปลี่ยน = รู้สึกพร้อมกันพอดี)
		for _, s in ipairs(cutSounds()) do
			s.TimePosition = 0
			s:Play()
		end
		task.delay(0.08, function()
			if not powerOn then
				setDark(true)
				setNeon(false)
			end
		end)
	end
	if prompt then
		prompt.Enabled = true
	end
	print("⚡ ไฟร้านดับ! ต้องไปสตาร์ทเครื่องปั่นไฟ" .. (if pattern then " (แพทเทิร์น: " .. pattern .. ")" else ""))
end

-- ตัดไฟลงโทษ (เช่น เปิดไฟร้านใส่ผีโพง): ดับไฟกลับ ลดแถบซ่อมเหลือ keepProgress (ค่าเริ่มต้น 50%) และไม่สุ่มแพทเทิร์นไฟดับใหม่
function Power.PunishCut(keepProgress: number?)
	powerOn = false
	progress = math.clamp(keepProgress or 0.5, 0, 0.95)
	ReplicatedStorage:SetAttribute("PowerOutPattern", "Punish")
	ReplicatedStorage:SetAttribute("PowerOn", false)
	if runSound then
		runSound:Stop()
	end
	GenRemote:FireAllClients("close")
	table.clear(sessions)
	for _, s in ipairs(cutSounds()) do
		s.TimePosition = 0
		s:Play()
	end
	setDark(true)
	setNeon(false)
	if prompt then
		prompt.Enabled = true
	end
	print(("⚡ ไฟร้านถูกตัดลงโทษ! แถบเครื่องปั่นไฟเหลือ %d%%"):format(math.floor(progress * 100 + 0.5)))
end

-- เสียงเครื่องปั่นไฟเดิน: เปิดตั้งแต่เริ่มเกม (ไฟติดอยู่ = เครื่องเดินอยู่) และตอนสตาร์ทติดหลังไฟดับ
-- (เดิมสร้างเสียงตอนสตาร์ทติดเท่านั้น: เริ่มเกมมาเครื่องเงียบ จนกว่าไฟจะดับแล้วซ่อมครั้งแรก)
local function startRunSound()
	local gp = genPart()
	if not gp then
		return
	end
	if not runSound then
		-- (ผู้ใช้ 2026-11-15: เสียงเครื่องกลบจิ้งหรีดหมด ลางผีใหญ่ = จิ้งหรีดเงียบ เลยฟังไม่ออก)
		--   ได้ยินไกลแค่ 45 (เดิม 70) + ตัดเสียงกลาง/แหลมทิ้งเหลือแต่หึ่งทุ้มๆ: จิ้งหรีดเสียงแหลม ไม่ชนกันแล้ว
		--   (WarmEQ ของ SoundBank ตัดแหลมได้สุดแค่ -10 จึงซ้อนอีกตัว)
		runSound = SoundBank.CreateSound("GeneratorRun", gp, 45)
		if runSound then
			local eq = Instance.new("EqualizerSoundEffect")
			eq.Name = "LeaveRoomForCrickets"
			eq.LowGain = 0
			eq.MidGain = -12
			eq.HighGain = -30
			eq.Priority = 1
			eq.Parent = runSound
		end
	end
	if runSound and not runSound.IsPlaying then
		runSound:Play()
	end
end

function Power.Restore()
	if powerOn then
		return
	end
	powerOn = true
	ReplicatedStorage:SetAttribute("PowerOutPattern", nil)
	ReplicatedStorage:SetAttribute("PowerOn", true)
	setDark(not breakerOn)
	setNeon(true)
	startRunSound()
	if prompt then
		prompt.Enabled = false
	end
	for p in pairs(sessions) do
		GenRemote:FireClient(p, "done")
	end
	table.clear(sessions)
	print("⚡ เครื่องปั่นไฟติดแล้ว ไฟกลับมา")
end

local function stopSession(p: Player)
	if sessions[p] then
		sessions[p] = nil
		GenRemote:FireClient(p, "close")
	end
end

-- กดพลาด = ไฟช็อต: เสียงไฟแตก + เครื่องสะดุด ประกายไฟที่เครื่อง ปิดมินิเกมของคนนั้น ชาเดินไม่ได้ครู่หนึ่ง
-- (กระเด็นถอยหลัง + จอแวบ/สั่น ทำฝั่ง client: ตัวผู้เล่นเป็นของเครื่องเขา เซิร์ฟเวอร์ผลักตัวไม่ได้)
local function sparks(gp: BasePart)
	local a = Instance.new("Attachment")
	a.Position = Vector3.new(0, gp.Size.Y / 2, 0)
	a.Parent = gp
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(Color3.fromRGB(200, 230, 255), Color3.fromRGB(120, 170, 255))
	e.LightEmission = 1
	e.Size = NumberSequence.new(0.18, 0)
	e.Lifetime = NumberRange.new(0.15, 0.4)
	e.Speed = NumberRange.new(10, 22)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rate = 0
	e.Parent = a
	local l = Instance.new("PointLight")
	l.Color = Color3.fromRGB(170, 210, 255)
	l.Brightness = 6
	l.Range = 14
	l.Parent = a
	e:Emit(40)
	task.delay(0.15, function()
		l.Enabled = false
	end)
	task.delay(1, function()
		a:Destroy()
	end)
end

local function shock(p: Player, gp: BasePart?)
	if gp then
		SoundBank.PlayAtPosition("GeneratorShock", gp.Position, 120, 2)
		SoundBank.PlayAtPosition("GeneratorBackfire", gp.Position, 140, 2)
		sparks(gp)
	end
	sessions[p] = nil
	shockedUntil[p] = os.clock() + Power.Config.ShockCooldown
	GenRemote:FireClient(p, "shock", if gp then gp.Position else nil)
	local char = p.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hum and hum.Health > 0 and not (root and root.Anchored) then
		local okP, Prayer = pcall(function()
			return require(script.Parent:WaitForChild("Prayer")) :: any
		end)
		if okP and Prayer and Prayer.Stop then
			Prayer.Stop(p)
		end
		p:SetAttribute("MoveLocked", true)
		hum.WalkSpeed = 0
		task.delay(Power.Config.ShockStun, function()
			if not p.Parent then
				return
			end
			p:SetAttribute("MoveLocked", false)
			local c = p.Character
			local h = c and c:FindFirstChildOfClass("Humanoid")
			local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
			if h and h.Health > 0 and not (r and r.Anchored) and h.WalkSpeed == 0 then
				h.WalkSpeed = require(ReplicatedStorage.Shared.RobuxShop).WalkSpeed(p)
			end
		end)
	end
end

local function near(p: Player): boolean
	local gp = genPart()
	local char = p.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	return gp ~= nil and root ~= nil and (root.Position - gp.Position).Magnitude <= Power.Config.Range + gp.Size.Magnitude / 2
end

GenRemote.OnServerEvent:Connect(function(p: Player, what: any)
	if not sessions[p] or powerOn then
		return
	end
	local gp = genPart()
	if what == "great" or what == "good" then
		local gain = if what == "great" then Power.Config.GainGreat else Power.Config.GainGood
		progress = math.min(1, progress + gain + 1e-6)
		for q in pairs(sessions) do
			GenRemote:FireClient(q, "progress", progress)
		end
		if progress >= 1 then
			Power.Restore()
		end
	elseif what == "miss" then
		shock(p, gp)
	elseif what == "leave" then
		stopSession(p)
	end
end)

local breakerPrompt: ProximityPrompt? = nil
local leverRest: CFrame? = nil
local function breakerParts(): (BasePart?, BasePart?)
	local props = Workspace:FindFirstChild("InteractiveProps")
	local sw = props and props:FindFirstChild("CutoutSwitch") :: BasePart?
	return sw, sw and sw:FindFirstChild("CutoutSwitch_Lever") :: BasePart?
end

function Power.BreakerOn(): boolean
	return breakerOn
end

function Power.SetBreaker(on: boolean, silent: boolean?)
	if on == breakerOn then
		return
	end
	breakerOn = on
	ReplicatedStorage:SetAttribute("BreakerOn", on)
	setDark(not (powerOn and breakerOn))
	local sw, lever = breakerParts()
	if lever and leverRest then
		-- คันโยกพับลงเมื่อสับลง
		lever.CFrame = if on then leverRest else leverRest * CFrame.Angles(math.rad(-70), 0, 0)
	end
	if sw and not silent then
		-- สับคัตเอาต์เอง (กดบ่อย): เบากว่าเสียงไฟดับจริง (preset ดัง 2.2 ไว้สำหรับไฟดับ)
		local s = SoundBank.PlayAtPosition("PowerOffClunk", sw.Position, 90, 2)
		if s then
			s.Volume *= 0.4
		end
	end
	if breakerPrompt then
		breakerPrompt:SetAttribute("LightsOff", not on)
	end
end

-- calm (ไม่บังคับ): คืน true = ถึงเวลาแล้วแต่ยังไม่ให้ดับ (ช่วงพักหายใจหลังโดนหนัก / ผีใหญ่) รอจนพ้นแล้วค่อยดับ
function Power.Start(active: () -> boolean, calm: (() -> boolean)?)
	local sw, lever = breakerParts()
	if lever then
		leverRest = lever.CFrame
	end
	if sw then
		local bp = Instance.new("ProximityPrompt")
		bp.Name = "BreakerPrompt"
		bp.ActionText = "Lights Off"
		bp.ObjectText = "Breaker Switch"
		bp.KeyboardKeyCode = Enum.KeyCode.E
		bp.HoldDuration = 0.15
		bp.MaxActivationDistance = 8
		bp.RequiresLineOfSight = false
		bp.Parent = sw
		breakerPrompt = bp
		bp.Triggered:Connect(function()
			Power.SetBreaker(not breakerOn)
		end)
	else
		warn("[Power] ไม่เจอ InteractiveProps.CutoutSwitch")
	end
	local gp = genPart()
	if powerOn then
		startRunSound() -- เริ่มเกมไฟติดอยู่: ได้ยินเครื่องเดินตั้งแต่แรก
	end
	if gp then
		local pr = Instance.new("ProximityPrompt")
		pr.Name = "StartGeneratorPrompt"
		pr.ActionText = "Start Generator"
		pr.ObjectText = "Generator"
		pr.HoldDuration = 0.3
		pr.MaxActivationDistance = 9
		pr.RequiresLineOfSight = false
		pr:SetAttribute("NeedsFacing", true)
		pr:SetAttribute("Range", 9)
		pr.Enabled = false
		pr.Parent = gp
		prompt = pr
		pr.Triggered:Connect(function(p: Player)
			if powerOn or sessions[p] or os.clock() < (shockedUntil[p] or 0) then
				return
			end
			sessions[p] = true
			SoundBank.PlayAtPosition("GeneratorPull", gp.Position, 80, 2)
			GenRemote:FireClient(p, "open", progress)
		end)
	else
		warn("[Power] ไม่เจอ Workspace.Generator")
	end
	-- เดินออกห่างเครื่อง = เลิกซ่อม (ความคืบหน้าที่ทำไว้ยังอยู่)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		if powerOn then
			return
		end
		acc += dt
		if acc < 0.25 then
			return
		end
		local step = acc
		acc = 0
		local working = 0
		for p in pairs(sessions) do
			if not (p.Parent and near(p)) then
				stopSession(p)
			else
				working += 1
			end
		end
		-- ยืนซ่อมอยู่ (ระหว่างรอวงจังหวะรอบถัดไป): แถบค่อยๆ ขึ้นเองทีละนิด คนช่วยกันหลายคนขึ้นเร็วขึ้น
		if working > 0 then
			progress = math.min(1, progress + Power.Config.GainPerSecond * working * step)
			for q in pairs(sessions) do
				GenRemote:FireClient(q, "progress", progress)
			end
			if progress >= 1 then
				Power.Restore()
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		sessions[p] = nil
		shockedUntil[p] = nil
	end)
	remotes:GetAttributeChangedSignal("ShopOpen"):Connect(function()
		if remotes:GetAttribute("ShopOpen") == true then
			phiPhongGuaranteedDone = false
		end
	end)
	-- ไฟดับเองเป็นระยะตอนร้านเปิด: เริ่มนับเมื่อไฟติดและร้านเปิดเท่านั้น ระหว่างนับถ้าไฟดับหรือร้านปิด ให้นับใหม่
	-- (เดิมนับตั้งแต่เปิด server และไม่รีเซ็ต ไฟเลยดับซ้ำได้ทันทีหลังเพิ่งซ่อมเสร็จ)
	task.spawn(function()
		while true do
			while not (powerOn and active()) do
				task.wait(1)
			end
			local Diff = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Difficulty"))
			local c = Diff.Get(ReplicatedStorage:GetAttribute("NightMode") :: string?).powerCutEvery or Power.Config.CutEvery
			local duration = math.random(c[1], c[2])
			local t0 = os.clock()
			while os.clock() - t0 < duration and powerOn and active() do
				task.wait(1)
			end
			while calm and calm() and powerOn and active() do
				task.wait(1)
			end
			if powerOn and active() then
				Power.Cut()
			end
		end
	end)
end

return Power
