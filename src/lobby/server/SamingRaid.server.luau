--!strict
-- SamingRaid.server.luau (Lobby) — วัดเพิ่งโดนเสือสมิงบุกถล่มเมื่อคืน (ผู้ใช้ 2026-12-09: ธีมอัปเดตเสือสมิง ให้คนกลับมาเล่นวันอัปเดตแปลกใจ ตื่นเต้น)
--   ** เปิด/ปิดทั้งหมดที่ ENABLED ค่าเดียว ** (ปิด = ไม่สร้าง ไม่ขยับอะไรเลย + client ไม่เล่นเสียงคำราม/นกบิน)
--   ไฟล์ place ไม่ถูกแก้: ของใหม่สร้างตอนรันใน Workspace.SamingRaid · ของเดิมที่ล้ม/คว่ำ/พัง ขยับหรือซ่อนตอนรันเท่านั้น
--   ไม่แตะแสง (Lobby ต้องสว่างเท่าเดิม) · ไม่แตะของศักดิ์สิทธิ์ (อุโบสถ ศาลาพระ เมรุ สถูป ตู้บริจาค กุฏิ ซุ้มประตูที่มีพระ)
--   ไม่ขวางของเล่นเกม: วงสร้างห้อง (x ±42) แผงขาย Game Pass (14,78) ทางเดินกลาง (x ±5) จุดเกิด (14,32)
--   ไม่มีเลือด/บาดแผล/ซาก (กฎบัญชี) — ความรุนแรงมาจากของพัง ขนาด และเรื่องราว
--   เรื่องราว: ชาวบ้านตั้งกรงไม้ดักเสือกลางลาน -> มันพังกรงออกมา (ซี่กรงงอออก ประตูกระเด็น) -> อาละวาด:
--     ต้นมะม่วงโค่นทับกำแพงวัด / รถเข็นล้มตะแคง เสาไฟเอียง / พุ่งชนกำแพงหน้าวัดทะลุเป็นช่อง แล้วหายไป
--     -> ผู้ใหญ่บ้านกั้นเชือกรอบกรง ตั้งป้ายเตือน + ติดประกาศอำเภอ/หนังสือพิมพ์ (POSTERS)
--   ผู้เล่นเดินได้แค่ในลาน (กำแพงล่องหน x ±63, z -20..89 + ทางซุ้มประตู x ±21): กำแพงวัด z 93 อยู่นอกเขต มองเห็นจากลานและฉากเปิด
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ENABLED = false -- ปิด 2026-12-14: ธีมอัปเดตแม่นาค (MaeNakWard) แทน
-- โปสเตอร์อัปเดต "เงาร้ายในพงไพร" (ผู้ใช้ 2026-12-09 ทำมาเอง ภาษาไทยอย่างเดียว ไม่บอกตรงๆ ว่าเป็นสมิง)
--   ใส่ "rbxassetid://<รหัสรูป>" ทีละใบ · ว่าง = ใบนั้นไม่ขึ้น (ไม่มีกระดาษเปล่า)
--   newspaper = หนังสือพิมพ์ "สยามวิกาล" (บอร์ดข้างป้ายเตือนหน้ากรง)
--   notice    = ประกาศอำเภอแบบมีเนื้อความ (เสาไฟขวาบน PlazaPole_7 ใกล้โบสถ์)
--   notice2   = ประกาศอำเภอแบบรูปใหญ่ (เสาไฟซ้ายล่าง PlazaPole_5 หันหาจุดเกิด)
local POSTERS = { -- ผู้ใช้อัปโหลดเอง 2026-12-09 (Image, queue966) · ไฟล์ต้นฉบับ assets/posters/ngaraai_update/
	newspaper = "rbxassetid://95153257071615",
	notice = "rbxassetid://137288861277946",
	notice2 = "rbxassetid://98637418041090",
}

ReplicatedStorage:SetAttribute("SamingRaid", ENABLED) -- client/SamingRaidAmbience อ่านค่านี้
if not ENABLED then
	return
end

local lobby = Workspace:WaitForChild("TempleLobby", 30)
if not lobby then
	return
end
local Bilingual = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Bilingual")) :: any

local folder = Instance.new("Folder")
folder.Name = "SamingRaid"

local rng = Random.new(2612) -- สุ่มแบบเดิมทุกเซิร์ฟเวอร์ (ทุกคนเห็นเหมือนกัน)

local GOUGE = Color3.fromRGB(46, 32, 22)
local RAW_WOOD = Color3.fromRGB(196, 160, 112)
local BAMBOO = Color3.fromRGB(150, 122, 74)
local BAMBOO_DARK = Color3.fromRGB(104, 82, 50)
local ROPE = Color3.fromRGB(196, 168, 104)
local FURROW = Color3.fromRGB(64, 50, 38)
local DIRT = Color3.fromRGB(112, 88, 64)
local LEAF = Color3.fromRGB(70, 104, 48)
local HAZARD_Y = Color3.fromRGB(232, 190, 40)
local HAZARD_K = Color3.fromRGB(28, 26, 24)

local function plain(name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material, transp: number?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	p.Transparency = transp or 0
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Parent = folder
	return p
end
-- ชิ้นใหญ่ที่ควรมีเงา/ชนได้ (กรง ป้าย แผงกั้น)
local function solid(name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material): Part
	local p = plain(name, size, cf, color, mat)
	p.CastShadow = true
	p.CanCollide = true
	return p
end
-- ท่อนกลม (ไม้ไผ่/เสา/เชือก) จากจุด a ไปจุด b
local function rod(name: string, a: Vector3, b: Vector3, dia: number, color: Color3, mat: Enum.Material, collide: boolean?): Part
	local d = b - a
	local cf = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0) -- แกน X ของ Cylinder = ทิศ a->b
	local p = if collide then solid(name, Vector3.new(d.Magnitude, dia, dia), cf, color, mat) else plain(name, Vector3.new(d.Magnitude, dia, dia), cf, color, mat)
	p.Shape = Enum.PartType.Cylinder
	p.CastShadow = true
	return p
end

local function hitOn(target: Instance, origin: Vector3, dir: Vector3): RaycastResult?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { target }
	return Workspace:Raycast(origin, dir, params)
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.FilterDescendantsInstances = {
	lobby:FindFirstChild("TemplePlaza") or lobby,
	lobby:FindFirstChild("TemplePath") or lobby,
	lobby:FindFirstChild("TempleGround") or lobby,
}
local function groundY(x: number, z: number): number
	local h = Workspace:Raycast(Vector3.new(x, 20, z), Vector3.new(0, -40, 0), groundParams)
	return if h then h.Position.Y else 0.3
end

-- ซ่อนชิ้นแมพเดิมตอนรัน (กำแพงที่ถูกชนทะลุ) · ไฟล์ place ไม่ถูกแก้
local function hide(inst: Instance)
	local all = inst:GetDescendants()
	table.insert(all, inst)
	for _, d in ipairs(all) do
		if d:IsA("BasePart") then
			d.Transparency = 1
			d.CanCollide = false
			d.CanQuery = false
			d.CastShadow = false
		elseif d:IsA("Decal") or d:IsA("Texture") then
			(d :: any).Transparency = 1
		end
	end
