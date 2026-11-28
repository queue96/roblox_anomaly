--!strict
-- src/trailer/server/TrailerDirector.server.luau
-- ทำงานเฉพาะใน PumpLotTrailer.rbxl (Rojo พอร์ต 34874 · แยกจากเกมจริง 100%)
-- จัดฉากรถ ผี แสง ไฟร้าน ธูป แผงสังกะสี และซ่อนตัวผู้เล่นตอนถ่ายทีเซอร์
local RunService = game:GetService("RunService")
if not RunService:IsStudio() then
	return
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DriveMotion = require(Shared:WaitForChild("DriveMotion"))
local SoundBank = require(Shared:WaitForChild("SoundBank"))
local gameServer = ServerScriptService:WaitForChild("Server")
local GhostNPC = require(gameServer:WaitForChild("GhostNPC"))
local HumanNPC = require(gameServer:WaitForChild("HumanNPC"))
local Power = require(gameServer:WaitForChild("Power"))

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local TrailerCmd = remotes:FindFirstChild("TrailerCmd") :: RemoteEvent?
if not TrailerCmd then
	local r = Instance.new("RemoteEvent")
	r.Name = "TrailerCmd"
	r.Parent = remotes
	TrailerCmd = r
end

local stageFolder: Folder? = nil
local stageLightsFolder: Folder? = nil
local activeLoops: { RBXScriptConnection } = {}
local activeTweens: { Tween } = {}
local savedLightProps: { { inst: Instance, prop: string, val: any } } = {}
local savedPlayerPos: { [Player]: CFrame } = {}
local lightsDarkened = false

-- คลังโมเดลถาวรระหว่างถ่าย (Object Pool): เสกรถ+คนขับ+ผีครบทุกตัวครั้งเดียวตอนนับถอยหลัง 3..2..1
-- ระหว่างช็อตไม่ทำลายและไม่โคลนใหม่ แค่วาร์ป (PivotTo) เข้า-ออกฉากทันที = ไม่มีวันเห็นรถหรือตัวละครโหลดทีละชิ้นตอนตัดกล้อง!
local PARK_CF = CFrame.new(0, -180, 0)
local pool: { [string]: Model } = {}
local prayerGhostRelCF: CFrame = CFrame.new(0, 0, 0)
local poolBuilt = false

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.FilterDescendantsInstances = { Workspace.Terrain }
local function groundY(x: number, z: number): number
	local hit = Workspace:Raycast(Vector3.new(x, 60, z), Vector3.new(0, -120, 0), groundParams)
	return if hit then hit.Position.Y else 2.2
end

local function ensureStage(): Folder
	if stageFolder and stageFolder.Parent then
		return stageFolder
	end
	local old = Workspace:FindFirstChild("TrailerStage")
	if old then
		old:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = "TrailerStage"
	f.Parent = Workspace
	stageFolder = f
	return f
end

local function ensureStageLights(): Folder
	local st = ensureStage()
	if stageLightsFolder and stageLightsFolder.Parent == st then
		return stageLightsFolder
	end
	local old = st:FindFirstChild("TrailerStageLights")
	if old then
		old:Destroy()
	end
	local lf = Instance.new("Folder")
	lf.Name = "TrailerStageLights"
	lf.Parent = st
	stageLightsFolder = lf
	return lf
end

local function clearLoops()
	for _, c in ipairs(activeLoops) do
		c:Disconnect()
	end
	table.clear(activeLoops)
	for _, t in ipairs(activeTweens) do
		pcall(function()
			t:Cancel()
		end)
	end
	table.clear(activeTweens)
end

local function parkAllPooled()
	clearLoops()
	if stageLightsFolder and stageLightsFolder.Parent then
		stageLightsFolder:ClearAllChildren()
	end
	for _, m in pairs(pool) do
		if m and m.Parent then
			m:SetAttribute("TrailerMoveKind", nil)
			m:PivotTo(PARK_CF)
		end
	end
end

local function destroyPool()
	clearLoops()
	table.clear(pool)
	poolBuilt = false
	stageLightsFolder = nil
	if stageFolder and stageFolder.Parent then
		stageFolder:ClearAllChildren()
	end
end

-- ย้ายตัวผู้เล่นออกนอกเฟรมทั้งหมดตอนถ่าย (แก้บักตัวละครยืนหลังเคาน์เตอร์ในช็อตร้าน/วิทยุ)
local function parkPlayers(hide: boolean)
	for _, p in ipairs(Players:GetPlayers()) do
		local char = p.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp then
			if hide then
				if not savedPlayerPos[p] then
					savedPlayerPos[p] = hrp.CFrame
				end
				hrp.Anchored = true
				hrp.CFrame = CFrame.new(0, 120, 160)
			else
				hrp.Anchored = false
				local orig = savedPlayerPos[p]
				if orig then
					hrp.CFrame = orig
					savedPlayerPos[p] = nil
				end
			end
		end
	end
