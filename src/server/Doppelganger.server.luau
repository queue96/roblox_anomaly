--!strict
-- Doppelganger.server.luau
-- ผีพรายจำแลง / ผีปลอมเป็นเพื่อน (Co-op เฉพาะห้อง 2–6 คน):
--   - ปลอมเป็นเพื่อน 1 คนในห้องแบบ 1:1 (ชุด ทรงผม ผ้าขาวม้า สีผิว + ป้ายชื่อและจุดสีเหมือนเป๊ะ)
--   - ใช้ 4 แพทเทิร์นตายตัวอิงจุดจริงในแมพ (ไม่เดิน Pathfinding มั่ว ไม่ติดเสา/ไม่ชนรถ):
--       1) BlackoutIntruder : โผล่มุมมืดหน้าร้าน/ในร้าน (โบนัสโอกาส 60% หลังไฟดับ 2–4 วิ -> จาก 2 คนกลายเป็น 3!)
--       2) PumpLoiter       : ยืนเฝ้าตู้ปั๊ม + เดินสั้นๆ เลียบลานหน้าร้าน (เน้นปลอมเป็นคนที่อยู่หลังร้าน)
--       3) ShrineWatcher    : ยืนจ้องข้างศาลพระภูมิ/ข้างเพิง -> พอคนเข้าใกล้จะค่อยๆ ก้าวถอยหลังล่อ
--       4) IceBoxCorner     : ยืนนิ่งในมุมหลังร้านข้างถังน้ำแข็ง (ในเพิง) หันหน้าเข้าเคาน์เตอร์ แล้วค่อยๆ หันตามคนที่ใกล้สุด
--                             (แทน BackPathPasser เดินลานหลังร้าน 2026-12-16 ผู้ใช้: ปกติไม่มีใครไปเดินหลังร้านอยู่แล้ว)
--   - เปิดตาทิพย์ [G] (client/DoppelgangerFX): เห็นร่างผีคอเอียงซีดเฉพาะจอคนที่กด [G] + ป้ายชื่อปลอมหายวับ
--     ไล่ด้วยการสวด [G] สะสมครบ 3 วิ -> รู้ตัว ถอยหลังจมหาย + ปลดสมุด Scenery_Doppelganger
--     เงื่อนไขเดียวกับผีเด็กขี่คอ (2026-12-16): หันไปมองมัน (<= 36 studs) หรือ สวดใกล้ๆ (<= 12 studs ไม่ต้องมอง)
--     ถ้าไม่ไล่ ครบ 28 วิมันจะเฟดหายไปเอง
--   - เดินชนตัวมันระยะประชิด (<= 2.6 studs): Jumpscare เฉพาะคนนั้น + ล้มสะดุด 3 วิ (ไม่เสียธูป) แล้วผีหายไป
--   - ทดสอบใน Studio (1 คนก็ได้):
--       game.ServerStorage.DoppelgangerTest:Fire() -- สุ่มแพทเทิร์น
--       game.ServerStorage.DoppelgangerTest:Fire("BlackoutIntruder" | "PumpLoiter" | "ShrineWatcher" | "IceBoxCorner")

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RobuxShop = require(Shared:WaitForChild("RobuxShop")) :: any
local NetSmooth = require(Shared:WaitForChild("NetSmooth")) :: any
local HumanNPC = require(script.Parent:WaitForChild("HumanNPC")) :: any
local AnomalyBook = require(script.Parent:WaitForChild("AnomalyBook")) :: any

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local Notice = remotes:WaitForChild("Notice") :: RemoteEvent
local TriggerJumpscare = remotes:WaitForChild("TriggerJumpscare") :: RemoteEvent
local Curse = remotes:WaitForChild("Curse") :: RemoteEvent

local DoppelRemote: RemoteEvent = (remotes:FindFirstChild("DoppelgangerEvent") or Instance.new("RemoteEvent")) :: any
DoppelRemote.Name = "DoppelgangerEvent"
DoppelRemote.Parent = remotes

local TestEvent: BindableEvent = (ServerStorage:FindFirstChild("DoppelgangerTest") or Instance.new("BindableEvent")) :: any
TestEvent.Name = "DoppelgangerTest"
TestEvent.Parent = ServerStorage

local SASH_PARTS = { "Sash_pakama", "Cloth_mohom_sash", "Cloth_mohom_sash_tails" }

local CONFIG = {
	MinPlayers = 2, -- เฉพาะห้อง 2–6 คน
	DangerDist = 2.6, -- ระยะอันตราย: ต้องเดินชนตัวจริงๆ (ประชิด) ถึงโดนหลอก + ล้ม 3 วิ (เดิม 6.5)
	StumbleSec = 3.0, -- เวลาล้มสะดุด (ไม่เสียธูป)
	SpotTime = 3.0, -- จ้องด้วยตาทิพย์ [G] จากระยะปลอดภัยครบ 3 วิ -> มันรู้ตัวแล้วถอยจมหาย
	SpotRange = 36, -- ระยะสูงสุดที่ส่อง [G] จับได้ (ต้องหันไปมองมัน)
	NearPrayRange = 12, -- สวด [G] ใกล้ๆ ในระยะนี้ไม่ต้องหันไปมองก็ไล่ได้ (เงื่อนไขเดียวกับผีเด็กขี่คอ ExorciseRange 12)
	Duration = 28, -- อยู่นานสุดต่อรอบก่อนเดิน/จมหายไปเอง
	WalkSpeed = 3.8, -- เดินเอื่อยๆ ช้ากว่าคนปกติเล็กน้อย (ดูผิดธรรมชาติ)
	MinSpawnFromPlayers = 8.5, -- ห้ามโผล่ประชิดตัวใครทันที (กันโดนชนโดยไม่ทันตั้งตัว)
	BlackoutChance = 0.60, -- โอกาสโผล่แบบ BlackoutIntruder หลังไฟดับ 2.5–4.5 วิ
	BlackoutDelay = { 2.5, 4.5 },
	FirstWait = { 105, 165 },
	CooldownNormal = { 150, 220 },
	CooldownWanPhra = { 115, 175 },
	MaxNormal = 2,
	MaxWanPhra = 3,
}

