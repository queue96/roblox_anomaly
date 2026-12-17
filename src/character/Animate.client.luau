--!strict
-- Animate.client.luau (StarterCharacterScripts: แทนสคริปต์ท่าทางมาตรฐานของ Roblox)
-- ท่าของตัวผู้เล่นชาวบ้าน (server/PlayerVillager.server.luau) จาก ReplicatedStorage.Shared.HumanAnimIds
--   ท่าหลัก: idle / walk / fall / sit ตามสถานะ Humanoid
--   ท่าซ้อน (ขยับแค่แขน/ตัวบน): ถือไฟฉาย (มือซ้าย), พนมมือ (มือว่าง)
--     (เติมน้ำมัน / เติมลม / ดึงเชือก / สตาร์ทเครื่องปั่นไฟ: เล่นแค่มินิเกม ไม่มีท่าของตัวละคร)
--   มุมมองบุคคลที่หนึ่ง: ก้มแล้วเห็นตัว แขน ขา ของตัวเอง (Roblox ซ่อนตัวเองให้ ต้องเปิดกลับทุกเฟรม)
--     หัวของตัวเอง (BodyHead) ผม หมวก ซ่อนบนจอเราเอง (คนอื่นยังเห็น) ไม่มีจมูกหรือผมบังกล้อง
-- ตัวที่ไม่ใช่ชาวบ้าน (ไม่มี RootPart) = ไม่ทำอะไร
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local char = script.Parent :: Model
local hum = char:WaitForChild("Humanoid") :: Humanoid
-- ชิ้นของตัวละครอาจยังมาไม่ครบตอนสคริปต์เริ่ม (StreamingEnabled): รอจนรู้แน่ว่าเป็นตัวชาวบ้าน (มี RootPart)
-- หรือ avatar ของ Roblox (มี Torso / UpperTorso) ไม่มีเวลาหมด
--   เดิมรอ RootPart แค่ 8 วิ แล้วเลิก: เครื่องที่โหลดช้า (มือถือ / เน็ตช้า) สคริปต์นี้จบไปเลย ไม่มีท่าทั้งคืน
--   คนอื่นเห็นตัวนั้นท่า T ทั้งตอนซ้อนมอไซค์ในฉากเปิดและในร้าน แม้ยังเดิน เปิดไฟฉาย สวดได้ (ผู้ใช้ 2026-12-06)
local function isVillager(): boolean
	while char.Parent do
		if char:FindFirstChild("RootPart") then
			return true
		end
		if char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso") then
			return false
		end
		task.wait(0.2)
	end
	return false
end
if not isVillager() then
	return
end
local animator = hum:WaitForChild("Animator") :: Animator

-- กล้องระดับตา (AmbienceController บวกค่านี้เข้า CameraOffset)
-- วัดในเกม: y +1.05 = ระดับตา. หัวของตัวเอง (ชิ้น BodyHead) ซ่อนบนจอเราเอง กล้องจึงอยู่ที่ตาได้โดยไม่เห็นจมูก
-- (ไฟล์เก่าที่ยังไม่มีชิ้น BodyHead: ดันกล้องไปหน้าปลายจมูกแทน)
-- BodyHead มาช้ากว่า (โหลดช้า) = เริ่มด้วยค่าแบบไม่มีหัวไปก่อน มาแล้วเปลี่ยนเอง ไม่รอจนท่าเริ่มช้า
local EYE, EYE_PRAY = Vector3.new(0, 1.05, -0.75), Vector3.new(0, 0.9, -1.15)
local function applyHead()
	if char:FindFirstChild("BodyHead") then
		EYE, EYE_PRAY = Vector3.new(0, 1.05, -0.62), Vector3.new(0, 1.0, -0.7)
	end
	hum:SetAttribute("EyeOffset", EYE)
end
applyHead()
if not char:FindFirstChild("BodyHead") then
	local conn: RBXScriptConnection
	conn = char.ChildAdded:Connect(function(c)
		if c.Name == "BodyHead" then
			conn:Disconnect()
			applyHead()
		end
	end)
end