end

-- ---------------------------------------------------------------- อุปกรณ์ฉาก (แผงร้าน / ธูป / ไฟ)
local function setShutter(open: boolean, instant: boolean)
	local ip = Workspace:FindFirstChild("InteractiveProps")
	local door = ip and ip:FindFirstChild("ShutterDoor") :: BasePart?
	if not door then
		return
	end
	local targetY = if open then (door:GetAttribute("OpenY") or 15.5) else (door:GetAttribute("ClosedY") or 6.0)
	local p = door.Position
	if instant then
		door.Position = Vector3.new(p.X, targetY, p.Z)
	else
		-- เสียงปิดแผงเล่นฝั่ง Client ที่คุมความดังพอดีกับเพลงหลักแล้ว (ไม่เล่นซ้ำซ้อนที่ volume 2.2)
		local tw = TweenService:Create(door, TweenInfo.new(0.42, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out), {
			Position = Vector3.new(p.X, targetY, p.Z),
		})
		table.insert(activeTweens, tw)
		tw:Play()
	end
end

local function setIncenseLit(count: number)
	local spirit = Workspace:FindFirstChild("SpiritHouse")
	if not spirit then
		return
	end
	for i = 1, 3 do
		local tip = spirit:FindFirstChild("Incense" .. i .. "_Neon", true) :: BasePart?
		if tip then
			local lit = i <= count
			tip.Material = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
			tip.Color = if lit then Color3.fromRGB(255, 95, 30) else Color3.fromRGB(48, 44, 42)
			for _, d in ipairs(tip:GetDescendants()) do
				if d:IsA("Light") or d:IsA("ParticleEmitter") then
					d.Enabled = lit
				end
			end
		end
	end
end

local LIGHT_PARTS = {
	NeonLightPart = true,
	ShackLight_Neon = true,
	ShackLightBulb = true,
	Bulb = true,
	Filament = true,
	StormLantern_Neon = true,
}

local function setShopDark(dark: boolean)
	if dark == lightsDarkened then
		return
	end
	lightsDarkened = dark
	if not dark then
		for _, rec in ipairs(savedLightProps) do
			if rec.inst.Parent then
				pcall(function()
					(rec.inst :: any)[rec.prop] = rec.val
				end)
			end
		end
		table.clear(savedLightProps)
		return
	end
	table.clear(savedLightProps)
	local env = Workspace:FindFirstChild("MapEnvironment")
	if env then
		for _, d in ipairs(env:GetDescendants()) do
			if d:IsA("BasePart") and LIGHT_PARTS[d.Name] then
				table.insert(savedLightProps, { inst = d, prop = "Material", val = d.Material })
				table.insert(savedLightProps, { inst = d, prop = "Color", val = d.Color })
				d.Material = Enum.Material.SmoothPlastic
				d.Color = Color3.fromRGB(45, 44, 40)
				for _, l in ipairs(d:GetDescendants()) do
					if l:IsA("Light") then
						table.insert(savedLightProps, { inst = l, prop = "Enabled", val = l.Enabled })
						l.Enabled = false
					end
				end
			end
		end
	end
end

local flickerToken = 0
local function flickerShopLights()
	flickerToken += 1
	local myTok = flickerToken
	task.spawn(function()
		for _, step in ipairs({ { true, 0.08 }, { false, 0.10 }, { true, 0.08 }, { false, 0.06 } }) do
			if myTok ~= flickerToken or not stageFolder or not stageFolder.Parent then
				break
			end
			setShopDark(step[1] :: boolean)
			task.wait(step[2] :: number)
		end
	end)
end

local function flickerPoleLamp()
	local env = Workspace:FindFirstChild("MapEnvironment")
	local road = env and env:FindFirstChild("DirtRoad")
	local neon = road and road:FindFirstChild("NeonLightPart") :: BasePart?
	local light = neon and neon:FindFirstChild("FlickerLight") :: PointLight?
	if not neon or not light then
		return
	end
	local origB = light.Brightness
	local origCol = neon.Color
	task.spawn(function()
		for _, step in ipairs({ { 0.12, 0.07 }, { 1.0, 0.08 }, { 0.04, 0.12 }, { 1.25, 0.06 }, { 0.18, 0.08 }, { 1.0, 0.01 } }) do
			if not stageFolder or not stageFolder.Parent then
				break
			end
			light.Brightness = origB * step[1]
			neon.Color = if step[1] < 0.5 then Color3.fromRGB(70, 68, 58) else origCol
			task.wait(step[2])
		end
		light.Brightness = origB
		neon.Color = origCol
	end)
end

local function setBanyanShadowVisible(show: boolean)
	local anom = Workspace:FindFirstChild("AnomalyProps")
	local shadow = anom and anom:FindFirstChild("BanyanShadowAnomaly")
	if not shadow then
		return
	end
	for _, d in ipairs(shadow:GetDescendants()) do
		if d:IsA("BasePart") and d.Name ~= "RootPart" then
			d.Transparency = if show then 0.12 else 1
		end
	end
