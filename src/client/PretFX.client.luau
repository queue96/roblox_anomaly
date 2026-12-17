--!nonstrict
-- PretFX.client.luau — ผีใหญ่เปรต (server/BigEvents runGiant) ฝั่งผู้เล่น  (ผู้ใช้ 2026-11-26 เลือกข้อ 1-5)
--   คนที่ทำถูก (ปิดแผง ดับไฟ) มองไม่เห็นมัน: เล่าด้วยเสียงก้าวเท้า พื้น/ร้านสั่น เสียงหายใจที่ลดลงมาจากฟ้า มือลูบหลังคา เสียงหวีดจากปากบนฟ้า
--   Remotes.BigFX(kind, data) เวลาเป็นเวลา Server: steps / cry / breath / hand / slam / stop
--   ตัวเปรต (tag GiantGhost): นั่งยองก้มตัว (attribute BowT0 / BowDur / BowDir) และมือขวายื่นแตะหลังคา (HandT0 / HandDur / HandX0 / HandX1 / HandY / HandZ)
--   กระดูกเขียนทับท่า Animator ทุกเฟรม (จำค่าท่าเดิมไว้ ไม่สะสมในเฟรมที่ Animator ไม่อัปเดต)
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SoundBank = require(Shared:WaitForChild("SoundBank")) :: any
local ShopFX = require(Shared:WaitForChild("ShopFX")) :: any
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local interactive = Workspace:WaitForChild("InteractiveProps")

local LAG = 0.15 -- วิ: ตัวผีวาดย้อนหลังราวนี้ (shared/NetSmooth) เสียงเท้าช้าตาม ให้ตรงภาพ
local CEIL = 11.7
local token = 0 -- "stop" = ตัดเสียง/เอฟเฟกต์ที่ค้างอยู่ทั้งหมด

local function sfx(id: string, parent: Instance, volume: number, speed: number, minD: number, maxD: number): Sound
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume
	s.PlaybackSpeed = speed
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = minD
	s.RollOffMaxDistance = maxD
	local g = SoundService:FindFirstChild("SFX")
	if g and g:IsA("SoundGroup") then
		s.SoundGroup = g
	end
	s.Parent = parent
	return s
end
local function eq(s: Sound, low: number, mid: number, high: number)
	local e = Instance.new("EqualizerSoundEffect")
	e.LowGain, e.MidGain, e.HighGain = low, mid, high
	e.Parent = s
end
local function now(): number
	return Workspace:GetServerTimeNow()
end

-- ---------------------------------------------------------------- 1) ก้าวเท้ายักษ์
local roofDust: ParticleEmitter? = nil
local function dustAll(n: number)
	if not (roofDust and roofDust.Parent) then
		local _, e = ShopFX.Dust(Vector3.new(26, 0.2, 15), Vector3.new(0, CEIL, 18))
		roofDust = e
	end
	(roofDust :: ParticleEmitter):Emit(math.floor(n))
end

local function step(pos: Vector3)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local off = cam.CFrame.Position - pos
	local d = Vector3.new(off.X, 0, off.Z).Magnitude
	local att = ShopFX.Emitter(pos, "PretStep")
	-- ตึง: ระเบิดช้าๆ ตัดแหลมจนเหลือเสียงทุ้ม + เสียงกระแทกสั้นๆ ให้มีหัวเสียง
	local boom = sfx("rbxasset://sounds/impact_explosion_03.mp3", att, 2.4, 0.5 + math.random() * 0.05, 34, 260)
	eq(boom, 8, -8, -34)
	boom:Play()
	local hit = sfx("rbxasset://sounds/action_jump_land.mp3", att, 2.2, 0.42, 30, 170)
	eq(hit, 6, 0, -14)
	hit:Play()
	task.delay(4.5, function()
		att:Destroy()
	end)
	local near = math.clamp(1 - d / 115, 0, 1)
	ShopFX.Shake(pos, 1.5, 0.6, 18, 135, true)
	if near > 0 then
		ShopFX.Swing(0.3 + 2.6 * near * near)
		dustAll(2 + 26 * near * near)
		-- สังกะสีทั้งร้านสั่นตาม (มาช้ากว่าเท้านิดหนึ่ง)
		local door = interactive:FindFirstChild("ShutterDoor") :: BasePart?
		if door and near > 0.3 then
			task.delay(0.07 + d / 900, function()
				local s = SoundBank.CreateSound("ShutterKnock", door, 90)
				if s then
					s.RollOffMinDistance = 14
					s.Volume *= 0.05 + 0.16 * near * near
					s.PlaybackSpeed = 0.62 + math.random() * 0.1
					s:Play()
					task.delay(3, function()
						s:Destroy()
					end)
				end
			end)
		end
	end
