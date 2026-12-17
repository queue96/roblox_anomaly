-- AnomalyBook.luau (ModuleScript ฝั่ง Server)
-- Phase 5 ข้อ 2: สมุดบันทึกผีไทย (Anomaly Collection Book)
--   รอดจากผีตัวไหน (ดึงแผงปิดร้านใส่ผีได้ถูกตัว) = ปลดล็อกผีตัวนั้นในสมุดของ "ทุกคนที่อยู่ในร้านตอนนั้น"
--   จำไว้ใน DataStore แยกต่อคน: { [anomalyKey] = จำนวนครั้งที่รอด }
--   ส่งให้ Client ทาง Attribute บน Player: "Book" = "Anomaly_Headless:2,Anomaly_Tani:1"
--   ปลดล็อกครั้งแรก -> Remotes.BookUnlocked:FireClient(player, key) ให้ขึ้นแจ้งเตือน
-- ทดสอบ: ServerStorage.DevDecision:Fire("book:Anomaly_Headless") (ปลดให้ทุกคน) / Fire("bookreset")

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local LeaderboardStats = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LeaderboardStats"))
local LanguageModule = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LanguageModule")) :: any

local AnomalyBook = {}

local STORE_NAME = "AnomalyBook_v1"
local okStore, store = pcall(function()
	return DataStoreService:GetDataStore(STORE_NAME)
end)
if not okStore then
	warn("[AnomalyBook] ใช้ DataStore ไม่ได้ สมุดจะไม่ถูกจำ:", store)
	store = nil
end

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local unlocked = remotes:FindFirstChild("BookUnlocked") or Instance.new("RemoteEvent")
unlocked.Name = "BookUnlocked"
unlocked.Parent = remotes

local books: { [Player]: { [string]: number } } = {}
local loaded: { [Player]: boolean } = {}
local dirty: { [Player]: boolean } = {}
local inFlight = 0

local function keyFor(player: Player): string
	return "u" .. player.UserId
end

local function publish(player: Player)
	local parts = {}
	for k, n in pairs(books[player] or {}) do
		table.insert(parts, k .. ":" .. n)
	end
	table.sort(parts)
	player:SetAttribute("Book", table.concat(parts, ","))
end

local function save(player: Player)
	if not store or not loaded[player] then
		return
	end
	-- ห้ามเขียน DataStore จริงตอนทดสอบใน Studio หรือเปิด TestMode
	if RunService:IsStudio() or ReplicatedStorage:GetAttribute("TestMode") == true then
		dirty[player] = nil
		return
	end
	dirty[player] = nil
	local key = keyFor(player)
	local snapshot = table.clone(books[player] or {})
	-- ยังไม่เปิดฉากจบที่ 5 ในเกมจริง: ไม่บันทึก Ending_Beast ลง DataStore จริง
	if not LanguageModule.BeastEndingEnabled then
		snapshot["Ending_Beast"] = nil
	end
	-- ยังไม่เปิดฉากจบคืนวันพระ (1.3): ไม่บันทึก Ending_WanPhra* ลง DataStore จริง
	if not LanguageModule.IsWanPhraEndingsEnabled() then
		for k in pairs(LanguageModule.WAN_PHRA_ENDINGS) do
			snapshot[k] = nil
		end
	end
	inFlight += 1
	task.spawn(function()
		local ok, err
		for attempt = 1, 3 do
			ok, err = pcall(function()
				store:UpdateAsync(key, function(old)
					-- รวมกับของเดิม (เผื่อเล่นหลายเซิร์ฟเวอร์พร้อมกัน): เอาจำนวนครั้งที่มากกว่า
					local data = if type(old) == "table" then old else {}
					for k, n in pairs(snapshot) do
						data[k] = math.max(tonumber(data[k]) or 0, n)
					end
					return data
				end)
			end)
			if ok then
				break
			end
			task.wait(attempt * 1.5)
		end
		if not ok then
			warn("[AnomalyBook] บันทึกสมุดไม่สำเร็จ:", err)
		end
		inFlight -= 1
	end)
