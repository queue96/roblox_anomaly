-- DeathScreen.client.luau
-- แพ้ (ธูปดับหมด): ตัวละครล้มนอนตาย (Server ทำ), ควบคุมไม่ได้, ตาริบหรี่แล้วปิดสนิท แล้วลืมตาออกพร้อมกล้อง
-- แพนถอยขึ้นมองร่างตัวเอง, จอแดง
-- แล้วถาม "เริ่มคืนใหม่ไหม?" [เริ่มใหม่] [กลับ Lobby (Teleport)]  ใครกดเริ่มใหม่ก่อนนับทั้งร้าน
-- เกิดใหม่ (Server LoadCharacter) แล้วจอนี้หายไปเอง

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
local LanguageModule = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LanguageModule"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local GameState = remotes:WaitForChild("GameState") :: RemoteEvent
local DeathChoice = remotes:WaitForChild("DeathChoice") :: RemoteEvent

local function lang(): string
	return LanguageModule.Normalize(localPlayer:GetAttribute("Lang") :: string?)
end
local function ui(key: string): string
	return LanguageModule.GetUI(key, lang())
end

local C = {
	Ink = Color3.fromRGB(8, 7, 6),
	Cream = Color3.fromRGB(236, 228, 208),
	Dim = Color3.fromRGB(190, 170, 160),
	Blood = Color3.fromRGB(150, 18, 16),
	Line = Color3.fromRGB(120, 60, 50),
}
local FONT_BODY = Font.fromEnum(Enum.Font.SpecialElite)
local FONT_SCARY = Font.fromEnum(Enum.Font.Creepster)

local function new(className: string, props: { [string]: any }, parent: Instance?): any
	local o = Instance.new(className)
	for k, v in pairs(props) do
		(o :: any)[k] = v
	end
	if parent then
		o.Parent = parent
	end
	return o
end

-- ---------------------------------------------------------------- ควบคุมตัวละคร
-- ไม่มี PlayerModule ใน PlayerScripts ก็ไม่เป็นไร (เกมนี้ไม่มี): ตอนแพ้ Server ยึดตัว + WalkSpeed 0 ให้อยู่แล้ว
-- (เดิม WaitForChild ไม่มีกำหนด = ค้างตลอด จอตายไม่ขึ้นเลย)
local function controls()
	local ok, mod = pcall(function()
		local ps = localPlayer:WaitForChild("PlayerScripts", 2)
		local pm = ps and ps:WaitForChild("PlayerModule", 1)
		return if pm then require(pm) :: any else nil
	end)
	return if ok and mod then mod:GetControls() else nil
end

-- ---------------------------------------------------------------- UI
local gui = new("ScreenGui", {
	Name = "DeathScreen",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ScreenInsets = Enum.ScreenInsets.None, -- เต็มจอจริงถึงขอบ (มือถือมีติ่ง/ขอบโค้ง: ค่าเริ่มต้นถูกบีบไว้ใน safe area เหลือแถบเกินขอบ)
	AutoLocalize = false,
	DisplayOrder = 20,
	Enabled = false,
}, localPlayer:WaitForChild("PlayerGui"))
require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UiFit")).Attach(gui) -- คอมจอใหญ่ขยาย / จอเตี้ยย่อ (shared/UiFit)

local red = new("Frame", { Name = "Red", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(110, 0, 0), BackgroundTransparency = 1, BorderSizePixel = 0 }, gui)
-- ขอบจอดำ
local edge = new("Frame", { Name = "Edge", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0, BorderSizePixel = 0 }, gui)
new("UIGradient", {
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(0.22, 1),
		NumberSequenceKeypoint.new(0.78, 1),
		NumberSequenceKeypoint.new(1, 0.15),
	}),
}, edge)