end

-- ---------------------------------------------------------------- 4) เสียงหวีดจากปาก (สูง ~60 studs)
local function cry(pos: Vector3, vol: number, speed: number)
	local att = ShopFX.Emitter(pos, "PretCry")
	local s = SoundBank.CreateSound("Ghost_Pret", att, 340)
	if s then
		s.RollOffMinDistance = 46
		s.Volume *= 2.1 * vol
		s.PlaybackSpeed *= speed
		local r = Instance.new("ReverbSoundEffect")
		r.DecayTime = 4.5
		r.DryLevel = 0
		r.WetLevel = -9
		r.Parent = s
		s:Play()
		task.delay(6, function()
			TweenService:Create(s, TweenInfo.new(1.2), { Volume = 0 }):Play()
		end)
	end
	task.delay(8, function()
		att:Destroy()
	end)
end

-- ---------------------------------------------------------------- 2) หายใจลดต่ำลงมาจากฟ้า
local function breath(t0: number, from: Vector3, to: Vector3, down: number, total: number)
	local my = token
	local att = ShopFX.Emitter(from, "PretBreath")
	local s = SoundBank.CreateSound("BreathNeckLeft", att, 130)
	if not s then
		att:Destroy()
		return
	end
	s.Looped = true
	s.RollOffMinDistance = 15
	local vol = s.Volume * 3.2
	s.Volume = 0
	s.PlaybackSpeed = 0.5 -- ช้า ทุ้ม = ตัวใหญ่
	eq(s, 6, 0, -14)
	s:Play()
	TweenService:Create(s, TweenInfo.new(1.2), { Volume = vol }):Play()
	local conn: RBXScriptConnection
	conn = RunService.PreRender:Connect(function()
		local el = now() - t0
		local k = math.clamp(el / down, 0, 1)
		att.WorldPosition = from:Lerp(to, k * k * (3 - 2 * k))
		if el > total or token ~= my then
			conn:Disconnect()
			TweenService:Create(s, TweenInfo.new(0.9), { Volume = 0 }):Play()
			task.delay(1, function()
				att:Destroy()
			end)
		end
	end)
end

-- ---------------------------------------------------------------- 3) มือลูบหลังคา
-- เก็บ CFrame ฐานของแผ่นสังกะสีครั้งเดียว (ห้ามอ่าน p.CFrame สดตอนมือกำลังกดยุบหรือกำลังแหวก ไม่งั้นแผ่นสังกะสีจะยุบ/เบี้ยวถาวร)
local baseRoofCF: { [BasePart]: CFrame } = {}
local function roofPanels(): { { p: BasePart, cf: CFrame } }
	local out = {}
	local env = Workspace:FindFirstChild("MapEnvironment")
	local shack = env and env:FindFirstChild("ShackStructure")
	for _, p in ipairs(shack and shack:GetDescendants() or {}) do
		if p:IsA("BasePart") and p.Name == "TinRoofPanel" then
			local base = baseRoofCF[p]
			if not base then
				base = p.CFrame
				baseRoofCF[p] = base
			end
			table.insert(out, { p = p, cf = base })
		end
	end
	return out
