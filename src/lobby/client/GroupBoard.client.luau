--!strict
-- GroupBoard.client.luau — Lobby: กระดานประกาศของวัด ข้างบันไดโบสถ์ฝั่งขวา (คู่กับตู้ร่วมทำบุญฝั่งซ้าย) กด [E] / แตะ เข้าร่วมกลุ่มของเกม (ผู้ใช้ 2026-12-10)
--   หน้าตา: กระดาษเก่าปักหมุดบนกระดานไม้ + รูปตรากลุ่ม + ตรายางแดงบอกสถานะ
--   กดแล้วขึ้นหน้าต่างเข้ากลุ่มของ Roblox เอง (GroupService:PromptJoinAsync เรียกได้จาก client เท่านั้น) ผู้เล่นยืนยันในนั้น
--   สมาชิกอยู่แล้ว: ปุ่มเปลี่ยนเป็น "เข้าร่วมแล้ว ✓" · ไม่มีของแจก ไม่บังคับเข้า
--   สร้างบนเครื่องผู้เล่น ไม่แตะไฟล์ place · ย้ายบอร์ด = แก้ SPOT / FACE
local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local LanguageModule = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LanguageModule")) :: any
local player = Players.LocalPlayer

local GROUP_ID = 836396150
local EMBLEM = "rbxassetid://126102931684311" -- ตรากลุ่ม (GetGroupInfoAsync EmblemUrl · เปลี่ยนตราแล้วอัปเดตเองตอนเข้าเกม)
local SPOT = Vector3.new(9.5, 0.1, -19.5) -- บนพื้นดินหน้ากำแพงแก้ว
local FACE = Vector3.new(6, 0.1, 10) -- หันหาทางเดินเข้าโบสถ์
local W, H, LEG = 6, 3.8, 1.9

local WOOD = Color3.fromRGB(92, 68, 44)
local PAPER = Color3.fromRGB(172, 152, 112) -- สว่างกว่านี้ Bloom ทำให้กระดาษเรืองจนอ่านไม่ออก
local PAPER_OLD = Color3.fromRGB(126, 108, 78)
local INK = Color3.fromRGB(34, 24, 17)
local STAMP = Color3.fromRGB(138, 28, 20)
local CREAM = Color3.fromRGB(226, 208, 164)
local FONT = Font.fromEnum(Enum.Font.SpecialElite)

local function new(className: string, props: { [string]: any }, parent: Instance): any
	local o = Instance.new(className)
	for k, v in pairs(props) do
		(o :: any)[k] = v
	end
	o.Parent = parent
	return o
end

-- ---------------------------------------------------------------- ตัวบอร์ด
local model = Instance.new("Model")
model.Name = "GroupBoard"
local base = CFrame.lookAt(SPOT, FACE)
local function wood(name: string, size: Vector3, offset: CFrame, color: Color3, mat: Enum.Material): Part
	return new("Part", {
		Name = name,
		Anchored = true,
		Size = size,
		CFrame = base * offset,
		Color = color,
		Material = mat,
		TopSurface = Enum.SurfaceType.Smooth,
		BottomSurface = Enum.SurfaceType.Smooth,
	}, model)
end
for _, sx in ipairs({ -1, 1 }) do
	local tall = LEG + H + 0.75
	wood("Post", Vector3.new(0.34, tall, 0.34), CFrame.new(sx * (W / 2 - 0.05), tall / 2, 0.24), WOOD, Enum.Material.Wood)
end
local face = wood("Board", Vector3.new(W, H, 0.2), CFrame.new(0, LEG + H / 2, 0), Color3.fromRGB(104, 76, 50), Enum.Material.WoodPlanks)
local header = wood("Header", Vector3.new(W * 0.74, 0.78, 0.16), CFrame.new(0, LEG + H + 0.16, -0.16) * CFrame.Angles(0, 0, math.rad(1.2)), Color3.fromRGB(62, 42, 27), Enum.Material.Wood)
-- หลังคากันฝนสองลาด
for _, sx in ipairs({ -1, 1 }) do
	wood("Roof", Vector3.new(W / 2 + 0.65, 0.12, 1.5), CFrame.new(sx * (W / 4 + 0.22), LEG + H + 1, 0.1) * CFrame.Angles(0, 0, math.rad(-sx * 11)), WOOD, Enum.Material.WoodPlanks)
end

local function surface(part: Part): SurfaceGui
	return new("SurfaceGui", {
		Name = "Face",
		Face = Enum.NormalId.Front,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = 100,
		LightInfluence = 0.25,
		AutoLocalize = false,
	}, part)
end
local gui = surface(face)

