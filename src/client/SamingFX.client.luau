--!nonstrict
-- SamingFX.client.luau — ผีใหญ่เสือสมิง (server/SamingEvent) ฝั่งผู้เล่น  ** ต้นแบบ 2026-12-07 · ฉากจัดตายตัว **
--   ทุกคนเจอเหมือนกันทุกรอบ (ผู้ใช้ 2026-12-07: ไม่ตามตัวผู้เล่น) · Remotes.BigFX:
--     sm_warn      คำรามก้องทุ่ง + หมาเงียบกลางเสียงเห่า (เสียงประจำตัว: ได้ยินแล้วรู้ว่าตัวนี้มา)
--     sm_roar      คำรามไกล/ใกล้ (pos, ความดัง)
--     sm_sniff / sm_growl   เสียงดม / ครางต่ำ ที่จุดนั้น
--     sm_eyes      ตาเหลืองเรืองที่ร่องผนังข้างสะพานไฟ ระดับสายตา -> หายใจ -> ตาดับ -> ผนังบุบ + ขู่ + ไฟฉายกะพริบ
--     sm_jump / sm_land / sm_roof / sm_ceiling   ขึ้นหลังคา เดินข้ามหัว หยุดกลางร้านดมลงมา
--     sm_hush      เงียบสนิท (จิ้งหรีด/เสียงสุ่มของเสือหยุด)
--     sm_assault   จุดพีค: คำรามเต็มเสียงที่แผง แผงกระแทกรัว ยกขึ้นนิดหนึ่ง อุ้งเท้าลอดใต้แผง แล้วแผงตกกลับ
--     sm_leave / sm_caught
--   ตัวเสือ = Workspace.AnomalyProps.BigEvent_Saming (attribute Mode) · แสงจันทร์ลอดร่องผนังตลอดช่วงหลบ
--   ทุกอย่างอยู่บนเครื่องนี้ (แสง เสียง แผง/ผนังขยับ ฝุ่น จอสั่น ไฟฉายกะพริบ) ไม่แตะค่าฝั่ง Server:
--   แผงจริงปิดอยู่ตลอด กติกา (ปิดแผง + ดับไฟ) ไม่เปลี่ยน
--   เสียงทั้งหมดจากคลังเสียง Roblox (ProSoundEffects / Creator Store) ไม่ได้อัปโหลดเพิ่ม
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ShopFX = require(Shared:WaitForChild("ShopFX")) :: any
local SoundBank = require(Shared:WaitForChild("SoundBank")) :: any
local LightQuality = require(Shared:WaitForChild("LightQuality")) :: any
local WallSlits = require(Shared:WaitForChild("WallSlits")) :: any
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local fxRemote = remotes:WaitForChild("BigFX") :: RemoteEvent

local CEIL = 11.7

local ID = {
	sniff = "rbxassetid://9119305209", -- Sniff Breathe In 5 (ProSoundEffects)
	growlLong = "rbxassetid://9120040852", -- Tiger Growls 4 (5.6 วิ)
	growlMed = "rbxassetid://9120040597", -- Tiger Growls 2 (4.2 วิ)
	snarl = "rbxassetid://9120039885", -- Tiger Growls 8 (1.3 วิ)
	roarFar = "rbxassetid://9120048118", -- Tiger Roars 1 (5.3 วิ) เสียงประจำตัวก้องทุ่ง
	roarBig = "rbxassetid://9120047949", -- Tiger Roars 6 (3.2 วิ) จุดพีคที่แผง
	breath = "rbxassetid://9113586280", -- Breath Exhale 20 (เป่าข้างหู)
	flex = "rbxassetid://9116888694", -- Metal Tank Impact 3 (อัดจากข้างใน: โลหะบุบ/งอ)
	scrape = "rbxassetid://9116892636", -- Metal Tank Scrape 3 (ขูดโลหะ อัดจากข้างใน)
	creak = "rbxassetid://9113542694", -- ไม้/สังกะสีลั่น (เสียงเดียวกับ RoofTinSteps)
	bark = "rbxassetid://8678449977", -- Dog Barking Ambient Distant
	tear = "rbxassetid://9125405388", -- Bow Stretches ... Ripping Tearing 5 (ฉีก/แตก)
	heartbeat = "rbxassetid://9043365842", -- HEARTBEAT 02 96BPM (APM Music, วน 60 วิ)
}

-- ---------------------------------------------------------------- เสียง
local function sfx(id: string, at: Vector3 | Instance, opt: { [string]: any }?): Sound
	local o = opt or {}
	local parent: Instance
	local holder: Attachment? = nil
	if typeof(at) == "Vector3" then
		holder = ShopFX.Emitter(at, "SamingSound")
		parent = holder :: Attachment
	else
		parent = at :: Instance
	end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = o.volume or 1
	s.PlaybackSpeed = (o.speed or 1) * (0.97 + math.random() * 0.06)
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = o.minD or 8
	s.RollOffMaxDistance = o.maxD or 90
	s.TimePosition = o.from or 0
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
	local life = o.dur or 8
	if o.dur then
		-- ตัดช่วงสั้นจากไฟล์ยาว: จางท้าย (cut = ตัดฉับไม่จาง)
		task.delay(math.max(0, o.dur - (if o.cut then 0 else 0.25)), function()
			if s.Parent then
				if o.cut then
					s.Volume = 0
				else
					TweenService:Create(s, TweenInfo.new(0.25), { Volume = 0 }):Play()
				end
			end
		end)
	end
	task.delay(life + 0.3, function()
		s:Destroy()
		if holder then
			holder:Destroy()
		end
	end)
	return s
end

local function tiger(): (Model?, BasePart?)
	local ap = Workspace:FindFirstChild("AnomalyProps")
	local g = ap and ap:FindFirstChild("BigEvent_Saming")
	local r = g and g:FindFirstChild("RootPart", true)
	return g, if r and r:IsA("BasePart") then r else nil
end

-- ขนาดตัวเสือ (server/SamingEvent SIZE ใส่ไว้ที่ group attribute "Scale") · เล็บ/อุ้งเท้าโตครึ่งหนึ่งของตัว (เท่ากับฝั่ง server CLAW)
local function tigerScale(): number
	local g = tiger()
	local s = g and g:GetAttribute("Scale")
	return if type(s) == "number" then s else 1
end
local function clawScale(): number
	return 1 + (tigerScale() - 1) * 0.5
end

local running = false
local endedAngry = false
local token = 0

-- ---------------------------------------------------------------- ไฟฉายในมือกะพริบ (ไฟของ HUDController: เปลี่ยนแค่ Brightness แล้วคืน)
local function flashlights(): { Light }
	local out = {}
	for _, n in ipairs({ "CameraFlashlightOrigin", "CameraCloseLightOrigin" }) do
		local p = Workspace:FindFirstChild(n)
		if p then
			for _, l in ipairs(p:GetChildren()) do
				if l:IsA("Light") then
					table.insert(out, l)
				end
			end
		end
	end
	return out
end
local flickering = false
local function flicker(pattern: { number })
	-- pattern = ช่วงเวลาสลับ ดับ/ติด/ดับ/ติด... (วินาที) จบด้วยติดเสมอ
	if flickering then
		return
	end
	local lights = flashlights()
	if #lights == 0 then
		return
	end
	flickering = true
	local base = {}
	for _, l in ipairs(lights) do
		base[l] = l.Brightness
	end
	task.spawn(function()
		local off = true
		for _, t in ipairs(pattern) do
			for _, l in ipairs(lights) do
				if l.Parent then
					l.Brightness = if off then 0 else base[l]
				end
			end
			task.wait(t)
			off = not off
		end
		for _, l in ipairs(lights) do
			if l.Parent then
				l.Brightness = base[l]
			end
		end
		flickering = false
	end)
end

-- ---------------------------------------------------------------- 1) แสงจันทร์ลอดร่องผนัง (มืดตามเงาเสือ)
-- SpotLight มีเงา 5 ดวงนอกเพิง ส่องเข้าหาเพิงจากต่ำ: ลอดได้แค่ร่อง/รอยต่อเป็นเส้นแสงซีดๆ ในร้านมืด
-- เสือเดินชิดผนังอยู่ระหว่างไฟกับผนัง = เส้นแสงตรงที่มันอยู่ดับไป · ไฟต่ำระดับตัวเสือ = เงาเสือยืดใหญ่บนผนัง
local MOON = Color3.fromRGB(165, 185, 220)
local MOON_SPOTS = {
	{ Vector3.new(-9, 2.8, 46), Vector3.new(-9, 3.6, 17.5) },
	{ Vector3.new(9, 2.8, 46), Vector3.new(9, 3.6, 17.5) },
	{ Vector3.new(-34, 2.8, 17.5), Vector3.new(0, 3.6, 17.5) },
	{ Vector3.new(34, 2.8, 17.5), Vector3.new(0, 3.6, 17.5) },
	{ Vector3.new(0, 3.2, -11), Vector3.new(0, 3.6, 17.5) },
}
local MOON_BRIGHT = 2.6
local MOON_FLAT = 0.06 -- กราฟิกต่ำไม่มีเงาผนังบัง แสงทะลุเข้ามาทั้งห้อง: เหลือแค่พอเห็นเค้าลางๆ (shared/LightQuality)
local moon: { SpotLight } = {}
local moonFolder: Folder? = nil
-- ไม่มีเงา (แถบต่ำกว่า 7 / Automatic): วาดเส้นแสงจันทร์ลอดร่องเอง (shared/WallSlits) ต้นแสงสูงกว่าไฟจริง เส้นจึงพาดบนพื้นด้วย
--   เสือเดินผ่านระหว่างแสงกับร่องไหน เส้นของร่องนั้นดับไป = เห็นว่ามันอยู่ตรงไหนเหมือนเงาจริง
local moonLines = WallSlits.new("SamingMoonLines", MOON, 0.58)
local moonLinesConn: RBXScriptConnection? = nil
local function moonLinesRun()
	if moonLinesConn then
		return
	end
	local FROM = { L = Vector3.new(-34, 14, 17.5), R = Vector3.new(34, 14, 17.5), B = Vector3.new(1, 14, 46) }
	local level = 0
	moonLinesConn = RunService.RenderStepped:Connect(function(dt)
		level = math.clamp(level + (if moonFolder then dt / 4 else -dt / 3), 0, 1)
		if level <= 0 and not moonFolder then
			moonLines:Clear()
			if moonLinesConn then
				moonLinesConn:Disconnect()
				moonLinesConn = nil
			end
			return
		end
		if LightQuality.Shadows() then
			moonLines:Clear()
			return
		end
		local _, root = tiger()
		local block = nil
		if root and root.Position.Y < 9 then -- อยู่บนหลังคา = ไม่บัง
			local size = tigerScale()
			local look = root.CFrame.LookVector
			local ahead = Vector3.new(look.X, 0, look.Z) * 2 * size
			local at = Vector3.new(root.Position.X, 0, root.Position.Z)
			block = function(from: Vector3, slit: Vector3): number
				local a = Vector3.new(from.X, 0, from.Z)
				local ray = Vector3.new(slit.X, 0, slit.Z) - a
				local near = math.huge
				for i = -1, 1 do -- หัว กลางตัว สะโพก
					local p = at + ahead * i
					local t = math.clamp((p - a):Dot(ray) / ray:Dot(ray), 0, 1)
					near = math.min(near, (a + ray * t - p).Magnitude)
				end
				return math.clamp((near / size - 0.8) / 0.9, 0, 1)
			end
		end
		moonLines:Update(FROM, level, block)
	end)
end
local function moonOn()
	if moonFolder then
		return
	end
	local f = Instance.new("Folder")
	f.Name = "SamingMoon"
	for _, sp in ipairs(MOON_SPOTS) do
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Transparency = 1
		p.Size = Vector3.new(0.2, 0.2, 0.2)
		p.CFrame = CFrame.lookAt(sp[1], sp[2])
		p.Parent = f
		local l = Instance.new("SpotLight")
		l.Face = Enum.NormalId.Front
		l.Color = MOON
		l.Shadows = true
		l.Range = 50
		l.Angle = 72
		l.Brightness = 0
		l.Parent = p
		table.insert(moon, l)
		TweenService:Create(l, TweenInfo.new(4, Enum.EasingStyle.Sine), { Brightness = if LightQuality.Shadows() then MOON_BRIGHT else MOON_FLAT }):Play()
	end
	f.Parent = Workspace
	moonFolder = f
	moonLinesRun()
end
LightQuality.Changed(function() -- เลื่อนแถบกราฟิกระหว่างเสืออยู่
	for _, l in ipairs(moon) do
		TweenService:Create(l, TweenInfo.new(0.3), { Brightness = if LightQuality.Shadows() then MOON_BRIGHT else MOON_FLAT }):Play()
	end
end)
local function moonOff()
	local f = moonFolder
	if not f then
		return
	end
	moonFolder = nil
	for _, l in ipairs(moon) do
		TweenService:Create(l, TweenInfo.new(3, Enum.EasingStyle.Sine), { Brightness = 0 }):Play()
	end
	table.clear(moon)
	task.delay(3.2, function()
		f:Destroy()
	end)
end

-- ---------------------------------------------------------------- 2) เสียงตอนย่องเลียบผนัง (สุ่มบนเครื่องนี้ เฉพาะ Mode prowl)
local wallParts: { BasePart } = {}
local function scanWalls()
	table.clear(wallParts)
	local env = Workspace:FindFirstChild("MapEnvironment")
	local shack = env and env:FindFirstChild("ShackStructure")
	local imported = shack and (shack:FindFirstChild("ImportedShack") or shack)
	if not imported then
		return
	end
	for _, d in ipairs(imported:GetChildren()) do
		if d:IsA("BasePart") and (d.Name:match("^TinWallPanel") or d.Name:match("^WoodPlankWallPanel")) then
			table.insert(wallParts, d)
		end
	end
end
local function nearestWall(p: Vector3): BasePart?
	if #wallParts == 0 then
		scanWalls()
	end
	local best, bd = nil, math.huge
	for _, w in ipairs(wallParts) do
		local d = (w.Position - Vector3.new(p.X, w.Position.Y, p.Z)).Magnitude
		if d < bd then
			best, bd = w, d
		end
	end
	return best
end

local function prowlLoop(my: number)
	while token == my do
		task.wait(2.2 + math.random() * 2.2)
		if token ~= my then
			return
		end
		local g, root = tiger()
		if not (g and root) or g:GetAttribute("Mode") ~= "prowl" then
			continue
		end
		local r = math.random()
		if r < 0.5 then
			sfx(ID.sniff, root, { volume = 0.9, speed = 0.82, minD = 6, maxD = 60, low = 4, high = -10 })
		elseif r < 0.78 then
			sfx(ID.growlLong, root, { volume = 0.8, speed = 0.66, minD = 8, maxD = 90, low = 6, high = -14 })
		else
			-- เล็บข่วนสังกะสีตรงที่มันอยู่
			local w = nearestWall(root.Position)
			local at = if w then Vector3.new(root.Position.X, 2.2, root.Position.Z):Lerp(w.Position, 0.8) else root.Position
			sfx(ID.scrape, at, { volume = 1.0, speed = 1.15, from = 2.0 + math.random() * 6, dur = 1.1, minD = 6, maxD = 50, high = -6 })
		end
	end
end

-- บ้านคราง: เสียงเสา/โครงไม้ลั่นต่ำเป็นระยะระหว่างเสือวนรอบเพิง + ฝุ่นเล็กน้อย + หลอดไฟแกว่ง
local GROAN_MODES = { rush = true, prowl = true, eyes = true, roof = true, mimic = true, stalk = true }
local function groanLoop(my: number)
	while token == my do
		task.wait(5 + math.random() * 4)
		if token ~= my then
			return
		end
		local g = tiger()
		local mode = g and g:GetAttribute("Mode")
		if not (mode and GROAN_MODES[mode]) then
			continue
		end
		local px = if math.random() < 0.5 then -15 else 15
		local pz = 8 + math.random() * 20
		local at = Vector3.new(px, 8, pz)
		sfx(ID.creak, at, { volume = 0.95, speed = 0.52 + math.random() * 0.1, minD = 8, maxD = 65, low = 6, high = -14 })
		local d, e = ShopFX.Dust(Vector3.new(2.2, 0.2, 2.2), Vector3.new(px * 0.9, CEIL, pz))
		e:Emit(8)
		task.delay(3, function()
			d:Destroy()
		end)
		ShopFX.Swing(0.8)
	end
end

-- ---------------------------------------------------------------- 3) ตาที่ร่องผนังข้างสะพานไฟ
local function dent(wall: Vector3, inward: Vector3, amount: number)
	local w = nearestWall(wall)
	if w then
		local rest = w.CFrame
		TweenService:Create(w, TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = rest + inward * amount }):Play()
		task.delay(0.8, function()
			if w.Parent then
				TweenService:Create(w, TweenInfo.new(1.4, Enum.EasingStyle.Sine), { CFrame = rest }):Play()
			end
		end)
	end
	local inside = wall + inward * 1.6
	local d, e = ShopFX.Dust(Vector3.new(4, 0.2, 4), Vector3.new(inside.X, CEIL, inside.Z))
	e:Emit(30)
	task.delay(3.2, function()
		d:Destroy()
	end)
	ShopFX.Swing(1.6)
	ShopFX.Shake(inside, 0.8, 0.45, 3, 16)
end

