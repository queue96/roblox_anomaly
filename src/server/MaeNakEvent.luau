--!strict
-- MaeNakEvent.luau (ModuleScript ฝั่ง Server) — ผีใหญ่แม่นาค (ผู้ใช้ 2026-12-13)
--   รับมือเหมือนผีใหญ่ทุกตัว = ปิดแผงร้าน + ดับไฟ (ตรวจแบบ BigEvents) + ถอยไปหลังร้าน
--   แขนยาวเหมือนงู (ผู้ใช้ 2026-12-13 วาดภาพ: "พันรอบแผงเหมือนงูรัด เพิ่มความดุเดือด"):
--     1) แขนข้ามถนนมาพันรอบเพิงทั้งหลัง 2 รอบ (หัวงู = มือ วิ่งพันเร็วมาก) แล้วรัด: สังกะสีลั่น จอสั่น ฝุ่นร่วง แผงยุบ
--     2) ปลายแขนลอดช่องเหนือแผงเข้ามา เลื้อยส่ายเหมือนงูทั่ว "2 ใน 3 ด้านหน้า" ของร้าน ตัวแขนที่เลื้อยผ่านทิ้งเป็นวง
--        เห็นคนในโซน = พุ่งฉก (เร็วกว่าคนเดิน) · โดนมือหรือตัวแขนในร้าน = คว้า (fault "Grab")
--     3) แขนหดกลับตามทางที่เลื้อยมา แล้วคลายรอบเพิง
--   โซนปลอดภัย = หลังร้าน (HumanoidRootPart z >= SAFE_Z) แขนเลื้อยไม่เกิน REACH_Z
--   Warn   เด็กร้องไกลๆ + ไฟเสาหน้าร้านดับวูบ -> ผู้หญิงอุ้มห่อผ้าแว่บใกล้ขึ้นทีละช่วงกลางถนน + เพลงกล่อมลูก
--   Leave  เธอแว่บไกลออกไป เพลงจาง -> รอด = มะนาว 1 ลูกบนเคาน์เตอร์ (ค้างทั้งคืน ล้างตอนเริ่มคืนใหม่)
--   ภาพทั้งหมด (แขน ขดรอบเพิง แผงยุบ ของล้ม จอสั่น ฝุ่น เสียง) = client/MaeNakFX (Remotes.BigFX "nk_*" + attribute กลุ่ม)
--   server เดินหัวงูในร้าน เก็บทางที่เลื้อย (trail) และตรวจการคว้า
--   ตัวผู้หญิง: ServerStorage.GhostTemplates.MaeNak (โมเดลใหม่ ถ้ามี) ไม่งั้น ghost_mae_nak เดิม (ผีฉากที่ตัดแล้ว) เป็นร่างชั่วคราว
--   ห้ามมีเลือด/แผล/ภาพเด็ก (กฎข้อ 0): ห่อผ้าไม่เห็นหน้า แขนแค่ยาวผิดธรรมชาติ ความดุมาจากแรงรัด เสียง จังหวะ
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local GhostNPC = require(script.Parent:WaitForChild("GhostNPC"))
local AnomalyBook = require(script.Parent:WaitForChild("AnomalyBook")) :: any
local MaeNakPath = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MaeNakPath"))

local MaeNak = {}

MaeNak.Time = { warn = 20, danger = 56, leave = 12 }

-- เพลงกล่อมลูก: ผู้ใช้กำลังหาไฟล์ (2026-12-13) ใส่ rbxassetid ที่นี่เมื่ออัปโหลดแล้ว · ว่าง = ใช้เสียงแม่นาคเดิมวนแทน
MaeNak.LullabyId = "rbxassetid://76676091976348" -- MaeNak_Lullaby (อัปโหลด 2026-12-13 ไฟล์ assets/sounds/maenak/upload/MaeNak_Lullaby.mp3)
local LULLABY_FALLBACK = "rbxassetid://94253655567417" -- SoundBank Ghost_MaeNak

-- ---------------------------------------------------------------- ผังร้าน (วัดใน Studio 2026-12-13)
-- เพิง x ±17.7, z 5.5..29.5 · แผง z 8.2 (ปิด: ล่าง 1.25 บน 10.75, หลังคา 12.0 -> ช่องเหนือแผง ~1.2 studs)
-- เคาน์เตอร์ |x| < 7, z 11.2..14.8 ผิวบน 5.85 · พื้นร้าน ~2.6 · ถนน z -8..-16 พื้น 1.9 · สะพานไฟ (-14.2, 18)
local GAP_Y = 11.35 -- แขนลอดช่องเหนือแผงที่ความสูงนี้
local COUNTER = { x = 7.2, z0 = 11.0, z1 = 15.0, top = 5.85 }
-- ขดในร้าน (shared/MaeNakPath): ขดคดเคี้ยวเต็มพื้นที่ตั้งแต่หน้าแผงถึง z ~25 = ที่ปลอดภัยเหลือแถบชิดผนังหลัง
local FILL_TIME = 26 -- วิ: ขดเต็มร้านภายในเท่านี้ (เหลือค้าง ~9 วิก่อน armOut ให้มือตามล่าคนที่ขยับ)
local V_FILL = 8 -- studs/วิ ขั้นต่ำ หัวงูค่อยๆ คืบไปตามขด (ผู้ใช้ 2026-12-13: โทนแอบซ่อนแบบกระสือ ไม่แอ็กชันแบบเสือสมิง)
local V_OUT = 45 -- studs/วิ หดกลับ
local ROAD_Z = -15

