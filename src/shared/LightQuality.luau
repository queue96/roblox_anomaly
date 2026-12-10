--!strict
-- LightQuality.luau (ReplicatedStorage.Shared) — เครื่องนี้วาดเงาของ SpotLight / PointLight ได้ไหม (ใช้ฝั่ง Client เท่านั้น)
--   ไฟที่ตั้งไว้ "นอกเพิง" ให้ลอดช่องผนังเข้ามา (แสงจันทร์ตอนเสือสมิง / ลำแสงกระสือ) ต้องมีเงาผนังบัง
--   กราฟิกต่ำ Roblox ไม่วาดเงาไฟ = แสงทะลุผนังเข้ามาเต็มห้อง สว่างจ้าตอนที่ควรมืดสุด (ผู้ใช้ 2026-12-10)
--   วัดใน Studio 2026-12-10 (ไฟ 5 ดวงรอบเพิง): แถบกราฟิก 1-5 ไม่มีเงาเลย · 6 เงามาไม่ครบทุกดวง · 7-10 เงาครบ
--   Automatic: สคริปต์อ่านระดับจริงไม่ได้ -> เลือกตามผี: Shadows() = ถือว่าไม่มีเงา / MaybeShadows() = ถือว่ามี
--   ⚠️ เพิ่มไฟแบบลอดผนังดวงใหม่: ต้องใช้โมดูลนี้ด้วย
local LightQuality = {}

local MIN_LEVEL = 7 -- เงาครบทุกดวง
local MAYBE_LEVEL = 6 -- เงามาบางดวง

local ok, gameSettings = pcall(function()
	return UserSettings():GetService("UserGameSettings")
end)

-- 0 = Automatic, 1-10 = แถบกราฟิก · อ่านไม่ได้ = nil
local function savedLevel(): number?
	if not ok then
		return nil
	end
	local read, level = pcall(function()
		return gameSettings.SavedQualityLevel.Value
	end)
	return if read and type(level) == "number" then level else nil
end

-- มีเงาแน่นอน (เสือสมิง: ห้องต้องมืดเสมอ)
function LightQuality.Shadows(): boolean
	local level = savedLevel()
	return level ~= nil and level >= MIN_LEVEL
end

-- อาจมีเงา รวม Automatic (กระสือ ผู้ใช้ 2026-12-10: ให้คนเห็นเส้นแสงลอดร่องมากที่สุด ยอมให้เครื่องที่ไม่มีเงาสว่าง)
--   false เฉพาะแถบ 1-5 ที่รู้แน่ว่าไม่มีเงา = ไม่มีทางเห็นเส้นแสงอยู่แล้ว
function LightQuality.MaybeShadows(): boolean
	local level = savedLevel()
	return level == nil or level == 0 or level >= MAYBE_LEVEL
end

-- ผู้เล่นเลื่อนแถบกราฟิกระหว่างเล่น
function LightQuality.Changed(fn: () -> ()): RBXScriptConnection?
	if not ok then
		return nil
	end
	local made, conn = pcall(function()
		return gameSettings:GetPropertyChangedSignal("SavedQualityLevel"):Connect(fn)
	end)
	return if made then conn else nil
end

return LightQuality
