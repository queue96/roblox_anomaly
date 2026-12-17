--!strict
-- QuickChat.client.luau
-- ข้อความด่วน (ผู้ใช้ 2026-12-06: คนแปลกหน้าที่ไม่มีไมค์คุยกันไม่ได้ ต้องรีบ)
--   กด [T] (จอย: ปุ่มลูกศรขึ้น · มือถือ: ปุ่ม "คุย" ข้างปุ่มสวด) = วงล้อ 8 ข้อความ เลือกด้วยเมาส์/นิ้ว หรือปุ่มเลข 1-8
--   ส่งแค่เลขลำดับ (server/QuickChat ส่งต่อให้ทุกคน) แต่ละเครื่องแสดงเป็นภาษาของตัวเอง (LanguageModule.UI QC_*)
--   คนอื่นเห็น: บับเบิลเหนือหัวคนส่ง (มองทะลุผนัง) + แถบข้อความมุมขวาบน (เห็นตัวเองด้วย ไว้รู้ว่าส่งแล้ว)
--   ปิดวงล้อ: กด T อีกที / แตะนอกวงล้อ / ปุ่ม B / Backspace / ตาย / เข้าคัทซีน
-- ชี้ตัว (ผู้ใช้ 2026-12-06 "หลักๆ อยากให้บอกกันได้ว่าอันนั้นผี"): "ตัวนี้ผี!" / "ตัวนี้คนปกติ" แนบตัวที่มองอยู่ไปด้วย
--   เลือกตัวที่ใกล้กลางจอที่สุด (ในกรวยรอบกลางจอ) ตอนเปิดวงล้อ ตัวที่จะโดนชี้มีกรอบขาวให้เห็นก่อนกด
--   ทุกคนเห็นกรอบสีบนตัวนั้น (ผี = ส้มแดง / คน = เขียว) + ป้าย 👻/🙂 ชื่อคนชี้ ~10 วิ (เป็นแค่ความเห็นของคนชี้ ไม่ได้บอกเฉลย)
--   คอม: กด [Q] = "ตัวนี้ผี!" ใส่ตัวที่มองอยู่ทันที ไม่ต้องเปิดวงล้อ
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LanguageModule = require(Shared:WaitForChild("LanguageModule")) :: any
local UiFit = require(Shared:WaitForChild("UiFit")) :: any
local player = Players.LocalPlayer

local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("QuickChat", 30) :: RemoteEvent?
if not remote then
	return
end

-- ลำดับ = ตำแหน่งในวงล้อ (เริ่มบนสุด วนตามเข็ม) + ปุ่มเลข · เพิ่ม/ลด ต้องแก้ MAX ใน server/QuickChat ด้วย
local QC_ORDER = { "QC_Ghost", "QC_NotGhost", "QC_BigGhost", "QC_Lights", "QC_Shutter", "QC_Generator", "QC_Help", "QC_Kongkoi" } -- ช่อง 8 เดิม QC_Ok "โอเค!" (ผู้ใช้ 2026-12-11 แทนด้วยกองกอย)
-- ข้อความตามสถานการณ์ (ผู้ใช้ 2026-12-17): ช่องเดิมเปลี่ยนข้อความเองเมื่อเข้าเงื่อนไข ส่งเป็นเลขพิเศษ 9/10 (server/QuickChat ตรวจเงื่อนไขซ้ำ)
--   ช่อง 7 "ช่วยด้วย!" -> "ผีขี่คอ! มาสวดให้หน่อย" ตอนตัวเองโดนผีขี่คอ (attribute ShoulderGhost)
--   ช่อง 4 "ฉันดับไฟเอง" -> "เก็บไฟฉาย! ผีโพง ห้ามส่อง!" ตอนไฟดับเป็นผีโพง
local QC_EXTRA = { [9] = "QC_ShoulderHelp", [10] = "QC_NoLight" }
local function phiPhongOut(): boolean
	return ReplicatedStorage:GetAttribute("PhiPhongActive") == true
		or (ReplicatedStorage:GetAttribute("PowerOn") == false and ReplicatedStorage:GetAttribute("PowerOutPattern") == "PhiPhong")
