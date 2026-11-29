--!strict
-- AssetPreload.client.luau
-- โหลดเบื้องหลังหลังหน้าโหลดปิด (ไม่ถ่วงเวลาเข้าเกม):
--   1) ตัวสำรองของรถ / ตัวชาวบ้าน / ของถือ (ReplicatedStorage.PreloadIds + PreloadSurfaceAppearances)
--      ปกติ LoadingScreen โหลดชุดนี้เสร็จ 100% แล้ว (ตั้ง CriticalPreloaded = true) จึงทำเฉพาะกรณี fallback
--   2) ผีทุกตัว (ReplicatedStorage.PreloadDeferredIds + PreloadDeferredSurfaceAppearances จาก server/AssetPreloadList)
--      ผีมาได้หลังเปิดร้านไปสักพัก โหลดตอนนี้ทันก่อนเจอตัวแรก กันผู้เล่นใหม่เห็นผี/หน้าผีในจอหลอกเป็นสีเทา
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer

-- รายการ "M <id>" / "T <id>" / "S <id>" -> ของชั่วคราวสำหรับ PreloadAsync
local function holdersFrom(text: string): { Instance }
	local items: { Instance } = {}
	for _, line in ipairs(string.split(text, "\n")) do
		local kind, id = string.match(line, "^(%a) (.+)$")
		if kind == "M" then
			local m = Instance.new("SpecialMesh")
			m.MeshType = Enum.MeshType.FileMesh
			m.MeshId = id :: string
			table.insert(items, m)
		elseif kind == "T" then
			local d = Instance.new("Decal")
			d.Texture = id :: string
			table.insert(items, d)
		elseif kind == "S" then
			local s = Instance.new("Sound")
			s.SoundId = id :: string
			table.insert(items, s)
		end
	end
	return items
end

local function preloadSet(label: string, valueName: string, saFolderName: string, waitSeconds: number)
	local v = ReplicatedStorage:WaitForChild(valueName, waitSeconds) :: StringValue?
	if not v then
		return
	end
	local holders = holdersFrom(v.Value)
	local items: { Instance } = table.clone(holders)
	local sa = ReplicatedStorage:FindFirstChild(saFolderName)
	for _, c in ipairs(if sa then sa:GetChildren() else {}) do
		table.insert(items, c)
	end
	local t0 = os.clock()
	local failed = 0
	local BATCH = 30
	for i = 1, #items, BATCH do
		local batch = {}
		for k = i, math.min(i + BATCH - 1, #items) do
			table.insert(batch, items[k])
		end
		pcall(function()
			ContentProvider:PreloadAsync(batch, function(_, status: Enum.AssetFetchStatus)
				if status == Enum.AssetFetchStatus.Failure then
					failed += 1
				end
			end)
		end)
		task.wait()
	end
	for _, h in ipairs(holders) do
		h:Destroy()
	end
	print(string.format("📦 [AssetPreload] %s: %d assets ready in %.1f s (failed %d)", label, #items, os.clock() - t0, failed))
end

-- รอให้ LoadingScreen จบขั้นโหลดหลักก่อน
local waitStart = os.clock()
while player:GetAttribute("LoadReady") ~= true and player:GetAttribute("LoadingScreenDone") ~= true and os.clock() - waitStart < 30 do
	task.wait(0.2)
end

if player:GetAttribute("CriticalPreloaded") ~= true then
	preloadSet("fallback critical", "PreloadIds", "PreloadSurfaceAppearances", 60)
end
preloadSet("ghosts", "PreloadDeferredIds", "PreloadDeferredSurfaceAppearances", 60)
