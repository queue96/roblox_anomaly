--!strict
-- src/trailer/client/TrailerDirector.client.luau
-- ทำงานเฉพาะใน PumpLotTrailer.rbxl (Rojo พอร์ต 34874 · แยกจากเกมจริง 100%)
-- เพลงหลัก: pump_trailer (rbxassetid://78034703969574) · ไม่มีเลือด · ไม่มีโลโก้ Roblox
-- กดปุ่ม 🎬 ถ่ายทีเซอร์ มุมซ้ายบน หรือกด F6 เปิดแผง · F7 เริ่มถ่ายเต็มเรื่อง · Esc หยุดและคืนกล้องปกติ
local RunService = game:GetService("RunService")
if not RunService:IsStudio() then
	return
end

local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local TrailerCmd = remotes:WaitForChild("TrailerCmd", 15) :: RemoteEvent?
if not TrailerCmd then
	return
end

-- ---------------------------------------------------------------- คลังเสียง (ใช้ trailer_2 เป็นค่าเริ่มต้น + สลับเทียบ trailer_1 / pump_trailer บนแผง F6 ได้!)
local MUSIC_TRACKS = {
	{ name = "trailer_2", id = "rbxassetid://118951834420122", speed = 0.72, cutHigh = true },
	{ name = "trailer_1", id = "rbxassetid://72504124940855", speed = 0.80, cutHigh = false },
	{ name = "pump_trailer", id = "rbxassetid://78034703969574", speed = 0.80, cutHigh = false },
}
local musicTrackIdx = 1 -- เริ่มต้นที่ trailer_2 (118951834420122)

local AUDIO = {
	MainMusic = MUSIC_TRACKS[1].id,
	Crickets = "rbxassetid://9112764023",
	EerieWind = "rbxassetid://9114244841",
	CarEngine = "rbxassetid://74974322876141",
	IncenseHiss = "rbxassetid://9116496074",
	PowerCut = "rbxassetid://8109376048",
	ElectricShock = "rbxassetid://112638971195468",
	RadioSong = "rbxassetid://101156490081905",
	Chant = "rbxassetid://118042869785522",
	GhostShowtime = "rbxassetid://123185428314556",
	ShutterSlam = "rbxassetid://8109376048",
	KrasueSong = "rbxassetid://72341782473672",
	PretShriek = "rbxassetid://83832562118605",
	BreathSlow = "rbxassetid://75664285683608",
	PraySummon = "rbxassetid://111442887245112",
}

-- พรีโหลดเพลงหลัก + แม่แบบผีไว้ใน GPU ล่วงหน้า จะได้ไม่เห็นผี/ชิ้นส่วนค่อยๆ โผล่ตอนตัดช็อต!
task.spawn(function()
	local list: { Instance } = {}
	for _, tr in ipairs(MUSIC_TRACKS) do
		local pre = Instance.new("Sound")
		pre.SoundId = tr.id
		table.insert(list, pre)
	end
	for _, sfxId in ipairs({ AUDIO.PowerCut, AUDIO.ElectricShock }) do
		local pre = Instance.new("Sound")
		pre.SoundId = sfxId
		table.insert(list, pre)
	end
	local gm = ReplicatedStorage:FindFirstChild("GhostModels")
	if gm then
		for _, d in ipairs(gm:GetDescendants()) do
			table.insert(list, d)
		end
	end
	pcall(function()
		ContentProvider:PreloadAsync(list)
	end)
	for _, pre in ipairs(list) do
		if pre:IsA("Sound") and pre.Parent == nil then
			pre:Destroy()
		end
	end
end)

local soundFolder = Instance.new("Folder")
soundFolder.Name = "TrailerAudio"
soundFolder.Parent = SoundService

local sfxFolder = Instance.new("Folder")
sfxFolder.Name = "TrailerSFX"
sfxFolder.Parent = soundFolder

local function stopAllTrailerSounds()
	for _, s in ipairs(soundFolder:GetDescendants()) do
		if s:IsA("Sound") then
			s:Stop()
			s:Destroy()
		end
	end
end

local function stopShotSFX()
	for _, s in ipairs(sfxFolder:GetChildren()) do
		if s:IsA("Sound") then
			s:Stop()
		end
		s:Destroy()
	end
end

-- โหมดเสียงดนตรีล้วน (ตัดเสียงเกม/เสียงผีออกทั้งหมด ยกเว้นเสียงเอฟเฟกต์ที่ระบุ allowInMusicOnly = true เช่น เสียงไฟดับ!)
local MUSIC_ONLY = true

local function playAudio(id: string, volume: number, speed: number?, looped: boolean?, fadeIn: number?, isBed: boolean?, rawEQ: boolean?, allowInMusicOnly: boolean?): Sound?
	if MUSIC_ONLY and not isBed and not allowInMusicOnly then
		return nil
	end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.PlaybackSpeed = speed or 1.0
	s.Looped = looped == true
	s.Volume = if fadeIn and fadeIn > 0 then 0 else volume
	s.Parent = if isBed then soundFolder else sfxFolder
	if not rawEQ then
		local eq = Instance.new("EqualizerSoundEffect")
		eq.LowGain = 3
		eq.MidGain = 0
		eq.HighGain = -6
		eq.Parent = s
	end
	s:Play()
	if fadeIn and fadeIn > 0 then
		TweenService:Create(s, TweenInfo.new(fadeIn, Enum.EasingStyle.Sine), { Volume = volume }):Play()
	end
	if not looped then
		s.Ended:Connect(function()
			s:Destroy()
		end)
	end
	return s
end

local function fadeSound(s: Sound?, toVol: number, dur: number, destroyAfter: boolean?)
	if not s or not s.Parent then
		return
	end
	local tw = TweenService:Create(s, TweenInfo.new(dur, Enum.EasingStyle.Sine), { Volume = toVol })
	tw:Play()
	if destroyAfter then
		tw.Completed:Connect(function()
			if s.Parent then
				s:Stop()
				s:Destroy()
			end
		end)
	end
end

-- ---------------------------------------------------------------- UI ภาพยนตร์ (ไม่มีโลโก้ Roblox!)
local cinemaGui = Instance.new("ScreenGui")
cinemaGui.Name = "TrailerCinemaOverlay"
cinemaGui.IgnoreGuiInset = true
cinemaGui.ScreenInsets = Enum.ScreenInsets.None
cinemaGui.ResetOnSpawn = false
cinemaGui.DisplayOrder = 200
cinemaGui.Enabled = false
cinemaGui.Parent = playerGui

local function makeBar(top: boolean): Frame
	local f = Instance.new("Frame")
	f.Name = if top then "LetterboxTop" else "LetterboxBottom"
	f.BackgroundColor3 = Color3.new(0, 0, 0)
	f.BorderSizePixel = 0
	f.AnchorPoint = Vector2.new(0, if top then 0 else 1)
	f.Position = UDim2.fromScale(0, if top then 0 else 1)
	f.Size = UDim2.fromScale(1, 0.115)
	f.ZIndex = 20
	f.Parent = cinemaGui
	return f
end
local barTop = makeBar(true)
local barBottom = makeBar(false)

local function makeVig(name: string, pos: UDim2, anchor: Vector2, size: UDim2, rot: number)
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = anchor
	f.Position = pos
	f.Size = size
	f.BackgroundColor3 = Color3.fromRGB(2, 6, 9)
	f.BackgroundTransparency = 0.25
	f.BorderSizePixel = 0
	f.ZIndex = 5
	f.Parent = cinemaGui
	local g = Instance.new("UIGradient")
	g.Rotation = rot
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.45, 0.42),
		NumberSequenceKeypoint.new(1, 1),
	})
	g.Parent = f
	return f
end
makeVig("VigT", UDim2.fromScale(0, 0), Vector2.new(0, 0), UDim2.fromScale(1, 0.26), 90)
makeVig("VigB", UDim2.fromScale(0, 1), Vector2.new(0, 1), UDim2.fromScale(1, 0.26), 270)
makeVig("VigL", UDim2.fromScale(0, 0), Vector2.new(0, 0), UDim2.fromScale(0.22, 1), 0)
makeVig("VigR", UDim2.fromScale(1, 0), Vector2.new(1, 0), UDim2.fromScale(0.22, 1), 180)

local sightFlash = Instance.new("Frame")
sightFlash.Name = "SightFlash"
sightFlash.Size = UDim2.fromScale(1, 1)
sightFlash.BackgroundColor3 = Color3.fromRGB(14, 30, 38)
sightFlash.BackgroundTransparency = 1
sightFlash.BorderSizePixel = 0
sightFlash.ZIndex = 12
sightFlash.Parent = cinemaGui

local blackCurtain = Instance.new("Frame")
blackCurtain.Name = "BlackCurtain"
blackCurtain.Size = UDim2.fromScale(1, 1)
blackCurtain.BackgroundColor3 = Color3.new(0, 0, 0)
blackCurtain.BackgroundTransparency = 1
blackCurtain.BorderSizePixel = 0
blackCurtain.ZIndex = 30
blackCurtain.Parent = cinemaGui

local titleHolder = Instance.new("Frame")
titleHolder.Name = "TitleHolder"
titleHolder.Size = UDim2.fromScale(1, 1)
titleHolder.BackgroundTransparency = 1
titleHolder.ZIndex = 35
titleHolder.Parent = cinemaGui

local mainTitle = Instance.new("TextLabel")
mainTitle.AnchorPoint = Vector2.new(0.5, 0.5)
mainTitle.Position = UDim2.fromScale(0.5, 0.45)
mainTitle.Size = UDim2.fromScale(0.84, 0.20)
mainTitle.BackgroundTransparency = 1
mainTitle.Font = Enum.Font.Antique
mainTitle.TextScaled = true
mainTitle.TextColor3 = Color3.fromRGB(238, 224, 192)
mainTitle.TextTransparency = 1
mainTitle.TextStrokeColor3 = Color3.fromRGB(60, 32, 12)
mainTitle.TextStrokeTransparency = 1
mainTitle.Text = ""
mainTitle.ZIndex = 36
mainTitle.Parent = titleHolder

local subTitle = Instance.new("TextLabel")
subTitle.AnchorPoint = Vector2.new(0.5, 0.5)
subTitle.Position = UDim2.fromScale(0.5, 0.59)
subTitle.Size = UDim2.fromScale(0.70, 0.055)
subTitle.BackgroundTransparency = 1
subTitle.Font = Enum.Font.GothamMedium
subTitle.TextScaled = true
subTitle.TextColor3 = Color3.fromRGB(185, 200, 198)
subTitle.TextTransparency = 1
subTitle.Text = ""
subTitle.ZIndex = 36
subTitle.Parent = titleHolder

local footTitle = Instance.new("TextLabel")
footTitle.AnchorPoint = Vector2.new(0.5, 0.5)
footTitle.Position = UDim2.fromScale(0.5, 0.71)
footTitle.Size = UDim2.fromScale(0.58, 0.036)
footTitle.BackgroundTransparency = 1
footTitle.Font = Enum.Font.GothamBold
footTitle.TextScaled = true
footTitle.TextColor3 = Color3.fromRGB(232, 162, 72)
footTitle.TextTransparency = 1
footTitle.Text = ""
footTitle.ZIndex = 36
footTitle.Parent = titleHolder

-- โลโก้ Roblox แบบ Vector UI กลางจอสำหรับ Intro (ไม่อัปโหลดรูปขึ้นบัญชี queue966 ปลอดภัย 100%!)
local rbxBadge = Instance.new("Frame")
rbxBadge.Name = "RobloxBadge"
rbxBadge.AnchorPoint = Vector2.new(0.5, 0.5)
rbxBadge.Position = UDim2.fromScale(0.5, 0.5)
rbxBadge.Size = UDim2.fromOffset(420, 80)
rbxBadge.BackgroundTransparency = 1
rbxBadge.Visible = false
rbxBadge.ZIndex = 36
rbxBadge.Parent = titleHolder