end
-- ช่อง i ตอนนี้ส่งเลขอะไร (ปกติ = i)
local function slotIndex(i: number): number
	if i == 7 and player:GetAttribute("ShoulderGhost") == true then
		return 9
	elseif i == 4 and phiPhongOut() then
		return 10
	end
	return i
end
local function keyOf(index: number): string?
	return QC_ORDER[index] or QC_EXTRA[index]
end
-- ข้อความที่ชี้ตัว: สีกรอบ + ไอคอนป้าย
local POINT = {
	[1] = { color = Color3.fromRGB(255, 110, 50), icon = "👻" },
	[2] = { color = Color3.fromRGB(110, 220, 120), icon = "🙂" },
}
-- ของในฉากที่ชี้ได้ (Model ลูกตรงของ Workspace ที่ server/CoreLoop, Pedestrian, AnomalyManager สร้าง)
local POINTABLE = { Customer = true, ShelterVisitor = true, RoadEvent = true, Teen = true, Ordinand = true, ParadeDancer = true, Walker = true, Doppelganger = true }
local AIM_RANGE = 160
local AIM_CONE = math.rad(if UserInputService.TouchEnabled then 20 else 14)
local MARK_TIME = 10
local SEND_GAP = 1.2 -- เท่ากับ server (กดเร็วกว่านี้ server ทิ้ง)
local BUBBLE_TIME = 5
local FEED_TIME = 7
local FEED_MAX = 4

-- จอสัมผัสไม่มีคีย์บอร์ด หรือมือถือ (DeviceInfo.IsPhone: บางเครื่อง/ตัวจำลองรายงานว่ามีคีย์บอร์ด) = จัดแบบมือถือ
local IS_TOUCH = UserInputService.TouchEnabled
	and (not UserInputService.KeyboardEnabled or (require(Shared:WaitForChild("DeviceInfo")) :: any).IsPhone())
-- คอม: วงล้อวงรี (ปุ่ม BW x BH รัศมี RX, RY) · มือถือ: ตาราง 2 คอลัมน์ 4 แถว ปุ่มใหญ่กดง่าย ไม่ชนแถบบน/ล่าง
--   (ผู้ใช้ 2026-12-06 "ใน mobile จัดวาง ui ดีๆ": วงล้อบนจอ 360 px ชนแถบบนและปุ่มเล็กไป)
local BW, BH, RX, RY = 200, 46, 225, 165
local GAP, TITLE_H = 8, 30
if IS_TOUCH then
	BW, BH = 230, 50
end
local FONT = Font.fromEnum(Enum.Font.GothamBold)
local CREAM = Color3.fromRGB(240, 232, 215)
local DARK = Color3.fromRGB(16, 14, 13)
local HOT = Color3.fromRGB(60, 28, 22)

local function lang(): string
	return LanguageModule.Normalize(player:GetAttribute("Lang") :: string?)
end
local function ui(key: string): string
	return LanguageModule.GetUI(key, lang())
end

local function new(class: string, props: { [string]: any }, parent: Instance?): any
	local o = Instance.new(class)
	for k, v in pairs(props) do
		(o :: any)[k] = v
	end
	o.Parent = parent
	return o
end

