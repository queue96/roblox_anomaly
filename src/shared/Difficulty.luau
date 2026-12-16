--!strict
-- Difficulty.luau — คืนปกติ vs อีเวนต์สุ่ม "คืนวันพระ" (โอกาสสุ่ม 25% ทุกคืนเมื่อเริ่มเกมปกติ — ไม่แยกโหมดใน Lobby)
--   1) normal    = คืนปกติ (75%) — เป้า 1,000฿ · ธูป 3 ดอก · เวลาศาล 180 วิ · วงปั่นไฟ 93° · ผีใหญ่ 1 ตัว
--   2) nightmare = คืนวันพระ (สุ่ม 25%) — เป้า 1,400฿ · ธูป 3 ดอก · เวลาศาล 150 วิ · วงปั่นไฟ 80° · กองกอย 100% (ไม่จมหายจากไฟฉาย) · ผีใหญ่สูงสุด 2 ตัว · บรรยากาศอมแดง · ไคลแมกซ์ 200฿ สุดท้าย (ผีฉาก 2 ตัว) · ค่าเฝ้าร้าน ×2 · รอดคืน +2 คืน

local Difficulty = {}

Difficulty.MaxPlayers = 6
Difficulty.Default = "normal"
Difficulty.Order = { "normal", "nightmare" }
Difficulty.WanPhraChance = 0.25 -- โอกาสสุ่มเป็น "คืนวันพระ" ทุกคืนที่เริ่มเล่น (25%)
Difficulty.WanPhraMinVeteranRatio = 0.5 -- อย่างน้อย 50% ของผู้เล่นในห้องต้องเคยจบเกมอย่างน้อย 1 รอบจึงจะมีสิทธิ์สุ่มได้คืนวันพระ
Difficulty.WanPhraMinCompletions = 1 -- จำนวนรอบที่เคยจบขั้นต่ำต่อคนเพื่อถือว่าผ่านคืนแล้ว

export type Level = {
	id: string,
	th: string,
	en: string,
	es: string,
	pt: string,
	idLang: string,
	desc: { [string]: string },
	reward: number,
	anomalyMult: number,
	incense: number,
	targetMoney: number,
	bigMax: number,
	offeringDuration: number, -- เวลาคุ้มครองศาลพระภูมิ (วินาที) ต่อการถวาย 1 ครั้ง
	genZoneDeg: number, -- ความกว้างช่องจังหวะเครื่องปั่นไฟ (องศา)
	kongkoiNoBanish: boolean, -- true = ส่องไฟฉายแค่ไล่ถอย ไม่จมหายจนกว่าจะหมดเวลาหรือผีใหญ่มา
	curseEvery: { number }, -- ช่วงเวลาสุ่มคำสาปศาลหิว (วินาที)
	curseStumbleSec: number, -- ระยะเวลาล้มเมื่อสะดุดจากคำสาปศาลหิว (วินาที)
	powerCutEvery: { number }, -- ช่วงเวลาสุ่มไฟดับเองของเครื่องปั่นไฟ (วินาที)
	completionBonus: number, -- จำนวนคืนที่บวกบนกระดาน "รอดคืนมากที่สุด" เมื่อชนะ
	color: Color3,
}

