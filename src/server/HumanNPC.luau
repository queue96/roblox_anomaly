--!strict
-- HumanNPC.luau (ModuleScript ฝั่ง Server)
-- ชาวบ้านแบบใหม่: ตัวละคร skinned mesh จาก Blender (assets/models/human_base -> roblox/human_base/human_base.fbx)
--   แม่แบบ = ServerStorage.HumanTemplates.human_base (นำเข้าด้วย Import 3D: Scale 0.01, Rig Custom, Anchored)
--   ในแม่แบบมีผมทุกทรงและชุดทุกชุด ตอนสร้างจะสุ่ม 1 ชุด + 1 ทรงผม แล้วลบชิ้นที่ไม่ได้ใช้ทิ้ง
--   ผิวถูกตัดเป็น Body (ไม่มีชุดไหนปิด) + Skin_<n> (ผิวใต้ชุด): ลบ Skin_ ที่ชุดที่ใส่ปิดอยู่ (ReplicatedStorage.Shared.HumanSkinParts)
--   เสื้อผ้าจึงแนบตัวได้บาง ๆ โดยผิวไม่โผล่ทะลุเวลาขยับ
--   ท่าทาง = AnimationController.Animator + ID ใน ReplicatedStorage.Shared.HumanAnimIds
--
-- โครงสร้างที่คืนให้ Pedestrian (ให้โค้ดเดิมที่หา DriverNPC / Head / Torso ใช้ต่อได้):
--   Walker (Model, PrimaryPart = Root ที่พื้นใต้เท้า หน้า = -Z)
--     DriverNPC (ตัวละคร, attribute Human = true, Outfit, Hair)
--       Head / Torso  ชิ้นล่องหน วางที่หัว/อก (ตำแหน่งกล่องคำพูด, กล้อง jumpscare)
--       GhostDouble   (มีเมื่อโดนผีบางแบบ) ร่างผีซ้อน เห็นเฉพาะตอนพนมมือ เล่นท่าพร้อมตัวจริง
local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HumanNPC = {}

-- ตัวละคร (opts.char เลือกได้ ไม่ใส่ = human_base)
--   human_base ชาย / human_female หญิง / human_child เด็ก / human_elder_male ตา / human_elder_female ยาย
--   ร่างชาวบ้าน v2 (assets/models/villager): ชายและตาใช้แม่แบบ villager_male, หญิงและยายใช้แม่แบบ villager_female
local DEFAULT_CHAR = "human_base"
local TEMPLATE_OF: { [string]: string } = {
	human_base = "villager_male",
	human_elder_male = "villager_male",
	human_female = "villager_female",
	human_elder_female = "villager_female",
	-- เด็กร่าง v2 (assets/models/ChildV2, build_child_v2.py): ร่าง v2 ดัดลงโครงกระดูกเด็กเดิม ท่าเด็กเดิมใช้ได้
	--   ยังไม่ได้นำเข้า villager_child = ใช้แม่แบบ human_child (v1) แทนอัตโนมัติ (template() หาชื่อตัวละครต่อ)
	human_child = "villager_child",
	-- NPC พิเศษ: อาจารย์ดำกีต้าผี (assets/models/villager/upload_ajarn_dam/villager_ajarn_dam.fbx)
	human_ajarn_dam = "villager_ajarn_dam",
}
-- คนแก่ใช้ท่าเดิน/ยืนเดียวกับผู้ใหญ่ปกติ (ข้ามท่าคนแก่ย่องๆ ตามที่ตกลง 2026-11-10)
local ANIM_CHAR_OF: { [string]: string } = {
	human_elder_male = "human_base",
	human_elder_female = "human_female",
	human_ajarn_dam = "human_base",
}

-- โทนสีผิวชาวบ้านไทย (ย้อมผ่าน SurfaceAppearance.Color โหมด TintMask เฉพาะส่วนผิว เสื้อผ้าไม่โดนย้อม)
local CLOTH_FALLBACK = Color3.fromRGB(52, 46, 44) -- สีลำตัวตอนผ้ายังโหลดไม่เสร็จ (ดู Dress)
local SKIN_TINTS = {
	Color3.fromRGB(242, 227, 212),
	Color3.fromRGB(214, 186, 163),
	Color3.fromRGB(209, 179, 153),
	Color3.fromRGB(184, 153, 133),
	Color3.fromRGB(168, 138, 117),
}
-- ทรงผมสั้นที่ใส่งอบทับได้โดยผมไม่ทะลุงอบ (DESIGN.md ข้อ 6)
local NGOB_OK_HAIR: { [string]: boolean } = {
	student = true,
	rong_song_sung = true,
	bald_grey = true,
	ponytail_bow = true,
	bun_grey = true,
}

-- ชุดของผู้ชาย (ร่าง v2: upper/lower = ชื่อ SurfaceAppearance ใน ReplicatedStorage.Shared.VillagerTextures, lowerPart = ชิ้นท่อนล่าง)
--   skirt = ผ้านุ่งยาว (ต้องเดินด้วย walk_skirt), sash = ผ้าขาวม้าคาดเอว, hat = งอบ
local OUTFITS = {
	{ name = "mohom", weight = 3, upper = "m_farmer_upper", lowerPart = "BodyLower", lower = "m_farmer_lower", sash = true },
	{ name = "farmer", weight = 3, upper = "m_farmer_upper", lowerPart = "BodyLower", lower = "m_farmer_lower", sash = true, hat = true },
	{ name = "sarong", weight = 2, skirt = true, upper = "m_farmer_upper", lowerPart = "LowerSkirt", lower = "m_elder_lower", sash = true },
	{ name = "red_shirt", weight = 2, upper = "m_redshirt_upper", lowerPart = "LowerWide", lower = "m_redshirt_lower" },
	{ name = "white_shirt", weight = 1, upper = "m_elder_upper", lowerPart = "LowerWide", lower = "m_redshirt_lower" },
	{ name = "wan_baggy", weight = 2, teen = true, upper = "m_teen_upper", lowerPart = "LowerWide", lower = "m_redshirt_lower" },
	{ name = "wan_flannel", weight = 2, teen = true, upper = "m_redshirt_upper", lowerPart = "BodyLower", lower = "m_teen_lower" },
	{ name = "wan_denim", weight = 2, teen = true, upper = "m_teen_upper", lowerPart = "BodyLower", lower = "m_teen_lower" },
	{ name = "wan_camo", weight = 1, teen = true, upper = "m_teen_upper", lowerPart = "LowerWide", lower = "m_redshirt_lower" },
}
local HAIRS = { "student", "rong_song_sung", "side_part" }

-- ชุด / ทรงผมของแต่ละตัวละคร (ไม่รวมชุดผี ghost_* และชุดกุมารทอง)
local OUTFITS_BY: { [string]: { any } } = {
	human_base = OUTFITS,
	human_female = {
		{ name = "blouse_sin", weight = 3, skirt = true, upper = "f_blouse_upper", lowerPart = "LowerSkirt", lower = "f_blouse_lower" },
		{ name = "indigo_scarf", weight = 2, skirt = true, upper = "f_indigo_upper", lowerPart = "LowerSkirt", lower = "f_elder_lower", hat = true },
		{ name = "sabai", weight = 1, skirt = true, upper = "f_elder_upper", lowerPart = "LowerSkirt", lower = "f_blouse_lower" },
		{ name = "chest_wrap", weight = 2, upper = "f_indigo_upper", lowerPart = "BodyLower", lower = "f_indigo_lower", hat = true },
		{ name = "wan_girl", weight = 2, teen = true, upper = "f_tee_upper", lowerPart = "LowerWide", lower = "f_tee_lower" },
		{ name = "wan_band_tee", weight = 2, teen = true, upper = "f_tee_upper", lowerPart = "BodyLower", lower = "f_indigo_lower" },
		{ name = "wan_crop", weight = 1, teen = true, upper = "f_tee_upper", lowerPart = "LowerWide", lower = "f_tee_lower" },
		{ name = "wan_plaid", weight = 1, teen = true, upper = "f_indigo_upper", lowerPart = "BodyLower", lower = "f_indigo_lower" },
	},
	-- เด็ก v2: hairs = ทรงผมที่เข้ากับชุดนี้ (ชาย child_short / ko จุก / student · หญิง bob / ponytail_bow)
	human_child = {
		{ name = "c_mohom", weight = 3, upper = "c_mohom_upper", lowerPart = "BodyLower", lower = "c_mohom_lower", hairs = { "child_short", "ko", "student" } },
		{ name = "c_school", weight = 2, upper = "c_school_upper", lowerPart = "BodyLower", lower = "c_school_lower", hairs = { "child_short", "student" } },
		{ name = "c_tee", weight = 3, upper = "c_tee_upper", lowerPart = "BodyLower", lower = "c_tee_lower", hairs = { "child_short", "ko", "student", "bob", "ponytail_bow" } },
		{ name = "c_singlet", weight = 2, upper = "c_singlet_upper", lowerPart = "BodyLower", lower = "c_singlet_lower", hairs = { "child_short", "ko" } },
		{ name = "c_girl_sin", weight = 2, skirt = true, upper = "c_girl_sin_upper", lowerPart = "LowerSkirt", lower = "c_girl_sin_lower", hairs = { "bob", "ponytail_bow" } },
		{ name = "c_girl_tee", weight = 2, skirt = true, upper = "c_girl_tee_upper", lowerPart = "LowerSkirt", lower = "c_girl_tee_lower", hairs = { "bob", "ponytail_bow" } },
	},
	human_elder_male = {
		{ name = "elder_sarong", weight = 3, skirt = true, upper = "m_elder_upper", lowerPart = "LowerSkirt", lower = "m_elder_lower", sash = true },
		{ name = "mohom", weight = 2, upper = "m_farmer_upper", lowerPart = "BodyLower", lower = "m_farmer_lower", sash = true },
		{ name = "farmer", weight = 2, upper = "m_farmer_upper", lowerPart = "BodyLower", lower = "m_farmer_lower", sash = true, hat = true },
		{ name = "sarong", weight = 2, skirt = true, upper = "m_farmer_upper", lowerPart = "LowerSkirt", lower = "m_elder_lower", sash = true, hat = true },
	},
	human_elder_female = {
		{ name = "elder_sin", weight = 3, skirt = true, upper = "f_elder_upper", lowerPart = "LowerSkirt", lower = "f_elder_lower" },
		{ name = "blouse_sin", weight = 2, skirt = true, upper = "f_blouse_upper", lowerPart = "LowerSkirt", lower = "f_blouse_lower" },
		{ name = "indigo_scarf", weight = 2, skirt = true, upper = "f_indigo_upper", lowerPart = "LowerSkirt", lower = "f_elder_lower", hat = true },
		{ name = "sabai", weight = 1, skirt = true, upper = "f_elder_upper", lowerPart = "LowerSkirt", lower = "f_blouse_lower" },
	},
	human_ajarn_dam = {
		{ name = "ajarn_dam", weight = 1, lowerPart = "LowerWide", glasses = true, embeddedTex = true },
	},
}
-- แม่แบบร่างเดิม v1 (ยังไม่ได้นำเข้าร่าง v2 ของตัวนั้น): ชุด / ทรงผมเดิมที่มีเป็นชิ้น Cloth_* / Hair_* ในแม่แบบ
local OUTFITS_V1: { [string]: { any } } = {
	human_child = { { name = "mohom_child", weight = 1 } },
}
local HAIRS_V1: { [string]: { string } } = {
	human_child = { "child_short", "ko", "pia", "klae" },
}
local HAIRS_BY: { [string]: { string } } = {
	human_base = HAIRS,
	human_female = { "bob", "ponytail_bow" },
	human_child = { "child_short", "ko", "student", "bob", "ponytail_bow" },
	human_elder_male = { "bald_grey", "student", "rong_song_sung" },
	human_elder_female = { "bun_grey", "curly_grey" },
	human_ajarn_dam = { "long_grey" },
}

