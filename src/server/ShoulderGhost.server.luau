--!strict
-- ShoulderGhost.server.luau
-- ผีขี่คอ / ผีอำเพื่อน (Co-op เฉพาะห้อง 2–6 คน):
--   - แอบกระโดดขี่คอผู้เล่น 1 คนในห้อง ทำให้เดินช้าลง (คูณ RobuxShop.SHOULDER_SLOW = 0.58; โทษมีแค่นี้ ไม่ล้ม ไม่จอมืด ไม่ตัวแข็ง)
--   - คนที่โดน: ก้มมองเห็นขาผีเด็กห้อยพาดบ่า (client/ShoulderGhostFX) · สวดไล่เองไม่ได้ · ไม่มีข้อความบอกบนจอ (CONFIG.ShowNotices)
--   - เพื่อน: มองปกติไม่เห็น ต้องกด [G] เปิดตาทิพย์ถึงจะเห็นผีเด็กเกาะคอเพื่อนอยู่
--   - วิธีแก้: เพื่อนเข้ามาใกล้ (<= 12 studs) แล้วกด [G] พนมมือสวดไล่สะสมครบ 3 วิ ผีจะหลุดหนีไป + ปลดสมุด Scenery_ShoulderGhost
--     (หรือรอ 30 วิ ผีจะหายไปเอง)
--   - ทดสอบใน Studio (1 คนก็ได้): game.ServerStorage.ShoulderGhostTest:Fire(player?)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RobuxShop = require(Shared:WaitForChild("RobuxShop")) :: any
local AnomalyBook = require(script.Parent:WaitForChild("AnomalyBook")) :: any

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local Notice = remotes:WaitForChild("Notice") :: RemoteEvent

local FXRemote: RemoteEvent = (remotes:FindFirstChild("ShoulderGhostFX") or Instance.new("RemoteEvent")) :: any
FXRemote.Name = "ShoulderGhostFX"
FXRemote.Parent = remotes

local TestEvent: BindableEvent = (ServerStorage:FindFirstChild("ShoulderGhostTest") or Instance.new("BindableEvent")) :: any
TestEvent.Name = "ShoulderGhostTest"
TestEvent.Parent = ServerStorage

local CONFIG = {
	MinPlayers = 2, -- เฉพาะห้อง 2–6 คน
	Duration = 30, -- หายไปเองเมื่อครบ 30 วิ (ถ้าไม่มีใครมาสวดช่วย)
	ExorciseTime = 3.0, -- เพื่อนสวด [G] ใกล้ๆ สะสมครบ 3 วิ ผีหลุดทันที
	ExorciseRange = 12, -- ระยะที่เพื่อนสวดช่วยได้ (studs)
	ExorciseDecay = 0.35, -- ถ้าหยุดสวดกลางคัน แถบค่อยๆ ลดช้าๆ (ไม่รีเซ็ตทันที)
	FirstWait = { 90, 145 }, -- รอหลังเปิดร้านเท่านี้ก่อนมีสิทธิ์เกิดครั้งแรก
	CooldownNormal = { 145, 215 }, -- คูลดาวน์คืนปกติ
	CooldownWanPhra = { 110, 170 }, -- คูลดาวน์คืนวันพระ
	MaxNormal = 3,
	MaxWanPhra = 4,
	ShackCenter = Vector3.new(6, 0, 15),
	OutsideRadius = 16,
	SelfPrayNoticeGap = 6,
	ShowNotices = false, -- ข้อความบอกบนจอ (เกาะแล้ว / สวดเองไม่ได้ / ไล่สำเร็จ / ช่วยเพื่อน / หลุดไปเอง) ผู้ใช้ 2026-12-18 สั่งตัดออก
}

local activeVictim: Player? = nil
local nightCount = 0
local nextSpawnAt = 0

local function notice(p: Player, key: string, seconds: number)
	if CONFIG.ShowNotices then
		Notice:FireClient(p, key, seconds)
	end
end

local function randRange(r: { number }): number
	return r[1] + math.random() * (r[2] - r[1])
end

local function isWanPhra(): boolean
	return ReplicatedStorage:GetAttribute("NightMode") == "nightmare"
end

local function inNightCast(): boolean
	local cast = ReplicatedStorage:GetAttribute("NightCast")
	return type(cast) ~= "string" or string.find("," .. cast .. ",", ",ShoulderGhost,", 1, true) ~= nil
end

local function isNightActive(): boolean
	return remotes:GetAttribute("ShopOpen") == true
		and remotes:GetAttribute("GameOver") ~= true
		and ReplicatedStorage:GetAttribute("CutsceneRunning") ~= true
		and remotes:GetAttribute("BigEvent") == nil
		and remotes:GetAttribute("BigOmen") == nil
		and (isWanPhra() or (ReplicatedStorage:GetAttribute("PhiPhongActive") ~= true and ReplicatedStorage:GetAttribute("PowerOutPattern") ~= "PhiPhong"))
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

