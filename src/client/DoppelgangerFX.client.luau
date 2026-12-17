--!strict
-- DoppelgangerFX.client.luau
-- ฝั่ง Client ของผีพรายจำแลง (server/Doppelganger):
--   - มองด้วยตาเปล่า: ชื่อบนหัวเหมือนเพื่อนเป๊ะ 100% (แบบเดียวกับ client/PlayerNameplates · ระยะ 11 studs) + ค่อยๆ หันคอมองตามอย่างเงียบๆ
--   - กด [G] เปิดตาทิพย์ (เฉพาะจอคนที่กด [G]):
--       1) ป้ายชื่อปลอมหายวับทันที
--       2) เผยร่างผีคอหักเอียง ~58° + กระตุกเบาๆ + ผิวหน้าซีดเย็น + เสียงกระซิบเย็นหลังคอ (ไม่มีหลอด UI บนหัว)
--       3) จ้องจากระยะปลอดภัย (> 2.6 studs) ส่งสัญญาณ "spot" ให้ Server สะสมครบ 3 วิ -> มันรู้ตัวแล้วถอยจมหาย
--   - ตอนจางหาย ("vanish"): เฟดตัวผีหายเข้าเงามืดอย่างนุ่มนวล

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SoundBank = require(Shared:WaitForChild("SoundBank")) :: any

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local DoppelRemote = remotes:WaitForChild("DoppelgangerEvent", 30) :: RemoteEvent?

local NAME_FONT = Font.fromEnum(Enum.Font.SpecialElite)
local INK = Color3.fromRGB(8, 7, 6)
local NAME_COLOR = Color3.fromRGB(205, 196, 178)
local PALE_SKIN = Color3.fromRGB(152, 166, 160)
local MAX_NAME_DIST = 11
local DANGER_DIST = 2.6 -- ต้องตรงกับ CONFIG.DangerDist ฝั่ง Server
local SPOT_RANGE = 36

local guiFolder = Instance.new("Folder")
guiFolder.Name = "DoppelgangerClientUI"
guiFolder.Parent = playerGui

local losParams = RaycastParams.new()
losParams.FilterType = Enum.RaycastFilterType.Exclude
local function hasClearLOS(fromPos: Vector3, toPos: Vector3, targetModel: Model): boolean
	local ignore: { Instance } = { targetModel }
	if localPlayer.Character then
		table.insert(ignore, localPlayer.Character)
	end
	local delta = toPos - fromPos
	if delta.Magnitude < 0.05 then
		return true
	end
	for _ = 1, 6 do
		losParams.FilterDescendantsInstances = ignore
		local hit = Workspace:Raycast(fromPos, delta, losParams)
		if not hit then
			return true
		end
		if hit.Instance.Transparency > 0.5 or not hit.Instance.CanCollide then
			table.insert(ignore, hit.Instance)
		else
			return false
		end
	end
	return true
end

local function isCutscene(): boolean
	return ReplicatedStorage:GetAttribute("CutsceneRunning") == true
end

local function isSightOpen(): boolean
	return localPlayer:GetAttribute("PrayerSightOpen") == true
end

type Tracked = {
	model: Model,
	driver: Model?,
	headPart: BasePart?,
	neckBone: Bone?,
	headBone: Bone?,
	headSA: SurfaceAppearance?,
	origSkin: Color3?,
	nameBB: BillboardGui,
	revealAlpha: number,
	revealedOnce: boolean,
	lookYaw: number,
	lastSpotSend: number,
	vanishing: boolean,
}

local tracked: { [Model]: Tracked } = {}

local function findBone(m: Instance, name: string): Bone?
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("Bone") and d.Name == name then
			return d
		end
	end
	return nil
end

