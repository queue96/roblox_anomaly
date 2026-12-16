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
	WanPhraMin = 8, -- คืนวันพระ (สุ่ม 25% · เป้า 1,400฿ = 14 ช่อง): ผีลูกค้า 8–10 ตัว + มาติดกัน 2 คันได้ในช่วงครึ่งคืนหลัง
	WanPhraMax = 10, -- (เดิมเป้า 1,200฿ = 12 ช่อง 7–9 ตัว · ผู้ใช้ 2026-12-16 เพิ่มให้ความถี่ผีเท่าเดิม)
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

function GhostPlan.NewNight(target: number?, totalOverride: number?, wanPhra: boolean?)
	local cfg = GhostPlan.Config
	gapCount = math.max(10, math.ceil((target or 1000) / cfg.MoneyPerCustomer))
	local isWp = wanPhra == true
	-- ขยายช่องกลางอัตโนมัติตามเป้าเงิน (4 .. gapCount - 1) เพื่อไม่ให้คืนเป้า 1,600฿ มีช่วงว่าง 900–1,500฿ ที่ไม่มีผีเลย
	local midSlots: { number } = {}
	for g = 4, gapCount - 1 do
		table.insert(midSlots, g)
	end
	if isWp then
		total = totalOverride or math.random(cfg.WanPhraMin, cfg.WanPhraMax)
	else
		total = totalOverride or math.random(cfg.TotalMin, cfg.TotalMax)
	end
	local finale = if isWp or total >= 7 then 2 else 1
	gapGhosts = table.create(gapCount, 0)
	gapGhosts[cfg.EarlyGaps[math.random(1, #cfg.EarlyGaps)]] += 1
	local remaining = math.max(0, total - 1 - finale)
	local midPick = shuffled(midSlots)
	if isWp then
		-- คืนวันพระ: ยอมให้บางช่องในครึ่งคืนหลังมีผีมาติดกัน 2 คัน (1–2 คู่) ให้ผู้เล่นต้องพนมมือเช็กทุกคันจริงๆ
		local doubles = if remaining >= 7 then 2 else 1
		local lateSlots: { number } = {}
		local halfSlot = math.max(6, math.ceil(gapCount * 0.5))
		for g = halfSlot, gapCount - 1 do
			table.insert(lateSlots, g)
		end
		local latePick = shuffled(lateSlots)
		local usedDouble: { [number]: boolean } = {}
		for i = 1, math.min(doubles, #latePick) do
			if remaining >= 2 then
				local slot = latePick[i]
				gapGhosts[slot] += 2
				usedDouble[slot] = true
				remaining -= 2
			end
		end
		for _, slot in ipairs(midPick) do
			if remaining <= 0 then
				break
			end
			if not usedDouble[slot] then
				gapGhosts[slot] += 1
				remaining -= 1
			end
		end
		if remaining > 0 then
			finale += remaining
		end
	else
		local mid = math.min(#midSlots, remaining)
		finale = total - 1 - mid
		for i = 1, mid do
			gapGhosts[midPick[i]] += 1
		end
	end
	gapGhosts[gapCount] += finale
	delivered = 0
	local slots = {}
	for i = 1, gapCount do
		if gapGhosts[i] > 0 then
			table.insert(slots, ("%d×%d"):format(i, gapGhosts[i]))
		end
	end
	print(("👻 [GhostPlan%s] คืนนี้ผีลูกค้า %d ตัว · ช่อง(ก่อนลูกค้าจ่ายคนที่) %s"):format(if isWp then " คืนวันพระ" else "", total, table.concat(slots, " ")))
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