end

-- แทนที่คนขับหุ่นบล็อกด้วยชาวบ้านจริง (HumanNPC.SeatIn)
local function humanizeBikeDriver(v: Model)
	local old = v:FindFirstChild("DriverNPC") :: Model?
	if not old or old:GetAttribute("Human") or not HumanNPC.Available() then
		return
	end
	local torso = old:FindFirstChild("Torso") :: BasePart?
	if not torso then
		return
	end
	local piv = v:GetPivot()
	local rot = piv - piv.Position
	local hip = CFrame.new((torso.CFrame * CFrame.new(0, -torso.Size.Y / 2, 0)).Position) * rot * CFrame.new(0, 0.12, 0.15)
	local targets: { [string]: any } = {}
	local hipX = piv:PointToObjectSpace(hip.Position).X
	for _, part in ipairs(old:GetDescendants()) do
		if part:IsA("BasePart") and (part.Name == "Hand" or part.Name == "LeftFoot" or part.Name == "RightFoot") then
			local lp = piv:PointToObjectSpace(part.Position)
			local right = lp.X > hipX
			local side = if right then 1 else -1
			if part.Name == "Hand" then
				local key = if right then "handR" else "handL"
				targets[key] = {
					pos = piv:PointToWorldSpace(lp),
					pole = piv:PointToWorldSpace(lp + Vector3.new(side * 1.2, -1.2, 1.0)),
				}
			else
				local key = if right then "footR" else "footL"
				local fp = Vector3.new(hipX + side * math.max(0.6, math.abs(lp.X - hipX) * 0.8), lp.Y + 0.1, lp.Z + 0.45)
				targets[key] = {
					pos = piv:PointToWorldSpace(fp),
					pole = piv:PointToWorldSpace(fp + Vector3.new(side * 1.6, 1.4, -0.8)),
				}
			end
		end
	end
	HumanNPC.SeatIn(v, hip, "ride_moto", { gender = "male", noHat = true }, targets)
end

