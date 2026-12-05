--!strict
-- ShopRulesSign.client.luau
-- ป้ายกฎการเฝ้าร้านข้างฝาในเพิง (shared/MapBuilder buildShopRules, SurfaceGui tag "ShopRulesSign")
--   ข้อความตามภาษาผู้เล่น (attribute "Lang" เปลี่ยนได้ในหน้าตั้งค่า) จาก LanguageModule.UI ShopRules_*
--   ตัวหนังสือล้นกระดาษ (ภาษาอังกฤษยาวกว่า) = ย่อทุกบรรทัดลงทีละ 1 จนพอดี
-- ปุ่ม [E] "อ่าน" ที่ป้าย (ผู้ใช้ 2026-12-05: มือถือมองป้ายในฉากไม่ครบ): เปิดกระดาษใหญ่กลางจอ อ่านชัดทุกจอ
--   ปุ่มสร้างเฉพาะเครื่องนี้ (ไม่มีอะไรให้ server ทำ) ระยะสั้น ต้องหันหาป้าย (client/PromptFacing เลือกปุ่มให้)
--   ปิด: กด E อีกที / ✕ / แตะนอกกระดาษ / ปุ่ม B (จอย) / เดินออกห่าง / ตาย / เข้าคัทซีน
local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local LanguageModule = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LanguageModule")) :: any
local player = Players.LocalPlayer

local PROMPT_NAME = "ReadRulesPrompt"
local READ_RANGE = 6 -- studs: ยืนหน้าป้ายในเพิงก็กดได้ ไม่ขึ้นจากกลางร้าน
local AUTO_CLOSE_RANGE = READ_RANGE + 6 -- เดินออกไปไกลกว่านี้ = ปิดเอง
local RULE_KEYS = { "ShopRules_Title", "ShopRules_Sub", "ShopRules_1", "ShopRules_2", "ShopRules_3", "ShopRules_4", "ShopRules_5", "ShopRules_Footer" }

local function lang(): string
	return LanguageModule.Normalize(player:GetAttribute("Lang") :: string?)
end
local function ui(key: string): string
	return LanguageModule.GetUI(key, lang())
end

-- ---------------------------------------------------------------- ป้ายในฉาก
local function apply(gui: Instance)
	local body = gui:FindFirstChild("Body") :: Frame?
	local layout = body and body:FindFirstChildOfClass("UIListLayout")
	if not (body and layout) then
		return
	end
	local labels: { TextLabel } = {}
	for _, l in ipairs(body:GetChildren()) do
		if l:IsA("TextLabel") then
			l.Text = ui(l.Name)
			l.TextSize = (l:GetAttribute("BaseSize") :: number?) or l.TextSize
			table.insert(labels, l)
		end
	end
	task.spawn(function()
		for _ = 1, 16 do
			RunService.Heartbeat:Wait() -- รอ layout คำนวณขนาดใหม่
			local room = body.AbsoluteSize.Y * 0.91 -- หัก UIPadding บน 5% ล่าง 4%
			if room <= 0 or layout.AbsoluteContentSize.Y <= room then
				return
			end
			for _, l in ipairs(labels) do
				l.TextSize = math.max(12, l.TextSize - 1)
			end
		end
	end)
end

-- ---------------------------------------------------------------- กระดาษอ่านกลางจอ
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

local INK = Color3.fromRGB(38, 28, 20)
local PAPER = Color3.fromRGB(226, 212, 176)
local FONT_BODY = Font.fromEnum(Enum.Font.SpecialElite)

local readerGui = new("ScreenGui", {
	Name = "ShopRulesReader",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	AutoLocalize = false,
	DisplayOrder = 8, -- เหนือ HUD / สมุด / ตั้งค่า (5-7) ใต้จอผีหลอก (15) และจอตาย (20)
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Enabled = false,
}, player:WaitForChild("PlayerGui"))

-- พื้นหลังมืด: แตะ = ปิด · Modal ปลดล็อกเมาส์จากมุมมองบุคคลที่หนึ่ง
local backdrop = new("TextButton", {
	Name = "Backdrop",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 0.35,
	BorderSizePixel = 0,
	Text = "",
	AutoButtonColor = false,
	Modal = true,
}, readerGui)

