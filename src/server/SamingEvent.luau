--!strict
-- SamingEvent.luau (ModuleScript ฝั่ง Server) — ผีใหญ่เสือสมิง  ** ต้นแบบ ** (ผู้ใช้ 2026-12-07: ลองบรรยากาศช่วงหลบก่อน โมเดลค่อยปั้น)
--   รับมือเหมือนผีใหญ่ทุกตัว = ปิดแผงร้าน + ดับไฟ (BigEvents ตรวจกติกา) แต่ประสบการณ์ต่าง: มาทางดิน เร็ว เงียบ แล้วบุกถึงแผง
--   ฉากจัดตายตัว ทุกคนเจอเหมือนกันทุกรอบ (ผู้ใช้ 2026-12-07: ไม่ตามตัวผู้เล่น กันบั๊กตอนหลายคน)
--   Warn   คำรามก้องทุ่ง + หมาเงียบกลางเสียงเห่า -> ตาเหลืองย่องมาจากนา หยุดจ้อง คำรามอีกที ข้ามถนน ทิ้งรอยตีน
--   Danger 1) เลียบผนังซ้าย (ร่องแสงจันทร์มืดตามเงา) 2) ตาเรืองที่ร่องข้างสะพานไฟ -> ผนังบุบ
--          3) ขึ้นหลังคา หยุดกลางร้านดมลงมา 4) ผนังหลังเลียนเสียงพี่ชายเรียกชื่อ
--          5) เงียบสนิท วิ่งอ้อมไปหน้าร้าน -> คำรามเต็มเสียง แผงกระแทก/ยก อุ้งเท้าลอดใต้แผง (ภาพบนจอผู้เล่นเท่านั้น)
--   Leave  ถอยข้ามถนนกลับลงนา · client: หมาเห่ากลับมา = รอดแล้ว
--   ตัวเสือตอนนี้เป็นกล่องดำ + ตาเรือง (Placeholder) ไม่ต้องอัปโหลดอะไร · ไม่อยู่ใน BigEvents.Kinds (เรียกได้จากแผง admin เท่านั้น)
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Saming = {}

Saming.Time = { warn = 22, danger = 46, leave = 14 }

-- วงรอบเพิง (ทรงสี่เหลี่ยมมุมมน): เพิง x ±17.7, z 5.5..29.5 (BigEvents วัด 2026-11-21) ห่างผนัง ~5.5
--   หัวเสือยื่นหน้าจุดกลางตัว 5.3 studs (ปลายจมูก): หยุดดมแล้วหันเข้าหาเพิงต้องไม่ทะลุผนัง (ผู้ใช้ 2026-12-07 เห็นหัวโผล่ในร้าน)
local SHOP = Vector2.new(0, 17.5)
-- ตัวจริง (2026-12-07): ServerStorage.GhostTemplates.Saming = Hy3D + tools/blender/saming_rig.py (Import 3D asset 106563950806682)
--   ไม่มีแม่แบบ = ใช้กล่องดำชั่วคราวเดิม · ตัวเลขของตัวจริงวัดจากตัวใน Blender (measure: ตา/จมูก/เท้าหลัง) แปลงเป็น studs
--   แกนในตัวจริง: RootPart อยู่ที่กระดูก Root (พื้น กลางระหว่างเท้าหน้า-หลัง) หน้า = -Z · หัวเสือเอียงไปทาง +X ~17°
local TEMPLATE: Model? = (function()
	local gt = game:GetService("ServerStorage"):FindFirstChild("GhostTemplates")
	local t = gt and gt:FindFirstChild("Saming")
	return if t and t:IsA("Model") and t:FindFirstChild("RootPart") then t else nil
end)()
local REAL = TEMPLATE ~= nil
-- ขนาดตัวจริง (ผู้ใช้ 2026-12-08: ใหญ่ขึ้น 2 เท่า) ตัวเลขวัดตัว (จมูก/ตา/เท้าหลัง) ด้านล่างวัดที่ขนาด 1 แล้วคูณ SIZE
--   CLAW = ขนาดรอยเล็บ/เล็บ/อุ้งเท้า โตครึ่งหนึ่งของตัว (2 เท่าเต็มล้นแผ่นสังกะสี) · client/SamingFX อ่าน group attribute "Scale"
local SIZE = if REAL then 2 else 1
local CLAW = 1 + (SIZE - 1) * 0.5
-- วงรอบเพิง: ตัวใหญ่ = วงกว้างขึ้นตาม ไม่ให้ตัว/หางเฉี่ยวผนังและของรอบเพิง
local RX, RZ = 23.2 + (SIZE - 1) * 1.5, 17.5 + (SIZE - 1) * 1.5
local NOSE = if REAL then 2.71 * SIZE else 5.3 -- ระยะจากจุดกลางตัวถึงปลายจมูก (Muzzle)
local WALL_GAP = NOSE + 0.35 -- ยืนหันหน้าเข้าผนัง: ปลายจมูกห่างสังกะสีนิดเดียว ไม่ทะลุ
local HIND = if REAL then 1.34 * SIZE else 2.4 -- ขาหลังอยู่หลังจุดกลางตัว (หมุนยืนสองขารอบจุดนี้)
local MUZZLE_TIP = if REAL then Vector3.new(0.63, 2.43, -2.71) * SIZE else Vector3.new(0, 2.15, -5.3) -- ปลายจมูกในพิกัดตัวเสือ
local EYE_LOCAL = if REAL then Vector3.new(0.42, 2.79, -2.44) * SIZE else Vector3.new(0, 2.75, -4.66) -- กลางตาในพิกัดตัวเสือ
-- ตาสองข้างของตัวจริง (วัดจากผิวขาวของลูกตาใน texture)
local EYES_REAL = { Vector3.new(0.69, 2.75, -2.36) * SIZE, Vector3.new(0.15, 2.82, -2.52) * SIZE }
local function rearCF(angle: number): CFrame
	return CFrame.new(0, 0, HIND) * CFrame.Angles(angle, 0, 0) * CFrame.new(0, 0, -HIND)
end
local SQ = 0.38 -- ยิ่งน้อยยิ่งเหลี่ยม (ชิดผนังตลอดแนว)
local ROOF_Y = 12.4 -- เท้าบนหลังคา (หลังคาเรียบ ~12.0)
local HALF_X, FRONT_Z, BACK_Z = 17.7, 5.5, 29.5

-- ---------------------------------------------------------------- ร่องรอยค้างทั้งคืน (ผู้ใช้ 2026-12-07)
-- เสือทิ้งรอยไว้ให้เห็นจนจบคืน: ผนังข้างสะพานไฟฉีกเป็นรอยเล็บ (แสงจันทร์ลอด) / รูเล็บบนหลังคา (ลำแสงจันทร์ส่องลงกลางร้าน) / รอยตีนรอบร้าน
--   ไม่แตะแผง เชือก สะพานไฟ ระบบไฟร้าน ศาล (ผีใหญ่ตัวอื่นและกติกาใช้ของพวกนี้) · ไม่แตะชิ้นส่วนแมพเดิม: วางชิ้นใหม่ทับใน Workspace.SamingDamage
--   ล้างตอนเริ่มคืนใหม่ (AnomalyManager.NewNight เรียก Saming.ResetNight) · ผีใหญ่ตัวเดิมไม่มาซ้ำในคืนเดียว
local MOON_COLOR = Color3.fromRGB(118, 138, 168) -- แสงจันทร์ลอดรอยฉีก (หม่นลงจากรอบแรก: ผู้ใช้ว่าสว่างเหมือนหลอดไฟ)
local function damageFolder(): Folder
	local f = Workspace:FindFirstChild("SamingDamage")
	if not f then
		f = Instance.new("Folder")
		f.Name = "SamingDamage"
		f.Parent = Workspace
	end
	return f :: Folder
end
-- ชิ้นแมพที่เสือกระชากหลุด (ซ่อนไว้ทั้งคืน กล่องชนยังอยู่ = กำแพงล่องหนกันคนเดินออก) -> คืนสภาพตอนเริ่มคืนใหม่
local hiddenParts: { [BasePart]: { t: number, shadow: boolean } } = {}
local shutterFollowConn: RBXScriptConnection? = nil
local shutterAttachments: { { part: BasePart, off: CFrame } } = {}
local function stopShutterFollow()
	if shutterFollowConn then
		shutterFollowConn:Disconnect()
		shutterFollowConn = nil
	end
	table.clear(shutterAttachments)
end
function Saming.ResetNight()
	stopShutterFollow()
	local f = Workspace:FindFirstChild("SamingDamage")
	if f then
		f:Destroy()
	end
	for p, was in pairs(hiddenParts) do
		if p.Parent then
			p.Transparency = was.t
			p.CastShadow = was.shadow
			p:SetAttribute("SamingOrigT", nil)
			p:SetAttribute("SamingOrigShadow", nil)
			CollectionService:RemoveTag(p, "SamingHidden")
		end
	end
	table.clear(hiddenParts)
	for _, inst in ipairs(CollectionService:GetTagged("SamingHidden")) do
		if inst:IsA("BasePart") then
			local ot = inst:GetAttribute("SamingOrigT")
			local os_ = inst:GetAttribute("SamingOrigShadow")
			inst.Transparency = if type(ot) == "number" then ot else 0
			inst.CastShadow = if type(os_) == "boolean" then os_ else true
			inst:SetAttribute("SamingOrigT", nil)
			inst:SetAttribute("SamingOrigShadow", nil)
			CollectionService:RemoveTag(inst, "SamingHidden")
		end
	end
end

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
	p.Parent = damageFolder()
	return p
end

-- ผิวด้านในของผนัง/เพดาน: ยิงจากในร้านไปหา (แมพจริงไม่ตรงกรอบ 17.7: ผนังซ้ายด้านในอยู่ x ≈ -16.2)
local surfParams = RaycastParams.new()
surfParams.FilterType = Enum.RaycastFilterType.Include
local function surfaceFrom(origin: Vector3, dir: Vector3): RaycastResult?
	local env = Workspace:FindFirstChild("MapEnvironment")
	local shack = env and env:FindFirstChild("ShackStructure")
	if not shack then
		return nil
	end
	surfParams.FilterDescendantsInstances = { shack }
	-- ข้ามของชิ้นเล็ก (หลอดไฟ สายไฟ ป้าย) ให้ได้ผิวแผ่นผนัง/หลังคาจริง
	local o, left = origin, dir
	for _ = 1, 8 do
		local hit = Workspace:Raycast(o, left, surfParams)
		if not hit then
			return nil
		end
		local p = hit.Instance :: BasePart
		if math.max(p.Size.X, p.Size.Y, p.Size.Z) >= 3 then
			return hit
		end
		local used = (hit.Position - o).Magnitude + 0.05
		o = hit.Position + left.Unit * 0.05
		left = left.Unit * math.max(0.1, left.Magnitude - used)
	end
	return nil
end

-- รอยเล็บข่วนคมกริบ (ผู้ใช้ 2026-12-08): โค้งตามแรงตวัด เรียวแหลมหัวท้าย แนบผิวผนัง/หลังคาจริง (raycast ตามแนวลาก)
--   ประกอบด้วย: ช่องขาดมืด/แสงจันทร์บางเฉียบตรงกลาง (ปลายแหลม Wedge) + ขอบโลหะถลอกเงาบางๆ (Metal) + เสี้ยนสังกะสีฉีกจิ๋ว
local WOOD_DARK = Color3.fromRGB(68, 56, 44)
local WOOD_SPLINT = Color3.fromRGB(106, 86, 62)
local TIN_RUST = Color3.fromRGB(68, 56, 47)
local GAP_DARK = Color3.fromRGB(14, 12, 10)
local SCRATCH_METAL = Color3.fromRGB(136, 130, 122)

-- ผนัง/หลังคา/แผงของ ImportedShack เป็น MeshPart ที่ใช้ SurfaceAppearance (สีพื้น Part เป็นเทาขาว 163,162,165 เนื้อ Plastic)
-- ห้ามดึง .Color/.Material ตรงๆ มาใส่ Part ธรรมดา (จะกลายเป็นแผ่นพลาสติกขาว) -> คืนสี/เนื้อไม้เก่าหรือสังกะสีสนิมที่กลืนกับฉากจริง
local function surfaceStyle(inst: Instance?): (Color3, Enum.Material, boolean)
	local isWood = inst ~= nil and (inst.Name:match("Wood") ~= nil or inst.Name:match("Plank") ~= nil)
	if inst and inst:IsA("BasePart") and not inst:FindFirstChildOfClass("SurfaceAppearance") then
		return inst.Color, inst.Material, isWood
	end
	if isWood then
		return WOOD_DARK, Enum.Material.WoodPlanks, true
	end
	return TIN_RUST, Enum.Material.CorrodedMetal, false
end

local function wedge(name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material): Part
	local p = plain(name, size, cf, color, mat)
	p.Shape = Enum.PartType.Wedge
	return p
end

local function cloneTextured(src: BasePart, name: string, size: Vector3, cf: CFrame): BasePart
	local c = src:Clone()
	for _, ch in ipairs(c:GetDescendants()) do
		if ch:IsA("WeldConstraint") or ch:IsA("JointInstance") or ch:IsA("ProximityPrompt") or ch:IsA("ClickDetector") or ch:IsA("Sound") or ch:IsA("LuaSourceContainer") then
			ch:Destroy()
		end
	end
	c.Name = name
	c.Size = size
	c.CFrame = cf
	c.Transparency = 0
	c.CastShadow = true
	c.Anchored = true
	c.CanCollide = false
	c.CanQuery = false
	c.CanTouch = false
	c.Parent = damageFolder()
	return c
end

local function findFlatTin(): BasePart?
	local env = Workspace:FindFirstChild("MapEnvironment")
	local shack = env and env:FindFirstChild("ShackStructure")
	local imported = shack and (shack:FindFirstChild("ImportedShack") or shack)
	if not imported then
		return nil
	end
	for _, d in ipairs(imported:GetChildren()) do
		if d:IsA("BasePart") and d.Name == "TinWallPanel" then
			return d
		end
	end
	return nil
end

local function addGashPart(
	p: BasePart,
	attachList: { { part: BasePart, off: CFrame } }?,
	doorCF: CFrame?
)
	if attachList and doorCF then
		table.insert(attachList, { part = p, off = doorCF:ToObjectSpace(p.CFrame) })
	end
end