-- ความเร็วเดินที่ท่า walk ตั้งใจไว้ (studs/วินาที) ใช้ปรับความเร็วท่าให้เท้าไม่ไถลพื้น
local WALK_CLIP_SPEED = 4.3
-- ความเร็วตามธรรมชาติของแต่ละท่า (studs/วินาที ที่ความเร็วท่า 1 เท้าไม่ไถล) วัดจากระยะก้าวจริงของเท้าใน Studio
-- คนแก่ใช้ท่าเดียวกับคนปกติ (ชาย/หญิง)
-- walk_skirt = ท่าเดินนุ่งผ้าซิ่น mocap (2026-11-15, mocap_retarget.py walk_skirt): ก้าวสั้นเท่าท่าเดิม แต่ช้ากว่า (รอบยาวกว่า)
--   ค่าใหม่ = ค่าเดิม x (ก้าว/รอบ ของท่าใหม่ ÷ ของท่าเดิม) จาก GAIT ใน log: ชาย 1.9 x 0.88 · หญิง 1.7 x 0.77 · เด็ก 1.45 x 0.54
-- run_skirt = รีบเดินในผ้าถุง mocap (2026-11-15): ก้าวสั้นกว่าท่าวิ่งเดิมนิด ถี่ขึ้น โน้มตัว: ชาย 5.8 x 0.79 · หญิง 5.3 x 0.68 · เด็ก 4.25 x 0.50
local NATURAL: { [string]: { [string]: number } } = {
	human_base = { walk = 5.33, walk_base = 4.3, walk_skirt = 1.68, run = 14, run_skirt = 4.59 },
	human_female = { walk = 3.48, walk_base = 4.0, walk_skirt = 1.3, run = 13, run_skirt = 3.59 },
	human_child = { walk = 2.88, walk_base = 2.4, walk_skirt = 0.79, run = 10.5, run_skirt = 2.13 },
	human_elder_male = { walk = 5.33, walk_base = 4.3, walk_skirt = 1.68, run = 14, run_skirt = 4.59 },
	human_elder_female = { walk = 3.48, walk_base = 4.0, walk_skirt = 1.3, run = 13, run_skirt = 3.59 },
	human_ajarn_dam = { walk = 5.33, walk_base = 4.3, walk_skirt = 1.68, run = 14, run_skirt = 4.59 },
}
-- เลือกท่าแรกที่ต้องเร่งไม่เกินนี้ (เร่งมากกว่านี้ดูซอยเท้าถี่ผิดธรรมชาติ)
local MAX_CLIP_RATE = 1.9
local GAITS_SKIRT = { "walk_skirt", "run_skirt" } -- ผ้านุ่งยาว: ห้ามก้าวยาว (ขาทะลุผ้า) เร็วขึ้น = ก้าวสั้นถี่แบบรีบ
local GAITS = { "walk", "walk_base", "run" }

type Rig = {
	animators: { Animator },
	tracks: { [Animator]: { [string]: AnimationTrack } },
	current: string?,
	overlays: { [string]: boolean }, -- ท่าซ้อนที่เล่นทับท่าเดิน/ยืน (ถือร่ม หิ้วแกลลอน พนมมือ)
	skirt: boolean,
	dance: string?,
	char: string, -- ตัวละคร (ชุดท่าของตัวนี้ ท่าที่ไม่มีใช้ของ human_base)
	seated: string?, -- นั่งขับรถอยู่: ท่าขับนี้ตลอด (คำสั่งเดิน/ยืน/เต้นไม่มีผล)
	idleAlt: string?, -- ท่ายืนแบบที่สุ่มได้ (idle / idle_weight / idle_look / idle_bored)
}
local rigs: { [Model]: Rig } = setmetatable({}, { __mode = "k" }) :: any

local function template(char: string?): Model?
	local f = ServerStorage:FindFirstChild("HumanTemplates")
	if not f then
		return nil
	end
	local c = char or DEFAULT_CHAR
	local mapped = TEMPLATE_OF[c]
	return (if mapped then f:FindFirstChild(mapped) else nil)
		or f:FindFirstChild(c)
		or f:FindFirstChild(TEMPLATE_OF[DEFAULT_CHAR])
		or f:FindFirstChild(DEFAULT_CHAR) :: Model?
end

function HumanNPC.Available(char: string?): boolean
	local f = ServerStorage:FindFirstChild("HumanTemplates")
	if not f then
		return false
	end
	local c = char or DEFAULT_CHAR
	local mapped = TEMPLATE_OF[c]
	return (if mapped then f:FindFirstChild(mapped) ~= nil else false) or f:FindFirstChild(c) ~= nil
end

-- Skin_<n> -> ชุดที่ปิดผิวชิ้นนั้น (สร้างจาก build_anims.py ตอน export เฉพาะร่าง v1 เช่น human_child)
local function skinParts(char: string): { [string]: { string } }
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local mod = shared and shared:FindFirstChild("HumanSkinParts")
	if not mod then
		return {}
	end
	return (require(mod :: ModuleScript) :: any)[char] or {}
end

-- ท่าของตัวละครนี้ ท่าที่ตัวนี้ไม่มี (ขับรถ ถือร่ม หิ้วแกลลอน พนมมือ ฯลฯ) ใช้ของ human_base (กระดูกชื่อเดียวกัน)
local function animIds(char: string?): { [string]: string }
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local mod = shared and shared:FindFirstChild("HumanAnimIds")
	if not mod then
		return {}
	end
	local all = require(mod :: ModuleScript) :: any
	local base = all[DEFAULT_CHAR] or {}
	local c = if char then (ANIM_CHAR_OF[char] or char) else DEFAULT_CHAR
	local own = all[c]
	if not own or c == DEFAULT_CHAR then
		return setmetatable({ walk_base = base.walk }, { __index = base }) :: any
	end
	local t = table.clone(own)
	t.walk_base = base.walk -- ท่าเดินก้าวยาวชัดของ human_base (ยืมใช้ตอนต้องเดินเร็วกว่าท่าของตัวเองไหว)
	return setmetatable(t, { __index = base }) :: any
end