local gui = new("ScreenGui", {
	Name = "QuickChatGui",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	AutoLocalize = false,
	DisplayOrder = 7,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, player:WaitForChild("PlayerGui"))
UiFit.Attach(gui)

-- ---------------------------------------------------------------- วงล้อ
local backdrop = new("TextButton", {
	Name = "Backdrop",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 0.6,
	BorderSizePixel = 0,
	Text = "",
	AutoButtonColor = false,
	Modal = true, -- ปลดเมาส์ให้คลิกได้ (มุมมองบุคคลที่หนึ่งล็อกเมาส์ไว้)
	Selectable = false,
	Visible = false,
}, gui)
local wheel = new("Frame", {
	Name = "Wheel",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(0, 0),
	BackgroundTransparency = 1,
}, backdrop)
local center = new("TextLabel", {
	Name = "Title",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Size = UDim2.fromOffset(118, 118),
	BackgroundColor3 = DARK,
	BackgroundTransparency = 0.15,
	TextColor3 = CREAM,
	FontFace = FONT,
	TextScaled = true,
	TextWrapped = true,
}, wheel)
if IS_TOUCH then
	-- หัวข้ออยู่เหนือตาราง ไม่มีวงกลม
	center.Size = UDim2.fromOffset(2 * BW + GAP, TITLE_H)
	center.Position = UDim2.fromOffset(0, -2 * (BH + GAP)) -- เหนือแถวบนสุดพอดี (ช่องว่าง GAP / 2)
	center.BackgroundTransparency = 1
	center.TextStrokeTransparency = 0.4
	new("UITextSizeConstraint", { MaxTextSize = 22 }, center)
else
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, center)
	new("UIStroke", { Color = Color3.fromRGB(150, 146, 140), Thickness = 2, Transparency = 0.2 }, center)
	new("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14), PaddingTop = UDim.new(0, 30), PaddingBottom = UDim.new(0, 30) }, center)
	new("UITextSizeConstraint", { MaxTextSize = 20 }, center)
end

-- ตำแหน่งปุ่มที่ i (จุดกลางปุ่ม เทียบกลางจอ)
local function slot(i: number): UDim2
	if IS_TOUCH then
		local col, row = (i - 1) % 2, (i - 1) // 2
		return UDim2.fromOffset((col - 0.5) * (BW + GAP), (row - 1.5) * (BH + GAP) + TITLE_H / 2)
	end
	local a = math.rad(-90 + (i - 1) * 360 / #QC_ORDER)
	return UDim2.fromOffset(math.round(math.cos(a) * RX), math.round(math.sin(a) * RY))
end

local buttons: { TextButton } = {}
for i = 1, #QC_ORDER do
	local b = new("TextButton", {
		Name = QC_ORDER[i],
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = slot(i),
		Size = UDim2.fromOffset(BW, BH),
		BackgroundColor3 = DARK,
		BackgroundTransparency = 0.1,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		TextColor3 = CREAM,
		FontFace = FONT,
		TextScaled = true,
		TextWrapped = true,
	}, wheel)
	new("UICorner", { CornerRadius = UDim.new(0, 10) }, b)
	new("UIStroke", {
		-- ชี้ตัว: ขอบสีเดียวกับกรอบที่ทีมเห็น (ผี = ส้ม / คน = เขียว) หาเจอเร็ว
		Color = if POINT[i] then POINT[i].color else Color3.fromRGB(150, 146, 140),
		Thickness = 2,
		Transparency = 0.1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, b)
	new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4) }, b)
	new("UITextSizeConstraint", { MaxTextSize = if IS_TOUCH then 20 else 18 }, b)
	b.MouseEnter:Connect(function()
		b.BackgroundColor3 = HOT
	end)
	b.MouseLeave:Connect(function()
		b.BackgroundColor3 = DARK
	end)
	b.SelectionGained:Connect(function()
		b.BackgroundColor3 = HOT
	end)
	b.SelectionLost:Connect(function()
		b.BackgroundColor3 = DARK
	end)
	buttons[i] = b
end

local function refreshTexts()
	center.Text = ui("QuickChatTitle")
	for i, b in ipairs(buttons) do
		-- คอมมีเลขนำหน้า (กดปุ่มเลขส่งได้เลย) มือถือไม่ต้อง
		b.Text = (if IS_TOUCH then "" else i .. ". ") .. ui(keyOf(slotIndex(i)) or QC_ORDER[i]) .. (if i == 1 and not IS_TOUCH then " [Q]" else "")
	end
	pcall(function()
		ContextActionService:SetTitle("QuickChat", ui("QuickChatButton"))
	end)
end

local NUM_KEYS = {
	Enum.KeyCode.One,
	Enum.KeyCode.Two,
	Enum.KeyCode.Three,
	Enum.KeyCode.Four,
	Enum.KeyCode.Five,
	Enum.KeyCode.Six,
	Enum.KeyCode.Seven,
	Enum.KeyCode.Eight,
}