local box = new("Frame", {
	Name = "Box",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.new(0.88, 0, 0, 230),
	BackgroundTransparency = 1,
}, gui)
new("UISizeConstraint", { MaxSize = Vector2.new(820, 260) }, box)
local title = new("TextLabel", {
	Name = "Title",
	Size = UDim2.new(1, 0, 0, 70),
	BackgroundTransparency = 1,
	FontFace = FONT_SCARY,
	TextScaled = true,
	TextColor3 = Color3.fromRGB(235, 40, 30),
	TextTransparency = 1,
}, box)
new("UITextSizeConstraint", { MaxTextSize = 64 }, title)
new("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 2, Transparency = 0.2 }, title)
local message = new("TextLabel", {
	Name = "Message",
	Position = UDim2.new(0, 0, 0, 74),
	Size = UDim2.new(1, 0, 0, 44),
	BackgroundTransparency = 1,
	FontFace = FONT_BODY,
	TextScaled = true,
	TextWrapped = true,
	TextColor3 = C.Cream,
	TextTransparency = 1,
}, box)
new("UITextSizeConstraint", { MaxTextSize = 26 }, message)
new("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 1, Transparency = 0.3 }, message)
local ask = new("TextLabel", {
	Name = "Ask",
	Position = UDim2.new(0, 0, 0, 130),
	Size = UDim2.new(1, 0, 0, 28),
	BackgroundTransparency = 1,
	FontFace = FONT_BODY,
	TextScaled = true,
	TextColor3 = C.Dim,
	TextTransparency = 1,
}, box)
new("UITextSizeConstraint", { MaxTextSize = 22 }, ask)

local buttons = new("Frame", { Name = "Buttons", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 172), Size = UDim2.new(0, 0, 0, 40), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, Visible = false }, box)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 16), SortOrder = Enum.SortOrder.LayoutOrder }, buttons)
local function button(order: number): TextButton
	local b = new("TextButton", {
		Size = UDim2.new(0, 160, 0, 40),
		BackgroundColor3 = C.Ink,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
		FontFace = FONT_BODY,
		TextColor3 = C.Cream,
		TextSize = 20,
		AutoButtonColor = false,
		LayoutOrder = order,
	}, buttons)
	new("UIStroke", { Color = C.Line, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	b.MouseEnter:Connect(function()
		b.BackgroundColor3 = C.Blood
	end)
	b.MouseLeave:Connect(function()
		b.BackgroundColor3 = C.Ink
	end)
	return b
end
-- ---------------------------------------------------------------- สรุปคืนนี้ใต้ปุ่ม (ผู้ใช้ 2026-11-08): รอดมาได้นานเท่าไหร่ + ผีที่พลาด จุดสังเกต
local NightRecap = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("NightRecap")) :: any
local recapData: { [string]: any }? = nil
local recapBox = new("Frame", {
	Name = "Recap",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0.5, 40),
	Size = UDim2.new(0.7, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundColor3 = C.Ink,
	BackgroundTransparency = 0.35,
	BorderSizePixel = 0,
	Visible = false,
}, gui)
new("UISizeConstraint", { MaxSize = Vector2.new(560, 320) }, recapBox)
new("UIPadding", { PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10), PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14) }, recapBox)
new("UIStroke", { Color = C.Line, Thickness = 1, Transparency = 0.3 }, recapBox)
new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6) }, recapBox)
local function drawRecap()
	for _, ch in ipairs(recapBox:GetChildren()) do
		if ch:IsA("GuiObject") then
			ch:Destroy()
		end
	end
	local d = recapData
	local cam = Workspace.CurrentCamera
	local shortScreen = cam ~= nil and cam.ViewportSize.Y < 500
	-- มีสรุป = ยกข้อความ/ปุ่มขึ้นครึ่งบน ให้สรุปอยู่ครึ่งล่าง (จอมือถือเตี้ย: ยกขึ้นนิดหน่อยและบีบกรอบสรุปไม่ให้ล้นขอบล่าง)
	box.Position = if d then UDim2.new(0.5, 0, 0.5, if shortScreen then -82 else -95) else UDim2.fromScale(0.5, 0.5)
	recapBox.Position = UDim2.new(0.5, 0, 0.5, if shortScreen then 32 else 40)
	recapBox.Size = UDim2.new(if shortScreen then 0.86 else 0.7, 0, 0, 0)
	if not d then
		return
	end
	local l = lang()
	local vars = { t = NightRecap.FormatTime(d.time, l), money = d.team or 0, target = d.target or 0 }
	local line = string.gsub(ui("DeathSurvived"), "{(%w+)}", function(k)
		return tostring(vars[k])
	end)
	new("TextLabel", {
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, 24),
		BackgroundTransparency = 1,
		FontFace = FONT_BODY,
		TextSize = if shortScreen then 16 else 19,
		TextColor3 = C.Cream,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = line,
	}, recapBox)
	NightRecap.Build(recapBox, d, l, {
		font = FONT_BODY,
		text = C.Cream,
		dim = C.Dim,
		good = Color3.fromRGB(150, 205, 130),
		bad = Color3.fromRGB(235, 80, 60),
		line = C.Line,
		size = if shortScreen then 14 else 16,
		maxHeight = if shortScreen then 115 else 200,
	}, 2)
end

local restartBtn = button(1)
restartBtn.Modal = true -- ปลดล็อกเมาส์
local quitBtn = button(2)

