--!strict
-- PhiPhongAnim.client.luau — ท่าทางผีโพง (โมเดลมีกระดูกจาก tools/blender/phiphong_rig.py) คำนวณสดทุกเฟรม ไม่ใช้ Animation asset
--   server/PhiPhong บอกสถานะผ่าน attribute PPState บนตัวโมเดล:
--     crawl   คลานสี่ขาแบบสลับทแยง (มือซ้ายไปพร้อมเข่าขวา) ความถี่ก้าวตามความเร็วที่ตัวเลื่อนจริง หัวกวาดมองหาของกิน
--     sniff   ก้มหน้าจ่อน้ำ สูดดมเป็นพักๆ มือคุ้ยน้ำ
--     alert   ชะงักยันตัวขึ้นนั่งคุกเข่า หันหน้าจ้องกล้องเครื่องนี้ ตัวสั่นขู่
--     charge  พุ่งตะกุยสี่ขาเร็วๆ หัวยื่นไปหน้า
--     punish  เหมือน alert แต่สั่นแรงกว่า · flee = คลานต่อขณะจมหาย
--   ท่าหลักวัดจากการลองจัดท่าใน Studio (2026-12-15): มุมเขียนในกรอบตัวผี (X = ขวา, Y = ขึ้น, หน้าหัน -Z)
--     แล้วแปลงเป็น Bone.Transform = R⁻¹ · Q · R (R = ทิศพักของกระดูกเทียบจุดหมุนโมเดล) แบบเดียวกับ KongkoiAnim
--     เครื่องหมาย: กระดูกชี้ลง +X = แกว่งไปหน้า · กระดูกชี้ขึ้น -X = โน้มไปหน้า · แขน/ขา Y,Z คูณฝั่ง (กางออก = +Z)
--   "_shift" = ระยะเลื่อนสะโพก (studs ของตัวสูง 5.2 ตอนยืน คูณสเกลจริงตอนใช้)
--   จุดเรืองที่จมูกสร้างบนเครื่องนี้ ติดกับกระดูก nose_glow (แสง PointLight "NoseGlow" อยู่ใต้กระดูกเดียวกันจาก server)
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CULL = 170
local NOSE_COLOR = Color3.fromRGB(145, 255, 115)
local NOSE_SIZE = 0.16 -- studs ที่ตัวสูง 5.2

type Pose = { [string]: { number } }

local function copyPose(p: Pose): Pose
	local out: Pose = {}
	for n, v in pairs(p) do
		out[n] = { v[1], v[2], v[3] }
	end
	return out
end
local function add(p: Pose, n: string, x: number, y: number, z: number)
	local v = p[n]
	if v then
		v[1] += x
		v[2] += y
		v[3] += z
	else
		p[n] = { x, y, z }
	end
end
local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end
local function approach(cur: number, goal: number, rate: number, dt: number): number
	return cur + (goal - cur) * (1 - math.exp(-rate * dt))
end

local LEGS: Pose = {
	["thigh.L"] = { 80, 0, 0 },
	["thigh.R"] = { 80, 0, 0 },
	["shin.L"] = { -90, 0, 0 },
	["shin.R"] = { -90, 0, 0 },
	["foot.L"] = { -40, 0, 0 },
	["foot.R"] = { -40, 0, 0 },
}
local function withLegs(p: Pose): Pose
	local out = copyPose(LEGS)
	for n, v in pairs(p) do
		out[n] = { v[1], v[2], v[3] }
	end
	return out
end