local rbxLayout = Instance.new("UIListLayout")
rbxLayout.FillDirection = Enum.FillDirection.Horizontal
rbxLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
rbxLayout.VerticalAlignment = Enum.VerticalAlignment.Center
rbxLayout.Padding = UDim.new(0, 16)
rbxLayout.Parent = rbxBadge

local rbxIconWrap = Instance.new("Frame")
rbxIconWrap.Name = "IconWrap"
rbxIconWrap.Size = UDim2.fromOffset(52, 52)
rbxIconWrap.BackgroundTransparency = 1
rbxIconWrap.ZIndex = 36
rbxIconWrap.LayoutOrder = 1
rbxIconWrap.Parent = rbxBadge

local rbxSquare = Instance.new("Frame")
rbxSquare.Name = "Square"
rbxSquare.AnchorPoint = Vector2.new(0.5, 0.5)
rbxSquare.Position = UDim2.fromScale(0.5, 0.5)
rbxSquare.Size = UDim2.fromOffset(42, 42)
rbxSquare.Rotation = 16
rbxSquare.BackgroundColor3 = Color3.fromRGB(238, 224, 192)
rbxSquare.BackgroundTransparency = 1
rbxSquare.BorderSizePixel = 0
rbxSquare.ZIndex = 36
rbxSquare.Parent = rbxIconWrap

local rbxHole = Instance.new("Frame")
rbxHole.Name = "Hole"
rbxHole.AnchorPoint = Vector2.new(0.5, 0.5)
rbxHole.Position = UDim2.fromScale(0.5, 0.5)
rbxHole.Size = UDim2.fromOffset(14, 14)
rbxHole.BackgroundColor3 = Color3.new(0, 0, 0)
rbxHole.BackgroundTransparency = 1
rbxHole.BorderSizePixel = 0
rbxHole.ZIndex = 37
rbxHole.Parent = rbxSquare

local rbxWord = Instance.new("TextLabel")
rbxWord.Name = "Word"
rbxWord.AutomaticSize = Enum.AutomaticSize.X
rbxWord.Size = UDim2.fromOffset(0, 74)
rbxWord.BackgroundTransparency = 1
rbxWord.Font = Enum.Font.Antique
rbxWord.TextSize = 68
rbxWord.TextColor3 = Color3.fromRGB(238, 224, 192)
rbxWord.TextStrokeColor3 = Color3.fromRGB(60, 32, 12)
rbxWord.TextStrokeTransparency = 1
rbxWord.TextTransparency = 1
rbxWord.Text = "ROBLOX"
rbxWord.ZIndex = 36
rbxWord.LayoutOrder = 2
rbxWord.Parent = rbxBadge

local countdownLbl = Instance.new("TextLabel")
countdownLbl.AnchorPoint = Vector2.new(0.5, 0.5)
countdownLbl.Position = UDim2.fromScale(0.5, 0.5)
countdownLbl.Size = UDim2.fromOffset(380, 120)
countdownLbl.BackgroundColor3 = Color3.fromRGB(10, 12, 15)
countdownLbl.BackgroundTransparency = 0.25
countdownLbl.Font = Enum.Font.GothamBlack
countdownLbl.TextSize = 36
countdownLbl.TextColor3 = Color3.fromRGB(245, 220, 145)
countdownLbl.Visible = false
countdownLbl.ZIndex = 50
countdownLbl.Parent = cinemaGui
Instance.new("UICorner", countdownLbl).CornerRadius = UDim.new(0, 12)

-- ---------------------------------------------------------------- แสง/สีโทนมืดอมฟ้าตัดไฟส้ม + ซ่อน UI/Billboard ถาวรระหว่างถ่าย
local savedLighting: { [string]: any }? = nil
local savedShowTutorial: any = nil
local savedGuis: { ScreenGui } = {}
local savedWorldBillboards: { BillboardGui } = {}
local savedHighlights: { Highlight } = {}
local savedCharParts: { { part: BasePart, ltm: number } } = {}
local guardConns: { RBXScriptConnection } = {}
local trailerGrade: ColorCorrectionEffect? = nil
local trailerBloom: BloomEffect? = nil
local trailerDof: DepthOfFieldEffect? = nil
local disabledAmbienceEffects: { PostEffect } = {}

local function applyCinemaGrade(prayerMode: boolean)
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmo then
		if prayerMode then
			TweenService:Create(atmo, TweenInfo.new(0.6), {
				Density = 0.52,
				Color = Color3.fromRGB(32, 70, 82),
				Decay = Color3.fromRGB(12, 26, 36),
				Haze = 2.1,
			}):Play()
		else
			atmo.Density = 0.44
			atmo.Offset = 0.12
			atmo.Color = Color3.fromRGB(26, 62, 72)
			atmo.Decay = Color3.fromRGB(12, 26, 34)
			atmo.Haze = 1.65
			atmo.Glare = 0.22
		end
	end
	if trailerGrade then
		if prayerMode then
			TweenService:Create(trailerGrade, TweenInfo.new(0.55), {
				TintColor = Color3.fromRGB(178, 228, 238),
				Saturation = -0.52,
				Contrast = 0.28,
				Brightness = 0.03,
			}):Play()
		else
			TweenService:Create(trailerGrade, TweenInfo.new(0.4), {
				TintColor = Color3.fromRGB(198, 232, 236),
				Saturation = -0.32,
				Contrast = 0.18,
				Brightness = 0.02,
			}):Play()
		end
	end
end

local function suppressInstance(d: Instance)
	if d:IsA("BillboardGui") and d.Enabled then
		d.Enabled = false
		table.insert(savedWorldBillboards, d)
	elseif d:IsA("Highlight") and d.Enabled then
		d.Enabled = false
		table.insert(savedHighlights, d)
	elseif d:IsA("ScreenGui") and d ~= cinemaGui and d.Name ~= "TrailerControlPanel" then
		if d.Enabled then
			d.Enabled = false
			table.insert(savedGuis, d)
		end
		-- กัน UI เกม (เช่น Tutorial "How to mind the shop" / PumpHUD) เปิดตัวเองกลับมาทีหลังระหว่างถ่าย!
		table.insert(guardConns, d:GetPropertyChangedSignal("Enabled"):Connect(function()
			if running and d.Enabled then
				d.Enabled = false
			end
		end))
	end
end

local function enterCinemaEnv(useLetterbox: boolean)
	Lighting:SetAttribute("Cutscene", true)
	-- สั่งปิดระบบสอนเล่น (TutorialController "How to mind the shop") + Highlight ทั้งหมดระหว่างถ่าย!
	savedShowTutorial = player:GetAttribute("ShowTutorial")
	player:SetAttribute("ShowTutorial", false)
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	savedLighting = {
		ClockTime = Lighting.ClockTime,
		Brightness = Lighting.Brightness,
		Ambient = Lighting.Ambient,
		OutdoorAmbient = Lighting.OutdoorAmbient,
		ExposureCompensation = Lighting.ExposureCompensation,
		atmo = if atmo
			then {
				Density = atmo.Density,
				Offset = atmo.Offset,
				Color = atmo.Color,
				Decay = atmo.Decay,
				Haze = atmo.Haze,
				Glare = atmo.Glare,
			}
			else nil,
	}
	Lighting.ClockTime = 0.5
	Lighting.Brightness = 0.90
	Lighting.Ambient = Color3.fromRGB(28, 48, 56)
	Lighting.OutdoorAmbient = Color3.fromRGB(40, 68, 78)
	Lighting.ExposureCompensation = 0.28

	table.clear(disabledAmbienceEffects)
	for _, ch in ipairs(Lighting:GetChildren()) do
		if ch:IsA("PostEffect") and ch.Enabled and not string.match(ch.Name, "^Trailer") then
			ch.Enabled = false
			table.insert(disabledAmbienceEffects, ch)
		end
	end

	trailerGrade = Instance.new("ColorCorrectionEffect")
	trailerGrade.Name = "TrailerGrade"
	trailerGrade.Parent = Lighting

	trailerBloom = Instance.new("BloomEffect")
	trailerBloom.Name = "TrailerBloom"
	trailerBloom.Intensity = 0.32
	trailerBloom.Size = 26
	trailerBloom.Threshold = 1.10
	trailerBloom.Parent = Lighting

	trailerDof = Instance.new("DepthOfFieldEffect")
	trailerDof.Name = "TrailerDOF"
	trailerDof.FocusDistance = 22
	trailerDof.InFocusRadius = 26
	trailerDof.NearIntensity = 0.04
	trailerDof.FarIntensity = 0.26
	trailerDof.Parent = Lighting

	applyCinemaGrade(false)

	pcall(function()
		ProximityPromptService.Enabled = false
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
	end)
	UserInputService.MouseIconEnabled = false

	-- เคลียร์ตัวดักเก่าก่อน แล้วค่อยดัก ScreenGui/BillboardGui/Highlight ทุกชิ้น (รวมถึงที่เกมจะเปิดกลับมาทีหลัง!)
	for _, c in ipairs(guardConns) do
		c:Disconnect()
	end
	table.clear(guardConns)
	table.clear(savedGuis)
	table.clear(savedWorldBillboards)
	table.clear(savedHighlights)
	for _, g in ipairs(playerGui:GetChildren()) do
		suppressInstance(g)
	end
	for _, root in ipairs({ Workspace, playerGui }) do
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("BillboardGui") or d:IsA("Highlight") then
				suppressInstance(d)
			end
		end
	end
	table.insert(guardConns, Workspace.DescendantAdded:Connect(function(d)
		if d:IsA("BillboardGui") or d:IsA("Highlight") then
			task.defer(suppressInstance, d)
		end
	end))
	table.insert(guardConns, playerGui.DescendantAdded:Connect(function(d)
		if d:IsA("BillboardGui") or d:IsA("Highlight") or d:IsA("ScreenGui") then
			task.defer(suppressInstance, d)
		end
	end))

	table.clear(savedCharParts)
	local cam = Workspace.CurrentCamera
	local vm = cam and cam:FindFirstChild("CameraFlashlightViewmodel")
	if vm then
		for _, d in ipairs(vm:GetDescendants()) do
			if d:IsA("BasePart") then
				table.insert(savedCharParts, { part = d, ltm = d.LocalTransparencyModifier })
				d.LocalTransparencyModifier = 1
			end
		end
	end

	-- ปิดเสียงทั้งหมดของเกม (ทั้งใน SoundService และ Workspace ยกเว้นเพลงหลักใน TrailerAudio)
	local function muteGameSound(d: Instance)
		if d:IsA("Sound") and not d:IsDescendantOf(soundFolder) then
			if d:GetAttribute("TrailerSavedVol") == nil then
				d:SetAttribute("TrailerSavedVol", d.Volume)
			end
			d.Volume = 0
		end
	end
	for _, root in ipairs({ SoundService, Workspace }) do
		for _, d in ipairs(root:GetDescendants()) do
			muteGameSound(d)
		end
	end
	-- ดักเสียงเกมที่อาจถูกสร้างใหม่ระหว่างถ่าย ให้เงียบทันที 100%
	table.insert(guardConns, SoundService.DescendantAdded:Connect(function(d)
		if d:IsA("Sound") and not d:IsDescendantOf(soundFolder) then
			task.defer(muteGameSound, d)
		end
	end))
	table.insert(guardConns, Workspace.DescendantAdded:Connect(function(d)
		if d:IsA("Sound") then
			task.defer(muteGameSound, d)
		end
	end))

	barTop.Visible = useLetterbox
	barBottom.Visible = useLetterbox
	cinemaGui.Enabled = true
end