local ENDING_ACCENT: { [string]: Color3 } = {
	Ending_Bad = Color3.fromRGB(220, 48, 40),
	Ending_Beast = Color3.fromRGB(235, 138, 32),
	Ending_WanPhraTaken = Color3.fromRGB(160, 140, 200), -- ฉากจบ 10 คืนวันพระ (ไม่ใช้แดงเพิ่ม)
}

local function drawTexts()
	local endKey = recapData and recapData.ending
	if endKey == "Ending_Bad" or endKey == "Ending_Beast" or endKey == "Ending_WanPhraTaken" then
		local tagText, titleText = LanguageModule.GetEnding(endKey, lang())
		local numText = LanguageModule.FormatEndingNumber(endKey, lang())
		title.Text = titleText
		local loseSub = if endKey == "Ending_Beast" then ui("LoseBeast") else ui("Lose")
		message.Text = numText .. "  ·  " .. tagText .. "  ·  " .. loseSub
	else
		title.Text = ui("DeathTitle")
		message.Text = ui("Lose")
	end
	ask.Text = ui("AskRestart")
	restartBtn.Text = ui("Restart")
	quitBtn.Text = ui("Quit")
end
drawTexts()
localPlayer:GetAttributeChangedSignal("Lang"):Connect(function()
	drawTexts()
	drawRecap()
end)

-- ---------------------------------------------------------------- เพลงจอตาย
-- เล่นวนตอนจอถามว่าจะเริ่มใหม่หรือกลับ Lobby จนจอนี้ปิด (เจ้าของเกมอัปโหลด) กลุ่ม Music ปรับได้ในหน้าตั้งค่า
local DEATH_MUSIC_ID = "rbxassetid://111438100874990"
local DEATH_MUSIC_VOLUME = 0.5
local SoundService = game:GetService("SoundService")
local deathMusic = Instance.new("Sound")
deathMusic.Name = "DeathMusic"
deathMusic.SoundId = DEATH_MUSIC_ID
deathMusic.Volume = DEATH_MUSIC_VOLUME
deathMusic.Looped = true
deathMusic:SetAttribute("SoundCategory", "Music")
deathMusic.Parent = SoundService

-- ---------------------------------------------------------------- ศพให้เห็นบนจอตัวเอง
-- เกมนี้มุมมองบุคคลที่หนึ่ง: Roblox ซ่อนตัวเราเองบนจอเรา (LocalTransparencyModifier = 1) แม้กล้องถอยออกไปแล้ว
-- -> ตอนจอตายบังคับให้เห็นตัวเองทุกเฟรม + ไฟสลัวเหนือร่าง (ไฟดับ/กลางคืนมืดจนมองไม่เห็นศพ)
local RunService = game:GetService("RunService")
local corpseConn: boolean? = nil
local corpseLight: Instance? = nil
local function showCorpse(char: Model, root: BasePart)
	-- (หลังสคริปต์กล้อง/บุคคลที่หนึ่งทุกตัว ไม่ให้ถูกตั้งกลับเป็นซ่อน)
	RunService:UnbindFromRenderStep("DeathCorpseVisible")
	RunService:BindToRenderStep("DeathCorpseVisible", Enum.RenderPriority.Last.Value + 10, function()
		for _, d in ipairs(char:GetDescendants()) do
			if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
				d.LocalTransparencyModifier = 0
			end
		end
	end)
	corpseConn = true
	if corpseLight then
		corpseLight:Destroy()
	end
	local a = Instance.new("Attachment")
	a.Name = "CorpseLight"
	a.WorldPosition = root.Position + Vector3.new(0.6, 3.5, 1.2)
	a.Parent = Workspace.Terrain
	local l = Instance.new("PointLight")
	l.Color = Color3.fromRGB(255, 190, 170)
	l.Brightness = 0
	l.Range = 9
	l.Shadows = true
	l.Parent = a
	TweenService:Create(l, TweenInfo.new(2.5), { Brightness = 1.6 }):Play()
	corpseLight = a
end
local function hideCorpse()
	if corpseConn then
		RunService:UnbindFromRenderStep("DeathCorpseVisible")
		corpseConn = nil
	end
	if corpseLight then
		corpseLight:Destroy()
		corpseLight = nil
	end
end