end

local function load(player: Player)
	local data = {}
	if store then
		local ok, result = pcall(function()
			return store:GetAsync(keyFor(player))
		end)
		if ok and type(result) == "table" then
			for k, n in pairs(result) do
				if type(k) == "string" and tonumber(n) then
					data[k] = tonumber(n) :: number
				end
			end
		end
	end
	books[player] = data
	loaded[player] = true
	publish(player)
end

local function add(p: Player, key: string, skipLeaderboard: boolean?): boolean
	local b = books[p]
	if b then
		local first = (b[key] or 0) == 0
		b[key] = (b[key] or 0) + 1
		publish(p)
		dirty[p] = true
		if first then
			if not skipLeaderboard then
				LeaderboardStats.Increment("anomalies", p.UserId, 1)
			end
			unlocked:FireClient(p, key)
			print((if skipLeaderboard then "🎬 [" else "📘 [") .. p.Name .. "] ปลดล็อกในสมุด: " .. key)
		end
		return first
	end
	return false
end

-- รอดจากผี key: ปลดล็อก/นับเพิ่มให้ผู้เล่นทุกคนในเซิร์ฟเวอร์
function AnomalyBook.Survived(key: string)
	for _, p in ipairs(Players:GetPlayers()) do
		add(p, key)
	end
	-- บันทึกทันที (สมุดเปลี่ยนไม่บ่อย)
	for _, p in ipairs(Players:GetPlayers()) do
		if dirty[p] then
			save(p)
		end
	end
end

-- ปลดล็อกฉากจบ (Ending_Bad / Ending_Normal / Ending_True / Ending_Secret / Ending_Beast) — ไม่นับรวมในยอดผีบนกระดาน
-- คืนตาราง { [UserId] = true } เฉพาะคนที่เพิ่งปลดฉากจบนี้ครั้งแรก (ไว้ขึ้นป้าย "ฉากจบใหม่!" บนจอสรุป)
function AnomalyBook.UnlockEnding(key: string): { [number]: boolean }
	local firstFor: { [number]: boolean } = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if add(p, key, true) then
			firstFor[p.UserId] = true
		end
	end
	for _, p in ipairs(Players:GetPlayers()) do
		if dirty[p] then
			save(p)
		end
	end
	return firstFor
end

-- เจอเองคนเดียว (ผีที่เห็นคนละคน เช่นศพห่อผ้าตอนไฟดับ): ปลดเฉพาะคนนั้น
function AnomalyBook.SurvivedBy(p: Player, key: string)
	add(p, key)
	if dirty[p] then
		save(p)
	end
end

-- จำนวนครั้งที่คนนี้รอดจากผี key (0 = ยังไม่เคย) · สมุดยังโหลดไม่เสร็จ = 0
function AnomalyBook.Count(p: Player, key: string): number
	local b = books[p]
	return if b then (b[key] or 0) else 0
end

-- ล้างสมุด (ทดสอบ)
function AnomalyBook.Reset()
	local dryRun = RunService:IsStudio() or ReplicatedStorage:GetAttribute("TestMode") == true
	for _, p in ipairs(Players:GetPlayers()) do
		books[p] = {}
		publish(p)
		if store and not dryRun then
			pcall(function()
				store:RemoveAsync(keyFor(p))
			end)
		end
	end
end

Players.PlayerAdded:Connect(load)
Players.PlayerRemoving:Connect(function(p)
	if dirty[p] then
		save(p)
	end
	task.delay(30, function()
		books[p] = nil
		loaded[p] = nil
		dirty[p] = nil
	end)
end)
for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(load, p)
end

game:BindToClose(function()
	for _, p in ipairs(Players:GetPlayers()) do
		if dirty[p] then
			save(p)
		end
	end
	local t0 = os.clock()
	while inFlight > 0 and os.clock() - t0 < 25 do
		task.wait(0.2)
	end
end)

return AnomalyBook
