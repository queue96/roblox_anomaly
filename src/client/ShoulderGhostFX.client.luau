--!strict
-- ShoulderGhostFX.client.luau
-- ภาพและเสียงของผีขี่คอเพื่อน (server/ShoulderGhost):
--   1) มุมมอง "เพื่อนคนอื่น": โมเดล ghost_child ขี่คอบนกระดูก neck ของเหยื่อ (ติด tag GhostOnly -> มองปกติไม่เห็น ต้องกด [G] เปิดตาทิพย์ถึงเห็น!)
--      - ระหว่างเพื่อนกด [G] สวดไล่ใกล้ๆ: ผีสั่นดิ้นแรงขึ้น + ควันแสงจางๆ (ไม่มีแถบบนหัว)
--   2) มุมมอง "คนที่โดนเอง (First-Person)": โมเดล ghost_child ตัวเดียวกัน ซ่อนลำตัวบน/หัว/ผม (กันบังกล้อง) เห็นขาผีเด็กห้อยแกว่งหน้าอกเวลาก้มมอง
--      - แถบล่างจอเมื่อเพื่อนกำลังสวดไล่ให้ (เสียงหายใจฟืดๆ ข้างคอตัดออกแล้ว 2026-12-16)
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

local worldFolder = Instance.new("Folder")
worldFolder.Name = "ShoulderGhostClientFX"
worldFolder.Parent = Workspace

local function getLang(): string
	local l = localPlayer:GetAttribute("Lang")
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
selfGui.ScreenInsets = Enum.ScreenInsets.None
selfGui.AutoLocalize = false
selfGui.DisplayOrder = 14
selfGui.Parent = playerGui
do
	local fit = Shared:FindFirstChild("UiFit")
	if fit then
		(require(fit) :: any).Attach(selfGui)
	end
end

-- แถบ "เพื่อนกำลังสวดช่วย" ล่างจอของคนโดน: ปิดแล้ว (ผู้ใช้ 2026-12-18 ตัดข้อความบอกตอนผีเด็กขี่คอออก) · true = เปิดคืน
local SHOW_SELF_BAR = false
local selfCard = Instance.new("Frame")
selfCard.Name = "ExorciseCard"
selfCard.AnchorPoint = Vector2.new(0.5, 1)
selfCard.Position = UDim2.new(0.5, 0, 1, -138) -- ยกสูงพ้นกล่องข้อความล่างจอบนมือถือ (360–430px)
selfCard.Size = UDim2.fromOffset(284, 48)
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
selfLabel.Size = UDim2.new(1, -20, 0, 20)
selfLabel.BackgroundTransparency = 1
selfLabel.FontFace = FONT
selfLabel.TextScaled = true
selfLabel.TextColor3 = CREAM
selfLabel.Text = ""
selfLabel.AutoLocalize = false
selfLabel.Parent = selfCard
local selfLabelMax = Instance.new("UITextSizeConstraint")
selfLabelMax.MaxTextSize = 14
selfLabelMax.MinTextSize = 9
selfLabelMax.Parent = selfLabel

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

-- ---------------------------------------------------------------- โคลน ghost_child (ใช้ทั้งมุมคนโดนเองและมุมเพื่อน)
local function cloneChildGhost(name: string): (Model?, { [string]: Bone }, Vector3)
	local models = ReplicatedStorage:FindFirstChild("GhostModels")
	local tpl = models and models:FindFirstChild("ghost_child")
	if not (tpl and tpl:IsA("Model")) then
		return nil, {}, Vector3.zero
	end
	local m = tpl:Clone()
	m.Name = name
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
	return m, bones, hipsRel
end

-- ---------------------------------------------------------------- 1) ขาผีเด็กห้อยในมุมมอง First-Person ของ "คนโดนเอง"
--   ใช้โมเดล ghost_child ตัวจริง (ผู้ใช้ 2026-12-16: ขาแท่งเดิมดูแปลก) ซ่อนลำตัวบน/หัว/ผม (อยู่ตรงกล้องพอดี จะบังจอ) เหลือสะโพก + ขา
local FPP_HIDE = { BodyUpper = true, BodyHead = true }
type FppLegs = {
	model: Model,
	bones: { [string]: Bone },
	hipsRel: Vector3,
}

local function createFppLegs(): FppLegs?
	local m, bones, hipsRel = cloneChildGhost("ShoulderGhostFppLegs")
	if not m then
		return nil
	end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CastShadow = false
			if FPP_HIDE[d.Name] or string.sub(d.Name, 1, 5) == "Hair_" then
				d.Transparency = 1
			end
		end
	end
	m.Parent = worldFolder
	return {
		model = m,
		bones = bones,
		hipsRel = hipsRel,
	}
end

-- ---------------------------------------------------------------- 2) โมเดลผีเด็กขี่คอฝั่ง "เพื่อนคนอื่น" (GhostOnly)
type FriendGhost = {
	model: Model,
	bones: { [string]: Bone },
	hipsRel: Vector3,
	wisp: ParticleEmitter?,
}