local function exitCinemaEnv()
	for _, c in ipairs(guardConns) do
		c:Disconnect()
	end
	table.clear(guardConns)

	cinemaGui.Enabled = false
	blackCurtain.BackgroundTransparency = 1
	sightFlash.BackgroundTransparency = 1
	mainTitle.TextTransparency = 1
	subTitle.TextTransparency = 1
	footTitle.TextTransparency = 1
	rbxBadge.Visible = false
	rbxSquare.BackgroundTransparency = 1
	rbxHole.BackgroundTransparency = 1
	rbxWord.TextTransparency = 1
	countdownLbl.Visible = false

	stopAllTrailerSounds()

	if trailerGrade then trailerGrade:Destroy(); trailerGrade = nil end
	if trailerBloom then trailerBloom:Destroy(); trailerBloom = nil end
	if trailerDof then trailerDof:Destroy(); trailerDof = nil end
	for _, ef in ipairs(disabledAmbienceEffects) do
		if ef.Parent then ef.Enabled = true end
	end
	table.clear(disabledAmbienceEffects)

	if savedLighting then
		Lighting.ClockTime = savedLighting.ClockTime
		Lighting.Brightness = savedLighting.Brightness
		Lighting.Ambient = savedLighting.Ambient
		Lighting.OutdoorAmbient = savedLighting.OutdoorAmbient
		Lighting.ExposureCompensation = savedLighting.ExposureCompensation
		local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
		if atmo and savedLighting.atmo then
			for k, v in pairs(savedLighting.atmo) do
				(atmo :: any)[k] = v
			end
		end
		savedLighting = nil
	end
	Lighting:SetAttribute("Cutscene", nil)
	player:SetAttribute("ShowTutorial", savedShowTutorial)

	for _, g in ipairs(savedGuis) do
		if g.Parent then g.Enabled = true end
	end
	table.clear(savedGuis)
	for _, b in ipairs(savedWorldBillboards) do
		if b.Parent then b.Enabled = true end
	end
	table.clear(savedWorldBillboards)
	for _, h in ipairs(savedHighlights) do
		if h.Parent then h.Enabled = true end
	end
	table.clear(savedHighlights)
	for _, rec in ipairs(savedCharParts) do
		if rec.part.Parent then rec.part.LocalTransparencyModifier = rec.ltm end
	end
	table.clear(savedCharParts)

	for _, root in ipairs({ SoundService, Workspace }) do
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("Sound") and d:GetAttribute("TrailerSavedVol") ~= nil then
				d.Volume = tonumber(d:GetAttribute("TrailerSavedVol")) or 0.3
				d:SetAttribute("TrailerSavedVol", nil)
			end
		end
	end

	pcall(function()
		ProximityPromptService.Enabled = true
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, true)
	end)
	UserInputService.MouseIconEnabled = true
end

-- ---------------------------------------------------------------- เครื่องยนต์กล้อง Cinematic
local running = false
local runToken = 0
local camGoalCF = CFrame.new()
local camGoalFOV = 50
local shakeEnd, shakePower = 0, 0
local swayAmount = 0.14

local function triggerShake(power: number, duration: number)
	shakePower = power
	shakeEnd = os.clock() + duration
end

local CAM_BIND = "TrailerDirectorCamera34874"
local waveConn: RBXScriptConnection? = nil

-- หมุนกระดูกเพิ่มในพิกัดโลก (ไม่บิดแกนท่อนแขน!) สำหรับท่ากวักมือเรียกแบบธรรมชาติของผีตานีในช็อต 5
local function addBoneWorldRot(b: Bone, rw: CFrame)
	local t = b.Transform
	local p = b.TransformedWorldCFrame.Rotation * t.Rotation:Inverse()
	b.Transform = CFrame.new(t.Position) * (p:Inverse() * rw * p * t.Rotation)
end

local function updateGentleWave()
	local st = Workspace:FindFirstChild("TrailerStage")
	if not st then return end
	local t = os.clock()
	for _, m in ipairs(st:GetChildren()) do
		if m:IsA("Model") and m:GetAttribute("TrailerGentleWave") == true then
			local upR = m:FindFirstChild("upper_arm.R", true) :: Bone?
			local foreR = m:FindFirstChild("forearm.R", true) :: Bone?
			local handR = m:FindFirstChild("hand.R", true) :: Bone?
			if upR and foreR then
				local right = m:GetPivot().RightVector
				local sw = math.sin(t * 2.8)
				local swLag = math.sin(t * 2.8 - 0.55)
				-- ยกต้นแขนไปข้างหน้าเบาๆ 28° (ไม่ยกสูงเกินไหล่ -> เนื้อไหล่ไม่บิด!) + พับศอก 74° + กวักมือช้าๆ ระดับอก!
				addBoneWorldRot(upR, CFrame.fromAxisAngle(right, math.rad(28 + sw * 4)))
				addBoneWorldRot(foreR, CFrame.fromAxisAngle(right, math.rad(74 + sw * 14)))
				if handR then
					addBoneWorldRot(handR, CFrame.fromAxisAngle(right, math.rad(16 + swLag * 22)))
				end
			end
		end
	end
end

local function bindCamera()
	pcall(function()
		RunService:UnbindFromRenderStep("CutsceneCamera")
	end)
	RunService:UnbindFromRenderStep(CAM_BIND)
	if waveConn then
		waveConn:Disconnect()
		waveConn = nil
	end
	-- ใช้ PostSimulation (ทำงานหลัง GhostAnimRunner.PreSimulation แน่นอน 100%!) เพื่อจัดท่ากวักมือธรรมชาติทับ ArmsDown ทุกเฟรม
	waveConn = RunService.PostSimulation:Connect(updateGentleWave)
	-- Priority Last+50 (2050) สูงกว่า CutsceneCamera (2000) และ DeathCorpseVisible (2010) 100% ไม่มีอะไรแย่งกล้องได้!
	RunService:BindToRenderStep(CAM_BIND, Enum.RenderPriority.Last.Value + 50, function()
		local cam = Workspace.CurrentCamera
		if not cam then return end
		cam.CameraType = Enum.CameraType.Scriptable
		local t = os.clock()
		local sway = CFrame.new(
			math.sin(t * 0.85) * swayAmount * 0.12,
			math.cos(t * 1.15) * swayAmount * 0.10,
			0
		) * CFrame.Angles(
			math.sin(t * 0.65) * math.rad(swayAmount * 0.35),
			math.cos(t * 0.55) * math.rad(swayAmount * 0.35),
			math.sin(t * 0.45) * math.rad(swayAmount * 0.25)
		)
		local shake = CFrame.identity
		if t < shakeEnd then
			local remain = math.clamp((shakeEnd - t) / 0.5, 0, 1)
			local m = shakePower * remain
			shake = CFrame.new(
				(math.random() - 0.5) * m,
				(math.random() - 0.5) * m,
				0
			) * CFrame.Angles(0, 0, (math.random() - 0.5) * math.rad(m * 4))
		end
		cam.CFrame = camGoalCF * sway * shake
		cam.FieldOfView = camGoalFOV
		-- กวาดซ่อน ScreenGui ของเกมทุกเฟรม (กัน Tutorial / HUD แอบโผล่ขึ้นมาแม้แต่เฟรมเดียว!)
		for _, g in ipairs(playerGui:GetChildren()) do
			if g:IsA("ScreenGui") and g ~= cinemaGui and g.Name ~= "TrailerControlPanel" and g.Enabled then
				g.Enabled = false
			end
		end
	end)
end

local function unbindCamera()
	RunService:UnbindFromRenderStep(CAM_BIND)
	if waveConn then
		waveConn:Disconnect()
		waveConn = nil
	end
	local cam = Workspace.CurrentCamera
	if cam then
		cam.CameraType = Enum.CameraType.Custom
		cam.FieldOfView = 70
	end
end

local function easeSineInOut(a: number): number
	return -(math.cos(math.pi * a) - 1) / 2
end
local function easeQuadIn(a: number): number
	return a * a
end

type ShotSpec = {
	dur: number,
	endBeat: number?,
	pos0: Vector3,
	pos1: Vector3,
	look0: Vector3,
	look1: Vector3,
	fov0: number?,
	fov1: number?,
	sway: number?,
	ease: ((number) -> number)?,
	roll0: number?,
	roll1: number?,
	followFn: ((number) -> (Vector3, Vector3))?,
	cues: { { at: number, atBeat: number?, fn: () -> () } }?,
}

local useBeatSync = false
local musicBed: Sound? = nil
local musicEQ: EqualizerSoundEffect? = nil
local musicRev: ReverbSoundEffect? = nil
local musicWallStart = 0
local isWarmedUp = false

-- แปลงเวลาของเพลง trailer_2 เป็นสเกล t72 (วินาทีที่สปีด 0.72x) เพื่อล็อกช็อตและคิวลงจังหวะกลอง/ฆ้องเป๊ะๆ!
local function getBeatTime(): number
	if musicBed and musicBed.Parent and musicBed.IsPlaying and musicBed.TimePosition > 0.01 then
		return musicBed.TimePosition / 0.72
	end
	return os.clock() - musicWallStart
end

local function waitSafe(sec: number, tok: number): boolean
	local t0 = os.clock()
	while os.clock() - t0 < sec do
		if not running or runToken ~= tok then return false end
		RunService.RenderStepped:Wait()
	end
	return running and runToken == tok
end

local function waitUntilBeat(targetBeat: number, tok: number, maxWait: number?): boolean
	if not useBeatSync then
		return running and runToken == tok
	end
	local t0 = os.clock()
	local cap = maxWait or 4.0
	while getBeatTime() < targetBeat and os.clock() - t0 < cap do
		if not running or runToken ~= tok then return false end
		RunService.RenderStepped:Wait()
	end
	return running and runToken == tok
end

local function runCameraShot(spec: ShotSpec, tok: number): boolean
	swayAmount = spec.sway or 0.14
	local fov0 = spec.fov0 or 48
	local fov1 = spec.fov1 or fov0
	local roll0 = spec.roll0 or 0
	local roll1 = spec.roll1 or roll0
	local easeFn = spec.ease or easeSineInOut
	local fired: { [number]: boolean } = {}
	local t0 = os.clock()
	local effectiveDur = spec.dur
	if useBeatSync and spec.endBeat then
		local rem = spec.endBeat - getBeatTime()
		effectiveDur = math.clamp(rem, 0.9, spec.dur + 1.2)
	end
	while true do
		if not running or runToken ~= tok then return false end
		local elapsed = os.clock() - t0
		local beatNow = if useBeatSync then getBeatTime() else 0
		local rawA = math.clamp(elapsed / effectiveDur, 0, 1)
		local a = easeFn(rawA)

		local pos: Vector3
		local look: Vector3
		if spec.followFn then
			pos, look = spec.followFn(elapsed)
		else
			pos = spec.pos0:Lerp(spec.pos1, a)
			look = spec.look0:Lerp(spec.look1, a)
		end
		local roll = math.rad(roll0 + (roll1 - roll0) * a)
		camGoalCF = CFrame.lookAt(pos, look) * CFrame.Angles(0, 0, roll)
		camGoalFOV = fov0 + (fov1 - fov0) * a

		if trailerDof then
			trailerDof.FocusDistance = math.clamp((look - pos).Magnitude, 4, 80)
		end

		if spec.cues then
			for i, cue in ipairs(spec.cues) do
				if not fired[i] then
					local hit = if useBeatSync and cue.atBeat then (beatNow >= cue.atBeat) else (elapsed >= cue.at)
					if hit then
						fired[i] = true
						if useBeatSync and cue.atBeat then
							print(string.format("TRAILER_CUE|target=%.2f|actual=%.2f|err=%+.2f", cue.atBeat, beatNow, beatNow - cue.atBeat))
						end
						task.spawn(cue.fn)
					end
				end
			end
		end

		if useBeatSync and spec.endBeat then
			if beatNow >= spec.endBeat or elapsed >= effectiveDur + 0.45 then
				break
			end
		elseif rawA >= 1 then
			break
		end
		RunService.RenderStepped:Wait()
	end
	return running and runToken == tok