end
local handBusy = false
local openPanels: { [BasePart]: boolean } = {} -- แผ่นที่กำลังถูกแหวก (partRoof): มือยุบหลังคาต้องไม่แตะ
local function hand(t0: number, drag: number, hold: number, x0: number, x1: number, z: number)
	if handBusy then
		return
	end
	handBusy = true
	local my = token
	local panels = roofPanels()
	local att = ShopFX.Emitter(Vector3.new(x0, 12.2, z), "PretHand")
	local scrape = SoundBank.CreateSound("ShutterOpenPull", att, 100)
	local vol = 1
	if scrape then
		scrape.Looped = true
		scrape.RollOffMinDistance = 13
		vol = scrape.Volume * 0.85
		scrape.Volume = 0
		scrape.PlaybackSpeed = 0.34 -- ลากช้าๆ บนสังกะสี
		eq(scrape, 4, 1, -9)
		scrape:Play()
	end
	local dust, em = ShopFX.Dust(Vector3.new(4.5, 0.2, 5), Vector3.new(x0, CEIL, z))
	local nextDust, nextShake = 0, 0
	local conn: RBXScriptConnection
	conn = RunService.PreRender:Connect(function()
		local el = now() - t0
		local k = math.clamp(el / drag, 0, 1)
		k = k * k * (3 - 2 * k)
		local x = x0 + (x1 - x0) * k
		local weight = math.clamp(el / 0.35, 0, 1) * math.clamp((drag + hold - el) / 0.5, 0, 1)
		local moving = el > 0 and el < drag
		att.WorldPosition = Vector3.new(x, 12.2, z)
		dust.Position = Vector3.new(x, CEIL, z)
		if scrape then
			scrape.Volume = if moving then vol * math.clamp(el / 0.4, 0, 1) * math.clamp((drag - el) / 0.35, 0, 1) else 0
			scrape.PlaybackSpeed = 0.34 + 0.05 * math.noise(el * 2.2, 4)
		end
		-- แผ่นหลังคายุบตามแนวมือ
		for _, r in ipairs(panels) do
			if r.p.Parent and not openPanels[r.p] then
				local off = r.cf.Position.X - x
				local sag = 0.34 * math.exp(-(off / 3.4) ^ 2) * weight
				r.p.CFrame = r.cf * CFrame.new(0, -sag, 0)
			end
		end
		local clock = os.clock()
		if moving and clock > nextDust then
			nextDust = clock + 0.07
			em:Emit(3)
		end
		if moving and clock > nextShake then
			nextShake = clock + 0.22
			ShopFX.Shake(Vector3.new(x, 12, z), 0.28, 0.35, 5, 30, true)
		end
		if el > drag + hold or token ~= my then
			conn:Disconnect()
			for _, r in ipairs(panels) do
				if r.p.Parent and not openPanels[r.p] then
					r.p.CFrame = r.cf
				end
			end
			att:Destroy()
			handBusy = false
			task.delay(3, function()
				dust:Destroy()
			end)
		end
	end)
end

