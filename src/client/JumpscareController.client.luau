-- JumpscareController.client.luau
-- ผีหลอกเต็มจอตอนเติมน้ำมันให้ผี (TriggerJumpscare: anomalyKey, model)
--   ใช้ตัวผีจริงจากฉาก (หัวคนขับ/ผีซ้อนท้าย/ผีตานี/หุ่นไล่กา) Clone ใส่ ViewportFrame แล้วพุ่งเข้าหาจอ
--   + เสียงหลอน + สีจอ + เอฟเฟกต์เฉพาะของผีแต่ละแบบ (เลือดหยด, ขาวดำ, ฟ้าแลบ ...)
-- เสียงทุกตัวอยู่ใน SoundGroup SFX (ปรับระดับได้จากหน้าตั้งค่า)

local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local TriggerJumpscare = remotes:WaitForChild("TriggerJumpscare") :: RemoteEvent

local SND = {
	Jumpscare_1 = "rbxassetid://105012119508747",
}

-- เอฟเฟกต์ของผีแต่ละแบบ
--   focus = แบบที่จะเอามาโชว์ ("head" หัวคนขับ, "passenger", "tani", "scarecrow", "body" ทั้งตัวคนขับ)
--   tint = สีจอ  extra = เอฟเฟกต์พิเศษ
-- สีจอตอนผีฉากหลอก: แดงแบบนางรำทุกตัว (ผู้ใช้ 2026-11-16 "ให้เป็นสีแดงเหมือนผีนางรำให้หมด")
local SCENERY_RED = Color3.fromRGB(110, 10, 40)
local FX = {
	Anomaly_Headless = { focus = "passenger", tint = Color3.fromRGB(140, 0, 0), extra = "blood" },
	Anomaly_Cemetery = { focus = "head", tint = Color3.fromRGB(60, 60, 60), extra = "grey" },
	Anomaly_WheelHair = { focus = "head", tint = Color3.fromRGB(20, 10, 10), extra = "hair" },
	Anomaly_NeckTwist = { focus = "head", tint = Color3.fromRGB(110, 0, 0), spin = true },
	Anomaly_CreepySmile = { focus = "head", tint = Color3.fromRGB(90, 0, 20) },
	Anomaly_MonkRadio = { focus = "head", tint = Color3.fromRGB(50, 50, 55), extra = "static" },
	-- ผีตานี / หุ่นไล่กา: ตัวจริงเป็น MeshPart ที่ ViewportFrame วาดไม่ขึ้น ใช้หน้าหลอนของลูกค้าแทน (เสียง/สีจอยังเป็นของตัวเอง)
	Anomaly_Tani = { focus = "head", tint = Color3.fromRGB(20, 80, 30) },
	Anomaly_Scarecrow = { focus = "head", tint = Color3.fromRGB(90, 40, 0) },
	-- ผีฉาก (client/SceneryGhostWatch: มองค้างนาน = พุ่งใส่หน้าคนที่มองคนเดียว)
	Scenery_Tani = { focus = "rigged", tint = SCENERY_RED },
	Scenery_Scarecrow = { focus = "scarecrow", tint = SCENERY_RED },
	-- เงาหลังต้นไทรเป็นร่างมีกระดูก (ghost_shadow) แล้ว: rigged = โคลนตัวที่โผล่อยู่ (ท่าเดียวกัน) · ยังเป็นเงาเดิม (Part) = shadow
	Scenery_Shadow = { focus = "rigged", tint = SCENERY_RED },
	Scenery_HutShadow = { focus = "rigged", tint = SCENERY_RED },
	-- กองกอย (server/Kongkoi เห็นกันทุกคน): ร่างชั่วคราวเป็น Part มีกระดูก "head" ในหัวให้เล็งหน้า
	Scenery_Kongkoi = { focus = "rigged", tint = SCENERY_RED },
	-- ผีโพง (server/PhiPhong แพทเทิร์นไฟดับที่ 2): โทนเขียวซีดตามแสงจมูก มีกระดูก "head" ในหัว
	Scenery_PhiPhong = { focus = "rigged", tint = Color3.fromRGB(28, 95, 38) },
	-- ผีพรายจำแลง (server/Doppelganger): ร่างปลอมเป็นเพื่อน มีกระดูก "head" บน DriverNPC
	Scenery_Doppelganger = { focus = "rigged", tint = SCENERY_RED },
	-- ผีฉากแบบมีกระดูก (AnomalyManager.RIGGED_SCENERY): ตัวผีที่โผล่อยู่ส่งมาเป็น source
	Scenery_Dancer = { focus = "rigged", tint = SCENERY_RED },
	Scenery_MaeNak = { focus = "rigged", tint = SCENERY_RED },
	Scenery_Kuman = { focus = "rigged", tint = SCENERY_RED },
	Scenery_Child = { focus = "rigged", tint = SCENERY_RED },
	Scenery_Shroud = { focus = "rigged", tint = SCENERY_RED },
	Scenery_Krasue = { focus = "rigged", tint = SCENERY_RED },
	Scenery_Pop = { focus = "rigged", tint = SCENERY_RED },
	Scenery_ShadowRun = { focus = "rigged", tint = SCENERY_RED },
	Scenery_Pret = { focus = "rigged", tint = SCENERY_RED },
	Scenery_Krahang = { focus = "rigged", tint = SCENERY_RED },
	-- ผีใหญ่บุกประชิด (server/BigEvents): source = กลุ่มผีที่กำลังเดินอยู่
	Big_Krasue = { focus = "rigged", tint = Color3.fromRGB(170, 20, 0) },
	Big_Pret = { focus = "rigged", tint = Color3.fromRGB(50, 40, 30) },
	Big_Saming = { focus = "rigged", tint = Color3.fromRGB(95, 25, 15) }, -- เสือสมิง: โคลนตัวเสือจริงเล็งตรงหน้าผ่าน EyeAnchor
	Big_MaeNak = { focus = "rigged", tint = Color3.fromRGB(60, 70, 80) }, -- แม่นาค (server/MaeNakEvent): โคลนกลุ่ม เล็งหน้าผู้หญิง
	-- ป้ายผี (server/RobuxShop): มีคนซื้อแกล้ง กระสือโผล่หลอกทุกคนในห้อง (source = แม่แบบ GhostModels.Krasue)
	Prank_Poster = { focus = "rigged", tint = Color3.fromRGB(170, 20, 0) },
	Big_Funeral = { focus = "rigged", tint = Color3.fromRGB(200, 200, 190), extra = "grey" },
	Big_Pop = { focus = "rigged", tint = Color3.fromRGB(90, 0, 10) },
	-- ผีเดินมาซื้อทั้งร่าง (source = ตัวผี) / เปิดแผงตอนผียังวนอยู่หน้าร้าน (source = กลุ่มผี GhostLinger)
	Anomaly_GhostWalkIn = { focus = "rigged", tint = Color3.fromRGB(120, 0, 20) },
	Linger_Scare = { focus = "rigged", tint = Color3.fromRGB(110, 0, 0) },
	Anomaly_TaKhon = { focus = "rider", tint = Color3.fromRGB(130, 0, 0) },
	Anomaly_MirrorGhost = { focus = "passenger", tint = Color3.fromRGB(40, 60, 70) },
	Anomaly_BloodFuel = { focus = "head", tint = Color3.fromRGB(150, 0, 0), extra = "blood" },
	Anomaly_BurnedCorpse = { focus = "head", tint = Color3.fromRGB(165, 35, 0) },
	Anomaly_ShoulderChild = { focus = "passenger", tint = Color3.fromRGB(110, 15, 35) },
	Anomaly_ShroudPickup = { focus = "passenger", tint = Color3.fromRGB(190, 190, 180), extra = "grey" }, -- ศพห่อผ้าท้ายกระบะ (GhostPassengerModel)
	Anomaly_BackFeet = { focus = "head", tint = Color3.fromRGB(95, 10, 10) }, -- ผีเท้ากลับหลัง (หน้าหลอนของลูกค้า)
	Anomaly_Shadow = { focus = "shadow_driver", tint = Color3.fromRGB(24, 42, 68) }, -- คนเงาดำ (ร่างดำสนิท + ตาขาวอมฟ้าเรืองแสง)
	Anomaly_Relatives = { focus = "relative", tint = Color3.fromRGB(72, 84, 88), extra = "grey" }, -- ญาติมารับ (หน้าผีชุดขาวผิวซีด)
	Anomaly_Faceless = { focus = "head", tint = Color3.fromRGB(95, 20, 20), extra = "grey" }, -- คนไร้หน้า (ตอนหลอกสวมหน้าผีจริงผ่าน FACE_SWAP เหมือนตัวอื่น)
	Anomaly_CarryHead = { focus = "carried_head", tint = Color3.fromRGB(78, 92, 86), extra = "grey" }, -- ลูกค้าหิ้วหัว (หัวผีหน้าซีดในมือลอยพุ่งเข้าจอ)
	Anomaly_Flies = { focus = "head", tint = Color3.fromRGB(55, 85, 35) }, -- ฝูงแมลงวันตอม (โทนเขียวหม่น)
	Anomaly_LongNeck = { focus = "head", tint = Color3.fromRGB(85, 25, 45) }, -- ผีคอยาว
	Anomaly_Puppet = { focus = "head", tint = Color3.fromRGB(95, 95, 105), extra = "grey" }, -- หุ่นเชิดสายสิญจน์
	Anomaly_PrayBack = { focus = "head", tint = Color3.fromRGB(125, 95, 35) }, -- ผีพนมมือสวนกลับ (โทนเทียนหม่น)
	Anomaly_FieldEyes = { focus = "head", tint = Color3.fromRGB(35, 45, 55), extra = "grey" }, -- ฝูงดวงตาในทุ่งนา
	Anomaly_Contorted = { focus = "head", tint = Color3.fromRGB(68, 22, 78) }, -- ผีร่างบิด
	Anomaly_NoUmbrella = { focus = "head", tint = Color3.fromRGB(200, 210, 255), extra = "lightning" },
}
local DEFAULT_FX = { focus = "head", tint = Color3.fromRGB(120, 0, 0) }

-- ---------------------------------------------------------------- เสียง
local SCARE_VOLUME = 7 -- เสียงผีหลอกที่เจ้าของเกมอัปโหลด (สูงสุด 10, กลุ่ม SFX ถูกหารครึ่งอยู่แล้ว)
local sfxGroup = SoundService:FindFirstChild("SFX")

