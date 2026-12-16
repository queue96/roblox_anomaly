--!nonstrict
-- Cutscene.luau (ModuleScript ฝั่ง Server, require จาก CoreLoop)
-- คัทซีนเปิดคืน (Intro) และจบคืนแบบชนะ (Outro) — ตัวละคร/รถ/แผงร้านขยับจริงฝั่ง Server (ทุกคนเห็นเหมือนกัน)
-- ส่วนกล้อง แถบดำ ซับไตเติล แสงเย็น/เช้า และปุ่มข้าม อยู่ฝั่ง Client (client/CutsceneController.client.luau)
--
--   Intro: เย็นใกล้ค่ำ พี่ชายขี่รถพาผู้เล่นมาส่งหน้าร้าน -> "คืนนี้เฝ้าร้านให้พี่หน่อยนะ" -> ผู้เล่นตอบตกลง
--          -> ลงรถ พี่ชายเดินอ้อมไปหลังร้าน ดึงเชือกเปิดแผง -> ขี่รถออกไป -> ผู้เล่นเดินเข้าร้าน -> ตะวันตก เข้ากลางคืน
--   Outro: ตะวันขึ้น ผู้เล่นปิดร้านอยู่หลังร้าน -> พี่ชายขี่รถกลับมารับ -> ผู้เล่นเดินออกมาหา -> "เมื่อคืนเป็นไงบ้าง"
--          -> "ผ่านไปได้ด้วยดี" -> ขึ้นรถออกไป -> หน้าจอสรุปผล
--   ข้ามแบบโหวต (Client ส่ง "skip"): นับคะแนนแล้วบอกทุกคน ("skipvote", โหวต, ทั้งหมด) ยังไม่มีใครออกจากคัทซีน
--   โหวตครบทุกคนที่ดูอยู่ = ข้ามพร้อมกันทั้งหมด (Intro: ยืนในร้าน เปิดร้านให้เลย) / เล่นคนเดียว = ข้ามทันที
--
-- Remote: Remotes.Cutscene
--   S->C ("start", kind) / ("cam", spec) / ("say", key, who, head) / ("fade", black, seconds) / ("sunset", seconds)
--        ("end", kind) / ("summary", data)
--   C->S ("ready") หลังหน้าโหลดหาย / ("skip") = โหวตข้าม
--   S->C ("skipvote", votes, total) จำนวนโหวตข้ามตอนนี้
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local SoundBank = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("SoundBank"))
-- รถขยับบนเครื่องผู้เล่น (CoreLoop.driveTo -> client/SmoothDrive): ระหว่างขี่ v:GetPivot() ฝั่ง Server ยังเป็นจุดเริ่ม
local DriveMotion = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("DriveMotion")) :: any
local HumanNPC = require(script.Parent:WaitForChild("HumanNPC"))

local Cutscene = {}

local D: { [string]: any } = nil -- ของจาก CoreLoop (Cutscene.Init)
local remote: RemoteEvent = nil
local ready: { [Player]: boolean } = {}
local participants: { [Player]: boolean } = {}
local skipped: { [Player]: boolean } = {}
local skipVotes: { [Player]: boolean } = {} -- โหวตข้ามคัทซีนรอบนี้ (ข้ามเมื่อครบทุกคนที่ดูอยู่)
local checkSkipVotes: () -> ()
local follow: { [Player]: { v: Model, cf: CFrame } } = {}
local running: string? = nil
local introWaiting = false -- คัทซีนเปิดคืนกำลังรอผู้เล่นโหลดเสร็จ (ผู้เล่นใหม่ที่ ready ช่วงนี้ = ได้ดูคัทซีน)
-- ReplicatedStorage.CutsceneRunning: ระบบเสียงสุ่ม (AnomalyManager / AmbienceController) เงียบระหว่างคัทซีน
local function setRunning(kind: string?)
	running = kind
	game:GetService("ReplicatedStorage"):SetAttribute("CutsceneRunning", kind ~= nil)
end
local token = 0

local BROTHER_LOOK = { outfit = "red_shirt", hair = "side_part" }
local BROTHER = { name = "Name_Brother", voice = "Boonmee" }

-- ---------------------------------------------------------------- ผู้เล่นในคัทซีน
local function rootOf(p: Player): (BasePart?, Humanoid?)
	local c = p.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?, c and c:FindFirstChildOfClass("Humanoid")
end

local function active(): { Player }
	local list = {}
	for p in pairs(participants) do
		if p.Parent and not skipped[p] then
			table.insert(list, p)
		end
	end
	table.sort(list, function(a, b)
		return a.UserId < b.UserId
	end)
	return list
end

-- ---------------------------------------------------------------- หุ่นทดสอบหลายคน (Studio เท่านั้น)
-- ServerStorage.DevDecision:SetAttribute("CutsceneDummies", n) แล้ว Fire("intro") / Fire("win")
-- = คัทซีนรอบนั้นมีหุ่นเพิ่ม n ตัว (โคลนตัวผู้เล่นจริง) ร่วมคัทซีนเหมือนผู้เล่นอีก n คน: นั่งรถ ลงรถ เดิน ผ่านโค้ดเดียวกันทั้งหมด
-- ไว้ทดสอบที่นั่ง/จุดลงรถ/กล้องตอนหลายคน โดยไม่ต้องเปิดหลาย client — เกมจริง (ไม่ใช่ Studio) ไม่มีหุ่นเลย
-- หุ่น = ตาราง { Character, Parent, UserId, DisplayName, Name } แทน Player (ไม่ส่ง remote หา / เดินด้วย Humanoid:MoveTo ฝั่ง Server)
local HumanAnimIds = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("HumanAnimIds"))
local fakes: { any } = {}

local function isFake(p: any): boolean
	return type(p) == "table"
end

local WARNING_TIME = 5 -- จอดำเตือนเรื่องผีหลอกก่อนคัทซีนเปิดเกม (วินาที)

-- ส่ง remote เฉพาะผู้เล่นจริง
local function send(p: any, ...)
	if not isFake(p) then
		remote:FireClient(p, ...)
	end
end

local function clearFakes()
	for _, f in ipairs(fakes) do
		participants[f] = nil
		skipped[f] = nil
		follow[f] = nil
		f.Parent = nil
		if f.Character then
			f.Character:Destroy()
		end
	end
	table.clear(fakes)
end

local function makeFakes(n: number)
	clearFakes()
	local base: Model? = nil
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
			base = p.Character
			break
		end
	end
	if not base then
		return
	end
	local was = base.Archivable
	base.Archivable = true
	local ids = HumanAnimIds.player or HumanAnimIds.human_base -- หุ่นทดสอบ = ตัวผู้เล่น: ท่าชุดเดิม
	for i = 1, n do
		local m = base:Clone()
		local hum = m and m:FindFirstChildOfClass("Humanoid")
		local root = m and m:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not (m and hum and root) then
			continue
		end
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("LuaSourceContainer") or d:IsA("Tool") then
				d:Destroy()
			end
		end
		m.Name = "CutsceneDummy" .. i
		m:SetAttribute("CutsceneDummy", true)
		m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		m:PivotTo(base:GetPivot() * CFrame.new(i * 3, 0, 0))
		m.Parent = Workspace
		pcall(function()
			root:SetNetworkOwner(nil)
		end)
		local f = { Character = m, Parent = Workspace, UserId = 1e12 + i, DisplayName = "Dummy" .. i, Name = "Dummy" .. i }
		table.insert(fakes, f)
		-- ท่าทาง (ตัวผู้เล่นจริงใช้ Animate.client: หุ่นไม่มี client -> เล่นท่าเองฝั่ง Server)
		local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum)
		local tracks: { [string]: AnimationTrack } = {}
		local current: string? = nil
		task.spawn(function()
			while m.Parent do
				local want = if hum.Sit then (hum:GetAttribute("SitClip") or "sit") elseif root.AssemblyLinearVelocity.Magnitude > 1 then "walk" else "idle"
				if want ~= current and ids[want] then
					if current and tracks[current] then
						tracks[current]:Stop(0.2)
					end
					if not tracks[want] then
						local a = Instance.new("Animation")
						a.AnimationId = ids[want]
						tracks[want] = animator:LoadAnimation(a)
						tracks[want].Looped = true
					end
					tracks[want]:Play(0.2)
					current = want
				end
				task.wait(0.15)
			end
		end)
	end
	base.Archivable = was
end

-- หุ่นเดินตามเส้นทาง (แทน Client "walkpath")
local function fakeWalk(p: any, route: { Vector3 })
	local c = p.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (hum and root) then
		return
	end
	task.spawn(function()
		for k, pt in ipairs(route) do
			local last = k == #route
			local t0 = os.clock()
			hum:MoveTo(pt)
			while c.Parent and not root.Anchored and os.clock() - t0 < 6 do
				if (Vector3.new(pt.X - root.Position.X, 0, pt.Z - root.Position.Z)).Magnitude < (if last then 0.6 else 1.4) then
					break
				end
				task.wait()
			end
		end
		if c.Parent then
			hum:Move(Vector3.zero)
		end
	end)
end

local function fire(...)
	for _, p in ipairs(active()) do
		send(p, ...)
	end
end

-- คนซ้อนมอไซค์: ท่าขี่มอไซค์ (ขาคร่อม) มือยื่นไปจับแฮนด์ -> IK ดึงมือกลับมาวางบนต้นขาตัวเอง
-- เป้ามือเป็น Attachment ในชิ้นของรถ (ขยับตามรถเอง) ลบทิ้งตอนลงรถ
local function clearPillionIK(p: Player)
	local _, hum = rootOf(p)
	if hum then
		for _, c in ipairs(hum:GetChildren()) do
			if c:IsA("IKControl") and string.sub(c.Name, 1, 10) == "PillionIK_" then
				c:Destroy()
			end
		end
	end
	for _, d in ipairs(Workspace:GetChildren()) do
		if d.Name == "BrotherVehicle" then
			for _, a in ipairs(d:GetDescendants()) do
				if a:IsA("Attachment") and string.sub(a.Name, 1, 8) == "Pillion_" and a:GetAttribute("UserId") == p.UserId then
					a:Destroy()
				end
			end
		end
	end
end
local function addPillionIK(p: Player, v: Model, seatCF: CFrame)
	clearPillionIK(p)
	local c = p.Character
	local _, hum = rootOf(p)
	local holder = v.PrimaryPart or v:FindFirstChildWhichIsA("BasePart", true)
	if not (c and hum and holder) then
		return
	end
	local function bone(n: string): Bone?
		local b = c:FindFirstChild(n, true)
		return if b and b:IsA("Bone") then b else nil
	end
	-- seatCF = จุดสะโพก (เทียบ pivot รถ, หน้า = -Z): มือวางบนต้นขาเหนือเข่านิดหน่อย ศอกกางออกข้างไปหลัง
	for _, side in ipairs({ { "L", -1 }, { "R", 1 } }) do
		local root, tip = bone("upper_arm." .. side[1]), bone("hand." .. side[1])
		if root and tip then
			local a = Instance.new("Attachment")
			a.Name = "Pillion_hand" .. side[1]
			a:SetAttribute("UserId", p.UserId)
			a.Parent = holder
			a.WorldPosition = v:GetPivot():PointToWorldSpace((seatCF * CFrame.new(side[2] * 0.62, 0.35, -0.85)).Position)
			local pole = Instance.new("Attachment")
			pole.Name = "Pillion_pole" .. side[1]
			pole:SetAttribute("UserId", p.UserId)
			pole.Parent = holder
			pole.WorldPosition = v:GetPivot():PointToWorldSpace((seatCF * CFrame.new(side[2] * 1.6, 1.2, 0.6)).Position)
			local ik = Instance.new("IKControl")
			ik.Name = "PillionIK_" .. side[1]
			ik.Type = Enum.IKControlType.Position
			ik.ChainRoot = root
			ik.EndEffector = tip
			ik.Target = a
			ik.Pole = pole
			ik.Weight = 1
			ik.Parent = hum
		end
	end
end

-- ยึดตัวไว้กับจุด (ตามรถ หรือยืนนิ่ง) ทุกเฟรม: anchored ฝั่ง Server = ทุกคนเห็นตำแหน่งเดียวกัน
local function pin(p: Player, v: Model?, cf: CFrame, sit: boolean, clip: string?)
	local root, hum = rootOf(p)
	if not (root and hum) then
		return
	end
	hum:UnequipTools()
	root.Anchored = true
	hum:SetAttribute("SitClip", if sit then clip else nil) -- ท่านั่งเฉพาะ (Animate.client)
	hum.Sit = sit
	if v then
		follow[p] = { v = v, cf = cf }
		root.CFrame = v:GetPivot() * cf
	else
		follow[p] = nil
		root.CFrame = cf
	end
	if v and sit and clip == "ride_moto" then
		addPillionIK(p, v, cf)
	else
		clearPillionIK(p)
	end
end

local function release(p: Player, at: CFrame?)
	follow[p] = nil
	clearPillionIK(p)
	local _, h = rootOf(p)
	if h then
		h:SetAttribute("PoseClip", nil)
	end
	local root, hum = rootOf(p)
	if root and hum then
		if at then
			root.CFrame = at
		end
		root.Anchored = false
		hum:SetAttribute("SitClip", nil)
		hum.Sit = false
		hum.Jump = false
	end
end

-- ป้ายบอกเครื่องผู้เล่นว่าตัวละครนี้ยึดกับรถคันไหน ตรงไหน (client/SmoothDrive วางตัวตามรถที่ขยับบนเครื่องตัวเอง)
--   (2026-11-08: รถขยับบนเครื่องผู้เล่นแล้ว แต่ตัวเราที่ซ้อนท้ายยังตามตำแหน่ง Server = ตัวเราไม่มาตามรถในคัทซีน)
local function setPin(p: Player, v: Model?, cf: CFrame?)
	local char = p.Character
	if not char then
		return
	end
	local pin = char:FindFirstChild("CutscenePin") :: CFrameValue?
	if not (v and cf) then
		if pin then
			pin:Destroy()
		end
		return
	end
	if not pin then
		local np = Instance.new("CFrameValue")
		np.Name = "CutscenePin"
		local veh = Instance.new("ObjectValue")
		veh.Name = "Vehicle"
		veh.Parent = np
		np.Parent = char
		pin = np
	end
	local pv = pin :: CFrameValue
	if pv.Value ~= cf then
		pv.Value = cf
	end
	local veh = pv:FindFirstChild("Vehicle") :: ObjectValue?
	if veh and veh.Value ~= v then
		veh.Value = v
	end
end

RunService.Heartbeat:Connect(function()
	for p, f in pairs(follow) do
		local root = rootOf(p)
		if root and f.v.Parent then
			root.CFrame = DriveMotion.LivePivot(f.v) * f.cf
			setPin(p, f.v, f.cf)
		else
			follow[p] = nil
		end
	end
	for _, p in ipairs(Players:GetPlayers()) do
		if not follow[p] then
			setPin(p, nil, nil)
		end
	end
end)

-- จุดยืนในร้าน (หลังแผง) สำหรับคนที่ข้าม Intro / จบคัทซีน
local function shopSpot(i: number): CFrame
	local spawnPart = Workspace:FindFirstChild("ShackSpawn", true)
	local base = if spawnPart and spawnPart:IsA("BasePart") then spawnPart.Position else Vector3.new(0, 2.5, 21)
	local pos = base + Vector3.new(((i - 1) % 3 - 1) * 2.4, 3, -math.floor((i - 1) / 3) * 2.4)
	return CFrame.lookAt(pos, pos + Vector3.new(0, 0, -1)) -- หันหน้าออกถนน
end

-- แจกจุดยืนในร้านทีละคน (คนกดข้ามก่อนได้จุดก่อน คนดูจบได้จุดถัดไป) เริ่มนับใหม่ทุกคัทซีน
local shopSlots = 0
local function nextShopSpot(): CFrame
	shopSlots += 1
	return shopSpot(shopSlots)
end

-- ---------------------------------------------------------------- รถพี่ชาย
-- 1 คน = มอไซค์ซ้อนท้าย, 2 คน = ตุ๊กตุ๊ก, 3 คน = เก๋ง, 4+ = กระบะ (นั่งหน้า 1 ที่เหลือนั่งท้ายกระบะ)
local function vehicleFor(n: number): string
	if n <= 1 then
		return "ThaiRacingMoto"
	elseif n == 2 then
		return "ThaiTukTuk"
	elseif n == 3 then
		return "ThaiSedanSoluna"
	end
	return "ThaiPickupOld"
end

-- ท่านั่งของผู้เล่นบนรถคันนี้: มอไซค์ = คร่อมเบาะขากาง (ท่าขี่มอไซค์), อื่นๆ = ท่านั่งปกติ
local function pillionClip(v: Model): string?
	local tpl = string.lower(v:GetAttribute("Template") or v.Name)
	return if string.find(tpl, "moto") then "ride_moto" else nil
end