local slatOuterX: number? = nil -- หลังผิวนอกผนังระแนง (ตั้งจาก sm_eyes) สำหรับแสงตาลอดช่องไม้
local slatEyeMinY = 7.4
local roarUntil = 0 -- ช่วงคำราม: เงยหัว (ท่ากระดูกตัวจริง ท้ายไฟล์)
-- ช่องไม้ระแนงที่มองทะลุได้ (z) วัดจากภาพใน Studio 2026-12-07 (ผนังไม้ข้างสะพานไฟ WoodPlankWallPanel z 12.5-17.5)
local SLAT_GAPS = { 14.07, 14.88, 15.76, 16.62, 17.28 }
local hushUntil = 0 -- ช่วงตั้งใจให้เงียบ: เสียงครางพื้นหลังเงียบ เหลือแต่หัวใจ (ใช้ใน section 8)
local function eyesScene(at: Vector3, inward: Vector3, my: number)
	-- at = ผิวในของผนังไม้ระแนงระดับสายตา · เสือตัวจริงยืนสองขาหน้าแนบระแนงจากข้างนอก (server/SamingEvent)
	--   คนในร้านเห็นตาเหลือง (EyeGlow ของตัวเสือ) และตัวมันลอดช่องไม้ โดยมีแสงจันทร์ส่องตัวมันจากด้านข้างช่วงที่ยืนแนบผนัง
	local owner = {}
	ShopFX.Hush(owner, true)
	hushUntil = os.clock() + 2.6 -- เงียบก่อนดม/ยืนขึ้น
	local outside = at - inward * 0.6
	local wallAt = Vector3.new(at.X, 3.2, at.Z)
	local reveal: SpotLight? = nil
	local revealPart: BasePart? = nil
	local steps = {
		{ 1.4, function() -- เงียบไปพักหนึ่งแล้วดมชิดผนัง
			sfx(ID.sniff, Vector3.new(outside.X, 3.5, outside.Z), { volume = 1.4, speed = 0.78, minD = 5, maxD = 40, low = 5, high = -8 })
		end },
		{ 0.9, function() -- มันยืนขึ้นหน้าแนบระแนงแล้ว: แสงจันทร์ส่องตัวมันจากด้านข้าง เห็นชัดลอดช่องไม้ + ครางต่ำ
			local p = Instance.new("Part")
			p.Name = "SamingRevealLight"
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.Transparency = 1
			p.Size = Vector3.new(0.2, 0.2, 0.2)
			local head = Vector3.new(at.X - 1.6, at.Y - 0.3, at.Z)
			p.CFrame = CFrame.lookAt(head - inward * 9 + Vector3.new(0, 2.5, 3.5), head)
			p.Parent = Workspace
			local l = Instance.new("SpotLight")
			l.Face = Enum.NormalId.Front
			l.Color = Color3.fromRGB(175, 192, 225)
			l.Shadows = true
			l.Range = if LightQuality.Shadows() then 22 else 12 -- ไม่มีเงา: ไฟถึงแค่ตัวเสือ (ห่าง ~10) ไม่ทะลุผนังเข้าร้าน
			l.Angle = 40
			l.Brightness = 0
			l.Parent = p
			TweenService:Create(l, TweenInfo.new(0.8, Enum.EasingStyle.Sine), { Brightness = 3 }):Play()
			reveal, revealPart = l, p
			sfx(ID.growlLong, outside, { volume = 1.1, speed = 0.62, minD = 6, maxD = 60, low = 7, high = -14 })
		end },
		{ 0.7, function() -- ผนังหายใจ: ระแนงป่องเข้า-ออกตามลมหายใจ 3 ครั้ง (ตัวใหญ่พิงผนังอยู่)
			task.spawn(function()
				local w = nearestWall(at)
				local rest = w and w.CFrame
				for _ = 1, 3 do
					if token ~= my then
						break
					end
					sfx(ID.breath, at, { volume = 1.6, speed = 0.58, minD = 5, maxD = 35, low = 8, high = -18 })
					if w and rest then
						TweenService:Create(w, TweenInfo.new(0.45, Enum.EasingStyle.Sine), { CFrame = rest + inward * 0.14 }):Play()
						task.wait(0.5)
						TweenService:Create(w, TweenInfo.new(0.5, Enum.EasingStyle.Sine), { CFrame = rest }):Play()
						task.wait(0.55)
					else
						task.wait(1.05)
					end
				end
			end)
		end },
		{ 3.1, function() -- มันลงสี่ขา: แสงจันทร์ที่ส่องตัวมันดับวูบ
			if reveal then
				TweenService:Create(reveal, TweenInfo.new(0.25), { Brightness = 0 }):Play()
			end
		end },
		{ 0.35, function() -- ผนังบุบ + ขู่ + ไฟฉายกะพริบ
			sfx(ID.flex, wallAt, { volume = 2.0, speed = 0.85, from = 0.6, dur = 1.8, minD = 6, maxD = 70 })
			sfx(ID.snarl, wallAt, { volume = 1.6, speed = 0.72, minD = 6, maxD = 70, low = 6, high = -8 })
			dent(at, inward, 0.45)
			flicker({ 0.08, 0.1, 0.25, 0.08, 0.5 })
		end },
	}
	task.spawn(function()
		for _, st in ipairs(steps) do
			task.wait(st[1])
			if token ~= my then
				break
			end
			st[2]()
		end
		task.wait(1.5)
		if revealPart then
			revealPart:Destroy()
		end
		ShopFX.Hush(owner, false)
	end)
end

-- ---------------------------------------------------------------- 4) หลังคา
local function roof(from: Vector3, to: Vector3, dur: number, my: number)
	task.spawn(function()
		local n = math.max(2, math.floor(dur / 0.46))
		for i = 1, n do
			if token ~= my then
				return
			end
			local p = from:Lerp(to, i / n)
			-- ก้าวหนักๆ บนสังกะสี: เสียงทุบเบา + ฝุ่นใต้เท้า + หลอดไส้แกว่ง (ShopFX.RoofSlam แรงน้อย)
			ShopFX.RoofSlam(p, 0.22 + 0.06 * math.random())
			task.wait(dur / n)
		end
	end)
end

-- หยุดกลางร้าน ดมลงมาจากเพดาน: เสียงดมเหนือหัว 3 ครั้ง ฝุ่นร่วงเป็นสาย สังกะสีลั่นใต้น้ำหนัก ไฟฉายสั่นนิดๆ
local function ceiling(at: Vector3, my: number)
	task.spawn(function()
		local d, e = ShopFX.Dust(Vector3.new(3, 0.2, 3), Vector3.new(at.X, CEIL, at.Z))
		sfx(ID.creak, Vector3.new(at.X, 12.5, at.Z), { volume = 0.9, speed = 0.6, minD = 8, maxD = 50, low = 6, high = -16 })
		for i = 1, 3 do
			if token ~= my then
				break
			end
			sfx(ID.sniff, Vector3.new(at.X, 12.8, at.Z), { volume = 1.5, speed = 0.74 - i * 0.03, minD = 6, maxD = 45, low = 5, high = -8 })
			e:Emit(10)
			ShopFX.Swing(0.6)
			task.wait(0.95)
		end
		flicker({ 0.06, 0.12, 0.06 })
		task.delay(3, function()
			d:Destroy()
		end)
	end)
end

-- ---------------------------------------------------------------- 5) จุดพีค: บุกแผงหน้าร้าน + อุ้งเท้า/ขาหน้าเสือ 3D จริง (ReplicatedStorage.SamingPaw)
-- ใช้โมเดล 3D ที่ตัดจากขาหน้าเสือต้นฉบับพร้อมลายขน PBR และกรงเล็บเคียว (ไม่ใช้ Part สำรองหลุดธีม)
local function findPawTemplate(): Model?
	local direct = ReplicatedStorage:FindFirstChild("SamingPaw")
	if direct and direct:IsA("Model") then
		return direct
	end
	for _, folderName in ipairs({ "Assets", "Models", "Shared" }) do
		local f = ReplicatedStorage:FindFirstChild(folderName)
		local t = f and f:FindFirstChild("SamingPaw")
		if t and t:IsA("Model") then
			return t
		end
	end
	return nil
end

local function pawAt(cf: CFrame): Model?
	local tmpl = findPawTemplate()
	if not tmpl then
		return nil
	end
	local cs = clawScale()
	local m = tmpl:Clone()
	m.Name = "SamingPaw"
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	-- โมเดล ReplicatedStorage.SamingPaw จัด WorldPivot ไว้ที่กลางฝ่าเท้า (+Z = ปลายเล็บ, -Z = แขน, กว้าง ~1.55)
	if cs ~= 1 then
		m:ScaleTo(m:GetScale() * cs)
	end
	m:PivotTo(cf)
	m.Parent = Workspace
	return m
end

local function assault(doorPos: Vector3, my: number)
	roarUntil = os.clock() + 1.6
	-- กระชากแผง (ผู้ใช้ 2026-12-07 "ขอดุๆ เลย"): คำรามเต็มเสียง -> ทุบรัว -> กระชากขึ้น 3 ครั้งแรงขึ้นเรื่อยๆ (แผงเอียง เชือกกระตุก
	--   เล็บเกี่ยวขอบล่างแผงให้เห็นจากในร้าน) -> ครั้งสุดท้ายค้างไว้: แสงลอดใต้แผง เงาเสือยักษ์ อุ้งเท้าตะกุยพื้น ตาเหลืองจ้องลอดช่อง
	--   -> แผงกระแทกปิด ฝุ่นทั้งร้าน แล้วเงียบ · ทุกอย่างบนเครื่องนี้ แผงจริงฝั่ง server ปิดอยู่ตลอด
	local props = Workspace:FindFirstChild("InteractiveProps")
	local door = props and props:FindFirstChild("ShutterDoor") :: BasePart?
	local rope = props and props:FindFirstChild("RejectRope") :: BasePart?
	local outside = Vector3.new(doorPos.X, 3, doorPos.Z - 2.5)
	sfx(ID.roarBig, outside, { volume = 3.0, speed = 0.88, minD = 20, maxD = 240, low = 6, high = -2 })
	ShopFX.Shake(doorPos, 1.9, 1.0, 4, 40)
	ShopFX.Swing(4.5)
	flicker({ 0.9, 0.08, 0.12, 0.06 }) -- ไฟฉายดับเกือบวิ แล้วกะพริบ
	local all, ea = ShopFX.Dust(Vector3.new(26, 0.2, 15), Vector3.new(0, CEIL, 18))
	ea:Emit(60)
	task.delay(9, function()
		all:Destroy()
	end)
	if not door then
		return
	end
	local rest = door.CFrame
	local ropeRest = rope and rope.CFrame
	local bottom = rest.Position.Y - door.Size.Y / 2
	local floorY = bottom + 0.2
	local halfZ = door.Size.Z / 2

	local function preset(name: string, at: Instance, vol: number, speed: number)
		local s = SoundBank.CreateSound(name, at, 120)
		if s then
			s.Volume *= vol
			s.PlaybackSpeed *= speed * (0.95 + math.random() * 0.1)
			s:Play()
			task.delay(4, function()
				s:Destroy()
			end)
		end
	end
	-- ตัวแผง: ยก (lift) + เอียง (roll องศา) + สั่น (jit) จากตำแหน่งปิดจริง
	local lift, roll, jit = 0, 0, 0
	-- ขอบล่างแผง: ปลายเล็บสีเขากระดูกเข้มเกี่ยวขอบแผง (กลืนกับ PawClaws ไม่ใช้บอล Fabric)
	local claws: { BasePart } = {}
	local clawFolder = Instance.new("Folder")
	clawFolder.Name = "SamingPaw"
	clawFolder.Parent = Workspace
	local cs = clawScale()
	for i = 1, 4 do
		local c = Instance.new("Part")
		c.Name = "EdgeClaw"
		c.Shape = Enum.PartType.Wedge
		c.Size = Vector3.new(0.12, 0.56, 0.30) * cs
		c.Color = Color3.fromRGB(46, 39, 32)
		c.Material = Enum.Material.SmoothPlastic
		c.Anchored = true
		c.CanCollide = false
		c.CanQuery = false
		c.CanTouch = false
		c.Transparency = 1
		c.Parent = clawFolder
		claws[i] = c
	end
	local clawsShown = false
	local conn = RunService.RenderStepped:Connect(function()
		local j = if jit > 0 then Vector3.new((math.random() - 0.5) * jit, (math.random() - 0.5) * jit * 0.6, (math.random() - 0.5) * jit * 0.5) else Vector3.zero
		local cf = rest * CFrame.Angles(0, 0, math.rad(roll)) + Vector3.new(0, lift, 0) + j
		door.CFrame = cf
		if rope and ropeRest then
			rope.CFrame = ropeRest + Vector3.new(0, lift * 0.5, 0) + j * 0.5
		end
		-- ปลายเล็บเกี่ยวขอบล่างแผงด้านในร้าน (ขยับไปกับแผง)
		for i, c in ipairs(claws) do
			local x = doorPos.X - 0.82 * cs + (i - 1) * 0.38 * cs - rest.Position.X
			local tip = cf * CFrame.new(x, -door.Size.Y / 2 + 0.22, halfZ + 0.14)
			c.CFrame = tip * CFrame.Angles(math.rad(165), 0, math.rad((i - 2.5) * 4))
			c.Transparency = if clawsShown then 0 else 1
		end
	end)
	local function tween(toLift: number, toRoll: number, t: number, style: Enum.EasingStyle?)
		local l0, r0 = lift, roll
		local t0 = os.clock()
		while true do
			local k = math.clamp((os.clock() - t0) / t, 0, 1)
			local e = TweenService:GetValue(k, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			lift = l0 + (toLift - l0) * e
			roll = r0 + (toRoll - r0) * e
			if k >= 1 then
				return
			end
			RunService.RenderStepped:Wait()
		end
	end
	local function slam(p: number)
		preset("ShutterKnock", door, 0.8 + 0.6 * p, 0.7 + 0.15 * p)
		ShopFX.Shake(doorPos, 0.6 + 1.2 * p, 0.3 + 0.3 * p, 4, 30)
		ShopFX.Swing(1.5 + 3 * p)
		if p > 0.6 then
			local d, e = ShopFX.Dust(Vector3.new(12, 0.2, 3), Vector3.new(doorPos.X, CEIL, doorPos.Z + 1.5))
			e:Emit(math.floor(30 * p))
			task.delay(3, function()
				d:Destroy()
			end)
		end
	end
	local function yank(height: number, tilt: number, hold: number, p: number)
		-- เสียงเหล็กแผงครูดรางขึ้น + ขู่ + จอกระตุก
		preset("ShutterOpenPull", door, 1.2 + 0.5 * p, 1.25 + 0.2 * p)
		sfx(ID.snarl, outside, { volume = 1.6 + p, speed = 0.75, minD = 12, maxD = 120, low = 5, high = -6 })
		clawsShown = true
		jit = 0.06 + 0.06 * p
		tween(height, tilt, 0.12, Enum.EasingStyle.Back)
		ShopFX.Shake(doorPos, 1.0 + 0.8 * p, 0.35, 4, 30)
		task.wait(hold)
		clawsShown = false
		jit = 0
		tween(0, 0, 0.09, Enum.EasingStyle.Quad)
		slam(p)
	end

	task.spawn(function()
		-- ทุบรัว 4 ที
		task.wait(0.3)
		for i = 1, 4 do
			if token ~= my then
				break
			end
			lift = 0.1
			slam(0.35 + 0.15 * i)
			task.wait(0.06)
			lift = 0
			task.wait(0.17 + math.random() * 0.08)
		end
		-- กระชาก 1, 2 (แรงขึ้น เอียงคนละข้าง)
		if token == my then
			yank(1.3, 4, 0.35, 0.5)
			task.wait(0.45)
		end
		if token == my then
			yank(1.9, -5.5, 0.45, 0.75)
			task.wait(0.5)
		end
		-- กระชากครั้งสุดท้าย ค้างไว้: ช่องใต้แผงกว้าง แสงลอด เงาเสือ อุ้งเท้าตะกุยพื้น ตาเหลืองจ้องลอดช่อง
		if token == my then
			preset("ShutterOpenPull", door, 1.8, 1.1)
			sfx(ID.roarBig, outside, { volume = 2.4, speed = 0.8, minD = 16, maxD = 200, low = 6, high = -4 })
			clawsShown = true
			jit = 0.1
			tween(2.7, 3, 0.16, Enum.EasingStyle.Back)
			ShopFX.Shake(doorPos, 2.2, 0.6, 4, 36)
			flicker({ 0.15, 0.1, 0.3 })
			-- แสงจันทร์ต่ำจากหลังตัวเสือส่องลอดช่องใต้แผง: เงาหัวเสือยักษ์ทาบยาวเข้ามาบนพื้นร้าน
			local shadowSrc = Instance.new("Part")
			shadowSrc.Name = "SamingUnderDoorLight"
			shadowSrc.Anchored = true
			shadowSrc.CanCollide = false
			shadowSrc.CanQuery = false
			shadowSrc.CanTouch = false
			shadowSrc.CastShadow = false
			shadowSrc.Transparency = 1
			shadowSrc.Size = Vector3.new(0.2, 0.2, 0.2)
			shadowSrc.CFrame = CFrame.lookAt(Vector3.new(doorPos.X, 2.6, doorPos.Z - 13), Vector3.new(doorPos.X, floorY, doorPos.Z + 6))
			shadowSrc.Parent = Workspace
			local sl = Instance.new("SpotLight")
			sl.Face = Enum.NormalId.Front
			sl.Color = Color3.fromRGB(175, 190, 220)
			sl.Shadows = true
			sl.Range = 32
			sl.Angle = 38
			sl.Brightness = 0
			sl.Parent = shadowSrc
			TweenService:Create(sl, TweenInfo.new(0.2), { Brightness = if LightQuality.Shadows() then 7 else 0.8 }):Play() -- ไม่มีเงา = ทะลุแผงทั้งบาน
			-- (หน้าตัวเสือจริงอยู่ชิดแผง server/SamingEvent: ตาเหลืองและหัวมันโผล่ให้เห็นในช่องใต้แผงเอง ไม่ใช้ตาปลอมแล้ว)
			-- อุ้งเท้า 3D จริงตะกุยพื้นเข้ามาลอดใต้แผง
			local paw0 = CFrame.new(doorPos.X - 1.4, floorY + 0.35 * cs, doorPos.Z - 1.4)
			local paw1 = CFrame.new(doorPos.X - 1.4, floorY + 0.35 * cs, doorPos.Z + 1.8)
			local paw = pawAt(paw0)
			if paw then
				paw.Parent = clawFolder
			end
			sfx(ID.scrape, Vector3.new(doorPos.X, floorY + 0.5, doorPos.Z + 0.5), { volume = 1.9, speed = 1.05, from = 1.5, dur = 2.0, minD = 6, maxD = 60 })
			sfx(ID.breath, Vector3.new(doorPos.X, floorY + 1, doorPos.Z - 0.4), { volume = 1.8, speed = 0.55, minD = 6, maxD = 40, low = 8, high = -16 })
			local t0 = os.clock()
			while os.clock() - t0 < 1.9 and token == my do
				local k = (os.clock() - t0) / 1.9
				local reach = if k < 0.35 then k / 0.35 elseif k < 0.8 then 1 - 0.22 * math.abs(math.sin((k - 0.35) * 20)) else 1 - (k - 0.8) / 0.2
				if paw then
					paw:PivotTo(paw0:Lerp(paw1, reach))
				end
				RunService.RenderStepped:Wait()
			end
			if paw then
				paw:Destroy()
			end
			TweenService:Create(sl, TweenInfo.new(0.1), { Brightness = 0 }):Play()
			task.delay(0.3, function()
				shadowSrc:Destroy()
			end)
			-- กระแทกปิดสุดแรง
			clawsShown = false
			jit = 0
			tween(0, 0, 0.08, Enum.EasingStyle.Quad)
			preset("ShutterCloseSlam", door, 1.6, 0.85)
			slam(1)
			ea:Emit(50)
			flicker({ 0.25, 0.1 })
		end
		task.wait(0.2)
		conn:Disconnect()
		door.CFrame = rest
		if rope and ropeRest then
			rope.CFrame = ropeRest
		end
		clawFolder:Destroy()
		-- เงียบไปพักหนึ่ง แล้วครางต่ำหน้าแผงก่อนถอยไป
		task.wait(1.0)
		if token == my then
			sfx(ID.growlMed, outside, { volume = 1.3, speed = 0.6, minD = 10, maxD = 120, low = 6, high = -14 })
		end
	end)
end

-- ---------------------------------------------------------------- 6) เล็บทะลุหลังคา
-- ปลายเล็บโค้งสีเขากระดูกเข้ม 4 อันแทงลงจากเพดาน ลากเป็นทาง แล้วดึงกลับ (server ทิ้งรูเล็บ + ลำแสงจันทร์ไว้ทั้งคืน)
local function claws(from: Vector3, dir: Vector3, len: number, ceilY: number, my: number)
	local side = dir:Cross(Vector3.yAxis).Unit
	local folder = Instance.new("Folder")
	folder.Name = "SamingClaws"
	folder.Parent = Workspace
	local tips = {}
	local cs = clawScale()
	for i, off0 in ipairs({ -0.55, -0.18, 0.18, 0.55 }) do
		local off = off0 * cs
		local p = Instance.new("Part")
		p.Name = "Claw"
		p.Shape = Enum.PartType.Wedge
		p.Size = Vector3.new(0.16, 1.0 - math.abs(off0) * 0.3, 0.5) * cs
		p.Color = Color3.fromRGB(58, 52, 44)
		p.Material = Enum.Material.SmoothPlastic
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Parent = folder
		tips[i] = { p = p, off = off, depth = 0 }
	end
	local function place(progress: number, depth: number)
		for _, t in ipairs(tips) do
			local base = from + dir * (len * progress) + side * t.off
			local h = t.p.Size.Y
			-- ปลายแหลมชี้ลง โค้งไปตามทางลาก (Wedge หันหน้าไปตาม dir)
			local top = Vector3.new(base.X, ceilY + h / 2 - depth * h, base.Z)
			t.p.CFrame = CFrame.lookAt(top, top - dir) * CFrame.Angles(math.rad(180), 0, 0) * CFrame.Angles(math.rad(-12), 0, 0)
		end
	end
	place(0, 0)
	task.spawn(function()
		local d, e = ShopFX.Dust(Vector3.new(2, 0.2, 2), Vector3.new(from.X, ceilY - 0.2, from.Z))
		-- แทงทะลุ
		sfx(ID.tear, Vector3.new(from.X, ceilY, from.Z), { volume = 2.0, speed = 0.8, minD = 8, maxD = 60, low = 4 })
		sfx(ID.flex, Vector3.new(from.X, ceilY, from.Z), { volume = 1.4, speed = 1.1, from = 0.4, dur = 0.8, minD = 8, maxD = 60 })
		ShopFX.Shake(from, 0.6, 0.3, 4, 20)
		e:Emit(30)
		local t0 = os.clock()
		while os.clock() - t0 < 0.22 do
			place(0, (os.clock() - t0) / 0.22 * 0.92)
			RunService.RenderStepped:Wait()
		end
		-- ลากเป็นทาง (เสียงฉีกสังกะสียาว)
		sfx(ID.scrape, Vector3.new(from.X, ceilY, from.Z), { volume = 1.8, speed = 1.25, from = 3.5, dur = 1.6, minD = 8, maxD = 60, high = -2 })
		t0 = os.clock()
		while os.clock() - t0 < 1.5 and token == my do
			local k = (os.clock() - t0) / 1.5
			local p = from + dir * (len * k)
			d.Position = Vector3.new(p.X, ceilY - 0.2, p.Z)
			if math.random() < 0.35 then
				e:Emit(3)
			end
			place(k, 0.92)
			RunService.RenderStepped:Wait()
		end
		-- ดึงกลับ
		t0 = os.clock()
		while os.clock() - t0 < 0.3 do
			place(1, 0.92 * (1 - (os.clock() - t0) / 0.3))
			RunService.RenderStepped:Wait()
		end
		folder:Destroy()
		task.delay(3, function()
			d:Destroy()
		end)
	end)