type ActiveRun = {
	model: Model,
	pattern: string,
	disguiseOf: Player,
	spotAccum: number,
	lastSpotAt: number,
	spotters: { [Player]: boolean },
	remoteSpotUntil: { [Player]: number },
	lastPacketAt: { [Player]: number },
	ended: boolean,
	reason: string?,
}

local active: ActiveRun? = nil

-- สถิติประจำคืนให้ CoreLoop เลือกฉากจบคืนวันพระ (ServerStorage attribute "NS_*" · CoreLoop ล้างเป็น 0 ตอนเปิดร้าน)
local function bumpNightStat(key: string)
	ServerStorage:SetAttribute(key, (tonumber(ServerStorage:GetAttribute(key)) or 0) + 1)
end
local nightCount = 0
local nextSpawnAt = 0
local lastBlackoutTryAt = 0

local function randRange(r: { number }): number
	return r[1] + math.random() * (r[2] - r[1])
end

local function isWanPhra(): boolean
	return ReplicatedStorage:GetAttribute("NightMode") == "nightmare"
end

local function inNightCast(): boolean
	local cast = ReplicatedStorage:GetAttribute("NightCast")
	return type(cast) ~= "string" or string.find("," .. cast .. ",", ",Doppelganger,", 1, true) ~= nil
end

-- ผีโพงอยู่ในฉาก: คืนปกติหลบให้ผีโพง · คืนวันพระเกิดซ้อนกันได้ (กติกาไม่ขัดกัน: ผีโพง = เก็บไฟฉาย/อย่าเปิดไฟ, ผีพราย = สวด [G]/อย่าเดินชน)
--   ผู้ใช้ 2026-12-16: คืนวันพระให้ผีพิเศษซ้อนกันได้ต่างชนิด ยกเว้นกองกอยกับผีโพง
local function phiPhongBlocks(): boolean
	if isWanPhra() then
		return false
	end
	return ReplicatedStorage:GetAttribute("PhiPhongActive") == true or ReplicatedStorage:GetAttribute("PowerOutPattern") == "PhiPhong"
end

local function isNightActive(): boolean
	return remotes:GetAttribute("ShopOpen") == true
		and remotes:GetAttribute("GameOver") ~= true
		and ReplicatedStorage:GetAttribute("CutsceneRunning") ~= true
		and remotes:GetAttribute("BigEvent") == nil
		and remotes:GetAttribute("BigOmen") == nil
		and not phiPhongBlocks()
		and ReplicatedStorage:GetAttribute("TestMode") ~= true
end

local function rootOf(p: Player): BasePart?
	local char = p.Character
	local r = char and char:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

local function humOf(p: Player): Humanoid?
	local char = p.Character
	return if char then char:FindFirstChildOfClass("Humanoid") else nil
end

local function flatDist(a: Vector3, b: Vector3): number
	local dx, dz = a.X - b.X, a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

-- อ้างอิงจุดสำคัญจริงในแมพ (ปรับตามตำแหน่งที่วางใน Studio อัตโนมัติ)
local function landmarks(): (CFrame, Vector3, Vector3, Vector3, Vector3)
	local env = Workspace:FindFirstChild("MapEnvironment")
	local shack = env and env:FindFirstChild("ShackStructure")
	local shackCF, shackSize
	if shack and shack:IsA("Model") then
		shackCF, shackSize = shack:GetBoundingBox()
	else
		shackCF, shackSize = CFrame.new(6, 5, 15), Vector3.new(18, 10, 14)
	end
	local props = Workspace:FindFirstChild("InteractiveProps")
	local shutter = props and props:FindFirstChild("ShutterDoor", true)
	local shutterPos = if shutter and shutter:IsA("BasePart")
		then shutter.Position
		else shackCF.Position + Vector3.new(0, 0, -shackSize.Z * 0.5)
	local spirit = Workspace:FindFirstChild("SpiritHouse")
	local shrinePart = spirit and (spirit:FindFirstChild("SpiritHouseOnStilts") or spirit:FindFirstChildWhichIsA("BasePart", true))
	local shrinePos = if shrinePart and shrinePart:IsA("BasePart")
		then shrinePart.Position
		else shackCF.Position + Vector3.new(15, 0, -2)
	local wps = Workspace:FindFirstChild("VehicleWaypoints")
	local stop = wps and wps:FindFirstChild("StopPoint")
	local stopPos = if stop and stop:IsA("BasePart")
		then stop.Position
		else shutterPos + Vector3.new(0, 0, -10)
	return shackCF, shackSize, shutterPos, shrinePos, stopPos
end