-- ที่นั่งผู้เล่น (เทียบ pivot รถ): เบาะ PassengerSeat* ก่อน ที่เหลือนั่งพื้นท้ายกระบะ
local SIT_UP = 0.2 -- ท่า sit ของชาวบ้าน: กระดูกสะโพกอยู่ระดับ HumanoidRootPart -> วางรากสูงกว่าผิวเบาะแค่ความหนาต้นขา
local function seatSpots(v: Model, n: number): { CFrame }
	local piv = v:GetPivot()
	-- เบาะผู้โดยสารทุกตัว (PassengerSeat*, RearSeat* ...) ยกเว้นเบาะคนขับ — เดิมนับแค่ PassengerSeat*
	-- เก๋ง 3 คนเลยมีเบาะเดียว อีก 2 คนไปนั่งบนฝากระโปรงท้าย (ซ้อนกันกับจุด "ท้ายกระบะ")
	local seats = {}
	for _, d in ipairs(v:GetDescendants()) do
		if d:IsA("BasePart") and not d:IsA("VehicleSeat") and string.find(d.Name, "Seat") and not string.find(d.Name, "Driver") then
			table.insert(seats, d)
		end
	end
	-- หน้าไปหลัง (หน้ารถ = -Z) แล้วซ้ายไปขวา: คนแรก (คนพูด) นั่งหน้า
	table.sort(seats, function(a, b)
		local la, lb = piv:PointToObjectSpace(a.Position), piv:PointToObjectSpace(b.Position)
		if math.abs(la.Z - lb.Z) > 0.5 then
			return la.Z < lb.Z
		end
		return la.X < lb.X
	end)
	local spots = {}
	-- มอไซค์: ซ้อนท้ายถอยไปท้ายเบาะ ไม่นั่งชิดหลังคนขับ
	local back = if string.find(string.lower(v.Name), "moto") or string.find(string.lower(v:GetAttribute("Template") or ""), "moto") then 0.25 else 0
	for _, s in ipairs(seats) do
		local top = piv:PointToObjectSpace(s.Position + Vector3.new(0, s.Size.Y / 2, 0))
		table.insert(spots, CFrame.new(top + Vector3.new(0, SIT_UP, back)))
	end
	-- ท้ายกระบะ: ม้านั่งไม้ยาวชิดผนังกระบะสองข้าง นั่งหันหน้าเข้าหากัน (แบบรถสองแถว)
	-- (เดิมนั่งท่านั่งเก้าอี้ลงบนพื้นกระบะตรงๆ: สะโพกเท่าพื้น หน้าแข้ง/เท้าจมพื้นกระบะ ~1.5 studs ขาทะลุรถ
	--  และสองแถวนั่งห่างกันแค่ 2.6 เท้าสองฝั่งชนกันกลางกระบะ)
	-- ท่า sit: ฝ่าเท้าต่ำกว่า HumanoidRootPart ~1.65 / เท้ายื่นไปหน้า ~1.3 -> ม้านั่งสูง 1.45 จากพื้น เท้าวางพื้นพอดี
	if #spots < n then
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { v }
		local _, size = v:GetBoundingBox()
		-- พื้นกระบะ + ผนังด้านใน: ยิงลงกลางกระบะหาพื้น แล้วยิงออกข้างหาผนัง
		local midZ = size.Z / 2 - 4.5
		local fromTop = piv:PointToWorldSpace(Vector3.new(0, 12, midZ))
		local floorHit = Workspace:Raycast(fromTop, Vector3.new(0, -14, 0), params)
		local floorY = if floorHit then piv:PointToObjectSpace(floorHit.Position).Y else 3
		local innerX = 3.2
		local sideHit = Workspace:Raycast(piv:PointToWorldSpace(Vector3.new(0, floorY + 1, midZ)), piv:VectorToWorldSpace(Vector3.new(size.X, 0, 0)), params)
		if sideHit then
			innerX = math.abs(piv:PointToObjectSpace(sideHit.Position).X)
		end
		local BENCH_H, BENCH_W = 1.45, 0.9
		local benchX = innerX - BENCH_W / 2 - 0.05
		-- ท้ายกระบะ (ฝาท้าย) ถึงหลังห้องคนขับ: ไล่จากท้ายเข้าหาห้องคนขับ ห่างกันคนละ 2 studs
		local rearZ = size.Z / 2 - 2.1
		local perSide = math.ceil((n - #spots) / 2)
		local length = math.max(2, perSide * 2.0)
		local holder = v.PrimaryPart or v:FindFirstChildWhichIsA("BasePart", true)
		for _, side in ipairs(if v:FindFirstChild("CutsceneBench") then {} else { -1, 1 }) do
			local bench = Instance.new("Part")
			bench.Name = "CutsceneBench"
			bench.Anchored = holder == nil or holder.Anchored
			bench.CanCollide = false
			bench.CanQuery = false
			bench.Massless = true
			bench.Material = Enum.Material.Wood
			bench.Color = Color3.fromRGB(105, 76, 52)
			bench.Size = Vector3.new(BENCH_W, 0.3, length + 0.6)
			bench.CFrame = piv * CFrame.new(side * benchX, floorY + BENCH_H - 0.15, rearZ - length / 2 + 1.0)
			if holder and not holder.Anchored then
				local w = Instance.new("WeldConstraint")
				w.Part0, w.Part1 = bench, holder
				w.Parent = bench
			end
			bench.Parent = v
		end
		local i = 0
		while #spots < n do
			i += 1
			local side = if i % 2 == 1 then -1 else 1
			local k = math.floor((i - 1) / 2)
			local x = side * (benchX + 0.05) -- สะโพกเยื้องเข้าผนังนิดเดียว (หลังพิงผนัง)
			local z = rearZ - 0.3 - k * 2.0
			local hip = Vector3.new(x, floorY + BENCH_H + SIT_UP, z)
			-- หันหน้าเข้ากลางกระบะ (ฝั่งซ้ายหัน +X, ฝั่งขวาหัน -X)
			table.insert(spots, CFrame.lookAt(hip, hip + Vector3.new(-side, 0, 0)))
		end
	end
	return spots
end

local function buildVehicle(n: number, at: CFrame): Model?
	local name = vehicleFor(n)
	local tpl = D.templates:FindFirstChild(name) or D.templates:FindFirstChild("ThaiPickupOld")
	if not tpl then
		return nil
	end
	local v = tpl:Clone() :: Model
	D.prepThaiVehicle(v)
	D.seatDriver(v)
	v:PivotTo(at)
	-- (เลือกท่าขับจากชื่อรถ: เปลี่ยนชื่อทีหลัง) มอไซค์: พี่ชายนั่งชิดหน้าเบาะ เว้นที่ให้คนซ้อน
	local look = table.clone(BROTHER_LOOK)
	if string.find(string.lower(tpl.Name), "moto") then
		look.hipForward = 0.35
	end
	D.humanizeDriver(v, look)
	v:SetAttribute("Template", v.Name)
	v.Name = "BrotherVehicle"
	-- StreamingEnabled: ส่งรถทั้งคันให้ทุกเครื่องทันที (ไม่งั้นชิ้นรถ/คนขับค่อยๆ โผล่ระหว่างคัทซีน)
	v.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	v.Parent = Workspace
	-- เสียงเครื่องยนต์ (มอไซค์ / ตุ๊กตุ๊ก = เสียงมอไซค์, เก๋ง/กระบะ = ดีเซล) ดังกว่าลูกค้านิดหน่อยให้เด่นในคัทซีน
	local moto = string.find(string.lower(tpl.Name), "moto") ~= nil or tpl.Name == "ThaiTukTuk"
	local part = v.PrimaryPart or v:FindFirstChildWhichIsA("BasePart", true)
	local snd = part and SoundBank.CreateSound(if moto then "MotoIdle" else "DieselIdle", part, 220)
	if snd then
		snd.Name = "BrotherEngine"
		snd.Volume *= 1.8
		snd.Looped = true
		snd:Play()
	end
	return v
end

-- ระยะจากกลางรถถึงขอบตัวรถตามทิศ dir (แนวราบ) + กลางกล่องรถ — ไว้วางคนยืนข้างรถให้พ้นตัวรถจริง
-- (เดิมใช้ระยะตายตัว 2.6 จาก pivot: พอดีมอไซค์ แต่เก๋ง/กระบะกว้าง ~9 studs คนเลยยืนจมอยู่ในตัวรถ)
local function extentAlong(v: Model, dir: Vector3): (number, Vector3)
	local cf, size = v:GetBoundingBox()
	local d = Vector3.new(dir.X, 0, dir.Z)
	d = if d.Magnitude > 0 then d.Unit else Vector3.new(0, 0, 1)
	local half = math.abs(cf.RightVector:Dot(d)) * size.X / 2 + math.abs(cf.LookVector:Dot(d)) * size.Z / 2
	return half, cf.Position
end

local function driverOf(v: Model): Model?
	return v:FindFirstChild("DriverNPC") :: Model?
end

-- ซ่อน/แสดงคนขับบนรถ (ตอนพี่ชายลงไปเดิน) จำความโปร่งใสเดิมไว้
local function showDriver(v: Model, on: boolean)
	-- ลงจากรถ = ดับเครื่อง / ขึ้นรถ = สตาร์ทใหม่
	local eng = v:FindFirstChild("BrotherEngine", true)
	if eng and eng:IsA("Sound") then
		if on then
			eng:Play()
		else
			eng:Stop()
		end
	end
	local d = driverOf(v)
	if not d then
		return
	end
	for _, p in ipairs(d:GetDescendants()) do
		if p:IsA("BasePart") then
			if on then
				local t = p:GetAttribute("CutsceneT")
				if t ~= nil then
					p.Transparency = t
					p:SetAttribute("CutsceneT", nil)
				end
			elseif p:GetAttribute("CutsceneT") == nil then
				p:SetAttribute("CutsceneT", p.Transparency)
				p.Transparency = 1
			end
		elseif p:IsA("Decal") then
			p.Transparency = if on then 0 else 1
		end
	end
end

local function walkerAt(cf: CFrame): Model
	local w = D.Pedestrian.Build(BROTHER_LOOK)
	w.Name = "BrotherWalker"
	w.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	w:PivotTo(cf)
	w.Parent = Workspace
	-- ท่ายืนตั้งแต่โผล่ (Pedestrian.Build ยังไม่เล่นท่าอะไร: เดิมพี่ชายยืนท่า T ตั้งแต่ลงรถจนเริ่มเดิน ~1.3 วิ)
	HumanNPC.SetMoving(w, false)
	return w
end

local function headOf(m: Instance?): BasePart?
	if not m then
		return nil
	end
	local h = m:FindFirstChild("Head", true)
	return if h and h:IsA("BasePart") then h else nil
end

-- ---------------------------------------------------------------- จังหวะ
-- คัทซีนยังเล่นต่อไหม: ยังมีผู้เล่นจริงดูอยู่ (หุ่นทดสอบไม่นับ: ผู้เล่นจริงกดข้ามครบ = จบเลย ไม่เล่นต่อให้หุ่นดู)
local function alive(t: number): boolean
	if token ~= t then
		return false
	end
	for _, p in ipairs(active()) do
		if not isFake(p) then
			return true
		end
	end
	return false
end

-- รอแบบหยุดได้ทันทีถ้าข้ามครบทุกคน
local function wait_(t: number, seconds: number): boolean
	local t0 = os.clock()
	while os.clock() - t0 < seconds do
		if not alive(t) then
			return false
		end
		task.wait(0.1)
	end
	return alive(t)
end

-- ความยาวจริงของเสียงพากย์คัทซีน (วัดตอนเริ่มเซิร์ฟ) — เดิม hold ตายตัวสั้นกว่าเสียง: พูดยังไม่จบฉากก็ไปต่อ
-- (Intro_Brother_3 เสียง 3.7 วิ แต่รอแค่ 3.0 แล้วขับออกเลย / Intro_Player_1 เสียง 4.6 รอ 2.6 · ผู้ใช้ 2026-11-05)
local VOICE_TAIL = 0.35 -- เผื่อหลังเสียงจบนิดหนึ่งก่อนบรรทัดถัดไป
local voiceLen: { [string]: number } = {}
task.spawn(function()
	local folder = Instance.new("Folder")
	folder.Name = "CutsceneVoiceProbe"
	folder.Parent = game:GetService("SoundService")
	for k, id in pairs(SoundBank.DialogueUploadedIds) do
		if string.sub(k, 1, 6) == "Intro_" or string.sub(k, 1, 6) == "Outro_" then
			local s = Instance.new("Sound")
			s.SoundId = id
			s.Volume = 0
			s.Parent = folder
			task.spawn(function()
				local t0 = os.clock()
				while not s.IsLoaded and os.clock() - t0 < 20 do
					task.wait(0.2)
				end
				if s.TimeLength > 0 then
					voiceLen[k] = s.TimeLength
				end
				s:Destroy()
			end)
		end
	end
end)
local function lineLength(key: string): number
	return math.max(voiceLen[key] or 0, voiceLen[key .. "_M"] or 0, voiceLen[key .. "_F"] or 0)
end

local function say(t: number, key: string, who: { [string]: any }, head: BasePart?, hold: number): boolean
	fire("say", key, who, head)
	local len = lineLength(key)
	return wait_(t, if len > 0 then math.max(hold, len + VOICE_TAIL) else hold)
end

-- ทำงานยาวๆ (ขับรถ/เดิน) แบบไม่บล็อก แล้วรอจนเสร็จหรือข้ามครบ
local function run(t: number, fn: () -> ()): boolean
	local done = false
	task.spawn(function()
		pcall(fn)
		done = true
	end)
	while not done do
		if not alive(t) then
			return false
		end
		task.wait(0.1)
	end
	return alive(t)
end

local function ground(p: Vector3): Vector3
	return Vector3.new(p.X, D.groundAt(p), p.Z)
end

-- กล้องไม่โดนฉากบัง: ลองตำแหน่งตามลำดับ เลือกอันแรกที่มองเห็นจุดเป้าหมายโล่งๆ (ไม่มีตู้ปั๊ม/เสา/ผนังทึบขวาง และกล้องไม่ฝังในของ)
-- ignore = ตัวละคร/รถในฉากที่ไม่นับว่าบัง
-- เส้น a->b ผ่านกล่อง (cf, size) ไหม (ไม่นับช่วงต้นเส้น 5% = ตัวเป้ายืนชิดรถได้)
local function segmentHitsBox(a: Vector3, b: Vector3, cf: CFrame, size: Vector3): boolean
	local la, lb = cf:PointToObjectSpace(a), cf:PointToObjectSpace(b)
	local d = lb - la
	local t0, t1 = 0.05, 1
	for _, ax in ipairs({ "X", "Y", "Z" }) do
		local h = (size :: any)[ax] / 2
		local o, dv = (la :: any)[ax], (d :: any)[ax]
		if math.abs(dv) < 1e-6 then
			if o < -h or o > h then
				return false
			end
		else
			local e0, e1 = (-h - o) / dv, (h - o) / dv
			if e0 > e1 then
				e0, e1 = e1, e0
			end
			t0, t1 = math.max(t0, e0), math.min(t1, e1)
			if t0 > t1 then
				return false
			end
		end
	end
	return true
end

local function clearCamPos(candidates: { Vector3 }, target: Vector3, ignore: { Instance }): Vector3
	-- รถพี่ชาย: ชิ้นที่มองเห็นของรถไม่รับ raycast (เหลือแค่กล่องชนล่องหน) -> เช็กกับกล่องรถแทน
	-- กล้องอยู่ในตัวรถ / เส้นสายตาผ่านตัวรถ = นับว่าบัง (เดิมกล้องไปอยู่ในกระบะ/ห้องคนขับ ภาพเห็นแต่ตัวรถ)
	local veh = Workspace:FindFirstChild("BrotherVehicle")
	local vehCF, vehSize
	if veh and veh:IsA("Model") and not table.find(ignore, veh) then
		vehCF, vehSize = veh:GetBoundingBox()
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	-- ตัวผู้เล่นไม่ชน/ray ไม่โดน: เช็กระยะจากเส้นสายตาเอง (ยืนขวางกลางเฟรม = นับว่าบัง)
	local list = table.clone(ignore)
	local bodies: { Vector3 } = {}
	local everyone: { any } = table.clone(Players:GetPlayers())
	table.move(fakes, 1, #fakes, #everyone + 1, everyone)
	for _, p in ipairs(everyone) do
		if p.Character then
			table.insert(list, p.Character)
			local r = p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if r then
				table.insert(bodies, r.Position)
			end
		end
	end
	for _, pos in ipairs(candidates) do
		local skip = table.clone(list)
		local blocked = false
		local seg = pos - target
		if vehCF and segmentHitsBox(target, pos, vehCF, vehSize) then
			blocked = true
		end
		for _, b in ipairs(bodies) do
			local t = math.clamp((b - target):Dot(seg) / seg:Dot(seg), 0, 1)
			local near = target + seg * t
			if t > 0.08 and t < 0.95 and Vector3.new(b.X - near.X, 0, b.Z - near.Z).Magnitude < 1.4 then
				blocked = true
				break
			end
		end
		for _ = 1, if blocked then 0 else 8 do
			params.FilterDescendantsInstances = skip
			local hit = Workspace:Raycast(target, pos - target, params)
			if not hit then
				break
			end
			-- ของโปร่งใส (กำแพงล่องหน แสง) ไม่นับว่าบัง — ของประกอบฉากทึบแม้ CanCollide ปิด (ตู้ปั๊ม ใบกล้วย) นับว่าบัง
			if hit.Instance.Transparency > 0.6 then
				table.insert(skip, hit.Instance)
			else
				blocked = true
				break
			end
		end
		if not blocked then
			return pos
		end
	end
	return candidates[1]
end

-- ผู้เล่นเดินเองทั้งเส้นทางต่อเนื่อง (Client "walkpath") ไม่ถึงปลายทางในเวลาที่ควรก็วาร์ปไปปลายทาง
-- คืนฟังก์ชัน allArrived(): true เมื่อทุกคนเดินถึงปลายทางแล้ว (หรือวาร์ปไปแล้ว / หลุดออกจากเกม) ไว้ตัดไปช็อตถัดไปทันที
-- opts.finals[i] = ปลายทางเฉพาะคน (แทนการกระจายรอบจุดสุดท้ายด้วย spread)
-- opts.leads[i] = จุดแรกเฉพาะคน (ก้าวออกจากแถว/หลบของก่อนเข้าเส้นทางรวม) / opts.befores[i] = จุดก่อนปลายทางเฉพาะคน
local function walkPlayers(players: { Player }, path: { Vector3 }, spread: number, opts: { [string]: any }?): () -> boolean
	local o = opts or {}
	local pending = #players
	for i, p in ipairs(players) do
		task.spawn(function()
			local root, hum = rootOf(p)
			if not (root and hum) then
				pending -= 1
				return
			end
			follow[p] = nil
			root.Anchored = false
			hum.Sit = false
			-- เดินเรียงแถวตามทาง (ออกตัวห่างกันทีละนิด) แล้วค่อยกระจายยืนข้างกันที่จุดสุดท้าย
			task.wait((i - 1) * 0.6)
			-- ส่งทางทั้งเส้นให้ Client เดินต่อเนื่องทีเดียว (เดิมส่งทีละจุด: Client หยุดที่ทุกมุมรอ Server สั่งจุดถัดไป
			-- + Server สั่ง hum:MoveTo ชนกับ Client -> เดินกระตุกเป็นช่วงๆ ไม่ลื่นเหมือนพี่ชาย)
			local route = table.clone(path)
			route[#route] = if o.finals and o.finals[i] then o.finals[i] else path[#path] + Vector3.new(((i - 1) % 3) * spread, 0, math.floor((i - 1) / 3) * spread)
			if o.befores and o.befores[i] then
				table.insert(route, #route, o.befores[i])
			end
			if o.leads and o.leads[i] then
				table.insert(route, 1, o.leads[i])
			end
			if isFake(p) then
				fakeWalk(p, route)
			else
				remote:FireClient(p, "walkpath", route)
			end
			-- Server แค่คอยดู: ไม่ถึงปลายทางในเวลาที่ควร (ระยะรวม / ความเร็วเดิน + 4 วิ) = วาร์ปไปปลายทาง
			local total, prev = 0, root.Position
			for _, pt in ipairs(route) do
				total += (Vector3.new(pt.X - prev.X, 0, pt.Z - prev.Z)).Magnitude
				prev = pt
			end
			local final = route[#route]
			local limit = total / math.max(hum.WalkSpeed, 4) + 4
			local t0 = os.clock()
			-- ถึง = ห่างปลายทางไม่เกิน 0.9 (Client หยุดที่ 0.6) ตัวหยุดแล้วจริง ไม่ตัดช็อตตอนยังก้าวอยู่
			while p.Parent and root.Parent and (Vector3.new(root.Position.X - final.X, 0, root.Position.Z - final.Z)).Magnitude > 0.9 do
				if os.clock() - t0 > limit then
					root.CFrame = CFrame.new(final + Vector3.new(0, 3, 0)) * (root.CFrame - root.CFrame.Position)
					break
				end
				task.wait(0.1)
			end
			pending -= 1
		end)
	end
	return function()
		return pending <= 0
	end
end

-- จุดนี้ยืนได้ไหม: กล่องขนาดตัวคน (ไม่รวมเท้า 0.6 studs ล่าง) ไม่ชนของทึบที่ CanCollide
-- ใช้ GetPartsInPart (รูปทรงชนจริง) — GetPartBoundsInBox เทียบแค่กล่องครอบ ราก/กอกล้วย/เสาไฟที่เป็น mesh ใหญ่เลยกินที่เกินจริง
local probe: Part? = nil
local function standBlocked(pos: Vector3, skip: { Instance }): boolean
	if not probe then
		local pr = Instance.new("Part")
		pr.Name = "CutsceneStandProbe"
		pr.Anchored = true
		pr.CanCollide = false
		pr.CanQuery = false
		pr.CanTouch = false
		pr.Transparency = 1
		pr.Size = Vector3.new(1.6, 4.2, 1.4)
		pr.Parent = Workspace
		probe = pr
	end
	local pr = probe :: Part
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	local list = table.clone(skip)
	table.insert(list, pr)
	op.FilterDescendantsInstances = list
	-- pos = ระดับ HumanoidRootPart (พื้น + 3): กล่องจากพื้น +0.6 ถึง +4.8
	pr.CFrame = CFrame.new(pos + Vector3.new(0, -0.3, 0))
	for _, h in ipairs(Workspace:GetPartsInPart(pr, op)) do
		if h.CanCollide and h.Transparency < 0.9 then
			return true
		end
	end
	return false
end

-- จุดยืนว่าง n จุดรอบ center (ในร้าน) ห่างกัน gap: ไม่ทับโต๊ะ/ม้านั่ง/เสา ไม่ออกนอกร้าน เรียงจากใกล้ center ไปไกล
-- (เดิมกระจายเป็นตารางตายตัวจากจุดสุดท้าย: 5 คนขึ้นไปบางจุดอยู่ในโต๊ะ/ม้านั่ง คนติดแล้วคนหลังเดินดันทะลุกัน)
local function freeSpotsNear(center: Vector3, n: number, gap: number, ignore: { Instance }, outdoor: boolean?): { Vector3 }
	local skip = table.clone(ignore)
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	for _, f in ipairs(fakes) do
		table.insert(skip, f.Character)
	end
	local cands = {}
	for gx = -3, 3 do
		for gz = -3, 3 do
			table.insert(cands, center + Vector3.new(gx * gap, 0, gz * gap))
		end
	end
	table.sort(cands, function(a, b)
		return (a - center).Magnitude < (b - center).Magnitude
	end)
	local out = {}
	for _, c in ipairs(cands) do
		if #out >= n then
			break
		end
		local y = D.Pedestrian.FloorAt(c, skip)
		local pos = Vector3.new(c.X, y + 3, c.Z)
		local ok = (outdoor or D.insideShop(pos)) and not standBlocked(pos, skip)
		if ok then
			table.insert(out, if outdoor then pos else Vector3.new(c.X, center.Y, c.Z))
		end
	end
	while #out < n do -- ที่ว่างไม่พอ (ไม่ควรเกิด): ซ้อนแถวหลังจุดสุดท้าย
		table.insert(out, center + Vector3.new((#out % 3) * gap, if outdoor then 3 else 0, math.floor(#out / 3) * gap))
	end
	return out
end

-- จุดยืนข้างรถฝั่งร้าน สำหรับผู้เล่น n คน (ลงรถ / เดินมาหาพี่ชาย) เรียงตามความสำคัญ:
-- แถวแรกชิดรถเรียงไปทางหัวรถ (พี่ชายยืนท้ายรถ และเดินออกไปทางท้ายรถ = ไม่เดินผ่านใคร) ห่างกัน 1.9 studs
-- จุดที่ชนของทึบ (ตู้ปั๊ม เสาไฟ ปั๊มลม) ข้ามไปจุดถัดไป / แถวถัดไปถอยไปทางร้านอีก 2 studs
-- คืน (จุดยืน, แถวของแต่ละจุด 0 = ชิดรถ, ระยะแถวแรกจากกลางรถ, กลางรถ)
local STAND_GAP = 1.9
local function standSpots(v: Model, n: number, P: any, ignore: { Instance }): ({ Vector3 }, { number }, number, Vector3)
	local halfW, vMid = extentAlong(v, P.shopDir)
	local skip = table.clone(ignore)
	table.insert(skip, v)
	local everyone: { any } = table.clone(Players:GetPlayers())
	table.move(fakes, 1, #fakes, #everyone + 1, everyone)
	for _, p in ipairs(everyone) do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	local free, blocked = {}, {}
	for row = 0, 2 do
		for col = 0, 4 do
			local flat = vMid + P.shopDir * (halfW + 1.3 + row * 2.0) + P.road * (0.8 + col * STAND_GAP)
			local pos = ground(flat) + Vector3.new(0, 3, 0)
			local solid = standBlocked(pos, skip)
			table.insert(if solid then blocked else free, { pos, row })
		end
	end
	local out, rows = {}, {}
	for _, list in ipairs({ free, blocked }) do -- ที่ว่างไม่พอ (ไม่ควรเกิด) ก็ยังได้จุดไม่ซ้ำกัน
		for _, e in ipairs(list) do
			if #out >= n then
				break
			end
			table.insert(out, e[1])
			table.insert(rows, e[2])
		end
	end
	return out, rows, halfW + 1.3, vMid
end

-- กล้องช็อตคุยกับคนขับตอนรถจอด: หน้ารถเฉียงฝั่งถนน ถอยห่างตามขนาดรถ
-- (เดิมตายตัว (7, 4.2, -7) จาก pivot: พอดีมอไซค์ แต่เก๋ง/กระบะกว้าง ~9 ยาว ~21 กล้องเลยชิดข้างรถ ข้างกระบะเต็มจอ)
local function talkCamPos(v: Model): Vector3
	local vp = v:GetPivot()
	local halfX = extentAlong(v, vp.RightVector)
	local halfZ = extentAlong(v, vp.LookVector)
	local _, size = v:GetBoundingBox()
	local x = math.max(7, halfX + 5)
	local z = -math.max(7, halfZ * 0.35 + 5)
	local y = 4.2 + math.max(0, size.Y - 4.2) * 0.6
	return clearCamPos({
		vp:PointToWorldSpace(Vector3.new(x, y, z)),
		vp:PointToWorldSpace(Vector3.new(x * 0.8, y + 1.5, z * 1.2)),
		vp:PointToWorldSpace(Vector3.new(7, 4.2, -7)),
	}, vp:PointToWorldSpace(Vector3.new(0, 4, 0.6)), { v })
end

-- ---------------------------------------------------------------- จุดในฉาก
local function points()
	local stop = D.stopPoint.Position
	local road = D.ROAD_DIR :: Vector3
	local shopDir = Vector3.new(0, 0, 1) -- ร้านอยู่ฝั่ง +Z ของถนน
	local _, shackSize = D.shack:GetBoundingBox()
	local shackCF = D.shack:GetBoundingBox()
	local halfX = shackSize.X / 2
	local backZ = shackCF.Position.Z + shackSize.Z / 2
	local rope = D.rejectRope.Position
	-- ขอบโต๊ะเคาน์เตอร์ / ม้านั่งหน้าร้าน (world AABB)
	local function box(name: string): (Vector3?, Vector3?)
		local p = D.shack:FindFirstChild(name, true)
		if not (p and p:IsA("BasePart")) then
			return nil, nil
		end
		local cf, s = p.CFrame, p.Size
		local ext = (cf.RightVector * s.X):Abs() + (cf.UpVector * s.Y):Abs() + (cf.LookVector * s.Z):Abs()
		return p.Position - ext / 2, p.Position + ext / 2
	end
	local cMin, cMax = box("CounterTable")
	local bMin = box("WoodenBench")
	local counterBack = if cMax then cMax.Z else rope.Z + 2.6
	local aisleX = math.min(if cMin then cMin.X else rope.X - 2, if bMin then bMin.X else math.huge) - 1.3
	-- หน้าร้าน: ชั้นน้ำมันขวด (FuelBottleRack) + ฐานตู้น้ำมันขวางทาง -> เลนเดินซ้ายของชั้น
	local rack = Workspace:FindFirstChild("MapEnvironment") and Workspace.MapEnvironment:FindFirstChild("FuelBottleRack", true)
	local rackMinX = if rack and rack:IsA("Model") then (rack:GetBoundingBox().Position.X - rack:GetExtentsSize().X / 2) else aisleX
	local laneX = rackMinX - 1.0
	return {
		stop = stop,
		road = road,
		shopDir = shopDir,
		sideX = shackCF.Position.X - halfX - 3.5, -- ทางเดินอ้อมข้างร้าน (ฝั่ง -X ไปทางเครื่องปั่นไฟ)
		backZ = backZ + 3,
		rope = rope,
		-- ความสูงจุดเดินในร้าน = ระดับถนน + นิดหน่อย (FloorAt ยิงลงจาก Y+3: ถ้าเริ่มสูงเท่าเชือกจะไปโดนชั้น/คานแทนพื้น)
		-- เชือกห้อยเหนือโต๊ะเคาน์เตอร์: ยืนดึงจากหลังโต๊ะ
		ropeStand = Vector3.new(rope.X, stop.Y + 1, counterBack + 1.2),
		inside = Vector3.new(shackCF.Position.X - 2, stop.Y + 1, backZ - 4),
		-- ทางเดินในร้าน: อ้อมปลายโต๊ะเคาน์เตอร์ฝั่งซ้าย (เลยม้านั่งไปด้วย) ไม่เดินทะลุโต๊ะ
		aisleX = aisleX,
		counterBack = counterBack,
		-- ทางเข้า/ออกร้าน (ถนน <-> หลังโต๊ะ) ไม่ชนตู้น้ำมัน ชั้นขวด เสา โต๊ะ ม้านั่ง
		doorPath = {
			Vector3.new(laneX, stop.Y, stop.Z + 4.5),
			Vector3.new(laneX, stop.Y, D.shutterDoor.Position.Z - 2.6),
			Vector3.new(aisleX, stop.Y, D.shutterDoor.Position.Z - 1.2),
			Vector3.new(aisleX, stop.Y, counterBack + 1.4),
		},
	}
end

-- กล้องตั้งนิ่งริมถนนฝั่งตรงข้ามร้าน เลยจุดจอดไปนิด หันมองรถที่วิ่งเข้ามา (แพนตามแบบนุ่มๆ ฝั่ง Client)
-- เดิมเป็นกล้องวิ่งตามข้างรถ: ตำแหน่งรถมาจาก server เป็นช่วงๆ กล้องที่ติดรถจึงสั่นทั้งภาพ โดยเฉพาะเครื่องสเปกต่ำ
local function roadsideShot(P: any, stopPos: Vector3, v: Model): { [string]: any }
	local spot = stopPos - P.shopDir * 9 + P.road * 7
	return { mode = "lookat", pos = ground(spot) + Vector3.new(0, 3.2, 0), target = v, look = Vector3.new(0, 2.2, 0), fov = 50, smooth = 4 }
end

-- ---------------------------------------------------------------- โหลดฉากก่อนเล่น
-- (เคยเห็นโมเดลรถ/พี่ชาย/ร้านค่อยๆ โผล่ช่วงต้นคัทซีน: StreamingEnabled ยังส่งฉากรอบจุดคัทซีนไม่ครบ + mesh/texture ยังโหลดไม่เสร็จ)
-- Server ขอส่งฉากรอบจุดที่กล้องจะไป -> Client โหลด mesh/texture ของรถ+พี่ชาย (ContentProvider:PreloadAsync)
-- -> ตอบ "preloaded" -> ค่อยเริ่มคัทซีน (จอยังดำอยู่ระหว่างนี้) ไม่เกิน PRELOAD_MAX วิ
local PRELOAD_MAX = 15
local preloaded: { [Player]: number } = {}
local function preloadScene(t: number, models: { Instance }, spots: { Vector3 })
	for _, p in ipairs(active()) do
		task.spawn(function()
			for _, pos in ipairs(spots) do
				pcall(function()
					p:RequestStreamAroundAsync(pos, 10)
				end)
			end
			if isFake(p) then
				preloaded[p] = t
			elseif p.Parent then
				remote:FireClient(p, "preload", models, t)
			end
		end)
	end
	local t0 = os.clock()
	while os.clock() - t0 < PRELOAD_MAX do
		local all = true
		for _, p in ipairs(active()) do
			if preloaded[p] ~= t then
				all = false
			end
		end
		if all or token ~= t then
			return
		end
		task.wait(0.1)
	end
	warn("[Cutscene] โหลดฉากไม่ครบใน " .. PRELOAD_MAX .. " วิ เริ่มคัทซีนเลย")
end

-- ---------------------------------------------------------------- Intro
local function introBody(t: number)
	local P = points()
	local players = active()
	local n = math.max(1, #players)
	local startPos = ground(D.spawnPoint.Position)
	local stopPos = ground(P.stop + P.shopDir * 0.5)
	local v = buildVehicle(n, CFrame.lookAt(startPos, startPos + P.road))
	if not v then
		return
	end
	local spots = seatSpots(v, n)
	for i, p in ipairs(players) do
		-- (ที่นั่งไม่พอ = ต่อแถวไปท้ายรถ ไม่วางทับที่นั่งสุดท้าย)
		pin(p, v, spots[i] or (spots[#spots] or CFrame.new(0, 4, 1.6)) * CFrame.new(0, 0, (i - #spots) * 1.6), true, pillionClip(v))
	end
	-- พี่ชายตอนเดิน: สร้างไว้ก่อน (ซ่อนใต้ดิน) ให้โหลดพร้อมรถ ตอนลงรถค่อยย้ายมาวาง
	local bro = walkerAt(CFrame.new(startPos - Vector3.new(0, 200, 0)))
	preloadScene(t, { v, bro }, { startPos, stopPos, D.shutterDoor.Position })
	if not alive(t) then
		return v, bro
	end
	fire("start", "intro")
	-- 1) ขี่มาตามถนนตอนเย็น: กล้องตั้งริมถนนฝั่งตรงข้ามร้าน แพนตามรถ (ไม่วิ่งตามรถ: เครื่องสเปกต่ำเห็นภาพกระตุก)
	fire("cam", roadsideShot(P, stopPos, v))
	if not run(t, function()
		D.driveTo(v, stopPos - P.road * 9, false, 18)
		D.driveTo(v, stopPos, true, 18)
	end) then
		return v, bro
	end
	-- 2) จอดหน้าร้าน คุยกัน
	local drvHead = headOf(driverOf(v))
	local vp = v:GetPivot()
	fire("cam", { mode = "fixed", pos = talkCamPos(v), look = vp:PointToWorldSpace(Vector3.new(0, 4, 0.6)), fov = 50 })
	if not wait_(t, 1.0) then
		return v, bro
	end
	if not say(t, "Intro_Brother_1", BROTHER, drvHead, 3.4) then
		return v, bro
	end
	fire("say", nil)
	if not wait_(t, 0.8) then -- ผู้เล่นไม่มีบทพูด (ผู้ใช้ 2026-11-05): เว้นจังหวะก่อนลงรถ
		return v, bro
	end
	-- 3) ลงจากรถ: ผู้เล่นยืนหน้าร้าน พี่ชายลงเดิน
	vp = v:GetPivot()
	-- จุดลงรถคิดจากขนาดรถจริง: ฝั่งร้าน พ้นขอบตัวรถ (เดิม 2.6 จาก pivot = ยืนจมในเก๋ง/กระบะ)
	local halfW, vMid = extentAlong(v, P.shopDir)
	showDriver(v, false)
	-- พี่ชายลงก่อน ยืนเยื้องท้ายรถ
	bro:PivotTo(CFrame.lookAt(ground(vMid + P.shopDir * (halfW + 1.0) - P.road * 1.4), ground(vMid + P.shopDir * (halfW + 5))))
	-- ผู้เล่นลงทีละคนตามลำดับที่นั่ง (หน้าไปหลัง) ไปยืนจุดของตัวเอง (ไม่ทับกัน ไม่ทับพี่ชาย ไม่จมตู้ปั๊ม/เสาไฟ)
	local exiting = active()
	local exitAt = standSpots(v, #exiting, P, { bro })
	for i, p in ipairs(exiting) do
		if p.Parent and not skipped[p] then
			local pos = exitAt[i]
			pin(p, nil, CFrame.lookAt(pos, pos + P.shopDir), false)
			if i < #exiting and not wait_(t, 0.3) then
				return v, bro
			end
		end
	end
	-- 4) พี่ชายเดินอ้อมไปหลังร้าน (กล้องกว้างหน้าร้าน)
	-- กล้องอยู่ฝั่งถนน มองข้ามรถไปหาพี่ชาย/ผู้เล่น: รถสูง (เก๋ง/ตุ๊กตุ๊ก/กระบะ) บังครึ่งล่างของภาพ -> ยกกล้องตามความสูงรถ
	local _, vSize = v:GetBoundingBox()
	local lift = math.max(0, vSize.Y - 4.2)
	fire("cam", { mode = "fixed", pos = Vector3.new(P.stop.X + 10, P.stop.Y + 6 + lift, P.stop.Z - 10), look = Vector3.new(P.sideX + 4, P.stop.Y + 3, P.stop.Z + 10), fov = 55 })
	local corner = Vector3.new(P.sideX, P.stop.Y, P.stop.Z + 6)
	if not run(t, function()
		-- เดินเลียบถนนหน้าตู้น้ำมันไปก่อน (ไม่ตัดผ่านฐานตู้) แล้วค่อยเลี้ยวเข้าข้างร้าน
		D.Pedestrian.WalkTo(bro, Vector3.new(P.sideX + 4, P.stop.Y, bro:GetPivot().Position.Z), 7)
		D.Pedestrian.WalkTo(bro, corner, 7)
		D.Pedestrian.WalkTo(bro, Vector3.new(P.sideX, P.stop.Y, P.backZ - 8), 7)
	end) then
		return v, bro
	end
	-- 5) ในร้าน: พี่ชายเดินจากหลังร้านมาดึงเชือก แผงเปิด
	bro:PivotTo(CFrame.lookAt(ground(P.inside), ground(P.ropeStand)))
	local floorY = D.Pedestrian.FloorAt(P.inside, { bro })
	bro:PivotTo(CFrame.lookAt(Vector3.new(P.inside.X, floorY, P.inside.Z), Vector3.new(P.ropeStand.X, floorY, P.ropeStand.Z)))
	fire("cam", { mode = "fixed", pos = Vector3.new(P.rope.X + 7, P.rope.Y - 1, P.rope.Z + 9), look = Vector3.new(P.rope.X, P.rope.Y - 2.5, P.rope.Z + 1), fov = 60 })
	if not run(t, function()
		D.Pedestrian.WalkTo(bro, P.ropeStand, 6, true)
		D.Pedestrian.Face(bro, P.rope)
	end) then
		return v, bro
	end
	if not wait_(t, 0.5) then
		return v, bro
	end
	-- กล้องนอกร้าน: แผงสังกะสีเลื่อนขึ้น เห็นพี่ชายในร้าน ผู้เล่นรอหน้าร้าน
	-- (กระบะยาว ~21 studs: จุดเดิมอยู่ในห้องคนขับพอดี ภาพโดนตัวรถบัง -> ลองจุดถัดไป: เลยหัวรถ / ยกข้ามหลังคา / ถอยไปฝั่งถนน
	--  รถนับว่าบัง ไม่ใส่ใน ignore)
	local shutterLook = Vector3.new(P.rope.X, P.stop.Y + 4, P.rope.Z)
	local shutterCam = clearCamPos({
		Vector3.new(P.stop.X + 10, P.stop.Y + 4.5, P.stop.Z - 7),
		Vector3.new(P.stop.X + 14, P.stop.Y + 5, P.stop.Z - 7),
		Vector3.new(P.stop.X + 10, P.stop.Y + 7 + lift, P.stop.Z - 7),
		Vector3.new(P.stop.X + 10, P.stop.Y + 7 + lift, P.stop.Z - 14),
	}, shutterLook, { bro })
	fire("cam", { mode = "fixed", pos = shutterCam, look = shutterLook, fov = 55 })
	D.openShutter() -- (แค่ยกแผงให้เห็น: คืนจริงเริ่มเมื่อผู้เล่นดึงเชือกเปิดร้านเอง)
	if not wait_(t, 1.4) then
		return v, bro
	end
	if not say(t, "Intro_Brother_2", BROTHER, headOf(bro), 3.6) then
		return v, bro
	end
	-- 6) พี่ชายเดินออกมาขึ้นรถ ขี่ออกไป
	vp = v:GetPivot()
	if not run(t, function()
		-- หลังโต๊ะ -> อ้อมปลายโต๊ะฝั่งซ้าย -> ออกหน้าร้านทางเลนซ้ายของชั้นขวด (ไม่ชนตู้น้ำมัน) -> ไปที่รถ
		D.Pedestrian.WalkTo(bro, Vector3.new(P.aisleX, P.ropeStand.Y, P.ropeStand.Z), 6, true)
		for i = #P.doorPath, 1, -1 do
			D.Pedestrian.WalkTo(bro, P.doorPath[i], 7, true)
		end
		D.Pedestrian.WalkTo(bro, ground(vMid + P.shopDir * (halfW + 1.0) - P.road * 1.6), 7)
	end) then
		return v, bro
	end
	-- คุยกันก่อนขี่ออก: พี่ชาย (ท้ายรถ) กับผู้เล่น (หัวรถ) หันหน้าเข้าหากัน ห่างกันพอไม่ทับตัว
	local firstP = active()[1]
	local fr = firstP and rootOf(firstP)
	D.Pedestrian.Face(bro, if fr then fr.Position else D.shutterDoor.Position)
	local bp = bro:GetPivot().Position
	for _, p in ipairs(active()) do
		local r = rootOf(p)
		if r then
			pin(p, nil, CFrame.lookAt(r.Position, Vector3.new(bp.X, r.Position.Y, bp.Z)), false)
		end
	end
	-- กล้องฝั่งถนน (ฝั่งร้านมีตู้ปั๊มบัง) มองข้ามรถไปหาพี่ชาย
	-- ตั้งตามทิศโลก (ถนน/ร้าน) ไม่ใช่ทิศรถ: รถบางคันจอดหันกลับด้าน กล้องเลยไปฝังอยู่ในตู้ปั๊ม/หลังเสา
	local broHead = headOf(bro)
	local headPos = if broHead then broHead.Position else bp + Vector3.new(0, 4.6, 0)
	-- รถนับว่าบังด้วย (รถคันใหญ่/ซาเล้งหลังคาสูงเคยบังหน้าพี่ชาย) -> มีมุมสูงข้ามหลังคารถสำรองไว้
	local camAt = clearCamPos({
		ground(bp - P.shopDir * 8 - P.road * 3) + Vector3.new(0, 5, 0),
		ground(bp - P.road * 7 - P.shopDir * 1) + Vector3.new(0, 4.5, 0),
		ground(bp - P.shopDir * 8 + P.road * 3) + Vector3.new(0, 5, 0),
		ground(bp - P.shopDir * 7 - P.road * 2) + Vector3.new(0, 7.5, 0),
		ground(bp - P.shopDir * 6) + Vector3.new(0, 9, 0),
		-- รถคันใหญ่ (กระบะ/เก๋ง) ขวางฝั่งถนนหมด: ถ่ายเลียบข้างรถฝั่งร้านจากทางท้ายรถ
		ground(bp - P.road * 7 + P.shopDir * 0.5) + Vector3.new(0, 4.5, 0),
		ground(bp - P.road * 9 + P.shopDir * 2) + Vector3.new(0, 5, 0),
		ground(bp - P.road * 5 + P.shopDir * 4) + Vector3.new(0, 5.5, 0),
	}, headPos, { bro })
	fire("cam", { mode = "lookat", pos = camAt, target = bro, look = Vector3.new(0, 4.6, 0), fov = 42 })
	if not say(t, "Intro_Brother_3", BROTHER, headOf(bro), 3.0) then
		return v, bro
	end
	-- พูดจบแล้วหยุดนิ่งสักครู่ก่อนขึ้นรถขับออก (ผู้ใช้ 2026-11-05)
	fire("say", nil)
	if not wait_(t, 1.0) then
		return v, bro
	end
	bro:Destroy()
	showDriver(v, true)
	-- กล้องมองพี่ชายขี่ออก: ตั้งฝั่งถนน (ตรงข้ามร้าน) — ผู้เล่นยืนฝั่งร้านของรถ รถจึงอยู่หน้าผู้เล่นตลอดทาง ไม่โดนตัวผู้เล่นบัง
	-- (เดิมกล้องอยู่ระหว่างรถกับตู้ปั๊ม = ผู้เล่นยืนขวางกลางเฟรม / เดิมกว่านั้นฝังอยู่ในตู้ปั๊ม)
	local stopG = Vector3.new(P.stop.X, P.stop.Y, P.stop.Z)
	local vAim = v:GetPivot().Position + Vector3.new(0, 2, 0)
	local driveCam = clearCamPos({
		stopG - P.shopDir * 9 - P.road * 4 + Vector3.new(0, 4.5, 0),
		stopG - P.shopDir * 8 + P.road * 2 + Vector3.new(0, 4, 0),
		stopG - P.shopDir * 7 + P.road * 7 + Vector3.new(0, 4, 0),
	}, vAim, { v })
	fire("cam", { mode = "lookat", pos = driveCam, target = v, look = Vector3.new(0, 2, 0), fov = 55 })
	if not run(t, function()
		D.driveTo(v, ground(D.exitPoint.Position), false, 20)
	end) then
		return v
	end
	v:Destroy()
	-- 7) ผู้เล่นเดินเข้าร้าน (กล้องในร้านมุมหลังร้าน มองออกไปทางประตู เห็นผู้เล่นเดินเข้ามาหากล้อง) -> แผงประตูปิดลง -> ตะวันตกดิน -> กลางคืน
	--    ร้านปิดอยู่ตอนเริ่มเล่น: ผู้เล่นดึงเชือกเปิดร้านเองเพื่อเริ่มคืน (เหมือนเดิม)
	local ps = active()
	do
		-- กล้องเริ่มในร้านเลย (ไม่ถ่ายจากนอกร้าน): หลังร้านฝั่งขวาของทางเดิน สูงต่ำกว่าคานหลังคา มองไปที่ช่องประตูฝั่งทางเดิน
		local shackCF, shackSize = D.shack:GetBoundingBox()
		local backZ = shackCF.Position.Z + shackSize.Z / 2
		local doorway = Vector3.new(P.aisleX - 0.7, P.stop.Y + 3.5, D.shutterDoor.Position.Z - 1.2)
		local inCam = clearCamPos({
			Vector3.new(P.aisleX + 6.8, P.stop.Y + 6, backZ - 5.5),
			Vector3.new(P.aisleX + 8.8, P.stop.Y + 6.5, backZ - 7.5),
			Vector3.new(P.aisleX - 1.2, P.stop.Y + 6, backZ - 5.5),
		}, doorway, {})
		fire("cam", { mode = "fixed", pos = inCam, look = doorway, fov = 60 })
	end
	-- เดินเข้าทางเดินซ้ายเรียงแถว อ้อมปลายโต๊ะไปยืนหลังโต๊ะ (ไม่เดินทะลุ/ติดโต๊ะ)
	local y = P.stop.Y
	-- จบที่หลังโต๊ะฝั่งทางเดิน (ไม่เดินต่อไปกลางร้าน: ตอนคัทซีนจบแล้วยังเดินไม่ถึง ตัวจะเดินข้างตามกล้อง)
	local path = table.clone(P.doorPath)
	path[#path] = Vector3.new(P.aisleX + 1.5, y, P.counterBack + 1.8)
	-- คนที่ยืนใกล้ประตูที่สุด (ทางท้ายรถ) ออกเดินก่อน = ไม่มีใครเดินแซงทะลุกัน
	-- ทุกคนก้าวออกไปทางถนน (ที่รถเพิ่งออกไป) 2.2 studs ก่อน: แถวหลังไม่เดินเฉียดตู้ปั๊ม
	local doorEntry = path[1]
	table.sort(ps, function(a, b)
		local ra, rb = rootOf(a), rootOf(b)
		local da = if ra then (Vector3.new(ra.Position.X - doorEntry.X, 0, ra.Position.Z - doorEntry.Z)).Magnitude else 0
		local db = if rb then (Vector3.new(rb.Position.X - doorEntry.X, 0, rb.Position.Z - doorEntry.Z)).Magnitude else 0
		return da < db
	end)
	local leads = {}
	for i, p in ipairs(ps) do
		local r = rootOf(p)
		if r then
			leads[i] = Vector3.new(r.Position.X, y, r.Position.Z) - P.shopDir * 2.2
		end
	end
	-- จุดยืนสุดท้ายหลังโต๊ะคนละจุด (ว่างจริง): คนแรกที่เข้าร้านเดินไปจุดลึกสุด (ไกลประตู) คนถัดไปจุดที่ใกล้ประตูกว่า = ไม่มีใครเดินผ่านคนที่ยืนแล้ว
	local spotsIn = freeSpotsNear(path[#path], #ps, 2.0, {})
	local doorIn = path[#path - 1] or path[1]
	table.sort(spotsIn, function(a, b)
		return (Vector3.new(a.X - doorIn.X, 0, a.Z - doorIn.Z)).Magnitude > (Vector3.new(b.X - doorIn.X, 0, b.Z - doorIn.Z)).Magnitude
	end)
	walkPlayers(ps, path, 1.8, { leads = leads, finals = spotsIn })
	-- รอจนทุกคนเดินถึงหลังโต๊ะจริง (ไม่ใช่แค่พ้นแผง: เดิมช็อตถัดไปเริ่มตอนผู้เล่นยังอยู่ปากประตู กล้องที่ถอยหลังผู้เล่นเลยหลุดออกนอกผนัง)
	-- ไม่เกิน 12 วิ (walkPlayers วาร์ปให้ถ้าติด)
	local finalSpot = path[#path]
	-- หลายคนยืนกระจายรอบจุดสุดท้าย: นับว่าถึงเมื่ออยู่ในระยะจุดที่ไกลสุดที่แจกไป
	local reach = 1.8
	for _, sp in ipairs(spotsIn) do
		reach = math.max(reach, (Vector3.new(sp.X - finalSpot.X, 0, sp.Z - finalSpot.Z)).Magnitude + 1.2)
	end
	local t0 = os.clock()
	while os.clock() - t0 < 12 do
		local all = true
		for _, p in ipairs(active()) do
			local root = rootOf(p)
			if root and (not D.insideShop(root.Position) or Vector3.new(root.Position.X - finalSpot.X, 0, root.Position.Z - finalSpot.Z).Magnitude > reach) then
				all = false
			end
		end
		if all then
			break
		end
		if not wait_(t, 0.2) then
			return
		end
	end
	if not wait_(t, 0.5) then
		return
	end
	-- 8) ลมกรรโชกพัดเข้าหน้าร้าน (เสียงลม ฝุ่น ใบไม้ปลิว กล้องสั่น) จนแผงสังกะสีหล่นปิดเอง -> ผู้เล่นหันไปมอง "อ้าวเห้ย..."
	--    กล้องในร้าน มองข้ามหัวผู้เล่นไปที่แผงหน้าร้าน
	local door = D.shutterDoor.Position
	-- กล้องอยู่หลังผู้เล่น (ฝั่งในร้าน) มองข้ามไหล่ไปที่แผง: เห็นทั้งคนและแผงที่ปิดลง
	local sum, cnt = Vector3.zero, 0
	for _, p in ipairs(active()) do
		local r = rootOf(p)
		if r then
			sum += r.Position
			cnt += 1
		end
	end
	local mid = if cnt > 0 then sum / cnt else Vector3.new(P.aisleX + 1.5, y, P.counterBack + 1.8)
	local away = Vector3.new(mid.X - door.X, 0, mid.Z - door.Z)
	away = if away.Magnitude > 0.1 then away.Unit else P.shopDir
	-- (ถอยห่างพอ: กล้องโหมด fixed ค่อยๆ ดันเข้าหาจุดมอง ~2.5 studs) เยื้องข้างนิดให้หัวไม่บังแผง
	local side = away:Cross(Vector3.yAxis)
	local camPos = Vector3.new(mid.X, if cnt > 0 then mid.Y + 3.2 else y + 6, mid.Z) + away * 6 - side * 1.6
	-- กล้องต้องเริ่มในร้านเสมอ (เดิมผู้เล่นยืนชิดผนังซ้าย กล้องถอยหลังผู้เล่น 6 studs เลยไปอยู่นอกผนังแล้วค่อยดันเข้ามา)
	-- บีบให้อยู่ในกล่องเพิง ห่างผนัง 2.5 studs แล้วเลือกจุดที่มองเห็นแผงโล่งๆ (มีจุดหลังร้านสำรอง)
	do
		local shackCF, shackSize = D.shack:GetBoundingBox()
		local function inside(p: Vector3): Vector3
			local lp = shackCF:PointToObjectSpace(p)
			local hx, hz = shackSize.X / 2 - 2.5, shackSize.Z / 2 - 2.5
			return shackCF:PointToWorldSpace(Vector3.new(math.clamp(lp.X, -hx, hx), lp.Y, math.clamp(lp.Z, -hz, hz)))
		end
		local backZ = shackCF.Position.Z + shackSize.Z / 2
		camPos = clearCamPos({
			inside(camPos),
			inside(Vector3.new(mid.X + 3, y + 6, backZ - 6)),
			inside(Vector3.new(P.aisleX + 6.8, y + 6, backZ - 5.5)),
		}, Vector3.new(door.X, y + 3.4, door.Z), {})
	end
	fire("cam", { mode = "fixed", pos = camPos, look = Vector3.new(door.X, y + 3.4, door.Z), fov = 58 })
	if not wait_(t, 0.6) then
		return
	end
	fire("gust", door, P.shopDir)
	if not wait_(t, 1.1) then
		return
	end
	D.resetShutter() -- แผงสังกะสีปิดลงหลังผู้เล่นเข้าร้าน (ถ้ายังไม่มีใครข้ามไปดึงเชือกเปิดร้านจริงแล้ว)
	fire("shake", 0.45, 0.6)
	-- ทุกคนหันไปทางแผงที่ปิดลง
	for _, p in ipairs(active()) do
		local r = rootOf(p)
		if r then
			pin(p, nil, CFrame.lookAt(r.Position, Vector3.new(door.X, r.Position.Y, door.Z)), false)
		end
	end
	if not wait_(t, 0.7) then
		return
	end
	fire("sunset", 3.5)
	if not wait_(t, 2.8) then
		return
	end
	fire("fade", true, 1.0)
	wait_(t, 1.6)
	return nil
end

-- รอให้ผู้เล่นโหลดเสร็จ (หน้าโหลดหาย) ก่อนเริ่ม Intro (คืนแรก server เริ่มก่อนผู้เล่นเข้า)
-- ระหว่างรอ: ReplicatedStorage.IntroWaiting / ReadyCount / ReadyTotal -> หน้าโหลด (client/LoadingScreen) ค้างที่ 100%
-- พร้อมบอก "รอผู้เล่นคนอื่น x/y" แทนจอดำ (ผู้ใช้ 2026-11-06)
local function waitReady(maxWait: number)
	local t0 = os.clock()
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	ReplicatedStorage:SetAttribute("IntroWaiting", true)
	while os.clock() - t0 < maxWait do
		local ps = Players:GetPlayers()
		local allReady = #ps > 0
		local n = 0
		for _, p in ipairs(ps) do
			if not ready[p] or not p.Character then
				allReady = false
			else
				n += 1
			end
		end
		ReplicatedStorage:SetAttribute("ReadyCount", n)
		ReplicatedStorage:SetAttribute("ReadyTotal", #ps)
		if allReady then
			break
		end
		task.wait(0.25)
	end
	ReplicatedStorage:SetAttribute("IntroWaiting", false)
end

local function begin(kind: string): number
	token += 1
	setRunning(kind)
	table.clear(participants)
	table.clear(skipped)
	table.clear(skipVotes)
	shopSlots = 0
	for _, p in ipairs(Players:GetPlayers()) do
		if ready[p] and p.Character then
			participants[p] = true
		end
	end
	-- (ครั้งเดียว: อ่านแล้วล้าง คัทซีนรอบถัดไปไม่มีหุ่นถ้าไม่สั่งใหม่)
	local dev = game:GetService("ServerStorage"):FindFirstChild("DevDecision")
	local nFake = dev and tonumber(dev:GetAttribute("CutsceneDummies"))
	if dev then
		dev:SetAttribute("CutsceneDummies", nil)
	end
	if RunService:IsStudio() and nFake and nFake > 0 and next(participants) ~= nil then
		makeFakes(math.min(nFake, 8))
		for _, f in ipairs(fakes) do
			participants[f] = true
		end
	end
	return token
end

local function finish(kind: string, place: boolean)
	for _, p in ipairs(active()) do
		do
			send(p, "end", kind)
			release(p, if place then nextShopSpot() else nil)
		end
	end
	table.clear(follow)
	table.clear(participants)
	setRunning(nil)
end

-- คัทซีนเปิดคืน: บล็อกจนจบหรือข้ามครบ (จบแล้วแผงร้านปิดเสมอ รอผู้เล่นดึงเชือกเปิดร้านเริ่มคืน)
function Cutscene.Intro()
	introWaiting = true
	waitReady(90)
	introWaiting = false
	if #Players:GetPlayers() == 0 then
		D.resetShutter()
		return
	end
	local t = begin("intro")
	if next(participants) == nil then
		D.resetShutter()
		setRunning(nil)
		return
	end
	-- เข้าเกมครั้งแรกของเซิร์ฟเวอร์นี้: จอดำเตือนเรื่องผีหลอก 5 วิ ก่อนเริ่มคัทซีน (คนที่เคยเห็นแล้วไม่ต้องรอ)
	local warned = false
	for p in pairs(participants) do
		if not isFake(p) and not (p :: Player):GetAttribute("ScareWarned") then
			(p :: Player):SetAttribute("ScareWarned", true)
			send(p, "warning", WARNING_TIME)
			warned = true
		end
	end
	if warned then
		task.wait(WARNING_TIME)
	end
	local ok, a, b = pcall(introBody, t)
	if not ok then
		warn("[Cutscene] Intro error:", a)
	end
	for _, m in ipairs({ a, b }) do
		if typeof(m) == "Instance" and m.Parent then
			m:Destroy()
		end
	end
	for _, d in ipairs(Workspace:GetChildren()) do
		if d.Name == "BrotherVehicle" or d.Name == "BrotherWalker" then
			d:Destroy()
		end
	end
	D.resetShutter()
	-- คนที่ยังดูอยู่ (ไม่ได้ข้าม): ยืนในร้านตรงที่เดินมาถึง ถ้ายังอยู่นอกร้านวาร์ปเข้าไป
	for _, p in ipairs(active()) do
		do
			local root = rootOf(p)
			local inside = root and D.insideShop(root.Position)
			send(p, "end", "intro")
			release(p, if inside then nil else nextShopSpot())
		end
	end
	clearFakes()
	table.clear(follow)
	table.clear(participants)
	setRunning(nil)
	token += 1
end

-- ---------------------------------------------------------------- Outro
-- ---------------------------------------------------------------- ฉากจบคืนวันพระ 7–10 (ผู้ใช้ 2026-12-16 "ต้องแก้ให้สมความพยายามของผู้เล่น")
--   7 ใส่บาตรรุ่งเช้า : พระบิณฑบาตเดินผ่านหน้าปั๊ม ผู้เล่นยืนเรียงพนมมือ แล้วเห็นเงาจางๆ ของผีเมื่อคืนยืนรับบุญปลายทุ่งก่อนเลือนหาย
--   8 หมอผีประจำปั๊ม  : หลวงตาเดินมาหยุดตรงหน้าผู้เล่น พยักหน้า พูดสั้นๆ แล้วเดินจากไป (ผู้เล่นพนมมือ)
--   9 ไม่เคยส่องมัน   : เริ่มคัทซีนตอนยังมืด ผีโพงคลานผ่านหน้าร้านแล้วหายเข้าทุ่ง แสงเขียวลับไป ฟ้าค่อยๆ สาง
--   10 ถูกพาไปในงานบุญ: (แพ้) เช้าหม่น พี่ชายมาเจอร้านว่าง ไฟฉายเปิดค้างบนเคาน์เตอร์ -> ใบรายนามกรวดน้ำวันพระ ชื่อสุดท้ายเป็นชื่อผู้เล่น
--   ไม่มีเลือด/ศพ (กฎบัญชี queue966) · ร่างพระ: ใช้ ServerStorage.CutsceneModels.Monk / Abbot ถ้ามี (เจ้าของเกมปั้นเพิ่มได้)
--     ไม่มี = ชาวบ้านสูงอายุหัวโล้น + จีวรชั่วคราวจากชิ้นส่วน (เห็นชัดสุดแค่ช็อตไกล/ย้อนแสง)
local NetSmooth = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("NetSmooth")) :: any
local WP_PROPS_NAME = "WanPhraOutroProps"
local WP = {} -- ของรวมของฉากจบคืนวันพระ (กันเพิ่ม local ระดับบนสุด)

function WP.folder(): Folder
	local f = Workspace:FindFirstChild(WP_PROPS_NAME)
	if not f then
		f = Instance.new("Folder")
		f.Name = WP_PROPS_NAME
		f.Parent = Workspace
	end
	return f :: Folder
end

function WP.clear()
	local f = Workspace:FindFirstChild(WP_PROPS_NAME)
	if f then
		f:Destroy()
	end
end

-- จีวรชั่วคราว (ชิ้นส่วนเชื่อมกับ RootPart) ใส่ทับร่างชาวบ้านที่ซ่อนเสื้อ/ผ้านุ่งไว้
function WP.robe(m: Model, elder: boolean?)
	local root = m.PrimaryPart
	if not root then
		return
	end
	local saffron = if elder then Color3.fromRGB(150, 74, 30) else Color3.fromRGB(196, 104, 34)
	local saffronD = if elder then Color3.fromRGB(122, 58, 24) else Color3.fromRGB(168, 84, 26)
	local robe = Instance.new("Model")
	robe.Name = "Robe"
	robe.Parent = m
	local function piece(name: string, shape: Enum.PartType, size: Vector3, offset: CFrame, color: Color3)
		local p = Instance.new("Part")
		p.Name = name
		p.Shape = shape
		p.Size = size
		p.Material = Enum.Material.Fabric
		p.Color = color
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CFrame = root.CFrame * offset
		local w = Instance.new("WeldConstraint")
		w.Part0 = root
		w.Part1 = p
		w.Parent = p
		p.Parent = robe
	end
	local up = CFrame.Angles(0, 0, math.rad(90))
	piece("Torso", Enum.PartType.Cylinder, Vector3.new(2.5, 1.55, 1.15), CFrame.new(0, 4.3, 0) * up, saffron)
	piece("Skirt", Enum.PartType.Cylinder, Vector3.new(3.05, 1.7, 1.3), CFrame.new(0, 1.75, 0) * up, saffronD)
	piece("Sash", Enum.PartType.Block, Vector3.new(0.5, 2.5, 1.22), CFrame.new(-0.2, 4.35, 0) * CFrame.Angles(0, 0, math.rad(-24)), saffronD)
	piece("ArmL", Enum.PartType.Cylinder, Vector3.new(1.9, 0.55, 0.55), CFrame.new(-0.95, 4.2, 0) * up, saffron)
	piece("ArmR", Enum.PartType.Cylinder, Vector3.new(1.9, 0.5, 0.5), CFrame.new(0.95, 4.2, 0) * up, Color3.fromRGB(150, 110, 80))
	piece("Neck", Enum.PartType.Cylinder, Vector3.new(0.5, 0.5, 0.5), CFrame.new(0, 5.6, 0) * up, Color3.fromRGB(150, 110, 80))
	if not elder then
		-- บาตรสีดำถือหน้าท้อง
		piece("AlmsBowl", Enum.PartType.Ball, Vector3.new(0.95, 0.85, 0.95), CFrame.new(0, 3.2, -0.75), Color3.fromRGB(28, 26, 24))
	end
end

function WP.monk(cf: CFrame, elder: boolean?): Model
	local lib = game:GetService("ServerStorage"):FindFirstChild("CutsceneModels")
	local tpl = lib and (lib:FindFirstChild(if elder then "Abbot" else "Monk") or lib:FindFirstChild("Monk"))
	if tpl and tpl:IsA("Model") then
		local m = tpl:Clone()
		m.Name = "CutsceneMonk"
		m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		m:PivotTo(cf)
		m.Parent = WP.folder()
		return m
	end
	local m = HumanNPC.Build({ char = "human_elder_male", outfit = "elder_sarong", hair = "bald_grey" })
	m.Name = "CutsceneMonk"
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and (d.Name == "BodyUpper" or d.Name == "LowerSkirt" or string.find(d.Name, "Sash", 1, true)) then
			d.Transparency = 1
		end
	end
	WP.robe(m, elder)
	m:PivotTo(cf)
	m.Parent = WP.folder()
	HumanNPC.SetMoving(m, false)
	return m
end

function WP.setWalk(m: Model, on: boolean, speed: number?)
	if HumanNPC.Is(m) then
		pcall(HumanNPC.SetMoving, m, on, speed)
	end
end

-- เดินเป็นเส้นตรงจาก from -> to (ไม่บล็อก) · หันหน้าตามทาง · คืนฟังก์ชันเช็กว่าถึงหรือยัง
function WP.walk(t: number, m: Model, from: Vector3, to: Vector3, speed: number): () -> boolean
	local done = false
	NetSmooth.Track(m)
	task.spawn(function()
		local dir = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
		local dist = dir.Magnitude
		if dist < 0.05 then
			done = true
			return
		end
		local flat = dir.Unit
		local dur = dist / speed
		WP.setWalk(m, true, speed)
		local t0 = os.clock()
		while m.Parent and token == t do
			local a = math.min(1, (os.clock() - t0) / dur)
			local p = from:Lerp(to, a)
			m:PivotTo(CFrame.lookAt(p, p + flat))
			if a >= 1 then
				break
			end
			RunService.Heartbeat:Wait()
		end
		WP.setWalk(m, false)
		done = true
	end)
	return function()
		return done
	end
end

function WP.face(m: Model, at: Vector3)
	local p = m:GetPivot().Position
	local look = Vector3.new(at.X, p.Y, at.Z)
	if (look - p).Magnitude > 0.05 then
		m:PivotTo(CFrame.lookAt(p, look))
	end
end

-- ผู้เล่นยืนเรียงริมถนนฝั่งร้าน หันหน้าออกถนน (ท่าพนมมือถ้า pray)
function WP.lineUp(P: any, pray: boolean): Vector3
	local ps = active()
	local center = P.stop + P.shopDir * 2.6 - P.road * 2.5
	local spots = freeSpotsNear(Vector3.new(center.X, P.stop.Y, center.Z), #ps, 2.1, {}, true)
	for i, p in ipairs(ps) do
		local pos = spots[i] or ground(center)
		pin(p, nil, CFrame.lookAt(pos, pos - P.shopDir), false)
		local _, hum = rootOf(p)
		if hum then
			hum:SetAttribute("PoseClip", if pray then "pray" else nil)
		end
	end
	return ground(center)
end

function WP.unpray()
	for _, p in ipairs(active()) do
		local _, hum = rootOf(p)
		if hum then
			hum:SetAttribute("PoseClip", nil)
		end
	end
end

-- เงาผีจางๆ (โคลนจาก GhostModels) ยืนปลายทุ่ง แล้วค่อยๆ เลือนหาย
function WP.ghost(name: string, pos: Vector3, faceTo: Vector3): Model?
	local lib = game:GetService("ReplicatedStorage"):FindFirstChild("GhostModels")
	local tpl = lib and lib:FindFirstChild(name)
	if not (tpl and tpl:IsA("Model")) then
		return nil
	end
	local m = tpl:Clone()
	m.Name = "WanPhraFaintGhost"
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BaseScript") or d:IsA("Sound") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
			d:SetAttribute("WPBaseT", d.Transparency)
			if d.Transparency < 1 then
				d.Transparency = math.max(d.Transparency, 0.62)
			end
		end
	end
	local base = CFrame.lookAt(pos, Vector3.new(faceTo.X, pos.Y, faceTo.Z))
	m:PivotTo(base)
	local cf, size = m:GetBoundingBox()
	local bottom = cf.Position.Y - size.Y / 2
	m:PivotTo(base + Vector3.new(0, pos.Y - bottom, 0))
	m.Parent = WP.folder()
	return m
end

function WP.fadeOut(m: Instance?, seconds: number)
	if not m then
		return
	end
	local TweenService = game:GetService("TweenService")
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 1 then
			TweenService:Create(d, TweenInfo.new(seconds, Enum.EasingStyle.Sine), { Transparency = 1 }):Play()
		elseif d:IsA("Light") then
			TweenService:Create(d, TweenInfo.new(seconds), { Brightness = 0 }):Play()
		end
	end
end

-- ฉากจบ 7: พระบิณฑบาต + เงาผีรับบุญปลายทุ่ง (ผู้เล่นอยู่หลังร้าน จอดำอยู่ตอนเรียก)
function WP.almsBeat(t: number, P: any): boolean
	WP.lineUp(P, true)
	local lane = -P.shopDir * 1.2
	local startC = ground(P.stop - P.road * 34 + lane)
	local endC = ground(P.stop + P.road * 30 + lane)
	local monks = {}
	for i = 1, 3 do
		local off = -P.road * ((i - 1) * 3.0)
		local from = ground(startC + off)
		local m = WP.monk(CFrame.lookAt(from, from + P.road))
		monks[i] = { m = m, from = from, to = ground(endC + off) }
	end
	preloadScene(t, { WP.folder() }, { startC, P.stop })
	-- ช็อต 1: กล้องต่ำกลางถนน มองย้อนไปทางแถวพระที่เดินเข้ามาในหมอกเช้า
	fire("preset", "wpAlms", 0)
	fire("fade", false, 1.0)
	local walks = {}
	for i, it in ipairs(monks) do
		walks[i] = WP.walk(t, it.m, it.from, it.to, 3.4)
	end
	local cam1 = ground(P.stop + P.road * 10 + lane) + Vector3.new(0, 1.4, 0)
	fire("cam", { mode = "fixed", pos = cam1, look = P.stop - P.road * 22 + Vector3.new(0, 3.2, 0), fov = 42 })
	if not wait_(t, 5.0) then
		return false
	end
	-- ช็อต 2: ข้ามถนนมองผู้เล่นยืนเรียงพนมมือ แถวพระเดินผ่านหน้า
	fire("cam", { mode = "fixed", pos = ground(P.stop - P.shopDir * 9 - P.road * 1) + Vector3.new(0, 3.0, 0), look = P.stop + P.shopDir * 2.6 - P.road * 2.5 + Vector3.new(0, 3.0, 0), fov = 52 })
	if not wait_(t, 6.5) then
		return false
	end
	-- ช็อต 3: มองข้ามไหล่ผู้เล่นไปปลายทุ่ง เงาจางๆ ของผีเมื่อคืนยืนรับส่วนบุญ แล้วค่อยๆ เลือนไปกับแดด
	local fieldC = P.stop - P.shopDir * 26
	local ghosts = {}
	for i, g in ipairs({ { "ghost_shroud", -7 }, { "ghost_child", -2.5 }, { "ghost_mirror", 2.5 }, { "ghost_funeral_m", 7 } }) do
		local pos = ground(fieldC + P.road * g[2] + Vector3.new(0, 0, (i % 2) * 1.5))
		ghosts[i] = WP.ghost(g[1], pos, P.stop)
	end
	fire("cam", { mode = "fixed", pos = P.stop + P.shopDir * 7 + Vector3.new(0, 4.6, 0), look = fieldC + Vector3.new(0, 2.6, 0), fov = 38 })
	if not wait_(t, 2.2) then
		return false
	end
	for _, g in ipairs(ghosts) do
		WP.fadeOut(g, 4.5)
	end
	if not wait_(t, 5.0) then
		return false
	end
	fire("fade", true, 0.6)
	return wait_(t, 0.7)
end

-- ฉากจบ 8: หลวงตาเดินมาหยุดหน้าผู้เล่น พยักหน้า พูดสั้นๆ แล้วเดินจากไป
function WP.shamanBeat(t: number, P: any): boolean
	local center = WP.lineUp(P, false)
	local meet = ground(center - P.shopDir * 4.2)
	local from = ground(P.stop - P.road * 30 - P.shopDir * 1.2)
	local abbot = WP.monk(CFrame.lookAt(from, from + P.road), true)
	preloadScene(t, { WP.folder() }, { from, meet })
	fire("preset", "wpShaman", 0)
	fire("fade", false, 1.0)
	-- ช็อต 1: ไกลๆ ข้ามถนน หลวงตาเดินช้าๆ มาตามถนนในแสงเช้าใส
	fire("cam", { mode = "lookat", pos = ground(P.stop - P.shopDir * 11 - P.road * 6) + Vector3.new(0, 3.4, 0), target = abbot, look = Vector3.new(0, 3, 0), fov = 46, smooth = 4 })
	local arrived = WP.walk(t, abbot, from, meet, 3.0)
	local t0 = os.clock()
	while not arrived() and os.clock() - t0 < 14 do
		if not wait_(t, 0.1) then
			return false
		end
	end
	WP.face(abbot, center)
	-- ช็อต 2: ข้ามไหล่หลวงตามองผู้เล่น ผู้เล่นยกมือไหว้
	local ap = abbot:GetPivot()
	fire("cam", { mode = "fixed", pos = ap.Position + ap.LookVector * -5.6 + ap.RightVector * 2.4 + Vector3.new(0, 5.6, 0), look = center + Vector3.new(0, 3.4, 0), fov = 46, pushMax = 1.2 })
	if not wait_(t, 0.8) then
		return false
	end
	for _, p in ipairs(active()) do
		local _, hum = rootOf(p)
		if hum then
			hum:SetAttribute("PoseClip", "pray")
		end
	end
	if not wait_(t, 1.6) then
		return false
	end
	-- ช็อต 3: ด้านหน้าหลวงตา (จากฝั่งผู้เล่น) พยักหน้าช้าๆ แล้วพูด
	local headPart = headOf(abbot)
	local face = if headPart then headPart.Position else ap.Position + Vector3.new(0, 5.3, 0)
	-- (คิดจากตำแหน่งจริง: ระหว่างผู้เล่นกับหลวงตา ค่อนมาทางผู้เล่น แล้วเยื้องไปข้างตามแนวถนน = ไม่มีใครบังหน้าท่าน)
	local camBase = center:Lerp(Vector3.new(ap.Position.X, center.Y, ap.Position.Z), 0.3)
	fire("cam", { mode = "fixed", pos = camBase + P.road * 2.6 + Vector3.new(0, face.Y - center.Y - 0.3, 0), look = face - Vector3.new(0, 0.15, 0), fov = 38, push = 0.08, pushMax = 0.6 })
	if not wait_(t, 0.6) then
		return false
	end
	fire("nod", abbot)
	if not wait_(t, 1.4) then
		return false
	end
	local who = { name = "Name_Abbot" }
	if not say(t, "Outro_Abbot_1", who, headOf(abbot), 3.6) then
		return false
	end
	if not say(t, "Outro_Abbot_2", who, headOf(abbot), 3.4) then
		return false
	end
	fire("say", nil)
	-- หลวงตาเดินจากไป ผู้เล่นยังพนมมือมองตาม
	WP.unpray()
	WP.walk(t, abbot, abbot:GetPivot().Position, ground(P.stop + P.road * 32 - P.shopDir * 1.2), 3.0)
	if not wait_(t, 1.6) then
		return false
	end
	-- ช็อต 4: มุมต่ำหน้าผู้เล่น ย้อนแสงเช้า (ฝั่งตรงข้ามทางที่หลวงตาเดินไป = ท่านไม่เดินตัดกล้อง)
	fire("cam", { mode = "fixed", pos = ground(center - P.shopDir * 5.5 - P.road * 3.5) + Vector3.new(0, 1.2, 0), look = center + Vector3.new(0, 4.2, 0), fov = 48 })
	if not wait_(t, 3.0) then
		return false
	end
	fire("fade", true, 0.6)
	return wait_(t, 0.7)
end

-- ฉากจบ 9: ยังมืดอยู่ ผีโพงคลานผ่านหน้าร้าน (ผู้เล่นยืนนิ่งหลังเคาน์เตอร์ ถือไฟฉายแต่ไม่เปิด) แล้วหายเข้าทุ่ง ฟ้าค่อยๆ สาง
function WP.darkBeat(t: number, P: any): boolean
	local fn = game:GetService("ServerStorage"):FindFirstChild("PhiPhongMakeModel")
	local ok, pp = pcall(function()
		return if fn and fn:IsA("BindableFunction") then fn:Invoke() else nil
	end)
	if not ok or typeof(pp) ~= "Instance" then
		return true -- ไม่มีร่างผีโพง: ข้ามช่วงนี้ไป
	end
	local m = pp :: Model
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local a = ground(P.stop - P.road * 20 - P.shopDir * 2.0)
	local b = ground(P.stop + P.road * 3 - P.shopDir * 2.8)
	local c = ground(P.stop + P.road * 16 - P.shopDir * 24)
	m:PivotTo(CFrame.lookAt(a, a + P.road))
	m.Parent = WP.folder()
	game:GetService("CollectionService"):AddTag(m, "PhiPhong")
	local players = active()
	for i, p in ipairs(players) do
		local _, hum = rootOf(p)
		if hum then
			hum:SetAttribute("PoseClip", if i == 1 then "hold_flashlight" else nil)
		end
	end
	fire("preset", "wpNight", 0)
	preloadScene(t, { m }, { a, b })
	-- ช็อต 1: จากหลังผู้เล่นในร้าน มองออกแผงที่เปิดอยู่ จุดไฟเขียวค่อยๆ คลานเข้ามาในเฟรม
	fire("cam", { mode = "fixed", pos = P.ropeStand + P.shopDir * 2.6 + Vector3.new(2.0, 3.7, 0), look = P.stop - P.shopDir * 3 + Vector3.new(0, 1.0, 0), fov = 52 })
	local reached = WP.walk(t, m, a, b, 3.2)
	if not wait_(t, 4.2) then
		return false
	end
	-- ช็อต 2: ระดับพื้นถนน เห็นแสงเขียวจากจมูกเลื่อนผ่านช้าๆ (ไม่มีใครเปิดไฟ)
	fire("cam", { mode = "lookat", pos = ground(P.stop - P.shopDir * 6 + P.road * 2) + Vector3.new(0, 0.9, 0), target = m, look = Vector3.new(0, 0.8, 0), fov = 44, smooth = 3 })
	local t0 = os.clock()
	while not reached() and os.clock() - t0 < 10 do
		if not wait_(t, 0.1) then
			return false
		end
	end
	local gone = WP.walk(t, m, m:GetPivot().Position, c, 3.4)
	if not wait_(t, 3.0) then
		return false
	end
	-- ช็อต 3: มองทุ่งกว้าง แสงเขียวลับหายไปในความมืด แล้วฟ้าค่อยๆ สาง
	fire("cam", { mode = "fixed", pos = P.stop + P.shopDir * 3 + Vector3.new(0, 4.0, 0), look = c + Vector3.new(0, 0.5, 0), fov = 46 })
	t0 = os.clock()
	while not gone() and os.clock() - t0 < 9 do
		if not wait_(t, 0.1) then
			return false
		end
	end
	WP.fadeOut(m, 1.6)
	fire("preset", "dawn", 4.0)
	if not wait_(t, 4.2) then
		return false
	end
	WP.unpray()
	return true
end

local function outroBody(t: number, endingKey: string)
	local P = points()
	local players = active()
	local n = math.max(1, #players)
	-- แผงหน้าร้านต้องเปิดอยู่ตอนเริ่ม (แล้วค่อยปิดลงในข้อ 1)
	D.showShutterOpen()
	-- รถพี่ชาย: สร้างไว้ตั้งแต่ต้นคัทซีน (จอดรอที่จุดเกิดไกลๆ) ให้ส่งถึงทุกเครื่องก่อนถึงช็อตขี่มารับ
	-- (เดิมสร้างตอนจะถ่ายพอดี Client ยังไม่มีรถ = กล้องหาเป้าไม่เจอ ค้างมุมเดิม ไม่จับที่พี่ชาย)
	local startPos = ground(D.spawnPoint.Position)
	local stopPos = ground(P.stop + P.shopDir * 0.5)
	local v = buildVehicle(n, CFrame.lookAt(startPos, startPos + P.road))
	if not v then
		return
	end
	-- 1) เช้ามืด ผู้เล่นยืนหลังโต๊ะดึงเชือกปิดร้าน (คนแรกดึง คนอื่นยืนข้างๆ หลังโต๊ะ) กล้องหน้าร้านเห็นแผงเลื่อนลงมาบัง
	local floorY = D.Pedestrian.FloorAt(P.ropeStand, {}) + 3
	for i, p in ipairs(players) do
		local pos = Vector3.new(P.ropeStand.X + (i - 1) * 2.0, floorY, P.ropeStand.Z + math.floor((i - 1) / 4) * 1.8)
		pin(p, nil, CFrame.lookAt(pos, pos - P.shopDir), false) -- ยืนเฉยๆ หลังโต๊ะ (ไม่ใช้ท่าดึงเชือก) แผงปิดลงเอง
	end
	fire("start", "outro", endingKey)
	-- ฉากจบ 9 (ไม่เคยส่องมัน): ย้อนไปตอนยังมืด ผีโพงคลานผ่านหน้าร้านก่อน แล้วฟ้าค่อยๆ สาง
	if endingKey == "Ending_WanPhraDark" then
		if not WP.darkBeat(t, P) then
			return v
		end
	end
	local rope = P.rope
	-- (มุมเฉียงจากขวา ไม่ให้ตู้น้ำมันบัง)
	fire("cam", { mode = "fixed", pos = Vector3.new(rope.X + 9, P.stop.Y + 5.2, D.shutterDoor.Position.Z - 7.7), look = Vector3.new(rope.X + 0.5, P.stop.Y + 4.5, P.ropeStand.Z), fov = 50 })
	if not wait_(t, 1.6) then
		return
	end
	D.closeShop()
	if not wait_(t, 1.4) then
		return
	end
	-- ตัดภาพ (จอดำแวบ) ไปหลังร้าน: ผู้เล่นปิดร้านเสร็จ ออกทางหลังร้าน
	fire("fade", true, 0.4)
	if not wait_(t, 0.5) then
		return
	end
	-- มุมหลังร้านฝั่งซ้าย: จุดยืนว่างจริงคนละจุด (เดิมตารางแถวละ 2 คน: คนที่ 3 ขึ้นไปยืนบนยอดกอกล้วย
	-- เพราะยิงหาพื้นโดนกอกล้วยก่อน -> ตัวค้างเดินไม่ได้ ถูกวาร์ปไปหน้ารถ) คนแรกที่ออกเดินยืนใกล้ทางเดินสุด
	local outPs = active()
	local backAt = freeSpotsNear(Vector3.new(P.sideX + 1.5, P.stop.Y, P.backZ + 0.5), #outPs, 1.9, {}, true)
	local lane = Vector3.new(P.sideX, P.stop.Y, P.backZ)
	table.sort(backAt, function(a, b)
		return (Vector3.new(a.X - lane.X, 0, a.Z - lane.Z)).Magnitude < (Vector3.new(b.X - lane.X, 0, b.Z - lane.Z)).Magnitude
	end)
	for i, p in ipairs(outPs) do
		local _, hum = rootOf(p)
		if hum then
			hum:SetAttribute("PoseClip", nil)
		end
		local pos = backAt[i]
		pin(p, nil, CFrame.lookAt(pos, pos - P.shopDir), false)
	end
	-- ฉากจบ 7 / 8 คืนวันพระ: ช่วงพิเศษก่อนพี่ชายมาถึง (จบช่วงแล้วผู้เล่นกลับไปยืนหลังร้านที่เดิม)
	if endingKey == "Ending_WanPhraAlms" or endingKey == "Ending_WanPhraShaman" then
		local okBeat = if endingKey == "Ending_WanPhraAlms" then WP.almsBeat(t, P) else WP.shamanBeat(t, P)
		if not okBeat then
			return v
		end
		WP.unpray()
		for i, p in ipairs(active()) do
			local pos = backAt[i] or backAt[#backAt]
			if pos then
				pin(p, nil, CFrame.lookAt(pos, pos - P.shopDir), false)
			end
		end
		fire("preset", "dawn", 0)
	end
	fire("fade", false, 0.6)
	-- 2) พี่ชายขี่รถกลับมา: กล้องริมถนนหันตามหัวพี่ชาย (คนขับ) ไม่ใช่กลางรถ
	local shot = roadsideShot(P, stopPos, v)
	local broHead = headOf(driverOf(v))
	if broHead then
		shot.target = broHead
		shot.look = Vector3.new(0, -0.3, 0)
	end
	fire("cam", shot)
	if not run(t, function()
		D.driveTo(v, stopPos - P.road * 9, false, 18)
		D.driveTo(v, stopPos, true, 18)
	end) then
		return v
	end
	-- 3) ผู้เล่นเดินออกมาจากหลังร้าน
	local vp = v:GetPivot()
	-- จุดนัดพบ: จุดยืนข้างรถฝั่งร้านแบบเดียวกับตอนลงรถ (เดิม 3.2 จาก pivot + กระจายตามแกนโลก = ยืนจมในเก๋ง/กระบะ / ทับตู้ปั๊ม)
	local walkers = active()
	local slots, rows, rowDist, vMid = standSpots(v, #walkers, P, {})
	local meet = ground(vMid + P.shopDir * rowDist)
	-- เดินมาจากท้ายรถ: คนแรกที่ออกเดินไปจุดที่ไกลสุด (ทางหัวรถ / แถวนอก) คนถัดไปจุดที่ใกล้กว่า = ไม่มีใครเดินผ่านคนที่ยืนรอแล้ว
	local order = {}
	for i = 1, #slots do
		order[i] = i
	end
	table.sort(order, function(a, b)
		local da, db = slots[a]:Dot(P.road), slots[b]:Dot(P.road)
		if math.abs(da - db) > 0.3 then
			return da > db
		end
		return rows[a] > rows[b]
	end)
	-- แถวนอก: เดินเลียบรถมาตามแถวแรกก่อน (เลยหัวแถวแรกไม่ได้: เสาไฟ) แล้วค่อยก้าวออกไปยืน = ไม่เฉียดตู้ปั๊ม
	local lineZ = vMid + P.shopDir * (rowDist - 0.7)
	local headX = -math.huge
	for i, pos in ipairs(slots) do
		if rows[i] == 0 then
			headX = math.max(headX, pos:Dot(P.road))
		end
	end
	local finals, befores = {}, {}
	for k, idx in ipairs(order) do
		local pos = slots[idx]
		finals[k] = Vector3.new(pos.X, meet.Y, pos.Z)
		if rows[idx] > 0 and headX > -math.huge then
			local along = math.min(pos:Dot(P.road), headX)
			local b = lineZ - P.road * lineZ:Dot(P.road) + P.road * along
			befores[k] = Vector3.new(b.X, meet.Y, b.Z)
		end
	end
	fire("cam", { mode = "fixed", pos = Vector3.new(P.sideX - 9, P.stop.Y + 5, P.stop.Z - 4), look = Vector3.new(P.sideX + 2, P.stop.Y + 3, P.stop.Z + 14), fov = 60 })
	-- เดินถึงหน้ารถแล้วหยุดปุ๊บ = ตัดไปช็อตคุยกันเลย (เดิมรอตายตัว 7.5 วิ ยืนนิ่งรอนาน) ไม่เกิน 12 วิ
	local arrived = walkPlayers(walkers, { Vector3.new(P.sideX, meet.Y, P.backZ), Vector3.new(P.sideX, meet.Y, P.stop.Z + 6), meet }, 2.2, { finals = finals, befores = befores })
	local walkT0 = os.clock()
	while not arrived() and os.clock() - walkT0 < 12 do
		if not wait_(t, 0.1) then
			return v
		end
	end
	-- 4) คุยกัน (บทเปลี่ยนตามฉากจบ: Normal / True / Secret)
	for _, p in ipairs(active()) do
		local root = rootOf(p)
		if root then
			pin(p, nil, CFrame.lookAt(root.Position, Vector3.new(vp.Position.X, root.Position.Y, vp.Position.Z)), false)
		end
	end
	fire("cam", { mode = "fixed", pos = talkCamPos(v), look = vp:PointToWorldSpace(Vector3.new(0, 4, 2)), fov = 50 })
	local line1, line2 = "Outro_Brother_1", "Outro_Brother_2"
	local hold1, hold2 = 3.0, 2.6
	if endingKey == "Ending_True" then
		line1, line2 = "Outro_True_1", "Outro_True_2"
		hold1, hold2 = 3.6, 3.6
	elseif endingKey == "Ending_Secret" then
		line1, line2 = "Outro_Secret_1", "Outro_Secret_2"
		hold1, hold2 = 3.4, 3.2
	elseif endingKey == "Ending_WanPhraAlms" then
		line1, line2 = "Outro_WanPhraAlms_1", "Outro_WanPhraAlms_2"
		hold1, hold2 = 3.8, 3.6
	elseif endingKey == "Ending_WanPhraShaman" then
		line1, line2 = "Outro_WanPhraShaman_1", "Outro_WanPhraShaman_2"
		hold1, hold2 = 3.8, 3.6
	elseif endingKey == "Ending_WanPhraDark" then
		line1, line2 = "Outro_WanPhraDark_1", "Outro_WanPhraDark_2"
		hold1, hold2 = 3.0, 4.2
	elseif endingKey == "Ending_Paranoid" then
		-- ฉากจบ 6 (ลูกค้าคนไหนก็ผีหมด!): พี่ชายบ่นเซ็งๆ (เสียงยาวกว่า hold = รอจนพูดจบเอง) แล้วขับออกแบบฉากจบปกติ
		line1, line2 = "Outro_Paranoid_1", "Outro_Paranoid_2"
		hold1, hold2 = 4.2, 4.2
		local drv = driverOf(v)
		if drv then
			local HumanEmotes = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("HumanEmotes")) :: any
			HumanEmotes.Play(drv, "angry", hold1 + hold2 + 1.5)
		end
	end
	if not say(t, line1, BROTHER, headOf(driverOf(v)), hold1) then
		return v
	end
	fire("say", nil)
	if not wait_(t, 1.0) then -- ผู้เล่นไม่มีบทพูด: เว้นจังหวะระหว่างประโยคพี่ชาย
		return v
	end
	if not say(t, line2, BROTHER, headOf(driverOf(v)), hold2) then
		return v
	end
	fire("say", nil)
	-- เหมือนตอนเปิดเกม: พูดจบ เว้นนิดหนึ่งก่อนขึ้นรถ
	if not wait_(t, 0.8) then
		return v
	end
	-- 5) ขึ้นรถ ขี่ออก
	-- ขึ้นรถทีละคน ที่นั่งตามลำดับเดียวกับขามา (ไม่นั่งซ้อนกัน)
	local spots = seatSpots(v, n)
	local boarding = active()
	for i, p in ipairs(boarding) do
		if p.Parent and not skipped[p] then
			pin(p, v, spots[i] or (spots[#spots] or CFrame.new(0, 4, 1.6)) * CFrame.new(0, 0, (i - #spots) * 1.6), true, pillionClip(v))
			if i < #boarding and not wait_(t, 0.3) then
				return v
			end
		end
	end
	-- กล้องหน้าร้านมองรถขี่ออก: เดิมตั้งที่ StopPoint + 9 ทางร้าน = ฝังอยู่ในตู้ปั๊ม -> ยืนระหว่างรถกับตู้ปั๊มแทน (เลือกมุมที่ไม่โดนบัง)
	local stopG = Vector3.new(P.stop.X, P.stop.Y, P.stop.Z)
	local vAim = v:GetPivot().Position + Vector3.new(0, 2, 0)
	local shopFront = clearCamPos({
		stopG + P.shopDir * 5 + P.road * 4 + Vector3.new(0, 4, 0),
		stopG + P.shopDir * 5 - P.road * 6 + Vector3.new(0, 4, 0),
		stopG + P.shopDir * 4.5 - P.road * 2 + Vector3.new(0, 4.5, 0),
	}, vAim, { v })
	fire("cam", { mode = "lookat", pos = shopFront, target = v, look = Vector3.new(0, 2, 0), fov = 55 })
	if endingKey == "Ending_Secret" then
		-- ฉากจบลับ (กะดึกตลอดกาล): ขับออกไปแป๊บเดียว -> ไฟดับพรึ่บ ฟ้ามืดสนิท -> กล้องจับหลังพี่ชาย คอค่อยๆ หมุน 180° มอง -> ตัดดำทันที
		local drv = driverOf(v)
		local broHeadNow = headOf(drv)
		local broLocal = if broHeadNow then v:GetPivot():PointToObjectSpace(broHeadNow.Position) else Vector3.new(0, 4.2, -0.5)
		task.spawn(function()
			pcall(D.driveTo, v, ground(D.exitPoint.Position), false, 15)
		end)
		if not wait_(t, 1.6) then
			return v
		end
		fire("secretBlackout")
		fire("shake", 0.35, 0.5)
		if drv then
			drv:SetAttribute("NoBlink", true)
			drv:SetAttribute("SecretHeadTwist", Workspace:GetServerTimeNow())
		end
		fire("cam", {
			mode = "track",
			target = v,
			offset = broLocal + Vector3.new(0.85, 0.12, 1.75),
			look = broLocal + Vector3.new(0, -0.05, 0),
			fov = 38,
		})
		if not wait_(t, 2.35) then
			return v
		end
		fire("fade", true, 0.15)
		wait_(t, 0.55)
		return v
	elseif endingKey == "Ending_WanPhraAlms" or endingKey == "Ending_WanPhraShaman" or endingKey == "Ending_WanPhraDark" then
		-- ฉากจบคืนวันพระ 7–9: รถขับออกไปแล้วตัดไปช็อตปิดเฉพาะของแต่ละฉากจบ
		task.spawn(function()
			pcall(D.driveTo, v, ground(D.exitPoint.Position), false, 18)
		end)
		if not wait_(t, 2.4) then
			return v
		end
		local fieldC = P.stop - P.shopDir * 26
		if endingKey == "Ending_WanPhraAlms" then
			-- แดดเช้าส่องทุ่งกว้างที่เมื่อคืนเคยมีผียืน ตอนนี้ว่างเปล่า (กล้องเงยช้าๆ หาแสง)
			fire("cam", { mode = "fixed", pos = P.stop + P.shopDir * 2 + Vector3.new(0, 3.2, 0), look = fieldC + Vector3.new(0, 9, 0), fov = 50 })
			if not wait_(t, 3.4) then
				return v
			end
		elseif endingKey == "Ending_WanPhraShaman" then
			-- หลวงตาเดินลับไปไกลสุดถนน (ย้อนแสง)
			local abbot = WP.folder():FindFirstChild("CutsceneMonk")
			if abbot and abbot:IsA("Model") then
				fire("cam", { mode = "lookat", pos = ground(P.stop - P.road * 4 - P.shopDir * 1) + Vector3.new(0, 2.6, 0), target = abbot, look = Vector3.new(0, 3, 0), fov = 30, smooth = 3 })
			end
			if not wait_(t, 3.4) then
				return v
			end
		else
			-- ทุ่งตอนเช้า ไกลสุดขอบทุ่งมีแสงเขียวจางๆ กะพริบครั้งเดียวแล้วดับ
			local glowAt = ground(P.stop + P.road * 18 - P.shopDir * 40) + Vector3.new(0, 0.6, 0)
			local gp = Instance.new("Part")
			gp.Name = "FarGreenGlow"
			gp.Anchored = true
			gp.CanCollide = false
			gp.CanQuery = false
			gp.CanTouch = false
			gp.Shape = Enum.PartType.Ball
			gp.Size = Vector3.new(0.35, 0.35, 0.35)
			gp.Material = Enum.Material.Neon
			gp.Color = Color3.fromRGB(150, 255, 150)
			gp.Transparency = 1
			gp.Position = glowAt
			local pl = Instance.new("PointLight")
			pl.Color = Color3.fromRGB(140, 255, 140)
			pl.Range = 6
			pl.Brightness = 0
			pl.Parent = gp
			gp.Parent = WP.folder()
			fire("cam", { mode = "fixed", pos = P.stop + P.shopDir * 3 + Vector3.new(0, 3.6, 0), look = glowAt, fov = 34 })
			if not wait_(t, 1.6) then
				return v
			end
			local TweenService = game:GetService("TweenService")
			TweenService:Create(gp, TweenInfo.new(0.5), { Transparency = 0.1 }):Play()
			TweenService:Create(pl, TweenInfo.new(0.5), { Brightness = 2 }):Play()
			if not wait_(t, 0.9) then
				return v
			end
			TweenService:Create(gp, TweenInfo.new(0.7), { Transparency = 1 }):Play()
			TweenService:Create(pl, TweenInfo.new(0.7), { Brightness = 0 }):Play()
			if not wait_(t, 1.4) then
				return v
			end
		end
		fire("fade", true, 1.2)
		wait_(t, 1.4)
		return v
	elseif endingKey == "Ending_True" then
		-- ฉากจบแท้ (เจ้าที่คุ้มครอง): รถขับออกไปแล้วตัดไปช็อตศาลพระภูมิ + ธูป 3 ดอกท่ามกลางแสงเช้าอุ่นๆ
		task.spawn(function()
			pcall(D.driveTo, v, ground(D.exitPoint.Position), false, 18)
		end)
		if not wait_(t, 2.6) then
			return v
		end
		local sp = D.spirit
		if sp then
			-- SpiritHouse เป็น Folder (มี SpiritHouseOnStilts + Incense1..3_Neon): หาจุดศาลกับธูปตรงๆ
			local body = sp:FindFirstChild("SpiritHouseOnStilts", true)
			local inc = sp:FindFirstChild("Incense2_Neon", true)
			local aim: Vector3? = nil
			if body and body:IsA("BasePart") then
				aim = if inc and inc:IsA("BasePart")
					then body.Position:Lerp(inc.Position, 0.35) + Vector3.new(0, 0.5, 0)
					else body.Position + Vector3.new(0, 0.8, 0)
			elseif sp:IsA("Model") then
				local scf, ssize = sp:GetBoundingBox()
				aim = scf.Position + Vector3.new(0, ssize.Y * 0.15, 0)
			elseif inc and inc:IsA("BasePart") then
				aim = inc.Position + Vector3.new(0, 0.8, 0)
			end
			if aim then
				local spCam = clearCamPos({
					aim + Vector3.new(5.5, 1.4, -6.5),
					aim + Vector3.new(-5.5, 1.6, -6.5),
					aim + Vector3.new(0, 1.8, -7.5),
					aim + Vector3.new(6.5, 2.0, -3.5),
				}, aim, { v })
				fire("cam", { mode = "fixed", pos = spCam, look = aim, fov = 44 })
				if not wait_(t, 2.8) then
					return v
				end
			end
		end
		fire("fade", true, 1.2)
		wait_(t, 1.4)
		return v
	else
		if not run(t, function()
			task.delay(3.5, function()
				if alive(t) then
					fire("fade", true, 1.2)
				end
			end)
			D.driveTo(v, ground(D.exitPoint.Position), false, 18)
		end) then
			return v
		end
		return v
	end
end

-- ---------------------------------------------------------------- ฉากจบที่ 5 (เสียงเรียกจากพงไพร): คัทซีนเช้าหลังเสือบุกร้าน
-- พี่ชายขี่รถกลับมาถึงปั๊มตอนเช้าแล้วลงเดินมามองร้าน: แผงสังกะสีมีรอยข่วนเปิดค้างครึ่งบาน รองเท้าแตะข้างเดียวตกอยู่
-- ไฟฉายเปิดค้างในกอหญ้า รอยเท้าเสือ+รอยลากยาวเข้าป่า (ไม่มีเลือด/แผล/ศพบนจอ ผู้เล่นหายตัวไปทั้งหมด)
local function buildBeastMorningProps(_P: any): Model
	local model = Instance.new("Model")
	model.Name = "BeastMorningProps"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	model.Parent = Workspace

	local function part(name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material, transp: number?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = mat
		p.Transparency = transp or 0
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.Parent = model
		return p
	end

	-- 1) แผงสังกะสีเปิดค้างครึ่งบาน (เห็นทั้งรอยข่วนใหญ่บนสังกะสีและเคาน์เตอร์ว่างเปล่าข้างล่างชัดเจน)
	local door = D.shutterDoor
	local origDoorPos: Vector3? = nil
	if door and door:IsA("BasePart") then
		origDoorPos = door.Position
		local closedY = tonumber(door:GetAttribute("ClosedY")) or 6.0
		door.Position = Vector3.new(door.Position.X, closedY + 4.4, door.Position.Z)
		local dCF = door.CFrame
		local frontZ = -door.Size.Z / 2 - 0.05
		local lowY = -door.Size.Y / 2 + 1.55
		-- รอยข่วน 3 เส้นเรียวโค้งปลายแหลมแบบรอยกรงเล็บจริง (แบ่งเป็นปล้องโค้ง + ปลาย Wedge แหลม ไม่มีสีแดง)
		local GASH_SPECS = {
			{ x = -1.85, y = 0.08, len = 2.65, tilt = 25, w = 0.10 },
			{ x = -1.18, y = 0.22, len = 3.15, tilt = 22, w = 0.13 },
			{ x = -0.52, y = 0.02, len = 2.55, tilt = 19, w = 0.095 },
		}
		for gi, gs in ipairs(GASH_SPECS) do
			local segs = 5
			local baseCF = dCF * CFrame.new(gs.x, lowY + gs.y, frontZ) * CFrame.Angles(0, 0, math.rad(gs.tilt))
			for si = 1, segs do
				local u = (si - 0.5) / segs - 0.5 -- -0.4..0.4
				local taper = math.sin(((si - 0.5) / segs) * math.pi)
				local curveX = (u * u) * 0.42
				local segH = gs.len / segs * 1.12
				local segW = gs.w * (0.28 + 0.72 * taper)
				local segAng = math.rad(u * 26)
				local sCF = baseCF * CFrame.new(curveX, u * gs.len, 0) * CFrame.Angles(0, 0, segAng)
				local dark = part("ShutterGash" .. gi .. "_" .. si, Vector3.new(segW, segH, 0.04), sCF, Color3.fromRGB(16, 14, 12), Enum.Material.Metal)
				if si == 1 or si == segs then
					dark.Shape = Enum.PartType.Wedge
				end
				-- ขอบเหล็กถลอกบางๆ ด้านข้าง (ไม่เป็นแท่งขาวหนา)
				if si >= 2 and si <= segs - 1 then
					part("ShutterRim" .. gi .. "_" .. si, Vector3.new(0.028, segH * 0.9, 0.02), sCF * CFrame.new(segW * 0.55, 0, -0.012), Color3.fromRGB(132, 125, 115), Enum.Material.Metal, 0.15)
				end
			end
		end
	end
	if origDoorPos then
		model:SetAttribute("OrigDoorPos", origDoorPos)
	end

	local doorPos = if door then door.Position else Vector3.new(0, 6, 8)
	local function groundY(x: number, z: number): number
		return D.groundAt(Vector3.new(x, 0, z))
	end

	-- 2) รองเท้าแตะข้างเดียวทรงโค้งมนสมจริง (ส้นเรียว หน้าเท้ากว้าง + สายหูคีบโค้ง ไม่มีโลโก้แบรนด์จริง) ตกอยู่บนลานลูกรังโล่งๆ
	local sandalXZ = Vector3.new(3.2, 0, -3.2)
	local sandalY = groundY(sandalXZ.X, sandalXZ.Z)
	local sandalCF = CFrame.new(sandalXZ.X, sandalY + 0.05, sandalXZ.Z) * CFrame.Angles(0, math.rad(145), math.rad(4))
	local cream = Color3.fromRGB(224, 218, 200)
	local strapBlue = Color3.fromRGB(46, 86, 138)
	local function ovalPart(name: string, size: Vector3, cf: CFrame, col: Color3, shadow: boolean?): Part
		local p = part(name, size, cf, col, Enum.Material.SmoothPlastic)
		p.CastShadow = shadow == true
		local sm = Instance.new("SpecialMesh")
		sm.MeshType = Enum.MeshType.Sphere
		sm.Parent = p
		return p
	end
	-- พื้นรองเท้าทรงเท้าจริง: หน้าเท้ากว้างโค้ง + ช่วงกลางเว้า + ส้นเท้าแคบโค้ง (ซ้อน 2 ชั้น: ยางครีมด้านล่าง + พื้นฟ้าด้านบน)
	ovalPart("SandalForeBase", Vector3.new(0.56, 0.11, 0.78), sandalCF * CFrame.new(0, 0.02, -0.22), cream, true)
	ovalPart("SandalMidBase", Vector3.new(0.42, 0.10, 0.56), sandalCF * CFrame.new(0, 0.02, 0.12), cream, true)
	ovalPart("SandalHeelBase", Vector3.new(0.45, 0.11, 0.52), sandalCF * CFrame.new(0, 0.02, 0.36), cream, true)
	ovalPart("SandalForeTop", Vector3.new(0.51, 0.04, 0.72), sandalCF * CFrame.new(0, 0.065, -0.22), strapBlue)
	ovalPart("SandalMidTop", Vector3.new(0.38, 0.04, 0.52), sandalCF * CFrame.new(0, 0.065, 0.12), strapBlue)
	ovalPart("SandalHeelTop", Vector3.new(0.41, 0.04, 0.47), sandalCF * CFrame.new(0, 0.065, 0.36), strapBlue)
	-- สายหูคีบตัว Y (Cylinder แกน X คือความยาว: สร้างสายซ้าย-ขวา + แกนคีบนิ้วแนวตั้ง)
	local sL = part("SandalStrapL", Vector3.new(0.46, 0.055, 0.055), sandalCF * CFrame.new(-0.11, 0.14, -0.14) * CFrame.Angles(0, math.rad(68), math.rad(14)), strapBlue, Enum.Material.SmoothPlastic)
	sL.Shape = Enum.PartType.Cylinder
	local sR = part("SandalStrapR", Vector3.new(0.46, 0.055, 0.055), sandalCF * CFrame.new(0.11, 0.14, -0.14) * CFrame.Angles(0, math.rad(-68), math.rad(-14)), strapBlue, Enum.Material.SmoothPlastic)
	sR.Shape = Enum.PartType.Cylinder
	local sPost = part("SandalPost", Vector3.new(0.14, 0.055, 0.055), sandalCF * CFrame.new(0, 0.12, -0.34) * CFrame.Angles(0, 0, math.rad(90)), strapBlue, Enum.Material.SmoothPlastic)
	sPost.Shape = Enum.PartType.Cylinder

	-- 3) ไฟฉายกบของจริง (โคลนจาก StarterPack.FrogFlashlight) เปิดค้างในพงหญ้าจริงริมทุ่งฝั่งตรงข้ามถนน (เอียงข้างให้เห็นหน้ากระจกเรืองแสง + ลำแสงชัด)
	local flashXZ = Vector3.new(-9.5, 0, -23.0)
	local flashY = groundY(flashXZ.X, flashXZ.Z)
	local flashAim = Vector3.new(-16.5, flashY + 0.45, -24.5)
	local flashCF = CFrame.lookAt(Vector3.new(flashXZ.X, flashY + 0.30, flashXZ.Z), flashAim)
	local builtRealFlash = false
	local tplFlash = game:GetService("StarterPack"):FindFirstChild("FrogFlashlight")
	if tplFlash then
		local fc = Instance.new("Model")
		fc.Name = "AbandonedFrogFlashlight"
		local handleRef = tplFlash:FindFirstChild("Handle")
		local baseCF = if handleRef and handleRef:IsA("BasePart") then handleRef.CFrame else CFrame.new()
		for _, d in ipairs(tplFlash:GetDescendants()) do
			if d:IsA("BasePart") and d.Name ~= "Handle" then
				local cl = d:Clone()
				for _, ch in ipairs(cl:GetChildren()) do
					if ch:IsA("JointInstance") or ch:IsA("WeldConstraint") or ch:IsA("Script") or ch:IsA("LocalScript") then
						ch:Destroy()
					end
				end
				local rel = baseCF:ToObjectSpace(d.CFrame)
				cl.Anchored = true
				cl.CanCollide = false
				cl.CanQuery = false
				cl.CanTouch = false
				cl.Size = d.Size * 1.3
				cl.CFrame = flashCF * CFrame.new(rel.Position * 1.3) * (rel - rel.Position)
				if cl.Name == "FlashlightLens" then
					cl.Material = Enum.Material.Neon
					cl.Color = Color3.fromRGB(255, 242, 200)
				end
				cl.Parent = fc
				builtRealFlash = true
			end
		end
		fc.Parent = model
	end
	if not builtRealFlash then
		local fb = part("AbandonedFlashlight", Vector3.new(0.4, 0.4, 1.3), flashCF * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(92, 34, 28), Enum.Material.SmoothPlastic)
		fb.Shape = Enum.PartType.Cylinder
		local fl = part("AbandonedFlashlightLens", Vector3.new(0.46, 0.46, 0.08), flashCF * CFrame.new(0, 0, -0.68) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(255, 242, 200), Enum.Material.Neon)
		fl.Shape = Enum.PartType.Cylinder
	end
	local beamHolder = part("AbandonedFlashlightBeam", Vector3.new(0.1, 0.1, 0.1), flashCF * CFrame.new(0, 0, -0.82), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, 1)
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Front
	spot.Color = Color3.fromRGB(255, 234, 176)
	spot.Brightness = 8.5
	spot.Range = 30
	spot.Angle = 50
	spot.Shadows = false
	spot.Parent = beamHolder
	-- ลำแสงจางๆ จากหน้าไฟฉายส่องทะลุพงหญ้าจริง (เห็นชัดในหมอกเช้าตรู่)
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.zero
	a0.Parent = beamHolder
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, 0, -9.5)
	a1.Parent = beamHolder
	local beam = Instance.new("Beam")
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Width0 = 0.45
	beam.Width1 = 4.2
	beam.FaceCamera = true
	beam.LightEmission = 1
	beam.Color = ColorSequence.new(Color3.fromRGB(255, 236, 185))
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(0.55, 0.78),
		NumberSequenceKeypoint.new(1, 1),
	})
	beam.Parent = beamHolder

	-- 4) รอยเท้าเสือขนาดใหญ่ + รอยดินครูดลากยาวจากหน้าร้านผ่านรองเท้าข้ามถนนเข้าพงหญ้าข้างไฟฉายหายไปในป่า (ไม่มีเลือด)
	local groundParams = RaycastParams.new()
	groundParams.FilterType = Enum.RaycastFilterType.Include
	groundParams.FilterDescendantsInstances = { Workspace.Terrain }
	local function addPawPrint(x: number, z: number, yaw: number, rightFoot: boolean)
		local hit = Workspace:Raycast(Vector3.new(x, 40, z), Vector3.new(0, -80, 0), groundParams)
		local y = if hit then hit.Position.Y else groundY(x, z)
		local n = if hit and hit.Normal.Y > 0.65 then hit.Normal else Vector3.yAxis
		local fwd = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
		local fProj = fwd - n * fwd:Dot(n)
		fProj = if fProj.Magnitude > 1e-3 then fProj.Unit else fwd
		local right = fProj:Cross(n).Unit
		local base = CFrame.fromMatrix(Vector3.new(x, y + 0.03, z), right, n, -fProj)
		local col = Color3.fromRGB(28, 22, 16)
		local function pad(dx: number, dz: number, rx: number, rz: number, rotDeg: number)
			local p = part("TrailPad", Vector3.new(rx * 2, 0.045, rz * 2), base * CFrame.new(dx, 0, dz) * CFrame.Angles(0, math.rad(rotDeg), 0), col, Enum.Material.Mud, 0.1)
			local sm = Instance.new("SpecialMesh")
			sm.MeshType = Enum.MeshType.Sphere
			sm.Parent = p
		end
		pad(0, 0.25, 0.40, 0.33, 0)
		local s = if rightFoot then 1 else -1
		pad(-0.40 * s, -0.20, 0.14, 0.19, 16 * s)
		pad(-0.14 * s, -0.39, 0.15, 0.21, 5 * s)
		pad(0.15 * s, -0.39, 0.15, 0.21, -5 * s)
		pad(0.41 * s, -0.19, 0.14, 0.19, -16 * s)
	end

	local trailStart = Vector2.new(3.6, 1.2)
	local trailMid = Vector2.new(-4.5, -15.5)
	local trailEnd = Vector2.new(-20.0, -38.0)
	local STEPS = 24
	for i = 0, STEPS do
		local u = i / STEPS
		local a = trailStart:Lerp(trailMid, u)
		local b = trailMid:Lerp(trailEnd, u)
		local q = a:Lerp(b, u)
		local u2 = math.min(1, u + 0.035)
		local q2 = trailStart:Lerp(trailMid, u2):Lerp(trailMid:Lerp(trailEnd, u2), u2)
		local dir = q2 - q
		local yaw = if dir.Magnitude > 1e-3 then math.atan2(-dir.X, -dir.Y) else 0
		local sideSign = if i % 2 == 0 then 1 else -1
		local side = Vector2.new(-math.cos(yaw), math.sin(yaw)) * (0.68 * sideSign)
		addPawPrint(q.X + side.X, q.Y + side.Y, yaw, sideSign > 0)
		-- รอยดินครูดจางๆ ตรงกลางแนวรอยเท้า
		if i % 2 == 0 then
			local dy = groundY(q.X, q.Y)
			local dragP = part("TrailDragMark", Vector3.new(0.7, 0.03, 1.6), CFrame.new(q.X, dy + 0.02, q.Y) * CFrame.Angles(0, yaw, 0), Color3.fromRGB(38, 31, 23), Enum.Material.Mud, 0.42)
			local sm = Instance.new("SpecialMesh")
			sm.MeshType = Enum.MeshType.Sphere
			sm.Parent = dragP
		end
	end

	model:SetAttribute("SandalPos", Vector3.new(sandalXZ.X, sandalY + 0.12, sandalXZ.Z))
	model:SetAttribute("FlashPos", Vector3.new(flashXZ.X, flashY + 0.30, flashXZ.Z))
	model:SetAttribute("TrailMid", Vector3.new(trailMid.X, groundY(trailMid.X, trailMid.Y) + 0.15, trailMid.Y))
	model:SetAttribute("TrailEnd", Vector3.new(trailEnd.X, groundY(trailEnd.X, trailEnd.Y) + 0.8, trailEnd.Y))
	return model
end

local function beastMorningBody(t: number): (Model?, Model?, Model?)
	local P = points()
	local propsModel = buildBeastMorningProps(P)

	-- ซ่อนผู้เล่นไว้ใกล้ร้านใต้พื้น (ไม่ให้หลุดระยะ stream และไม่มีร่าง/ศพในคัทซีนเช้า)
	for _, p in ipairs(active()) do
		pin(p, nil, CFrame.new(0, -24, 8), false)
	end

	-- รถพี่ชาย + ร่างพี่ชายตอนเดิน (สร้างล่วงหน้าและ preload ให้ครบทุกเครื่องก่อนเปิดภาพ)
	local startPos = ground(D.spawnPoint.Position)
	local stopPos = ground(P.stop + P.shopDir * 0.5)
	local v = buildVehicle(1, CFrame.lookAt(startPos, startPos + P.road))
	if not v then
		return nil, nil, propsModel
	end
	local bro = walkerAt(CFrame.new(stopPos - Vector3.new(0, 120, 0)))
	local doorPos = if D.shutterDoor then D.shutterDoor.Position else Vector3.new(0, 6, 8)
	preloadScene(t, { v, bro, propsModel }, { startPos, stopPos, doorPos })

	fire("start", "beast", "Ending_Beast")

	-- ช็อต 1: พี่ชายขี่รถกลับมาถึงปั๊มในแสงเช้าตรู่หมอกลง จอดรถแล้วลงเดินไปมองร้านที่เงียบสนิท
	local shot = roadsideShot(P, stopPos, v)
	shot.smooth = 6
	shot.target = v
	shot.look = Vector3.new(0, 2.4, 0)
	shot.fallbackLook = stopPos + Vector3.new(0, 2.4, 0)
	fire("cam", shot)
	if not run(t, function()
		D.driveTo(v, stopPos - P.road * 9, false, 16)
		D.driveTo(v, stopPos, true, 16)
	end) then
		return v, bro, propsModel
	end
	-- พี่ชายลงจากรถ เดินเข้ามาหน้าร้านช้าๆ หยุดนิ่งมองแผงที่ถูกข่วนเปิดค้าง
	local drv = driverOf(v)
	if drv then
		for _, d in ipairs(drv:GetDescendants()) do
			if d:IsA("BasePart") or d:IsA("Decal") then
				d.Transparency = 1
			end
		end
	end
	local broStart = ground(stopPos + P.shopDir * 2.2 - P.road * 1.2)
	local broEnd = ground(stopPos + P.shopDir * 5.2 - P.road * 0.6)
	local faceShop = CFrame.lookAt(broStart, Vector3.new(doorPos.X, broStart.Y, doorPos.Z))
	bro:PivotTo(faceShop)
	HumanNPC.SetMoving(bro, true)
	local wt0 = os.clock()
	while os.clock() - wt0 < 1.7 do
		if not alive(t) then
			return v, bro, propsModel
		end
		local k = math.min(1, (os.clock() - wt0) / 1.7)
		local bp = broStart:Lerp(broEnd, k)
		bro:PivotTo(CFrame.lookAt(Vector3.new(bp.X, ground(bp).Y, bp.Z), Vector3.new(doorPos.X, ground(bp).Y, doorPos.Z)))
		RunService.Heartbeat:Wait()
	end
	HumanNPC.SetMoving(bro, false)
	if not wait_(t, 1.1) then
		return v, bro, propsModel
	end

	-- ช็อต 2: แผงสังกะสีที่มีรอยข่วนเปิดค้างครึ่งบาน ข้างในร้านว่างเปล่า
	local shutterCamPos = ground(Vector3.new(doorPos.X + 4.4, 0, doorPos.Z - 11.4)) + Vector3.new(0, 3.6, 0)
	fire("cam", {
		mode = "fixed",
		pos = shutterCamPos,
		look = Vector3.new(doorPos.X - 0.8, 5.8, doorPos.Z + 0.5),
		fov = 44,
	})
	if not wait_(t, 2.8) then
		return v, bro, propsModel
	end

	-- ช็อต 3: รองเท้าแตะข้างเดียวตกอยู่บนลูกรังโล่งๆ ข้างรอยเท้าเสือ (หลบเสาขวาและตู้ปั๊มซ้าย)
	local sandalPos = propsModel:GetAttribute("SandalPos") :: Vector3
	local flashPos = propsModel:GetAttribute("FlashPos") :: Vector3
	local cam3XZ = sandalPos + Vector3.new(0.7, 0, 2.9)
	fire("cam", {
		mode = "fixed",
		pos = ground(cam3XZ) + Vector3.new(0, 2.0, 0),
		look = sandalPos + Vector3.new(-0.2, 0.05, -0.5),
		fov = 40,
	})
	if not wait_(t, 2.8) then
		return v, bro, propsModel
	end

	-- ช็อต 4: ไฟฉายเปิดค้างในพงหญ้าจริงริมทุ่ง เห็นหน้ากระจกเรืองแสงและลำแสงส่องทะลุหญ้า
	local cam4XZ = flashPos + Vector3.new(2.2, 0, 3.6)
	fire("cam", {
		mode = "fixed",
		pos = ground(cam4XZ) + Vector3.new(0, 2.0, 0),
		look = flashPos + Vector3.new(-1.5, 0.15, -0.6),
		fov = 42,
	})
	if not wait_(t, 2.8) then
		return v, bro, propsModel
	end

	-- ช็อต 5: รอยเท้าเสือขนาดใหญ่และรอยครูดลากยาวข้ามถนนผ่านไฟฉายหายเข้าไปในป่า
	local trailMid = propsModel:GetAttribute("TrailMid") :: Vector3
	local trailEnd = propsModel:GetAttribute("TrailEnd") :: Vector3
	local cam5XZ = Vector3.new(-3.2, 0, -12.5)
	fire("cam", {
		mode = "fixed",
		pos = ground(cam5XZ) + Vector3.new(0, 4.4, 0),
		look = trailMid:Lerp(trailEnd, 0.58) + Vector3.new(0, 0.25, 0),
		fov = 48,
	})
	if not wait_(t, 3.2) then
		return v, bro, propsModel
	end

	fire("fade", true, 1.2)
	wait_(t, 1.4)
	return v, bro, propsModel
end

-- คัทซีนเช้าของฉากจบที่ 5: บล็อกจนจบหรือข้ามครบ แล้วส่งต่อไปการ์ดฉากจบ + จอตาย (ไม่ปล่อยผู้เล่นกลับมาเดินในร้าน)
function Cutscene.BeastMorning()
	local t = begin("beast")
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			participants[p] = true
		end
	end
	if next(participants) == nil then
		setRunning(nil)
		return
	end
	local ok, v, bro, propsModel = pcall(beastMorningBody, t)
	if not ok then
		warn("[Cutscene] BeastMorning error:", v)
	end
	-- คืนตำแหน่งแผงสังกะสีกลับค่าเดิมก่อนลบพร็อพ
	if typeof(propsModel) == "Instance" and propsModel.Parent then
		local origPos = propsModel:GetAttribute("OrigDoorPos")
		if typeof(origPos) == "Vector3" and D.shutterDoor and D.shutterDoor:IsA("BasePart") then
			D.shutterDoor.Position = origPos
		end
		propsModel:Destroy()
	end
	if typeof(v) == "Instance" and v.Parent then
		v:Destroy()
	end
	if typeof(bro) == "Instance" and bro.Parent then
		bro:Destroy()
	end
	for _, d in ipairs(Workspace:GetChildren()) do
		if d.Name == "BrotherVehicle" or d.Name == "BrotherWalker" or d.Name == "BeastMorningProps" then
			d:Destroy()
		end
	end
	-- จบคัทซีนโดยไม่ปล่อยผู้เล่นเดิน (DeathScreen รับช่วงต่อทันที)
	for _, p in ipairs(active()) do
		send(p, "end", "beast")
	end
	table.clear(follow)
	table.clear(participants)
	setRunning(nil)
	clearFakes()
	token += 1
end

-- ---------------------------------------------------------------- ฉากจบ 10 (ถูกพาไปในงานบุญ): คืนวันพระธูปดับหมด
-- ไฟฉายของผู้เล่นวางเปิดค้างบนเคาน์เตอร์ (ไม่มีใครอยู่) -> ช็อตใกล้ไฟฉาย -> จอดำ เสียงสวด ใบรายนามกรวดน้ำ ชื่อสุดท้ายเป็นชื่อผู้เล่น
function WP.counterFlashlight(): (Vector3?, Vector3?)
	local counter = D.shack:FindFirstChild("CounterTable", true)
	if not (counter and counter:IsA("BasePart")) then
		return nil, nil
	end
	local cf, sz = counter.CFrame, counter.Size
	local ext = (cf.RightVector * sz.X):Abs() + (cf.UpVector * sz.Y):Abs() + (cf.LookVector * sz.Z):Abs()
	local topY = counter.Position.Y + ext.Y / 2
	local base = Vector3.new(counter.Position.X + ext.X * 0.18, topY + 0.24, counter.Position.Z - ext.Z * 0.1)
	local aim = base + Vector3.new(-0.55, -0.02, -1.0)
	local flashCF = CFrame.lookAt(base, aim)
	local model = Instance.new("Model")
	model.Name = "CounterFlashlight"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local tplFlash = game:GetService("StarterPack"):FindFirstChild("FrogFlashlight")
	local built = false
	if tplFlash then
		local handleRef = tplFlash:FindFirstChild("Handle")
		local baseCF = if handleRef and handleRef:IsA("BasePart") then handleRef.CFrame else CFrame.new()
		for _, d in ipairs(tplFlash:GetDescendants()) do
			if d:IsA("BasePart") and d.Name ~= "Handle" then
				local cl = d:Clone()
				for _, ch in ipairs(cl:GetChildren()) do
					if ch:IsA("JointInstance") or ch:IsA("WeldConstraint") or ch:IsA("BaseScript") then
						ch:Destroy()
					end
				end
				local rel = baseCF:ToObjectSpace(d.CFrame)
				cl.Anchored = true
				cl.CanCollide = false
				cl.CanQuery = false
				cl.CanTouch = false
				cl.CFrame = flashCF * CFrame.new(rel.Position) * (rel - rel.Position)
				if cl.Name == "FlashlightLens" then
					cl.Material = Enum.Material.Neon
					cl.Color = Color3.fromRGB(255, 242, 200)
				end
				cl.Parent = model
				built = true
			end
		end
	end
	if not built then
		local fb = Instance.new("Part")
		fb.Name = "Body"
		fb.Shape = Enum.PartType.Cylinder
		fb.Size = Vector3.new(1.0, 0.32, 0.32)
		fb.CFrame = flashCF * CFrame.Angles(0, math.rad(90), 0)
		fb.Color = Color3.fromRGB(92, 34, 28)
		fb.Anchored = true
		fb.CanCollide = false
		fb.Parent = model
	end
	local holder = Instance.new("Part")
	holder.Name = "Beam"
	holder.Size = Vector3.new(0.1, 0.1, 0.1)
	holder.Transparency = 1
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CFrame = flashCF * CFrame.new(0, 0, -0.6)
	holder.Parent = model
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Front
	spot.Color = Color3.fromRGB(255, 234, 176)
	spot.Brightness = 7
	spot.Range = 26
	spot.Angle = 45
	spot.Parent = holder
	local a0 = Instance.new("Attachment")
	a0.Parent = holder
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, 0, -8)
	a1.Parent = holder
	local beam = Instance.new("Beam")
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Width0 = 0.35
	beam.Width1 = 3.6
	beam.FaceCamera = true
	beam.LightEmission = 1
	beam.Color = ColorSequence.new(Color3.fromRGB(255, 236, 185))
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5),
		NumberSequenceKeypoint.new(0.55, 0.8),
		NumberSequenceKeypoint.new(1, 1),
	})
	beam.Parent = holder
	model.Parent = WP.folder()
	return base, aim
end

-- รายนามผู้ล่วงลับในใบกรวดน้ำ (ชื่อสมมติ) + ชื่อผู้เล่นทุกคนต่อท้าย
WP.MERIT_NAMES = { "นายบุญมี ศรีสุข", "นางทองใบ แก้วมณี", "นายสมพงษ์ ใจกล้า", "ด.ช.ต้น บุญเรือง", "นางคำปุน ทองดี", "นายเฉลิม ไชยวงศ์", "นางบัวผัน สายสุด" }

function WP.takenBody(t: number): Model?
	local P = points()
	for _, p in ipairs(active()) do
		pin(p, nil, CFrame.new(0, -24, 8), false)
	end
	D.showShutterOpen()
	local flashPos = WP.counterFlashlight()
	local startPos = ground(D.spawnPoint.Position)
	local stopPos = ground(P.stop + P.shopDir * 0.5)
	local v = buildVehicle(1, CFrame.lookAt(startPos, startPos + P.road))
	if not v then
		return nil
	end
	local bro = walkerAt(CFrame.new(stopPos - Vector3.new(0, 120, 0)))
	bro.Parent = WP.folder()
	preloadScene(t, { v, bro, WP.folder() }, { startPos, stopPos, flashPos or P.stop })
	fire("start", "taken", "Ending_WanPhraTaken")
	-- ช็อต 1: พี่ชายขี่รถมาถึงปั๊มในเช้าหม่น
	local shot = roadsideShot(P, stopPos, v)
	shot.smooth = 6
	shot.target = v
	shot.look = Vector3.new(0, 2.4, 0)
	fire("cam", shot)
	if not run(t, function()
		D.driveTo(v, stopPos - P.road * 9, false, 16)
		D.driveTo(v, stopPos, true, 16)
	end) then
		return v
	end
	-- พี่ชายลงรถ เดินเข้ามาหน้าร้านช้าๆ
	local drv = driverOf(v)
	if drv then
		for _, d in ipairs(drv:GetDescendants()) do
			if d:IsA("BasePart") or d:IsA("Decal") then
				d.Transparency = 1
			end
		end
	end
	local broStart = ground(stopPos + P.shopDir * 2.2 - P.road * 1.2)
	local broEnd = ground(stopPos + P.shopDir * 5.4 - P.road * 0.4)
	bro:PivotTo(CFrame.lookAt(broStart, broEnd))
	-- ช็อต 2: หลังพี่ชาย มองเข้าไปในร้านที่ว่างเปล่า เห็นแสงไฟฉายบนเคาน์เตอร์
	local inside = flashPos or (P.ropeStand + Vector3.new(0, 3, 0))
	fire("cam", { mode = "fixed", pos = broStart - P.shopDir * 3.2 + P.road * 1.4 + Vector3.new(0, 4.6, 0), look = inside, fov = 50 })
	local arrived = WP.walk(t, bro, broStart, broEnd, 2.4)
	local t0 = os.clock()
	while not arrived() and os.clock() - t0 < 8 do
		if not wait_(t, 0.1) then
			return v
		end
	end
	if not say(t, "Outro_Taken_1", BROTHER, headOf(bro), 3.2) then
		return v
	end
	fire("say", nil)
	-- ช็อต 3: ใกล้ไฟฉายที่เปิดค้างบนเคาน์เตอร์ (ไม่มีใครอยู่แล้ว)
	if flashPos then
		fire("cam", { mode = "fixed", pos = flashPos + Vector3.new(1.6, 0.7, -1.4), look = flashPos + Vector3.new(0, 0.05, 0), fov = 36, push = 0.12, pushMax = 0.8 })
		if not wait_(t, 3.0) then
			return v
		end
	end
	if not say(t, "Outro_Taken_2", BROTHER, headOf(bro), 3.0) then
		return v
	end
	fire("say", nil)
	-- จอดำ เสียงสวด ใบรายนามกรวดน้ำวันพระ ชื่อสุดท้ายคือผู้เล่น
	fire("fade", true, 1.4)
	if not wait_(t, 1.6) then
		return v
	end
	local names = table.clone(WP.MERIT_NAMES)
	local mine = {}
	for _, p in ipairs(active()) do
		if not isFake(p) then
			table.insert(mine, p.DisplayName)
		end
	end
	fire("meritList", names, mine)
	wait_(t, 10.5)
	return v
end

function Cutscene.TakenMorning()
	local t = begin("taken")
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			participants[p] = true
		end
	end
	if next(participants) == nil then
		setRunning(nil)
		return
	end
	local ok, v = pcall(WP.takenBody, t)
	if not ok then
		warn("[Cutscene] TakenMorning error:", v)
	end
	if typeof(v) == "Instance" and v.Parent then
		v:Destroy()
	end
	WP.clear()
	for _, d in ipairs(Workspace:GetChildren()) do
		if d.Name == "BrotherVehicle" or d.Name == "BrotherWalker" then
			d:Destroy()
		end
	end
	-- จบคัทซีนโดยไม่ปล่อยผู้เล่นเดิน (DeathScreen รับช่วงต่อทันที เหมือนฉากจบ 5)
	for _, p in ipairs(active()) do
		send(p, "end", "taken")
	end
	table.clear(follow)
	table.clear(participants)
	setRunning(nil)
	clearFakes()
	token += 1
end

-- คัทซีนจบคืน (ชนะ): บล็อกจนจบหรือข้ามครบ แล้วผู้เล่นกลับมายืนในร้าน (ร้านปิด) — หน้าสรุปผลขึ้นฝั่ง Client
function Cutscene.Outro(summary: { [string]: any })
	local endingKey = tostring(summary.ending or "Ending_Normal")
	local t = begin("outro")
	for p in pairs(participants) do
		send(p, "summary", summary)
	end
	-- คนที่ยังโหลดไม่เสร็จก็ได้หน้าสรุป
	for _, p in ipairs(Players:GetPlayers()) do
		if not participants[p] then
			remote:FireClient(p, "summary", summary)
			remote:FireClient(p, "end", "outro")
		end
	end
	if next(participants) == nil then
		setRunning(nil)
		return
	end
	local ok, v = pcall(outroBody, t, endingKey)
	if not ok then
		warn("[Cutscene] Outro error:", v)
	end
	WP.clear()
	if typeof(v) == "Instance" and v.Parent then
		v:Destroy()
	end
	for _, d in ipairs(Workspace:GetChildren()) do
		if d.Name == "BrotherVehicle" or d.Name == "BrotherWalker" then
			d:Destroy()
		end
	end
	finish("outro", true)
	clearFakes()
	token += 1
end

function Cutscene.Running(): string?
	return running
end

-- นับโหวตข้าม: ผู้เล่นจริงที่ยังดูคัทซีนอยู่ (หุ่นทดสอบใน Studio นับว่าโหวตแล้ว) ครบ = ข้ามพร้อมกันทุกคน
checkSkipVotes = function()
	if not running then
		return
	end
	local viewers: { Player } = {}
	for p in pairs(participants) do
		if not isFake(p) and p.Parent and not skipped[p] then
			table.insert(viewers, p)
		end
	end
	if #viewers == 0 then
		return
	end
	local votes = 0
	for _, p in ipairs(viewers) do
		if skipVotes[p] then
			votes += 1
		end
	end
	for _, p in ipairs(viewers) do
		remote:FireClient(p, "skipvote", votes, #viewers)
	end
	if votes < #viewers then
		return
	end
	local kind = running
	for _, p in ipairs(viewers) do
		skipped[p] = true
		remote:FireClient(p, "end", kind)
		-- ฉากจบที่ 5 (beast): ไม่ปล่อยผู้เล่นกลับเข้าในร้าน ให้ DeathScreen รับช่วงต่อเลย
		if kind ~= "beast" then
			release(p, nextShopSpot())
		end
	end
	-- หุ่นทดสอบ: ข้ามไปด้วย (ไม่มีใครดูต่อแล้ว)
	for _, f in ipairs(fakes) do
		if participants[f] and not skipped[f] then
			skipped[f] = true
		end
	end
	print("⏭️ ทุกคนโหวตครบ: ข้ามคัทซีน " .. tostring(kind))
end

function Cutscene.Init(deps: { [string]: any })
	D = deps
	remote = deps.remote("Cutscene")
	remote.OnServerEvent:Connect(function(p: Player, action: any, arg: any)
		if action == "preloaded" then
			if type(arg) == "number" then
				preloaded[p] = arg
			end
		elseif action == "ready" then
			ready[p] = true
			-- ไม่มีคัทซีนรอให้ดู (เข้ามากลางคืน / คัทซีนเล่นไปแล้ว): บอกให้ Client เอาจอดำออก
			if not introWaiting then
				remote:FireClient(p, "nocutscene")
			end
		elseif action == "skip" and running and participants[p] and not skipped[p] and not skipVotes[p] then
			skipVotes[p] = true
			print("⏭️ [" .. p.Name .. "] โหวตข้ามคัทซีน " .. tostring(running))
			checkSkipVotes()
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		ready[p] = nil
		preloaded[p] = nil
		participants[p] = nil
		skipped[p] = nil
		follow[p] = nil
		skipVotes[p] = nil
		-- คนที่ยังไม่โหวตออกไป: ที่เหลืออาจโหวตครบแล้ว
		task.defer(checkSkipVotes)
	end)
	-- ตายแล้วเกิดใหม่ระหว่างคัทซีน: ตัวใหม่ไม่ต้องยึด
	Players.PlayerAdded:Connect(function(p)
		p.CharacterAdded:Connect(function()
			follow[p] = nil
		end)
	end)
end

return Cutscene
