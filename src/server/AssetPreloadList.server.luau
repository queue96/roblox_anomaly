--!strict
-- AssetPreloadList.server.luau
-- Customer bodies, vehicles and props live in ServerStorage, so the loading screen (client/LoadingScreen, which only
-- walks Workspace / ReplicatedStorage / SoundService) never preloads them. First-time players then saw customers
-- before their textures arrived: bare pale bodies, vehicles with only floating tail lights (playtest 2026-11-28).
-- This collects every mesh / texture id from those folders into ReplicatedStorage.PreloadIds (StringValue, one id
-- per line, people first) for client/AssetPreload to download in the background.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

-- order = download order (customers you meet first come first)
local FOLDERS = { "HumanTemplates", "VehicleTemplates", "CustomerBikeSeatRef", "ImportedProps" }

local function build(): (string, number)
	-- each line = "M <meshId>" or "T <imageId>": the client fetches each as its own type
	--   (bare id strings in PreloadAsync are fetched as images, so meshes and textures failed: 274 / 276)
	local seen: { [string]: boolean } = {}
	local list: { string } = {}
	local function add(kind: string, id: any)
		if type(id) == "string" and id ~= "" and not seen[id] then
			seen[id] = true
			table.insert(list, kind .. " " .. id)
		end
	end
	for _, name in ipairs(FOLDERS) do
		local root = ServerStorage:FindFirstChild(name)
		for _, d in ipairs(root and root:GetDescendants() or {}) do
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
			end
		end
	end
	return table.concat(list, "\n"), #list
end

-- CoreLoop.Start may build the Thai vehicle templates at startup: give it a moment first
task.delay(2, function()
	local text, n = build()
	local v = ReplicatedStorage:FindFirstChild("PreloadIds") :: StringValue?
	if not v then
		local s = Instance.new("StringValue")
		s.Name = "PreloadIds"
		v = s
	end
	(v :: StringValue).Value = text;
	(v :: StringValue).Parent = ReplicatedStorage
	print("📦 [AssetPreloadList] customer / vehicle / prop assets for clients to preload:", n)
end)