end

-- ---------------------------------------------------------------- 7) เสียงพี่ชายกลายเป็นเสียงเสือ
-- เสียงพากย์ (SoundBank.PlayDialogueVoice) อยู่ใน Part "VoiceAnchor" ชื่อ "Dialogue_Saming_Mimic": ยานต่ำลง แตก แล้วจางหาย
--   พร้อมเสียงคำรามที่ผนังหลังดังขึ้นแทน
local function morph(at: Vector3)
	local voice: Sound? = nil
	for _, a in ipairs(Workspace:GetChildren()) do
		if a.Name == "VoiceAnchor" then
			local s = a:FindFirstChild("Dialogue_Saming_Mimic")
			if s and s:IsA("Sound") then
				voice = s
			end
		end
	end
	if voice then
		local dist = Instance.new("DistortionSoundEffect")
		dist.Level = 0
		dist.Parent = voice
		TweenService:Create(voice, TweenInfo.new(1.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { PlaybackSpeed = voice.PlaybackSpeed * 0.42 }):Play()
		TweenService:Create(dist, TweenInfo.new(1.2), { Level = 0.55 }):Play()
		task.delay(1.1, function()
			if voice.Parent then
				TweenService:Create(voice, TweenInfo.new(0.6), { Volume = 0 }):Play()
			end
		end)
	end
	local g = sfx(ID.growlLong, Vector3.new(at.X, 3, at.Z + 0.6), { volume = 0, speed = 0.7, minD = 10, maxD = 140, low = 7, high = -10 })
	TweenService:Create(g, TweenInfo.new(1.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Volume = 1.9 }):Play()
end

-- ---------------------------------------------------------------- 8) เสียงพื้นตลอดช่วงหลบ: ครางต่ำตามตัวเสือ + หัวใจเราเต้นตามระยะ
-- (แทนเพลงของกระสือ: ไม่มีช่วงเงียบเปล่า ยกเว้นช่วงที่ตั้งใจให้เงียบ = sm_hush ซึ่งเหลือแต่เสียงหัวใจ)
local bed: Sound? = nil
local heart: Sound? = nil
local function stopBeds()
	for _, s in ipairs({ bed, heart }) do
		if s then
			local snd = s
			TweenService:Create(snd, TweenInfo.new(2), { Volume = 0 }):Play()
			task.delay(2.1, function()
				snd:Destroy()
			end)
		end
	end
	bed, heart = nil, nil
end
local BED_MODES = { prowl = true, eyes = true, roof = true, mimic = true, assault = true }
RunService.Heartbeat:Connect(function(dt)
	if not running then
		return
	end
	local g, root = tiger()
	local mode = g and g:GetAttribute("Mode")
	local active = mode ~= nil and mode ~= "brother" and mode ~= "warn" and mode ~= "leave" and mode ~= "angry"
	if not active then
		if bed or heart then
			stopBeds()
		end
		return
	end
	if root and (not bed or bed.Parent ~= root) then
		if bed then
			bed:Destroy()
		end
		local s = Instance.new("Sound")
		s.Name = "SamingBed"
		s.SoundId = ID.growlLong
		s.Looped = true
		s.Volume = 0
		s.PlaybackSpeed = 0.48
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance = 9
		s.RollOffMaxDistance = 80
		local e = Instance.new("EqualizerSoundEffect")
		e.LowGain, e.MidGain, e.HighGain = 8, -2, -22
		e.Parent = s
		local sg = SoundService:FindFirstChild("SFX")
		if sg and sg:IsA("SoundGroup") then
			s.SoundGroup = sg
		end
		s.Parent = root
		s:Play()
		bed = s
	end
	if not heart then
		local s = Instance.new("Sound")
		s.Name = "SamingHeart"
		s.SoundId = ID.heartbeat
		s.Looped = true
		s.Volume = 0
		local sg = SoundService:FindFirstChild("SFX")
		if sg and sg:IsA("SoundGroup") then
			s.SoundGroup = sg
		end
		s.Parent = SoundService
		s:Play()
		heart = s
	end
	local quiet = os.clock() < hushUntil or not BED_MODES[mode]
	local k = math.clamp(dt * 2, 0, 1)
	if bed then
		bed.Volume += ((if quiet then 0 else 0.55) - bed.Volume) * k
	end
	-- หัวใจ: ใกล้เสือ (≤ 8) เต้นเร็ว/ดัง · ไกล (≥ 40) ช้า/เบา · ช่วงเงียบดังขึ้นอีกนิด
	local cam = Workspace.CurrentCamera
	if heart and cam and root then
		local d = (cam.CFrame.Position - root.Position).Magnitude
		local near = math.clamp((40 - d) / 32, 0, 1)
		local vol = 0.25 + 0.65 * near + (if quiet then 0.15 else 0)
		heart.Volume += (vol - heart.Volume) * k
		heart.PlaybackSpeed += ((0.95 + 0.55 * near) - heart.PlaybackSpeed) * k
	end
end)

-- ---------------------------------------------------------------- 9) โดนจับ: ตะปบ กดลงพื้น ลากออกไปนอกร้าน (เฉพาะจอคนโดน, server/SamingEvent catchAndDrag)
--   sm_catch: จอดำ ตาเหลืองพุ่งเข้ามา -> หน้าเสือเต็มจอคำราม -> รอยเล็บกรีดขวางจอ (ดำ/ขาว ไม่ใช่แดง) -> กดลงพื้น อุ้งเท้าทับขอบจอ
--   sm_drag : กล้องติดพื้นมองกลับเข้าร้าน ถูกลากถอยออกไปเป็นจังหวะกระตุก เสียงขูดพื้น
--   sm_wake : ฟื้นนอนอยู่นอกร้าน คืนกล้อง รอยเล็บบนจอค่อยๆ จาง
--   (จอผีหลอกแบบทั่วไปของ JumpscareController / แฟลชของ HUDController ข้าม Big_Saming)
local catchGui: ScreenGui? = nil
local catchMode: string? = nil -- "pin" / "drag" / "out"
local catchT0 = 0
local heartLoop: Sound? = nil
-- ช็อตหน้าเสือ: ตำแหน่งตา/ทิศหน้าในพิกัดกระดูก Head + ไฟส่องใต้คาง (สร้าง/ลบใน catchStart)
local faceShot: { bone: Bone?, eye: Vector3?, dir: Vector3?, t0: number, att: Attachment?, scale: number } = { t0 = 0, scale = 1 }
local function catchCleanup(keepScratch: boolean)
	pcall(function()
		RunService:UnbindFromRenderStep("SamingCatchCam")
	end)
	catchMode = nil
	faceShot.bone = nil
	if faceShot.att then
		faceShot.att:Destroy()
		faceShot.att = nil
	end
	local cam = Workspace.CurrentCamera
	local char = Players.LocalPlayer and Players.LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if cam then
		cam.CameraType = Enum.CameraType.Custom
		if hum then
			cam.CameraSubject = hum
		end
	end
	if heartLoop then
		local h = heartLoop
		heartLoop = nil
		TweenService:Create(h, TweenInfo.new(1.5), { Volume = 0 }):Play()
		task.delay(1.6, function()
			h:Destroy()
		end)
	end
	local gui = catchGui
	if gui then
		catchGui = nil
		for _, d in ipairs(gui:GetChildren()) do
			if d:IsA("Frame") and d.Name ~= "Scratch" then
				TweenService:Create(d, TweenInfo.new(0.8), { BackgroundTransparency = 1 }):Play()
			end
		end
		local scratch = gui:FindFirstChild("Scratch")
		if scratch and keepScratch then
			for _, s in ipairs(scratch:GetDescendants()) do
				if s:IsA("Frame") then
					TweenService:Create(s, TweenInfo.new(5, Enum.EasingStyle.Sine), { BackgroundTransparency = 1 }):Play()
				end
			end
		end
		task.delay(if keepScratch then 5.2 else 0.9, function()
			gui:Destroy()
		end)
	end
end