end

local function setBlack(alpha: number, dur: number)
	if dur <= 0 then
		blackCurtain.BackgroundTransparency = alpha
	else
		TweenService:Create(blackCurtain, TweenInfo.new(dur, Enum.EasingStyle.Sine), {
			BackgroundTransparency = alpha,
		}):Play()
	end
end

local function showRobloxIntro(hold: number, tok: number, endBeat: number?): boolean
	mainTitle.TextTransparency = 1
	subTitle.TextTransparency = 1
	footTitle.TextTransparency = 1
	rbxBadge.Visible = true
	rbxSquare.BackgroundTransparency = 1
	rbxHole.BackgroundTransparency = 1
	rbxWord.TextTransparency = 1
	rbxWord.TextStrokeTransparency = 1
	TweenService:Create(rbxSquare, TweenInfo.new(0.65, Enum.EasingStyle.Sine), { BackgroundTransparency = 0 }):Play()
	TweenService:Create(rbxHole, TweenInfo.new(0.65, Enum.EasingStyle.Sine), { BackgroundTransparency = 0 }):Play()
	TweenService:Create(rbxWord, TweenInfo.new(0.65, Enum.EasingStyle.Sine), { TextTransparency = 0, TextStrokeTransparency = 0.25 }):Play()
	if useBeatSync and endBeat then
		if not waitUntilBeat(endBeat - 0.55, tok, hold + 2.0) then return false end
	else
		if not waitSafe(hold, tok) then return false end
	end
	TweenService:Create(rbxSquare, TweenInfo.new(0.45, Enum.EasingStyle.Sine), { BackgroundTransparency = 1 }):Play()
	TweenService:Create(rbxHole, TweenInfo.new(0.45, Enum.EasingStyle.Sine), { BackgroundTransparency = 1 }):Play()
	TweenService:Create(rbxWord, TweenInfo.new(0.45, Enum.EasingStyle.Sine), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	local ok = if useBeatSync and endBeat then waitUntilBeat(endBeat, tok, 1.0) else waitSafe(0.5, tok)
	rbxBadge.Visible = false
	return ok
end

local function showTitleCard(title: string, sub: string, foot: string, hold: number, color: Color3?, tok: number, endBeat: number?): boolean
	rbxBadge.Visible = false
	mainTitle.Text = title
	mainTitle.TextColor3 = color or Color3.fromRGB(238, 224, 192)
	subTitle.Text = sub
	footTitle.Text = foot
	mainTitle.Size = UDim2.fromScale(0.78, 0.185)
	TweenService:Create(mainTitle, TweenInfo.new(hold + 1.0, Enum.EasingStyle.Sine), { Size = UDim2.fromScale(0.86, 0.205) }):Play()
	TweenService:Create(mainTitle, TweenInfo.new(0.55, Enum.EasingStyle.Sine), { TextTransparency = 0, TextStrokeTransparency = 0.25 }):Play()
	TweenService:Create(subTitle, TweenInfo.new(0.65, Enum.EasingStyle.Sine), { TextTransparency = 0.08 }):Play()
	TweenService:Create(footTitle, TweenInfo.new(0.75, Enum.EasingStyle.Sine), { TextTransparency = 0.05 }):Play()
	if useBeatSync and endBeat then
		if not waitUntilBeat(endBeat - 0.55, tok, hold + 2.0) then return false end
	else
		if not waitSafe(hold, tok) then return false end
	end
	TweenService:Create(mainTitle, TweenInfo.new(0.45, Enum.EasingStyle.Sine), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	TweenService:Create(subTitle, TweenInfo.new(0.45, Enum.EasingStyle.Sine), { TextTransparency = 1 }):Play()
	TweenService:Create(footTitle, TweenInfo.new(0.45, Enum.EasingStyle.Sine), { TextTransparency = 1 }):Play()
	if useBeatSync and endBeat then
		return waitUntilBeat(endBeat, tok, 1.0)
	end
	return waitSafe(0.5, tok)
end

-- ---------------------------------------------------------------- รายการช็อตทั้งหมด (ยึด trailer_2 118951834420122 เป็น Master Beat Clock!)
local cricketBed: Sound? = nil
local windBed: Sound? = nil
local MUSIC_BASE_VOL = 1.45 -- ดันเสียงดนตรีหลักขึ้นชัดนำหน้า!
local MUSIC_SPEEDS = { 0.72, 0.80, 0.65, 0.88, 1.00 }
local musicSpeedIdx = 1 -- ค่าเริ่มต้น 0.72x (เหมาะกับปี่ในของ trailer_2 ให้ทุ้มลึกหลอนๆ)

-- ปั้นไดนามิกเสียงดนตรี (ระดับเสียง + EQ + Reverb) ให้รับกับจังหวะไฟดับ/เปิดตาทิพย์/Climax/หักมุม!
local function shapeMusic(vol: number, highGain: number, midGain: number, lowGain: number, wetLevel: number, dur: number)
	if not (musicBed and musicBed.Parent) then return end
	local ti = TweenInfo.new(math.max(0.02, dur), Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
	TweenService:Create(musicBed, ti, { Volume = vol }):Play()
	if musicEQ and musicEQ.Parent then
		TweenService:Create(musicEQ, ti, { HighGain = highGain, MidGain = midGain, LowGain = lowGain }):Play()
	end
	if musicRev and musicRev.Parent then
		TweenService:Create(musicRev, ti, { WetLevel = wetLevel }):Play()
	end
end

local function resetMusicShape(dur: number?)
	local tr = MUSIC_TRACKS[musicTrackIdx]
	shapeMusic(MUSIC_BASE_VOL, if tr.cutHigh then -6 else 0, 0, if tr.cutHigh then 3 else 0, -10, dur or 0.4)
end

local function startAmbientBeds(withMainMusic: boolean)
	-- เหลือเฉพาะเสียงดนตรีหลักอย่างเดียว ไม่มีเสียงจิ้งหรีด/ลม/เอฟเฟกต์เกมแทรก!
	musicBed = nil
	musicEQ = nil
	musicRev = nil
	if withMainMusic then
		local tr = MUSIC_TRACKS[musicTrackIdx]
		local spd = MUSIC_SPEEDS[musicSpeedIdx]
		local s = Instance.new("Sound")
		s.SoundId = tr.id
		s.PlaybackSpeed = spd
		s.Looped = true
		s.Volume = 0
		s.Parent = soundFolder
		local eq = Instance.new("EqualizerSoundEffect")
		eq.LowGain = if tr.cutHigh then 3 else 0
		eq.MidGain = 0
		eq.HighGain = if tr.cutHigh then -6 else 0
		eq.Parent = s
		local rev = Instance.new("ReverbSoundEffect")
		rev.DecayTime = 2.6
		rev.Density = 0.75
		rev.Diffusion = 0.8
		rev.DryLevel = 0
		rev.WetLevel = -10
		rev.Parent = s
		-- รอเสียงพร้อมก่อนเริ่มเล่น เพื่อให้นาฬิกา Beat Sync แม่นตั้งแต่เฟรมแรก!
		if not s.IsLoaded then
			pcall(function() ContentProvider:PreloadAsync({ s }) end)
			local t0 = os.clock()
			while not s.IsLoaded and os.clock() - t0 < 2.5 do
				RunService.RenderStepped:Wait()
			end
		end
		s.TimePosition = 0
		s:Play()
		musicWallStart = os.clock()
		TweenService:Create(s, TweenInfo.new(0.9, Enum.EasingStyle.Sine), { Volume = MUSIC_BASE_VOL }):Play()
		musicBed = s
		musicEQ = eq
		musicRev = rev
	end
end

-- ส่งคำสั่งจัดฉากไป Server โดยปิดม่านดำ + หันกล้องไปจ้องจุดถ่ายใหม่ล่วงหน้าหลังม่านดำ + รอชิ้นส่วน Replicate ครบทุกชิ้น + ให้ GPU เรนเดอร์ 12 เฟรมก่อนเปิดม่าน!
local stageSeq = 0
local function stageAndWait(
	shotId: string,
	arg: any,
	tok: number,
	preloadWait: boolean?,
	triggerGo: boolean?,
	waitBeat: number?,
	preCamPos: Vector3?,
	preCamLook: Vector3?,
	preCamFOV: number?
): boolean
	setBlack(0, 0) -- ปิดจอดำสนิทระหว่างจัดฉากและโหลดเมช
	-- หันกล้องไปจ้องตำแหน่งช็อตใหม่ทันทีหลังม่านดำ! เพื่อให้ Roblox Frustum Culler ยอมอัปโหลด Mesh/Texture เข้า GPU ก่อนเปิดม่าน!
	if preCamPos and preCamLook then
		camGoalCF = CFrame.lookAt(preCamPos, preCamLook)
		if preCamFOV then
			camGoalFOV = preCamFOV
		end
	end
	stageSeq += 1
	local mySeq = stageSeq
	TrailerCmd:FireServer(shotId, arg, mySeq)
	-- 1) รอ Server ยืนยันว่าเสกรถ/ชาวบ้าน/ผีเสร็จแล้ว
	local t0 = os.clock()
	while ReplicatedStorage:GetAttribute("TrailerStageReady") ~= mySeq and os.clock() - t0 < 4.0 do
		if not running or runToken ~= tok then return false end
		RunService.RenderStepped:Wait()
	end
	if not running or runToken ~= tok then return false end
	-- 2) รอจนจำนวนชิ้นส่วนลูกใน TrailerStage ฝั่ง Client Replicate มาครบเท่าฝั่ง Server 100%!
	if preloadWait ~= false then
		local expectedCount = tonumber(ReplicatedStorage:GetAttribute("TrailerStageCount")) or 0
		local st = Workspace:FindFirstChild("TrailerStage")
		if st then
			local r0 = os.clock()
			while #st:GetDescendants() < expectedCount and os.clock() - r0 < 2.5 do
				if not running or runToken ~= tok then return false end
				RunService.RenderStepped:Wait()
			end
			-- รออีก 0.06 วิให้ SurfaceAppearance / Bone ภายในชิ้นส่วนพร้อมสมบูรณ์
			if not waitSafe(0.06, tok) then return false end
			local assets = st:GetDescendants()
			if #assets > 0 then
				local done = false
				task.spawn(function()
					pcall(function()
						ContentProvider:PreloadAsync(assets)
					end)
					done = true
				end)
				local p0 = os.clock()
				while not done and os.clock() - p0 < 2.5 do
					if not running or runToken ~= tok then return false end
					RunService.RenderStepped:Wait()
				end
			end
		end
		-- 3) ให้ GPU เรนเดอร์ตัวละคร/รถตรงหน้ากล้องหลังม่านดำ 12 เฟรมเต็ม (อัปโหลด Skinned Mesh + Mipmap + โพสท่าแรกครบ 100%!)
		for _ = 1, 12 do
			if not running or runToken ~= tok then return false end
			RunService.RenderStepped:Wait()
		end
	end
	if waitBeat then
		if not waitUntilBeat(waitBeat, tok, 2.5) then return false end
	end
	if triggerGo then
		TrailerCmd:FireServer("cue_go")
	end
	return running and runToken == tok
end

