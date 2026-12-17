--!strict
-- AdminPanel.server.luau
-- โหมด admin: เรียกอีเวนต์ / ลูกค้า / ผีแต่ละตัวได้ทันทีโดยไม่ต้องรอสุ่ม (แผงอยู่ใน client/AdminPanel.client.luau, กด F2)
--   ใช้ได้เฉพาะ: ใน Studio, เจ้าของ experience, หรือ user ใน ADMINS
--   คำสั่งส่งต่อให้ CoreLoop ผ่าน ServerStorage.DevDecision (BindableEvent เดียวกับที่ใช้ทดสอบจาก Command Bar)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local HttpService = game:GetService("HttpService")

local AnomalyManager = require(script.Parent:WaitForChild("AnomalyManager"))
local LanguageModule = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LanguageModule")) :: any

local ADMINS = {
	[5022620650] = true, -- queue966 (เจ้าของ experience)
	[8243838297] = true, -- Aunival_Games
}

-- คำสั่งที่กดได้ (ชื่อตรงกับที่ CoreLoop รับใน DevDecision)
local ALLOWED = {
	walker = true, car = true, tuktuk = true, bicycle = true, spawn = true, ajarndam = true,
	racer = true, party = true, parade = true,
	powercut = true,
	lose = true, -- ทุกคนตาย (แพ้ทั้งร้าน: ธูปหมด)
	-- 2026-11-03
	shopready = true, -- จัดร้านพร้อมขายทันที
	fuelempty = true, fuelfull = true, -- น้ำมันในตู้หมด / เต็ม
	hungry = true, offer = true, dessert = true, -- ศาลหมดเวลาคุ้มครอง / ถวายแล้ว / แจกขนม
	["curse:shake"] = true, ["curse:slow"] = true, ["curse:stumble"] = true,
	intro = true, win = true, -- คัทซีนเปิดคืน / ชนะทันที (คัทซีนเช้า + สรุปผล)
	["win:normal"] = true, ["win:true"] = true, ["win:secret"] = true, -- ทดสอบฉากจบแต่ละแบบ (ข้าวต้มมื้อเช้า / เจ้าที่คุ้มครอง / กะดึกตลอดกาล)
	["win:wpalms"] = true, ["win:wpshaman"] = true, ["win:wpdark"] = true, -- ฉากจบคืนวันพระ 7–9
	["win:paranoid"] = true, -- ฉากจบ 6 ลูกค้าคนไหนก็ผีหมด! (ไม่บวกกระดาน ค่าเฝ้าร้าน 0)
	["linger:knock:build"] = true, ["linger:knock:mimic"] = true, ["linger:knock:fake"] = true, -- ปอบเคาะแผงแต่ละแบบ (shared/KnockPlan)
	["linger:roof:fake"] = true, ["linger:roof:leave"] = true,
	["linger:circle:inside"] = true, ["linger:circle:leave"] = true,
	["linger:knock"] = true, ["linger:circle"] = true, ["linger:roof"] = true, -- ผีวนหลังปิดแผง (GhostLinger)
	["scenery:Tani"] = true, ["scenery:Scarecrow"] = true, ["scenery:Shadow"] = true, ["scenery:hide"] = true, -- ผีฉาก
}

-- ผีใหญ่ (เดิมปุ่มบนแผงส่งไปแต่ไม่อยู่ใน ALLOWED จึงกดแล้วไม่มีอะไรเกิดขึ้น)
local BIG = { ["big:Krasue"] = true, ["big:Pret"] = true, ["big:Pret:leave"] = true, ["big:Pret:fake"] = true, ["big:Saming"] = true, ["big:MaeNak"] = true,["big:Funeral"] = true, ["big:Pop"] = true }

local remotes = ReplicatedStorage:FindFirstChild("Remotes") or Instance.new("Folder")
remotes.Name = "Remotes"
remotes.Parent = ReplicatedStorage
local AdminRemote = remotes:FindFirstChild("Admin") or Instance.new("RemoteEvent")
AdminRemote.Name = "Admin"
AdminRemote.Parent = remotes

local function isAdmin(p: Player): boolean
	return RunService:IsStudio() or ADMINS[p.UserId] == true or (game.CreatorType == Enum.CreatorType.User and p.UserId == game.CreatorId)
end

local function devDecision(): BindableEvent
	return ServerStorage:WaitForChild("DevDecision") :: BindableEvent
end

-- รายชื่อผีให้แผงแสดงปุ่ม
ReplicatedStorage:SetAttribute("AdminAnomalies", HttpService:JSONEncode(AnomalyManager.Keys))

local function onPlayer(p: Player)
	if isAdmin(p) then
		p:SetAttribute("Admin", true)
	end
end
Players.PlayerAdded:Connect(onPlayer)
for _, p in ipairs(Players:GetPlayers()) do
	onPlayer(p)