local function uiFrame(parent: Instance, name: string, color: Color3, transp: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transp
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

local function catchStart(doorPos: Vector3)
	if catchGui then
		catchCleanup(false)
	end
	local lp = Players.LocalPlayer
	local pg = lp and lp:FindFirstChildOfClass("PlayerGui")
	if not pg then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "SamingCatch"
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 60
	gui.Parent = pg
	catchGui = gui
	catchMode = "rush"
	catchT0 = os.clock()
	local black = uiFrame(gui, "Black", Color3.new(0, 0, 0), 1)
	black.Size = UDim2.fromScale(1, 1)
	TweenService:Create(black, TweenInfo.new(0.12), { BackgroundTransparency = 0.03 }):Play()

	-- 1) ตาเหลืองพุ่งเข้ามาจากความมืด
	local eyes = Instance.new("Frame")
	eyes.Name = "Eyes"
	eyes.AnchorPoint = Vector2.new(0.5, 0.5)
	eyes.Position = UDim2.fromScale(0.5, 0.45)
	eyes.Size = UDim2.fromScale(0.06, 0.02)
	eyes.BackgroundTransparency = 1
	eyes.Parent = gui
	for i, x in ipairs({ 0, 1 }) do
		local e = uiFrame(eyes, "Eye", Color3.fromRGB(255, 140, 25), 0.6)
		e.AnchorPoint = Vector2.new(x, 0.5)
		e.Position = UDim2.fromScale(x, 0.5)
		e.Size = UDim2.fromScale(0.34, 1)
		e.Rotation = if i == 1 then 12 else -12
		Instance.new("UICorner", e).CornerRadius = UDim.new(1, 0)
		local core = uiFrame(e, "Core", Color3.fromRGB(255, 226, 150), 0.05)
		core.AnchorPoint = Vector2.new(0.5, 0.5)
		core.Position = UDim2.fromScale(0.5, 0.52)
		core.Size = UDim2.fromScale(0.62, 0.5)
		Instance.new("UICorner", core).CornerRadius = UDim.new(1, 0)
	end
	TweenService:Create(eyes, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = UDim2.fromScale(0.42, 0.11) }):Play()
	sfx(ID.snarl, SoundService, { volume = 1.4, speed = 0.8, low = 6 })

	task.delay(0.52, function()
		if catchGui ~= gui then
			return
		end
		eyes:Destroy()
		-- 2) หน้าเสือเต็มจอ คำราม: กล้องจริงไปจ่อหน้าตัวจริง (ไม่ใช้ ViewportFrame: mesh มีกระดูกเรนเดอร์เพี้ยน
		--    ไกลเกิน แสงแบน) ตามกระดูก Head ที่กำลังเงยคำราม + ไฟส้มสลัวส่องจากใต้คาง
		local g, _ = tiger()
		local m = g and g:FindFirstChild("Saming")
		local headBone: Bone? = nil
		local anchor: BasePart? = nil
		if m then
			for _, d in ipairs(m:GetDescendants()) do
				if d:IsA("Bone") and d.Name == "Head" then
					headBone = d
				end
			end
			local a = m:FindFirstChild("EyeAnchor")
			anchor = if a and a:IsA("BasePart") then a else nil
		end
		if headBone and anchor and m and m:IsA("Model") and m.PrimaryPart then
			local hb: Bone = headBone
			-- ตำแหน่งตา/ทิศหน้า ในพิกัดกระดูกตอนท่าพัก แล้วพาไปตามท่าปัจจุบัน (TransformedWorldCFrame)
			faceShot.eye = hb.WorldCFrame:PointToObjectSpace(anchor.Position)
			faceShot.dir = hb.WorldCFrame:VectorToObjectSpace(m.PrimaryPart.CFrame.LookVector)
			faceShot.bone = hb
			faceShot.t0 = os.clock()
			faceShot.scale = tigerScale()
			local att = Instance.new("Attachment")
			att.Name = "SamingFaceLight"
			local pl = Instance.new("PointLight")
			pl.Color = Color3.fromRGB(255, 176, 105)
			pl.Brightness = 1.8
			pl.Range = 4.2 * faceShot.scale
			pl.Shadows = false
			pl.Parent = att
			att.Parent = Workspace.Terrain
			faceShot.att = att
			black.BackgroundTransparency = 1
			catchMode = "face"
		end
		sfx(ID.roarBig, SoundService, { volume = 2.4, speed = 0.95, low = 5 })
		ShopFX.Shake(Workspace.CurrentCamera and Workspace.CurrentCamera.CFrame.Position or Vector3.zero, 1.8, 0.8, 1, 10)
		flicker({ 0.6, 0.1 })
		task.delay(0.4, function()
			if catchGui ~= gui then
				return
			end
			-- 3) รอยเล็บกรีดขวางจอ: 3 รอยตวัดจากขวาบนลงซ้ายล่าง แล้วค้างเป็นรอยข่วนบนเลนส์
			--    แต่ละรอย = เงาฟุ้งกว้าง + แผลกรีดดำ (หัวท้ายเรียวด้วย UICorner + UIGradient) + เส้นสะท้อนแสงจางข้างเดียว
			--    ไม่มีสีแดง (กฎความปลอดภัยบัญชี) ความน่ากลัวมาจากจังหวะตวัด + เสียง
			sfx(ID.scrape, SoundService, { volume = 1.8, speed = 1.6, from = 3.2, dur = 0.5 })
			local scratch = Instance.new("Frame")
			scratch.Name = "Scratch"
			scratch.Size = UDim2.fromScale(1, 1)
			scratch.BackgroundTransparency = 1
			scratch.ZIndex = 5
			scratch.Parent = gui
			local function taper(f: Frame, mid: number)
				Instance.new("UICorner", f).CornerRadius = UDim.new(1, 0)
				local gr = Instance.new("UIGradient")
				gr.Rotation = 90 -- ตามความยาวรอย
				gr.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.12, mid + (1 - mid) * 0.45),
					NumberSequenceKeypoint.new(0.45, mid),
					NumberSequenceKeypoint.new(0.8, mid + (1 - mid) * 0.3),
					NumberSequenceKeypoint.new(1, 1),
				})
				gr.Parent = f
			end
			local CLAWS = {
				-- x กลางรอย, y กลางรอย, ความยาว (สัดส่วนความสูงจอ), ความกว้าง (สัดส่วนความกว้างจอ), เอียง
				{ 0.47, 0.47, 1.05, 0.014, 27 },
				{ 0.56, 0.5, 1.2, 0.018, 30 },
				{ 0.65, 0.54, 1.0, 0.013, 33 },
			}
			for i, c in ipairs(CLAWS) do
				local holder = Instance.new("Frame")
				holder.AnchorPoint = Vector2.new(0.5, 0.5)
				holder.Position = UDim2.fromScale(c[1], c[2])
				holder.Size = UDim2.fromScale(c[4], c[3])
				holder.Rotation = c[5]
				holder.BackgroundTransparency = 1
				holder.ZIndex = 5
				holder.Parent = scratch
				local halo = uiFrame(holder, "Halo", Color3.fromRGB(6, 5, 4), 0.45)
				halo.AnchorPoint = Vector2.new(0.5, 0)
				halo.Position = UDim2.fromScale(0.5, 0)
				halo.Size = UDim2.fromScale(2.8, 0)
				halo.ZIndex = 5
				taper(halo, 0.45)
				local cut = uiFrame(holder, "Cut", Color3.fromRGB(4, 3, 2), 0)
				cut.AnchorPoint = Vector2.new(0.5, 0)
				cut.Position = UDim2.fromScale(0.5, 0)
				cut.Size = UDim2.fromScale(1, 0)
				cut.ZIndex = 6
				taper(cut, 0)
				local glint = uiFrame(holder, "Glint", Color3.fromRGB(170, 160, 140), 0.7)
				glint.AnchorPoint = Vector2.new(0, 0)
				glint.Position = UDim2.new(1, 1, 0.08, 0)
				glint.Size = UDim2.fromOffset(2, 0)
				glint.ZIndex = 6
				taper(glint, 0.7)
				task.delay((i - 1) * 0.045, function()
					local ti = TweenInfo.new(0.13, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
					TweenService:Create(halo, ti, { Size = UDim2.fromScale(2.8, 1) }):Play()
					TweenService:Create(cut, ti, { Size = UDim2.fromScale(1, 1) }):Play()
					TweenService:Create(glint, ti, { Size = UDim2.new(0, 2, 0.8, 0) }):Play()
				end)
			end
			task.delay(0.25, function()
				if catchGui ~= gui then
					return
				end
				if faceShot.att then
					faceShot.att:Destroy()
					faceShot.att = nil
				end
				faceShot.bone = nil
				-- 4) กดลงพื้น: จอมืดครึ่งๆ อุ้งเท้าใหญ่ทับมุมจอ ลมหายใจชิดหู หัวใจเต้นรัว
				catchMode = "pin"
				TweenService:Create(black, TweenInfo.new(0.4), { BackgroundTransparency = 0.55 }):Play()
				local paw = uiFrame(gui, "Paw", Color3.fromRGB(8, 6, 5), 1)
				paw.AnchorPoint = Vector2.new(0, 0)
				paw.Position = UDim2.fromScale(-0.12, -0.2)
				paw.Size = UDim2.fromScale(0.55, 0.62)
				paw.Rotation = -18
				Instance.new("UICorner", paw).CornerRadius = UDim.new(0.5, 0)
				TweenService:Create(paw, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 0.08 }):Play()
				sfx(ID.breath, SoundService, { volume = 1.5, speed = 0.55, low = 8, high = -16 })
				task.delay(1.1, function()
					if catchGui == gui then
						sfx(ID.breath, SoundService, { volume = 1.6, speed = 0.52, low = 8, high = -16 })
					end
				end)
				local hs = Instance.new("Sound")
				hs.SoundId = ID.heartbeat
				hs.Looped = true
				hs.Volume = 1.0
				hs.PlaybackSpeed = 1.55
				hs.Parent = SoundService
				hs:Play()
				heartLoop = hs
			end)
		end)
	end)

	-- กล้อง: ติดพื้นตามตัวที่ล้ม (server ยึดตัวคว่ำไว้) มองย้อนกลับเข้าร้าน / ช่วงลากกระตุกตามจังหวะ / ปล่อยแล้วมองฟ้า
	RunService:BindToRenderStep("SamingCatchCam", Enum.RenderPriority.Camera.Value + 2, function()
		if not catchMode or catchMode == "rush" then
			return
		end
		if catchMode == "face" then
			local hb = faceShot.bone
			local cam = Workspace.CurrentCamera
			if hb and hb.Parent and cam and faceShot.eye and faceShot.dir then
				local cf = hb.TransformedWorldCFrame
				local eye = cf:PointToWorldSpace(faceShot.eye)
				local dir = cf:VectorToWorldSpace(faceShot.dir)
				local k = math.clamp((os.clock() - faceShot.t0) / 0.35, 0, 1)
				local dist = (1.9 - 0.6 * (1 - (1 - k) ^ 2)) * faceShot.scale -- พุ่งเข้าหาหน้า (ตัวใหญ่ = ถอยกล้องตาม)
				local at = eye + dir * dist + Vector3.new(0, -0.12, 0)
				if at.Z > doorPos.Z - 0.3 then
					at = Vector3.new(at.X, at.Y, doorPos.Z - 0.3) -- อยู่หน้าแผงเสมอ (แผงปิดอยู่จะบังหน้าเสือ)
				end
				cam.CameraType = Enum.CameraType.Scriptable
				cam.CFrame = CFrame.lookAt(at, eye + Vector3.new(0, -0.3, 0))
				if faceShot.att then
					-- ใต้คาง ชิดหน้า: ส่องหน้าเสือจากล่าง ไม่สว่างไปถึงของรอบๆ
					faceShot.att.WorldPosition = eye + (dir * 0.8 + Vector3.new(0, -0.75, 0)) * faceShot.scale
				end
			end
			return
		end
		local cam = Workspace.CurrentCamera
		local char = lp.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not (cam and root) then
			return
		end
		cam.CameraType = Enum.CameraType.Scriptable
		local p = root.Position
		local eye = Vector3.new(p.X, p.Y + 0.55, p.Z)
		local t = os.clock() - catchT0
		if catchMode == "out" then
			cam.CFrame = CFrame.lookAt(eye, eye + Vector3.new(0.3, 4, 1.2)) -- นอนหงายมองฟ้า
		else
			-- มองกลับเข้าร้าน (หัวถูกลากออกไปทาง -Z) ส่ายนิดๆ ตามลมหายใจ
			local look = Vector3.new(doorPos.X - p.X, 0, 10).Unit
			local sway = Vector3.new(math.sin(t * 1.7) * 0.06, math.sin(t * 2.3) * 0.04, 0)
			cam.CFrame = CFrame.lookAt(eye + sway, eye + look * 6 + Vector3.new(0, 1.4, 0))
		end
	end)
end

local function catchDrag()
	catchMode = "drag"
	-- ขูดพื้น 3 ครั้งตามจังหวะกระตุกฝั่ง server (2.4 วิ / 3)
	for i = 0, 2 do
		task.delay(i * 0.8, function()
			if catchMode == "drag" then
				sfx(ID.scrape, SoundService, { volume = 1.3, speed = 0.9 + 0.1 * i, from = 1.5 + i, dur = 0.5 })
				ShopFX.Shake(Workspace.CurrentCamera and Workspace.CurrentCamera.CFrame.Position or Vector3.zero, 0.9, 0.25, 1, 10)
			end
		end)
	end
	task.delay(2.4, function()
		if catchMode ~= "drag" then
			return
		end
		catchMode = "out"
		local gui = catchGui
		local black = gui and gui:FindFirstChild("Black")
		local paw = gui and gui:FindFirstChild("Paw")
		if paw and paw:IsA("Frame") then
			TweenService:Create(paw, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
		end
		if black and black:IsA("Frame") then
			-- ใกล้หมดสติ: มืดลงช้าๆ จนเกือบดับก่อนฟื้น
			TweenService:Create(black, TweenInfo.new(1.3, Enum.EasingStyle.Sine), { BackgroundTransparency = 0.05 }):Play()
		end
	end)
end

-- ---------------------------------------------------------------- ดุดัน (ผู้ใช้ 2026-12-08): ฝีเท้าหนัก / คำรามจนหูอื้อ / พุ่งชนผนัง / ตะกุยระแนง / ไม้หัก / อุ้งเท้าตะปบเข้ามา / มุดหัวใต้แผง
-- ทุกอย่างเป็นภาพบนเครื่องนี้ (ของร่วง/ไม้ปลิวไม่ใช้ physics ไม่ค้างขวางทาง) ร่องรอยค้างทั้งคืนอยู่ฝั่ง server (SamingDamage)

-- กระแทกมุมมอง (FOV punch): ขยาย FOV ชั่วขณะ ~0.06 วิ แล้วคืนค่าเดิมใน ~0.35 วิ (จำค่าเดิมไว้ กดซ้อนไม่ให้ค่าเลื่อน)
local fovBase: number? = nil
local fovSeq = 0
local fovTween: Tween? = nil
local function fovPunch(amount: number)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	if fovBase == nil then
		fovBase = cam.FieldOfView
	end
	local base = fovBase :: number
	fovSeq += 1
	local seq = fovSeq
	if fovTween then
		fovTween:Cancel()
	end
	local hit = TweenService:Create(cam, TweenInfo.new(0.06, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		FieldOfView = math.clamp(base + amount, 40, 110),
	})
	fovTween = hit
	hit:Play()
	task.delay(0.07, function()
		if fovSeq ~= seq then
			return
		end
		local c = Workspace.CurrentCamera
		if not c then
			fovBase = nil
			fovTween = nil
			return
		end
		local back = TweenService:Create(c, TweenInfo.new(0.35, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
			FieldOfView = base,
		})
		fovTween = back
		back:Play()
		task.delay(0.36, function()
			if fovSeq == seq then
				fovBase = nil
				fovTween = nil
			end
		end)
	end)
end

-- ฝีเท้าหนักตอนวิ่ง (เรียกจากท่ากระดูกทุกครึ่งรอบก้าว ตอนเร็วเกิน 9)
local function heavyStep(at: Vector3, v: number)
	sfx(ID.flex, at, { volume = 0.35 + math.min(v, 30) / 40, speed = 0.42 + math.random() * 0.06, minD = 10, maxD = 110, low = 8, high = -26, dur = 0.55 })
	if v > 18 then
		ShopFX.Shake(at, 0.25, 0.12, 4, 22)
	end
end

-- คำรามติดผนังจนหูอื้อ: เสียงที่ดังอยู่ทั้งเกมอู้อี้ (EQ ตัดแหลม) จอเบลอ ไฟฉายดับ หัวใจเต้นแรง แล้วค่อยกลับมา
local function deafen(at: Vector3, dur: number)
	local effects: { EqualizerSoundEffect } = {}
	for _, root in ipairs({ Workspace, SoundService } :: { Instance }) do
		for _, s in ipairs(root:GetDescendants()) do
			if s:IsA("Sound") and s.IsPlaying and not s:FindFirstChild("SamingDeaf") then
				local e = Instance.new("EqualizerSoundEffect")
				e.Name = "SamingDeaf"
				e.LowGain, e.MidGain, e.HighGain = -4, -22, -40
				e.Priority = 10
				e.Parent = s
				table.insert(effects, e)
			end
		end
	end
	sfx(ID.roarBig, at, { volume = 3.0, speed = 0.82, minD = 20, maxD = 220, low = 6, high = -2 })
	sfx(ID.heartbeat, SoundService, { volume = 1.6, speed = 1.5, low = 6, high = -20, dur = dur + 0.6 })
	ShopFX.Shake(at, 2.6, 1.0, 4, 45)
	ShopFX.Swing(3)
	fovPunch(7)
	flicker({ dur * 0.55, 0.1, 0.2 })
	local blur = Instance.new("BlurEffect")
	blur.Name = "SamingDeafBlur"
	blur.Size = 0
	blur.Parent = game:GetService("Lighting")
	TweenService:Create(blur, TweenInfo.new(0.15), { Size = 14 }):Play()
	task.delay(dur * 0.55, function()
		local back = TweenInfo.new(dur * 0.45, Enum.EasingStyle.Sine)
		TweenService:Create(blur, back, { Size = 0 }):Play()
		for _, e in ipairs(effects) do
			if e.Parent then
				TweenService:Create(e, back, { LowGain = 0, MidGain = 0, HighGain = 0 }):Play()
			end
		end
		task.delay(dur * 0.45 + 0.1, function()
			blur:Destroy()
			for _, e in ipairs(effects) do
				e:Destroy()
			end
		end)
	end)
end

-- ---------------------------------------------------------------- 9b) เส้นทางตาย: ฉากจบที่ 5 "เสียงเรียกจากพงไพร" (ไม่มีเลือด/แผล/กัดบนจอ)
--   1) sm_lethal_hit   : ตะปบครั้งเดียว จอสะบัด แล้วเงียบกริบทันที (ใช้ effect หูอื้อ EQ+Blur ตัดเสียงรอบข้าง)
--   2) sm_lethal_drag  : กล้องต่ำติดพื้นถูกลากออกทุ่ง มองเห็นไฟร้านไกลออกไปเรื่อยๆ
--   3) sm_lethal_eyes  : หญ้าสูงบังเฟรม เห็นแค่ตาเรืองแสงก้มลงมาใกล้กล้อง
--   4) sm_lethal_black : ตัดดำสนิท คำรามต่ำครั้งเดียว แล้วเงียบกริบ (รอคัทซีนเช้าช่วงต่อ)
local lethalDeafEQ: { EqualizerSoundEffect } = {}
local lethalBlur: BlurEffect? = nil
local lethalDoorPos = Vector3.new(0, 6, 8)
local lethalTugAt = 0
local lethalSeq = 0
local lethalHiddenGuis: { ScreenGui } = {}

local LETHAL_KEEP_GUI: { [string]: boolean } = {
	SamingCatch = true,
	Cutscene = true,
	DeathScreen = true,
	BadEndingEpilogue = true,
	RuralLoadingScreen = true,
}

local function setLocalBodyHidden(hide: boolean)
	local char = Players.LocalPlayer and Players.LocalPlayer.Character
	if not char then
		return
	end
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = if hide then 1 else 0
		end
	end
end

local function setLethalHudHidden(hide: boolean)
	if hide then
		local pg = Players.LocalPlayer and Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
		if not pg then
			return
		end
		-- ซ่อนทุก ScreenGui ระหว่างฉากโดนลาก (รวม TouchGui จอยมือถือ / QuickChat / ปุ่มสมุด / HUD)
		for _, g in ipairs(pg:GetChildren()) do
			if g:IsA("ScreenGui") and g.Enabled and not LETHAL_KEEP_GUI[g.Name] then
				g.Enabled = false
				table.insert(lethalHiddenGuis, g)
			end
		end
	else
		for _, g in ipairs(lethalHiddenGuis) do
			if g.Parent then
				g.Enabled = true
			end
		end
		table.clear(lethalHiddenGuis)
	end
end

local function clearLethalAudio()
	for _, e in ipairs(lethalDeafEQ) do
		if e.Parent then
			e:Destroy()
		end
	end
	table.clear(lethalDeafEQ)
	if lethalBlur then
		lethalBlur:Destroy()
		lethalBlur = nil
	end
end

local function lethalCleanup(restoreCam: boolean?)
	lethalSeq += 1
	pcall(function()
		RunService:UnbindFromRenderStep("SamingCatchCam")
	end)
	catchMode = nil
	clearLethalAudio()
	setLocalBodyHidden(false)
	setLethalHudHidden(false)
	if heartLoop then
		heartLoop:Destroy()
		heartLoop = nil
	end
	if catchGui then
		catchGui:Destroy()
		catchGui = nil
	end
	if restoreCam then
		local cam = Workspace.CurrentCamera
		local char = Players.LocalPlayer and Players.LocalPlayer.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if cam then
			cam.CameraType = Enum.CameraType.Custom
			if hum then
				cam.CameraSubject = hum
			end
		end
	end
end

_G.ClearSamingCatch = function()
	lethalCleanup(false)
end