local isOpen = false
local lastSend = 0
local close: () -> ()
local aimTarget: Model? = nil -- ตัวที่จะโดนชี้ (หาตอนเปิดวงล้อ / ตอนกด Q)
local aimHighlight: Highlight? = nil

local aimLosParams = RaycastParams.new()
aimLosParams.FilterType = Enum.RaycastFilterType.Exclude
local function hasAimLOS(origin: Vector3, targetPos: Vector3, m: Model): boolean
	local ignore: { Instance } = { m }
	if player.Character then
		table.insert(ignore, player.Character)
	end
	local delta = targetPos - origin
	if delta.Magnitude < 0.05 then
		return true
	end
	for _ = 1, 6 do
		aimLosParams.FilterDescendantsInstances = ignore
		local hit = Workspace:Raycast(origin, delta, aimLosParams)
		if not hit then
			return true
		end
		if hit.Instance.Transparency > 0.5 or not hit.Instance.CanCollide then
			table.insert(ignore, hit.Instance)
		else
			return false
		end
	end
	return true
end

local function pointable(m: Instance): boolean
	if not m:IsA("Model") or Players:GetPlayerFromCharacter(m) ~= nil then
		return false
	end
	-- กัน [T]/[Q] กลายเป็นเรดาร์จับผีพรายฟรีโดยไม่กด [G]: ชี้ตัวผีพรายได้เฉพาะตอนเปิดตาทิพย์อยู่เท่านั้น
	if m.Name == "Doppelganger" then
		return player:GetAttribute("PrayerSightOpen") == true
	end
	return POINTABLE[m.Name] == true or string.find(m.Name, "Ghost", 1, true) ~= nil
end

-- ตัวที่ใกล้กลางจอที่สุด ในกรวย AIM_CONE ไม่ไกลเกิน AIM_RANGE (ผีพรายต้องเห็นเส้นสายตาจริง ไม่ทะลุกำแพง)
local function findTarget(): Model?
	local cam = Workspace.CurrentCamera
	if not cam then
		return nil
	end
	local origin, look = cam.CFrame.Position, cam.CFrame.LookVector
	local best: Model?, bestAngle = nil, AIM_CONE
	for _, m in ipairs(Workspace:GetChildren()) do
		if pointable(m) then
			local ok, center = pcall(function(): Vector3
				local cf = (m :: Model):GetBoundingBox()
				return cf.Position
			end)
			if ok then
				local d = center - origin
				local dist = d.Magnitude
				if dist > 0.5 and dist <= AIM_RANGE then
					local angle = math.acos(math.clamp(look:Dot(d / dist), -1, 1))
					if angle < bestAngle and (m.Name ~= "Doppelganger" or hasAimLOS(origin, center, m :: Model)) then
						best, bestAngle = m :: Model, angle
					end
				end
			end
		end
	end
	return best
end

local function clearAim()
	if aimHighlight then
		aimHighlight:Destroy()
		aimHighlight = nil
	end
	aimTarget = nil
end

local function blocked(): boolean
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	return ReplicatedStorage:GetAttribute("CutsceneRunning") == true or not hum or hum.Health <= 0
end

local function send(i: number)
	if os.clock() - lastSend < SEND_GAP then
		return
	end
	lastSend = os.clock()
	local target = if POINT[i] and aimTarget and aimTarget.Parent then aimTarget else nil
	if remote then
		remote:FireServer(slotIndex(i), target)
	end
	close()
	clearAim()
end