-- เส้นเวลาช่วง Danger (วินาทีนับจากเริ่ม Danger)
local T = {
	rattle = 0.8,
	scrape = 2.0,
	coil = 3.4, -- เริ่มพันรอบเพิง
	coilDur = 9, -- พันครบ 3 รอบ (ค่อยๆ เลื้อยพัน ไม่ฟาดเร็ว)
	armIn = 12.8, -- หัวงูลอดช่องเหนือแผง แล้วขดเต็มร้าน (~30 วิ ตาม FILL_TIME)
	armOut = 48, -- ค้างอยู่เงียบๆ จนถึงตรงนี้ (~5 วิหลังขดเต็มร้าน) แล้วหดกลับ
}
local SQUEEZE_AT = {
	4.6,
	5.8,
	7.0,
	8.0,
	9.0,
	9.9,
	10.8,
	13.5,
	16.5,
	19.0,
	21.5,
	24.0,
	26.5,
	29.0,
	31.5,
	33.5,
	35.0,
	36.5,
	38.0,
	39.3,
	40.5,
	41.6,
	42.6,
	43.5,
} -- จังหวะรัดเพิง (ถี่ขึ้นตอนขดเต็มร้าน)

local remotes = ReplicatedStorage:WaitForChild("Remotes")

-- ---------------------------------------------------------------- มะนาวที่ทิ้งไว้ (ค้างทั้งคืน)
local function leftovers(): Folder
	local f = Workspace:FindFirstChild("MaeNakLeftovers")
	if not f then
		f = Instance.new("Folder")
		f.Name = "MaeNakLeftovers"
		f.Parent = Workspace
	end
	return f :: Folder
end

function MaeNak.ResetNight()
	local f = Workspace:FindFirstChild("MaeNakLeftovers")
	if f then
		f:Destroy()
	end
end

local function leaveLime()
	local env = Workspace:FindFirstChild("MapEnvironment")
	local shack = env and env:FindFirstChild("ShackStructure")
	local counter = shack and shack:FindFirstChild("CounterTable", true) :: BasePart?
	local top = COUNTER.top
	local cz = 13
	if counter and counter:IsA("BasePart") then
		top = counter.Position.Y + counter.Size.Y / 2
		cz = counter.Position.Z
	end
	-- ฝั่งขวาของเคาน์เตอร์ (เลี่ยงปี๊บเงิน x -1.5 / กระดานชนวน -2.2 / สมุด -3.5 / ตะเกียง 6.0)
	local x = 2.6 + math.random() * 1.6
	local lime = Instance.new("Part")
	lime.Name = "Lime"
	lime.Shape = Enum.PartType.Ball
	lime.Size = Vector3.new(0.42, 0.42, 0.42)
	lime.Color = Color3.fromRGB(118, 158, 62)
	lime.Material = Enum.Material.SmoothPlastic
	lime.Anchored = true
	lime.CanCollide = false
	lime.CanTouch = false
	lime.CanQuery = false
	lime.CastShadow = false
	lime.CFrame = CFrame.new(x, top + 0.2, cz - 0.6 + math.random() * 0.8)
	local mesh = Instance.new("SpecialMesh") -- มะนาวรีเล็กน้อย
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Scale = Vector3.new(1.18, 1, 1)
	mesh.Parent = lime
	lime.Parent = leftovers()
end

-- ---------------------------------------------------------------- ตัวผู้หญิง
-- โมเดลใหม่ (2026-12-13 Hy3D -> tools/blender/maenak_prep.py + maenak_pose.py -> assets/models/MaeNak/upload/MaeNak.fbx)
--   v2 (2026-12-17): Hy3D_textured_00026 -> maenak_prep.py + maenak_v2.py (ชุดน้ำตาลหม่นเข้ม ล้างคราบแดง ท่ายื่นมือหน้าอก)
--     -> assets/models/MaeNak/v2/upload/MaeNak.glb = Model 92030319540459 · แม่แบบมีห่อผ้าลูก Prop_Baby (ก๊อปจาก ghost_mae_nak)
--     วางระหว่างมือ ในโมเดลเดียวกัน (ทุกชิ้น Anchored ย้ายตาม PivotTo) · ตัว v1 เก็บที่ ServerStorage.ArchivedPlaceholders.MaeNak_v1_*
--   Import 3D แล้ววางที่ ServerStorage.GhostTemplates.MaeNak (ไม่มีกระดูก ไม่ต้องมี RootPart)
--   ไฟล์สูง 5.9 เท้าที่ origin หน้าหัน -Z แต่ Import 3D อาจใหญ่ 100 เท่า / จุดหมุนอยู่กลางตัว -> normalize ให้ทุกครั้งที่เกิด
--   หน้าไม่หัน -Z = ตั้ง attribute FaceYaw (องศา) ที่แม่แบบ
local WOMAN_H = 5.9
local function normalize(m: Model)
	local cf, size = m:GetBoundingBox()
	if size.Y > 0.01 and math.abs(size.Y - WOMAN_H) > 0.05 then
		m:ScaleTo(m:GetScale() * WOMAN_H / size.Y)
		cf, size = m:GetBoundingBox()
	end
	local yaw = m:GetAttribute("FaceYaw")
	local feet = CFrame.new(cf.X, cf.Y - size.Y / 2, cf.Z)
		* CFrame.Angles(0, math.rad(if type(yaw) == "number" then yaw else 0), 0)
	-- ชิ้นใหญ่สุด = PrimaryPart (จุดเกาะเพลงกล่อมลูก) · ตั้ง PrimaryPart ก่อน แล้วค่อยตั้งจุดหมุนผ่าน PivotOffset
	--   (ตั้ง PrimaryPart ทีหลัง = จุดหมุนกลับไปกลางชิ้น ตัวจมดินครึ่งตัว: เจอตอนทดสอบ 2026-12-13)
	local main: BasePart? = nil
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and (not main or d.Size.Magnitude > main.Size.Magnitude) then
			main = d
		end
	end
	if main then
		m.PrimaryPart = m.PrimaryPart or main
		local pp = m.PrimaryPart :: BasePart
		pp.PivotOffset = pp.CFrame:ToObjectSpace(feet)
	else
		m.WorldPivot = feet
	end
	-- กระดูก head ให้จอผีหลอก (JumpscareController เล็งกระดูกชื่อ head)
	if main and not m:FindFirstChild("head", true) then
		local b = Instance.new("Bone")
		b.Name = "head"
		b.Parent = main
		b.WorldCFrame = feet * CFrame.new(0, WOMAN_H * 0.91, -0.15)
	end
