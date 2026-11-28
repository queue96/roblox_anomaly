--!strict
-- AssetPreload.client.luau
-- Downloads customer bodies / vehicles / props (ids from server/AssetPreloadList -> ReplicatedStorage.PreloadIds)
-- in the background right after joining, so the first customers are not seen untextured or missing parts.
-- Runs alongside the loading screen and the intro cutscene (first customer comes ~2 min after joining).
-- Each id is wrapped in a throwaway SpecialMesh (mesh) or Decal (image) so it is fetched as the right type.
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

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
	task.wait() -- let the game breathe between batches
end
for _, it in ipairs(items) do
	it:Destroy()
end
print(string.format("📦 [AssetPreload] %d customer / vehicle / prop assets ready in %.1f s (failed %d)", #items, os.clock() - t0, failed))