-- คลานสี่ขา: ลำตัวขนานพื้น เข่ากับมือแตะพื้น เงยหน้ามองทาง
local CRAWL: Pose = withLegs({
	_shift = { 0, -1.2, 0.6 },
	hips = { -80, 0, 0 },
	spine = { -4, 0, 0 },
	chest = { -2, 0, 0 },
	neck = { 50, 0, 0 },
	head = { 32, 0, 0 },
	["upper_arm.L"] = { 118, 0, -14 },
	["upper_arm.R"] = { 118, 0, -14 },
	["forearm.L"] = { -10, 0, 0 },
	["forearm.R"] = { -10, 0, 0 },
	["hand.L"] = { 60, 0, 0 },
	["hand.R"] = { 60, 0, 0 },
})
-- ดม: ก้มหน้าจ่อน้ำ ศอกพับให้อกต่ำลง
local SNIFF: Pose = withLegs({
	_shift = { 0, -1.35, 0.6 },
	hips = { -84, 0, 0 },
	spine = { -6, 0, 0 },
	chest = { -4, 0, 0 },
	neck = { -2, 0, 0 },
	head = { -6, 0, 0 },
	["upper_arm.L"] = { 104, 0, -10 },
	["upper_arm.R"] = { 104, 0, -10 },
	["forearm.L"] = { -48, 0, 0 },
	["forearm.R"] = { -48, 0, 0 },
	["hand.L"] = { 70, 0, 0 },
	["hand.R"] = { 70, 0, 0 },
})
-- ชะงัก: ยันตัวขึ้นนั่งคุกเข่า มือกางเป็นกรงเล็บ
local ALERT: Pose = withLegs({
	_shift = { 0, -0.95, 0.5 },
	hips = { -48, 0, 0 },
	spine = { 8, 0, 0 },
	chest = { 10, 0, 0 },
	neck = { 26, 0, 0 },
	head = { 18, 0, 0 },
	["upper_arm.L"] = { 72, 0, -6 },
	["upper_arm.R"] = { 72, 0, -6 },
	["forearm.L"] = { -26, 0, 0 },
	["forearm.R"] = { -26, 0, 0 },
	["hand.L"] = { 40, 0, 0 },
	["hand.R"] = { 40, 0, 0 },
	["thigh.L"] = { 58, 0, 4 },
	["thigh.R"] = { 58, 0, 4 },
	["shin.L"] = { -100, 0, 0 },
	["shin.R"] = { -100, 0, 0 },
})
-- พุ่งชาร์จ: ตัวต่ำ หัวยื่นไปหน้า
local CHARGE: Pose = copyPose(CRAWL)
CHARGE._shift = { 0, -1.3, 0.7 }
CHARGE.hips = { -86, 0, 0 }
CHARGE.spine = { -6, 0, 0 }
CHARGE.chest = { -4, 0, 0 }
CHARGE.neck = { 58, 0, 0 }
CHARGE.head = { 36, 0, 0 }

local BASE: { [string]: Pose } = {
	crawl = CRAWL,
	flee = CRAWL,
	sniff = SNIFF,
	alert = ALERT,
	punish = ALERT,
	charge = CHARGE,
}

type Rig = {
	bones: { [string]: Bone },
	rest: { [string]: CFrame },
	side: { [string]: number },
	k: number, -- สเกลจริง / ตัวสูง 5.2
	mesh: BasePart?,
	nose: BasePart?,
	noseBone: Bone?,
	seed: number,
	cur: Pose,
	phase: number,
	gait: number, -- 0..1 น้ำหนักท่าก้าว (ตามความเร็วจริง)
	lastPos: Vector3,
	speed: number,
	yaw: number,
	pitch: number,
}

local rigs: { [Model]: Rig } = {}

local function setup(m: Model): Rig?
	local bones: { [string]: Bone } = {}
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("Bone") and not bones[d.Name] then
			bones[d.Name] = d
		end
	end
	if not (bones.hips and bones["thigh.L"]) then
		return nil -- ร่างชั่วคราวจาก Part: server ขยับทั้งตัวเอง
	end
	local piv = m:GetPivot()
	local rest: { [string]: CFrame } = {}
	local side: { [string]: number } = {}
	for n, b in pairs(bones) do
		local w = b.WorldCFrame
		rest[n] = (piv.Rotation:Inverse() * w).Rotation
		side[n] = if piv:PointToObjectSpace(w.Position).X >= 0 then 1 else -1
	end
	local hipsY = piv:PointToObjectSpace(bones.hips.WorldPosition).Y
	local k = if hipsY > 0.05 then hipsY / 2.22 else 1
	local mesh: BasePart? = nil
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("MeshPart") and (not mesh or d.Size.Magnitude > (mesh :: BasePart).Size.Magnitude) then
			mesh = d
		end
	end
	local nose: BasePart? = nil
	local noseBone = bones.nose_glow
	if noseBone then
		local p = Instance.new("Part")
		p.Name = "PhiPhongNoseLocal"
		p.Shape = Enum.PartType.Ball
		p.Size = Vector3.one * NOSE_SIZE * k
		p.Material = Enum.Material.Neon
		p.Color = NOSE_COLOR
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Transparency = 1
		p:SetAttribute("PhiPhongNose", true) -- client/PhiPhongWatch ใช้เป็นจุดเช็กลำแสง
		p.Parent = m
		nose = p
	end
	local r: Rig = {
		bones = bones,
		rest = rest,
		side = side,
		k = k,
		mesh = mesh,
		nose = nose,
		noseBone = noseBone,
		seed = math.random() * 200,
		cur = copyPose(CRAWL),
		phase = math.random() * math.pi * 2,
		gait = 0,
		lastPos = piv.Position,
		speed = 0,
		yaw = 0,
		pitch = 0,
	}
	rigs[m] = r
	return r
