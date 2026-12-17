-- HUDController.client.luau
-- สคริปต์ควบคุมหน้าจอฝั่งผู้เล่น (Client)
-- แสดงเงินในกระป๋อง ฿x / ฿500, ธูป 3 ดอก, คำพูดลูกค้า (กล่องล่างจอ), ผีหลอกเมื่อเติมน้ำมันให้ผี, ชนะ/แพ้
-- สไตล์: ชนบทหลอนๆ แถบดำโปร่ง หัวข้อแถบเทาหม่น ตัวหนังสือสีครีม ปุ่มคีย์เป็นป้ายกระดาษ ตัวแดงสั่นๆ ขอบจอมืด
-- ภาษา: ไทย/อังกฤษ ตาม player:GetAttribute("Lang") (Server ตั้งให้ตอนเข้าเกม + จำไว้) เปลี่ยนได้ในหน้าตั้งค่า (SettingsController)
--   ข้อความพวกนี้แปลเองด้วย LanguageModule จึงปิด AutoLocalize ไม่ให้ระบบแปลอัตโนมัติของ Roblox แปลซ้ำ
-- รับข้อมูลจาก ReplicatedStorage.Remotes (สร้างโดย CoreLoop ฝั่ง Server)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local localPlayer = Players.LocalPlayer
-- บังคับมุมมองบุคคลที่ 1 เสมอ และล็อกห้ามกระโดดฝั่ง Client
localPlayer.CameraMode = Enum.CameraMode.LockFirstPerson
localPlayer:GetPropertyChangedSignal("CameraMode"):Connect(function()
	if localPlayer.CameraMode ~= Enum.CameraMode.LockFirstPerson then
		localPlayer.CameraMode = Enum.CameraMode.LockFirstPerson
	end
end)
local function lockJumpOnCharacter(char: Model)
	local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 5) :: Humanoid?
	if hum then
		hum.JumpPower = 0
		hum.JumpHeight = 0
		hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	end
end
if localPlayer.Character then
	task.spawn(lockJumpOnCharacter, localPlayer.Character)
end
localPlayer.CharacterAdded:Connect(lockJumpOnCharacter)
local LanguageModule = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LanguageModule"))
local SoundBank = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SoundBank"))
SoundBank.PreloadVoices()
local HeadTurn = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HeadTurn")) :: any
-- กลาง Handle อยู่หน้ารูกำมือเท่านี้ (ตามแนวกระบอก): ไฟฉายยาว 1.35 มือจับท้ายกระบอก หัวไฟยื่นออกไปข้างหน้า
local FLASHLIGHT_GRIP_BACK = 0.3
local function lang(): string
	return LanguageModule.Normalize(localPlayer:GetAttribute("Lang") :: string?)
end
local function ui(key: string): string
	return LanguageModule.GetUI(key, lang())
end
-- มือถือ: LanguageModule.TouchMode เลือกข้อความ "<key>_Touch" ให้เองแล้ว (คำแนะนำมินิเกมบอก "แตะ" แทน [Space])
local IS_TOUCH = LanguageModule.TouchMode
local function mgKey(key: string): string
	return key
end

print("✅ [Client] ยินดีต้อนรับสู่ปั๊มหลอดท้ายทุ่ง:", localPlayer.Name, "| ภาษา:", lang())

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local UpdateHUD = remotes:WaitForChild("UpdateHUD") :: RemoteEvent
local TriggerJumpscare = remotes:WaitForChild("TriggerJumpscare") :: RemoteEvent
local CustomerSpeech = remotes:WaitForChild("CustomerSpeech") :: RemoteEvent
local GameState = remotes:WaitForChild("GameState") :: RemoteEvent
local DialogueReply = remotes:WaitForChild("DialogueReply") :: RemoteEvent
local DeathChoice = remotes:WaitForChild("DeathChoice") :: RemoteEvent -- ("quit") = กลับ Lobby
local ServiceMinigame = remotes:WaitForChild("ServiceMinigame") :: RemoteEvent -- ("open", choice) / ("close")

-- ---------------------------------------------------------------- สีและฟอนต์
local C = {
	Ink = Color3.fromRGB(8, 7, 6), -- ดำอมน้ำตาล
	Bar = Color3.fromRGB(58, 54, 46), -- แถบหัวข้อเทาหม่น
	Cream = Color3.fromRGB(236, 228, 208), -- ตัวหนังสือครีม
	Dim = Color3.fromRGB(196, 188, 168), -- ตัวหนังสือรอง (เดิม 165,156,136 จางเกินบนจอมืด)
	Blood = Color3.fromRGB(150, 18, 16),
	BloodLit = Color3.fromRGB(205, 36, 28),
	Ember = Color3.fromRGB(230, 120, 50),
	Paper = Color3.fromRGB(226, 218, 196), -- ป้ายกระดาษปุ่มคีย์
}
local FONT_BODY = Font.fromEnum(Enum.Font.SpecialElite) -- พิมพ์ดีดเก่า (ไทยจะใช้ฟอนต์สำรองของ Roblox)
local FONT_SCARY = Font.fromEnum(Enum.Font.Creepster) -- หัวข้อแดงๆ น่ากลัว

-- ---------------------------------------------------------------- helpers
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

local function text(parent: Instance, props: { [string]: any }): TextLabel
	local t = new("TextLabel", {
		BackgroundTransparency = 1,
		FontFace = FONT_BODY,
		TextColor3 = C.Cream,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, parent)
	new("UITextSizeConstraint", { MaxTextSize = props.MaxTextSize or 28, MinTextSize = 8 }, t)
	props.MaxTextSize = nil
	for k, v in pairs(props) do
		(t :: any)[k] = v
	end
	return t
end

-- แถบดำโปร่ง ขอบซ้ายขวาค่อยๆ จางหาย (เหมือนแถบหัวข้อในเกมผีไทย)
local function fadeEdges(frame: GuiObject, edge: number)
	new("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(edge, 0),
			NumberSequenceKeypoint.new(1 - edge, 0),
			NumberSequenceKeypoint.new(1, 1),
		}),
	}, frame)
end

-- ---------------------------------------------------------------- ตัวหนังสือสั่นๆ (หวั่นไหว)
-- จดตำแหน่งเดิมไว้ แล้วสุ่มขยับทีละนิด + กะพริบจางๆ เป็นพักๆ
local trembling: { { obj: GuiObject, base: UDim2, px: number, flicker: boolean } } = {}
local function tremble(obj: GuiObject, px: number, flicker: boolean)
	table.insert(trembling, { obj = obj, base = obj.Position, px = px, flicker = flicker })
end
local nextJitter = 0
RunService.RenderStepped:Connect(function()
	local now = os.clock()
	if now < nextJitter then
		return
	end
	nextJitter = now + 0.06 + math.random() * 0.08
	for _, t in ipairs(trembling) do
		if t.obj.Visible then
			local still = math.random() < 0.55
			local dx = if still then 0 else math.random(-t.px, t.px)
			local dy = if still then 0 else math.random(-t.px, t.px)
			t.obj.Position = t.base + UDim2.fromOffset(dx, dy)
			if t.flicker and t.obj:IsA("TextLabel") then
				t.obj.TextTransparency = if math.random() < 0.06 then 0.6 else 0
			end
		end
	end
end)

-- ---------------------------------------------------------------- ScreenGui
local gui = new("ScreenGui", {
	Name = "PumpHUD",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	AutoLocalize = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, localPlayer:WaitForChild("PlayerGui"))
-- จอเตี้ย (โน้ตบุ๊ก 14 นิ้ว) ย่อ HUD ตามความสูงจอ (shared/UiFit ค่าเดียวกันทุกกล่อง)
require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UiFit")).Attach(gui)

-- ภาพทับเต็มจอของ HUD (ขอบจอมืด + จอแดงวาบ) อยู่ ScreenGui แยก เต็มจอถึงขอบจริง (มือถือมีติ่ง/ขอบโค้ง)
--   HUD หลักยังอยู่ใน safe area (ปุ่ม/ตัวเลขไม่โดนติ่งบัง) / ชั้นนี้อยู่ใต้ HUD และเปิด-ปิดตาม HUD
local fxGui = new("ScreenGui", {
	Name = "PumpHUDScreenFX",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ScreenInsets = Enum.ScreenInsets.None,
	DisplayOrder = gui.DisplayOrder - 1,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, localPlayer:WaitForChild("PlayerGui"))
fxGui.Enabled = gui.Enabled
gui:GetPropertyChangedSignal("Enabled"):Connect(function()
	fxGui.Enabled = gui.Enabled
end)

-- ขอบจอมืด (Vignette) จาก 4 ด้าน
for _, side in ipairs({ { "Top", 90, UDim2.new(1, 0, 0.22, 0), UDim2.fromScale(0, 0) }, { "Bottom", 270, UDim2.new(1, 0, 0.3, 0), UDim2.fromScale(0, 0.7) }, { "Left", 0, UDim2.new(0.18, 0, 1, 0), UDim2.fromScale(0, 0) }, { "Right", 180, UDim2.new(0.18, 0, 1, 0), UDim2.fromScale(0.82, 0) } }) do
	local f = new("Frame", { Name = "Vignette" .. side[1], BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, Size = side[3], Position = side[4], ZIndex = 0 }, fxGui)
	new("UIGradient", { Rotation = side[2], Transparency = NumberSequence.new(0.45, 1) }, f)
end

-- ---------------------------------------------------------------- แผงเงิน (มุมขวาล่าง ขนาดกะทัดรัด ตัดธูปออกให้ผู้เล่นเดินไปดูที่ศาลพระภูมิเอง)
local panel = new("Frame", {
	Name = "Panel",
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -16, 1, -16),
	Size = UDim2.new(0, 174, 0, 32),
	BackgroundColor3 = C.Ink,
	BackgroundTransparency = 0.25,
	BorderSizePixel = 0,
}, gui)
new("UIStroke", { Color = Color3.fromRGB(70, 64, 54), Thickness = 1, Transparency = 0.25 }, panel)
if IS_TOUCH then
	-- มือถือ: มุมขวาล่างเป็นปุ่มกระโดด/สวด/นั่งยองของ Roblox -> ย้ายแผงเงินขึ้นแถวบนสุด ชิดซ้ายปุ่มตั้งค่า (แนวเดียวกัน)
	--   ปุ่มตั้งค่าอยู่ ScreenGui อื่น และ HUD นี้ถูก UiFit ย่อ: วัดตำแหน่งจริงบนจอแล้วขยับแผงให้ขอบขวาห่างปุ่ม 8px ขอบบนตรงกัน
	panel.AnchorPoint = Vector2.new(1, 0)
	panel.Position = UDim2.new(1, -110, 0, 14)
	task.spawn(function()
		local sg = localPlayer:WaitForChild("PlayerGui"):WaitForChild("SettingsGui", 20)
		local sb = sg and sg:WaitForChild("SettingsButton", 20) :: GuiObject?
		if not sb then
			return
		end
		local function place()
			if sb.AbsoluteSize.X <= 0 then
				return
			end
			local scaleObj = gui:FindFirstChildOfClass("UIScale")
			local k = if scaleObj and scaleObj.Scale > 0 then scaleObj.Scale else 1
			-- 2 รอบ: ตั้งแล้ววัดผลจริง แก้ส่วนต่าง (ครอบผลของ UIScale ทุกแบบ)
			for _ = 1, 2 do
				local wantRight = sb.AbsolutePosition.X - 8
				local wantTop = sb.AbsolutePosition.Y
				local nowRight = panel.AbsolutePosition.X + panel.AbsoluteSize.X
				local nowTop = panel.AbsolutePosition.Y
				local pos = panel.Position
				panel.Position = UDim2.new(1, pos.X.Offset + (wantRight - nowRight) / k, 0, pos.Y.Offset + (wantTop - nowTop) / k)
				task.wait() -- ให้ตำแหน่งจริงบนจออัปเดตก่อนวัดรอบถัดไป
			end
		end
		task.wait()
		place()
		local function later()
			task.defer(place)
		end
		sb:GetPropertyChangedSignal("AbsolutePosition"):Connect(later)
		sb:GetPropertyChangedSignal("AbsoluteSize"):Connect(later)
		gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(later)
	end)
end
local function shadow(t: TextLabel)
	new("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 1, Transparency = 0.35 }, t)
end
local moneyTitle = text(panel, { Name = "MoneyTitle", Position = UDim2.new(0, 10, 0, 7), Size = UDim2.new(0.46, 0, 0, 18), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.Dim, MaxTextSize = 12 })
local moneyText = text(panel, { Name = "Money", Position = UDim2.new(0.42, 0, 0, 5), Size = UDim2.new(0.58, -10, 0, 22), TextXAlignment = Enum.TextXAlignment.Right, FontFace = FONT_BODY, TextColor3 = C.Cream, Text = "฿0 / ฿1500", MaxTextSize = 15 })
shadow(moneyTitle)
shadow(moneyText)

-- ---------------------------------------------------------------- แถบประกาศกลางจอ (คืนใหม่ / ชนะ / แพ้ / ผีหลอก)
local bannerBar = new("Frame", {
	Name = "Banner",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.2),
	Size = UDim2.new(0.62, 0, 0, 64),
	BackgroundColor3 = C.Ink,
	BackgroundTransparency = 0.2,
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 11, -- อยู่เหนือจอแดงวาบ (ScareFlash ZIndex 10)
}, gui)
fadeEdges(bannerBar, 0.15)
local banner = text(bannerBar, { Name = "Text", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0.8, 0, 0, 40), TextXAlignment = Enum.TextXAlignment.Center, MaxTextSize = 32 })
tremble(banner, 2, true)

