--!strict
-- KrasueWisp.client.luau — ลางกระสือ: ไฟผีลอยต่ำกลางนา (ผู้ใช้ 2026-11-28 "ทำให้กระสือน่ากลัวขึ้น" ข้อ 1)
--   ความเชื่อไทย: กระสือคือแสงไฟวูบวาบกลางทุ่งตอนดึก
--   ผีใหญ่ตัวถัดไปเป็นกระสือ (Remotes "BigNext" จาก CoreLoop.Big.roll) = เห็นจุดแสงส้มลอยไกลๆ ทางเถียงนา
--     เงินยิ่งมาก (NightProgress) ยิ่งใกล้ร้าน: 95 -> 45 studs ระหว่างความคืบหน้า 0.15 -> 0.4 (ผีใหญ่มาได้ตั้งแต่ 0.4)
--     ลอยส่าย ขึ้นลง ดับวูบเป็นพักๆ · จ้องตรงๆ นาน = ดับหายแล้วไปโผล่ที่อื่น
--     ลางผีใหญ่เริ่ม (BigOmen) = ไฟพุ่งเข้าหาเถียงนาแล้วดับ กระสือตัวจริงบินมาจากทางนั้น
--   ทุกเครื่องเห็นตำแหน่งใกล้เคียงกัน (คำนวณจากเวลา server) · ไม่อัปโหลดอะไร ไม่แตะโมเดลกระสือ
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")

local SHOP = Vector3.new(0, 0, 17.5) -- กลางเพิง (BigEvents วัด 2026-11-21)
local HUT = Vector3.new(-33, 0, -58) -- เถียงนาร้าง: กระสือบินเข้ามาทางนี้
local DIR = Vector3.new(HUT.X - SHOP.X, 0, HUT.Z - SHOP.Z).Unit
local SIDE = Vector3.new(-DIR.Z, 0, DIR.X)
local FAR_D, NEAR_D = 95, 45
local FROM_P, TO_P = 0.15, 0.4
local COLOR = Color3.fromRGB(255, 140, 70) -- โทนเดียวกับแสงใต้คอกระสือ (BigEvents glow)
local STARE_OUT = 2.2 -- จ้องต่อเนื่องกี่วินาทีถึงดับหนี
local CENTER = 0.18 -- ห่างกลางจอไม่เกินสัดส่วนนี้ = กำลังจ้อง

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.FilterDescendantsInstances = { Workspace.Terrain }
local function groundY(x: number, z: number): number
	local hit = Workspace:Raycast(Vector3.new(x, 200, z), Vector3.new(0, -400, 0), rayParams)
	return if hit then hit.Position.Y else 0
end

local orb = Instance.new("Part")
orb.Name = "KrasueWisp"
orb.Shape = Enum.PartType.Ball
orb.Size = Vector3.new(1.1, 1.1, 1.1)
orb.Material = Enum.Material.Neon
orb.Color = COLOR
orb.Anchored = true
orb.CanCollide = false
orb.CanQuery = false
orb.CanTouch = false
orb.CastShadow = false
orb.Transparency = 1
local light = Instance.new("PointLight")
light.Color = COLOR
light.Range = 18 -- ส่องหญ้า/น้ำในนาข้างใต้ให้เห็นแต่ไกล (ลูกไฟเล็กเกินจะเห็นเองในหมอก)
light.Brightness = 0
light.Shadows = false
light.Parent = orb
-- รัศมีเรืองนุ่มๆ รอบลูกไฟ: วงซ้อนโปร่งขึ้นเรื่อยๆ (ไม่ใช้รูป ไม่ต้องอัปโหลด) เห็นในหมอกได้ไกลกว่าลูกไฟเปล่า
local halo = Instance.new("BillboardGui")
halo.Name = "Halo"
halo.Size = UDim2.fromScale(5, 5)
halo.LightInfluence = 0
halo.MaxDistance = 160
halo.Parent = orb
local rings: { Frame } = {}
for i, s in ipairs({ 1, 0.62, 0.36, 0.18 }) do
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromScale(s, s)
	f.BackgroundColor3 = if i == 4 then Color3.fromRGB(255, 225, 180) else COLOR
	f.BorderSizePixel = 0
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = f
	f.Parent = halo
	rings[i] = f
end
local RING_ALPHA = { 0.93, 0.85, 0.7, 0.35 } -- ความโปร่งตอนสว่างเต็ม (นอกสุดจางสุด)
orb.Parent = Workspace