end

local MIRROR = { "arm", "hand", "shoulder", "thigh", "shin", "foot" }
local function mirrored(n: string): boolean
	for _, s in ipairs(MIRROR) do
		if string.find(n, s, 1, true) then
			return true
		end
	end
	return false
end

local function apply(r: Rig, pose: Pose)
	for n, b in pairs(r.bones) do
		local R = r.rest[n]
		local v = pose[n]
		if v and R then
			local y, z = v[2], v[3]
			if mirrored(n) then
				y *= r.side[n]
				z *= r.side[n]
			end
			local q = CFrame.Angles(math.rad(v[1]), math.rad(y), math.rad(z))
			if n == "hips" then
				local s = pose._shift
				if s then
					q = CFrame.new(s[1] * r.k, s[2] * r.k, s[3] * r.k) * q
				end
			end
			b.Transform = R:Inverse() * q * R
		elseif n ~= "nose_glow" then
			b.Transform = CFrame.identity
		end
	end
end

-- ท่าก้าวคลาน (บวกเพิ่มบนท่าหลัก) · amp = องศาแกว่ง
local function addGait(p: Pose, phase: number, amp: number, w: number)
	if w <= 0.001 then
		return
	end
	local a = amp * w
	for _, s in ipairs({ "L", "R" }) do
		-- สลับทแยง: แขนซ้ายพร้อมขาขวา
		local armPh = phase + (if s == "L" then 0 else math.pi)
		local legPh = armPh + math.pi
		local armLift = math.max(0, math.cos(armPh)) -- ช่วงยกมือเหวี่ยงไปหน้า
		local legLift = math.max(0, math.cos(legPh))
		add(p, "upper_arm." .. s, a * math.sin(armPh), 0, 0)
		add(p, "forearm." .. s, -a * 1.4 * armLift, 0, 0)
		add(p, "hand." .. s, a * 1.2 * armLift, 0, 0)
		add(p, "thigh." .. s, a * 0.75 * math.sin(legPh), 0, 0)
		add(p, "shin." .. s, -a * 1.1 * legLift, 0, 0)
	end
	-- ลำตัวโยกตามมือที่รับน้ำหนัก สะโพกยกยุบ 2 ครั้งต่อรอบ
	add(p, "hips", 0, 5 * w * math.sin(phase), 4 * w * math.sin(phase))
	add(p, "spine", 0, -3 * w * math.sin(phase), -2 * w * math.sin(phase))
	add(p, "chest", 0, -3 * w * math.sin(phase), -2 * w * math.sin(phase))
	add(p, "_shift", 0, 0.05 * w * math.cos(phase * 2), 0)
	-- หัวทรงตัวสวนกับลำตัว
	add(p, "neck", -2 * w * math.cos(phase * 2), -2 * w * math.sin(phase), 0)
end