-- ---------------------------------------------------------------- 5) แหวกสังกะสีหลังคา (ระหว่างเง้อหน้า: attribute PeerT0 บนตัวเปรต)
--   ผู้ใช้ 2026-12-14: เง้อหน้าลอดช่องเหนือแผงไม่ตรงช่อง -> "ให้แหวกสังกะสีแทน"
--   แผ่นสังกะสี 2 แผ่นตรงรอยต่อที่ใกล้หน้าเปรตที่สุด ยกขึ้นแบบบานประตูเปิดออกจากกัน (บานพับขอบนอก) ช่องยาวตามแนวหน้า-หลังร้าน
--   หน้าเปรตก้มลงมาในช่อง (ท่าใน runGiant) · ปิดลงก่อนเปรตตบหลังคาตอนท้าย
local partSeq = 0
local function partRoof(t0: number, px: number, dur: number)
	partSeq += 1
	local myPart = partSeq
	local my = token
	local list = roofPanels()
	table.sort(list, function(a, b)
		return a.cf.Position.X < b.cf.Position.X
	end)
	local bi, bd = nil :: number?, math.huge
	for i = 1, #list - 1 do
		local d = math.abs((list[i].cf.Position.X + list[i + 1].cf.Position.X) / 2 - px)
		if d < bd then
			bi, bd = i, d
		end
	end
	if not bi then
		return
	end
	local LIFT = math.rad(50) -- 2 แผ่นยกเป็นทรงหลังคาเต็นท์ ช่องตรงยอดกว้าง ~3.5 (38° ช่องแคบ ~1.9)
	local items = {}
	for k, r in ipairs({ list[bi], list[bi + 1] }) do
		local side = if k == 1 then -1 else 1 -- บานพับขอบนอก ขอบในยกขึ้น
		local half = r.p.Size.X / 2
		table.insert(items, {
			p = r.p,
			cf = r.cf,
			hinge = CFrame.new(r.cf.Position.X + side * half, r.cf.Position.Y, r.cf.Position.Z),
			dir = -side,
		})
		openPanels[r.p] = true
	end
	local seamX = (list[bi].cf.Position.X + list[bi + 1].cf.Position.X) / 2
	local att = ShopFX.Emitter(Vector3.new(seamX, 12.8, 12), "PretPart")
	local creak = SoundBank.CreateSound("ShutterOpenPull", att, 90)
	if creak then
		creak.RollOffMinDistance = 14
		creak.PlaybackSpeed = 0.22 -- สังกะสีถูกง้างช้าๆ ครวญยาว
		eq(creak, 5, 0, -8)
		creak:Play()
	end
	local conn: RBXScriptConnection
	conn = RunService.PreRender:Connect(function(dt: number)
		local el = now() - t0
		local done = token ~= my or partSeq ~= myPart or el > dur + 0.3
		local k
		if el < 1.4 then
			local u = el / 1.4
			k = u * u * (3 - 2 * u) * (1 + 0.05 * math.sin(el * 37)) -- ง้างออกแรง สั่นๆ
		elseif el < dur - 0.25 then
			k = 1 + 0.012 * math.sin(el * 21)
		else
			k = 1 - math.clamp((el - (dur - 0.25)) / 0.15, 0, 1) -- ปิดลงเร็ว
		end
		if creak and el > 1.4 then
			creak.Volume *= math.pow(0.9, math.max(dt, 1 / 240) * 60)
		end
		for _, it in ipairs(items) do
			if it.p.Parent then
				it.p.CFrame = if done
					then it.cf
					else it.hinge * CFrame.Angles(0, 0, it.dir * LIFT * k) * it.hinge:Inverse() * it.cf
			end
		end
		if done then
			conn:Disconnect()
			if partSeq == myPart then
				for _, it in ipairs(items) do
					openPanels[it.p] = nil
				end
			end
			task.delay(2, function()
				att:Destroy()
			end)
		end
	end)
end