-- ---------------------------------------------------------------- ซ่อน HUD ที่ใช้ไม่ได้แล้วตอนตาย
-- เหลือแค่จอตาย + ปุ่มตั้งค่า (SettingsGui) ไม่ให้ข้อความ/ปุ่มเกมทับศพ (ผู้ใช้ขอ 2026-11-03)
-- ไม่แตะค่าตั้งค่า ShowHUD ของผู้เล่น: ปิด ScreenGui ชั่วคราวแล้วคืนค่าเดิมตอนชุบ/เกิดใหม่
local HIDE_ON_DEATH = { "PumpHUD", "ItemSlots", "Tutorial", "PrayerHUD", "BookGui", "BookButtonGui", "QuickChatGui", "TouchGui", "GeneratorMinigame", "GeneratorShock" }
local NO_RESTORE = { GeneratorMinigame = true, GeneratorShock = true } -- หน้าจอชั่วคราว: ตายแล้วปิดทิ้ง ไม่เปิดคืน
local ProximityPromptService = game:GetService("ProximityPromptService")
local hiddenGuis: { [ScreenGui]: boolean } = {}
local hudHidden = false
local settingsOrder: number? = nil
local function hideHud()
	hudHidden = true
	-- ปุ่มตั้งค่าอยู่เหนือจอแดง/ขอบดำของจอตาย (ยังกดได้ ไม่หม่น)
	local sg = localPlayer.PlayerGui:FindFirstChild("SettingsGui")
	if sg and sg:IsA("ScreenGui") then
		settingsOrder = settingsOrder or sg.DisplayOrder
		sg.DisplayOrder = gui.DisplayOrder + 5
	end
	ProximityPromptService.Enabled = false
	task.spawn(function()
		-- ปิดซ้ำเรื่อยๆ ระหว่างตาย (สคริปต์ HUD บางตัวเปิดตัวเองกลับตอนสถานะเปลี่ยน)
		while hudHidden do
			for _, name in ipairs(HIDE_ON_DEATH) do
				local g = localPlayer.PlayerGui:FindFirstChild(name)
				if g and g:IsA("ScreenGui") and g.Enabled then
					if hiddenGuis[g] == nil then
						hiddenGuis[g] = true
					end
					g.Enabled = false
				end
			end
			ProximityPromptService.Enabled = false
			task.wait(0.2)
		end
	end)
end
local function showHud()
	if not hudHidden then
		return
	end
	hudHidden = false
	local sg = localPlayer.PlayerGui:FindFirstChild("SettingsGui")
	if sg and sg:IsA("ScreenGui") and settingsOrder then
		sg.DisplayOrder = settingsOrder
	end
	settingsOrder = nil
	for g in pairs(hiddenGuis) do
		if g.Parent and not NO_RESTORE[g.Name] then
			g.Enabled = true
		end
	end
	table.clear(hiddenGuis)
	ProximityPromptService.Enabled = true
end

-- สถานะจอตาย: ต้องประกาศก่อนการ์ดฉากจบ (ใช้ dead ข้างใน) — เดิมประกาศทีหลัง dead ในการ์ดเลยเป็น global nil
-- การ์ดไม่ขึ้นข้อความ ไม่ปิดเอง ฉากดำทับจอค้าง ไม่มีหน้าสรุป/ปุ่มกลับ Lobby (ผู้เล่นเจอจริง 2026-12-05)
local dead = false
local pulseToken = 0

-- ---------------------------------------------------------------- การ์ดคำบรรยายฉากจบ (สิ้นควันธูป)
local badEpilogueGui: ScreenGui? = nil
local badEpilogueToken = 0
local function closeBadEpilogue()
	badEpilogueToken += 1
	pcall(function()
		ContextActionService:UnbindAction("BadEpilogueContinue")
	end)
	if badEpilogueGui then
		badEpilogueGui:Destroy()
		badEpilogueGui = nil
	end
end