end
-- หมุนโมเดลรอบแกนผ่านจุดหนึ่ง (ล้ม/เอียง/คว่ำ)
local function tip(model: Model, hinge: Vector3, rot: CFrame)
	local h = CFrame.new(hinge)
	model:PivotTo(h * rot * h:Inverse() * model:GetPivot())
end

-- ---------------------------------------------------------------- รอยเล็บ (ร่องเข้ม + ขอบเนื้อวัสดุถลอก) อ่านออกในที่สว่าง
type Palette = { core: Color3, edge: Color3, edgeMat: Enum.Material }
local WOOD: Palette = { core = GOUGE, edge = RAW_WOOD, edgeMat = Enum.Material.Wood }
local PLASTER: Palette = { core = Color3.fromRGB(96, 82, 76), edge = Color3.fromRGB(226, 208, 200), edgeMat = Enum.Material.Plaster }
local function gouge(c: Vector3, along: Vector3, n: Vector3, len: number, width: number, pal: Palette)
	local side = n:Cross(along).Unit
	local segs = 4
	local prev = c - along * (len / 2)
	for i = 1, segs do
		local t = i / segs
		local nextP = c - along * (len / 2) + along * (len * t) + side * (if i == segs then 0 else (rng:NextNumber() - 0.5) * 0.025)
		local mid = (prev + nextP) / 2
		local seg = nextP - prev
		local w = width * math.max(0.35, math.sin(math.pi * (t - 0.5 / segs)) ^ 0.7)
		-- fromMatrix ส่งแค่ 2 แกน (แกนที่ 3 ให้ Roblox คำนวณ): ส่ง n เป็นแกนที่ 3 = มือซ้าย ท่อนบิดเป็นขีดแนวนอน (ทดสอบ 2026-12-09)
		plain("RaidGouge", Vector3.new(w, seg.Magnitude + 0.12, 0.04), CFrame.fromMatrix(mid + n * 0.025, side, seg.Unit), pal.core, Enum.Material.SmoothPlastic)
		local ew = w * 0.45
		plain("RaidGougeEdge", Vector3.new(ew, seg.Magnitude + 0.06, 0.03), CFrame.fromMatrix(mid + n * 0.03 + side * (w / 2 + ew / 2), side, seg.Unit), pal.edge, pal.edgeMat)
		prev = nextP
	end
end
local function rake(c: Vector3, along: Vector3, n: Vector3, count: number, len: number, pal: Palette, spacing: number?, width: number?)
	local side = n:Cross(along).Unit
	local sp = spacing or 0.5
	for i = 1, count do
		local off = (i - (count + 1) / 2) * sp
		local l = len * (if i == 1 or i == count then 0.8 else 1) * (0.92 + rng:NextNumber() * 0.16)
		gouge(c + side * off + along * ((rng:NextNumber() - 0.5) * 0.25), along, n, l, width or 0.16, pal)
	end
end

-- ทรงรี (SpecialMesh Sphere ยืดเต็มขนาดชิ้น): อุ้งเท้า นิ้ว ผลไม้ คราบน้ำ ให้ขอบมนแทนจานกลมแข็งๆ
local function oval(name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material, transp: number?): Part
	local p = plain(name, size, cf, color, mat, transp)
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.Sphere
	m.Parent = p
	return p
end

-- ---------------------------------------------------------------- รอยตีนเสือ (ผู้ใช้ 2026-12-09: รอบแรกเป็นจุดกลมๆ ดูไม่เหมือน "ทำดีๆ เลย")
-- รูปจริงของรอยเสือ (pugmark): อุ้งใหญ่กว้างกว่ายาว ขอบหลังเป็น 3 พู · นิ้ว 4 นิ้วรีเรียงโค้ง ไม่มีรอยเล็บ (แมวเก็บเล็บ)
--   จมลงในโคลน: แอ่งอุ้ง/นิ้วสีโคลนเปียกเข้ม + คราบดินรอบรอยจางๆ · เท้าซ้าย/ขวากลับด้านกัน (นิ้วนำเยื้องคนละข้าง)
--   fresh 1 = สดเปียกเข้ม (ใกล้กรง) -> 0 = แห้งจาง (ปลายทาง)
local PRINT_DARK = Color3.fromRGB(56, 42, 30)
local PRINT_PAD = Color3.fromRGB(70, 54, 40)
local PRINT_RIM = Color3.fromRGB(108, 88, 66)
local function paw(x: number, z: number, yaw: number, side: number, fresh: number)
	local y = groundY(x, z)
	local base = CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0)
	local k = 1.15
	local t = 0.12 + (1 - fresh) * 0.42
	local function o(name: string, sx: number, sz: number, ox: number, oz: number, rot: number, color: Color3, transp: number, layer: number)
		oval(name, Vector3.new(sx * k, 0.04, sz * k), base * CFrame.new(ox * k * side, 0.012 + layer * 0.006, oz * k) * CFrame.Angles(0, math.rad(rot * side), 0), color, Enum.Material.Mud, transp)
	end
	-- คราบดินโคลนรอบรอย (ดินที่โดนเหยียบแตกออก)
	o("RaidPawRim", 1.55, 1.8, 0.03, -0.06, 4, PRINT_RIM, 0.7 + (1 - fresh) * 0.18, 0)
	-- อุ้งใหญ่: ตัวหลัก + 3 พูด้านหลัง
	o("RaidPawPrint", 0.92, 0.62, 0, 0.14, 0, PRINT_PAD, t, 1)
	o("RaidPawPrint", 0.36, 0.32, -0.27, 0.4, 10, PRINT_DARK, t, 2)
	o("RaidPawPrint", 0.34, 0.3, 0, 0.45, 0, PRINT_DARK, t, 2)
	o("RaidPawPrint", 0.36, 0.32, 0.27, 0.4, -10, PRINT_DARK, t, 2)
	-- นิ้ว 4 นิ้ว (นิ้วที่ 3 นำหน้าสุด เหมือนเท้าจริง)
	o("RaidPawToe", 0.25, 0.35, -0.46, -0.22, 20, PRINT_DARK, t, 2)
	o("RaidPawToe", 0.27, 0.38, -0.17, -0.44, 7, PRINT_DARK, t, 2)
	o("RaidPawToe", 0.27, 0.39, 0.15, -0.49, -5, PRINT_DARK, t, 2)
	o("RaidPawToe", 0.25, 0.35, 0.45, -0.27, -18, PRINT_DARK, t, 2)
end
-- ทางเดิน: เสือเดินเท้าหลังทับรอยเท้าหน้า (เห็นเป็นแถวเดียว ซ้าย-ขวาสลับ เยื้องกันแคบๆ)
--   บางรอยหาย (พื้นแข็ง) · ไกลกรงยิ่งจาง (โคลนที่ติดเท้าแห้ง)
local function trail(points: { Vector2 }, step: number)
	local total = 0
	for i = 1, #points - 1 do
		total += (points[i + 1] - points[i]).Magnitude
	end
	local side, done = 1, 0
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local d = b - a
		local dir = d.Unit
		for s = 0, math.max(1, math.floor(d.Magnitude / step)) - 1 do
			local walked = done + s * step
			if rng:NextNumber() > 0.08 then
				local wobble = (rng:NextNumber() - 0.5) * 0.12
				local q = a + dir * (s * step + wobble) + Vector2.new(-dir.Y, dir.X) * (0.45 * side)
				local yaw = math.atan2(-dir.X, -dir.Y) + side * math.rad(4) + (rng:NextNumber() - 0.5) * 0.08
				paw(q.X, q.Y, yaw, side, math.clamp(1 - walked / total * 0.85, 0.15, 1))
			end
			side = -side
		end
		done += d.Magnitude
	end