local function spawnTrailerVehicle(name: string, cf: CFrame, boostHeadlights: boolean): Model?
	local vt = ServerStorage:FindFirstChild("VehicleTemplates")
	local tmpl = vt and vt:FindFirstChild(name) :: Model?
	if not tmpl then
		warn("[TrailerDirector] Missing VehicleTemplate:", name)
		return nil
	end
	local v = tmpl:Clone()
	v.Name = "Trailer_" .. name
	for _, d in ipairs(v:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
		elseif d:IsA("Seat") or d:IsA("VehicleSeat") then
			d.Disabled = true
		elseif d:IsA("Script") or d:IsA("LocalScript") then
			d.Disabled = true
		elseif d:IsA("SpotLight") then
			d.Enabled = true
			if boostHeadlights then
				d.Brightness = math.min(math.max(d.Brightness, 2.2), 2.8)
				d.Range = math.min(math.max(d.Range, 36), 44)
				d.Angle = math.min(d.Angle, 55)
				d.Color = Color3.fromRGB(255, 212, 142)
				d.Shadows = false
			end
		elseif d:IsA("PointLight") then
			d.Enabled = true
		end
	end
	local gp = v:FindFirstChild("GhostPassenger")
	if gp then
		for _, d in ipairs(gp:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Transparency = 1
			end
		end
	end
	v:PivotTo(cf)
	v.Parent = ensureStage()
	if boostHeadlights then
		-- ดวงไฟหน้าโทนส้มอุ่นแบบไฟหน้ารถกระบะเก่า (เห็นชัดในหมอกแต่นุ่มตา ไม่จ้าจนแสบตา!)
		for _, side in ipairs({ -2.0, 2.0 }) do
			local orb = Instance.new("Part")
			orb.Name = if side < 0 then "TrailerHL_L" else "TrailerHL_R"
			orb.Shape = Enum.PartType.Ball
			orb.Size = Vector3.new(0.45, 0.35, 0.35)
			orb.Material = Enum.Material.Neon
			orb.Color = Color3.fromRGB(215, 162, 88)
			orb.Anchored = true
			orb.CanCollide = false
			orb.CanQuery = false
			orb.CastShadow = false
			orb.CFrame = cf * CFrame.new(side, 2.6, -7.2)
			orb.Parent = v
			local halo = Instance.new("PointLight")
			halo.Color = Color3.fromRGB(255, 200, 125)
			halo.Brightness = 0.85
			halo.Range = 14
			halo.Shadows = false
			halo.Parent = orb
		end
		local beamPart = Instance.new("Part")
		beamPart.Name = "TrailerHeadlightEmitter"
		beamPart.Size = Vector3.new(4, 1, 1)
		beamPart.Transparency = 1
		beamPart.Anchored = true
		beamPart.CanCollide = false
		-- กดลำแสงลงพื้นถนนเล็กน้อย (-8°) ให้สาดพื้นดินลูกรัง ไม่แยงตรงเข้าเลนส์กล้อง!
		beamPart.CFrame = cf * CFrame.new(0, 2.5, -7.4) * CFrame.Angles(math.rad(-8), 0, 0)
		beamPart.Parent = v
		local spot = Instance.new("SpotLight")
		spot.Face = Enum.NormalId.Front
		spot.Brightness = 3.2
		spot.Range = 42
		spot.Angle = 52
		spot.Color = Color3.fromRGB(255, 212, 145)
		spot.Shadows = false
		spot.Parent = beamPart
	end
	return v
end

local function addRimLight(parent: Instance, pos: Vector3, color: Color3, brightness: number, range: number): PointLight
	local p = Instance.new("Part")
	p.Name = "TrailerRimLight"
	p.Size = Vector3.new(0.4, 0.4, 0.4)
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.Position = pos
	p.Parent = parent
	local l = Instance.new("PointLight")
	l.Color = color
	l.Brightness = brightness
	l.Range = range
	l.Shadows = false
	l.Parent = p
	return l
end

-- สร้างโมเดลรถ/คนขับ/ผีทั้งหมดครั้งเดียวลงใน TrailerStage (วางเรียงหน้ากล้องตอนวอร์มอัปเพื่อให้ GPU อัปโหลด Mesh+Texture 100%)
local function buildPool(forWarmup: boolean)
	if poolBuilt and stageFolder and stageFolder.Parent then
		local ok = true
		for _, k in ipairs({ "roadPickup", "tani", "dancer", "bike", "shroudPickup", "shroud", "krasue", "pret", "twistTani" }) do
			if not (pool[k] and pool[k].Parent) then
				ok = false
				break
			end
		end
		if ok then
			return
		end
	end
	destroyPool()
	local st = ensureStage()
	ensureStageLights()

	local basePos = Vector3.new(0, 14, -42)
	local faceCam = Vector3.new(0, 14, -74)
	local function slotCF(dx: number, dz: number): CFrame
		if not forWarmup then
			return PARK_CF
		end
		local p = basePos + Vector3.new(dx, 0, dz)
		return CFrame.lookAt(p, faceCam)
	end

	-- 1) กระบะฉากเปิด (road)
	local roadPickup = spawnTrailerVehicle("ThaiPickupOld", slotCF(16, 4), true)
		or spawnTrailerVehicle("ThaiSedanSoluna", slotCF(16, 4), true)
	if roadPickup then
		roadPickup.Name = "Trailer_RoadPickup"
		pool.roadPickup = roadPickup
	end

	-- 2) มอไซค์ + คนขับชาวบ้านจริง + ผีไร้หัวซ้อนท้าย (prayersight)
	local bikeCF = slotCF(-16, 2)
	local bike = spawnTrailerVehicle("CustomerBike", bikeCF, false)
	if bike then
		bike.Name = "Trailer_CustomerBike"
		for _, d in ipairs(bike:GetDescendants()) do
			if d:IsA("SpotLight") or d:IsA("PointLight") then
				d.Brightness = math.min(d.Brightness, 0.75)
				d.Range = math.min(d.Range, 16)
			elseif d:IsA("BasePart") and d.Name == "Headlight" then
				d.Material = Enum.Material.SmoothPlastic
				d.Color = Color3.fromRGB(215, 175, 115)
			end
		end
		humanizeBikeDriver(bike)
		pool.bike = bike

		local gp = bike:FindFirstChild("GhostPassenger")
		local torso = gp and gp:FindFirstChild("Torso") :: BasePart?
		local PILLION_LIFT = 0.42
		local hipCF = if torso
			then CFrame.new(torso.CFrame:PointToWorldSpace(Vector3.new(0, -1.05 + PILLION_LIFT, 0))) * bike:GetPivot().Rotation
			else bike:GetPivot() * CFrame.new(0, 3.05, 2.25)
		local pGhost = GhostNPC.SpawnSeated("ghost_headless", hipCF, "pillion_hug")
		if pGhost then
			pGhost.Name = "TrailerPrayerGhost"
			prayerGhostRelCF = bike:GetPivot():ToObjectSpace(pGhost:GetPivot())
			for _, p in ipairs(GhostNPC.VisibleParts(pGhost)) do
				p:SetAttribute("OrigTrans", p.Transparency)
				-- ตอนวอร์มอัปเปิดให้เห็นจริงเพื่อให้ GPU อัปโหลด Mesh/Texture เข้า VRAM แล้วค่อยซ่อนตอน warmup_clear!
				p.Transparency = if forWarmup then p.Transparency else 1
			end
			pGhost.Parent = st
			pool.prayerGhost = pGhost
		end
	end

	-- 3) กระบะ + ศพห่อผ้า (shroud)
	local shroudPickup = spawnTrailerVehicle("ThaiPickupOld", slotCF(0, 8), false)
	if shroudPickup then
		shroudPickup.Name = "Trailer_ShroudPickup"
		for _, d in ipairs(shroudPickup:GetDescendants()) do
			if d:IsA("SpotLight") or d:IsA("PointLight") then
				d.Brightness = math.min(d.Brightness, 0.8)
			end
		end
		pool.shroudPickup = shroudPickup
	end
	local shroud = GhostNPC.Spawn("ghost_shroud", slotCF(0, -6), "shroud_idle")
	if shroud then
		shroud.Name = "ghost_shroud"
		shroud:SetAttribute("FocusBone", "head")
		shroud:SetAttribute("LookAtCamera", true)
		shroud.Parent = st
		pool.shroud = shroud
	end

	-- 4) ผีตานีในดงกล้วย (tani)
	local tani = GhostNPC.Spawn("ghost_tani", slotCF(-12, -8), "tani_wave")
	if tani then
		tani.Name = "ghost_tani"
		tani:SetAttribute("FocusBone", "head")
		tani:SetAttribute("LookAtCamera", true)
		tani:SetAttribute("ArmsDown", 0.92)
		tani:SetAttribute("TrailerGentleWave", true)
		tani:SetAttribute("StillBones", "root,hips,spine,chest,neck,head,shoulder.L,shoulder.R,upper_arm.L,upper_arm.R,forearm.L,forearm.R,hand.L,hand.R,thigh.L,thigh.R,shin.L,shin.R,foot.L,foot.R,toe.L,toe.R")
		tani.Parent = st
		pool.tani = tani
	end

	-- 5) นางรำใต้ต้นไทร (banyan)
	local dancer = GhostNPC.Spawn("ghost_dancer", slotCF(-6, -8), "dancer_dance")
	if dancer then
		dancer.Name = "ghost_dancer"
		dancer.Parent = st
		pool.dancer = dancer
	end

	-- 6) กระสือ (krasue)
	local krasue = GhostNPC.Spawn("Krasue", slotCF(6, -6), "Float")
	if krasue then
		krasue.Name = "Krasue"
		krasue.Parent = st
		addRimLight(krasue, krasue:GetPivot().Position - Vector3.new(0, 1.0, 0), Color3.fromRGB(255, 120, 45), 5.0, 30)
		pool.krasue = krasue
	end

	-- 7) เปรต (pret)
	local pret = GhostNPC.Spawn("Pret", slotCF(14, -8), "TallSlowWalk")
	if pret then
		pret.Name = "Pret"
		pret.Parent = st
		local rimBody = addRimLight(pret, pret:GetPivot().Position + Vector3.new(2, 18, 6), Color3.fromRGB(130, 195, 220), 2.8, 45)
		if rimBody.Parent then rimBody.Parent.Name = "PretRimBody" end
		pool.pret = pret
	end

	-- 8) นางตานียืนนิ่งข้างศาลพระภูมิ (twist)
	local twistTani = GhostNPC.Spawn("ghost_tani", slotCF(-18, -8), "tani_wave")
	if twistTani then
		twistTani.Name = "TrailerTwistGhost"
		twistTani:SetAttribute("FocusBone", "head")
		twistTani:SetAttribute("LookAtCamera", true)
		twistTani:SetAttribute("ArmsDown", 1.0)
		twistTani:SetAttribute("StillBones", "root,hips,spine,chest,neck,head,shoulder.L,shoulder.R,upper_arm.L,upper_arm.R,forearm.L,forearm.R,hand.L,hand.R,thigh.L,thigh.R,shin.L,shin.R,foot.L,foot.R,toe.L,toe.R")
		twistTani.Parent = st
		pool.twistTani = twistTani
	end

	poolBuilt = true