-- ปุ่ม "กลับ Lobby" ใต้แถบประกาศ (ขึ้นตอนชนะ จนกว่าคืนใหม่จะเริ่ม)
local lobbyBtn = new("TextButton", {
	Name = "BackToLobby",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0.2, 44),
	Size = UDim2.new(0, 200, 0, 40),
	BackgroundColor3 = C.Ink,
	BackgroundTransparency = 0.15,
	BorderSizePixel = 0,
	FontFace = FONT_BODY,
	TextColor3 = C.Cream,
	TextSize = 20,
	AutoLocalize = false,
	AutoButtonColor = false,
	Modal = true, -- ปลดล็อกเมาส์
	Visible = false,
	ZIndex = 12,
}, gui)
new("UIStroke", { Color = C.Ember, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, lobbyBtn)
lobbyBtn.MouseEnter:Connect(function()
	lobbyBtn.BackgroundColor3 = C.Bar
end)
lobbyBtn.MouseLeave:Connect(function()
	lobbyBtn.BackgroundColor3 = C.Ink
end)
lobbyBtn.Activated:Connect(function()
	lobbyBtn.Active = false
	lobbyBtn.Text = ui("GoingToLobby")
	local leaving = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LeavingScreen")) :: any
	leaving.Show() -- จอดำ "กำลังกลับวัด..." ไม่ให้ดูเหมือนค้าง
	DeathChoice:FireServer("quit")
end)

-- จอแดงวาบตอนผีหลอก
local flash = new("Frame", { Name = "ScareFlash", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(90, 0, 0), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 10 }, fxGui)

local bannerKey: string? = nil
local bannerToken = 0
local function showBanner(key: string, scary: boolean, seconds: number)
	bannerKey = key
	bannerToken += 1
	local token = bannerToken
	banner.Text = ui(key)
	banner.FontFace = if scary then FONT_SCARY else FONT_BODY
	banner.TextColor3 = if scary then C.BloodLit else C.Cream
	bannerBar.Visible = true
	bannerBar.BackgroundTransparency = 1
	banner.TextTransparency = 1
	TweenService:Create(bannerBar, TweenInfo.new(0.6), { BackgroundTransparency = 0.2 }):Play()
	TweenService:Create(banner, TweenInfo.new(0.9), { TextTransparency = 0 }):Play()
	task.delay(seconds, function()
		if bannerToken ~= token then
			return
		end
		TweenService:Create(bannerBar, TweenInfo.new(0.8), { BackgroundTransparency = 1 }):Play()
		local t = TweenService:Create(banner, TweenInfo.new(0.8), { TextTransparency = 1 })
		t:Play()
		t.Completed:Wait()
		if bannerToken == token then
			bannerBar.Visible = false
			bannerKey = nil
		end
	end)
end

-- ---------------------------------------------------------------- ซับไตเติลคำพูดลูกค้า (แถบบางโปร่งแสงล่างจอ ไม่บังสายตา)
local DIALOG_BG_TRANSPARENCY = 0.38
-- ตัวหนังสือใหญ่ขึ้น (จอเล็กอ่านยาก): มือถือใหญ่สุด กล่องกว้าง/สูงตาม
local DIALOG_H = if IS_TOUCH then 78 else 84 -- คอม: ใหญ่ขึ้น (ผู้ใช้ 2026-11-06 ซับบนคอมเล็กไป)
local DIALOG_HEAD = if IS_TOUCH then 20 else 21
local dialog = new("Frame", {
	Name = "Dialogue",
	ZIndex = 5,
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -74), -- เหนือแถบช่องไอเทม (ItemSlots สูง 46 + ขอบ 12) ไม่บังกลางจอ
	Size = UDim2.new(if IS_TOUCH then 0.72 else 0.56, 0, 0, DIALOG_H),
	BackgroundColor3 = C.Ink,
	BackgroundTransparency = DIALOG_BG_TRANSPARENCY,
	BorderSizePixel = 0,
	Visible = false,
}, gui)
new("UISizeConstraint", { MinSize = Vector2.new(280, 0), MaxSize = Vector2.new(if IS_TOUCH then 680 else 780, DIALOG_H) }, dialog)
fadeEdges(dialog, 0.18)
local dialogHeader = new("Frame", { Name = "Header", BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, DIALOG_HEAD), Position = UDim2.new(0, 0, 0, 3) }, dialog)
local speaker = text(dialogHeader, { Name = "Speaker", Position = UDim2.new(0, 0, 0, 0), Size = UDim2.new(1, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.Dim, MaxTextSize = if IS_TOUCH then 17 else 18 })
shadow(speaker)
local line = text(dialog, {
	Name = "Line",
	Position = UDim2.new(0, 16, 0, DIALOG_HEAD + 4),
	Size = UDim2.new(1, -32, 1, -(DIALOG_HEAD + 7)),
	TextXAlignment = Enum.TextXAlignment.Center,
	TextYAlignment = Enum.TextYAlignment.Center,
	TextWrapped = true,
	MaxTextSize = if IS_TOUCH then 23 else 26,
})
shadow(line)

-- มือถือ: ปุ่มสัมผัสขอบขวา (คุย / สวด ของ ContextActionService) อยู่แนวเดียวกับซับไตเติล
--   จอเตี้ย (Galaxy A06, iPhone 7 ทดสอบ 2026-12-11) ข้อความเลยเข้าไปใต้ปุ่ม "คุย" ~55px อ่านคำท้ายไม่ออก (ข้อความสอนรับมือผีใหญ่ด้วย)
--   ทุกครั้งที่ซับขึ้น / จอเปลี่ยนขนาด: วัดปุ่มจริงบนจอ ถ้าทับกันให้หดขอบขวากล่องมาหยุดหน้าปุ่ม 8px (ขอบซ้ายเดิม ไม่พอค่อยเลื่อนซ้าย)
--   (อยู่ใน do-block: ไฟล์นี้ใกล้เพดาน local 200 ตัวของ Luau)
if IS_TOUCH then
	do
		-- AbsolutePosition ของทุก ScreenGui อยู่พิกัดเดียวกันแล้ว (วัด 2026-12-11: PumpHUD IgnoreGuiInset กับ ContextActionGui ไม่ ignore เทียบกันตรงๆ ได้)
		local BASE_POS, BASE_SIZE = dialog.Position, dialog.Size
		local fitToken = 0
		local function shownOnScreen(o: GuiObject): boolean
			local sg = o:FindFirstAncestorOfClass("ScreenGui")
			if not (sg and sg.Enabled) then
				return false
			end
			local a: Instance? = o
			while a and a:IsA("GuiObject") do
				if not a.Visible then
					return false
				end
				a = a.Parent
			end
			return o.AbsoluteSize.X > 0
		end
		local function fitDialog()
			fitToken += 1
			local token = fitToken
			dialog.Position, dialog.Size = BASE_POS, BASE_SIZE
			task.wait() -- ให้ขนาดจริงบนจออัปเดตก่อนวัด
			if token ~= fitToken then
				return
			end
			local cag = localPlayer.PlayerGui:FindFirstChild("ContextActionGui")
			if not cag then
				return
			end
			local left, right = dialog.AbsolutePosition.X, dialog.AbsolutePosition.X + dialog.AbsoluteSize.X
			local top, bottom = dialog.AbsolutePosition.Y, dialog.AbsolutePosition.Y + dialog.AbsoluteSize.Y
			local limit = right
			for _, b in ipairs(cag:GetDescendants()) do
				if b:IsA("GuiButton") and shownOnScreen(b) then
					local bl, bt = b.AbsolutePosition.X, b.AbsolutePosition.Y
					local br, bb = bl + b.AbsoluteSize.X, bt + b.AbsoluteSize.Y
					if bt < bottom and bb > top and bl < right and br > left then
						limit = math.min(limit, bl - 8)
					end
				end
			end
			if limit >= right then
				return
			end
			local scaleObj = gui:FindFirstChildOfClass("UIScale")
			local k = if scaleObj and scaleObj.Scale > 0 then scaleObj.Scale else 1
			local newLeft = math.max(8, limit - (right - left))
			local width = math.max(limit - newLeft, 0)
			dialog.AnchorPoint = Vector2.new(0.5, 1)
			dialog.Position = UDim2.new(0, (newLeft + width / 2) / k, BASE_POS.Y.Scale, BASE_POS.Y.Offset)
			dialog.Size = UDim2.new(0, width / k, 0, BASE_SIZE.Y.Offset)
		end
		local function refit()
			if dialog.Visible then
				task.spawn(fitDialog)
			end
		end
		dialog:GetPropertyChangedSignal("Visible"):Connect(refit)
		gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(refit)
		task.spawn(function()
			local cag = localPlayer.PlayerGui:WaitForChild("ContextActionGui", 60)
			if cag then
				cag.DescendantAdded:Connect(function()
					task.defer(refit)
				end)
			end
		end)
	end
end

local bubbleKey: string? = nil
local bubbleVars: { [string]: any }? = nil
local bubbleSpeaker: { [string]: string }? = nil
local typeToken = 0

-- หัวกล่อง: ชื่อลูกค้า (แปลตามภาษา) หรือชื่อผู้เล่นที่ตอบ (สีส้มถ่าน)
local function drawSpeaker()
	local sp = bubbleSpeaker
	if sp and type(sp.ghost) == "string" then
		-- เสียงกระซิบไม่รู้ที่มา (ถ้าเป็นคีย์ใน LanguageModule.UI ให้แปลตามภาษา)
		speaker.Text = if LanguageModule.UI[sp.ghost] then ui(sp.ghost) else sp.ghost
		speaker.TextColor3 = C.BloodLit
	elseif sp and sp.player then
		speaker.Text = sp.player
		speaker.TextColor3 = C.Ember
	elseif sp and sp.name then
		speaker.Text = LanguageModule.GetName(sp.name, lang())
		speaker.TextColor3 = C.Cream
	else
		speaker.Text = ui("Customer")
		speaker.TextColor3 = C.Cream
	end
end
-- พิมพ์ทีละตัวเหมือนเสียงกระซิบ (ใช้ MaxVisibleGraphemes รองรับสระ/วรรณยุกต์ไทย)
local function typeLine(s: string)
	typeToken += 1
	local token = typeToken
	-- ข้อความที่มีสีเน้น (<font ...> เช่น แม่นาค "ยืนชิดกำแพงหลังร้าน" ผู้ใช้ 2026-12-14) = เปิด RichText เฉพาะข้อความนั้น
	--   (ข้อความอื่นมีตัว & ได้ ไม่เปิด RichText ให้ ไม่งั้นแสดงเพี้ยน)
	line.RichText = string.find(s, "<font", 1, true) ~= nil
	line.Text = s
	line.MaxVisibleGraphemes = 0
	task.spawn(function()
		local n = utf8.len(s) or #s
		for i = 1, n do
			if typeToken ~= token then
				return
			end
			line.MaxVisibleGraphemes = i
			task.wait(0.025)
		end
		line.MaxVisibleGraphemes = -1
	end)
end

-- ---------------------------------------------------------------- ตอบราคา (ทุกคนเห็นเหมือนกัน ใครตอบก่อนได้ก่อน) เหนือกล่องคำพูด
local replyBar = new("Frame", {
	Name = "ReplyBar",
	ZIndex = 5,
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -216),
	Size = UDim2.new(0, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.XY,
	BackgroundTransparency = 1,
	Visible = false,
}, gui)
new("UIListLayout", { FillDirection = Enum.FillDirection.Vertical, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, replyBar)
local replyTitle = new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(0, 360, 0, 20), FontFace = FONT_BODY, TextColor3 = C.Dim, TextSize = 16, LayoutOrder = 0 }, replyBar)
new("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 1, Transparency = 0.4 }, replyTitle)
local replyRow = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(0, 0, 0, 34), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 1 }, replyBar)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, replyRow)
local timerBar = new("Frame", { BackgroundColor3 = C.Blood, BorderSizePixel = 0, Size = UDim2.new(0, 360, 0, 2), LayoutOrder = 2 }, replyBar)

