--!nonstrict
-- CutsceneController.client.luau
-- ฝั่ง Client ของคัทซีนเปิดคืน / จบคืน (ตัวละครขยับจริงฝั่ง Server ใน server/Cutscene.luau)
--   กล้อง (ตามคำสั่ง "cam" จาก Server), แถบดำบน-ล่าง, ซับไตเติล + เสียงพากย์, จอดำ, แสงเย็นใกล้ค่ำ / เช้ามืด
--   ข้ามได้: Enter / ปุ่ม B (จอย) / แตะปุ่ม "ข้าม" -> ส่ง "skip" ไป Server แล้วคืนกล้องทันที
--   จบคืนแบบชนะ: หลังคัทซีน (หรือข้าม) ขึ้นหน้าสรุปผล: ใครเติมไปเท่าไหร่ เจอผีกี่ตัว ได้ค่าเฝ้าร้านกี่บาท
local ContentProvider = game:GetService("ContentProvider")
local ContextActionService = game:GetService("ContextActionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local LanguageModule = require(Shared:WaitForChild("LanguageModule"))
local SoundBank = require(Shared:WaitForChild("SoundBank"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local remote = remotes:WaitForChild("Cutscene") :: RemoteEvent
local summaryRemote = remotes:WaitForChild("Summary") :: RemoteEvent
local deathChoice = remotes:WaitForChild("DeathChoice") :: RemoteEvent

local function lang(): string
	return LanguageModule.Normalize(player:GetAttribute("Lang") :: string?)
end
local function ui(key: string, vars: { [string]: any }?): string
	local s = LanguageModule.GetUI(key, lang())
	if vars then
		s = string.gsub(s, "{(%w+)}", function(k)
			return if vars[k] ~= nil then tostring(vars[k]) else nil
		end)
	end
	return s
end

local C = {
	Ink = Color3.fromRGB(8, 7, 6),
	Panel = Color3.fromRGB(20, 18, 15),
	Line = Color3.fromRGB(90, 80, 62),
	Cream = Color3.fromRGB(236, 228, 208),
	Dim = Color3.fromRGB(196, 188, 168),
	Ember = Color3.fromRGB(230, 120, 50),
	Gold = Color3.fromRGB(226, 186, 110),
	Blood = Color3.fromRGB(150, 18, 16),
}
local FONT = Font.fromEnum(Enum.Font.SpecialElite)

-- ---------------------------------------------------------------- UI
local gui = Instance.new("ScreenGui")
gui.Name = "Cutscene"
gui.IgnoreGuiInset = true
gui.ScreenInsets = Enum.ScreenInsets.None -- เต็มจอจริงถึงขอบ (มือถือมีติ่ง/ขอบโค้ง: ค่าเริ่มต้นถูกบีบไว้ใน safe area เหลือแถบเกินขอบ)
gui.ResetOnSpawn = false
gui.AutoLocalize = false
gui.DisplayOrder = 60
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")
require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UiFit")).Attach(gui) -- คอมจอใหญ่ขยาย / จอเตี้ยย่อ (shared/UiFit)

local function bar(top: boolean): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3 = Color3.new(0, 0, 0)
	f.BorderSizePixel = 0
	f.AnchorPoint = Vector2.new(0, if top then 1 else 0)
	f.Position = UDim2.fromScale(0, if top then 0 else 1)
	f.Size = UDim2.fromScale(1, 0.12)
	f.Parent = gui
	return f
end
local barTop = bar(true)
local barBottom = bar(false)

local fade = Instance.new("Frame")
fade.Name = "Fade"
fade.BackgroundColor3 = Color3.new(0, 0, 0)
fade.BackgroundTransparency = 1
fade.BorderSizePixel = 0
fade.Size = UDim2.fromScale(1, 1)
fade.ZIndex = 5
fade.Parent = gui

-- ซับคัทซีน: ตัวหนังสือใหญ่ขึ้น (จอเล็กอ่านยาก) มือถือใหญ่สุด
local IS_TOUCH = (require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LanguageModule")) :: any).TouchMode == true
local SUB_SPEAKER = if IS_TOUCH then 21 else 22 -- คอม: ใหญ่ขึ้น (ผู้ใช้ 2026-11-06 ซับบนคอมเล็กไป)
local SUB_LINE = if IS_TOUCH then 27 else 30
local subtitle = Instance.new("Frame")
subtitle.AnchorPoint = Vector2.new(0.5, 1)
subtitle.Position = UDim2.new(0.5, 0, 0.86, -10)
subtitle.Size = UDim2.new(if IS_TOUCH then 0.86 else 0.74, 0, 0, if IS_TOUCH then 86 else 100)
subtitle.BackgroundTransparency = 1
subtitle.Visible = false
subtitle.ZIndex = 3
subtitle.Parent = gui
local speakerLbl = Instance.new("TextLabel")
speakerLbl.BackgroundTransparency = 1
speakerLbl.Size = UDim2.new(1, 0, 0, SUB_SPEAKER + 4)
speakerLbl.FontFace = FONT
speakerLbl.TextSize = SUB_SPEAKER
speakerLbl.TextColor3 = C.Gold
speakerLbl.ZIndex = 3
speakerLbl.Parent = subtitle
local lineLbl = Instance.new("TextLabel")
lineLbl.BackgroundTransparency = 1
lineLbl.Position = UDim2.fromOffset(0, SUB_SPEAKER + 6)
lineLbl.Size = UDim2.new(1, 0, 1, -(SUB_SPEAKER + 6))
lineLbl.FontFace = FONT
lineLbl.TextSize = SUB_LINE
lineLbl.TextWrapped = true
lineLbl.TextColor3 = C.Cream
lineLbl.ZIndex = 3
lineLbl.Parent = subtitle
for _, l in ipairs({ speakerLbl, lineLbl }) do
	local s = Instance.new("UIStroke")
	s.Thickness = 1.5
	s.Transparency = 0.2
	s.Parent = l
end

-- ปุ่มข้าม (Modal = ปล่อยเมาส์ออกมากดได้แม้กล้องล็อกมุมมองบุคคลที่ 1)
--   อยู่ในกรอบ safe area (shared/SafeArea): จอพื้นหลังเต็มขอบ แต่ปุ่มไม่ชิดขอบโค้ง/ติ่งจอมือถือ
local safeFrame = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SafeArea")).Frame(gui)
local skipBtn = Instance.new("TextButton")
skipBtn.AnchorPoint = Vector2.new(1, 1)
skipBtn.Position = UDim2.new(1, -16, 1, -10)
skipBtn.Size = UDim2.fromOffset(0, 30)
skipBtn.AutomaticSize = Enum.AutomaticSize.X
skipBtn.BackgroundColor3 = C.Panel
skipBtn.BackgroundTransparency = 0.25
skipBtn.TextColor3 = C.Cream
skipBtn.FontFace = FONT
skipBtn.TextSize = 15
skipBtn.Modal = true
skipBtn.AutoButtonColor = true
skipBtn.ZIndex = 6
skipBtn.Parent = safeFrame
Instance.new("UICorner", skipBtn).CornerRadius = UDim.new(0, 3)
local skipPad = Instance.new("UIPadding", skipBtn)
skipPad.PaddingLeft, skipPad.PaddingRight = UDim.new(0, 12), UDim.new(0, 12)
local skipStroke = Instance.new("UIStroke", skipBtn)
skipStroke.Color = C.Line
skipStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
local skipHint = Instance.new("TextLabel")
skipHint.AnchorPoint = Vector2.new(1, 1)
skipHint.Position = UDim2.new(1, -16, 1, -44)
skipHint.Size = UDim2.fromOffset(300, 16)
skipHint.BackgroundTransparency = 1
skipHint.TextXAlignment = Enum.TextXAlignment.Right
skipHint.FontFace = FONT
skipHint.TextSize = 12
skipHint.TextColor3 = C.Dim
skipHint.ZIndex = 6
skipHint.Parent = safeFrame

-- ---------------------------------------------------------------- แสง: เย็นใกล้ค่ำ / เช้ามืด (เฉพาะเครื่องตัวเอง แล้วคืนค่ากลางคืน)
local function atmo(): Atmosphere?
	return Lighting:FindFirstChildOfClass("Atmosphere")
end
local function grade(): ColorCorrectionEffect?
	local g = Lighting:FindFirstChild("ColdNightGrade")
	return if g and g:IsA("ColorCorrectionEffect") then g else nil
end
local LIGHT_PROPS = { "ClockTime", "Brightness", "Ambient", "OutdoorAmbient", "ExposureCompensation" }
local ATMO_PROPS = { "Density", "Color", "Decay", "Haze", "Glare", "Offset" }
local GRADE_PROPS = { "TintColor", "Saturation", "Brightness", "Contrast" }

local PRESETS = {
	dusk = {
		light = { ClockTime = 17.7, Brightness = 2.4, Ambient = Color3.fromRGB(100, 78, 70), OutdoorAmbient = Color3.fromRGB(160, 120, 98), ExposureCompensation = 0.25 },
		atmo = { Density = 0.32, Color = Color3.fromRGB(235, 165, 120), Decay = Color3.fromRGB(150, 92, 100), Haze = 1.8, Glare = 0.7, Offset = 0.18 },
		grade = { TintColor = Color3.fromRGB(255, 226, 200), Saturation = 0.08, Brightness = 0.02, Contrast = 0.08 },
	},
	dawn = {
		light = { ClockTime = 6.35, Brightness = 2.0, Ambient = Color3.fromRGB(88, 90, 108), OutdoorAmbient = Color3.fromRGB(150, 142, 158), ExposureCompensation = 0.15 },
		atmo = { Density = 0.36, Color = Color3.fromRGB(210, 190, 205), Decay = Color3.fromRGB(170, 125, 115), Haze = 2.2, Glare = 0.55, Offset = 0.12 },
		grade = { TintColor = Color3.fromRGB(248, 236, 238), Saturation = -0.02, Brightness = 0.01, Contrast = 0.06 },
	},
	-- ฉากจบที่ 5 (เสียงเรียกจากพงไพร): เช้าตรู่หมอกลงจัด เย็นซีด หม่นเงียบ (ไฟฉายในหญ้ายังเห็นแสงชัด)
	beastDawn = {
		light = { ClockTime = 5.95, Brightness = 1.15, Ambient = Color3.fromRGB(58, 64, 76), OutdoorAmbient = Color3.fromRGB(96, 102, 118), ExposureCompensation = -0.15 },
		atmo = { Density = 0.46, Color = Color3.fromRGB(132, 142, 158), Decay = Color3.fromRGB(84, 88, 98), Haze = 2.8, Glare = 0.2, Offset = 0.08 },
		grade = { TintColor = Color3.fromRGB(214, 222, 232), Saturation = -0.24, Brightness = -0.02, Contrast = 0.12 },
	},
	-- ฉากจบลับ (กะดึกตลอดกาล): เช้าหม่นหมอกจัด ฟ้าไม่ยอมสว่าง
	secretDawn = {
		light = { ClockTime = 5.45, Brightness = 0.55, Ambient = Color3.fromRGB(38, 42, 52), OutdoorAmbient = Color3.fromRGB(58, 62, 74), ExposureCompensation = -0.35 },
		atmo = { Density = 0.52, Color = Color3.fromRGB(78, 84, 96), Decay = Color3.fromRGB(40, 44, 54), Haze = 3.2, Glare = 0, Offset = 0.05 },
		grade = { TintColor = Color3.fromRGB(185, 195, 212), Saturation = -0.35, Brightness = -0.04, Contrast = 0.14 },
	},
	-- ฉากจบคืนวันพระ 7: เช้าอบอุ่นสีทอง แดดเพิ่งโผล่พ้นทุ่ง หมอกบางๆ (พระบิณฑบาต)
	wpAlms = {
		light = { ClockTime = 6.55, Brightness = 2.1, Ambient = Color3.fromRGB(104, 90, 80), OutdoorAmbient = Color3.fromRGB(176, 150, 122), ExposureCompensation = -0.05 },
		atmo = { Density = 0.34, Color = Color3.fromRGB(240, 200, 150), Decay = Color3.fromRGB(196, 140, 96), Haze = 2.0, Glare = 1.1, Offset = 0.14 },
		grade = { TintColor = Color3.fromRGB(255, 232, 205), Saturation = 0.1, Brightness = 0.03, Contrast = 0.06 },
	},
	-- ฉากจบคืนวันพระ 8: เช้าใสแดดจ้า ฟ้าเปิด (หลวงตา)
	wpShaman = {
		light = { ClockTime = 6.9, Brightness = 2.2, Ambient = Color3.fromRGB(96, 94, 90), OutdoorAmbient = Color3.fromRGB(160, 154, 142), ExposureCompensation = -0.1 },
		atmo = { Density = 0.26, Color = Color3.fromRGB(232, 214, 188), Decay = Color3.fromRGB(180, 150, 120), Haze = 1.4, Glare = 0.9, Offset = 0.18 },
		grade = { TintColor = Color3.fromRGB(255, 240, 220), Saturation = 0.12, Brightness = 0.04, Contrast = 0.1 },
	},
	-- ฉากจบคืนวันพระ 9: ยังมืดก่อนสาง (ผีโพงคลานผ่าน) ฟ้าน้ำเงินเข้ม เห็นแค่แสงเขียวจากจมูก
	wpNight = {
		light = { ClockTime = 4.6, Brightness = 0.2, Ambient = Color3.fromRGB(18, 22, 32), OutdoorAmbient = Color3.fromRGB(30, 36, 52), ExposureCompensation = -0.2 },
		atmo = { Density = 0.5, Color = Color3.fromRGB(28, 34, 48), Decay = Color3.fromRGB(14, 18, 28), Haze = 3.0, Glare = 0, Offset = 0.04 },
		grade = { TintColor = Color3.fromRGB(176, 196, 226), Saturation = -0.3, Brightness = -0.03, Contrast = 0.16 },
	},
	-- ฉากจบคืนวันพระ 10 (แพ้): เช้าหม่นเทาเย็น หมอกลงจัด
	takenDawn = {
		light = { ClockTime = 6.1, Brightness = 1.0, Ambient = Color3.fromRGB(62, 64, 72), OutdoorAmbient = Color3.fromRGB(104, 106, 116), ExposureCompensation = -0.1 },
		atmo = { Density = 0.5, Color = Color3.fromRGB(150, 150, 158), Decay = Color3.fromRGB(96, 96, 104), Haze = 3.0, Glare = 0.1, Offset = 0.06 },
		grade = { TintColor = Color3.fromRGB(218, 220, 228), Saturation = -0.32, Brightness = -0.02, Contrast = 0.12 },
	},
	-- ฉากจบลับจังหวะไฟดับ: มืดสนิทก่อนคอพี่ชายหมุน 180°
	secretNight = {
		light = { ClockTime = 0, Brightness = 0.08, Ambient = Color3.fromRGB(10, 12, 18), OutdoorAmbient = Color3.fromRGB(14, 16, 24), ExposureCompensation = -0.55 },
		atmo = { Density = 0.65, Color = Color3.fromRGB(12, 14, 20), Decay = Color3.fromRGB(8, 10, 16), Haze = 4.0, Glare = 0, Offset = 0 },
		grade = { TintColor = Color3.fromRGB(170, 182, 205), Saturation = -0.45, Brightness = -0.06, Contrast = 0.2 },
	},
}

local saved: { [string]: any }? = nil
local function snapshot()
	if saved then
		-- จำแสงกลางคืนไว้แล้ว (ฟ้าสาง dawnbreak ก่อนคัทซีนจบ): ยังต้องตั้งธงคัทซีน
		Lighting:SetAttribute("Cutscene", true)
		return
	end
	local s = { light = {}, atmo = {}, grade = {} }
	for _, k in ipairs(LIGHT_PROPS) do
		s.light[k] = (Lighting :: any)[k]
	end
	local a = atmo()
	if a then
		for _, k in ipairs(ATMO_PROPS) do
			s.atmo[k] = (a :: any)[k]
		end
	end
	local g = grade()
	if g then
		for _, k in ipairs(GRADE_PROPS) do
			s.grade[k] = (g :: any)[k]
		end
	end
	saved = s
	Lighting:SetAttribute("Cutscene", true) -- AmbienceController หยุดหมอกลอยระหว่างคัทซีน
end

local function apply(preset: { [string]: any }, time: number)
	local info = TweenInfo.new(time, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	if time <= 0 then
		for k, v in pairs(preset.light) do
			(Lighting :: any)[k] = v
		end
	else
		TweenService:Create(Lighting, info, preset.light):Play()
	end
	local a = atmo()
	if a and next(preset.atmo) then
		if time <= 0 then
			for k, v in pairs(preset.atmo) do
				(a :: any)[k] = v
			end
		else
			TweenService:Create(a, info, preset.atmo):Play()
		end
	end
	local g = grade()
	if g and next(preset.grade) then
		if time <= 0 then
			for k, v in pairs(preset.grade) do
				(g :: any)[k] = v
			end
		else
			TweenService:Create(g, info, preset.grade):Play()
		end
	end
end

local function restoreNight()
	if saved then
		apply(saved, 0)
		saved = nil
	end
	Lighting:SetAttribute("Cutscene", nil)
	Lighting:SetAttribute("Dawn", nil)
end

-- ปุ่มกดในฉาก (E / F / G ค้าง ฯลฯ) ไม่ขึ้นระหว่างคัทซีน: ปิดทั้งระบบเฉพาะเครื่องตัวเอง
local function setPrompts(on: boolean)
	pcall(function()
		game:GetService("ProximityPromptService").Enabled = on
	end)
end

-- ---------------------------------------------------------------- กล้อง
local active: string? = nil
local cam = { mode = "fixed" } :: { [string]: any }
local camStart = 0
local smoothCF: CFrame? = nil
local hiddenGuis: { ScreenGui } = {}
-- เดินตามคำสั่ง "walkto": หันตัวไปทางที่เดินเอง (เดิมตัวหันตามทิศกล้อง/ทิศเดิม เดินเฉียงข้าง)
local walkTarget: Vector3? = nil
local walkQueue: { Vector3 } = {} -- จุดถัดไปของ "walkpath"
-- กล้องสั่น ("shake" จาก Server / ลมกรรโชก)
local shakeUntil, shakeMag, shakeLen = 0, 0, 1

local lookSmooth: Vector3? = nil
local function setCam(spec: { [string]: any })
	cam = spec
	camStart = os.clock()
	smoothCF = nil
	lookSmooth = nil
	local c = Workspace.CurrentCamera
	if c then
		c.FieldOfView = spec.fov or 60
	end
end

-- ---------------------------------------------------------------- ของบังกล้อง
-- ชิ้นตัวรถที่บังหน้าคนพูด -> จางลงเฉพาะเครื่องนี้ (LocalTransparencyModifier) แล้วค่อยๆ คืนเมื่อพ้นแนว
local OCC_ALPHA = 0.7 -- ความจางของชิ้นรถที่บัง
local occluding = {} :: { [Instance]: boolean } -- ตัวละคร/ชิ้นรถที่กำลังบังอยู่เฟรมนี้
local fadeLevel: { [Instance]: number } = {} -- ความจางปัจจุบันของแต่ละตัว (ค่อยๆ เลื่อนเข้าหาเป้า)

local function focusPoint(): Vector3?
	if cam.mode == "lookat" then
		return lookSmooth
	elseif cam.mode == "fixed" then
		return cam.look
	elseif cam.mode == "track" and cam.target and cam.target.Parent then
		return cam.target:GetPivot().Position
	end
	return nil
end

local function setLTM(m: Instance, a: number)
	if m:IsA("BasePart") or m:IsA("Decal") then
		(m :: any).LocalTransparencyModifier = a
		return
	end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") or d:IsA("Decal") then
			(d :: any).LocalTransparencyModifier = a
		end
	end
end

local occParams = RaycastParams.new()
occParams.FilterType = Enum.RaycastFilterType.Include

local function fadeOccluders(dt: number, from: Vector3, focus: Vector3?)
	table.clear(occluding)
	local vehicle = Workspace:FindFirstChild("BrotherVehicle")
	-- ช็อตตามรถ (เป้า = ตัวรถ): รถและคนบนรถคือตัวเอกของภาพ ไม่ทำให้จาง
	local subjectIsVehicle = vehicle ~= nil and cam.target == vehicle
	if focus and not subjectIsVehicle then
		local seg = focus - from
		local len2 = seg:Dot(seg)
		if len2 > 1 then
			-- (ตัวละครที่ยืนขวางกล้องไม่ทำให้จางแล้ว: ผู้ใช้ 2026-11-04 ไม่ให้มีช่วงตัวจางในคัทซีน)
			-- ตัวรถ (หลังคา/กระจก/ข้างรถ) ที่บังคนพูด: ยิงจากกล้องไปจุดมอง เฉพาะชิ้นรถ (ไม่รวมคนขับ)
			if vehicle then
				occParams.FilterDescendantsInstances = { vehicle }
				local origin = from
				for _ = 1, 12 do
					local hit = Workspace:Raycast(origin, focus - origin, occParams)
					if not hit then
						break
					end
					local drv = vehicle:FindFirstChild("DriverNPC")
					if drv and hit.Instance:IsDescendantOf(drv) then
						break
					end
					-- กล่องชนล่องหน (Collider) ไม่ต้องจาง แค่ยิงทะลุต่อ
					if hit.Instance.Transparency < 0.95 then
						occluding[hit.Instance] = true
					end
					origin = hit.Position + (focus - origin).Unit * 0.05
				end
			end
		end
	end
	-- เลื่อนความจางนุ่มๆ (เข้า 0.15 วิ ออก 0.3 วิ)
	for inst in pairs(occluding) do
		if fadeLevel[inst] == nil then
			fadeLevel[inst] = 0
		end
	end
	for inst, a in pairs(fadeLevel) do
		if not inst.Parent then
			fadeLevel[inst] = nil
			continue
		end
		local want = if occluding[inst] then OCC_ALPHA else 0
		local nxt = if want > a then math.min(want, a + dt / 0.15 * OCC_ALPHA) else math.max(want, a - dt / 0.3 * OCC_ALPHA)
		local isSelf = inst == player.Character
		-- ตัวเอง: คืนเป็น 0 (update ตั้งให้อยู่แล้ว) / คนอื่น+ชิ้นรถ: คืนค่าเดิม 0
		if nxt <= 0 then
			fadeLevel[inst] = nil
			if not isSelf then
				setLTM(inst, 0)
			end
		else
			fadeLevel[inst] = nxt
			setLTM(inst, nxt)
			occluding[inst] = true -- ตัวเองยังจางอยู่: update ไม่รีเซ็ตทับ
		end
	end
end

local function clearOccluders()
	for inst in pairs(fadeLevel) do
		if inst.Parent then
			setLTM(inst, 0)
		end
	end
	table.clear(fadeLevel)
	table.clear(occluding)
end

local function update(dt: number)
	local c = Workspace.CurrentCamera
	if not (c and active) then
		return
	end
	c.CameraType = Enum.CameraType.Scriptable
	local t = os.clock() - camStart
	local cf: CFrame? = nil
	if cam.mode == "fixed" and cam.pos and cam.look then
		-- ดันกล้องเข้าช้าๆ ให้ภาพไม่นิ่งตาย
		local dir = (cam.look - cam.pos)
		-- (push / pushMax: ช็อตใกล้หน้า/ของชิ้นเล็กตั้งให้ดันน้อย ไม่งั้นกล้องทะลุเข้าไปหลังเป้า)
		local pos = cam.pos + (if dir.Magnitude > 0 then dir.Unit else Vector3.zero) * math.min(t * (cam.push or 0.25), cam.pushMax or 2.5)
		cf = CFrame.lookAt(pos, cam.look)
	elseif cam.mode == "track" and cam.target and cam.target.Parent then
		local piv = cam.target:GetPivot()
		local yaw = CFrame.lookAt(Vector3.zero, Vector3.new(piv.LookVector.X, 0, piv.LookVector.Z))
		local base = CFrame.new(piv.Position) * yaw
		cf = CFrame.lookAt(base:PointToWorldSpace(cam.offset or Vector3.new(-8, 4, 6)), base:PointToWorldSpace(cam.look or Vector3.zero))
	elseif cam.mode == "lookat" and cam.pos then
		-- กล้องนิ่ง หันตามเป้า: เป้าเลื่อนนุ่มๆ (ถ้า target ยัง stream ไม่ถึงเครื่อง ใช้ fallbackLook แทน ไม่ปล่อยกล้องค้างที่เดิม)
		local targetPos: Vector3? = if cam.target and cam.target.Parent then cam.target:GetPivot().Position + (cam.look or Vector3.zero) else cam.fallbackLook
		if targetPos then
			lookSmooth = if lookSmooth then lookSmooth:Lerp(targetPos, math.clamp(dt * (cam.smooth or 5), 0, 1)) else targetPos
			cf = CFrame.lookAt(cam.pos, lookSmooth :: Vector3)
		end
	end
	if cf then
		if smoothCF and cam.smooth and cam.mode ~= "lookat" then
			smoothCF = smoothCF:Lerp(cf, math.clamp(dt * cam.smooth, 0, 1))
		else
			smoothCF = cf
		end
		local out = smoothCF :: CFrame
		local left = shakeUntil - os.clock()
		if left > 0 then
			local k = shakeMag * math.clamp(left / shakeLen, 0, 1)
			local n = os.clock() * 31
			out *= CFrame.new(math.noise(n, 0.3) * k * 0.35, math.noise(n, 1.7) * k * 0.35, 0)
				* CFrame.Angles(math.noise(n, 4.1) * k * 0.05, math.noise(n, 7.3) * k * 0.05, math.noise(n, 9.9) * k * 0.08)
		end
		c.CFrame = out
	end

	-- ตัวเองต้องเห็นในคัทซีน (มุมมองบุคคลที่ 1 ซ่อนตัวเองไว้) — ยกเว้นตัวที่ยืนบังกล้อง (fadeOccluders จัดการ)
	local char = player.Character
	if char and not occluding[char] then
		for _, d in ipairs(char:GetDescendants()) do
			if d:IsA("BasePart") or d:IsA("Decal") then
				(d :: any).LocalTransparencyModifier = 0
			end
		end
	end
	if cf then
		fadeOccluders(dt, c.CFrame.Position, focusPoint())
	end
end

-- เดินตามคำสั่ง "walkto" / "walkpath" เอง: Humanoid:Move ไปทางเป้าทุกเฟรม + หันตัวไปทางที่เดิน
-- (Humanoid:MoveTo + AutoRotate ใช้ไม่ได้: RotationType ของผู้เล่นค้างเป็น CameraRelative (สคริปต์แก้ไม่ได้)
--  ตัวจึงหันตามกล้องคัทซีน เดินเฉียงข้าง และการหมุนตัวเองทุกเฟรมทำให้ MoveTo หยุด)
-- walkpath: เดินผ่านทุกจุดต่อเนื่องไม่หยุดที่มุม (ถึงใกล้จุดกลางทาง = เลี้ยวไปจุดถัดไปเลย) เหมือนพี่ชายเดิน
local PASS_DIST = 1.4 -- จุดกลางทาง: เข้าใกล้เท่านี้ก็เลี้ยวต่อ
local STOP_DIST = 0.6 -- จุดสุดท้าย
RunService.PreSimulation:Connect(function(dt)
	if not walkTarget then
		return
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (active and root and hum) or root.Anchored then
		walkTarget = nil
		table.clear(walkQueue)
		if hum then
			hum:Move(Vector3.zero)
		end
		return
	end
	local flat = Vector3.new(walkTarget.X - root.Position.X, 0, walkTarget.Z - root.Position.Z)
	local lastPoint = #walkQueue == 0
	if flat.Magnitude < (if lastPoint then STOP_DIST else PASS_DIST) then
		if lastPoint then
			walkTarget = nil
			hum:Move(Vector3.zero)
			return
		end
		local nxt = table.remove(walkQueue, 1) :: Vector3
		walkTarget = nxt
		flat = Vector3.new(nxt.X - root.Position.X, 0, nxt.Z - root.Position.Z)
		if flat.Magnitude < 0.05 then
			return
		end
	end
	hum:Move(flat.Unit)
	-- หันตัวนุ่มๆ (ช้ากว่าเดิม ไม่สะบัดตอนเลี้ยวมุม)
	root.CFrame = root.CFrame:Lerp(CFrame.lookAt(root.Position, root.Position + flat), math.clamp(dt * 6, 0, 1))
end)

local function hideOtherGuis(hide: boolean)
	if hide then
		table.clear(hiddenGuis)
		for _, g in ipairs(player.PlayerGui:GetChildren()) do
			if g:IsA("ScreenGui") and g ~= gui and g.Enabled and g.Name ~= "Summary" and g.Name ~= "RuralLoadingScreen" then
				g.Enabled = false
				table.insert(hiddenGuis, g)
			end
		end
	else
		for _, g in ipairs(hiddenGuis) do
			if g.Parent then
				g.Enabled = true
			end
		end
		table.clear(hiddenGuis)
	end
end

-- ---------------------------------------------------------------- หน้าสรุปผล + การ์ดคำบรรยายฉากจบ
local summaryData: { [string]: any }? = nil
local summaryGui: ScreenGui? = nil
local epilogueGui: ScreenGui? = nil
local epilogueToken = 0
local votesLbl: TextLabel? = nil
local secretFaceLight: Instance? = nil

local ENDING_COLOR: { [string]: Color3 } = {
	Ending_Bad = Color3.fromRGB(220, 48, 40),
	Ending_Normal = Color3.fromRGB(235, 202, 138),
	Ending_True = Color3.fromRGB(248, 212, 105),
	Ending_Secret = Color3.fromRGB(205, 62, 98),
	Ending_Beast = Color3.fromRGB(235, 138, 32),
	Ending_Paranoid = Color3.fromRGB(245, 200, 75), -- ฉากจบ 6 สายฮา: เหลืองส้มอ่อน
	-- ฉากจบคืนวันพระ 7–10
	Ending_WanPhraAlms = Color3.fromRGB(240, 172, 70), -- สีจีวร/แดดเช้า
	Ending_WanPhraShaman = Color3.fromRGB(120, 205, 190), -- เขียวหยก
	Ending_WanPhraDark = Color3.fromRGB(140, 210, 120), -- เขียวจมูกผีโพง
	Ending_WanPhraTaken = Color3.fromRGB(160, 140, 200), -- ม่วงหม่น (ไม่ใช้แดงเพิ่ม)
}

local function clearSecretLight()
	if secretFaceLight then
		secretFaceLight:Destroy()
		secretFaceLight = nil
	end
end

local function closeEpilogue()
	epilogueToken += 1
	pcall(function()
		ContextActionService:UnbindAction("EpilogueContinue")
	end)
	if epilogueGui then
		epilogueGui:Destroy()
		epilogueGui = nil
	end
end

-- การ์ดคำบรรยายท้ายคัทซีนบนจอดำ: ค่อยๆ ขึ้นทีละบรรทัด แล้วคลิก/กด Enter (หรือครบเวลา) ไปหน้าสรุปผล
local function showEpilogue(endingKey: string, isNew: boolean, onDone: () -> ())
	closeEpilogue()
	epilogueToken += 1
	local my = epilogueToken
	local accent = ENDING_COLOR[endingKey] or C.Gold
	local tagText, titleText, epilogueText = LanguageModule.GetEnding(endingKey, lang())
	local numText = LanguageModule.FormatEndingNumber(endingKey, lang())

	local sg = Instance.new("ScreenGui")
	sg.Name = "EndingEpilogue"
	sg.IgnoreGuiInset = true
	sg.ScreenInsets = Enum.ScreenInsets.None
	sg.ResetOnSpawn = false
	sg.AutoLocalize = false
	sg.DisplayOrder = 75
	sg.Parent = player.PlayerGui
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UiFit")).Attach(sg)
	epilogueGui = sg

	local bg = Instance.new("TextButton")
	bg.Name = "Backdrop"
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.new(0, 0, 0)
	bg.BackgroundTransparency = 0
	bg.BorderSizePixel = 0
	bg.Text = ""
	bg.Modal = true
	bg.AutoButtonColor = false
	bg.Parent = sg

	local box = Instance.new("Frame")
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.fromScale(0.5, 0.48)
	box.Size = UDim2.new(0.84, 0, 0, 0)
	box.AutomaticSize = Enum.AutomaticSize.Y
	box.BackgroundTransparency = 1
	box.Parent = bg
	local maxBox = Instance.new("UISizeConstraint", box)
	maxBox.MaxSize = Vector2.new(760, 520)
	local bl = Instance.new("UIListLayout", box)
	bl.HorizontalAlignment = Enum.HorizontalAlignment.Center
	bl.SortOrder = Enum.SortOrder.LayoutOrder
	bl.Padding = UDim.new(0, 12)

	local ord = 0
	local function nextO(): number
		ord += 1
		return ord
	end

	local tagLbl = Instance.new("TextLabel")
	tagLbl.LayoutOrder = nextO()
	tagLbl.Size = UDim2.new(1, 0, 0, 24)
	tagLbl.BackgroundTransparency = 1
	tagLbl.FontFace = FONT
	tagLbl.TextSize = 18
	tagLbl.TextColor3 = accent
	tagLbl.TextTransparency = 1
	tagLbl.Text = if isNew then (numText .. "  ·  " .. tagText .. "  ·  " .. ui("EndingNewBadge")) else (numText .. "  ·  " .. tagText)
	tagLbl.Parent = box

	local titleLbl = Instance.new("TextLabel")
	titleLbl.LayoutOrder = nextO()
	titleLbl.Size = UDim2.new(1, 0, 0, 48)
	titleLbl.BackgroundTransparency = 1
	titleLbl.FontFace = FONT
	titleLbl.TextSize = if IS_TOUCH then 34 else 40
	titleLbl.TextColor3 = C.Cream
	titleLbl.TextTransparency = 1
	titleLbl.TextWrapped = true
	titleLbl.AutomaticSize = Enum.AutomaticSize.Y
	titleLbl.Text = titleText
	titleLbl.Parent = box

	local rule = Instance.new("Frame")
	rule.LayoutOrder = nextO()
	rule.Size = UDim2.new(0, 160, 0, 1)
	rule.BackgroundColor3 = accent
	rule.BackgroundTransparency = 1
	rule.BorderSizePixel = 0
	rule.Parent = box

	local spacer = Instance.new("Frame")
	spacer.LayoutOrder = nextO()
	spacer.Size = UDim2.new(1, 0, 0, 6)
	spacer.BackgroundTransparency = 1
	spacer.Parent = box

	local lineLabels: { TextLabel } = {}
	for part in string.gmatch(epilogueText, "[^\n]+") do
		local l = Instance.new("TextLabel")
		l.LayoutOrder = nextO()
		l.Size = UDim2.new(1, 0, 0, 0)
		l.AutomaticSize = Enum.AutomaticSize.Y
		l.BackgroundTransparency = 1
		l.FontFace = FONT
		l.TextSize = if IS_TOUCH then 20 else 23
		l.TextColor3 = C.Cream
		l.TextTransparency = 1
		l.TextWrapped = true
		l.LineHeight = 1.25
		l.Text = part
		l.Parent = box
		table.insert(lineLabels, l)
	end

	local hintLbl = Instance.new("TextLabel")
	hintLbl.AnchorPoint = Vector2.new(0.5, 1)
	hintLbl.Position = UDim2.new(0.5, 0, 1, -30)
	hintLbl.Size = UDim2.new(0.9, 0, 0, 24)
	hintLbl.BackgroundTransparency = 1
	hintLbl.FontFace = FONT
	hintLbl.TextSize = 15
	hintLbl.TextColor3 = C.Dim
	hintLbl.TextTransparency = 1
	hintLbl.Text = ui("EndingContinue")
	hintLbl.Parent = bg

	local finished = false
	local canProceed = false
	local function proceed()
		if finished or epilogueToken ~= my then
			return
		end
		finished = true
		pcall(function()
			ContextActionService:UnbindAction("EpilogueContinue")
		end)
		TweenService:Create(bg, TweenInfo.new(0.45), { BackgroundTransparency = 1 }):Play()
		for _, d in ipairs(sg:GetDescendants()) do
			if d:IsA("TextLabel") then
				TweenService:Create(d, TweenInfo.new(0.35), { TextTransparency = 1 }):Play()
			elseif d == rule then
				TweenService:Create(rule, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
			end
		end
		task.delay(0.48, function()
			if epilogueGui == sg then
				sg:Destroy()
				epilogueGui = nil
			end
			onDone()
		end)
	end

	bg.Activated:Connect(function()
		if canProceed then
			proceed()
		end
	end)
	ContextActionService:BindAction("EpilogueContinue", function(_, state)
		if state == Enum.UserInputState.Begin and canProceed then
			proceed()
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.Return, Enum.KeyCode.KeypadEnter, Enum.KeyCode.Space, Enum.KeyCode.ButtonA)

	-- ขึ้นหัวข้อ + ค่อยๆ เฟดคำบรรยายทีละบรรทัด
	task.spawn(function()
		task.wait(0.25)
		if epilogueToken ~= my then return end
		TweenService:Create(tagLbl, TweenInfo.new(0.7), { TextTransparency = 0 }):Play()
		TweenService:Create(titleLbl, TweenInfo.new(0.9), { TextTransparency = 0 }):Play()
		TweenService:Create(rule, TweenInfo.new(0.9), { BackgroundTransparency = 0.25 }):Play()
		task.wait(0.85)
		for _, l in ipairs(lineLabels) do
			if epilogueToken ~= my or finished then return end
			TweenService:Create(l, TweenInfo.new(0.85), { TextTransparency = 0 }):Play()
			task.wait(1.35)
		end
		-- กดไปต่อได้หลังขึ้นครบทุกบรรทัดเท่านั้น (กันกดค้างจากคัทซีนแล้วการ์ดหายก่อนได้อ่าน)
		canProceed = true
		-- ไม่ข้ามเอง: รอผู้เล่นกด/แตะไปต่อ (ผู้ใช้ 2026-12-11 "ผู้เล่นมักอ่านไม่ทัน") · ป้าย "แตะเพื่อไปต่อ" กะพริบช้าๆ ชวนกด
		--   กันค้าง: server ปิดการ์ดเองตอนหมดเวลาหน้าสรุป (CoreLoop SummaryTimeout -> Summary "close") + เผื่อที่นี่อีก 150 วิ
		local waitStart = os.clock()
		while not finished and epilogueToken == my and os.clock() - waitStart < 150 do
			TweenService:Create(hintLbl, TweenInfo.new(0.9, Enum.EasingStyle.Sine), { TextTransparency = 0 }):Play()
			task.wait(1.1)
			if finished or epilogueToken ~= my then
				break
			end
			TweenService:Create(hintLbl, TweenInfo.new(0.9, Enum.EasingStyle.Sine), { TextTransparency = 0.55 }):Play()
			task.wait(1.1)
		end
		proceed()
	end)
end

local function label(parent: Instance, text: string, size: number, color: Color3, props: { [string]: any }?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.FontFace = FONT
	l.Text = text
	l.TextSize = size
	l.TextColor3 = color
	l.Size = UDim2.new(1, 0, 0, size + 8)
	for k, v in pairs(props or {}) do
		(l :: any)[k] = v
	end
	l.Parent = parent
	return l
end

local function closeSummary()
	if summaryGui then
		summaryGui:Destroy()
		summaryGui = nil
		votesLbl = nil
	end
end

local function showSummary()
	local d = summaryData
	if not d then
		return
	end
	closeSummary()
	local sg = Instance.new("ScreenGui")
	sg.Name = "Summary"
	sg.IgnoreGuiInset = true
	sg.ScreenInsets = Enum.ScreenInsets.None -- เต็มจอจริงถึงขอบ (มือถือมีติ่ง/ขอบโค้ง: ค่าเริ่มต้นถูกบีบไว้ใน safe area เหลือแถบเกินขอบ)
	sg.ResetOnSpawn = false
	sg.AutoLocalize = false
	sg.DisplayOrder = 70
	sg.Parent = player.PlayerGui
	local fitScale = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UiFit")).Attach(sg) :: UIScale
	-- หน้าสรุปขึ้น = ปลดล็อกเมาส์ให้กดปุ่มได้ทันที (มุมมองบุคคลที่ 1 ล็อกเมาส์กลางจอจนกว่าจะมีปุ่ม Modal)
	-- เคอร์เซอร์โชว์จาก HUDController.isAnyModalOpen (เห็น ScreenGui "Summary") · ปิดหน้าสรุป = ลบทิ้งพร้อม sg
	local modal = Instance.new("TextButton")
	modal.Name = "SummaryMouseModal"
	modal.Size = UDim2.fromOffset(0, 0)
	modal.BackgroundTransparency = 1
	modal.Text = ""
	modal.Modal = true
	modal.Parent = sg
	summaryGui = sg
	local dim = Instance.new("Frame")
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundColor3 = C.Ink
	dim.BackgroundTransparency = 0.25
	dim.BorderSizePixel = 0
	dim.Parent = sg
	-- กล่องสรุป = เนื้อหาเลื่อนได้ (panel) + ปุ่มเล่นต่อ/กลับวัดติดล่างกล่องเสมอ (footer)
	--   เดิมกล่องสูงตามเนื้อหา (สูงสุด 800) กลางจอ: มือถือจอเตี้ย ~360 px ปุ่มตกขอบล่าง กดไม่ได้ ติดหน้าสรุป (ผู้ใช้ 2026-12-06)
	--   สูงเท่าเนื้อหา แต่ไม่เกินจอ (หักแถบปุ่ม Roblox ด้านบน) เกินแล้วเลื่อนดูเนื้อหาได้
	local PAD_Y, PAD_X, FOOT_H, MAX_H = 18, 22, 72, 800
	local card = Instance.new("Frame")
	card.Name = "SummaryCard"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromOffset(560, 400)
	card.BackgroundColor3 = C.Panel
	card.BackgroundTransparency = 0.05
	card.BorderSizePixel = 0
	card.Parent = sg
	Instance.new("UICorner", card).CornerRadius = UDim.new(0, 4)
	local ps = Instance.new("UIStroke", card)
	ps.Color = C.Line
	local pad = Instance.new("UIPadding", card)
	pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight = UDim.new(0, PAD_Y), UDim.new(0, PAD_Y), UDim.new(0, PAD_X), UDim.new(0, PAD_X)
	local panel = Instance.new("ScrollingFrame")
	panel.Name = "Body"
	panel.Size = UDim2.new(1, 0, 1, -FOOT_H)
	panel.BackgroundTransparency = 1
	panel.BorderSizePixel = 0
	panel.CanvasSize = UDim2.new()
	panel.AutomaticCanvasSize = Enum.AutomaticSize.Y
	panel.ScrollingDirection = Enum.ScrollingDirection.Y
	panel.ScrollBarThickness = 4
	panel.ScrollBarImageColor3 = C.Line
	panel.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar
	panel.Parent = card
	local list = Instance.new("UIListLayout", panel)
	list.Padding = UDim.new(0, 6)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	local footer = Instance.new("Frame")
	footer.Name = "Footer"
	footer.AnchorPoint = Vector2.new(0, 1)
	footer.Position = UDim2.fromScale(0, 1)
	footer.Size = UDim2.new(1, 0, 0, FOOT_H)
	footer.BackgroundTransparency = 1
	footer.Parent = card
	local fl = Instance.new("UIListLayout", footer)
	fl.Padding = UDim.new(0, 4)
	fl.SortOrder = Enum.SortOrder.LayoutOrder
	fl.HorizontalAlignment = Enum.HorizontalAlignment.Center
	fl.VerticalAlignment = Enum.VerticalAlignment.Bottom
	-- ขนาดกล่อง (หน่วยก่อนย่อ UiFit): เนื้อหา + ขอบ + แถบปุ่ม ไม่เกินจอ
	local function fitCard()
		local k = if fitScale and fitScale.Scale > 0 then fitScale.Scale else 1
		local inset = GuiService:GetGuiInset().Y -- แถบปุ่ม Roblox ด้านบน (เมนู / แชท) ไม่ให้บังหัวกล่อง
		local room = (sg.AbsoluteSize.Y - inset - 16) / k
		local want = list.AbsoluteContentSize.Y / k + PAD_Y * 2 + FOOT_H + 6
		local h = math.max(160, math.min(want, room, MAX_H))
		card.Size = UDim2.fromOffset(560, h)
		card.Position = UDim2.new(0.5, 0, 0.5, inset / 2)
		panel.ScrollBarImageTransparency = if want > h + 1 then 0 else 1
	end
	list:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(fitCard)
	sg:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitCard)
	if fitScale then
		fitScale:GetPropertyChangedSignal("Scale"):Connect(fitCard)
	end
	task.defer(fitCard)

	local o = 0
	local function nextOrder(): number
		o += 1
		return o
	end
	local endingKey = tostring(d.ending or "Ending_Normal")
	local endLabel, endTitle = LanguageModule.GetEnding(endingKey, lang())
	local endNum = LanguageModule.FormatEndingNumber(endingKey, lang())
	local endColor = ENDING_COLOR[endingKey] or C.Gold
	local isNewEnd = type(d.newFor) == "table" and (d.newFor[player.UserId] == true or d.newFor[tostring(player.UserId)] == true)
	label(panel, if isNewEnd then (endNum .. "  ·  " .. endLabel .. "  ·  " .. ui("EndingNewBadge")) else (endNum .. "  ·  " .. endLabel), 14, endColor, { LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 18) })
	label(panel, endTitle, 28, C.Cream, { LayoutOrder = nextOrder() })
	if d.trueBonus then
		label(panel, ui("SummaryEndingBonus"), 15, C.Gold, { LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 20) })
	end
	local baht = ui("Baht")
	local function stat(key: string, value: string)
		local row = Instance.new("Frame")
		row.LayoutOrder = nextOrder()
		row.Size = UDim2.new(1, 0, 0, 22)
		row.BackgroundTransparency = 1
		row.Parent = panel
		label(row, ui(key), 16, C.Dim, { TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(0.7, 0, 1, 0) })
		label(row, value, 17, C.Cream, { TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.new(0.3, 0, 1, 0), Position = UDim2.fromScale(0.7, 0) })
	end
	stat("SummaryTeam", string.format("%d / %d %s", d.team or 0, d.target or 0, baht))
	stat("SummaryAnomalies", string.format("%d %s", d.anomalies or 0, ui("Units")))
	stat("SummaryCaught", string.format("%d %s", d.caught or 0, ui("Units")))
	stat("SummaryFooled", string.format("%d %s", d.fooled or 0, ui("Units")))
	stat("SummaryOfferings", string.format("%d %s", d.offerings or 0, ui("Times")))
	local NightRecap = require(Shared:WaitForChild("NightRecap")) :: any -- เวลาที่เฝ้าร้าน + ผีทุกตัว (ผู้ใช้ 2026-11-08)
	stat("SummaryTime", NightRecap.FormatTime(d.recap and d.recap.time, lang()))

	local sep = Instance.new("Frame")
	sep.LayoutOrder = nextOrder()
	sep.Size = UDim2.new(1, 0, 0, 1)
	sep.BackgroundColor3 = C.Line
	sep.BorderSizePixel = 0
	sep.Parent = panel

	-- ตารางรายคน
	local COLS = { { "SummaryPlayer", 0.34 }, { "SummaryFills", 0.14 }, { "SummaryEarned", 0.17 }, { "SummaryGhosts", 0.13 }, { "SummaryWage", 0.22 } }
	local function row(values: { string }, color: Color3, size: number)
		local r = Instance.new("Frame")
		r.LayoutOrder = nextOrder()
		r.Size = UDim2.new(1, 0, 0, size + 8)
		r.BackgroundTransparency = 1
		r.Parent = panel
		local x = 0
		for i, col in ipairs(COLS) do
			label(r, values[i], size, color, {
				Size = UDim2.new(col[2], 0, 1, 0),
				Position = UDim2.fromScale(x, 0),
				TextXAlignment = if i == 1 then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center,
				TextTruncate = Enum.TextTruncate.AtEnd,
			})
			x += col[2]
		end
	end
	local head = {}
	for _, col in ipairs(COLS) do
		table.insert(head, ui(col[1]))
	end
	row(head, C.Ember, 14)
	for _, p in ipairs(d.players or {}) do
		local me = p.userId == player.UserId
		row({
			tostring(p.name), -- แถวตัวเองเป็นสีทอง (ไม่ใส่สัญลักษณ์/emoji)
			tostring(p.fills),
			string.format("%d %s", p.earned, baht),
			tostring(p.ghosts),
			string.format("%d %s", p.wage, baht),
		}, if me then C.Gold else C.Cream, 16)
	end

	-- ผีที่มาคืนนี้: คันไหนเป็นผี ไล่ทัน / เติมให้ / ปล่อยไป + จุดสังเกตของตัวที่พลาด
	local sep2 = sep:Clone()
	sep2.LayoutOrder = nextOrder()
	sep2.Parent = panel
	NightRecap.Build(panel, d.recap, lang(), {
		font = FONT,
		text = C.Cream,
		dim = C.Dim,
		good = Color3.fromRGB(150, 205, 130),
		bad = Color3.fromRGB(230, 90, 64),
		line = C.Line,
		size = 16,
		maxHeight = 150,
	}, nextOrder())

	local btnRow = Instance.new("Frame")
	btnRow.Size = UDim2.new(1, 0, 0, 44)
	btnRow.BackgroundTransparency = 1
	btnRow.LayoutOrder = 1
	btnRow.Parent = footer
	local bl = Instance.new("UIListLayout", btnRow)
	bl.FillDirection = Enum.FillDirection.Horizontal
	bl.HorizontalAlignment = Enum.HorizontalAlignment.Center
	bl.VerticalAlignment = Enum.VerticalAlignment.Bottom
	bl.Padding = UDim.new(0, 14)
	-- ปุ่มธีมเดียวกับ HUD/แผงตั้งค่า: พื้นหมึกดำ ขอบเทาน้ำตาล ชี้แล้วขอบ (และพื้นปุ่มอันตราย) เปลี่ยนสี
	local function button(text: string, hot: Color3, onClick: () -> ()): TextButton
		local b = Instance.new("TextButton")
		b.Size = UDim2.fromOffset(190, 36)
		b.BackgroundColor3 = C.Ink
		b.BackgroundTransparency = 0.1
		b.TextColor3 = C.Cream
		b.FontFace = FONT
		b.TextSize = 17
		b.Text = text
		b.Modal = true
		b.AutoButtonColor = false
		b.Parent = btnRow
		Instance.new("UICorner", b).CornerRadius = UDim.new(0, 3)
		local st = Instance.new("UIStroke", b)
		st.Color = C.Line
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		b.MouseEnter:Connect(function()
			if b.Active then
				st.Color = hot
				b.BackgroundColor3 = if hot == C.Blood then C.Blood else C.Ink
			end
		end)
		b.MouseLeave:Connect(function()
			st.Color = C.Line
			b.BackgroundColor3 = C.Ink
		end)
		b.Activated:Connect(onClick)
		return b
	end
	local nextBtn
	nextBtn = button(ui("SummaryNext"), C.Gold, function()
		summaryRemote:FireServer("continue")
		nextBtn.Active = false
		nextBtn.TextColor3 = C.Dim
		nextBtn.BackgroundTransparency = 0.5
	end)
	local quitBtn: TextButton
	quitBtn = button(ui("Quit"), C.Blood, function()
		quitBtn.Text = ui("GoingToLobby")
		quitBtn.Active = false
		local leaving = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LeavingScreen")) :: any
		leaving.Show() -- จอดำ "กำลังกลับวัด..." ไม่ให้ดูเหมือนค้าง
		deathChoice:FireServer("quit")
	end)
	votesLbl = label(footer, "", 13, C.Dim, { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 18) })
end

summaryRemote.OnClientEvent:Connect(function(kind: string, n: number?, total: number?)
	if kind == "votes" and votesLbl then
		votesLbl.Text = ui("SummaryWait", { n = string.format("%d/%d", n or 0, total or 0) })
	elseif kind == "close" then
		closeEpilogue()
		closeSummary()
		summaryData = nil
	end
end)

-- ---------------------------------------------------------------- เริ่ม / จบ / ข้าม
-- ข้ามแบบโหวต: กดแล้วส่งโหวต รอจนทุกคนโหวตครบ Server จึงส่ง "end" (เล่นคนเดียว = ข้ามทันที)
local voted = false
local voteCount, voteTotal = 0, 0
local function setSkipText()
	if voted then
		skipBtn.Text = (string.gsub(string.gsub(ui("SkipVoted"), "{n}", tostring(voteCount)), "{total}", tostring(voteTotal)))
	else
		skipBtn.Text = ui("SkipBtn")
	end
	if voteTotal > 1 and voteCount > 0 then
		skipHint.Text = (string.gsub(string.gsub(ui("SkipVotes"), "{n}", tostring(voteCount)), "{total}", tostring(voteTotal)))
	else
		skipHint.Text = ui("SkipCutscene")
	end
end

local function startCutscene(kind: string, endingKey: string?)
	if active then
		return
	end
	active = kind
	clearSecretLight()
	if _G.ClearHauntEffects then
		_G.ClearHauntEffects()
	end
	setSkipText()
	snapshot()
	local preset = if kind == "beast"
		then PRESETS.beastDawn
		elseif kind == "taken" then PRESETS.takenDawn
		elseif kind == "outro" then (if endingKey == "Ending_Secret" then PRESETS.secretDawn else PRESETS.dawn)
		else PRESETS.dusk
	apply(preset, 0)
	gui.Enabled = true
	fade.BackgroundTransparency = 0
	-- คืน HUD/TouchGui จากฉากโดนเสือลากใต้จอดำก่อน แล้วค่อยให้ hideOtherGuis ซ่อนทับตลอดคัทซีน (กันจอยมือถือ+HUD โผล่ค้างกลางคัทซีนเช้าฉากจบ 5)
	if _G.ClearSamingCatch then
		_G.ClearSamingCatch()
	end
	hideOtherGuis(true)
	-- มุมมองบุคคลที่ 1 บังคับให้ตัวหันตามกล้อง: กล้องคัทซีนอยู่ไกล ตัวเลยหันผิดทาง (เดินถอยหลัง)
	-- -> ระหว่างคัทซีนใช้ Classic ตัวหันตามทิศเดินเอง (คืน LockFirstPerson ตอนจบ)
	player.CameraMode = Enum.CameraMode.Classic
	setPrompts(false)
	pcall(function()
		UserSettings():GetService("UserGameSettings").RotationType = Enum.RotationType.MovementRelative
	end)
	TweenService:Create(fade, TweenInfo.new(1.0), { BackgroundTransparency = 1 }):Play()
	barTop.Position = UDim2.fromScale(0, 0)
	barBottom.Position = UDim2.fromScale(0, 1)
	TweenService:Create(barTop, TweenInfo.new(0.8, Enum.EasingStyle.Quad), { Position = UDim2.fromScale(0, 0.12) }):Play()
	TweenService:Create(barBottom, TweenInfo.new(0.8, Enum.EasingStyle.Quad), { Position = UDim2.fromScale(0, 0.88) }):Play()
	RunService:BindToRenderStep("CutsceneCamera", Enum.RenderPriority.Last.Value, update)
end

local function finishOutroUI()
	local d = summaryData
	if d and d.ending then
		local isNew = type(d.newFor) == "table" and (d.newFor[player.UserId] == true or d.newFor[tostring(player.UserId)] == true)
		showEpilogue(tostring(d.ending), isNew, showSummary)
	else
		showSummary()
	end
end

local function endCutscene(kind: string)
	clearSecretLight()
	if not active then
		if kind == "outro" then
			finishOutroUI()
		end
		-- ฟ้าสางแล้วจอดำค้าง (dawnbreak) แต่เครื่องนี้ไม่ได้ดูคัทซีน: เอาจอดำออก คืนแสง
		if saved and not active then
			restoreNight()
			local t = TweenService:Create(fade, TweenInfo.new(0.8), { BackgroundTransparency = 1 })
			t:Play()
			t.Completed:Connect(function()
				if not active then
					gui.Enabled = false
				end
			end)
		end
		return
	end
	active = nil
	walkTarget = nil
	table.clear(walkQueue)
	clearOccluders() -- คืนความทึบตัวที่เคยจาง (คนอื่น / ชิ้นรถ)
	RunService:UnbindFromRenderStep("CutsceneCamera")
	subtitle.Visible = false
	-- หยุดเดินที่คัทซีนสั่งไว้ (ยังเดินไม่ถึงตอนจบ = เดินข้างไปเองหลังกล้องกลับมาที่ตา)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hum and root then
		hum:MoveTo(root.Position)
		hum:Move(Vector3.zero)
	end
	-- จอดำแวบ คืนกล้อง/แสงกลางคืน แล้วค่อยสว่าง
	fade.BackgroundTransparency = 0
	restoreNight()
	if kind == "beast" or kind == "taken" then
		-- ฉากจบที่ 5 / 10: คืน CameraMode + GUI อื่น (ให้ DeathScreen.hideHud เป็นคนคุมการซ่อน HUD/TouchGui แทน ไม่ค้างหลังกดเริ่มใหม่)
		player.CameraMode = Enum.CameraMode.LockFirstPerson
		hideOtherGuis(false)
		task.delay(0.55, function()
			if not active then
				gui.Enabled = false
				fade.BackgroundTransparency = 1
			end
		end)
		return
	end
	local c = Workspace.CurrentCamera
	if c then
		c.CameraType = Enum.CameraType.Custom
		c.FieldOfView = 70
		-- เริ่มเล่นหันหน้าออกถนน (หน้าร้าน = -Z) ไม่ใช่ทิศกล้องสุดท้ายของคัทซีน
		local head = player.Character and player.Character:FindFirstChild("Head") :: BasePart?
		if head then
			c.CFrame = CFrame.lookAt(head.Position, head.Position + Vector3.new(0, -0.15, -1))
		end
	end
	player.CameraMode = Enum.CameraMode.LockFirstPerson
	setPrompts(true)
	hideOtherGuis(false)
	if kind == "outro" then
		finishOutroUI()
	end
	task.delay(0.25, function()
		if active then
			return
		end
		local t = TweenService:Create(fade, TweenInfo.new(0.8), { BackgroundTransparency = 1 })
		t:Play()
		t.Completed:Wait()
		if not active then
			gui.Enabled = false
		end
	end)
end

local function skip()
	if active and not voted then
		voted = true
		remote:FireServer("skip")
		setSkipText()
	end
end
skipBtn.Activated:Connect(skip)
ContextActionService:BindAction("CutsceneSkip", function(_, state)
	if state == Enum.UserInputState.Begin and active then
		skip()
		return Enum.ContextActionResult.Sink
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.Return, Enum.KeyCode.KeypadEnter, Enum.KeyCode.ButtonB)

-- ลมกรรโชกพัดเข้าหน้าร้าน (คัทซีนเปิดคืน ก่อนแผงปิด): เสียงลม ฝุ่นลูกรัง ใบไม้ปลิวเข้าร้าน กล้องสั่น
local GUST_SOUNDS = { "rbxassetid://85728429011413", "rbxassetid://137418155440140" }
local LEAF_TEXTURE = "rbxassetid://71802157290225" -- แผ่นใบไทร (MapBuilder ใช้อยู่แล้ว)
local function playGust(at: Vector3?, dir: Vector3?)
	if typeof(at) ~= "Vector3" then
		return
	end
	local d = if typeof(dir) == "Vector3" and dir.Magnitude > 0 then dir.Unit else Vector3.new(0, 0, 1)
	local snd = Instance.new("Sound")
	snd.Name = "CutsceneGust"
	snd.SoundId = GUST_SOUNDS[math.random(#GUST_SOUNDS)]
	snd.Volume = 1.1
	snd.Parent = game:GetService("SoundService")
	snd:Play()
	task.delay(4, function()
		TweenService:Create(snd, TweenInfo.new(1), { Volume = 0 }):Play()
		task.wait(1.1)
		snd:Destroy()
	end)
	-- แผ่นปล่อยฝุ่น/ใบไม้: อยู่นอกร้านหน้าแผง หันไปทางในร้าน (Front = ทิศลม)
	local src = Instance.new("Part")
	src.Name = "CutsceneGustEmitter"
	src.Anchored = true
	src.CanCollide = false
	src.CanQuery = false
	src.CanTouch = false
	src.Transparency = 1
	src.Size = Vector3.new(9, 5, 0.2)
	src.CFrame = CFrame.lookAt(at - d * 5 + Vector3.new(0, -0.5, 0), at - d * 5 + Vector3.new(0, -0.5, 0) + d)
	local dust = Instance.new("ParticleEmitter")
	dust.Texture = "rbxasset://textures/particles/smoke_main.dds"
	dust.Color = ColorSequence.new(Color3.fromRGB(150, 118, 86), Color3.fromRGB(110, 92, 74))
	dust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 4.5) })
	dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.55), NumberSequenceKeypoint.new(1, 1) })
	dust.Lifetime = NumberRange.new(1.0, 1.8)
	dust.Speed = NumberRange.new(16, 26)
	dust.SpreadAngle = Vector2.new(18, 10)
	dust.Rotation = NumberRange.new(0, 360)
	dust.RotSpeed = NumberRange.new(-60, 60)
	dust.Rate = 70
	dust.LightEmission = 0
	dust.Parent = src
	local leaves = Instance.new("ParticleEmitter")
	leaves.Texture = LEAF_TEXTURE
	leaves.Color = ColorSequence.new(Color3.fromRGB(150, 140, 90), Color3.fromRGB(110, 90, 50))
	leaves.Size = NumberSequence.new(0.55)
	leaves.Lifetime = NumberRange.new(1.2, 2.2)
	leaves.Speed = NumberRange.new(18, 30)
	leaves.SpreadAngle = Vector2.new(25, 20)
	leaves.Rotation = NumberRange.new(0, 360)
	leaves.RotSpeed = NumberRange.new(-400, 400)
	leaves.Acceleration = Vector3.new(0, -6, 0)
	leaves.Rate = 28
	leaves.Parent = src
	src.Parent = Workspace
	dust:Emit(25)
	leaves:Emit(10)
	shakeMag, shakeLen = 0.25, 1.4
	shakeUntil = os.clock() + shakeLen
	task.delay(1.0, function() -- หยุดก่อนแผงหล่นปิด (ฝุ่นไม่ทะลุแผง)
		dust.Enabled = false
		leaves.Enabled = false
	end)
	game:GetService("Debris"):AddItem(src, 4.5)