end

local function spawnWoman(): Model?
	local gt = ServerStorage:FindFirstChild("GhostTemplates")
	local name = if gt and gt:FindFirstChild("MaeNak") then "MaeNak" else "ghost_mae_nak"
	local m = GhostNPC.Spawn(name, CFrame.new(0, -200, 0), if name == "ghost_mae_nak" then "nak_cradle" else nil)
	if m then
		if name == "MaeNak" then
			normalize(m)
			m:PivotTo(CFrame.new(0, -200, 0))
		end
		m.Name = "MaeNak"
		m:SetAttribute("GhostName", name)
	end
	return m
end

-- จุดไหล่ขวาในพิกัดตัว (กระดูกไหล่ ถ้ามี / ไม่งั้นประมาณจากความสูง)
local function shoulderLocal(m: Model): Vector3
	local pivot = m:GetPivot()
	for _, n in ipairs({ "upper_arm.R", "shoulder.R", "UpperArm.R", "RightUpperArm" }) do
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("Bone") and d.Name == n then
				return pivot:PointToObjectSpace(d.WorldPosition)
			end
		end
	end
	-- ไม่มีกระดูก (โมเดลใหม่): ไหล่ขวาวัดจาก T-pose ก่อนจัดท่า |x| 0.72 สูง 4.62 จาก 5.9 (tools/blender/maenak_pose.py)
	local _, size = m:GetBoundingBox()
	return Vector3.new(0.72, size.Y * 0.78, 0)
end