local function groundAt(x: number, z: number, ignore: { Instance }): number
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	local list: { Instance } = table.clone(ignore)
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	rp.FilterDescendantsInstances = list
	-- ยิงจากระดับอก/เหนือพื้นภายในเพิง (~12 studs) เพื่อไม่ให้ติดหลังคาเพิงสังกะสี
	--   ขอบเพิงฝั่งข้างหลังคาลาดต่ำกว่า 12 (มุมถังน้ำแข็ง TinRoofPanel ~y 11) -> ชิ้นหลังคา/ชิ้นที่ลอยสูงเกินระดับเคาน์เตอร์ ข้ามแล้วยิงต่อ
	--   (2026-12-16 IceBoxCorner เคยไปยืนบนหลังคา)
	local origin = Vector3.new(x, 12, z)
	for _ = 1, 4 do
		local hit = Workspace:Raycast(origin, Vector3.new(0, -30, 0), rp)
		if not hit then
			break
		end
		if hit.Position.Y > 8 and (string.find(hit.Instance.Name, "Roof") or not hit.Instance.CanCollide) then
			table.insert(list, hit.Instance)
			rp.FilterDescendantsInstances = list
			origin = hit.Position - Vector3.new(0, 0.05, 0)
		else
			return hit.Position.Y
		end
	end
	local high = Workspace:Raycast(Vector3.new(x, 45, z), Vector3.new(0, -90, 0), rp)
	return if high then high.Position.Y else 0
end

local function isBlockedAhead(pos: Vector3, dir: Vector3, ignore: { Instance }): boolean
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	local list: { Instance } = table.clone(ignore)
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	rp.FilterDescendantsInstances = list
	local hit = Workspace:Raycast(pos + Vector3.new(0, 2.6, 0), dir.Unit * 2.5, rp)
	return hit ~= nil
end

local function minDistToPlayers(pos: Vector3): number
	local best = math.huge
	for _, p in ipairs(Players:GetPlayers()) do
		local r = rootOf(p)
		if r then
			local d = flatDist(pos, r.Position)
			if d < best then
				best = d
			end
		end
	end
	return best
end

-- เช็กว่าตำแหน่งนี้ไม่มีใครกำลังหันหน้าจ้องอยู่ (โผล่เฉพาะมุมอับสายตาเมื่อเลือกได้)
local function anyoneLookingAt(pos: Vector3): boolean
	for _, p in ipairs(Players:GetPlayers()) do
		local r = rootOf(p)
		if r then
			local toPos = Vector3.new(pos.X - r.Position.X, 0, pos.Z - r.Position.Z)
			if toPos.Magnitude > 0.1 and toPos.Magnitude < 45 then
				local fwd = Vector3.new(r.CFrame.LookVector.X, 0, r.CFrame.LookVector.Z)
				if fwd.Magnitude > 0.1 and fwd.Unit:Dot(toPos.Unit) > 0.45 then
					return true
				end
			end
		end
	end
	return false
end