local function clawGash(
	name: string,
	center: Vector3,
	along: Vector3,
	normal: Vector3,
	len: number,
	maxW: number,
	curve: number,
	surfaceFn: ((Vector3) -> (Vector3, Vector3))?,
	attachList: { { part: BasePart, off: CFrame } }?,
	doorCF: CFrame?
)
	local steps = 8
	local side0 = normal:Cross(along).Unit
	local pts: { Vector3 } = {}
	local norms: { Vector3 } = {}
	for i = 0, steps do
		local u = i / steps
		local bend = math.sin(math.pi * u) * curve
		local raw = center + along * ((u - 0.5) * len) + side0 * bend
		if surfaceFn then
			local sp, sn = surfaceFn(raw)
			pts[i + 1] = sp
			norms[i + 1] = sn
		else
			pts[i + 1] = raw + normal * 0.03
			norms[i + 1] = normal
		end
	end

	for i = 1, steps do
		local p0, p1 = pts[i], pts[i + 1]
		local seg = p1 - p0
		local segLen = seg.Magnitude
		if segLen < 1e-3 then
			continue
		end
		local dir = seg.Unit
		local n = (norms[i] + norms[i + 1]).Unit
		local s = n:Cross(dir)
		if s.Magnitude < 1e-3 then
			s = side0
		else
			s = s.Unit
		end
		-- ทำแนว n ตั้งฉากกับ dir จริงๆ เพื่อให้แผ่นแนบสนิท
		n = dir:Cross(s).Unit
		local mid = (p0 + p1) / 2
		local uMid = (i - 0.5) / steps
		-- กว้างสุดช่วงแรก (u ~0.35 ตอนเล็บจิกแรงสุด) แล้วเรียวแหลมไปที่หัว-ท้าย
		local prof = (math.sin(math.pi * uMid) ^ 0.85) * (1.22 - 0.48 * uMid)
		local w = math.max(0.012, maxW * prof)
		local cf = CFrame.fromMatrix(mid, s, dir, n)

		-- 1) รอยขาดตรงกลาง (หัว-ท้ายเป็นปลายเรียวแหลมบางเฉียบ)
		local cutW = if i == 1 or i == steps then w * 0.45 else w
		local cut = plain(name, Vector3.new(cutW, segLen + 0.025, 0.016), cf, GAP_DARK, Enum.Material.SmoothPlastic, 0)
		addGashPart(cut, attachList, doorCF)

		-- 2) ขอบสังกะสีถลอกเห็นเนื้อเหล็กเงาบางเฉียบสองข้างรอย (รับแสงไฟฉายให้ดูเหมือนเหล็กถูกกรีดจริง)
		if i >= 2 and i <= steps - 1 then
			local edgeW = math.max(0.012, w * 0.24)
			for _, sideSign in ipairs({ -1, 1 }) do
				if sideSign == 1 or (i >= 3 and i <= steps - 2) then
					local eCF = cf * CFrame.new(sideSign * (cutW * 0.5 + edgeW * 0.45), 0, 0.004)
					local sc = plain("ClawScratch", Vector3.new(edgeW, segLen * 0.96, 0.01), eCF, SCRATCH_METAL, Enum.Material.Metal, 0.15)
					addGashPart(sc, attachList, doorCF)
				end
			end
		end

		-- 3) เสี้ยนสังกะสีฉีกพับจิ๋วเฉพาะช่วงกลางที่เล็บลงลึก (Wedge เล็กคม ไม่ใช่แผ่นสี่เหลี่ยมใหญ่)
		if i >= 3 and i <= 5 then
			local sideSign = if i % 2 == 0 then 1 else -1
			local burrW = math.max(0.022, w * 0.55)
			local bCF = cf
				* CFrame.new(sideSign * (cutW * 0.5 + burrW * 0.35), 0, 0.012)
				* CFrame.Angles(0, math.rad(sideSign * (24 + (i - 3) * 6)), 0)
			local burr = wedge("ClawFlap", Vector3.new(burrW, segLen * 0.72, 0.02), bCF, TIN_RUST, Enum.Material.CorrodedMetal)
			addGashPart(burr, attachList, doorCF)
		end
	end
end

-- รอยเล็บฉีกผนังสังกะสี (ผู้ใช้ 2026-12-07/08): แผ่นสังกะสีบิดข้างสะพานไฟ (ขยับ z ~19.8 พ้นขอบโปสเตอร์กระสือ)
--   3 รอยโค้งตวัดขนานแบบอุ้งเล็บ (รอยกลางยาวสุด, โค้งแนบผิวผนังบิดจริง) · คืนตำแหน่งกลางรอยไว้ให้เสียงฉีกดังตรงนั้น
local function tearWall(y: number, z: number): Vector3?
	local hit: RaycastResult? = nil
	for _, dz in ipairs({ 0, 0.25, -0.25, 0.5, -0.5 }) do
		local h = surfaceFrom(Vector3.new(-11, y, z + dz), Vector3.new(-10, 0, 0))
		if h and h.Instance.Name:match("^TinWall") then
			hit = h
			break
		end
		hit = hit or h
	end
	if not hit then
		return nil
	end
	local n0 = Vector3.new(hit.Normal.X, 0, hit.Normal.Z)
	n0 = if n0.Magnitude > 1e-3 then n0.Unit else Vector3.new(1, 0, 0)
	local up = Vector3.yAxis
	local along = n0:Cross(up).Unit
	-- raycast แนบผิวผนังสังกะสีบิดทีละจุด (ยกออกจากผิว +0.06 กันจมร่องลอน)
	local lastX = hit.Position.X
	local function onWall(raw: Vector3): (Vector3, Vector3)
		local h = surfaceFrom(Vector3.new(-11, raw.Y, raw.Z), Vector3.new(-10, 0, 0))
		if h and h.Instance.Name:match("^TinWall") then
			lastX = lastX * 0.35 + h.Position.X * 0.65
			local hn = Vector3.new(h.Normal.X, 0, h.Normal.Z)
			hn = if hn.Magnitude > 1e-3 then hn.Unit else n0
			return Vector3.new(lastX, raw.Y, raw.Z) + hn * 0.06, hn
		end
		return Vector3.new(lastX, raw.Y, raw.Z) + n0 * 0.06, n0
	end
	for i, spec in ipairs({
		{ off = -0.34, dy = -0.14, len = 1.65, ang = 22, curve = 0.14 },
		{ off = 0.0, dy = 0.05, len = 2.2, ang = 26, curve = 0.18 },
		{ off = 0.34, dy = 0.12, len = 1.55, ang = 30, curve = 0.14 },
	}) do
		local dir = (up * math.cos(math.rad(spec.ang)) + along * math.sin(math.rad(spec.ang))).Unit
		local c = hit.Position + along * (spec.off * CLAW) + up * spec.dy
		clawGash("ClawTear", c, dir, n0, spec.len * CLAW, (if i == 2 then 0.062 else 0.048) * CLAW, spec.curve * CLAW, onWall)
	end
	return hit.Position
end

-- รูเล็บบนหลังคา: 4 รอยโค้งคมกริบไล่ตามความเอียงและลอนหลังคาจริง (ไม่โดนลอนตัดขาดเป็นสี่เหลี่ยม) + แสงจันทร์ตกพื้นจางๆ
local function tearRoof(from: Vector3, dir: Vector3, len: number, ceilY: number)
	local side = dir:Cross(Vector3.yAxis).Unit
	local mid = from + dir * (len / 2)
	-- วัดระดับความเอียงหลังคาจากหัวถึงท้ายแนวลาก (ใช้จุดต่ำสุดของลอนเพื่อให้รอยแนบใต้ลอนต่อเนื่องตลอดเส้น)
	local function sampleY(x: number, z: number): number
		local minY = ceilY
		for _, dx in ipairs({ -0.22, 0, 0.22 }) do
			local h = surfaceFrom(Vector3.new(x + dx, 8, z), Vector3.new(0, 8, 0))
			if h and h.Position.Y < minY then
				minY = h.Position.Y
			end
		end
		return minY
	end
	local yStart = sampleY(from.X, from.Z)
	local yEnd = sampleY((from + dir * len).X, (from + dir * len).Z)
	local slopeDir = Vector3.new(dir.X * len, yEnd - yStart, dir.Z * len).Unit
	local roofNormal = side:Cross(slopeDir).Unit
	if roofNormal.Y > 0 then
		roofNormal = -roofNormal
	end
	local function onRoof(raw: Vector3): (Vector3, Vector3)
		local u = math.clamp((raw - from):Dot(dir) / math.max(len, 0.1), 0, 1)
		local y = yStart + (yEnd - yStart) * u - 0.055
		return Vector3.new(raw.X, y, raw.Z), roofNormal
	end
	for i, spec in ipairs({
		{ off = -0.48, shift = -0.18, scale = 0.82, curve = -0.14 },
		{ off = -0.16, shift = 0.04, scale = 1.0, curve = -0.06 },
		{ off = 0.16, shift = 0.08, scale = 0.96, curve = 0.06 },
		{ off = 0.48, shift = -0.14, scale = 0.78, curve = 0.14 },
	}) do
		local c = Vector3.new(mid.X, (yStart + yEnd) / 2, mid.Z) + side * (spec.off * CLAW) + dir * (spec.shift * CLAW)
		local wMax = (if i == 2 or i == 3 then 0.058 else 0.046) * CLAW
		clawGash("ClawHole", c, slopeDir, roofNormal, len * spec.scale, wMax, spec.curve * CLAW, onRoof)
	end
	local floorHit = Workspace:Raycast(Vector3.new(mid.X, ceilY - 0.5, mid.Z), Vector3.new(0, -20, 0))
	local floorY = if floorHit then floorHit.Position.Y else ceilY - 9
	local holder = plain("MoonShaftLight", Vector3.new(0.2, 0.2, 0.2), CFrame.lookAt(Vector3.new(mid.X, ceilY - 0.2, mid.Z), Vector3.new(mid.X, floorY, mid.Z)), MOON_COLOR, Enum.Material.SmoothPlastic, 1)
	local l = Instance.new("SpotLight")
	l.Face = Enum.NormalId.Front
	l.Color = MOON_COLOR
	l.Brightness = 0.55
	l.Range = 14
	l.Angle = 26
	l.Shadows = false
	l.Parent = holder
end

-- รอยพุ่งชนผนัง (ผู้ใช้ 2026-12-08): แยกตามชนิดผนังจริง (ไม้ระแนง = ไม้ 3 แผ่นแตกแอ่นเข้ามาเป็นตัว V + เสี้ยน + เศษไม้บนพื้น / สังกะสี = รอยบุบสนิมเข้ม)
local function ramDent(hit: RaycastResult)
	local n = Vector3.new(hit.Normal.X, 0, hit.Normal.Z)
	if n.Magnitude < 1e-3 then
		n = hit.Normal
	else
		n = n.Unit
	end
	local col, mat, isWood = surfaceStyle(hit.Instance)
	local up = Vector3.yAxis
	local along = n:Cross(up).Unit
	if isWood then
		-- ผนังไม้ระแนงโดนชน: ไม้ 3 แผ่นเรียงกันแตกกลางแอ่นเข้ามาในร้าน + รอยร้าวสีเข้ม + เสี้ยนไม้แหลม + เศษไม้ตกพื้น
		for idx, off in ipairs({ -0.62, 0, 0.62 }) do
			local hTop = if idx == 2 then 1.25 else 0.92
			local hBot = if idx == 2 then 1.15 else 0.85
			local depth = if idx == 2 then 0.26 else 0.16
			local bend = math.rad(if idx == 2 then 18 else 13)
			local base = hit.Position + along * off + up * (if idx == 2 then 0 else (idx - 2) * 0.18)
			-- แผ่นบน/ล่างหักแอ่นเข้ามาเจอกันตรงจุดชน (รูปตัว V)
			local topCF = CFrame.fromMatrix(base + up * (hTop * 0.45) + n * depth, along, up, n) * CFrame.Angles(-bend, 0, math.rad((idx - 2) * 2))
			local botCF = CFrame.fromMatrix(base - up * (hBot * 0.45) + n * depth, along, up, n) * CFrame.Angles(bend, 0, math.rad((2 - idx) * 2))
			plain("RamDent", Vector3.new(0.46, hTop, 0.08), topCF, col:Lerp(Color3.new(0, 0, 0), 0.08 * math.abs(idx - 2)), mat)
			plain("RamDent", Vector3.new(0.46, hBot, 0.08), botCF, col:Lerp(Color3.new(0, 0, 0), 0.12), mat)
			-- รอยแยกมืดตรงรอยหัก + เสี้ยนเนื้อไม้ด้านในสีอ่อนกว่า
			plain("RamDent", Vector3.new(0.44, 0.12, 0.04), CFrame.fromMatrix(base + n * (depth + 0.08), along, up, n), GAP_DARK, Enum.Material.SmoothPlastic)
			wedge("RamDent", Vector3.new(0.08, 0.36, 0.18), CFrame.fromMatrix(base + up * 0.08 + along * 0.12 + n * (depth + 0.12), along, up, n) * CFrame.Angles(math.rad(-25), 0, math.rad(14)), WOOD_SPLINT, Enum.Material.Wood)
			wedge("RamDent", Vector3.new(0.07, 0.28, 0.15), CFrame.fromMatrix(base - up * 0.1 - along * 0.1 + n * (depth + 0.1), along, up, n) * CFrame.Angles(math.rad(155), 0, math.rad(-10)), WOOD_SPLINT, Enum.Material.Wood)
		end
		-- เศษไม้/เสี้ยนร่วงตกบนพื้นใต้รอยชน
		local floorOrigin = hit.Position + n * 1.1
		local floorHit = Workspace:Raycast(Vector3.new(floorOrigin.X, floorOrigin.Y, floorOrigin.Z), Vector3.new(0, -10, 0))
		local fy = if floorHit then floorHit.Position.Y else 2.5
		for _ = 1, 6 do
			local sp = floorOrigin + along * ((math.random() - 0.5) * 2.0) + n * (math.random() * 1.3)
			local sCol = if math.random() < 0.5 then WOOD_DARK else WOOD_SPLINT
			plain("RamDent", Vector3.new(0.07 + math.random() * 0.07, 0.03, 0.35 + math.random() * 0.55), CFrame.new(sp.X, fy + 0.025, sp.Z) * CFrame.Angles(0, math.random() * 6.28, 0), sCol, Enum.Material.Wood)
		end
		return
	end
	-- ผนังสังกะสีโดนชน: แผ่นสนิมเข้มยุบแอ่น + รอยพับมืด (ไม่ใช้แผ่นพลาสติกขาว)
	local c = hit.Position + n * 0.14
	plain("RamDent", Vector3.new(1.3, 1.2, 0.04), CFrame.fromMatrix(c, along, up, n) * CFrame.Angles(math.rad(5), math.rad(-6), 0), col:Lerp(Color3.new(0, 0, 0), 0.15), mat)
	for i = 0, 4 do
		local a = i / 5 * 2 * math.pi + math.random() * 0.25
		local dirOnWall = along * math.cos(a) + up * math.sin(a)
		local p = hit.Position + dirOnWall * 0.85 + n * 0.07
		local cf = CFrame.fromMatrix(p, dirOnWall:Cross(n).Unit, dirOnWall, n) * CFrame.Angles(-math.rad(16 + math.random() * 6), 0, 0)
		plain("RamDent", Vector3.new(0.85, 0.8, 0.03), cf, col:Lerp(Color3.new(0, 0, 0), 0.28), mat)
	end
