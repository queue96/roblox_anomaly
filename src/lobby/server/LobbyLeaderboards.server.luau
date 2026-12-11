-- LobbyLeaderboards.server.luau
-- อัปเดตป้ายอันดับวัดจาก OrderedDataStore ทุก 2 นาที
-- และตั้ง attribute บน Player ให้ป้ายชื่อเหนือหัว (LobbyNameplates.server) ใช้:
--   Completions = จำนวนรอบที่เล่นจบ, CompletionsRank = อันดับบนป้าย "จบเกมมากที่สุด" (nil = ไม่ติดอันดับ)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LeaderboardStats = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LeaderboardStats"))
local Bilingual = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Bilingual")) -- ป้ายแสดงตามภาษาของแต่ละคน

local BOARDS = {
	{ model = "LeaderboardDonations", category = "donations", title = "ผู้ร่วมทำบุญสูงสุด", titleEN = "Top Donors", titleID = "Donatur Teratas", titlePT = "Maiores Doadores", titleES = "Mayores Donantes", suffix = "\u{E002}", suffixEN = "\u{E002}", suffixID = "\u{E002}", suffixPT = "\u{E002}", suffixES = "\u{E002}", color = Color3.fromRGB(232, 190, 92) },
	{ model = "LeaderboardCompletions", category = "completions", title = "รอดคืนมากที่สุด", titleEN = "Most Nights Survived", titleID = "Malam Selamat Terbanyak", titlePT = "Mais Noites Sobrevividas", titleES = "Más Noches Sobrevividas", suffix = "คืน", suffixEN = "nights", suffixID = "malam", suffixPT = "noites", suffixES = "noches", color = Color3.fromRGB(126, 190, 152) },
}
-- ป้าย "สะสมสิ่งผิดปกติมากที่สุด" เอาออก (ผู้ใช้ 2026-12-09) · ไฟล์ place ไม่ถูกแก้: ลบโมเดลตอนรัน (แบบ LobbyLite)
--   สถิติ "anomalies" ยังเก็บตามเดิม (LeaderboardStats) อยากได้ป้ายคืน = เอาชื่อออกจากรายการนี้ + ใส่ spec กลับใน BOARDS
--   spec เดิม: { model = "LeaderboardAnomalies", category = "anomalies", title = "สะสมสิ่งผิดปกติมากที่สุด", titleEN = "Most Anomalies Found", ... color = (190, 122, 164) }
local REMOVED_BOARDS = { "LeaderboardAnomalies" }
task.spawn(function()
	local lobby = workspace:WaitForChild("TempleLobby", 30)
	for _, name in ipairs(REMOVED_BOARDS) do
		local m = lobby and lobby:FindFirstChild(name)
		if m then
			m:Destroy()
		end
	end
end)

local names: { [number]: string } = {}
local lastCompletionRanks: { [number]: { rank: number, value: number } } = {}

-- จำนวนรอบที่จบของคนที่เพิ่งเข้ามา (อันดับใช้ผลรอบล่าสุดของป้าย)
local function loadCompletions(p: Player)
	local r = lastCompletionRanks[p.UserId]
	if r then
		p:SetAttribute("CompletionsRank", r.rank)
	end
	local value = LeaderboardStats.GetValue("completions", p.UserId)
	if value and p.Parent then
		p:SetAttribute("Completions", value)
	end
end
Players.PlayerAdded:Connect(loadCompletions)
for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(loadCompletions, p)
end

local function displayName(userId: number): string
	if names[userId] then
		return names[userId]
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	names[userId] = if ok then name else "ผู้เล่น " .. tostring(userId)
	return names[userId]
end