local function showBadEpilogue(endingKey: string, isNew: boolean, onDone: () -> ())
	closeBadEpilogue()
	badEpilogueToken += 1
	local my = badEpilogueToken
	local tagText, titleText, epilogueText = LanguageModule.GetEnding(endingKey, lang())
	local numText = LanguageModule.FormatEndingNumber(endingKey, lang())
	local accent = ENDING_ACCENT[endingKey] or Color3.fromRGB(220, 48, 40)

	local sg = Instance.new("ScreenGui")
	sg.Name = "BadEndingEpilogue"
	sg.IgnoreGuiInset = true
	sg.ScreenInsets = Enum.ScreenInsets.None
	sg.ResetOnSpawn = false
	sg.AutoLocalize = false
	sg.DisplayOrder = 65
	sg.Parent = localPlayer.PlayerGui
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UiFit")).Attach(sg)
	badEpilogueGui = sg

	local startBlack = endingKey == "Ending_Beast" or endingKey == "Ending_WanPhraTaken"
	local bg = new("TextButton", {
		Name = "Backdrop",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = if startBlack then 0 else 1,
		BorderSizePixel = 0,
		Text = "",
		Modal = true,
		AutoButtonColor = false,
	}, sg)
	if not startBlack then
		TweenService:Create(bg, TweenInfo.new(0.8), { BackgroundTransparency = 0.08 }):Play()
	end

	local camNow = Workspace.CurrentCamera
	local small = LanguageModule.TouchMode == true or (camNow ~= nil and camNow.ViewportSize.Y < 500)
	local wrap = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, if small then 0.46 else 0.48),
		Size = UDim2.new(if small then 0.88 else 0.84, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, bg)
	new("UISizeConstraint", { MaxSize = Vector2.new(760, 560) }, wrap)
	local wrapScale = new("UIScale", { Scale = 1 }, wrap)
	local wrapLayout = new("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, if small then 6 else 12) }, wrap)

	local ord = 0
	local function nextO(): number
		ord += 1
		return ord
	end

	local tagLbl = new("TextLabel", {
		LayoutOrder = nextO(),
		Size = UDim2.new(1, 0, 0, if small then 18 else 24),
		BackgroundTransparency = 1,
		FontFace = FONT_BODY,
		TextSize = if small then 14 else 18,
		TextColor3 = accent,
		TextTransparency = 1,
		Text = if isNew then (numText .. "  ·  " .. tagText .. "  ·  " .. ui("EndingNewBadge")) else (numText .. "  ·  " .. tagText),
	}, wrap)
	local titleLbl = new("TextLabel", {
		LayoutOrder = nextO(),
		Size = UDim2.new(1, 0, 0, if small then 34 else 48),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		FontFace = FONT_BODY,
		TextSize = if small then 26 else 40,
		TextColor3 = C.Cream,
		TextTransparency = 1,
		TextWrapped = true,
		Text = titleText,
	}, wrap)
	local rule = new("Frame", {
		LayoutOrder = nextO(),
		Size = UDim2.new(0, if small then 120 else 160, 0, 1),
		BackgroundColor3 = accent,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, wrap)
	new("Frame", { LayoutOrder = nextO(), Size = UDim2.new(1, 0, 0, if small then 2 else 6), BackgroundTransparency = 1 }, wrap)

	local lineLabels: { TextLabel } = {}
	for part in string.gmatch(epilogueText, "[^\n]+") do
		local l = new("TextLabel", {
			LayoutOrder = nextO(),
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			FontFace = FONT_BODY,
			TextSize = if small then 16 else 23,
			TextColor3 = C.Cream,
			TextTransparency = 1,
			TextWrapped = true,
			LineHeight = if small then 1.15 else 1.25,
			Text = part,
		}, wrap)
		table.insert(lineLabels, l)
	end

	-- ย่อเนื้อหาการ์ดอัตโนมัติถ้าความสูงเกินพื้นที่จอ (กันชนขอบบน/ปุ่มแตะไปต่อบนมือถือจอเตี้ย 360px)
	local function fitWrap()
		local avail = bg.AbsoluteSize.Y * 0.74
		local want = wrapLayout.AbsoluteContentSize.Y
		if avail > 40 and want > avail then
			wrapScale.Scale = math.clamp(avail / want, 0.65, 1)
		else
			wrapScale.Scale = 1
		end
	end
	wrapLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(fitWrap)
	bg:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitWrap)
	task.defer(fitWrap)

	local hintLbl = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, if small then -14 else -30),
		Size = UDim2.new(0.9, 0, 0, 22),
		BackgroundTransparency = 1,
		FontFace = FONT_BODY,
		TextSize = if small then 13 else 15,
		TextColor3 = C.Dim,
		TextTransparency = 1,
		Text = ui("EndingContinue"),
	}, bg)

	local finished = false
	local canProceed = false
	local function proceed()
		if finished or badEpilogueToken ~= my then
			return
		end
		finished = true
		pcall(function()
			ContextActionService:UnbindAction("BadEpilogueContinue")
		end)
		TweenService:Create(bg, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
		for _, d in ipairs(sg:GetDescendants()) do
			if d:IsA("TextLabel") then
				TweenService:Create(d, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
			elseif d == rule then
				TweenService:Create(rule, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
			end
		end
		task.delay(0.52, function()
			if badEpilogueGui == sg then
				sg:Destroy()
				badEpilogueGui = nil
			end
			onDone()
		end)
	end

	bg.Activated:Connect(function()
		if canProceed then
			proceed()
		end
	end)
	ContextActionService:BindAction("BadEpilogueContinue", function(_, state)
		if state == Enum.UserInputState.Begin and canProceed then
			proceed()
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.Return, Enum.KeyCode.KeypadEnter, Enum.KeyCode.Space, Enum.KeyCode.ButtonA)

	task.spawn(function()
		task.wait(0.35)
		if badEpilogueToken ~= my or not dead then return end
		TweenService:Create(tagLbl, TweenInfo.new(0.7), { TextTransparency = 0 }):Play()
		TweenService:Create(titleLbl, TweenInfo.new(0.9), { TextTransparency = 0 }):Play()
		TweenService:Create(rule, TweenInfo.new(0.9), { BackgroundTransparency = 0.25 }):Play()
		task.wait(0.85)
		for _, l in ipairs(lineLabels) do
			if badEpilogueToken ~= my or finished or not dead then return end
			TweenService:Create(l, TweenInfo.new(0.85), { TextTransparency = 0 }):Play()
			task.wait(1.35)
		end
		-- ไม่ข้ามเอง: ขึ้นครบทุกบรรทัดแล้วรอผู้เล่นกด/แตะไปต่อ (ผู้ใช้ 2026-12-11 "ผู้เล่นมักอ่านไม่ทัน")
		--   กดได้หลังขึ้นครบเท่านั้น: กันกด/แตะค้างจากตอนผีหลอกแล้วการ์ดหายก่อนได้อ่าน
		--   กันค้าง: มีคนกดเริ่มใหม่ = DeathChoice ปิดการ์ด · showDeath เผื่อปิดเองที่ BAD_EPILOGUE_MAX
		canProceed = true
		local waitStart = os.clock()
		while not finished and badEpilogueToken == my and dead and os.clock() - waitStart < 150 do
			TweenService:Create(hintLbl, TweenInfo.new(0.9, Enum.EasingStyle.Sine), { TextTransparency = 0 }):Play()
			task.wait(1.1)
			if finished or badEpilogueToken ~= my or not dead then
				break
			end
			TweenService:Create(hintLbl, TweenInfo.new(0.9, Enum.EasingStyle.Sine), { TextTransparency = 0.55 }):Play()
			task.wait(1.1)
		end
		proceed()
	end)
end

-- ---------------------------------------------------------------- เปิด / ปิดจอตาย

local function revealDeathUI()
	if not dead then
		return
	end
	TweenService:Create(title, TweenInfo.new(1.2), { TextTransparency = 0 }):Play()
	TweenService:Create(message, TweenInfo.new(1.4), { TextTransparency = 0 }):Play()
	task.delay(0.9, function()
		if dead then
			TweenService:Create(ask, TweenInfo.new(0.9), { TextTransparency = 0 }):Play()
			buttons.Visible = true
			recapBox.Visible = recapData ~= nil
		end
	end)
end

local deathSeq = 0
local function showDeath()
	if dead then
		return
	end
	dead = true
	deathSeq += 1
	local myDeath = deathSeq
	hideHud()
	local rd = recapData
	-- ฉากจบ 5 / 10: คัทซีนเช้าเล่นจบแล้ว ผู้เล่นหายตัวไป (ไม่มีร่าง) -> พื้นหลังมืดสนิท ไม่มีจอแดง/ไม่แพนกล้องหาร่าง
	local isBeastEnding = rd ~= nil and (rd.ending == "Ending_Beast" or rd.ending == "Ending_WanPhraTaken")
	if isBeastEnding and rd then
		if _G.ClearSamingCatch then
			_G.ClearSamingCatch()
		end
		drawTexts()
		local ctl = controls()
		if ctl then
			ctl:Disable()
		end
		gui.Enabled = true
		deathMusic.Volume = DEATH_MUSIC_VOLUME
		deathMusic.TimePosition = 0
		deathMusic:Play()
		buttons.Visible = false
		restartBtn.Active = true
		quitBtn.Active = true
		-- ฉากจบที่ 5: พื้นหลังมืดสนิทโทนอำพัน ไม่มีจอแดง/ไม่มีศพ (ผู้เล่นหายตัวไปแล้ว)
		red.BackgroundColor3 = Color3.fromRGB(10, 8, 6)
		red.BackgroundTransparency = 0.06
		edge.BackgroundTransparency = 0
		title.TextColor3 = ENDING_ACCENT[rd.ending] or ENDING_ACCENT.Ending_Beast
		local cam = Workspace.CurrentCamera
		if cam then
			cam.CameraType = Enum.CameraType.Scriptable
			cam.CFrame = CFrame.lookAt(Vector3.new(-14, 7, -26), Vector3.new(0, 5, 8))
		end
		for _, t in ipairs({ title, message, ask }) do
			t.TextTransparency = 1
		end
		local nf = rd.newFor
		local isNew = type(nf) == "table" and (nf[localPlayer.UserId] == true or nf[tostring(localPlayer.UserId)] == true)
		showBadEpilogue(rd.ending, isNew, revealDeathUI)
		task.delay(160, function() -- กันค้าง (การ์ดรอกดเอง 2026-12-11 เดิม 25 วิ)
			if myDeath == deathSeq and dead and not buttons.Visible and restartBtn.Active then
				closeBadEpilogue()
				revealDeathUI()
			end
		end)
		return
	end
	red.BackgroundColor3 = Color3.fromRGB(110, 0, 0)
	title.TextColor3 = Color3.fromRGB(235, 40, 30)
	-- ถ้าผีกำลังหลอกเต็มจออยู่ (ธูปดอกสุดท้าย) ให้หลอกจบก่อนค่อยขึ้นจอตาย
	local scare = localPlayer.PlayerGui:FindFirstChild("Jumpscare") :: ScreenGui?
	local t0 = os.clock()
	while scare and scare.Enabled and os.clock() - t0 < 4 do
		task.wait(0.05)
	end
	drawTexts()
	local ctl = controls()
	if ctl then
		ctl:Disable()
	end
	-- ตาริบหรี่ (ลืม-ปิดไม่สุด 2-3 ครั้ง) แล้วปิดสนิท -> ตอนมืดย้ายกล้องไปชิดร่าง -> ลืมตาออกพร้อมแพนกล้องถอยขึ้น
	-- ให้เห็นว่าตัวเองนอนตายอยู่ (หนังตามาจาก client/HauntEffects)
	local lids = _G.HauntLids
	if lids then
		for _, step in ipairs({ { 0.5, 0.5 }, { 0.3, 0.35 }, { 0.7, 0.6 }, { 0.45, 0.35 }, { 0.85, 0.7 }, { 0.7, 0.4 }, { 1, 0.9 } }) do
			lids(step[1], step[2])
			task.wait(step[2] + 0.12)
			if not dead then
				return
			end
		end
		task.wait(0.8)
	end
	gui.Enabled = true
	deathMusic.Volume = DEATH_MUSIC_VOLUME
	deathMusic.TimePosition = 0
	deathMusic:Play()
	buttons.Visible = false
	restartBtn.Active = true
	quitBtn.Active = true
	red.BackgroundTransparency = 1
	edge.BackgroundTransparency = 1
	for _, t in ipairs({ title, message, ask }) do
		t.TextTransparency = 1
	end
	-- กล้อง: เริ่มชิดร่าง (ตอนตายังปิด) แล้วค่อยๆ แพนถอยขึ้นมองร่างที่นอนอยู่
	local cam = Workspace.CurrentCamera
	local char = localPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if char and root then
		showCorpse(char, root)
	end
	if cam and root then
		cam.CameraType = Enum.CameraType.Scriptable
		local p = root.Position
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { char :: Instance }
		-- ไม่ลอยสูง (หลังคาสังกะสีบางชิ้นยิงไม่โดน ถ้าลอยสูงกล้องจะจมในหลังคาจนจอขาว)
		local hit = Workspace:Raycast(p, Vector3.new(0, 10, 0), params)
		local up = if hit then math.clamp((hit.Position.Y - p.Y) - 0.8, 2.5, 4.5) else 4.5
		cam.CFrame = CFrame.lookAt(p + Vector3.new(0.3, 1.2, 0.6), p)
		TweenService:Create(cam, TweenInfo.new(4.5, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { CFrame = CFrame.lookAt(p + Vector3.new(1.2, up, 2.4), p) }):Play()
	end
	if lids then
		lids(0, 2.2)
	end
	TweenService:Create(red, TweenInfo.new(1.2), { BackgroundTransparency = 0.6 }):Play()
	TweenService:Create(edge, TweenInfo.new(1.5), { BackgroundTransparency = 0 }):Play()
	-- ฉากจบ 10 (คืนวันพระธูปดับหมด) ใช้จอตาย/การ์ดคำบรรยายแบบเดียวกับจบสิ้นควันธูป
	local badKey = if recapData ~= nil and recapData.ending == "Ending_Bad" then recapData.ending else nil
	if badKey and recapData then
		local isNew = type(recapData.newFor) == "table" and (recapData.newFor[localPlayer.UserId] == true or recapData.newFor[tostring(localPlayer.UserId)] == true)
		-- ให้กล้องแพนถอยขึ้นมองร่างตัวเองก่อน ~3.2 วิ แล้วขึ้นคำบรรยายฉากจบ "สิ้นควันธูป" -> ค่อยเข้าหน้าจอสรุป/เริ่มใหม่
		task.delay(3.2, function()
			if myDeath == deathSeq and dead then
				showBadEpilogue(badKey :: string, isNew, revealDeathUI)
			end
		end)
		-- กันค้าง: การ์ดปกติปิดเองไม่เกิน ~15 วิ ถ้ายังไม่มีปุ่ม = ปิดการ์ดแล้วขึ้นหน้าสรุป/ปุ่มเอง
		task.delay(160, function() -- กันค้าง (การ์ดรอกดเอง 2026-12-11 เดิม 25 วิ)
			if myDeath == deathSeq and dead and not buttons.Visible and restartBtn.Active then -- (Active = false: มีคนกดเริ่มใหม่แล้ว ปุ่มซ่อนตั้งใจ)
				closeBadEpilogue()
				revealDeathUI()
			end
		end)
	else
		task.delay(1.2, function()
			TweenService:Create(title, TweenInfo.new(1.4), { TextTransparency = 0 }):Play()
			TweenService:Create(message, TweenInfo.new(1.8), { TextTransparency = 0 }):Play()
		end)
		task.delay(3, function()
			if dead then
				TweenService:Create(ask, TweenInfo.new(1), { TextTransparency = 0 }):Play()
				buttons.Visible = true
				recapBox.Visible = recapData ~= nil
			end
		end)
	end
	-- จอแดงเต้นช้าๆ เหมือนชีพจร
	pulseToken += 1
	local my = pulseToken
	task.spawn(function()
		task.wait(1.4)
		while dead and pulseToken == my do
			TweenService:Create(red, TweenInfo.new(0.9, Enum.EasingStyle.Sine), { BackgroundTransparency = 0.7 }):Play()
			task.wait(0.95)
			TweenService:Create(red, TweenInfo.new(0.9, Enum.EasingStyle.Sine), { BackgroundTransparency = 0.55 }):Play()
			task.wait(0.95)
		end
	end)
end

local function hideDeath()
	closeBadEpilogue()
	if not dead then
		return
	end
	dead = false
	recapBox.Visible = false
	hideCorpse()
	showHud()
	pulseToken += 1
	gui.Enabled = false
	if _G.HauntLids then -- (ชุบชีวิตระหว่างตากำลังปิด: ลืมตา)
		_G.HauntLids(0, 0.3)
	end
	local fade = TweenService:Create(deathMusic, TweenInfo.new(0.8), { Volume = 0 })
	fade.Completed:Once(function()
		if not dead then
			deathMusic:Stop()
		end
	end)
	fade:Play()
	local ctl = controls()
	if ctl then
		ctl:Enable()
	end
	local cam = Workspace.CurrentCamera
	if cam then
		cam.CameraType = Enum.CameraType.Custom
		local hum = localPlayer.Character and localPlayer.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			cam.CameraSubject = hum
		end
	end
end

restartBtn.Activated:Connect(function()
	if dead and restartBtn.Active then
		DeathChoice:FireServer("restart")
	end
end)
quitBtn.Activated:Connect(function()
	if dead and quitBtn.Active then
		quitBtn.Active = false
		quitBtn.Text = ui("GoingToLobby") -- Server Teleport กลับ Lobby
		local leaving = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LeavingScreen")) :: any
		leaving.Show() -- จอดำ "กำลังกลับวัด..." ไม่ให้ดูเหมือนค้าง
		DeathChoice:FireServer("quit")
	end
end)

DeathChoice.OnClientEvent:Connect(function(kind: string, who: string?)
	if kind == "revive" then
		hideDeath() -- admin ชุบชีวิต: ลุกขึ้นตรงที่ล้ม เล่นต่อ
	elseif kind == "restart" and dead then
		closeBadEpilogue()
		revealDeathUI()
		buttons.Visible = false
		restartBtn.Active = false
		ask.Text = string.gsub(ui("RestartBy"), "{name}", who or "?")
	end
end)

GameState.OnClientEvent:Connect(function(state: string, recap: any)
	if state == "Lose" then
		recapData = if type(recap) == "table" then recap else nil
		drawRecap()
		showDeath()
	elseif state == "Waiting" or state == "Playing" then
		hideDeath()
	end
end)

-- เกิดใหม่ = กลับมาเล่นต่อ
localPlayer.CharacterAdded:Connect(function()
	task.wait(0.2)
	hideDeath()
end)
