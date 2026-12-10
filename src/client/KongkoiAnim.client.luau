--!strict
-- KongkoiAnim.client.luau — ท่าทางกองกอย (โมเดลมีกระดูกจาก tools/blender/kongkoi_rig.py) คำนวณสดทุกเฟรม ไม่ใช้ Animation asset
--   (ผู้ใช้ 2026-12-10 "แอนิเมชั่นแข็งไป" / "ทำกระดูกให้โมเดลเลย")
--   server/Kongkoi บอกสถานะผ่าน attribute บนตัวโมเดล:
--     KState = "wait" (ไม่มีใครมอง รอกระโดด) / "hop" / "retreat" (ถอยหนีไฟฉาย) / "watched" (มีคนมอง)
--     HopT0 = เวลา server ที่เริ่มกระโดด · HopAir = วินาทีที่ลอย · ช่วงย่อตัว CROUCH / ลงพื้น LAND ต้องเท่ากับ server
--   ท่า:
--     wait     ยืนขาเดียวหลังค่อมเข่างอ ถ่ายน้ำหนักโยกทรงตัว หายใจไหล่ยก แขนห้อยแกว่งตามหลังตัว หัวกระตุกเอียง บางทีเซเกือบล้ม
--     hop      ย่อตัว (เข่างอ ตัวก้ม แขนเหวี่ยงหลัง) -> พุ่ง (ขาเหยียด แขนเหวี่ยงหน้า) -> พับเข่ากลางอากาศ -> เหยียดขาลง -> ยุบรับแรง
--     retreat  เหมือน hop แต่ยกแขนบังหน้า เอนหลังหนีแสง หน้าเบือนหนี
--     watched  ท่ายืนเดียวกับ wait แต่หัวหันจ้องคนที่มอง (แต่ละเครื่องเห็นมันจ้องตัวเอง) ไม่เดินเข้ามา
--              (เดิมค้างท่าสนิท: ผู้เล่นเห็นมันยืนเฉพาะตอนมองอยู่ = เห็นแต่รูปปั้น ผู้ใช้ 2026-12-10 "ท่าตอนยืนเฉยๆ ยังแข็งอยู่")
--   เท้าติดพื้นตอนยืน: คิดตำแหน่งเท้าจากมุมขา แล้วเลื่อนสะโพกชดเชย (footPlant) ตัวโยกได้โดยเท้าไม่ไถล
--   การหมุนเขียนเป็นมุมในกรอบของตัวผี (จุดหมุนของโมเดล: X = ขวา, Y = ขึ้น, หน้าหัน -Z) แล้วแปลงเป็น Bone.Transform:
--     Transform = R⁻¹ · Q · R  (R = ทิศพักของกระดูกเทียบจุดหมุนโมเดล วัดตอนโผล่ครั้งแรก)
--   เครื่องหมาย (กระดูกชี้ลง): +X = แกว่งไปหน้า · กระดูกชี้ขึ้น: -X = โน้มไปหน้า · แขนกางออก = Z ตามฝั่ง (side)
--   ตาเรือง 2 จุดสร้างบนเครื่องนี้ ติดกับกระดูก face_focus (server ใส่ไว้ใต้กระดูก head) ขยับตามหัว
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CROUCH = 0.16 -- เท่า server/Kongkoi hopTo
local LAND = 0.22
local CULL = 140
local EYE_COLOR = Color3.fromRGB(205, 200, 110)
-- ตาเรือง: อยู่ในตัวโมเดล (จอหลอกโคลนตัวผีพร้อมท่า + ตา = เห็นแววตาเรืองตอนหลอกเหมือนตัวไม่มีกระดูก)
--   ระยะตาเป็น studs ของตัวสูง 4.6 ตรงๆ (ห้ามคูณ m:GetScale(): แม่แบบ Import มาใหญ่ 100 เท่าแล้วย่อ = 0.01
--   ตาสองข้างเคยหดไปกองเป็นจุดเดียวกลางหน้า ผู้ใช้ 2026-12-10 "ทำให้ตาเรืองแสงเหมือนเดิม")
local EYE_SIZE = 0.055 -- เท่าตัวไม่มีกระดูก (server/Kongkoi)
local EYE_OFFSETS = { Vector3.new(-0.128, 0.05, -0.05), Vector3.new(0.128, 0.05, -0.05) } -- จาก face_focus (กลางระหว่างตา)

