--!strict
-- AssetPreloadList.server.luau
-- รวบรวม mesh / texture / SurfaceAppearance ของที่อยู่ใน ServerStorage (ซึ่ง Client มองไม่เห็นตอนเข้าฉาก) ส่งให้เครื่องผู้เล่นโหลดล่วงหน้า
-- ชุด 1 "critical" = รถ ชาวบ้าน ของถือ -> LoadingScreen โหลดให้เสร็จ 100% ก่อนปิดหน้าโหลด:
--   1) ReplicatedStorage.PreloadCriticalIds (StringValue): MeshId / TextureID / Decal / Sound
--   2) ReplicatedStorage.PreloadSurfaceAppearances (Folder): สำเนา SurfaceAppearance
-- ชุด 2 "deferred" = ผีทุกตัว (GhostTemplates / GhostProps) -> client/AssetPreload โหลดเบื้องหลังหลังปิดหน้าโหลด (ไม่เพิ่มเวลาโหลด):
--   3) ReplicatedStorage.PreloadDeferredIds (StringValue)
--   4) ReplicatedStorage.PreloadDeferredSurfaceAppearances (Folder) — LoadingScreen ข้ามโฟลเดอร์นี้
-- (หมายเหตุสำคัญ: บน Roblox จริง สคริปต์อ่าน SurfaceAppearance.ColorMap ไม่ได้ ติด PluginSecurity!
--  การโคลนตัว SurfaceAppearance ไปวางใน ReplicatedStorage ทำให้ client ส่งให้ PreloadAsync โหลด PBR ครบทั้ง 4 map ได้ตรงๆ)
-- ไม่กวาด ServerStorage.ImportedProps ทั้งโฟลเดอร์ (ตัดต้นฉบับตอนสร้างแมพที่ไม่ได้ใช้ตอนเล่น ~495 ชิ้นออก ลดโหลดเสียเปล่า)
-- กันพัง: build แต่ละชุดอยู่ใน pcall และ StringValue ถูกสร้างเสมอ (เดิมถ้า build error หน้าโหลดจะรอ 8 วิแล้วข้ามการโหลดรถไปเงียบๆ = รถเป็นโครง)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local CRITICAL_SERVER_FOLDERS = { "VehicleTemplates", "HumanTemplates", "CustomerBikeSeatRef" }
local RUNTIME_IMPORTED_PROPS = { "GhostHand", "LeafSweets", "JerryCan", "Umbrella" }
local DEFERRED_SERVER_FOLDERS = { "GhostTemplates", "GhostProps" }

local function build(roots: { Instance }, saFolderName: string): (string, number, Folder, number)
	local seen: { [string]: boolean } = {}
	local list: { string } = {}
	local saFolder = Instance.new("Folder")
	saFolder.Name = saFolderName
	local saCount = 0

	local function add(kind: string, id: any)
		if type(id) == "string" and id ~= "" and not seen[id] then
			seen[id] = true
			table.insert(list, kind .. " " .. id)
		end
	end
	for _, root in ipairs(roots) do
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("MeshPart") then
				add("M", d.MeshId)
				add("T", d.TextureID)
			elseif d:IsA("SpecialMesh") then
				add("M", d.MeshId)
				add("T", d.TextureId)
			elseif d:IsA("SurfaceAppearance") then
				-- โคลนทุกชิ้น ไม่กันซ้ำ: อ่าน map ไม่ได้ จึงแยกไม่ออกว่าชิ้นที่ mesh/ชื่อเหมือนกันใช้ลายเดียวกันหรือไม่ (เคยตกไป 1 ชุดในรถ)
				-- ชิ้นที่ Archivable = false -> Clone() ได้ nil ข้ามไป
				local ok, c = pcall(function()
					return d:Clone()
				end)
				if ok and c then
					saCount += 1
					c.Name = "SA_" .. saCount
					c.Parent = saFolder
				end
			elseif d:IsA("Decal") or d:IsA("Texture") then
				add("T", d.Texture)
			elseif d:IsA("Sound") then
				add("S", d.SoundId)
			end
		end
	end
	return table.concat(list, "\n"), #list, saFolder, saCount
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

local function publish(label: string, roots: { Instance }, saFolderName: string, valueNames: { string })
	local ok, text, n, saFolder, saCount = pcall(build, roots, saFolderName)
	if not ok then
		warn(("[AssetPreloadList] %s build failed: %s"):format(label, tostring(text)))
		text, n, saCount = "", 0, 0
		saFolder = nil
	end
	local oldSA = ReplicatedStorage:FindFirstChild(saFolderName)
	if oldSA then
		oldSA:Destroy()
	end
	if saFolder then
		-- โฟลเดอร์ต้องเข้า ReplicatedStorage ก่อน StringValue (client รอ StringValue แล้วค่อยกวาด)
		saFolder.Parent = ReplicatedStorage
	end
	for _, name in ipairs(valueNames) do
		setStringValue(name, text :: string)
	end
	print(string.format("📦 [AssetPreloadList] %s: %d ids + %d SurfaceAppearances", label, n :: number, saCount :: number))
end

-- รอ SceneReady (CoreLoop สร้าง VehicleTemplates เสร็จแล้ว) หรืออย่างช้า 10 วิ
task.spawn(function()
	local t0 = os.clock()
	while ReplicatedStorage:GetAttribute("SceneReady") ~= true and os.clock() - t0 < 10 do
		task.wait(0.1)
	end

	local critical: { Instance } = {}
	for _, name in ipairs(CRITICAL_SERVER_FOLDERS) do
		local f = ServerStorage:FindFirstChild(name)
		if f then
			table.insert(critical, f)
		end
	end
	local imp = ServerStorage:FindFirstChild("ImportedProps")
	if imp then
		for _, name in ipairs(RUNTIME_IMPORTED_PROPS) do
			local f = imp:FindFirstChild(name)
			if f then
				table.insert(critical, f)
			end
		end
	end
	-- PreloadIds = สำรองไว้เผื่อ fallback ใน client/AssetPreload
	publish("critical", critical, "PreloadSurfaceAppearances", { "PreloadCriticalIds", "PreloadIds" })

	local deferred: { Instance } = {}
	for _, name in ipairs(DEFERRED_SERVER_FOLDERS) do
		local f = ServerStorage:FindFirstChild(name)
		if f then
			table.insert(deferred, f)
		end
	end
	publish("deferred (ghosts)", deferred, "PreloadDeferredSurfaceAppearances", { "PreloadDeferredIds" })
end)
