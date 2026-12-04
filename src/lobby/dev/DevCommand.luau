-- DevCommand.luau — read-only: did the dev-blocking LeaderboardStats sync into this place (2026-12-04)
return {
	id = "devlb_synccheck_20261204_1",
	run = function()
		local shared = game:GetService("ReplicatedStorage"):FindFirstChild("Shared")
		local m = shared and shared:FindFirstChild("LeaderboardStats")
		local src = m and (m :: any).Source or ""
		local ok, mod = pcall(function()
			return require((m :: any):Clone())
		end)
		print("DEVCMD|SYNC", game.PlaceId, "hasDevIds", string.find(src, "DEV_USER_IDS", 1, true) ~= nil,
			"require", ok, ok and mod.IsDev(5022620650), ok and mod.IsDev(8243838297), ok and mod.IsDev(1))
	end,
}
