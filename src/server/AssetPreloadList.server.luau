--!strict
-- AssetPreloadList.server.luau
-- รวบรวม mesh / texture ของรถ ชาวบ้าน และของถือที่อยู่ใน ServerStorage (ซึ่ง Client มองไม่เห็นตอนเข้าฉาก)
-- ส่งผ่าน ReplicatedStorage.PreloadCriticalIds ให้ LoadingScreen โหลดให้เสร็จ 100% ก่อนปิดหน้าโหลด
--   -> การันตีประสบการณ์ผู้เล่นใหม่เข้าครั้งแรก: ไม่มีรถเป็นโครง/ไฟท้ายลอย, ไม่มีชาวบ้านชุดไม่โหลด, ไม่มีผี/เสียงคัทซีนหาย
--   -> ไม่กวาด ServerStorage.ImportedProps ทั้งโฟลเดอร์ (ตัดต้นฉบับตอนสร้างแมพที่ไม่ได้ใช้ตอนเล่น ~495 ชิ้นออก ลดโหลดเสียเปล่า)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local CRITICAL_SERVER_FOLDERS = { "VehicleTemplates", "HumanTemplates", "CustomerBikeSeatRef" }
local RUNTIME_IMPORTED_PROPS = { "GhostHand", "LeafSweets", "JerryCan", "Umbrella" }

local function build(): (string, number)
	local seen: { [string]: boolean } = {}
	local list: { string } = {}
	local function add(kind: string, id: any)
		if type(id) == "string" and id ~= "" and not seen[id] then
			seen[id] = true
			table.insert(list, kind .. " " .. id)
		end
	end
	local function scan(root: Instance?)
		if not root then
			return
		end
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("MeshPart") then
				add("M", d.MeshId)
				add("T", d.TextureID)
			elseif d:IsA("SpecialMesh") then
				add("M", d.MeshId)
				add("T", d.TextureId)
			elseif d:IsA("SurfaceAppearance") then
				pcall(function()
					add("T", d.ColorMap)
					add("T", d.NormalMap)
					add("T", d.RoughnessMap)
					add("T", d.MetalnessMap)
				end)
			elseif d:IsA("Decal") or d:IsA("Texture") then
				add("T", d.Texture)
			elseif d:IsA("Sound") then
				add("S", d.SoundId)
			end
		end
	end

	-- รถทุกคัน + ตัวชาวบ้าน + ที่นั่งจักรยาน
	for _, name in ipairs(CRITICAL_SERVER_FOLDERS) do
		scan(ServerStorage:FindFirstChild(name))
	end
	-- ของที่สร้างตอนรันไทม์เท่านั้น (ไม่กวาด ImportedProps ทั้งโฟลเดอร์)
	local imp = ServerStorage:FindFirstChild("ImportedProps")
	if imp then
		for _, name in ipairs(RUNTIME_IMPORTED_PROPS) do
			scan(imp:FindFirstChild(name))
		end
	end

	return table.concat(list, "\n"), #list
end

local function setStringValue(name: string, val: string)
	local v = ReplicatedStorage:FindFirstChild(name) :: StringValue?
	if not v then
		local s = Instance.new("StringValue")
		s.Name = name
		v = s
	end
	(v :: StringValue).Value = val;
	(v :: StringValue).Parent = ReplicatedStorage
end

-- รอ SceneReady (CoreLoop สร้าง VehicleTemplates เสร็จแล้ว) หรืออย่างช้า 10 วิ
task.spawn(function()
	local t0 = os.clock()
	while ReplicatedStorage:GetAttribute("SceneReady") ~= true and os.clock() - t0 < 10 do
		task.wait(0.1)
	end
	local text, n = build()
	setStringValue("PreloadCriticalIds", text)
	setStringValue("PreloadIds", text) -- สำรองไว้เผื่อ fallback ใน client/AssetPreload
	print(string.format("📦 [AssetPreloadList] %d ServerStorage gameplay assets ready for LoadingScreen", n))
end)