-- ---------------------------------------------------------------- ตัวเปรต: นั่งยองก้มตัว + มือขวาแตะหลังคา
local DROP = 21 -- studs: สะโพกลดลงตอนก้มสุด
-- เง้อหน้าลงมามองในร้านทางช่องหลังคาที่แหวก (attribute PeerT0 / PeerDur / PeerX จาก server/BigEvents · partRoof แหวกสังกะสีพร้อมกัน)
--   ผู้ใช้ 2026-12-14: ลูกตาไม่สวย -> เง้อหน้าจริง · เง้อลอดช่องเหนือแผงแล้วหน้าไม่ถึงช่อง ตัวพุ่งไปไกลจนแขนทะลุเข้าร้าน -> แหวกสังกะสีแทน
--   ท่าก้มเดิมหัวอยู่ราว (x, 24, 3) อยู่แล้ว = ขยับนิดเดียวก็ถึงหลังคา (หลังคา y ~12.8 ด้านหน้าเริ่ม z 5.5)
--   ระหว่างก้ม: หมุนอกให้กระดูกหัวพุ่งไปที่ PEER_HEAD -> เลื่อนสะโพกตามส่วนต่าง (≤ PEER_MAX_SHIFT) -> หันหน้าลงมองในร้าน
--   กระดูก head = โคนกะโหลก: หน้าก้มลง = กะโหลกชี้ไปทางร้าน ตา ~4 studs ข้างหน้า + ~2 ลงล่าง = ตาอยู่ราวเหนือช่องหลังคา
--   มือขวาค้างบนหลังคาอยู่แล้ว + มือซ้ายวางหลังคาอีกฝั่ง = เหมือนสองมือแหวกสังกะสี
--   ⚠️ ยังไม่ได้ทดสอบ Play (ผู้ใช้ทดสอบเอง): หน้าสูง/ต่ำเกิน ปรับ PEER_HEAD.Y · ใกล้/ไกลแผง ปรับ .Z · ก้มหน้ามากน้อย ปรับ PEER_LOOK_FWD
local PEER_HEAD = Vector3.new(0, 14.5, 5.5) -- x ใช้ PeerX จาก server (16.5: หน้าลอยเหนือช่องยอดเต็นท์ ~2 studs วัด 2026-12-14)
-- มือสองข้างวางบนหลังคาแผ่นข้างๆ คนละฝั่งของช่อง (ห่างรอยต่อ PEER_HAND_OUT) บนผิวหลังคา
--   วัด 2026-12-14: มือวางตรงช่องที่แหวก (y 12.6-13.4 z 10.5) = มือ/แขนห้อยลงมาในร้าน + มือซ้ายวางผิดฝั่ง (เปรตหันหน้า +Z ฝั่งซ้ายมันคือ +X) แขนไขว้กัน
--   นิ้วยาวมาก ชี้ตามแนวแขนท่อนล่าง (กระดูก hand: UpVector = ทิศนิ้ว): แขนลงมาจากข้อศอกสูง = นิ้วทะลุหลังคาห้อยลงในร้าน
--   (วัด 2026-12-14 ที่ y 14.2 และ 18.5) -> หมุนมือให้นิ้ววางราบบนหลังคาชี้ไปทางหลังร้าน (PEER_FINGER) ฝ่ามืออยู่บนผิวหลังคา
local PEER_HAND_OUT, PEER_HAND_Y, PEER_HAND_Z = 9, 16.2, 8 -- 14.6: ปลายนิ้วยังทะลุสังกะสีลอน (วัด 2026-12-14)
local PEER_FINGER_DOWN = 0 -- นิ้วก้มลงเท่านี้ (0 = ราบ: ก้ม 0.12 ปลายนิ้วทะลุหลังคา)
local PEER_LOOK_FWD = 0.6 -- หน้ามองลง + เอียงไปทางหลังร้านเท่านี้ (0 = มองดิ่งลงพื้น)
local PEER_MAX_SHIFT = 8 -- studs: เลื่อนตัวได้มากสุด (เดิม 16 ตัวพุ่งเข้าร้าน แขนทะลุ)
local BEND = { spine = -46, chest = -40, neck = 14, head = 6 } -- องศา (ลบ = ก้มไปข้างหน้า)
local ORDER = { "hips", "spine", "chest", "neck", "head", "upper_arm.R", "forearm.R", "hand.R", "upper_arm.L", "forearm.L", "hand.L", "thigh.L", "shin.L", "thigh.R", "shin.R" }

local function addWorldRotation(b: Bone, rw: CFrame)
	local t = b.Transform
	local p = b.TransformedWorldCFrame.Rotation * t.Rotation:Inverse()
	b.Transform = CFrame.new(t.Position) * (p:Inverse() * rw * p * t.Rotation)
end
local function addWorldOffset(b: Bone, v: Vector3)
	local t = b.Transform
	local p = b.TransformedWorldCFrame.Rotation * t.Rotation:Inverse()
	b.Transform = CFrame.new(p:Inverse() * v) * t
end
local function aim(b: Bone, from: Vector3, to: Vector3, w: number)
	if from.Magnitude < 1e-3 or to.Magnitude < 1e-3 then
		return
	end
	local f, t = from.Unit, to.Unit
	local axis = f:Cross(t)
	if axis.Magnitude > 1e-4 then
		addWorldRotation(b, CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(f:Dot(t), -1, 1)) * w))
	end