local replyButtons: { { button: TextButton, id: string, key: string } } = {}
local replyTween: Tween? = nil
local function closeReplies()
	replyBar.Visible = false
	if replyTween then
		replyTween:Cancel()
	end
	for _, r in ipairs(replyButtons) do
		r.button:Destroy()
	end
	table.clear(replyButtons)
end
local function sendReply(id: string)
	if replyBar.Visible then
		DialogueReply:FireServer(id)
	end
end
local function drawReplies()
	replyTitle.Text = ui("ReplyTitle")
	for i, r in ipairs(replyButtons) do
		r.button.Text = string.format("[%d]  %s", i, ui(r.key))
	end
end
DialogueReply.OnClientEvent:Connect(function(kind: string, a: any, b: any)
	if kind == "open" then
		closeReplies()
		for i, opt in ipairs(a :: { { id: string, key: string } }) do
			local btn = new("TextButton", {
				Size = UDim2.new(0, 0, 0, 34),
				AutomaticSize = Enum.AutomaticSize.X,
				BackgroundColor3 = C.Ink,
				BackgroundTransparency = 0.2,
				BorderSizePixel = 0,
				FontFace = FONT_BODY,
				TextColor3 = C.Cream,
				TextSize = 17,
				AutoButtonColor = false,
				LayoutOrder = i,
			}, replyRow)
			new("UIStroke", { Color = Color3.fromRGB(90, 80, 62), Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, btn)
			new("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14) }, btn)
			btn.MouseEnter:Connect(function()
				btn.BackgroundColor3 = C.Blood
			end)
			btn.MouseLeave:Connect(function()
				btn.BackgroundColor3 = C.Ink
			end)
			btn.Activated:Connect(function()
				sendReply(opt.id)
			end)
			table.insert(replyButtons, { button = btn, id = opt.id, key = opt.key })
		end
		drawReplies()
		replyBar.Visible = true
		timerBar.Size = UDim2.new(0, 360, 0, 2)
		replyTween = TweenService:Create(timerBar, TweenInfo.new(tonumber(b) or 8, Enum.EasingStyle.Linear), { Size = UDim2.new(0, 0, 0, 2) })
		replyTween:Play()
	elseif kind == "close" then
		closeReplies()
	end
end)
-- กดเลข 1 / 2 / 3 ตอบได้เลย
local NUM_KEYS = { [Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3 }
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	local i = NUM_KEYS[input.KeyCode]
	if i and replyButtons[i] then
		sendReply(replyButtons[i].id)
	end
end)

-- ---------------------------------------------------------------- ช่องไฟฉาย [1] คุมโทนดาร์ก (แทนที่ Hotbar มาตรฐานของ Roblox)
task.spawn(function()
	local StarterGui = game:GetService("StarterGui")
	for _ = 1, 10 do
		local ok = pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
		end)
		if ok then
			break
		end
		task.wait(0.3)
	end
end)

local flashlightSlot = new("TextButton", {
	Name = "FlashlightSlot",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -14),
	Size = UDim2.new(0, 0, 0, 26),
	AutomaticSize = Enum.AutomaticSize.X,
	BackgroundColor3 = Color3.fromRGB(14, 13, 11),
	BackgroundTransparency = 0.2,
	BorderSizePixel = 0,
	Text = "",
	AutoButtonColor = false,
}, gui)
new("UICorner", { CornerRadius = UDim.new(0, 3) }, flashlightSlot)
new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 10) }, flashlightSlot)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 7), SortOrder = Enum.SortOrder.LayoutOrder }, flashlightSlot)
local slotStroke = new("UIStroke", { Color = Color3.fromRGB(70, 64, 54), Thickness = 1, Transparency = 0.2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, flashlightSlot)
local slotKeyBadge = new("TextLabel", {
	BackgroundColor3 = Color3.fromRGB(26, 24, 20),
	Size = UDim2.new(0, 16, 0, 16),
	FontFace = FONT_BODY,
	TextColor3 = C.Dim,
	TextSize = 11,
	Text = "1",
	LayoutOrder = 1,
}, flashlightSlot)
new("UICorner", { CornerRadius = UDim.new(0, 2) }, slotKeyBadge)
local slotLabel = new("TextLabel", {
	BackgroundTransparency = 1,
	Size = UDim2.new(0, 0, 0, 20),
	AutomaticSize = Enum.AutomaticSize.X,
	FontFace = FONT_BODY,
	TextColor3 = C.Dim,
	TextSize = 13,
	Text = "ไฟฉาย",
	LayoutOrder = 2,
}, flashlightSlot)
-- ถ่านไฟฉาย (player attribute Battery จาก Flashlight.server)
local batteryBg = new("Frame", { Size = UDim2.new(0, 34, 0, 8), BackgroundColor3 = C.Ink, BorderSizePixel = 0, LayoutOrder = 3 }, flashlightSlot)
new("UIStroke", { Color = Color3.fromRGB(70, 64, 54), Thickness = 1 }, batteryBg)
local batteryFill = new("Frame", { Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = C.Cream, BorderSizePixel = 0 }, batteryBg)

local function findFlashlight(): (Tool?, boolean)
	local char = localPlayer.Character
	local equipped = char and char:FindFirstChild("FrogFlashlight")
	if equipped and equipped:IsA("Tool") then
		return equipped, true
	end
	local bp = localPlayer:FindFirstChildOfClass("Backpack")
	local inBag = bp and bp:FindFirstChild("FrogFlashlight")
	if inBag and inBag:IsA("Tool") then
		return inBag, false
	end
	return nil, false
end

-- ล็อกทั้งโมเดลกระบอกไฟฉายและลำแสงติดกับมุมกล้องโดยตรง (ความสว่างกำลังดีแบบเกมผี + ก้มมองพื้นใต้เท้าเห็นได้ชัดเจน)
local camLightPart = Instance.new("Part")
camLightPart.Name = "CameraFlashlightOrigin"
camLightPart.Size = Vector3.new(0.2, 0.2, 0.2)
camLightPart.Transparency = 1
camLightPart.Anchored = true
camLightPart.CanCollide = false
camLightPart.CanQuery = false
camLightPart.CanTouch = false
camLightPart.CastShadow = false

local camSpotLight = Instance.new("SpotLight")
camSpotLight.Name = "CameraBeamLight"
camSpotLight.Face = Enum.NormalId.Front
camSpotLight.Brightness = 1.4
camSpotLight.Range = 46
camSpotLight.Angle = 60
camSpotLight.Color = Color3.fromRGB(255, 244, 195)
-- ไฟหลักของเกม: ทำเงา (Performance 2026-11-07 ปิดเงาไฟเล็กๆ ในฉากแทน ภาระรวมไม่เพิ่ม)
-- Roblox ปิดเงานี้เองเมื่อกราฟิก Auto ลดระดับต่ำ / ต้องตั้ง Lighting.Technology = Future
camSpotLight.Shadows = true
camSpotLight.Enabled = false
camSpotLight.Parent = camLightPart
camLightPart.Parent = workspace
-- ไฟฉายตราช้าง (server/RobuxShop, Game Pass): ลำแสงไกลขึ้น สว่างขึ้น กว้างขึ้นนิดหน่อย + ชื่อช่องไฟฉาย
do
	local function applyElephantBeam()
		local on = localPlayer:GetAttribute("ElephantLight") == true and localPlayer:GetAttribute("ElephantInUse") == true
		camSpotLight.Brightness = if on then 2.3 else 1.4
		camSpotLight.Range = if on then 60 else 46
		camSpotLight.Angle = if on then 70 else 60
		slotLabel.Text = ui(if on then "ElephantName" else "FlashlightSlot")
	end
	localPlayer:GetAttributeChangedSignal("ElephantLight"):Connect(applyElephantBeam)
	localPlayer:GetAttributeChangedSignal("ElephantInUse"):Connect(applyElephantBeam)
	applyElephantBeam()
end

-- แสงอ่อนๆ ปลายลำแสงระยะใกล้เพื่อให้ตอนก้มมองเท้าตัวเองไม่มืดสนิทจากระยะ Voxel ของ Roblox
local camClosePart = Instance.new("Part")
camClosePart.Name = "CameraCloseLightOrigin"
camClosePart.Size = Vector3.new(0.2, 0.2, 0.2)
camClosePart.Transparency = 1
camClosePart.Anchored = true
camClosePart.CanCollide = false
camClosePart.CanQuery = false
camClosePart.CanTouch = false
camClosePart.CastShadow = false
local camCloseLight = Instance.new("PointLight")
camCloseLight.Name = "CameraCloseLight"
camCloseLight.Brightness = 0.45
camCloseLight.Range = 8
camCloseLight.Color = Color3.fromRGB(255, 244, 195)
camCloseLight.Shadows = false
camCloseLight.Enabled = false
camCloseLight.Parent = camClosePart
camCloseLight.Parent = camClosePart
camClosePart.Parent = workspace

-- ละอองน้ำค้าง/ฝุ่นลอยในลำแสงไฟฉาย (FlashlightDust) เมื่อถือไฟฉายกบส่องความมืด
local camDustPart = Instance.new("Part")
camDustPart.Name = "CameraFlashlightDustOrigin"
camDustPart.Size = Vector3.new(3.2, 2.4, 7.5)
camDustPart.Transparency = 1
camDustPart.Anchored = true
camDustPart.CanCollide = false
camDustPart.CanQuery = false
camDustPart.CanTouch = false
camDustPart.CastShadow = false
local camDustEmitter = Instance.new("ParticleEmitter")
camDustEmitter.Name = "FlashlightDust"
camDustEmitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
camDustEmitter.Shape = Enum.ParticleEmitterShape.Box
camDustEmitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
camDustEmitter.Rate = 14
camDustEmitter.Lifetime = NumberRange.new(1.6, 2.8)
camDustEmitter.Speed = NumberRange.new(0.15, 0.45)
camDustEmitter.SpreadAngle = Vector2.new(180, 180)
camDustEmitter.Acceleration = Vector3.new(0.18, -0.06, 0.08)
camDustEmitter.Drag = 1.2
camDustEmitter.Rotation = NumberRange.new(0, 360)
camDustEmitter.RotSpeed = NumberRange.new(-35, 35)
camDustEmitter.Color = ColorSequence.new(Color3.fromRGB(255, 242, 200))
camDustEmitter.LightEmission = 0.45
camDustEmitter.LightInfluence = 0.55
camDustEmitter.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.02),
	NumberSequenceKeypoint.new(0.5, 0.055),
	NumberSequenceKeypoint.new(1, 0.02),
})
camDustEmitter.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.25, 0.45),
	NumberSequenceKeypoint.new(0.75, 0.45),
	NumberSequenceKeypoint.new(1, 1),
})
camDustEmitter.Enabled = false
camDustEmitter.Parent = camDustPart
camDustPart.Parent = workspace

local camViewFolder = Instance.new("Model")
camViewFolder.Name = "CameraFlashlightViewmodel"
camViewFolder.Parent = workspace
local camViewParts: { { part: BasePart, relCF: CFrame } } = {}
local camViewSourceTool: Tool? = nil
local camViewSkin: any = nil -- tool attribute Skin (ไฟฉายตราช้าง server/Flashlight): เปลี่ยน = สร้างไฟฉายมุมมองบุคคลที่หนึ่งใหม่
local camViewVisibleState: boolean? = nil