local function lethalHit(doorPos: Vector3)
	if catchGui then
		lethalCleanup(false)
	end
	endedAngry = true
	stopBeds()
	lethalDoorPos = doorPos
	lethalSeq += 1
	local my = lethalSeq

	local lp = Players.LocalPlayer
	local pg = lp and lp:FindFirstChildOfClass("PlayerGui")
	if not pg then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "SamingCatch"
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 58 -- ต่ำกว่า Cutscene (60) เพื่อให้คัทซีนเช้าทับต่อได้เนียนไม่กะพริบ
	gui.Parent = pg
	catchGui = gui
	catchMode = "lethal_hit"
	catchT0 = os.clock()
	setLocalBodyHidden(true)
	setLethalHudHidden(true)

	-- เงียบกริบทันที (ใช้ effect หูอื้อแบบ deafen: ตัดเสียงเกมทั้งหมดจนอู้อี้เงียบ + เบลอจอ)
	for _, root in ipairs({ Workspace, SoundService } :: { Instance }) do
		for _, s in ipairs(root:GetDescendants()) do
			if s:IsA("Sound") and s.IsPlaying and not s:FindFirstChild("SamingDeaf") then
				local e = Instance.new("EqualizerSoundEffect")
				e.Name = "SamingDeaf"
				e.LowGain, e.MidGain, e.HighGain = -18, -42, -60
				e.Priority = 12
				e.Parent = s
				table.insert(lethalDeafEQ, e)
			end
		end
	end
	local blur = Instance.new("BlurEffect")
	blur.Name = "SamingLethalBlur"
	blur.Size = 0
	blur.Parent = game:GetService("Lighting")
	lethalBlur = blur
	TweenService:Create(blur, TweenInfo.new(0.12), { Size = 16 }):Play()

	-- เสียงตะปบครั้งเดียว + จอสะบัดแรง แล้วเงียบกริบทันที
	sfx(ID.scrape, SoundService, { volume = 1.9, speed = 1.45, from = 3.2, dur = 0.28 })
	ShopFX.Shake(Workspace.CurrentCamera and Workspace.CurrentCamera.CFrame.Position or Vector3.zero, 2.4, 0.45, 1, 12)
	fovPunch(13)
	flicker({ 0.25, 0.08, 0.35 })

	local black = uiFrame(gui, "Black", Color3.new(0, 0, 0), 0.72)
	black.Size = UDim2.fromScale(1, 1)
	black.ZIndex = 10
	-- รอยตะปบครั้งเดียว (สีดำเทา ไม่มีสีแดง) ตวัดผ่านหน้าจอแล้วจางหาย
	local slash = uiFrame(gui, "Swipe", Color3.fromRGB(10, 9, 8), 0.08)
	slash.AnchorPoint = Vector2.new(0.5, 0.5)
	slash.Position = UDim2.fromScale(0.52, 0.5)
	slash.Size = UDim2.fromScale(0.06, 0)
	slash.Rotation = 31
	slash.ZIndex = 12
	Instance.new("UICorner", slash).CornerRadius = UDim.new(1, 0)
	TweenService:Create(slash, TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.fromScale(0.09, 1.35) }):Play()
	task.delay(0.16, function()
		if lethalSeq == my and slash.Parent then
			TweenService:Create(slash, TweenInfo.new(0.45, Enum.EasingStyle.Sine), { BackgroundTransparency = 1 }):Play()
		end
	end)
	-- ขอบมืดลงนิดหน่อยตอนล้มลงพื้น
	TweenService:Create(black, TweenInfo.new(0.45), { BackgroundTransparency = 0.42 }):Play()

	-- กล้องเส้นทางตาย: hit สะบัด -> drag ติดพื้นมองย้อนไฟร้านที่ไกลออกไป -> eyes หญ้าสูง + ตาก้มลง
	RunService:BindToRenderStep("SamingCatchCam", Enum.RenderPriority.Camera.Value + 2, function()
		local cam = Workspace.CurrentCamera
		local char = lp.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not (cam and root) then
			return
		end
		setLocalBodyHidden(true)
		cam.CameraType = Enum.CameraType.Scriptable
		local p = root.Position
		local t = os.clock() - catchT0
		if catchMode == "lethal_hit" then
			local k = math.clamp(t / 0.35, 0, 1)
			local roll = math.rad(28 * (1 - k * 0.45)) * math.sin(math.min(1, t / 0.14) * math.pi * 0.5)
			local eye = Vector3.new(p.X, p.Y + 0.75, p.Z)
			local look = Vector3.new(lethalDoorPos.X, lethalDoorPos.Y + 2.0, lethalDoorPos.Z + 2.0)
			cam.CFrame = CFrame.lookAt(eye, look) * CFrame.Angles(0, 0, roll)
		elseif catchMode == "lethal_drag" then
			-- กล้องต่ำติดพื้น มองย้อนกลับไปที่ไฟเพิงซึ่งไกลออกไปเรื่อยๆ
			local tugEl = os.clock() - lethalTugAt
			local jolt = math.exp(-tugEl * 7) * 0.14
			local eye = Vector3.new(p.X + math.sin(t * 2.1) * 0.05, p.Y + 0.72 + jolt, p.Z)
			local shopAim = Vector3.new(lethalDoorPos.X, lethalDoorPos.Y + 2.4, lethalDoorPos.Z + 2.5)
			local roll = math.rad(math.sin(t * 1.4) * 5 + math.exp(-tugEl * 6) * 7)
			cam.CFrame = CFrame.lookAt(eye, shopAim) * CFrame.Angles(0, 0, roll)
		elseif catchMode == "lethal_eyes" or catchMode == "lethal_black" then
			-- นอนติดพื้นในพงหญ้า มองเงยขึ้นไปในความมืด
			local eye = Vector3.new(p.X, p.Y + 0.65, p.Z)
			local sway = Vector3.new(math.sin(t * 0.9) * 0.04, 0, math.cos(t * 0.7) * 0.04)
			cam.CFrame = CFrame.lookAt(eye + sway, eye + Vector3.new(0.2, 2.2, 2.5))
		end
	end)
end

local function lethalDrag(doorPos: Vector3)
	if not catchGui then
		return
	end
	lethalDoorPos = doorPos
	catchMode = "lethal_drag"
	local my = lethalSeq
	local black = catchGui:FindFirstChild("Black")
	if black and black:IsA("Frame") then
		TweenService:Create(black, TweenInfo.new(0.6), { BackgroundTransparency = 0.62 }):Play()
	end
	if lethalBlur then
		-- คลายเบลอลงเพื่อให้เห็นแสงไฟหน้าร้านไกลออกไปเรื่อยๆ ชัดขึ้น
		TweenService:Create(lethalBlur, TweenInfo.new(1.0, Enum.EasingStyle.Sine), { Size = 3 }):Play()
	end
	-- จังหวะกระตุกลาก 5 ครั้งตลอด 4.4 วิ (เสียงขูดดินอู้อี้เบาๆ + จอกระตุก)
	local TUGS = 5
	local segDur = 4.4 / TUGS
	for i = 0, TUGS - 1 do
		task.delay(i * segDur, function()
			if lethalSeq == my and catchMode == "lethal_drag" then
				lethalTugAt = os.clock()
				sfx(ID.scrape, SoundService, { volume = 0.65, speed = 0.72 + 0.05 * i, from = 1.4 + i * 0.4, dur = 0.38, low = 4, high = -24 })
				ShopFX.Shake(Workspace.CurrentCamera and Workspace.CurrentCamera.CFrame.Position or Vector3.zero, 0.55, 0.22, 1, 10)
			end
		end)
	end
end

local function lethalEyes()
	local gui = catchGui
	if not gui then
		return
	end
	catchMode = "lethal_eyes"
	local my = lethalSeq
	local black = gui:FindFirstChild("Black")
	if black and black:IsA("Frame") then
		TweenService:Create(black, TweenInfo.new(0.55), { BackgroundTransparency = 0.24 }):Play()
	end
	if lethalBlur then
		TweenService:Create(lethalBlur, TweenInfo.new(0.5), { Size = 6 }):Play()
	end

	-- หญ้าสูงเรียวคมบังขอบเฟรมรอบด้าน (เงาใบหญ้าสีมืดสลัว พัดไหวช้าๆ)
	local grass = Instance.new("Frame")
	grass.Name = "TallGrass"
	grass.Size = UDim2.fromScale(1, 1)
	grass.BackgroundTransparency = 1
	grass.ZIndex = 12
	grass.Parent = gui
	local BLADES = {
		{ 0.02, 1.06, 0.022, 0.92, 9 },
		{ 0.05, 1.06, 0.015, 0.78, 17 },
		{ 0.08, 1.06, 0.018, 0.86, 12 },
		{ 0.11, 1.06, 0.012, 0.68, 22 },
		{ 0.15, 1.06, 0.016, 0.74, 8 },
		{ 0.19, 1.06, 0.011, 0.56, -11 },
		{ 0.24, 1.07, 0.013, 0.48, 14 },
		{ 0.30, 1.08, 0.010, 0.36, -9 },
		{ 0.37, 1.08, 0.009, 0.28, 12 },
		{ 0.46, 1.09, 0.010, 0.24, -7 },
		{ 0.55, 1.09, 0.009, 0.26, 9 },
		{ 0.63, 1.08, 0.011, 0.34, -13 },
		{ 0.70, 1.07, 0.013, 0.46, 11 },
		{ 0.76, 1.06, 0.014, 0.58, -14 },
		{ 0.81, 1.06, 0.016, 0.70, -9 },
		{ 0.85, 1.06, 0.012, 0.64, -21 },
		{ 0.89, 1.06, 0.018, 0.84, -12 },
		{ 0.93, 1.06, 0.015, 0.78, -18 },
		{ 0.97, 1.06, 0.022, 0.94, -8 },
		-- ใบหญ้าเรียวห้อยลงจากขอบบนซ้าย-ขวา บีบสายตาไปที่คู่ตาในความมืด
		{ 0.04, -0.06, 0.018, 0.52, 166 },
		{ 0.10, -0.06, 0.013, 0.42, 155 },
		{ 0.17, -0.06, 0.010, 0.32, 148 },
		{ 0.83, -0.06, 0.010, 0.34, -150 },
		{ 0.90, -0.06, 0.013, 0.44, -158 },
		{ 0.96, -0.06, 0.018, 0.54, -166 },
	}
	for i, b in ipairs(BLADES) do
		local blade = uiFrame(grass, "Blade" .. i, Color3.fromRGB(5, 8, 6), 1)
		blade.AnchorPoint = Vector2.new(0.5, 1)
		blade.Position = UDim2.fromScale(b[1], b[2])
		blade.Size = UDim2.fromScale(b[3], b[4])
		blade.Rotation = b[5]
		blade.ZIndex = 12
		Instance.new("UICorner", blade).CornerRadius = UDim.new(1, 0)
		local gr = Instance.new("UIGradient")
		gr.Rotation = 90
		gr.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.85),
			NumberSequenceKeypoint.new(0.22, 0.15),
			NumberSequenceKeypoint.new(1, 0),
		})
		gr.Parent = blade
		TweenService:Create(blade, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 0.04 }):Play()
		TweenService:Create(
			blade,
			TweenInfo.new(2.2 + (i % 3) * 0.3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
			{ Rotation = b[5] + (if i % 2 == 0 then 2.5 else -2.5) }
		):Play()
	end

	-- ตาเรืองแสงสีเหลืองอำพันพร้อมม่านตาแนวตั้งแบบเสือ ก้มลงมาใกล้กล้องช้าๆ ในความเงียบ (ล็อกสัดส่วนไม่ให้ยืดแบนบนจอมือถือ 21:9)
	local eyes = Instance.new("Frame")
	eyes.Name = "LethalEyes"
	eyes.AnchorPoint = Vector2.new(0.5, 0.5)
	eyes.Position = UDim2.fromScale(0.5, 0.25)
	eyes.Size = UDim2.fromScale(0.14, 0.036)
	eyes.BackgroundTransparency = 1
	eyes.ZIndex = 14
	eyes.Parent = gui
	local eyeAspect = Instance.new("UIAspectRatioConstraint")
	eyeAspect.AspectRatio = 3.6
	eyeAspect.DominantAxis = Enum.DominantAxis.Height
	eyeAspect.Parent = eyes
	for i, x in ipairs({ 0, 1 }) do
		local e = uiFrame(eyes, "Eye", Color3.fromRGB(235, 132, 24), 1)
		e.AnchorPoint = Vector2.new(x, 0.5)
		e.Position = UDim2.fromScale(x, 0.5)
		e.Size = UDim2.fromScale(0.30, 1)
		e.Rotation = if i == 1 then 10 else -10
		e.ZIndex = 14
		Instance.new("UICorner", e).CornerRadius = UDim.new(1, 0)
		local iris = uiFrame(e, "Iris", Color3.fromRGB(255, 206, 98), 1)
		iris.AnchorPoint = Vector2.new(0.5, 0.5)
		iris.Position = UDim2.fromScale(0.5, 0.5)
		iris.Size = UDim2.fromScale(0.68, 0.72)
		iris.ZIndex = 15
		Instance.new("UICorner", iris).CornerRadius = UDim.new(1, 0)
		local pupil = uiFrame(iris, "Pupil", Color3.fromRGB(12, 8, 5), 1)
		pupil.AnchorPoint = Vector2.new(0.5, 0.5)
		pupil.Position = UDim2.fromScale(0.5, 0.5)
		pupil.Size = UDim2.fromScale(0.14, 0.86)
		pupil.ZIndex = 16
		Instance.new("UICorner", pupil).CornerRadius = UDim.new(1, 0)
		local glint = uiFrame(iris, "Glint", Color3.fromRGB(255, 248, 220), 1)
		glint.AnchorPoint = Vector2.new(0.5, 0.5)
		glint.Position = UDim2.fromScale(0.38, 0.36)
		glint.Size = UDim2.fromScale(0.12, 0.22)
		glint.ZIndex = 17
		Instance.new("UICorner", glint).CornerRadius = UDim.new(1, 0)
		TweenService:Create(e, TweenInfo.new(0.65, Enum.EasingStyle.Sine), { BackgroundTransparency = 0.62 }):Play()
		TweenService:Create(iris, TweenInfo.new(0.65, Enum.EasingStyle.Sine), { BackgroundTransparency = 0.08 }):Play()
		TweenService:Create(pupil, TweenInfo.new(0.65, Enum.EasingStyle.Sine), { BackgroundTransparency = 0.05 }):Play()
		TweenService:Create(glint, TweenInfo.new(0.65, Enum.EasingStyle.Sine), { BackgroundTransparency = 0.2 }):Play()
	end
	-- ค่อยๆ ก้มต่ำลงและใหญ่ขึ้นชิดกล้อง
	task.delay(0.15, function()
		if lethalSeq == my and eyes.Parent then
			TweenService:Create(
				eyes,
				TweenInfo.new(2.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{ Position = UDim2.fromScale(0.5, 0.46), Size = UDim2.fromScale(0.40, 0.11) }
			):Play()
		end
	end)
end

local function lethalBlack()
	local gui = catchGui
	if not gui then
		return
	end
	catchMode = "lethal_black"
	local my = lethalSeq
	-- ตัดดำสนิททันที (ซ่อนตาและหญ้า)
	local black = gui:FindFirstChild("Black")
	if black and black:IsA("Frame") then
		black.ZIndex = 20
		TweenService:Create(black, TweenInfo.new(0.05), { BackgroundTransparency = 0 }):Play()
	end
	local grass = gui:FindFirstChild("TallGrass")
	if grass then
		grass:Destroy()
	end
	local eyes = gui:FindFirstChild("LethalEyes")
	if eyes then
		eyes:Destroy()
	end
	-- เว้นนิดเดียว -> คำรามต่ำครั้งเดียว (ไม่มีเสียงเคี้ยว/กระดูก) -> แล้วเงียบกริบ
	task.delay(0.28, function()
		if lethalSeq ~= my then
			return
		end
		sfx(ID.roarBig, SoundService, { volume = 1.9, speed = 0.7, low = 8, high = -10, dur = 1.65 })
	end)
	task.delay(1.8, function()
		if lethalSeq == my then
			clearLethalAudio()
		end
	end)
end

-- เกิดใหม่ = ล้างจอค้าง (กันค้างถ้ากดเริ่มใหม่)
if Players.LocalPlayer then
	Players.LocalPlayer.CharacterAdded:Connect(function()
		if catchMode and string.sub(catchMode, 1, 7) == "lethal_" then
			lethalCleanup(false)
		end
	end)
end

-- เขย่าของจริงบนชั้นวางใกล้จุดชน (ShelfGoods_Upper/Lower สั่นกึกกักบนเครื่องนี้ ไม่เสกขวดปลอมมาหล่น)
local shelfRest: { [BasePart]: CFrame } = {}
local shelfSeq = 0
local function rattleShelf(at: Vector3)
	local env = Workspace:FindFirstChild("MapEnvironment")
	if not env then
		return
	end
	local targets: { BasePart } = {}
	for _, d in ipairs(env:GetDescendants()) do
		if d:IsA("BasePart") and (d.Name == "ShelfGoods_Upper" or d.Name == "ShelfGoods_Lower") then
			if (d.Position - at).Magnitude < 12 then
				if not shelfRest[d] then
					shelfRest[d] = d.CFrame
				end
				table.insert(targets, d)
			end
		end
	end
	if #targets == 0 then
		return
	end
	shelfSeq += 1
	local seq = shelfSeq
	sfx(ID.flex, targets[1].Position, { volume = 0.55, speed = 2.3 + math.random() * 0.4, minD = 5, maxD = 45, high = 8, dur = 0.45 })
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < 0.36 and shelfSeq == seq do
			local decay = 1 - (os.clock() - t0) / 0.36
			for _, p in ipairs(targets) do
				local rest = shelfRest[p]
				if p.Parent and rest then
					p.CFrame = rest + Vector3.new((math.random() - 0.5) * 0.1 * decay, (math.random() - 0.5) * 0.05 * decay, (math.random() - 0.5) * 0.1 * decay)
				end
			end
			RunService.RenderStepped:Wait()
		end
		if shelfSeq == seq then
			for _, p in ipairs(targets) do
				local rest = shelfRest[p]
				if p.Parent and rest then
					p.CFrame = rest
				end
			end
		end
	end)
end

-- เศษวัสดุร่วงจากผนังที่โดนกระแทก (ตรงตามชนิดผนังจริง: ไม้ = เสี้ยน/เศษไม้แตก, สังกะสี = เศษเหล็กสนิม + เสี้ยนโครงไม้ + ชั้นวางสั่น)
local DEBRIS_WOOD_DARK = Color3.fromRGB(68, 56, 44)
local DEBRIS_WOOD_LIGHT = Color3.fromRGB(102, 82, 58)
local DEBRIS_TIN_DARK = Color3.fromRGB(60, 50, 42)
local DEBRIS_TIN_RUST = Color3.fromRGB(76, 62, 50)

local function makeShard(isWood: boolean): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	if isWood or math.random() < 0.35 then
		-- เสี้ยนไม้แหลม / เศษไม้แตก (Wedge สลับชิ้นบาง)
		p.Name = "WoodShard"
		local isWedge = math.random() < 0.55
		if isWedge then
			p.Shape = Enum.PartType.Wedge
			p.Size = Vector3.new(0.05 + math.random() * 0.06, 0.04 + math.random() * 0.04, 0.38 + math.random() * 0.55)
		else
			p.Size = Vector3.new(0.07 + math.random() * 0.09, 0.03 + math.random() * 0.03, 0.32 + math.random() * 0.6)
		end
		p.Color = if math.random() < 0.55 then DEBRIS_WOOD_DARK else DEBRIS_WOOD_LIGHT
		p.Material = if math.random() < 0.5 then Enum.Material.WoodPlanks else Enum.Material.Wood
	else
		-- เศษสังกะสีสนิมแหลม (Wedge สลับแผ่นบางหยาบ)
		p.Name = "TinShard"
		if math.random() < 0.55 then
			p.Shape = Enum.PartType.Wedge
		end
		p.Size = Vector3.new(0.18 + math.random() * 0.24, 0.025, 0.22 + math.random() * 0.34)
		p.Color = if math.random() < 0.5 then DEBRIS_TIN_DARK else DEBRIS_TIN_RUST
		p.Material = Enum.Material.CorrodedMetal
	end
	return p
end

local function knockStuff(at: Vector3, inward: Vector3, n: number)
	local w = nearestWall(at)
	local isWood = w ~= nil and w.Name:match("Wood") ~= nil
	if not isWood then
		rattleShelf(at)
	end
	local along = inward:Cross(Vector3.yAxis).Unit
	local folder = Instance.new("Folder")
	folder.Name = "SamingDebris"
	folder.Parent = Workspace
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { folder }
	local ch = Players.LocalPlayer and Players.LocalPlayer.Character
	if ch then
		table.insert(ignore, ch)
	end
	params.FilterDescendantsInstances = ignore
	for _ = 1, n do
		local p = makeShard(isWood)
		local start = at + inward * (0.35 + math.random() * 0.45) + along * ((math.random() - 0.5) * 3.0) + Vector3.new(0, (math.random() - 0.3) * 2.2, 0)
		local land = start + inward * (1.0 + math.random() * 2.4) + along * ((math.random() - 0.5) * 1.4)
		local hit = Workspace:Raycast(Vector3.new(land.X, math.max(start.Y, 6), land.Z), Vector3.new(0, -12, 0), params)
		local fy = if hit then hit.Position.Y else 2.5
		p.CFrame = CFrame.new(start) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
		p.Parent = folder
		local dly = math.random() * 0.16
		local fallT = 0.34 + math.random() * 0.14
		task.delay(dly, function()
			if not p.Parent then
				return
			end
			local yaw = math.random() * 6.28
			local landCF = CFrame.new(land.X, fy + p.Size.Y * 0.5 + 0.01, land.Z) * CFrame.Angles(0, yaw, math.rad((math.random() - 0.5) * 6))
			TweenService:Create(p, TweenInfo.new(fallT, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = landCF }):Play()
			task.delay(fallT, function()
				if not p.Parent then
					return
				end
				if math.random() < 0.45 then
					if p.Name == "WoodShard" then
						sfx(ID.creak, landCF.Position, { volume = 0.38, speed = 1.65 + math.random() * 0.45, minD = 4, maxD = 35, dur = 0.3 })
					else
						sfx(ID.flex, landCF.Position, { volume = 0.3, speed = 2.2 + math.random() * 0.6, minD = 4, maxD = 35, high = 5, dur = 0.3 })
					end
				end
				local skid = landCF + inward * (0.25 + math.random() * 0.5) + along * ((math.random() - 0.5) * 0.4)
				skid = CFrame.new(skid.Position) * CFrame.Angles(0, yaw + (math.random() - 0.5) * 0.8, 0)
				TweenService:Create(p, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = skid }):Play()
			end)
		end)
	end
	task.delay(26, function()
		for _, p in ipairs(folder:GetChildren()) do
			if p:IsA("BasePart") then
				TweenService:Create(p, TweenInfo.new(1.5), { Transparency = 1 }):Play()
			end
		end
		task.delay(1.6, function()
			folder:Destroy()
		end)
	end)