-- ป้ายแบบตาราง: หัวป้าย + แถวละ 1 คน (อันดับ · รูปหัว · ชื่อชิดซ้าย · สถิติชิดขวา) มีเส้นคั่นแถว ไม่มีเส้นคั่นคอลัมน์
--   ข้อความอยู่ด้าน Back ของแผ่นป้าย (หันเข้าลานวัด ดู MapBuilder.BuildTempleLobby มุมป้าย)
local INK = Color3.fromRGB(17, 13, 11)
local CREAM = Color3.fromRGB(238, 229, 204)
local DIM = Color3.fromRGB(165, 156, 136)
local LINE = Color3.fromRGB(90, 80, 64)
local FONT = Font.fromEnum(Enum.Font.SpecialElite)

local function boardCanvas(model: Model): Frame?
	local face = model:FindFirstChild("DonationBoard_Face", true)
	if not face or not face:IsA("BasePart") then
		return nil
	end
	for _, old in ipairs(face:GetChildren()) do
		if old.Name == "TempleLeaderboard" or old.Name == "TempleText" then
			old:Destroy()
		end
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "TempleLeaderboard"
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 34
	gui.LightInfluence = 0.25
	gui.Parent = face
	local root = Instance.new("Frame")
	root.Name = "Board"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundColor3 = INK
	root.BackgroundTransparency = 0.12
	root.BorderSizePixel = 0
	root.Parent = gui
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 26)
	pad.PaddingBottom = UDim.new(0, 22)
	pad.PaddingLeft = UDim.new(0, 30)
	pad.PaddingRight = UDim.new(0, 30)
	pad.Parent = root
	return root
end

local function text(parent: Instance, props: { [string]: any }): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.FontFace = FONT
	l.TextColor3 = CREAM
	l.TextStrokeColor3 = Color3.new(0, 0, 0)
	l.TextStrokeTransparency = 0.6
	l.TextTruncate = Enum.TextTruncate.AtEnd
	for k, v in pairs(props) do
		(l :: any)[k] = v
	end
	l.Parent = parent
	return l
end

local TITLE_H = 70
local ROWS = 10 -- แถวเล็กลง แสดงได้ 10 อันดับต่อป้าย