local paper = new("Frame", {
	Name = "Paper",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(0.92, 0.9),
	BackgroundColor3 = PAPER,
	BorderSizePixel = 0,
	Active = true, -- แตะบนกระดาษไม่ทะลุไปปิด
}, readerGui)
new("UIStroke", { Color = Color3.fromRGB(70, 50, 34), Thickness = 3 }, paper)
new("UICorner", { CornerRadius = UDim.new(0, 4) }, paper)

local scroll = new("ScrollingFrame", {
	Name = "Scroll",
	Position = UDim2.fromOffset(0, 0),
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	CanvasSize = UDim2.fromScale(0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollingDirection = Enum.ScrollingDirection.Y,
	ScrollBarThickness = 6,
	ScrollBarImageColor3 = Color3.fromRGB(110, 84, 56),
	ElasticBehavior = Enum.ElasticBehavior.Never,
}, paper)
new("UIPadding", {
	PaddingLeft = UDim.new(0, 26),
	PaddingRight = UDim.new(0, 26),
	PaddingTop = UDim.new(0, 22),
	PaddingBottom = UDim.new(0, 22),
}, scroll)
local listLayout = new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 12), HorizontalAlignment = Enum.HorizontalAlignment.Center }, scroll)
local PAD_Y = 44 -- UIPadding บน + ล่าง
local MAX_W = 620

-- กระดาษสูงเท่าตัวหนังสือ (ไม่มีที่ว่างท้ายกระดาษ) แต่ไม่เกิน 90% ของจอ: จอเตี้ย (มือถือแนวนอน) เลื่อนอ่านได้
local function fitPaper()
	local cam = Workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	local w = math.min(vp.X * 0.92, MAX_W)
	local need = listLayout.AbsoluteContentSize.Y + PAD_Y + 4
	local h = math.min(need, vp.Y * 0.9)
	paper.Size = UDim2.fromOffset(w, h)
	scroll.ScrollBarThickness = if need > h then 6 else 0 -- พอดีจอ = ไม่มีแถบเลื่อน
end
listLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(fitPaper)
if Workspace.CurrentCamera then
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fitPaper) -- หมุนจอมือถือ
end

local lines: { [string]: TextLabel } = {}
for i, key in ipairs(RULE_KEYS) do
	local size, color, font, align = 22, INK, FONT_BODY, Enum.TextXAlignment.Left
	if key == "ShopRules_Title" then
		size, color, font, align = 34, Color3.fromRGB(110, 20, 14), Font.fromEnum(Enum.Font.GothamBlack), Enum.TextXAlignment.Center
	elseif key == "ShopRules_Sub" then
		size, color, align = 18, Color3.fromRGB(96, 74, 52), Enum.TextXAlignment.Center
	elseif key == "ShopRules_Footer" then
		size, color, font, align = 26, Color3.fromRGB(128, 16, 12), Font.fromEnum(Enum.Font.PermanentMarker), Enum.TextXAlignment.Right
	end
	lines[key] = new("TextLabel", {
		Name = key,
		LayoutOrder = i,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		TextWrapped = true,
		LineHeight = 1.15,
		FontFace = font,
		TextSize = size,
		TextColor3 = color,
		TextXAlignment = align,
		Text = "",
	}, scroll)
end

local closeBtn = new("TextButton", {
	Name = "Close",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -6, 0, 6),
	Size = UDim2.fromOffset(40, 40),
	BackgroundColor3 = Color3.fromRGB(58, 40, 27),
	BackgroundTransparency = 0.1,
	BorderSizePixel = 0,
	FontFace = Font.fromEnum(Enum.Font.GothamBold),
	Text = "X", -- (✕ ไม่มีในฟอนต์ ขึ้นเป็นกล่อง)
	TextSize = 22,
	TextColor3 = PAPER,
	AutoButtonColor = true,
	ZIndex = 3,
}, paper)
new("UICorner", { CornerRadius = UDim.new(0, 4) }, closeBtn)