end

-- ---------------------------------------------------------------- จัดฉากแต่ละช็อต (วาร์ปโมเดลจาก Pool ทันที 0ms ไม่โคลนใหม่!)
local function stageShot(shotId: string, arg: any)
	ensureStage()

	if shotId == "prep_mode" then
		ReplicatedStorage:SetAttribute("TestMode", true)
		local devEv = ServerStorage:FindFirstChild("DevDecision") :: BindableEvent?
		if devEv then
			pcall(function()
				devEv:Fire("shopready")
			end)
		end
		pcall(function()
			Power.Restore()
			Power.SetBreaker(true, true)
		end)
		parkPlayers(true)
		setShopDark(false)
		setShutter(true, true)
		setIncenseLit(3)
		setBanyanShadowVisible(false)
		return
	end

	if shotId == "warmup" then
		buildPool(true)
		return
	end

	if shotId == "warmup_clear" then
		parkAllPooled()
		local pg = pool.prayerGhost
		if pg and pg.Parent then
			for _, p in ipairs(GhostNPC.VisibleParts(pg)) do
				p.Transparency = 1
			end
		end
		return
	end

	if shotId == "cleanup" then
		destroyPool()
		parkPlayers(false)
		setShopDark(false)
		setShutter(true, true)
		setIncenseLit(3)
		setBanyanShadowVisible(false)
		if stageFolder and stageFolder.Parent then
			stageFolder:Destroy()
			stageFolder = nil
		end
		return
	end

	if not string.match(shotId, "^cue_") then
		if not poolBuilt then
			buildPool(false)
		end
		parkAllPooled()
		pcall(function()
			Power.Restore()
			Power.SetBreaker(true, true)
		end)
		setShopDark(false)
		setShutter(true, true)
		setIncenseLit(3)
		setBanyanShadowVisible(false)
	end

	local lights = ensureStageLights()

	if shotId == "road" then
		local startX, endX, z = -124, 16, -10.5
		local y0 = groundY(startX, z)
		local startCF = CFrame.lookAt(Vector3.new(startX, y0, z), Vector3.new(endX, y0, z))
		local car = pool.roadPickup
		if car and car.Parent then
			car:PivotTo(startCF)
			local beam = car:FindFirstChild("TrailerHeadlightEmitter") :: BasePart?
			local hlL = car:FindFirstChild("TrailerHL_L") :: BasePart?
			local hlR = car:FindFirstChild("TrailerHL_R") :: BasePart?
			if beam then beam.CFrame = startCF * CFrame.new(0, 2.5, -7.4) * CFrame.Angles(math.rad(-8), 0, 0) end
			if hlL then hlL.CFrame = startCF * CFrame.new(-2.0, 2.6, -7.2) end
			if hlR then hlR.CFrame = startCF * CFrame.new(2.0, 2.6, -7.2) end
			car:SetAttribute("TrailerMoveKind", "road")
			car:SetAttribute("TrailerMoveDur", tonumber(arg) or 5.6)
		end

	elseif shotId == "cue_go" then
		local st = ensureStage()
		for _, m in ipairs(st:GetChildren()) do
			local kind = m:GetAttribute("TrailerMoveKind")
			if kind == "road" and m:IsA("Model") then
				local startX, endX, z = -124, 16, -10.5
				local dur = tonumber(m:GetAttribute("TrailerMoveDur")) or 5.6
				local beam = m:FindFirstChild("TrailerHeadlightEmitter") :: BasePart?
				local hlL = m:FindFirstChild("TrailerHL_L") :: BasePart?
				local hlR = m:FindFirstChild("TrailerHL_R") :: BasePart?
				local wheels = DriveMotion.WheelsOf(m)
				local prevX = startX
				local t0 = os.clock()
				local conn = RunService.Heartbeat:Connect(function()
					if not m.Parent then return end
					local a = math.clamp((os.clock() - t0) / dur, 0, 1)
					local x = startX + (endX - startX) * a
					local step = x - prevX
					prevX = x
					local y = groundY(x, z)
					local cf = CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(x + 12, y, z))
					m:PivotTo(cf)
					if step > 0.001 then
						local right = cf.RightVector
						for _, w in ipairs(wheels) do
							local ang = DriveMotion.SpinAngle(w, step)
							local c = w.Position
							w.CFrame = CFrame.new(c) * CFrame.fromAxisAngle(right, -ang) * (w.CFrame - c)
						end
					end
					if beam then beam.CFrame = cf * CFrame.new(0, 2.5, -7.4) * CFrame.Angles(math.rad(-8), 0, 0) end
					if hlL then hlL.CFrame = cf * CFrame.new(-2.0, 2.6, -7.2) end
					if hlR then hlR.CFrame = cf * CFrame.new(2.0, 2.6, -7.2) end
				end)
				table.insert(activeLoops, conn)
			elseif kind == "krasue" and m:IsA("Model") then
				local p0 = Vector3.new(-48, 11.2, -56)
				local p1 = Vector3.new(-24, 9.2, -34)
				local dur = tonumber(m:GetAttribute("TrailerMoveDur")) or 3.5
				local glowPart = m:FindFirstChild("TrailerRimLight") :: BasePart?
				local glow = glowPart and glowPart:FindFirstChildOfClass("PointLight")
				local t0 = os.clock()
				local conn = RunService.Heartbeat:Connect(function()
					if not m.Parent then return end
					local t = os.clock() - t0
					local a = math.clamp(t / dur, 0, 1)
					local pos = p0:Lerp(p1, a) + Vector3.new(math.sin(t * 2.2) * 1.6, math.sin(t * 3.0) * 0.6, 0)
					m:PivotTo(CFrame.lookAt(pos, p1 + Vector3.new(6, -0.5, 10)))
					if glowPart then glowPart.Position = pos - Vector3.new(0, 1.0, 0) end
					if glow then glow.Brightness = 4.0 + math.sin(t * 9) * 1.2 end
				end)
				table.insert(activeLoops, conn)
			elseif kind == "pret" and m:IsA("Model") then
				local p0x, p1x, pz = -36, 4, -14.5
				local dur = tonumber(m:GetAttribute("TrailerMoveDur")) or 3.8
				local bodyPart = m:FindFirstChild("PretRimBody") :: BasePart?
				local t0 = os.clock()
				local conn = RunService.Heartbeat:Connect(function()
					if not m.Parent then return end
					local a = math.clamp((os.clock() - t0) / dur, 0, 1)
					local x = p0x + (p1x - p0x) * a
					local y = groundY(x, pz)
					m:PivotTo(CFrame.lookAt(Vector3.new(x, y, pz), Vector3.new(x + 12, y, pz)))
					if bodyPart then bodyPart.Position = Vector3.new(x + 2, y + 18, pz + 6) end
				end)
				table.insert(activeLoops, conn)
			end
		end

	elseif shotId == "shrine" then
		setIncenseLit(3)
		addRimLight(lights, Vector3.new(-38.5, 8.2, 11.2), Color3.fromRGB(255, 145, 55), 2.5, 14)

	elseif shotId == "cue_extinguish_incense" then
		setIncenseLit(2)

	elseif shotId == "shack" then
		setShutter(true, true)
		setShopDark(false)

	elseif shotId == "cue_flicker_pole" then
		flickerPoleLamp()

	elseif shotId == "radio" then
		setShutter(true, true)
		setShopDark(false)

	elseif shotId == "cue_flicker_shop" then
		flickerShopLights()

	elseif shotId == "cue_power_cut" then
		flickerToken += 1
		setShopDark(true)

	elseif shotId == "tani" then
		local tx, tz = 25.0, 6.0
		local ty = groundY(tx, tz)
		local cf = CFrame.lookAt(Vector3.new(tx, ty, tz), Vector3.new(15, ty, -2))
		local m = pool.tani
		if m and m.Parent then
			m:PivotTo(cf)
			addRimLight(lights, Vector3.new(22.2, ty + 4.8, 3.5), Color3.fromRGB(130, 225, 185), 2.3, 16)
		end

	elseif shotId == "banyan" then
		setBanyanShadowVisible(true)
		local dx, dz = -33, 6.5
		local dy = groundY(dx, dz)
		local cf = CFrame.lookAt(Vector3.new(dx, dy, dz), Vector3.new(-22, dy, -4))
		local m = pool.dancer
		if m and m.Parent then
			m:PivotTo(cf)
			addRimLight(lights, Vector3.new(dx - 2, dy + 5.5, dz + 3), Color3.fromRGB(140, 195, 220), 1.7, 18)
		end
		addRimLight(lights, Vector3.new(-41.5, 7.5, 17.0), Color3.fromRGB(160, 210, 225), 1.3, 12)

	elseif shotId == "prayersight" then
		setShutter(true, true)
		setShopDark(false)
		local sx, sz = -4.2, -7.3
		local sy = groundY(sx, sz)
		local bikeCF = CFrame.lookAt(Vector3.new(sx, sy, sz), Vector3.new(sx + 12, sy, sz))
		local bike = pool.bike
		if bike and bike.Parent then
			bike:PivotTo(bikeCF)
			local ghost = pool.prayerGhost
			if ghost and ghost.Parent then
				ghost:PivotTo(bikeCF * prayerGhostRelCF)
				for _, p in ipairs(GhostNPC.VisibleParts(ghost)) do
					p.Transparency = 1
				end
			end
			addRimLight(lights, Vector3.new(sx + 0.5, sy + 6.2, sz + 5.2), Color3.fromRGB(235, 195, 145), 0.95, 15)
		end

	elseif shotId == "cue_reveal_prayer_ghost" then
		local ghost = pool.prayerGhost
		if ghost and ghost.Parent then
			for _, p in ipairs(GhostNPC.VisibleParts(ghost)) do
				local orig = tonumber(p:GetAttribute("OrigTrans")) or 0
				local tw = TweenService:Create(p, TweenInfo.new(0.85, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
					Transparency = orig,
				})
				table.insert(activeTweens, tw)
				tw:Play()
			end
			local piv = ghost:GetPivot().Position
			addRimLight(lights, piv + Vector3.new(-1.8, 3.6, -2.6), Color3.fromRGB(140, 215, 232), 1.45, 15)
		end

	elseif shotId == "shroud" then
		setShutter(true, true)
		setShopDark(false)
		local sx, sz = -4.2, -7.3
		local sy = groundY(sx, sz)
		local truckCF = CFrame.lookAt(Vector3.new(sx, sy, sz), Vector3.new(sx + 12, sy, sz))
		local truck = pool.shroudPickup
		if truck and truck.Parent then
			truck:PivotTo(truckCF)
			local shroud = pool.shroud
			if shroud and shroud.Parent then
				shroud:PivotTo(truckCF * CFrame.new(0, 3.7, 4.6) * CFrame.Angles(0, math.pi, 0))
				addRimLight(lights, Vector3.new(-12.6, 10.8, -6.3), Color3.fromRGB(160, 222, 238), 1.55, 14)
			end
		end

	elseif shotId == "shutter_slam" then
		setShutter(true, true)
		setShopDark(false)

	elseif shotId == "cue_slam_shutter" then
		setShutter(false, false)

	elseif shotId == "krasue" then
		setShutter(false, true)
		local p0 = Vector3.new(-48, 11.2, -56)
		local p1 = Vector3.new(-24, 9.2, -34)
		local m = pool.krasue
		if m and m.Parent then
			m:PivotTo(CFrame.lookAt(p0, p1))
			local glowPart = m:FindFirstChild("TrailerRimLight") :: BasePart?
			if glowPart then glowPart.Position = p0 - Vector3.new(0, 1.0, 0) end
			m:SetAttribute("TrailerMoveKind", "krasue")
			m:SetAttribute("TrailerMoveDur", tonumber(arg) or 3.5)
		end

	elseif shotId == "pret" then
		setShutter(false, true)
		local p0x, p1x, pz = -36, 4, -14.5
		local py = groundY(p0x, pz)
		local m = pool.pret
		if m and m.Parent then
			m:PivotTo(CFrame.lookAt(Vector3.new(p0x, py, pz), Vector3.new(p1x, py, pz)))
			local bodyPart = m:FindFirstChild("PretRimBody") :: BasePart?
			if bodyPart then bodyPart.Position = Vector3.new(p0x + 2, py + 18, pz + 6) end
			m:SetAttribute("TrailerMoveKind", "pret")
			m:SetAttribute("TrailerMoveDur", tonumber(arg) or 3.8)
		end

	elseif shotId == "twist" then
		setIncenseLit(3)
		addRimLight(lights, Vector3.new(-38.5, 8.2, 11.2), Color3.fromRGB(255, 145, 55), 2.3, 14)
		local gx, gz = -42.2, 10.4
		local gy = groundY(gx, gz)
		local gcf = CFrame.lookAt(Vector3.new(gx, gy, gz), Vector3.new(-32.2, gy + 1.5, 4.8))
		local m = pool.twistTani
		if m and m.Parent then
			m:PivotTo(gcf)
		end

	elseif shotId == "cue_twist_flash" then
		local flash = addRimLight(lights, Vector3.new(-40.2, 7.6, 8.6), Color3.fromRGB(180, 232, 245), 6.2, 22)
		local tw = TweenService:Create(flash, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Brightness = 2.0,
		})
		table.insert(activeTweens, tw)
		tw:Play()
	end
