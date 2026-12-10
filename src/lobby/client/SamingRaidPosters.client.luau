--!strict
-- SamingRaidPosters.client.luau (Lobby) — กด [E] อ่านโปสเตอร์อัปเดต "เงาร้ายในพงไพร" เต็มจอ (ผู้ใช้ 2026-12-09)
--   โปสเตอร์สร้างที่ server/SamingRaid (tag "RaidPoster" + attribute PosterImage / PosterKind)
--   ปุ่มสร้างเฉพาะเครื่องนี้ (แบบ client/ShopRulesSign ในปั๊ม) · รูปเต็มจอคงสัดส่วน 3:4 ไม่ยืด
--   ปิด: กด E อีกที / X / แตะนอกรูป / ปุ่ม B (จอย) / Backspace / เดินออกห่าง / ตาย
local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local LanguageModule = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LanguageModule")) :: any
local player = Players.LocalPlayer

local TAG = "RaidPoster"
local PROMPT_NAME = "ReadPosterPrompt"
local READ_RANGE = 4.5 -- ต้องเดินไปยืนหน้ากระดาษถึงขึ้นปุ่ม (ผู้ใช้ 2026-12-10 เดิม 8)
local AUTO_CLOSE_RANGE = READ_RANGE + 8

-- ชื่อสิ่งของบนปุ่ม (ตัวโปสเตอร์เป็นภาษาไทยอย่างเดียว ตามที่ผู้ใช้ทำมา)
local OBJECT_NAMES: { [string]: { [string]: string } } = {
	newspaper = { th = "หนังสือพิมพ์", en = "Newspaper", id = "Koran", pt = "Jornal", es = "Periódico" },
	notice = { th = "ประกาศอำเภอ", en = "District Notice", id = "Pengumuman Distrik", pt = "Aviso do Distrito", es = "Aviso del Distrito" },
}

local function lang(): string
	return LanguageModule.Normalize(player:GetAttribute("Lang") :: string?)
end
local function objectName(kind: string?): string
	local t = OBJECT_NAMES[kind or "notice"] or OBJECT_NAMES.notice
	return t[lang()] or t.en
end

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

-- ---------------------------------------------------------------- จอดูโปสเตอร์
local viewer = new("ScreenGui", {
	Name = "RaidPosterViewer",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	AutoLocalize = false,
	DisplayOrder = 8,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Enabled = false,
}, player:WaitForChild("PlayerGui"))

local backdrop = new("TextButton", {
	Name = "Backdrop",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 0.25,
	BorderSizePixel = 0,
	Text = "",
	AutoButtonColor = false,
	Modal = true,
}, viewer)

-- กรอบรูป: สูงเกือบเต็มจอ กว้างตามสัดส่วนรูป 3:4 (จอแนวนอนมือถือก็ไม่ล้น)
local frame = new("Frame", {
	Name = "Frame",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(0.94, 0.94),
	BackgroundTransparency = 1,
	Active = true, -- แตะบนรูปไม่ทะลุไปปิด
}, viewer)
new("UIAspectRatioConstraint", { AspectRatio = 0.75, DominantAxis = Enum.DominantAxis.Height }, frame)
local image = new("ImageLabel", {
	Name = "Poster",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	ScaleType = Enum.ScaleType.Fit,
	Image = "",
}, frame)
new("UIStroke", { Color = Color3.fromRGB(70, 50, 34), Thickness = 2, Transparency = 0.3 }, image)

local closeBtn = new("TextButton", {
	Name = "Close",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -6, 0, 6),
	Size = UDim2.fromOffset(44, 44),
	BackgroundColor3 = Color3.fromRGB(58, 40, 27),
	BackgroundTransparency = 0.1,
	BorderSizePixel = 0,
	FontFace = Font.fromEnum(Enum.Font.GothamBold),
	Text = "X",
	TextSize = 22,
	TextColor3 = Color3.fromRGB(232, 222, 196),
	AutoButtonColor = true,
	ZIndex = 3,
}, frame)
new("UICorner", { CornerRadius = UDim.new(0, 4) }, closeBtn)

local readingPart: BasePart? = nil
local closeConn: RBXScriptConnection? = nil

local function closeViewer()
	if not viewer.Enabled then
		return
	end
	viewer.Enabled = false
	readingPart = nil
	if closeConn then
		closeConn:Disconnect()
		closeConn = nil
	end
	ContextActionService:UnbindAction("CloseRaidPoster")
end

local function openViewer(part: BasePart)
	image.Image = (part:GetAttribute("PosterImage") :: string?) or ""
	readingPart = part
	viewer.Enabled = true
	backdrop.BackgroundTransparency = 1
	TweenService:Create(backdrop, TweenInfo.new(0.2), { BackgroundTransparency = 0.25 }):Play()
	image.ImageTransparency = 1
	TweenService:Create(image, TweenInfo.new(0.2), { ImageTransparency = 0 }):Play()
	ContextActionService:BindAction("CloseRaidPoster", function(_, state)
		if state == Enum.UserInputState.Begin then
			closeViewer()
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.ButtonB, Enum.KeyCode.Backspace)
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
		if not (root and hum and p and p.Parent) or hum.Health <= 0 or (root.Position - p.Position).Magnitude > AUTO_CLOSE_RANGE then
			closeViewer()
		end
	end)
end

backdrop.Activated:Connect(closeViewer)
closeBtn.Activated:Connect(closeViewer)

-- ---------------------------------------------------------------- ปุ่ม [E] อ่าน ที่โปสเตอร์
local function addPrompt(part: Instance)
	if not part:IsA("BasePart") or part:FindFirstChild(PROMPT_NAME) then
		return
	end
	local pr = Instance.new("ProximityPrompt")
	pr.Name = PROMPT_NAME
	pr.HoldDuration = 0
	pr.MaxActivationDistance = READ_RANGE
	pr.RequiresLineOfSight = false -- กระดาษไม่รับ ray (CanQuery ปิด)
	pr.AutoLocalize = false
	pr.KeyboardKeyCode = Enum.KeyCode.E
	pr.GamepadKeyCode = Enum.KeyCode.ButtonX
	pr.ActionText = LanguageModule.GetUI("ReadRules", lang())
	pr.ObjectText = objectName(part:GetAttribute("PosterKind") :: string?)
	pr.Triggered:Connect(function()
		if viewer.Enabled and readingPart == part then
			closeViewer()
		else
			openViewer(part)
		end
	end)
	pr.Parent = part
end

for _, p in ipairs(CollectionService:GetTagged(TAG)) do
	addPrompt(p)
end
CollectionService:GetInstanceAddedSignal(TAG):Connect(addPrompt)
player:GetAttributeChangedSignal("Lang"):Connect(function()
	for _, p in ipairs(CollectionService:GetTagged(TAG)) do
		local pr = p:FindFirstChild(PROMPT_NAME)
		if pr and pr:IsA("ProximityPrompt") then
			pr.ActionText = LanguageModule.GetUI("ReadRules", lang())
			pr.ObjectText = objectName(p:GetAttribute("PosterKind") :: string?)
		end
	end
end)