-- เลือกเพื่อนที่จะปลอมตัว: สำหรับ PumpLoiter เน้นคนที่อยู่ไกลตู้ปั๊มที่สุด (เช่น ตักน้ำมันอยู่หลังร้าน!)
local function pickDisguiseTarget(pattern: string, stopPos: Vector3): Player?
	local list: { Player } = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(list, p)
		end
	end
	if #list == 0 then
		return nil
	end
	if pattern == "PumpLoiter" and #list >= 2 then
		table.sort(list, function(a, b)
			local ra, rb = rootOf(a), rootOf(b)
			local da = if ra then flatDist(ra.Position, stopPos) else 0
			local db = if rb then flatDist(rb.Position, stopPos) else 0
			return da > db
		end)
		return list[1]
	end
	return list[math.random(#list)]
end

local function readSkinTint(p: Player): Color3?
	local char = p.Character
	local head = char and char:FindFirstChild("BodyHead")
	local sa = head and head:FindFirstChildOfClass("SurfaceAppearance")
	if sa then
		local ok, col = pcall(function()
			return (sa :: any).Color
		end)
		if ok and typeof(col) == "Color3" then
			return col
		end
	end
	return nil
end

local function buildDisguiseModel(target: Player, pattern: string): Model
	local outfit = target:GetAttribute("PlayerOutfit")
	local hair = target:GetAttribute("PlayerHair")
	local sashCol = target:GetAttribute("PlayerSashColor")
	local tagCol = target:GetAttribute("PlayerColor")
	local skinTint = readSkinTint(target)

	local m = HumanNPC.Build({
		outfit = if type(outfit) == "string" then outfit else "mohom",
		hair = if type(hair) == "string" then hair else "side_part",
		skinTint = skinTint,
		noHelmet = true,
		noHat = true,
	})
	m.Name = "Doppelganger"
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

	local driver = m:FindFirstChild("DriverNPC")
	if driver and typeof(sashCol) == "Color3" then
		for _, n in ipairs(SASH_PARTS) do
			local part = driver:FindFirstChild(n)
			local sa = part and part:FindFirstChildOfClass("SurfaceAppearance")
			if sa then
				pcall(function()
					(sa :: any).Color = sashCol
				end)
			end
		end
	end

	m:SetAttribute("FakeName", target.DisplayName)
	m:SetAttribute("FakeUserId", target.UserId)
	if typeof(tagCol) == "Color3" then
		m:SetAttribute("FakeColor", tagCol)
	end
	m:SetAttribute("Pattern", pattern)
	m:SetAttribute("DoppelState", "active")
	m:SetAttribute("SpotProgress", 0)
	CollectionService:AddTag(m, "Doppelganger")
	return m
end

local function stumblePlayer(p: Player, seconds: number)
	local hum = humOf(p)
	local root = rootOf(p)
	if not (hum and root and hum.Health > 0 and not root.Anchored) then
		return
	end
	local okP, Prayer = pcall(function()
		return require(script.Parent:WaitForChild("Prayer")) :: any
	end)
	if okP and Prayer and Prayer.Stop then
		Prayer.Stop(p)
	end
	p:SetAttribute("MoveLocked", true)
	Curse:FireClient(p, "stumble", seconds)
	hum.WalkSpeed = 0
	task.delay(seconds, function()
		if not p.Parent then
			return
		end
		p:SetAttribute("MoveLocked", false)
		local h = humOf(p)
		local r = rootOf(p)
		if h and r and h.Health > 0 and not r.Anchored and h.WalkSpeed == 0 then
			h.WalkSpeed = RobuxShop.WalkSpeed(p)
		end
	end)
end

-- เช็กทุกเฟรมสั้นๆ: มีคนเดินเข้าใกล้ระยะอันตรายไหม / จ้องด้วย [G] ครบ 3 วิหรือยัง / ยกเลิกไหม
local function tickRun(run: ActiveRun, dt: number, ignoreGuards: boolean?): boolean
	if run.ended or not run.model.Parent then
		return false
	end
	if not ignoreGuards and not isNightActive() then
		run.ended = true
		run.reason = "cancel"
		return false
	end

	local mPos = run.model:GetPivot().Position

	-- 1) เดินชนตัวมัน (<= 2.6 studs) -> พุ่งหลอกเฉพาะคนนั้น + ล้ม 3 วิ (ไม่เสียธูป)
	for _, p in ipairs(Players:GetPlayers()) do
		local hum = humOf(p)
		local root = rootOf(p)
		if hum and root and hum.Health > 0 and not root.Anchored and hum.WalkSpeed > 0 then
			if flatDist(root.Position, mPos) <= CONFIG.DangerDist then
				run.ended = true
				run.reason = "scare"
				run.model:SetAttribute("DoppelState", "scared")
				HumanNPC.SetMoving(run.model, false)
				-- หันหน้าเข้าหาเหยื่อทันทีตอนหลอก
				local lookAt = Vector3.new(root.Position.X, mPos.Y, root.Position.Z)
				if (lookAt - mPos).Magnitude > 0.05 then
					run.model:PivotTo(CFrame.lookAt(mPos, lookAt))
				end
				TriggerJumpscare:FireClient(p, "Scenery_Doppelganger", run.model)
				stumblePlayer(p, CONFIG.StumbleSec)
				Notice:FireClient(p, "DoppelgangerScared", 5)
				print("😱 [Doppelganger] " .. p.Name .. " เดินชนผีพรายจำแลง (" .. run.pattern .. ")!")
				return false
			end
		end
	end

	-- 1.5) สวด [G] ไล่ผีพรายแบบรวมศูนย์ใน tickRun เดียวกัน (ไม่นับซ้ำระหว่างใกล้ <=12 กับมอง 12..36 และกันยิง packet รัว)
	local nowT = os.clock()
	local activeSpotters = 0
	for _, p in ipairs(Players:GetPlayers()) do
		if p:GetAttribute("Praying") == true then
			local hum = humOf(p)
			local root = rootOf(p)
			if hum and root and hum.Health > 0 then
				local d = flatDist(root.Position, mPos)
				local nearOk = d > CONFIG.DangerDist and d <= CONFIG.NearPrayRange
				local lookOk = d > CONFIG.NearPrayRange and d <= CONFIG.SpotRange and (run.remoteSpotUntil[p] or 0) >= nowT
				if nearOk or lookOk then
					activeSpotters += 1
					run.spotters[p] = true
				end
			end
		end
	end
	if activeSpotters > 0 then
		-- หลายคนช่วยกันไล่เร็วขึ้นสูงสุด ×1.5 (คุมไม่ให้ 4 คนไล่หายใน 0.75 วิ)
		local mult = math.min(1.5, 1 + 0.25 * (activeSpotters - 1))
		run.spotAccum = math.min(CONFIG.SpotTime, run.spotAccum + dt * mult)
		run.lastSpotAt = nowT
		run.model:SetAttribute("SpotProgress", math.floor((run.spotAccum / CONFIG.SpotTime) * 100 + 0.5) / 100)
	end

	-- 2) ลดแถบจับผิดช้าๆ ถ้าไม่มีใครจ้องด้วย [G] แล้ว
	if os.clock() - run.lastSpotAt > 0.55 and run.spotAccum > 0 then
		run.spotAccum = math.max(0, run.spotAccum - dt * 0.45)
		run.model:SetAttribute("SpotProgress", math.floor((run.spotAccum / CONFIG.SpotTime) * 100 + 0.5) / 100)
	end

	-- 3) จ้องจับได้ด้วย [G] ครบ 3 วิ -> รู้ตัว ถอยหลังจมหาย + ปลดสมุดผี
	if run.spotAccum >= CONFIG.SpotTime then
		run.ended = true
		run.reason = "spotted"
		run.model:SetAttribute("DoppelState", "retreating")
		return false
	end

	return true
end

-- ยืนนิ่งเป็นเวลา sec วินาที (เช็ก tickRun ทุก 0.08 วิ)
local function waitStill(run: ActiveRun, sec: number, facePos: Vector3?, ignoreGuards: boolean?): boolean
	HumanNPC.SetMoving(run.model, false)
	if facePos then
		local p = run.model:GetPivot().Position
		local target = Vector3.new(facePos.X, p.Y, facePos.Z)
		if (target - p).Magnitude > 0.1 then
			run.model:PivotTo(CFrame.lookAt(p, target))
		end
	end
	local deadline = os.clock() + sec
	local last = os.clock()
	while os.clock() < deadline do
		task.wait(0.08)
		local now = os.clock()
		local dt = now - last
		last = now
		if not tickRun(run, dt, ignoreGuards) then
			return false
		end
	end
	return true
