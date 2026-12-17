--!strict
-- BuddhaWai.server.luau — Lobby: กด [E] ไหว้พระที่โบสถ์ (BuddhaTrio_Ubosot) และศาลา (BuddhaTrio_Sala)
--   หันหน้าเข้าหาองค์พระ + พนมมือไหว้ก้มศีรษะ (R15 Motor6D แบบเดียวกับ server/Prayer) + เสียงระฆังวัดนุ่มๆ + แสงทอง + คำอธิษฐานสุ่ม 5 ภาษา
--   ไม่แจกบัฟ/เงินจริง และไม่แตะ DataStore (เน้นบรรยากาศและความสนุกก่อนลงเล่น)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bilingual = require(Shared:WaitForChild("Bilingual")) :: any
local LanguageModule = require(Shared:WaitForChild("LanguageModule")) :: any

local POSE_IN = 0.28
local HOLD_TIME = 2.2
local POSE_OUT = 0.38
local COOLDOWN = 4.0
local BELL_ID = "rbxassetid://9113804436"

local BLESS_KEYS = {
	"WaiBless_1",
	"WaiBless_2",
	"WaiBless_3",
	"WaiBless_4",
	"WaiBless_5",
	"WaiBless_6",
}

local busy: { [Player]: boolean } = {}
local lastWai: { [Player]: number } = {}

-- ---------------------------------------------------------------- ท่าพนมมือไหว้ (IKControl สำหรับ R15 รองรับทั้ง AnimationConstraint & Motor6D + fallback R6)
type WaiPose = {
	iks: { IKControl },
	attachments: { Attachment },
	r6Motors: { { m: Motor6D, rest: CFrame } },
}

local function restC0(m: Motor6D): CFrame
	local c = m:GetAttribute("WaiRestC0")
	if typeof(c) ~= "CFrame" then
		c = m.C0
		m:SetAttribute("WaiRestC0", c)
	end
	return c :: CFrame
end