local function open()
	if isOpen or blocked() then
		return
	end
	isOpen = true
	player:SetAttribute("QuickChatOpen", true)
	refreshTexts()
	for _, b in ipairs(buttons) do
		b.BackgroundColor3 = DARK
	end
	backdrop.Visible = true
	wheel.Size = UDim2.fromOffset(0, 0)
	-- ตัวที่กลางจอตอนนี้: กรอบขาวให้รู้ก่อนว่า "ตัวนี้ผี / คนปกติ" จะชี้ตัวไหน
	clearAim()
	aimTarget = findTarget()
	if aimTarget then
		aimHighlight = new("Highlight", {
			Name = "QuickChatAim",
			Adornee = aimTarget,
			FillTransparency = 1,
			OutlineColor = Color3.new(1, 1, 1),
			OutlineTransparency = 0,
			DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
		}, aimTarget)
	end
	local sc = new("UIScale", { Name = "Pop", Scale = 0.85 }, wheel)
	TweenService:Create(sc, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(0.15, function()
		if sc.Parent then
			sc:Destroy()
		end
	end)
	-- ปุ่มเลข 1-8 / ปิด: ลำดับสูงกว่าช่องไอเทม (ItemSlots ใช้ปุ่มเลขเหมือนกัน) และกลืนปุ่มไว้ระหว่างเปิด
	ContextActionService:BindActionAtPriority("QuickChatPick", function(_, state, input)
		if state == Enum.UserInputState.Begin then
			local i = table.find(NUM_KEYS, input.KeyCode)
			if i then
				send(i)
			else
				close()
			end
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 2, Enum.KeyCode.Backspace, Enum.KeyCode.ButtonB, table.unpack(NUM_KEYS))
	if UserInputService.GamepadEnabled and not UserInputService.TouchEnabled then
		GuiService.SelectedObject = buttons[1]
	end
end

close = function()
	if not isOpen then
		return
	end
	isOpen = false
	player:SetAttribute("QuickChatOpen", false)
	backdrop.Visible = false
	clearAim()
	ContextActionService:UnbindAction("QuickChatPick")
	if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(gui) then
		GuiService.SelectedObject = nil
	end
end

for i, b in ipairs(buttons) do
	b.Activated:Connect(function()
		send(i)
	end)
end
backdrop.Activated:Connect(function()
	close()
end)

ContextActionService:BindAction("QuickChat", function(_, state)
	if state == Enum.UserInputState.Begin then
		if isOpen then
			close()
		else
			open()
		end
	end
	return Enum.ContextActionResult.Sink
end, true, Enum.KeyCode.T, Enum.KeyCode.DPadUp)

-- [Q] (คอม) = "ตัวนี้ผี!" ใส่ตัวที่มองอยู่ทันที (มือถือ/จอย ใช้ช่องแรกของวงล้อ)
ContextActionService:BindAction("QuickChatGhost", function(_, state)
	if state == Enum.UserInputState.Begin and not isOpen and not blocked() then
		aimTarget = findTarget()
		send(1)
	end
	return Enum.ContextActionResult.Sink
end, false, Enum.KeyCode.Q)

-- ปุ่มบนมือถือ: ที่เดิมของปุ่มนั่งยอง (ซ้ายปุ่มกระโดด) · สวด = (1,-125,1,-215) อยู่เหนือปุ่มกระโดด
task.spawn(function()
	for _ = 1, 20 do
		local b = ContextActionService:GetButton("QuickChat")
		if b then
			b.Size = UDim2.fromOffset(80, 80)
			b.ImageTransparency = 0.5
			local title = b:FindFirstChild("ActionTitle")
			if title and title:IsA("TextLabel") then
				title.TextSize = 20
				title.TextTransparency = 0.15
			end
			ContextActionService:SetPosition("QuickChat", UDim2.new(1, -215, 1, -125))
			return
		end
		task.wait(0.25)
	end
end)
refreshTexts()
player:GetAttributeChangedSignal("Lang"):Connect(refreshTexts)
local function refreshIfOpen()
	if isOpen then
		refreshTexts()
	end
end
player:GetAttributeChangedSignal("ShoulderGhost"):Connect(refreshIfOpen)
ReplicatedStorage:GetAttributeChangedSignal("PhiPhongActive"):Connect(refreshIfOpen)
ReplicatedStorage:GetAttributeChangedSignal("PowerOn"):Connect(refreshIfOpen)
ReplicatedStorage:GetAttributeChangedSignal("PowerOutPattern"):Connect(refreshIfOpen)

ReplicatedStorage:GetAttributeChangedSignal("CutsceneRunning"):Connect(function()
	if ReplicatedStorage:GetAttribute("CutsceneRunning") == true then
		close()
	end
end)
local function onCharacter(char: Model)
	local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
	if hum then
		hum.Died:Connect(close)
	end
end
player.CharacterAdded:Connect(onCharacter)
if player.Character then
	task.spawn(onCharacter, player.Character)
end

-- ---------------------------------------------------------------- บับเบิลเหนือหัว
local bubbles: { [Player]: BillboardGui } = {}

local function fadeOut(objs: { GuiObject }, after: number, done: () -> ())
	task.delay(after, function()
		local info = TweenInfo.new(0.4)
		for _, o in ipairs(objs) do
			if o.Parent then
				TweenService:Create(o, info, { BackgroundTransparency = 1, TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			end
		end
		task.wait(0.45)
		done()
	end)
end

local function showBubble(sender: Player, text: string)
	if sender == player then
		return -- ตัวเองไม่ต้อง (บังกล้องบุคคลที่หนึ่ง) ดูในแถบข้อความแทน
	end
	local char = sender.Character
	local anchor = char and (char:FindFirstChild("Head") or char.PrimaryPart or char:FindFirstChild("HumanoidRootPart"))
	if not (anchor and anchor:IsA("BasePart")) then
		return
	end
	local old = bubbles[sender]
	if old then
		old:Destroy()
	end
	local bb = new("BillboardGui", {
		Name = "QuickChatBubble",
		Adornee = anchor,
		Size = UDim2.fromOffset(230, 54),
		StudsOffset = Vector3.new(0, if anchor.Name == "Head" then 2.2 else 3.6, 0),
		AlwaysOnTop = true, -- เห็นทะลุผนังร้าน (อยู่คนละด้านของร้านก็รู้ว่าใครพูด)
		MaxDistance = 250,
		LightInfluence = 0,
		ResetOnSpawn = false,
	}, nil)
	local label = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = DARK,
		BackgroundTransparency = 0.2,
		TextColor3 = CREAM,
		FontFace = FONT,
		Text = text,
		TextScaled = true,
		TextWrapped = true,
	}, bb)
	new("UICorner", { CornerRadius = UDim.new(0, 10) }, label)
	new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5) }, label)
	new("UITextSizeConstraint", { MaxTextSize = 20 }, label)
	bb.Parent = player:FindFirstChildOfClass("PlayerGui")
	bubbles[sender] = bb
	fadeOut({ label }, BUBBLE_TIME, function()
		if bubbles[sender] == bb then
			bubbles[sender] = nil
		end
		bb:Destroy()
	end)