end

-- เดินเป็นเส้นตรงสั้นๆ ไปจุด dest (backwards = เดินถอยหลังหันหน้าจ้องจุดเดิม) + Raycast กันชนรถ/ผนัง
local function walkLine(run: ActiveRun, dest: Vector3, speed: number, backwards: boolean?, ignoreGuards: boolean?): boolean
	local m = run.model
	local ignore: { Instance } = { m }
	HumanNPC.SetMoving(m, true, if backwards then -0.7 else 0.78)
	local last = os.clock()
	local maxTime = math.max(2, flatDist(m:GetPivot().Position, dest) / math.max(speed, 1) + 2)
	local deadline = os.clock() + maxTime

	while os.clock() < deadline do
		task.wait(0.05)
		local now = os.clock()
		local dt = now - last
		last = now
		if not tickRun(run, dt, ignoreGuards) then
			HumanNPC.SetMoving(m, false)
			return false
		end
		local cur = m:GetPivot().Position
		local delta = Vector3.new(dest.X - cur.X, 0, dest.Z - cur.Z)
		local dist = delta.Magnitude
		if dist <= 0.35 then
			break
		end
		local dir = delta.Unit
		if isBlockedAhead(cur, dir, ignore) then
			-- มีรถหรือของมาขวาง -> หยุดยืนจ้องเงียบๆ ไม่เดินชนให้ดูเอ๋อ!
			HumanNPC.SetMoving(m, false)
			return true
		end
		local step = math.min(dist, speed * dt)
		local nx = cur.X + dir.X * step
		local nz = cur.Z + dir.Z * step
		local ny = groundAt(nx, nz, ignore)
		local nextPos = Vector3.new(nx, ny, nz)
		local lookDir = if backwards then -dir else dir
		m:PivotTo(CFrame.lookAt(nextPos, nextPos + lookDir))
	end
	HumanNPC.SetMoving(m, false)
	return true
end

local function pickSafePoint(candidates: { Vector3 }, preferUnseen: boolean): Vector3?
	local best: Vector3? = nil
	local bestScore = -1
	for _, pt in ipairs(candidates) do
		local d = minDistToPlayers(pt)
		if d >= CONFIG.MinSpawnFromPlayers then
			local score = math.min(d, 30) + (if preferUnseen and not anyoneLookingAt(pt) then 25 else 0)
			if score > bestScore then
				bestScore = score
				best = pt
			end
		end
	end
	return best
end

-- ---------------------------------------------------------------- รัน 1 ใน 4 แพทเทิร์นตายตัว
local PATTERNS = { "BlackoutIntruder", "PumpLoiter", "ShrineWatcher", "IceBoxCorner" }

