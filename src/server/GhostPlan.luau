--!strict
-- GhostPlan.luau (ModuleScript ฝั่ง Server)
-- จำนวนผีลูกค้าต่อคืนกำหนดไว้ตั้งแต่เริ่มคืน (ผู้ใช้ 2026-11-29: เดิมสุ่มทีละคน บางคืนผีมาแค่ 0–2 ตัว เกมจบเร็ว บางคืน 9+)
--   ทั้งคืน 5–7 ตัว (สุ่มต่อคืน ผู้เล่นไม่รู้ว่าคืนนี้กี่ตัว)
--   คืนหนึ่งมีลูกค้าจ่ายเต็ม ~10 คน (TargetMoney / 100฿) = "ช่อง" ก่อนลูกค้าคนที่ 1..10 · ตอนเริ่มคืนสุ่มวางผีลงช่อง:
--     ต้นคืน  ช่อง 2–3 : 1 ตัว (ลูกค้าคนแรกของคืนเป็นคนเสมอ ให้จำหน้าตาลูกค้าปกติก่อน)
--     กลางคืน ช่อง 4–9 : ที่เหลือ 3–4 ตัว ช่องละไม่เกิน 1 = ไม่มีผีติดกัน
--     ช่วงท้าย ช่อง 10  : 1 ตัว (คืนที่ได้ 7 = 2 ตัวติดกันปิดท้าย) — ผีต้องมาก่อนลูกค้าคนที่จ่ายแล้วถึงเป้า
--   ตอนเล่น: ช่องปัจจุบัน = floor(เงิน / 100) + 1 ถึงช่องที่มีผีค้าง = ลูกค้าคนถัดไปเป็นผี
--   (เติมลม 20฿ / จ่ายช้าได้ไม่เต็ม = มีลูกค้าคนปกติแทรกมากขึ้น · เติมให้ผีโดนหัก 100฿ = ถอยช่อง ผีที่ออกไปแล้วไม่ออกซ้ำ)
-- ผีนอกแผน (ไม่นับในโควตา): ศาลไม่คุ้มครอง (CoreLoop.CurseExtraChance) · สวดตอนร้านว่างเรียกผี · admin บังคับผี
local GhostPlan = {}

GhostPlan.Config = {
	TotalMin = 5,
	TotalMax = 7,
	MoneyPerCustomer = 100, -- เบนซิน/ดีเซล 100฿
	EarlyGaps = { 2, 3 },
	MidGaps = { 4, 5, 6, 7, 8, 9 },
	-- ช่วงท้าย = ช่องสุดท้าย (TargetMoney / MoneyPerCustomer)
}

local gapGhosts: { number } = {}
local gapCount = 10
local total = 5
local delivered = 0

local function shuffled(list: { number }): { number }
	local t = table.clone(list)
	for i = #t, 2, -1 do
		local j = math.random(1, i)
		t[i], t[j] = t[j], t[i]
	end
	return t
end

function GhostPlan.NewNight(target: number?, totalOverride: number?)
	local cfg = GhostPlan.Config
	gapCount = math.max(10, math.ceil((target or 1000) / cfg.MoneyPerCustomer))
	total = totalOverride or math.random(cfg.TotalMin, cfg.TotalMax)
	local finale = if total >= 7 then 2 else 1
	local mid = math.min(#cfg.MidGaps, total - 1 - finale)
	finale = total - 1 - mid
	gapGhosts = table.create(gapCount, 0)
	gapGhosts[cfg.EarlyGaps[math.random(1, #cfg.EarlyGaps)]] += 1
	local midPick = shuffled(cfg.MidGaps)
	for i = 1, mid do
		gapGhosts[midPick[i]] += 1
	end
	gapGhosts[gapCount] += finale
	delivered = 0
	local slots = {}
	for i = 1, gapCount do
		if gapGhosts[i] > 0 then
			table.insert(slots, ("%d×%d"):format(i, gapGhosts[i]))
		end
	end
	print(("👻 [GhostPlan] คืนนี้ผีลูกค้า %d ตัว · ช่อง(ก่อนลูกค้าจ่ายคนที่) %s"):format(total, table.concat(slots, " ")))
end

-- ลูกค้าคนถัดไปเป็นผีตามแผนไหม (ยังไม่จด: เรียก Commit หลังตัดสินใจจริง)
function GhostPlan.Roll(money: number): boolean
	local gap = math.clamp(math.floor(math.max(money, 0) / GhostPlan.Config.MoneyPerCustomer) + 1, 1, gapCount)
	local due = 0
	for i = 1, gap do
		due += gapGhosts[i]
	end
	return due - delivered > 0
end

-- จดผลของลูกค้าคนนี้ (planned = ผีตามแผนที่ส่งออกไปแล้ว)
function GhostPlan.Commit(planned: boolean)
	if planned then
		delivered += 1
	end
end

function GhostPlan.Status(): (number, number)
	return delivered, total
end

GhostPlan.NewNight()

return GhostPlan
