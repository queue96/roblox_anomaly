--!nonstrict
-- TutorialController.client.luau
-- สอนเล่นแบบลงมือทำจริง "ครั้งเดียวต่อแมตที่เข้ามาเล่น" (ไม่แยกผู้เล่นเก่า/ใหม่ผ่าน DataStore) ด้วยแบนเนอร์เดียวกลางบนจอ
--   1) เปิดร้าน (ดึงเชือก)
--   2) ลองกด [G] เปิดตาทิพย์ครั้งแรก -> เงาดำตาขาว (ghost_shadow) ปรากฏให้เห็นตรงหน้าร้านเฉพาะตอนตาทิพย์เปิด แล้วจางหายเมื่อเลิกสวด (สื่อระบบทันที)
--   3) ถวายขนมศาลพระภูมิ
--   4) เจอผีลูกค้าตัวแรกตอนตาทิพย์เปิด -> เตือนปิดแผงร้าน + ไฮไลต์เชือกสีแดง
--   5) ตู้หมดครั้งแรก -> กรอกน้ำมัน / ไฟดับครั้งแรก -> ไฟฉาย + เครื่องปั่นไฟ
--   6) [H] ซ่อน/แสดงแบนเนอร์ · [F1] เปิดหน้ากติกา 4 ข้อได้ทุกเมื่อ
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local LanguageModule = require(Shared:WaitForChild("LanguageModule"))
local SoundBank = require(Shared:WaitForChild("SoundBank"))
local GhostAnimIds = require(Shared:WaitForChild("GhostAnimIds"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local function ui(key: string): string
	return LanguageModule.GetUI(key, LanguageModule.Normalize(player:GetAttribute("Lang") :: string?))
end

-- ธีมเดียวกับ HUD
local C = {
	Ink = Color3.fromRGB(14, 13, 11),
	Line = Color3.fromRGB(70, 64, 54),
	Cream = Color3.fromRGB(236, 228, 208),
	Ember = Color3.fromRGB(230, 120, 50),
	Gold = Color3.fromRGB(226, 186, 110),
	Done = Color3.fromRGB(120, 190, 110),
	Blood = Color3.fromRGB(205, 36, 28),
	Well = Color3.fromRGB(30, 28, 24),
}
local FONT = Font.fromEnum(Enum.Font.SpecialElite)

-- ---------------------------------------------------------------- ของในฉาก
local function interactive(name: string): Instance?
	local ip = Workspace:FindFirstChild("InteractiveProps")
	return ip and ip:FindFirstChild(name, true)
end
local function findTool(name: string): Tool?
	local c = player.Character
	local t = c and c:FindFirstChild(name)
	if t and t:IsA("Tool") then
		return t
	end
	local bp = player:FindFirstChildOfClass("Backpack")
	t = bp and bp:FindFirstChild(name)
	return if t and t:IsA("Tool") then t else nil
end
local function needsFuel(): boolean
	local petrol = remotes:GetAttribute("PetrolLevel")
	local diesel = remotes:GetAttribute("DieselLevel")
	return (type(petrol) == "number" and petrol < 0.24) or (type(diesel) == "number" and diesel < 0.24)
end

-- ---------------------------------------------------------------- เงาดำจางๆ หลายตัวตอนเปิดตาทิพย์ครั้งแรก (ใช้ ghost_shroud เดียวกับตอนไฟดับ ปรับเป็นเงาดำจางๆ รอบหน้าร้าน/ทุ่ง)
local tutorialShadows: { Model } = {}
local tutorialShadowSeenAt: number? = nil
local tutorialWhisperPlayed = false

local function destroyTutorialShadow(fadeOut: boolean?)
	if #tutorialShadows == 0 then
		return
	end
	local batch = table.clone(tutorialShadows)
	table.clear(tutorialShadows)
	if fadeOut then
		for _, m in ipairs(batch) do
			for _, d in ipairs(m:GetDescendants()) do
				CollectionService:RemoveTag(d, "GhostOnly")
				if d:IsA("BasePart") then
					TweenService:Create(d, TweenInfo.new(0.9, Enum.EasingStyle.Sine), { Transparency = 1 }):Play()
				end
			end
			task.delay(1.0, function()
				if m.Parent then
					m:Destroy()
				end
			end)
		end
	else
		for _, m in ipairs(batch) do
			if m.Parent then
				m:Destroy()
			end
		end
	end
end

local function groundYAt(x: number, z: number, fallback: number): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	local hit = Workspace:Raycast(Vector3.new(x, 30, z), Vector3.new(0, -60, 0), params)
	return if hit then hit.Position.Y else fallback
end

local SHADOW_TINT = Color3.fromRGB(28, 30, 36)
local function spawnTutorialShadow()
	destroyTutorialShadow(false)
	tutorialShadowSeenAt = nil
	tutorialWhisperPlayed = false
	local models = ReplicatedStorage:FindFirstChild("GhostModels")
	local tpl = models and (models:FindFirstChild("ghost_shroud") or models:FindFirstChild("ghost_shadow"))
	if not (tpl and tpl:IsA("Model")) then
		return
	end
	local tplName = tpl.Name
	local clipName = if tplName == "ghost_shroud" then "shroud_idle" else "ghost_idle"
	local sc = GhostAnimIds.SCALE and GhostAnimIds.SCALE[tplName]

	-- วางเงาดำจางๆ ยืนในมุมมืดตามทุ่งนา (พ้นแนวถนน/แสงไฟหน้าร้าน หันหน้ามองมาทางร้าน)
	local door = interactive("ShutterDoor") :: BasePart?
	local centerX = if door then door.Position.X else 0
	local centerZ = if door then door.Position.Z else 18

	-- ทุ่งนาฝั่งตรงข้ามถนน (RiceField: Z ประมาณ -24 ถึง -76) ยืนกระจายตามจุดมืดในนาข้าว
	-- { x, z, faint (ความโปร่งตอนเห็น: ยิ่งมากยิ่งจาง), fadeSec (เวลาค่อยๆ ปรากฏขึ้นมา) }
	local spots: { { number } } = {
		{ -36, -32, 0.64, 2.6 },
		{ -20, -36, 0.60, 2.3 },
		{ -7, -31, 0.58, 2.0 },
		{ 8, -35, 0.60, 2.4 },
		{ 24, -31, 0.64, 2.8 },
		{ 38, -38, 0.68, 3.2 },
		{ -44, -46, 0.70, 3.5 },
		{ -16, -50, 0.68, 3.1 },
		{ 4, -52, 0.70, 3.4 },
		{ 26, -48, 0.72, 3.7 },
	}
	-- เพิ่มจุดในทุ่งนาข้างซ้าย/ขวา (LeftRiceField / RightRiceField) ถ้ามีในฉาก
	local env = Workspace:FindFirstChild("MapEnvironment")
	for _, fieldInfo in ipairs({ { "LeftRiceField", "PaddyWater_Left" }, { "RightRiceField", "PaddyWater_Right" } }) do
		local f = env and env:FindFirstChild(fieldInfo[1])
		local w = f and f:FindFirstChild(fieldInfo[2]) :: BasePart?
		if w then
			local px, pz = w.Position.X, w.Position.Z
			table.insert(spots, { px, pz - 8, 0.66, 2.9 })
			table.insert(spots, { px, pz + 10, 0.70, 3.4 })
		end
	end

	for idx, sp in ipairs(spots) do
		local m = tpl:Clone()
		m.Name = "TutorialPrayerShadow_" .. idx
		m:SetAttribute("GhostName", tplName)
		m:SetAttribute("GhostClip", clipName)
		CollectionService:AddTag(m, "RiggedGhost")
		if sc and sc ~= 1 then
			m:ScaleTo(sc)
		end
		local x = sp[1] + (math.random() - 0.5) * 4
		local z = sp[2] + (math.random() - 0.5) * 4
		local faint = sp[3]
		local fadeSec = sp[4] or 2.6
		local ghostParts: { BasePart } = {}
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanTouch = false
				d.CanQuery = false
				d.CastShadow = false
				d.Transparency = 1
				if d.Name ~= "RootPart" then
					d.Color = SHADOW_TINT
					local sa = d:FindFirstChildOfClass("SurfaceAppearance")
					if sa then
						pcall(function()
							(sa :: any).Color = SHADOW_TINT
						end)
					end
					d:SetAttribute("VeilProp", "Transparency")
					d:SetAttribute("VeilHide", 1)
					d:SetAttribute("VeilShow", faint)
					d:SetAttribute("VeilFade", fadeSec)
					d:SetAttribute("VeilSimpleFade", true)
					table.insert(ghostParts, d)
				end
			elseif d:IsA("Script") or d:IsA("LocalScript") then
				d:Destroy()
			end
		end

		local gy = math.max(groundYAt(x, z, 0.4), 0.38)
		local lookTarget = Vector3.new(centerX, gy, centerZ)
		m.Parent = Workspace
		local cf = CFrame.lookAt(Vector3.new(x, gy, z), lookTarget)
		m:PivotTo(cf)
		local boxCF, boxSize = m:GetBoundingBox()
		local bottomY = boxCF.Position.Y - boxSize.Y / 2
		m:PivotTo(cf + Vector3.new(0, gy - bottomY + 0.1, 0))
		for _, d in ipairs(ghostParts) do
			CollectionService:AddTag(d, "GhostOnly")
		end
		table.insert(tutorialShadows, m)
	end
end

-- ขั้นตอน (ทำครั้งเดียวต่อแมตที่เข้ามาเล่น): key = ข้อความที่จะแสดงในแบนเนอร์กลางบนจอ
type Step = {
	id: string,
	key: string | () -> string,
	danger: boolean?,
	trigger: () -> boolean,
	done: () -> boolean,
	cancelWhen: (() -> boolean)?,
	onStart: (() -> ())?,
	onTick: (() -> ())?,
	onEnd: (() -> ())?,
	targets: () -> { Instance },
	hold: number?,
}
local powerOff = function(): boolean
	return ReplicatedStorage:GetAttribute("PowerOn") == false
end
local shopOpen = function(): boolean
	return remotes:GetAttribute("ShopOpen") == true
end
local customerAtPump = function(): boolean
	return remotes:GetAttribute("CustomerAtPump") == true
end
local sightOpen = function(): boolean
	return player:GetAttribute("PrayerSightOpen") == true
end
local function canState(): string
	local can = findTool("FuelCan")
	if not can then
		return "none"
	end
	return if can:GetAttribute("Full") == true then "full" else "empty"
end

local STEPS: { Step } = {
	{
		id = "shop",
		key = "Banner_OpenShop",
		trigger = function()
			return not shopOpen()
		end,
		done = shopOpen,
		targets = function()
			return { interactive("RejectRope") }
		end,
	},
	{
		-- ทันทีที่เปิดแผงร้าน: ลองกด [G] เปิดตาทิพย์ -> เงาดำตาขาวโผล่หน้าร้าน -> กด [G] เลิกสวด (หรือครบ 6 วิ) เงาหายไป!
		id = "pray",
		key = function()
			return if tutorialShadowSeenAt then "Banner_PraySeen" else "Banner_PrayFirst"
		end,
		trigger = function()
			return shopOpen() and not customerAtPump()
		end,
		onStart = function()
			spawnTutorialShadow()
		end,
		onTick = function()
			if sightOpen() and not tutorialShadowSeenAt then
				tutorialShadowSeenAt = os.clock()
				if not tutorialWhisperPlayed then
					tutorialWhisperPlayed = true
					local first = tutorialShadows[3] or tutorialShadows[1]
					local root = first and (first:FindFirstChild("RootPart") :: BasePart? or first:FindFirstChildWhichIsA("BasePart", true))
					if root then
						local snd = SoundBank.CreateSound("Ghost_Tani", root, 65)
						if snd then
							snd.Volume = 0.35
							snd:Play()
							task.delay(3.5, function()
								if snd.Parent then
									snd:Destroy()
								end
							end)
						end
					end
				end
			end
		end,
		done = function()
			if not tutorialShadowSeenAt then
				return false
			end
			local elapsed = os.clock() - tutorialShadowSeenAt
			-- เห็นเงาแล้วอย่างน้อย 1.5 วิ + กดปิดตาทิพย์ (เห็นเงาหายวับกับตา!) หรือเปิดดูครบ 8.5 วิ
			return (elapsed >= 1.5 and not sightOpen()) or elapsed >= 8.5
		end,
		onEnd = function()
			destroyTutorialShadow(true)
			tutorialShadowSeenAt = nil
		end,
		targets = function()
			return {}
		end,
	},
	{
		id = "offer",
		key = "Tut_Offer",
		trigger = function()
			if not shopOpen() then
				return false
			end
			local left = remotes:GetAttribute("OfferingLeft")
			local prepping = type(remotes:GetAttribute("PrepLeft")) == "number" and remotes:GetAttribute("PrepOffered") ~= true
			return prepping or (type(left) == "number" and left <= 60)
		end,
		done = function()
			local left = remotes:GetAttribute("OfferingLeft")
			local total = remotes:GetAttribute("OfferingTotal") or 150
			return remotes:GetAttribute("PrepOffered") == true or (type(left) == "number" and left > total - 10)
		end,
		targets = function()
			return {}
		end,
	},
	{
		-- เปิดตาทิพย์เจอผีลูกค้าตัวแรกในแมตนี้: เตือนชัดๆ ห้ามเติม + ไฮไลต์เชือกปิดแผงร้านสีแดง!
		id = "ghost",
		key = "Banner_GhostReject",
		danger = true,
		trigger = function()
			return customerAtPump() and remotes:GetAttribute("IsAnomaly") == true and sightOpen()
		end,
		done = function()
			return remotes:GetAttribute("ShutterOpen") == false or not customerAtPump()
		end,
		targets = function()
			return { interactive("RejectRope") }
		end,
	},
	{
		-- ตู้น้ำมันหมดครั้งแรกในแมตนี้: หยิบแกลลอน -> ตักที่ถัง -> เทใส่ตู้
		id = "fuel",
		key = function()
			local st = canState()
			return if st == "none" then "Tut_TakeCan" elseif st == "empty" then "Tut_FillCan" else "Tut_Pour"
		end,
		trigger = function()
			return shopOpen() and needsFuel()
		end,
		done = function()
			return not needsFuel()
		end,
		targets = function()
			return {}
		end,
	},
	{
		-- ไฟดับครั้งแรกในแมตนี้: เปิดไฟฉายก่อน
		id = "flash",
		key = "Tut_Flashlight",
		trigger = powerOff,
		done = function()
			local c = player.Character
			return c ~= nil and c:FindFirstChild("FrogFlashlight") ~= nil
		end,
		cancelWhen = function()
			return not powerOff()
		end,
		targets = function()
			return {}
		end,
	},
	{
		-- ไฟดับครั้งแรกในแมตนี้: ไปสตาร์ทเครื่องปั่นไฟข้างร้าน
		id = "gen",
		key = "Tut_Generator",
		trigger = function()
			return shopOpen() and powerOff()
		end,
		done = function()
			return not powerOff()
		end,
		targets = function()
			return {}
		end,
	},
}

-- ---------------------------------------------------------------- UI (มีเฉพาะแบนเนอร์กลางบนจอ ไม่มีแผงซ้ายบน)
local gui = Instance.new("ScreenGui")
gui.Name = "Tutorial"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.AutoLocalize = false
gui.DisplayOrder = 4
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local IS_TOUCH = (LanguageModule :: any).TouchMode == true

-- แบนเนอร์เดียวกลางบนจอ
local banner = Instance.new("Frame")
banner.Name = "ActionBanner"
banner.AnchorPoint = Vector2.new(0.5, 0)
banner.Position = UDim2.new(0.5, 0, 0, 18)
banner.Size = UDim2.fromOffset(0, 0)
banner.AutomaticSize = Enum.AutomaticSize.XY
banner.BackgroundColor3 = C.Ink
banner.BackgroundTransparency = 0.14
banner.BorderSizePixel = 0
banner.Visible = false
banner.Parent = gui
Instance.new("UICorner", banner).CornerRadius = UDim.new(0, 6)
local bannerStroke = Instance.new("UIStroke", banner)
bannerStroke.Color = C.Gold
bannerStroke.Thickness = 1.8
bannerStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
local bPad = Instance.new("UIPadding", banner)
bPad.PaddingTop, bPad.PaddingBottom = UDim.new(0, 8), UDim.new(0, 8)
bPad.PaddingLeft, bPad.PaddingRight = UDim.new(0, 18), UDim.new(0, 18)
local bannerText = Instance.new("TextLabel")
bannerText.Name = "Text"
bannerText.BackgroundTransparency = 1
bannerText.Size = UDim2.fromOffset(0, 0)
bannerText.AutomaticSize = Enum.AutomaticSize.XY
bannerText.FontFace = FONT
bannerText.TextSize = if IS_TOUCH then 15 else 17
bannerText.TextColor3 = C.Cream
bannerText.TextWrapped = true
bannerText.Parent = banner
local bannerMax = Instance.new("UISizeConstraint", bannerText)
bannerMax.MaxSize = Vector2.new(580, 120)

-- หน้ากติกา 4 ข้อ (เปิดได้ด้วย [F1] เฉยๆ ไม่มีปุ่มรกจอ)
local function modalLabel(parent: Instance, order: number, size: number, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.LayoutOrder = order
	l.BackgroundTransparency = 1
	l.Size = UDim2.new(1, 0, 0, 0)
	l.AutomaticSize = Enum.AutomaticSize.Y
	l.FontFace = FONT
	l.TextSize = size
	l.TextWrapped = true
	l.TextColor3 = color
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.ZIndex = 12
	l.Parent = parent
	return l
end

local guideModal = Instance.new("Frame")
guideModal.Name = "GuideModal"
guideModal.Size = UDim2.fromScale(1, 1)
guideModal.BackgroundColor3 = Color3.new(0, 0, 0)
guideModal.BackgroundTransparency = 0.45
guideModal.BorderSizePixel = 0
guideModal.Visible = false
guideModal.ZIndex = 10
guideModal.Parent = gui

local guideCard = Instance.new("Frame")
guideCard.Name = "GuideCard"
guideCard.AnchorPoint = Vector2.new(0.5, 0.5)
guideCard.Position = UDim2.fromScale(0.5, 0.5)
guideCard.Size = UDim2.fromOffset(520, 0)
guideCard.AutomaticSize = Enum.AutomaticSize.Y
guideCard.BackgroundColor3 = C.Ink
guideCard.BackgroundTransparency = 0.04
guideCard.BorderSizePixel = 0
guideCard.ZIndex = 11
guideCard.Parent = guideModal
Instance.new("UICorner", guideCard).CornerRadius = UDim.new(0, 6)
local gStroke = Instance.new("UIStroke", guideCard)
gStroke.Color = C.Gold
gStroke.Thickness = 1.5
local gPad = Instance.new("UIPadding", guideCard)
gPad.PaddingTop, gPad.PaddingBottom = UDim.new(0, 16), UDim.new(0, 16)
gPad.PaddingLeft, gPad.PaddingRight = UDim.new(0, 20), UDim.new(0, 20)
local gList = Instance.new("UIListLayout", guideCard)
gList.Padding = UDim.new(0, 10)
gList.SortOrder = Enum.SortOrder.LayoutOrder

local guideTitle = modalLabel(guideCard, 1, 20, C.Gold)
guideTitle.TextXAlignment = Enum.TextXAlignment.Center
local gLine = Instance.new("Frame")
gLine.LayoutOrder = 2
gLine.Size = UDim2.new(1, 0, 0, 1)
gLine.BackgroundColor3 = C.Line
gLine.BorderSizePixel = 0
gLine.ZIndex = 12
gLine.Parent = guideCard

local guideRules: { TextLabel } = {}
for idx = 1, 4 do
	table.insert(guideRules, modalLabel(guideCard, 2 + idx, 15, C.Cream))
end

local guideClose = Instance.new("TextButton")
guideClose.Name = "CloseGuide"
guideClose.LayoutOrder = 10
guideClose.Size = UDim2.new(1, 0, 0, 36)
guideClose.BackgroundColor3 = C.Well
guideClose.BorderSizePixel = 0
guideClose.AutoButtonColor = false
guideClose.FontFace = FONT
guideClose.TextSize = 16
guideClose.TextColor3 = C.Gold
guideClose.ZIndex = 12
guideClose.Parent = guideCard
Instance.new("UICorner", guideClose).CornerRadius = UDim.new(0, 4)
local gcStroke = Instance.new("UIStroke", guideClose)
gcStroke.Color = C.Gold
gcStroke.Transparency = 0.25
gcStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border

local function refreshGuideText()
	guideTitle.Text = ui("GuideTitle")
	for idx = 1, 4 do
		guideRules[idx].Text = ui("GuideRule" .. idx)
	end
	guideClose.Text = ui("GuideClose")
end

require(Shared:WaitForChild("UiFit")).Attach(gui)

-- กรอบเรืองแสงที่ของ (เปิดร้าน / เครื่องปั่นไฟ / น้ำมัน / ถวายขนม มาจาก client/TaskGlow แล้ว)
local highlights: { Highlight } = {}
local function clearHighlights()
	for _, h in ipairs(highlights) do
		h:Destroy()
	end
	table.clear(highlights)
end
local TASKGLOW_STEPS = { shop = true, gen = true, fuel = true, offer = true }
local function highlight(targets: { Instance? }, stepId: string?, danger: boolean?)
	clearHighlights()
	if stepId and TASKGLOW_STEPS[stepId] then
		return
	end
	local col = if danger then C.Blood else C.Gold
	for _, t in ipairs(targets) do
		if t then
			local h = Instance.new("Highlight")
			h.Name = "TutorialHighlight"
			h.Adornee = t
			h.FillColor = col
			h.FillTransparency = 0.82
			h.OutlineColor = col
			h.OutlineTransparency = 0.05
			h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			h.Parent = gui
			table.insert(highlights, h)
			TweenService:Create(h, TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { OutlineTransparency = 0.65, FillTransparency = 0.94 }):Play()
		end
	end
end

-- จำเฉพาะในแมตนี้เท่านั้น (ไม่แยกผู้เล่นครั้งที่ 1 / ครั้งที่ 2 ข้ามแมต)
local seen: { [string]: boolean } = {}
local current = 0
local hidden = false
local running = false
local doneFlash = false

local function refresh()
	refreshGuideText()
	local left = remotes:GetAttribute("PrepLeft")
	local st = STEPS[current]
	local teachingNow = running and current > 0 and st ~= nil
	local prepping = type(left) == "number" and not teachingNow
	local cutscene = ReplicatedStorage:GetAttribute("CutsceneRunning") == true
	local gameOver = remotes:GetAttribute("GameOver") == true

	if cutscene or gameOver then
		guideModal.Visible = false
	end

	local showBanner = false
	if not cutscene and not gameOver and not hidden and not guideModal.Visible then
		if teachingNow and st then
			local k = if type(st.key) == "function" then st.key() else st.key
			bannerText.Text = ui(k)
			bannerStroke.Color = if doneFlash then C.Done elseif st.danger then C.Blood else C.Gold
			bannerText.TextColor3 = if st.danger then Color3.fromRGB(255, 220, 215) else C.Cream
			showBanner = true
		elseif prepping and type(left) == "number" then
			bannerText.Text = string.format("%s  %d:%02d", ui("PrepTitle"), left // 60, left % 60)
			bannerStroke.Color = if left <= 5 then C.Ember else C.Line
			bannerText.TextColor3 = if left <= 5 then C.Ember else C.Gold
			showBanner = true
		end
	end

	banner.Visible = showBanner
	gui.Enabled = showBanner or guideModal.Visible or #highlights > 0
	for _, h in ipairs(highlights) do
		h.Enabled = teachingNow and not hidden and not cutscene
	end
end

-- สอน 1 เรื่องจนทำเสร็จ (หรือครบเวลา hold) คืน false = จบคืนระหว่างสอน
local function teach(i: number, s: Step): boolean
	running = true
	current = i
	doneFlash = false
	if s.onStart then
		local ok, err = pcall(s.onStart)
		if not ok then
			warn("[Tutorial] onStart error:", err)
		end
	end
	local lastKey = nil
	highlight(s.targets(), s.id, s.danger)
	refresh()
	local t0 = os.clock()
	local cancelled = false
	while true do
		if s.onTick then
			pcall(s.onTick)
		end
		local k = if type(s.key) == "function" then s.key() else s.key
		if k ~= lastKey then
			lastKey = k
			highlight(s.targets(), s.id, s.danger)
		end
		refresh()
		if s.hold and os.clock() - t0 >= s.hold then
			break
		end
		if not s.hold and s.done() then
			break
		end
		if s.cancelWhen and s.cancelWhen() then
			cancelled = true
			break
		end
		if player:GetAttribute("ShowTutorial") == false then
			if s.onEnd then
				pcall(s.onEnd)
			end
			clearHighlights()
			running = false
			current = 0
			refresh()
			return true
		end
		if remotes:GetAttribute("GameOver") == true then
			if s.onEnd then
				pcall(s.onEnd)
			end
			clearHighlights()
			running = false
			current = 0
			refresh()
			return false
		end
		task.wait(0.2)
	end
	if s.onEnd then
		pcall(s.onEnd)
	end
	if cancelled then
		clearHighlights()
		running = false
		current = 0
		refresh()
		return true
	end
	seen[s.id] = true
	doneFlash = true
	refresh()
	task.wait(0.45)
	doneFlash = false
	clearHighlights()
	running = false
	current = 0
	refresh()
	return true
end

local watching = false
local function run()
	if watching then
		return
	end
	watching = true
	while remotes:GetAttribute("GameOver") ~= true do
		local allSeen = true
		for i, st in ipairs(STEPS) do
			if not seen[st.id] then
				allSeen = false
				local cutscene = ReplicatedStorage:GetAttribute("CutsceneRunning") == true
				local enabled = player:GetAttribute("ShowTutorial") ~= false
				if enabled and not cutscene and st.trigger() and (st.hold or not st.done()) then
					if not teach(i, st) then
						watching = false
						return
					end
					break
				end
			end
		end
		if allSeen then
			break
		end
		task.wait(0.35)
	end
	watching = false
end

remotes:GetAttributeChangedSignal("PrepLeft"):Connect(refresh)
remotes:GetAttributeChangedSignal("PrepOffered"):Connect(refresh)
remotes:GetAttributeChangedSignal("PetrolLevel"):Connect(refresh)
remotes:GetAttributeChangedSignal("DieselLevel"):Connect(refresh)
remotes:GetAttributeChangedSignal("ShopOpen"):Connect(refresh)
remotes:GetAttributeChangedSignal("GameOver"):Connect(refresh)
ReplicatedStorage:GetAttributeChangedSignal("PowerOn"):Connect(refresh)
ReplicatedStorage:GetAttributeChangedSignal("CutsceneRunning"):Connect(refresh)
player:GetAttributeChangedSignal("PrayerSightOpen"):Connect(refresh)

guideClose.Activated:Connect(function()
	guideModal.Visible = false
	refresh()
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.F1 then
		local cutscene = ReplicatedStorage:GetAttribute("CutsceneRunning") == true
		local gameOver = remotes:GetAttribute("GameOver") == true
		if not cutscene and not gameOver then
			guideModal.Visible = not guideModal.Visible
			refresh()
		end
	elseif input.KeyCode == Enum.KeyCode.Escape and guideModal.Visible then
		guideModal.Visible = false
		refresh()
	elseif input.KeyCode == Enum.KeyCode.H and (running or type(remotes:GetAttribute("PrepLeft")) == "number") then
		hidden = not hidden
		refresh()
	end
end)
player:GetAttributeChangedSignal("ShowTutorial"):Connect(refresh)
player:GetAttributeChangedSignal("Lang"):Connect(refresh)

local cutscene = remotes:WaitForChild("Cutscene") :: RemoteEvent
local started = false
local function begin()
	if started then
		return
	end
	started = true
	task.delay(0.8, run)
end
cutscene.OnClientEvent:Connect(function(kind: string, a: any)
	if kind == "end" and a == "intro" then
		begin()
	elseif kind == "nocutscene" then
		begin()
	end
end)
remotes:GetAttributeChangedSignal("ShopOpen"):Connect(function()
	if remotes:GetAttribute("ShopOpen") == true then
		begin()
	end
end)
remotes:GetAttributeChangedSignal("GameOver"):Connect(function()
	if remotes:GetAttribute("GameOver") == false and started then
		task.delay(0.8, run)
	end
end)
refresh()