local function createFriendGhost(target: Player): FriendGhost?
	local m, bones, hipsRel = cloneChildGhost("ShoulderGhost_" .. target.UserId)
	if not m then
		return nil
	end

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

	-- ตั้ง VeilProp/VeilShow/VeilHide บนทุก BasePart ย่อยก่อน Parent และติด tag GhostOnly
	-- -> PrayerController ซ่อนจากตาปกติ (Transparency=1) และเผยให้เห็นเฉพาะตอนเพื่อนกด [G] เปิดตาทิพย์!
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and d.Name ~= "RootPart" then
			local showT = d.Transparency
			d:SetAttribute("VeilProp", "Transparency")
			d:SetAttribute("VeilShow", showT)
			d:SetAttribute("VeilHide", 1)
			d.Transparency = 1
			CollectionService:AddTag(d, "GhostOnly")
		end
	end
	m.Parent = worldFolder

	-- ไม่มีแถบสวดไล่บนหัวเพื่อนที่โดน (ผู้ใช้ 2026-12-16: "ไม่ต้องให้มีหลอดบนหัวเวลาเพื่อนสวด") เหลือแค่ผีสั่น + ควันแสง

	return {
		model = m,
		bones = bones,
		hipsRel = hipsRel,
		wisp = wisp,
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
	if banishAnim and fg.model.Parent then
		-- ไล่สำเร็จ: ลอยขึ้นและจางหายใน 0.45 วิ (ถอด GhostOnly ออกจากทุกชิ้นก่อนกัน PrayerController เขียนทับ)
		local sightOn = localPlayer:GetAttribute("PrayerSightOpen") == true
		for _, d in ipairs(fg.model:GetDescendants()) do
			if d:IsA("BasePart") then
				CollectionService:RemoveTag(d, "GhostOnly")
			end
		end
		if fg.wisp and sightOn then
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
		-- (เดิมเขียน `if char then victimNeckAndYaw(char) else nil, CFrame.identity` = if-expression คืนค่าเดียว yawRot เลยเป็น identity เสมอ ขาไม่หันตามตัว)
		local neckPos: Vector3?, yawRot = nil, CFrame.identity
		if char then
			neckPos, yawRot = victimNeckAndYaw(char)
		end
		local progress = tonumber(localPlayer:GetAttribute("ShoulderGhostProgress")) or 0

		if char and root and neckPos then
			local moveSpd = Vector3.new(root.AssemblyLinearVelocity.X, 0, root.AssemblyLinearVelocity.Z).Magnitude
			local walkSwing = math.sin(now * 7.5) * math.min(moveSpd / 10, 1) * 14
			local idleSwing = math.sin(now * 2.1) * 5
			local kick = if progress > 0.01 then math.sin(now * 28) * (10 + progress * 22) else 0

			-- ผีเด็กนั่งคร่อมคอ: สะโพกเยื้องไปหลังหัวกว่าที่เพื่อนเห็น (ไม่งั้นสะโพก/ต้นขาอยู่ตรงกล้องพอดี บังทั้งจอ)
			-- ต้นขากางคร่อมไหล่ หน้าแข้งชี้มาด้านหน้าและหุบเข้า = มองตรงเห็นปลายเท้าโผล่ขอบล่างจอ ก้มมองเห็นหน้าแข้งเต็มๆ (จูนจากภาพใน Play 2026-12-16)
			local hipCF = (CFrame.new(neckPos) * yawRot) * CFrame.new(0, 0.47, 0.64)
			fppActive.model:PivotTo(hipCF * CFrame.new(-fppActive.hipsRel))
			poseShoulderRide(fppActive.bones, now, progress)
			local b = fppActive.bones
			if b["thigh.L"] and b["thigh.R"] and b["shin.L"] and b["shin.R"] then
				b["thigh.L"].Transform = CFrame.Angles(math.rad(-78), math.rad(18), math.rad(-40))
				b["thigh.R"].Transform = CFrame.Angles(math.rad(-78), math.rad(-18), math.rad(40))
				b["shin.L"].Transform = CFrame.Angles(math.rad(35 + idleSwing + walkSwing + kick), 0, math.rad(30))
				b["shin.R"].Transform = CFrame.Angles(math.rad(35 - idleSwing - walkSwing - kick), 0, math.rad(-30))
			end
			-- (ตัดเสียงหายใจฟืดๆ ข้างคอออกแล้ว 2026-12-16 ผู้ใช้สั่ง)
		end

		if SHOW_SELF_BAR and progress > 0.01 then
			selfCard.Visible = true
			selfLabel.Text = uiText("ShoulderGhostBeingHelped")
			selfFill.Size = UDim2.fromScale(math.clamp(progress, 0, 1), 1)
		else
			selfCard.Visible = false
		end
	end

	-- 2) มุมมอง "เพื่อนคนอื่น": ghost_child เกาะกระดูก neck + สั่นเมื่อโดนสวดไล่ (ไม่มีแถบบนหัว)

	for target, fg in pairs(friendActive) do
		local char = target.Character
		if not (char and char.Parent) then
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
			fg.wisp.Enabled = progress > 0.01 and localPlayer:GetAttribute("PrayerSightOpen") == true
		end

	end
end)
