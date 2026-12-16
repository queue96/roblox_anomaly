--!strict
-- ShoulderGhostFX.client.luau
-- ภาพและเสียงของผีขี่คอเพื่อน (server/ShoulderGhost):
--   1) มุมมอง "เพื่อนคนอื่น": โมเดล ghost_child ขี่คอบนกระดูก neck ของเหยื่อ (ติด tag GhostOnly -> มองปกติไม่เห็น ต้องกด [G] เปิดตาทิพย์ถึงเห็น!)
--      - ระหว่างเพื่อนกด [G] สวดไล่ใกล้ๆ: ผีสั่นดิ้นแรงขึ้น + ควันแสงจางๆ + แถบสวดไล่ 0..100% บนหัวเหยื่อ
--   2) มุมมอง "คนที่โดนเอง (First-Person)": ไม่แสดงลำตัว/แขนผี (กันบังกล้อง) แสดงเฉพาะขาและเท้าผีซีดๆ 2 ข้างห้อยแกว่งอยู่หน้าอกเวลาเงย/ก้มมอง
--      - เสียงหายใจข้างคอ (SoundBank BreathNeckLeft/Right) + แถบล่างจอเมื่อเพื่อนกำลังสวดไล่ให้
--   3) ตอนสวดไล่สำเร็จ: เสียงไล่ + ผีลอยหายขึ้นฟ้าพร้อมควันจาง

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LanguageModule = require(Shared:WaitForChild("LanguageModule")) :: any
local SoundBank = require(Shared:WaitForChild("SoundBank")) :: any

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local FXRemote = remotes:WaitForChild("ShoulderGhostFX", 30) :: RemoteEvent?

local FONT = Font.fromEnum(Enum.Font.GothamBold)
local DARK = Color3.fromRGB(16, 14, 13)
local CREAM = Color3.fromRGB(240, 232, 215)
local GOLD = Color3.fromRGB(238, 196, 102)
local LEG_COLOR = Color3.fromRGB(164, 170, 160)
local HEM_COLOR = Color3.fromRGB(48, 45, 44)
local EXORCISE_HINT_RANGE = 15

local worldFolder = Instance.new("Folder")
worldFolder.Name = "ShoulderGhostClientFX"
worldFolder.Parent = Workspace

local function getLang(): string
	local l = localPlayer:GetAttribute("Language")
	return if type(l) == "string" and #l > 0 then l else "th"
end

local function uiText(key: string): string
	return LanguageModule.GetUI(key, getLang())
end

local function findBone(m: Instance, name: string): Bone?
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("Bone") and d.Name == name then
			return d
		end
	end
	return nil
end

local function victimNeckAndYaw(char: Model): (Vector3?, CFrame)
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local head = char:FindFirstChild("Head") :: BasePart?
	local neck = findBone(char, "neck")
	local pos: Vector3? = nil
	if neck then
		pos = neck.TransformedWorldCFrame.Position
	elseif head then
		pos = head.Position - Vector3.new(0, 0.5, 0)
	elseif root then
		pos = root.Position + Vector3.new(0, 1.5, 0)
	end
	local refCF = if root then root.CFrame else char:GetPivot()
	local lv = refCF.LookVector
	local flat = Vector3.new(lv.X, 0, lv.Z)
	local yawRot = if flat.Magnitude > 1e-3 then CFrame.lookAt(Vector3.zero, flat.Unit) else CFrame.identity
	return pos, yawRot
end

-- ---------------------------------------------------------------- แถบล่างจอของ "คนโดน" เวลาเพื่อนกำลังสวดไล่ให้
local selfGui = Instance.new("ScreenGui")
selfGui.Name = "ShoulderGhostVictimUI"
selfGui.ResetOnSpawn = false
selfGui.IgnoreGuiInset = true
selfGui.AutoLocalize = false
selfGui.DisplayOrder = 14
selfGui.Parent = playerGui

local selfCard = Instance.new("Frame")
selfCard.Name = "ExorciseCard"
selfCard.AnchorPoint = Vector2.new(0.5, 1)
selfCard.Position = UDim2.new(0.5, 0, 1, -108)
selfCard.Size = UDim2.fromOffset(250, 44)
selfCard.BackgroundColor3 = DARK
selfCard.BackgroundTransparency = 0.25
selfCard.BorderSizePixel = 0
selfCard.Visible = false
selfCard.Parent = selfGui