-- ไกลๆ ตา 0.055 เหลือไม่ถึง 1 พิกเซล มองไม่เห็นทั้งที่ไม่มีอะไรบัง (ทดสอบ 2026-12-10 ที่จุดเกิด ~50 studs)
--   -> ขยายตามระยะให้ยังเห็นเป็นจุดแสง 2 จุดในความมืด · ใกล้กว่า EYE_SIZE / EYE_FAR (~12 studs) และในจอหลอก = ขนาดเดิม
local EYE_FAR = 0.0045 -- studs ต่อระยะ 1 stud
local EYE_MAX = 0.24

type Pose = { [string]: { number } } -- bone -> {x, y, z} องศา

local function lerpPose(a: Pose, b: Pose, k: number): Pose
	local out: Pose = {}
	for n, v in pairs(a) do
		local w = b[n] or { 0, 0, 0 }
		out[n] = { v[1] + (w[1] - v[1]) * k, v[2] + (w[2] - v[2]) * k, v[3] + (w[3] - v[3]) * k }
	end
	for n, w in pairs(b) do
		if not a[n] then
			out[n] = { w[1] * k, w[2] * k, w[3] * k }
		end
	end
	return out
end
local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

-- แขน: ค่า Y และ Z ของ ".L"/".R" คูณด้วยฝั่ง (side) ตอนใช้ ให้ "กางออก" เป็นบวกทั้งสองข้าง
local CROUCH_POSE: Pose = {
	thigh = { 38, 0, 0 },
	shin = { -65, 0, 0 },
	foot = { 25, 0, 0 },
	hips = { 0, 0, 0 },
	spine = { -22, 0, 0 },
	chest = { -14, 0, 0 },
	neck = { 18, 0, 0 },
	head = { 10, 0, 0 },
	["upper_arm.L"] = { -38, 0, 8 },
	["upper_arm.R"] = { -38, 0, 8 },
	["forearm.L"] = { 25, 0, 0 },
	["forearm.R"] = { 25, 0, 0 },
}
local LAUNCH_POSE: Pose = {
	thigh = { -8, 0, 0 },
	shin = { -4, 0, 0 },
	foot = { -30, 0, 0 },
	spine = { -10, 0, 0 },
	chest = { -6, 0, 0 },
	neck = { 8, 0, 0 },
	head = { 12, 0, 0 },
	["upper_arm.L"] = { 55, 0, 22 },
	["upper_arm.R"] = { 55, 0, 22 },
	["forearm.L"] = { 30, 0, 0 },
	["forearm.R"] = { 30, 0, 0 },
	["hand.L"] = { 20, 0, 0 },
	["hand.R"] = { 20, 0, 0 },
}
local TUCK_POSE: Pose = {
	thigh = { 32, 0, 0 },
	shin = { -70, 0, 0 },
	foot = { 10, 0, 0 },
	spine = { -6, 0, 0 },
	neck = { 0, 0, 0 },
	head = { 6, 0, 0 },
	["upper_arm.L"] = { 20, 0, 45 },
	["upper_arm.R"] = { 20, 0, 45 },
	["forearm.L"] = { 40, 0, 0 },
	["forearm.R"] = { 40, 0, 0 },
	["hand.L"] = { 15, 0, 0 },
	["hand.R"] = { 15, 0, 0 },
}
local REACH_POSE: Pose = {
	thigh = { 12, 0, 0 },
	shin = { -15, 0, 0 },
	foot = { 15, 0, 0 },
	spine = { -12, 0, 0 },
	chest = { -6, 0, 0 },
	neck = { 10, 0, 0 },
	["upper_arm.L"] = { -10, 0, 35 },
	["upper_arm.R"] = { -10, 0, 35 },
	["forearm.L"] = { 20, 0, 0 },
	["forearm.R"] = { 20, 0, 0 },
}
local ABSORB_POSE: Pose = lerpPose({}, CROUCH_POSE, 0.75)
-- ถอยหนีแสง: ยกแขนบังหน้า เอนหลัง เบือนหน้าหนี
local SHIELD: Pose = {
	spine = { 10, 0, 0 },
	chest = { 8, 0, 0 },
	neck = { -15, 25, 0 },
	head = { -10, 15, 8 },
	-- มุมจากการแก้ IK ด้วยตำแหน่งข้อต่อจริง: ฝ่ามือสองข้างอยู่หน้าตา ซ้ายสูงกว่าขวา (ใช้ที่น้ำหนัก ~0.8)
	--   (กะมุมเองสองรอบ ได้แต่ยกแขนข้างตัวเหมือนยักไหล่ เพราะขาดการบิดเข้าหาตัวแกน Y)
	["upper_arm.L"] = { 103, 48, -32 },
	["upper_arm.R"] = { 77, 45, -16 },
	["forearm.L"] = { 65, 28, -31 },
	["forearm.R"] = { 81, 28, -42 },
	["hand.L"] = { 35, 3, 64 },
	["hand.R"] = { 39, 4, 54 },
}