-- ---------------------------------------------------------------- UI
local gui = Instance.new("ScreenGui")
gui.Name = "Jumpscare"
gui.IgnoreGuiInset = true
gui.ScreenInsets = Enum.ScreenInsets.None -- เต็มจอจริงถึงขอบ (มือถือมีติ่ง/ขอบโค้ง: ค่าเริ่มต้นถูกบีบไว้ใน safe area เหลือแถบเกินขอบ)
gui.ResetOnSpawn = false
gui.DisplayOrder = 15
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Enabled = false
gui.Parent = localPlayer:WaitForChild("PlayerGui")

local bg = Instance.new("Frame")
bg.Size = UDim2.fromScale(1, 1)
bg.BackgroundColor3 = Color3.new(0, 0, 0)
bg.BorderSizePixel = 0
bg.ZIndex = 1
bg.Parent = gui

local vp = Instance.new("ViewportFrame")
vp.Name = "Face"
vp.Size = UDim2.fromScale(1, 1)
vp.BackgroundTransparency = 1
vp.ZIndex = 3 -- ผีอยู่เหนือชั้นสีจอ (tintFrame): เดิมสีจอทับหน้าผี 40% จนเห็นแต่สีแดง (2026-11-28)
vp.Ambient = Color3.fromRGB(120, 110, 110)
vp.LightColor = Color3.fromRGB(255, 220, 200)
vp.LightDirection = Vector3.new(0.3, -0.6, -1)
vp.Parent = gui
local vpCam = Instance.new("Camera")
vpCam.FieldOfView = 60
vpCam.Parent = vp
vp.CurrentCamera = vpCam

local tintFrame = Instance.new("Frame")
tintFrame.Size = UDim2.fromScale(1, 1)
tintFrame.BorderSizePixel = 0
tintFrame.BackgroundTransparency = 1
tintFrame.ZIndex = 2 -- สีจอเป็นพื้นหลังของผี (ใต้ vp) · ตัวผีได้โทนสีอ่อนๆ ผ่าน vp.ImageColor3 แทน
tintFrame.Parent = gui

-- เลือดหยดจากขอบบน
local drips = Instance.new("Frame")
drips.Size = UDim2.fromScale(1, 1)
drips.BackgroundTransparency = 1
drips.ZIndex = 4
drips.Parent = gui