end

-- ไม้ระแนงหัก (ฉาก eyes): ท่อนหักสีไม้เก่าเข้ม + ปลายเสี้ยนไม้หักแหลม + ช่องมืด + ท่อนที่ปลิวมาตกบนพื้นพร้อมเศษเสี้ยน
local function brokenPlank(wallX: number, y: number, z: number)
	-- ช่องมืดหลังจุดที่ไม้หัก
	plain("BrokenPlank", Vector3.new(0.05, 1.15, 0.44), CFrame.new(wallX + 0.02, y - 0.1, z), GAP_DARK, Enum.Material.SmoothPlastic)
	-- ท่อนบนหักห้อยแอ่นเข้ามาในร้าน + ปลายเสี้ยนไม้หัก
	local topCF = CFrame.new(wallX + 0.24, y + 0.65, z) * CFrame.Angles(0, 0, math.rad(-22))
	plain("BrokenPlank", Vector3.new(0.09, 1.25, 0.44), topCF, WOOD_DARK, Enum.Material.WoodPlanks)
	wedge("BrokenPlank", Vector3.new(0.08, 0.38, 0.18), topCF * CFrame.new(0, -0.74, -0.1) * CFrame.Angles(math.rad(180), math.rad(90), 0), WOOD_SPLINT, Enum.Material.Wood)
	wedge("BrokenPlank", Vector3.new(0.08, 0.28, 0.16), topCF * CFrame.new(0, -0.68, 0.12) * CFrame.Angles(math.rad(180), math.rad(-90), 0), WOOD_SPLINT, Enum.Material.Wood)
	-- ท่อนล่างหักเอียงขึ้น + ปลายเสี้ยนไม้หัก
	local botCF = CFrame.new(wallX + 0.12, y - 0.88, z + 0.02) * CFrame.Angles(0, 0, math.rad(14))
	plain("BrokenPlank", Vector3.new(0.09, 0.65, 0.44), botCF, WOOD_DARK, Enum.Material.WoodPlanks)
	wedge("BrokenPlank", Vector3.new(0.08, 0.3, 0.18), botCF * CFrame.new(0, 0.42, 0.08) * CFrame.Angles(0, math.rad(90), 0), WOOD_SPLINT, Enum.Material.Wood)
	wedge("BrokenPlank", Vector3.new(0.08, 0.22, 0.14), botCF * CFrame.new(0, 0.38, -0.12) * CFrame.Angles(0, math.rad(-90), 0), WOOD_SPLINT, Enum.Material.Wood)
	-- ท่อนที่ปลิวมาตก (วางหลังท่อนปลิวของ client ตกถึงพื้น ~0.46 วิ ไม่ให้เห็นซ้อนสองท่อน) + เศษเสี้ยนกระจายรอบๆ
	local fx, fz = wallX + 2.3, z + 0.8
	local hit = Workspace:Raycast(Vector3.new(fx, 6.5, fz), Vector3.new(0, -8, 0))
	local fy = if hit then hit.Position.Y else 2.6
	task.delay(0.5, function()
		local plankCF = CFrame.new(fx, fy + 0.05, fz) * CFrame.Angles(0, math.rad(37), math.rad(2))
		plain("BrokenPlank", Vector3.new(0.42, 0.08, 1.9), plankCF, WOOD_DARK, Enum.Material.WoodPlanks)
		wedge("BrokenPlank", Vector3.new(0.2, 0.07, 0.36), plankCF * CFrame.new(-0.08, 0, 1.1) * CFrame.Angles(0, 0, math.rad(90)), WOOD_SPLINT, Enum.Material.Wood)
		wedge("BrokenPlank", Vector3.new(0.18, 0.07, 0.3), plankCF * CFrame.new(0.09, 0, -1.06) * CFrame.Angles(0, math.rad(180), math.rad(90)), WOOD_SPLINT, Enum.Material.Wood)
		for _ = 1, 5 do
			local sx = fx + (math.random() - 0.5) * 1.9
			local sz = fz + (math.random() - 0.5) * 1.9
			local sCol = if math.random() < 0.5 then WOOD_DARK else WOOD_SPLINT
			plain("BrokenPlank", Vector3.new(0.06 + math.random() * 0.07, 0.03, 0.28 + math.random() * 0.45), CFrame.new(sx, fy + 0.02, sz) * CFrame.Angles(0, math.random() * 6.28, 0), sCol, Enum.Material.Wood)
		end
	end)
end

-- แผ่นสังกะสีผนังโดนงับกระชากหลุด "แค่บางส่วน" (ผู้ใช้ 2026-12-08: หายทั้งแผ่นดูเหมือนเดินเข้าได้เลยไม่เมคเซนส์)
--   ซ่อนแผ่นจริง (CanCollide คงไว้ = กำแพงล่องหน) แล้ววางชิ้นสังกะสีที่เหลือ (ครึ่งล่างสูงพ้นอก + ด้านข้างหลังปฏิทิน/ผ้ายันต์ + ขอบบน)
--   เหลือช่องฉีกบน-ขวาขนาด ~2.9×3.5 studs ที่มีคานไม้โครงเพิงขวางกลาง + ขอบสังกะสีฉีกพับงอ (อยู่ใน SamingDamage ล้างตอนเริ่มคืนใหม่)
--   คืน (chunkCF, chunkSize) ของชิ้นที่ถูกกระชากหลุด เพื่อให้ client ทำแผ่นขนาดนั้นปลิวออกไปข้างนอก
local function ripPanel(p: Instance): (CFrame?, Vector3?)
	if not (p:IsA("BasePart") and p.Name:match("^TinWallPanel")) or hiddenParts[p] or CollectionService:HasTag(p, "SamingHidden") then
		return nil, nil
	end
	local cf = p.CFrame
	local W, H, T = p.Size.X, p.Size.Y, p.Size.Z
	local halfW, halfH = W / 2, H / 2

	-- ช่องฉีกในพิกัดท้องถิ่นของแผ่น (TinWallPanel หลังร้าน rot Y=180: +X ท้องถิ่น = -X โลกทางชั้นวาง, -X ท้องถิ่น = +X โลกทางปฏิทิน)
	-- ครึ่งล่าง (y 2.48..7.64) + ฝั่งปฏิทิน/ผ้ายันต์ + ขอบใต้หลังคา ยังอยู่ครบ -> เหลือช่องบน-ขวาเหนือกรอบรูปเจ้าของร้าน
	local hx0 = math.clamp(-0.35, -halfW + 0.6, halfW - 1.8)
	local hx1 = math.max(hx0 + 1.4, halfW - 0.45)
	local hy0 = math.clamp(0.25, -halfH + 1.5, halfH - 2.0)
	local hy1 = math.max(hy0 + 1.6, halfH - 1.15)
	local holeW, holeH = hx1 - hx0, hy1 - hy0
	local holeCX, holeCY = (hx0 + hx1) / 2, (hy0 + hy1) / 2

	local dmg = damageFolder()
	local function piece(name: string, w: number, h: number, lx: number, ly: number, extra: CFrame?)
		if w <= 0.05 or h <= 0.05 then
			return
		end
		local c = p:Clone()
		for _, ch in ipairs(c:GetDescendants()) do
			if ch:IsA("WeldConstraint") or ch:IsA("JointInstance") or ch:IsA("ProximityPrompt") or ch:IsA("ClickDetector") or ch:IsA("Sound") or ch:IsA("LuaSourceContainer") then
				ch:Destroy()
			end
		end
		c.Name = name
		c.Size = Vector3.new(w, h, T)
		c.CFrame = cf * CFrame.new(lx, ly, 0) * (extra or CFrame.identity)
		c.Transparency = 0
		c.CastShadow = true
		c.Anchored = true
		c.CanCollide = false
		c.CanQuery = false
		c.CanTouch = false
		c.Parent = dmg
	end

	-- 1) ส่วนผนังสังกะสีที่ยังติดโครงอยู่ 4 ด้านรอบช่องฉีก
	piece("RippedWallRemain", W, hy0 + halfH, 0, (-halfH + hy0) / 2) -- ครึ่งล่างทั้งหมด (พื้นถึงระดับอก)
	piece("RippedWallRemain", hx0 + halfW, halfH - hy0, (-halfW + hx0) / 2, (hy0 + halfH) / 2) -- ฝั่งซ้าย (หลังปฏิทิน/ผ้ายันต์)
	piece("RippedWallRemain", halfW - hx0, halfH - hy1, (hx0 + halfW) / 2, (hy1 + halfH) / 2) -- แถบบนใต้หลังคา
	piece("RippedWallRemain", halfW - hx1, holeH, (hx1 + halfW) / 2, holeCY) -- แถบขวาชิดชั้นวาง

	-- 2) คานไม้โครงเพิงขวางกลางช่องโหว่ (ให้เห็นโครงสร้างจริงว่าทำไมเสือตัวใหญ่ลอดเข้ามาไม่ได้)
	local beam = plain(
		"RippedWallBeam",
		Vector3.new(holeW + 0.55, 0.34, 0.16),
		cf * CFrame.new(holeCX, holeCY, 0.06) * CFrame.Angles(0, 0, math.rad(-2.5)),
		Color3.fromRGB(64, 48, 34),
		Enum.Material.WoodPlanks
	)
	beam.CastShadow = true

	-- 3) ขอบสังกะสีฉีกพับงอรอบช่อง (ใช้แผ่นจริงโคลนมาบิดออก ให้ดูถูกกระชากไม่ได้ตัดเหลี่ยม)
	piece("RippedWallFlap", 1.05, 0.85, hx0 + 0.55, hy0 + 0.25, CFrame.Angles(math.rad(42), math.rad(14), math.rad(-16)) * CFrame.new(0, 0, -0.18))
	piece("RippedWallFlap", 1.15, 0.92, hx1 - 0.65, hy0 + 0.28, CFrame.Angles(math.rad(-34), math.rad(-16), math.rad(12)) * CFrame.new(0, 0, 0.16))
	piece("RippedWallFlap", 1.35, 0.88, holeCX - 0.15, hy1 - 0.26, CFrame.Angles(math.rad(-44), math.rad(10), math.rad(15)) * CFrame.new(0, 0, -0.2))
	piece("RippedWallFlap", 0.62, 1.55, hx0 + 0.16, holeCY + 0.3, CFrame.Angles(math.rad(10), math.rad(-44), math.rad(-8)) * CFrame.new(0, 0, -0.14))
	piece("RippedWallFlap", 0.62, 1.42, hx1 - 0.16, holeCY - 0.35, CFrame.Angles(math.rad(-10), math.rad(38), math.rad(10)) * CFrame.new(0, 0, -0.14))

	hiddenParts[p] = { t = p.Transparency, shadow = p.CastShadow }
	p:SetAttribute("SamingOrigT", p.Transparency)
	p:SetAttribute("SamingOrigShadow", p.CastShadow)
	CollectionService:AddTag(p, "SamingHidden")
	p.Transparency = 1
	p.CastShadow = false
	return cf * CFrame.new(holeCX, holeCY, 0), Vector3.new(holeW, holeH, T)
end

-- หลังคาทะลุ: แผ่นสังกะสีฉีกพับบานออกและห้อยลงรอบรูที่ขาเสือทะลุลงมา (โคลนแผ่นสังกะสีสนิมจริง) + ช่องมืด/แสงจันทร์หยักตรงกลาง
local function roofBreach(c: Vector3, ceilY: number)
	local tinSrc = findFlatTin()
	-- วัดความสูงใต้ลอนหลังคาจริงรอบจุดทะลุ
	local lowY = ceilY
	for _, off in ipairs({ Vector2.zero, Vector2.new(0.5, 0), Vector2.new(-0.5, 0), Vector2.new(0, 0.5), Vector2.new(0, -0.5) }) do
		local h = surfaceFrom(Vector3.new(c.X + off.X, 8, c.Z + off.Y), Vector3.new(0, 8, 0))
		if h and h.Position.Y < lowY then
			lowY = h.Position.Y
		end
	end
	-- ช่องโหว่มืดด้านใน + รอยแสงจันทร์บางๆ ตรงกลางรู
	plain("RoofBreachDark", Vector3.new(1.18, 0.04, 1.02), CFrame.new(c.X, lowY - 0.04, c.Z) * CFrame.Angles(0, math.rad(18), 0), GAP_DARK, Enum.Material.SmoothPlastic)
	plain("ClawHole", Vector3.new(0.95, 0.03, 0.58), CFrame.new(c.X - 0.08, lowY - 0.06, c.Z + 0.05) * CFrame.Angles(0, math.rad(24), 0), GAP_DARK, Enum.Material.SmoothPlastic)
	plain("ClawHole", Vector3.new(0.68, 0.03, 0.78), CFrame.new(c.X + 0.14, lowY - 0.065, c.Z - 0.09) * CFrame.Angles(0, math.rad(-20), 0), GAP_DARK, Enum.Material.SmoothPlastic)
	-- ปีกสังกะสี 5 แฉก บานออกและห้อยลงรอบขอบรู (hinge + d = ชี้ "ออก" จากรู ไม่หุบปิดรู)
	for i = 0, 4 do
		local a = i / 5 * 2 * math.pi + math.random() * 0.35
		local d = Vector3.new(math.cos(a), 0, math.sin(a))
		local hinge = Vector3.new(c.X, lowY - 0.04, c.Z) + d * (0.58 + math.random() * 0.12)
		local drop = math.rad(54 + math.random() * 22) -- พับบานออก+ห้อยลง
		local len = 0.78 + math.random() * 0.32
		local w = 0.58 + math.random() * 0.24
		local cf = CFrame.lookAt(hinge, hinge + d) * CFrame.Angles(-drop, 0, math.rad((math.random() - 0.5) * 14)) * CFrame.new(0, 0, -len / 2)
		if tinSrc then
			cloneTextured(tinSrc, "RoofFlap", Vector3.new(w, len, 0.04), cf * CFrame.Angles(math.rad(90), 0, 0))
		else
			plain("RoofFlap", Vector3.new(w, 0.03, len), cf, TIN_RUST, Enum.Material.CorrodedMetal)
		end
	end