-- ---------------------------------------------------------------- รัน
-- h = ตัวช่วยจาก BigEvents (groundAt, shutterClosed, activePlayers, checkOutside, lightsOn, grace, fade)
function MaeNak.Run(kind: string, _plan: any, ctx: any, group: Model, h: any): { [string]: any }
	local fx = remotes:FindFirstChild("BigFX") :: RemoteEvent
	local props = Workspace:FindFirstChild("InteractiveProps")
	local door = props and props:FindFirstChild("ShutterDoor") :: BasePart?
	local doorZ = if door then door.Position.Z else 8.2
	local entryX = (math.random() - 0.5) * 12
	local entry = Vector3.new(entryX, GAP_Y, doorZ + 0.3)
	local standX = entryX * 0.35
	local env = Workspace:FindFirstChild("MapEnvironment")
	local grove = env and env:FindFirstChild("BananaGrove") :: Model?
	local grovePos = if grove then grove:GetBoundingBox().Position else Vector3.new(10.5, 4, 24)
	local shack = env and env:FindFirstChild("ShackStructure") :: Model?
	local scf, ssz = CFrame.new(0, 10.5, 17.5), Vector3.new(35.4, 17.6, 24)
	if shack then
		scf, ssz = shack:GetBoundingBox()
	end

	group:SetAttribute("Kind", kind)
	group:SetAttribute("ArmActive", false)
	group:SetAttribute("ArmEntry", entry)
	-- ขดรอบเพิง (client วาด): กรอบเพิง + จำนวนรอบ + เวลา
	-- ขอบหน้าของขด = ชิดหน้าแผง (รัดแผงจริงๆ) ไม่ใช่ขอบชายคา · ขอบหลัง/ข้าง = กรอบเพิง
	local front, back = doorZ - 0.6, scf.Z + ssz.Z / 2
	group:SetAttribute("CoilCenter", Vector3.new(scf.X, 0, (front + back) / 2))
	group:SetAttribute("CoilHalf", Vector3.new(ssz.X / 2, 0, (back - front) / 2))
	group:SetAttribute("CoilTurns", 3) -- ผู้ใช้ 2026-12-13: "พันรอบร้าน 3 ชั้น"
	group:SetAttribute("CoilDur", T.coilDur)

	local woman = spawnWoman()
	local shoulderOff = Vector3.new(0.55, 4.8, -0.1)
	if woman then
		woman.Parent = group
		shoulderOff = shoulderLocal(woman)
	end
	local function standAt(x: number, z: number)
		if not woman then
			return
		end
		local feet = Vector3.new(x, h.groundAt(x, z), z)
		local look = Vector3.new(entryX - x, 0, doorZ - z)
		look = if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis
		local cf = CFrame.lookAt(feet, feet + look)
		woman:PivotTo(cf)
		group:SetAttribute("ArmShoulder", cf:PointToWorldSpace(shoulderOff))
	end
	-- ผีผมแยกชิ้น: โผล่/หายแบบกะพริบ ไม่จางครึ่งๆ (เฟดเฉพาะ woman ไม่แตะ LullabyWall ที่ซ่อนอยู่หลังผนัง)
	local function show(on: boolean)
		if woman then
			h.fade(woman, if on then 0 else 1, 0)
		end
	end
	show(false)
	group.Parent = Workspace:FindFirstChild("AnomalyProps") or Workspace

	-- เพลงกล่อมลูก วนจากตัวเธอ (ได้ยินกันทุกคน 3D)
	local lullaby: Sound? = nil
	local root = woman and (woman:FindFirstChild("RootPart") or woman.PrimaryPart) :: BasePart?
	if root then
		local s = Instance.new("Sound")
		s.Name = "Lullaby"
		s.SoundId = if MaeNak.LullabyId ~= "" then MaeNak.LullabyId else LULLABY_FALLBACK
		s.Looped = true
		s.Volume = 0
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance = 10
		s.RollOffMaxDistance = 140
		local sfx = SoundService:FindFirstChild("SFX")
		if sfx and sfx:IsA("SoundGroup") then
			s.SoundGroup = sfx
		end
		-- ก้องเหมือนร้องมาจากกลางทุ่งมืดๆ (ผู้ใช้ 2026-12-13: "เพิ่มความก้องของเสียงร้องเพลงกล่อมลูก")
		--   ลดลงนิดหนึ่งตามที่ผู้ใช้ขอ (เดิม DecayTime 5.5 Wet +1 / echo Feedback 0.38 Wet -7)
		local rv = Instance.new("ReverbSoundEffect")
		rv.DecayTime = 3.8
		rv.Density = 1
		rv.Diffusion = 1
		rv.DryLevel = -1
		rv.WetLevel = -2.5
		rv.Priority = 1
		rv.Parent = s
		local echo = Instance.new("EchoSoundEffect")
		echo.Delay = 0.42
		echo.Feedback = 0.3
		echo.DryLevel = 0
		echo.WetLevel = -11
		echo.Priority = 2
		echo.Parent = s
		s.Parent = root
		s:Play() -- เริ่มเงียบ (Volume 0) แล้ว lullabyTo ค่อยๆ ดังขึ้นตอนเธอโผล่ (เดิมลืม Play = ไม่มีเสียงเลย)
		lullaby = s
	end
	-- ขดเต็มร้าน: เสียงร้องย้ายจากถนนมาดังหลังผนังหลังตรงที่คนเบียดอยู่ (แขนอยู่ข้างหน้า เสียงร้องอยู่ข้างหลังหัว)
	--   ผู้ใช้ 2026-12-13 เลือกไอเดียนี้ · ใช้เสียงชุดที่ 2 เริ่มตรงจังหวะเดียวกันแล้วค่อยๆ สลับ (ถนนเบาลง หลังผนังดังขึ้น)
	--   เสียง Roblox แยกได้แค่ซ้าย-ขวา ไม่รู้หน้า-หลัง (ผู้ใช้ทดสอบ: "ยังไม่ย้ายไปด้านหลังเลย" ทั้งที่ย้ายจริง)
	--   -> ให้อยู่ชิดผนังหลังห่างหัว ~2 studs เสียงแห้ง ใกล้ ดังขึ้น + เดินช้าๆ ไปซ้าย-ขวาตามแนวผนัง = ได้ยินเสียงร้องเดินผ่านหลังหูจากข้างหนึ่งไปอีกข้าง
	local lullabyWall: Sound? = nil
	local wallOn = false
	local lullVol = 0
	local function lullabyTo(vol: number, t: number)
		lullVol = vol
		local on = if wallOn then lullabyWall else lullaby
		local off = if wallOn then lullaby else lullabyWall
		if on and on.Parent then
			TweenService:Create(on, TweenInfo.new(t), { Volume = vol }):Play()
		end
		if off and off.Parent then
			TweenService:Create(off, TweenInfo.new(t), { Volume = 0 }):Play()
		end
	end
	local function lullabyBehind(pos: Vector3?, t: number)
		local src = lullaby
		if not src then
			return
		end
		if pos and not lullabyWall then
			local part = Instance.new("Part")
			part.Name = "LullabyWall"
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.Transparency = 1
			part.Size = Vector3.one * 0.2
			local x0 = math.clamp(pos.X - 8, -15, 15)
			local x1 = math.clamp(pos.X + 8, -15, 15)
			part.Position = Vector3.new(x0, pos.Y, pos.Z)
			part.Parent = group
			-- เดินไป-กลับตามแนวผนังหลัง (8 วิต่อเที่ยว) เสียงจึงเลื่อนจากหูข้างหนึ่งไปอีกข้าง
			TweenService:Create(
				part,
				TweenInfo.new(8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
				{ Position = Vector3.new(x1, pos.Y, pos.Z) }
			):Play()
			local w = src:Clone()
			w.Volume = 0
			w.RollOffMinDistance = 3
			w.RollOffMaxDistance = 60
			local rv = w:FindFirstChildOfClass("ReverbSoundEffect")
			if rv then
				rv.DecayTime = 0.9 -- ชิดตัว: แห้ง ก้องน้อย (ต่างจากกลางทุ่งชัดๆ)
				rv.WetLevel = -14
			end
			local echo = w:FindFirstChildOfClass("EchoSoundEffect")
			if echo then
				echo.WetLevel = -30
			end
			local eq = Instance.new("EqualizerSoundEffect") -- หลังผนังสังกะสีบางๆ: ทึบนิดเดียว
			eq.LowGain = 1
			eq.MidGain = 0
			eq.HighGain = -3
			eq.Priority = 3
			eq.Parent = w
			w.Parent = part
			w.TimePosition = src.TimePosition
			w:Play()
			lullabyWall = w
		end
		wallOn = pos ~= nil
		lullabyTo(lullVol, t)
	end

	-- ตรวจกติกาตลอด Danger: ผิดครั้งแรก = จบ
	local faults: { [Player]: string } = {}
	local fainted: { [Player]: boolean } = {}
	local team: string? = nil
	local caught = false
	local checking = false
	local checkFrom = 0

	-- ---------------------------------------------------------------- ขดในร้าน (server เป็นเจ้าของ client วาดตาม)
	-- หัวงูเลื้อยไปตามทาง shared/MaeNakPath (ขดคดเคี้ยวเต็มร้าน สุ่มใหม่ทุกครั้ง) ที่ระยะ armS · ตัวแขน = ทางตั้งแต่ช่องถึง armS
	--   client สร้างเส้นเดียวกันจากจุดคุมใน PathCtl
	local ctl = MaeNakPath.Generate(entry, math.random(1, 2 ^ 30))
	local path = MaeNakPath.FromCtl(entry, ctl)
	group:SetAttribute("PathCtl", ctl)
	-- ขดเต็มร้านภายใน ~FILL_TIME วิ ไม่ว่าทางสุ่มได้ยาวเท่าไร (ทางยาว ~320-360 studs)
	local vFill = math.max(V_FILL, path.len / FILL_TIME)
	local vOut = math.max(V_OUT, path.len / 5) -- หดในร้านเสร็จใน ~5 วิ แล้วคลายขดรอบเพิง 2.6 วิ ทันจบ Danger
	local armS = 0
	local armMode = "off" -- off / coil / fill / hold / out / unwind / yank
	local modeT0 = 0
	local seed = math.random() * 100
	local lastSend = 0
	local function setMode(m: string)
		armMode = m
		modeT0 = os.clock()
		group:SetAttribute("ArmMode", m)
		group:SetAttribute("ArmModeT0", Workspace:GetServerTimeNow())
		group:SetAttribute("ArmActive", m ~= "off")
	end
	local conn = RunService.Heartbeat:Connect(function(dt: number)
		if armMode == "off" or armMode == "coil" or armMode == "hold" then
			return
		end
		local el = os.clock() - modeT0
		if armMode == "unwind" then
			if el > 2.6 then
				setMode("off")
			end
			return
		end
		if armMode == "fill" then
			-- คืบช้าๆ เกือบสม่ำเสมอ (หยุดชะงักแป๊บๆ เหมือนกำลังคลำทาง) ไม่กระชาก
			local creep = 1 + 0.18 * math.sin(os.clock() * 1.3 + seed) + 0.22 * math.noise(os.clock() * 0.6, seed)
			armS = math.min(path.len, armS + vFill * math.max(0.25, creep) * dt)
			if armS >= path.len then
				group:SetAttribute("ArmS", armS)
				setMode("hold")
			end
		elseif armMode == "out" or armMode == "yank" then
			armS = math.max(0, armS - (if armMode == "yank" then vOut * 2 else vOut) * dt)
			if armS <= 0 then
				group:SetAttribute("ArmS", 0)
				setMode(if armMode == "out" then "unwind" else "off") -- หดในร้านเสร็จ = คลายขดรอบเพิง (client)
			end
		end
		if os.clock() - lastSend > 0.05 then
			lastSend = os.clock()
			group:SetAttribute("ArmS", armS)
		end
	end)

	-- ป้องกันคนเพิ่ง Rejoin/เกิดใหม่กลางช่วงขดแขนโดนคว้าทันทีที่ ShackSpawn (Z ≈ 21): ย้ายไปแถบปลอดภัยหลังร้าน + คุ้มครอง 3 วิ + ส่งคำเตือนซ้ำ
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local graceUntil: { [Player]: number } = {}
	local spawnConns: { RBXScriptConnection } = {}
	local function protectLateSpawn(p: Player, char: Model)
		if not group.Parent or caught then
			return
		end
		graceUntil[p] = os.clock() + 3.0
		if armMode == "fill" or armMode == "hold" then
			ctx.notice("Big_MaeNak_Danger", 8, { p })
			task.defer(function()
				local r = char:FindFirstChild("HumanoidRootPart") :: BasePart?
				if r and group.Parent and (armMode == "fill" or armMode == "hold") then
					local safeZ = math.max(path.lastZ + 2.4, 26.2)
					if r.Position.Z < safeZ and r.Position.Z > doorZ then
						r.CFrame = CFrame.new(math.clamp(r.Position.X, -8, 8), r.Position.Y, safeZ)
					end
				end
			end)
		end
	end
	local function hookSpawn(p: Player)
		table.insert(spawnConns, p.CharacterAdded:Connect(function(ch)
			protectLateSpawn(p, ch)
		end))
	end
	for _, p in ipairs(Players:GetPlayers()) do
		hookSpawn(p)
	end
	table.insert(spawnConns, Players.PlayerAdded:Connect(function(p)
		hookSpawn(p)
		if p.Character then
			protectLateSpawn(p, p.Character)
		end
	end))
	local function disconnectSpawns()
		for _, c in ipairs(spawnConns) do
			c:Disconnect()
		end
		table.clear(spawnConns)
	end
	local function isAborted(): boolean
		return (remotes ~= nil and remotes:GetAttribute("GameOver") == true)
			or ReplicatedStorage:GetAttribute("CutsceneRunning") == true
	end

	-- ตรวจ: ไฟ/แผง (ทั้งทีม) + คนนอกร้านสลบ + มือ/ตัวแขนในร้านโดนตัวใคร = คว้า
	task.spawn(function()
		while group.Parent and not caught and not isAborted() do
			task.wait(0.1)
			if not checking or os.clock() < checkFrom then
				continue
			end
			if h.lightsOn() then
				team = "Lights"
			elseif not h.shutterClosed() then
				team = "Shutter"
			end
			if team then
				for _, p in ipairs(h.activePlayers()) do
					faults[p] = team
				end
				caught = true
				break
			end
			h.checkOutside(ctx, fainted)
			if armS > 0.5 and (armMode == "fill" or armMode == "hold") then
				local head, lastIdx = MaeNakPath.At(path, armS)
				local nowChk = os.clock()
				for _, p in ipairs(h.activePlayers()) do
					if (graceUntil[p] or 0) > nowChk then
						continue
					end
					local c = p.Character
					local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
					if
						r
						and not fainted[p]
						and r.Position.Z > doorZ
						and (not ctx.insideShop or ctx.insideShop(r.Position))
					then
						local pp = Vector2.new(r.Position.X, r.Position.Z)
						local hit = (pp - Vector2.new(head.X, head.Z)).Magnitude < MaeNakPath.HEAD_R
						if not hit then
							for i = 1, lastIdx do
								local q = path.pts[i]
								if (pp - Vector2.new(q.X, q.Z)).Magnitude < MaeNakPath.BODY_R then
									hit = true
									break
								end
							end
						end
						if hit then
							faults[p] = "Grab"
							caught = true
							group:SetAttribute("GrabbedUserId", p.UserId)
							break
						end
					end
				end
			end
		end
	end)

	local function pause(sec: number): boolean
		local t0 = os.clock()
		while os.clock() - t0 < sec do
			task.wait()
			if caught or isAborted() then
				return false
			end
		end
		return true
	end

	-- ---------------------------------------------------------------- มือตามล่า (ช่วงขดค้าง hold)
	-- ผู้ใช้ 2026-12-13: ผู้เล่นไม่ได้อยู่นิ่ง -> แขนยกข้ามร้านมาคลำตามขอบแถบปลอดภัย จับการเคลื่อนไหว
	--   ใครขยับ (เร็วกว่า HUNT.moveSpd) = มือหยุดฟังแป๊บหนึ่ง แล้วเลื่อนไปหาคนนั้นที่ระดับหน้า ช้ากว่าคนเดิน
	--   ทุกคนยืนนิ่ง = มือลอยไปคลำทางที่ห่างจากทุกคน · มือนี้ "ไม่คว้าใคร" (หลอกเฉยๆ) ปลายนิ้วไม่เลยแนวลึกสุด + 0.6
	--   การคว้ายังเป็นกติกาเดิม (ตัวขด/หัวงูตามทาง) · server เลือกเป้าแล้วส่ง HuntTip ให้ client วาดแขนเอื้อม
	local HUNT = { v = 4.5, wander = 1.8, moveSpd = 2.5, memory = 2.5, listen = 0.7, y = 6.9, reach = 0.6 }
	local function huntLoop()
		local zBack = path.lastZ
		local endP = path.pts[#path.pts]
		local hx = math.clamp(endP.X, -14.5, 14.5)
		local hz = zBack - 2
		local sample: { [Player]: { pos: Vector3, t: number } } = {}
		local lastMove: { [Player]: number } = {}
		local lastX: { [Player]: number } = {}
		local target: Player? = nil
		local listenUntil = 0
		local wanderX, wanderAt = hx, 0
		local last = os.clock()
		local lastSend = 0
		while group.Parent and not caught and armMode == "hold" do
			task.wait()
			local now = os.clock()
			local dt = math.min(0.1, now - last)
			last = now
			-- ใครอยู่ในแถบชิดผนังหลัง + ใครเพิ่งขยับ (วัดระยะทุก 0.25 วิ: ตัวสั่นเล็กๆ ตอนยืนเฉยไม่นับ)
			local strip: { number } = {}
			for _, p in ipairs(h.activePlayers()) do
				local c = p.Character
				local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
				if
					r
					and not fainted[p]
					and r.Position.Z > zBack + 0.5
					and (not ctx.insideShop or ctx.insideShop(r.Position))
				then
					local pos = r.Position
					table.insert(strip, pos.X)
					lastX[p] = pos.X
					local sm = sample[p]
					if not sm then
						sample[p] = { pos = pos, t = now }
					elseif now - sm.t >= 0.25 then
						local d = Vector2.new(pos.X - sm.pos.X, pos.Z - sm.pos.Z).Magnitude
						if d / (now - sm.t) > HUNT.moveSpd then
							lastMove[p] = now
						end
						sample[p] = { pos = pos, t = now }
					end
				else
					sample[p] = nil
					lastX[p] = nil
					lastMove[p] = nil
				end
			end
			-- เป้า = คนที่ขยับล่าสุด (ภายใน memory วิ)
			local best, bestT = nil :: Player?, now - HUNT.memory
			for p, t in pairs(lastMove) do
				if t > bestT and lastX[p] then
					best, bestT = p, t
				end
			end
			if best ~= target then
				target = best
				if best then
					listenUntil = now + HUNT.listen -- ได้ยินแล้ว: หยุดฟังก่อน
				end
			end
			local phase, goalX
			local tx = target and lastX[target]
			if tx then
				goalX = tx
				phase = if now < listenUntil then "listen" else "hunt"
			else
				phase = "wander"
				if now >= wanderAt then
					wanderAt = now + 2.5 + math.random() * 1.5
					local bx, bd = wanderX, -1
					for _ = 1, 7 do
						local x = (math.random() * 2 - 1) * 14
						local dmin = 99
						for _, px in ipairs(strip) do
							dmin = math.min(dmin, math.abs(px - x))
						end
						if dmin > bd then
							bx, bd = x, dmin
						end
					end
					wanderX = bx
				end
				goalX = wanderX
			end
			local v = if phase == "hunt" then HUNT.v elseif phase == "wander" then HUNT.wander else 0
			hx = math.clamp(hx + math.clamp(goalX - hx, -v * dt, v * dt), -15, 15)
			local reach = if phase == "hunt" then HUNT.reach elseif phase == "listen" then 0.3 else 0
			hz += (zBack + reach - hz) * (1 - math.exp(-2.5 * dt))
			local y = HUNT.y + (if phase == "listen" then 0.45 else 0) + 0.15 * math.sin(now * 1.7)
			if now - lastSend > 0.05 then
				lastSend = now
				group:SetAttribute("HuntTip", Vector3.new(hx, y, hz))
				group:SetAttribute("HuntPhase", phase)
			end
		end
		group:SetAttribute("HuntTip", nil)
		group:SetAttribute("HuntPhase", nil)
	end

	-- ---------------------------------------------------------------- Warn
	local function warnPhase()
		-- ข้อความ: คนที่ยังไม่เคยรอดแม่นาค = บอกให้ถอยไปหลังร้านด้วย
		local newbies, vets = {}, {}
		for _, p in ipairs(Players:GetPlayers()) do
			if AnomalyBook.Count(p, "Big_" .. kind) == 0 then
				table.insert(newbies, p)
			else
				table.insert(vets, p)
			end
		end
		if #newbies > 0 then
			ctx.notice("Big_" .. kind .. "_Warn_New", MaeNak.Time.warn, newbies)
		end
		if #vets > 0 then
			ctx.notice("Big_" .. kind .. "_Warn", MaeNak.Time.warn, vets)
		end
		fx:FireAllClients("nk_omen", grovePos)
		task.wait(5)
		standAt(-58, ROAD_Z)
		show(true)
		lullabyTo(0.55, 3)
		task.wait(5)
		show(false)
		task.wait(0.5)
		standAt(-28, ROAD_Z)
		show(true)
		lullabyTo(0.75, 1.5)
		task.wait(4.5)
		show(false)
		task.wait(0.5)
		standAt(standX, ROAD_Z)
		show(true)
		lullabyTo(0.9, 1)
		task.wait(MaeNak.Time.warn - 15.5)
	end

	-- ---------------------------------------------------------------- Danger
	local function dangerPhase(): boolean
		checking = true
		checkFrom = os.clock() + h.grace
		ctx.notice("Big_MaeNak_Danger", 10) -- แทน "มันมาถึงแล้ว... อยู่เงียบๆ ในร้าน": คำสั่งชิดกำแพงหลังร้านสีแดง (ผู้ใช้ 2026-12-14)
		lullabyTo(0.4, 2) -- เบาลง: ให้ได้ยินแรงรัด/แขนชัด
		local t0 = os.clock()
		-- จังหวะรัดเพิง (แรงขึ้นเรื่อยๆ) ส่งให้ทุกเครื่องพร้อมกัน
		task.spawn(function()
			for i, at in ipairs(SQUEEZE_AT) do
				local w = at - (os.clock() - t0)
				if w > 0 then
					task.wait(w)
				end
				if
					caught
					or not group.Parent
					or armMode == "out"
					or armMode == "unwind"
					or (armMode == "off" and at > T.armIn)
				then
					return
				end
				fx:FireAllClients("nk_squeeze", math.clamp(0.35 + i / #SQUEEZE_AT * 0.75, 0, 1))
			end
		end)
		local function at(sec: number): boolean
			return pause(math.max(0, sec - (os.clock() - t0)))
		end
		if not at(T.rattle) then
			return false
		end
		fx:FireAllClients("nk_rattle", 2.4)
		if not at(T.scrape) then
			return false
		end
		fx:FireAllClients("nk_scrape", entry, 2.0)
		if not at(T.coil) then
			return false
		end
		if woman and woman:GetAttribute("GhostName") == "ghost_mae_nak" then
			GhostNPC.Play(woman, "nak_reach")
		end
		setMode("coil")
		if not at(T.coil + T.coilDur * 0.55) then
			return false
		end
		fx:FireAllClients("nk_rattle", 2.0)
		if not at(T.armIn) then
			return false
		end
		armS = 0
		setMode("fill")
		-- ฟ้าแลบ (client/LightningFX) ตอนแขนเลื้อยเข้ามาในร้าน + ตอนขดได้ครึ่งร้าน: คนไม่กล้าเปิดไฟฉายก็เห็นแขน (ผู้ใช้ 2026-12-13)
		local flashes = { T.armIn + 2.5, T.armIn + FILL_TIME * 0.5 }
		-- รอขดเต็มร้าน (หรือถึงเวลาหดกลับ)
		while armMode == "fill" and os.clock() - t0 < T.armOut do
			if not pause(0.1) then
				return false
			end
			if flashes[1] and os.clock() - t0 >= flashes[1] then
				table.remove(flashes, 1)
				fx:FireAllClients("flash", 1)
			end
		end
		-- ขดเต็มแล้ว ทุกคนเบียดอยู่ชิดผนังหลัง: กระซิบ + เคาะหลังผนังตรงกลุ่มคนนั้นพอดี (ไม่มีใคร = กลางผนัง)
		local sx, n = 0, 0
		for _, p in ipairs(h.activePlayers()) do
			local c = p.Character
			local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
			if r and r.Position.Z >= path.lastZ then
				sx += r.Position.X
				n += 1
			end
		end
		local wx = if n > 0 then math.clamp(sx / n, -15, 15) else 0
		fx:FireAllClients("nk_whisper", Vector3.new(wx, 5.2, 30.4))
		lullabyBehind(Vector3.new(wx, 6.6, 29.3), 2.5) -- ชิดผนังหลังด้านนอก (ผนังหลังอยู่ z 28.0-29.0 วัด 2026-12-13 คนพิงอยู่ ~27)
		lullabyTo(0.6, 2.5)
		if armMode == "hold" then
			task.spawn(huntLoop)
			task.delay(
				1.6,
				function() -- ฟ้าแลบตอนแขนยกข้ามร้านมาหา (มือเริ่มตามล่า)
					if not caught and armMode == "hold" then
						fx:FireAllClients("flash", 1)
					end
				end
			)
		end
		if not at(T.armOut) then
			return false
		end
		lullabyBehind(nil, 3) -- แขนหดกลับ: เสียงร้องกลับไปที่ตัวเธอบนถนน
		setMode("out")
		if not at(MaeNak.Time.danger) then
			return false
		end
		return not caught
	end

	warnPhase()
	local ok = (not isAborted()) and dangerPhase() and not caught and not isAborted()
	checking = false
	disconnectSpawns()

	if isAborted() and not caught then
		conn:Disconnect()
		fx:FireAllClients("nk_end")
		if group.Parent then
			group:Destroy()
		end
		return { ok = true, faults = faults, team = team, group = group }
	end

	if not ok then
		-- คว้าได้ / ไฟยังติด / แผงยังเปิด: แขนกระชากกลับ แล้วเธอหายไปหลังจอผีหลอก (ถ้าจบคืน/ธูปหมดล้างทันทีไม่ค้าง 4 วิทับคัทซีน)
		if armMode ~= "off" then
			setMode("yank")
		end
		fx:FireAllClients("nk_caught")
		lullabyTo(0, 0.4)
		task.spawn(function()
			local tClean = os.clock()
			while os.clock() - tClean < 4 do
				if isAborted() then
					break
				end
				task.wait(0.1)
			end
			conn:Disconnect()
			fx:FireAllClients("nk_end")
			if group.Parent then
				group:Destroy()
			end
		end)
		return { ok = false, faults = faults, team = team, group = group }
	end

	-- ---------------------------------------------------------------- Leave
	group:SetAttribute("ArmActive", false)
	if pause(1.5) then
		show(false)
		if pause(1.5) then
			standAt(standX + 32, ROAD_Z - 1)
			show(true)
			lullabyTo(0.4, 2)
			if pause(4) then
				show(false)
				lullabyTo(0, 3)
				pause(MaeNak.Time.leave - 7)
			end
		end
	end
	conn:Disconnect()
	fx:FireAllClients("nk_end")
	if not isAborted() then
		leaveLime()
	end
	if group.Parent then
		group:Destroy()
	end
	return { ok = true, faults = faults, team = team, group = group }
end

return MaeNak