end

local last: { [Player]: number } = {}
AdminRemote.OnServerEvent:Connect(function(p: Player, cmd: any)
	if not isAdmin(p) or type(cmd) ~= "string" then
		return
	end
	if last[p] and os.clock() - last[p] < 0.3 then
		return -- กันกดรัว
	end
	last[p] = os.clock()
	-- หุ่นไล่กาย้ายจุด / กลับเสา: server/ScarecrowRoam ตัดสินที่เดียว ทุกคนเห็นเหมือนกัน (2026-11-22)
	-- กองกอย (server/Kongkoi): ผีฉากที่เห็นกันทุกคน
	local kk = string.match(cmd, "^kongkoi:(%w+)$")
	if kk == "show" or kk == "show1" or kk == "show2" or kk == "show3" or kk == "hide" then
		local ev = game:GetService("ServerStorage"):FindFirstChild("KongkoiCmd") :: BindableEvent?
		if ev then
			ev:Fire(string.sub(cmd, 9))
		end
		print(string.format("🛠️ [Admin %s] %s", p.Name, cmd))
		return
	end
	-- ผีโพง (server/PhiPhong): แพทเทิร์นไฟดับที่ 2 (เห็นกันทุกคน)
	local pp = string.match(cmd, "^phiphong:(%w+)$")
	if pp == "show" or pp == "powercut" or pp == "hide" then
		local ev = game:GetService("ServerStorage"):FindFirstChild("PhiPhongCmd") :: BindableEvent?
		if ev then
			ev:Fire(pp)
		end
		print(string.format("🛠️ [Admin %s] %s", p.Name, cmd))
		return
	end
	-- ผีขี่คอเพื่อน (server/ShoulderGhost): เกาะตัวเอง / เกาะเพื่อน / ปลดออก
	local sg = string.match(cmd, "^shoulder:(%w+)$")
	if sg == "self" or sg == "other" or sg == "hide" then
		local ev = ServerStorage:FindFirstChild("ShoulderGhostTest") :: BindableEvent?
		if ev then
			if sg == "hide" then
				ev:Fire("hide")
			elseif sg == "other" then
				local target: Player = p
				for _, other in ipairs(Players:GetPlayers()) do
					if other ~= p then
						target = other
						break
					end
				end
				ev:Fire(target)
			else
				ev:Fire(p)
			end
		end
		print(string.format("🛠️ [Admin %s] %s", p.Name, cmd))
		return
	end
	-- ผีพรายจำแลง (server/Doppelganger): สุ่ม / เจาะจง 4 แพทเทิร์น / ซ่อน
	local dp = string.match(cmd, "^doppel:(%w+)$")
	if dp == "random" or dp == "BlackoutIntruder" or dp == "PumpLoiter" or dp == "ShrineWatcher" or dp == "IceBoxCorner" or dp == "hide" then
		local ev = ServerStorage:FindFirstChild("DoppelgangerTest") :: BindableEvent?
		if ev then
			ev:Fire(if dp == "random" then nil else dp, p)
		end
		print(string.format("🛠️ [Admin %s] %s", p.Name, cmd))
		return
	end
	-- โหมดคืน / ระดับห้อง / สุ่มชุดผีประจำคืนใหม่ (NightCast)
	local nm = string.match(cmd, "^nightmode:(%w+)$")
	local rt = string.match(cmd, "^roomtier:(%w+)$")
	if nm == "nightmare" or nm == "normal" or nm == "auto" or rt == "newbie" or rt == "veteran" or cmd == "nightcast:reroll" then
		if nm == "auto" then
			ReplicatedStorage:SetAttribute("ForceMode", nil)
			ReplicatedStorage:SetAttribute("ForceRoomTier", nil)
		elseif nm then
			ReplicatedStorage:SetAttribute("ForceMode", nm)
		elseif rt then
			ReplicatedStorage:SetAttribute("ForceRoomTier", rt)
			if rt == "newbie" and ReplicatedStorage:GetAttribute("ForceMode") == "nightmare" then
				ReplicatedStorage:SetAttribute("ForceMode", nil)
			end
		end
		local okLoop, loop = pcall(function()
			return require(script.Parent:WaitForChild("CoreLoop")) :: any
		end)
		if okLoop and loop then
			if cmd == "nightcast:reroll" and loop.RollNightCast then
				local curMode = ReplicatedStorage:GetAttribute("NightMode")
				local curTier = ReplicatedStorage:GetAttribute("RoomTier")
				loop.RollNightCast(if type(curMode) == "string" then curMode else "normal", curTier ~= "newbie")
			elseif loop.ApplyMode then
				loop.ApplyMode(false)
				if loop.SyncAfterModeChange then
					loop.SyncAfterModeChange()
				end
			end
			if loop.Big and loop.Big.roll then
				loop.Big.roll()
			end
		elseif nm and nm ~= "auto" then
			ReplicatedStorage:SetAttribute("NightMode", nm)
		end
		print(string.format("🛠️ [Admin %s] %s", p.Name, cmd))
		return
	end
	if cmd == "scarecrow:move" or cmd == "scarecrow:home" then
		local ev = game:GetService("ServerStorage"):FindFirstChild("ScarecrowRoamCmd") :: BindableEvent?
		if ev then
			ev:Fire(string.sub(cmd, 11))
		end
		print(string.format("🛠️ [Admin %s] %s", p.Name, cmd))
		return
	end
	-- คัทซีนแบบกำหนดจำนวนคน (Studio): "intro@3" / "win@5" / "win:secret@4" = ผู้เล่นจริง + หุ่นทดสอบเติมให้ครบ (Cutscene.luau อ่าน attribute ครั้งเดียวแล้วล้าง)
	local cutKind, cutN = string.match(cmd, "^([%a:]+)@(%d)$")
	if (cutKind == "intro" or cutKind == "win" or cutKind == "win:normal" or cutKind == "win:true" or cutKind == "win:secret" or cutKind == "win:paranoid") and RunService:IsStudio() then
		local n = math.clamp(tonumber(cutN) or 0, 1, 6)
		devDecision():SetAttribute("CutsceneDummies", math.max(0, n - #Players:GetPlayers()))
		devDecision():Fire(cutKind)
		print(string.format("🛠️ [Admin %s] %s", p.Name, cmd))
		return
	end
	local key = string.match(cmd, "^anomaly:(.+)$")
	local killId = tonumber(string.match(cmd, "^kill:(%d+)$") or "")
	local reviveId = tonumber(string.match(cmd, "^revive:(%d+)$") or "")
	if killId then
		-- ให้ผู้เล่นคนนี้ตาย (ตัวเองหรือคนอื่นในห้อง): ล้มนอน จอตาย เลือกเกิดใหม่ (เฉพาะคนนั้น) หรือกลับ Lobby
		if not Players:GetPlayerByUserId(killId) then
			return
		end
		devDecision():Fire("kill:" .. killId)
	elseif reviveId then
		-- ชุบคนที่ตาย (คนเดียว): ลุกขึ้นตรงที่ล้ม เล่นต่อ
		if not Players:GetPlayerByUserId(reviveId) then
			return
		end
		devDecision():Fire("revive:" .. reviveId)
	elseif key then
		if not AnomalyManager.Anomalies[key] then
			return
		end
		devDecision():SetAttribute("ForceAnomaly", key) -- ลูกค้าคันถัดไปเป็นผีตัวนี้
		-- "ghost" = CoreLoop สุ่มชนิดลูกค้าแบบเกมจริง เฉพาะชนิดที่ผีตัวนี้เกิดได้ (เดิม "spawn" = มอไซค์/ซาเล้งเสมอ)
		devDecision():Fire(AnomalyManager.KindFor(key) == "walker" and "walker" or "ghost")
	elseif cmd == "testmode:on" or cmd == "testmode:off" then
		-- โหมดทดสอบ: เกมไม่สุ่มอะไรเอง (ลูกค้า ขาจร ฝน ไฟดับ ผีใหญ่ ผีฉาก สวดเรียกผี ศาลหลอก) มีแต่ที่กดจากแผงนี้
		-- อ่านจาก ReplicatedStorage attribute "TestMode" (CoreLoop / Weather / client SceneryGhosts / HauntEffects)
		ReplicatedStorage:SetAttribute("TestMode", cmd == "testmode:on")
	elseif cmd == "shop:elephant" or cmd == "shop:fastpray" or cmd == "shop:sandals" or cmd == "shop:ghostbook" or cmd == "shop:prank" or cmd == "shop:prankself" or cmd == "shop:incense" then
		-- ร้านค้า Robux แบบไม่หักเงิน (server/RobuxShop): elephant = ให้/เอาไฟฉายตราช้างคืน
		local ev = game:GetService("ServerStorage"):FindFirstChild("RobuxShopTest")
		if ev and ev:IsA("BindableEvent") then
			ev:Fire(p, string.sub(cmd, 6))
		end
	elseif BIG[cmd] then
		devDecision():Fire(cmd) -- ผีใหญ่บุกประชิด (CoreLoop รับ "big:<ชื่อ>")
	elseif ALLOWED[cmd] then
		if (cmd == "win:wpalms" or cmd == "win:wpshaman" or cmd == "win:wpdark") and not LanguageModule.IsWanPhraEndingsEnabled() then
			return
		end
		devDecision():Fire(cmd)
	else
		return
	end
	print(string.format("🛠️ [Admin %s] %s", p.Name, cmd))
end)