end

-- แผงหน้าร้านบู้บี้: ขอบล่างพับยุบเข้ามา (โคลน MeshPart แผงจริงที่มี SurfaceAppearance) + รูเล็บหยัก 4 เส้น (ตาม door.CFrame ใน Heartbeat)
--   ไม่แตะตัวแผง/กล่องชน/ProximityPrompt ที่กติกาและผีตัวอื่นใช้ · ชิ้นอยู่ใน SamingDamage ล้างตอนเริ่มคืนใหม่
local function batterShutter(door: BasePart, atX: number)
	stopShutterFollow()
	local dmg = damageFolder()
	local inZ = door.Size.Z / 2 + 0.03 -- ผิวด้านในร้าน (+Z)
	local bottom = -door.Size.Y / 2
	local function stickPlain(name: string, size: Vector3, off: CFrame, color: Color3, mat: Enum.Material, transp: number?)
		local p: BasePart = plain(name, size, door.CFrame * off, color, mat, transp)
		table.insert(shutterAttachments, { part = p, off = off })
	end
	local hasSA = door:FindFirstChildOfClass("SurfaceAppearance") ~= nil
	-- ขอบล่างโค้งยุบเข้ามาในร้าน (ตรงที่มันมุดหัว) กว้าง ~4 studs ใช้แผ่นสังกะสีสนิมจริงของแผง
	for i = -2, 2 do
		local tilt = math.rad(22 - math.abs(i) * 5)
		local h = 0.92 - math.abs(i) * 0.1
		local off = CFrame.new(atX - door.Position.X + i * 0.78, bottom + h * 0.45, inZ) * CFrame.Angles(-tilt, math.rad(i * 4), math.rad(i * -3)) * CFrame.new(0, 0, 0.12)
		if hasSA then
			local p = cloneTextured(door, "ShutterDent", Vector3.new(0.86, h, 0.06), door.CFrame * off)
			table.insert(shutterAttachments, { part = p, off = off })
		else
			stickPlain("ShutterDent", Vector3.new(0.86, h, 0.05), off, TIN_RUST, Enum.Material.CorrodedMetal)
		end
	end
	-- รูเล็บ 4 เส้นโค้งคมกริบทะลุแผงเหนือรอยยุบ (ใช้ clawGash เดียวกับผนัง/หลังคา พร้อมขอบโลหะถลอกและติดไปกับแผง)
	local doorCF = door.CFrame
	local doorNormal = -doorCF.LookVector -- ผิวด้านในร้าน (+Z)
	local doorRight = doorCF.RightVector
	local doorUp = doorCF.UpVector
	for i, spec in ipairs({
		{ off = -0.78, dy = -0.06, len = 1.2, ang = -15, curve = -0.1 },
		{ off = -0.26, dy = 0.14, len = 1.65, ang = -18, curve = -0.06 },
		{ off = 0.26, dy = 0.1, len = 1.58, ang = -20, curve = 0.05 },
		{ off = 0.78, dy = -0.08, len = 1.15, ang = -22, curve = 0.1 },
	}) do
		local cWorld = doorCF * Vector3.new(atX - door.Position.X + spec.off + 0.25, bottom + 2.05 + spec.dy, inZ)
		local dir = (doorUp * math.cos(math.rad(spec.ang)) + doorRight * math.sin(math.rad(spec.ang))).Unit
		clawGash("ClawTear", cWorld, dir, doorNormal, spec.len, if i == 2 or i == 3 then 0.06 else 0.048, spec.curve, nil, shutterAttachments, doorCF)
	end
	local lastCF = door.CFrame
	shutterFollowConn = RunService.Heartbeat:Connect(function()
		if not door.Parent or not dmg.Parent or #shutterAttachments == 0 then
			stopShutterFollow()
			return
		end
		local cf = door.CFrame
		if cf == lastCF then
			return
		end
		lastCF = cf
		local alive = 0
		for _, item in ipairs(shutterAttachments) do
			if item.part.Parent then
				item.part.CFrame = cf * item.off
				alive += 1
			end
		end
		if alive == 0 then
			stopShutterFollow()
		end
	end)
end

-- ทดสอบหน้าตารอยเล็บอย่างเดียว (ไม่ต้องรอฉากเต็ม 2 นาที): require(SamingEvent:Clone()).DebugScars() ใน Play ฝั่ง Server
function Saming.DebugScars()
	Saming.ResetNight()
	tearWall(7.0, 19.2)
	local ceil = surfaceFrom(Vector3.new(0, 6, 17.5), Vector3.new(0, 10, 0))
	local ceilY = if ceil then ceil.Position.Y else 11.7
	local dir = Vector3.new(-0.55, 0, 0.83).Unit
	tearRoof(Vector3.new(0, ceilY, 17.5) - dir * (1.3 * CLAW), dir, 2.6 * CLAW, ceilY)
end