end

-- พุ่งชนผนัง: ผนังยุบเข้ามาแล้วเด้งกลับ (dent) เพิงสั่นทั้งหลัง หลอดไฟแกว่งแรง ฝุ่นทั้งร้าน ไฟฉายกะพริบ ขวดร่วง · power 0..1 แรงตามครั้งที่ชน
local function ramFX(at: Vector3, inward: Vector3, power: number?)
	local p = if type(power) == "number" then math.clamp(power, 0.2, 1) else 1
	dent(at, inward, 0.28 + 0.34 * p)
	sfx(ID.flex, at, { volume = 2.0 + 1.2 * p, speed = 0.72 - 0.14 * p, minD = 14, maxD = 160, low = 8 })
	sfx(ID.tear, at, { volume = 0.9 + 0.6 * p, speed = 0.74 - 0.08 * p, minD = 10, maxD = 90, low = 4, dur = 1.2 })
	sfx(ID.creak, at + Vector3.new(0, 4, 0), { volume = 0.9 + 0.5 * p, speed = 0.58 - 0.06 * p, minD = 10, maxD = 90 })
	ShopFX.Shake(at, 1.8 + 1.6 * p, 0.7 + 0.45 * p, 4, 52)
	ShopFX.Swing(3.5 + 3.0 * p)
	fovPunch(3.5 + 4.5 * p)
	flicker({ 0.12 + 0.08 * p, 0.08, 0.12 })
	local d, e = ShopFX.Dust(Vector3.new(24, 0.2, 18), Vector3.new(0, CEIL, 18))
	e:Emit(math.floor(25 + 25 * p))
	task.delay(4, function()
		d:Destroy()
	end)
	knockStuff(at, inward, math.max(2, math.floor(2 + 5 * p + 0.5)))
end

-- กระชากชิ้นสังกะสีผนังหลุดปลิวออกไปข้างนอก (server ซ่อนแผ่นจริงแล้ววางส่วนที่เหลือ + คานไม้ไว้ เหลือเฉพาะช่องฉีก)
local function ripWallFX(panel: any, inward: Vector3, chunkCF: any, chunkSize: any)
	if typeof(panel) ~= "Instance" or not panel:IsA("BasePart") then
		return
	end
	local startCF = if typeof(chunkCF) == "CFrame" then chunkCF else panel.CFrame
	local at = startCF.Position
	local outDir = if inward.Magnitude > 1e-3 then -inward.Unit else Vector3.new(0, 0, 1)
	sfx(ID.tear, at, { volume = 3.0, speed = 0.72, minD = 14, maxD = 160, low = 6 })
	sfx(ID.flex, at, { volume = 2.6, speed = 0.58, minD = 14, maxD = 160, low = 8 })
	sfx(ID.snarl, at + outDir * 2, { volume = 2.4, speed = 0.7, minD = 14, maxD = 160, low = 6 })
	ShopFX.Shake(at, 3.4, 1.1, 4, 55)
	ShopFX.Swing(6.5)
	fovPunch(8.5)
	flicker({ 0.22, 0.08, 0.14, 0.06 })
	local d, e = ShopFX.Dust(Vector3.new(4, 0.2, 4), Vector3.new(at.X + inward.X * 0.8, CEIL, at.Z + inward.Z * 0.8))
	e:Emit(35)
	task.delay(3.5, function()
		d:Destroy()
	end)
	local copy = panel:Clone()
	if not (copy and copy:IsA("BasePart")) then
		return
	end
	for _, ch in ipairs(copy:GetDescendants()) do
		if ch:IsA("WeldConstraint") or ch:IsA("JointInstance") or ch:IsA("ProximityPrompt") or ch:IsA("ClickDetector") or ch:IsA("Sound") or ch:IsA("LuaSourceContainer") then
			ch:Destroy()
		end
	end
	copy.Name = "SamingRippedWall"
	if typeof(chunkSize) == "Vector3" then
		copy.Size = chunkSize
	end
	copy.Transparency = 0
	copy.Anchored = true
	copy.CanCollide = false
	copy.CanQuery = false
	copy.CanTouch = false
	copy.CastShadow = true
	copy.CFrame = startCF
	copy.Parent = Workspace
	local flyTo = (startCF + outDir * 14 + Vector3.new((math.random() - 0.5) * 4, 2.2, 0))
		* CFrame.Angles(math.rad(65), math.rad(145), math.rad(-50))
	TweenService:Create(copy, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = flyTo }):Play()
	task.delay(0.55, function()
		if not copy.Parent then
			return
		end
		TweenService:Create(copy, TweenInfo.new(0.35, Enum.EasingStyle.Sine), { Transparency = 1 }):Play()
		for _, ch in ipairs(copy:GetDescendants()) do
			if ch:IsA("Decal") or ch:IsA("Texture") then
				TweenService:Create(ch, TweenInfo.new(0.35, Enum.EasingStyle.Sine), { Transparency = 1 }):Play()
			end
		end
	end)
	task.delay(0.95, function()
		copy:Destroy()
	end)
end

-- กระทืบหลังคาก่อนขาทะลุลงมา
local function stompFX(at: Vector3)
	ShopFX.RoofSlam(at, 1.2)
	local ceilAt = Vector3.new(at.X, CEIL + 0.5, at.Z)
	sfx(ID.creak, ceilAt, { volume = 2.0, speed = 0.52, minD = 10, maxD = 90, low = 8, high = -14 })
	sfx(ID.flex, ceilAt, { volume = 2.4, speed = 0.5, minD = 12, maxD = 120, low = 8, high = -12, dur = 1.4 })
	local d, e = ShopFX.Dust(Vector3.new(5, 0.2, 5), Vector3.new(at.X, CEIL, at.Z))
	e:Emit(45)
	task.delay(3.5, function()
		d:Destroy()
	end)
	ShopFX.Swing(5.5)
	fovPunch(4)
	flicker({ 0.14, 0.08, 0.18, 0.06 })
end

-- เศษสังกะสีร่วงจากรูหลังคา (Tween ลงพื้น ไม่ใช้ physics)
local function dropTinScraps(at: Vector3, count: number)
	local folder = Instance.new("Folder")
	folder.Name = "SamingRoofScraps"
	folder.Parent = Workspace
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { folder }
	local ch = Players.LocalPlayer and Players.LocalPlayer.Character
	if ch then
		table.insert(ignore, ch)
	end
	params.FilterDescendantsInstances = ignore
	for _ = 1, count do
		local p = makeShard(false)
		local sx = at.X + (math.random() - 0.5) * 1.6
		local sz = at.Z + (math.random() - 0.5) * 1.6
		local lx = sx + (math.random() - 0.5) * 2.8
		local lz = sz + (math.random() - 0.5) * 2.8
		local hit = Workspace:Raycast(Vector3.new(lx, at.Y - 0.3, lz), Vector3.new(0, -14, 0), params)
		local fy = if hit then hit.Position.Y else at.Y - 8.8
		p.CFrame = CFrame.new(sx, at.Y - 0.1, sz) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
		p.Parent = folder
		local delaySec = math.random() * 0.22
		local fallSec = 0.45 + math.random() * 0.2
		task.delay(delaySec, function()
			if not p.Parent then
				return
			end
			local landCF = CFrame.new(lx, fy + p.Size.Y * 0.5 + 0.01, lz) * CFrame.Angles(0, math.random() * 6.28, math.rad((math.random() - 0.5) * 8))
			TweenService:Create(p, TweenInfo.new(fallSec, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = landCF }):Play()
			task.delay(fallSec, function()
				if p.Parent and math.random() < 0.55 then
					if p.Name == "WoodShard" then
						sfx(ID.creak, landCF.Position, { volume = 0.35, speed = 1.6 + math.random() * 0.4, minD = 4, maxD = 35, dur = 0.3 })
					else
						sfx(ID.flex, landCF.Position, { volume = 0.32, speed = 2.1 + math.random() * 0.7, minD = 4, maxD = 38, high = 4, dur = 0.35 })
					end
				end
			end)
		end)
	end
	task.delay(14, function()
		for _, p in ipairs(folder:GetChildren()) do
			if p:IsA("BasePart") then
				TweenService:Create(p, TweenInfo.new(1.2), { Transparency = 1 }):Play()
			end
		end
		task.delay(1.3, function()
			folder:Destroy()
		end)
	end)
end

-- ขาหน้าเสือทะลุหลังคาลงมาเหนือหัว (~y 8) ตะปบกวาดซ้ายขวา ~2 วิ แล้วดึงกลับขึ้นไป
local function legInFX(at: Vector3, my: number)
	local cs = clawScale()
	local leg = Instance.new("Model")
	leg.Name = "SamingCeilingLeg"
	local shoulder = Instance.new("Part")
	shoulder.Name = "Pivot"
	shoulder.Size = Vector3.new(0.2, 0.2, 0.2)
	shoulder.Transparency = 1
	shoulder.Anchored = true
	shoulder.CanCollide = false
	shoulder.CanQuery = false
	shoulder.CanTouch = false
	shoulder.CastShadow = false
	shoulder.CFrame = CFrame.new(at)
	shoulder.Parent = leg
	leg.PrimaryPart = shoulder

	-- ห้อยลงจากระดับเพดาน (at.Y ~11.7) ให้ปลายเล็บอยู่ราว y 8 (เหนือหัวคนในร้านนิดหนึ่ง)
	-- SamingPaw 3D: +Z = ปลายเล็บ (+0.92*cs), -Z = แขน (-2.76*cs) -> หมุน +X 82° เล็บชี้ลงพื้น แขนยาวพาดขึ้นทะลุเพดานมิดชิด
	local drop = math.clamp(at.Y - 8.0, 2.8, 4.2)
	local pawY = -math.max(1.4, drop - 0.92 * cs)
	local pawCF = CFrame.new(at + Vector3.new(0, pawY, 0.12)) * CFrame.Angles(math.rad(82), 0, 0)
	local paw = pawAt(pawCF)
	if paw then
		for _, ch in ipairs(paw:GetChildren()) do
			ch.Parent = leg
		end
		paw:Destroy()
	end

	local baseCF = CFrame.new(at)
	leg:PivotTo(baseCF * CFrame.new(0, 4.2, 0))
	leg.Parent = Workspace

	sfx(ID.tear, at, { volume = 2.8, speed = 0.72, minD = 10, maxD = 120, low = 6 })
	sfx(ID.flex, at, { volume = 2.6, speed = 0.58, minD = 12, maxD = 140, low = 8 })
	sfx(ID.roarBig, at + Vector3.new(0, 1.0, 0), { volume = 2.6, speed = 0.82, minD = 12, maxD = 160, low = 6 })
	ShopFX.Shake(at, 2.8, 0.9, 4, 42)
	ShopFX.Swing(6)
	fovPunch(7.5)
	flicker({ 0.16, 0.08, 0.12, 0.06 })
	dropTinScraps(at, 7)

	local d, e = ShopFX.Dust(Vector3.new(4, 0.2, 4), Vector3.new(at.X, at.Y - 0.2, at.Z))
	e:Emit(45)

	task.spawn(function()
		-- กระแทกทะลุเพดานลงมาอย่างเร็ว (0.16 วิ)
		local t0 = os.clock()
		while os.clock() - t0 < 0.16 and token == my do
			local k = math.clamp((os.clock() - t0) / 0.16, 0, 1)
			local ease = 1 - (1 - k) ^ 3
			leg:PivotTo(baseCF * CFrame.new(0, 4.2 * (1 - ease), 0))
			RunService.RenderStepped:Wait()
		end
		-- ตะปบกวาดซ้ายขวา ~2 วิ
		local tSwipe = os.clock()
		local lastSwipe = 0
		while os.clock() - tSwipe < 2.0 and token == my do
			local k = os.clock() - tSwipe
			local roll = math.sin(k * 6.8) * math.rad(30)
			local pitch = math.cos(k * 4.5) * math.rad(14)
			local yaw = math.sin(k * 5.2) * math.rad(24)
			local bob = -math.abs(math.sin(k * 6.8)) * 0.22
			leg:PivotTo(baseCF * CFrame.new(0, bob, 0) * CFrame.Angles(pitch, yaw, roll))
			if k - lastSwipe > 0.48 then
				lastSwipe = k
				sfx(ID.scrape, at - Vector3.new(0, 2.2, 0), { volume = 1.4, speed = 1.35 + math.random() * 0.25, from = math.random() * 5, dur = 0.35, minD = 6, maxD = 55 })
				e:Emit(10)
				ShopFX.Shake(at, 0.65, 0.22, 4, 28)
				if math.random() < 0.5 then
					dropTinScraps(at, 2)
				end
			end
			RunService.RenderStepped:Wait()
		end
		-- ดึงขากลับขึ้นไปบนหลังคา (~0.32 วิ)
		sfx(ID.creak, at, { volume = 1.3, speed = 0.72, minD = 8, maxD = 60, low = 5 })
		sfx(ID.scrape, at, { volume = 1.3, speed = 1.15, from = 2.0, dur = 0.4, minD = 8, maxD = 60 })
		local fromCF = leg:GetPivot()
		local upCF = baseCF * CFrame.new(0, 4.5, 0)
		local t1 = os.clock()
		while os.clock() - t1 < 0.32 do
			local k = math.clamp((os.clock() - t1) / 0.32, 0, 1)
			leg:PivotTo(fromCF:Lerp(upCF, k * k))
			RunService.RenderStepped:Wait()
		end
		leg:Destroy()
		task.delay(3, function()
			d:Destroy()
		end)
	end)
end

-- ตะกุยระแนงรัว: ผนังไม้สั่นถี่ เสียงเล็บขูดรัว ขู่ ฝุ่นร่วง
local function frenzy(at: Vector3, inward: Vector3, my: number)
	local w = nearestWall(at)
	local rest = w and w.CFrame
	sfx(ID.snarl, at - inward, { volume = 1.8, speed = 0.78, minD = 8, maxD = 90, low = 5 })
	for i = 0, 6 do
		task.delay(i * 0.22, function()
			if token == my then
				sfx(ID.scrape, at, { volume = 1.5, speed = 1.45 + math.random() * 0.4, from = math.random() * 6, dur = 0.3, minD = 6, maxD = 60 })
			end
		end)
	end
	local dd, de = ShopFX.Dust(Vector3.new(3, 0.2, 3), Vector3.new(at.X + inward.X, CEIL, at.Z + inward.Z))
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < 1.55 and token == my do
			if w and rest then
				w.CFrame = rest + inward * (math.random() * 0.09 - 0.02) + Vector3.new(0, (math.random() - 0.5) * 0.03, 0)
			end
			if math.random() < 0.3 then
				de:Emit(3)
			end
			RunService.RenderStepped:Wait()
		end
		if w and rest and w.Parent then
			w.CFrame = rest
		end
		task.delay(3, function()
			dd:Destroy()
		end)
	end)
end

-- ไม้ระแนงหัก: เสียงไม้แตก ท่อนไม้ปลิวเข้ามาตกพื้น (ตรงที่ server วางท่อนค้างไว้)
local function plankFX(at: Vector3, inward: Vector3)
	sfx(ID.tear, at, { volume = 2.4, speed = 1.1, minD = 8, maxD = 90, dur = 0.8 })
	sfx(ID.flex, at, { volume = 1.2, speed = 1.6, minD = 8, maxD = 70 })
	ShopFX.Shake(at, 1.2, 0.4, 4, 25)
	local p = Instance.new("Part")
	p.Name = "FlyingPlank"
	p.Size = Vector3.new(0.42, 0.08, 1.9)
	p.Color = Color3.fromRGB(68, 56, 44)
	p.Material = Enum.Material.WoodPlanks
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CFrame = CFrame.new(at + inward * 0.2) * CFrame.Angles(math.rad(90), 0, 0)
	p.Parent = Workspace
	local mid = CFrame.new(at + inward * 1.3 + Vector3.new(0, 0.7, 0.4)) * CFrame.Angles(math.rad(40), math.rad(25), 0)
	local hit = Workspace:Raycast(Vector3.new(at.X + 2.3, 6.5, at.Z + 0.8), Vector3.new(0, -8, 0))
	local fy = if hit then hit.Position.Y else 2.6
	local land = CFrame.new(at.X + 2.3, fy + 0.06, at.Z + 0.8) * CFrame.Angles(0, math.rad(37), math.rad(4))
	TweenService:Create(p, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = mid }):Play()
	task.delay(0.16, function()
		TweenService:Create(p, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = land }):Play()
		task.delay(0.3, function()
			sfx(ID.creak, land.Position, { volume = 1.0, speed = 1.4, minD = 6, maxD = 50, dur = 0.5 })
			p:Destroy() -- ท่อนค้างของ server วางอยู่ตรงนี้แล้ว
		end)
	end)
	local d, e = ShopFX.Dust(Vector3.new(1.5, 0.2, 1.5), at + inward * 0.6)
	e:Emit(18)
	task.delay(3, function()
		d:Destroy()
	end)