local function runPattern(pattern: string, forceTarget: Player?, ignoreGuards: boolean?)
	if active ~= nil then
		return
	end
	local shackCF, shackSize, shutterPos, shrinePos, stopPos = landmarks()
	local target = forceTarget or pickDisguiseTarget(pattern, stopPos)
	if not target then
		return
	end

	local sx, sz = shackCF.Position.X, shackCF.Position.Z
	local hx, hz = shackSize.X * 0.5, shackSize.Z * 0.5
	local startPos: Vector3? = nil
	local facePos: Vector3 = shackCF.Position

	if pattern == "BlackoutIntruder" then
		-- มุมมืดในร้านหรือขอบหน้าร้านฝั่งที่ห่างจากผู้เล่นที่สุด (จาก 2 คนกลายเป็น 3!)
		local spots = {
			Vector3.new(sx - hx + 2.4, 0, sz - hz + 2.5),
			Vector3.new(sx + hx - 2.4, 0, sz - hz + 2.5),
			Vector3.new(sx - hx - 3.0, 0, shutterPos.Z - 2.2),
			Vector3.new(sx + hx + 3.0, 0, shutterPos.Z - 2.2),
		}
		startPos = pickSafePoint(spots, true) or spots[3]
		facePos = Vector3.new(sx, 0, shutterPos.Z + 2)
	elseif pattern == "PumpLoiter" then
		-- ยืนเฝ้าหน้าตู้ปั๊มหลอด / ลานหน้าร้าน
		local spots = {
			Vector3.new(shutterPos.X - 5.2, 0, shutterPos.Z - 4.6),
			Vector3.new(shutterPos.X + 5.2, 0, shutterPos.Z - 4.6),
		}
		startPos = pickSafePoint(spots, true) or spots[1]
		facePos = stopPos
	elseif pattern == "ShrineWatcher" then
		-- ยืนจ้องอยู่ข้างศาลพระภูมิ / ข้างเพิง
		local toShop = Vector3.new(sx - shrinePos.X, 0, sz - shrinePos.Z)
		local dir = if toShop.Magnitude > 0.1 then toShop.Unit else Vector3.new(-1, 0, 0)
		local side = Vector3.new(-dir.Z, 0, dir.X)
		local spots = {
			shrinePos + dir * 4.5 + side * 3.2,
			shrinePos + dir * 4.5 - side * 3.2,
			Vector3.new(sx - hx - 5.5, 0, sz + 1.5),
		}
		startPos = pickSafePoint(spots, true) or spots[1]
		facePos = shackCF.Position
	else
		-- IceBoxCorner: ยืนในมุมหลังร้านข้างถังน้ำแข็ง (ผู้ใช้ชี้จุดจากภาพในเพิง 2026-12-16)
		--   ถังน้ำแข็ง AnomalyProps.IceBox (11, 23.8) · ผนังข้างด้านใน x ~15 (ป้ายกฎร้าน 14.8) · ลังน้ำอัดลม (6.5, 26.2)
		--   จุดหลัก = ระหว่างหน้าถังน้ำแข็งกับผนังข้าง / สำรอง = หน้าถังฝั่งลังน้ำ (ห่างจากที่วางของ ไม่ยืนทับ)
		local anomalyProps = Workspace:FindFirstChild("AnomalyProps")
		local ice = anomalyProps and anomalyProps:FindFirstChild("IceBox")
		local icePos = if ice and ice:IsA("Model")
			then ice:GetPivot().Position
			elseif ice and ice:IsA("BasePart") then ice.Position
			else Vector3.new(sx + hx - 6.7, 0, sz + hz - 5.7)
		local spots = {
			Vector3.new(icePos.X + 1.8, 0, icePos.Z - 2.6),
			Vector3.new(icePos.X - 2.6, 0, icePos.Z - 2.0),
		}
		startPos = pickSafePoint(spots, true) or spots[1]
		facePos = Vector3.new(sx, 0, shutterPos.Z + 5) -- หันหน้าเข้าหาเคาน์เตอร์/หน้าร้าน
	end

	if not startPos then
		return
	end
	if not ignoreGuards and minDistToPlayers(startPos) < CONFIG.MinSpawnFromPlayers then
		return
	end
	-- หักโควตาและตั้งคูลดาวน์เฉพาะเมื่อผ่านเช็กจุดเกิดแล้วเท่านั้น (ไม่เสียโควตาฟรีถ้าเกิดไม่ได้เพราะมีคนยืนใกล้)
	if not ignoreGuards then
		nightCount += 1
		local cd = if isWanPhra() then CONFIG.CooldownWanPhra else CONFIG.CooldownNormal
		nextSpawnAt = os.clock() + CONFIG.Duration + randRange(cd)
	end

	local m = buildDisguiseModel(target, pattern)
	local y = groundAt(startPos.X, startPos.Z, { m })
	local spawnPos = Vector3.new(startPos.X, y, startPos.Z)
	local lookPt = Vector3.new(facePos.X, y, facePos.Z)
	if (lookPt - spawnPos).Magnitude > 0.1 then
		m:PivotTo(CFrame.lookAt(spawnPos, lookPt))
	else
		m:PivotTo(CFrame.new(spawnPos))
	end
	m.Parent = Workspace
	NetSmooth.Track(m)

	local run: ActiveRun = {
		model = m,
		pattern = pattern,
		disguiseOf = target,
		spotAccum = 0,
		lastSpotAt = 0,
		spotters = {},
		remoteSpotUntil = {},
		lastPacketAt = {},
		ended = false,
		reason = nil,
	}
	active = run
	print(("🎭 [Doppelganger] โผล่แพทเทิร์น %s ปลอมเป็น %s"):format(pattern, target.Name))

	-- รันลำดับท่าของแต่ละแพทเทิร์น
	if pattern == "BlackoutIntruder" then
		-- ยืนนิ่งมุมมืด 11 วิ -> ขยับสั้นๆ 3.5 วิ -> ยืนจ้องต่อจนครบเวลา
		if waitStill(run, 11, facePos, ignoreGuards) then
			local stepTo = Vector3.new(spawnPos.X + (if spawnPos.X < sx then 3.2 else -3.2), y, spawnPos.Z)
			if walkLine(run, stepTo, CONFIG.WalkSpeed * 0.8, false, ignoreGuards) then
				waitStill(run, 13, facePos, ignoreGuards)
			end
		end
	elseif pattern == "PumpLoiter" then
		-- ยืนข้างตู้ปั๊ม 6 วิ -> เดินเลียบหน้าร้าน ~7 studs -> ยืนหันมองเข้าร้าน 8 วิ -> เดินกลับสั้นๆ
		if waitStill(run, 6, stopPos, ignoreGuards) then
			local acrossX = if spawnPos.X < shutterPos.X then shutterPos.X + 4.8 else shutterPos.X - 4.8
			local wp2 = Vector3.new(acrossX, y, spawnPos.Z)
			if walkLine(run, wp2, CONFIG.WalkSpeed, false, ignoreGuards) then
				if waitStill(run, 8, shutterPos, ignoreGuards) then
					walkLine(run, spawnPos, CONFIG.WalkSpeed * 0.9, false, ignoreGuards)
				end
			end
		end
	elseif pattern == "ShrineWatcher" then
		-- ยืนจ้องหน้าร้าน -> พอมีคนเข้าใกล้ระยะ 18 studs หรือผ่าน 8 วิ ค่อยๆ ถอยหลังล่อเข้าเงามืด 4.5 studs แล้วจ้องต่อ
		local waited = 0
		while waited < 9 do
			if not waitStill(run, 0.5, shackCF.Position, ignoreGuards) then
				break
			end
			waited += 0.5
			if minDistToPlayers(m:GetPivot().Position) <= 18 then
				break
			end
		end
		if not run.ended and waitStill(run, 1.8, shackCF.Position, ignoreGuards) then
			local cur = m:GetPivot().Position
			local away = Vector3.new(cur.X - sx, 0, cur.Z - sz)
			local awayDir = if away.Magnitude > 0.1 then away.Unit else Vector3.new(1, 0, 0)
			local backPt = cur + awayDir * 4.5
			if walkLine(run, backPt, CONFIG.WalkSpeed * 0.65, true, ignoreGuards) then
				waitStill(run, 11, shackCF.Position, ignoreGuards)
			end
		end
	else
		-- IceBoxCorner: ยืนนิ่งหันเข้าเคาน์เตอร์ 9 วิ -> ค่อยๆ หันตัวตามคนที่ใกล้สุด (ช้า 35°/วิ ไม่สะบัด) จนครบเวลา -> จางหาย
		if waitStill(run, 9, facePos, ignoreGuards) then
			local deadline = os.clock() + 15
			local last = os.clock()
			while os.clock() < deadline do
				task.wait(0.08)
				local now = os.clock()
				local dt = now - last
				last = now
				if not tickRun(run, dt, ignoreGuards) then
					break
				end
				local cf = m:GetPivot()
				local here = cf.Position
				local best: Vector3? = nil
				local bestD = math.huge
				for _, p in ipairs(Players:GetPlayers()) do
					local r = rootOf(p)
					if r then
						local d = flatDist(r.Position, here)
						if d < bestD then
							best, bestD = r.Position, d
						end
					end
				end
				if best then
					local want = Vector3.new(best.X - here.X, 0, best.Z - here.Z)
					local cur = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
					if want.Magnitude > 0.1 and cur.Magnitude > 0.1 then
						local a = math.atan2(-want.Unit.X, -want.Unit.Z)
						local b = math.atan2(-cur.Unit.X, -cur.Unit.Z)
						local diff = (a - b + math.pi) % (2 * math.pi) - math.pi
						local turn = math.clamp(diff, -math.rad(35) * dt, math.rad(35) * dt)
						m:PivotTo(CFrame.new(here) * CFrame.Angles(0, b + turn, 0))
					end
				end
			end
		end
	end

	-- สถิติฉากจบคืนวันพระ: ไล่สำเร็จ = NS_Handled · โดนชน/ปล่อยหายเอง = NS_Failed (ยกเลิกเพราะบอส/ปิดร้าน หรือแอดมินทดสอบ ไม่นับ)
	if not ignoreGuards then
		if run.reason == "spotted" then
			bumpNightStat("NS_Handled")
		elseif run.reason == "scare" or run.reason == nil then
			bumpNightStat("NS_Failed")
		end
	end

	-- จบการทำงาน: แยกกรณีโดนส่องจับได้ / โดนชนหลอก / หมดเวลา
	if run.reason == "scare" then
		-- ค้างตัวไว้ 0.7 วิให้ JumpscareController ฝั่งเหยื่อ Clone หน้าได้ทัน แล้วค่อยลบทิ้ง
		task.wait(0.7)
	elseif run.reason == "spotted" then
		-- รู้ตัวว่าถูกจับได้ด้วย [G] -> ถอยหลังช้าๆ 3 ก้าว + ปลดสมุดให้คนส่องเจอ + จางหาย
		for spotter in pairs(run.spotters) do
			if spotter.Parent then
				Notice:FireClient(spotter, "DoppelgangerSpotted", 5)
				AnomalyBook.SurvivedBy(spotter, "Scenery_Doppelganger")
			end
		end
		print("✨ [Doppelganger] โดนเปิดตาทิพย์ [G] จับได้! ถอยหลังจมหายเข้าความมืด")
		local cur = m:GetPivot().Position
		local away = Vector3.new(cur.X - sx, 0, cur.Z - sz)
		local awayDir = if away.Magnitude > 0.1 then away.Unit else Vector3.new(0, 0, 1)
		DoppelRemote:FireAllClients("vanish", m)
		-- ถอยหลัง 3 ก้าวระหว่างที่ Client กำลังเฟดจาง (เช็กกำแพงไม่ให้ถอยทะลุผนังเพิงตอนแพทเทิร์น IceBoxCorner)
		HumanNPC.SetMoving(m, true, -0.65)
		local t0 = os.clock()
		local last = t0
		while m.Parent and os.clock() - t0 < 1.3 do
			task.wait(0.05)
			local now = os.clock()
			local dt = now - last
			last = now
			local p = m:GetPivot().Position
			if isBlockedAhead(p, awayDir, { m }) then
				HumanNPC.SetMoving(m, false)
				task.wait(math.max(0, 1.3 - (now - t0)))
				break
			end
			local ny = groundAt(p.X + awayDir.X * 2.5 * dt, p.Z + awayDir.Z * 2.5 * dt, { m })
			local np = Vector3.new(p.X + awayDir.X * 2.5 * dt, ny, p.Z + awayDir.Z * 2.5 * dt)
			m:PivotTo(CFrame.lookAt(np, np - awayDir))
		end
		HumanNPC.SetMoving(m, false)
	else
		-- หมดเวลาปกติ: เฟดหายเข้าเงามืด
		m:SetAttribute("DoppelState", "retreating")
		DoppelRemote:FireAllClients("vanish", m)
		task.wait(1.0)
	end

	if m.Parent then
		m:Destroy()
	end
	if active == run then
		active = nil
	end