local selfCorner = Instance.new("UICorner")
selfCorner.CornerRadius = UDim.new(0, 10)
selfCorner.Parent = selfCard

local selfStroke = Instance.new("UIStroke")
selfStroke.Color = GOLD
selfStroke.Thickness = 1.4
selfStroke.Transparency = 0.3
selfStroke.Parent = selfCard

local selfLabel = Instance.new("TextLabel")
selfLabel.Position = UDim2.fromOffset(10, 4)
selfLabel.Size = UDim2.new(1, -20, 0, 18)
selfLabel.BackgroundTransparency = 1
selfLabel.FontFace = FONT
selfLabel.TextSize = 13
selfLabel.TextColor3 = CREAM
selfLabel.Text = ""
selfLabel.AutoLocalize = false
selfLabel.Parent = selfCard

local selfTrack = Instance.new("Frame")
selfTrack.Position = UDim2.new(0, 12, 1, -14)
selfTrack.Size = UDim2.new(1, -24, 0, 7)
selfTrack.BackgroundColor3 = Color3.fromRGB(42, 38, 36)
selfTrack.BorderSizePixel = 0
selfTrack.Parent = selfCard

local selfTrackCorner = Instance.new("UICorner")
selfTrackCorner.CornerRadius = UDim.new(1, 0)
selfTrackCorner.Parent = selfTrack

local selfFill = Instance.new("Frame")
selfFill.Size = UDim2.fromScale(0, 1)
selfFill.BackgroundColor3 = GOLD
selfFill.BorderSizePixel = 0
selfFill.Parent = selfTrack

local selfFillCorner = Instance.new("UICorner")
selfFillCorner.CornerRadius = UDim.new(1, 0)
selfFillCorner.Parent = selfFill

-- ---------------------------------------------------------------- 1) ขาผีห้อยในมุมมอง First-Person ของ "คนโดนเอง"
type FppLegs = {
	model: Model,
	leftPivot: BasePart,
	rightPivot: BasePart,
	nextBreathAt: number,
}

local function makeLimbPart(name: string, size: Vector3, color: Color3, shape: Enum.PartType?, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- สร้างขาผีเด็กซีด 1 ข้าง (น่อง + ข้อเท้า + เท้าเปล่า + ปลายนิ้วเท้า) ผูกกับ pivot ใต้เข่า (pivot อยู่ที่หัวเข่า)
local function buildLeg(side: number, parent: Model): BasePart
	local tag = if side < 0 then "L" else "R"
	local pivot = makeLimbPart("Pivot_" .. tag, Vector3.new(0.18, 0.18, 0.18), HEM_COLOR, Enum.PartType.Ball, parent)
	pivot.Transparency = 1

	local function weldPart(child: Part, rel: CFrame)
		child.Anchored = false
		child.CFrame = pivot.CFrame * rel
		local w = Instance.new("WeldConstraint")
		w.Part0 = pivot
		w.Part1 = child
		w.Parent = pivot
	end

	-- ชายผ้าขุ่นสีเข้มช่วงบนน่อง (ให้ดูเหมือนขากางเกงเก่าขาด)
	local hem = makeLimbPart("Hem_" .. tag, Vector3.new(0.26, 0.24, 0.26), HEM_COLOR, Enum.PartType.Cylinder, parent)
	weldPart(hem, CFrame.new(0, -0.14, 0) * CFrame.Angles(0, 0, math.rad(90)))

	-- น่องผอมซีด
	local calf = makeLimbPart("Calf_" .. tag, Vector3.new(0.86, 0.19, 0.19), LEG_COLOR, Enum.PartType.Cylinder, parent)
	weldPart(calf, CFrame.new(0, -0.60, 0) * CFrame.Angles(0, 0, math.rad(90)))

	-- ข้อเท้า
	local ankle = makeLimbPart("Ankle_" .. tag, Vector3.new(0.17, 0.17, 0.17), LEG_COLOR, Enum.PartType.Ball, parent)
	weldPart(ankle, CFrame.new(0, -1.03, 0))

	-- เท้าเปล่าชี้ออกข้างหน้าเล็กน้อย
	local foot = makeLimbPart("Foot_" .. tag, Vector3.new(0.18, 0.11, 0.40), LEG_COLOR, nil, parent)
	weldPart(foot, CFrame.new(0, -1.08, -0.15) * CFrame.Angles(math.rad(16), math.rad(side * -6), 0))

	-- ปลายนิ้วเท้าโค้งเล็กน้อย
	local toes = makeLimbPart("Toes_" .. tag, Vector3.new(0.17, 0.08, 0.12), LEG_COLOR, Enum.PartType.Ball, parent)
	weldPart(toes, CFrame.new(0, -1.12, -0.34))

	return pivot
end

local function createFppLegs(): FppLegs
	local m = Instance.new("Model")
	m.Name = "ShoulderGhostFppLegs"
	m.Parent = worldFolder
	local leftP = buildLeg(-1, m)
	local rightP = buildLeg(1, m)
	return {
		model = m,
		leftPivot = leftP,
		rightPivot = rightP,
		nextBreathAt = os.clock() + 1.0,
	}
end

-- ---------------------------------------------------------------- 2) โมเดลผีเด็กขี่คอฝั่ง "เพื่อนคนอื่น" (GhostOnly)
type FriendGhost = {
	model: Model,
	bones: { [string]: Bone },
	hipsRel: Vector3,
	wisp: ParticleEmitter?,
	bb: BillboardGui,
	bbLabel: TextLabel,
	bbFill: Frame,
}