end
-- แขน/ขา 2 ท่อนไปถึงเป้า: pole = ทิศที่ศอก/เข่าชี้
local function twoBone(up: Bone, low: Bone, tip: Bone, target: Vector3, pole: Vector3, w: number)
	local S, E, H = up.TransformedWorldCFrame.Position, low.TransformedWorldCFrame.Position, tip.TransformedWorldCFrame.Position
	local a, b = (E - S).Magnitude, (H - E).Magnitude
	local to = target - S
	local d = math.clamp(to.Magnitude, math.abs(a - b) + 0.1, (a + b) * 0.995)
	local dir = to.Unit
	local T = S + dir * d
	local side = pole - dir * pole:Dot(dir)
	side = if side.Magnitude > 1e-3 then side.Unit else Vector3.yAxis
	local x = (a * a - b * b + d * d) / (2 * d)
	local e2 = S + dir * x + side * math.sqrt(math.max(0, a * a - x * x))
	aim(up, E - S, e2 - S, w)
	E, H = low.TransformedWorldCFrame.Position, tip.TransformedWorldCFrame.Position
	aim(low, H - E, T - E, w)
end

local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

local function runGiant(m: Model)
	local bones: { [string]: Bone } = {}
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("Bone") and not bones[d.Name] then
			bones[d.Name] = d
		end
	end
	local mem: { [Bone]: { base: CFrame, wrote: CFrame } } = {}
	local feet: { [string]: Vector3 } = {}
	-- เริ่มเง้อหน้า = แหวกสังกะสีหลังคาพร้อมกัน (เช็กค่าที่มีอยู่แล้วด้วยเผื่อผู้เล่น Rejoin กลางจังหวะแหวกหลังคา)
	local function triggerPeer()
		local pt = m:GetAttribute("PeerT0")
		if type(pt) == "number" then
			local px = m:GetAttribute("PeerX")
			local pd = m:GetAttribute("PeerDur")
			partRoof(
				pt + LAG,
				if type(px) == "number" then px else m:GetPivot().Position.X,
				if type(pd) == "number" then pd else 6
			)
		end
	end
	m:GetAttributeChangedSignal("PeerT0"):Connect(triggerPeer)
	if type(m:GetAttribute("PeerT0")) == "number" then
		triggerPeer()
	end
	local conn: RBXScriptConnection
	conn = RunService.PreSimulation:Connect(function()
		if not m:IsDescendantOf(Workspace) then
			conn:Disconnect()
			return
		end
		local t = now() - LAG
		local bow = 0
		local bt0 = m:GetAttribute("BowT0")
		if type(bt0) == "number" then
			local k = smooth((t - bt0) / math.max(0.1, m:GetAttribute("BowDur") or 1))
			bow = if m:GetAttribute("BowDir") == -1 then 1 - k else k
		end
		local handW, handAt = 0, Vector3.zero
		local ht0 = m:GetAttribute("HandT0")
		if type(ht0) == "number" then
			local drag, hold = m:GetAttribute("HandDrag") or 1, m:GetAttribute("HandHold") or 0.5
			local el = t - ht0
			handW = smooth((el + 1.0) / 1.0) * smooth((drag + hold + 1.0 - el) / 1.0)
			local k = smooth(el / drag)
			local x0, x1 = m:GetAttribute("HandX0") or 0, m:GetAttribute("HandX1") or 0
			-- ก่อนแตะ / หลังยก: มือลอยเหนือหลังคา
			local lift = 6 * (1 - smooth((el + 0.35) / 0.35) * smooth((drag + hold - el) / 0.35 + 0.0))
			handAt = Vector3.new(x0 + (x1 - x0) * k, (m:GetAttribute("HandY") or 12.5) + lift, m:GetAttribute("HandZ") or 14)
		end
		local peer = 0
		local pt0 = m:GetAttribute("PeerT0")
		if type(pt0) == "number" then
			local pd = m:GetAttribute("PeerDur") or 5
			local el = t - pt0
			peer = smooth(el / 1.6) * smooth((pd - el) / 0.9) -- ลงมา 1.6 วิ ค้าง แล้วถอยกลับ 0.9 วิ
		end
		if bow <= 0.001 and handW <= 0.001 and peer <= 0.001 then
			-- ท่าเดินปกติ: ปล่อยให้ Animator คุมทั้งหมด (คืนท่าเดิมครั้งเดียว)
			if next(mem) ~= nil then
				for b, r in pairs(mem) do
					if b.Transform:FuzzyEq(r.wrote, 1e-4) then
						b.Transform = r.base
					end
				end
				table.clear(mem)
				table.clear(feet)
			end
			return
		end
		-- ท่าเดิมของเฟรมนี้ (Animator ไม่ได้เขียนใหม่ = ใช้ค่าที่จำไว้)
		for _, n in ipairs(ORDER) do
			local b = bones[n]
			if b then
				local r = mem[b]
				if not r then
					r = { base = b.Transform, wrote = b.Transform }
					mem[b] = r
				elseif not b.Transform:FuzzyEq(r.wrote, 1e-4) then
					r.base = b.Transform
				end
				b.Transform = r.base
			end
		end
		local pv = m:GetPivot()
		local right, look = pv.RightVector, pv.LookVector
		-- ทิศหน้าของหัวในพิกัดกระดูก head (วัดจากท่าปกติของเฟรมนี้ = หน้าหันไปทางตัว) ใช้ตอนเงยหน้ามองเข้าร้าน
		local headB = bones.head
		local faceLocal = if headB then headB.TransformedWorldCFrame.Rotation:VectorToObjectSpace(look) else look
		-- เท้าอยู่ที่เดิม สะโพกลดลง เข่างอไปข้างหน้า
		for _, s in ipairs({ "L", "R" }) do
			local f = bones["foot." .. s]
			if f then
				feet[s] = f.TransformedWorldCFrame.Position
			end
		end
		local hips = bones.hips
		if hips then
			addWorldOffset(hips, Vector3.new(0, -DROP * bow, 0) - look * (1.0 * bow))
		end
		for _, n in ipairs({ "spine", "chest", "neck", "head" }) do
			local b = bones[n]
			if b then
				addWorldRotation(b, CFrame.fromAxisAngle(right, math.rad(BEND[n]) * bow))
			end
		end
		-- เง้อหน้ามามองทางช่องหลังคาที่แหวก: อกหันให้หัวพุ่งไปที่เป้า -> เลื่อนทั้งตัวให้หัวถึงเป้า -> หน้ามองลงในร้าน
		if peer > 0.001 and hips and headB and bones.chest then
			local chestB = bones.chest
			local target = Vector3.new(m:GetAttribute("PeerX") or pv.Position.X, PEER_HEAD.Y, PEER_HEAD.Z)
			local C = chestB.TransformedWorldCFrame.Position
			aim(chestB, headB.TransformedWorldCFrame.Position - C, target - C, peer)
			local shift = (target - headB.TransformedWorldCFrame.Position) * peer
			if shift.Magnitude > PEER_MAX_SHIFT then
				shift = shift.Unit * PEER_MAX_SHIFT
			end
			addWorldOffset(hips, shift)
			local face = headB.TransformedWorldCFrame.Rotation:VectorToWorldSpace(faceLocal)
			aim(headB, face, (look * PEER_LOOK_FWD - Vector3.yAxis).Unit, peer)
		end
		-- ขา: ทำหลังสุด (สะโพกอาจเลื่อนตอนเง้อหน้า) เท้าอยู่ที่เดิม
		for _, s in ipairs({ "L", "R" }) do
			local th, sh, f = bones["thigh." .. s], bones["shin." .. s], bones["foot." .. s]
			if th and sh and f and feet[s] then
				local out = right * (if s == "R" then 0.35 else -0.35)
				twoBone(th, sh, f, feet[s], look + out, 1)
			end
		end
		-- แขนสองข้างยันพื้นข้างหน้า (ไม่งั้นแขนกางไปข้างหลังเหมือนปีก) · เง้อหน้า = ยันไกลขึ้นไปทางร้าน
		for _, s in ipairs({ "L", "R" }) do
			local up, low, tip = bones["upper_arm." .. s], bones["forearm." .. s], bones["hand." .. s]
			if up and low and tip then
				local side = if s == "R" then 1 else -1
				local to = pv:PointToWorldSpace(Vector3.new(side * 13, 5, -11 - 8 * peer))
				twoBone(up, low, tip, to, right * side - look * 0.4, math.max(bow, peer))
			end
		end
		-- รอยต่อแผ่นหลังคาที่แหวก (แผ่นห่างกัน 5 วางที่ x = -15..15 รอยต่อ = ±2.5, ±7.5, ±12.5) ตรงกับ partRoof
		local seamX = 0
		if peer > 0.001 then
			local px = m:GetAttribute("PeerX")
			px = if type(px) == "number" then px else pv.Position.X
			seamX = math.clamp(math.floor(px / 5) * 5 + 2.5, -12.5, 12.5)
		end
		if handW > 0 then
			local up, low, tip = bones["upper_arm.R"], bones["forearm.R"], bones["hand.R"]
			if up and low and tip then
				-- เง้อหน้า: มือขวาย้ายไปวางหลังคาฝั่งขวาของมัน (-X) ข้างช่อง
				local to = handAt:Lerp(Vector3.new(seamX - PEER_HAND_OUT, PEER_HAND_Y, PEER_HAND_Z), peer)
				twoBone(up, low, tip, to, Vector3.new(0, 1, 0) + right * 0.5, handW)
				if peer > 0.001 then
					aim(tip, tip.TransformedWorldCFrame.UpVector, (look - Vector3.yAxis * PEER_FINGER_DOWN).Unit, peer)
				end
			end
		end
		if peer > 0.001 then -- มือซ้ายวางหลังคาฝั่งซ้ายของมัน (+X) ข้างช่อง = สองมือคร่อมช่องที่แหวก
			local up, low, tip = bones["upper_arm.L"], bones["forearm.L"], bones["hand.L"]
			if up and low and tip then
				local to = Vector3.new(seamX + PEER_HAND_OUT, PEER_HAND_Y, PEER_HAND_Z)
				twoBone(up, low, tip, to, Vector3.new(0, 1, 0) - right * 0.5, peer)
				aim(tip, tip.TransformedWorldCFrame.UpVector, (look - Vector3.yAxis * PEER_FINGER_DOWN).Unit, peer)
			end
		end
		for b, r in pairs(mem) do
			r.wrote = b.Transform
		end
	end)