type Rig = {
	bones: { [string]: Bone },
	rest: { [string]: CFrame }, -- ทิศพักของกระดูกเทียบจุดหมุนโมเดล
	at: { [string]: Vector3 }, -- ตำแหน่งพักของกระดูกเทียบจุดหมุนโมเดล
	side: { [string]: number }, -- +1 / -1 ตามฝั่งของกระดูก (แขนกางออก = Z * side)
	eyes: { BasePart },
	face: Bone?,
	seed: number,
	-- ท่ายืน (ค่าที่ไหลต่อเนื่องข้ามเฟรม)
	yaw: number, -- หัวหันหาผู้เล่น (องศา)
	pitch: number,
	tilt: number, -- หัวเอียง: กระตุกไปมุมใหม่เป็นพักๆ
	tiltTo: number,
	nextTilt: number,
	wobbleAt: number, -- เซเกือบล้มครั้งล่าสุด
	wobbleDir: number,
	nextWobble: number,
	shield: number, -- แขนที่ยังยกบังหน้าค้างหลังถอยหนีแสง ค่อยๆ ลดลง
}

local function approach(cur: number, goal: number, rate: number, dt: number): number
	return cur + (goal - cur) * (1 - math.exp(-rate * dt))
end

-- ท่ายืน: ใช้ math.noise แทน sin เป็นหลัก จังหวะไม่วนซ้ำให้จับได้ (sin ล้วน = เหมือนหุ่นไขลาน)
--   look = ตำแหน่งกล้องในกรอบตัวผี (nil = ไม่จ้องใคร มองหาไปเรื่อย)
local function idlePose(r: Rig, t: number, dt: number, look: Vector3?): Pose
	local function n(freq: number, ch: number): number
		return math.clamp(math.noise(t * freq, r.seed, ch * 7.3) * 2, -1, 1)
	end
	-- หายใจ: เข้าเร็ว ออกช้า แรงไม่เท่ากันทุกครั้ง
	local ph = t * 2.1 + r.seed
	local breath = (math.sin(ph) + 0.25 * math.sin(ph * 2)) * (0.8 + 0.3 * n(0.15, 1))
	-- ถ่ายน้ำหนักซ้ายขวา / หน้าหลัง
	local sway, surge = n(0.42, 2), n(0.33, 3)

	-- เซเกือบล้มแล้วทรงตัวได้ ทุก 5-10 วิ
	if t >= r.nextWobble then
		r.wobbleAt = t
		r.wobbleDir = if math.random() < 0.5 then -1 else 1
		r.nextWobble = t + 5 + math.random() * 5
	end
	local wt = t - r.wobbleAt
	local env = if wt < 2.2 then math.exp(-1.9 * wt) * smooth(wt / 0.15) else 0
	local wob = env * math.sin(wt * 8.5) * r.wobbleDir

	-- หัวเอียงกระตุกไปมุมใหม่ ทุก 1.8-5 วิ
	if t >= r.nextTilt then
		r.tiltTo = if math.random() < 0.3 then 0 else (math.random() * 2 - 1) * 24
		r.nextTilt = t + 1.8 + math.random() * 3.2
	end
	r.tilt = approach(r.tilt, r.tiltTo, 13, dt)

	-- หันหน้า: จ้องคนที่มอง / ไม่มีใครมอง = กวาดมองหา
	local yawTo, pitchTo = 38 * n(0.22, 4), 8 * n(0.3, 5)
	if look then
		local d = look - Vector3.new(0, 4.1, 0)
		yawTo = math.clamp(math.deg(math.atan2(-d.X, -d.Z)), -60, 60)
		pitchTo = math.clamp(math.deg(math.atan2(d.Y, math.max(1, Vector2.new(d.X, d.Z).Magnitude))), -25, 25)
	end
	r.yaw = approach(r.yaw, yawTo, if look then 4 else 1.6, dt)
	r.pitch = approach(r.pitch, pitchTo, 3, dt)

	-- ขา: เข่างอรับน้ำหนัก ยืดหดตามหายใจและตอนเซ · เอนทั้งขาจากข้อเท้า (footPlant เลื่อนสะโพกให้เท้าอยู่กับที่)
	local knee = 15 + 5 * n(0.37, 6) - 1.5 * breath + 9 * env
	local lean = 7 * sway + 7 * wob -- + = ตัวเอนไปทาง -X
	local torso = -0.55 * lean -- ลำตัวบิดสวนกลับมาหาจุดสมดุล
	local fwd = 3 * surge

	local pose: Pose = {
		hips = { -2 + fwd * 0.5, 5 * n(0.25, 7), -0.45 * lean },
		thigh = { knee + fwd * 0.5, -5 * n(0.25, 7), 1.45 * lean },
		shin = { -2 * knee, 0, 0 },
		spine = { -11 - fwd + 2 * breath, r.yaw * 0.08, torso * 0.5 },
		chest = { -11 + 5 * breath, r.yaw * 0.12, torso * 0.5 },
		neck = { 12 - 3 * breath + r.pitch * 0.45, r.yaw * 0.35, r.tilt * 0.45 },
		head = { 11 + fwd * 0.5 + r.pitch * 0.55 + 0.7 * n(6, 8), r.yaw * 0.45 + 0.8 * n(5, 9), r.tilt * 0.55 },
	}
	-- แขน: ห้อยตามแรงโน้มถ่วง (ตัวเอียง แขนยังดิ่งลง) ตามหลังตัวนิดๆ สั่นเบาๆ · ตอนเซกางออกถ่วงสมดุล
	--   ท่าปั้นแขนกางออก ~36° เท่ากันสองข้าง ดูเป็นหุ่นไม่ได้จัดท่า -> หุบลงห้อยข้างตัว (-25)
	--   curl: แขนข้างหนึ่งค่อยๆ งอขึ้นมือห้อยหน้าอก อีกข้างทิ้งยาว สลับข้างช้าๆ ไม่เคยเท่ากัน
	local slow = n(0.13, 40)
	for i, s in ipairs({ "L", "R" }) do
		local side = r.side["upper_arm." .. s] or 1
		local curl = smooth(0.35 + (if i == 1 then slow else -slow) * 1.3)
		local lag = math.clamp(math.noise((t - 0.35) * 0.42, r.seed, 14.6) * 2, -1, 1) -- sway ช้าไป 0.35 วิ
		local out = side * lean * 0.6 + side * (lag - sway) * 14 -- อกเอียง -lean: แขนหมุนสวนให้ห้อยดิ่ง + เหวี่ยงตามหลัง
		pose["shoulder." .. s] = { 0, 0, 3.5 * breath + 5 * env }
		pose["upper_arm." .. s] = {
			12 + 9 * n(0.5, 20 + i) - fwd + 10 * curl + 14 * env * n(1.5, 22 + i),
			0,
			-25 + out - 2.5 * breath + 45 * env,
		}
		pose["forearm." .. s] =
			{ 10 + 8 * n(0.6, 24 + i) + 48 * curl + 12 * env, 8 * n(0.4, 26 + i), 4 * n(0.5, 28 + i) }
		pose["hand." .. s] = { 8 - 42 * curl + 15 * n(0.9, 30 + i) + 1.5 * n(7, 32 + i), 0, 8 * n(0.7, 34 + i) }
	end
	return pose