local ids = (require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HumanAnimIds")) :: any).player or {} -- ท่าชุดเดิม (ไม่ใช่ mocap): ดู HumanAnimIds.player
local WALK_CLIP_SPEED = 4.3

local tracks: { [string]: AnimationTrack } = {}
local function track(name: string, priority: Enum.AnimationPriority?): AnimationTrack?
	if tracks[name] == nil then
		local id = ids[name]
		if not id then
			return nil
		end
		local a = Instance.new("Animation")
		a.AnimationId = id
		local t = animator:LoadAnimation(a)
		t.Looped = true
		if priority then
			t.Priority = priority
		end
		tracks[name] = t
	end
	return tracks[name]
end
-- โหลดล่วงหน้า (ท่าที่ยังโหลดไม่เสร็จเล่นไม่ออก ตัวจะเป็นท่า A แวบหนึ่ง)
for _, n in ipairs({ "idle", "walk", "fall", "sit", "ride_moto", "pull_rope" }) do
	track(n, Enum.AnimationPriority.Core)
end
for _, n in ipairs({ "pray" }) do
	track(n, Enum.AnimationPriority.Action)
end

-- ---------------------------------------------------------------- ท่าหลัก
local base: string? = nil
-- หันตัวอยู่กับที่: ท่าเดินเบาๆ ซ้อนท่ายืน (Core เท่ากัน Roblox ผสมตามน้ำหนัก) = ก้าวสั้นๆ ไม่ใช่ก้าวเต็มท่า
local TURN_WEIGHT = 0.4
local turnStep = false
local function setTurnStep(on: boolean)
	if on == turnStep then
		return
	end
	local w = tracks.walk
	if not w or w.Length == 0 then
		return
	end
	turnStep = on
	if on then
		w:Play(0.25, TURN_WEIGHT, 0.9)
	else
		w:Stop(0.25)
	end
end
local function setBase(name: string, speed: number?)
	local t = track(name, Enum.AnimationPriority.Core)
	if not t then
		return
	end
	if base == name then
		if speed then
			t:AdjustSpeed(speed)
		end
		return
	end
	if t.Length == 0 then
		return -- ยังโหลดไม่เสร็จ: เล่นท่าเดิมต่อไปก่อน
	end
	if turnStep then
		turnStep = false -- ท่าเดินซ้อนตอนหันถูกแทนด้วยท่าใหม่ (หรือเดินจริงเต็มน้ำหนัก)
		if tracks.walk and name ~= "walk" then
			tracks.walk:Stop(0.2)
		end
	end
	t:Play(0.2, 1, speed or 1)
	if base and tracks[base] and base ~= name then
		tracks[base]:Stop(0.2)
	end
	base = name
end

local speedNow = 0
hum.Running:Connect(function(s)
	speedNow = s
end)

-- ---------------------------------------------------------------- นั่งยอง (C / ปุ่มบนจอมือถือ)
-- หลบผีใหญ่ (server/BigEvents): ตัวต่ำลง เซิร์ฟเวอร์รู้ผ่าน Remotes.Crouch -> player attribute "Crouching"
-- (ผู้ใช้ 2026-11-06) นั่งยองแล้วยังหันตัวตามกล้องได้ ย่องเดินช้าๆ ได้ เท้าติดพื้น (ไม่ใช่ท่านั่งเก้าอี้ขาลอย)
--   ท่า = ท่ายืน/เดินของตัวเอง + IK ขา (IKControl ต้นขา -> เท้า) ดึงเท้าลงพื้น เข่างอไปข้างหน้าเอง
--   เท้าก้าวสลับเป็นจังหวะตามระยะที่ย่องไป (ไม่ใช่ลากเท้า)
local ContextActionService = game:GetService("ContextActionService")
local LanguageModule = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LanguageModule")) :: any
local CROUCH_DROP = 1.3
local CROUCH_SPEED = 0.4 -- ย่องได้เท่านี้ของความเร็วเดิน (ผีใหญ่ที่ห้ามขยับ: ย่องก็นับว่าขยับ)
local FOOT_H = 0.28 -- ข้อเท้า (กระดูก foot) สูงจากพื้นตอนยืน (วัดในเกม)
local crouching = false
local standHip = hum.HipHeight
local standSpeed = hum.WalkSpeed
local crouchRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Crouch", 10) :: RemoteEvent?

local function findBone(name: string): Bone?
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("Bone") and d.Name == name then
			return d
		end
	end
	return nil
end
-- IK ขาทั้งสองข้าง: เป้าเท้า + จุดชี้เข่า เป็น Attachment ใน Terrain (ตำแหน่งในโลก ตั้งทุกเฟรม)
-- Transform IK: ตำแหน่ง + มุมเท้า (มุมเท้าตอนยืน เทียบกับตัว) ไม่งั้นเข่างอแล้วเท้าเอียง ปลายเท้าลอย
type Leg = { ik: IKControl, target: Attachment, pole: Attachment, side: number, foot: Bone, rel: CFrame?, ankle: number? }
local legs: { Leg } = {}
local legRoot = char:FindFirstChild("RootPart") :: BasePart?
for _, s in ipairs({ { "L", -1 }, { "R", 1 } }) do
	local thigh, foot = findBone("thigh." .. s[1]), findBone("foot." .. s[1])
	if thigh and foot and legRoot then
		local target = Instance.new("Attachment")
		target.Name = "CrouchFoot" .. s[1]
		target.Parent = workspace.Terrain
		local pole = Instance.new("Attachment")
		pole.Name = "CrouchKnee" .. s[1]
		pole.Parent = workspace.Terrain
		local ik = Instance.new("IKControl")
		ik.Name = "CrouchLeg" .. s[1]
		ik.Type = Enum.IKControlType.Transform
		ik.ChainRoot = thigh
		ik.EndEffector = foot
		ik.Target = target
		ik.Pole = pole
		ik.Weight = 0
		ik.Parent = hum
		table.insert(legs, { ik = ik, target = target, pole = pole, side = s[2] :: number, foot = foot })
	end
end
char.AncestryChanged:Connect(function()
	if not char.Parent then
		for _, l in ipairs(legs) do
			l.target:Destroy()
			l.pole:Destroy()
		end
	end
end)
local stridePhase = 0
local crouchBlend = 0
local legParams = RaycastParams.new()
legParams.FilterType = Enum.RaycastFilterType.Exclude
legParams.FilterDescendantsInstances = { char }
-- ทุกเฟรมก่อนท่าทางคำนวณ: วางเป้าเท้าบนพื้นใต้สะโพก ก้าวสลับตามระยะที่ย่อง
RunService.PreAnimation:Connect(function(dt)
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or #legs == 0 then
		return
	end
	crouchBlend += ((if crouching then 1 else 0) - crouchBlend) * math.min(1, dt * 10)
	local w = if crouchBlend < 0.02 then 0 else crouchBlend
	local rcf = root.CFrame
	local flat = Vector3.new(rcf.LookVector.X, 0, rcf.LookVector.Z)
	flat = if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(0, 0, -1)
	local right = Vector3.new(-flat.Z, 0, flat.X)
	local vel = root.AssemblyLinearVelocity
	local hv = Vector3.new(vel.X, 0, vel.Z)
	local moving = hv.Magnitude > 0.3
	if moving then
		stridePhase += hv.Magnitude * dt * 2.4 -- ก้าวสั้นถี่แบบย่อง
	end
	local moveDir = if moving then hv.Unit else flat
	local groundY = root.Position.Y - root.Size.Y / 2 - hum.HipHeight
	for _, l in ipairs(legs) do
		-- จำมุมเท้า/ความสูงข้อเท้าตอนยืนนิ่ง (ก่อนนั่งยองครั้งแรก) ไว้ใช้วางเท้าตอนนั่ง
		if w == 0 and not crouching and speedNow < 0.3 and hum.FloorMaterial ~= Enum.Material.Air then
			local f = l.foot.TransformedWorldCFrame
			l.rel = rcf.Rotation:ToObjectSpace(f.Rotation)
			l.ankle = f.Position.Y - groundY
		end
		l.ik.Weight = w
		if w > 0 then
			local base = root.Position + right * (l.side * 0.42) + flat * 0.35
			local swing = math.sin(stridePhase + (if l.side < 0 then 0 else math.pi))
			local lift = if moving then math.max(0, math.cos(stridePhase + (if l.side < 0 then 0 else math.pi))) * 0.35 else 0
			local foot = base + moveDir * (if moving then swing * 0.55 else 0)
			-- พื้นจริงใต้เท้า (ขั้นบันได / พื้นเอียง) ถ้าเจอใกล้ๆ ระดับพื้นที่ยืน
			local hit = workspace:Raycast(Vector3.new(foot.X, groundY + 1.5, foot.Z), Vector3.new(0, -3, 0), legParams)
			local gy = if hit then hit.Position.Y else groundY
			l.target.WorldCFrame = CFrame.new(foot.X, gy + (l.ankle or FOOT_H) + lift, foot.Z) * (rcf.Rotation * (l.rel or CFrame.identity))
			-- เข่าชี้ไปข้างหน้า กางออกนิดๆ
			l.pole.WorldPosition = root.Position + flat * 4 + right * (l.side * 0.8) + Vector3.new(0, -0.5, 0)
		end
	end
end)

local function setCrouch(on: boolean)
	if on == crouching then
		return
	end
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if on and (hum.Health <= 0 or hum.Sit or (root and root.Anchored)) then
		return
	end
	crouching = on
	if on then
		standHip = hum.HipHeight
		standSpeed = hum.WalkSpeed
		hum.HipHeight = standHip - CROUCH_DROP
		hum.WalkSpeed = standSpeed * CROUCH_SPEED
	else
		hum.HipHeight = standHip
		-- ระหว่างนั่งถูกอย่างอื่นตั้งความเร็วใหม่ (โดนช็อต ฯลฯ) = ไม่ทับ · แต่ถ้าผีขี่คอเปลี่ยนระหว่างนั่งให้ใช้ความเร็วล่าสุดจาก RobuxShop
		if math.abs(hum.WalkSpeed - standSpeed * CROUCH_SPEED) < 0.01 then
			local rs = ReplicatedStorage:FindFirstChild("Shared") and ReplicatedStorage.Shared:FindFirstChild("RobuxShop")
			if rs and rs:IsA("ModuleScript") then
				standSpeed = (require(rs) :: any).WalkSpeed(player)
			end
			hum.WalkSpeed = standSpeed
		end
	end
	if crouchRemote then
		crouchRemote:FireServer(on)
	end
end
-- ถ้าโดนผีขี่คอ/คำสาป/รองเท้า หรือ Server เปลี่ยนความเร็วระหว่างนั่งย่อง: ปรับความเร็วเดินให้ตรงทันทีไม่ค้างความเร็วเก่าและไม่หลุดเป็นวิ่งเต็มสปีด
local function syncCrouchSpeed()
	local rs = ReplicatedStorage:FindFirstChild("Shared") and ReplicatedStorage.Shared:FindFirstChild("RobuxShop")
	if not (rs and rs:IsA("ModuleScript")) then
		return
	end
	local latest = (require(rs) :: any).WalkSpeed(player)
	standSpeed = latest
	if crouching and hum.WalkSpeed > 0 then
		local want = latest * CROUCH_SPEED
		if math.abs(hum.WalkSpeed - want) > 0.05 then
			hum.WalkSpeed = want
		end
	end
end
local sgConn = player:GetAttributeChangedSignal("ShoulderGhost"):Connect(syncCrouchSpeed)
local csConn = player:GetAttributeChangedSignal("CurseSlow"):Connect(syncCrouchSpeed)
local wsConn = hum:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
	if crouching and hum.WalkSpeed > 0 then
		local want = standSpeed * CROUCH_SPEED
		if math.abs(hum.WalkSpeed - want) > 0.05 then
			syncCrouchSpeed()
		end
	end
end)
char.Destroying:Connect(function()
	sgConn:Disconnect()
	csConn:Disconnect()
	wsConn:Disconnect()
end)
ContextActionService:BindAction("VillagerCrouch", function(_, state)
	if state == Enum.UserInputState.Begin then
		setCrouch(not crouching)
	end
	return Enum.ContextActionResult.Sink
end, false, Enum.KeyCode.C, Enum.KeyCode.ButtonB) -- มือถือไม่มีปุ่มแล้ว (ผู้ใช้ 2026-12-06: นั่งยองไม่มีผลกับเกมแล้ว ที่ตรงนั้นให้ปุ่ม "คุย" client/QuickChat)