local function createFakeNameplate(m: Model, anchor: BasePart): BillboardGui
	local fakeName = m:GetAttribute("FakeName")

	local bb = Instance.new("BillboardGui")
	bb.Name = "FakeTag_" .. tostring(m:GetAttribute("FakeUserId") or 0)
	bb.Adornee = anchor
	bb.Size = UDim2.fromOffset(180, 22)
	bb.StudsOffset = Vector3.new(0, if anchor.Name == "Head" then 1.3 else 2.75, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = MAX_NAME_DIST
	bb.LightInfluence = 0.35
	bb.ResetOnSpawn = false
	bb.AutoLocalize = false
	bb.Enabled = not isCutscene() and not isSightOpen()
	bb.Parent = guiFolder

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "DisplayName"
	nameLabel.Size = UDim2.fromScale(1, 1)
	nameLabel.BackgroundTransparency = 1
	nameLabel.FontFace = NAME_FONT
	nameLabel.TextSize = 14
	nameLabel.TextColor3 = NAME_COLOR
	nameLabel.TextTransparency = 0.22
	nameLabel.TextStrokeColor3 = INK
	nameLabel.TextStrokeTransparency = 0.45
	nameLabel.Text = if type(fakeName) == "string" then fakeName else "???"
	nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
	nameLabel.AutoLocalize = false
	nameLabel.Parent = bb

	return bb
end

local function attach(inst: Instance)
	if not inst:IsA("Model") or tracked[inst] then
		return
	end
	local m = inst
	task.spawn(function()
		local driver = (m:FindFirstChild("DriverNPC") or m:WaitForChild("DriverNPC", 5)) :: Model?
		if not (driver and m.Parent) or tracked[m] then
			return
		end
		local headPart = (driver:FindFirstChild("Head") or driver:WaitForChild("Head", 4) or m.PrimaryPart) :: BasePart?
		if not (headPart and m.Parent) or tracked[m] then
			return
		end

		local bodyHead = driver:FindFirstChild("BodyHead")
		local headSA = bodyHead and bodyHead:FindFirstChildOfClass("SurfaceAppearance")
		local origSkin: Color3? = nil
		if headSA then
			local ok, col = pcall(function()
				return (headSA :: any).Color
			end)
			if ok and typeof(col) == "Color3" then
				origSkin = col
			end
		end

		local nameBB = createFakeNameplate(m, headPart)

		tracked[m] = {
			model = m,
			driver = driver,
			headPart = headPart,
			neckBone = findBone(driver, "neck"),
			headBone = findBone(driver, "head"),
			headSA = headSA,
			origSkin = origSkin,
			nameBB = nameBB,
			revealAlpha = 0,
			revealedOnce = false,
			lookYaw = 0,
			lastSpotSend = 0,
			vanishing = false,
		}
	end)
end

local function detach(inst: Instance)
	if not inst:IsA("Model") then
		return
	end
	local t = tracked[inst]
	if t then
		tracked[inst] = nil
		t.nameBB:Destroy()
	end
end

CollectionService:GetInstanceAddedSignal("Doppelganger"):Connect(attach)
CollectionService:GetInstanceRemovedSignal("Doppelganger"):Connect(detach)
for _, inst in ipairs(CollectionService:GetTagged("Doppelganger")) do
	attach(inst)
end

if DoppelRemote then
	DoppelRemote.OnClientEvent:Connect(function(kind: string, m: any)
		if kind == "vanish" and typeof(m) == "Instance" and m:IsA("Model") then
			local t = tracked[m]
			if t then
				t.vanishing = true
				t.nameBB.Enabled = false
				-- หายไปเงียบๆ ไม่มีเสียง (ผู้ใช้ 2026-12-16)
			end
			task.spawn(function()
				local t0 = os.clock()
				while m.Parent and os.clock() - t0 < 1.1 do
					local a = (os.clock() - t0) / 1.1
					for _, d in ipairs(m:GetDescendants()) do
						if d:IsA("BasePart") then
							d.Transparency = math.max(d.Transparency, a)
						end
					end
					RunService.RenderStepped:Wait()
				end
			end)
		end
	end)
end

-- ---------------------------------------------------------------- RenderStepped: เผยร่างคอเอียงเฉพาะจอคนที่เปิดตาทิพย์ [G] + หันคอมองตาม
RunService:BindToRenderStep("DoppelgangerFXUpdate", Enum.RenderPriority.Camera.Value + 4, function(dt: number)
	local now = os.clock()
	local sight = isSightOpen()
	local cut = isCutscene()
	local cam = Workspace.CurrentCamera
	local myChar = localPlayer.Character
	local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart") :: BasePart?

	for m, t in pairs(tracked) do
		if not m.Parent then
			detach(m)
			continue
		end

		local state = m:GetAttribute("DoppelState")
		local showNormalTag = not cut and not sight and not t.vanishing and state == "active"
		t.nameBB.Enabled = showNormalTag

		-- ค่อยๆ สลับระหว่างร่างปกติ (0) <-> ร่างผีคอเอียงเมื่อเปิดตาทิพย์ (1) เฉพาะเครื่องนี้!
		local wantReveal = if sight and not cut then 1 else 0
		t.revealAlpha += (wantReveal - t.revealAlpha) * math.min(1, dt * 8)

		-- เปลี่ยนสีผิวหน้าเป็นสีซีดเย็นเฉพาะตอนเปิดตาทิพย์
		if t.headSA and t.origSkin then
			local col = t.origSkin:Lerp(PALE_SKIN, t.revealAlpha)
			pcall(function()
				(t.headSA :: any).Color = col
			end)
		end

		-- หันคอมองตามผู้เล่นที่ใกล้ที่สุดแบบเนียนๆ + หักคอเอียง ~58° เมื่อเปิดตาทิพย์!
		local neck, head = t.neckBone, t.headBone
		if neck or head then
			local targetYaw = 0
			if myRoot then
				local mp = m:GetPivot()
				local toMe = Vector3.new(myRoot.Position.X - mp.Position.X, 0, myRoot.Position.Z - mp.Position.Z)
				if toMe.Magnitude > 0.5 and toMe.Magnitude < 32 then
					local localDir = mp.Rotation:PointToObjectSpace(toMe.Unit)
					local raw = math.atan2(-localDir.X, -localDir.Z)
					targetYaw = math.clamp(raw, math.rad(-55), math.rad(55))
				end
			end
			t.lookYaw += (targetYaw - t.lookYaw) * math.min(1, dt * 2.5)

			local crooked = t.revealAlpha
			local twitch = if crooked > 0.3 then math.sin(now * 23) * math.rad(3.5) * crooked else 0
			local rollNeck = math.rad(28) * crooked + twitch * 0.5
			local rollHead = math.rad(32) * crooked + twitch
			local pitchHead = math.rad(16) * crooked

			if neck then
				neck.Transform = CFrame.Angles(pitchHead * 0.35, t.lookYaw * 0.45, rollNeck)
			end
			if head then
				head.Transform = CFrame.Angles(pitchHead * 0.65, t.lookYaw * 0.55, rollHead)
			end
		end

		-- จ้องจับผิดด้วยตาทิพย์ [G] จากระยะปลอดภัย (> 2.6 และ <= 36 studs) แบบไม่มีหลอด UI บนหัว (เช็ก LOS เฉพาะรอบส่ง 4 Hz ไม่ยิง Raycast ทุกเฟรม)
		if sight and not cut and not t.vanishing and state == "active" and cam and myRoot and t.headPart then
			local mp = m:GetPivot().Position
			local dx, dz = myRoot.Position.X - mp.X, myRoot.Position.Z - mp.Z
			local flatD = math.sqrt(dx * dx + dz * dz)
			if flatD > DANGER_DIST and flatD <= SPOT_RANGE and (not t.revealedOnce or (now - t.lastSpotSend) >= 0.25) then
				local toHead = (t.headPart.Position - cam.CFrame.Position)
				if toHead.Magnitude > 0.1 and cam.CFrame.LookVector:Dot(toHead.Unit) > 0.52 and hasClearLOS(cam.CFrame.Position, t.headPart.Position, m) then
					if not t.revealedOnce then
						t.revealedOnce = true
						SoundBank.PlayOneShot("BreathBehindSlow", t.headPart, 32)
					end
					if DoppelRemote and (now - t.lastSpotSend) >= 0.25 then
						t.lastSpotSend = now
						DoppelRemote:FireServer("spot")
					end
				end
			end
		end
	end
end)