-- วอร์มอัปโหลดรถและผีทั้งหมดเข้า GPU ตรงหน้ากล้อง (หลังม่านดำช่วงนับถอยหลัง 3..2..1) ก่อนเริ่มเพลง!
local function warmupAssets(tok: number): boolean
	if isWarmedUp then return true end
	-- หันกล้องจ้องแถวรถและผีวอร์มอัปที่ (0, 14, -42) หลังม่านดำ เพื่อให้ GPU เรนเดอร์ทุก MeshPart + Texture จริง!
	camGoalCF = CFrame.lookAt(Vector3.new(0, 16, -74), Vector3.new(0, 14, -42))
	camGoalFOV = 68
	stageSeq += 1
	local mySeq = stageSeq
	TrailerCmd:FireServer("warmup", nil, mySeq)
	local t0 = os.clock()
	while ReplicatedStorage:GetAttribute("TrailerStageReady") ~= mySeq and os.clock() - t0 < 4.0 do
		if not running or runToken ~= tok then return false end
		RunService.RenderStepped:Wait()
	end
	if not running or runToken ~= tok then return false end
	local expectedCount = tonumber(ReplicatedStorage:GetAttribute("TrailerStageCount")) or 0
	local st = Workspace:FindFirstChild("TrailerStage")
	if st then
		local r0 = os.clock()
		while #st:GetDescendants() < expectedCount and os.clock() - r0 < 3.0 do
			if not running or runToken ~= tok then return false end
			RunService.RenderStepped:Wait()
		end
		local assets = st:GetDescendants()
		if #assets > 0 then
			local done = false
			task.spawn(function()
				pcall(function() ContentProvider:PreloadAsync(assets) end)
				done = true
			end)
			local p0 = os.clock()
			while not done and os.clock() - p0 < 3.5 do
				if not running or runToken ~= tok then return false end
				RunService.RenderStepped:Wait()
			end
		end
		-- ปล่อยให้ GPU เรนเดอร์จริงหน้ากล้องหลังม่านดำ 24 เฟรม (~0.4 วิ) เพื่อให้ Texture Mipmap & Geometry Buffer ขึ้นครบทุกตัว!
		for _ = 1, 24 do
			if not running or runToken ~= tok then return false end
			RunService.RenderStepped:Wait()
		end
	end
	TrailerCmd:FireServer("warmup_clear")
	isWarmedUp = true
	return running and runToken == tok
end

local SHOTS: { [string]: (number) -> boolean } = {}

-- ช็อต 1 (Low-Angle Headlights Through Mist): 3.8s -> 9.4s (ไฟหน้ารถสาดเข้าเลนส์ลงจังหวะโน้ตเน้น 9.4s!)
SHOTS.road = function(tok: number): boolean
	stopShotSFX()
	local dur = 5.4
	local carDur = 5.6
	if not stageAndWait("road", carDur, tok, true, true, 3.8, Vector3.new(-17, 3.5, -2.5), Vector3.new(-90, 3.6, -10.5), 40) then return false end
	local eng = playAudio(AUDIO.CarEngine, 0.16, 0.88, true, 0.5)
	setBlack(1, 0.60)
	local ok = runCameraShot({
		dur = dur,
		endBeat = 9.4,
		pos0 = Vector3.zero,
		pos1 = Vector3.zero,
		look0 = Vector3.zero,
		look1 = Vector3.zero,
		fov0 = 40,
		fov1 = 48,
		sway = 0.08,
		followFn = function(elapsed: number)
			local a = math.clamp(elapsed / dur, 0, 1)
			local carA = math.clamp(elapsed / carDur, 0, 1)
			local carX = -124 + 140 * carA
			local camPos = Vector3.new(-17, 3.5, -2.5):Lerp(Vector3.new(-12, 3.8, -1.5), easeSineInOut(a))
			local trackX = math.clamp(carX + 6, -90, 10)
			local lookAt = Vector3.new(trackX, 3.6 + a * 1.0, -10.5 + a * 3.0)
			return camPos, lookAt
		end,
		cues = {
			{
				-- เฟดดำนุ่มๆ รับจังหวะโน้ตเน้น 9.4s (ตัดแฟลช Bloom จ้าออกแล้ว ไม่แสบตา!)
				at = 4.9,
				atBeat = 9.10,
				fn = function()
					setBlack(0, 0.25)
				end,
			},
		},
	}, tok)
	fadeSound(eng, 0, 0.4, true)
	return ok
end

-- ช็อต 2: ศาลพระภูมิ & ธูป 3 ดอกดับวูบ — 9.5s -> 14.3s (ธูปดับตรง 13.5s ลงจังหวะโน้ตเน้นก่อนเพลงดรอปเงียบ!)
SHOTS.shrine = function(tok: number): boolean
	stopShotSFX()
	if not stageAndWait("shrine", nil, tok, false, false, 9.5) then return false end
	setBlack(1, 0.25)
	return runCameraShot({
		dur = 4.8,
		endBeat = 14.3,
		pos0 = Vector3.new(-32.2, 8.6, 4.8),
		pos1 = Vector3.new(-37.2, 8.0, 9.8),
		look0 = Vector3.new(-39.7, 7.6, 12.3),
		look1 = Vector3.new(-39.7, 7.8, 12.3),
		fov0 = 46,
		fov1 = 34,
		roll0 = -1.5,
		roll1 = 1.2,
		sway = 0.12,
		cues = {
			{
				at = 3.5,
				atBeat = 13.5,
				fn = function()
					TrailerCmd:FireServer("cue_extinguish_incense")
					playAudio(AUDIO.IncenseHiss, 0.28, 0.92, false)
					triggerShake(0.32, 0.35)
				end,
			},
			{
				at = 4.5,
				atBeat = 14.15,
				fn = function()
					playAudio(AUDIO.PowerCut, 0.38, 0.72, false)
					setBlack(0, 0.12)
				end,
			},
		},
	}, tok)
end

-- ช็อต 3: เพิงปั๊มหลอดกลางทุ่งมืด — 14.4s -> 18.2s (ใช้ stageAndWait + ไฟกะพริบรับช่วงเพลงเริ่มไต่ระดับ!)
SHOTS.shack = function(tok: number): boolean
	stopShotSFX()
	if not stageAndWait("shack", nil, tok, false, false, 14.4) then return false end
	setBlack(1, 0.45)
	return runCameraShot({
		dur = 4.0,
		endBeat = 18.2,
		pos0 = Vector3.new(-21, 9.2, -23),
		pos1 = Vector3.new(-10.5, 7.0, -12.5),
		look0 = Vector3.new(-1.5, 7.5, 11),
		look1 = Vector3.new(-2.0, 6.8, 9),
		fov0 = 50,
		fov1 = 44,
		sway = 0.10,
		cues = {
			{
				at = 1.8,
				atBeat = 16.7,
				fn = function()
					TrailerCmd:FireServer("cue_flicker_pole")
					playAudio(AUDIO.ElectricShock, 0.24, 1.15, false)
				end,
			},
			{
				at = 3.1,
				atBeat = 17.7,
				fn = function()
					TrailerCmd:FireServer("cue_flicker_pole")
				end,
			},
		},
	}, tok)
end

-- ช็อต 4: ปั๊มหลอด -> วิทยุบนเคาน์เตอร์ -> ไฟกะพริบ 2 ทีแล้วดับพรึ่บตรง 20.8s (จังหวะดนตรีเข้าเต็มวง!) + EQ อู้ชั่ววูบ!
SHOTS.radio = function(tok: number): boolean
	stopShotSFX()
	if not stageAndWait("radio", nil, tok, false, false, 18.3) then return false end
	local chant: Sound? = nil
	setBlack(1, 0.20)
	local ok = runCameraShot({
		dur = 4.6,
		endBeat = 22.9,
		pos0 = Vector3.new(-10.2, 6.5, -1.5),
		pos1 = Vector3.new(2.2, 7.4, 7.2),
		look0 = Vector3.new(-5.5, 5.8, 2.2),
		look1 = Vector3.new(4.4, 7.4, 12.6),
		fov0 = 44,
		fov1 = 38,
		sway = 0.14,
		cues = {
			{
				at = 2.0,
				atBeat = 20.1,
				fn = function()
					TrailerCmd:FireServer("cue_flicker_shop")
					chant = playAudio(AUDIO.Chant, 0.24, 0.96, false, 0.4)
				end,
			},
			{
				at = 2.8,
				atBeat = 20.8,
				fn = function()
					-- ดับไฟฝั่ง Client ในเฟรมเดียวกับเสียง (0ms latency!) + ส่ง Server ซิงค์ให้ตรงกันเป๊ะ!
					local env = Workspace:FindFirstChild("MapEnvironment")
					if env then
						local lpNames = {
							NeonLightPart = true,
							ShackLight_Neon = true,
							ShackLightBulb = true,
							Bulb = true,
							Filament = true,
							StormLantern_Neon = true,
						}
						for _, d in ipairs(env:GetDescendants()) do
							if d:IsA("BasePart") and lpNames[d.Name] then
								d.Material = Enum.Material.SmoothPlastic
								d.Color = Color3.fromRGB(45, 44, 40)
								for _, l in ipairs(d:GetDescendants()) do
									if l:IsA("Light") then
										l.Enabled = false
									end
								end
							end
						end
					end
					TrailerCmd:FireServer("cue_power_cut")
					-- เสียงสับคัตเอาต์ไฟดับเบาๆ นุ่มๆ (0.42) + เสียงไฟตัดจางๆ (0.12) ลงตรงเฟรมไฟดับ 0ms!
					playAudio(AUDIO.PowerCut, 0.42, 0.72, false, nil, false, false, true)
					playAudio(AUDIO.ElectricShock, 0.12, 0.95, false, nil, false, false, true)
					triggerShake(0.36, 0.28)
					fadeSound(chant, 0, 0.25, true)
					-- กด EQ ให้ดนตรีอู้ทุ้มลงชั่ววูบเหมือนไฟทั้งร้านดับพรึ่บ แล้วค่อยเปิดกลับมาเต็ม!
					shapeMusic(0.85, -18, -8, 5, -6, 0.10)
					task.delay(0.55, function()
						if running and runToken == tok then
							resetMusicShape(0.65)
						end
					end)
				end,
			},
		},
	}, tok)
	fadeSound(chant, 0, 0.2, true)
	return ok
end

-- ช็อต 5: ผีตานีในดงกล้วย — 25.1s -> 28.6s (ซูมเข้าหน้าพอดีจังหวะกระแทก 27.8s peak 237!)
SHOTS.tani = function(tok: number): boolean
	stopShotSFX()
	if not stageAndWait("tani", nil, tok, true, false, 25.1, Vector3.new(14.5, 6.2, -2.5), Vector3.new(25.0, 7.4, 6.0), 48) then return false end
	setBlack(1, 0.18)
	return runCameraShot({
		dur = 3.5,
		endBeat = 28.6,
		pos0 = Vector3.new(14.5, 6.2, -2.5),
		pos1 = Vector3.new(19.5, 6.6, 1.5),
		look0 = Vector3.new(25.0, 7.4, 6.0),
		look1 = Vector3.new(25.0, 7.8, 6.0),
		fov0 = 48,
		fov1 = 40,
		sway = 0.14,
	}, tok)
end

-- ช็อต 6: นางรำใต้ต้นไทร & เงาหลังต้นไทร — 28.7s -> 32.2s (ตัดฉับตรง 32.3s peak 306!)
SHOTS.banyan = function(tok: number): boolean
	stopShotSFX()
	if not stageAndWait("banyan", nil, tok, true, false, 28.7, Vector3.new(-21.5, 6.2, -3.5), Vector3.new(-34.0, 5.8, 7.5), 46) then return false end
	setBlack(1, 0.16)
	return runCameraShot({
		dur = 3.5,
		endBeat = 32.2,
		pos0 = Vector3.new(-21.5, 6.2, -3.5),
		pos1 = Vector3.new(-27.2, 5.8, 0.5),
		look0 = Vector3.new(-34.0, 5.8, 7.5),
		look1 = Vector3.new(-35.5, 6.0, 9.5),
		fov0 = 46,
		fov1 = 42,
		sway = 0.14,
	}, tok)