end

-- ท่ากระโดด ณ เวลา e (วินาทีหลังเริ่ม) · back = ถอยหนีแสง · คืน (ท่า, เท้าติดพื้นแค่ไหน 0..1)
local function hopPose(e: number, air: number, back: boolean, idle: Pose): (Pose, number)
	local function mix(p: Pose): Pose
		return if back then lerpPose(p, SHIELD, 0.75) else p
	end
	if e < CROUCH then
		local k = smooth(e / CROUCH)
		return lerpPose(idle, mix(CROUCH_POSE), k), 1 - k
	end
	e -= CROUCH
	if e < air then
		local k = e / air
		if k < 0.28 then
			return lerpPose(mix(CROUCH_POSE), mix(LAUNCH_POSE), smooth(k / 0.28)), 0
		elseif k < 0.62 then
			return lerpPose(mix(LAUNCH_POSE), mix(TUCK_POSE), smooth((k - 0.28) / 0.34)), 0
		end
		return lerpPose(mix(TUCK_POSE), mix(REACH_POSE), smooth((k - 0.62) / 0.38)), 0
	end
	e -= air
	if e < LAND * 0.45 then
		return lerpPose(mix(REACH_POSE), mix(ABSORB_POSE), smooth(e / (LAND * 0.45))), 0
	end
	local k = smooth((e - LAND * 0.45) / (LAND * 0.55 + 0.35)) -- ค่อยๆ กลับไปยืน (นานกว่าช่วงลงพื้นนิดหน่อย)
	return lerpPose(mix(ABSORB_POSE), idle, k), k
