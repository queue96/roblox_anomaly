-- DevCommand.luau — read-only funnel: joined -> reached gameplay (ghost book) -> finished (ending) -> won (2026-12-05)
--   PlayerSettings_v1 = everyone who ever joined (saved on first join, Lobby or Pump Lot). Devs + testers excluded.
return {
	id = "funnel_report_20261205_1",
	placeId = 70980777393906,
	run = function()
		local DSS = game:GetService("DataStoreService")
		local EXCLUDE = { [5022620650] = true, [8243838297] = true, [7268660191] = true, [3596216061] = true }

		local function waitBudget(kind)
			while DSS:GetRequestBudgetForRequestType(kind) < 2 do
				task.wait(1)
			end
		end
		local function listIds(store)
			local ids = {}
			local ok, pages = pcall(function()
				return store:ListKeysAsync()
			end)
			if not ok then
				print("DEVCMD|LISTFAIL", pages)
				return ids
			end
			while true do
				for _, k in ipairs(pages:GetCurrentPage()) do
					local id = tonumber(string.match(k.KeyName, "^u(%d+)$")) or tonumber(k.KeyName)
					if id and not EXCLUDE[id] then
						table.insert(ids, { id = id, key = k.KeyName })
					end
				end
				if pages.IsFinished then
					break
				end
				waitBudget(Enum.DataStoreRequestType.ListAsync)
				pages:AdvanceToNextPageAsync()
			end
			return ids
		end

		local settings = DSS:GetDataStore("PlayerSettings_v1")
		local book = DSS:GetDataStore("AnomalyBook_v1")
		local settingIds = listIds(settings)
		local bookIds = listIds(book)
		print("DEVCMD|F_KEYS settings", #settingIds, "book", #bookIds, "sampleKey", settingIds[1] and settingIds[1].key)

		-- ghost book: who reached gameplay, how many ghost kinds, endings
		local reached, ended, won, bad, kindsHist = 0, 0, 0, 0, {}
		for _, e in ipairs(bookIds) do
			waitBudget(Enum.DataStoreRequestType.GetAsync)
			local ok, data = pcall(function()
				return book:GetAsync(e.key)
			end)
			if ok and type(data) == "table" then
				local kinds, anyEnd, anyWin = 0, false, false
				for k, n in pairs(data) do
					if (tonumber(n) or 0) > 0 then
						if string.sub(k, 1, 7) == "Ending_" then
							anyEnd = true
							if k ~= "Ending_Bad" then
								anyWin = true
							end
						else
							kinds += 1
						end
					end
				end
				if kinds > 0 or anyEnd then
					reached += 1
				end
				if anyEnd then
					ended += 1
				end
				if anyWin then
					won += 1
				elseif anyEnd then
					bad += 1
				end
				local b = if kinds == 0 then "0" elseif kinds <= 3 then "1-3" elseif kinds <= 7 then "4-7" elseif kinds <= 12 then "8-12" else "13+"
				kindsHist[b] = (kindsHist[b] or 0) + 1
			end
		end
		print("DEVCMD|F_BOOK reachedGhost", reached, "anyEnding", ended, "wonEnding", won, "onlyBad", bad)
		print("DEVCMD|F_KINDS 0", kindsHist["0"] or 0, "1-3", kindsHist["1-3"] or 0, "4-7", kindsHist["4-7"] or 0, "8-12", kindsHist["8-12"] or 0, "13+", kindsHist["13+"] or 0)

		-- wins from completion board (pre-endings wins included)
		local winners = 0
		local ok, pages = pcall(function()
			return DSS:GetOrderedDataStore("GameCompletionLeaderboard_v1"):GetSortedAsync(false, 100)
		end)
		if ok then
			while true do
				for _, en in ipairs(pages:GetCurrentPage()) do
					local id = tonumber(string.match(en.key, "^u(%d+)$"))
					if id and not EXCLUDE[id] and (tonumber(en.value) or 0) > 0 then
						winners += 1
					end
				end
				if pages.IsFinished then
					break
				end
				pages:AdvanceToNextPageAsync()
			end
		end
		print("DEVCMD|F_WINBOARD winners", winners)

		-- everyone who joined: language + tutorial progress
		local langs, tut, tutAny = {}, {}, 0
		for i, e in ipairs(settingIds) do
			waitBudget(Enum.DataStoreRequestType.GetAsync)
			local ok2, data = pcall(function()
				return settings:GetAsync(e.key)
			end)
			if ok2 and type(data) == "table" then
				local l = tostring(data.Lang)
				langs[l] = (langs[l] or 0) + 1
				if type(data.TutSeen) == "string" and data.TutSeen ~= "" then
					tutAny += 1
					for s in string.gmatch(data.TutSeen, "[^,]+") do
						tut[s] = (tut[s] or 0) + 1
					end
				end
			end
			if i % 100 == 0 then
				print("DEVCMD|F_PROGRESS", i, "/", #settingIds)
			end
		end
		local lp, tp = {}, {}
		for k, n in pairs(langs) do
			table.insert(lp, k .. "=" .. n)
		end
		for k, n in pairs(tut) do
			table.insert(tp, k .. "=" .. n)
		end
		print("DEVCMD|F_LANG", table.concat(lp, " "))
		print("DEVCMD|F_TUT any", tutAny, table.concat(tp, " "))
		print("DEVCMD|F_DONE")
	end,
}
