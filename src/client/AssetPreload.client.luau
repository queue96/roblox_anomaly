--!strict
-- AssetPreload.client.luau
-- ตัวสำรองสำหรับโหลดรถ / ตัวชาวบ้าน / ของถือจาก ServerStorage (ReplicatedStorage.PreloadIds)
-- ปกติ LoadingScreen โหลดทั้งหมดนี้เสร็จ 100% แล้วก่อนเข้าฉาก (ตั้ง CriticalPreloaded = true)
-- สคริปต์นี้จึงทำงานเฉพาะกรณี fallback ที่ LoadingScreen ปิดไปก่อนหรือ PreloadCriticalIds มาช้าเท่านั้น (ไม่โหลดซ้ำ ไม่แย่งเน็ต)
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer

-- รอให้ LoadingScreen จบขั้นโหลดหลักก่อน
local waitStart = os.clock()
while player:GetAttribute("LoadReady") ~= true and player:GetAttribute("LoadingScreenDone") ~= true and os.clock() - waitStart < 30 do
	task.wait(0.2)
end
if player:GetAttribute("CriticalPreloaded") == true then
	return
end

local v = ReplicatedStorage:WaitForChild("PreloadIds", 60) :: StringValue?
if not v then
	return
end
if v.Value == "" then
	v.Changed:Wait()
end
local items: { Instance } = {}
for _, line in ipairs(string.split(v.Value, "\n")) do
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
for _, it in ipairs(items) do
	it:Destroy()
end
print(string.format("📦 [AssetPreload] %d background assets ready in %.1f s (failed %d)", #items, os.clock() - t0, failed))