end

-- ช่วยหาตำแหน่งจริง (หลังรันแอนิเมชันแล้ว) ของกระดูกในโมเดลใน TrailerStage
local function stageBonePos(modelName: string, boneName: string, fallback: Vector3): Vector3
	local st = Workspace:FindFirstChild("TrailerStage")
	local m = st and st:FindFirstChild(modelName)
	if not m then return fallback end
	local b = m:FindFirstChild(boneName, true)
	if b and b:IsA("Bone") then
		return b.TransformedWorldCFrame.Position
	end
	if m:IsA("Model") then
		local cf = m:GetBoundingBox()
		return cf.Position
	end
	return fallback
end

-- ช็อต 7: ชาวบ้านจริงบนมอไซค์ -> เปิดตาทิพย์เห็นผีไร้หัวซ้อนท้าย — 32.3s -> 38.1s (ผีโผล่ตรง 34.7s ลง MAJOR PEAK 386!)
SHOTS.prayersight = function(tok: number): boolean
	stopShotSFX()
	applyCinemaGrade(false)
	if not stageAndWait("prayersight", nil, tok, true, false, 32.3, Vector3.new(2.8, 6.4, 1.5), Vector3.new(-4.4, 6.0, -7.3), 46) then return false end
	setBlack(1, 0.14)
	local chant: Sound? = nil
	local dur = 5.7
	local ok = runCameraShot({
		dur = dur,
		endBeat = 38.1,
		pos0 = Vector3.zero,
		pos1 = Vector3.zero,
		look0 = Vector3.zero,
		look1 = Vector3.zero,
		fov0 = 46,
		fov1 = 38,
		sway = 0.12,
		followFn = function(elapsed: number)
			local a = easeSineInOut(math.clamp(elapsed / dur, 0, 1))
			local headPos = stageBonePos("Trailer_CustomerBike", "head", Vector3.new(-4.4, 6.2, -7.3))
			local ghostPos = stageBonePos("TrailerPrayerGhost", "chest", headPos + Vector3.new(-1.2, -0.3, 0))
			local target = headPos:Lerp(ghostPos, a * 0.45) - Vector3.new(0, 0.2, 0)
			local camPos = Vector3.new(2.8, 6.4, 1.5):Lerp(Vector3.new(-1.2, 6.6, -0.4), a)
			return camPos, target
		end,
		cues = {
			{
				at = 2.1,
				atBeat = 34.7,
				fn = function()
					-- แฟลชฟ้าเย็นนุ่มๆ (0.58) ไม่สว่างวาบจนแสบตา
					sightFlash.BackgroundTransparency = 0.58
					TweenService:Create(sightFlash, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						BackgroundTransparency = 1,
					}):Play()
					applyCinemaGrade(true)
					-- เพิ่ม Reverb วังเวงตอนเปิดตาทิพย์!
					shapeMusic(1.52, -10, -2, 4, -2, 0.35)
					chant = playAudio(AUDIO.Chant, 0.32, 1.0, false, 0.25)
					playAudio(AUDIO.GhostShowtime, 0.28, 0.95, false)
					triggerShake(0.38, 0.42)
					TrailerCmd:FireServer("cue_reveal_prayer_ghost")
				end,
			},
		},
	}, tok)
	applyCinemaGrade(false)
	fadeSound(chant, 0, 0.3, true)
	return ok
end

-- ช็อต 8: ศพห่อผ้าท้ายกระบะ — ตั้งกล้องด้านในพ้นคานเหล็กท้ายกระบะ (X = -13.85 > -14.15) ไม่มีคอกบังหน้า 100%!
SHOTS.shroud = function(tok: number): boolean
	stopShotSFX()
	applyCinemaGrade(true)
	if not stageAndWait("shroud", nil, tok, true, false, 38.2, Vector3.new(-13.85, 10.75, -7.15), Vector3.new(-8.8, 10.65, -7.3), 56) then return false end
	setBlack(1, 0.10)
	local dur = 3.3
	local ok = runCameraShot({
		dur = dur,
		endBeat = 41.6,
		pos0 = Vector3.zero,
		pos1 = Vector3.zero,
		look0 = Vector3.zero,
		look1 = Vector3.zero,
		fov0 = 56,
		fov1 = 40,
		sway = 0.12,
		followFn = function(elapsed: number)
			local a = easeSineInOut(math.clamp(elapsed / dur, 0, 1))
			local headPos = stageBonePos("ghost_shroud", "head", Vector3.new(-8.8, 10.9, -7.3))
			-- คานเหล็กท้ายของ PickupRack อยู่ที่ world X = -14.15 (by=9.95, bz=7.45/9.6)
			-- ตั้งกล้องเริ่มที่ X = -13.85 (เลยคานท้ายเข้ามาด้านในกระบะแล้ว!) ดึงซูมเข้าหาหน้าผีตรงๆ พ้นทุกคานเหล็ก 100%!
			local camPos = Vector3.new(-13.85, headPos.Y - 0.15, headPos.Z + 0.15):Lerp(
				Vector3.new(-11.85, headPos.Y + 0.05, headPos.Z),
				a
			)
			local lookAt = headPos - Vector3.new(0, 0.25 - a * 0.15, 0)
			return camPos, lookAt
		end,
	}, tok)
	applyCinemaGrade(false)
	resetMusicShape(0.25)
	return ok
end

-- ช็อต 9 (CLIMAX): ปิดแผงสังกะสี (44.8s hit 382!) + กระสือกลางนา (47.6s hit 385!) + เปรตสูง 72 studs (52.4s peak 363!)
SHOTS.climax = function(tok: number): boolean
	stopShotSFX()
	-- 9A: ปิดแผงสังกะสี (ใช้ stageAndWait กันรถ/ศพห่อผ้าช็อต 8 แวบค้าง!)
	print("TRAILER_SHOT|shutter_slam")
	if not stageAndWait("shutter_slam", nil, tok, false, false, 43.4) then return false end
	setBlack(1, 0.05)
	if not runCameraShot({
		dur = 1.8,
		endBeat = 45.3,
		pos0 = Vector3.new(0.5, 7.6, -2.5),
		pos1 = Vector3.new(0.5, 7.2, 0.5),
		look0 = Vector3.new(0.0, 7.8, 8.2),
		look1 = Vector3.new(0.0, 7.0, 8.2),
		fov0 = 48,
		fov1 = 44,
		sway = 0.18,
		cues = {
			{
				at = 0.45,
				atBeat = 44.65,
				fn = function()
					TrailerCmd:FireServer("cue_slam_shutter")
					playAudio(AUDIO.ShutterSlam, 0.52, 1.0, false)
					triggerShake(0.72, 0.45)
					-- ดันเพลงขึ้นระดับ Climax เต็มพลัง!
					shapeMusic(1.75, -3, 1, 5, -8, 0.25)
				end,
			},
		},
	}, tok) then
		return false
	end

	-- 9B: กระสือลอยกลางทุ่งนามืดโล่งๆ — 45.4s -> 49.0s (Hard Cut + พุ่งเข้าจังหวะ 47.6s hit 385!)
	print("TRAILER_SHOT|krasue")
	stopShotSFX()
	local kDur = 3.5
	if not stageAndWait("krasue", kDur, tok, true, true, 45.4, Vector3.new(-11, 7.5, -22), Vector3.new(-44, 11.0, -54), 46) then return false end
	setBlack(1, 0.08)
	local kSong = playAudio(AUDIO.KrasueSong, 0.18, 1.0, true, 0.25)
	if not runCameraShot({
		dur = kDur,
		endBeat = 49.0,
		pos0 = Vector3.new(-11, 7.5, -22),
		pos1 = Vector3.new(-14, 7.2, -25),
		look0 = Vector3.new(-44, 11.0, -54),
		look1 = Vector3.new(-24, 9.2, -34),
		fov0 = 46,
		fov1 = 40,
		sway = 0.18,
	}, tok) then
		fadeSound(kSong, 0, 0.2, true)
		return false
	end
	fadeSound(kSong, 0, 0.2, true)

	-- 9C: เปรตสูงเสียดฟ้า (มุมต่ำระดับถนนแบบเวอร์ชันแรกเป๊ะ! เห็นขาและลำตัวยาวเดินผ่านถนนดินในหมอกจนพ้นขอบจอ)
	print("TRAILER_SHOT|pret")
	stopShotSFX()
	local pDur = 3.8
	if not stageAndWait("pret", pDur, tok, true, true, 49.1, Vector3.new(13, 3.6, -4.5), Vector3.new(-24, 15.5, -14.5), 56) then return false end
	setBlack(1, 0.08)
	playAudio(AUDIO.PretShriek, 0.24, 0.92, false)
	return runCameraShot({
		dur = pDur,
		endBeat = 53.0,
		pos0 = Vector3.new(13, 3.6, -4.5),
		pos1 = Vector3.new(8.5, 3.8, -5.5),
		look0 = Vector3.new(-24, 15.5, -14.5),
		look1 = Vector3.new(-6, 17.5, -14.5),
		fov0 = 56,
		fov1 = 50,
		sway = 0.24,
		cues = {
			{ at = 0.8, atBeat = 50.0, fn = function() triggerShake(0.32, 0.25) end },
			{ at = 1.9, atBeat = 51.4, fn = function() triggerShake(0.40, 0.28) end },
			{ at = 2.9, atBeat = 52.4, fn = function() triggerShake(0.48, 0.30) end },
		},
	}, tok)
end

-- ช็อต 10: หักมุมปิดท้าย — 53.1s -> 57.3s (คงระดับเสียงเพลงต่อเนื่องไม่ดรอปเบาลง แล้วดันพีคขึ้นตอนแฟลชหน้าผี 55.55s!)
SHOTS.twist = function(tok: number): boolean
	stopShotSFX()
	if not stageAndWait("twist", nil, tok, true, false, 53.1, Vector3.new(-37.7, 7.9, 10.3), Vector3.new(-39.7, 7.7, 12.3), 36) then return false end
	-- คงเสียงเพลงให้เต็มต่อเนื่อง (ไม่หรี่ลงจนรู้สึกเสียงเบาหาย)
	shapeMusic(1.55, -5, 0, 3, -8, 0.25)
	setBlack(1, 0.16)
	playAudio(AUDIO.BreathSlow, 0.26, 0.92, false)
	local dur = 4.2
	return runCameraShot({
		dur = dur,
		endBeat = 57.3,
		pos0 = Vector3.zero,
		pos1 = Vector3.zero,
		look0 = Vector3.zero,
		look1 = Vector3.zero,
		fov0 = 36,
		fov1 = 50,
		sway = 0.14,
		followFn = function(elapsed: number)
			local a = easeQuadIn(math.clamp(elapsed / dur, 0, 1))
			local shrinePt = Vector3.new(-39.7, 7.7, 12.3)
			local ghostHead = stageBonePos("TrailerTwistGhost", "head", Vector3.new(-42.2, 7.2, 10.4))
			local camPos = Vector3.new(-37.7, 7.9, 10.3):Lerp(Vector3.new(-31.8, 7.6, 4.2), a)
			local endLook = shrinePt:Lerp(ghostHead, 0.60)
			return camPos, shrinePt:Lerp(endLook, a)
		end,
		cues = {
			{
				at = 1.55,
				atBeat = 54.6,
				fn = function()
					playAudio(AUDIO.PraySummon, 0.28, 0.95, false)
				end,
			},
			{
				-- 🏆 จุดพีคอันดับ 1 ของทั้งเพลง trailer_2 (t=40.0s -> t72=55.6s, loudness=451!)
				at = 2.35,
				atBeat = 55.55,
				fn = function()
					TrailerCmd:FireServer("cue_twist_flash")
					shapeMusic(1.80, -3, 1, 5, -7, 0.12)
					playAudio(AUDIO.GhostShowtime, 0.36, 1.05, false)
					triggerShake(0.55, 0.38)
				end,
			},
			{
				-- ตัดภาพเข้าจอดำคมๆ โดยปล่อยเสียงเพลง trailer_2 ไหลต่อเนื่องเข้าหน้าโลโก้ชื่อเกมไม่สะดุด!
				at = 3.95,
				atBeat = 57.15,
				fn = function()
					stopShotSFX()
					playAudio(AUDIO.ShutterSlam, 0.58, 0.88, false)
					setBlack(0, 0.03)
				end,
			},
		},
	}, tok)