local mutedHandLights: { [Light]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function hideHandToolInstance(d: Instance)
	if d:IsA("BasePart") then
		d.LocalTransparencyModifier = 1
		d.CastShadow = false
	elseif d:IsA("Light") then
		d.Enabled = false
		-- Server เปิดไฟในมือใหม่ทุกครั้งที่ถือไฟฉาย (Flashlight.server) → ปิดทับฝั่งเรา ไม่งั้นจะมีไฟ 2 ดวงสลับกันติดๆ ดับๆ
		if not mutedHandLights[d] then
			mutedHandLights[d] = true
			d:GetPropertyChangedSignal("Enabled"):Connect(function()
				if d.Enabled then
					d.Enabled = false
				end
			end)
		end
	end
end

local function rebuildCameraFlashlightView(tool: Tool)
	if camViewSourceTool == tool and camViewSkin == tool:GetAttribute("Skin") and #camViewParts > 0 then
		return
	end
	camViewFolder:ClearAllChildren()
	table.clear(camViewParts)
	camViewSourceTool = tool
	camViewSkin = tool:GetAttribute("Skin")
	camViewVisibleState = nil

	local handle = tool:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then
		return
	end
	for _, d in ipairs(tool:GetDescendants()) do
		if d:IsA("BasePart") and d ~= handle and d.Transparency < 0.99 then
			local clone = d:Clone()
			for _, child in ipairs(clone:GetChildren()) do
				if child:IsA("WeldConstraint") or child:IsA("JointInstance") or child:IsA("Light") or child:IsA("Sound") then
					child:Destroy()
				end
			end
			clone.Anchored = true
			clone.CanCollide = false
			clone.CanQuery = false
			clone.CanTouch = false
			clone.CastShadow = false
			clone.LocalTransparencyModifier = 0
			clone.Parent = camViewFolder
			table.insert(camViewParts, {
				part = clone,
				relCF = handle.CFrame:ToObjectSpace(d.CFrame),
			})
		end
		-- ซ่อนโมเดลไฟฉายที่ติดมือตัวละครระดับเอวเพียงครั้งเดียวตอนสร้าง Viewmodel
		hideHandToolInstance(d)
	end
end

local function setCameraViewVisible(visible: boolean)
	if camViewVisibleState == visible then
		return
	end
	camViewVisibleState = visible
	for _, item in ipairs(camViewParts) do
		item.part.Transparency = if visible then 0 else 1
	end
end

local function updateCameraFlashlight(tool: Tool?, isEquipped: boolean)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end

	-- ถ่านหมด: server ปิดไฟ (tool attribute On = false) ถือไว้ก็ไม่สว่าง
	local battery = localPlayer:GetAttribute("Battery")
	local lightOn = tool ~= nil and tool:GetAttribute("On") ~= false and (type(battery) ~= "number" or battery > 0)
	if isEquipped and tool then
		rebuildCameraFlashlightView(tool)
		local handle = tool:FindFirstChild("Handle") :: BasePart?
		if handle and handle.LocalTransparencyModifier < 1 then
			for _, d in ipairs(tool:GetDescendants()) do
				hideHandToolInstance(d)
			end
		end
		local aimPoint = cam.CFrame.Position + cam.CFrame.LookVector * 45
		-- ให้มือที่ถือไฟฉายกบขยับตามจังหวะก้าวเดิน/หายใจเบาๆ คู่กับ CameraOffset
		local char = localPlayer.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local camOff = if hum then hum.CameraOffset else Vector3.zero
		local handPos = (cam.CFrame * CFrame.new(0.58 - camOff.X * 0.35, -0.46 + camOff.Y * 0.45, -1.05)).Position
		-- ตัวผู้เล่นชาวบ้าน: ไฟฉายอยู่ในมือของตัวละครจริง (มือที่เลือกในตั้งค่า ค่าเริ่มต้นขวา) ไม่ลอยอยู่ข้างกล้อง
		-- แขนที่ถือชี้รูกำมือไปตามสายตาอยู่แล้ว (shared/HeadTurn) -> กระบอกไฟฉายลอดรูกำมือ จับท้ายกระบอก หัวไฟอยู่หน้ามือ
		local handleCF = CFrame.lookAt(handPos, aimPoint)
		if char and char:FindFirstChild("RootPart") then
			local center, axis = HeadTurn.grip(char, (HeadTurn.Sides(char)), "flashlight")
			if center and axis then
				axis = -axis -- จับจากด้านบน: หัวไฟโผล่ทางฝั่งนิ้วก้อย (shared/HeadTurn)
				local pos = center + axis * FLASHLIGHT_GRIP_BACK
				handleCF = CFrame.lookAt(pos, pos + axis)
			end
		end
		for _, item in ipairs(camViewParts) do
			item.part.CFrame = handleCF * item.relCF
		end
		setCameraViewVisible(true)

		-- ถอยจุดกำเนิด SpotLight ไปด้านหลังกล้อง 1.5 studs ตามแนวสายตา เพื่อให้ตอนก้มมองพื้นใต้เท้าระยะห่างพอให้ Voxel สว่าง
		-- 2026-11-07: ไฟฉายทำเงาแล้ว แสงจึงออกจากหัวไฟฉายในมือ (ขวา-ล่างของสายตา) เงาของของในฉากเยื้องให้เห็น
		-- (ถ้ายังอยู่หลังกล้อง เงาจะซ่อนอยู่หลังของพอดี และหัว/ตัวผู้เล่นเองจะบังลำแสง) ลำแสงยังชี้ตามสายตา
		local lens = handleCF.Position + cam.CFrame.LookVector * 0.5
		camLightPart.CFrame = CFrame.lookAt(lens, lens + cam.CFrame.LookVector)
		camClosePart.CFrame = cam.CFrame * CFrame.new(0, 0, -2.2)
		camDustPart.CFrame = cam.CFrame * CFrame.new(0, -0.1, -5.2)
		if not camDustEmitter.Enabled then
			camDustEmitter.Enabled = true
		end
		-- ใกล้หมด (ต่ำกว่า 15%) ไฟกะพริบถี่ขึ้นเรื่อยๆ
		local flick = type(battery) == "number" and battery < 0.15 and math.random() < (0.15 - battery) * 2.5
		local want = lightOn and not flick
		if camSpotLight.Enabled ~= want then
			camSpotLight.Enabled = want
			camCloseLight.Enabled = want
		end
	else
		setCameraViewVisible(false)
		if camSpotLight.Enabled then
			camSpotLight.Enabled = false
			camCloseLight.Enabled = false
			camDustEmitter.Enabled = false
			camDustEmitter:Clear()
		end
	end
end

local lastSlotHasTool: boolean? = nil
local lastSlotEquipped: boolean? = nil
local lastSlotShowHUD: boolean? = nil

local function updateFlashlightSlot()
	local tool, isEquipped = findFlashlight()
	local hasTool = tool ~= nil
	local showHUD = localPlayer:GetAttribute("ShowHUD") ~= false
	if hasTool ~= lastSlotHasTool or isEquipped ~= lastSlotEquipped or showHUD ~= lastSlotShowHUD then
		lastSlotHasTool = hasTool
		lastSlotEquipped = isEquipped
		lastSlotShowHUD = showHUD
		-- ช่องไฟฉาย [1] ล่างจอทุกอุปกรณ์ (ผู้ใช้ 2026-11-26 "ย้ายมาไว้เลข 1 เหมือนเดิม": ไอคอน F ขอบจอขวาทับรูปศาลพระภูมิบนจอเล็ก)
		flashlightSlot.Visible = hasTool and showHUD
		localPlayer:SetAttribute("FlashlightOn", isEquipped == true) -- client/KeyHints
		slotStroke.Color = if isEquipped then Color3.fromRGB(185, 140, 88) else Color3.fromRGB(70, 64, 54)
		slotLabel.TextColor3 = if isEquipped then C.Cream else C.Dim
		slotKeyBadge.TextColor3 = if isEquipped then C.Cream else C.Dim
	end
	local b = localPlayer:GetAttribute("Battery")
	b = if type(b) == "number" then b else 1
	batteryFill.Size = UDim2.new(b, 0, 1, 0)
	batteryFill.BackgroundColor3 = if b < 0.15 then C.BloodLit elseif b < 0.35 then C.Ember else C.Cream
	updateCameraFlashlight(tool, isEquipped)
end

local function toggleFlashlightEquip()
	if localPlayer:GetAttribute("Praying") == true then
		return
	end
	local char = localPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return
	end
	-- ล้มตาย/ล้มนอน (ตัวถูกยึด): หยิบไฟฉายขึ้นมือไม่ได้ (ไม่ค้างท่าถือตอนนอน)
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root and root.Anchored and not hum.Sit and game:GetService("Lighting"):GetAttribute("Cutscene") ~= true then
		return
	end
	local tool, isEquipped = findFlashlight()
	if not tool then
		return
	end
	-- ไฟฉายอยู่มือซ้าย: ย้ายเข้า/ออกตัวเอง ไม่ใช้ EquipTool (ไม่ให้ไปเก็บขนม/แกลลอนในมือขวา)
	if isEquipped then
		tool.Parent = localPlayer:FindFirstChildOfClass("Backpack")
	else
		tool.Parent = char
	end
	updateFlashlightSlot()
end
flashlightSlot.Activated:Connect(toggleFlashlightEquip)

-- ---------------------------------------------------------------- มินิเกมเติมน้ำมันหลอด / ดีเซล / เติมลมยาง
local mgFrame = new("Frame", {
	Name = "MinigameFrame",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.54),
	Size = UDim2.fromOffset(284, 188),
	BackgroundColor3 = C.Ink,
	BackgroundTransparency = 0.12,
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 9,
}, gui)
new("UICorner", { CornerRadius = UDim.new(0, 4) }, mgFrame)
new("UIStroke", { Color = Color3.fromRGB(95, 82, 62), Thickness = 1, Transparency = 0.15 }, mgFrame)

local mgHeader = new("Frame", {
	Name = "Header",
	Size = UDim2.new(1, 0, 0, 28),
	BackgroundColor3 = Color3.fromRGB(24, 21, 18),
	BackgroundTransparency = 0.2,
	BorderSizePixel = 0,
	ZIndex = 9,
}, mgFrame)
local mgTitle = new("TextLabel", {
	Name = "Title",
	Position = UDim2.fromOffset(12, 0),
	Size = UDim2.new(1, -76, 1, 0),
	BackgroundTransparency = 1,
	FontFace = FONT_BODY,
	TextColor3 = C.Cream,
	TextSize = 14,
	TextXAlignment = Enum.TextXAlignment.Left,
	AutoLocalize = false,
	ZIndex = 10,
}, mgHeader)
local mgCloseBtn = new("TextButton", {
	Name = "CloseBtn",
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -8, 0.5, 0),
	Size = UDim2.fromOffset(56, 20),
	BackgroundColor3 = Color3.fromRGB(36, 30, 26),
	BackgroundTransparency = 0.2,
	BorderSizePixel = 0,
	FontFace = FONT_BODY,
	TextColor3 = C.Dim,
	TextSize = 11,
	Text = "[X] ปิด",
	AutoLocalize = false,
	AutoButtonColor = false,
	Modal = true,
	ZIndex = 10,
}, mgHeader)
new("UICorner", { CornerRadius = UDim.new(0, 3) }, mgCloseBtn)
new("UIStroke", { Color = Color3.fromRGB(78, 68, 56), Thickness = 1, Transparency = 0.3 }, mgCloseBtn)

-- 1) โหมดสูบน้ำมันหลอด / ดีเซล (กดค้างให้ระดับน้ำมันขึ้นไปอยู่ในขีดสีทองแล้วปล่อย)
local mgFuelView = new("Frame", {
	Name = "FuelView",
	Position = UDim2.fromOffset(0, 28),
	Size = UDim2.new(1, 0, 1, -28),
	BackgroundTransparency = 1,
	Visible = false,
	ZIndex = 9,
}, mgFrame)
local mgTubeBg = new("Frame", {
	Name = "TubeBg",
	Position = UDim2.fromOffset(18, 12),
	Size = UDim2.fromOffset(44, 134),
	BackgroundColor3 = Color3.fromRGB(18, 16, 14),
	BorderSizePixel = 0,
	ClipsDescendants = true,
	ZIndex = 9,
}, mgFuelView)
new("UICorner", { CornerRadius = UDim.new(0, 4) }, mgTubeBg)
new("UIStroke", { Color = Color3.fromRGB(90, 82, 68), Thickness = 1, Transparency = 0.2 }, mgTubeBg)
for _, pct in ipairs({ 0.25, 0.5, 0.75 }) do
	new("Frame", {
		Position = UDim2.new(0, 0, 1 - pct, 0),
		Size = UDim2.new(0.32, 0, 0, 1),
		BackgroundColor3 = Color3.fromRGB(110, 100, 85),
		BackgroundTransparency = 0.45,
		BorderSizePixel = 0,
		ZIndex = 11,
	}, mgTubeBg)
end
local mgFuelTargetZone = new("Frame", {
	Name = "TargetZone",
	Position = UDim2.fromScale(0, 0.16),
	Size = UDim2.fromScale(1, 0.18),
	BackgroundColor3 = Color3.fromRGB(215, 168, 64),
	BackgroundTransparency = 0.55,
	BorderSizePixel = 0,
	ZIndex = 10,
}, mgTubeBg)
new("Frame", { Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = Color3.fromRGB(245, 200, 95), BorderSizePixel = 0, ZIndex = 12 }, mgFuelTargetZone)
new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = Color3.fromRGB(245, 200, 95), BorderSizePixel = 0, ZIndex = 12 }, mgFuelTargetZone)
local mgFuelFill = new("Frame", {
	Name = "LiquidFill",
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.fromScale(0, 1),
	Size = UDim2.fromScale(1, 0),
	BackgroundColor3 = Color3.fromRGB(218, 138, 38),
	BackgroundTransparency = 0.12,
	BorderSizePixel = 0,
	ZIndex = 10,
}, mgTubeBg)
local mgFuelHint = new("TextLabel", {
	Name = "Hint",
	Position = UDim2.fromOffset(76, 14),
	Size = UDim2.new(1, -88, 0, 76),
	BackgroundTransparency = 1,
	FontFace = FONT_BODY,
	TextColor3 = C.Dim,
	TextSize = 13,
	TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
	AutoLocalize = false,
	ZIndex = 10,
}, mgFuelView)
local mgFuelBtn = new("TextButton", {
	Name = "PumpBtn",
	Position = UDim2.fromOffset(76, 104),
	Size = UDim2.new(1, -90, 0, 38),
	BackgroundColor3 = Color3.fromRGB(32, 28, 22),
	BackgroundTransparency = 0.1,
	BorderSizePixel = 0,
	FontFace = FONT_BODY,
	TextColor3 = C.Cream,
	TextSize = 13,
	AutoLocalize = false,
	AutoButtonColor = false,
	ZIndex = 10,
}, mgFuelView)
new("UICorner", { CornerRadius = UDim.new(0, 4) }, mgFuelBtn)
local mgFuelBtnStroke = new("UIStroke", { Color = Color3.fromRGB(165, 122, 68), Thickness = 1, Transparency = 0.2 }, mgFuelBtn)