end

Players.PlayerRemoving:Connect(function(p)
	local bb = bubbles[p]
	if bb then
		bb:Destroy()
		bubbles[p] = nil
	end
end)

-- ---------------------------------------------------------------- แถบข้อความ (ขวา ใต้กล่องเงิน · หลบแถวไอคอนปุ่มลัดชิดขอบขวา KeyHints ~80 px)
-- มือถือ: ชิดซ้าย (ขวามีปุ่มสวด/คุย/กระโดด) ใต้ปุ่มเมนู Roblox เว้นขอบเผื่อติ่งจอ · ข้อความไม่รับการแตะ จอยซ้ายยังใช้ได้
local feed = new("Frame", {
	Name = "Feed",
	AnchorPoint = Vector2.new(if IS_TOUCH then 0 else 1, 0),
	Position = if IS_TOUCH then UDim2.new(0, 48, 0.24, 0) else UDim2.new(1, -100, 0.3, 0),
	Size = UDim2.fromOffset(if IS_TOUCH then 300 else 360, FEED_MAX * 30),
	BackgroundTransparency = 1,
}, gui)
new("UIListLayout", {
	SortOrder = Enum.SortOrder.LayoutOrder,
	VerticalAlignment = Enum.VerticalAlignment.Top,
	HorizontalAlignment = if IS_TOUCH then Enum.HorizontalAlignment.Left else Enum.HorizontalAlignment.Right,
	Padding = UDim.new(0, 4),
}, feed)
local feedOrder = 0