end

-- ---------------------------------------------------------------- ควบคุมลำดับการถ่าย
local optLetterbox = true
local optTitles = true
local panelGui: ScreenGui? = nil
local panelWin: Frame? = nil

local function stopTrailer()
	running = false
	useBeatSync = false
	isWarmedUp = false
	runToken += 1
	unbindCamera()
	exitCinemaEnv()
	if TrailerCmd then
		TrailerCmd:FireServer("cleanup")
	end
	if panelGui then
		panelGui.Enabled = true
	end
end

local function beginSession(mode: string, singleShot: string?)
	if running then
		stopTrailer()
	end
	running = true
	runToken += 1
	local tok = runToken

	if panelGui then
		panelGui.Enabled = false
	end
	if ReplicatedStorage:GetAttribute("CutsceneRunning") == true then
		local cutRem = remotes:FindFirstChild("Cutscene")
		if cutRem and cutRem:IsA("RemoteEvent") then
			cutRem:FireServer("skip")
		end
		waitSafe(0.35, tok)
	end
	TrailerCmd:FireServer("prep_mode")
	enterCinemaEnv(optLetterbox)
	bindCamera()

	setBlack(0, 0)
	countdownLbl.Visible = true
	-- วอร์มอัปโหลดรถและผีทั้งหมดเข้า GPU ขนานกับนับถอยหลัง 3..2..1 เพื่อไม่ให้จังหวะเพลง Drift!
	local warmDone = false
	task.spawn(function()
		warmupAssets(tok)
		warmDone = true
	end)
	for i = 3, 1, -1 do
		countdownLbl.Text = "🎬 เริ่มถ่ายใน " .. tostring(i) .. "…"
		if not waitSafe(0.85, tok) then return end
	end
	if not warmDone then
		countdownLbl.Text = "⏳ กำลังโหลดโมเดล…"
		local w0 = os.clock()
		while not warmDone and os.clock() - w0 < 3.5 do
			if not running or runToken ~= tok then return end
			RunService.RenderStepped:Wait()
		end
	end
	countdownLbl.Visible = false

	-- เปิดโหมด Beat Sync เต็มรูปแบบเมื่อถ่ายเต็มเรื่องด้วยเพลง trailer_2 + เปิดคำโปรย!
	useBeatSync = (mode == "full" and singleShot == nil and musicTrackIdx == 1 and optTitles)
	startAmbientBeds(true)

	if singleShot then
		local fn = SHOTS[singleShot]
		if fn then fn(tok) end
		waitSafe(0.6, tok)
		if running and runToken == tok then stopTrailer() end
		return
	end

	-- Intro (0.0s -> 3.5s · แสดงแค่โลโก้ ROBLOX เด่นๆ กลางจอ!)
	if optTitles then
		if not showRobloxIntro(2.0, tok, 3.5) then return end
	end

	if mode == "short" then
		for _, id in ipairs({ "prayersight", "road", "shrine", "tani", "climax", "twist" }) do
			print("TRAILER_SHOT|" .. id)
			if not SHOTS[id](tok) then return end
		end
	else
		local sequence = {
			"road",
			"shrine",
			"shack",
			"radio",
			"intertitle_1",
			"tani",
			"banyan",
			"prayersight",
			"shroud",
			"intertitle_2",
			"climax",
			"twist",
		}
		for _, id in ipairs(sequence) do
			if id == "intertitle_1" then
				if optTitles then
					print(string.format("TRAILER_SHOT|intertitle_1|beat=%.2f", getBeatTime()))
					setBlack(0, 0.08)
					if not showTitleCard("กลางดึก...", "ไม่ใช่ทุกคันที่เป็นคน", "", 1.25, Color3.fromRGB(224, 218, 198), tok, 24.9) then return end
				end
			elseif id == "intertitle_2" then
				if optTitles then
					print(string.format("TRAILER_SHOT|intertitle_2|beat=%.2f", getBeatTime()))
					setBlack(0, 0.04)
					if not showTitleCard("ปิดแผง...", "ก่อนมันเข้ามา", "", 1.05, Color3.fromRGB(238, 178, 86), tok, 43.2) then return end
				end
			else
				print(string.format("TRAILER_SHOT|%s|beat=%.2f", id, getBeatTime()))
				if not SHOTS[id](tok) then return end
			end
		end
	end

	-- Outro (57.3s -> 63.4s · ปล่อยเสียงเพลงไหลต่อเนื่องจากช็อต 10 เข้าชื่อเกม "ปั๊มหลอดท้ายทุ่ง" ไม่มีช่วงเสียงขาด!)
	if optTitles then
		print(string.format("TRAILER_SHOT|outro|beat=%.2f", getBeatTime()))
		setBlack(0, 0.04)
		stopShotSFX()
		shapeMusic(1.55, -5, 0, 3, -8, 0.45)
		waitSafe(0.18, tok)
		showTitleCard(
			"ปั๊มหลอดท้ายทุ่ง",
			"MIDNIGHT RURAL GAS & TIRE",
			"CO-OP 1–4 PLAYERS  ·  เปิดกะดึกแล้วคืนนี้",
			4.4,
			Color3.fromRGB(242, 226, 188),
			tok,
			nil
		)
		shapeMusic(0, -10, 0, 0, -10, 1.35)
		waitSafe(1.4, tok)
	end

	useBeatSync = false
	print(string.format("TRAILER_DONE|beat=%.2f", getBeatTime()))
	if running and runToken == tok then
		stopTrailer()
	end
end

-- ---------------------------------------------------------------- แผงควบคุม (มุมซ้ายบน · กด F6 เปิด/พับ · F7 เริ่มเลย)
do
	local g = Instance.new("ScreenGui")
	g.Name = "TrailerControlPanel"
	g.ResetOnSpawn = false
	g.DisplayOrder = 190
	g.Enabled = true
	g.Parent = playerGui
	panelGui = g

	local launch = Instance.new("TextButton")
	launch.Name = "TrailerLauncher"
	launch.Position = UDim2.fromOffset(16, 16)
	launch.Size = UDim2.fromOffset(185, 34)
	launch.BackgroundColor3 = Color3.fromRGB(24, 96, 86)
	launch.Font = Enum.Font.GothamBold
	launch.TextSize = 14
	launch.TextColor3 = Color3.fromRGB(245, 240, 220)
	launch.Text = "🎬 ถ่ายทีเซอร์ (F6)"
	launch.Modal = true
	launch.Parent = g
	Instance.new("UICorner", launch).CornerRadius = UDim.new(0, 8)
	local lStroke = Instance.new("UIStroke", launch)
	lStroke.Color = Color3.fromRGB(115, 210, 195)
	lStroke.Thickness = 1.5

	local win = Instance.new("Frame")
	win.AnchorPoint = Vector2.new(0, 1)
	win.Position = UDim2.new(0, 16, 1, -16)
	win.Size = UDim2.fromOffset(390, 298)
	win.BackgroundColor3 = Color3.fromRGB(16, 20, 24)
	win.BackgroundTransparency = 0.08
	win.Visible = false
	win.Parent = g
	panelWin = win
	Instance.new("UICorner", win).CornerRadius = UDim.new(0, 10)
	local stroke = Instance.new("UIStroke", win)
	stroke.Color = Color3.fromRGB(70, 125, 130)
	stroke.Thickness = 1.5

	launch.MouseButton1Click:Connect(function()
		win.Visible = not win.Visible
	end)

	local hdr = Instance.new("TextLabel")
	hdr.Size = UDim2.new(1, -20, 0, 28)
	hdr.Position = UDim2.fromOffset(10, 6)
	hdr.BackgroundTransparency = 1
	hdr.Font = Enum.Font.GothamBold
	hdr.TextSize = 15
	hdr.TextXAlignment = Enum.TextXAlignment.Left
	hdr.TextColor3 = Color3.fromRGB(240, 224, 185)
	hdr.Text = "🎬 Trailer (34874 · trailer_2) — F6/Esc"
	hdr.Parent = win

	local function makeBtn(text: string, pos: UDim2, size: UDim2, col: Color3, onClick: () -> ()): TextButton
		local b = Instance.new("TextButton")
		b.Position = pos
		b.Size = size
		b.BackgroundColor3 = col
		b.Font = Enum.Font.GothamBold
		b.TextSize = 13
		b.TextColor3 = Color3.fromRGB(245, 245, 245)
		b.Text = text
		b.Modal = true
		b.Parent = win
		Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
		b.MouseButton1Click:Connect(onClick)
		return b
	end

	makeBtn("▶ ถ่ายเต็มเรื่อง (63 วิ · ซิงค์)", UDim2.fromOffset(10, 40), UDim2.fromOffset(180, 34), Color3.fromRGB(36, 118, 92), function()
		task.spawn(beginSession, "full", nil)
	end)
	makeBtn("⚡ เวอร์ชัน TikTok (31 วิ)", UDim2.fromOffset(198, 40), UDim2.fromOffset(182, 34), Color3.fromRGB(162, 92, 34), function()
		task.spawn(beginSession, "short", nil)
	end)

	local lbBtn: TextButton
	lbBtn = makeBtn("แถบหนัง 2.39:1 : เปิด", UDim2.fromOffset(10, 80), UDim2.fromOffset(180, 26), Color3.fromRGB(45, 58, 68), function()
		optLetterbox = not optLetterbox
		lbBtn.Text = "แถบหนัง 2.39:1 : " .. (if optLetterbox then "เปิด" else "ปิด")
	end)
	local tiBtn: TextButton
	tiBtn = makeBtn("คำโปรย/ชื่อเรื่อง : เปิด", UDim2.fromOffset(198, 80), UDim2.fromOffset(182, 26), Color3.fromRGB(45, 58, 68), function()
		optTitles = not optTitles
		tiBtn.Text = "คำโปรย/ชื่อเรื่อง : " .. (if optTitles then "เปิด" else "ปิด")
	end)
	local spdBtn: TextButton
	local trkBtn: TextButton
	trkBtn = makeBtn("🎼 เพลง : " .. MUSIC_TRACKS[musicTrackIdx].name, UDim2.fromOffset(10, 112), UDim2.fromOffset(180, 26), Color3.fromRGB(58, 48, 76), function()
		musicTrackIdx = musicTrackIdx % #MUSIC_TRACKS + 1
		local tr = MUSIC_TRACKS[musicTrackIdx]
		trkBtn.Text = "🎼 เพลง : " .. tr.name
		hdr.Text = "🎬 Trailer (34874 · " .. tr.name .. ") — F6/Esc"
		-- ปรับสปีดเริ่มต้นให้ตรงกับเพลงที่เลือกอัตโนมัติ (0.72x สำหรับ trailer_2, 0.80x สำหรับเพลงอื่น)
		for idx, sv in ipairs(MUSIC_SPEEDS) do
			if math.abs(sv - tr.speed) < 0.01 then
				musicSpeedIdx = idx
				if spdBtn then
					spdBtn.Text = string.format("🎵 สปีด : %.2fx", sv)
				end
				break
			end
		end
	end)
	spdBtn = makeBtn(string.format("🎵 สปีด : %.2fx", MUSIC_SPEEDS[musicSpeedIdx]), UDim2.fromOffset(198, 112), UDim2.fromOffset(182, 26), Color3.fromRGB(58, 48, 76), function()
		musicSpeedIdx = musicSpeedIdx % #MUSIC_SPEEDS + 1
		local spd = MUSIC_SPEEDS[musicSpeedIdx]
		spdBtn.Text = string.format("🎵 สปีด : %.2fx", spd)
		if musicBed and musicBed.Parent then
			musicBed.PlaybackSpeed = spd
		end
	end)

	local singles = {
		{ "1.ไฟรถแหวกหมอก", "road" },
		{ "2.ศาล/ธูปดับ", "shrine" },
		{ "3.เพิงไฟกะพริบ", "shack" },
		{ "4.วิทยุ/ไฟดับ", "radio" },
		{ "5.ผีตานี", "tani" },
		{ "6.นางรำ/ต้นไทร", "banyan" },
		{ "7.เปิดตาทิพย์", "prayersight" },
		{ "8.ศพท้ายกระบะ", "shroud" },
		{ "9.ปิดแผง/ผีใหญ่", "climax" },
		{ "10.หักมุมจบ", "twist" },
	}
	for i, item in ipairs(singles) do
		local col = (i - 1) % 2
		local row = math.floor((i - 1) / 2)
		makeBtn(
			item[1],
			UDim2.fromOffset(10 + col * 188, 144 + row * 29),
			UDim2.fromOffset(180, 24),
			Color3.fromRGB(34, 42, 50),
			function()
				task.spawn(beginSession, "single", item[2])
			end
		)
	end