local shown = 0 -- 0..1 ความสว่างที่แสดงอยู่ (ค่อยๆ เฟด)
local hiddenUntil = 0 -- ดับหนีหลังโดนจ้อง
local wanderSeed = 0 -- เปลี่ยนจุดหลังดับหนี
local stare = 0
local omenAt: number? = nil
local lastPos = SHOP + DIR * FAR_D

-- ไฟโผล่เฉพาะช่วง DUE_LEAD วินาทีก่อนผีใหญ่ตัวถัดไปถึงเวลา (Remotes "BigDueAt" จาก CoreLoop.Big.loop) แล้วค่อยๆ เข้าใกล้
--   (ผู้ใช้ 2026-11-29: เปรตเพิ่งผ่านไปไฟก็ขึ้นทันที ดูเหมือนลางผิดตัว)
local DUE_LEAD = 180
local function dueK(now: number): number?
	local due = tonumber(remotes:GetAttribute("BigDueAt"))
	if not due then
		return nil
	end
	local k = (now - (due - DUE_LEAD)) / DUE_LEAD
	return if k < 0 then nil else math.min(1, k)
end

local function wanted(now: number): boolean
	return remotes:GetAttribute("BigNext") == "Krasue"
		and remotes:GetAttribute("ShopOpen") == true
		and remotes:GetAttribute("GameOver") ~= true
		and remotes:GetAttribute("BigEvent") == nil
		and remotes:GetAttribute("BigOmen") ~= true -- ลางของผีใหญ่ตัวอื่น (ไฟไม่ได้ขึ้นอยู่ก่อน) = ห้ามโผล่ใหม่
		and ReplicatedStorage:GetAttribute("CutsceneRunning") ~= true
		and (tonumber(remotes:GetAttribute("NightProgress")) or 0) >= FROM_P
		and dueK(now) ~= nil
end

RunService.RenderStepped:Connect(function(dt: number)
	local now = Workspace:GetServerTimeNow()
	local tn = now % 3600 -- math.noise เพี้ยนกับเลขเวลาใหญ่ๆ (ค้างที่เดิม): ใช้เศษชั่วโมงแทน ทุกเครื่องยังตรงกัน
	-- (BigNext ถูกสุ่มใหม่ทันทีที่ผีใหญ่เริ่ม: ตอนลางขึ้น ใช้ไฟดวงที่แสดงอยู่ก่อนแล้ว = ยังเห็นอยู่ = ใช่กระสือ)
	if remotes:GetAttribute("BigOmen") == true and shown > 0.05 then
		omenAt = omenAt or os.clock()
	elseif remotes:GetAttribute("BigOmen") ~= true then
		omenAt = nil
	end
	local target = 0
	local pos: Vector3
	if omenAt then
		-- ลาง: พุ่งเข้าหาเถียงนาภายใน 3 วิ แล้วดับ (กระสือตัวจริงกำลังมาจากทางนั้น)
		local k = math.clamp((os.clock() - omenAt) / 3, 0, 1)
		local hutAt = Vector3.new(HUT.X, groundY(HUT.X, HUT.Z) + 4, HUT.Z)
		pos = lastPos:Lerp(hutAt, k * k)
		target = if k < 1 then 1 else 0
	else
		-- ใกล้เข้ามาตามเงิน และตามเวลาที่เหลือก่อนผีใหญ่ถึงเวลา (ใช้ค่าที่ไกลกว่า)
		local p = math.clamp(((tonumber(remotes:GetAttribute("NightProgress")) or 0) - FROM_P) / (TO_P - FROM_P), 0, 1)
		p = math.min(p, dueK(now) or 0)
		local d = FAR_D + (NEAR_D - FAR_D) * p
		-- ส่ายช้าๆ ด้านข้าง ±18 studs ขึ้นลงนิดๆ (ใช้เวลา server: ทุกเครื่องเห็นใกล้กัน)
		local side = math.noise(tn * 0.05, 3.1 + wanderSeed) * 36
		local fwd = math.noise(tn * 0.04, 8.7 + wanderSeed) * 10
		local xz = SHOP + DIR * (d + fwd) + SIDE * side
		local y = groundY(xz.X, xz.Z) + 3 + math.sin(tn * 0.9) * 0.6 + math.noise(tn * 0.3, 1.7) * 0.8
		pos = Vector3.new(xz.X, y, xz.Z)
		lastPos = pos
		if wanted(now) and now >= hiddenUntil then
			-- ดับวูบเป็นพักๆ (noise ต่ำ = ดับ)
			target = if math.noise(tn * 0.35, 5.5) < -0.32 then 0 else 1
		end
	end
	-- จ้องตรงๆ นาน = ดับหนีไปโผล่ที่อื่น
	local cam = Workspace.CurrentCamera
	if cam and shown > 0.5 and not omenAt then
		local sp, on = cam:WorldToViewportPoint(pos)
		local vs = cam.ViewportSize
		local off = Vector2.new((sp.X - vs.X / 2) / (vs.X / 2), (sp.Y - vs.Y / 2) / (vs.Y / 2)).Magnitude
		if on and sp.Z > 0 and off < CENTER then
			stare += dt
		else
			stare = math.max(0, stare - dt)
		end
		if stare > STARE_OUT then
			stare = 0
			hiddenUntil = now + 8 + math.random() * 7
			wanderSeed = math.random() * 50
		end
	end
	-- เฟดขึ้นช้า ดับเร็ว (วูบ)
	local rate = if target > shown then 0.8 else 4
	shown += math.clamp(target - shown, -rate * dt, rate * dt)
	orb.Position = pos
	orb.Transparency = 1 - shown * 0.85
	local flick = 1 + math.noise(tn * 6, 2.2) * 0.25
	light.Brightness = shown * 2.4 * flick
	for i, f in ipairs(rings) do
		f.BackgroundTransparency = 1 - (1 - RING_ALPHA[i]) * shown * flick
	end
end)