local function esc(s: string): string
	return (string.gsub(string.gsub(string.gsub(s, "&", "&amp;"), "<", "&lt;"), ">", "&gt;"))
end

local function addFeed(sender: Player, text: string)
	feedOrder += 1
	local line = new("TextLabel", {
		Name = "Line",
		LayoutOrder = feedOrder,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 26),
		BackgroundColor3 = DARK,
		BackgroundTransparency = 0.35,
		TextColor3 = CREAM,
		FontFace = FONT,
		TextSize = 16,
		RichText = true,
		Text = '<font color="#EBC07A">' .. esc(sender.DisplayName) .. "</font>  " .. esc(text),
		TextXAlignment = if IS_TOUCH then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right,
	}, feed)
	new("UICorner", { CornerRadius = UDim.new(0, 6) }, line)
	new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, line)
	-- เกินจำนวน = ลบอันเก่าสุด
	local lines = {}
	for _, c in ipairs(feed:GetChildren()) do
		if c:IsA("TextLabel") then
			table.insert(lines, c)
		end
	end
	table.sort(lines, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	for i = 1, #lines - FEED_MAX do
		lines[i]:Destroy()
	end
	fadeOut({ line }, FEED_TIME, function()
		line:Destroy()
	end)
end

-- ---------------------------------------------------------------- กรอบบนตัวที่โดนชี้ (ทุกคนเห็น)
local marks: { [Model]: { Instance } } = {}

local function showMark(target: Model, index: number, sender: Player)
	local p = POINT[index]
	local part = target.PrimaryPart or target:FindFirstChildWhichIsA("BasePart", true)
	if not (p and part and target.Parent) then
		return
	end
	local old = marks[target]
	if old then
		for _, o in ipairs(old) do
			o:Destroy()
		end
	end
	local hl = new("Highlight", {
		Name = "QuickChatMark",
		Adornee = target,
		FillColor = p.color,
		FillTransparency = 0.8,
		OutlineColor = p.color,
		OutlineTransparency = 0,
		DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
	}, target)
	local bbCf, size = target:GetBoundingBox()
	local bb = new("BillboardGui", {
		Name = "QuickChatMarkTag",
		Adornee = part,
		Size = UDim2.fromOffset(170, 34),
		StudsOffsetWorldSpace = Vector3.new(0, bbCf.Position.Y + size.Y / 2 + 1.2 - part.Position.Y, 0),
		AlwaysOnTop = true,
		MaxDistance = 300,
		LightInfluence = 0,
		ResetOnSpawn = false,
	}, nil)
	local label = new("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = DARK,
		BackgroundTransparency = 0.25,
		TextColor3 = p.color,
		FontFace = FONT,
		TextScaled = true,
		Text = p.icon .. " " .. sender.DisplayName,
	}, bb)
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, label)
	new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 3), PaddingBottom = UDim.new(0, 3) }, label)
	new("UITextSizeConstraint", { MaxTextSize = 20 }, label)
	bb.Parent = player:FindFirstChildOfClass("PlayerGui")
	local mine = { hl, bb }
	marks[target] = mine
	task.delay(MARK_TIME, function()
		if marks[target] == mine then
			marks[target] = nil
		end
		hl:Destroy()
		bb:Destroy()
	end)
	-- ตัวนั้นหายไป (ขับออกไป / โดนปิดแผงใส่) = ป้ายหายด้วย
	target.AncestryChanged:Connect(function()
		if not target:IsDescendantOf(Workspace) and marks[target] == mine then
			marks[target] = nil
			bb:Destroy()
		end
	end)
end

remote.OnClientEvent:Connect(function(sender: any, index: any, target: any)
	local key: string? = if type(index) == "number" then keyOf(index) else nil
	if not key or typeof(sender) ~= "Instance" or not sender:IsA("Player") then
		return
	end
	local text = ui(key)
	showBubble(sender, text)
	addFeed(sender, text)
	if typeof(target) == "Instance" and target:IsA("Model") then
		showMark(target, index :: number, sender)
	end
end)