end

local rigs: { [Model]: Rig } = {}

local function setup(m: Model): Rig?
	local bones: { [string]: Bone } = {}
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("Bone") and not bones[d.Name] then
			bones[d.Name] = d
		end
	end
	if not bones.hips then
		return nil -- ร่างชั่วคราว / โมเดลไม่มีกระดูก: server ขยับทั้งตัวเอง
	end
	local piv = m:GetPivot()
	local rest: { [string]: CFrame } = {}
	local at: { [string]: Vector3 } = {}
	local side: { [string]: number } = {}
	for n, b in pairs(bones) do
		local w = b.WorldCFrame
		rest[n] = (piv.Rotation:Inverse() * w).Rotation
		local lp = piv:PointToObjectSpace(w.Position)
		at[n] = lp
		side[n] = if lp.X >= 0 then 1 else -1
	end
	-- ตาเรืองติดหัว (สร้างบนเครื่องนี้ ไม่ replicate)
	local eyes: { BasePart } = {}
	local face = bones.face_focus
	if face then
		for i = 1, 2 do
			local e = Instance.new("Part")
			e.Name = "KongkoiEyeLocal"
			e.Shape = Enum.PartType.Ball
			e.Size = Vector3.one * EYE_SIZE
			e.Material = Enum.Material.Neon
			e.Color = EYE_COLOR
			e.Anchored = true
			e.CanCollide = false
			e.CanQuery = false
			e.CanTouch = false
			e.CastShadow = false
			e:SetAttribute("KongkoiEye", true)
			-- จอหลอก (JumpscareController addClone) ใช้ย่อตากลับขนาดปกติ: ต้องตรงกับสูตรใน placeEyes
			e:SetAttribute("EyeBase", EYE_SIZE)
			e:SetAttribute("EyeSide", math.sign(EYE_OFFSETS[i].X))
			e.Parent = m
			table.insert(eyes, e)
		end
	end
	local t = os.clock()
	local r: Rig = {
		bones = bones,
		rest = rest,
		at = at,
		side = side,
		eyes = eyes,
		face = face,
		seed = math.random() * 200, -- หลายตัวในฝูงยืนไม่พร้อมกัน
		yaw = 0,
		pitch = 0,
		tilt = 0,
		tiltTo = 0,
		nextTilt = t + math.random() * 2,
		wobbleAt = -100,
		wobbleDir = 1,
		nextWobble = t + 2 + math.random() * 4,
		shield = 0,
	}
	rigs[m] = r
	return r
end

-- เท้าติดพื้น: เท้าอยู่ไหนถ้าหมุนขาตามท่านี้ -> คืน (ระยะเลื่อนสะโพกให้เท้ากลับที่เดิม, มุมเท้าที่ทำให้ฝ่าเท้าราบ)
local function footPlant(r: Rig, q: { [string]: CFrame }): (Vector3, CFrame)
	local a = r.at
	if not (a.thigh and a.shin and a.foot) then
		return Vector3.zero, CFrame.identity
	end
	local id = CFrame.identity
	local rh = q.hips or id
	local rt = rh * (q.thigh or id)
	local rs = rt * (q.shin or id)
	local foot = a.hips + rh * (a.thigh - a.hips) + rt * (a.shin - a.thigh) + rs * (a.foot - a.shin)
	return a.foot - foot, rs:Inverse()
end

local function apply(r: Rig, pose: Pose, plant: number)
	local q: { [string]: CFrame } = {}
	for n in pairs(r.bones) do
		local v = pose[n]
		if v then
			local y, z = v[2], v[3]
			if string.find(n, "arm") or string.find(n, "hand") or string.find(n, "shoulder") then
				y *= r.side[n] -- กระจกซ้ายขวา: บิดเข้าหาตัว / กางออก เป็นเครื่องหมายเดียวกันทั้งสองข้าง
				z *= r.side[n]
			end
			q[n] = CFrame.Angles(math.rad(v[1]), math.rad(y), math.rad(z))
		end
	end
	if plant > 0 then
		local shift, flat = footPlant(r, q)
		q.foot = (q.foot or CFrame.identity):Lerp(flat, plant)
		q.hips = CFrame.new(shift * plant) * (q.hips or CFrame.identity)
	end
	for n, b in pairs(r.bones) do
		local R, Q = r.rest[n], q[n]
		if Q and R then
			b.Transform = R:Inverse() * Q * R
		elseif n ~= "face_focus" then
			b.Transform = CFrame.identity
		end
	end