end
CollectionService:GetInstanceAddedSignal("GiantGhost"):Connect(function(m)
	if m:IsA("Model") and m:IsDescendantOf(Workspace) then
		runGiant(m)
	end
end)
for _, m in ipairs(CollectionService:GetTagged("GiantGhost")) do
	if m:IsA("Model") and m:IsDescendantOf(Workspace) then
		runGiant(m)
	end
end

-- ---------------------------------------------------------------- เชื่อมต่อ
local remote = remotes:WaitForChild("BigFX", 60)
if remote and remote:IsA("RemoteEvent") then
	remote.OnClientEvent:Connect(function(kind: string, a: any, b: any, c: any, d: any, e: any, f: any)
		local my = token
		if kind == "steps" then
			for _, st in ipairs(a) do
				local wait = st.t + LAG - now()
				if wait > -0.3 then
					task.delay(math.max(0, wait), function()
						if token == my then
							step(st.p)
						end
					end)
				end
			end
		elseif kind == "cry" then
			cry(a, b, c or 1)
		elseif kind == "breath" then
			breath(a, b, c, d, e)
		elseif kind == "hand" then
			task.delay(math.max(0, a + LAG - now()), function()
				if token == my then
					hand(a + LAG, b, c, d, e, f)
				end
			end)
		elseif kind == "slam" then
			task.delay(LAG, function()
				if token == my then
					ShopFX.RoofSlam(a, b)
				end
			end)
		elseif kind == "stop" then
			token += 1
		end
	end)
end