end

-- อุ้งเท้า 3D จริงยื่นเข้ามาทางช่องไม้ที่หัก ตะปบอากาศซ้ายขวา ~1.8 วิ ปัดของกระเด็น แล้วดึงกลับ
local function pawIn(at: Vector3, inward: Vector3, my: number)
	local cs = clawScale()
	local base = CFrame.lookAt(at, at - inward) -- SamingPaw: +Z = ปลายเล็บ = ยื่นเข้าร้าน
	local paw = pawAt(base * CFrame.new(0, 0, -1.2 * cs))
	sfx(ID.snarl, at - inward * 1.5, { volume = 2.0, speed = 0.72, minD = 8, maxD = 100, low = 6 })
	sfx(ID.breath, at - inward * 1.2, { volume = 1.6, speed = 0.55, minD = 6, maxD = 40, low = 8, high = -16 })
	knockStuff(at, inward, 2)
	if not paw then
		return
	end
	task.spawn(function()
		local t0 = os.clock()
		local lastSwipe = 0
		while os.clock() - t0 < 1.8 and token == my do
			local k = os.clock() - t0
			local reach = math.clamp(k / 0.18, 0, 1)
			local yaw = math.sin(k * 7) * math.rad(36)
			paw:PivotTo(base * CFrame.new(0, 0, (-1.2 + reach * 2.3) * cs) * CFrame.Angles(math.rad(-6), yaw, 0))
			if k - lastSwipe > 0.45 then
				lastSwipe = k
				sfx(ID.scrape, at + inward, { volume = 1.1, speed = 1.7, from = math.random() * 5, dur = 0.25, minD = 6, maxD = 50 })
			end
			RunService.RenderStepped:Wait()
		end
		local from = paw:GetPivot()
		local t1 = os.clock()
		while os.clock() - t1 < 0.2 do
			paw:PivotTo(from:Lerp(base * CFrame.new(0, 0, -2.0 * cs), (os.clock() - t1) / 0.2))
			RunService.RenderStepped:Wait()
		end
		paw:Destroy()
	end)
end

-- พี่ชายกลายร่างเป็นเสือสมิงริมถนน: หมอกควันดำพวยพุ่งคลุมตัว + เสียงกระดูกลั่น/ครางต่ำ + คำรามก้องทุ่ง + ไฟฉายกะพริบ
local function transformFX(at: Vector3)
	sfx(ID.creak, at, { volume = 1.9, speed = 0.45, minD = 14, maxD = 160, low = 8 })
	sfx(ID.tear, at, { volume = 1.4, speed = 0.55, minD = 12, maxD = 140, low = 6, dur = 1.0 })
	sfx(ID.growlLong, at, { volume = 1.8, speed = 0.58, minD = 16, maxD = 200, low = 8, high = -10, dur = 2.0 })
	task.delay(0.78, function()
		sfx(ID.roarFar, at + Vector3.new(0, 1.5, 0), { volume = 2.4, speed = 0.84, minD = 50, maxD = 600, low = 5, high = -6 })
		ShopFX.Shake(at, 1.2, 0.75, 14, 90)
		flicker({ 0.1, 0.08, 0.14, 0.06 })
	end)

	-- หมอกควันดำคลุมจุดกลายร่าง (ไม่มีสีแดง/เลือด)
	local p = Instance.new("Part")
	p.Name = "SamingTransformMist"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = Vector3.new(4.5, 4.5, 4.5)
	p.Position = at
	p.Parent = Workspace

	local mist = Instance.new("ParticleEmitter")
	mist.Texture = "rbxasset://textures/particles/smoke_main.dds"
	mist.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(16, 14, 12)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(32, 30, 28)),
	})
	mist.LightInfluence = 0.4
	mist.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 2.2),
		NumberSequenceKeypoint.new(0.45, 5.8),
		NumberSequenceKeypoint.new(1, 7.5),
	})
	mist.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.85),
		NumberSequenceKeypoint.new(0.25, 0.15),
		NumberSequenceKeypoint.new(0.75, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	mist.Lifetime = NumberRange.new(1.4, 2.3)
	mist.Speed = NumberRange.new(0.8, 2.6)
	mist.SpreadAngle = Vector2.new(180, 180)
	mist.Drag = 1.6
	mist.Rotation = NumberRange.new(0, 360)
	mist.RotSpeed = NumberRange.new(-45, 45)
	mist.Rate = 48
	mist.Parent = p
	mist:Emit(32)

	-- แสงสลัวสีอำพันหม่นวาบสั้นๆ ในกลุ่มควันให้เห็นเงาร่างเปลี่ยนจากไกล
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(190, 155, 110)
	glow.Range = 22
	glow.Brightness = 0
	glow.Shadows = false
	glow.Parent = p
	TweenService:Create(glow, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 2.6 }):Play()
	task.delay(0.7, function()
		if glow.Parent then
			TweenService:Create(glow, TweenInfo.new(0.8, Enum.EasingStyle.Sine), { Brightness = 0 }):Play()
		end
	end)
	task.delay(1.45, function()
		if mist.Parent then
			mist.Rate = 0
		end
	end)
	task.delay(4.2, function()
		p:Destroy()
	end)
end

-- มุดหัวลอดใต้แผงเข้ามาในร้าน (ตัวเสือจริงฝั่ง server): คำรามระยะประชิด จอสั่นแรงสุด ไฟฉายกะพริบรัว
local function headIn(at: Vector3)
	roarUntil = os.clock() + 1.6
	sfx(ID.roarBig, at, { volume = 3.2, speed = 0.8, minD = 14, maxD = 220, low = 6 })
	sfx(ID.breath, at, { volume = 1.8, speed = 0.5, minD = 6, maxD = 40, low = 8, high = -16 })
	ShopFX.Shake(at, 3.2, 1.2, 4, 40)
	ShopFX.Swing(5)
	fovPunch(9)
	flicker({ 0.08, 0.06, 0.1, 0.05, 0.12 })
end

-- ---------------------------------------------------------------- รับคำสั่งจาก Server
fxRemote.OnClientEvent:Connect(function(kind: string, a: any, b: any, c: any, d: any)
	if type(kind) ~= "string" or kind:sub(1, 3) ~= "sm_" then
		return
	end
	local my = token
	if kind == "sm_warn" then
		-- หมาเห่าไกลๆ แล้วเงียบฉับกลางเสียง -> ถ้ายังเดินเป็นพี่ชาย (Mode == "brother") ยังไม่คำราม รอคำรามตอนกลายร่าง
		sfx(ID.bark, Vector3.new(-90, 6, -110), { volume = 1.5, minD = 80, maxD = 600, dur = 2.3, cut = true })
		task.delay(3.2, function()
			local g = tiger()
			if not (g and g:GetAttribute("Mode") == "brother") then
				sfx(ID.roarFar, Vector3.new(-60, 10, -150), { volume = 2.2, speed = 0.85, minD = 120, maxD = 800, low = 4, high = -10 })
			end
		end)
	elseif kind == "sm_transform" then
		roarUntil = os.clock() + 2.4
		transformFX(a)
	elseif kind == "sm_roar" then
		roarUntil = os.clock() + 2.2
		sfx(ID.roarFar, a, { volume = 2.0 * (b or 1), speed = 0.88, minD = 40, maxD = 500, low = 4, high = -8 })
	elseif kind == "sm_sniff" then
		sfx(ID.sniff, a, { volume = 1.1, speed = 0.8, minD = 6, maxD = 60, low = 4, high = -10 })
	elseif kind == "sm_growl" then
		sfx(ID.growlLong, a, { volume = 1.3 * (b or 1), speed = c or 0.7, minD = 10, maxD = 140, low = 6, high = -12 })
	elseif kind == "sm_eyes" then
		slatOuterX = a.X - b.X * 0.5 -- ผิวในระแนง - ความหนา (~0.44) - นิดหนึ่ง = หลังผิวนอกพอดี
		slatEyeMinY = a.Y - 1.2 -- ยืนขึ้นเกือบถึงระดับเป้าแล้วค่อยเห็นแสงตา
		eyesScene(a, b, my)
	elseif kind == "sm_jump" then
		sfx(ID.scrape, a + Vector3.new(0, 3, 0), { volume = 1.2, speed = 1.3, from = 4, dur = 0.7, minD = 6, maxD = 50 })
	elseif kind == "sm_land" then
		ShopFX.RoofSlam(a, b or 0.8)
	elseif kind == "sm_roof" then
		roof(a, b, c, my)
	elseif kind == "sm_ceiling" then
		ceiling(a, my)
	elseif kind == "sm_hush" then
		local owner = {}
		ShopFX.Hush(owner, true)
		hushUntil = os.clock() + (a or 3)
		task.delay(a or 3, function()
			ShopFX.Hush(owner, false)
		end)
	elseif kind == "sm_tear" then
		-- เล็บฉีกสังกะสี (รอยค้างทั้งคืนฝั่ง server)
		sfx(ID.tear, a, { volume = 2.2, speed = 0.85, minD = 6, maxD = 70, low = 4 })
		sfx(ID.scrape, a, { volume = 1.6, speed = 1.35, from = 5, dur = 0.9, minD = 6, maxD = 60, high = -2 })
	elseif kind == "sm_claws" then
		claws(a, b, c, d, my)
	elseif kind == "sm_morph" then
		morph(a)
	elseif kind == "sm_assault" then
		assault(a, my)
	elseif kind == "sm_leave" then
		sfx(ID.growlMed, a, { volume = 0.9, speed = 0.6, minD = 10, maxD = 120, low = 6, high = -16 })
	elseif kind == "sm_caught" then
		roarUntil = os.clock() + 2.5
		endedAngry = true
		sfx(ID.roarBig, a, { volume = 2.6, speed = 0.92, minD = 16, maxD = 200, low = 4, high = -2 })
	elseif kind == "sm_ram" then
		ramFX(a, b, c)
	elseif kind == "sm_ripwall" then
		ripWallFX(a, b, c, d)
	elseif kind == "sm_stomp" then
		stompFX(a)
	elseif kind == "sm_legin" then
		legInFX(a, my)
	elseif kind == "sm_deafen" then
		deafen(a, b or 2.5)
	elseif kind == "sm_frenzy" then
		frenzy(a, b, my)
	elseif kind == "sm_plank" then
		plankFX(a, b)
	elseif kind == "sm_paw" then
		pawIn(a, b, my)
	elseif kind == "sm_headin" then
		headIn(a)
	elseif kind == "sm_catch" then
		catchStart(a)
	elseif kind == "sm_drag" then
		catchDrag()
	elseif kind == "sm_wake" then
		catchCleanup(true)
	elseif kind == "sm_lethal_hit" then
		lethalHit(a)
	elseif kind == "sm_lethal_drag" then
		lethalDrag(a)
	elseif kind == "sm_lethal_eyes" then
		lethalEyes()
	elseif kind == "sm_lethal_black" then
		lethalBlack()
	elseif kind == "sm_lethal_end" then
		lethalCleanup(false)
	elseif kind == "sm_rip" then
		-- เสือกระชากแผงเปิด (ทุกคนได้ยิน): เหล็กครูดรางดังสุด + คำราม
		local props = Workspace:FindFirstChild("InteractiveProps")
		local door = props and props:FindFirstChild("ShutterDoor")
		if door then
			local s = SoundBank.CreateSound("ShutterOpenPull", door, 140)
			if s then
				s.Volume *= 2
				s.PlaybackSpeed *= 1.3
				s:Play()
				task.delay(4, function()
					s:Destroy()
				end)
			end
		end
		sfx(ID.roarBig, a - Vector3.new(0, 0, 2), { volume = 2.6, speed = 0.85, minD = 18, maxD = 220, low = 5 })
		ShopFX.Shake(a, 1.6, 0.7, 4, 40)
	end
end)

-- ---------------------------------------------------------------- เริ่ม / จบเหตุการณ์
local function onBigEvent()
	local now = remotes:GetAttribute("BigEvent")
	if now == "Saming" and not running then
		running = true
		endedAngry = false
		token += 1
		local my = token
		scanWalls()
		-- แสงจันทร์ติดตอนมันเริ่มเลียบร้าน (Mode ไม่ใช่ warn)
		task.spawn(function()
			while token == my do
				local g = tiger()
				local mode = g and g:GetAttribute("Mode")
				if mode and mode ~= "warn" and mode ~= "brother" then
					moonOn()
					break
				end
				task.wait(0.25)
			end
		end)
		task.spawn(prowlLoop, my)
		task.spawn(groanLoop, my)
	elseif now ~= "Saming" and running then
		running = false
		token += 1
		moonOff()
		stopBeds()
		-- รอดแล้ว: หมาเห่ากลับมาไกลๆ (สัญญาณว่ามันไปจริง)
		if not endedAngry then
			task.delay(2.5, function()
				sfx(ID.bark, Vector3.new(-90, 6, -110), { volume = 1.4, minD = 60, maxD = 400, dur = 6 })
				task.wait(4.5)
				sfx(ID.bark, Vector3.new(110, 6, 90), { volume = 1.0, speed = 0.92, minD = 60, maxD = 400, dur = 6 })
			end)
		end
	end
end
remotes:GetAttributeChangedSignal("BigEvent"):Connect(onBigEvent)
onBigEvent()

-- ---------------------------------------------------------------- รอยเล็บค้างทั้งคืน (Workspace.SamingDamage จาก server) เปลี่ยนตามไฟร้าน
--   ไฟร้านเปิด = ในร้านสว่างกว่าข้างนอก: รอยเป็นช่องมืด / ลำแสงจันทร์จากรูหลังคาหาย
--   ไฟร้านดับ = แสงจันทร์ลอดรอยเรืองขึ้นมา · กระสือบินวนอยู่ = แสงส้มลอดรอยแทน (ผู้ใช้ 2026-12-07)
local SCAR_DARK = Color3.fromRGB(10, 9, 8)
local SCAR_MOON = Color3.fromRGB(108, 126, 152)
local SCAR_KRASUE = Color3.fromRGB(255, 130, 60)
local scarTick = 0
local scarState = ""
RunService.Heartbeat:Connect(function(dt)
	scarTick += dt
	if scarTick < 0.3 then
		return
	end
	scarTick = 0
	local dmg = Workspace:FindFirstChild("SamingDamage")
	if not dmg then
		scarState = ""
		return
	end
	local lit = ShopFX.LightsOn()
	local krasue = remotes:GetAttribute("BigEvent") == "Krasue"
	local state = (if lit then "lit" elseif krasue then "krasue" else "moon") .. "|" .. #dmg:GetChildren()
	if state == scarState then
		return
	end
	scarState = state
	local glow = if krasue then SCAR_KRASUE else SCAR_MOON
	for _, d in ipairs(dmg:GetChildren()) do
		if d:IsA("BasePart") and (d.Name == "ClawTear" or d.Name == "ClawHole") then
			if lit then
				d.Material = Enum.Material.SmoothPlastic
				TweenService:Create(d, TweenInfo.new(0.6), { Color = SCAR_DARK, Transparency = 0 }):Play()
			else
				d.Material = Enum.Material.Neon
				TweenService:Create(d, TweenInfo.new(1.6, Enum.EasingStyle.Sine), { Color = glow, Transparency = 0.68 }):Play()
			end
		elseif d:IsA("BasePart") and d.Name == "MoonShaft" then
			TweenService:Create(d, TweenInfo.new(1.2), { Transparency = if lit then 1 else 0.965, Color = glow }):Play()
		elseif d:IsA("BasePart") and d.Name == "MoonShaftLight" then
			local l = d:FindFirstChildWhichIsA("SpotLight")
			if l then
				l.Color = glow
				TweenService:Create(l, TweenInfo.new(1.2), { Brightness = if lit then 0 else 0.9 }):Play()
			end
		end
	end
end)

-- กันค้าง: ถ้าตัวเสือหายไปแต่ BigEvent ยังค้าง (error ฝั่ง server) ดับแสงจันทร์
RunService.Heartbeat:Connect(function()
	if moonFolder and not tiger() and remotes:GetAttribute("BigEvent") ~= "Saming" then
		moonOff()
	end
end)

-- ตาลอดช่องระแนง (ฉาก eyes): ตาจริงอยู่ลึกหลังระแนง ~1.2 studs ช่องไม้แคบ มองจากในร้านแทบไม่เห็น (ทดสอบ 2026-12-07)
--   -> แสงตาเกาะหลังผิวนอกระแนงพอดี ตามความสูง/แนวของตาจริงทุกเฟรม (ช่องไม้วัดไว้ให้ตรงตาสองดวงแล้ว server EYES_Z)
local slatEyes: { BasePart } = {}
-- ฉาก eyes: กล้องเห็นตาจริงโดยตรง (เช่นลอดช่องมุมระหว่างระแนงกับสังกะสี) -> เปิดแสงตาบนตัวเสือ ปิดตาลอดช่องไม้ (ทีละชุด ไม่ซ้อน)
local realEyesOn = false
-- แผ่นผนังไม้ระแนงข้างสะพานไฟ (ฉาก eyes ของ server/SamingEvent: z ~12.5-18.5 ที่ x ≈ -16.3)
local slatPanelCache: BasePart? = nil
local function slatPanel(): BasePart?
	if slatPanelCache and slatPanelCache.Parent then
		return slatPanelCache
	end
	local env = Workspace:FindFirstChild("MapEnvironment")
	local best, bd = nil, math.huge
	for _, d in ipairs(env and env:GetDescendants() or {}) do
		if d.Name == "WoodPlankWallPanel" and d:IsA("BasePart") then
			local dist = (d.Position - Vector3.new(-16.3, 7.5, 15.5)).Magnitude
			if dist < bd then
				best, bd = d, dist
			end
		end
	end
	slatPanelCache = if bd < 4 then best else nil
	return slatPanelCache