end

local function placeEyes(m: Model, r: Rig, dist: number)
	local face = r.face
	if not face or #r.eyes < 2 then
		return
	end
	local cf = face.TransformedWorldCFrame
	local tr = m:GetAttribute("Leaving") and 1 or 0
	local size = math.clamp(dist * EYE_FAR, EYE_SIZE, EYE_MAX)
	local grow = size - EYE_SIZE
	for i, e in ipairs(r.eyes) do
		local o = EYE_OFFSETS[i]
		-- ตาโตขึ้น: ขยับออกข้างและออกหน้าตาม ไม่ให้สองดวงติดกันหรือจมในหน้า
		e.CFrame = cf * CFrame.new(o.X + math.sign(o.X) * grow * 0.3, o.Y, o.Z - grow * 0.4)
		e.Size = Vector3.one * size
		e.Transparency = tr
	end
end

RunService.PreSimulation:Connect(function(dt)
	local cam = Workspace.CurrentCamera
	local camPos = if cam then cam.CFrame.Position else Vector3.zero
	local now = Workspace:GetServerTimeNow()
	local t = os.clock()
	for _, inst in ipairs(CollectionService:GetTagged("Kongkoi")) do
		-- เฉพาะตัวในฉาก: ร่างที่จอหลอกโคลนไป (ViewportFrame) ติด tag มาด้วย ห้ามขยับซ้ำ/สร้างตาซ้ำ (เคยเห็นตา 4 ดวง)
		if not inst:IsA("Model") or not inst:IsDescendantOf(Workspace) then
			continue
		end
		local m = inst :: Model
		local r = rigs[m] or setup(m)
		if not r then
			continue
		end
		local piv = m:GetPivot()
		local dist = (piv.Position - camPos).Magnitude
		if dist > CULL then
			continue
		end
		local look = if cam and m:GetAttribute("KState") == "watched" then piv:PointToObjectSpace(camPos) else nil
		local t0 = m:GetAttribute("HopT0") :: number?
		local air = (m:GetAttribute("HopAir") :: number?) or 0.45
		local back = m:GetAttribute("HopBack") == true
		local e = if t0 then now - t0 else math.huge
		local hopping = e < CROUCH + air + LAND + 0.4
		-- โดนส่องอยู่ (LitCharge 0..1 จาก client/KongkoiWatch): ค่อยๆ ยกแขนบังหน้า ตัวสั่นแรงขึ้น จนทนไม่ไหวแล้วถอย
		-- ถอยหนีแสงเสร็จ แขนยังยกค้างแล้วค่อยๆ ลดลง
		local charge = (m:GetAttribute("LitCharge") :: number?) or 0
		local goal = math.max(if back and hopping then 0.4 else 0, smooth(charge) * 0.8)
		r.shield = approach(r.shield, goal, if goal > r.shield then 8 else 1.8, dt)
		local idle = idlePose(r, t, dt, look)
		if r.shield > 0.01 then
			idle = lerpPose(idle, SHIELD, r.shield)
		end
		if charge > 0 then
			for i, n in ipairs({ "chest", "neck", "head", "upper_arm.L", "upper_arm.R", "forearm.L", "forearm.R" }) do
				local v = idle[n]
				if v then
					local amp = 5 * charge * charge
					v[1] += amp * math.noise(t * 17, r.seed, 60 + i * 3.7)
					v[3] += amp * math.noise(t * 17, r.seed, 90 + i * 3.7)
				end
			end
		end
		if hopping then
			apply(r, hopPose(e, air, back, idle))
		else
			apply(r, idle, 1)
		end
		placeEyes(m, r, dist)
	end
end)

CollectionService:GetInstanceRemovedSignal("Kongkoi"):Connect(function(inst)
	local m = inst :: Model
	local r = rigs[m]
	if r then
		for _, e in ipairs(r.eyes) do
			e.Transparency = 1 -- ตัวกำลังจมหาย: ตาไม่ลอยค้างกลางอากาศ
		end
		task.delay(2.5, function()
			for _, e in ipairs(r.eyes) do
				e:Destroy()
			end
			rigs[m] = nil
		end)
	end
end)