ContextActionService:SetTitle("VillagerCrouch", LanguageModule.GetUI("Crouch", player:GetAttribute("Lang")))
-- (ปุ่มนั่งยองบนมือถือตัดออก 2026-12-06: ตำแหน่ง (1,-215,1,-125) เป็นของปุ่ม "คุย" client/QuickChat)
player:GetAttributeChangedSignal("Lang"):Connect(function()
	ContextActionService:SetTitle("VillagerCrouch", LanguageModule.GetUI("Crouch", player:GetAttribute("Lang")))
end)
hum.Died:Connect(function()
	ContextActionService:UnbindAction("VillagerCrouch")
end)
char.AncestryChanged:Connect(function()
	if not char.Parent then
		ContextActionService:UnbindAction("VillagerCrouch")
	end
end)

-- ---------------------------------------------------------------- ท่าซ้อน
local overlayOn: { [string]: boolean } = {}
local holdingFlashlight = false
local function setOverlay(name: string, on: boolean)
	if (overlayOn[name] or false) == on then
		return
	end
	local t = track(name, Enum.AnimationPriority.Action)
	if not t then
		return
	end
	overlayOn[name] = on
	if on then
		-- เต็มท่าทุกท่า: ถือไฟฉายเคยเล่นครึ่งท่า (0.55) นิ้วจึงงอไม่ถึงกระบอก จมหายเข้าไปในไฟฉาย มือหายจากจอ
		-- (แขนชี้ตามสายตาด้วย shared/HeadTurn อยู่แล้ว ไม่ต้องลดท่าเพื่อเลี่ยงบังจอ)
		t:Play(0.25, 1)
	else
		t:Stop(0.25)
	end