end

(TrailerCmd :: RemoteEvent).OnServerEvent:Connect(function(_player: Player, shotId: any, arg: any, seq: any)
	if type(shotId) ~= "string" then
		return
	end
	if shotId == "end_playtest" then
		local ok, sts = pcall(function() return game:GetService("StudioTestService") end)
		if ok and sts then
			pcall(function() (sts :: any):EndTest(tostring(arg or "DONE")) end)
		end
		return
	end
	local ok, err = pcall(stageShot, shotId, arg)
	if not ok then
		warn("[TrailerDirector.server] Error in shot", shotId, err)
	end
	-- ส่งจำนวนชิ้นส่วนจริงทั้งหมดใน TrailerStage ให้ Client รอจน Replicate มาครบทุกชิ้น 100% ก่อนเปิดม่านดำ!
	if type(seq) == "number" then
		local st = stageFolder
		local count = if st and st.Parent then #st:GetDescendants() else 0
		if Workspace.StreamingEnabled and st and st.Parent then
			local firstModel = st:FindFirstChildOfClass("Model")
			if firstModel then
				pcall(function()
					_player:RequestStreamAroundAsync(firstModel:GetPivot().Position, 2.0)
				end)
			end
		end
		ReplicatedStorage:SetAttribute("TrailerStageCount", count)
		ReplicatedStorage:SetAttribute("TrailerStageReady", seq)
	end
end)

-- รองรับการกด Play Test อัตโนมัติจาก StudioTestService:ExecutePlayModeAsync({ autoTrailer = "qa" | "full" })
task.spawn(function()
	local ok, sts = pcall(function() return game:GetService("StudioTestService") end)
	if not (ok and sts) then return end
	local okArgs, args = pcall(function() return (sts :: any):GetTestArgs() end)
	if okArgs and type(args) == "table" and type(args.autoTrailer) == "string" then
		ReplicatedStorage:SetAttribute("TrailerAutoRun", args.autoTrailer)
		print("🎬 [TrailerDirector 34874] Auto PlayTest triggered:", args.autoTrailer)
		-- กันค้าง: จบ PlayTest อัตโนมัติหลัง 95 วิถ้ายังไม่ได้จบเอง
		task.delay(95, function()
			pcall(function() (sts :: any):EndTest("TIMEOUT") end)
		end)
	end
end)

print("🎬 [TrailerDirector 34874] Server ready (PumpLotTrailer only)")