RunService.PreSimulation:Connect(function(dt)
	if dt <= 0 then
		return
	end
	local cam = Workspace.CurrentCamera
	local camPos = if cam then cam.CFrame.Position else Vector3.zero
	local t = os.clock()
	for _, inst in ipairs(CollectionService:GetTagged("PhiPhong")) do
		-- เฉพาะตัวในฉาก: ร่างที่จอหลอกโคลนไป (ViewportFrame) ติด tag มาด้วย ห้ามขยับซ้ำ/สร้างจุดเรืองซ้ำ
		if inst:IsA("Model") and inst:IsDescendantOf(Workspace) and not rigs[inst] then
			setup(inst)
		end
	end
	for m, r in pairs(rigs) do
		if not m:IsDescendantOf(Workspace) then
			if r.nose then
				r.nose:Destroy()
			end
			rigs[m] = nil
			continue
		end
		local piv = m:GetPivot()
		-- ความเร็วจริงจากการเลื่อนของตัว (ใช้กำหนดจังหวะก้าว)
		local moved = Vector3.new(piv.X - r.lastPos.X, 0, piv.Z - r.lastPos.Z).Magnitude
		r.lastPos = piv.Position
		local v = math.min(moved / dt, 40)
		r.speed = approach(r.speed, v, 10, dt)
		local dist = (piv.Position - camPos).Magnitude
		if dist > CULL then
			continue
		end

		local state = (m:GetAttribute("PPState") :: string?) or "crawl"
		local target = BASE[state] or CRAWL
		local rate = if state == "alert" or state == "punish" then 10 elseif state == "charge" then 9 else 5
		for n, goal in pairs(target) do
			local c = r.cur[n]
			if not c then
				c = { 0, 0, 0 }
				r.cur[n] = c
			end
			c[1] = approach(c[1], goal[1], rate, dt)
			c[2] = approach(c[2], goal[2], rate, dt)
			c[3] = approach(c[3], goal[3], rate, dt)
		end
		local pose = copyPose(r.cur)

		-- ก้าว: ความยาวก้าว ~1.3 studs ที่ตัวสูง 5.2 · เร็วมาก (ชาร์จ) = ตะกุยถี่ขึ้นและแกว่งกว้างขึ้น แต่ไม่เกิน 4.5 รอบ/วิ
		local fast = math.clamp((r.speed - 3) / 15, 0, 1)
		local stride = 1.3 * r.k * (1 + fast)
		local freq = math.min(r.speed / stride, 4.5)
		r.phase = (r.phase + dt * freq * math.pi * 2) % (math.pi * 2)
		local gaitGoal = if state == "alert" or state == "punish" then 0 else math.clamp(r.speed / 0.8, 0, 1)
		r.gait = approach(r.gait, gaitGoal, 6, dt)
		addGait(pose, r.phase, 16 + 14 * fast, r.gait)

		-- หัว: คลาน = กวาดมองหาของกินช้าๆ · alert/punish = จ้องกล้องเครื่องนี้
		local yawTo = 32 * math.clamp(math.noise(t * 0.23, r.seed, 1) * 2, -1, 1)
		local pitchTo = 6 * math.clamp(math.noise(t * 0.31, r.seed, 2) * 2, -1, 1)
		if (state == "alert" or state == "punish") and cam then
			local d = piv:PointToObjectSpace(camPos) - Vector3.new(0, 2.6 * r.k, 0)
			yawTo = math.clamp(math.deg(math.atan2(-d.X, -d.Z)), -70, 70)
			pitchTo = math.clamp(math.deg(math.atan2(d.Y, math.max(1, Vector2.new(d.X, d.Z).Magnitude))), -20, 30)
		elseif state == "charge" then
			yawTo, pitchTo = 0, 4
		end
		r.yaw = approach(r.yaw, yawTo, if state == "alert" then 6 else 1.8, dt)
		r.pitch = approach(r.pitch, pitchTo, 3, dt)
		add(pose, "neck", r.pitch * 0.4, r.yaw * 0.45, 0)
		add(pose, "head", r.pitch * 0.6, r.yaw * 0.55, 6 * math.clamp(math.noise(t * 0.4, r.seed, 3) * 2, -1, 1))

		if state == "sniff" then
			-- สูดดมเป็นพักๆ (หัวกระตุกถี่) + มือคุ้ยน้ำสลับกัน
			local burst = smooth((math.sin(t * 1.9 + r.seed) - 0.2) * 3)
			add(pose, "neck", 4 * burst * math.sin(t * 22), 0, 0)
			add(pose, "head", 3 * burst * math.sin(t * 22 + 1), 0, 0)
			add(pose, "_shift", 0, -0.04 * burst * math.abs(math.sin(t * 11)), 0)
			for i, s in ipairs({ "L", "R" }) do
				local paw = math.sin(t * 3.2 + i * math.pi)
				add(pose, "upper_arm." .. s, 8 * paw, 0, 0)
				add(pose, "forearm." .. s, -10 * math.max(0, paw), 0, 0)
			end
		elseif state == "alert" or state == "punish" then
			-- ตัวสั่นขู่ หายใจถี่
			local amp = if state == "punish" then 5 else 2.5
			for i, n in ipairs({ "spine", "chest", "neck", "head", "upper_arm.L", "upper_arm.R", "forearm.L", "forearm.R" }) do
				add(pose, n, amp * math.noise(t * 19, r.seed, 10 + i * 3.7), 0, amp * math.noise(t * 19, r.seed, 40 + i * 3.7))
			end
			add(pose, "chest", 3 * math.sin(t * 9), 0, 0)
			for _, s in ipairs({ "L", "R" }) do
				add(pose, "hand." .. s, 6 * math.sin(t * 7 + r.seed), 0, 0) -- นิ้วงุ้มกระตุก
			end
		end

		apply(r, pose)

		-- จุดเรืองที่จมูก ตามท่าหัว · โปร่งตามตัว (server ค่อยๆ เฟดเข้า/ออก)
		local nose, nb = r.nose, r.noseBone
		if nose and nb then
			nose.CFrame = nb.TransformedWorldCFrame
			local bodyT = if r.mesh then r.mesh.Transparency else 0
			local glow = if state == "alert" or state == "punish" or state == "charge" then 0.05 else 0.3
			nose.Transparency = math.max(glow, bodyT)
			nose.Size = Vector3.one * NOSE_SIZE * r.k * (if glow < 0.1 then 1.5 else 1)
		end
	end
end)