end

-- ---------------------------------------------------------------- มุมมองบุคคลที่หนึ่ง: เห็นตัวเอง
local HIDE_IN_FPP = { "Hair_", "_helmet", "_visor", "_ngob" }
local function hiddenInFpp(n: string): boolean
	for _, k in ipairs(HIDE_IN_FPP) do
		if string.find(n, k, 1, true) then
			return true
		end
	end
	return n == "Head" or n == "BodyHead" or n == "HumanoidRootPart" or n == "RootPart"
end
local bodyParts: { BasePart } = {}
for _, d in ipairs(char:GetDescendants()) do
	if d:IsA("BasePart") then
		table.insert(bodyParts, d)
	end
end
char.DescendantAdded:Connect(function(d)
	if d:IsA("BasePart") then
		table.insert(bodyParts, d)
	end
end)

-- ก้มได้ไม่เกิน 65°: ก้มลึกกว่านี้กล้องมองทะลุเข้าไปในตัวเอง (ผิวมีด้านเดียว มองจากข้างในจะหายไป)
local MAX_DOWN = math.rad(-65)
RunService:BindToRenderStep("VillagerPitchLimit", Enum.RenderPriority.Camera.Value + 1, function()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local cf = cam.CFrame
	local pitch, yaw = cf:ToOrientation()
	if pitch < MAX_DOWN then
		cam.CFrame = CFrame.new(cf.Position) * CFrame.fromOrientation(MAX_DOWN, yaw, 0)
	end
end)