-- กระดาษปักหมุด: x, y = กลางแผ่น (พิกเซลบนกระดาน 600 x 380) เอียงนิดๆ ให้เหมือนคนติดเอง
local function paper(x: number, y: number, w: number, h: number, tilt: number, color: Color3, pin: Color3?): Frame
	local f = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		Rotation = tilt,
		BackgroundColor3 = color,
		BorderSizePixel = 0,
	}, gui)
	new("UIStroke", { Color = Color3.fromRGB(58, 42, 27), Thickness = 2, Transparency = 0.45 }, f)
	if pin then
		local dot = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0, 11),
			Size = UDim2.fromOffset(15, 15),
			BackgroundColor3 = pin,
			BorderSizePixel = 0,
			ZIndex = 4,
		}, f)
		new("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
		new("UIStroke", { Color = INK, Thickness = 2, Transparency = 0.4 }, dot)
	end
	return f
end
local function label(parent: Instance, pos: UDim2, size: UDim2, color: Color3, max: number, alignX: Enum.TextXAlignment): TextLabel
	local l = new("TextLabel", {
		Position = pos,
		Size = size,
		BackgroundTransparency = 1,
		FontFace = FONT,
		TextColor3 = color,
		TextScaled = true,
		TextWrapped = true,
		TextXAlignment = alignX,
		AutoLocalize = false,
	}, parent)
	new("UITextSizeConstraint", { MaxTextSize = max }, l)
	return l
end
local LEFT, CENTER, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Center, Enum.TextXAlignment.Right
local PIN_RED, PIN_BRASS = Color3.fromRGB(128, 34, 26), Color3.fromRGB(150, 116, 52)

local title = label(surface(header), UDim2.fromScale(0.05, 0.1), UDim2.fromScale(0.9, 0.8), CREAM, 58, CENTER)

-- ประกาศเก่าที่โดนแปะทับ (ไม่มีข้อความ)
paper(88, 300, 130, 130, 7, PAPER_OLD)
paper(520, 60, 130, 92, -6, PAPER_OLD)

local notice = paper(206, 196, 356, 306, -1.6, PAPER, PIN_RED)
local head = label(notice, UDim2.fromOffset(20, 26), UDim2.new(1, -40, 0, 56), INK, 46, CENTER)
new("Frame", { Position = UDim2.fromOffset(34, 86), Size = UDim2.new(1, -68, 0, 2), BackgroundColor3 = INK, BackgroundTransparency = 0.35, BorderSizePixel = 0 }, notice)
local sub = label(notice, UDim2.fromOffset(24, 98), UDim2.new(1, -48, 0, 142), INK, 31, LEFT)
local sign = label(notice, UDim2.new(0, 24, 1, -52), UDim2.new(1, -48, 0, 34), INK, 26, RIGHT)

local photo = paper(492, 134, 168, 190, 3.5, PAPER, PIN_BRASS)
local emblem = new("ImageLabel", {
	Position = UDim2.fromOffset(11, 24),
	Size = UDim2.fromOffset(146, 146),
	BackgroundColor3 = INK,
	BorderSizePixel = 0,
	Image = EMBLEM,
	ScaleType = Enum.ScaleType.Fit,
}, photo)

-- ตรายางแดง: สถานะเข้ากลุ่ม
local slip = paper(492, 304, 190, 92, -3, PAPER, PIN_RED)
local stamp = new("Frame", { Position = UDim2.fromOffset(12, 24), Size = UDim2.new(1, -24, 1, -34), BackgroundTransparency = 1 }, slip)
new("UIStroke", { Color = STAMP, Thickness = 3 }, stamp)
local state = label(stamp, UDim2.fromScale(0.04, 0.06), UDim2.fromScale(0.92, 0.88), STAMP, 36, CENTER)

local prompt = new("ProximityPrompt", {
	Name = "JoinGroupPrompt",
	HoldDuration = 0,
	MaxActivationDistance = 4.5, -- ต้องไปยืนหน้ากระดาน (ผู้ใช้ 2026-12-10 เดิม 8)
	RequiresLineOfSight = false,
	AutoLocalize = false,
	KeyboardKeyCode = Enum.KeyCode.E,
	GamepadKeyCode = Enum.KeyCode.ButtonX,
}, face) :: ProximityPrompt
model.Parent = Workspace

-- ---------------------------------------------------------------- ข้อความตามภาษา + สถานะสมาชิก
local status = "Group_Join" -- Group_Join / Group_Joined / Group_Pending
local function refresh()
	local lang = LanguageModule.Normalize((player:GetAttribute("Lang") :: string?) or player.LocaleId)
	title.Text = LanguageModule.GetUI("Group_Title", lang)
	head.Text = LanguageModule.GetUI("Group_Head", lang)
	sub.Text = LanguageModule.GetUI("Group_Sub", lang)
	sign.Text = LanguageModule.GetUI("Group_Sign", lang)
	state.Text = LanguageModule.GetUI(status, lang)
	prompt.ActionText = state.Text
	prompt.ObjectText = title.Text
end
refresh()
player:GetAttributeChangedSignal("Lang"):Connect(refresh)

local busy = false
prompt.Triggered:Connect(function()
	if busy or status == "Group_Joined" then
		return
	end
	busy = true
	local ok, result = pcall(function()
		return GroupService:PromptJoinAsync(GROUP_ID)
	end)
	busy = false
	if not ok then
		warn("[GroupBoard] เปิดหน้าต่างเข้ากลุ่มไม่ได้: " .. tostring(result))
		return
	end
	if result == Enum.GroupMembershipStatus.Joined or result == Enum.GroupMembershipStatus.AlreadyMember then
		status = "Group_Joined"
	elseif result == Enum.GroupMembershipStatus.JoinRequestPending then
		status = "Group_Pending"
	end
	refresh()
end)

task.spawn(function()
	local ok, member = pcall(function()
		return player:IsInGroupAsync(GROUP_ID)
	end)
	if ok and member then
		status = "Group_Joined"
		refresh()
	end
end)
task.spawn(function()
	local ok, info = pcall(function()
		return GroupService:GetGroupInfoAsync(GROUP_ID)
	end)
	local id = if ok then string.match(tostring(info.EmblemUrl), "id=(%d+)") else nil
	if id then
		emblem.Image = "rbxassetid://" .. id
	end
end)
