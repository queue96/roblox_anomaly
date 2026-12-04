-- LeaderboardStats.luau
-- สถิติแบบ OrderedDataStore ใช้ร่วมกันระหว่าง Pump Lot (เขียนสถิติ) และ Lobby (อ่านอันดับ)

local DataStoreService = game:GetService("DataStoreService")

local LeaderboardStats = {}

local STORES = {
	donations = "TempleDonationLeaderboard_v2", -- v2 = หน่วย Robux จริง (v1 = ยอดทดสอบ Mockup บาท ไม่ใช้แล้ว 2026-11-23)
	completions = "GameCompletionLeaderboard_v1",
	anomalies = "AnomalyCollectionLeaderboard_v1",
}

-- บัญชีผู้พัฒนา (เล่นเพื่อทดสอบ ไม่ใช่เล่นจริง) ไม่บันทึกและไม่ขึ้นป้ายอันดับทุกป้าย (ผู้ใช้ 2026-12-04)
local DEV_USER_IDS: { [number]: boolean } = {
	[5022620650] = true, -- queue966
	[8243838297] = true, -- Aunival_Games
}
local DEV_COUNT = 2

function LeaderboardStats.IsDev(userId: number): boolean
	return DEV_USER_IDS[userId] == true
end

local stores: { [string]: OrderedDataStore } = {}

local function getStore(category: string): OrderedDataStore?
	local name = STORES[category]
	if not name then
		warn("[LeaderboardStats] ไม่รู้จักหมวดอันดับ: " .. category)
		return nil
	end
	if not stores[category] then
		local ok, result = pcall(function()
			return DataStoreService:GetOrderedDataStore(name)
		end)
		if not ok then
			warn("[LeaderboardStats] เปิด OrderedDataStore ไม่สำเร็จ:", result)
			return nil
		end
		stores[category] = result
	end
	return stores[category]
end

function LeaderboardStats.Increment(category: string, userId: number, amount: number)
	if amount <= 0 or DEV_USER_IDS[userId] then
		return
	end
	local store = getStore(category)
	if not store then
		return
	end
	task.spawn(function()
		local ok, err = pcall(function()
			store:IncrementAsync("u" .. tostring(userId), amount)
		end)
		if not ok then
			warn("[LeaderboardStats] บันทึกอันดับ " .. category .. " ไม่สำเร็จ:", err)
		end
	end)
end

-- ค่าของผู้เล่นคนเดียว (ยังไม่เคยมีสถิติ = 0, อ่านไม่สำเร็จ = nil)
function LeaderboardStats.GetValue(category: string, userId: number): number?
	local store = getStore(category)
	if not store then
		return nil
	end
	local ok, value = pcall(function()
		return store:GetAsync("u" .. tostring(userId))
	end)
	if not ok then
		warn("[LeaderboardStats] อ่านค่า " .. category .. " ไม่สำเร็จ:", value)
		return nil
	end
	return if type(value) == "number" then math.floor(value) else 0
end

function LeaderboardStats.GetTop(category: string, count: number): { { userId: number, value: number } }
	local store = getStore(category)
	if not store then
		return {}
	end
	local ok, pages = pcall(function()
		return store:GetSortedAsync(false, math.min(count + DEV_COUNT, 100)) -- ดึงเผื่อแถวผู้พัฒนาที่ตัดทิ้ง ป้ายยังครบ count
	end)
	if not ok then
		warn("[LeaderboardStats] อ่านอันดับ " .. category .. " ไม่สำเร็จ:", pages)
		return {}
	end
	local rows = {}
	for _, entry in ipairs((pages :: DataStorePages):GetCurrentPage()) do
		local userId = tonumber(string.match(entry.key, "^u(%d+)$"))
		if userId and type(entry.value) == "number" and not DEV_USER_IDS[userId] and #rows < count then
			table.insert(rows, { userId = userId, value = math.floor(entry.value) })
		end
	end
	return rows
end

return LeaderboardStats