end

-- Client ส่งมาทุก ~0.25 วิ ขณะที่ผู้เล่นเปิดตาทิพย์ [G] และจ้องตัวปลอมจากระยะปลอดภัย
DoppelRemote.OnServerEvent:Connect(function(p: Player, action: any)
	if action ~= "spot" then
		return
	end
	local run = active
	if not (run and not run.ended and run.model.Parent) then
		return
	end
	if p:GetAttribute("Praying") ~= true then
		return
	end
	local root = rootOf(p)
	if not root then
		return
	end
	local nowP = os.clock()
	if run.lastPacketAt[p] and nowP - run.lastPacketAt[p] < 0.2 then
		return -- กันยิง packet รัวผิดปกติ
	end
	run.lastPacketAt[p] = nowP
	local dist = flatDist(root.Position, run.model:GetPivot().Position)
	-- ในระยะ NearPrayRange นับฝั่ง Server ใน tickRun แล้ว (ไม่ต้องมอง) -> ไม่บวกซ้ำ
	if dist <= CONFIG.NearPrayRange or dist > CONFIG.SpotRange then
		return
	end
	run.remoteSpotUntil[p] = nowP + 0.35
end)

-- โบนัสจังหวะไฟดับ: หลังไฟดับ 2.5–4.5 วิ มีโอกาส 60% แอบโผล่ BlackoutIntruder ทันที! (จาก 2 คนกลายเป็น 3!)
ReplicatedStorage:GetAttributeChangedSignal("PowerOn"):Connect(function()
	if ReplicatedStorage:GetAttribute("PowerOn") ~= false then
		return
	end
	if active ~= nil or not isNightActive() or not inNightCast() or #Players:GetPlayers() < CONFIG.MinPlayers then
		return
	end
	-- คืนปกติ: กันเกิดชนกับผีโพงในจังหวะไฟดับรอบเดียวกัน (คืนวันพระ phiPhongBlocks() = false ซ้อนกันได้)
	if phiPhongBlocks() then
		return
	end
	local maxCount = if isWanPhra() then CONFIG.MaxWanPhra else CONFIG.MaxNormal
	if nightCount >= maxCount or (os.clock() - lastBlackoutTryAt) < 90 then
		return
	end
	lastBlackoutTryAt = os.clock()
	if math.random() > CONFIG.BlackoutChance then
		return
	end
	task.delay(randRange(CONFIG.BlackoutDelay), function()
		if active ~= nil or not isNightActive() or not inNightCast() or ReplicatedStorage:GetAttribute("PowerOn") ~= false then
			return
		end
		if phiPhongBlocks() then
			return
		end
		if #Players:GetPlayers() < CONFIG.MinPlayers then
			return
		end
		local mc = if isWanPhra() then CONFIG.MaxWanPhra else CONFIG.MaxNormal
		if nightCount >= mc then
			return
		end
		task.spawn(runPattern, "BlackoutIntruder", nil, false)
	end)
end)