-- ขอบมืดบีบสายตาเข้ากลางหน้าผี (Vignette) + แถบภาพกระตุก/แฟลชเย็นตอนจังหวะโผล่ (ไม่มีเลือดเพิ่ม ปลอดภัยตามกฎข้อ 0)
local vignette = Instance.new("Frame")
vignette.Name = "Vignette"
vignette.Size = UDim2.fromScale(1, 1)
vignette.BackgroundTransparency = 1
vignette.ZIndex = 4
vignette.Parent = gui
for _, edge in ipairs({
	{ rot = 90, pos = UDim2.fromScale(0, 0), size = UDim2.fromScale(1, 0.42) },
	{ rot = -90, pos = UDim2.fromScale(0, 0.58), size = UDim2.fromScale(1, 0.42) },
	{ rot = 0, pos = UDim2.fromScale(0, 0), size = UDim2.fromScale(0.36, 1) },
	{ rot = 180, pos = UDim2.fromScale(0.64, 0), size = UDim2.fromScale(0.36, 1) },
}) do
	local f = Instance.new("Frame")
	f.Position = edge.pos
	f.Size = edge.size
	f.BackgroundColor3 = Color3.new(0, 0, 0)
	f.BorderSizePixel = 0
	f.Parent = vignette
	local g = Instance.new("UIGradient")
	g.Rotation = edge.rot
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.04),
		NumberSequenceKeypoint.new(0.45, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	g.Parent = f
end

local flickerBars = Instance.new("Frame")
flickerBars.Name = "FlickerBars"
flickerBars.Size = UDim2.fromScale(1, 1)
flickerBars.BackgroundTransparency = 1
flickerBars.Visible = false
flickerBars.ZIndex = 5
flickerBars.Parent = gui
local glitchStrips: { Frame } = {}
for i = 1, 4 do
	local bar = Instance.new("Frame")
	bar.Name = "Strip" .. i
	bar.Size = UDim2.new(1, 0, 0, 6)
	bar.BackgroundColor3 = if i % 2 == 0 then Color3.fromRGB(190, 205, 198) else Color3.fromRGB(6, 6, 8)
	bar.BackgroundTransparency = 0.72
	bar.BorderSizePixel = 0
	bar.Parent = flickerBars
	table.insert(glitchStrips, bar)
end

local strobeFrame = Instance.new("Frame")
strobeFrame.Name = "Strobe"
strobeFrame.Size = UDim2.fromScale(1, 1)
strobeFrame.BackgroundColor3 = Color3.fromRGB(215, 228, 222)
strobeFrame.BackgroundTransparency = 1
strobeFrame.BorderSizePixel = 0
strobeFrame.ZIndex = 6
strobeFrame.Parent = gui

local grey = Instance.new("ColorCorrectionEffect")
grey.Name = "JumpscareGrade"
grey.Enabled = false
grey.Parent = Lighting

-- ---------------------------------------------------------------- ผีลูกค้าที่ร่างจริงเป็นคน: จอหลอกใช้หน้าผีแทน (ผู้ใช้ 2026-11-26)
--   ป้ายมรณะ / วิทยุสวดศพ / น้ำมันเลือด / เท้ากลับหลัง / คอหมุน ไม่มีร่างผีของตัวเอง เดิมจอหลอกเลยเป็นหน้าลูกค้าธรรมดา
--   ร่างผีจาก ReplicatedStorage.GhostModels (กระดูกชุดเดียวกับชาวบ้าน วางทับตัวจริงได้พอดี) เลือกตามตัวละครลูกค้า (attribute Char)
local FACE_SWAP: { [string]: { [string]: string } } = {
	Anomaly_Cemetery = { human_base = "ghost_funeral_elder_man", human_female = "ghost_funeral_woman", human_elder_male = "ghost_funeral_elder_man", human_elder_female = "ghost_funeral_elder_woman", human_child = "ghost_child", human_ajarn_dam = "ghost_funeral_elder_man" },
	Anomaly_MonkRadio = { human_base = "ghost_shroud", human_female = "ghost_funeral_woman", human_elder_male = "ghost_shroud", human_elder_female = "ghost_funeral_elder_woman", human_child = "ghost_child", human_ajarn_dam = "ghost_shroud" },
	Anomaly_BloodFuel = { human_base = "ghost_funeral_elder_man", human_female = "ghost_mirror", human_elder_male = "ghost_funeral_elder_man", human_elder_female = "ghost_mirror", human_child = "ghost_child", human_ajarn_dam = "ghost_funeral_elder_man" },
	Anomaly_BackFeet = { human_base = "ghost_shroud", human_female = "ghost_mirror", human_elder_male = "ghost_shroud", human_elder_female = "ghost_mirror", human_child = "ghost_child", human_ajarn_dam = "ghost_shroud" },
	Anomaly_Relatives = { human_base = "ghost_funeral_man", human_female = "ghost_funeral_woman", human_elder_male = "ghost_funeral_elder_man", human_elder_female = "ghost_funeral_elder_woman", human_child = "ghost_funeral_woman", human_ajarn_dam = "ghost_funeral_elder_man" },
	Anomaly_NeckTwist = { human_base = "ghost_funeral_elder_man", human_female = "ghost_funeral_woman", human_elder_male = "ghost_funeral_elder_man", human_elder_female = "ghost_funeral_elder_woman", human_child = "ghost_child", human_ajarn_dam = "ghost_funeral_elder_man" },
	Anomaly_Faceless = { human_base = "ghost_shroud", human_female = "ghost_mirror", human_elder_male = "ghost_funeral_elder_man", human_elder_female = "ghost_funeral_elder_woman", human_child = "ghost_child", human_ajarn_dam = "ghost_shroud" },
	Anomaly_CarryHead = { human_base = "ghost_funeral_man", human_female = "ghost_mirror", human_elder_male = "ghost_funeral_elder_man", human_elder_female = "ghost_funeral_elder_woman", human_child = "ghost_child", human_ajarn_dam = "ghost_funeral_elder_man" },
	Anomaly_Flies = { human_base = "ghost_funeral_elder_man", human_female = "ghost_funeral_elder_woman", human_elder_male = "ghost_funeral_elder_man", human_elder_female = "ghost_funeral_elder_woman", human_child = "ghost_child", human_ajarn_dam = "ghost_funeral_elder_man" },
	Anomaly_LongNeck = { human_base = "ghost_shroud", human_female = "ghost_tani", human_elder_male = "ghost_funeral_elder_man", human_elder_female = "ghost_funeral_elder_woman", human_child = "ghost_child", human_ajarn_dam = "ghost_shroud" },
	Anomaly_Puppet = { human_base = "ghost_funeral_man", human_female = "ghost_funeral_woman", human_elder_male = "ghost_funeral_elder_man", human_elder_female = "ghost_funeral_elder_woman", human_child = "ghost_child", human_ajarn_dam = "ghost_funeral_man" },
	Anomaly_PrayBack = { human_base = "ghost_shroud", human_female = "ghost_funeral_woman", human_elder_male = "ghost_funeral_elder_man", human_elder_female = "ghost_funeral_elder_woman", human_child = "ghost_child", human_ajarn_dam = "ghost_shroud" },
	Anomaly_FieldEyes = { human_base = "ghost_shadow", human_female = "ghost_mirror", human_elder_male = "ghost_funeral_elder_man", human_elder_female = "ghost_funeral_elder_woman", human_child = "ghost_child", human_ajarn_dam = "ghost_shadow" },
	Anomaly_Contorted = { human_base = "ghost_funeral_man", human_female = "ghost_mirror", human_elder_male = "ghost_funeral_elder_man", human_elder_female = "ghost_funeral_elder_woman", human_child = "ghost_child", human_ajarn_dam = "ghost_funeral_man" },
	-- ผีพรายจำแลง: ร่างปลอมเป็นเพื่อน (HumanNPC ตัวเดียวกับลูกค้า) ตอนหลอกเผยหน้าผีจริง (ผู้ใช้ 2026-12-16)
	Scenery_Doppelganger = { human_base = "ghost_shadow", human_female = "ghost_shadow", human_elder_male = "ghost_shadow", human_elder_female = "ghost_shadow", human_child = "ghost_shadow", human_ajarn_dam = "ghost_shadow" }, -- ผู้ใช้เลือกตัวเงาดำทุกร่าง
}
local function swapBody(key: string?, driver: Instance): Model?
	local set = key and FACE_SWAP[key]
	local pool = ReplicatedStorage:FindFirstChild("GhostModels")
	local dRoot = driver:FindFirstChild("RootPart")
	if not (set and pool and dRoot and dRoot:IsA("BasePart") and driver:GetAttribute("Human") == true) then
		return nil
	end
	local char = driver:GetAttribute("Char")
	local name = set[char :: any] or set.human_base
	local tpl = pool:FindFirstChild(name)
	if not (tpl and tpl:IsA("Model")) then
		return nil
	end
	local c = tpl:Clone()
	local gRoot = c:FindFirstChild("RootPart")
	if not (gRoot and gRoot:IsA("BasePart")) then
		c:Destroy()
		return nil
	end
	c:SetAttribute("GhostName", name)
	c:SetAttribute("FaceSwap", true)
	c:PivotTo(dRoot.CFrame * gRoot.CFrame:ToObjectSpace(c:GetPivot()))
	-- ท่าเดียวกับลูกค้าตอนนี้ (นั่งขับ / ยืน) หน้าตรงไปข้างหน้า
	local pose: { [string]: CFrame } = {}
	for _, d in ipairs(driver:GetChildren()) do
		if d == dRoot then
			for _, b in ipairs(d:GetDescendants()) do
				if b:IsA("Bone") then
					pose[b.Name] = b.Transform
				end
			end
		end
	end
	for _, b in ipairs(c:GetDescendants()) do
		if b:IsA("Bone") and pose[b.Name] then
			b.Transform = if b.Name == "neck" or b.Name == "head" then CFrame.identity else pose[b.Name]
		end
	end
	return c
end

-- ---------------------------------------------------------------- เลือกตัวผีมาใส่จอ
local function ghostModel(key: string?, focus: string, source: Instance?): (Model?, BasePart?, { Instance })
	-- เงาหลังต้นไทรที่ยังเป็นเงาเดิม (Part ไม่มีกระดูก: ยังไม่ได้นำเข้า ghost_shadow) ใช้แบบเดิม
	if (key == "Scenery_Shadow" or key == "Scenery_HutShadow") and focus == "rigged" and source and not source:FindFirstChildWhichIsA("Bone", true) then
		focus = "shadow"
	end
	local m = Instance.new("Model")
	local focusPart: BasePart? = nil
	local roots: { Instance } = {} -- ของจริงในฉากที่ถูก Clone มา (ตอนเผยร่างผีในฉาก: ซ่อนของจริงไว้)
	local function addClone(inst: Instance)
		table.insert(roots, inst)
		local c = inst:Clone()
		-- ชาวบ้านแบบใหม่ (กระดูก): ท่าที่กำลังเล่นอยู่ไม่ติดมากับ Clone -> คัดลอก Transform ของกระดูกทีละท่อน
		local srcList, dstList = inst:GetDescendants(), c:GetDescendants()
		if #srcList == #dstList then
			for i, sd in ipairs(srcList) do
				local dd = dstList[i]
				if sd:IsA("Bone") and dd:IsA("Bone") then
					dd.Transform = sd.Transform
				end
			end
		end
		-- ผีหันหัวกลับ: ใช้หัวที่หมุนแล้ว (TwistedHead) แทนหัวจริง
		local twisted = c:FindFirstChild("TwistedHead", true)
		if twisted and twisted.Parent then
			local orig = twisted.Parent:FindFirstChild("Head")
			if orig then
				orig:Destroy()
			end
			twisted.Name = "Head"
		end
		for _, d in ipairs(c:GetDescendants()) do
			-- ตากองกอยโตตามระยะในฉาก (client/KongkoiAnim placeEyes): ในจอหลอกเห็นหน้าชิด ย่อกลับขนาดปกติ
			local eyeBase = d:GetAttribute("EyeBase")
			if d:IsA("BasePart") and type(eyeBase) == "number" then
				local grow = d.Size.X - eyeBase
				d.CFrame *= CFrame.new(-((d:GetAttribute("EyeSide") :: number?) or 0) * grow * 0.3, 0, grow * 0.4)
				d.Size = Vector3.one * eyeBase
			end
			if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("Sound") or d:IsA("BillboardGui") or d:IsA("ParticleEmitter") or d:IsA("Light") then
				d:Destroy()
			elseif d:HasTag("GhostOnly") or d:HasTag("NormalOnly") then
				-- ตอนผีหลอกเห็นร่างจริงเสมอ (ไม่ต้องพนมมือ): ของผีแสดง ของปกติที่ผีบังไว้ซ่อน
				local prop = d:GetAttribute("VeilProp")
				local value = if d:HasTag("GhostOnly") then d:GetAttribute("VeilShow") else d:GetAttribute("VeilHide")
				if type(prop) == "string" and value ~= nil then
					(d :: any)[prop] = value
				end
				d:RemoveTag("GhostOnly")
				d:RemoveTag("NormalOnly")
			end
		end
		c.Parent = m
		return c
	end
	-- rigged ghost (GhostNPC): skinned mesh parts are placed at the origin, so focus on an invisible marker at a bone
	local function boneFocus(c: Instance, boneName: string): BasePart?
		-- ชื่อกระดูกไม่สนตัวพิมพ์: กระสือ (GhostModels.Krasue) ใช้ "Head" ตัวใหญ่ ไม่งั้นป้ายผีหลอกขึ้นจอแดงเปล่า (2026-11-28)
		local want = string.lower(boneName)
		-- PosedFocus (ผีโพงคลาน): ท่าห่างจากท่าพักมาก (หัวต่ำลง ~2.5 studs) -> เล็งตามท่าที่คัดลอกมา (CFrame * Transform ไล่จากชิ้นเมช)
		--   ผีตัวอื่นเล็งกระดูกท่าพักแบบเดิมที่ผู้ใช้ชอบแล้ว (CLING_LIVE_FRAME)
		local posedFocus = c:GetAttribute("PosedFocus") == true
		for _, d in ipairs(c:GetDescendants()) do
			if d:IsA("Bone") and string.lower(d.Name) == want then
				local p = Instance.new("Part")
				p.Name = "FocusMarker"
				p.Size = Vector3.new(0.6, 0.6, 0.6)
				p.Transparency = 1
				p.Anchored = true
				p.CanCollide = false
				p.CanQuery = false
				local cf = d.WorldCFrame
				if posedFocus then
					local chain: { Bone } = {}
					local b: Instance? = d
					while b and b:IsA("Bone") do
						table.insert(chain, 1, b)
						b = b.Parent
					end
					if b and b:IsA("BasePart") then
						cf = b.CFrame
						for _, x in ipairs(chain) do
							cf = cf * x.CFrame * x.Transform
						end
					end
				end
				p.CFrame = cf
				p.Parent = c
				return p
			end
		end
		return nil
	end
	local anomalyProps = Workspace:FindFirstChild("AnomalyProps")
	-- ผีพรายจำแลง: ร่างผีจาก GhostModels แทนหน้าเพื่อนที่มันปลอมมา (ท่า/ทิศเดียวกับตัวในฉาก)
	local doppelDriver = if key == "Scenery_Doppelganger" and focus == "rigged" and source then source:FindFirstChild("DriverNPC") else nil
	local doppelGhost = if doppelDriver then swapBody(key, doppelDriver) else nil
	if doppelDriver and doppelGhost then
		table.insert(roots, doppelDriver)
		doppelGhost.Parent = m
		focusPart = boneFocus(doppelGhost, "head")
	elseif focus == "tani" and anomalyProps and anomalyProps:FindFirstChild("PhiTaniGhostModel") then
		local c = addClone(anomalyProps.PhiTaniGhostModel)
		for _, d in ipairs(c:GetDescendants()) do
			if d:IsA("BasePart") and d.Name ~= "RootPart" then
				d.Transparency = 0
			end
		end
		focusPart = boneFocus(c, "head")
	elseif focus == "tani" and anomalyProps and anomalyProps:FindFirstChild("PhiTaniGhost") then
		local c = addClone(anomalyProps.PhiTaniGhost)
		for _, d in ipairs(c:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Transparency = 0
			end
		end
		focusPart = c:FindFirstChild("TaniHead", true) :: BasePart?
	elseif focus == "shadow" and anomalyProps and anomalyProps:FindFirstChild("BanyanShadowAnomaly") then
		local c = addClone(anomalyProps.BanyanShadowAnomaly)
		for _, d in ipairs(c:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Transparency = if string.find(d.Name, "Eye") then 0 else 0.05
			end
		end
		focusPart = c:FindFirstChild("ShadowHead", true) :: BasePart?
	elseif focus == "scarecrow" and anomalyProps and (anomalyProps:FindFirstChild("ScarecrowApparition") or anomalyProps:FindFirstChild("Scarecrow")) then
		local c = addClone(anomalyProps:FindFirstChild("ScarecrowApparition") or anomalyProps.Scarecrow)
		for _, d in ipairs(c:GetDescendants()) do
			if d:IsA("BasePart") and d.Transparency > 0 and d.Transparency < 1 then
				d.Transparency = 0
			end
		end
		-- ชิ้นล่องหน (กล่องป้ายเดิม) ทำให้กรอบเพี้ยน เอาออก
		for _, d in ipairs(c:GetDescendants()) do
			if d:IsA("BasePart") and d.Transparency >= 1 then
				d:Destroy()
			end
		end
		-- โฟกัสส่วนบนของหุ่น (หัว)
		local best: BasePart? = nil
		for _, d in ipairs(c:GetDescendants()) do
			if d:IsA("BasePart") and (not best or d.Position.Y > best.Position.Y) and d.Transparency < 1 then
				best = d
			end
		end
		focusPart = best
	elseif focus == "rigged" and source then
		local c = addClone(source)
		if c:GetAttribute("GhostName") == "Pop" or c.Name == "Pop" then
			c:SetAttribute("GhostName", "Pop")
			c:SetAttribute("GhostClip", "PossessedSnap")
			c:SetAttribute("GhostClipT0", Workspace:GetServerTimeNow())
		elseif not c:GetAttribute("GhostClip") and source:GetAttribute("GhostClip") then
			c:SetAttribute("GhostClip", source:GetAttribute("GhostClip"))
			c:SetAttribute("GhostClipT0", Workspace:GetServerTimeNow())
		end
		-- กุมารทอง: ท่าของตัวเอง (giggle / run) เป็นท่า Animator ที่ ViewportFrame เล่นไม่ได้ ตัวเลยยืนแข็ง (ผู้ใช้ 2026-11-13)
		-- -> กรีดร้องแบบ mocap (GhostClipData.kuman_scream) ที่ GhostAnimRunner เขียนกระดูกในจอหลอกได้
		-- (ผีฉาก: c คือตัวกุมาร / วิ่งวนรอบร้าน GhostLinger: c คือกลุ่ม ตัวกุมารอยู่ข้างใน)
		local list = c:GetDescendants()
		table.insert(list, c)
		local kumanRig: Model? = nil
		for _, k in ipairs(list) do
			if k:IsA("Model") and (k:GetAttribute("GhostName") == "ghost_kuman_thong" or k.Name == "ghost_kuman_thong") then
				k:SetAttribute("GhostName", "ghost_kuman_thong")
				k:SetAttribute("GhostClip", "kuman_scream")
				k:SetAttribute("GhostClipT0", Workspace:GetServerTimeNow())
				kumanRig = k
			end
		end
		local boneName = source:GetAttribute("FocusBone")
		if key == "Big_Saming" then
			-- เสือสมิง: รีเซ็ตท่ากระดูกให้หน้าตรงกับ EyeAnchor แล้วเล็งตรงหน้าเสือ (หัวเมชเอียง +X ~18° จาก LookVector)
			for _, d in ipairs(c:GetDescendants()) do
				if d:IsA("Bone") then
					d.Transform = CFrame.identity
				end
			end
			local samingModel = c:FindFirstChild("Saming")
			local prim = if samingModel and samingModel:IsA("Model") then samingModel.PrimaryPart else c:FindFirstChild("RootPart", true)
			local anchor = c:FindFirstChild("EyeAnchor", true)
			local sAttr = source:GetAttribute("Scale")
			local s = if type(sAttr) == "number" then sAttr else 2
			if prim and prim:IsA("BasePart") and anchor and anchor:IsA("BasePart") then
				-- ทิศหน้าเสือแท้จริง (หัวเมชเอียง +X ~27° จาก LookVector) + เล็งชิดเฉพาะหน้า (ไม่เห็นลำตัว)
				local look = (prim.CFrame.LookVector * 0.89 + prim.CFrame.RightVector * 0.45).Unit
				local eyeAt = anchor.Position + Vector3.new(0, -0.18 * s, 0)
				local p = Instance.new("Part")
				p.Name = "FocusMarker"
				p.Size = Vector3.one * (0.64 * s)
				p.Transparency = 1
				p.Anchored = true
				p.CanCollide = false
				p.CanQuery = false
				p.CFrame = CFrame.lookAt(eyeAt, eyeAt + look)
				p:SetAttribute("TightFace", true)
				p.Parent = c
				focusPart = p
			else
				focusPart = boneFocus(c, "head")
			end
		else
			focusPart = boneFocus(kumanRig or c, if type(boneName) == "string" then boneName else "head")
		end
		-- ท่ากรีดร้องย้ายหัวไปจากตอนโคลน: กล้องตามหัวจริงทุกเฟรม (เดิมเล็งที่เดิม = เห็นไหล่ / จอแดงเปล่า 2026-11-28)
		if kumanRig and focusPart then
			focusPart:SetAttribute("FollowHead", true)
		end
		-- ผีตัวใหญ่ (เปรตสูง 12 studs ขึ้นไป): กล้องถอยตามขนาดตัว ไม่งั้นระยะ 1.3 studs จากหัวอยู่ในหัวพอดี = เห็นแต่สีจอ (2026-11-28)
		--   วัดจากกระดูก: หัวสูงจากกระดูกต่ำสุดเท่าไหร่ เทียบคนปกติ 5.3 (เล็กกว่าคนไม่ย่อ: ใช้ระยะเดิม)
		if focusPart and key ~= "Big_Saming" then
			local headBone: Bone? = nil
			local minY = math.huge
			for _, d in ipairs(c:GetDescendants()) do
				if d:IsA("Bone") then
					minY = math.min(minY, d.WorldPosition.Y)
					if string.lower(d.Name) == "head" then
						headBone = d
					end
				end
			end
			if headBone and minY < math.huge then
				if c:FindFirstChild("Windpipe", true) then
					-- กระสือ: เห็นแค่หน้า (CLAUDE.md: ห้ามทำให้ส่วนใต้คอโจ่งแจ้งขึ้น) เล็งระดับตา 0.42 เหนือกระดูก Head
					--   กล้องใกล้ขึ้น (FaceOnly: ระยะ 1.7 เท่า) ขอบล่างจอ = คาง · สีจอยังทับตัวผีเหมือนเดิม
					local k = math.max(0.5, (headBone.WorldPosition.Y - minY) / 1.81)
					focusPart.Size = Vector3.one * 0.6 * k
					focusPart.CFrame += Vector3.new(0, 0.42 * k, 0)
					focusPart:SetAttribute("FaceOnly", true)
				else
					local scale = math.max(1, (headBone.WorldPosition.Y - minY) / 5.3)
					focusPart.Size = Vector3.one * 0.6 * scale
				end
			end
		end
	elseif source then
		if focus == "rider" and source:FindFirstChild("GhostRiderModel") then
			local c = addClone(source.GhostRiderModel)
			focusPart = boneFocus(c, "head")
		elseif focus == "shadow_driver" then
			local driver = source:FindFirstChild("DriverNPC")
			if driver then
				local c = addClone(driver)
				local dbl = c:FindFirstChild("GhostDouble")
				local rig: Instance = if dbl and dbl:IsA("Model") then dbl else c
				local gRoot = rig:FindFirstChild("RootPart") :: BasePart?
				local chain: { Bone } = {}
				for _, d in ipairs(rig:GetDescendants()) do
					if d:IsA("Bone") and string.lower(d.Name) == "head" then
						local b: Instance? = d
						while b and b:IsA("Bone") do
							table.insert(chain, 1, b)
							b = b.Parent
						end
						break
					end
				end
				if gRoot and #chain > 0 then
					local rest, posed = CFrame.identity, CFrame.identity
					for _, b in ipairs(chain) do
						rest = rest * b.CFrame
						posed = posed * b.CFrame * b.Transform
					end
					local headCF = gRoot.CFrame * posed
					-- วางลูกตาเรืองแสงให้ตรงกับท่าหัวของร่างโคลน (ใน ViewportFrame กระดูกไม่อัปเดต TransformedWorldCFrame เอง)
					for _, ch in ipairs(rig:GetChildren()) do
						if ch:IsA("BasePart") then
							local off = ch:GetAttribute("HeadBoneOffset")
							if typeof(off) == "Vector3" then
								ch.CFrame = headCF * CFrame.new(off)
							end
						end
					end
					local toLocal = (gRoot.CFrame * rest).Rotation:Inverse()
					local rigPivot = (rig :: Model):GetPivot()
					local look = headCF.Rotation * (toLocal * rigPivot.LookVector)
					local up = headCF.Rotation * (toLocal * rigPivot.UpVector)
					local at = headCF.Position + up * 0.36
					local p = Instance.new("Part")
					p.Name = "FocusMarker"
					p.Size = Vector3.new(0.6, 0.6, 0.6)
					p.Transparency = 1
					p.Anchored = true
					p.CanCollide = false
					p.CanQuery = false
					p.CFrame = CFrame.lookAt(at, at + look)
					p.Parent = rig
					focusPart = p
				else
					focusPart = boneFocus(rig, "head") or (c:FindFirstChild("Head") :: BasePart?)
				end
			end
		elseif focus == "relative" then
			local grp = source:FindFirstChild("RelativesGroup")
			if grp then
				local rels: { Model } = {}
				for _, ch in ipairs(grp:GetChildren()) do
					if ch:IsA("Model") then
						table.insert(rels, ch)
					end
				end
				if #rels > 0 then
					local chosen = rels[math.ceil(#rels / 2)]
					local c = addClone(chosen)
					c:SetAttribute("LookAtCamera", false)
					focusPart = boneFocus(c, "head")
				end
			end
		elseif focus == "carried_head" then
			local ch = source:FindFirstChild("GhostCarriedHead")
			if ch then
				local c = addClone(ch)
				for _, d in ipairs(c:GetDescendants()) do
					if d:IsA("BasePart") and d.Name ~= "Handle" then
						d.Transparency = 0
						if d:IsA("MeshPart") and d.Name == "BodyHead" then
							local sa = d:FindFirstChildOfClass("SurfaceAppearance")
							if sa then
								pcall(function()
									(sa :: any).Color = Color3.fromRGB(152, 174, 166)
								end)
							else
								d.Color = Color3.fromRGB(152, 174, 166)
							end
						end
					end
				end
				focusPart = c:FindFirstChild("BodyHead") :: BasePart?
			end
		elseif focus == "passenger" and source:FindFirstChild("GhostPassengerModel") then
			local c = addClone(source.GhostPassengerModel)
			local fb = source.GhostPassengerModel:GetAttribute("FocusBone")
			focusPart = boneFocus(c, if type(fb) == "string" then fb else "neck")
		elseif focus == "passenger" and source:FindFirstChild("GhostPassenger") then
			local c = addClone(source.GhostPassenger)
			focusPart = c:FindFirstChild("NeckStump") :: BasePart?
		end
		if not focusPart then
			local driver = source:FindFirstChild("DriverNPC")
			local ghost = if driver and (focus == "head" or focus == "relative") then swapBody(key, driver) else nil
			if driver and ghost then
				table.insert(roots, driver) -- ตอนเผยร่างผีในฉาก: ซ่อนลูกค้าตัวจริง
				ghost.Parent = m
				focusPart = boneFocus(ghost, "head")
				if focusPart then
					-- กล้องอยู่ตรงหน้าผีจริงๆ (คนขับมอไซค์โน้มตัว หน้าก้ม): ไล่กระดูกจากรากถึงหัว ทั้งท่าพักและท่าตอนนี้
					local gRoot = ghost:FindFirstChild("RootPart") :: BasePart
					local chain: { Bone } = {}
					for _, d in ipairs(ghost:GetDescendants()) do
						if d:IsA("Bone") and d.Name == "head" then
							local b: Instance? = d
							while b and b:IsA("Bone") do
								table.insert(chain, 1, b)
								b = b.Parent
							end
							break
						end
					end
					local rest, posed = CFrame.identity, CFrame.identity
					for _, b in ipairs(chain) do
						rest = rest * b.CFrame
						posed = posed * b.CFrame * b.Transform
					end
					local headCF = gRoot.CFrame * posed
					local toLocal = (gRoot.CFrame * rest).Rotation:Inverse()
					local look = headCF.Rotation * (toLocal * ghost:GetPivot().LookVector)
					local up = headCF.Rotation * (toLocal * ghost:GetPivot().UpVector)
					local at = headCF.Position + up * 0.42
					focusPart.CFrame = CFrame.lookAt(at, at + look)
				end
			elseif driver then
				local c = addClone(driver)
				local head = c:FindFirstChild("Head") :: BasePart?
				-- หน้าหลอนเสมอ (ยกเว้นหันหัวกลับ ที่จะหมุนให้เห็นทีหลัง)
				if head then
					-- ผิวซีดเขียว ตาโบ๋ดำ ลูกตาแดงเรือง ปากดำ (หน้าตอนหลอกต้องน่ากลัวกว่าตอนขี่รถมา)
					head.Color = Color3.fromRGB(176, 182, 168)
					local creepy = head:FindFirstChild("CreepyFace")
					if creepy then
						for _, d in ipairs(creepy:GetDescendants()) do
							if d:IsA("BasePart") then
								d.Transparency = 0
								if d.Name == "Eye" then
									d.Color = Color3.fromRGB(8, 6, 6)
									d.Material = Enum.Material.SmoothPlastic
								elseif d.Name == "Pupil" then
									d.Color = Color3.fromRGB(255, 30, 20)
									d.Material = Enum.Material.Neon
								elseif d.Name == "Smile" or d.Name == "SmileCorner" then
									d.Color = Color3.fromRGB(20, 4, 4)
								elseif d.Name == "Teeth" then
									d.Color = Color3.fromRGB(200, 190, 150)
								end
							end
						end
					end
					local face = head:FindFirstChild("FaceNormal")
					if face and face:IsA("Decal") then
						face.Transparency = 1
					end
				end
				focusPart = if focus == "body" then (c:FindFirstChild("Torso") :: BasePart?) or head else head
			end
		end
	end
	if not focusPart then
		m:Destroy()
		return nil, nil, roots
	end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	return m, focusPart, roots
end

-- ---------------------------------------------------------------- เอฟเฟกต์พิเศษ
local function bloodDrips()
	drips:ClearAllChildren()
	for _ = 1, 14 do
		local d = Instance.new("Frame")
		local w = math.random(6, 22)
		d.Size = UDim2.new(0, w, 0, 0)
		d.Position = UDim2.new(math.random(), 0, 0, 0)
		d.BackgroundColor3 = Color3.fromRGB(math.random(90, 140), 0, 0)
		d.BorderSizePixel = 0
		d.Parent = drips
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, w)
		c.Parent = d
		TweenService:Create(d, TweenInfo.new(math.random(10, 22) / 10, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Size = UDim2.new(0, w, math.random(25, 75) / 100, 0),
		}):Play()
	end
end

local function hairStrands()
	drips:ClearAllChildren()
	for _ = 1, 40 do
		local h = Instance.new("Frame")
		h.Size = UDim2.new(0, math.random(2, 5), math.random(40, 110) / 100, 0)
		h.Position = UDim2.new(math.random(), 0, -0.1, 0)
		h.Rotation = math.random(-12, 12)
		h.BackgroundColor3 = Color3.fromRGB(8, 6, 6)
		h.BorderSizePixel = 0
		h.Parent = drips
	end
end

-- ---------------------------------------------------------------- เล่นผีหลอก
-- ผีหลอกทุกแบบใช้เสียงที่เจ้าของเกมอัปโหลดเท่านั้น (ผู้ใช้ 2026-11-05) · โหลดไฟล์ไว้ตั้งแต่เข้าเกม เสียงจึงมาพร้อมภาพ
-- สุ่มจากไฟล์ที่โหลดสำเร็จ ไฟล์ที่ Roblox ยังไม่อนุมัติจะถูกข้ามไปเอง · ยังโหลดไม่เสร็จเลย = สั่งเล่น Jumpscare_1
local scareSounds: { Sound } = {}
for _, key in ipairs({ "Jumpscare_1" }) do
	local s = Instance.new("Sound")
	s.Name = "Scare" .. key
	s.SoundId = SND[key]
	s.Volume = SCARE_VOLUME
	if sfxGroup and sfxGroup:IsA("SoundGroup") then
		s.SoundGroup = sfxGroup
	end
	s.Parent = SoundService
	table.insert(scareSounds, s)
end
task.spawn(function()
	pcall(function()
		ContentProvider:PreloadAsync(scareSounds)
	end)
end)
local function playScareSound()
	local ready = {}
	for _, s in ipairs(scareSounds) do
		if s.IsLoaded then
			table.insert(ready, s)
		end
	end
	if #ready == 0 then
		scareSounds[1]:Play()
		return
	end
	ready[math.random(#ready)]:Play()
end

-- จอผีหลอกเต็มจอ (รวมไม่เกิน 2 วินาที: พุ่งเข้า 0.18 + ค้าง ~1.0 + จางออก 0.55)
--   opts.side = -1/1 โผล่จากด้านซ้าย/ขวาของจอ (ผีวูบหลบไปด้านข้างก่อน) · opts.instant = โผล่ประชิดทันที ไม่พุ่ง (ผีหายวับแล้วกลับมา)
local DASH = 0.18
local HOLD = 1.0
local FADE_OUT = 0.55
-- opts.cling = ผีเกาะหน้านิ่งๆ (ผีฉากที่วิ่ง/คลานพุ่งมาถึงตัวแล้ว: client/SceneryGhosts)
--   ผู้ใช้ 2026-11-15: "เข้ามาแล้วขยับมันไม่น่ากลัว" -> ไม่พุ่งเข้าจากไกล ไม่สั่น ท่าค้างเฟรมเดียว ใกล้กว่าปกติ
--   ท่าที่ค้าง = เฟรมแขนเอื้อมสุดของท่ากรีดร้อง (Zombie Scream) · กุมารทองใช้ท่ากรีดร้องของตัวเอง
local CLING_POSE = { Pop_PossessedSnap = 0.93, kuman_scream = 1.17 }
local CLING_NEAR = 1.6 -- ระยะกล้อง (เท่าของขนาดหัว) เวอร์ชันที่ผู้ใช้ชมนางรำ (ลอง 2.1 แล้วไม่ใช่)
local CLING_HOLD = DASH + HOLD -- ค้างเวลาปกติ 1.18 วิ เหมือนเวอร์ชันที่ชม (ลองย่อเหลือ 0.4 แล้วผู้ใช้ว่าไม่ใช่)
local CLING_FADE = FADE_OUT -- จาง 0.55 ปกติ
local CLING_LIVE_FRAME = false -- true = กล้องตามหัวจริงทุกเฟรม + หันตามตัว + ขนาดตามตัว (ลองแล้วผู้ใช้ไม่ชอบ) · false = เล็งกระดูกหัวตอนโคลนแบบที่ชม
local function freezeCling(model: Model)
	local list = model:GetDescendants()
	table.insert(list, model)
	local now = Workspace:GetServerTimeNow()
	for _, k in ipairs(list) do
		if k:IsA("Model") and k:GetAttribute("GhostClip") ~= nil then
			local clip = if k:GetAttribute("GhostClip") == "kuman_scream" then "kuman_scream" else "Pop_PossessedSnap"
			-- GhostAnimRunner: เวลาในท่า = (now - T0) * speed -> speed เกือบ 0 + T0 ย้อนไป = ค้างที่เฟรมนั้น
			k:SetAttribute("GhostClip", clip)
			k:SetAttribute("GhostClipSpeed", 0.001)
			k:SetAttribute("GhostClipT0", now - CLING_POSE[clip] / 0.001)
		end
	end
end
local function showScare(key: string?, source: Instance?, opts: { side: number?, instant: boolean?, cling: boolean? }?)
	local fx = (key and FX[key]) or DEFAULT_FX
	local side = (opts and opts.side) or 0
	local cling = (opts and opts.cling) == true
	local instant = (opts and opts.instant) == true or cling
	playScareSound()

	local model, focus = ghostModel(key, fx.focus, source)
	-- กระสือ (FaceOnly): สีจอทับตัวผีเหมือนเดิม (ZIndex เหนือ vp) ผีอื่น: สีจอเป็นพื้นหลัง เห็นหน้าชัด
	local faceOnly = focus ~= nil and focus:GetAttribute("FaceOnly") == true
	tintFrame.ZIndex = if faceOnly then 4 else 2
	if cling and model then
		freezeCling(model)
	end
	-- แต่งสีหน้าผีในจอหลอกให้ซีดเย็น/คมขึ้น (ไม่เพิ่มเลือดหรือบาดแผล — ใช้โทนซีดกับเงาลึก)
	if model and not faceOnly and key ~= "Anomaly_Shadow" and key ~= "Anomaly_BurnedCorpse" and key ~= "Big_Saming" and key ~= "Scenery_Kongkoi" and key ~= "Scenery_PhiPhong" then
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("MeshPart") and d.Name == "BodyHead" then
				local sa = d:FindFirstChildOfClass("SurfaceAppearance")
				if sa then
					pcall(function()
						(sa :: any).Color = Color3.fromRGB(168, 182, 174)
					end)
				elseif key == "Anomaly_Faceless" then
					d.Color = Color3.fromRGB(184, 188, 182)
				end
			end
		end
	end
	-- แสงหลอนแบบส่องจากด้านล่าง + เงาลึก (เบ้าตา/ใต้คิ้วมืดลง หน้าผีไม่แบนเหมือนไฟสว่างกลางวัน)
	local isDarkModel = fx.focus == "scarecrow" or fx.focus == "tani" or fx.focus == "shadow" or key == "Anomaly_Shadow" or key == "Anomaly_BurnedCorpse" or key == "Big_Saming"
	vp.Ambient = if faceOnly
		then Color3.fromRGB(135, 125, 125)
		elseif isDarkModel then Color3.fromRGB(68, 72, 76)
		else Color3.fromRGB(46, 50, 54)
	vp.LightColor = if faceOnly then Color3.fromRGB(255, 220, 200) else Color3.fromRGB(224, 238, 224)
	local function clearViewport()
		for _, ch in ipairs(vp:GetChildren()) do
			if ch ~= vpCam then
				ch:Destroy()
			end
		end
	end
	clearViewport()
	local world = Instance.new("WorldModel")
	world.Parent = vp
	if model then
		model.Parent = world
	end

	gui.Enabled = true
	bg.BackgroundTransparency = 0.02
	vignette.Visible = true
	for _, f in ipairs(vignette:GetChildren()) do
		if f:IsA("Frame") then
			f.BackgroundTransparency = 0
		end
	end
	flickerBars.Visible = false
	strobeFrame.BackgroundTransparency = 1
	tintFrame.BackgroundColor3 = fx.tint
	tintFrame.BackgroundTransparency = 0.65
	vp.ImageTransparency = 0
	-- ตัวผีได้โทนสีจอแค่อ่อนๆ (สีแท้ของ tint ผสมขาว 24%) เห็นหน้าซีดชัด · สีเทา/ขาวไม่เปลี่ยน
	do
		local m = math.max(fx.tint.R, fx.tint.G, fx.tint.B, 0.01)
		local hue = Color3.new(fx.tint.R / m, fx.tint.G / m, fx.tint.B / m)
		vp.ImageColor3 = Color3.new(1, 1, 1):Lerp(hue, 0.24)
	end
	drips:ClearAllChildren()
	if fx.extra == "blood" then
		bloodDrips()
	elseif fx.extra == "hair" then
		hairStrands()
	elseif fx.extra == "grey" or fx.extra == "static" then
		grey.Enabled = true
		grey.Saturation = -1
		grey.Contrast = 0.4
	elseif fx.extra == "lightning" then
		tintFrame.BackgroundTransparency = 0
		TweenService:Create(tintFrame, TweenInfo.new(0.35), { BackgroundTransparency = 0.6 }):Play()
	end
	if instant then
		-- โผล่ประชิดทันที: แฟลชขาววูบเดียว
		tintFrame.BackgroundColor3 = Color3.new(1, 1, 1)
		tintFrame.BackgroundTransparency = 0.2
		TweenService:Create(tintFrame, TweenInfo.new(0.25), { BackgroundTransparency = 0.6, BackgroundColor3 = fx.tint }):Play()
	end

	-- กล้องใน Viewport: เริ่มไกล (หรือจากด้านข้าง) แล้วเข้ามาหยุดที่ระยะเห็นหน้า+ไหล่ชัดๆ (หน้า = -Z ของชิ้นโฟกัส)
	local conn: RBXScriptConnection? = nil
	if focus then
		local target = focus.Position
		local front = focus.CFrame.LookVector
		local size = math.max(focus.Size.X, focus.Size.Y, focus.Size.Z)
		-- ผีทั้งตัว (หุ่นไล่กา / ผีตานี): จัดเฟรมจากกรอบทั้งตัว เล็งช่วงหัว (บน 1/3) หน้า = ทิศหน้าของโมเดล
		if model and (fx.focus == "scarecrow" or fx.focus == "tani" or fx.focus == "shadow") then
			local bcf, bsize = model:GetBoundingBox()
			target = bcf.Position + Vector3.new(0, bsize.Y * 0.32, 0)
			local inner = model:FindFirstChildWhichIsA("Model") or model -- ตัวผีจริงอยู่ข้างในโมเดลห่อ
			local look = inner:GetPivot().LookVector
			front = Vector3.new(look.X, 0, look.Z).Unit
			-- มีลูกตา: หน้า = ฝั่งที่ลูกตาอยู่ (pivot ของหุ่นไล่กาหันหลัง) และเล็งที่ระดับตา
			local eyes = {}
			for _, d in ipairs(model:GetDescendants()) do
				if d:IsA("BasePart") and string.find(d.Name, "Eye") then
					table.insert(eyes, d.Position)
				end
			end
			if #eyes > 0 then
				local sum = Vector3.zero
				for _, e in ipairs(eyes) do
					sum += e
				end
				local eyeAt = sum / #eyes
				local dir = Vector3.new(eyeAt.X - bcf.Position.X, 0, eyeAt.Z - bcf.Position.Z)
				if dir.Magnitude > 0.01 then
					front = dir.Unit
				end
				target = eyeAt
			end
			size = math.max(bsize.Y * 0.55, 2.5) -- ถอยให้เห็นทั้งหัว (ตาหุ่นไล่กาเล็กมากบนหน้ากว้าง)
		end
		-- เกาะหน้า (ผีฉากมีกระดูก) ให้เฟรมเหมือนนางรำทุกตัว (ผู้ใช้ 2026-11-15 "เอาแบบผีนางรำ"):
		--   เล็งหัวจริงทุกเฟรม (ท่ากรีดร้องที่ค้างย้ายหัวไปจากตอนโคลน) · หน้า = ทิศที่ทั้งตัวหัน ไม่ใช่ทิศกระดูกหัว
		--   (ตอนคลาน ตานี/แม่นาค กระดูกหัวชี้ลงพื้น กล้องเลยเอียงเพี้ยน นางรำวิ่งตัวตรงจึงพอดีอยู่ตัวเดียว)
		--   ขนาดเฟรมตามความยาวสะโพกถึงหัว: นางรำ 2.26 = 0.6 แบบเดิม ผีเด็ก/กุมาร 1.5 ก็เต็มเฟรมเท่ากัน
		local liveHead: Bone? = nil
		local rig = focus.Parent
		if cling and CLING_LIVE_FRAME and focus.Name == "FocusMarker" and rig and rig:IsA("Model") then
			local hips: Bone? = nil
			for _, d in ipairs(rig:GetDescendants()) do
				if d:IsA("Bone") then
					if d.Name == "head" then
						liveHead = d
					elseif d.Name == "hips" then
						hips = d
					end
				end
			end
			local look = rig:GetPivot().LookVector
			local flat = Vector3.new(look.X, 0, look.Z)
			if liveHead and flat.Magnitude > 0.01 then
				front = flat.Unit
				target = liveHead.TransformedWorldCFrame.Position
				if hips then
					size = math.clamp((liveHead.TransformedWorldCFrame.Position - hips.TransformedWorldCFrame.Position).Magnitude * 0.265, 0.3, 0.9)
				end
			else
				liveHead = nil
			end
		end
		if not liveHead and focus:GetAttribute("FollowHead") == true and rig then
			for _, d in ipairs(rig:GetDescendants()) do
				if d:IsA("Bone") and string.lower(d.Name) == "head" then
					liveHead = d
					break
				end
			end
		end
		local up = Vector3.new(0, 1, 0)
		local right = front:Cross(up)
		if right.Magnitude < 0.01 then
			right = Vector3.new(1, 0, 0)
		else
			right = right.Unit
		end
		-- หยุดประชิดหน้ามากขึ้น + มุมเลนส์กว้าง (68-72°) ให้หน้าผีดูพุ่งล้นจอหลอนขึ้น (กระสือ FaceOnly คงระยะ 1.7 เดิม / เสือสมิง TightFace ซูมชิดเฉพาะหน้าไม่เห็นลำตัว)
		local tightFace = focus:GetAttribute("TightFace") == true
		local far = if tightFace then size * 2.6 else size * 8.5
		local near = size * (if cling then CLING_NEAR elseif faceOnly then 1.7 elseif tightFace then 1.72 else 1.72)
		-- ไฟส่องเฉียงจากด้านล่างขึ้นหน้าผี (horror under-lighting) ให้เบ้าตาและโหนกแก้มเกิดเงาลึก (กระสือคงทิศเดิม)
		vp.LightDirection = if faceOnly
			then (-front + Vector3.new(0, -0.55, 0)).Unit
			else (-front + right * 0.22 + Vector3.new(0, 0.52, 0)).Unit
		local t0 = os.clock()
		local rollSign = if math.random() < 0.5 then -1 else 1
		local baseRoll = if cling or faceOnly then 0 else math.rad((7 + math.random() * 5) * rollSign)
		local impactDone = false
		local nextTwitch = 0.22
		local twitchRoll = 0
		local twitchOff = Vector3.zero
		-- คอหมุน (ร่างผีที่สวมแทน): กระดูกคอ/หัว + ท่าเดิม
		local swapNeck: { any }? = nil
		if fx.spin and rig and rig:GetAttribute("FaceSwap") == true then
			local nb, hb: Bone? = nil, nil
			for _, d in ipairs(rig:GetDescendants()) do
				if d:IsA("Bone") then
					if d.Name == "neck" then
						nb = d
					elseif d.Name == "head" then
						hb = d
					end
				end
			end
			if nb and hb then
				swapNeck = { nb, nb.CFrame, hb, hb.CFrame }
			end
		end
		conn = RunService.RenderStepped:Connect(function()
			local t = os.clock() - t0
			local k = if instant then 1 else math.clamp(t / DASH, 0, 1)
			local ease = 1 - (1 - k) * (1 - k)
			-- แฟลชแสงเย็นวูบสั้นจังหวะหน้าผีพุ่งถึงจอ (0.08 วิ) ให้ภาพติดตา
			if k >= 1 and not impactDone then
				impactDone = true
				if not instant then
					strobeFrame.BackgroundColor3 = Color3.fromRGB(215, 228, 222)
					strobeFrame.BackgroundTransparency = 0.62
					TweenService:Create(strobeFrame, TweenInfo.new(0.11, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
				end
			end
			vpCam.FieldOfView = if faceOnly then 60 elseif tightFace then (44 + 8 * ease) elseif cling then 66 else (58 + 14 * ease)
			local dist = if side ~= 0 then near else far + (near - far) * (k * k)
			-- โผล่จากด้านข้าง: เลื่อนกล้องเข้าจากฝั่งนั้น
			local lateral = if side ~= 0 then right * (-side) * size * 5 * (1 - ease) else Vector3.zero
			-- กระตุกเอียงหัว/มุมกล้องแบบผิดธรรมชาติเป็นจังหวะ (ไม่สั่นมั่วจนดูหน้าไม่ชัด)
			if not cling and not faceOnly and k >= 1 and t >= nextTwitch then
				nextTwitch = t + 0.11 + math.random() * 0.14
				twitchRoll = math.rad((math.random(-7, 7)))
				twitchOff = (right * math.random(-5, 5) + up * math.random(-4, 4)) / 100 * size
			end
			local shake = if k >= 1 and t < 0.75 and not cling then Vector3.new(math.random(-3, 3), math.random(-3, 3), 0) / 100 * size + twitchOff * 0.6 else Vector3.zero
			local h = liveHead
			if h then
				target = h.TransformedWorldCFrame.Position
			end
			local camPos = target + front * dist + lateral + shake
			local lookCF = CFrame.lookAt(camPos, target + shake * 0.4 + lateral * 0.3)
			vpCam.CFrame = lookCF * CFrame.Angles(0, 0, baseRoll + twitchRoll)
			if fx.spin and swapNeck then
				local a = math.clamp((t - 0.12) / 0.3, 0, 1)
				a = 1 - (1 - a) * (1 - a)
				local yaw = math.pi * (1 - a)
				local tilt = math.rad(26) * a
				swapNeck[1].CFrame = swapNeck[2] * CFrame.Angles(0, yaw * 0.45, tilt * 0.4)
				swapNeck[3].CFrame = swapNeck[4] * CFrame.Angles(0, yaw * 0.55, tilt * 0.6)
			elseif fx.spin and model then
				-- หันหัวกลับมาทางเราแบบกระตุก
				local ang = math.rad(math.clamp((t - 0.15) / 0.22, 0, 1) * 180)
				focus.CFrame = CFrame.new(target) * (focus.CFrame - focus.Position) * CFrame.Angles(0, ang - (focus:GetAttribute("Spun") or 0), 0)
				focus:SetAttribute("Spun", ang)
			end
			-- แถบภาพกระตุกแบบเทป/ไฟฟลูออเรสเซนต์ใกล้ดับ + กะพริบวูบมืดสั้นๆ
			local glitchOn = k >= 1 and not cling and (t < 0.32 or math.random() < 0.18)
			flickerBars.Visible = glitchOn
			if glitchOn then
				for _, bar in ipairs(glitchStrips) do
					bar.Position = UDim2.fromScale(0, math.random())
					bar.Size = UDim2.new(1, 0, 0, math.random(2, 10))
					bar.BackgroundTransparency = 0.72 + math.random() * 0.2
				end
			end
			vp.ImageTransparency = if t > 0.35 and math.random() < 0.14 then 0.55 else 0
		end)
	end

	-- สั่นกล้องจริงด้วย
	local cam = Workspace.CurrentCamera
	task.spawn(function()
		for _ = 1, 10 do
			if cam then
				cam.CFrame *= CFrame.Angles(math.rad(math.random(-2, 2)), math.rad(math.random(-2, 2)), 0)
			end
			task.wait(0.03)
		end
	end)

	-- เกาะหน้า (ผีฉาก): โผล่แวบเดียวแล้วหายไว (ผู้ใช้ 2026-11-15: หน้าค้างนาน 1.2 วิ + จาง 0.55 "ไม่น่ากลัว" อยากให้หายเร็วเหมือนตอนแรก)
	local fadeOut = if cling then CLING_FADE else FADE_OUT
	task.wait(gui:GetAttribute("DebugHold") or (if cling then CLING_HOLD else DASH + HOLD)) -- (ทดสอบ: ตั้ง Attribute DebugHold ให้ค้างนานขึ้น)
	-- จางออก
	flickerBars.Visible = false
	TweenService:Create(bg, TweenInfo.new(fadeOut), { BackgroundTransparency = 1 }):Play()
	TweenService:Create(vp, TweenInfo.new(fadeOut * 0.7), { ImageTransparency = 1 }):Play()
	TweenService:Create(tintFrame, TweenInfo.new(fadeOut), { BackgroundTransparency = 1 }):Play()
	for _, f in ipairs(vignette:GetChildren()) do
		if f:IsA("Frame") then
			TweenService:Create(f, TweenInfo.new(fadeOut), { BackgroundTransparency = 1 }):Play()
		end
	end
	for _, d in ipairs(drips:GetChildren()) do
		if d:IsA("Frame") then
			TweenService:Create(d, TweenInfo.new(fadeOut), { BackgroundTransparency = 1 }):Play()
		end
	end
	task.wait(fadeOut)
	if conn then
		conn:Disconnect()
	end
	vpCam.FieldOfView = 60
	flickerBars.Visible = false
	strobeFrame.BackgroundTransparency = 1
	vignette.Visible = false
	grey.Enabled = false
	gui.Enabled = false
	vp.ImageTransparency = 0
	clearViewport()
	drips:ClearAllChildren()
end

-- ---------------------------------------------------------------- เติมน้ำมันให้ผีเสร็จ: เผยร่างผีในฉากก่อนหลอก
-- server สุ่มท่า (ทุกคนเห็นเหมือนกัน) plan = { style, reveal, pause, side }
--   "lunge"  เผยร่างแล้วพุ่งเข้าหาเราตรงๆ
--   "side"   เผยร่างแล้ววูบหลบไปด้านซ้าย/ขวา หายไปแป๊บ แล้วโผล่จากด้านนั้น
--   "vanish" เผยร่างแล้วหายวับ เงียบไปพักหนึ่ง แล้วโผล่ประชิดหน้าทันที
local revealGrade = Instance.new("ColorCorrectionEffect")
revealGrade.Name = "GhostReveal"
revealGrade.Enabled = false
revealGrade.Parent = Lighting

-- ท่าตอนผีวิ่งหนี / พุ่งเข้าหา (ไม่ใช่ค้างท่าขี่มอไซ): เลือกจากชุดท่าของตัวนั้น
--   ชาวบ้าน (attribute Char): วิ่ง (ผ้านุ่งยาว = วิ่งก้าวสั้น) · พุ่งเข้าหา = ลอยร่อนแบบผี (ghost_glide)
--   ผีมีกระดูก (attribute GhostName): ท่าเคลื่อนที่ที่มี เช่น กระสือ Float/Lunge, กระหัง FlapFly, ปอบ TwitchWalk, เปรต TallSlowWalk
--   ท่าลอย (FLOAT_CLIPS) = ลอยอยู่ระดับเดิม / นอกนั้นลงมายืนบนพื้นก่อนวิ่ง
local Shared = ReplicatedStorage:WaitForChild("Shared")
local HumanAnimIds = require(Shared:WaitForChild("HumanAnimIds")) :: any
local GhostAnimIds = require(Shared:WaitForChild("GhostAnimIds")) :: any
local SKIRT_OUTFITS = { sarong = true, blouse_sin = true, indigo_scarf = true, sabai = true, c_girl_sin = true, c_girl_tee = true }
local FLOAT_CLIPS = { Float = true, FlapFly = true, Glide = true, shroud_glide = true, Lunge = true }
local GHOST_MOVE_SIDE = { "run", "TwitchWalk", "ghost_glide", "Float", "FlapFly", "Glide", "shroud_glide", "coffin_walk", "TallSlowWalk" }
local GHOST_MOVE_LUNGE = { "Lunge", "ghost_glide", "run", "Float", "FlapFly", "Glide", "shroud_glide", "TwitchWalk", "coffin_walk", "TallSlowWalk" }

-- ผีโครงกระดูกคน (ghost_* 52 ท่อน ชุดเดียวกับชาวบ้าน) ที่ไม่มีท่าวิ่งของตัวเอง: ยืมท่าวิ่งของชาวบ้านที่ตัวเท่ากัน
local GHOST_CHAR: { [string]: string } = {
	ghost_funeral_woman = "human_female",
	ghost_mirror = "human_female",
	ghost_tani = "human_female",
	ghost_mae_nak = "human_female",
	ghost_dancer = "human_female",
	ghost_headless = "human_female",
	ghost_funeral_elder_man = "human_elder_male",
	ghost_funeral_elder_woman = "human_elder_female",
	ghost_child = "human_child",
	ghost_kuman_thong = "human_child",
}
local function humanRun(char: string, skirt: boolean): string?
	local set = HumanAnimIds[char] or HumanAnimIds.human_base
	local clip = if skirt then "run_skirt" else "run"
	return set[clip] or HumanAnimIds.human_base[clip]
end

-- Char / Outfit ของตัวนี้ หรือของชาวบ้านที่ร่างผีนี้ซ้อนอยู่ (GhostDouble อยู่ใน DriverNPC)
local function charOf(rig: Instance, top: Instance): (string?, string?)
	local a: Instance? = rig
	while a and a ~= top.Parent do
		local c = a:GetAttribute("Char")
		if type(c) == "string" then
			return c, a:GetAttribute("Outfit") :: any
		end
		a = a.Parent
	end
	return nil, nil
end

type Mover = { rig: Model, track: AnimationTrack?, floats: boolean }
local function prepareMove(model: Model, style: string): { Mover }
	local list: { Mover } = {}
	for _, rig in ipairs(model:GetDescendants()) do
		if not rig:IsA("Model") then
			continue
		end
		local ac = rig:FindFirstChildOfClass("AnimationController")
		if not ac then
			continue -- ชิ้นส่วน/อุปกรณ์ที่ไม่ใช่ตัวละคร
		end
		local id: string? = nil
		local floats = false
		local char, outfit = charOf(rig, model)
		local gname = rig:GetAttribute("GhostName")
		local skirt = SKIRT_OUTFITS[outfit :: any] == true
		if type(gname) == "string" and GhostAnimIds[gname] then
			local set = GhostAnimIds[gname]
			for _, c in ipairs(if style == "lunge" then GHOST_MOVE_LUNGE else GHOST_MOVE_SIDE) do
				if set[c] then
					id = set[c]
					floats = FLOAT_CLIPS[c] == true
					rig:SetAttribute("GhostClip", c)
					rig:SetAttribute("GhostClipT0", Workspace:GetServerTimeNow())
					break
				end
			end
			-- หนีออกไปด้านข้าง (ผู้ใช้ 2026-11-06): ผีร่างคนต้องวิ่งออกไปเท่านั้น ไม่ร่อน/ไถลไปเฉยๆ (ผีลอยอย่างกระสือยังลอย)
			if style == "side" and not floats and not set.run and string.sub(gname, 1, 6) == "ghost_" then
				id = humanRun(GHOST_CHAR[gname] or "human_base", false) or id
			end
		elseif char then
			-- ชาวบ้าน และร่างผีที่ซ้อนตัวชาวบ้าน (GhostDouble): วิ่ง (ผ้านุ่งยาว = วิ่งก้าวสั้น) · พุ่งเข้าหา = ร่อนแบบผี
			if style == "lunge" then
				local set = HumanAnimIds[char] or HumanAnimIds.human_base
				id = set.ghost_glide or HumanAnimIds.human_base.ghost_glide
			else
				id = humanRun(char, skirt)
			end
		else
			continue
		end
		-- ปล่อยมือ/เท้าที่จับแฮนด์ พวงมาลัย ที่พักเท้า (IK) ไม่งั้นวิ่งทั้งที่แขนยังกางจับแฮนด์
		for _, ik in ipairs(ac:GetChildren()) do
			if ik:IsA("IKControl") then
				ik.Enabled = false
			end
		end
		local an = ac:FindFirstChildOfClass("Animator") or rig:FindFirstChildWhichIsA("Animator", true)
		local track: AnimationTrack? = nil
		if id and an then
			local a = Instance.new("Animation")
			a.AnimationId = id
			local ok, tr = pcall(function()
				return (an :: Animator):LoadAnimation(a)
			end)
			if ok and tr then
				tr.Looped = true
				track = tr
			end
		end
		table.insert(list, { rig = rig, track = track, floats = floats })
	end
	return list
end

-- ลงจากรถมายืนบนพื้น หันไปทาง dir แล้วเริ่มท่า (ท่าโหลดไว้ตั้งแต่เริ่มเผยร่าง)
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.FilterDescendantsInstances = { Workspace.Terrain }
local function startMove(movers: { Mover }, dir: Vector3, speed: number)
	local flat = Vector3.new(dir.X, 0, dir.Z)
	flat = if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(0, 0, -1)
	for _, mv in ipairs(movers) do
		local p = mv.rig:GetPivot().Position
		local y = p.Y
		if not mv.floats then
			local hit = Workspace:Raycast(p + Vector3.new(0, 4, 0), Vector3.new(0, -40, 0), groundParams)
			if hit then
				y = hit.Position.Y
			end
		end
		mv.rig:PivotTo(CFrame.lookAt(Vector3.new(p.X, y, p.Z), Vector3.new(p.X, y, p.Z) + flat))
		if mv.track then
			mv.track:Play(0.1, 1, speed)
		end
	end
end

local function revealGhost(key: string?, source: Instance?, plan: { [string]: any }): { side: number?, instant: boolean? }
	local fx = (key and FX[key]) or DEFAULT_FX
	local style = if type(plan.style) == "string" then plan.style else "lunge"
	local reveal = if type(plan.reveal) == "number" then plan.reveal else 1.3
	local pause = if type(plan.pause) == "number" then plan.pause else 0.25
	local side = if plan.side == -1 then -1 else 1
	local opts = { side = if style == "side" then side else 0, instant = style == "vanish" }
	local cam = Workspace.CurrentCamera
	local model, focus, roots = nil, nil, {}
	if source and source:IsDescendantOf(Workspace) then
		model, focus, roots = ghostModel(key, fx.focus, source)
	end
	if not (model and focus and cam) then
		if model then
			model:Destroy()
		end
		task.wait(reveal + pause)
		return opts
	end

	-- ร่างผี (Clone) ซ้อนทับของจริง: ค่อยๆ ชัดขึ้น ส่วนของจริง (หน้าคนปกติ) ค่อยๆ จางไป
	local fade: { { any } } = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") or d:IsA("Decal") then
			table.insert(fade, { d, d.Transparency })
			d.Transparency = 1
		end
	end
	local hidden: { any } = {}
	for _, r in ipairs(roots) do
		local list = r:GetDescendants()
		table.insert(list, r)
		for _, d in ipairs(list) do
			if d:IsA("BasePart") or d:IsA("Decal") then
				table.insert(hidden, d)
			end
		end
	end
	model.Name = "GhostReveal"
	model.Parent = Workspace
	-- โหลดท่าวิ่ง/ลอยไว้ตั้งแต่เริ่มเผยร่าง (1.3 วิ) ถึงตอนขยับท่าพร้อมเล่นทันที
	local movers = if style ~= "vanish" then prepareMove(model, style) else {}

	local function setAlpha(a: number)
		for _, f in ipairs(fade) do
			f[1].Transparency = 1 + (f[2] - 1) * a
		end
	end
	local function hideReal(a: number)
		for _, d in ipairs(hidden) do
			if d.Parent then
				d.LocalTransparencyModifier = a
			end
		end
	end

	revealGrade.Enabled = true
	revealGrade.Brightness = 0
	revealGrade.Saturation = 0
	revealGrade.Contrast = 0
	local t0 = os.clock()
	while true do
		local a = math.clamp((os.clock() - t0) / reveal, 0, 1)
		local e = a * a * (3 - 2 * a)
		-- ครึ่งหลังกะพริบวูบวาบเล็กน้อย (ร่างผีไม่นิ่ง)
		local flick = if a > 0.45 and a < 1 and math.random() < 0.18 then 0.35 else 0
		setAlpha(math.max(0, e - flick))
		hideReal(e)
		revealGrade.Brightness = -0.12 * e
		revealGrade.Saturation = -0.45 * e
		revealGrade.Contrast = 0.15 * e
		if a >= 1 then
			break
		end
		RunService.RenderStepped:Wait()
	end
	setAlpha(1)

	local camPos = cam.CFrame.Position
	if style == "lunge" then
		startMove(movers, camPos - focus.Position, 1.4)
	elseif style == "side" then
		startMove(movers, cam.CFrame.RightVector * side, 1.2)
	end
	local function syncShadowEyes()
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("Model") and d:GetAttribute("ShadowDouble") == true then
				local hb: Bone? = nil
				for _, b in ipairs(d:GetDescendants()) do
					if b:IsA("Bone") and string.lower(b.Name) == "head" then
						hb = b
						break
					end
				end
				if hb then
					local hcf = hb.TransformedWorldCFrame
					for _, ch in ipairs(d:GetChildren()) do
						if ch:IsA("BasePart") then
							local off = ch:GetAttribute("HeadBoneOffset")
							if typeof(off) == "Vector3" then
								ch.CFrame = hcf * CFrame.new(off)
							end
						end
					end
				end
			end
		end
	end

	local start = model:GetPivot()
	if style == "lunge" then
		-- พุ่งเข้าหากล้อง (หยุดห่างราว 3 studs แล้วตัดเข้าจอผีหลอก)
		local toCam = camPos - focus.Position
		local travel = toCam * math.max(0, 1 - 3 / math.max(toCam.Magnitude, 3))
		local t1 = os.clock()
		while true do
			local k = math.clamp((os.clock() - t1) / pause, 0, 1)
			model:PivotTo(start + travel * (k * (0.6 + 0.4 * k)))
			syncShadowEyes()
			if k >= 1 then
				break
			end
			RunService.RenderStepped:Wait()
		end
	elseif style == "side" then
		-- วูบหลบไปด้านข้าง (ซ้าย/ขวาของจอเรา) แล้วจางหาย รอแป๊บ ค่อยโผล่จากด้านนั้น
		local dir = cam.CFrame.RightVector * side
		dir = Vector3.new(dir.X, 0, dir.Z)
		dir = if dir.Magnitude > 0.01 then dir.Unit else Vector3.new(1, 0, 0)
		-- วิ่งออกไปให้เห็นท่าวิ่งเต็มๆ เกือบตลอดช่วง pause (เดิม 0.6 วิ แทบไม่ทันเห็นท่า)
		local dash = math.max(0.3, pause * 0.9)
		local t1 = os.clock()
		while true do
			local k = math.clamp((os.clock() - t1) / dash, 0, 1)
			model:PivotTo(start + dir * 11 * k)
			syncShadowEyes()
			-- วิ่งออกไปเห็นชัดก่อน แล้วค่อยจางช่วงท้าย
			setAlpha(1 - math.max(0, k - 0.7) / 0.3)
			if k >= 1 then
				break
			end
			RunService.RenderStepped:Wait()
		end
		setAlpha(0)
		task.wait(math.max(0, pause - dash))
	else
		-- หายวับ: เงียบ มืดลงนิดหนึ่ง แล้วโผล่ประชิด
		setAlpha(0)
		TweenService:Create(revealGrade, TweenInfo.new(0.3), { Brightness = -0.3 }):Play()
		task.wait(pause)
	end

	model:Destroy()
	TweenService:Create(revealGrade, TweenInfo.new(0.6), { Brightness = 0, Saturation = 0, Contrast = 0 }):Play()
	task.delay(0.7, function()
		revealGrade.Enabled = false
	end)
	-- ของจริงซ่อนไว้ต่อ (server ค่อยๆ ลบผี+รถทิ้งหลังหลอก) ถ้ายังอยู่อีกนานค่อยคืน
	task.delay(5, function()
		hideReal(0)
	end)
	return opts
end

-- ---------------------------------------------------------------- หัวเราะสะใจหลังหลอกได้ (ผู้ใช้ 2026-11-06)
-- เสียงหัวเราะของผีตัวที่หลอก (SoundBank.GhostSounds) ดังข้างหูหลังภาพผีจางออก ไม่รู้ตัวไหน = สุ่ม
local SoundBank = require(Shared:WaitForChild("SoundBank")) :: any
local LAUGH_BY_KEY: { [string]: string } = {
	Anomaly_Headless = "Headless",
	Anomaly_MirrorGhost = "Mirror",
	Anomaly_ShroudPickup = "FuneralWoman",
	Anomaly_Tani = "Tani",
	Big_Funeral = "FuneralMan",
	Scenery_Child = "Mirror",
	Scenery_Shroud = "FuneralWoman",
}
local LINGER_LAUGH = { knock = "Pop", circle = "Kuman", roof = "Krahang" }
local function laughFor(key: string?, source: Instance?): string?
	local name: string? = nil
	if key then
		name = LAUGH_BY_KEY[key] or string.match(key, "^Scenery_(%w+)$") or string.match(key, "^Big_(%w+)$")
	end
	if key == "Linger_Scare" and source then
		name = LINGER_LAUGH[source:GetAttribute("Behavior") :: any]
	end
	local set = name and SoundBank.GhostSounds[name]
	if set then
		return set.laugh
	end
	local all = {}
	for _, s in pairs(SoundBank.GhostSounds) do
		table.insert(all, s.laugh)
	end
	return if #all > 0 then all[math.random(#all)] else nil
end
local function laughAfterScare(key: string?, source: Instance?)
	local preset = laughFor(key, source)
	if not preset then
		return
	end
	local snd = SoundBank.CreateSound(preset, SoundService)
	if not snd then
		return
	end
	if sfxGroup and sfxGroup:IsA("SoundGroup") then
		snd.SoundGroup = sfxGroup
	end
	snd.Volume *= 1.6
	snd:Play()
	task.delay(7, function()
		snd:Destroy()
	end)
end

local busy = false
local function runScare(key: string?, source: Instance?, reason: string?, plan: any?, extra: { cling: boolean? }?)
	if busy then
		return
	end
	-- คัทซีนกำลังเล่น: ห้ามผีหลอก (ผู้ใช้ 2026-11-05)
	if ReplicatedStorage:GetAttribute("CutsceneRunning") == true or Lighting:GetAttribute("Cutscene") == true then
		return
	end
	busy = true
	local ok, err = pcall(function()
		local opts: any = extra
		if reason == "fueled" and type(plan) == "table" then
			opts = revealGhost(key, source, plan)
		end
		local laughSource = source
		showScare(key, source, opts)
		-- ไม่มีเสียงหัวเราะตามหลังผีหลอกแล้วทุกแบบ (ผู้ใช้ 2026-11-22: ผีฉากก่อน แล้ว "ตัดทั้งหมด")
		-- laughAfterScare เก็บไว้เผื่อเปิดกลับ: task.delay(0.15, laughAfterScare, key, laughSource)
		local _ = laughAfterScare
		local _ = laughSource
	end)
	if not ok then
		warn("[Jumpscare] " .. tostring(err))
		gui.Enabled = false
		grey.Enabled = false
		revealGrade.Enabled = false
	end
	busy = false
end
TriggerJumpscare.OnClientEvent:Connect(function(key: string?, source: Instance?, reason: string?, plan: any?)
	if key == "Big_Saming" then
		return -- เสือสมิงมีฉากจับของตัวเอง (client/SamingFX: ตะปบ กดลงพื้น ลากออกไปนอกร้าน)
	end
	runScare(key, source, reason, plan)
end)
-- ผีหลอกเฉพาะเครื่องนี้ (ผีฉาก: client/SceneryGhostWatch) ไม่ผ่านเซิร์ฟเวอร์ คนอื่นไม่เห็น
-- opts.cling = เกาะหน้านิ่งๆ (ดู showScare)
_G.LocalJumpscare = function(key: string, source: Instance?, opts: { cling: boolean? }?)
	task.spawn(runScare, key, source, nil, nil, opts)
end