local function createFriendGhost(target: Player): FriendGhost?
	local models = ReplicatedStorage:FindFirstChild("GhostModels")
	local tpl = models and models:FindFirstChild("ghost_child")
	if not (tpl and tpl:IsA("Model")) then
		return nil
	end
	local m = tpl:Clone()
	m.Name = "ShoulderGhost_" .. target.UserId
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("AnimationController") or d:IsA("Sound") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
		end
	end

	local bones: { [string]: Bone } = {}
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("Bone") then
			bones[d.Name] = d
		end
	end
	local hips = bones["hips"]
	local hipsRel = if hips then m:GetPivot():PointToObjectSpace(hips.WorldPosition) else Vector3.new(0, 1.4, 0)

	-- ควันแสงจางๆ ตอนเพื่อนกำลังสวดไล่
	local wispHost = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
	local wisp: ParticleEmitter? = nil
	if wispHost then
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "ExorciseWisp"
		pe.Color = ColorSequence.new(Color3.fromRGB(255, 240, 195), Color3.fromRGB(220, 220, 225))
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0.9) })
		pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
		pe.Lifetime = NumberRange.new(0.45, 0.9)
		pe.Speed = NumberRange.new(1.2, 2.8)
		pe.SpreadAngle = Vector2.new(35, 35)
		pe.Rate = 18
		pe.Enabled = false
		pe.Parent = wispHost
		wisp = pe
	end

	m.Parent = worldFolder
	-- ติด tag GhostOnly -> PrayerController ซ่อนจากตาปกติและเผยให้เห็นเฉพาะตอนเพื่อนกด [G] เปิดตาทิพย์!
	CollectionService:AddTag(m, "GhostOnly")

	-- แถบความคืบหน้าสวดไล่ (โชว์เฉพาะตอนเรากำลังกด [G] ใกล้เพื่อนที่โดน)
	local bb = Instance.new("BillboardGui")
	bb.Name = "ExorciseBar_" .. target.UserId
	bb.Size = UDim2.fromOffset(166, 36)
	bb.StudsOffset = Vector3.new(0, 2.6, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 28
	bb.LightInfluence = 0
	bb.ResetOnSpawn = false
	bb.AutoLocalize = false
	bb.Enabled = false
	bb.Parent = playerGui

	local card = Instance.new("Frame")
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = DARK
	card.BackgroundTransparency = 0.22
	card.BorderSizePixel = 0
	card.Parent = bb

	local c1 = Instance.new("UICorner")
	c1.CornerRadius = UDim.new(0, 8)
	c1.Parent = card

	local s1 = Instance.new("UIStroke")
	s1.Color = GOLD
	s1.Thickness = 1.2
	s1.Transparency = 0.35
	s1.Parent = card

	local lbl = Instance.new("TextLabel")
	lbl.Position = UDim2.fromOffset(6, 2)
	lbl.Size = UDim2.new(1, -12, 0, 16)
	lbl.BackgroundTransparency = 1
	lbl.FontFace = FONT
	lbl.TextSize = 12
	lbl.TextColor3 = CREAM
	lbl.Text = ""
	lbl.AutoLocalize = false
	lbl.Parent = card

	local track = Instance.new("Frame")
	track.Position = UDim2.new(0, 8, 1, -11)
	track.Size = UDim2.new(1, -16, 0, 6)
	track.BackgroundColor3 = Color3.fromRGB(42, 38, 36)
	track.BorderSizePixel = 0
	track.Parent = card

	local tc = Instance.new("UICorner")
	tc.CornerRadius = UDim.new(1, 0)
	tc.Parent = track

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = GOLD
	fill.BorderSizePixel = 0
	fill.Parent = track

	local fc = Instance.new("UICorner")
	fc.CornerRadius = UDim.new(1, 0)
	fc.Parent = fill

	return {
		model = m,
		bones = bones,
		hipsRel = hipsRel,
		wisp = wisp,
		bb = bb,
		bbLabel = lbl,
		bbFill = fill,
	}
end

-- ท่าผีเด็กขี่คอ + สั่นดิ้นรุนแรงขึ้นเมื่อโดนเพื่อนสวดไล่ (progress 0..1)
local function poseShoulderRide(bones: { [string]: Bone }, now: number, progress: number)
	local sw = math.sin(now * 1.6)
	local br = math.sin(now * 2.3)
	local shake = if progress > 0.01 then math.sin(now * 34) * (4 + progress * 14) else 0
	local thrash = if progress > 0.01 then math.cos(now * 27) * (6 + progress * 18) else 0
	local pose: { [string]: CFrame } = {
		["hips"] = CFrame.Angles(math.rad(-2 + br * 1.0), 0, math.rad(sw * 1.2 + shake * 0.4)),
		["spine"] = CFrame.Angles(math.rad(-4 + br * 1.2 + thrash * 0.35), 0, math.rad(sw * 1.5 - shake * 0.5)),
		["chest"] = CFrame.Angles(math.rad(-4 + br * 1.2 - thrash * 0.3), 0, math.rad(shake * 0.6)),
		["neck"] = CFrame.Angles(math.rad(14 + thrash * 0.5), math.rad(sw * 4 + shake), math.rad(sw * 2.5)),
		["head"] = CFrame.Angles(math.rad(14 + br * 2 - thrash * 0.6), math.rad(-sw * 3 - shake * 1.2), math.rad(4 + sw * 3 + shake)),
		["thigh.L"] = CFrame.Angles(math.rad(-82), math.rad(14), math.rad(-24)),
		["thigh.R"] = CFrame.Angles(math.rad(-82), math.rad(-14), math.rad(24)),
		["shin.L"] = CFrame.Angles(math.rad(72 + sw * 2 + thrash * 0.6), 0, math.rad(8)),
		["shin.R"] = CFrame.Angles(math.rad(72 - sw * 2 - thrash * 0.6), 0, math.rad(-8)),
		["foot.L"] = CFrame.Angles(math.rad(-10), 0, 0),
		["foot.R"] = CFrame.Angles(math.rad(-10), 0, 0),
		["upper_arm.L"] = CFrame.Angles(math.rad(-40 - thrash * 0.5), math.rad(20), math.rad(60 + shake)),
		["upper_arm.R"] = CFrame.Angles(math.rad(-40 + thrash * 0.5), math.rad(-20), math.rad(-60 - shake)),
		["forearm.L"] = CFrame.Angles(math.rad(55), math.rad(35), math.rad(92)),
		["forearm.R"] = CFrame.Angles(math.rad(55), math.rad(-35), math.rad(-92)),
		["hand.L"] = CFrame.Angles(math.rad(22), 0, 0),
		["hand.R"] = CFrame.Angles(math.rad(22), 0, 0),
	}
	for bname, b in pairs(bones) do
		b.Transform = pose[bname] or CFrame.identity
	end
end

-- ---------------------------------------------------------------- จัดการสถานะของแต่ละผู้เล่น
local fppActive: FppLegs? = nil
local friendActive: { [Player]: FriendGhost } = {}

local function clearFriend(p: Player, banishAnim: boolean?)
	local fg = friendActive[p]
	if not fg then
		return
	end
	friendActive[p] = nil
	fg.bb:Destroy()
	if banishAnim and fg.model.Parent then
		-- ไล่สำเร็จ: ลอยขึ้นและจางหายใน 0.45 วิ
		CollectionService:RemoveTag(fg.model, "GhostOnly")
		if fg.wisp then
			fg.wisp.Rate = 45
			fg.wisp.Enabled = true
		end
		local startCF = fg.model:GetPivot()
		local m = fg.model
		task.spawn(function()
			local t0 = os.clock()
			while m.Parent and os.clock() - t0 < 0.45 do
				local a = (os.clock() - t0) / 0.45
				m:PivotTo(startCF + Vector3.new(0, a * 3.2, 0))
				for _, d in ipairs(m:GetDescendants()) do
					if d:IsA("BasePart") then
						d.Transparency = math.max(d.Transparency, a)
					end
				end
				RunService.RenderStepped:Wait()
			end
			if m.Parent then
				m:Destroy()
			end
		end)
	else
		fg.model:Destroy()
	end
end

local function clearFpp()
	if fppActive then
		fppActive.model:Destroy()
		fppActive = nil
	end
	selfCard.Visible = false
	selfFill.Size = UDim2.fromScale(0, 1)
end

local function syncPlayer(p: Player)
	local on = p:GetAttribute("ShoulderGhost") == true
	if p == localPlayer then
		if on then
			if not fppActive then
				fppActive = createFppLegs()
			end
		else
			clearFpp()
		end
	else
		if on then
			if not friendActive[p] then
				local fg = createFriendGhost(p)
				if fg then
					friendActive[p] = fg
				end
			end
		else
			clearFriend(p, false)
		end
	end
end

if FXRemote then
	FXRemote.OnClientEvent:Connect(function(kind: string, victimId: number)
		local victim = Players:GetPlayerByUserId(victimId)
		if kind == "exorcised" then
			local char = victim and victim.Character
			local head = char and (char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart"))
			if head and head:IsA("BasePart") then
				SoundBank.PlayOneShot("IncenseExtinguish", head, 35)
			end
			if victim == localPlayer then
				clearFpp()
			elseif victim then
				clearFriend(victim, true)
			end
		elseif kind == "timeout" or kind == "cancel" then
			if victim == localPlayer then
				clearFpp()
			elseif victim then
				clearFriend(victim, false)
			end
		elseif kind == "attach" then
			if victim then
				syncPlayer(victim)
			end
		end
	end)
end

local playerConns: { [Player]: RBXScriptConnection } = {}
local function watchPlayer(p: Player)
	if playerConns[p] then
		playerConns[p]:Disconnect()
	end
	playerConns[p] = p:GetAttributeChangedSignal("ShoulderGhost"):Connect(function()
		syncPlayer(p)
	end)
	syncPlayer(p)
end

Players.PlayerAdded:Connect(watchPlayer)
Players.PlayerRemoving:Connect(function(p)
	if playerConns[p] then
		playerConns[p]:Disconnect()
		playerConns[p] = nil
	end
	if p == localPlayer then
		clearFpp()
	else
		clearFriend(p, false)
	end
end)
for _, p in ipairs(Players:GetPlayers()) do
	watchPlayer(p)
end

-- ---------------------------------------------------------------- RenderStepped: ขยับผี + ขาห้อย + แถบสวดไล่ทุกเฟรม
RunService:BindToRenderStep("ShoulderGhostFXUpdate", Enum.RenderPriority.Camera.Value + 3, function()
	local now = os.clock()

	-- 1) มุมมอง "คนโดนเอง": ขาผีห้อยอยู่สองข้างอก เวลาคนโดนก้มมองจะเห็นเท้าผีแกว่งชัดโดยไม่บังมุมมองตรง
	if fppActive then
		local char = localPlayer.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local head = char and char:FindFirstChild("Head") :: BasePart?
		local neckPos, yawRot = if char then victimNeckAndYaw(char) else nil, CFrame.identity
		local progress = tonumber(localPlayer:GetAttribute("ShoulderGhostProgress")) or 0

		if char and root and neckPos then
			local moveSpd = Vector3.new(root.AssemblyLinearVelocity.X, 0, root.AssemblyLinearVelocity.Z).Magnitude
			local walkSwing = math.sin(now * 7.5) * math.min(moveSpd / 10, 1) * 14
			local idleSwing = math.sin(now * 2.1) * 5
			local kick = if progress > 0.01 then math.sin(now * 28) * (10 + progress * 22) else 0

			-- วางจุดเข่าชิดไหล่ซ้าย/ขวา เยื้องมาด้านหน้าอกเล็กน้อย (-Z คือด้านหน้าตัว)
			local base = CFrame.new(neckPos) * yawRot
			local leftBase = base * CFrame.new(-0.62, -0.05, -0.42)
			local rightBase = base * CFrame.new(0.62, -0.05, -0.42)

			fppActive.leftPivot.CFrame = leftBase * CFrame.Angles(math.rad(14 + idleSwing + walkSwing + kick), math.rad(10), math.rad(-5))
			fppActive.rightPivot.CFrame = rightBase * CFrame.Angles(math.rad(14 - idleSwing - walkSwing - kick), math.rad(-10), math.rad(5))

			-- เสียงหายใจแผ่วข้างคอทุก ~8–11 วิ (เฉพาะคนโดน)
			if head and now >= fppActive.nextBreathAt then
				fppActive.nextBreathAt = now + 8 + math.random() * 3.5
				local preset = if math.random() < 0.5 then "BreathNeckLeft" else "BreathNeckRight"
				SoundBank.PlayOneShot(preset, head, 12)
			end
		end

		if progress > 0.01 then
			selfCard.Visible = true
			selfLabel.Text = uiText("ShoulderGhostBeingHelped")
			selfFill.Size = UDim2.fromScale(math.clamp(progress, 0, 1), 1)
		else
			selfCard.Visible = false
		end
	end

	-- 2) มุมมอง "เพื่อนคนอื่น": ghost_child เกาะกระดูก neck + สั่นเมื่อโดนสวดไล่ + แถบสวดไล่เมื่อเรากำลังกด [G] ใกล้ๆ
	local myChar = localPlayer.Character
	local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart") :: BasePart?
	local amPraying = localPlayer:GetAttribute("Praying") == true

	for target, fg in pairs(friendActive) do
		local char = target.Character
		if not (char and char.Parent) then
			fg.bb.Enabled = false
			continue
		end
		local neckPos, yawRot = victimNeckAndYaw(char)
		local progress = tonumber(target:GetAttribute("ShoulderGhostProgress")) or 0
		if neckPos then
			local jitter = if progress > 0.01
				then Vector3.new(math.sin(now * 43) * 0.06 * progress, math.cos(now * 37) * 0.04 * progress, 0)
				else Vector3.zero
			local hipCF = (CFrame.new(neckPos + jitter) * yawRot) * CFrame.new(0, 0.32, 0.34)
			fg.model:PivotTo(hipCF * CFrame.new(-fg.hipsRel))
			poseShoulderRide(fg.bones, now, progress)
		end

		if fg.wisp then
			fg.wisp.Enabled = progress > 0.01
		end

		local head = char:FindFirstChild("Head") :: BasePart?
		local vRoot = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if head then
			fg.bb.Adornee = head
		end
		local near = myRoot ~= nil and vRoot ~= nil and (myRoot.Position - vRoot.Position).Magnitude <= EXORCISE_HINT_RANGE
		local showBar = amPraying and (near or progress > 0.01)
		fg.bb.Enabled = showBar
		if showBar then
			fg.bbLabel.Text = uiText("ShoulderGhostExorcising")
			fg.bbFill.Size = UDim2.fromScale(math.clamp(progress, 0, 1), 1)
		end
	end
end)