-- เพื่อนที่ถูกปลอมออกเกมกลางคัน (หรือห้องลดต่ำกว่า MinPlayers): ยกเลิกผีพรายทันที
Players.PlayerRemoving:Connect(function(leaving: Player)
	local run = active
	if not run then
		return
	end
	local remaining = 0
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= leaving then
			remaining += 1
		end
	end
	if run.disguiseOf == leaving or remaining < CONFIG.MinPlayers then
		run.ended = true
		run.reason = "cancel"
	end
end)

-- คืนใหม่ / ปิดร้าน: รีเซ็ตตัวนับและเวลา
remotes:GetAttributeChangedSignal("ShopOpen"):Connect(function()
	if remotes:GetAttribute("ShopOpen") == true then
		nightCount = 0
		nextSpawnAt = os.clock() + randRange(CONFIG.FirstWait)
	elseif active then
		active.ended = true
		active.reason = "cancel"
	end
end)

-- ทดสอบเรียก/ซ่อนแพทเทิร์นได้ทันทีใน Studio (หรือผ่านแผง F2 AdminPanel):
--   game.ServerStorage.DoppelgangerTest:Fire("BlackoutIntruder" | "PumpLoiter" | "ShrineWatcher" | "IceBoxCorner" | "hide", player?)
TestEvent.Event:Connect(function(pat: any, who: any)
	if pat == "hide" then
		if active then
			active.ended = true
			active.reason = "cancel"
		end
		return
	end
	if active then
		active.ended = true
		active.reason = "cancel"
		local deadline = os.clock() + 1.8
		while active ~= nil and os.clock() < deadline do
			task.wait(0.05)
		end
	end
	local chosen = if type(pat) == "string" and table.find(PATTERNS, pat) then pat else PATTERNS[math.random(#PATTERNS)]
	local target: Player? = if typeof(who) == "Instance" and who:IsA("Player") then who else Players:GetPlayers()[1]
	if target then
		task.spawn(runPattern, chosen, target, true)
	else
		warn("[DoppelgangerTest] ไม่มีผู้เล่นในห้องให้ปลอมตัว")
	end
end)

-- ลูปหลักของคืน (สุ่มแพทเทิร์นที่เหมาะกับสถานการณ์)
nextSpawnAt = os.clock() + randRange(CONFIG.FirstWait)
task.spawn(function()
	while true do
		task.wait(2.5)
		if active ~= nil or not isNightActive() or not inNightCast() then
			continue
		end
		if #Players:GetPlayers() < CONFIG.MinPlayers then
			continue
		end
		local maxCount = if isWanPhra() then CONFIG.MaxWanPhra else CONFIG.MaxNormal
		if nightCount >= maxCount or os.clock() < nextSpawnAt then
			continue
		end
		local pool = if ReplicatedStorage:GetAttribute("PowerOn") == false
			then { "BlackoutIntruder", "BlackoutIntruder", "ShrineWatcher", "PumpLoiter" }
			else { "PumpLoiter", "ShrineWatcher", "IceBoxCorner", "BlackoutIntruder" }
		local chosen = pool[math.random(#pool)]
		task.spawn(runPattern, chosen, nil, false)
	end
end)