end

-- ---------------------------------------------------------------- เศษของ
local function rubble(at: Vector3, n: number, spread: number?)
	local cols = { Color3.fromRGB(200, 170, 164), Color3.fromRGB(214, 192, 184), Color3.fromRGB(176, 146, 138) }
	local sp = spread or 1.6
	for _ = 1, n do
		local x, z = at.X + (rng:NextNumber() - 0.5) * sp, at.Z + (rng:NextNumber() - 0.5) * sp * 0.6
		local s = 0.2 + rng:NextNumber() * 0.5
		plain("RaidRubble", Vector3.new(s * 1.3, s * 0.6, s), CFrame.new(x, groundY(x, z) + s * 0.3, z) * CFrame.Angles(rng:NextNumber() * 0.6, rng:NextNumber() * 6.28, rng:NextNumber() * 0.6), cols[rng:NextInteger(1, #cols)], Enum.Material.Plaster)
	end
end
-- ---------------------------------------------------------------- ของจากรถเข็นกระจาย (ผู้ใช้ 2026-12-09: รอบแรกเป็นกล่องทึบ/ลูกบอล/แท่ง ดูไม่ดี)
--   ลังไม้ระแนงจริง (มีช่องระหว่างไม้) · มะม่วงทรงรี · ขวดมีคอขวด/ฝา บางขวดแตกมีเศษแก้ว+น้ำหก · กระจาดคว่ำ · ถุงขนม
--   จัดเป็นกลุ่มมีเรื่องราว (ลังแตกผลไม้ไหลออกเป็นแนว) ไม่โรยสุ่มทั่วๆ
local CRATE_WOOD = Color3.fromRGB(164, 126, 82)
local function onGround(x: number, z: number, yaw: number): CFrame
	return CFrame.new(x, groundY(x, z), z) * CFrame.Angles(0, yaw, 0)
end
local function mango(cf: CFrame)
	local cols = { Color3.fromRGB(232, 172, 52), Color3.fromRGB(214, 140, 40), Color3.fromRGB(150, 172, 60), Color3.fromRGB(196, 176, 64) }
	oval("RaidMango", Vector3.new(0.34, 0.3, 0.48), cf * CFrame.new(0, 0.15, 0) * CFrame.Angles(0, rng:NextNumber() * 6.28, math.rad((rng:NextNumber() - 0.5) * 30)), cols[rng:NextInteger(1, #cols)], Enum.Material.SmoothPlastic)
end
-- ลังไม้ระแนง ขนาด s (cf = กลางก้นลังบนพื้น) · broken = ด้านหน้า (-Z) พังหลุด ไม้ระแนงหล่นข้างลัง
local function crate(cf: CFrame, s: number, broken: boolean?, full: boolean?)
	local h = s * 0.75
	plain("RaidCrate", Vector3.new(s, 0.08, s), cf * CFrame.new(0, 0.04, 0), CRATE_WOOD:Lerp(GOUGE, 0.15), Enum.Material.WoodPlanks)
	for _, c in ipairs({ { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }) do
		plain("RaidCrate", Vector3.new(0.1, h, 0.1), cf * CFrame.new(c[1] * (s / 2 - 0.05), h / 2, c[2] * (s / 2 - 0.05)), CRATE_WOOD:Lerp(GOUGE, 0.25), Enum.Material.Wood)
	end
	for side = 0, 3 do
		local rot = CFrame.Angles(0, side * math.pi / 2, 0)
		for j = 1, 3 do
			if not (broken and side == 0 and j >= 2) then
				plain("RaidCrate", Vector3.new(s - 0.12, h * 0.2, 0.05), cf * rot * CFrame.new(0, h * (j - 0.55) / 3.2 + 0.1, s / 2 - 0.03), CRATE_WOOD, Enum.Material.WoodPlanks)
			end
		end
	end
	if broken then
		for j = 1, 2 do
			plain("RaidCrate", Vector3.new(s * 0.9, 0.05, h * 0.2), cf * CFrame.new(-0.3 + j * 0.5, 0.04, -s / 2 - 0.5 - j * 0.35) * CFrame.Angles(0, math.rad(15 + j * 40), 0), CRATE_WOOD, Enum.Material.WoodPlanks)
		end
	end
	if full then
		for _ = 1, 5 do
			mango(cf * CFrame.new((rng:NextNumber() - 0.5) * s * 0.6, h - 0.35, (rng:NextNumber() - 0.5) * s * 0.6))
		end
	end
end
-- ขวดแก้วนอนบนพื้น (ตัว + คอ + ฝา) · broken = เหลือก้นขวด + เศษแก้ว + น้ำหกเป็นแอ่ง
local GLASS = { Color3.fromRGB(86, 58, 26), Color3.fromRGB(48, 92, 52), Color3.fromRGB(170, 176, 170) }
local function bottle(cf: CFrame, broken: boolean?)
	local col = GLASS[rng:NextInteger(1, #GLASS)]
	local base = cf * CFrame.new(0, 0.13, 0)
	if broken then
		oval("RaidSpill", Vector3.new(1.5, 0.02, 1.1), cf * CFrame.new(0.3, 0.012, 0), Color3.fromRGB(46, 36, 26), Enum.Material.SmoothPlastic, 0.5)
		local stub = plain("RaidBottle", Vector3.new(0.3, 0.26, 0.26), base, col, Enum.Material.Glass, 0.15)
		stub.Shape = Enum.PartType.Cylinder
		for _ = 1, 6 do
			local sh = plain("RaidGlass", Vector3.new(0.05, 0.12 + rng:NextNumber() * 0.1, 0.14), cf * CFrame.new(0.3 + (rng:NextNumber() - 0.5) * 1.3, 0.04, (rng:NextNumber() - 0.5) * 0.9) * CFrame.Angles(rng:NextNumber() * 3, rng:NextNumber() * 6, math.rad(80)), col, Enum.Material.Glass, 0.15)
			sh.Shape = Enum.PartType.Wedge
		end
		return
	end
	local body = plain("RaidBottle", Vector3.new(0.62, 0.26, 0.26), base, col, Enum.Material.Glass, 0.15)
	body.Shape = Enum.PartType.Cylinder
	local neck = plain("RaidBottle", Vector3.new(0.24, 0.12, 0.12), base * CFrame.new(0.42, 0, 0), col, Enum.Material.Glass, 0.15)
	neck.Shape = Enum.PartType.Cylinder
	local cap = plain("RaidBottle", Vector3.new(0.05, 0.13, 0.13), base * CFrame.new(0.56, 0, 0), Color3.fromRGB(190, 160, 60), Enum.Material.Metal)
	cap.Shape = Enum.PartType.Cylinder
end
-- กระจาดสานคว่ำ มะม่วงกลิ้งออกมาจากใต้ขอบ
local function basket(cf: CFrame)
	local b = plain("RaidBasket", Vector3.new(0.5, 1.4, 1.4), cf * CFrame.new(0, 0.32, 0) * CFrame.Angles(0, 0, math.rad(78)), Color3.fromRGB(184, 146, 90), Enum.Material.Fabric)
	b.Shape = Enum.PartType.Cylinder
	local rim = plain("RaidBasket", Vector3.new(0.12, 1.5, 1.5), cf * CFrame.new(0.18, 0.62, 0) * CFrame.Angles(0, 0, math.rad(78)), Color3.fromRGB(160, 124, 74), Enum.Material.Fabric) -- ขอบสาน (Wood ดูเป็นตอไม้: ทดสอบ 2026-12-09)
	rim.Shape = Enum.PartType.Cylinder
	for j = 1, 4 do
		mango(cf * CFrame.new(-0.6 - j * 0.42, 0, (rng:NextNumber() - 0.5) * 0.8))
	end
end
local SNACK = { Color3.fromRGB(196, 54, 46), Color3.fromRGB(48, 96, 180), Color3.fromRGB(236, 196, 52), Color3.fromRGB(60, 150, 80) }
local function snack(cf: CFrame)
	plain("RaidSnack", Vector3.new(0.5, 0.1, 0.72), cf * CFrame.new(0, 0.05, 0) * CFrame.Angles(math.rad((rng:NextNumber() - 0.5) * 8), rng:NextNumber() * 6.28, 0), SNACK[rng:NextInteger(1, #SNACK)], Enum.Material.Plastic)
end
-- กองของที่หล่นจากรถเข็น (cx, cz = กลางกอง) · dir = ทิศที่ของไหล/กลิ้งออกไป
local function spill(cx: number, cz: number, dir: Vector2, big: boolean)
	local d = dir.Unit
	local sideV = Vector2.new(-d.Y, d.X)
	-- จุดบนพื้น: f = ระยะตามทิศไหล, s = ระยะออกข้าง, yaw = หันรอบแกนตั้ง
	local function g(f: number, s: number, yaw: number?): CFrame
		local q = Vector2.new(cx, cz) + d * f + sideV * s
		return onGround(q.X, q.Y, yaw or 0)
	end
	-- ลังแตกนอนตะแคง ปากลังหันตามทิศไหล มะม่วงไหลออกเป็นแนวแผ่กว้างขึ้น
	local yaw = math.atan2(-d.X, -d.Y)
	crate(g(0, 0, yaw) * CFrame.new(0, 0.62, 0) * CFrame.Angles(math.rad(-88), 0, 0) * CFrame.new(0, -0.62, 0), 1.35, true)
	for j = 1, (if big then 11 else 6) do
		local f = 1.1 + j * 0.32 + rng:NextNumber() * 0.3
		mango(g(f, (rng:NextNumber() - 0.5) * (0.4 + f * 0.35)))
	end
	if big then
		crate(g(-1.6, 2.2, 0.3), 1.25, false, true) -- ลังที่ยังตั้งอยู่ มะม่วงเต็มลัง
		crate(g(2.4, -2.6, rng:NextNumber()) * CFrame.new(0, 0.95, 0) * CFrame.Angles(math.rad(180), 0, 0), 1.2) -- ลังคว่ำ
		basket(g(-0.5, -2.8, yaw + 1.2))
		bottle(g(3.2, 1.6, 0.4), true)
		bottle(g(-2.8, -0.8, 2.0), true)
		for j = 1, 3 do
			bottle(g(1.5 + j * 0.9, -1 + j * 0.8, rng:NextNumber() * 6.28))
		end
		for j = 1, 5 do
			snack(g(-1 + j * 0.9, 3 - j * 1.3))
		end
	else
		bottle(g(1.8, 1.0, 1.0), true)
		bottle(g(2.6, -0.8, 2.6))
		snack(g(1.0, -1.4))
		snack(g(-1.2, 1.2))
	end
end
local function leaves(cx: number, cz: number, r: number, n: number)
	for _ = 1, n do
		local a, d = rng:NextNumber() * 6.28, rng:NextNumber() * r
		local x, z = cx + math.cos(a) * d, cz + math.sin(a) * d
		local s = 0.5 + rng:NextNumber() * 0.7
		plain("RaidLeaf", Vector3.new(s, 0.05, s * 0.55), CFrame.new(x, groundY(x, z) + 0.04, z) * CFrame.Angles(0, rng:NextNumber() * 6.28, math.rad((rng:NextNumber() - 0.5) * 20)), LEAF:Lerp(Color3.fromRGB(120, 110, 50), rng:NextNumber() * 0.5), Enum.Material.Grass)
	end
end

-- ================================================================ 1) กรงดักเสือพังกลางลาน (ชิ้นเอก)
-- กรงไม้ไผ่ 9 x 9 สูง 7 · ด้านหน้า (+Z หันหาซุ้มประตู = ทางที่ผู้เล่นเดินเข้ามา) ซี่กรงหักงอพับออกด้านนอก
-- เสามุมหน้าขวาหัก ท่อนบนล้มลงพื้น · คานหน้าหักเป็นสองท่อนห้อย · ประตูกรงหลุดกระเด็นไปนอนบนพื้น · เหยื่อล่อ (กระสอบข้าว) ฉีก
local CAGE = Vector3.new(-14, groundY(-14, 46), 46) -- ขอบขวาเชือกกั้นถึงแค่ขอบทางเดินกลาง (x -4.4)
do
	local H, W = 8.5, 6 -- สูง / ครึ่งกว้าง (เสือในเกมตัวยาว ~13 กรงต้องใหญ่พอให้เชื่อว่าขังมันได้)
	local c = CAGE
	local function at(x: number, y: number, z: number): Vector3
		return c + Vector3.new(x, y, z)
	end
	-- พื้นกรง (แคร่ไม้ไผ่)
	solid("CageFloor", Vector3.new(W * 2 + 0.6, 0.35, W * 2 + 0.6), CFrame.new(at(0, 0.18, 0)), BAMBOO_DARK, Enum.Material.WoodPlanks)
	-- เสามุม (มุมหน้าขวาหัก)
	for _, m in ipairs({ { -1, -1 }, { 1, -1 }, { -1, 1 } }) do
		rod("CagePost", at(m[1] * W, 0.3, m[2] * W), at(m[1] * W, H, m[2] * W), 0.55, BAMBOO_DARK, Enum.Material.Wood, true)
	end
	rod("CagePost", at(W, 0.3, W), at(W, 2.6, W), 0.55, BAMBOO_DARK, Enum.Material.Wood, true) -- ตอเสาหัก
	rod("CagePostBroken", at(W + 0.6, 0.35, W + 1.2), at(W + 1.8, 0.55, W + 5.6), 0.55, BAMBOO_DARK, Enum.Material.Wood) -- ท่อนบนล้มลงพื้น
	-- คานบน: หลัง/ซ้าย/ขวาปกติ (ขวาหักปลายหน้า) · คานหน้าหักเป็นสองท่อนห้อยลง
	rod("CageBeam", at(-W, H, -W), at(W, H, -W), 0.4, BAMBOO_DARK, Enum.Material.Wood)
	rod("CageBeam", at(-W, H, -W), at(-W, H, W), 0.4, BAMBOO_DARK, Enum.Material.Wood)
	rod("CageBeam", at(W, H, -W), at(W, H - 0.6, W - 1.4), 0.4, BAMBOO_DARK, Enum.Material.Wood)
	rod("CageBeam", at(-W, H, W), at(-0.6, H - 1.8, W + 0.6), 0.4, BAMBOO_DARK, Enum.Material.Wood)
	rod("CageBeam", at(0.8, 2.2, W + 1.4), at(3.6, 0.4, W + 2.4), 0.4, BAMBOO_DARK, Enum.Material.Wood)
	-- ซี่กรงด้านหลัง/ซ้าย/ขวา (ตรง)
	for i = -4, 4 do
		local o = i * (W / 4.6)
		rod("CageBar", at(o, 0.3, -W), at(o, H, -W), 0.22, BAMBOO, Enum.Material.Wood, true)
		rod("CageBar", at(-W, 0.3, o), at(-W, H, o), 0.22, BAMBOO, Enum.Material.Wood, true)
		if i < 3 then
			rod("CageBar", at(W, 0.3, o), at(W, H - (if i > 0 then 0.5 * i else 0), o), 0.22, BAMBOO, Enum.Material.Wood, true)
		end
	end
	-- ซี่กรงด้านหน้า: ตรงกลางโดนดันพับออกด้านนอก (+Z) ยิ่งกลางยิ่งงอมาก บางซี่หักท่อนบนหายไปนอนบนพื้น
	for i = -4, 4 do
		local o = i * (W / 4.6)
		local k = 1 - math.abs(i) / 4 -- 1 กลาง -> 0 ขอบ
		if k <= 0.05 then
			rod("CageBar", at(o, 0.3, W), at(o, H, W), 0.22, BAMBOO, Enum.Material.Wood, true)
		else
			local bendY = 2.2 + (1 - k) * 2.4
			local base, bend = at(o, 0.3, W), at(o, bendY, W + 0.25 * k)
			rod("CageBar", base, bend, 0.22, BAMBOO, Enum.Material.Wood, true)
			if i == 0 or i == 1 then
				-- หักขาด ท่อนบนกระเด็นไปนอนพื้น
				local gx, gz = o + rng:NextNumber() * 1.5 - 0.3, W + 3 + rng:NextNumber() * 3
				rod("CageBarBroken", at(gx, 0.15, gz), at(gx + 2.4 * (rng:NextNumber() - 0.5), 0.15, gz + 3.6), 0.22, BAMBOO, Enum.Material.Wood)
			else
				local ang = math.rad(25 + 55 * k)
				local len = H - bendY
				local tipP = bend + Vector3.new(i * 0.12, math.cos(ang) * len, math.sin(ang) * len)
				rod("CageBar", bend, tipP, 0.22, BAMBOO, Enum.Material.Wood)
			end
		end
	end
	-- หลังคา: ไม้ไผ่ที่เหลือไม่กี่ซี่ (ที่เหลือหลุดไปตอนมันดันออก)
	for _, o in ipairs({ -3.6, -2.2, -0.8 }) do
		rod("CageRoof", at(-W, H + 0.1, o), at(W, H + 0.1 - (if o > -1 then 0.7 else 0), o), 0.22, BAMBOO, Enum.Material.Wood)
	end
	-- ประตูกรงหลุดกระเด็น นอนเอียงบนพื้นหน้ากรง
	do
		local dc = CFrame.new(at(7.2, 0.25, W + 2.8)) * CFrame.Angles(0, math.rad(62), 0) * CFrame.Angles(math.rad(-86), 0, 0)
		local function dr(a: Vector3, b: Vector3, dia: number)
			rod("CageDoor", (dc * CFrame.new(a)).Position, (dc * CFrame.new(b)).Position, dia, BAMBOO, Enum.Material.Wood)
		end
		dr(Vector3.new(-1.8, 0, 0), Vector3.new(1.8, 0, 0), 0.3)
		dr(Vector3.new(-1.8, 4.6, 0), Vector3.new(1.8, 4.6, 0), 0.3)
		dr(Vector3.new(-1.8, 0, 0), Vector3.new(-1.8, 4.6, 0), 0.3)
		for x = -1.0, 1.0, 0.65 do
			dr(Vector3.new(x, 0, 0), Vector3.new(x + (if x > 0.5 then 0.4 else 0), 4.6 - (if x > 0.5 then 1.6 else 0), 0), 0.2)
		end
	end
	-- เชือกมัดประตูขาด + เหยื่อล่อ (กระสอบข้าวฉีก ข้าวสารหก) ในกรง
	rod("CageRope", at(W - 0.2, 4.2, W), at(W + 0.5, 2.6, W + 0.9), 0.1, ROPE, Enum.Material.Fabric)
	rod("CageRope", at(W + 0.5, 0.2, W + 1.6), at(W + 2.6, 0.2, W + 2.4), 0.1, ROPE, Enum.Material.Fabric)
	solid("CageBaitSack", Vector3.new(1.6, 1.0, 1.1), CFrame.new(at(-2.2, 0.85, -2.6)) * CFrame.Angles(0, math.rad(20), math.rad(70)), Color3.fromRGB(176, 150, 106), Enum.Material.Fabric)
	for _ = 1, 10 do
		local x, z = -1 + rng:NextNumber() * 2.2, -2.4 + rng:NextNumber() * 1.8
		plain("CageRice", Vector3.new(0.5, 0.06, 0.4), CFrame.new(at(x, 0.38, z)) * CFrame.Angles(0, rng:NextNumber() * 6, 0), Color3.fromRGB(236, 230, 214), Enum.Material.Sand)
	end
	-- รอยเล็บบนเสามุมหลัง (ตอนมันตะกุยอยู่ในกรง) + ร่องเล็บบนพื้นแคร่
	rake(at(-W + 0.29, 3.6, -W + 0.7), Vector3.new(0, 1, 0.25).Unit, Vector3.new(1, 0, 0), 3, 1.6, WOOD, 0.3, 0.12)
	rake(at(0.6, 0.36, 0.6), Vector3.new(0.3, 0, 1).Unit, Vector3.new(0, 1, 0), 4, 3.0, WOOD, 0.45, 0.18)
end

-- ================================================================ 2) รอยเล็บยักษ์บนพื้นลาน (เห็นจากไกล) ระหว่างกรงกับจุดเกิด
do
	local c = Vector3.new(2, groundY(2, 37), 37)
	local along = Vector3.new(0.6, 0, -0.8).Unit
	local n = Vector3.yAxis
	local side = n:Cross(along).Unit
	for i = 1, 4 do
		local off = (i - 2.5) * 1.1
		local len = (if i == 1 or i == 4 then 7.5 else 9.5) * (0.92 + rng:NextNumber() * 0.16)
		local p = c + side * off + along * ((rng:NextNumber() - 0.5) * 0.8)
		plain("RaidFurrow", Vector3.new(0.5, len, 0.05), CFrame.fromMatrix(p + n * 0.02, side, along), FURROW, Enum.Material.Ground, 0.15)
		-- ขอบร่องที่ดินพลิกขึ้นมา + เศษดินกระเด็นท้ายร่อง
		plain("RaidFurrowLip", Vector3.new(0.2, len * 0.85, 0.08), CFrame.fromMatrix(p + n * 0.04 + side * 0.33, side, along), DIRT, Enum.Material.Ground)
		for _ = 1, 4 do
			local s = 0.18 + rng:NextNumber() * 0.22
			local at = p + along * (len / 2 + 0.2 + rng:NextNumber() * 0.9) + side * ((rng:NextNumber() - 0.5) * 0.8)
			plain("RaidDirt", Vector3.new(s * 1.2, s * 0.6, s), CFrame.new(at.X, at.Y + s * 0.3, at.Z) * CFrame.Angles(rng:NextNumber(), rng:NextNumber() * 6, rng:NextNumber()), DIRT, Enum.Material.Ground)
		end
	end
end

-- ================================================================ 3) ต้นมะม่วงต้นที่ 1 โค่นล้มทับกำแพงหน้าวัด (ต้นจริง หมุนตอนรัน)
do
	local tree = lobby:FindFirstChild("TempleMango_1")
	if tree and tree:IsA("Model") then
		local base = tree:GetPivot().Position -- โคนต้นที่พื้น
		tip(tree, base, CFrame.Angles(math.rad(74), math.rad(8), 0)) -- ยอดล้มไปทาง +Z (กำแพงหน้าวัด z 93)
		-- รากยกขึ้นจากดิน: หลุมดิน + ก้อนดินรากพลิก + รากแตกกระจาย
		local by = groundY(base.X, base.Z)
		local hole = plain("TreeHole", Vector3.new(0.12, 7, 7), CFrame.new(base.X, by + 0.03, base.Z - 1.5) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(52, 40, 30), Enum.Material.Ground)
		hole.Shape = Enum.PartType.Cylinder
		local ball = solid("TreeRootBall", Vector3.new(4.2, 3.4, 2.4), CFrame.new(base.X, by + 1.6, base.Z - 2.6) * CFrame.Angles(math.rad(-16), 0, 0), Color3.fromRGB(78, 60, 42), Enum.Material.Ground)
		ball.Shape = Enum.PartType.Ball
		for i = 1, 7 do
			local a = i / 7 * 6.28
			local from = Vector3.new(base.X, by + 1.8, base.Z - 2.6)
			rod("TreeRoot", from, from + Vector3.new(math.cos(a) * 2.6, -1.2 + rng:NextNumber() * 2.4, -1.2 + math.sin(a) * 1.4), 0.35, Color3.fromRGB(92, 72, 52), Enum.Material.Wood)
		end
		rubble(Vector3.new(base.X, 0, base.Z - 4.5), 8, 4)
		leaves(base.X + 1, base.Z + 12, 11, 70)
	end
	-- กำแพงช่วงที่ต้นไม้ทับ: พังลงเป็นกองปูน
	local fence = lobby:FindFirstChild("TempleFence")
	for _, s in ipairs(fence and fence:GetChildren() or {}) do
		local cf = if s:IsA("Model") then s:GetBoundingBox() elseif s:IsA("BasePart") then s.CFrame else nil
		if cf and (cf.Position - Vector3.new(-66.6, 3.7, 93)).Magnitude < 1.5 then
			hide(s)
		end
	end
end

-- ================================================================ 4) กำแพงหน้าวัดขวาซุ้มประตูโดนพุ่งชนทะลุเป็นช่องยาว 2 ช่วง
local function wallBreach(xs: { number })
	local fence = lobby:FindFirstChild("TempleFence")
	for _, x in ipairs(xs) do
		for _, s in ipairs(fence and fence:GetChildren() or {}) do
			local cf = if s:IsA("Model") then s:GetBoundingBox() elseif s:IsA("BasePart") then s.CFrame else nil
			if cf and (cf.Position - Vector3.new(x, 3.7, 93)).Magnitude < 1.5 then
				hide(s)
			end
		end
		-- ตอกำแพงหักเหลือแนวล่าง ขอบบนขรุขระ + ยอดแหลมทองหักร่วง + กองปูน (ส่วนใหญ่ปลิวออกนอกวัด)
		for j = -5, 5 do
			local h = 0.4 + rng:NextNumber() * 1.8 * (math.abs(j) / 5)
			solid("WallStub", Vector3.new(1.1, h, 1.0), CFrame.new(x + j * 1.1, groundY(x + j, 93) + h / 2, 93) * CFrame.Angles(0, 0, math.rad((rng:NextNumber() - 0.5) * 10)), Color3.fromRGB(206, 178, 170), Enum.Material.Plaster)
		end
		for _ = 1, 4 do
			local gx, gz = x + (rng:NextNumber() - 0.5) * 9, 95 + rng:NextNumber() * 5
			local w = plain("WallSpike", Vector3.new(0.5, 0.9, 0.5), CFrame.new(gx, groundY(gx, gz) + 0.3, gz) * CFrame.Angles(math.rad(80 + rng:NextNumber() * 20), rng:NextNumber() * 6, 0), Color3.fromRGB(196, 158, 76), Enum.Material.Metal)
			w.Shape = Enum.PartType.Wedge
		end
		rubble(Vector3.new(x, 0, 96), 14, 10)
		rubble(Vector3.new(x, 0, 91), 6, 8)
	end
end
-- ซ้ายซุ้มประตู (ขวาโดนป้ายอันดับ + แผง Game Pass บัง): ช่วงที่รถเข็นล้มอยู่หน้า = มันเหวี่ยงรถชนกำแพงทะลุ
wallBreach({ -18.6, -30.6 })

-- ================================================================ 5) รถเข็นขายของคันซ้ายโดนกระแทกหงายหลังทะลุช่องกำแพง ของกระจายเต็มลาน
do
	local cart = lobby:FindFirstChild("ShopCart_2")
	if cart and cart:IsA("Model") then
		local p = cart:GetPivot().Position
		-- หงายไปทาง +Z รอบขอบล่างด้านหลังรถ: นอนพาดช่องกำแพงที่ทะลุ (x -24..-9) เห็นใต้ท้องรถ+ล้อจากลาน
		--   (ผู้ใช้ 2026-12-09: ล้มไปทาง -X ทับป้ายอันดับผู้ร่วมทำบุญ x -59.5..-28.5 · ล้มไปข้างหน้าชนเสาไฟ (-19,71) · ไปทาง +X ขวางทางเข้า)
		--   เลื่อนไปทาง -X 5 ก่อนหงาย: ไม่ชนเสาซุ้มประตูซ้าย (x ≈ -12.5) ไม่บังทางเข้า · ป้ายอันดับอยู่ z 85-87 รถนอนที่ z 88 ขึ้นไป ไม่ทับกัน
		cart:PivotTo(CFrame.new(-5, 0, 0) * cart:GetPivot())
		tip(cart, Vector3.new(p.X - 5, p.Y, p.Z + 3.6), CFrame.Angles(math.rad(80), 0, 0))
		rake(Vector3.new(p.X + 2, 0.32, p.Z - 6), Vector3.new(0.2, 0, -1).Unit, Vector3.yAxis, 3, 3.2, WOOD, 0.6, 0.22)
	end
	-- ของที่รถเข็นทำหล่นตลอดทางที่มันลากรถไปชนกำแพง: กองใหญ่หน้ากรง (ไหลไปทางกำแพง) + กองเล็กหน้าช่องกำแพง
	spill(-13, 70, Vector2.new(-0.3, 1), true)
	spill(-17, 84, Vector2.new(0.4, -1), false)
end

-- ================================================================ 6) เสาไฟเอียง (ไฟยังติด สว่างเท่าเดิม)
local POLES: { { name: string, rot: CFrame } } = {
	{ name = "PlazaPole_6", rot = CFrame.Angles(math.rad(-6), 0, math.rad(20)) }, -- ข้างรถเข็นที่ล้ม เอียงออกจากทางเดิน
	{ name = "PlazaPole_3", rot = CFrame.Angles(math.rad(13), 0, math.rad(-4)) }, -- ข้างต้นไม้ล้ม
}
for _, spec in ipairs(POLES) do
	local decor = lobby:FindFirstChild("SpookyDecor")
	local pole = decor and decor:FindFirstChild(spec.name)
	if pole and pole:IsA("Model") then
		local cf, size = pole:GetBoundingBox()
		local base = Vector3.new(cf.Position.X, cf.Position.Y - size.Y / 2, cf.Position.Z)
		tip(pole, base, spec.rot)
		-- ดินแตกรอบโคนเสา
		rubble(Vector3.new(base.X, 0, base.Z), 5, 1.6)
	end
end

-- ================================================================ 7) รอยตีนอาละวาด: ออกจากกรง -> ไปทางซ้าย (รถเข็น ต้นไม้) และไปทางขวา (กำแพงที่ทะลุ)
trail({ Vector2.new(-14, 52), Vector2.new(-19, 60), Vector2.new(-24, 68), Vector2.new(-40, 74), Vector2.new(-56, 72), Vector2.new(-61, 70) }, 2.1)
trail({ Vector2.new(-8, 54), Vector2.new(-6, 64), Vector2.new(-11, 76), Vector2.new(-17, 85), Vector2.new(-19, 92) }, 2.3)

-- ================================================================ 8) ผู้ใหญ่บ้านกั้นพื้นที่: เชือกรอบกรง + แผงกั้นลายเหลืองดำ + ป้ายเตือน (+ บอร์ดโปสเตอร์)
do
	local R = 9.6
	local posts: { Vector3 } = {}
	for i = 0, 9 do
		local a = i / 10 * 6.28 + 0.3
		local x, z = CAGE.X + math.cos(a) * R, CAGE.Z + math.sin(a) * R
		local y = groundY(x, z)
		rod("BarrierPost", Vector3.new(x, y, z), Vector3.new(x, y + 3.2, z), 0.28, Color3.fromRGB(120, 92, 60), Enum.Material.Wood, true)
		table.insert(posts, Vector3.new(x, y + 2.8, z))
	end
	for i = 1, #posts do
		local a, b = posts[i], posts[i % #posts + 1]
		if i ~= 3 then -- ช่วงหนึ่งเชือกขาดห้อยลงพื้น
			rod("BarrierRope", a, b, 0.1, HAZARD_Y, Enum.Material.Fabric)
		else
			rod("BarrierRope", a, a + (b - a) * 0.35 + Vector3.new(0, -2.6, 0), 0.1, HAZARD_Y, Enum.Material.Fabric)
		end
	end
	-- แผงกั้นลายเหลืองดำ
	local function sawhorse(at: Vector3, yaw: number)
		local cf = CFrame.new(at.X, groundY(at.X, at.Z), at.Z) * CFrame.Angles(0, yaw, 0)
		for _, sx in ipairs({ -2.1, 2.1 }) do
			for _, sz in ipairs({ -0.45, 0.45 }) do
				rod("Sawhorse", (cf * CFrame.new(sx, 0, sz * 1.8)).Position, (cf * CFrame.new(sx, 2.4, 0)).Position, 0.18, Color3.fromRGB(140, 110, 70), Enum.Material.Wood, true)
			end
		end
		for k = 0, 5 do
			solid("SawhorseBoard", Vector3.new(0.8, 0.6, 0.15), cf * CFrame.new(-2.0 + k * 0.8, 2.3, 0), if k % 2 == 0 then HAZARD_Y else HAZARD_K, Enum.Material.SmoothPlastic)
		end
	end
	sawhorse(Vector3.new(CAGE.X - 7, 0, CAGE.Z + 12.4), math.rad(8))
	sawhorse(Vector3.new(CAGE.X - 11.5, 0, CAGE.Z - 3), math.rad(80))
	sawhorse(Vector3.new(-50, 0, 76), math.rad(-15)) -- หน้าต้นไม้ล้ม
	sawhorse(Vector3.new(-13, 0, 86.5), math.rad(-4)) -- หน้ากำแพงที่ทะลุ (ซ้ายซุ้มประตู)

	-- ป้ายเตือนหน้ากรง หันหาซุ้มประตู (+Z) · ข้อความตามภาษาผู้เล่น (Bilingual) · มุมป้ายโดนเล็บข่วน
	local function board(name: string, center: Vector3, w: number, h: number): Part
		local y0 = groundY(center.X, center.Z)
		for _, sx in ipairs({ -w / 2 + 0.4, w / 2 - 0.4 }) do
			rod(name .. "Post", Vector3.new(center.X + sx, y0, center.Z - 0.1), Vector3.new(center.X + sx, y0 + 3 + h, center.Z - 0.1), 0.3, Color3.fromRGB(110, 84, 56), Enum.Material.Wood, true)
		end
		local b = solid(name, Vector3.new(w, h, 0.25), CFrame.lookAt(Vector3.new(center.X, y0 + 2.6 + h / 2, center.Z), Vector3.new(center.X, y0 + 2.6 + h / 2, center.Z + 1)), Color3.fromRGB(176, 140, 96), Enum.Material.WoodPlanks)
		return b
	end
	local sign = board("WarningSign", Vector3.new(CAGE.X - 2.5, 0, CAGE.Z + 13.2), 8, 3.6)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 60
	gui.LightInfluence = 0.6
	gui.Parent = sign
	local function label(y: number, h: number, color: Color3): TextLabel
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Position = UDim2.fromScale(0.05, y)
		l.Size = UDim2.fromScale(0.9, h)
		l.TextScaled = true
		l.FontFace = Font.fromEnum(Enum.Font.SpecialElite)
		l.TextColor3 = color
		l.Parent = gui
		return l
	end
	-- ไม่บอกตรงๆ ว่าเป็นเสือสมิง (ผู้ใช้ 2026-12-09: ให้ผู้เล่นตีความเอง) · ชื่ออัปเดต "เงาร้ายในพงไพร"
	--   คำใบ้ = เสียงเรียกชื่อ ห้ามขานรับ (สมิงเลียนเสียงคน) เหมือนประกาศอำเภอในโปสเตอร์
	Bilingual.Text(label(0.08, 0.46, Color3.fromRGB(150, 24, 18)), "ระวัง! สัตว์ร้ายจากพงไพร", "BEWARE! A BEAST FROM THE WILDS", {
		id = "AWAS! BINATANG BUAS DARI RIMBA",
		pt = "CUIDADO! UMA FERA DA MATA",
		es = "¡CUIDADO! UNA BESTIA DE LA SELVA",
	})
	Bilingual.Text(label(0.58, 0.32, Color3.fromRGB(44, 30, 20)), "ห้ามเข้าใกล้กรง • ได้ยินเสียงเรียกชื่อ อย่าขานรับ", "Keep away from the cage • If a voice calls your name, don't answer", {
		id = "Jauhi kandang • Jika ada suara memanggil namamu, jangan menjawab",
		pt = "Afaste-se da jaula • Se uma voz chamar seu nome, não responda",
		es = "Aléjate de la jaula • Si una voz dice tu nombre, no respondas",
	})
	rake(sign.CFrame * Vector3.new(3.0, -0.9, -0.14), (sign.CFrame.RightVector * -0.45 + sign.CFrame.UpVector).Unit, sign.CFrame.LookVector, 3, 1.3, WOOD, 0.28, 0.12)

	-- รูปโปสเตอร์บนหน้าชิ้น (SurfaceGui: อ่านออกในกลางคืน ไม่มืดตามแสงเท่า Decal)
	local function posterImage(part: BasePart, image: string, inset: number)
		-- กด E อ่านเต็มจอ (ผู้ใช้ 2026-12-09): client/SamingRaidPosters ใส่ปุ่มให้ชิ้นที่ติด tag นี้
		part:SetAttribute("PosterImage", image)
		game:GetService("CollectionService"):AddTag(part, "RaidPoster")
		local pg = Instance.new("SurfaceGui")
		pg.Face = Enum.NormalId.Front
		pg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		pg.PixelsPerStud = 90
		-- เดิม 0.75 / 1.3: ใต้โคมเสาไฟขาวจ้าจนอ่านไม่ออก (ผู้ใช้ 2026-12-10 ลดเฉพาะโปสเตอร์ ไม่แตะหลอดไฟ)
		--   รับแสงฉากน้อย + ย้อมรูปเป็นกระดาษเก่า (ImageColor3) = สว่างเท่ากันทุกใบ ไม่ขึ้นกับว่าอยู่ใกล้โคมแค่ไหน
		pg.LightInfluence = 0.25
		pg.Brightness = 1
		pg.Parent = part
		local img = Instance.new("ImageLabel")
		img.Name = "Poster"
		img.BackgroundTransparency = 1
		img.Position = UDim2.fromScale(inset, inset * 0.75)
		img.Size = UDim2.fromScale(1 - inset * 2, 1 - inset * 1.5)
		img.ScaleType = Enum.ScaleType.Fit
		img.Image = image
		img.ImageColor3 = Color3.fromRGB(182, 164, 128)
		img.Parent = pg
	end
	-- หนังสือพิมพ์บนบอร์ดไม้ข้างป้ายเตือน (โปสเตอร์ 3:4)
	if POSTERS.newspaper ~= "" then
		local pb = board("PosterBoard", Vector3.new(CAGE.X + 4.6, 0, CAGE.Z + 13.2), 4.6, 6)
		pb:SetAttribute("PosterKind", "newspaper")
		posterImage(pb, POSTERS.newspaper, 0.04)
	end
	-- ประกาศอำเภอแม็กติดเสาไฟไม้ หันหาจุดที่คนเดินผ่าน (กระดาษเอียงนิดๆ + ลวดเย็บ 2 มุม)
	local function onPole(poleName: string, image: string, face: Vector3)
		if image == "" then
			return
		end
		local decor = lobby:FindFirstChild("SpookyDecor")
		local pole = decor and decor:FindFirstChild(poleName)
		if not (pole and pole:IsA("Model")) then
			return
		end
		-- ผิวเสา: ยิงจากด้านหน้าเข้าหาแกนเสาที่ความสูงระดับสายตา (ทดสอบรอบแรกใช้ขนาดชิ้นเดา รัศมีรวมคานพาดสาย กระดาษลอยห่างเสา 2 studs)
		--   กลางกล่องของโมเดลเยื้องจากลำเสาเพราะแขนโคมไฟ: หาแกนเสาจริงก่อน (ยิงรอบทิศ 12 ทาง แล้วเฉลี่ยจุดที่โดน)
		local cf0 = pole:GetBoundingBox()
		local f = Vector3.new(face.X, 0, face.Z).Unit
		local y0 = groundY(cf0.Position.X, cf0.Position.Z)
		local guess = Vector3.new(cf0.Position.X, y0 + 5.0, cf0.Position.Z)
		local sum, n = Vector3.zero, 0
		for i = 0, 11 do
			local a = i / 12 * 2 * math.pi
			local d = Vector3.new(math.cos(a), 0, math.sin(a))
			local h = hitOn(pole, guess + d * 6, -d * 12)
			if h then
				sum += h.Position
				n += 1
			end
		end
		if n == 0 then
			return
		end
		local axisAt = sum / n
		local hit = hitOn(pole, axisAt + f * 6, -f * 12)
		if not hit then
			return
		end
		local c = hit.Position + f * 0.04
		local cf = CFrame.lookAt(c, c + f) * CFrame.Angles(0, 0, math.rad(-3))
		local paper = plain("PolePoster", Vector3.new(2.7, 3.6, 0.03), cf, Color3.fromRGB(96, 84, 62), Enum.Material.SmoothPlastic)
		paper:SetAttribute("PosterKind", "notice")
		posterImage(paper, image, 0)
		for _, sx in ipairs({ -1.15, 1.15 }) do
			plain("PosterStaple", Vector3.new(0.14, 0.04, 0.05), cf * CFrame.new(sx, 1.68, -0.02), Color3.fromRGB(150, 150, 150), Enum.Material.Metal)
		end
	end
	-- สองใบอยู่คนละฝั่ง (มองจากจุดเกิดไปทางโบสถ์) ไม่ให้เห็นติดกัน · ใบใกล้โบสถ์ย้ายจากเสาซ้ายมาเสาขวา (ผู้ใช้ 2026-12-10)
	onPole("PlazaPole_7", POSTERS.notice, Vector3.new(0, 0, 1)) -- ขวาบน (18.8,-6) ใกล้โบสถ์ หันหาคนที่เดินจากลานมาโบสถ์ (ผู้ใช้ 2026-12-10)
	onPole("PlazaPole_5", POSTERS.notice2, Vector3.new(1, 0, 0)) -- ซ้ายล่าง (-18.8,32.5) หันตรงหาจุดเกิด (14,32.5)
end

-- ================================================================ 9) รอยเล็บบนกำแพงวัดสองข้างซุ้มประตู (ปูนฉาบชมพู)
do
	local fence = lobby:FindFirstChild("TempleFence")
	local function fenceAt(x: number): Instance?
		for _, s in ipairs(fence and fence:GetChildren() or {}) do
			local cf = if s:IsA("Model") then s:GetBoundingBox() elseif s:IsA("BasePart") then s.CFrame else nil
			if cf and (cf.Position - Vector3.new(x, 3.7, 93)).Magnitude < 1.5 then
				return s
			end
		end
		return nil
	end
	for _, spec in ipairs({ { 15.9, 17.5, 1 } }) do
		local seg = fenceAt(spec[1])
		if seg then
			local h = hitOn(seg, Vector3.new(spec[2], 2.4, 84), Vector3.new(0, 0, 14))
			if h then
				rake(h.Position, Vector3.new(0.55 * spec[3], 0.83, 0).Unit, Vector3.new(0, 0, -1), 3, 2.6, PLASTER)
				rubble(Vector3.new(h.Position.X, 0, h.Position.Z - 0.6), 5)
			end
		end
	end
end

folder.Parent = Workspace
print(("🐅 [SamingRaid] วัดโดนเสือสมิงถล่ม: %d ชิ้น"):format(#folder:GetChildren()))