local function drawReader()
	-- จอเตี้ย (มือถือแนวนอน): ตัวเล็กลงนิด ยังเลื่อนอ่านต่อได้
	local cam = Workspace.CurrentCamera
	local short = cam ~= nil and cam.ViewportSize.Y < 500
	for key, l in pairs(lines) do
		l.Text = ui(key)
		local base = if key == "ShopRules_Title" then 34 elseif key == "ShopRules_Sub" then 18 elseif key == "ShopRules_Footer" then 26 else 22
		l.TextSize = if short then math.max(14, base - 4) else base
	end
end

local readingPart: BasePart? = nil
local closeConn: RBXScriptConnection? = nil

local function closeReader()
	if not readerGui.Enabled then
		return
	end
	readerGui.Enabled = false
	readingPart = nil
	if closeConn then
		closeConn:Disconnect()
		closeConn = nil
	end
	ContextActionService:UnbindAction("CloseShopRules")
end

local function openReader(part: BasePart)
	drawReader()
	scroll.CanvasPosition = Vector2.zero
	readingPart = part
	readerGui.Enabled = true
	fitPaper()
	-- ค่อยๆ เข้มขึ้นจากใส (ไม่ย่อ/ขยายกระดาษ: ขนาดคิดจากตัวหนังสือ)
	backdrop.BackgroundTransparency = 1
	TweenService:Create(backdrop, TweenInfo.new(0.2), { BackgroundTransparency = 0.35 }):Play()
	-- ปุ่ม B (จอย) / Backspace ปิด (E ปิดผ่านปุ่มกดที่ป้ายเอง)
	ContextActionService:BindAction("CloseShopRules", function(_, state)
		if state == Enum.UserInputState.Begin then
			closeReader()
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.ButtonB, Enum.KeyCode.Backspace)
	-- เดินออกห่าง / ตาย / คัทซีนเริ่ม = ปิดเอง
	if closeConn then
		closeConn:Disconnect()
	end
	local t = 0
	closeConn = RunService.Heartbeat:Connect(function(dt)
		t += dt
		if t < 0.25 then
			return
		end
		t = 0
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local p = readingPart
		if not (root and hum and p and p.Parent) or hum.Health <= 0
			or (root.Position - p.Position).Magnitude > AUTO_CLOSE_RANGE
			or ReplicatedStorage:GetAttribute("CutsceneRunning") == true then
			closeReader()
		end
	end)
end

backdrop.Activated:Connect(closeReader)
closeBtn.Activated:Connect(closeReader)

-- ---------------------------------------------------------------- ปุ่ม [E] อ่าน ที่ป้าย
local function addPrompt(paperPart: Instance?)
	if not (paperPart and paperPart:IsA("BasePart")) or paperPart:FindFirstChild(PROMPT_NAME) then
		return
	end
	local pr = Instance.new("ProximityPrompt")
	pr.Name = PROMPT_NAME
	pr.HoldDuration = 0
	pr.MaxActivationDistance = READ_RANGE
	pr.RequiresLineOfSight = false -- (กระดาษไม่รับ ray) client/PromptFacing เช็กผนังบังเอง
	pr.AutoLocalize = false
	pr.KeyboardKeyCode = Enum.KeyCode.E
	pr.ActionText = ui("ReadRules")
	pr.ObjectText = ui("RulesSignName")
	pr:SetAttribute("NeedsFacing", true)
	pr:SetAttribute("Range", READ_RANGE)
	pr.Triggered:Connect(function()
		if readerGui.Enabled then
			closeReader()
		else
			openReader(paperPart)
		end
	end)
	pr.Parent = paperPart
end

local function setup(gui: Instance)
	apply(gui)
	addPrompt(gui.Parent)
end

for _, g in ipairs(CollectionService:GetTagged("ShopRulesSign")) do
	setup(g)
end
CollectionService:GetInstanceAddedSignal("ShopRulesSign"):Connect(setup)
player:GetAttributeChangedSignal("Lang"):Connect(function()
	for _, g in ipairs(CollectionService:GetTagged("ShopRulesSign")) do
		apply(g)
		local pr = g.Parent and g.Parent:FindFirstChild(PROMPT_NAME)
		if pr and pr:IsA("ProximityPrompt") then
			pr.ActionText = ui("ReadRules")
			pr.ObjectText = ui("RulesSignName")
		end
	end
	if readerGui.Enabled then
		drawReader()
	end
end)