-- 2) โหมดเติมลมยาง (กด Space / คลิก ตอนเข็มวิ่งเข้าโซนสีทอง ครบ 3 ครั้ง)
local mgAirView = new("Frame", {
	Name = "AirView",
	Position = UDim2.fromOffset(0, 28),
	Size = UDim2.new(1, 0, 1, -28),
	BackgroundTransparency = 1,
	Visible = false,
	ZIndex = 9,
}, mgFrame)
local mgAirPips = new("TextLabel", {
	Name = "Pips",
	Position = UDim2.fromOffset(18, 10),
	Size = UDim2.new(1, -36, 0, 22),
	BackgroundTransparency = 1,
	FontFace = FONT_BODY,
	TextColor3 = Color3.fromRGB(225, 175, 88),
	TextSize = 15,
	TextXAlignment = Enum.TextXAlignment.Center,
	AutoLocalize = false,
	ZIndex = 10,
}, mgAirView)
local mgAirHint = new("TextLabel", {
	Name = "Hint",
	Position = UDim2.fromOffset(18, 34),
	Size = UDim2.new(1, -36, 0, 32),
	BackgroundTransparency = 1,
	FontFace = FONT_BODY,
	TextColor3 = C.Dim,
	TextSize = 12,
	TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Center,
	AutoLocalize = false,
	ZIndex = 10,
}, mgAirView)
local mgAirBarBg = new("Frame", {
	Name = "GaugeBg",
	Position = UDim2.fromOffset(18, 72),
	Size = UDim2.new(1, -36, 0, 26),
	BackgroundColor3 = Color3.fromRGB(18, 16, 14),
	BorderSizePixel = 0,
	ZIndex = 9,
}, mgAirView)
new("UICorner", { CornerRadius = UDim.new(0, 4) }, mgAirBarBg)
new("UIStroke", { Color = Color3.fromRGB(90, 82, 68), Thickness = 1, Transparency = 0.2 }, mgAirBarBg)
local mgAirTargetZone = new("Frame", {
	Name = "TargetZone",
	Position = UDim2.fromScale(0.38, 0),
	Size = UDim2.fromScale(0.22, 1),
	BackgroundColor3 = Color3.fromRGB(215, 168, 64),
	BackgroundTransparency = 0.5,
	BorderSizePixel = 0,
	ZIndex = 10,
}, mgAirBarBg)
local mgAirNeedle = new("Frame", {
	Name = "Needle",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.1, 0.5),
	Size = UDim2.new(0, 4, 1, 8),
	BackgroundColor3 = C.Cream,
	BorderSizePixel = 0,
	ZIndex = 11,
}, mgAirBarBg)
local mgAirBtn = new("TextButton", {
	Name = "AirBtn",
	Position = UDim2.fromOffset(18, 108),
	Size = UDim2.new(1, -36, 0, 36),
	BackgroundColor3 = Color3.fromRGB(32, 28, 22),
	BackgroundTransparency = 0.1,
	BorderSizePixel = 0,
	FontFace = FONT_BODY,
	TextColor3 = C.Cream,
	TextSize = 13,
	AutoLocalize = false,
	AutoButtonColor = false,
	ZIndex = 10,
}, mgAirView)
new("UICorner", { CornerRadius = UDim.new(0, 4) }, mgAirBtn)
new("UIStroke", { Color = Color3.fromRGB(165, 122, 68), Thickness = 1, Transparency = 0.2 }, mgAirBtn)