local function isEligible(p: Player): boolean
	local hum = humOf(p)
	local root = rootOf(p)
	if not (hum and root) then
		return false
	end
	return hum.Health > 0 and not root.Anchored and not hum.Sit and hum.WalkSpeed > 0 and p:GetAttribute("ShoulderGhost") ~= true
end

local function applyWalkSpeed(p: Player)
	local hum = humOf(p)
	local root = rootOf(p)
	if hum and root and hum.Health > 0 and not root.Anchored and p:GetAttribute("MoveLocked") ~= true then
		hum.WalkSpeed = RobuxShop.WalkSpeed(p)
	end
end

local function pickVictim(): Player?
	local candidates: { { player: Player, weight: number } } = {}
	local allPlayers = Players:GetPlayers()
	local totalW = 0
	for _, p in ipairs(allPlayers) do
		if isEligible(p) then
			local root = rootOf(p) :: BasePart
			local pos = root.Position
			local dx, dz = pos.X - CONFIG.ShackCenter.X, pos.Z - CONFIG.ShackCenter.Z
			local outside = (dx * dx + dz * dz) > (CONFIG.OutsideRadius * CONFIG.OutsideRadius)
			local minOther = math.huge
			for _, other in ipairs(allPlayers) do
				if other ~= p then
					local oroot = rootOf(other)
					if oroot then
						local d = (oroot.Position - pos).Magnitude
						if d < minOther then
							minOther = d
						end
					end
				end
			end
			-- เน้นสุ่มคนที่เดินอยู่นอกร้านหรืออยู่ห่างเพื่อนก่อน (ได้ฟีลเดินไปหลังร้านคนเดียวแล้วโดนเกาะกลับมา)
			local w = if outside or minOther > 12 then 3 else 1
			table.insert(candidates, { player = p, weight = w })
			totalW += w
		end
	end
	if totalW <= 0 then
		return nil
	end
	local roll = math.random() * totalW
	local acc = 0
	for _, c in ipairs(candidates) do
		acc += c.weight
		if roll <= acc then
			return c.player
		end
	end
	return candidates[#candidates].player
end

-- สถิติประจำคืนให้ CoreLoop เลือกฉากจบคืนวันพระ (ServerStorage attribute "NS_*" · CoreLoop ล้างเป็น 0 ตอนเปิดร้าน)
local function bumpNightStat(key: string)
	ServerStorage:SetAttribute(key, (tonumber(ServerStorage:GetAttribute(key)) or 0) + 1)
end

local function releaseVictim(victim: Player, reason: string, skipStats: boolean?)
	-- สถิติฉากจบคืนวันพระ: เพื่อนสวดไล่สำเร็จ = NS_Handled · ปล่อยให้ขี่จนหมดเวลา = NS_Failed (ไม่นับตอนแอดมินทดสอบ F2)
	if not skipStats then
		if reason == "exorcised" then
			bumpNightStat("NS_Handled")
		elseif reason == "timeout" then
			bumpNightStat("NS_Failed")
		end
	end
	if activeVictim == victim then
		activeVictim = nil
	end
	-- ยิง FXRemote ก่อนล้าง attribute เพื่อให้ Client เล่นแอนิเมชันผีลอยหนี 0.45 วิได้ทันก่อน clearFriend(false)
	FXRemote:FireAllClients(reason, victim.UserId)
	if victim.Parent then
		victim:SetAttribute("ShoulderGhost", false)
		victim:SetAttribute("ShoulderGhostProgress", nil)
		applyWalkSpeed(victim)
	end
end

local function runHaunt(victim: Player, ignoreGuards: boolean?)
	if activeVictim ~= nil then
		return
	end
	activeVictim = victim
	victim:SetAttribute("ShoulderGhost", true)
	victim:SetAttribute("ShoulderGhostProgress", 0)
	applyWalkSpeed(victim)
	notice(victim, "ShoulderGhostAttached", 6)
	FXRemote:FireAllClients("attach", victim.UserId)
	print("👻 [ShoulderGhost] ผีขี่คอเกาะ " .. victim.Name .. " (" .. CONFIG.Duration .. " วิ)")

	local expiresAt = os.clock() + CONFIG.Duration
	local progress = 0
	local lastSent = 0
	local lastSelfWarn = 0
	local helpedBy: { [Player]: boolean } = {}
	local step = 0.1

	while activeVictim == victim do
		task.wait(step)
		local now = os.clock()
		local hum = humOf(victim)
		local root = rootOf(victim)
		if not (victim.Parent and hum and root and hum.Health > 0 and not root.Anchored) then
			releaseVictim(victim, "cancel", ignoreGuards)
			return
		end
		if not ignoreGuards and not isNightActive() then
			releaseVictim(victim, "cancel", ignoreGuards)
			return
		end

		-- คนโดนกด [G] เอง: ยังเปิดตาทิพย์ส่องลูกค้าได้ตามปกติ แต่สวดไล่ผีบนคอตัวเองไม่ได้
		if victim:GetAttribute("Praying") == true and (now - lastSelfWarn) >= CONFIG.SelfPrayNoticeGap then
			lastSelfWarn = now
			notice(victim, "ShoulderGhostSelfPray", 4)
		end

		-- เช็กเพื่อนคนอื่นที่กำลังกด [G] สวดอยู่ใกล้ๆ (<= 12 studs)
		local helpers = 0
		local vpos = root.Position
		for _, other in ipairs(Players:GetPlayers()) do
			if other ~= victim and other:GetAttribute("Praying") == true then
				local ohum = humOf(other)
				local oroot = rootOf(other)
				if ohum and oroot and ohum.Health > 0 and not oroot.Anchored then
					if (oroot.Position - vpos).Magnitude <= CONFIG.ExorciseRange then
						helpers += 1
						helpedBy[other] = true
					end
				end
			end
		end

		if helpers > 0 then
			-- หลายคนช่วยกันสวด: เร็วขึ้นสูงสุด ×2
			local rate = math.min(2.0, 1 + 0.5 * (helpers - 1))
			progress = math.min(1, progress + (step * rate) / CONFIG.ExorciseTime)
		elseif progress > 0 then
			progress = math.max(0, progress - (step * CONFIG.ExorciseDecay) / CONFIG.ExorciseTime)
		end

		local rounded = math.floor(progress * 100 + 0.5) / 100
		if math.abs(rounded - lastSent) >= 0.02 or (rounded == 0 and lastSent ~= 0) or rounded >= 1 then
			lastSent = rounded
			victim:SetAttribute("ShoulderGhostProgress", rounded)
		end

		if progress >= 1 then
			releaseVictim(victim, "exorcised", ignoreGuards)
			notice(victim, "ShoulderGhostBanished", 5)
			AnomalyBook.SurvivedBy(victim, "Scenery_ShoulderGhost")
			for helper in pairs(helpedBy) do
				if helper.Parent then
					notice(helper, "ShoulderGhostHelped", 5)
					AnomalyBook.SurvivedBy(helper, "Scenery_ShoulderGhost")
				end
			end
			print("✨ [ShoulderGhost] เพื่อนสวดไล่ผีขี่คอจาก " .. victim.Name .. " สำเร็จ!")
			return
		end

		if now >= expiresAt then
			releaseVictim(victim, "timeout", ignoreGuards)
			notice(victim, "ShoulderGhostLeft", 4)
			print("👻 [ShoulderGhost] ครบ " .. CONFIG.Duration .. " วิ ผีขี่คอหลุดจาก " .. victim.Name .. " ไปเอง")
			return
		end
	end
end

-- คืนใหม่ / ปิดร้าน: รีเซ็ตตัวนับและตั้งเวลาเกิดรอบแรก
local function resetNightSchedule()
	if activeVictim then
		releaseVictim(activeVictim, "cancel")
	end
	nightCount = 0
	nextSpawnAt = os.clock() + randRange(CONFIG.FirstWait)
end

remotes:GetAttributeChangedSignal("ShopOpen"):Connect(function()
	if remotes:GetAttribute("ShopOpen") == true then
		resetNightSchedule()
	elseif activeVictim then
		releaseVictim(activeVictim, "cancel")
	end
end)

-- กันผู้เล่นออกเกมกลางคัน
Players.PlayerRemoving:Connect(function(p)
	if activeVictim == p then
		activeVictim = nil
		FXRemote:FireAllClients("cancel", p.UserId)
	end
end)

-- ทดสอบเรียก/ซ่อนได้ทันทีแม้เล่นคนเดียวใน Studio (หรือผ่านแผง F2 AdminPanel):
--   ServerStorage.ShoulderGhostTest:Fire(player? | "hide")
TestEvent.Event:Connect(function(target: any)
	if target == "hide" then
		if activeVictim then
			releaseVictim(activeVictim, "cancel")
		end
		return
	end
	if activeVictim then
		releaseVictim(activeVictim, "cancel")
		task.wait(0.1)
	end
	local p: Player? = if typeof(target) == "Instance" and target:IsA("Player") then target else Players:GetPlayers()[1]
	if p and isEligible(p) then
		task.spawn(runHaunt, p, true)
	else
		warn("[ShoulderGhostTest] ไม่มีผู้เล่นที่พร้อมโดนขี่คอ")
	end
end)

-- ลูปหลักของคืน
nextSpawnAt = os.clock() + randRange(CONFIG.FirstWait)
task.spawn(function()
	while true do
		task.wait(2)
		if activeVictim ~= nil then
			continue
		end
		if not isNightActive() or not inNightCast() then
			continue
		end
		if #Players:GetPlayers() < CONFIG.MinPlayers then
			continue
		end
		local maxCount = if isWanPhra() then CONFIG.MaxWanPhra else CONFIG.MaxNormal
		if nightCount >= maxCount then
			continue
		end
		if os.clock() < nextSpawnAt then
			continue
		end
		local victim = pickVictim()
		if victim then
			nightCount += 1
			local cd = if isWanPhra() then CONFIG.CooldownWanPhra else CONFIG.CooldownNormal
			nextSpawnAt = os.clock() + CONFIG.Duration + randRange(cd)
			task.spawn(runHaunt, victim, false)
		else
			nextSpawnAt = os.clock() + 15
		end
	end
end)