Difficulty.Levels = {
	normal = {
		id = "normal",
		th = "คืนปกติ",
		en = "Normal Night",
		es = "Noche Normal",
		pt = "Noite Normal",
		idLang = "Malam Biasa",
		desc = {
			th = "เป้า 1,000฿ · ธูป 3 ดอก · ค่าเฝ้าร้าน ×1",
			en = "1,000฿ quota · 3 incense · ×1 pay",
			es = "Meta 1,000฿ · 3 inciensos · paga ×1",
			pt = "Meta 1,000฿ · 3 incensos · paga ×1",
			id = "Target 1,000฿ · 3 dupa · bayaran ×1",
		},
		reward = 1,
		anomalyMult = 1,
		incense = 3,
		targetMoney = 1000,
		bigMax = 1,
		offeringDuration = 180,
		genZoneDeg = 93,
		kongkoiNoBanish = false,
		curseEvery = { 9, 16 },
		curseStumbleSec = 2.2,
		powerCutEvery = { 420, 660 },
		completionBonus = 1,
		color = Color3.fromRGB(210, 180, 100),
	},
	nightmare = {
		id = "nightmare",
		th = "คืนวันพระ",
		en = "Wan Phra Night",
		es = "Noche de Wan Phra",
		pt = "Noite de Wan Phra",
		idLang = "Malam Wan Phra",
		desc = {
			th = "เป้า 1,400฿ · ธูป 3 ดอก · กองกอย 100% & ผีแรงทุกชนิด · ค่าเฝ้าร้าน ×2 · รอด +2 คืน",
			en = "1,400฿ quota · 3 incense · 100% Kongkoi & fierce ghosts · ×2 pay · +2 nights",
			es = "Meta 1,400฿ · 3 inciensos · Kongkoi 100% y fantasmas feroces · paga ×2 · +2 noches",
			pt = "Meta 1,400฿ · 3 incensos · Kongkoi 100% e fantasmas ferozes · paga ×2 · +2 noites",
			id = "Target 1,400฿ · 3 dupa · Kongkoi 100% & hantu ganas · bayaran ×2 · +2 malam",
		},
		reward = 2,
		anomalyMult = 1.4,
		incense = 3,
		targetMoney = 1400, -- 1,200 -> 1,400 (ผู้ใช้ 2026-12-16) คืนยาวขึ้น ~4 นาที (ประมาณ 25–27 นาที)
		bigMax = 2, -- ไม่ซ้ำตัวเดิมในคืนเดียว (เป้า 1,400฿ มีเวลาพอให้มาครบ 2 ตัว)
		offeringDuration = 150, -- สั้นกว่าคืนปกติ 30 วิ (แฟร์สำหรับไม่มีระบบอาชีพ)
		genZoneDeg = 80, -- แคบกว่าปกติ 93° เล็กน้อย พอตึงมือไม่หัวร้อน
		kongkoiNoBanish = true, -- กองกอยโดนไฟฉายแค่ถอย ไม่จมหายจนกว่าจะหมดเวลาหรือผีใหญ่มา
		curseEvery = { 7, 13 }, -- คำสาปศาลหิวถี่ขึ้น ~20% ไม่ติดลูปเดินช้า
		curseStumbleSec = 2.6,
		powerCutEvery = { 360, 540 }, -- ไฟดับทุก 6–9 นาที
		completionBonus = 2, -- รอดคืนวันพระได้ +2 คืนบนกระดานวัด Lobby
		color = Color3.fromRGB(205, 55, 45),
	},
	easy = {
		id = "easy",
		th = "คืนปกติ",
		en = "Normal Night",
		es = "Noche Normal",
		pt = "Noite Normal",
		idLang = "Malam Biasa",
		desc = { th = "เป้า 1,000฿ · ธูป 3 ดอก", en = "1,000฿ quota · 3 incense", es = "Meta 1,000฿ · 3 inciensos", pt = "Meta 1,000฿ · 3 incensos", id = "Target 1,000฿ · 3 dupa" },
		reward = 1,
		anomalyMult = 0.85,
		incense = 3,
		targetMoney = 1000,
		bigMax = 1,
		offeringDuration = 180,
		genZoneDeg = 93,
		kongkoiNoBanish = false,
		curseEvery = { 9, 16 },
		curseStumbleSec = 2.2,
		powerCutEvery = { 420, 660 },
		completionBonus = 1,
		color = Color3.fromRGB(120, 170, 110),
	},
	hard = {
		id = "hard",
		th = "คืนวันพระ",
		en = "Wan Phra Night",
		es = "Noche de Wan Phra",
		pt = "Noite de Wan Phra",
		idLang = "Malam Wan Phra",
		desc = { th = "เป้า 1,200฿ · ธูป 3 ดอก", en = "1,200฿ quota · 3 incense", es = "Meta 1,200฿ · 3 inciensos", pt = "Meta 1,200฿ · 3 incensos", id = "Target 1,200฿ · 3 dupa" },
		reward = 2,
		anomalyMult = 1.4,
		incense = 3,
		targetMoney = 1200,
		bigMax = 2,
		offeringDuration = 150,
		genZoneDeg = 80,
		kongkoiNoBanish = true,
		curseEvery = { 7, 13 },
		curseStumbleSec = 2.6,
		powerCutEvery = { 360, 540 },
		completionBonus = 2,
		color = Color3.fromRGB(205, 55, 45),
	},
} :: { [string]: Level }

function Difficulty.Get(id: string?): Level
	return Difficulty.Levels[id or ""] or Difficulty.Levels[Difficulty.Default]
end

function Difficulty.IsValid(id: any): boolean
	return type(id) == "string" and (id == "normal" or id == "nightmare")
end

function Difficulty.Label(id: string?, lang: string?): string
	local lv = Difficulty.Get(id)
	local l = lang or "en"
	if l == "th" then
		return lv.th
	elseif l == "es" then
		return lv.es
	elseif l == "pt" then
		return lv.pt
	elseif l == "id" then
		return lv.idLang
	end
	return lv.en
end

function Difficulty.Desc(id: string?, lang: string?): string
	local lv = Difficulty.Get(id)
	local l = lang or "en"
	return lv.desc[l] or lv.desc.en
end

return Difficulty