local function drawBoard(root: Frame, spec: { [string]: any }, rows: { { userId: number, value: number } })
	local titleLbl = text(root, {
		Name = "Title",
		Size = UDim2.new(1, 0, 0, TITLE_H - 16),
		Text = spec.title,
		TextColor3 = spec.color,
		TextSize = 42,
	})
	Bilingual.Text(titleLbl, spec.title, spec.titleEN or spec.title, { id = spec.titleID, pt = spec.titlePT, es = spec.titleES })
	-- เส้นใต้หัวป้าย (สีของป้าย)
	local head = Instance.new("Frame")
	head.Position = UDim2.new(0, 0, 0, TITLE_H - 8)
	head.Size = UDim2.new(1, 0, 0, 3)
	head.BackgroundColor3 = spec.color
	head.BackgroundTransparency = 0.3
	head.BorderSizePixel = 0
	head.Parent = root

	local body = Instance.new("Frame")
	body.Name = "Rows"
	body.Position = UDim2.new(0, 0, 0, TITLE_H)
	body.Size = UDim2.new(1, 0, 1, -TITLE_H)
	body.BackgroundTransparency = 1
	body.Parent = root
	if #rows == 0 then
		local empty = text(body, { Size = UDim2.new(1, 0, 0.5, 0), Position = UDim2.fromScale(0, 0.2), Text = "ยังไม่มีข้อมูล", TextColor3 = DIM, TextSize = 34 })
		Bilingual.Text(empty, "ยังไม่มีข้อมูล", "No records yet", { id = "Belum ada data", pt = "Ainda sem registros", es = "Aún no hay registros" })
		return
	end
	local rowH = 1 / ROWS
	for rank, row in ipairs(rows) do
		local r = Instance.new("Frame")
		r.Name = "Row" .. rank
		r.Position = UDim2.fromScale(0, (rank - 1) * rowH)
		r.Size = UDim2.fromScale(1, rowH)
		r.BackgroundTransparency = 1
		r.Parent = body
		-- อันดับ
		text(r, {
			Size = UDim2.new(0, 42, 1, 0),
			Text = tostring(rank),
			TextSize = 28,
			TextColor3 = if rank == 1 then spec.color else DIM,
			TextXAlignment = Enum.TextXAlignment.Left,
		})
		-- รูปหัวผู้เล่น (Roblox headshot)
		local pic = Instance.new("ImageLabel")
		pic.AnchorPoint = Vector2.new(0, 0.5)
		pic.Position = UDim2.new(0, 44, 0.5, 0)
		pic.Size = UDim2.new(0.8, 0, 0.8, 0)
		pic.SizeConstraint = Enum.SizeConstraint.RelativeYY
		pic.BackgroundColor3 = Color3.fromRGB(40, 34, 28)
		pic.BorderSizePixel = 0
		pic.Image = ("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150"):format(row.userId)
		pic.Parent = r
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = pic
		-- ชื่อชิดซ้าย
		text(r, {
			Position = UDim2.new(0, 98, 0, 0),
			Size = UDim2.new(0.66, -98, 1, 0),
			Text = displayName(row.userId),
			TextSize = 28,
			TextXAlignment = Enum.TextXAlignment.Left,
		})
		-- สถิติชิดขวา
		local statLbl = text(r, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.new(0.34, 0, 1, 0),
			Text = ("%d %s"):format(row.value, spec.suffix),
			TextSize = 27,
			TextColor3 = spec.color,
			TextXAlignment = Enum.TextXAlignment.Right,
		})
		Bilingual.Text(statLbl, ("%d %s"):format(row.value, spec.suffix), ("%d %s"):format(row.value, spec.suffixEN or spec.suffix), {
			id = ("%d %s"):format(row.value, spec.suffixID or spec.suffixEN or spec.suffix),
			pt = ("%d %s"):format(row.value, spec.suffixPT or spec.suffixEN or spec.suffix),
			es = ("%d %s"):format(row.value, spec.suffixES or spec.suffixEN or spec.suffix),
		})
		-- เส้นคั่นแถว (ไม่ใส่ใต้แถวสุดท้าย)
		if rank < #rows then
			local line = Instance.new("Frame")
			line.AnchorPoint = Vector2.new(0, 1)
			line.Position = UDim2.fromScale(0, 1)
			line.Size = UDim2.new(1, 0, 0, 2)
			line.BackgroundColor3 = LINE
			line.BackgroundTransparency = 0.25
			line.BorderSizePixel = 0
			line.Parent = r
		end
	end
end

local function refreshBoard(spec: { [string]: any })
	local lobby = workspace:FindFirstChild("TempleLobby")
	local model = lobby and lobby:FindFirstChild(spec.model, true)
	if not model or not model:IsA("Model") then
		return
	end
	local rows = LeaderboardStats.GetTop(spec.category, ROWS)
	if spec.category == "completions" then
		local rankOf = {}
		for rank, row in ipairs(rows) do
			rankOf[row.userId] = { rank = rank, value = row.value }
		end
		for _, p in ipairs(Players:GetPlayers()) do
			local r = rankOf[p.UserId]
			p:SetAttribute("CompletionsRank", if r then r.rank else nil)
			if r then
				p:SetAttribute("Completions", r.value)
			end
		end
		lastCompletionRanks = rankOf
	end
	-- ชื่อผู้เล่นอ่านจากเว็บ (ช้า): เตรียมก่อนลบป้ายเก่า ป้ายจะไม่ว่างระหว่างรอ
	for _, row in ipairs(rows) do
		displayName(row.userId)
	end
	local root = boardCanvas(model)
	if root then
		drawBoard(root, spec, rows)
	end
end

task.spawn(function()
	-- ป้ายถูกสร้างใน Edit mode โดย DevCommand; รอไว้เผื่อเซิร์ฟเวอร์เริ่มก่อนฉากพร้อม
	for _ = 1, 30 do
		if workspace:FindFirstChild("TempleLobby") then
			break
		end
		task.wait(1)
	end
	while true do
		for _, spec in ipairs(BOARDS) do
			refreshBoard(spec)
		end
		task.wait(120)
	end
end)