-- ---------------------------------------------------------------- ตัวเสือชั่วคราว (กล่องดำ + ตาเรือง)
local function part(m: Model, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = true
	p.Parent = m
	return p
end

-- จุดล่องหนบนตัวจริง: Head (จัมป์สแกร์/แสงตา), Eye x2 (ตาลอดช่องระแนง client/SamingFX), Muzzle (ปลายจมูก), EyeAnchor + EyeGlow
--   ขยับตามตัวทั้งตัว (PivotTo / ยืนสองขา) ไม่ตามกระดูกคอ (ก้มหัวด้วยกระดูกเป็นมุมเล็กๆ ต่างกันไม่มาก)
local function marker(m: Model, name: string, size: number, pos: Vector3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = Vector3.new(size, size, size)
	p.CFrame = CFrame.new(pos)
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Parent = m
	return p
end

-- ตาเสือเรืองในความมืด (eyeshine): รูปเม็ดอัลมอนด์แบน ไม่ใช่วงกลมโต (ผู้ใช้ 2026-12-07: "กลมใหญ่ไป ดูแปลก")
--   ชั้นนอก = แสงฟุ้งส้มจางๆ / ชั้นใน = แกนเหลืองนวลสว่าง · หางตาเชิดขึ้นนิดหนึ่งให้ดูดุ (ซ้ายหมุน -/ขวาหมุน +)
local function eyeShine(parent: Instance, x: number, w: number, anchorX: number, tilt: number)
	local f = Instance.new("Frame")
	f.Name = "Eye"
	f.AnchorPoint = Vector2.new(anchorX, 0.5)
	f.Position = UDim2.fromScale(x, 0.5)
	f.Size = UDim2.fromScale(w, 1)
	f.BackgroundColor3 = Color3.fromRGB(255, 140, 25)
	f.BackgroundTransparency = 0.72
	f.BorderSizePixel = 0
	f.Rotation = tilt
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(1, 0)
	c.Parent = f
	local core = Instance.new("Frame")
	core.Name = "Core"
	core.AnchorPoint = Vector2.new(0.5, 0.5)
	core.Position = UDim2.fromScale(0.5, 0.52)
	core.Size = UDim2.fromScale(0.62, 0.5)
	core.BackgroundColor3 = Color3.fromRGB(255, 226, 150)
	core.BackgroundTransparency = 0.08
	core.BorderSizePixel = 0
	local c2 = Instance.new("UICorner")
	c2.CornerRadius = UDim.new(1, 0)
	c2.Parent = core
	core.Parent = f
	f.Parent = parent
	return f
end
Saming.EyeShine = eyeShine

local function eyeGlow(head: BasePart, anchor: BasePart, width: number)
	local bb = Instance.new("BillboardGui")
	bb.Name = "EyeGlow"
	bb.Enabled = false -- ปิดไว้ตลอด เปิดเฉพาะตอนยืนส่องช่องผนังไม้ระแนง (client/SamingFX mode == "eyes")
	bb.Size = UDim2.new(width, 7, 0.17, 2)
	bb.Adornee = anchor
	bb.LightInfluence = 0
	bb.Brightness = 1.5
	bb.MaxDistance = 140
	bb.Parent = head
	eyeShine(bb, 0, 0.36, 0, 12) -- Rotation บวก = ตามเข็ม: ตาซ้ายหางตาด้านนอกเชิดขึ้น (ดุ)
	eyeShine(bb, 1, 0.36, 1, -12)
end

local function buildTiger(): Model
	if TEMPLATE then
		local m = TEMPLATE:Clone()
		m.Name = "Saming"
		m:PivotTo(CFrame.new())
		if SIZE ~= 1 then
			m:ScaleTo(m:GetScale() * SIZE) -- รอบจุด Pivot (RootPart ที่พื้น) กระดูก/ข้อต่อขยายตาม
		end
		local eyeMid = (EYES_REAL[1] + EYES_REAL[2]) / 2
		local head = marker(m, "Head", 0.9 * SIZE, eyeMid + Vector3.new(0, -0.15, 0.35) * SIZE)
		for _, e in ipairs(EYES_REAL) do
			marker(m, "Eye", 0.12 * SIZE, e)
		end
		marker(m, "Muzzle", 0.3 * SIZE, MUZZLE_TIP + Vector3.new(0, 0, 0.4)) -- ตัวทดสอบวัด "ปลายจมูก" = Muzzle * (0,0,-0.4)
		local anchor = marker(m, "EyeAnchor", 0.1, eyeMid + Vector3.new(0, 0, -0.06) * SIZE)
		eyeGlow(head, anchor, 0.75 * SIZE)
		return m
	end
	local m = Instance.new("Model")
	m.Name = "Saming"
	m:SetAttribute("Placeholder", true)
	local fur = Color3.fromRGB(18, 14, 11)
	local root = part(m, "RootPart", Vector3.new(1, 1, 1), CFrame.new(), fur)
	root.Transparency = 1
	root.CastShadow = false
	m.PrimaryPart = root
	-- หน้า = -Z (CFrame.lookAt) · ตัวยาว 6.5 สูงหลัง ~3.3 (เสือโตย่อตัวต่ำ)
	part(m, "Body", Vector3.new(2.3, 2.0, 6.2), CFrame.new(0, 2.2, 0.2), fur)
	part(m, "Shoulders", Vector3.new(2.5, 2.3, 1.8), CFrame.new(0, 2.35, -2.2), fur)
	local head = part(m, "Head", Vector3.new(1.9, 1.6, 1.8), CFrame.new(0, 2.5, -3.75), fur)
	part(m, "Muzzle", Vector3.new(1.1, 0.8, 0.8), CFrame.new(0, 2.15, -4.9), fur)
	for _, x in ipairs({ -0.75, 0.75 }) do
		part(m, "Ear", Vector3.new(0.5, 0.5, 0.25), CFrame.new(x, 3.45, -3.55), fur)
	end
	for i, p in ipairs({ { -0.8, -2.4 }, { 0.8, -2.4 }, { -0.8, 2.4 }, { 0.8, 2.4 } }) do
		part(m, "Leg" .. i, Vector3.new(0.7, 1.6, 0.7), CFrame.new(p[1], 0.8, p[2]), fur)
	end
	local tail = part(m, "Tail", Vector3.new(0.35, 0.35, 4.2), CFrame.new(0, 1.9, 4.9) * CFrame.Angles(math.rad(28), 0, 0), fur)
	tail.CastShadow = true
	-- จุดตำแหน่งตาบนร่างชั่วคราว (ไม่เรืองแสง: ตาเรืองแสงเปิดเฉพาะตอนยืนส่องช่องระแนงใน client/SamingFX)
	for _, x in ipairs({ -0.42, 0.42 }) do
		local e = part(m, "Eye", Vector3.new(0.26, 0.16, 0.06), CFrame.new(x, 2.75, -4.66), fur, Enum.Material.SmoothPlastic)
		e.CastShadow = false
		e.Transparency = 1
	end
	-- แสงตาเหลืองที่เห็นได้จากไกล (ในนา ~40 studs ชิ้น Neon เล็กจนแทบไม่เห็น): ขนาดเป็น studs + ขั้นต่ำเป็นพิกเซล
	--   client/SamingFX ซ่อนตอนมันหันหลังให้กล้อง (BillboardGui หันหากล้องเสมอ)
	--   ติดกับจุดล่องหนตรงตาจริง (StudsOffsetWorldSpace เป็นทิศโลก: เสือหันตัวแล้วแสงตาหลุดออกนอกหน้า)
	local anchor = part(m, "EyeAnchor", Vector3.new(0.1, 0.1, 0.1), CFrame.new(0, 2.75, -4.72), fur)
	anchor.Transparency = 1
	anchor.CastShadow = false
	eyeGlow(head, anchor, 1.15)
	return m
end

-- รอยตีนเสือโคร่งบนดินโคลน (ผู้ใช้ 2026-12-08): อุ้งตีน 3 แฉก + นิ้วรีไม่สมมาตรสลับซ้าย-ขวา + ขอบโคลนปลิ้นจางๆ
--   ใช้ Ball บีบแบน (ขอบมนกลืนเนื้อดินไม่เป็นเหรียญแข็ง) และยิง raycast แนบความเอียง Terrain จริง (ข้ามจุดที่มีหินทับ)
local terrainParams = RaycastParams.new()
terrainParams.FilterType = Enum.RaycastFilterType.Include
local rockParams = RaycastParams.new()
rockParams.FilterType = Enum.RaycastFilterType.Exclude

local function footprint(folder: Instance, pos: Vector3, yaw: number, isRight: boolean?)
	terrainParams.FilterDescendantsInstances = { Workspace.Terrain }
	local hit = Workspace:Raycast(Vector3.new(pos.X, pos.Y + 4, pos.Z), Vector3.new(0, -10, 0), terrainParams)
	if not hit then
		return
	end
	-- ข้ามถ้าตรงนั้นมีหิน/น้ำในนา/ของแข็งวางทับพื้นอยู่ (กันรอยไปโผล่ใต้หินหรือลอยบนน้ำ)
	rockParams.FilterDescendantsInstances = { Workspace.Terrain, damageFolder() }
	local block = Workspace:Raycast(Vector3.new(pos.X, hit.Position.Y + 2.5, pos.Z), Vector3.new(0, -2.35, 0), rockParams)
	if block and block.Instance.CanCollide then
		return
	end

	local up = hit.Normal
	local jitterYaw = yaw + math.rad((math.random() - 0.5) * 14)
	local fwd0 = Vector3.new(-math.sin(jitterYaw), 0, -math.cos(jitterYaw))
	local right = fwd0:Cross(up)
	if right.Magnitude < 1e-3 then
		right = Vector3.xAxis
	else
		right = right.Unit
	end
	local back = right:Cross(up).Unit -- +Z ในพิกัดรอย = ด้านส้น, -Z = ด้านนิ้ว
	local base = CFrame.fromMatrix(hit.Position + up * 0.025, right, up, back)

	local k = (if REAL then 0.58 * SIZE else 1.0) * (0.94 + math.random() * 0.12)
	local mSign = if isRight then 1 else -1
	local depthT = 0.22 + math.random() * 0.14 -- ความเข้มรอยแต่ละก้าวต่างกันเล็กน้อย
	local mudDark = Color3.fromRGB(28 + math.random(-4, 4), 21 + math.random(-3, 3), 15 + math.random(-3, 3))
	local mudRim = Color3.fromRGB(52, 41, 30)

	local function pad(w: number, l: number, ox: number, oz: number, rotDeg: number, col: Color3, transp: number, yOff: number?)
		local p = Instance.new("Part")
		p.Name = "PawPrint"
		p.Size = Vector3.new(w * k, 0.04, l * k)
		p.CFrame = base * CFrame.new(ox * k, yOff or 0, oz * k) * CFrame.Angles(0, math.rad(rotDeg), 0)
		p.Color = col
		p.Material = Enum.Material.Mud
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.Transparency = transp
		-- SpecialMesh Sphere รองรับการยืดหดคนละขนาดทั้ง 3 แกน (ต่างจาก PartType.Ball ที่หดเท่าด้านเล็กสุด 0.04)
		local sm = Instance.new("SpecialMesh")
		sm.MeshType = Enum.MeshType.Sphere
		sm.Parent = p
		p.Parent = folder
	end

	-- ขอบโคลนที่ถูกน้ำหนักกดปลิ้นออกจางๆ รอบรอย
	pad(1.22, 1.32, 0, -0.08, 0, mudRim, math.min(0.72, depthT + 0.36), -0.008)

	-- อุ้งตีนหลักรูปสี่เหลี่ยมคางหมู 3 แฉกด้านหลัง (เอกลักษณ์รอยเสือโคร่ง ไม่ใช่เหรียญกลม)
	pad(0.50, 0.42, 0.0, 0.04, 0, mudDark, depthT)
	pad(0.36, 0.36, -0.19 * mSign, 0.24, 14 * mSign, mudDark, depthT + 0.04)
	pad(0.36, 0.36, 0.19 * mSign, 0.24, -14 * mSign, mudDark, depthT + 0.04)
	pad(0.30, 0.30, 0.0, 0.28, 0, mudDark, depthT + 0.05)

	-- นิ้วรี 4 นิ้วไม่สมมาตร (นิ้วกลางด้านในยื่นนำหน้ากว่า, นิ้วข้างกางออกเล็กน้อย)
	local toes = {
		{ x = -0.42, z = -0.24, w = 0.22, l = 0.32, ang = -24 },
		{ x = -0.14, z = -0.44, w = 0.25, l = 0.36, ang = -7 },
		{ x = 0.15, z = -0.50, w = 0.25, l = 0.39, ang = 6 },
		{ x = 0.41, z = -0.30, w = 0.22, l = 0.32, ang = 22 },
	}
	for _, t in ipairs(toes) do
		local jx = (math.random() - 0.5) * 0.03
		local jz = (math.random() - 0.5) * 0.03
		pad(t.w, t.l, (t.x + jx) * mSign, t.z + jz, t.ang * mSign, mudDark, depthT + math.random() * 0.06)
	end
end

-- ---------------------------------------------------------------- ทางเดินรอบเพิง
local function sgnPow(v: number, e: number): number
	return (if v < 0 then -1 else 1) * math.abs(v) ^ e
end
local function ringAt(a: number, inset: number?): Vector2
	local k = inset or 0
	return Vector2.new(SHOP.X + (RX - k) * sgnPow(math.cos(a), SQ), SHOP.Y + (RZ - k) * sgnPow(math.sin(a), SQ))
end
-- มุมบนวงที่ใกล้จุด (x, z) ที่สุด (ไล่หยาบแล้วละเอียด)
local function angleNear(p: Vector2): number
	local best, bestD = 0, math.huge
	for i = 0, 143 do
		local a = i / 144 * 2 * math.pi
		local d = (ringAt(a) - p).Magnitude
		if d < bestD then
			best, bestD = a, d
		end
	end
	return best
end

-- ฉากจัดตายตัว (ผู้ใช้ 2026-12-07: ไม่ตามตัวผู้เล่น ทุกคนเจอเหมือนกันทุกรอบ)
--   ตาที่ร่อง: ผนังซ้ายข้างสะพานไฟ (CutoutSwitch x -14.2 z 18) = ที่ที่ผู้เล่นเพิ่งเดินไปดับไฟ · ตาสูงระดับสายตาคนในร้าน
--   ผนังด้านในจริงอยู่ x ≈ -16.2 (กรอบ 17.7 รวมชายคา)
--   ผู้ใช้ 2026-12-07: ใช้ผนังไม้ระแนงข้างสะพานไฟ (WoodPlankWallPanel z ~13-17) ที่มองลอดช่องไม้ออกไปข้างนอกได้จริง
--   เสือยืนสองขาเอาหน้าแนบระแนงจากข้างนอก: คนในร้านเห็นตาและเงาตัวมันลอดช่องไม้ (ตัวจริง ไม่ใช่ตาปลอม)
--   ช่องระแนงที่มองทะลุได้ (วัดจากภาพใน Studio 2026-12-07): z ≈ 14.1 / 14.9 / 15.8 / 16.6 / 17.3 ห่างกัน ~0.8 = ระยะห่างตาเสือ
--   กลางหัวที่ z 15.3 -> ตาสองดวงตรงช่อง 14.9 และ 15.8 พอดี · ไม้คาดขวางกลางแผ่นอยู่สูง ~8 บังตา -> ตาสูง 8.8 (เหนือคนนิดหนึ่ง)
-- ตัวจริง: ตาเอียงไป +X (EYE_LOCAL.X) -> ยืนที่ z นี้แล้วกลางตาตก z 15.35 ระหว่างช่อง 14.9 กับ 15.8
local EYES_Z = if REAL then 15.35 - EYE_LOCAL.X else 15.3
-- ขนาด 1: ยืนสองขาตาสูงจากพื้นแค่ ~4.6 -> ตาใต้ไม้คาด (~7.6-8.1) ที่ ~6.9
-- ขนาด 2 (SIZE): สี่ขาตาก็สูง ~8 แล้ว -> ยืนขึ้นนิดเดียวให้ตาเหนือไม้คาดที่ 9.1 สูงกว่าหัวคนในร้าน มองกดลงมา
local EYES_Y = if REAL and SIZE < 1.5 then 6.9 else 9.1 -- เป้าที่ตัวแก้มุม (ทดสอบได้จริงต่ำกว่าเป้า ~0.3-0.6: ตัวส่าย/พื้นไม่เรียบ)
local MIMIC_AT = Vector2.new(0, BACK_Z + WALL_GAP)

-- ---------------------------------------------------------------- รัน
-- h = เครื่องมือจาก BigEvents: groundAt, shutterClosed, activePlayers, playerFault, lightsOn, grace, fade
function Saming.Run(kind: string, plan: any, ctx: any, group: Model, h: any): { [string]: any }
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local fx = remotes:FindFirstChild("BigFX") :: RemoteEvent
	local speech = remotes:FindFirstChild("CustomerSpeech") :: RemoteEvent?
	local NetSmooth = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("NetSmooth")) :: any
	local Pedestrian = require(script.Parent:WaitForChild("Pedestrian")) :: any
	local HumanNPC = require(script.Parent:WaitForChild("HumanNPC")) :: any
	local m = buildTiger()
	m.Parent = group
	group:SetAttribute("Scale", SIZE) -- client/SamingFX: ระยะก้าว แสงตา ระยะกล้องช็อตหน้า ขนาดเล็บ
	group:SetAttribute("FocusBone", "Head")
	NetSmooth.Track(m)

	-- ร่างพี่ชายเดินออกมาจากเถียงนา (DistantRiceHut) ก่อนกลายร่างเป็นเสือสมิงริมถนน (ผู้ใช้ 2026-12-09)
	-- บันทึกค่า Transparency เดิมของเสือแล้วซ่อนไว้ก่อนจนกว่าจะถึงจังหวะกลายร่าง
	local tigerVis: { { part: BasePart, t: number, shadow: boolean } } = {}
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 1 then
			table.insert(tigerVis, { part = d, t = d.Transparency, shadow = d.CastShadow })
		end
	end
	local brother: Model? = nil
	local okB, builtB = pcall(function()
		return Pedestrian.Build({ outfit = "red_shirt", hair = "side_part" })
	end)
	if okB and typeof(builtB) == "Instance" and builtB:IsA("Model") then
		builtB.Name = "BrotherSaming"
		builtB.Parent = group
		NetSmooth.Track(builtB)
		HumanNPC.SetMoving(builtB, false)
		brother = builtB
		for _, v in ipairs(tigerVis) do
			v.part.Transparency = 1
			v.part.CastShadow = false
		end
	end
	group:SetAttribute("Mode", if brother then "brother" else "warn")

	local tracks = Instance.new("Folder")
	tracks.Name = "SamingTracks"
	tracks.Parent = damageFolder() -- รอยตีนค้างทั้งคืน (ล้างตอนเริ่มคืนใหม่)

	-- ตำแหน่ง/ทิศตอนนี้ (เริ่มหน้าเถียงนา DistantRiceHut (-33, -60.9)) + ความสูงเท้าเพิ่มจากพื้น (หลังคา)
	local pos = if brother then Vector2.new(-32, -54) else Vector2.new(-46, -62)
	local face = Vector2.new(0.24, 0.97).Unit
	local lift = 0
	local rear = 0 -- มุมยืนสองขา (เรเดียน) ตอนเอาหน้าแนบผนังระแนง: ตำแหน่งคำนวณไว้แล้ว ไม่ผ่านตัวกันทะลุ
	local noGuard = false -- พุ่งชนผนัง: ตำแหน่งคำนวณให้จมูกแตะผิวนอกพอดี (กรอบกันทะลุรวมชายคา จะดันห่างผนังจริง ~1.5)
	-- ขอบหน้าของกรอบกันทะลุ: แผงหน้าร้านจริงอยู่ z ~8.2 (FRONT_Z 5.5 รวมชายคาหน้าร้าน) ตอนบุกแผงต้องให้หน้าชิดแผงได้
	local guardFront = FRONT_Z
	local lastRear = 0
	local stride = 0 -- ระยะสะสม: ส่ายตัว + รอยตีน
	local lastPrint = pos
	local printSide = 1
	local printing = brother == nil -- ยังเป็นร่างพี่ชาย = ไม่ทิ้งรอยตีนเสือ (เริ่มทิ้งตอนกลายร่างแล้ว)
	local function put()
		-- กันหัวทะลุผนัง (ผู้ใช้ 2026-12-07): อยู่บนพื้นแล้วปลายจมูกเข้าไปในกรอบเพิง = ดันตัวออกทางด้านที่ใกล้สุด
		if not brother and lift == 0 and rear == 0 and not noGuard then
			local nose = pos + face * NOSE
			local M = 0.35
			if math.abs(nose.X) < HALF_X + M and nose.Y > guardFront - M and nose.Y < BACK_Z + M then
				local outs = {
					Vector2.new(-(HALF_X + M) - nose.X, 0),
					Vector2.new((HALF_X + M) - nose.X, 0),
					Vector2.new(0, (guardFront - M) - nose.Y),
					Vector2.new(0, (BACK_Z + M) - nose.Y),
				}
				local push = outs[1]
				for _, o in ipairs(outs) do
					if o.Magnitude < push.Magnitude then
						push = o
					end
				end
				pos += push
			end
		end
		local gy = if lift > 0 then lift else h.groundAt(pos.X, pos.Y)
		local look = Vector3.new(face.X, 0, face.Y)
		if brother and brother.Parent then
			local bFeet = Vector3.new(pos.X, gy, pos.Y)
			local bCF = CFrame.lookAt(bFeet, bFeet + look)
			brother:PivotTo(bCF)
			m:PivotTo(bCF)
			return
		end
		local bob = math.sin(stride * 1.6) * 0.07
		local feet = Vector3.new(pos.X, gy + bob, pos.Y)
		local cf = CFrame.lookAt(feet, feet + look) * CFrame.Angles(0, 0, math.sin(stride * 0.8) * 0.025)
		if rear ~= 0 then
			cf = CFrame.lookAt(feet, feet + look) * rearCF(rear)
		end
		-- client/SamingFX ใช้จัดท่ากระดูก (ยืนสองขา: ขาหน้าพับ ขาหลังตั้ง / ก้มหัว)
		if rear ~= lastRear then
			lastRear = rear
			group:SetAttribute("Rear", rear)
		end
		m:PivotTo(cf)
		if printing and lift == 0 and (pos - lastPrint).Magnitude >= (if REAL then 1.85 * SIZE else 2.2) then
			lastPrint = pos
			printSide = -printSide
			local side = Vector2.new(-face.Y, face.X) * ((if REAL then 0.24 * SIZE else 0.35) * printSide + (math.random() - 0.5) * 0.14)
			local p = pos + side
			footprint(tracks, Vector3.new(p.X, h.groundAt(p.X, p.Y), p.Y), math.atan2(-face.X, -face.Y), printSide > 0)
		end
	end
	put()

	-- ---------------------------------------------------------------- ตรวจกติกา (เหมือน runGiant)
	local faults: { [Player]: string } = {}
	local fainted: { [Player]: boolean } = {}
	local team: string? = nil
	local caught, checking, over = false, false, false
	local checkFrom = 0
	task.spawn(function()
		while not over and not caught do
			task.wait(0.25)
			if checking and os.clock() >= checkFrom then
				if plan.rules.lights and h.lightsOn() then
					team = "Lights"
				elseif plan.rules.shutter and not h.shutterClosed() then
					team = "Shutter"
				end
				if team then
					-- ผิดทั้งทีม (เปิดไฟ / ไม่ปิดแผง) = เสือเข้าร้าน ทุกคนในห้องโดนทั้งหมด (รวมคนที่สลบอยู่นอกร้าน)
					for _, p in ipairs(Players:GetPlayers()) do
						faults[p] = team
					end
					caught = true
				else
					-- ปิดแผง + ดับไฟทัน แต่มีคนอยู่นอกร้าน = คนนั้นสลบตามกฎผีใหญ่ ไม่ตาย ไม่จบเกม
					if h.checkOutside then
						h.checkOutside(ctx, fainted)
					end
					for _, p in ipairs(h.activePlayers()) do
						local f = h.playerFault(p, plan.rules)
						if f then
							faults[p] = f
							caught = true
						end
					end
				end
			end
		end
	end)

	local function pause(sec: number): boolean
		local t0 = os.clock()
		while os.clock() - t0 < sec do
			RunService.Heartbeat:Wait()
			if caught then
				return false
			end
		end
		return true
	end
	-- เดินตรงไปจุดนี้ (ความเร็ว studs/วิ)
	local function go(to: Vector2, speed: number): boolean
		-- กันค้าง: ตัวกันทะลุผนังใน put() อาจดันกลับทุกเฟรมจนไม่ถึงจุด
		local giveUp = os.clock() + (to - pos).Magnitude / speed * 2 + 2
		while true do
			local dt = RunService.Heartbeat:Wait()
			if caught then
				return false
			end
			local d = to - pos
			if d.Magnitude < 0.05 or os.clock() > giveUp then
				return true
			end
			local stepLen = math.min(d.Magnitude, speed * dt)
			face = face:Lerp(d.Unit, math.clamp(dt * 8, 0, 1)).Unit
			pos += d.Unit * stepLen
			stride += stepLen
			put()
		end
	end
	-- หันช้าๆ (ยืนดม/จ้อง)
	local function turn(to: Vector2, sec: number): boolean
		local from = face
		local t0 = os.clock()
		while true do
			RunService.Heartbeat:Wait()
			if caught then
				return false
			end
			local k = math.clamp((os.clock() - t0) / sec, 0, 1)
			face = from:Lerp(to.Unit, k * k * (3 - 2 * k))
			if face.Magnitude < 1e-3 then
				face = to.Unit
			end
			face = face.Unit
			put()
			if k >= 1 then
				return true
			end
		end
	end
	-- วนตามวงรอบเพิงจากมุมตอนนี้ไปมุม a1 (เลือกทางสั้น หรือ dir บังคับ) ความเร็วแปรผัน หยุดดมเป็นพักๆ
	local ang = 0
	local function prowl(a1: number, speed: number, sniffStops: boolean, dir: number?): boolean
		local diff = (a1 - ang + math.pi) % (2 * math.pi) - math.pi
		if dir then
			diff = if dir > 0 then (a1 - ang) % (2 * math.pi) else -((ang - a1) % (2 * math.pi))
		end
		local sign = if diff >= 0 then 1 else -1
		local left = math.abs(diff)
		local nextStop = os.clock() + 3 + math.random() * 2
		while left > 0.002 do
			local dt = RunService.Heartbeat:Wait()
			if caught then
				return false
			end
			if sniffStops and os.clock() >= nextStop then
				-- หยุดดมเลียบผนัง (ไม่หันเข้าหาเพิง: ตรงมุมเพิงหัวจะทะลุผนัง) แล้วไปต่อ
				fx:FireAllClients("sm_sniff", Vector3.new(pos.X, 2.4, pos.Y))
				if not pause(1.3 + math.random() * 1.2) then
					return false
				end
				nextStop = os.clock() + 4 + math.random() * 2.5
			end
			-- ความเร็วส่าย: ย่อง-เร่ง
			local v = speed * (0.75 + 0.45 * math.noise(os.clock() * 0.6, 3.3))
			local p0 = ringAt(ang)
			local da = 0.01
			local p1 = ringAt(ang + sign * da)
			local per = (p1 - p0).Magnitude / da
			local step = math.min(left, v * dt / math.max(per, 0.1))
			ang += sign * step
			left -= step
			local np = ringAt(ang)
			local d = np - pos
			if d.Magnitude > 1e-3 then
				face = face:Lerp(d.Unit, math.clamp(dt * 7, 0, 1)).Unit
				stride += d.Magnitude
			end
			pos = np
			put()
		end
		return true
	end

	-- ---------------------------------------------------------------- ฉาก (จัดตายตัว ผู้ใช้ 2026-12-07)
	-- จุดยืนหน้าแผงร้าน (จุดพีค): กลางแผง ห่างพอให้ปลายจมูกจ่อสังกะสี
	local props = Workspace:FindFirstChild("InteractiveProps")
	local door = props and props:FindFirstChild("ShutterDoor") :: BasePart?
	local doorPos = if door then door.Position else Vector3.new(0, 6, 6)
	local function jump(to: Vector2, up: boolean, dur: number)
		-- ขึ้น: ลอยก่อนแล้วค่อยพุ่งเข้า (k^3) หัวพ้นขอบหลังคาก่อนข้ามแนวผนัง · ลง: พุ่งออกแล้วตก (หัวนำออกนอกเพิง)
		local from = pos
		face = (to - from).Unit
		local t0 = os.clock()
		while true do
			RunService.Heartbeat:Wait()
			local k = math.min(1, (os.clock() - t0) / dur)
			pos = from:Lerp(to, if up then k * k * k else k)
			local g = h.groundAt(pos.X, pos.Y)
			if up then
				lift = math.max(g + 0.01, g + (ROOF_Y - g) * math.sin(k * math.pi / 2) + math.sin(k * math.pi) * 1.5)
			else
				lift = math.max(g + 0.01, ROOF_Y + (g - ROOF_Y) * k * k + math.sin(k * math.pi) * 1.2)
			end
			put()
			if k >= 1 then
				break
			end
		end
		lift = if up then ROOF_Y else 0
	end

	-- ---------------- พุ่งชนผนัง (ผู้ใช้ 2026-12-08 "ดุดันไปเลย")
	-- เร่งจากหยุดนิ่งถึงความเร็วสูงสุดใน ~0.45 วิ หน้าตรงไปที่จุดชน
	local function charge(to: Vector2, top: number): boolean
		local from = pos
		local dist = (to - from).Magnitude
		local dir = (to - from).Unit
		face = dir
		local v, done = 0, 0
		while done < dist do
			local dt = RunService.Heartbeat:Wait()
			if caught then
				return false
			end
			v = math.min(top, v + top * 2.2 * dt)
			local step = math.min(dist - done, v * dt)
			done += step
			pos += dir * step
			stride += step
			put()
		end
		return true
	end
	-- inside = จุดในร้านหน้าผนังที่จะโดนชน (สูงระดับอก) · out = ทิศ 2D ทะลุผนังนั้นออกไปข้างนอก
	--   ถอยไปตั้งหลัก -> ขู่ต่ำ -> พุ่ง (client: ฝีเท้าหนักถี่ขึ้น) -> ชน: ผนังบุบค้างทั้งคืน ของในร้านร่วง -> เด้งถอย
	local function toRing(speed: number): boolean
		-- prowl เดินตามวงจากมุม ang: อยู่นอกวง (หลังชน/ตั้งหลัก) ต้องเดินกลับเข้าวงก่อน ไม่งั้นตัวกระตุกวาร์ป
		ang = angleNear(pos)
		return go(ringAt(ang), speed)
	end
	local function ram(inside: Vector3, out: Vector2, roar: boolean, hits: number?, rip: boolean?): boolean
		local out3 = Vector3.new(out.X, 0, out.Y)
		local hit = surfaceFrom(inside, out3 * 12)
		local wallP = if hit then hit.Position else inside + out3 * 8
		local contact = Vector2.new(wallP.X, wallP.Z) + out * (0.3 + NOSE) -- ปลายจมูกแตะผิวนอกสังกะสี
		local start = contact + out * 11
		if not toRing(12) or not prowl(angleNear(start), 14, false) or not go(start, 12) or not turn(-out, 0.35) then
			return false
		end
		fx:FireAllClients("sm_growl", Vector3.new(pos.X, 2.5 * SIZE, pos.Y), 1.2, 0.7)
		if not pause(0.9) then
			return false
		end
		noGuard = true
		local ok = charge(contact, 30)
		local n = hits or 1
		local function recoil(dist: number, dur: number)
			local from, back = pos, contact + out * dist
			local t0 = os.clock()
			while os.clock() - t0 < dur do
				RunService.Heartbeat:Wait()
				local k = (os.clock() - t0) / dur
				pos = from:Lerp(back, 1 - (1 - k) ^ 2)
				put()
			end
		end
		-- ชนรัว (ผู้ใช้ 2026-12-08 "ดุกว่านี้"): ถอยสั้นๆ แล้วกระแทกซ้ำ แรงขึ้นทุกครั้ง (client: ผนังยุบลึกขึ้น กล้องกระตุกแรงขึ้น)
		for i = 1, n do
			if not ok then
				break
			end
			if i > 1 then
				recoil(3.2, 0.3)
				ok = charge(contact, 22)
				if not ok then
					break
				end
			end
			fx:FireAllClients("sm_ram", wallP, -out3, i / n)
			if hit and not rip then
				ramDent(hit)
			end
			if i < n or not rip then
				recoil(1.6, 0.28)
			end
		end
		if ok and rip and hit then
			-- ครั้งสุดท้าย: งับขอบสังกะสีแล้วสะบัดหัวถอยกระชาก แผ่นทั้งแผ่นหลุดปลิวไปในความมืด
			if not pause(0.35) then
				noGuard = false
				return false
			end
			local inst = hit.Instance
			if inst:IsA("BasePart") then
				local chunkCF, chunkSize = ripPanel(inst)
				if chunkCF and chunkSize then
					fx:FireAllClients("sm_ripwall", inst, -out3, chunkCF, chunkSize)
				end
			end
			recoil(3.0, 0.3)
		end
		noGuard = false
		if not ok then
			return false
		end
		if roar then
			-- คำรามติดผนังจนหูอื้อ (client: เสียงทั้งเกมอื้อ จอเบลอ ไฟฉายดับ)
			if not pause(0.5) then
				return false
			end
			fx:FireAllClients("sm_deafen", wallP + out3 * 1.2, 2.6)
		end
		return true
	end

	local function act(): boolean
		-- ---------------- Warn: พี่ชายเดินออกมาจากเถียงนา -> หยุดจ้องร้านริมถนน -> กลายร่างกลางหมอกดำเป็นเสือสมิงคำรามข้ามถนน (ทิ้งรอยตีน)
		ctx.notice("Big_" .. kind .. "_Warn", Saming.Time.warn)
		fx:FireAllClients("sm_warn")
		if brother and brother.Parent then
			-- 1) พี่ชายเดินออกมาจากหน้าเถียงนาเข้ามาใกล้ถึงกลางถนนลูกรังหน้าร้าน (-16, -12) อยู่ในระยะเห็นชัด
			HumanNPC.SetMoving(brother, true)
			if not go(Vector2.new(-16, -12), 5.2) then
				return false
			end
			-- 2) หยุดนิ่งกลางถนนหน้าร้าน หันหน้าจ้องตรงมาที่ร้าน
			HumanNPC.SetMoving(brother, false)
			if not turn(SHOP - pos, 0.7) or not pause(1.5) then
				return false
			end
			-- 3) กลายร่างกลางหมอกดำ: ร่างพี่ชายสั่นกระตุกโน้มลงสี่ขาแล้วจางหาย -> เสือสมิงตัวใหญ่โผล่ออกจากหมอกพร้อมคำราม
			local gyT = h.groundAt(pos.X, pos.Y)
			local lookT = Vector3.new(face.X, 0, face.Y)
			local baseCF = CFrame.lookAt(Vector3.new(pos.X, gyT, pos.Y), Vector3.new(pos.X, gyT, pos.Y) + lookT)
			fx:FireAllClients("sm_transform", Vector3.new(pos.X, gyT + 2.5, pos.Y))
			local bParts: { { part: BasePart, t: number } } = {}
			for _, d in ipairs(brother:GetDescendants()) do
				if d:IsA("BasePart") and d.Transparency < 1 then
					table.insert(bParts, { part = d, t = d.Transparency })
				end
			end
			local tTr = os.clock()
			while os.clock() - tTr < 0.85 do
				RunService.Heartbeat:Wait()
				if caught then
					return false
				end
				local k = math.clamp((os.clock() - tTr) / 0.85, 0, 1)
				local jit = Vector3.new((math.random() - 0.5) * 0.25, 0, (math.random() - 0.5) * 0.25) * k
				-- โน้มตัวลงสี่ขาและจางเข้าหมอกดำ
				local crouchCF = (baseCF + jit + Vector3.new(0, -0.55 * k * k, 0)) * CFrame.Angles(-math.rad(65 * k * k), 0, math.rad((math.random() - 0.5) * 10 * k))
				brother:PivotTo(crouchCF)
				if k > 0.35 then
					local fk = (k - 0.35) / 0.65
					for _, bp in ipairs(bParts) do
						if bp.part.Parent then
							bp.part.Transparency = bp.t + (1 - bp.t) * fk
						end
					end
				end
			end
			brother:Destroy()
			brother = nil
			group:SetAttribute("Mode", "warn")
			put()
			fx:FireAllClients("sm_roar", Vector3.new(pos.X, 3, pos.Y), 0.95)
			-- เสือสมิงปรากฏตัวออกจากหมอกดำ
			local tRev = os.clock()
			while os.clock() - tRev < 0.55 do
				RunService.Heartbeat:Wait()
				if caught then
					return false
				end
				local k = math.clamp((os.clock() - tRev) / 0.55, 0, 1)
				for _, v in ipairs(tigerVis) do
					if v.part.Parent then
						v.part.Transparency = 1 - (1 - v.t) * k
						if k > 0.4 then
							v.part.CastShadow = v.shadow
						end
					end
				end
			end
			for _, v in ipairs(tigerVis) do
				if v.part.Parent then
					v.part.Transparency = v.t
					v.part.CastShadow = v.shadow
				end
			end
			printing = true
			lastPrint = pos
			-- ทิ้งรอยแรกตรงจุดที่กลายร่างทันที
			footprint(tracks, Vector3.new(pos.X, h.groundAt(pos.X, pos.Y), pos.Y), math.atan2(-face.X, -face.Y), true)
			if not pause(0.55) then
				return false
			end
			if not go(Vector2.new(-21.5, -2), 4.0) then
				return false
			end
		else
			if not go(Vector2.new(-30, -34), 4.6) then
				return false
			end
			if not turn(SHOP - pos, 1.0) or not pause(3.2) then
				return false
			end
			fx:FireAllClients("sm_roar", Vector3.new(pos.X, 3, pos.Y), 0.75) -- คำรามครั้งที่ 2 ใกล้ขึ้น
			if not go(Vector2.new(-24, -14), 3.2) or not pause(1.2) or not go(Vector2.new(-21.5, -2), 3.4) then
				return false
			end
		end
		ang = angleNear(pos)
		if not go(ringAt(ang), 3.6) then
			return false
		end

		-- ---------------- Danger: ตรวจกติกา (ปิดแผง + ดับไฟ) จนมันออกไปพ้นร้าน
		checking = true
		checkFrom = os.clock() + h.grace
		printing = false
		ctx.notice("Big_Danger", 10)
		local tD = os.clock()

		-- 1) ดุดัน (ผู้ใช้ 2026-12-08): วิ่งอ้อมเพิงเร็วจัด 3/4 รอบ (ซ้าย -> หลัง -> ขวา) ฝีเท้าหนักวนรอบตัวคนในร้าน แล้วหยุดกึก เงียบ
		group:SetAttribute("Mode", "rush")
		if not prowl(0, 30, false, -1) then
			return false
		end
		fx:FireAllClients("sm_hush", 2.2)
		if not pause(1.2) then
			return false
		end
		-- พุ่งชนผนังขวากลางร้าน -> คำรามจนหูอื้อ · เงียบ 3 วิ ไม่รู้มาทางไหน -> พุ่งชนผนังหลัง
		if not ram(Vector3.new(11, 6.5, 20), Vector2.new(1, 0), true) then
			return false
		end
		fx:FireAllClients("sm_hush", 3.0)
		if not pause(0.8) then
			return false
		end
		-- ผนังหลังค่อนไปทางซ้าย (ใกล้ผนังไม้ระแนงที่จะไปต่อ ไม่เสียเวลาเดินอ้อม)
		--   ชนรัว 3 ครั้ง ครั้งสุดท้ายงับแผ่นสังกะสีกระชากหลุดทั้งแผ่น (TinWallPanel x -6) เหลือช่องโล่งทั้งคืน
		if not ram(Vector3.new(-5, 6.5, 24), Vector2.new(0, 1), false, 3, true) then
			return false
		end
		if not pause(0.6) then
			return false
		end

		-- ไปผนังไม้ระแนงข้างสะพานไฟ (อ้อมหลังร้านไปฝั่งซ้าย)
		group:SetAttribute("Mode", "prowl")
		local approach = Vector2.new(-HALF_X - WALL_GAP, EYES_Z)
		if not toRing(12) or not prowl(angleNear(approach), 14, false, 1) or not go(approach, 6) then
			return false
		end

		-- 2) ยืนสองขาเอาหน้าแนบระแนง: คนในร้านเห็นตาเหลืองและเงาตัวเสือจริงลอดช่องไม้ (ผู้ใช้ 2026-12-07)
		--    เงียบ -> ดม -> ยืนขึ้นหน้าแนบระแนง (แสงจันทร์ส่องตัวมัน: client) -> หายใจ ระแนงป่องตาม -> ลงสี่ขา -> ผนังบุบ -> เล็บฉีกค้างทั้งคืน
		group:SetAttribute("Mode", "eyes")
		if not turn(Vector2.new(1, 0), 0.5) then
			return false
		end
		local wallX = -16.2
		for _, dz in ipairs({ 0, 0.15, -0.15, 0.3, -0.3 }) do
			local wh = surfaceFrom(Vector3.new(-11, EYES_Y, EYES_Z + dz), Vector3.new(-10, 0, 0))
			if wh then
				wallX = wh.Position.X
				break
			end
		end
		-- มุมยืนที่ตาสูงระดับสายตาคนในร้าน + ระยะยืนให้ปลายจมูกแนบผิวนอกระแนงพอดี
		-- คำนวณ 2 รอบ: พื้นตรงจุดยืนจริง (ใกล้ผนัง) ไม่ใช่จุดที่เดินมาถึง (ทดสอบรอบแรกตาต่ำไป 0.6)
		local rearAng = math.rad(30)
		local stand = approach
		for _ = 1, 2 do
			local gy = h.groundAt(stand.X, EYES_Z)
			local bestD = math.huge
			for deg = (if SIZE > 1 then 0 else 15), (if REAL then 85 else 75) do
				local a = math.rad(deg)
				local d = math.abs(gy + (rearCF(a) * EYE_LOCAL).Y - EYES_Y)
				if d < bestD then
					rearAng, bestD = a, d
				end
			end
			local tipFwd = -(rearCF(rearAng) * MUZZLE_TIP).Z
			stand = Vector2.new(wallX - (if REAL then 0.95 + (SIZE - 1) * 0.6 else 0.55) - tipFwd, EYES_Z)
		end
		local t0 = os.clock()
		fx:FireAllClients("sm_eyes", Vector3.new(wallX, EYES_Y, EYES_Z), Vector3.new(1, 0, 0))
		local function untilT(sec: number): boolean
			return pause(math.max(0, sec - (os.clock() - t0)))
		end
		if not untilT(1.4) then
			return false
		end
		-- ยืนขึ้น + ก้าวเข้าหาผนังพร้อมกัน (หัวพ้นผนังตลอดทาง)
		local from = pos
		local tr = os.clock()
		while true do
			RunService.Heartbeat:Wait()
			if caught then
				return false
			end
			local k = math.min(1, (os.clock() - tr) / 0.7)
			local e = k * k * (3 - 2 * k)
			rear = rearAng * e
			pos = from:Lerp(stand, e)
			put()
			if k >= 1 then
				break
			end
		end
		-- ดุดัน (ผู้ใช้ 2026-12-08): จ้องแล้วคำรามติดระแนงจนหูอื้อ -> ตะกุยรัวจนไม้แผ่นหนึ่งหักกระเด็นเข้าร้าน
		--   -> อุ้งเท้ายักษ์ยื่นเข้ามาทางช่องที่หัก ตะปบอากาศไปมา (client) · ท่อนไม้หักค้างทั้งคืน
		if not untilT(4.6) then
			return false
		end
		fx:FireAllClients("sm_deafen", Vector3.new(wallX - 1.2, EYES_Y, EYES_Z + EYE_LOCAL.X), 2.4)
		if not untilT(5.4) then
			return false
		end
		local PLANK_Y, PLANK_Z = 6.9, 16.2 -- ใต้ไม้คาด ข้างหัวมัน
		fx:FireAllClients("sm_frenzy", Vector3.new(wallX, PLANK_Y, PLANK_Z), Vector3.new(1, 0, 0))
		if not untilT(7.0) then
			return false
		end
		brokenPlank(wallX, PLANK_Y, PLANK_Z)
		fx:FireAllClients("sm_plank", Vector3.new(wallX, PLANK_Y, PLANK_Z), Vector3.new(1, 0, 0))
		if not untilT(7.2) then
			return false
		end
		fx:FireAllClients("sm_paw", Vector3.new(wallX, PLANK_Y, PLANK_Z), Vector3.new(1, 0, 0))
		if not untilT(9.2) then
			return false
		end
		-- ลงสี่ขา ถอยออกจากผนัง
		tr = os.clock()
		while true do
			RunService.Heartbeat:Wait()
			local k = math.min(1, (os.clock() - tr) / 0.3)
			rear = rearAng * (1 - k)
			pos = stand:Lerp(from, k)
			put()
			if k >= 1 then
				break
			end
		end
		rear = 0
		if caught or not untilT(9.6) then
			return false
		end
		-- ลงสี่ขาแล้วตะปบแผ่นสังกะสีบิดข้างระแนง (ข้างสะพานไฟ z ~19.8 พ้นขอบโปสเตอร์กระสือ) ฉีกเป็นรอยเล็บ
		local tearAt = tearWall(7.0, 19.8) or Vector3.new(wallX, 7.0, 19.8)
		fx:FireAllClients("sm_tear", tearAt)
		if not pause(2.0) then
			return false
		end

		-- 3) ขึ้นหลังคา: กระโดดขึ้นจากผนังหลัง เดินมากลางร้าน หยุดดมลงมาจากเพดาน แล้วกระโดดลงทางหลัง
		group:SetAttribute("Mode", "roof")
		if not prowl(angleNear(Vector2.new(-6, BACK_Z + 6)), 12, false, -1) then
			return false
		end
		fx:FireAllClients("sm_jump", Vector3.new(pos.X, 1, pos.Y))
		jump(Vector2.new(-6, BACK_Z - 3), true, 0.6)
		if caught then
			return false
		end
		fx:FireAllClients("sm_land", Vector3.new(pos.X, ROOF_Y, pos.Y), 0.85)
		if not pause(0.5) then
			return false
		end
		local center = Vector2.new(0, 17.5)
		local dur = (center - pos).Magnitude / 4.5
		fx:FireAllClients("sm_roof", Vector3.new(pos.X, ROOF_Y, pos.Y), Vector3.new(center.X, ROOF_Y, center.Y), dur)
		if not go(center, 4.5) then
			return false
		end
		fx:FireAllClients("sm_ceiling", Vector3.new(center.X, ROOF_Y, center.Y))
		if not pause(1.4) then
			return false
		end
		-- เล็บแทงทะลุสังกะสีลงมาเหนือหัว ลากเป็นทาง แล้วดึงกลับ -> รูเล็บ + ลำแสงจันทร์ค้างไว้ทั้งคืน
		local ceil = surfaceFrom(Vector3.new(center.X, 6, center.Y), Vector3.new(0, 10, 0))
		local ceilY = if ceil then ceil.Position.Y else 11.7
		local clawDir = Vector3.new(-0.55, 0, 0.83).Unit
		local clawFrom = Vector3.new(center.X, ceilY, center.Y) - clawDir * (1.3 * CLAW)
		fx:FireAllClients("sm_claws", clawFrom, clawDir, 2.6 * CLAW, ceilY)
		if not pause(2.3) then
			return false
		end
		tearRoof(clawFrom, clawDir, 2.6 * CLAW, ceilY)
		if not pause(0.4) then
			return false
		end
		-- ดุกว่านี้ (ผู้ใช้ 2026-12-08): กระทืบจนหลังคายุบ ขาหน้าทะลุลงมาถึงไหล่ ตะปบกวาดเหนือหัวคนในร้าน (client)
		--   แล้วดึงกลับ ทิ้งรูโหว่ + แผ่นสังกะสีฉีกห้อยค้างทั้งคืน · จุดทะลุ = ใต้อกด้านหน้า (ห่างหลอดไฟกลางร้าน)
		local legAt2 = pos + face * (NOSE * 0.55)
		local legCeil = surfaceFrom(Vector3.new(legAt2.X, 6, legAt2.Y), Vector3.new(0, 10, 0))
		local legY = if legCeil then legCeil.Position.Y else ceilY
		local legAt = Vector3.new(legAt2.X, legY, legAt2.Y)
		fx:FireAllClients("sm_stomp", Vector3.new(legAt.X, ROOF_Y, legAt.Z))
		if not pause(0.9) then
			return false
		end
		fx:FireAllClients("sm_legin", legAt)
		task.delay(0.2, function()
			roofBreach(legAt, legY)
		end)
		if not pause(2.7) then
			return false
		end
		local edge = Vector2.new(0, BACK_Z - 3.5)
		dur = (edge - pos).Magnitude / 4.5
		fx:FireAllClients("sm_roof", Vector3.new(pos.X, ROOF_Y, pos.Y), Vector3.new(edge.X, ROOF_Y, edge.Y), dur)
		if not go(edge, 4.5) then
			return false
		end
		jump(Vector2.new(0, BACK_Z + WALL_GAP + 3), false, 0.5)
		if caught then
			return false
		end
		fx:FireAllClients("sm_land", Vector3.new(pos.X, 12, BACK_Z), 0.6)

		-- 4) ผนังหลัง (ไม่มีประตู): เสียงพี่ชายเรียกชื่อแต่ละคน ชวนขึ้นรถ ทั้งที่ยังกลางดึก -> คำรามต่ำทันทีที่เสียงจบ
		group:SetAttribute("Mode", "mimic")
		if not go(MIMIC_AT, 2.5) or not turn(Vector2.new(0, -1), 0.6) then
			return false
		end
		fx:FireAllClients("sm_hush", 3.0)
		if not pause(1.6) then
			return false
		end
		local voice = Instance.new("Part")
		voice.Name = "MimicVoice"
		voice.Anchored = true
		voice.CanCollide = false
		voice.CanQuery = false
		voice.CanTouch = false
		voice.Transparency = 1
		voice.Size = Vector3.new(0.2, 0.2, 0.2)
		voice.Position = Vector3.new(0, 4.2, BACK_Z + 0.9)
		voice.Parent = group
		if speech then
			for _, p in ipairs(Players:GetPlayers()) do
				speech:FireClient(p, "Saming_Mimic", voice, { name = "Name_Brother", voice = "M", mimic = 0.9 }, { name = p.DisplayName })
			end
		end
		-- เสียงพี่ชายพูดไปครึ่งประโยคแล้วยานต่ำลง แตกเป็นเสียงคำราม (client/SamingFX morph)
		if not pause(2.1) then
			return false
		end
		fx:FireAllClients("sm_morph", voice.Position)
		if not pause(1.7) then
			return false
		end
		if speech then
			speech:FireAllClients(nil)
		end
		if not pause(1.0) then
			return false
		end

		-- 5) จุดพีค: เงียบสนิทระหว่างมันวิ่งอ้อมฝั่งขวาไปหน้าร้าน -> คำรามเต็มเสียงที่แผง แผงกระแทก/ยกนิดหนึ่ง อุ้งเท้าลอดใต้แผง
		group:SetAttribute("Mode", "stalk")
		fx:FireAllClients("sm_hush", 7)
		-- หน้าเสือชิดแผงจริง (z ~8.2): ตอนกระชากแผงขึ้น เห็นหน้า/ตามันลอดช่องใต้แผง (ผู้ใช้ 2026-12-07 อยากเห็นตัวเสือชัดๆ)
		guardFront = doorPos.Z - 0.15
		--   ก้มหัวต่ำ (มุมติดลบ) ให้ตาอยู่ในช่องใต้แผงตอนแผงถูกกระชากขึ้นสูงสุด (client ยก 2.7): ตาสูงขอบล่างแผง + 2.0
		local doorBottom = doorPos.Y - (if door then door.Size.Y / 2 else 4.75)
		local gyF = h.groundAt(doorPos.X, doorPos.Z - 3)
		local crouch, bestC = 0, math.huge
		-- ตัวจริง: ก้มทั้งตัวได้นิดเดียว (หมุนรอบเท้าหลัง ขาหน้าจะจมพื้น) ที่เหลือ client ก้มหัวด้วยกระดูกคอ
		for deg = (if REAL then -8 else -35), 0 do
			local a = math.rad(deg)
			local d = math.abs(gyF + (rearCF(a) * EYE_LOCAL).Y - (doorBottom + 2.0))
			if d < bestC then
				crouch, bestC = a, d
			end
		end
		local tipC = -(rearCF(crouch) * MUZZLE_TIP).Z
		local front = Vector2.new(doorPos.X, doorPos.Z - 0.55 - math.max(NOSE, tipC)) -- ปลายจมูกห่างแผง ~0.55
		if not prowl(angleNear(front), 20, false, -1) or not go(front, 6) or not turn(Vector2.new(0, 1), 0.3) then
			return false
		end
		-- ก้มหัวลงต่ำจ่อแผง
		local tc = os.clock()
		while true do
			RunService.Heartbeat:Wait()
			local k = math.min(1, (os.clock() - tc) / 0.35)
			rear = crouch * k
			put()
			if k >= 1 then
				break
			end
		end
		group:SetAttribute("Mode", "assault")
		fx:FireAllClients("sm_assault", doorPos) -- ทุบรัว + กระชากแผง 3 ครั้ง + ค้างช่องใต้แผง ~6 วิ (client/SamingFX assault)
		-- จุดพีค (ผู้ใช้ 2026-12-08 "ดุดันไปเลย"): กระชากครั้งสุดท้าย (client ~3.9 วิ แผงยก 2.7 ค้าง ~1.9 วิ)
		--   มันหมอบต่ำมุดหัวลอดใต้แผงเข้ามาในร้าน คำรามใส่ระยะประชิด แล้วโดนแผงกระแทกปิดไล่หัวออกไป
		--   ตัวใหญ่ (SIZE 2) ยืนปกติตาสูงเกินช่องใต้แผง: ก้มทั้งตัวรอบเท้าหลัง (อกจมดิน มองไม่เห็นจากในร้าน) client เงยคอชดเชย
		-- ตาสูงจากพื้นในร้าน ~0.95 (หัวไม่จมพื้น: ทดสอบรอบแรกเล็งขอบล่างแผง+1.7 จมูกต่ำกว่าพื้นร้าน 0.5) แต่ไม่เกินช่องใต้แผงตอนยกสุด
		local floorHit = Workspace:Raycast(Vector3.new(doorPos.X, 6, doorPos.Z + 1.5), Vector3.new(0, -8, 0))
		local floorIn = if floorHit then floorHit.Position.Y else doorBottom + 1.3
		local eyeTarget = math.min(floorIn + 0.95, doorBottom + 2.4)
		local deep, bestD = crouch, math.huge
		for deg = -40, 0 do
			local a = math.rad(deg)
			local d = math.abs(gyF + (rearCF(a) * EYE_LOCAL).Y - eyeTarget)
			if d < bestD then
				deep, bestD = a, d
			end
		end
		local eyeFwd = -(rearCF(deep) * EYE_LOCAL).Z
		local inPos = Vector2.new(pos.X, doorPos.Z + 0.9 - eyeFwd) -- ตาเลยแนวแผงเข้ามาในร้าน ~0.9
		local outPos = pos
		local ta = os.clock()
		local function untilA(sec: number): boolean
			return pause(math.max(0, sec - (os.clock() - ta)))
		end
		if not untilA(3.85) then
			return false
		end
		local function move(toPos: Vector2, toRear: number, dur: number)
			local p0, r0 = pos, rear
			local t0 = os.clock()
			while true do
				RunService.Heartbeat:Wait()
				local k = math.min(1, (os.clock() - t0) / dur)
				local e = 1 - (1 - k) ^ 3
				pos = p0:Lerp(toPos, e)
				rear = r0 + (toRear - r0) * e
				put()
				if k >= 1 then
					return
				end
			end
		end
		move(inPos, deep, 0.3)
		if caught then
			return false
		end
		fx:FireAllClients("sm_headin", Vector3.new(pos.X, eyeTarget, doorPos.Z + 0.9))
		if not untilA(5.25) then
			return false
		end
		-- ศาลพระภูมิคุ้มครอง: เสียงระฆัง + บทสวดแผ่ว + แสงสีทองสาดลอดระแนง/ใต้แผงไล่เสือสมิงถอย
		local shrinePos = Vector3.new(-39.7, 7.6, 12.4)
		do
			local shrine = Workspace:FindFirstChild("SpiritHouse")
			if shrine then
				if shrine:IsA("Model") then
					shrinePos = shrine:GetPivot().Position
				else
					local sum, n = Vector3.zero, 0
					for _, d in ipairs(shrine:GetDescendants()) do
						if d:IsA("BasePart") then
							sum += d.Position
							n += 1
						end
					end
					if n > 0 then
						shrinePos = sum / n
					end
				end
			end
		end
		fx:FireAllClients("sm_shrine", shrinePos, Vector3.new(pos.X, eyeTarget, doorPos.Z + 0.4))
		if not untilA(5.55) then
			return false
		end
		move(outPos, crouch, 0.22)
		-- แผงกระแทกปิดใส่หัวมัน: ขอบล่างแผงยุบ + รูเล็บทะลุแผง ค้างทั้งคืน (ขยับไปกับแผง)
		if door then
			batterShutter(door, pos.X)
		end
		if not untilA(6.85) then
			return false
		end
		rear = 0
		print(("🐅 เสือสมิง: ช่วงหลบยาว %.1f วิ"):format(os.clock() - tD))

		-- ---------------- Leave: ถอยออกข้ามถนน กลับลงนา (ครางต่ำค่อยๆ ห่าง + ทิ้งรอยตีนเสือขากลับ) · client: หมาเห่ากลับมา = รอดแล้ว
		group:SetAttribute("Mode", "leave")
		printing = true
		lastPrint = pos
		fx:FireAllClients("sm_leave", Vector3.new(pos.X, 2.5, pos.Y))
		if not go(Vector2.new(pos.X - 6, -14), 4.5) then
			return false
		end
		checking = false
		return go(Vector2.new(-46, -70), 6)
	end

	-- ---------------------------------------------------------------- จับได้ (เส้นทางตาย: ฉากจบที่ 5 "เสียงเรียกจากพงไพร")
	--   ไม่มีแบบตื่นขึ้นมาอีกแล้ว: ปิดแผง/ดับไฟไม่ทัน = เสือเข้าร้าน ตายทั้งห้อง ได้ฉากจบที่ 5 พร้อมกัน
	--   1) ตะปบครั้งเดียว จอสะบัด แล้วเงียบกริบทันที (effect หูอื้อใน client/SamingFX)
	--   2) ลากออกไปในทุ่ง กล้องต่ำติดพื้น เห็นไฟร้านไกลออกไปเรื่อยๆ
	--   3) หน้าเสือจั้มสแก (JumpscareController แบบเดียวกับผีอื่น)
	--   4) ตัดดำ คำรามต่ำครั้งเดียว แล้วเงียบ -> ส่งต่อคัทซีนเช้า + การ์ดฉากจบที่ 5 (ไม่มีเลือด/แผล/กัดบนจอ)
	local function catchAndDrag()
		local victims: { any } = {}
		for _, p in ipairs(Players:GetPlayers()) do
			local c = p.Character
			local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
			local hum = c and c:FindFirstChildOfClass("Humanoid")
			if root and hum and hum.Health > 0 then
				table.insert(victims, { p = p, root = root, hum = hum, char = c })
			end
		end
		rear = 0
		lift = 0
		local doorZ = doorPos.Z
		local front = Vector2.new(doorPos.X, doorZ - (1.9 + (SIZE - 1) * 1.5) - NOSE)
		guardFront = doorZ - 0.15
		-- แผงปิดอยู่ (เช่น ลืมดับไฟอย่างเดียว): เสือกระชากแผงเปิดค้างพร้อมทิ้งรอยข่วนไว้ให้เห็นตอนเช้า
		if h.shutterClosed() and ctx.openShutter then
			fx:FireAllClients("sm_rip", doorPos)
			ctx.openShutter()
		end
		if door then
			batterShutter(door, doorPos.X)
		end
		-- 0.0-0.55 เสือพุ่งเข้าหน้าร้าน
		local from = pos
		local t0 = os.clock()
		local hitFired = false
		while os.clock() - t0 < 0.55 do
			RunService.Heartbeat:Wait()
			local el = os.clock() - t0
			local k = math.min(1, el / 0.55)
			pos = from:Lerp(front, k * k * (3 - 2 * k))
			face = Vector2.new(0, 1)
			put()
			if not hitFired and el >= 0.38 then
				hitFired = true
				-- 1) ตะปบครั้งเดียว จอสะบัด แล้วเงียบกริบทันที
				fx:FireAllClients("sm_lethal_hit", doorPos)
			end
		end
		if not hitFired then
			fx:FireAllClients("sm_lethal_hit", doorPos)
		end
		-- ล้มลงพื้น (ทุกคนในห้อง)
		local prayer = script.Parent:FindFirstChild("Prayer")
		local floorParams = RaycastParams.new()
		floorParams.FilterType = Enum.RaycastFilterType.Exclude
		local ignore: { Instance } = { group }
		for _, v in ipairs(victims) do
			table.insert(ignore, v.char)
		end
		floorParams.FilterDescendantsInstances = ignore
		local function floorY(x: number, z: number, fromY: number): number
			local hit = Workspace:Raycast(Vector3.new(x, fromY, z), Vector3.new(0, -18, 0), floorParams)
			return if hit then hit.Position.Y else h.groundAt(x, z)
		end
		for _, v in ipairs(victims) do
			if prayer and prayer:IsA("ModuleScript") then
				pcall(function()
					(require(prayer) :: any).Stop(v.p)
				end)
			end
			v.hum:UnequipTools()
			v.hum.WalkSpeed = 0
			v.hum.JumpPower = 0
			v.hum.JumpHeight = 0
			v.hum.AutoRotate = false
			v.root.Anchored = true
			local p = v.root.Position
			v.lie = function(x: number, z: number, y: number): CFrame
				-- คว่ำหน้า หัวชี้ไปทางที่ถูกลาก (ออกสู่ทุ่ง -Z)
				return CFrame.new(x, y + 0.55, z) * CFrame.lookAt(Vector3.zero, Vector3.new(0, 0, -1)) * CFrame.Angles(math.rad(-85), 0, 0)
			end
			v.y0 = floorY(p.X, p.Z, p.Y + 2)
			TweenService:Create(v.root, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = v.lie(p.X, p.Z, v.y0) }):Play()
		end
		-- ค้างจังหวะเงียบกริบหลังโดนตะปบก่อนเริ่มลากออกทุ่ง
		task.wait(1.05)

		-- 2) ลากออกไปในทุ่ง กล้องต่ำติดพื้น เห็นไฟร้านไกลออกไปเรื่อยๆ
		local fieldTarget = Vector2.new(-14, -30)
		for i, v in ipairs(victims) do
			local s = Vector2.new(v.root.Position.X, v.root.Position.Z)
			local spread = (i - (#victims + 1) / 2) * 1.8
			local w1 = Vector2.new(math.clamp(doorPos.X + spread, -10, 10), doorZ + 0.8)
			local w2 = Vector2.new(doorPos.X - 5 + spread, doorZ - 14)
			local w3 = Vector2.new(fieldTarget.X + spread, fieldTarget.Y)
			local pts = { s, w1, w2, w3 }
			local ys = {
				v.y0,
				floorY(w1.X, w1.Y, v.y0 + 3),
				floorY(w2.X, w2.Y, v.y0 + 6),
				h.groundAt(w3.X, w3.Y),
			}
			local lens = { (w1 - s).Magnitude, (w2 - w1).Magnitude, (w3 - w2).Magnitude }
			v.pts = pts
			v.ys = ys
			v.lens = lens
			v.totalLen = lens[1] + lens[2] + lens[3]
			fx:FireClient(v.p, "sm_lethal_drag", doorPos, Vector3.new(w3.X, ys[4], w3.Y))
		end
		printing = true
		lastPrint = pos
		local DRAG = 4.4
		local TUGS = 5
		local tigerStart = pos
		local tigerEnd = Vector2.new(fieldTarget.X - 1.5, fieldTarget.Y - 4.5)
		local td = os.clock()
		while os.clock() - td < DRAG do
			RunService.Heartbeat:Wait()
			local el = os.clock() - td
			local segDur = DRAG / TUGS
			local tug = math.min(TUGS - 1, math.floor(el / segDur))
			local local01 = math.clamp((el - tug * segDur) / (segDur * 0.62), 0, 1)
			local u = (tug + (1 - (1 - local01) ^ 3)) / TUGS
			for _, v in ipairs(victims) do
				if v.root.Parent and v.pts then
					local rem = u * v.totalLen
					local idx = 1
					while idx < 3 and rem > v.lens[idx] do
						rem -= v.lens[idx]
						idx += 1
					end
					local segLen = math.max(v.lens[idx], 1e-3)
					local k = math.clamp(rem / segLen, 0, 1)
					local q = v.pts[idx]:Lerp(v.pts[idx + 1], k)
					local y = v.ys[idx] + (v.ys[idx + 1] - v.ys[idx]) * k
					v.root.CFrame = v.lie(q.X, q.Y, y)
				end
			end
			pos = tigerStart:Lerp(tigerEnd, u)
			face = (Vector2.new(doorPos.X, doorZ) - pos).Unit
			stride += 0.14
			put()
		end

		-- 3) หน้าเสือจั้มสแก (JumpscareController: ~1.73 วิ รวมจางออก)
		fx:FireAllClients("sm_lethal_eyes", Vector3.new(fieldTarget.X, h.groundAt(fieldTarget.X, fieldTarget.Y), fieldTarget.Y))
		task.wait(1.85)

		-- 4) ตัดดำ คำรามต่ำครั้งเดียว แล้วเงียบ (ไม่มีฟื้น ส่งต่อไปคัทซีนเช้า + ฉากจบที่ 5)
		fx:FireAllClients("sm_lethal_black")
		task.wait(2.5)
	end

	local ok = act()
	over = true
	if not ok then
		group:SetAttribute("Mode", "angry")
		if speech then
			speech:FireAllClients(nil)
		end
		catchAndDrag()
		group:Destroy()
		return { ok = false, faults = faults, team = team, group = group, lethal = true, ending = "Ending_Beast" }
	else
		h.fade(group, 1, 1.5)
		task.wait(1.6)
		group:Destroy()
	end
	return { ok = ok, faults = faults, team = team, group = group }
end

return Saming