-- ---------------------------------------------------------------- มองตามกล้อง: หัว ลำตัว แขนไฟฉาย
-- ซ้าย/ขวา: 45° แรกหันแค่หัว ตัวไม่หมุน. เกินนั้นตัวหมุนตามแค่พอให้หัวหันค้างไว้ที่ 45° (ก้าวสั้นๆ ตามด้านล่าง)
--   เดินอยู่: ตัวหันตามกล้องเหมือนเดิม
-- ก้ม/เงย: ลำตัวเอนตามส่วนหนึ่ง คอ+หัวรับที่เหลือ. ถือไฟฉาย: แขนซ้ายชี้ไปทางที่มอง (shared/HeadTurn)
-- ปิด AutoRotate ของ Humanoid แล้วหมุนตัวเอง. ล้ม (ยึดตัวไว้ / WalkSpeed 0) หรือนั่ง: ไม่ยุ่ง
-- มุมส่งให้เซิร์ฟเวอร์ (Remotes.HeadTurn) -> attribute "HeadYaw"/"HeadPitch" ของตัวละคร -> คนอื่นเห็นด้วย
local HeadTurn = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HeadTurn")) :: any
local HEAD_LIMIT: number = HeadTurn.LIMIT
-- จุดที่กล้องบุคคลที่หนึ่งยึด (ก่อนบวก CameraOffset) ในกรอบของ HumanoidRootPart: วัดในเกม
local CAM_SUBJECT = Vector3.new(0, 1.5, 0)
local headYaw = 0
local headPitch = 0
local armAim = 0
local sentYaw, sentPitch = 0, 0
local sentAt = 0
local headRemote: RemoteEvent? = nil
local headBefore: CFrame? = nil
local headAfter: CFrame? = nil
local function wrapAngle(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end
RunService:BindToRenderStep("VillagerBodyYaw", Enum.RenderPriority.Camera.Value + 3, function(dt)
	local cam = workspace.CurrentCamera
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (cam and root) then
		return
	end
	local free = not root.Anchored and hum.WalkSpeed > 0 and not hum.Sit and hum.Health > 0
	-- คัทซีน (CutsceneController ตั้ง Lighting.Cutscene): กล้องอยู่ไกลตัว -> CutsceneController หมุนตัวไปทางที่เดินเอง
	-- (ปิด AutoRotate: RotationType ของผู้เล่นเป็น CameraRelative ถ้าเปิด ตัวจะหันตามกล้องคัทซีน เดินเฉียงข้าง)
	local cutscene = game:GetService("Lighting"):GetAttribute("Cutscene") == true
	if cutscene and hum.AutoRotate then
		hum.AutoRotate = false
	end
	if not free or cutscene then
		headYaw, headPitch = 0, 0
		-- ถูกยึดตัว / คัทซีน: แขนไฟฉายค่อยๆ ลดลง (เดิมค้างค่าเดิม = แขนยกชี้ค้างในคัทซีนจบทั้งที่เก็บไฟฉายแล้ว)
		armAim += (0 - armAim) * math.min(1, dt * 8)
		return
	end
	if hum.AutoRotate then
		hum.AutoRotate = false
	end
	local camPitch, camYaw = cam.CFrame:ToOrientation()
	local _, bodyYaw = root.CFrame:ToOrientation()
	local diff = wrapAngle(camYaw - bodyYaw)
	local target = bodyYaw
	if hum.MoveDirection.Magnitude > 0.1 then
		target = bodyYaw + diff * math.min(1, dt * 12) -- เดิน: ตัวหันตามกล้องเร็วๆ
	elseif math.abs(diff) > HEAD_LIMIT then
		target = camYaw - math.sign(diff) * HEAD_LIMIT
	end
	if target ~= bodyYaw then
		root.CFrame = CFrame.new(root.Position) * CFrame.fromOrientation(0, target, 0)
	end
	headYaw = math.clamp(wrapAngle(camYaw - target), -HEAD_LIMIT, HEAD_LIMIT)
	headPitch = math.clamp(camPitch, math.rad(-65), math.rad(70))
	-- แขนไฟฉายชี้ตามสายตา: ค่อยๆ เข้า/ออกตามท่าถือไฟฉาย
	local wantAim = if holdingFlashlight then 1 else 0
	armAim += (wantAim - armAim) * math.min(1, dt * 8)
	if not headRemote then
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		headRemote = remotes and remotes:FindFirstChild("HeadTurn") :: RemoteEvent?
	end
	if
		headRemote
		and os.clock() - sentAt > 0.1
		and (math.abs(headYaw - sentYaw) > math.rad(2) or math.abs(headPitch - sentPitch) > math.rad(2))
	then
		sentAt = os.clock()
		sentYaw, sentPitch = headYaw, headPitch
		headRemote:FireServer(headYaw, headPitch)
	end
end)
-- หลังท่าทางคำนวณเสร็จ (ก่อนฟิสิกส์/วาด): หมุนลำตัว คอ หัว แขน
-- ต่อจาก client/HumanEmotesRunner (ท่าถือของ/ไฟฉายจากข้อมูล) ผ่าน shared/PoseHooks: แขนไฟฉายชี้ตามสายตาทับท่าถือ
local PoseHooks = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PoseHooks")) :: any
local unhook = PoseHooks.After(function()
	if char.Parent then
		headBefore, headAfter = HeadTurn.apply(char, headYaw, headPitch, armAim)
	end
end)
script.Destroying:Connect(unhook)
char.AncestryChanged:Connect(function()
	if not char.Parent then
		unhook()
	end
end)
-- ตำแหน่งตา (CameraOffset ในกรอบของตัว) ให้ตามหัวที่หัน/เอนจริง: ตาติดอยู่กับหัว ไม่ค้างอยู่ที่เดิม
-- (ไม่งั้นหันข้างแล้วกล้องค้างหน้าอก เห็นไหล่ตัวเอง / ก้มแล้วตัวเอนเข้ามาทับกล้อง)
local function eyeFollowHead(eye: Vector3): Vector3
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (root and headBefore and headAfter) then
		return eye
	end
	local rcf = root.CFrame
	local hb = rcf:ToObjectSpace(headBefore)
	local ha = rcf:ToObjectSpace(headAfter)
	return ha:PointToWorldSpace(hb:PointToObjectSpace(CAM_SUBJECT + eye)) - CAM_SUBJECT
end

-- กล้องออกจากหัวแล้ว (จอตาย: กล้องลอยขึ้นมองร่าง ฯลฯ) = เห็นตัวเองครบ หัว ผม หมวก (ซ่อนเฉพาะตอนกล้องอยู่ที่ตา)
local OUT_OF_HEAD = 2.5
local headMarker = char:FindFirstChild("Head") :: BasePart?
RunService:BindToRenderStep("VillagerBodyVisible", Enum.RenderPriority.Camera.Value + 2, function()
	local cam = workspace.CurrentCamera
	local outside = cam ~= nil and headMarker ~= nil and (cam.CFrame.Position - headMarker.Position).Magnitude > OUT_OF_HEAD
	for i = #bodyParts, 1, -1 do
		local p = bodyParts[i]
		if not p:IsDescendantOf(char) then
			table.remove(bodyParts, i) -- ของที่เก็บเข้ากระเป๋าแล้ว (หยิบใหม่ = ใส่รายการใหม่)
		else
			-- ของในมือ (Tool เช่นไฟฉาย) ซ่อนบนจอเรา: HUDController วางไฟฉายที่เห็นในมือแทน
			-- (ไม่ซ่อน = เห็นไฟฉายจริงลอยอยู่อีกอัน ที่จุดเชื่อม VillagerGrip ของเซิร์ฟเวอร์)
			local hide = if outside
				then (p.Name == "HumanoidRootPart" or p.Name == "RootPart" or p.Name == "Head")
				else (hiddenInFpp(p.Name) or (p:FindFirstAncestorOfClass("Tool") ~= nil and p:FindFirstAncestorOfClass("Tool").Name == "FrogFlashlight"))
			local want = if hide then 1 else 0
			if p.LocalTransparencyModifier ~= want then
				p.LocalTransparencyModifier = want
			end
		end
	end
end)

-- ---------------------------------------------------------------- ทุกเฟรม: เลือกท่า
local lastYaw = 0
local turningUntil = 0
local dtNow = 1 / 60
RunService.Heartbeat:Connect(function(dt)
	dtNow = dt
	if hum.Health <= 0 then
		return
	end
	local state = hum:GetState()
	-- หันตัวอยู่กับที่ (มุมบุคคลที่หนึ่ง ตัวหันตามกล้อง): ก้าวเท้าตาม ไม่ให้ตัวหมุนลื่นเหมือนยืนบนจานหมุน
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local turnRate = if root then math.abs(root.AssemblyAngularVelocity.Y) else 0
	local yaw = if root then select(2, root.CFrame:ToOrientation()) else 0
	if root then
		local d = math.abs(((yaw - lastYaw + math.pi) % (2 * math.pi)) - math.pi) / math.max(dtNow, 1 / 240)
		turnRate = math.max(turnRate, d)
		lastYaw = yaw
	end
	if turnRate > 1.2 then
		turningUntil = os.clock() + 0.25 -- ก้าวต่ออีกนิดหลังหยุดหัน (ไม่ตัดท่ากลางก้าว)
	end
	-- ล้มตาย (Server ยึดตัวไว้นอนคว่ำ): นอนนิ่ง ไม่หายใจ ไม่ก้าว = ท่ายืนเฟรมแรกหยุดค้าง (แขนแนบตัว)
	--   (ตัวหมุนตอนล้มอย่านับเป็นการหันตัว ไม่งั้นท่าก้าวเล่นระหว่างล้ม)
	-- นั่งซ้อนรถในคัทซีน (Server ยึดตัว anchored + Sit = true): ท่านั่ง ไม่ใช่ท่าล้มนิ่ง
	-- (คัทซีนยึดตัวยืนรอ = ยืนหายใจปกติ ไม่ใช่ท่าล้มนิ่ง)
	local downed = root ~= nil and root.Anchored and not hum.Sit and game:GetService("Lighting"):GetAttribute("Cutscene") ~= true
	-- ถูกยึดตัว (คัทซีนวางให้ยืน): Humanoid ไม่ส่ง Running อีก ความเร็วล่าสุดค้าง = ท่าเดินค้างทั้งที่ยืนนิ่ง
	-- (ผู้ใช้ 2026-11-06: คัทซีนจบช็อตแรกยังเดินอยู่) -> ยึดตัวอยู่ = ไม่ได้เดิน
	if root and root.Anchored then
		speedNow = 0
	end
	-- ท่าตามบทคัทซีน (Server ตั้ง attribute PoseClip เช่น "pull_rope" ตอนดึงเชือกปิดร้าน)
	local pose = hum:GetAttribute("PoseClip")
	if type(pose) == "string" and ids[pose] then
		setBase(pose)
	elseif downed then
		turningUntil = 0
		setTurnStep(false)
		setBase("idle", 0)
		local idle = tracks.idle
		if idle and idle.TimePosition ~= 0 then
			idle.TimePosition = 0
		end
	elseif crouching then
		-- ถูกยึดตัว / นั่งรถ ระหว่างนั่งยอง = ลุกขึ้น
		if hum.Sit or (root and root.Anchored) then
			setCrouch(false)
		end
		-- ตัวบนใช้ท่ายืน/เดินช้าๆ ขาให้ IK ด้านบนดึงลงพื้น (ไม่ใช่ท่านั่งเก้าอี้ที่ขาลอย)
		setTurnStep(false)
		if speedNow > 0.6 then
			setBase("walk", 0.6)
		else
			setBase("idle", 1)
		end
	elseif hum.Sit or state == Enum.HumanoidStateType.Seated then
		-- ท่านั่งเฉพาะ (Server ตั้ง attribute SitClip): ซ้อนมอไซค์ในคัทซีน = "ride_moto" ขากางคร่อมเบาะ ไม่หนีบเข่าแบบนั่งเก้าอี้
		local clip = hum:GetAttribute("SitClip")
		setBase(if type(clip) == "string" and ids[clip] then clip else "sit")
	elseif state == Enum.HumanoidStateType.Freefall then
		setBase("fall")
	elseif speedNow > 0.6 then
		setBase("walk", math.clamp(speedNow / WALK_CLIP_SPEED, 0.6, 2.4))
	elseif os.clock() < turningUntil then
		setBase("idle", 1)
		setTurnStep(true) -- ก้าวสั้นๆ ตอนหันตัว (เดินเบาๆ ซ้อนท่ายืน)
	else
		setBase("idle", 1) -- ความเร็ว 1: คืนจากตอนนอนนิ่ง (ความเร็ว 0) หลังชุบ
		setTurnStep(false)
	end

	local praying = player:GetAttribute("Praying") == true
	-- พนมมือ: ท่าก้มหัว จมูกเลื่อนมาหน้ากล้อง -> ดันกล้องไปข้างหน้าและลงตามหัวที่ก้ม
	-- CameraOffset อยู่ในกรอบของตัว: ตาตามหัวที่หัน/เอน (eyeFollowHead)
	-- (นั่งยอง: กล้องต่ำลงเองตาม HipHeight ที่ลดลง)
	hum:SetAttribute("EyeOffset", eyeFollowHead(if praying then EYE_PRAY else EYE))
	local flashlight = char:FindFirstChild("FrogFlashlight") ~= nil
	-- ล้มตาย: ยกเลิกท่าถือ/พนมมือทั้งหมดด้วย (downed ด้านบน)
	-- พนมมือ = มือว่าง ไม่ถืออะไร
	setOverlay("pray", praying and not downed)
	-- ไฟฉายมือขวา: ท่ากำเล่นจากข้อมูล (client/HumanEmotesRunner hold_flashlight_r) ไม่ใช้ Animation อัปโหลดมือซ้ายแล้ว
	holdingFlashlight = flashlight and not praying and not downed
	-- ของในมือขวา (client/HeldItems วางของตรงมือ): ท่าเล่นจากข้อมูลใน client/HumanEmotesRunner
	--   ขนมตาลบนใบตอง = แบมือหงาย (hold_tray_r), แกลลอน = หิ้วข้างตัว (carry_gallon_r) / ไฟฉายมือซ้ายพร้อมกันได้
end)