player.CharacterAdded:Connect(function()
	stare = 0
end)

-- ================================================================ ลำแสงกระสือส่องเข้าร้าน (ผู้ใช้ 2026-11-28 "ทำให้ชัดขึ้น")
-- ตอนกระสือบินวน (Remotes BigEvent == "Krasue"): SpotLight มีเงาที่ตัวกระสือ เล็งเข้ากลางเพิงทุกเฟรม (ฝั่งเครื่องนี้ ลื่นไม่กระตุก)
--   ผนังสังกะสีบังแสง ลอดได้แค่ตามช่อง/รอยต่อ = เส้นแสงคมๆ บนพื้น/ผนังในร้าน ไล่วนตามที่กระสือบินรอบ
local BEAM_AT = Vector3.new(SHOP.X, 3.5, SHOP.Z)
local beamAtt: Attachment? = nil
local beam: SpotLight? = nil
local function beamRoot(): BasePart?
	local ap = Workspace:FindFirstChild("AnomalyProps")
	local g = ap and ap:FindFirstChild("BigEvent_Krasue")
	local r = g and g:FindFirstChild("RootPart", true)
	return if r and r:IsA("BasePart") then r else nil
end
RunService.RenderStepped:Connect(function()
	local root = if remotes:GetAttribute("BigEvent") == "Krasue" then beamRoot() else nil
	if not root then
		if beamAtt then
			beamAtt:Destroy()
			beamAtt, beam = nil, nil
		end
		return
	end
	if not beamAtt or beamAtt.Parent ~= root then
		if beamAtt then
			beamAtt:Destroy()
		end
		local a = Instance.new("Attachment")
		a.Name = "KrasueBeam"
		local s = Instance.new("SpotLight")
		s.Color = Color3.fromRGB(255, 120, 50)
		s.Shadows = true
		s.Range = 45
		s.Angle = 75
		s.Brightness = 0
		s.Face = Enum.NormalId.Front
		s.Parent = a
		a.Parent = root
		beamAtt, beam = a, s
	end
	local att = beamAtt :: Attachment
	att.WorldCFrame = CFrame.lookAt(root.Position, BEAM_AT)
	-- ใกล้ร้านยิ่งสว่าง (ตอนบินเข้า/ออกไกลๆ ไม่ส่องทั้งทุ่ง) + ไหววูบๆ เหมือนเปลวไฟ
	local d = (Vector3.new(root.Position.X, 0, root.Position.Z) - Vector3.new(SHOP.X, 0, SHOP.Z)).Magnitude
	local near = math.clamp(1 - (d - 25) / 30, 0, 1)
	local tn = Workspace:GetServerTimeNow() % 3600
	if beam then
		beam.Brightness = near * (9 + math.noise(tn * 5, 9.1) * 3)
	end
end)