local function pickOutfit(opts: { [string]: any }, char: string, v1: boolean?): { [string]: any }
	local outfits = (v1 and OUTFITS_V1[char]) or OUTFITS_BY[char] or OUTFITS
	if opts.outfit then
		for _, o in ipairs(outfits) do
			if o.name == opts.outfit then
				return o
			end
		end
	end
	local pool, total = {}, 0
	for _, o in ipairs(outfits) do
		-- กางร่ม / ถือแกลลอน / งานแห่: ไม่ใส่หมวกกันน็อก, วัยรุ่น: เฉพาะชุดสายแว้น
		local ok = (opts.teen == nil or (o.teen == true) == opts.teen) and not (o.helmet and (opts.umbrella or opts.noHelmet))
		if ok then
			table.insert(pool, o)
			total += o.weight
		end
	end
	-- ตัวละครที่ไม่มีชุดตามเงื่อนไข (เช่น เด็กไม่มีชุดสายแว้น): สุ่มจากทุกชุดของตัวนั้น
	if #pool == 0 then
		for _, o in ipairs(outfits) do
			table.insert(pool, o)
			total += o.weight
		end
	end
	local r = math.random() * total
	for _, o in ipairs(pool) do
		r -= o.weight
		if r <= 0 then
			return o
		end
	end
	return pool[#pool]
end

local function bone(model: Instance, name: string): Bone?
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("Bone") and d.Name == name then
			return d
		end
	end
	return nil
end

local function marker(parent: Instance, name: string, size: Vector3, pos: Vector3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = CFrame.new(pos)
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = parent
	return p
end

-- แต่งตัว: สุ่มชุด + ทรงผมแล้วลบชิ้นที่ไม่ได้ใช้ (ชุดอื่น ผมอื่น ผิวที่ชุดนี้ปิด) ใช้ทั้ง NPC และตัวผู้เล่น
-- คืนข้อมูลชุดที่ได้ ({ name, skirt, helmet, teen })
-- ชิ้นที่เป็นหมวก (ชื่อลงท้าย): ngob = งอบ, helmet / visor = หมวกกันน็อก
local HAT_SUFFIX = { "_ngob", "_helmet", "_visor" }
local function isHat(n: string): boolean
	for _, s in ipairs(HAT_SUFFIX) do
		if string.sub(n, -#s) == s then
			return true
		end
	end
	return false
end
-- ไม่มีใครใส่หมวกกันน็อก (ผู้ใช้ 2026-11-05: เห็นหน้า/หัวลูกค้าชัดๆ จับผิดผีได้) ชุดที่มากับหมวก = ถอดหมวกแล้วใส่ผมแทน
local function isHelmet(n: string): boolean
	return string.sub(n, -7) == "_helmet" or string.sub(n, -6) == "_visor"
end

local ELDER_HAIR: { [string]: boolean } = {
	bald_grey = true,
	long_white_beard = true,
	curly_grey = true,
	bun_grey = true,
	long_grey = true,
}

local HEAD_TEX_OF: { [string]: string } = {
	human_base = "male_head",
	human_elder_male = "male_elder_head",
	human_female = "female_head",
	human_elder_female = "female_elder_head",
	human_child = "c_child_head",
	human_ajarn_dam = "male_elder_head",
}

local function applyVillagerTex(part: MeshPart?, texName: string?, tint: Color3?)
	if not (part and texName) then
		return
	end
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local folder = shared and shared:FindFirstChild("VillagerTextures")
	local src = folder and folder:FindFirstChild(texName)
	local sa: SurfaceAppearance? = nil
	if src and src:IsA("SurfaceAppearance") then
		local cur = part:FindFirstChildOfClass("SurfaceAppearance")
		if cur then
			cur:Destroy()
		end
		sa = src:Clone()
		sa.Parent = part
	else
		sa = part:FindFirstChildOfClass("SurfaceAppearance")
	end
	if sa and tint then
		pcall(function()
			(sa :: any).Color = tint
		end)
	end
end

function HumanNPC.Dress(d: Model, opts: { [string]: any }): { [string]: any }
	if opts.noHat then
		-- ไม่ใส่หมวกทุกชนิด (คนขับรถยนต์): ไม่เอาชุดที่มากับหมวกกันน็อก และถอดงอบออก
		opts = table.clone(opts)
		opts.noHelmet = true
	end
	local char = opts.char or DEFAULT_CHAR
	local v1 = d:FindFirstChild("BodyUpper") == nil
	local outfit = pickOutfit(opts, char, v1)
	local hairs = (v1 and HAIRS_V1[char]) or outfit.hairs or HAIRS_BY[char] or HAIRS
	local hair = if opts.hair and table.find(hairs, opts.hair) then opts.hair else hairs[math.random(#hairs)]
	if not v1 then
		-- ร่างชาวบ้าน v2 (villager_male / villager_female): 3 ชิ้นหลัก + ท่อนล่างสลับได้ + ผม/งอบ/ผ้าขาวม้า
		local lowerPart = outfit.lowerPart or "BodyLower"
		local keepHat = outfit.hat == true and not opts.noHat and not opts.umbrella and (hair ~= nil and NGOB_OK_HAIR[hair] == true)
		local keepSash = outfit.sash == true
		for _, c in ipairs(d:GetChildren()) do
			if c:IsA("MeshPart") then
				local n = c.Name
				local keep = false
				if n == "BodyHead" or n == "BodyUpper" or n == lowerPart then
					keep = true
				elseif string.sub(n, 1, 5) == "Hair_" then
					keep = hair ~= nil and n == "Hair_" .. hair
					if keep and c:FindFirstChildOfClass("SurfaceAppearance") == nil then
						local isElder = (hair and ELDER_HAIR[hair]) or char == "human_elder_male" or char == "human_elder_female" or char == "human_ajarn_dam"
						c.Color = if isElder then Color3.fromRGB(185, 185, 190) else Color3.fromRGB(28, 24, 22)
					end
				elseif string.sub(n, 1, 8) == "Glasses_" then
					keep = outfit.glasses == true
				elseif n == "Hat_ngob" then
					keep = keepHat
				elseif n == "Sash_pakama" then
					keep = keepSash
				end
				if not keep then
					c:Destroy()
				end
			end
		end
		local tint = opts.skinTint or SKIN_TINTS[math.random(#SKIN_TINTS)]
		local headPart = d:FindFirstChild("BodyHead") :: MeshPart?
		applyVillagerTex(headPart, HEAD_TEX_OF[char] or "male_head", tint)
		-- หัวไม่ทอดเงา (ผู้ใช้ 2026-11-16): ไฟฉายของผู้เล่นทำเงา จมูกทอดเงาสี่เหลี่ยมดำลงบนริมฝีปากบน/ปากตัวเอง เหมือนไว้หนวดจิ๋ม
		-- (เงาของ Roblox หยาบเกินกว่าจะเป็นเงาจมูกจริง) ผม/งอบ/ลำตัวยังทอดเงาตามปกติ หน้ายังรับเงาจากของอื่นได้
		if headPart then
			headPart.CastShadow = false
		end
		if not outfit.embeddedTex then
			applyVillagerTex(d:FindFirstChild("BodyUpper") :: MeshPart?, outfit.upper, tint)
			applyVillagerTex(d:FindFirstChild(lowerPart) :: MeshPart?, outfit.lower, tint)
		end
		-- ผ้ายังโหลดไม่เสร็จ (เครื่องผู้เล่นใหม่/เน็ตช้า) Roblox วาดชิ้นด้วยสี MeshPart เทาอ่อน = ตัวผู้หญิงดูเปลือยท่อนบน
		--   (playtest 2026-11-28) -> พื้นสีผ้าเข้มแทน · โหมด TintMask ไม่ใช้สี MeshPart ตอนโหลดเสร็จแล้ว จึงไม่เปลี่ยนชุดที่เห็นปกติ
		for _, n in ipairs({ "BodyUpper", lowerPart }) do
			local p = d:FindFirstChild(n)
			local sa = p and p:FindFirstChildOfClass("SurfaceAppearance")
			if p and p:IsA("MeshPart") and sa and sa.AlphaMode == Enum.AlphaMode.TintMask then
				p.Color = CLOTH_FALLBACK
			end
		end
		local sash = d:FindFirstChild("Sash_pakama") :: MeshPart?
		if sash then
			applyVillagerTex(sash, "sash_pakama", Color3.new(1, 1, 1))
		end
	else
		-- ร่างเดิม v1 (เช่น human_child)
		local skin = skinParts(char)
		for _, c in ipairs(d:GetChildren()) do
			if c:IsA("MeshPart") and c.Name ~= "Body" and c.Name ~= "BodyHead" then
				local n = c.Name
				local keep
				if string.sub(n, 1, 5) == "Skin_" then
					keep = not table.find(skin[n] or {}, outfit.name)
				elseif string.sub(n, 1, 6) == "Cloth_" or string.sub(n, 1, 5) == "Hair_" then
					keep = n == "Cloth_" .. outfit.name or string.sub(n, 1, #outfit.name + 7) == "Cloth_" .. outfit.name .. "_" or (hair ~= nil and n == "Hair_" .. hair)
					if keep and ((opts.noHat and isHat(n)) or isHelmet(n)) then
						keep = false
					end
				else
					keep = true
				end
				if not keep then
					c:Destroy()
				end
			end
		end
	end
	d:SetAttribute("Human", true)
	d:SetAttribute("Char", char)
	d:SetAttribute("Outfit", outfit.name)
	d:SetAttribute("Hair", hair or "")
	return outfit
end

-- opts: outfit (ชื่อชุด), hair, teen (true = ชุดสายแว้นเท่านั้น / false = ไม่เอาชุดสายแว้น), umbrella, noHelmet,
--       dance (ชื่อท่าเต้นตอนแกว่ง เช่น "ramwong", "wan_bounce")
function HumanNPC.Build(opts: { [string]: any }): Model
	if not HumanNPC.Available(opts.char) then
		opts = table.clone(opts)
		if opts.char == "human_ajarn_dam" then
			opts.char = "human_elder_male"
			opts.outfit = nil
			opts.hair = "bald_grey"
		else
			opts.char = DEFAULT_CHAR
		end
	end
	local char = opts.char or DEFAULT_CHAR
	local tpl = template(char) :: Model
	local m = Instance.new("Model")
	m.Name = "Walker"
	local root = marker(m, "Root", Vector3.new(1, 0.2, 1), Vector3.zero)
	m.PrimaryPart = root

	local d = tpl:Clone()
	d.Name = "DriverNPC"
	d:PivotTo(CFrame.new())
	local outfit = HumanNPC.Dress(d, opts)

	-- หัว / อก: ชิ้นล่องหนให้โค้ดเดิมใช้หาตำแหน่ง
	local hb = bone(d, "head")
	local cb = bone(d, "chest")
	marker(d, "Head", Vector3.new(1, 1.1, 1), (if hb then hb.WorldPosition else Vector3.new(0, 5.5, 0)) + Vector3.new(0, 0.55, 0))
	marker(d, "Torso", Vector3.new(1.6, 1.6, 0.9), if cb then cb.WorldPosition + Vector3.new(0, 0.3, 0) else Vector3.new(0, 4.4, 0))
	d.Parent = m

	local ac = d:FindFirstChildOfClass("AnimationController")
	local animator = ac and ac:FindFirstChildOfClass("Animator")
	rigs[m] = {
		animators = if animator then { animator } else {},
		tracks = {},
		current = nil,
		overlays = {},
		skirt = outfit.skirt == true,
		dance = opts.dance,
		char = char,
	}
	-- ท่าอารมณ์ / หน้าตา / กะพริบตา (shared/HumanEmotes, client/HumanEmotesRunner)
	-- เฉพาะ human_base: ชุดภาพหน้า (HumanFaceSets) ทำบนผิวของ human_base ใส่ตัวอื่นแล้วหน้าเพี้ยน
	if char == DEFAULT_CHAR then
		game:GetService("CollectionService"):AddTag(m, "HumanEmote")
	end
	-- ชั้นมีชีวิต (shared/NpcLife ใน client/HumanEmotesRunner): ทุกแบบตัว ไม่ใช่แค่ human_base
	--   ติดที่ตัวที่มีกระดูก (DriverNPC) ไม่ใช่ Walker: SeatIn ย้าย DriverNPC เข้ารถแล้วลบ Walker ทิ้ง
	game:GetService("CollectionService"):AddTag(d, "HumanLife")
	return m
end

-- ให้ชาวบ้านนั่งขับรถ: สร้างตัว วางสะโพก (กระดูก hips) ที่ hip แล้วย้าย DriverNPC เข้าไปในรถ
-- (โค้ดผีหา vehicle.DriverNPC ได้เหมือนเดิม) ท่า = clip ("drive_car" / "ride_moto" / "drive_tuktuk" / "ride_bicycle")
-- เล่นท่าเองเมื่อรถเข้า Workspace คืน nil ถ้าไม่มีแม่แบบหรือท่านี้ยังไม่ได้ publish
-- IK: ดึงมือ/เท้าของคนขับไปที่จุดบนรถ (แฮนด์ / พวงมาลัย / ที่พักเท้า) ทับท่าขับที่เล่นอยู่
--   จุดเป้าเป็น Attachment ในชิ้นล่องหน "IKTargets" ใน DriverNPC (ขยับไปกับรถเอง)
--   pole = ทิศที่ศอก/เข่าหันไป (ศอกออกข้างลง, เข่าขึ้นหน้า)
type IKTarget = { pos: Vector3, pole: Vector3 }
local function addIK(d: Model, targets: { [string]: IKTarget })
	local ac = d:FindFirstChildOfClass("AnimationController")
	if not ac then
		return
	end
	local holder = Instance.new("Part")
	holder.Name = "IKTargets"
	holder.Size = Vector3.new(0.2, 0.2, 0.2)
	holder.Transparency = 1
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.CFrame = d:GetPivot()
	holder.Parent = d
	local chains = {
		handL = { "upper_arm.L", "hand.L" },
		handR = { "upper_arm.R", "hand.R" },
		footL = { "thigh.L", "foot.L" },
		footR = { "thigh.R", "foot.R" },
	}
	for key, t in pairs(targets) do
		local ch = chains[key]
		local root, tip = ch and bone(d, ch[1]), ch and bone(d, ch[2])
		if root and tip then
			-- ใส่ Parent ก่อนตั้ง WorldPosition (Attachment ที่ยังไม่มี parent จะเก็บเป็นค่าเทียบศูนย์โลก)
			local a = Instance.new("Attachment")
			a.Name = key
			a.Parent = holder
			a.WorldPosition = t.pos
			local pole = Instance.new("Attachment")
			pole.Name = key .. "Pole"
			pole.Parent = holder
			pole.WorldPosition = t.pole
			local ik = Instance.new("IKControl")
			ik.Name = "IK_" .. key
			ik.Type = Enum.IKControlType.Position
			ik.ChainRoot = root
			ik.EndEffector = tip
			ik.Target = a
			ik.Pole = pole
			ik.Weight = 1
			ik.Parent = ac
		end
	end
end

-- ---------------------------------------------------------------- นั่งให้มือถึงแฮนด์ (ผู้ใช้ 2026-11-08: บางตัวแอ่น / มือไม่จับมอไซ)
-- วัดใน Studio (DevCommand): แฮนด์มอไซค์/ตุ๊กตุ๊กอยู่หน้าสะโพก ~2.6 studs แต่แขนยาวแค่ 1.7-1.9
--   -> ต้องเอื้อม 131-151% ของแขน IK ดึงแขนเหยียดตึงแล้วก็ยังไม่ถึง (ป้าแช่มแขนสั้นสุดห่างสุด)
--   ท่าของตัวเอง (build_anims ของแต่ละตัว) ต่างจากท่าที่ยืม human_base แค่ ~0.1 stud ไม่ใช่สาเหตุ
-- แก้: โน้มทั้งตัวไปหน้ารอบข้อสะโพก + เลื่อนไปหน้านิด จนหัวไหล่ห่างแฮนด์ไม่เกิน REACH ของความยาวแขน
--   (ขาไม่เพี้ยน: IK เท้าดึงเท้ากลับไปที่พักเท้าเอง)
-- หัวไหล่ซ้าย (กระดูก upper_arm.L) ตอนเล่นท่าขับ ในกรอบสะโพก (+X ขวา, +Y ขึ้น, -Z หน้า) วัดใน Studio 2026-11-08
local SHOULDER_POSED: { [string]: { [string]: Vector3 } } = {
	human_base = { ride_moto = Vector3.new(-0.62, 1.79, -0.28), drive_tuktuk = Vector3.new(-0.62, 1.82, -0.09), drive_car = Vector3.new(-0.62, 1.82, -0.06) },
	human_female = { ride_moto = Vector3.new(-0.56, 1.65, -0.28), drive_tuktuk = Vector3.new(-0.56, 1.68, -0.10), drive_car = Vector3.new(-0.56, 1.68, -0.08) },
	human_elder_male = { ride_moto = Vector3.new(-0.62, 1.79, -0.28), drive_tuktuk = Vector3.new(-0.62, 1.82, -0.09), drive_car = Vector3.new(-0.62, 1.82, -0.06) },
	human_elder_female = { ride_moto = Vector3.new(-0.56, 1.65, -0.28), drive_tuktuk = Vector3.new(-0.56, 1.68, -0.10), drive_car = Vector3.new(-0.56, 1.68, -0.08) },
}
local REACH = 0.97 -- ระยะหัวไหล่-แฮนด์ ไม่เกินเท่านี้ของแขน (ขี่มอไซค์แขนเกือบเหยียด งอนิดเดียว)
local MAX_LEAN = 24 -- องศา โน้มเพิ่มได้สูงสุด (เลื่อนไปหน้าก่อน โน้มแต่พอดี: ลุง ~12° หนุ่ม ~17° ป้าแช่มแขนสั้นสุด ~24°)
local MAX_SHIFT = 0.3 -- studs เลื่อนไปหน้าได้สูงสุด (มากกว่านี้ต้นขาจมตัวรถ)
local armLen: { [string]: number } = {}
local function armLength(char: string): number?
	if armLen[char] then
		return armLen[char]
	end
	local tpl = template(char)
	local a, f, h = tpl and bone(tpl, "upper_arm.L"), tpl and bone(tpl, "forearm.L"), tpl and bone(tpl, "hand.L")
	if not (a and f and h) then
		return nil
	end
	local n = (f.WorldPosition - a.WorldPosition).Magnitude + (h.WorldPosition - f.WorldPosition).Magnitude
	armLen[char] = n
	return n
end
-- คืนสะโพกใหม่ (โน้ม + เลื่อน) ที่ทำให้มือทั้งสองข้างถึงแฮนด์ ถ้าถึงอยู่แล้วคืนค่าเดิม
function HumanNPC.FitReach(char: string, clip: string, hip: CFrame, targets: { [string]: IKTarget }): (CFrame, number, number)
	local sh = SHOULDER_POSED[char] and SHOULDER_POSED[char][clip]
	local arm = armLength(char)
	if not (sh and arm) then
		return hip, 0, 0
	end
	local pairsList = {}
	for key, sx in pairs({ handL = 1, handR = -1 }) do
		local t = targets[key]
		if t then
			table.insert(pairsList, { Vector3.new(sh.X * sx, sh.Y, sh.Z), hip:PointToObjectSpace(t.pos) })
		end
	end
	if #pairsList == 0 then
		return hip, 0, 0
	end
	local best, bestCost, fallback, fallbackWorst = nil, math.huge, nil, math.huge
	for si = 0, math.floor(MAX_SHIFT / 0.05 + 0.5) do
		for th = 0, MAX_LEAN do
			local x = CFrame.new(0, 0, -si * 0.05) * CFrame.Angles(-math.rad(th), 0, 0)
			local worst = 0
			for _, pr in ipairs(pairsList) do
				worst = math.max(worst, (x:PointToWorldSpace(pr[1]) - pr[2]).Magnitude / arm)
			end
			local cost = si * 0.05 * 0.25 + math.rad(th) -- เลื่อนถูกกว่าโน้ม (โน้มมากดูหลังค่อม)
			if worst <= REACH and cost < bestCost then
				best, bestCost = { si * 0.05, th }, cost
			end
			if worst < fallbackWorst then
				fallback, fallbackWorst = { si * 0.05, th }, worst
			end
		end
	end
	local pick = best or fallback :: { number }
	return hip * CFrame.new(0, 0, -pick[1]) * CFrame.Angles(-math.rad(pick[2]), 0, 0), pick[1], pick[2]
end

function HumanNPC.SeatIn(vehicle: Model, hip: CFrame, clip: string, opts: { [string]: any }?, targets: { [string]: IKTarget }?): Model?
	local ch = (opts or {} :: any).char
	if not (template(ch) and animIds(ch)[clip]) then
		return nil
	end
	local o = table.clone(opts or {})
	o.noHelmet = if o.noHelmet == nil then false else o.noHelmet
	local w = HumanNPC.Build(o)
	local d = w:FindFirstChild("DriverNPC") :: Model
	local hb = bone(d, "hips")
	local hipRel = if hb then d:GetPivot():PointToObjectSpace(hb.WorldPosition) else Vector3.new(0, 3.1, 0)
	if targets then
		local fitted, shift, lean = HumanNPC.FitReach((rigs[w] and rigs[w].char) or DEFAULT_CHAR, clip, hip, targets)
		hip = fitted
		d:SetAttribute("SeatShift", shift) -- (ดูค่าใน Studio ตอนทดสอบ)
		d:SetAttribute("SeatLean", lean)
	end
	d:SetAttribute("SeatClip", clip) -- client/RiderMotion: มอไซค์ 2 ล้อ = เอาเท้าลงตอนจอด
	d:PivotTo(hip * CFrame.new(-hipRel))
	if targets then
		addIK(d, targets)
	end
	local old = vehicle:FindFirstChild("DriverNPC")
	if old then
		old:Destroy()
	end
	d.Parent = vehicle
	rigs[vehicle] = rigs[w]
	rigs[w] = nil
	rigs[vehicle].seated = clip
	w:Destroy()
	task.spawn(function()
		local t0 = os.clock()
		-- รถยังไม่ถูกวางลงฉากตอนสร้าง: รอจนตัวคนขับอยู่ใน Workspace (ถูกลบไปก่อน = เลิกรอ)
		while d.Parent and not d:IsDescendantOf(workspace) and os.clock() - t0 < 60 do
			task.wait(0.2)
		end
		if d:IsDescendantOf(workspace) then
			HumanNPC.Play(vehicle, clip)
		end
	end)
	return d
end

function HumanNPC.Is(m: Instance): boolean
	return rigs[m :: Model] ~= nil
end

-- ท่ายืน: สุ่มต่อตัว 1 ใน 2 แบบ (mocap 2026-11-09) เฉพาะแบบที่ตัวละครนี้มีของตัวเอง
--   (ตัด idle_look และ idle_bored ออกตามที่ผู้ใช้สั่ง 2026-11-19: ท่าหันตัวบิดซ้าย-ขวาแรงทำให้แกลลอนในมือลูกค้าเดินเท้าลอยตามมือไม่ทัน)
--   (animIds เติมท่าที่ขาดจาก human_base: คนแก่จะได้ท่ายืนของผู้ชายหนุ่ม -> ไม่เอา) · ชื่อท่ายังเป็น "idle" ทุกที่ เปลี่ยนแค่ id
local IDLE_VARIANTS = { "idle", "idle_weight", "idle_old" }
local function idleIdOf(rig: Rig, ids: { [string]: string }): string?
	if rig.idleAlt == nil then
		local shared = ReplicatedStorage:FindFirstChild("Shared")
		local mod = shared and shared:FindFirstChild("HumanAnimIds")
		local c = if rig.char then (ANIM_CHAR_OF[rig.char] or rig.char) else DEFAULT_CHAR
		local own = if mod then ((require(mod :: ModuleScript) :: any)[c] or {}) else {}
		local opts = {}
		for _, v in ipairs(IDLE_VARIANTS) do
			if own[v] then
				table.insert(opts, v)
			end
		end
		rig.idleAlt = if #opts > 0 then opts[math.random(1, #opts)] else "idle"
	end
	return ids[rig.idleAlt :: string] or ids.idle
end

local function track(rig: Rig, animator: Animator, clip: string): AnimationTrack?
	local t = rig.tracks[animator]
	if not t then
		t = {}
		rig.tracks[animator] = t
	end
	if t[clip] == nil then
		local ids = animIds(rig.char)
		local id = ids[clip]
		if clip == "idle" then
			id = idleIdOf(rig, ids)
		end
		if not id or not animator:IsDescendantOf(workspace) then
			return nil
		end
		local a = Instance.new("Animation")
		a.AnimationId = id
		local tr = animator:LoadAnimation(a)
		tr.Looped = true
		t[clip] = tr
		-- โหลดท่ายืน/เดินไว้ล่วงหน้าตั้งแต่ครั้งแรก: ท่าที่ยังโหลดไม่เสร็จเล่นไม่ออก ตัวจะกลับเป็นท่า A แวบหนึ่ง
		for _, c in ipairs({ "idle", "walk", "walk_skirt", "walk_base", "run_skirt" }) do
			if t[c] == nil and ids[c] then
				local pa = Instance.new("Animation")
				pa.AnimationId = if c == "idle" then (idleIdOf(rig, ids) or ids[c]) else ids[c]
				local ptr = animator:LoadAnimation(pa)
				ptr.Looped = true
				t[c] = ptr
			end
		end
	end
	return t[clip]
end

-- เริ่มท่า tr แล้วค่อยหยุดท่าอื่น (ไม่รวมท่าซ้อน เช่น ถือร่ม) ถ้า tr ยังโหลดไม่เสร็จ ให้ท่าเดิมเล่นต่อจนกว่าจะพร้อม
local DESYNC = { idle = true, ride_moto = true, drive_car = true, drive_tuktuk = true, sit = true }
local function swapTo(rig: Rig, an: Animator, clip: string, tr: AnimationTrack, speed: number?)
	local function go()
		if rig.current ~= clip then
			return -- ระหว่างรอโหลด มีคำสั่งท่าอื่นมาแทนแล้ว
		end
		-- ท่ายืน/นั่งวนลูป: เร็วช้าต่างกันนิด ไม่ให้ทุกตัวหายใจ/หันหัวพร้อมกันเป๊ะ (ดูเป็นหุ่น)
		--   ⚠️ ห้ามตั้ง TimePosition ฝั่ง server หลัง Play: ฝั่ง client เริ่มท่าที่ 0 แล้วค่อยกระโดดตอนค่ามาถึง = ตัวกระตุก (ทดสอบ 2026-11-08)
		local desync = DESYNC[clip] == true
		local sp = (speed or 1) * (if desync then 0.88 + math.random() * 0.24 else 1)
		tr:Play(0.25, 1, sp)
		for name, other in pairs(rig.tracks[an]) do
			if name ~= clip and not rig.overlays[name] and other.IsPlaying then
				other:Stop(0.25)
			end
		end
	end
	if tr.Length > 0 then
		go()
	else
		task.spawn(function()
			local t0 = os.clock()
			while tr.Length == 0 and os.clock() - t0 < 5 do
				task.wait(0.05)
			end
			go()
		end)
	end
end

-- เล่นท่า (ทั้งตัวจริงและร่างผีซ้อน) speed = ความเร็วท่า
function HumanNPC.Play(m: Model, clip: string, speed: number?)
	local rig = rigs[m]
	if not rig then
		return
	end
	if rig.current == clip then
		if speed then
			for _, an in ipairs(rig.animators) do
				local tr = track(rig, an, clip)
				if tr then
					tr:AdjustSpeed(speed)
				end
			end
		end
		return
	end
	local played = false
	local prev = rig.current
	rig.current = clip
	m:SetAttribute("Clip", clip) -- client/HumanEmotesRunner + shared/NpcLife: ผี/ท่านอน ไม่เติมชั้นมีชีวิต
	for _, an in ipairs(rig.animators) do
		local tr = track(rig, an, clip)
		if tr then
			swapTo(rig, an, clip, tr, speed)
			played = true
			-- ท่าซ้อนที่สั่งไว้ตอนยังไม่อยู่ใน Workspace (เช่น ถือร่มตั้งแต่สร้าง) เริ่มตรงนี้
			for ov in pairs(rig.overlays) do
				local otr = track(rig, an, ov)
				if otr and not otr.IsPlaying then
					otr.Priority = Enum.AnimationPriority.Action
					otr:Play(0.25)
				end
			end
		end
	end
	-- ยังไม่อยู่ใน Workspace (โหลดท่าไม่ได้) = ยังไม่นับว่าเล่น ครั้งหน้าจะลองใหม่
	if not played then
		rig.current = prev
	end
end

-- ท่าซ้อน (ขยับแค่แขน/ตัวบน เล่นทับท่าเดิน/ยืน): "hold_umbrella" มือขวา, "carry_gallon" มือซ้าย,
-- "hold_flashlight" มือซ้าย, "pray" สองมือ  on = false เลิกถือ
-- เรียกก่อนเอาเข้า Workspace ได้: จะเริ่มเล่นพร้อมท่าแรก
function HumanNPC.Hold(m: Model, clip: string, on: boolean)
	local rig = rigs[m]
	if not rig then
		return
	end
	if clip == "pray" and on then
		-- พนมมือ: มือต้องว่าง เลิกถือทุกอย่างก่อน
		for other in pairs(rig.overlays) do
			if other ~= "pray" then
				HumanNPC.Hold(m, other, false)
			end
		end
	end
	rig.overlays[clip] = on or nil
	for _, an in ipairs(rig.animators) do
		local tr = track(rig, an, clip)
		if tr then
			tr.Priority = Enum.AnimationPriority.Action
			if on and not tr.IsPlaying then
				tr:Play(0.25)
			elseif not on and tr.IsPlaying then
				tr:Stop(0.25)
			end
		end
	end
end

-- เดินเร็วสุดที่ท่ายังดูเป็นธรรมชาติ (เท้าไม่ไถล) ของตัวนี้ (nil = ไม่จำกัด / ไม่ใช่คนแบบมีกระดูก)
--   คนแก่ใส่ผ้านุ่ง: ก้าวสั้นมาก สั่งเดิน 7 studs/วินาทีจะซอยเท้าถี่จนดูไม่ออกว่าเดิน -> Pedestrian.WalkTo เดินช้าลงเอง
function HumanNPC.PaceLimit(m: Model): number?
	local rig = rigs[m]
	if not rig or rig.seated then
		return nil
	end
	local nat = NATURAL[rig.char] or NATURAL.human_base
	if rig.skirt then
		local best = 0
		for _, c in ipairs(GAITS_SKIRT) do
			best = math.max(best, nat[c] or 0)
		end
		return if best > 0 then best * 1.7 else nil
	end
	-- ท่าเดิน mocap (2026-11-09): เดินได้เร็วสุดเท่าที่ท่าเดิน mocap ยังดูเป็นธรรมชาติ (เร่งไม่เกิน MAX_CLIP_RATE)
	--   เดิมคิดจากท่าวิ่ง -> คนเดินถนน 7 studs/วิ เร็วเกินท่าเดิน mocap ของคนแก่ (1.1) / ผู้หญิง (3.5) เกมเลยสลับไปท่าเดินสูตรเดิม (walk_base) ที่แข็ง
	--   คนแก่จึงเดินช้า ~1.9 studs/วิ (สมจริง) · คูณ 0.98 กันปัดเศษแล้วเกิน MAX_CLIP_RATE (เกินนิดเดียว SetMoving ก็สลับไปท่าเดิม)
	local w = nat.walk or WALK_CLIP_SPEED
	return w * MAX_CLIP_RATE * 0.98
end

-- เดิน / ยืน (speed = studs ต่อวินาทีที่ตัวเลื่อนจริง)
function HumanNPC.SetMoving(m: Model, moving: boolean, speed: number?)
	local rig = rigs[m]
	if not rig then
		return
	end
	if rig.seated then
		HumanNPC.Play(m, rig.seated)
		return
	end
	if moving then
		local spd = speed or WALK_CLIP_SPEED
		local nat = NATURAL[rig.char] or NATURAL.human_base
		local list = if rig.skirt then GAITS_SKIRT else GAITS
		local clip, rate = list[#list], 1
		for _, c in ipairs(list) do
			local r = spd / (nat[c] or WALK_CLIP_SPEED)
			if r <= MAX_CLIP_RATE then
				clip, rate = c, r
				break
			end
			clip, rate = c, r
		end
		-- เปลี่ยนท่าบ่อยๆ ตอนความเร็วก้ำกึ่งดูกระตุก: ท่าเดิมยังใช้ได้ (ไม่เร่งเกิน 2.2) ใช้ต่อ
		local cur = rig.current
		if cur and cur ~= clip and table.find(list, cur) then
			local r = spd / (nat[cur] or WALK_CLIP_SPEED)
			if r >= 0.6 and r <= 2.2 then
				clip, rate = cur, r
			end
		end
		HumanNPC.Play(m, clip, math.clamp(rate, 0.5, 2.2))
	else
		HumanNPC.Play(m, "idle")
	end
end

-- แกว่ง/เต้นตามขบวน (Pedestrian.Pose): a ~= 0 = กำลังขยับ
function HumanNPC.Pose(m: Model, a: number)
	local rig = rigs[m]
	if not rig then
		return
	end
	if rig.seated then
		HumanNPC.Play(m, rig.seated)
		return
	end
	if a ~= 0 and rig.dance then
		HumanNPC.Play(m, rig.dance)
	else
		HumanNPC.SetMoving(m, a ~= 0)
	end
end

-- ร่างผีของชาวบ้านแต่ละแบบ (แม่แบบใน ServerStorage.GhostTemplates กระดูก 52 ท่อนชุดเดียวกับ HumanTemplates)
-- ท่าของชาวบ้าน (เดิน ยืน ขับรถ) จึงเล่นบนร่างผีได้ตรงกันทุกท่อน
local GHOST_BODY: { [string]: { string } } = {
	human_base = { "ghost_funeral_man", "ghost_shroud" },
	human_female = { "ghost_funeral_woman", "ghost_mirror", "ghost_tani" },
	human_elder_male = { "ghost_funeral_elder_man" },
	human_elder_female = { "ghost_funeral_elder_woman" },
	human_child = { "ghost_child" },
	human_ajarn_dam = { "ghost_funeral_elder_man" },
	burned = { "ghost_burned" },
}

local function ghostBody(char: string, d: Model): Model?
	local f = ServerStorage:FindFirstChild("GhostTemplates")
	local names = GHOST_BODY[char] or GHOST_BODY[DEFAULT_CHAR]
	local pool = {}
	for _, n in ipairs(names) do
		if f and f:FindFirstChild(n) then
			table.insert(pool, n)
		end
	end
	if #pool == 0 then
		return nil
	end
	local g = ((f :: Instance):FindFirstChild(pool[math.random(#pool)]) :: Model):Clone()
	local gRoot = g:FindFirstChild("RootPart") :: BasePart?
	local dRoot = d:FindFirstChild("RootPart") :: BasePart?
	if not (gRoot and dRoot) then
		g:Destroy()
		return nil
	end
	-- วางให้กระดูกรากทับกระดูกรากของตัวจริงพอดี (ท่าเดียวกัน = ทับกันทั้งตัว)
	g:PivotTo(dRoot.CFrame * gRoot.CFrame:ToObjectSpace(g:GetPivot()))
	for _, x in ipairs(g:GetDescendants()) do
		if x:IsA("BasePart") then
			x.Anchored = true
			x.CanCollide = false
			x.CanTouch = false
			x.CanQuery = false
		end
	end
	-- มือ/เท้าจับแฮนด์ / พวงมาลัย / ที่พักเท้าเหมือนตัวจริง: IK ชุดเดียวกัน ชี้ไปที่กระดูกของร่างผี
	local dac = d:FindFirstChildOfClass("AnimationController")
	local gac = g:FindFirstChildOfClass("AnimationController")
	if dac and gac then
		for _, ik in ipairs(dac:GetChildren()) do
			if ik:IsA("IKControl") and ik.ChainRoot and ik.EndEffector then
				local root, tip = bone(g, ik.ChainRoot.Name), bone(g, ik.EndEffector.Name)
				if root and tip then
					local c = ik:Clone()
					c.ChainRoot = root
					c.EndEffector = tip
					c.Parent = gac
				end
			end
		end
	end
	return g
end

-- ร่างผีซ้อน (เห็นเฉพาะตอนพนมมือ) เล่นท่าเดียวกับตัวจริง
--   kind = "ghost" (ร่างผีจริง) | "twist" (ร่างผี + หัวหันกลับ 180°) | "pale" (สำเนาตัวจริง ผิวซีดเขียว)
--        | "burned" (ศพไฟคลอก) | "backfeet" (สำเนาตัวจริง เท้ากลับหลัง) | "shadow" (เงาดำสนิท + ตาขาวเรืองแสง)
--        | "faceless" (ใบหน้าเรียบเกลี้ยงไร้ตาจมูกปาก) | "headless_carry" (ไร้หัวบนบ่า — ใช้คู่หัวที่ถือแทนแกลลอน)
--   คืนค่า (ร่างผี, รายชื่อชิ้นของตัวจริงที่ต้องซ่อนตอนพนมมือ)
function HumanNPC.MakeDouble(m: Model, kind: string): (Model?, { Instance })
	local rig = rigs[m]
	local d = m:FindFirstChild("DriverNPC") :: Model?
	if not (rig and d) then
		return nil, {}
	end
	local real: { Instance } = {}
	for _, c in ipairs(d:GetChildren()) do
		if c:IsA("MeshPart") then
			table.insert(real, c)
		end
	end
	-- ร่างผีจริง (เฉพาะ kind == "ghost" หรือ "burned"): ผีจากแม่แบบผีที่กระดูกชุดเดียวกับชาวบ้าน (ServerStorage.GhostTemplates) ซ้อนทับตัวจริง
	-- ส่วน "twist" (คอบิด 180°) และ "pale" ใช้สำเนาโมเดลคนเดิมของลูกค้า (d:Clone())
	local double = if kind == "ghost" then ghostBody(rig.char, d) elseif kind == "burned" then ghostBody("burned", d) else nil
	if double and kind == "ghost" then
		-- พนมมือแล้วต้องรู้ทันทีว่าเป็นผี (ผู้ใช้ 2026-11-06: ร่างผีชุดขาวดูเหมือนคนธรรมดา สวดนานก็ไม่รู้ว่าผี)
		-- ผิวซีดเขียวแบบศพ ตัวโปร่งจางๆ แสงเย็นเรืองรอบตัว (ไม่มีขอบแดงเรือง: ผู้ใช้เอาออกแล้ว 2026-11-05)
		for _, c in ipairs(double:GetChildren()) do
			if c:IsA("MeshPart") then
				-- ทึบทั้งตัวทุกแบบ: ร่างโปร่งแสง Roblox เรียงลำดับวาดผิด หัววาดทับผม = ผมเหมือนหลุดลอยอยู่หลังหัว
				-- (twist ทึบตั้งแต่ 2026-11-07, ghost ทึบตาม 2026-11-13 ผู้ใช้: ผีตานีผมหลุดหัวตลอด) ความเป็นผีดูจากผิวซีดเขียว + แสงเรือง
				c.Transparency = 0
				if c.Name == "Body" or c.Name == "BodyHead" or string.sub(c.Name, 1, 5) == "Skin_" then
					local sa = c:FindFirstChildOfClass("SurfaceAppearance")
					if sa then
						pcall(function()
							(sa :: any).Color = Color3.fromRGB(150, 172, 160)
						end)
					else
						c.Color = Color3.fromRGB(150, 172, 165)
					end
				end
			end
		end
		local gRoot = double:FindFirstChild("RootPart") :: BasePart?
		if gRoot then
			local a = Instance.new("Attachment")
			a.Position = gRoot.CFrame:PointToObjectSpace(d:GetPivot().Position + Vector3.new(0, 3.2, 0))
			a.Parent = gRoot
			local l = Instance.new("PointLight")
			l.Color = Color3.fromRGB(170, 215, 200)
			l.Range = 9
			l.Brightness = 0.8
			l.Shadows = false
			l.Parent = a
		end
	end
	if not double then
		-- ต้อง Clone ทั้งโมเดลในครั้งเดียว: ประกอบใหม่จากชิ้นที่ Clone ทีละชิ้น ผิวจะไม่ผูกกับกระดูกของร่างใหม่ (ค้างท่า A-pose)
		double = d:Clone()
		CollectionService:RemoveTag(double, "HumanLife")
		CollectionService:RemoveTag(double, "HumanEmote")
		for _, c in ipairs((double :: Model):GetChildren()) do
			if c.Name == "Head" or c.Name == "Torso" or c.Name == "GhostDouble" then
				c:Destroy()
			end
		end
		for _, x in ipairs((double :: Model):GetDescendants()) do
			if x:IsA("BasePart") then
				x.Anchored = true
				x.CanCollide = false
				x.CanTouch = false
				x.CanQuery = false
			end
		end
		-- ผูก IKControl ของร่างที่ Clone ให้ชี้ไปที่กระดูกของตัวเอง (มือจับแฮนด์ / เท้าวางที่พักเท้าเหมือนตัวจริง)
		local gac = (double :: Model):FindFirstChildOfClass("AnimationController")
		if gac then
			for _, ik in ipairs(gac:GetChildren()) do
				if ik:IsA("IKControl") and ik.ChainRoot and ik.EndEffector then
					local rootB, tipB = bone(double :: Model, ik.ChainRoot.Name), bone(double :: Model, ik.EndEffector.Name)
					if rootB and tipB then
						ik.ChainRoot = rootB
						ik.EndEffector = tipB
					end
				end
			end
		end
	end
	assert(double)
	double.Name = "GhostDouble"
	if kind == "twist" then
		double:SetAttribute("NeckTwist", true)
		-- บิดคอ 2 ท่อน (neck + head) รวม 180° พร้อมหักพับเอียงข้างแบบคอหัก (ไม่หมุนท่อนเดียว 180° ไม่งั้นคอจะบิดแฟบเป็นเกลียว)
		local nb = bone(double, "neck")
		local hb = bone(double, "head")
		local rNeck = CFrame.Angles(0, math.rad(75), 0) * CFrame.Angles(math.rad(8), 0, math.rad(20))
		local rTotal = CFrame.Angles(0, math.pi, 0) * CFrame.Angles(math.rad(16), 0, math.rad(38))
		local rHead = if nb then rNeck:Inverse() * rTotal else rTotal
		if nb then
			nb.CFrame = nb.CFrame * rNeck
		end
		if hb then
			hb.CFrame = hb.CFrame * rHead
		end
		-- กดสีผิวให้ซีดหม่นแบบศพคอหัก (เสื้อผ้าและทรงผมใช้ของชาวบ้านคนเดิม)
		for _, c in ipairs(double:GetChildren()) do
			if c:IsA("MeshPart") and (string.sub(c.Name, 1, 4) == "Body" or string.sub(c.Name, 1, 5) == "Lower" or string.sub(c.Name, 1, 5) == "Skin_") then
				local sa = c:FindFirstChildOfClass("SurfaceAppearance")
				if sa then
					pcall(function()
						(sa :: any).Color = Color3.fromRGB(165, 180, 168)
					end)
				else
					c.Color = Color3.fromRGB(165, 180, 168)
				end
			end
		end
	elseif kind == "burned" then
		-- ศพไฟคลอก (Anomaly_BurnedCorpse): พื้นผิวรอยไหม้เกรียมสีแดง ZombieBurn + ควันดำลอยกรุ่น + แสงถ่านไฟคุสีส้ม
		local BURN_TEX = "rbxassetid://108896651911486"
		for _, c in ipairs(double:GetChildren()) do
			if c:IsA("MeshPart") then
				if c.Name == "BodyHead" or c.Name == "BodyUpper" or c.Name == "BodyLower" or c.Name == "Body" or string.sub(c.Name, 1, 5) == "Skin_" then
					for _, sub in ipairs(c:GetChildren()) do
						if sub:IsA("SurfaceAppearance") then
							sub:Destroy()
						end
					end
					c.TextureID = BURN_TEX
					c.Color = Color3.fromRGB(220, 185, 175)
					c.Material = Enum.Material.Slate
					c.Transparency = 0
				elseif string.sub(c.Name, 1, 7) == "Outfit_" or string.sub(c.Name, 1, 5) == "Hair_" or string.sub(c.Name, 1, 8) == "Glasses_" then
					c:Destroy()
				end
			end
		end
		local gRoot = double:FindFirstChild("RootPart") :: BasePart?
		if gRoot then
			local a = Instance.new("Attachment")
			a.Position = gRoot.CFrame:PointToObjectSpace(d:GetPivot().Position + Vector3.new(0, 3.0, 0))
			a.Parent = gRoot
			local l = Instance.new("PointLight")
			l.Color = Color3.fromRGB(255, 85, 30)
			l.Range = 8
			l.Brightness = 0.85
			l.Shadows = false
			l.Parent = a
			local smoke = Instance.new("ParticleEmitter")
			smoke.Name = "CharSmoke"
			smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
			smoke.Color = ColorSequence.new(Color3.fromRGB(22, 18, 16))
			smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1.65) })
			smoke.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.9),
				NumberSequenceKeypoint.new(0.25, 0.55),
				NumberSequenceKeypoint.new(1, 1),
			})
			smoke.Lifetime = NumberRange.new(1.2, 2.0)
			smoke.Rate = 7
			smoke.Speed = NumberRange.new(1.1, 2.0)
			smoke.SpreadAngle = Vector2.new(18, 18)
			smoke.LightInfluence = 0.6
			smoke.Parent = a
		end
	elseif kind == "backfeet" then
		-- ผีเท้ากลับหลัง (Anomaly_BackFeet): หมุนกระดูกเท้าสองข้าง 180° รอบแกนตั้งที่ข้อเท้า ปลายเท้าชี้ไปข้างหลัง ส้นชี้ไปข้างหน้า
		-- (แก้ที่ Bone.CFrame เหมือนคอบิด: ท่าเดิน/ยืนที่เล่นทับยังขยับเท้าตามปกติ แต่กลับด้าน) ที่เหลือเหมือนตัวจริงทุกอย่าง
		for _, n in ipairs({ "foot.L", "foot.R" }) do
			local fb = bone(double, n)
			if fb then
				local upLocal = fb.WorldCFrame:VectorToObjectSpace(Vector3.yAxis)
				fb.CFrame = fb.CFrame * CFrame.fromAxisAngle(upLocal, math.pi)
			end
		end
	elseif kind == "shadow" then
		-- คนเงาดำ (Anomaly_Shadow): เงาดำสนิททั้งตัว (ทึบสนิท Transparency = 0 ไม่โปร่งแสงกันหัวทับผม) + ตาเรืองสีขาวอมฟ้า 2 ดวงยึดตามกระดูกหัว
		double:SetAttribute("ShadowDouble", true)
		local shadowColor = Color3.fromRGB(8, 8, 10)
		for _, c in ipairs(double:GetChildren()) do
			if c:IsA("MeshPart") and c.Name ~= "RootPart" then
				for _, sub in ipairs(c:GetChildren()) do
					if sub:IsA("SurfaceAppearance") then
						sub:Destroy()
					end
				end
				c.TextureID = ""
				c.Color = shadowColor
				c.Material = Enum.Material.SmoothPlastic
				c.Transparency = 0
			end
		end
		local hb = bone(double, "head")
		if hb then
			local bh = double:FindFirstChild("BodyHead") :: BasePart?
			local eyeY, eyeZ, eyeHalfX = 0.41, -0.39, 0.125
			if bh then
				local bhCenter = hb.WorldCFrame:PointToObjectSpace(bh.Position)
				local bhSize = bh.Size
				eyeY = bhCenter.Y + bhSize.Y * 0.10
				eyeZ = bhCenter.Z - bhSize.Z * 0.42
				eyeHalfX = math.clamp(bhSize.X * 0.20, 0.10, 0.16)
			end
			local eyeColor = Color3.fromRGB(220, 238, 255)
			local hcf = hb.WorldCFrame
			for _, spec in ipairs({ { name = "ShadowEyeL", side = -1 }, { name = "ShadowEyeR", side = 1 } }) do
				local off = Vector3.new(spec.side * eyeHalfX, eyeY, eyeZ)
				local eye = Instance.new("Part")
				eye.Name = spec.name
				eye.Shape = Enum.PartType.Ball
				eye.Size = Vector3.one * 0.135
				eye.Material = Enum.Material.Neon
				eye.Color = eyeColor
				eye.Transparency = 0
				eye.Anchored = true
				eye.CanCollide = false
				eye.CanTouch = false
				eye.CanQuery = false
				eye.CastShadow = false
				eye:SetAttribute("HeadBoneOffset", off)
				eye.CFrame = hcf * CFrame.new(off)
				if spec.side == -1 then
					local light = Instance.new("PointLight")
					light.Color = Color3.fromRGB(205, 230, 255)
					light.Range = 4.5
					light.Brightness = 0.45
					light.Shadows = false
					light.Parent = eye
				end
				eye.Parent = double
			end
		end
	elseif kind == "faceless" then
		-- คนไร้หน้า (Anomaly_Faceless): ลบหน้าตาออกเหลือใบหน้าเรียบเกลี้ยงสีผิวซีด ไม่มีตา จมูก ปาก (ไม่มีเลือด/แผล)
		double:SetAttribute("FacelessDouble", true)
		local blankSkin = Color3.fromRGB(196, 186, 172)
		for _, c in ipairs(double:GetChildren()) do
			if c:IsA("MeshPart") then
				if c.Name == "BodyHead" or c.Name == "Body" or string.sub(c.Name, 1, 5) == "Skin_" then
					for _, sub in ipairs(c:GetChildren()) do
						if sub:IsA("SurfaceAppearance") then
							sub:Destroy()
						end
					end
					c.TextureID = ""
					c.Color = blankSkin
					c.Material = Enum.Material.SmoothPlastic
					c.Transparency = 0
				elseif string.sub(c.Name, 1, 8) == "Glasses_" then
					c:Destroy()
				end
			end
		end
	elseif kind == "headless_carry" then
		-- ลูกค้าหัวขาดถือหัวแทนแกลลอน (Anomaly_CarryHead): ร่างซ้อนไม่มีหัว ไม่มีเลือด/แผลเปิด (คอว่างสะอาดแบบ ghost_headless)
		double:SetAttribute("HeadlessCarryDouble", true)
		for _, c in ipairs(double:GetChildren()) do
			if c:IsA("MeshPart") then
				if c.Name == "BodyHead" or string.sub(c.Name, 1, 5) == "Hair_" or string.sub(c.Name, 1, 4) == "Hat_" or string.sub(c.Name, 1, 8) == "Glasses_" then
					c:Destroy()
				end
			end
		end
	elseif kind == "flies" then
		-- ฝูงแมลงวันตอม (Anomaly_Flies): ผิวซีดเขียว + แมลงวันดำ 12 ตัวบินวนรอบหัว (client/HumanEmotesRunner ขยับวงโคจรทุกเฟรม) + ไอหมอกจาง + เสียงหึ่ง 3D
		double:SetAttribute("FliesDouble", true)
		double:SetAttribute("TrackHeadParts", true)
		for _, c in ipairs(double:GetChildren()) do
			if c:IsA("MeshPart") and (string.sub(c.Name, 1, 4) == "Body" or string.sub(c.Name, 1, 5) == "Lower" or string.sub(c.Name, 1, 5) == "Skin_") then
				local sa = c:FindFirstChildOfClass("SurfaceAppearance")
				if sa then
					pcall(function()
						(sa :: any).Color = Color3.fromRGB(160, 182, 166)
					end)
				else
					c.Color = Color3.fromRGB(160, 182, 166)
				end
			end
		end
		local hb = bone(double, "head")
		local hcf = if hb then hb.WorldCFrame else (d:GetPivot() * CFrame.new(0, 5.2, 0))
		local anchor = Instance.new("Part")
		anchor.Name = "FliesAnchor"
		anchor.Size = Vector3.new(0.2, 0.2, 0.2)
		anchor.Transparency = 1
		anchor.Anchored = true
		anchor.CanCollide = false
		anchor.CanTouch = false
		anchor.CanQuery = false
		anchor.CastShadow = false
		anchor:SetAttribute("HeadBoneOffset", Vector3.new(0, 0.22, 0))
		anchor.CFrame = hcf * CFrame.new(0, 0.22, 0)
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(165, 205, 140)
		light.Range = 6.5
		light.Brightness = 0.55
		light.Shadows = false
		light.Parent = anchor
		local mist = Instance.new("ParticleEmitter")
		mist.Name = "FlyMist"
		mist.Texture = "rbxasset://textures/particles/smoke_main.dds"
		mist.Color = ColorSequence.new(Color3.fromRGB(78, 96, 66))
		mist.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 1.55) })
		mist.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.94),
			NumberSequenceKeypoint.new(0.35, 0.80),
			NumberSequenceKeypoint.new(1, 1),
		})
		mist.Lifetime = NumberRange.new(1.5, 2.3)
		mist.Rate = 4
		mist.Speed = NumberRange.new(0.35, 0.8)
		mist.SpreadAngle = Vector2.new(35, 35)
		mist.LightInfluence = 0.5
		mist.Parent = anchor
		-- เสียงฝูงแมลงวันตอมของเกมเอง (flies_buzzing, queue966): GhostOnly -> เงียบตาเปล่า ดังเมื่อกด [G] เปิดตาทิพย์
		-- ใช้กลุ่ม Music (เหมือน PrayBackMockChant) เพื่อไม่ให้โดน PrayMuffle ตัดย่านเสียงแหลม -28 dB ตอนผู้เล่นกำลังกด [G] ฟัง
		local musicGroup = game:GetService("SoundService"):FindFirstChild("Music")
		local buzz = Instance.new("Sound")
		buzz.Name = "FlyBuzz"
		buzz:SetAttribute("SoundCategory", "Music")
		buzz.SoundId = "rbxassetid://127541069704844"
		buzz.Looped = true
		buzz.Volume = 2.2
		buzz.PlaybackSpeed = 1.0
		buzz.RollOffMode = Enum.RollOffMode.InverseTapered
		buzz.RollOffMinDistance = 8
		buzz.RollOffMaxDistance = 36
		if musicGroup and musicGroup:IsA("SoundGroup") then
			buzz.SoundGroup = musicGroup
		end
		buzz.Parent = anchor
		buzz:Play()
		anchor.Parent = double
		-- ใช้แม่แบบแมลงมีปีกตัวเดียวกับที่ตอมหลอดไฟ (ReplicatedStorage.AmbientProps.Moth) ย่อขนาดเล็กและย้อมโทนดำ-เทาหม่นแบบแมลงวัน
		local ambProps = ReplicatedStorage:FindFirstChild("AmbientProps")
		local mothTmpl = ambProps and ambProps:FindFirstChild("Moth")
		local hasMoth = mothTmpl ~= nil and mothTmpl:IsA("Model") and mothTmpl:FindFirstChild("Body") ~= nil
		for i = 1, 16 do
			local dir = if i % 2 == 0 then 1 else -1
			local rad = 0.52 + (i % 5) * 0.17
			local spd = dir * (2.8 + (i % 4) * 0.7)
			local ph = i * 1.17
			local yOff = -0.28 + ((i * 7) % 11) * 0.085
			if hasMoth then
				local flyModel = (mothTmpl :: Model):Clone()
				flyModel.Name = "Fly_" .. i
				local sc = 0.42 + (i % 3) * 0.08
				pcall(function()
					flyModel:ScaleTo(sc)
				end)
				for _, p in ipairs(flyModel:GetDescendants()) do
					if p:IsA("BasePart") then
						p.Anchored = true
						p.CanCollide = false
						p.CanTouch = false
						p.CanQuery = false
						p.CastShadow = false
						p:SetAttribute("VeilSimpleFade", true)
						local sa = p:FindFirstChildOfClass("SurfaceAppearance")
						if p.Name == "WingL" or p.Name == "WingR" then
							p.Color = Color3.fromRGB(78, 82, 74)
							p.Transparency = 0.28
							if sa then
								pcall(function()
									(sa :: any).Color = Color3.fromRGB(78, 82, 74)
								end)
							end
							local hg = p:GetAttribute("Hinge")
							if typeof(hg) == "Vector3" then
								p:SetAttribute("Hinge", hg * sc)
							end
						else
							p.Color = Color3.fromRGB(22, 20, 18)
							p.Transparency = 0
							if sa then
								pcall(function()
									(sa :: any).Color = Color3.fromRGB(22, 20, 18)
								end)
							end
						end
					end
				end
				flyModel:SetAttribute("FlyOrbit", true)
				flyModel:SetAttribute("FlyRadius", rad)
				flyModel:SetAttribute("FlySpeed", spd)
				flyModel:SetAttribute("FlyPhase", ph)
				flyModel:SetAttribute("FlyYOff", yOff)
				flyModel:PivotTo(hcf * CFrame.new(math.cos(i) * 0.9, 0.2, math.sin(i) * 0.9))
				flyModel.Parent = double
			else
				local fly = Instance.new("Part")
				fly.Name = "Fly_" .. i
				fly.Shape = Enum.PartType.Ball
				fly.Size = Vector3.new(0.085, 0.065, 0.13)
				fly.Material = Enum.Material.SmoothPlastic
				fly.Color = Color3.fromRGB(18, 16, 14)
				fly.Transparency = 0
				fly.Anchored = true
				fly.CanCollide = false
				fly.CanTouch = false
				fly.CanQuery = false
				fly.CastShadow = false
				fly:SetAttribute("FlyOrbit", true)
				fly:SetAttribute("FlyRadius", rad)
				fly:SetAttribute("FlySpeed", spd)
				fly:SetAttribute("FlyPhase", ph)
				fly:SetAttribute("FlyYOff", yOff)
				fly.CFrame = hcf * CFrame.new(math.cos(i) * 0.9, 0.2, math.sin(i) * 0.9)
				fly.Parent = double
			end
		end
	elseif kind == "longneck" then
		-- ผีคอยาว (Anomaly_LongNeck): คงกระดูก neck ไว้ระดับไหล่เดิม (ไม่ดึงไหล่ขึ้น) แล้วยกกระดูก head ขึ้นสูง +1.65 studs ให้ลำคอยืดเนียนเป็นเนื้อเดียว + ก้มหัวจ้องลงมา
		double:SetAttribute("LongNeckDouble", true)
		double:SetAttribute("TrackHeadParts", true)
		local nb = bone(double, "neck")
		local hb = bone(double, "head")
		if nb then
			nb.CFrame = nb.CFrame * CFrame.new(0, 0.04, 0)
		end
		if hb then
			hb.CFrame = hb.CFrame * CFrame.new(0, 1.65, -0.06) * CFrame.Angles(math.rad(-14), 0, math.rad(-8))
		end
		local paleCol = Color3.fromRGB(168, 184, 174)
		for _, c in ipairs(double:GetChildren()) do
			if c:IsA("MeshPart") and (string.sub(c.Name, 1, 4) == "Body" or string.sub(c.Name, 1, 5) == "Lower" or string.sub(c.Name, 1, 5) == "Skin_") then
				local sa = c:FindFirstChildOfClass("SurfaceAppearance")
				if sa then
					pcall(function()
						(sa :: any).Color = paleCol
					end)
				else
					c.Color = paleCol
				end
			end
		end
		local lamp = Instance.new("Part")
		lamp.Name = "LongNeckLight"
		lamp.Size = Vector3.new(0.2, 0.2, 0.2)
		lamp.Transparency = 1
		lamp.Anchored = true
		lamp.CanCollide = false
		lamp.CanTouch = false
		lamp.CanQuery = false
		lamp.CastShadow = false
		lamp:SetAttribute("HeadBoneOffset", Vector3.new(0, 0.3, -1.25))
		lamp.CFrame = (if hb then hb.WorldCFrame else d:GetPivot() * CFrame.new(0, 6.8, 0)) * CFrame.new(0, 0.3, -1.25)
		local pl = Instance.new("PointLight")
		pl.Color = Color3.fromRGB(185, 205, 198)
		pl.Range = 6.0
		pl.Brightness = 0.22
		pl.Shadows = false
		pl.Parent = lamp
		lamp.Parent = double
	elseif kind == "puppet" then
		-- หุ่นเชิดสายสิญจน์ (Anomaly_Puppet): เปลี่ยนร่างเป็นหุ่นไม้แกะสลัก (Wood material + ข้อต่อลูกกลมไม้ + รอยขากรรไกรหุ่นเชิด) + สายสิญจน์ 5 เส้นพุ่งขึ้นฟ้า
		double:SetAttribute("PuppetDouble", true)
		double:SetAttribute("TrackHeadParts", true)
		local nb = bone(double, "neck")
		local hb = bone(double, "head")
		if nb then
			nb.CFrame = nb.CFrame * CFrame.Angles(math.rad(-12), 0, math.rad(14))
		end
		if hb then
			hb.CFrame = hb.CFrame * CFrame.Angles(math.rad(-16), 0, math.rad(22))
		end
		-- ถอดงอบ/แว่นเฉพาะบนร่างผี + ล้าง TextureID/SurfaceAppearance ออกแล้วเปลี่ยนทุกชิ้นเป็นไม้แกะสลักเก่า (Enum.Material.Wood)
		for _, c in ipairs(double:GetChildren()) do
			if c:IsA("BasePart") and (string.sub(c.Name, 1, 4) == "Hat_" or string.sub(c.Name, 1, 8) == "Glasses_" or string.find(string.lower(c.Name), "ngob")) then
				c:Destroy()
			elseif c:IsA("MeshPart") then
				local sa = c:FindFirstChildOfClass("SurfaceAppearance")
				if sa then
					sa:Destroy()
				end
				c.TextureID = ""
				c.Material = Enum.Material.Wood
				c:SetAttribute("VeilSimpleFade", true)
				if c.Name == "BodyHead" then
					c.Color = Color3.fromRGB(168, 128, 86) -- ไม้สักเก่าส่วนหัวหุ่น
				elseif c.Name == "BodyUpper" or string.sub(c.Name, 1, 5) == "Skin_" then
					c.Color = Color3.fromRGB(144, 106, 68) -- ไม้ลำตัว/แขน
				elseif string.sub(c.Name, 1, 5) == "Hair_" then
					c.Color = Color3.fromRGB(64, 44, 28) -- ไม้สีเข้มส่วนผม
				else
					c.Color = Color3.fromRGB(112, 80, 52) -- ไม้ท่อนล่าง/ผ้าคาด
				end
			end
		end
		-- รอยผ่าขากรรไกรหุ่นเชิด + ตากลมดำแกะสลักบนหน้าหุ่นไม้ (ไม่มีลูกกลมแปะบนแขน เหลือเฉพาะร่างไม้แกะสลัก + หน้าหุ่น + สายสิญจน์)
		local faceParts = {
			{ name = "WoodEye_L", size = Vector3.new(0.10, 0.10, 0.06), off = Vector3.new(-0.14, 0.39, -0.42), col = Color3.fromRGB(20, 14, 10), ball = true },
			{ name = "WoodEye_R", size = Vector3.new(0.10, 0.10, 0.06), off = Vector3.new(0.14, 0.39, -0.42), col = Color3.fromRGB(20, 14, 10), ball = true },
			{ name = "WoodJaw_L", size = Vector3.new(0.028, 0.15, 0.045), off = Vector3.new(-0.11, 0.14, -0.41), col = Color3.fromRGB(46, 30, 18), ball = false },
			{ name = "WoodJaw_R", size = Vector3.new(0.028, 0.15, 0.045), off = Vector3.new(0.11, 0.14, -0.41), col = Color3.fromRGB(46, 30, 18), ball = false },
			{ name = "WoodMouth", size = Vector3.new(0.22, 0.028, 0.045), off = Vector3.new(0, 0.21, -0.42), col = Color3.fromRGB(42, 26, 16), ball = false },
		}
		local hBaseCF = if hb then hb.WorldCFrame else (d:GetPivot() * CFrame.new(0, 5.2, 0))
		for _, fp in ipairs(faceParts) do
			local p = Instance.new("Part")
			p.Name = fp.name
			if fp.ball then
				p.Shape = Enum.PartType.Ball
			end
			p.Size = fp.size
			p.Material = Enum.Material.Wood
			p.Color = fp.col
			p.Anchored = true
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
			p.CastShadow = false
			p:SetAttribute("HeadBoneOffset", fp.off)
			p:SetAttribute("VeilSimpleFade", true)
			p.CFrame = hBaseCF * CFrame.new(fp.off)
			p.Parent = double
		end
		-- ผูกปลายล่างของสายสิญจน์ (beam.Attachment0) เข้ากับตัว Bone จริงโดยตรง (Bone เป็น subclass ของ Attachment!)
		--   ทำให้สายสิญจน์ติดแนบกับข้อมือ/ไหล่/หัวจริงหลัง IKControl ทุกเฟรม ไม่มีทางลอยหลุดจากแขนบนมอไซค์/รถ/คนเดิน!
		local stringSpecs = {
			{ name = "PuppetStr_head", boneName = "head", lit = true },
			{ name = "PuppetStr_armL", boneName = "upper_arm.L", lit = false },
			{ name = "PuppetStr_armR", boneName = "upper_arm.R", lit = false },
			{ name = "PuppetStr_handL", boneName = "hand.L", lit = false },
			{ name = "PuppetStr_handR", boneName = "hand.R", lit = false },
		}
		for _, spec in ipairs(stringSpecs) do
			local tb = bone(double, spec.boneName)
			if tb then
				local startPos = tb.WorldPosition
				local anchor = Instance.new("Part")
				anchor.Name = spec.name
				anchor.Size = Vector3.new(0.15, 0.15, 0.15)
				anchor.Transparency = 1
				anchor.Anchored = true
				anchor.CanCollide = false
				anchor.CanTouch = false
				anchor.CanQuery = false
				anchor.CastShadow = false
				anchor.CFrame = CFrame.new(startPos)
				anchor:SetAttribute("PuppetString", true)
				anchor:SetAttribute("TrackBone", spec.boneName)
				local top = Instance.new("Attachment")
				top.Name = "Top"
				top.Position = Vector3.new(0, 32, 0)
				top.Parent = anchor
				local beam = Instance.new("Beam")
				beam.Name = "SaiSinBeam"
				beam.Attachment0 = tb
				beam.Attachment1 = top
				beam.CurveSize0 = 0
				beam.CurveSize1 = 0
				beam.Width0 = 0.032
				beam.Width1 = 0.018
				beam.FaceCamera = true
				beam.Color = ColorSequence.new(Color3.fromRGB(235, 228, 206))
				beam.LightEmission = 0.25
				beam.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.12),
					NumberSequenceKeypoint.new(0.5, 0.32),
					NumberSequenceKeypoint.new(1, 1),
				})
				beam.Enabled = true
				beam.Parent = anchor
				if spec.lit then
					local pl = Instance.new("PointLight")
					pl.Color = Color3.fromRGB(225, 195, 145)
					pl.Range = 6.5
					pl.Brightness = 0.35
					pl.Shadows = false
					pl.Parent = anchor
				end
				anchor.Parent = double
			end
		end
	elseif kind == "prayback" then
		-- ผีพนมมือสวนกลับ (Anomaly_PrayBack): ปลด IK มือออกจากแฮนด์แล้วยกแขนพนมมือสวดสวนผู้เล่น (จัดกระดูกแขนใน client/HumanEmotesRunner) + เสียงสวดทุ้มหลอน 3D
		double:SetAttribute("PrayBackDouble", true)
		double:SetAttribute("TrackHeadParts", true)
		local gac = double:FindFirstChildOfClass("AnimationController")
		if gac then
			for _, ik in ipairs(gac:GetChildren()) do
				if ik:IsA("IKControl") and ik.EndEffector and (ik.EndEffector.Name == "hand.L" or ik.EndEffector.Name == "hand.R") then
					ik:Destroy()
				end
			end
		end
		-- ยึดจุดเป้าหมาย IK มือทั้งสองข้างไว้กึ่งกลางหน้าอก (client/HumanEmotesRunner ขยับตามกระดูก chest ทุกเฟรม)
		--   ใช้ร่วมกับคลิป pray (Action2) ที่จัดนิ้วตรง -> ฝ่ามือประกบชิดกึ่งกลางอกเป๊ะทุกหุ่น (หนุ่ม/สาว/ตา/ยาย) ไม่กางไม่ไขว้
		if gac then
			local cb = bone(double, "chest")
			local prayAnchor = Instance.new("Part")
			prayAnchor.Name = "PrayHandsAnchor"
			prayAnchor.Size = Vector3.new(0.2, 0.2, 0.2)
			prayAnchor.Transparency = 1
			prayAnchor.Anchored = true
			prayAnchor.CanCollide = false
			prayAnchor.CanTouch = false
			prayAnchor.CanQuery = false
			prayAnchor.CastShadow = false
			prayAnchor:SetAttribute("PrayChestAnchor", true)
			local chestPos = if cb then cb.WorldPosition else (d:GetPivot().Position + Vector3.new(0, 4.3, 0))
			prayAnchor.CFrame = CFrame.new(chestPos) * d:GetPivot().Rotation
			prayAnchor.Parent = double
			-- ฝ่ามือประกบหน้าอก: +Y = ปลายนิ้วชี้ขึ้นเอียงไปหน้านิดๆ (~20°), +Z = หน้าฝ่ามือหันเข้าหากัน (ซ้ายหัน +X, ขวาหัน -X)
			local waiUp = Vector3.new(0, 0.94, -0.34).Unit
			for _, pair in ipairs({ { "L", -1 }, { "R", 1 } }) do
				local sfx = pair[1] :: string
				local side = pair[2] :: number
				local armRoot = bone(double, "upper_arm." .. sfx)
				local handB = bone(double, "hand." .. sfx)
				if armRoot and handB then
					local palmNormal = Vector3.new(-side, 0, 0) -- L(-1) หันฝ่ามือไป +X · R(+1) หันฝ่ามือไป -X
					local handX = waiUp:Cross(palmNormal).Unit
					local tgt = Instance.new("Attachment")
					tgt.Name = "PrayHandTarget_" .. sfx
					tgt.CFrame = CFrame.fromMatrix(Vector3.new(0.04 * side, 0.22, -0.90), handX, waiUp, palmNormal)
					tgt.Parent = prayAnchor
					local pole = Instance.new("Attachment")
					pole.Name = "PrayElbowPole_" .. sfx
					pole.Position = Vector3.new(1.05 * side, -0.82, -0.32)
					pole.Parent = prayAnchor
					local ik = Instance.new("IKControl")
					ik.Name = "IK_Pray_" .. sfx
					ik.Type = Enum.IKControlType.Transform
					ik.ChainRoot = armRoot
					ik.EndEffector = handB
					ik.Target = tgt
					ik.Pole = pole
					ik.Weight = 1
					ik.Parent = gac
				end
			end
		end
		for _, c in ipairs(double:GetChildren()) do
			if c:IsA("MeshPart") and (string.sub(c.Name, 1, 4) == "Body" or string.sub(c.Name, 1, 5) == "Lower" or string.sub(c.Name, 1, 5) == "Skin_") then
				local sa = c:FindFirstChildOfClass("SurfaceAppearance")
				if sa then
					pcall(function()
						(sa :: any).Color = Color3.fromRGB(166, 186, 178)
					end)
				else
					c.Color = Color3.fromRGB(166, 186, 178)
				end
			end
		end
		local hb = bone(double, "head")
		local lamp = Instance.new("Part")
		lamp.Name = "PrayBackLight"
		lamp.Size = Vector3.new(0.2, 0.2, 0.2)
		lamp.Transparency = 1
		lamp.Anchored = true
		lamp.CanCollide = false
		lamp.CanTouch = false
		lamp.CanQuery = false
		lamp.CastShadow = false
		lamp:SetAttribute("HeadBoneOffset", Vector3.new(0, -0.35, -0.8))
		lamp.CFrame = (if hb then hb.WorldCFrame else d:GetPivot() * CFrame.new(0, 4.8, 0)) * CFrame.new(0, -0.35, -0.8)
		local pl = Instance.new("PointLight")
		pl.Color = Color3.fromRGB(235, 200, 125)
		pl.Range = 5
		pl.Brightness = 0.22
		pl.Shadows = false
		pl.Parent = lamp
		-- เสียงสวดล้อเลียนเล่นเฉพาะฝั่ง Client ของแต่ละคน (client/PrayerController) ให้ล้อตามเสียงและจังหวะของคนสวดคนนั้นโดยตรง
		lamp.Parent = double
	elseif kind == "contorted" then
		-- ผีร่างบิด (Anomaly_Contorted): บิดกระดูกสันหลัง อก ไหล่ แขน ศอก คอ หัว ให้ผิดรูปผิดมุม (ไม่มีเลือด/แผล ปลอดภัยกฎ Roblox)
		--   ปลด IKControl มือจับแฮนด์บนร่างผี เพื่อให้แขนหักงอได้อิสระแม้ลูกค้าขี่มอเตอร์ไซค์มา
		double:SetAttribute("ContortedDouble", true)
		double:SetAttribute("TrackHeadParts", true)
		local gac = double:FindFirstChildOfClass("AnimationController")
		if gac then
			for _, ik in ipairs(gac:GetChildren()) do
				if ik:IsA("IKControl") and ik.EndEffector and (ik.EndEffector.Name == "hand.L" or ik.EndEffector.Name == "hand.R") then
					ik:Destroy()
				end
			end
		end
		for _, c in ipairs(double:GetChildren()) do
			if c:IsA("MeshPart") and (string.sub(c.Name, 1, 4) == "Body" or string.sub(c.Name, 1, 5) == "Lower" or string.sub(c.Name, 1, 5) == "Skin_") then
				local sa = c:FindFirstChildOfClass("SurfaceAppearance")
				if sa then
					pcall(function()
						(sa :: any).Color = Color3.fromRGB(162, 178, 170)
					end)
				else
					c.Color = Color3.fromRGB(162, 178, 170)
				end
			end
		end
		-- หมุนกระดูกแต่ละท่อนในพิกัดตัวละคร (ใช้ได้ตรงมุมทุกหุ่นทั้งชาย/หญิง/คนแก่/เด็ก)
		local charRot = d:GetPivot().Rotation
		local function twistBone(bname: string, rx: number, ry: number, rz: number)
			local b = bone(double, bname)
			if not b then
				return
			end
			local wRot = charRot * CFrame.Angles(math.rad(rx), math.rad(ry), math.rad(rz)) * charRot:Inverse()
			local bRot = b.WorldCFrame.Rotation
			b.CFrame = b.CFrame * (bRot:Inverse() * wRot * bRot)
		end
		-- เอว–อกบิดเป็นรูปตัว S (ไหล่ซ้ายยกสูง ไหล่ขวาตกต่ำ) + คอพับเอียงเกือบชิดไหล่ + แขนศอกหักงอผิดธรรมชาติ
		twistBone("spine", -10, 20, -24)
		twistBone("chest", 16, -34, 32)
		twistBone("neck", -18, 26, -30)
		twistBone("head", 14, -20, -48)
		twistBone("shoulder.L", 0, 0, 24)
		twistBone("upper_arm.L", 38, 28, 52)
		twistBone("forearm.L", -78, 22, -38)
		twistBone("hand.L", 52, 0, -42)
		twistBone("shoulder.R", 0, 0, -26)
		twistBone("upper_arm.R", -32, -40, -44)
		twistBone("forearm.R", -92, -18, 34)
		twistBone("hand.R", -55, 0, 38)

		local hb = bone(double, "head")
		local lamp = Instance.new("Part")
		lamp.Name = "ContortedLight"
		lamp.Size = Vector3.new(0.2, 0.2, 0.2)
		lamp.Transparency = 1
		lamp.Anchored = true
		lamp.CanCollide = false
		lamp.CanTouch = false
		lamp.CanQuery = false
		lamp.CastShadow = false
		lamp:SetAttribute("HeadBoneOffset", Vector3.new(0, 0.15, -1.0))
		lamp.CFrame = (if hb then hb.WorldCFrame else d:GetPivot() * CFrame.new(0, 5.0, 0)) * CFrame.new(0, 0.15, -1.0)
		local pl = Instance.new("PointLight")
		pl.Color = Color3.fromRGB(180, 198, 212)
		pl.Range = 6.0
		pl.Brightness = 0.22
		pl.Shadows = false
		pl.Parent = lamp
		lamp.Parent = double
	elseif kind == "pale" then
		for _, c in ipairs(double:GetChildren()) do
			if string.sub(c.Name, 1, 4) == "Body" or string.sub(c.Name, 1, 5) == "Lower" or string.sub(c.Name, 1, 5) == "Skin_" then
				local sa = c:FindFirstChildOfClass("SurfaceAppearance")
				if sa then
					pcall(function()
						(sa :: any).Color = Color3.fromRGB(176, 196, 184)
					end)
				end
			end
		end
	end
	double.Parent = d
	local ac = double:FindFirstChildOfClass("AnimationController")
	local animator = ac and ac:FindFirstChildOfClass("Animator")
	if ac and not animator then
		animator = Instance.new("Animator")
		animator.Parent = ac
	end
	if animator then
		table.insert(rig.animators, animator)
		-- เริ่มท่าเดียวกับตัวจริง
		local cur = rig.current
		rig.current = nil
		if cur then
			HumanNPC.Play(m, cur)
		end
		-- ผีพนมมือสวนกลับ (Anomaly_PrayBack): เล่นคลิปพนมมือจริง (HumanAnimIds.human_base.pray, Action2 ทับเฉพาะช่วงบน+นิ้วครบ 30 ข้อ)
		if kind == "prayback" then
			local prayId = (animIds("human_base") :: any).pray
			if type(prayId) == "string" and #prayId > 0 then
				local animObj = Instance.new("Animation")
				animObj.AnimationId = prayId
				task.spawn(function()
					local t0 = os.clock()
					while double.Parent and not double:IsDescendantOf(workspace) and os.clock() - t0 < 20 do
						task.wait(0.1)
					end
					if not double:IsDescendantOf(workspace) then
						animObj:Destroy()
						return
					end
					local okP, tr = pcall(function()
						return (animator :: Animator):LoadAnimation(animObj)
					end)
					if okP and tr then
						tr.Priority = Enum.AnimationPriority.Action2
						tr.Looped = true
						tr:Play(0.1)
					end
				end)
			end
		end
	end
	return double, real
end

return HumanNPC
