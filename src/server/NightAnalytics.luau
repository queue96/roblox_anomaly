--!strict
-- NightAnalytics.luau (ModuleScript ฝั่ง Server) — ส่งสถิติประจำคืนขึ้นแดชบอร์ด Creator Hub (AnalyticsService Custom events)
--   ผู้ใช้ 2026-12-17: อยากได้ตัวเลขจริงหลังปล่อย 1.2 ไว้ปรับคืนวันพระ (เป้า 1,400฿) / NightCast / ความโหดของผีพิเศษ ใน 1.3
--   * ส่งเฉพาะเกมที่ publish แล้ว: ใน Studio AnalyticsService ไม่ส่งจริง (มี print ไว้ดูว่ายิงถูกจังหวะ)
--   * นับ "ต่อห้องต่อคืน" (ส่งในนามผู้เล่นคนแรกในห้องคนเดียว ไม่คูณตามจำนวนคน) · ห้องหนึ่งส่งไม่กี่ event ต่อคืน ไกลจากเพดานอัตรามาก
--   * ชื่อ event มีแค่ 4 ชื่อ (เพดาน 100) แยกรายละเอียดด้วย CustomField01–03 (ค่าเป็นข้อความเสมอ)
--     NightStart        value = จำนวนผู้เล่น          · F1 "Mode - normal|nightmare"  F2 "Tier - newbie|veteran"  F3 "Cast - Kongkoi+PhiPhong..."
--     NightEnd          value = นาทีที่เฝ้าร้าน (ทศนิยม 1) · F1 Mode  F2 "Ending - Ending_True"  F3 "Players - 2"
--     NightIncenseLost  value = ธูปที่ดับในคืนนั้น     · F1 Mode  F2 "Result - Win|Lose"  F3 "Players - 2"
--     SpecialGhost      value = จำนวนครั้งในคืนนั้น    · F1 "Outcome - Handled|Failed|PhiPhongSeen|PhiPhongAnger|PhiPhongRampage"  F2 Mode  F3 "Players - 2"
--       (มาจากสถิติ NS_* ที่สคริปต์ผีพิเศษนับไว้ใน ServerStorage · Handled/Failed = ผีพราย + ผีขี่คอรวมกัน)
local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local NightAnalytics = {}

local IS_STUDIO = RunService:IsStudio()
local F1 = Enum.AnalyticsCustomFieldKeys.CustomField01.Name
local F2 = Enum.AnalyticsCustomFieldKeys.CustomField02.Name
local F3 = Enum.AnalyticsCustomFieldKeys.CustomField03.Name

local SPECIAL_STATS = {
	{ attr = "NS_Handled", outcome = "Handled" },
	{ attr = "NS_Failed", outcome = "Failed" },
	{ attr = "NS_PhiPhongSeen", outcome = "PhiPhongSeen" },
	{ attr = "NS_PhiPhongAnger", outcome = "PhiPhongAnger" },
	{ attr = "NS_PhiPhongRampage", outcome = "PhiPhongRampage" },
}

local function fields(a: string, b: string, c: string): { [string]: string }
	return { [F1] = a, [F2] = b, [F3] = c }
end

local function log(eventName: string, value: number, f: { [string]: string })
	local host = Players:GetPlayers()[1]
	if not host then
		return
	end
	if IS_STUDIO then
		print(("📊 [Analytics] %s = %s · %s · %s · %s (Studio: ไม่ส่งจริง)"):format(eventName, tostring(value), f[F1], f[F2], f[F3]))
	end
	-- (ส่งไม่ได้ / โดนจำกัดอัตรา = ทิ้งเงียบๆ ห้ามทำให้เกมสะดุด)
	pcall(function()
		AnalyticsService:LogCustomEvent(host, eventName, value, f)
	end)
end

local function modeName(mode: any): string
	return if mode == "nightmare" then "nightmare" else "normal"
end

-- เปิดร้าน (ทอยโหมด/ชุดผีแล้ว)
function NightAnalytics.NightStart(mode: any, tier: any, cast: any)
	local n = #Players:GetPlayers()
	-- ค่า custom field ห้ามมี , " ' (AnalyticsService ปัดทิ้งทั้ง field: เจอตอนทดสอบ 2026-12-17) -> คั่นชุดผีด้วย +
	local castText = if type(cast) == "string" and cast ~= "" then (string.gsub(cast, "[,\"']", "+")) else "none"
	log("NightStart", n, fields("Mode - " .. modeName(mode), "Tier - " .. tostring(tier or "?"), "Cast - " .. castText))
end

-- จบคืน (ชนะหรือแพ้): minutes = เวลาที่เฝ้าร้าน, endingKey = ฉากจบที่ได้, incenseLost = ธูปที่ดับ
function NightAnalytics.NightEnd(mode: any, won: boolean, endingKey: string, minutes: number, incenseLost: number)
	local n = #Players:GetPlayers()
	local m = "Mode - " .. modeName(mode)
	local p = "Players - " .. tostring(n)
	log("NightEnd", math.floor(math.max(0, minutes) * 10 + 0.5) / 10, fields(m, "Ending - " .. endingKey, p))
	log("NightIncenseLost", math.max(0, incenseLost), fields(m, "Result - " .. (if won then "Win" else "Lose"), p))
	for _, s in ipairs(SPECIAL_STATS) do
		local v = tonumber(ServerStorage:GetAttribute(s.attr)) or 0
		if v > 0 then
			log("SpecialGhost", v, fields("Outcome - " .. s.outcome, m, p))
		end
	end
end

return NightAnalytics