local function applyWaiPose(char: Model, hum: Humanoid, root: BasePart): WaiPose
	local pose: WaiPose = { iks = {}, attachments = {}, r6Motors = {} }
	local torso = char:FindFirstChild("UpperTorso")
	if torso and torso:IsA("BasePart") then
		-- มือสองข้างยกประกบกันกลางอก (ระยะ Z -1.38 ให้ศอกพับเข้ากลางตัวได้สนิท)
		for _, side in ipairs({ 1, -1 }) do
			local prefix = if side == 1 then "Right" else "Left"
			local armRoot = char:FindFirstChild(prefix .. "UpperArm")
			local hand = char:FindFirstChild(prefix .. "Hand")
			if armRoot and hand then
				local tgt = Instance.new("Attachment")
				tgt.Name = "WaiHandTarget_" .. prefix
				tgt.Position = Vector3.new(0.06 * side, 0.24, -1.38)
				tgt.Parent = torso
				local pole = Instance.new("Attachment")
				pole.Name = "WaiElbowPole_" .. prefix
				pole.Position = Vector3.new(1.15 * side, -0.75, -0.45)
				pole.Parent = torso
				local ik = Instance.new("IKControl")
				ik.Name = "WaiHandIK_" .. prefix
				ik.Type = Enum.IKControlType.Position
				ik.ChainRoot = armRoot
				ik.EndEffector = hand
				ik.Target = tgt
				ik.Pole = pole
				ik.SmoothTime = POSE_IN
				ik.Weight = 1
				ik.Parent = hum
				table.insert(pose.attachments, tgt)
				table.insert(pose.attachments, pole)
				table.insert(pose.iks, ik)
			end
		end
		-- ก้มศีรษะและลำตัวบนลงเล็กน้อยอย่างนอบน้อม (เป้าหมายติด HumanoidRootPart เพื่อไม่ให้หมุนตาม UpperTorso)
		local head = char:FindFirstChild("Head")
		if head then
			local lookTgt = Instance.new("Attachment")
			lookTgt.Name = "WaiHeadTarget"
			lookTgt.Position = Vector3.new(0, 0.25, -2.6)
			lookTgt.Parent = root
			local headIK = Instance.new("IKControl")
			headIK.Name = "WaiHeadIK"
			headIK.Type = Enum.IKControlType.LookAt
			headIK.ChainRoot = torso
			headIK.EndEffector = head
			headIK.Target = lookTgt
			headIK.SmoothTime = POSE_IN
			headIK.Weight = 0.75
			headIK.Parent = hum
			table.insert(pose.attachments, lookTgt)
			table.insert(pose.iks, headIK)
		end
	else
		-- R6 fallback (ตัวละครแบบเก่า)
		local r6Torso = char:FindFirstChild("Torso")
		if r6Torso then
			local rs = r6Torso:FindFirstChild("Right Shoulder")
			local ls = r6Torso:FindFirstChild("Left Shoulder")
			local nk = r6Torso:FindFirstChild("Neck")
			local info = TweenInfo.new(POSE_IN, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
			if rs and rs:IsA("Motor6D") then
				local r = restC0(rs)
				table.insert(pose.r6Motors, { m = rs, rest = r })
				TweenService:Create(rs, info, { C0 = r * CFrame.Angles(0, 0, math.rad(72)) * CFrame.Angles(0, math.rad(-28), 0) }):Play()
			end
			if ls and ls:IsA("Motor6D") then
				local r = restC0(ls)
				table.insert(pose.r6Motors, { m = ls, rest = r })
				TweenService:Create(ls, info, { C0 = r * CFrame.Angles(0, 0, math.rad(-72)) * CFrame.Angles(0, math.rad(28), 0) }):Play()
			end
			if nk and nk:IsA("Motor6D") then
				local r = restC0(nk)
				table.insert(pose.r6Motors, { m = nk, rest = r })
				TweenService:Create(nk, info, { C0 = r * CFrame.Angles(math.rad(18), 0, 0) }):Play()
			end
		end
	end
	return pose
end

local function clearWaiPose(pose: WaiPose)
	local info = TweenInfo.new(POSE_OUT, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	for _, ik in ipairs(pose.iks) do
		if ik.Parent then
			TweenService:Create(ik, info, { Weight = 0 }):Play()
		end
	end
	for _, item in ipairs(pose.r6Motors) do
		if item.m.Parent then
			TweenService:Create(item.m, info, { C0 = item.rest }):Play()
		end
	end
	task.delay(POSE_OUT + 0.08, function()
		for _, ik in ipairs(pose.iks) do
			if ik.Parent then
				ik:Destroy()
			end
		end
		for _, att in ipairs(pose.attachments) do
			if att.Parent then
				att:Destroy()
			end
		end
	end)
end

-- ---------------------------------------------------------------- เสียงระฆัง + แสงทอง + คำอธิษฐาน
local function sendBlessing(player: Player)
	local key = BLESS_KEYS[math.random(#BLESS_KEYS)]
	local entry = LanguageModule.UI[key]
	local lobbyRemotes = ReplicatedStorage:FindFirstChild("LobbyRemotes")
	local notice = lobbyRemotes and lobbyRemotes:FindFirstChild("Notice")
	if entry and notice and notice:IsA("RemoteEvent") then
		notice:FireClient(player, entry.th, entry.en)
	end
end

local function playBell(anchor: BasePart)
	local snd = Instance.new("Sound")
	snd.Name = "BuddhaWaiBell"
	snd.SoundId = BELL_ID
	snd.Volume = 0.42
	snd.PlaybackSpeed = 0.92
	snd.RollOffMode = Enum.RollOffMode.InverseTapered
	snd.RollOffMinDistance = 10
	snd.RollOffMaxDistance = 55
	snd.Parent = anchor
	snd:Play()
	task.delay(2.8, function()
		if snd.Parent then
			TweenService:Create(snd, TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Volume = 0 }):Play()
			task.wait(1.5)
			if snd.Parent then
				snd:Destroy()
			end
		end
	end)
end

local function addGoldenAura(root: BasePart): () -> ()
	local light = Instance.new("PointLight")
	light.Name = "WaiGoldLight"
	light.Color = Color3.fromRGB(255, 224, 145)
	light.Brightness = 0
	light.Range = 9
	light.Shadows = false
	light.Parent = root
	TweenService:Create(light, TweenInfo.new(0.45, Enum.EasingStyle.Sine), { Brightness = 1.6 }):Play()

	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "WaiGoldSparkles"
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = ColorSequence.new(Color3.fromRGB(255, 232, 160), Color3.fromRGB(255, 198, 92))
	emitter.LightEmission = 0.85
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(0.5, 0.22),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(1.0, 1.8)
	emitter.Speed = NumberRange.new(0.8, 1.8)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.SpreadAngle = Vector2.new(35, 35)
	emitter.Rate = 10
	emitter.Parent = root
	emitter:Emit(6)

	return function()
		if emitter.Parent then
			emitter.Enabled = false
		end
		if light.Parent then
			TweenService:Create(light, TweenInfo.new(0.5, Enum.EasingStyle.Sine), { Brightness = 0 }):Play()
		end
		task.delay(2.0, function()
			if light.Parent then
				light:Destroy()
			end
			if emitter.Parent then
				emitter:Destroy()
			end
		end)
	end
end

local function performWai(player: Player, statuePos: Vector3, soundPart: BasePart)
	if busy[player] then
		return
	end
	local now = os.clock()
	if lastWai[player] and now - lastWai[player] < COOLDOWN then
		return
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (char and root and hum) or hum.Health <= 0 then
		return
	end

	busy[player] = true
	lastWai[player] = now

	-- หันหน้าเข้าหาองค์พระ
	local flatTarget = Vector3.new(statuePos.X, root.Position.Y, statuePos.Z)
	if (flatTarget - root.Position).Magnitude > 0.2 then
		root.CFrame = CFrame.lookAt(root.Position, flatTarget)
	end

	local prevJumpPower = hum.JumpPower
	local prevJumpHeight = hum.JumpHeight
	local prevAutoRotate = hum.AutoRotate
	player:SetAttribute("WaiLock", true)
	hum.WalkSpeed = 0
	hum.JumpPower = 0
	hum.JumpHeight = 0
	hum.AutoRotate = false

	local pose = applyWaiPose(char, hum, root)
	local stopAura = addGoldenAura(root)
	playBell(soundPart)
	sendBlessing(player)

	task.spawn(function()
		task.wait(POSE_IN + HOLD_TIME)
		clearWaiPose(pose)
		stopAura()
		task.wait(POSE_OUT * 0.65)
		if player.Parent then
			player:SetAttribute("WaiLock", false)
		end
		if hum.Parent and hum.Health > 0 then
			local rs = ReplicatedStorage:FindFirstChild("Shared") and ReplicatedStorage.Shared:FindFirstChild("RobuxShop")
			local speed = if rs and rs:IsA("ModuleScript") then (require(rs) :: any).WalkSpeed(player) else game:GetService("StarterPlayer").CharacterWalkSpeed
			hum.WalkSpeed = speed
			hum.JumpPower = prevJumpPower
			hum.JumpHeight = prevJumpHeight
			hum.AutoRotate = prevAutoRotate
		end
		busy[player] = nil
	end)
end

-- ---------------------------------------------------------------- ติดปุ่ม [E] ไหว้พระที่โบสถ์และศาลา
local function attachPrompt(statue: Model)
	local base = statue:FindFirstChild("BuddhaTrio_Base")
	local center = statue:FindFirstChild("Buddha_Center")
	local host = if base and base:IsA("BasePart")
		then base
		elseif center and center:IsA("BasePart") then center
		else statue:FindFirstChildWhichIsA("BasePart", true)
	if not host then
		warn("[BuddhaWai] ไม่เจอ BasePart ใน", statue:GetFullName())
		return
	end

	-- ลบปุ่มเก่า (ถ้ามี)
	for _, d in ipairs(statue:GetDescendants()) do
		if d:IsA("ProximityPrompt") and d.Name == "BuddhaWaiPrompt" then
			d:Destroy()
		end
	end

	local existingAnchor = host:FindFirstChild("WaiPromptAnchor")
	local anchor: Attachment
	if existingAnchor and existingAnchor:IsA("Attachment") then
		anchor = existingAnchor
	else
		local newAnchor = Instance.new("Attachment")
		newAnchor.Name = "WaiPromptAnchor"
		-- หน้าฐานพระ (-Z ในกรอบของฐานพระ = ทิศหันออกลานวัด) ระดับอกผู้เล่น
		local frontZ = if host == base then (-host.Size.Z / 2 - 0.6) else 0
		local offsetY = if host == base then 1.0 else -1.5
		newAnchor.Position = Vector3.new(0, offsetY, frontZ)
		newAnchor.Parent = host
		anchor = newAnchor
	end

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "BuddhaWaiPrompt"
	local a, o = LanguageModule.UI.WaiPrompt, LanguageModule.UI.WaiObject
	Bilingual.Prompt(prompt, a.th, a.en, o.th, o.en, {
		id = { a.id, o.id },
		pt = { a.pt, o.pt },
		es = { a.es, o.es },
	})
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 7
	prompt.RequiresLineOfSight = false
	prompt.Parent = anchor

	local aimPos = if center and center:IsA("BasePart") then center.Position else host.Position
	prompt.Triggered:Connect(function(player: Player)
		performWai(player, aimPos, host)
	end)
end

Players.PlayerRemoving:Connect(function(player)
	busy[player] = nil
	lastWai[player] = nil
end)

task.spawn(function()
	local lobby = workspace:WaitForChild("TempleLobby", 30)
	if not lobby then
		return
	end
	local count = 0
	for _, name in ipairs({ "BuddhaTrio_Ubosot", "BuddhaTrio_Sala" }) do
		local m = lobby:FindFirstChild(name)
		if m and m:IsA("Model") then
			attachPrompt(m)
			count += 1
		end
	end
	print("🙏 [BuddhaWai] ติดปุ่ม [E] ไหว้พระเรียบร้อย (" .. count .. " จุด)")
end)