end

UserInputService.InputBegan:Connect(function(input: InputObject, gpe: boolean)
	if input.KeyCode == Enum.KeyCode.F6 then
		if running then stopTrailer() elseif panelWin then panelWin.Visible = not panelWin.Visible end
	elseif input.KeyCode == Enum.KeyCode.Escape and running then
		stopTrailer()
	elseif not gpe and input.KeyCode == Enum.KeyCode.F7 then
		if running then stopTrailer() else task.spawn(beginSession, "full", nil) end
	end
end)

-- ตรวจวัดตำแหน่งกระดูกจริง + Raycast สิ่งกีดขวาง + การหมุนล้อ + แสงจ้า ระหว่าง Play Test!
local function reportStageQA(tag: string)
	local cam = Workspace.CurrentCamera
	local st = Workspace:FindFirstChild("TrailerStage")
	if not (cam and st) then return end
	if tag == "road" then
		local w = st:FindFirstChild("Wheel_FL", true) :: BasePart?
		if w then
			local lv1 = w.CFrame.UpVector
			task.wait(0.25)
			if w.Parent then
				local lv2 = w.CFrame.UpVector
				local deg = math.deg(math.acos(math.clamp(lv1:Dot(lv2), -1, 1)))
				print(string.format("PLAYQA|road|Wheel_FL|spin_deg_025s=%.1f", deg))
			end
		end
		return
	end
	if tag == "prayersight" then
		local maxB = 0
		for _, d in ipairs(st:GetDescendants()) do
			if d:IsA("Light") and d.Enabled and d.Brightness > maxB then
				maxB = d.Brightness
			end
		end
		print(string.format("PLAYQA|prayersight|maxLightBrightness=%.2f", maxB))
	end
	for _, m in ipairs(st:GetChildren()) do
		if m:IsA("Model") and m:GetPivot().Position.Y > -50 then
			local head = m:FindFirstChild("head", true) :: Bone?
			local handL = m:FindFirstChild("hand.L", true) :: Bone?
			local handR = m:FindFirstChild("hand.R", true) :: Bone?
			local shL = m:FindFirstChild("upper_arm.L", true) :: Bone?
			local shR = m:FindFirstChild("upper_arm.R", true) :: Bone?
			if head then
				local hPos = head.TransformedWorldCFrame.Position
				local vp, on = cam:WorldToViewportPoint(hPos)
				local vs = cam.ViewportSize
				local nx, ny = vp.X / math.max(1, vs.X), vp.Y / math.max(1, vs.Y)
				local rp = RaycastParams.new()
				rp.FilterType = Enum.RaycastFilterType.Exclude
				rp.FilterDescendantsInstances = { m }
				local hit = Workspace:Raycast(cam.CFrame.Position, hPos - cam.CFrame.Position, rp)
				local occ = if hit and hit.Instance then hit.Instance:GetFullName() else "CLEAR"
				local handInfo = ""
				if handL and handR and shL and shR then
					handInfo = string.format("|handL_dy=%.2f|handR_dy=%.2f", handL.TransformedWorldCFrame.Position.Y - shL.TransformedWorldCFrame.Position.Y, handR.TransformedWorldCFrame.Position.Y - shR.TransformedWorldCFrame.Position.Y)
				end
				print(string.format("PLAYQA|%s|%s|on=%s|vp=(%.2f,%.2f)|dist=%.1f|los=%s%s", tag, m.Name, tostring(on), nx, ny, vp.Z, occ, handInfo))
			end
		end
	end
end

-- รันอัตโนมัติเมื่อถูกสั่ง Play Test จาก StudioTestService:ExecutePlayModeAsync({ autoTrailer = "qa" | "full" })
task.spawn(function()
	local mode = ReplicatedStorage:GetAttribute("TrailerAutoRun")
	if not mode then
		local t0 = os.clock()
		while not mode and os.clock() - t0 < 8 do
			task.wait(0.25)
			mode = ReplicatedStorage:GetAttribute("TrailerAutoRun")
		end
	end
	if type(mode) ~= "string" then
		return
	end
	-- รอฉากพร้อมแล้วข้ามคัทซีน
	task.wait(2.0)
	if mode == "qa" then
		-- โหมด PlayTest ตรวจจริงทุกช็อตสำคัญ (~26 วิ) + วัดตำแหน่งมือ/หัวผีจริงบนกล้อง!
		if running then stopTrailer() end
		running = true
		runToken += 1
		local tok = runToken
		if panelGui then panelGui.Enabled = false end
		if ReplicatedStorage:GetAttribute("CutsceneRunning") == true then
			local cutRem = remotes:FindFirstChild("Cutscene")
			if cutRem and cutRem:IsA("RemoteEvent") then cutRem:FireServer("skip") end
			waitSafe(0.4, tok)
		end
		TrailerCmd:FireServer("prep_mode")
		enterCinemaEnv(optLetterbox)
		bindCamera()
		setBlack(0, 0)
		warmupAssets(tok)
		startAmbientBeds(true)
		for _, spec in ipairs({
			{ "road", 2.8 },
			{ "tani", 2.2 },
			{ "banyan", 2.0 },
			{ "prayersight", 3.6 },
			{ "shroud", 2.0 },
			{ "climax", 8.0 },
			{ "twist", 3.5 },
		}) do
			local id = spec[1] :: string
			local probeAt = spec[2] :: number
			task.delay(probeAt, function()
				if running and runToken == tok then
					reportStageQA(id)
				end
			end)
			if not SHOTS[id](tok) then break end
		end
		stopTrailer()
		TrailerCmd:FireServer("end_playtest", "QA_OK")
	elseif mode == "scan_music" then
		-- สแกนกราฟความดัง (PlaybackLoudness) ของ trailer_2 ที่ความเร็ว 2.0x เพื่อหาจุดจังหวะกลอง/ฆ้อง/ช่วงพีคจริง!
		local s = Instance.new("Sound")
		s.SoundId = MUSIC_TRACKS[1].id
		s.Volume = 0.05
		s.PlaybackSpeed = 2.0
		s.Looped = false
		s.Parent = soundFolder
		pcall(function() ContentProvider:PreloadAsync({ s }) end)
		local tWait = os.clock()
		while not s.IsLoaded and os.clock() - tWait < 8 do task.wait(0.1) end
		print(string.format("MUSIC_SCAN|START|len=%.2f|loaded=%s", s.TimeLength, tostring(s.IsLoaded)))
		s:Play()
		local bins: { [number]: { sum: number, max: number, n: number } } = {}
		local maxTrackSec = math.min(56, math.max(10, s.TimeLength - 1))
		local tStart = os.clock()
		while s.IsPlaying and s.TimePosition < maxTrackSec and os.clock() - tStart < 35 do
			local tp = s.TimePosition
			local l = s.PlaybackLoudness
			local bi = math.floor(tp * 4) -- 0.25s ต่อ bin
			local b = bins[bi]
			if not b then
				b = { sum = 0, max = 0, n = 0 }
				bins[bi] = b
			end
			b.sum += l
			if l > b.max then b.max = l end
			b.n += 1
			RunService.RenderStepped:Wait()
		end
		s:Stop()
		s:Destroy()
		-- พิมพ์สรุปทีละ 1 วินาที (แสดงทั้ง max และ avg ของ 4 sub-bins 0.25s)
		local maxBin = math.floor(maxTrackSec * 4)
		for sec = 0, math.floor(maxTrackSec) - 1 do
			local parts = {}
			for q = 0, 3 do
				local b = bins[sec * 4 + q]
				if b and b.n > 0 then
					table.insert(parts, string.format("%.0f/%.0f", b.sum / b.n, b.max))
				else
					table.insert(parts, "0/0")
				end
			end
			print(string.format("MUSIC_BIN|t=%02d|t72=%.1f|%s", sec, sec / 0.72, table.concat(parts, " ")))
		end
		print("MUSIC_SCAN|END|bins=" .. tostring(maxBin))
		TrailerCmd:FireServer("end_playtest", "SCAN_OK")
	elseif string.match(mode, "^single:") then
		local sid = string.sub(mode, 8)
		if running then stopTrailer() end
		running = true
		runToken += 1
		local tok = runToken
		if panelGui then panelGui.Enabled = false end
		if ReplicatedStorage:GetAttribute("CutsceneRunning") == true then
			local cutRem = remotes:FindFirstChild("Cutscene")
			if cutRem and cutRem:IsA("RemoteEvent") then cutRem:FireServer("skip") end
			waitSafe(0.35, tok)
		end
		TrailerCmd:FireServer("prep_mode")
		enterCinemaEnv(optLetterbox)
		bindCamera()
		task.delay(1.8, function()
			if running and runToken == tok then
				reportStageQA(sid)
				local st = Workspace:FindFirstChild("TrailerStage")
				local m = st and st:FindFirstChild("ghost_tani") :: Model?
				if m then
					local sh = m:FindFirstChild("upper_arm.R", true) :: Bone?
					local el = m:FindFirstChild("forearm.R", true) :: Bone?
					local ha = m:FindFirstChild("hand.R", true) :: Bone?
					local fwd = m:GetPivot().LookVector
					if sh and el and ha then
						local d1 = el.TransformedWorldCFrame.Position - sh.TransformedWorldCFrame.Position
						local d2 = ha.TransformedWorldCFrame.Position - el.TransformedWorldCFrame.Position
						print(string.format("TANI_ARM|up_fwd=%.2f|up_y=%.2f|fore_fwd=%.2f|fore_y=%.2f", d1:Dot(fwd), d1.Y, d2:Dot(fwd), d2.Y))
					end
				end
			end
		end)
		if SHOTS[sid] then SHOTS[sid](tok) end
		stopTrailer()
		TrailerCmd:FireServer("end_playtest", "SINGLE_OK_" .. sid)
	elseif mode == "full" then
		beginSession("full", nil)
		TrailerCmd:FireServer("end_playtest", "FULL_OK")
	end
end)

print("🎬 [TrailerDirector 34874] Client ready — เพลงหลัก trailer_2 (118951834420122)!")