end
-- เส้น a->b ทะลุแผ่น (กล่องบาง) ไหม: ตัดระนาบกลางแกนที่บางที่สุด แล้วอยู่ในขอบแผ่น (หดขอบเข้า inset)
local function crossesPanel(panel: BasePart, a: Vector3, b: Vector3, inset: number): boolean
	local la, lb = panel.CFrame:PointToObjectSpace(a), panel.CFrame:PointToObjectSpace(b)
	local s = panel.Size
	local axes = { "X", "Y", "Z" }
	local thin = if s.X <= s.Y and s.X <= s.Z then 1 elseif s.Y <= s.Z then 2 else 3
	local A, Bv = (la :: any)[axes[thin]], (lb :: any)[axes[thin]]
	if (A > 0) == (Bv > 0) then
		return false
	end
	local p = la + (lb - la) * (A / (A - Bv))
	for i = 1, 3 do
		if i ~= thin and math.abs((p :: any)[axes[i]]) > (s :: any)[axes[i]] / 2 - inset then
			return false
		end
	end
	return true
end
local function clearSlatEyes()
	for _, p in ipairs(slatEyes) do
		p:Destroy()
	end
	table.clear(slatEyes)
end
RunService.RenderStepped:Connect(function()
	local g = if running then tiger() else nil
	if not (g and slatOuterX and g:GetAttribute("Mode") == "eyes") then
		if #slatEyes > 0 then
			clearSlatEyes()
		end
		return
	end
	local real = {}
	for _, d in ipairs(g:GetDescendants()) do
		if d.Name == "Eye" and d:IsA("BasePart") then
			table.insert(real, d)
		end
	end
	-- ตาจริงห่างกัน ~0.54 แต่ช่องไม้ห่าง ~0.8: วางแสงตาสองดวงลงสองช่องที่ติดกันใกล้กลางตาที่สุด (เห็นครบทั้งคู่)
	table.sort(real, function(a, b)
		return a.Position.Z < b.Position.Z
	end)
	local slotZ: { number } = {}
	if #real == 2 then
		local mid = (real[1].Position.Z + real[2].Position.Z) / 2
		local best, bd = 1, math.huge
		for i = 1, #SLAT_GAPS - 1 do
			local d = math.abs((SLAT_GAPS[i] + SLAT_GAPS[i + 1]) / 2 - mid)
			if d < bd then
				best, bd = i, d
			end
		end
		slotZ = { SLAT_GAPS[best], SLAT_GAPS[best + 1] }
	end
	for i, e in ipairs(real) do
		local p = slatEyes[i]
		if not p then
			p = Instance.new("Part")
			p.Name = "SamingSlatEye"
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.Transparency = 1
			p.Size = Vector3.new(0.1, 0.1, 0.1)
			p.Parent = Workspace
			-- ตาเม็ดอัลมอนด์เหมือนแสงตาบนตัวเสือ (server/SamingEvent eyeShine): ฟุ้งส้มจาง + แกนเหลืองนวล หางตาเชิด
			local bb = Instance.new("BillboardGui")
			local cs = clawScale() -- ตาโตตามตัวแต่ไม่เต็ม 2 เท่า (ช่องไม้กว้าง ~0.8)
			bb.Size = UDim2.new(0.22 * cs, 4, 0.13 * cs, 2)
			bb.LightInfluence = 0
			bb.Brightness = 1.8
			bb.MaxDistance = 50
			bb.Adornee = p
			bb.Parent = p
			local f = Instance.new("Frame")
			f.Size = UDim2.fromScale(1, 1)
			f.BackgroundColor3 = Color3.fromRGB(255, 140, 25)
			f.BackgroundTransparency = 0.72
			f.BorderSizePixel = 0
			f.Rotation = if i == 1 then -12 else 12
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(1, 0)
			c.Parent = f
			local core = Instance.new("Frame")
			core.AnchorPoint = Vector2.new(0.5, 0.5)
			core.Position = UDim2.fromScale(0.5, 0.52)
			core.Size = UDim2.fromScale(0.62, 0.5)
			core.BackgroundColor3 = Color3.fromRGB(255, 226, 150)
			core.BackgroundTransparency = 0.08
			core.BorderSizePixel = 0
			local c2 = Instance.new("UICorner")
			c2.CornerRadius = UDim.new(1, 0)
			c2.Parent = core
			core.Parent = f
			f.Parent = bb
			slatEyes[i] = p
		end
		-- ยังไม่ยืนขึ้นถึงระดับตาคน = ซ่อน (ตอนสี่ขาตาอยู่ต่ำหลังผนังทึบ)
		p.Position = Vector3.new(slatOuterX :: number, e.Position.Y, slotZ[i] or e.Position.Z)
		local bb = p:FindFirstChildOfClass("BillboardGui")
		if bb then
			bb.Enabled = e.Position.Y > slatEyeMinY and not realEyesOn
		end
	end
end)

-- แสงตาตัวเสือ (BillboardGui หันหากล้องเสมอ): เห็นเฉพาะตอนเสือหันหน้ามาทางเรา และไม่มีของบังระหว่างกล้องกับหัวมัน
local eyeParams = RaycastParams.new()
eyeParams.FilterType = Enum.RaycastFilterType.Exclude
local eyeTick = 0
RunService.RenderStepped:Connect(function(dt)
	if not running then
		return
	end
	eyeTick += dt
	if eyeTick < 0.1 then
		return
	end
	eyeTick = 0
	local g = tiger()
	local head = g and g:FindFirstChild("Head", true)
	local bb = head and head:FindFirstChild("EyeGlow")
	local cam = Workspace.CurrentCamera
	if not (bb and cam) then
		return
	end
	local toCam = cam.CFrame.Position - head.Position
	local facing = head.CFrame.LookVector:Dot(toCam.Unit) > 0.15
	local clear = true
	-- ฉากหน้าแนบระแนง / หน้าชิดแผง: ให้ผนังบังตาเองตามความลึกภาพ (เห็นเฉพาะลอดช่องไม้/ช่องใต้แผง) ไม่ตัดทิ้งทั้งดวงเพราะรังสีโดนไม้
	local mode = g:GetAttribute("Mode")
	if mode == "brother" then
		bb.Enabled = false
		return
	end
	-- ช็อตหน้าเสือระยะประชิด: แสงตาเล็กลง/หรี่ลง ไม่งั้นเป็นแท่งไฟใหญ่ทับหน้า
	local close = catchMode == "face"
	local ts = tigerScale()
	local wantSize = if close then UDim2.fromScale(0.4 * ts, 0.08 * ts) else UDim2.new(0.75 * ts, 7, 0.17 * ts, 2)
	if bb:IsA("BillboardGui") and bb.Size ~= wantSize then
		bb.Size = wantSize
		bb.Brightness = if close then 0.7 else 1.5
	end
	if close then
		bb.Enabled = true
		return
	end
	if mode == "eyes" then
		-- ฉากระแนง: ปกติใช้แสงตาลอดช่องไม้ (SamingSlatEye) ปิดแสงตาบนตัวเสือ
		--   (ผู้ใช้ 2026-12-08: เปิดทั้งคู่ = เห็นตาหลายดวงลอดช่องไม้)
		--   แต่ถ้ามองเห็นตาจริงตรงๆ (ผู้ใช้ 2026-12-08: เห็นหัวลอดช่องมุมผนังแต่ตาไม่มีแสง) ใช้แสงตาบนตัวแทน
		--   ระแนง/สังกะสีบิดเป็น MeshPart ที่ collider ทึบเกินรูปจริง (Raycast โดนทั้งที่ตาเห็นช่อง) -> ไม่ใช้ Raycast
		--   ใช้รูปแผ่นระแนงแทน: เส้นกล้อง->ตาผ่านแผ่นระแนง = ใช้ตาลอดช่องไม้ (แสงตาบนตัวจะโผล่เป็นเสี้ยวหลายช่อง)
		--   ไม่ผ่านแผ่นระแนง (ช่องมุมผนัง/เหนือระแนง) = เปิดแสงตาบนตัว ถ้าสังกะสีบังจริงความลึกภาพก็ซ่อนให้เอง
		--   มองเฉียงเกิน 35° (ผู้ใช้ 2026-12-08 ยืนมุมร้าน เห็นหัวลอดช่องใหญ่แต่ไม่มีแสงตา): ตาลอดช่องไม้ถูกความหนาไม้บัง
		--   -> ใช้แสงตาบนตัวแทน (มุมเฉียงช่องไม้แคบจนไม่เห็นเป็นเสี้ยวหลายช่อง)
		local see = false
		local panel = slatPanel()
		if facing and panel then
			local camPos = cam.CFrame.Position
			local n = panel.CFrame.LookVector
			local thinX = panel.Size.X <= panel.Size.Y and panel.Size.X <= panel.Size.Z
			if thinX then
				n = panel.CFrame.RightVector
			elseif panel.Size.Y <= panel.Size.Z then
				n = panel.CFrame.UpVector
			end
			see = true
			for _, d in ipairs(g:GetDescendants()) do
				if d.Name == "Eye" and d:IsA("BasePart") then
					local straight = math.abs((d.Position - camPos).Unit:Dot(n)) > math.cos(math.rad(35))
					if d.Position.Y <= slatEyeMinY or (straight and crossesPanel(panel, camPos, d.Position, 0.35)) then
						see = false
						break
					end
				end
			end
		end
		realEyesOn = see
		bb.Enabled = see
		return
	end
	realEyesOn = false
	if mode == "assault" then
		-- ก้มหัวจ่อช่องใต้แผง หัวไม่ได้หันตรงมาที่กล้อง: เปิดแสงตาเสมอ แผงบังเองตามความลึกภาพ
		bb.Enabled = true
		return
	end
	if facing then
		local filter = { g }
		local ch = Players.LocalPlayer and Players.LocalPlayer.Character
		if ch then
			table.insert(filter, ch)
		end
		eyeParams.FilterDescendantsInstances = filter
		local hit = Workspace:Raycast(head.Position, toCam, eyeParams)
		clear = hit == nil
	end
	bb.Enabled = facing and clear
end)

-- ---------------------------------------------------------------- ท่ากระดูกตัวจริง (ServerStorage.GhostTemplates.Saming, 2026-12-07)
-- server ขยับทั้งตัว (PivotTo / ยืนสองขา = หมุนรอบเท้าหลัง, attribute Rear) · ตรงนี้ขยับกระดูกบนเครื่องนี้ (Bone.Transform):
--   เดิน = ขาก้าวทแยง (หน้าซ้าย+หลังขวา) ตามความเร็วจริงของตัว · หางแกว่งตลอด (ช่วงบุกแผงแกว่งแรง)
--   ยืนสองขา = ขาหน้าพับขึ้นแนบผนัง ขาหลังตั้งตรง ก้มคอให้หน้ามองตรงเข้าระแนง · บุกแผง = ก้มหัวต่ำจ่อช่องใต้แผง
--   คำราม = เงยหัว (sm_roar / sm_caught / เริ่มบุกแผง)
-- แกนกระดูก (ทดสอบใน Studio): หมุน X บวก = ขาเหวี่ยงไปหลัง / คอก้มลง · หมุน Z = หางแกว่งซ้ายขวา
local boneModel: Model? = nil
local B: { [string]: Bone } = {}
local cur: { [string]: Vector3 } = {}
local walkPhase = 0
local lastHalf = 0
local lastRootPos: Vector3? = nil
local speedS = 0
local function boneTarget(name: string, x: number, y: number, z: number, tgt: { [string]: Vector3 })
	tgt[name] = Vector3.new(x, y, z)
end
RunService.RenderStepped:Connect(function(dt)
	if not running then
		lastRootPos = nil
		return
	end
	local g = tiger()
	local m = g and g:FindFirstChild("Saming")
	local body = m and m:FindFirstChild("Body")
	if not (g and m and body and body:IsA("MeshPart")) then
		return
	end
	if boneModel ~= m then
		boneModel = m :: Model
		table.clear(B)
		table.clear(cur)
		for _, b in ipairs(body:GetDescendants()) do
			if b:IsA("Bone") then
				B[b.Name] = b
			end
		end
	end
	local root = (m :: Model).PrimaryPart
	if not root then
		return
	end
	local pos = root.Position
	local v = 0
	if lastRootPos and dt > 0 then
		local d = pos - lastRootPos
		v = Vector3.new(d.X, 0, d.Z).Magnitude / dt
	end
	lastRootPos = pos
	speedS += (math.min(v, 32) - speedS) * math.clamp(dt * 6, 0, 1)
	local mode = g:GetAttribute("Mode")
	if mode == "brother" then
		lastRootPos = nil
		return
	end
	local rear = g:GetAttribute("Rear") or 0
	local t = os.clock()
	local tgt: { [string]: Vector3 } = {}

	-- เดิน (ก้าวละ ~2.4 studs ต่อขนาด 1: ตัวใหญ่ก้าวยาว จังหวะขาช้าลง ไม่ไถลพื้น)
	--   วิ่งเร็ว (พุ่งชน/วิ่งอ้อมเพิง): ช่วงก้าวยาวขึ้นแบบควบ ขาไม่รัวเกินจริง · ทุกครึ่งรอบก้าว = ฝีเท้าหนัก (เร็วเกิน 9)
	local scale = g:GetAttribute("Scale")
	local strideLen = 2.4 * (if type(scale) == "number" then scale else 1) * (1 + math.max(0, speedS - 6) / 8)
	walkPhase += speedS / strideLen * 2 * math.pi * dt
	local half = math.floor(walkPhase / math.pi)
	if half ~= lastHalf then
		lastHalf = half
		if speedS > 9 then
			heavyStep(pos, speedS)
		end
	end
	local amp = math.clamp(speedS / 4, 0, 1)
	local sw = math.rad(24) * amp
	local lift = math.rad(34) * amp
	for _, leg in ipairs({ { "Front", ".L", 0 }, { "Back", ".R", 0 }, { "Front", ".R", math.pi }, { "Back", ".L", math.pi } }) do
		local p = walkPhase + leg[3]
		local pre, side = leg[1], leg[2]
		boneTarget(pre .. "Upper" .. side, -sw * math.sin(p), 0, 0, tgt)
		boneTarget(pre .. "Lower" .. side, lift * math.max(0, math.cos(p)), 0, 0, tgt)
		boneTarget(pre .. "Paw" .. side, -0.4 * lift * math.max(0, math.cos(p)), 0, 0, tgt)
	end
	boneTarget("Hips", math.rad(1.5) * amp * math.sin(2 * walkPhase), 0, 0, tgt)
	boneTarget("Neck", -math.rad(2) * amp * math.sin(2 * walkPhase), 0, 0, tgt)
	boneTarget("Head", 0, math.rad(6) * math.sin(t * 0.7), 0, tgt) -- หันมองช้าๆ

	-- หาง
	local lash = if mode == "assault" or mode == "angry" then 2.2 else 1
	for i = 1, 4 do
		local a = math.rad(5 + i * 3) * lash * math.sin(t * 1.3 * lash - i * 0.6)
		boneTarget("Tail" .. i, 0, 0, a, tgt)
	end

	-- ยืนสองขา (หน้าแนบระแนง)
	if rear > 0.05 then
		local k = math.clamp(rear / math.rad(60), 0, 1)
		for _, side in ipairs({ ".L", ".R" }) do
			boneTarget("FrontUpper" .. side, rear * 0.6, 0, 0, tgt) -- พับขาหน้าเข้าหาอก (ไม่ยื่นทะลุระแนง: ทดสอบ 2026-12-07)
			boneTarget("FrontLower" .. side, math.rad(70) * k, 0, 0, tgt)
			boneTarget("FrontPaw" .. side, -math.rad(20) * k, 0, 0, tgt)
			boneTarget("BackUpper" .. side, -rear * 0.75, 0, 0, tgt)
			boneTarget("BackLower" .. side, rear * 0.35, 0, 0, tgt)
			boneTarget("BackPaw" .. side, rear * 0.35, 0, 0, tgt)
		end
		boneTarget("Neck", rear * 0.45, 0, 0, tgt)
		boneTarget("Head", rear * 0.15, 0, 0, tgt)
		boneTarget("Tail1", 0, 0, math.rad(6) * math.sin(t * 1.3), tgt)
	end
	-- บุกแผง: ก้มหัวจ่อช่องใต้แผง ย่อขาหน้า
	if mode == "assault" then
		if rear < -0.25 then
			-- มุดหัวลอดใต้แผง (server ก้มทั้งตัวรอบเท้าหลัง): เงยคอชดเชยให้หน้าตรงเข้าร้าน พับขาหน้าใต้อก
			boneTarget("Neck", rear * 0.8, 0, 0, tgt)
			boneTarget("Head", rear * 0.2, 0, 0, tgt)
			for _, side in ipairs({ ".L", ".R" }) do
				boneTarget("FrontUpper" .. side, -rear * 1.1, 0, 0, tgt)
				boneTarget("FrontLower" .. side, math.rad(55), 0, 0, tgt)
			end
		else
			boneTarget("Neck", math.rad(24), 0, 0, tgt)
			boneTarget("Head", math.rad(10), 0, 0, tgt)
			for _, side in ipairs({ ".L", ".R" }) do
				boneTarget("FrontUpper" .. side, -math.rad(12), 0, 0, tgt)
				boneTarget("FrontLower" .. side, math.rad(26), 0, 0, tgt)
			end
		end
	end
	-- คำราม: เงยหัว (บุกแผงยังก้มอยู่แต่เงยขึ้นบ้าง)
	--   คนที่โดนจับ (catchMode) ไม่เงย: ช็อตหน้าเสือต้องจ้องตรงมาที่กล้อง ตา/แสงตา/จุดเล็งกล้องตรงกัน
	if t < roarUntil and not catchMode then
		local up = if mode == "assault" then math.rad(14) else math.rad(30)
		local n = tgt.Neck or Vector3.zero
		tgt.Neck = Vector3.new(n.X - up, n.Y, n.Z)
		local h = tgt.Head or Vector3.zero
		tgt.Head = Vector3.new(h.X - up * 0.5, h.Y, h.Z)
	end

	local k = math.clamp(dt * 9, 0, 1)
	for name, b in pairs(B) do
		local want = tgt[name] or Vector3.zero
		local c = cur[name] or Vector3.zero
		c = c + (want - c) * k
		cur[name] = c
		b.Transform = CFrame.Angles(c.X, c.Y, c.Z)
	end
end)