-- ---------------------------------------------------------------- หน้าตาเรียบ + เสียงกด (ผู้ใช้ 2026-11-08)
-- ⚠️ ไฟล์นี้ local ระดับบนสุดเยอะมาก (เพดาน Luau 200): ของใหม่ทั้งหมดเก็บในตาราง mgUI ตัวเดียว ตกแต่งใน do-block
local mgUI: any = { sounds = {} }
do
	-- เรียบๆ (ผู้ใช้ 2026-11-08: แบบไล่สีทอง/กะพริบ "ลิเกไป"): พื้นสีเดียว ขอบบางสีเทาอุ่น ไม่มีไล่สี ไม่มีกะพริบ
	local EDGE = Color3.fromRGB(86, 78, 68)
	local function restyle(inst: Instance, props: { [string]: any })
		for k, v in pairs(props) do
			(inst :: any)[k] = v
		end
	end
	local function corner(parent: Instance, r: number)
		local c = parent:FindFirstChildOfClass("UICorner") or new("UICorner", {}, parent)
		c.CornerRadius = UDim.new(0, r)
	end
	local function stroke(parent: Instance, color: Color3, thick: number, tr: number)
		local s = parent:FindFirstChildOfClass("UIStroke") or new("UIStroke", {}, parent)
		s.Color, s.Thickness, s.Transparency = color, thick, tr
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		return s
	end

	-- กรอบหลัก: ใหญ่ขึ้นนิดให้กดง่าย พื้นดำอมน้ำตาลสีเดียว
	restyle(mgFrame, { Size = UDim2.fromOffset(320, 220), BackgroundColor3 = Color3.fromRGB(16, 14, 12), BackgroundTransparency = 0.08 })
	corner(mgFrame, 6)
	stroke(mgFrame, EDGE, 1, 0.2)

	-- หัว: แถบเข้มกว่านิดเดียว ไม่มีเส้นทอง
	restyle(mgHeader, { Size = UDim2.new(1, 0, 0, 32), BackgroundColor3 = Color3.fromRGB(24, 21, 18), BackgroundTransparency = 0 })
	corner(mgHeader, 6)
	-- ปิดมุมมนด้านล่างของแถบหัว (ให้เหลือมนแค่ด้านบน)
	new("Frame", { Name = "SquareBottom", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 8), BackgroundColor3 = Color3.fromRGB(24, 21, 18), BorderSizePixel = 0, ZIndex = 9 }, mgHeader)
	restyle(mgTitle, { Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -90, 1, 0), TextSize = 15, TextColor3 = C.Cream })
	restyle(mgCloseBtn, { Size = UDim2.fromOffset(64, 22), BackgroundColor3 = Color3.fromRGB(34, 30, 26), BackgroundTransparency = 0, TextColor3 = C.Dim, TextSize = 12 })
	corner(mgCloseBtn, 4)
	stroke(mgCloseBtn, EDGE, 1, 0.3)

	-- เติมน้ำมัน: หลอดใหญ่ขึ้น ขีดทองนิ่งๆ ตัวเลข % บอกระดับ
	restyle(mgFuelView, { Position = UDim2.fromOffset(0, 32), Size = UDim2.new(1, 0, 1, -32) })
	restyle(mgTubeBg, { Position = UDim2.fromOffset(18, 12), Size = UDim2.fromOffset(50, 162), BackgroundColor3 = Color3.fromRGB(10, 9, 8) })
	corner(mgTubeBg, 4)
	stroke(mgTubeBg, EDGE, 1, 0.15)
	restyle(mgFuelTargetZone, { BackgroundTransparency = 0.6 })
	mgUI.pct = new("TextLabel", {
		Name = "Pct",
		Position = UDim2.fromOffset(84, 10),
		Size = UDim2.new(1, -100, 0, 26),
		BackgroundTransparency = 1,
		FontFace = FONT_BODY,
		Text = "0%",
		TextColor3 = C.Cream,
		TextSize = 22,
		TextXAlignment = Enum.TextXAlignment.Left,
		AutoLocalize = false,
		ZIndex = 10,
	}, mgFuelView)
	restyle(mgFuelHint, { Position = UDim2.fromOffset(84, 40), Size = UDim2.new(1, -100, 0, 70), TextSize = 13 })

	-- ปุ่ม: สีเข้มเรียบ ขอบบาง ตอนกดสว่างขึ้นนิด + ยุบนิดเดียว (UIScale)
	mgUI.btnIdle = Color3.fromRGB(34, 30, 26)
	mgUI.btnDown = Color3.fromRGB(56, 49, 40)
	mgUI.edgeIdle = EDGE
	mgUI.edgeDown = Color3.fromRGB(176, 150, 110)
	for _, b in ipairs({ mgFuelBtn, mgAirBtn }) do
		restyle(b, { BackgroundColor3 = mgUI.btnIdle, BackgroundTransparency = 0, TextColor3 = C.Cream, TextSize = 14 })
		corner(b, 4)
		stroke(b, EDGE, 1, 0.1)
		new("UIScale", { Name = "Press" }, b)
	end
	restyle(mgFuelBtn, { Position = UDim2.fromOffset(84, 128), Size = UDim2.new(1, -100, 0, 44) })

	-- เติมลม: เกจหนาขึ้นนิด สีเดียว โซนทองนิ่งๆ
	restyle(mgAirView, { Position = UDim2.fromOffset(0, 32), Size = UDim2.new(1, 0, 1, -32) })
	restyle(mgAirPips, { Position = UDim2.fromOffset(18, 10), Size = UDim2.new(1, -36, 0, 24), TextSize = 17 })
	restyle(mgAirHint, { Position = UDim2.fromOffset(18, 36), Size = UDim2.new(1, -36, 0, 34), TextSize = 13 })
	restyle(mgAirBarBg, { Position = UDim2.fromOffset(18, 78), Size = UDim2.new(1, -36, 0, 30), BackgroundColor3 = Color3.fromRGB(10, 9, 8) })
	corner(mgAirBarBg, 4)
	stroke(mgAirBarBg, EDGE, 1, 0.15)
	restyle(mgAirTargetZone, { BackgroundTransparency = 0.55 })
	restyle(mgAirNeedle, { Size = UDim2.new(0, 4, 1, 10) })
	restyle(mgAirBtn, { Position = UDim2.fromOffset(18, 128), Size = UDim2.new(1, -36, 0, 44) })

	-- เสียง UI (เสียงในเครื่อง Roblox rbxasset:// เล่นได้ทุกเครื่อง + เสียงของเกมที่มีอยู่แล้ว)
	local SoundService = game:GetService("SoundService")
	local function snd(name: string, id: string, vol: number, speed: number?, looped: boolean?)
		local s = Instance.new("Sound")
		s.Name = "MG_" .. name
		s.SoundId = id
		s.Volume = vol
		s.PlaybackSpeed = speed or 1
		s.Looped = looped == true
		s.Parent = SoundService
		mgUI.sounds[name] = s
	end
	snd("open", "rbxasset://sounds/button.wav", 0.45)
	snd("press", "rbxasset://sounds/switch.wav", 0.7)
	snd("close", "rbxasset://sounds/clickfast.wav", 0.6)
	snd("pump", "rbxassetid://9117641837", 0.55, 1.1, true) -- น้ำมันไหลลงหลอด ตอนกดค้าง
	snd("hiss", "rbxassetid://9116496074", 0.6, 1.2) -- ลมพ่น ทุกครั้งที่กดอัดลม
	snd("hit", "rbxasset://sounds/electronicpingshort.wav", 0.5)
	snd("fail", "rbxasset://sounds/bass.wav", 0.8, 0.8)
	snd("success", "rbxasset://sounds/electronicpingshort.wav", 0.65, 1.3)
	function mgUI.play(name: string)
		local s = mgUI.sounds[name]
		if s then
			s.TimePosition = 0
			s:Play()
			if name == "hiss" then
				task.delay(0.45, function()
					s:Stop()
				end)
			end
		end
	end
	function mgUI.stop(name: string)
		local s = mgUI.sounds[name]
		if s then
			s:Stop()
		end
	end
	-- ปุ่มยุบตอนกด
	function mgUI.squash(b: Instance)
		local sc = b:FindFirstChild("Press")
		if sc then
			sc.Scale = 0.97
			TweenService:Create(sc, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
	end
end

local activeMGType: string? = nil -- "fuel" | "diesel" | "air" | nil
local mgOpenedAt = 0
local mgOriginPos: Vector3? = nil
local mgDone = false
local mgHolding = false
local mgHasPumped = false
local mgFuelLevel = 0
local mgFuelTargetMin = 0.66
local mgFuelTargetMax = 0.84
local mgAirNeedlePos = 0
local mgAirNeedleDir = 1
local AIR_LATENCY = 0.15 -- วินาที: ย้อนดูตำแหน่งเข็มได้เท่านี้ตอนกด
local AIR_EDGE = 0.035 -- เผื่อขอบช่อง (สัดส่วนของแถบ)
local mgAirHistory: { { t: number, p: number } } = {}
local mgAirZoneMin = 0.36
local mgAirZoneMax = 0.58
local mgAirHits = 0
local MG_AIR_NEEDED = 3

local function updateAirPipsText()
	local filled = string.rep("● ", mgAirHits)
	local empty = string.rep("○ ", MG_AIR_NEEDED - mgAirHits)
	mgAirPips.Text = string.format("%s%s (%d/%d)", filled, empty, mgAirHits, MG_AIR_NEEDED)
end

local function randomizeFuelTarget()
	mgFuelTargetMin = 0.60 + math.random() * 0.16
	mgFuelTargetMax = mgFuelTargetMin + 0.18
	mgFuelTargetZone.Position = UDim2.fromScale(0, 1 - mgFuelTargetMax)
	mgFuelTargetZone.Size = UDim2.fromScale(1, mgFuelTargetMax - mgFuelTargetMin)
end

local function randomizeAirTarget()
	local width = 0.22 - mgAirHits * 0.02
	mgAirZoneMin = 0.18 + math.random() * (0.64 - width)
	mgAirZoneMax = mgAirZoneMin + width
	mgAirTargetZone.Position = UDim2.fromScale(mgAirZoneMin, 0)
	mgAirTargetZone.Size = UDim2.fromScale(width, 1)
end

local function closeMinigame()
	local wasActive = activeMGType
	local wasDone = mgDone
	activeMGType = nil
	mgDone = false
	mgHolding = false
	mgHasPumped = false
	mgFrame.Visible = false
	mgFuelView.Visible = false
	mgAirView.Visible = false
	mgUI.stop("pump")
	if wasActive and not wasDone then
		mgUI.play("close")
		ServiceMinigame:FireServer("cancel")
	end
end

local function finishMinigameSuccess(stationType: string)
	if mgDone then
		return
	end
	mgDone = true
	mgHolding = false
	mgUI.stop("pump")
	mgUI.play("success")
	if stationType == "air" then
		mgAirHint.Text = ui("MG_Success")
		mgAirHint.TextColor3 = Color3.fromRGB(155, 225, 130)
	else
		mgFuelHint.Text = ui("MG_Success")
		mgFuelHint.TextColor3 = Color3.fromRGB(155, 225, 130)
	end
	task.delay(0.32, function()
		if activeMGType == stationType then
			closeMinigame()
			ServiceMinigame:FireServer("complete", stationType)
		end
	end)
end

local function openMinigame(stationType: string)
	activeMGType = stationType
	mgFrame:SetAttribute("Station", stationType) -- VillagerAnimate: ท่าเติมน้ำมัน / เติมลม
	mgOpenedAt = os.clock()
	mgDone = false
	mgHolding = false
	mgHasPumped = false
	local root = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	mgOriginPos = if root then root.Position else nil

	mgCloseBtn.Text = ui("MG_CancelHint")
	if stationType == "fuel" or stationType == "diesel" then
		mgTitle.Text = ui(if stationType == "diesel" then "MG_DieselTitle" else "MG_FuelTitle")
		mgFuelHint.Text = ui(mgKey("MG_FuelHint"))
		mgFuelHint.TextColor3 = C.Dim
		mgFuelBtn.Text = ui(mgKey("MG_FuelBtn"))
		mgFuelLevel = 0
		mgFuelFill.Size = UDim2.fromScale(1, 0)
		mgUI.pct.Text = "0%"
		mgFuelBtn.BackgroundColor3 = mgUI.btnIdle
		local isBlood = (remotes:GetAttribute("Anomaly") == "Anomaly_BloodFuel") and (localPlayer:GetAttribute("Praying") == true)
		mgFuelFill.BackgroundColor3 = if isBlood
			then Color3.fromRGB(165, 20, 20)
			elseif stationType == "diesel" then Color3.fromRGB(78, 165, 65)
			else Color3.fromRGB(218, 138, 38)
		randomizeFuelTarget()
		mgFuelView.Visible = true
		mgAirView.Visible = false
	else
		mgTitle.Text = ui("MG_AirTitle")
		mgAirHint.Text = ui(mgKey("MG_AirHint"))
		mgAirHint.TextColor3 = C.Dim
		mgAirBtn.Text = ui(mgKey("MG_AirBtn"))
		mgAirHits = 0
		mgAirNeedlePos = 0.08
		mgAirNeedleDir = 1
		table.clear(mgAirHistory)
		updateAirPipsText()
		randomizeAirTarget()
		mgFuelView.Visible = false
		mgAirView.Visible = true
	end
	mgFrame.Visible = true
	mgUI.play("open")
end

local function tryAirStrike()
	if activeMGType ~= "air" or mgDone or os.clock() - mgOpenedAt < 0.18 then
		return
	end
	mgUI.play("hiss")
	mgUI.squash(mgAirBtn)
	-- นับว่าโดนถ้าเข็มอยู่ในช่องตอนไหนก็ได้ในช่วง AIR_LATENCY วินาทีล่าสุด (เผื่อเวลาที่คนเห็นแล้วกด + จอแสดงช้ากว่าจริง)
	-- เดิมดูแค่ตำแหน่งตอนกด: เข็มวิ่ง ~1.2-1.6 ช่อง/วินาที กดตอนเห็นอยู่ในช่องพอดี เข็มเลยไปแล้ว = ไม่ผ่าน
	local now = os.clock()
	local hit = false
	for _, h in ipairs(mgAirHistory) do
		if now - h.t <= AIR_LATENCY and h.p >= mgAirZoneMin - AIR_EDGE and h.p <= mgAirZoneMax + AIR_EDGE then
			hit = true
			break
		end
	end
	if not hit and mgAirNeedlePos >= mgAirZoneMin - AIR_EDGE and mgAirNeedlePos <= mgAirZoneMax + AIR_EDGE then
		hit = true
	end
	if hit then
		table.clear(mgAirHistory) -- ช่องใหม่สุ่มที่อื่น: ประวัติเข็มของช่องเก่าไม่นับต่อ
		mgAirHits += 1
		updateAirPipsText()
		if mgAirHits >= MG_AIR_NEEDED then
			finishMinigameSuccess("air")
		else
			mgUI.play("hit")
			mgAirHint.Text = ui(mgKey("MG_AirHint"))
			mgAirHint.TextColor3 = Color3.fromRGB(225, 190, 110)
			randomizeAirTarget()
		end
	else
		mgUI.play("fail")
		mgAirHint.Text = ui("MG_AirMiss")
		mgAirHint.TextColor3 = C.BloodLit
	end
end

local function setFuelHolding(down: boolean)
	if (activeMGType ~= "fuel" and activeMGType ~= "diesel") or mgDone then
		return
	end
	if down and os.clock() - mgOpenedAt < 0.18 then
		return
	end
	if down then
		if not mgHolding then
			mgUI.play("press")
			mgUI.play("pump")
			mgUI.squash(mgFuelBtn)
		end
		mgHolding = true
		mgHasPumped = true
		mgFuelBtn.BackgroundColor3 = mgUI.btnDown
		mgFuelBtnStroke.Color = mgUI.edgeDown
	else
		local wasHolding = mgHolding
		mgHolding = false
		mgUI.stop("pump")
		mgFuelBtn.BackgroundColor3 = mgUI.btnIdle
		mgFuelBtnStroke.Color = mgUI.edgeIdle
		if wasHolding and mgHasPumped then
			if mgFuelLevel >= mgFuelTargetMin and mgFuelLevel <= mgFuelTargetMax then
				finishMinigameSuccess(activeMGType :: string)
			elseif mgFuelLevel < mgFuelTargetMin then
				mgUI.play("fail")
				mgHasPumped = false
				mgFuelHint.Text = ui("MG_FuelShort")
				mgFuelHint.TextColor3 = Color3.fromRGB(225, 175, 88)
			end
		end
	end
end

mgCloseBtn.Activated:Connect(closeMinigame)
mgFuelBtn.MouseButton1Down:Connect(function()
	setFuelHolding(true)
end)
mgFuelBtn.MouseButton1Up:Connect(function()
	setFuelHolding(false)
end)
mgAirBtn.MouseButton1Down:Connect(tryAirStrike)

ServiceMinigame.OnClientEvent:Connect(function(action: string, stationType: string?)
	if action == "open" and stationType then
		openMinigame(stationType)
	elseif action == "close" then
		closeMinigame()
	end
end)

-- ป้ายปุ่มคีย์ (V ปลดล็อกเมาส์ / G พนมมือ) ย้ายไปอยู่หน้า ตั้งค่า > ปุ่มควบคุม (SettingsController) แล้ว

-- ปุ่ม Modal ล่องหนสำหรับปลดล็อกเมาส์ในมุมมองบุคคลที่ 1 (กด V หรือ LeftAlt เพื่อสลับปลดล็อก/ล็อกเมาส์)
local playerGui = localPlayer:WaitForChild("PlayerGui")
local mouseUnlocked = false
local mouseModalBtn = new("TextButton", {
	Name = "MouseUnlockModal",
	Size = UDim2.fromOffset(0, 0),
	BackgroundTransparency = 1,
	Text = "",
	Modal = true,
	Visible = false,
}, gui)
local cachedBookWin: GuiObject? = nil
local cachedSetWin: GuiObject? = nil
local cachedDeathGui: ScreenGui? = nil
local cachedDeathOverlay: GuiObject? = nil

local function isAnyModalOpen(): boolean
	if mouseUnlocked or lobbyBtn.Visible or mgFrame.Visible then
		return true
	end
	-- หน้าสรุปผล / การ์ดคำบรรยายฉากจบ / หน้าวิธีเล่น = ต้องใช้เมาส์กดปุ่มได้
	for _, guiName in ipairs({ "Summary", "EndingEpilogue", "BadEndingEpilogue" }) do
		local g = playerGui:FindFirstChild(guiName)
		if g and g:IsA("ScreenGui") and g.Enabled then
			return true
		end
	end
	local tutGui = playerGui:FindFirstChild("Tutorial")
	local guideModal = tutGui and tutGui:FindFirstChild("GuideModal") :: GuiObject?
	if guideModal and guideModal.Visible then
		return true
	end
	if not cachedBookWin or not cachedBookWin.Parent then
		local bookGui = playerGui:FindFirstChild("BookGui")
		cachedBookWin = bookGui and (bookGui:FindFirstChild("Panel") or bookGui:FindFirstChild("Window")) :: GuiObject?
	end
	if cachedBookWin and cachedBookWin.Visible then
		return true
	end
	if not cachedSetWin or not cachedSetWin.Parent then
		local setGui = playerGui:FindFirstChild("SettingsGui")
		cachedSetWin = setGui and (setGui:FindFirstChild("Panel") or setGui:FindFirstChild("Window")) :: GuiObject?
	end
	if cachedSetWin and cachedSetWin.Visible then
		return true
	end
	if not cachedDeathGui or not cachedDeathGui.Parent then
		local dg = playerGui:FindFirstChild("DeathScreen")
		cachedDeathGui = if dg and dg:IsA("ScreenGui") then dg else nil
		cachedDeathOverlay = cachedDeathGui and cachedDeathGui:FindFirstChild("Overlay") :: GuiObject?
	end
	if cachedDeathGui and cachedDeathGui.Enabled then
		if not cachedDeathOverlay or cachedDeathOverlay.Visible then
			return true
		end
	end
	return false
end
local function updateMouseHint()
	-- (ป้าย [V] ย้ายไปหน้าตั้งค่าแล้ว)
end
local function setMouseUnlocked(unlocked: boolean)
	mouseUnlocked = unlocked
	localPlayer:SetAttribute("MouseUnlocked", unlocked) -- client/KeyHints: ไอคอนแม่กุญแจปลด/ล็อก
	mouseModalBtn.Visible = unlocked
	UserInputService.MouseIconEnabled = isAnyModalOpen()
	updateMouseHint()
end
UserInputService.MouseIconEnabled = false
RunService:BindToRenderStep("PumpCameraFlashlight", Enum.RenderPriority.Camera.Value + 1, function(dt: number)
	local showCursor = isAnyModalOpen()
	if UserInputService.MouseIconEnabled ~= showCursor then
		UserInputService.MouseIconEnabled = showCursor
	end
	updateFlashlightSlot()

	-- อัปเดตมินิเกมเติมน้ำมัน / เติมลม
	if mgFrame.Visible and activeMGType and not mgDone then
		local root = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and mgOriginPos and (root.Position - mgOriginPos).Magnitude > 12 then
			closeMinigame()
			return
		end
		if activeMGType == "fuel" or activeMGType == "diesel" then
			if mgHolding then
				mgFuelLevel += dt * 0.64
				if mgFuelLevel >= 1.0 then
					mgFuelLevel = 0
					mgHolding = false
					mgHasPumped = false
					mgUI.stop("pump")
					mgUI.play("fail")
					mgFuelBtn.BackgroundColor3 = mgUI.btnIdle
					mgFuelBtnStroke.Color = mgUI.edgeIdle
					mgFuelHint.Text = ui("MG_FuelOverflow")
					mgFuelHint.TextColor3 = C.BloodLit
					randomizeFuelTarget()
				end
			elseif mgFuelLevel > 0 then
				mgFuelLevel = math.max(0, mgFuelLevel - dt * 0.16)
			end
			mgFuelFill.Size = UDim2.fromScale(1, math.clamp(mgFuelLevel, 0, 1))
			-- ตัวเลข %: เป็นสีเขียวตอนอยู่ในขีดทอง (ปล่อยได้)
			mgUI.pct.Text = string.format("%d%%", math.floor(math.clamp(mgFuelLevel, 0, 1) * 100))
			mgUI.pct.TextColor3 = if mgFuelLevel >= mgFuelTargetMin and mgFuelLevel <= mgFuelTargetMax then Color3.fromRGB(150, 205, 130) else C.Cream
		elseif activeMGType == "air" then
			local speed = 1.15 + mgAirHits * 0.22
			mgAirNeedlePos += mgAirNeedleDir * dt * speed
			if mgAirNeedlePos >= 0.96 then
				mgAirNeedlePos = 0.96
				mgAirNeedleDir = -1
			elseif mgAirNeedlePos <= 0.04 then
				mgAirNeedlePos = 0.04
				mgAirNeedleDir = 1
			end
			mgAirNeedle.Position = UDim2.fromScale(mgAirNeedlePos, 0.5)
			-- จำตำแหน่งที่แสดงบนจอไว้ AIR_LATENCY วินาที (tryAirStrike ย้อนดู)
			local now = os.clock()
			table.insert(mgAirHistory, { t = now, p = mgAirNeedlePos })
			while #mgAirHistory > 0 and now - mgAirHistory[1].t > AIR_LATENCY + 0.05 do
				table.remove(mgAirHistory, 1)
			end
		end
	end
end)
UserInputService.InputBegan:Connect(function(input, processed)
	if mgFrame.Visible and activeMGType then
		if input.KeyCode == Enum.KeyCode.X or input.KeyCode == Enum.KeyCode.Backspace then
			closeMinigame()
			return
		elseif input.KeyCode == Enum.KeyCode.Space then
			if activeMGType == "air" then
				tryAirStrike()
			else
				setFuelHolding(true)
			end
			return
		elseif (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) and not processed then
			-- คลิก/แตะตรงไหนก็ได้บนจอ (ที่ไม่ใช่ปุ่มอื่นหรือจอยสติ๊ก) = สูบ/อัดลม ไม่ต้องเล็งปุ่ม
			if activeMGType == "air" then
				tryAirStrike()
			else
				setFuelHolding(true)
			end
			return
		end
	end
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.V or input.KeyCode == Enum.KeyCode.LeftAlt then
		setMouseUnlocked(not mouseUnlocked)
	elseif input.KeyCode == Enum.KeyCode.One or input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.ButtonL1 then -- 1 = ปุ่มหลัก (ช่อง [1] ล่างจอ) · F ยังใช้ได้สำหรับคนที่ชินแล้ว
		toggleFlashlightEquip()
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if mgFrame.Visible and (activeMGType == "fuel" or activeMGType == "diesel") then
		if input.KeyCode == Enum.KeyCode.Space or input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			setFuelHolding(false)
		end
	end
end)

-- ---------------------------------------------------------------- ซ่อน/แสดง HUD ตามการตั้งค่า (คำพูดลูกค้า + แถบประกาศแสดงเสมอ)
local function applyShowHUD()
	panel.Visible = false -- กล่องเงินเลิกใช้ (2026-11-16): ยอดอยู่ที่กระดานชอล์กบนเคาน์เตอร์ ดู moneyBoard
	updateFlashlightSlot()
end
applyShowHUD()
localPlayer:GetAttributeChangedSignal("ShowHUD"):Connect(applyShowHUD)

-- ---------------------------------------------------------------- เงิน
-- ผู้ใช้ 2026-11-16: ไม่มีกล่องเงินค้างบนจอแล้ว (panel ซ่อนตลอด ดู applyShowHUD) ยอดอยู่ที่กระดานชนวนบนเคาน์เตอร์
--   (MapBuilder.AddMoneyChalkboard) + ได้เงินเมื่อไหร่ขึ้น "+100 ฿" ลอยขึ้นแล้วจางไป 2 วิ (เงินลด = เริ่มคืนใหม่ ไม่ต้องขึ้น)
local moneyBoard = { money = 0, target = 0, last = nil :: number?, faces = {} :: { Instance } }
function moneyBoard.commas(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end
function moneyBoard.draw()
	if #moneyBoard.faces == 0 then
		local env = workspace:FindFirstChild("MapEnvironment")
		local shack = env and env:FindFirstChild("ShackStructure")
		local mb = shack and shack:FindFirstChild("MoneyChalkboard")
		local board = mb and mb:FindFirstChild("Board")
		if not board then
			return
		end
		for _, sg in ipairs(board:GetChildren()) do
			if sg:IsA("SurfaceGui") then
				table.insert(moneyBoard.faces, sg)
			end
		end
	end
	for _, sg in ipairs(moneyBoard.faces) do
		local title, amount, tgt = sg:FindFirstChild("Title"), sg:FindFirstChild("Amount"), sg:FindFirstChild("Target")
		if title then
			(title :: TextLabel).Text = ui("BoardTitle")
		end
		if amount then
			(amount :: TextLabel).Text = moneyBoard.commas(moneyBoard.money)
		end
		if tgt and moneyBoard.target > 0 then
			(tgt :: TextLabel).Text = "/ " .. moneyBoard.commas(moneyBoard.target) -- ตัวเลขล้วน (ลายมือชอล์ก ไม่ต้องแปลภาษา)
		end
	end
end
moneyBoard.toast = text(gui, {
	Name = "MoneyToast",
	AnchorPoint = if IS_TOUCH then Vector2.new(1, 0) else Vector2.new(1, 1),
	Position = if IS_TOUCH then UDim2.new(1, -110, 0, 56) else UDim2.new(1, -24, 1, -24),
	Size = UDim2.fromOffset(160, 34),
	TextXAlignment = Enum.TextXAlignment.Right,
	FontFace = FONT_BODY,
	TextColor3 = Color3.fromRGB(190, 236, 150),
	TextTransparency = 1,
	MaxTextSize = 26,
	Text = "",
})
shadow(moneyBoard.toast)
function moneyBoard.pop(amount: number)
	local t = moneyBoard.toast
	local home = if IS_TOUCH then UDim2.new(1, -110, 0, 56) else UDim2.new(1, -24, 1, -24)
	t.Text = "+" .. moneyBoard.commas(amount) .. " ฿"
	t.Position = home
	t.TextTransparency = 0
	local stroke = t:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Transparency = 0.35
		TweenService:Create(stroke, TweenInfo.new(2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 }):Play()
	end
	TweenService:Create(t, TweenInfo.new(2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		TextTransparency = 1,
		Position = home + UDim2.fromOffset(0, -34),
	}):Play()
end
UpdateHUD.OnClientEvent:Connect(function(money: number, target: number, _incense: number, _maxIncense: number)
	moneyText.Text = string.format("฿%d / ฿%d", money, target)
	local last = moneyBoard.last
	if last ~= nil and money > last then
		moneyBoard.pop(money - last)
	end
	moneyBoard.last = money
	moneyBoard.money = money
	moneyBoard.target = target
	moneyBoard.draw()
end)

-- ---------------------------------------------------------------- คำพูดลูกค้า
-- ข้อความบรรยาย (เนื้อเรื่อง / คำแนะนำ) ใช้กล่องล่างจอเดียวกับคำพูด แต่ไม่มีหัวชื่อคนพูด
-- (ไม่ขึ้นกลางจอ เผื่อเปลี่ยนเป็นมุมมองบุคคลที่หนึ่งในอนาคต)
local narrationKey: string? = nil
local narrationVars: { [string]: any }? = nil -- {name} ฯลฯ ในข้อความบรรยาย (Notice จาก server/RobuxShop)
local narrationToken = 0
local function setHeader(show: boolean)
	dialogHeader.Visible = show
	line.Position = if show then UDim2.new(0, 16, 0, 19) else UDim2.new(0, 16, 0, 6)
	line.Size = if show then UDim2.new(1, -32, 1, -22) else UDim2.new(1, -32, 1, -12)
end
local function narrationText(key: string): string
	local s = ui(key)
	local vars = narrationVars
	if vars then
		s = string.gsub(s, "{(%w+)}", function(k)
			local v = vars[k]
			return if v ~= nil then tostring(v) else nil
		end)
	end
	-- มือถือ (80% ของผู้เล่น): แปลงปุ่มคีย์บอร์ด [G] เป็นไอคอน 🙏 ให้เข้าใจตรงกับปุ่มบนจอทันที
	if UserInputService.TouchEnabled and (not UserInputService.KeyboardEnabled or (require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DeviceInfo")) :: any).IsPhone()) then
		s = string.gsub(s, "%[G%]", "🙏")
	end
	return s
end
-- ลำดับความสำคัญของข้อความในกล่องล่างจอ (ผู้ใช้ 2026-12-11: ข้อความกองกอยโดนคำพูดลูกค้าทับ)
--   2 = ผีใหญ่ (Big_*)  >  1 = กองกอย (Kongkoi_Hint)  >  0 = คำพูดลูกค้า / ข้อความอื่น
--   ระหว่างข้อความสำคัญขึ้นอยู่: คำพูดลูกค้าไม่ทับ (เสียงพากย์ยังเล่น) เก็บประโยคล่าสุดไว้ขึ้นต่อเมื่อข้อความสำคัญจบ
--   (รวมไว้ในตารางเดียว: ไฟล์นี้ใกล้เพดาน local 200 ตัว)
local prioNarr = {
	prio = 0,
	pending = nil :: { key: string, who: any, vars: any }?,
	PHIPHONG_WARN = { PhiPhong_Lured = true, PhiPhong_Anger2 = true, PhiPhong_Rampage = true } :: { [string]: boolean },
}
function prioNarr.of(key: string): number
	if string.sub(key, 1, 4) == "Big_" then
		return 2
	elseif key == "Kongkoi_Hint" or key == "PhiPhong_Hint" or prioNarr.PHIPHONG_WARN[key] then
		return 1 -- คำเตือนผีโพง (server/PhiPhong) ทับข้อความใบ้ค้างได้ · server ขึ้นข้อความใบ้กลับมาเองหลังจบ
	end
	return 0
end
function prioNarr.showBubble(key: string, who: { [string]: any }?, vars: { [string]: any }?)
	narrationKey = nil
	setHeader(true)
	bubbleKey = key
	bubbleVars = vars
	bubbleSpeaker = who
	dialog.BackgroundTransparency = DIALOG_BG_TRANSPARENCY
	dialog.Visible = true
	drawSpeaker()
	typeLine(LanguageModule.GetText(key, lang(), vars))
end
function prioNarr.finish(token: number)
	if narrationToken ~= token then
		return
	end
	narrationKey = nil
	prioNarr.prio = 0
	dialog.Visible = false
	setHeader(true)
	-- ลูกค้าพูดระหว่างข้อความสำคัญ: ขึ้นประโยคล่าสุดของเขาต่อ (ถ้ายังคุยอยู่)
	local pb = prioNarr.pending
	prioNarr.pending = nil
	if pb then
		prioNarr.showBubble(pb.key, pb.who, pb.vars)
	end
end
local function showNarration(key: string, seconds: number?, vars: { [string]: any }?)
	bubbleKey = nil
	narrationKey = key
	narrationVars = vars
	narrationToken += 1
	local token = narrationToken
	prioNarr.prio = prioNarr.of(key)
	setHeader(false)
	dialog.BackgroundTransparency = DIALOG_BG_TRANSPARENCY
	dialog.Visible = true
	typeLine(narrationText(key))
	if key == "Kongkoi_Hint" or key == "PhiPhong_Hint" then
		-- กองกอย / ผีโพง: ค้างไว้จนตัวผีหายหมด (ผู้ใช้ 2026-12-11 / 2026-12-15) · ผีใหญ่มา = ข้อความผีใหญ่ทับได้ทันที (สำคัญกว่า)
		--   (กันค้าง: ฝั่ง server อยู่ไม่เกิน 150 วิ · ถ้าข้อความถูกทับไปแล้ว token เปลี่ยน ลูปนี้จบเอง)
		local tag = if key == "PhiPhong_Hint" then "PhiPhong" else "Kongkoi"
		task.spawn(function()
			local CollectionService = game:GetService("CollectionService")
			local t0 = os.clock()
			while narrationToken == token and os.clock() - t0 < 180 do
				task.wait(0.5)
				if os.clock() - t0 > 2 and #CollectionService:GetTagged(tag) == 0 then
					break
				end
			end
			prioNarr.finish(token)
		end)
	elseif seconds then
		task.delay(seconds, function()
			if narrationKey == key then
				prioNarr.finish(token)
			end
		end)
	end
end

-- ข้อความบรรยายสั้นๆ จาก Server (น้ำมันหมด / ศาลหิว ฯลฯ)
local NoticeRemote = remotes:WaitForChild("Notice") :: RemoteEvent
-- ผีใหญ่กำลังมา/อยู่ (ลางจิ้งหรีดเงียบ -> ผีไป): ข้อความเตือนผีใหญ่สำคัญกว่า ไม่ขึ้นข้อความเตือนถวายศาลทับ (ผู้ใช้ 2026-11-28)
local SHRINE_NAG = { ShrineHungry = true, ShrineCursed = true, ShrineOffered = true }
local function bigActive(): boolean
	return remotes:GetAttribute("BigOmen") == true or remotes:GetAttribute("BigEvent") ~= nil
end
NoticeRemote.OnClientEvent:Connect(function(key: string, seconds: number?, vars: { [string]: any }?)
	if SHRINE_NAG[key] and bigActive() then
		return
	end
	-- ผีใหญ่มาแล้ว: ข้อความกองกอย / ผีโพงไม่ขึ้น (จมหายตอนผีใหญ่มาอยู่แล้ว)
	if (key == "Kongkoi_Hint" or key == "PhiPhong_Hint") and bigActive() then
		return
	end
	-- ข้อความสำคัญกว่ากำลังขึ้นอยู่: ข้อความนี้รอจนจบก่อน (นานสุด 35 วิ แล้วทิ้ง) · ข้อความสำคัญเท่ากันหรือมากกว่าขึ้นทับได้เลย
	local p = prioNarr.of(key)
	if narrationKey and prioNarr.prio > p then
		local t0 = os.clock()
		while narrationKey and prioNarr.prio > p and os.clock() - t0 < 35 do
			task.wait(0.25)
		end
		if narrationKey and prioNarr.prio > p then
			return
		end
	end
	showNarration(key, seconds or 4, if type(vars) == "table" then vars else nil)
end)
-- ลางผีใหญ่เริ่มตอนข้อความศาลค้างอยู่: ปิดข้อความศาลทันที
remotes:GetAttributeChangedSignal("BigOmen"):Connect(function()
	if bigActive() and narrationKey and SHRINE_NAG[narrationKey] then
		narrationToken += 1
		narrationKey = nil
		prioNarr.prio = 0
		dialog.Visible = false
		setHeader(true)
	end
end)

CustomerSpeech.OnClientEvent:Connect(function(key: string?, head: BasePart?, who: { [string]: any }?, vars: { [string]: any }?)
	-- เสียงแว่วตอนสวดเรียกผี (Pray_Summon_*): มีแต่เสียง ไม่ขึ้นซับ ไม่แตะกล่องคำพูดที่ขึ้นอยู่ (ผู้ใช้ 2026-11-07)
	if key and who and who.ghost == "WhisperSpeaker" then
		SoundBank.PlayDialogueVoice(key, who, head)
		return
	end
	-- ข้อความผีใหญ่ / กองกอยขึ้นอยู่: ไม่ทับ (เสียงพากย์ยังเล่น) จำประโยคล่าสุดไว้ขึ้นต่อเมื่อข้อความนั้นจบ
	if narrationKey and prioNarr.prio > 0 then
		if key then
			prioNarr.pending = { key = key, who = who, vars = vars }
			local voiceKey = if key == "PlayerQuote" and vars and vars.amount then "PlayerQuote_" .. tostring(vars.amount) else key
			SoundBank.PlayDialogueVoice(voiceKey, who, head)
		else
			prioNarr.pending = nil -- ลูกค้าพูดจบ / ไปแล้ว: ไม่ต้องขึ้นต่อ
		end
		return
	end
	if key then
		narrationKey = nil -- ลูกค้าพูดทับข้อความบรรยาย (เฉพาะข้อความทั่วไป)
		setHeader(true)
	elseif narrationKey then
		return
	end
	bubbleKey = key
	bubbleVars = vars
	bubbleSpeaker = who
	if not key then
		typeToken += 1
		local t = TweenService:Create(dialog, TweenInfo.new(0.4), { BackgroundTransparency = 1 })
		t:Play()
		task.delay(0.4, function()
			if not bubbleKey then
				-- ข้อความบรรยายขึ้นมาระหว่างกล่องกำลังจาง: ไม่ปิดทิ้ง (เดิมข้อความหายใน 0.4 วิ ทดสอบ 2026-12-10)
				if not narrationKey then
					dialog.Visible = false
				end
				t:Cancel()
				dialog.BackgroundTransparency = DIALOG_BG_TRANSPARENCY
			end
		end)
		return
	end
	dialog.BackgroundTransparency = DIALOG_BG_TRANSPARENCY
	dialog.Visible = true
	drawSpeaker()
	typeLine(LanguageModule.GetText(key, lang(), vars))
	-- เล่นเสียงพากย์ตามประโยคและเพศตัวละครผู้พูด (ลูกค้าชาย/หญิง หรือผู้เล่นชาย/หญิง)
	local voiceKey = if key == "PlayerQuote" and vars and vars.amount then "PlayerQuote_" .. tostring(vars.amount) else key
	SoundBank.PlayDialogueVoice(voiceKey, who, head)
end)

-- ---------------------------------------------------------------- ผีหลอก (เติมน้ำมันให้ผี)
TriggerJumpscare.OnClientEvent:Connect(function(_anomalyKey: string?, _source: Instance?, reason: string?)
	if _anomalyKey == "Big_Saming" then
		return -- เสือสมิงมีฉากจับของตัวเอง (client/SamingFX) ไม่แฟลชขาวซ้ำหลังฟื้น
	end
	flash.BackgroundTransparency = 0.1
	TweenService:Create(flash, TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { BackgroundTransparency = 1 }):Play()
	-- reason "chased" = วิ่งตามผีที่ไล่ไปแล้ว (ไม่ได้เติมน้ำมันให้)
	-- (ไม่มีแบนเนอร์บอกว่าเป็นผี: ผู้เล่นรู้เองจากตัวผีที่พุ่งเข้าหน้า — ผู้ใช้ 2026-11-03)
	local cam = workspace.CurrentCamera
	if cam then
		task.spawn(function()
			for _ = 1, 10 do
				cam.CFrame *= CFrame.Angles(math.rad(math.random(-2, 2)), math.rad(math.random(-2, 2)), 0)
				task.wait(0.03)
			end
		end)
	end
end)

-- ---------------------------------------------------------------- ชนะ / แพ้ / คืนใหม่
GameState.OnClientEvent:Connect(function(state: string)
	-- ชนะ: คัทซีนเช้า + หน้าสรุปผล (มีปุ่มกลับ Lobby) อยู่ใน CutsceneController แล้ว
	lobbyBtn.Visible = false
	if state == "Win" then
		-- (ไม่ต้องขึ้นแถบประกาศซ้อนหน้าสรุปผล)
	elseif state == "Lose" then
		-- แพ้: จอตายสีแดง + ถามเริ่มใหม่ / กลับ Lobby อยู่ใน DeathScreen.client.luau
	elseif state == "Waiting" then
		showNarration("WaitOpen", nil) -- ค้างไว้จนกว่าจะเปิดแผงร้านจริง (มือใหม่จะได้ไม่พลาด)
	elseif state == "Playing" then
		showNarration("NewNight", 5)
	end
end)

-- ---------------------------------------------------------------- ปุ่ม ProximityPrompt (เปลี่ยนข้อความฝั่ง Client ตามภาษาของเรา)
local PROMPTS = {
	PumpFuelPrompt = { "FillUp", "GasPump" },
	RejectCustomerPrompt = { "CloseShop", "ShutterRope" },
	OpenShopPrompt = { "OpenShop", "ShutterRope" },
	DieselFuelPrompt = { "FillDiesel", "DieselPump" },
	AirPumpPrompt = { "PumpAir", "AirCompressorName" },
	TakeCanPrompt = { "TakeCan", "CanName" },
	FillCanPrompt = { "FillCan", "DrumName" },
	PourPetrolPrompt = { "PourPetrol", "GasPump" },
	PourDieselPrompt = { "PourDiesel", "DieselPump" },
	TakeDessertPrompt = { "TakeDessert", "DessertTray" },
	OfferDessertPrompt = { "OfferDessert", "SpiritHouseName" },
	StartGeneratorPrompt = { "StartGenerator", "GeneratorName" },
	-- วิทยุ: ปุ่มเปลี่ยนเปิด/ปิดตาม attribute "RadioOn" ที่เซิร์ฟเวอร์ตั้ง (AnomalyManager)
	TuneRadioPrompt = { "RadioOn", "RadioName", "RadioOff" },
	-- สะพานไฟ: attribute "LightsOff" (server/Power) -> ปุ่มเปิดไฟกลับ
	BreakerPrompt = { "BreakerOff", "BreakerName", "BreakerOn", "LightsOff" },
	-- ร้านค้า Robux (server/RobuxShop)
	BuyPrankPrompt = { "BuyPrank", "GhostPosterName" },
	BuyIncensePrompt = { "BuyIncense", "IncensePotName" },
}
local trackedPrompts: { [ProximityPrompt]: boolean } = {}
local function localizePrompt(p: Instance)
	local keys = PROMPTS[p.Name]
	if keys and p:IsA("ProximityPrompt") then
		-- keys[3] = ข้อความตอน attribute keys[4] (ไม่ใส่ = "RadioOn") เป็นจริง
		local attr = keys[4] or "RadioOn"
		if not trackedPrompts[p] and keys[3] then
			p:GetAttributeChangedSignal(attr):Connect(function()
				localizePrompt(p)
			end)
		end
		trackedPrompts[p] = true
		p.AutoLocalize = false
		p.ActionText = ui(if keys[3] and p:GetAttribute(attr) then keys[3] else keys[1])
		p.ObjectText = ui(keys[2])
	end
end
-- ปุ่มที่อยู่นอกโฟลเดอร์ที่สแกน (เครื่องปั่นไฟ วิทยุ ฯลฯ): แปลตอนปุ่มโผล่ขึ้นมา
ProximityPromptService.PromptShown:Connect(localizePrompt)
-- สแกนเฉพาะโฟลเดอร์ที่มีปุ่มกดจริง (InteractiveProps และ AirCompressor) แทนการกวาดทั้ง Workspace 55,000+ ชิ้น
local interactiveProps = workspace:WaitForChild("InteractiveProps", 10)
if interactiveProps then
	for _, d in ipairs(interactiveProps:GetDescendants()) do
		localizePrompt(d)
	end
	interactiveProps.DescendantAdded:Connect(localizePrompt)
end
local generatorRoot = workspace:FindFirstChild("Generator")
if generatorRoot then
	for _, d in ipairs(generatorRoot:GetDescendants()) do
		localizePrompt(d)
	end
	generatorRoot.DescendantAdded:Connect(localizePrompt)
end
local airCompRoot = workspace:FindFirstChild("AirCompressor")
if airCompRoot then
	for _, d in ipairs(airCompRoot:GetDescendants()) do
		localizePrompt(d)
	end
	airCompRoot.DescendantAdded:Connect(localizePrompt)
end

-- เปลี่ยนภาษาทุกข้อความที่แสดงอยู่
local function refreshLanguage()
	moneyTitle.Text = ui("Money")
	moneyBoard.draw()
	updateMouseHint()
	slotLabel.Text = ui(if localPlayer:GetAttribute("ElephantLight") == true and localPlayer:GetAttribute("ElephantInUse") == true then "ElephantName" else "FlashlightSlot")
	drawSpeaker()
	drawReplies()
	if lobbyBtn.Visible and lobbyBtn.Active then
		lobbyBtn.Text = ui("Quit")
	end
	if bannerKey and bannerBar.Visible then
		banner.Text = ui(bannerKey)
	end
	if narrationKey and dialog.Visible then
		typeToken += 1
		line.Text = narrationText(narrationKey)
		line.RichText = string.find(line.Text, "<font", 1, true) ~= nil
		line.MaxVisibleGraphemes = -1
	elseif bubbleKey and dialog.Visible then
		typeToken += 1
		line.Text = LanguageModule.GetText(bubbleKey, lang(), bubbleVars)
		line.RichText = string.find(line.Text, "<font", 1, true) ~= nil
		line.MaxVisibleGraphemes = -1
	end
	for p in pairs(trackedPrompts) do
		if p.Parent then
			localizePrompt(p)
		else
			trackedPrompts[p] = nil
		end
	end
end
refreshLanguage()
localPlayer:GetAttributeChangedSignal("Lang"):Connect(refreshLanguage)