end

-- จอดำเตือนเรื่องผีหลอก (ก่อนคัทซีนเปิดเกมครั้งแรก): Server รอ a วินาทีแล้วค่อยเริ่มคัทซีน
local function showScareWarning(seconds: number)
	local sg = Instance.new("ScreenGui")
	sg.Name = "ScareWarning"
	sg.IgnoreGuiInset = true
	sg.ScreenInsets = Enum.ScreenInsets.None
	sg.ResetOnSpawn = false
	sg.DisplayOrder = 80
	sg.Parent = player:WaitForChild("PlayerGui")
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UiFit")).Attach(sg)
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.new(0, 0, 0)
	bg.BorderSizePixel = 0
	bg.Parent = sg
	local box = Instance.new("Frame")
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.fromScale(0.5, 0.5)
	box.Size = UDim2.new(0.8, 0, 0, 0)
	box.AutomaticSize = Enum.AutomaticSize.Y
	box.BackgroundTransparency = 1
	box.Parent = bg
	local list = Instance.new("UIListLayout", box)
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Padding = UDim.new(0, 12)
	local function line(text: string, size: number, color: Color3)
		local l = Instance.new("TextLabel")
		l.Size = UDim2.new(1, 0, 0, 0)
		l.AutomaticSize = Enum.AutomaticSize.Y
		l.BackgroundTransparency = 1
		l.FontFace = FONT
		l.TextSize = size
		l.TextColor3 = color
		l.TextWrapped = true
		l.TextTransparency = 1
		l.Text = text
		l.Parent = box
		TweenService:Create(l, TweenInfo.new(0.4), { TextTransparency = 0 }):Play()
		task.delay(math.max(0.5, seconds - 0.5), function()
			TweenService:Create(l, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
		end)
	end
	line(ui("ScareWarnTitle"), 30, Color3.fromRGB(215, 48, 36))
	line(ui("ScareWarnBody"), 20, C.Cream)
	-- หายหลังคัทซีนเริ่ม (คัทซีนเริ่มด้วยจอดำของตัวเองอยู่แล้ว ไม่เห็นฉากแวบ)
	task.delay(seconds + 0.6, function()
		sg:Destroy()
	end)
end

remote.OnClientEvent:Connect(function(kind: string, a: any, b: any, c: any)
	if kind == "warning" then
		showScareWarning(if type(a) == "number" then a else 3)
		return
	end
	if kind == "start" then
		voted, voteCount, voteTotal = false, 0, 0
		startCutscene(a, if type(b) == "string" then b else nil)
		setSkipText()
	elseif kind == "skipvote" then
		voteCount = if type(a) == "number" then a else 0
		voteTotal = if type(b) == "number" then b else 0
		setSkipText()
	elseif kind == "cam" then
		setCam(a)
	elseif kind == "say" then
		if not a then
			subtitle.Visible = false
			return
		end
		local who = b or {}
		speakerLbl.Text = if who.player then who.player elseif who.name then LanguageModule.GetName(who.name, lang()) else ""
		speakerLbl.TextColor3 = if who.player then C.Ember else C.Gold
		lineLbl.Text = LanguageModule.GetText(a, lang())
		subtitle.Visible = active ~= nil
		pcall(SoundBank.PlayDialogueVoice, a, who, c)
	elseif kind == "fade" then
		TweenService:Create(fade, TweenInfo.new(b or 0.8), { BackgroundTransparency = if a then 0 else 1 }):Play()
	elseif kind == "dawnbreak" then
		-- ครบยอดขาย (หรือ admin กดชนะ): ฟ้าค่อยๆ สางเป็นเช้ามืดระหว่างยังเล่นอยู่ แล้วจอค่อยๆ ดำ เข้าคัทซีนจบ
		-- (ผู้ใช้ 2026-11-06: เดิมเช้าทันทีตอนคัทซีนเริ่ม) ไม่ตั้ง Lighting.Cutscene: ยังหันตัว/เดินได้ตามปกติ
		-- Lighting.Dawn = หมอกลอย (AmbienceController) / ผีฉาก (SceneryGhosts) หยุดระหว่างนี้
		local t = if type(a) == "number" then a else 12
		local blackAt = if type(b) == "number" then b else 1.6
		local mode = if type(c) == "string" then c else nil
		snapshot()
		Lighting:SetAttribute("Cutscene", nil)
		Lighting:SetAttribute("Dawn", true)
		apply(if mode == "secret" then PRESETS.secretDawn else PRESETS.dawn, t)
		task.delay(math.max(0, t - blackAt), function()
			if active then
				return
			end
			barTop.Position = UDim2.fromScale(0, 0)
			barBottom.Position = UDim2.fromScale(0, 1)
			subtitle.Visible = false
			fade.BackgroundTransparency = 1
			gui.Enabled = true
			TweenService:Create(fade, TweenInfo.new(blackAt, Enum.EasingStyle.Sine), { BackgroundTransparency = 0 }):Play()
		end)
	elseif kind == "preset" then
		-- ฉากจบคืนวันพระ: สลับบรรยากาศกลางคัทซีน (ชื่อ preset, วินาที)
		local pr = if type(a) == "string" then PRESETS[a] else nil
		if pr and active then
			apply(pr, if type(b) == "number" then b else 0)
		end
	elseif kind == "nod" then
		-- หลวงตาพยักหน้าช้าๆ 1 ครั้ง (กระดูก neck/head ทับท่าที่เล่นอยู่)
		if typeof(a) == "Instance" then
			local neck = a:FindFirstChild("neck", true) or a:FindFirstChild("head", true)
			if neck and neck:IsA("Bone") then
				local t0 = os.clock()
				local name = "CutsceneNod" .. tostring(t0)
				RunService:BindToRenderStep(name, Enum.RenderPriority.Camera.Value + 6, function()
					local e = os.clock() - t0
					if e > 1.6 or not neck.Parent then
						RunService:UnbindFromRenderStep(name)
						return
					end
					local w = math.sin(math.clamp(e / 1.6, 0, 1) * math.pi)
					neck.Transform = neck.Transform * CFrame.Angles(math.rad(-22) * w, 0, 0)
				end)
			end
		end
	elseif kind == "meritList" then
		-- ฉากจบ 10: ใบรายนามกรวดน้ำวันพระ บนจอดำ + เสียงสวด ชื่อผู้เล่นค่อยๆ ปรากฏเป็นบรรทัดสุดท้าย
		local names = if type(a) == "table" then a else {}
		local mine = if type(b) == "table" then b else {}
		local paper = Instance.new("Frame")
		paper.Name = "MeritList"
		paper.AnchorPoint = Vector2.new(0.5, 0.5)
		paper.Position = UDim2.fromScale(0.5, 0.5)
		paper.Size = UDim2.fromScale(0.5, 0.88)
		paper.BackgroundColor3 = Color3.fromRGB(214, 200, 168)
		paper.BackgroundTransparency = 1
		paper.BorderSizePixel = 0
		paper.ZIndex = 50
		local ar = Instance.new("UIAspectRatioConstraint")
		ar.AspectRatio = 0.72
		ar.Parent = paper
		local stroke = Instance.new("UIStroke")
		stroke.Color = Color3.fromRGB(120, 96, 64)
		stroke.Thickness = 2
		stroke.Transparency = 1
		stroke.Parent = paper
		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0.06, 0)
		pad.PaddingLeft = UDim.new(0.09, 0)
		pad.PaddingRight = UDim.new(0.09, 0)
		pad.Parent = paper
		local list = Instance.new("UIListLayout")
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Padding = UDim.new(0.012, 0)
		list.HorizontalAlignment = Enum.HorizontalAlignment.Center
		list.Parent = paper
		local labels: { TextLabel } = {}
		local function line(text: string, order: number, size: number, color: Color3, center: boolean?): TextLabel
			local l = Instance.new("TextLabel")
			l.BackgroundTransparency = 1
			l.Size = UDim2.new(1, 0, size, 0)
			l.TextScaled = true
			l.FontFace = FONT
			l.Text = text
			l.TextColor3 = color
			l.TextTransparency = 1
			l.TextXAlignment = if center then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
			l.LayoutOrder = order
			l.ZIndex = 51
			l.Parent = paper
			table.insert(labels, l)
			return l
		end
		local ink = Color3.fromRGB(54, 40, 28)
		line(LanguageModule.GetText("Merit_ListTitle", lang()), 1, 0.075, ink, true)
		line(LanguageModule.GetText("Merit_ListSub", lang()), 2, 0.045, Color3.fromRGB(96, 74, 52), true)
		line(" ", 3, 0.03, ink)
		for i, n in ipairs(names) do
			line(tostring(i) .. ".  " .. tostring(n), 3 + i, 0.05, ink)
		end
		local finals: { TextLabel } = {}
		for j, n in ipairs(mine) do
			local l = line(tostring(#names + j) .. ".  " .. tostring(n), 3 + #names + j, 0.055, Color3.fromRGB(70, 20, 16))
			table.insert(finals, l)
		end
		paper.Parent = gui
		fade.BackgroundTransparency = 0
		pcall(function()
			SoundBank.PlayOneShot("Chant1_Kusala_Normal", game:GetService("SoundService"), 55, 11)
		end)
		local TS = game:GetService("TweenService")
		TS:Create(paper, TweenInfo.new(1.4), { BackgroundTransparency = 0.04 }):Play()
		TS:Create(stroke, TweenInfo.new(1.4), { Transparency = 0.2 }):Play()
		for _, l in ipairs(labels) do
			if not table.find(finals, l) then
				TS:Create(l, TweenInfo.new(1.6), { TextTransparency = 0.05 }):Play()
			end
		end
		-- ชื่อผู้เล่นเขียนขึ้นช้าๆ ทีละคนหลังสุด
		task.delay(4.2, function()
			for _, l in ipairs(finals) do
				if not paper.Parent then
					return
				end
				TS:Create(l, TweenInfo.new(1.8, Enum.EasingStyle.Sine), { TextTransparency = 0 }):Play()
				task.wait(1.0)
			end
		end)
		task.delay(10.8, function()
			if paper.Parent then
				for _, l in ipairs(labels) do
					TS:Create(l, TweenInfo.new(1.0), { TextTransparency = 1 }):Play()
				end
				TS:Create(paper, TweenInfo.new(1.0), { BackgroundTransparency = 1 }):Play()
				TS:Create(stroke, TweenInfo.new(1.0), { Transparency = 1 }):Play()
				task.delay(1.1, function()
					paper:Destroy()
				end)
			end
		end)
	elseif kind == "secretBlackout" then
		-- ฉากจบลับ (กะดึกตลอดกาล): ฟ้ามืดสนิท + เสียงตัดไฟ + เสียงกระซิบ + ไฟสลัวส่องหน้าพี่ชายตอนหมุนคอ 180°
		apply(PRESETS.secretNight, 0.15)
		pcall(function()
			local ss = game:GetService("SoundService")
			SoundBank.PlayOneShot("PowerOffClunk", ss, 100, 3.0)
			task.delay(0.35, function()
				if active then
					SoundBank.PlayOneShot("Ghost_Tani", ss, 100, 3.5)
				end
			end)
		end)
		clearSecretLight()
		local veh = Workspace:FindFirstChild("BrotherVehicle")
		local drv = veh and veh:FindFirstChild("DriverNPC")
		local head = drv and drv:FindFirstChild("Head", true)
		if head and head:IsA("BasePart") then
			local att = Instance.new("Attachment")
			att.Name = "SecretFaceGlow"
			att.Position = Vector3.new(0, 0.1, 1.35)
			att.Parent = head
			local pl = Instance.new("PointLight")
			pl.Color = Color3.fromRGB(175, 195, 225)
			pl.Brightness = 1.6
			pl.Range = 7.5
			pl.Shadows = false
			pl.Parent = att
			secretFaceLight = att
		end
	elseif kind == "sunset" then
		-- ตะวันตกดิน: แสงส้มค่อยๆ หม่นลงจนมืด (ก่อนจอดำเข้ากลางคืน)
		local t = a or 4
		TweenService:Create(Lighting, TweenInfo.new(t, Enum.EasingStyle.Sine), { ClockTime = 18.35, Brightness = 0.9, ExposureCompensation = -0.3 }):Play()
		local g = grade()
		if g then
			TweenService:Create(g, TweenInfo.new(t), { TintColor = Color3.fromRGB(200, 170, 190), Brightness = -0.05 }):Play()
		end
	elseif kind == "walkpath" then
		-- ทั้งเส้นทางทีเดียว: เดินต่อเนื่องผ่านทุกจุด (Server แค่คอยดู/วาร์ปถ้าติด)
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if hum and type(a) == "table" and #a > 0 and active then
			table.clear(walkQueue)
			for i = 2, #a do
				table.insert(walkQueue, a[i])
			end
			walkTarget = a[1]
		end
	elseif kind == "walkto" then
		-- เดินตัวเองไปจุดนี้ (Server สั่งผ่าน Client เพราะตัวละครเป็นของ Client)
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if hum and typeof(a) == "Vector3" and active then -- คัทซีนจบ/ข้ามแล้ว = ไม่เดินตามคำสั่งเก่า
			table.clear(walkQueue)
			walkTarget = a
		end
	elseif kind == "preload" then
		-- โหลด mesh/texture ของรถพี่ชาย + พี่ชาย + ตัวเรา ให้เสร็จก่อนคัทซีนเริ่ม (Server รอคำตอบ "preloaded")
		local token = b
		task.spawn(function()
			local list = {}
			if type(a) == "table" then
				for _, m in ipairs(a) do
					if typeof(m) == "Instance" then
						table.insert(list, m)
					end
				end
			end
			if player.Character then
				table.insert(list, player.Character)
			end
			-- รถส่งมาแบบ Persistent: รอให้ชิ้นส่วนมาครบสักครู่ (จำนวนชิ้นหยุดเพิ่ม)
			local last, still = -1, 0
			for _ = 1, 30 do
				local n = 0
				for _, m in ipairs(list) do
					n += #m:GetDescendants()
				end
				if n == last then
					still += 1
					if still >= 3 then
						break
					end
				else
					still = 0
				end
				last = n
				task.wait(0.1)
			end
			pcall(function()
				ContentProvider:PreloadAsync(list)
			end)
			remote:FireServer("preloaded", token)
		end)
	elseif kind == "shake" then
		shakeMag, shakeLen = a or 0.5, b or 0.6
		shakeUntil = os.clock() + shakeLen
	elseif kind == "gust" then
		playGust(a, b)
	elseif kind == "end" then
		endCutscene(a)
	elseif kind == "summary" then
		summaryData = a
	end
end)

player:GetAttributeChangedSignal("Lang"):Connect(setSkipText)

-- จอดำคั่นตั้งแต่เข้าเกมจนคัทซีนเปิดคืนเริ่ม: หน้าโหลดหายแล้วไม่เห็นในร้านแวบหนึ่งก่อนคัทซีน
-- (อยู่ใต้หน้าโหลด DisplayOrder 999) Server ตอบ "nocutscene" = ไม่มีคัทซีนให้ดู -> เอาจอดำออก
local preroll = true
setPrompts(false)
gui.Enabled = true
fade.BackgroundTransparency = 0
skipBtn.Visible = false
skipHint.Visible = false
barTop.Position = UDim2.fromScale(0, 0)
barBottom.Position = UDim2.fromScale(0, 1)
local function endPreroll()
	if not preroll then
		return
	end
	preroll = false
	skipBtn.Visible = true
	skipHint.Visible = true
	if not active then
		setPrompts(true)
		local t = TweenService:Create(fade, TweenInfo.new(0.6), { BackgroundTransparency = 1 })
		t:Play()
		t.Completed:Wait()
		if not active then
			gui.Enabled = false
		end
	end
end
remote.OnClientEvent:Connect(function(kind: string)
	if kind == "start" then
		preroll = false
		skipBtn.Visible = true
		skipHint.Visible = true
	elseif kind == "nocutscene" or kind == "end" then
		task.spawn(endPreroll)
	end
end)
-- กันค้าง: ไม่มีอะไรตอบกลับเลย
task.delay(120, function()
	endPreroll()
end)

-- บอก Server ว่าโหลดเสร็จแล้ว (หน้าโหลดหาย) ให้เริ่มคัทซีนเปิดคืนได้
task.spawn(function()
	local pg = player:WaitForChild("PlayerGui")
	-- หน้าโหลดอาจยังไม่ถูกสร้างตอนสคริปต์นี้เริ่ม: รอให้โผล่ก่อน (ไม่งั้นบอก ready ทั้งที่ยังโหลดอยู่ คัทซีนไปเล่นใต้หน้าโหลด)
	pg:WaitForChild("RuralLoadingScreen", 8)
	local t0 = os.clock()
	while os.clock() - t0 < 90 do
		local ls = pg:FindFirstChild("RuralLoadingScreen")
		-- LoadReady = หน้าโหลดถึง 100% แล้ว (ค้างรอคนอื่นต่อที่หน้าโหลด ไม่ต้องรอให้หายก่อน)
		if (not ls or not (ls :: ScreenGui).Enabled or player:GetAttribute("LoadReady") == true) and player.Character then
			break
		end
		task.wait(0.25)
	end
	task.wait(0.5)
	remote:FireServer("ready")
end)
