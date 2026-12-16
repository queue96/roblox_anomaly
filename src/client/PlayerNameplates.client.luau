--!strict
-- PlayerNameplates.client.luau
-- ป้ายชื่อระยะใกล้บนหัวเพื่อนร่วมทีม (ไม่แสดงบนหัวตัวเอง เพื่อไม่ให้บังกล้องบุคคลที่หนึ่ง)
--   - แสดงเฉพาะชื่อ (ไม่มีกรอบ/ไม่มีจุดสี) ฟอนต์ SpecialElite โทนครีมหม่นกลืนบรรยากาศมืด (ระยะ 18 studs)
--   - AlwaysOnTop = false (ไม่ทะลุกำแพง คงความหลอนเมื่อพลัดหลงกัน)
--   - วางต่ำกว่า QuickChatBubble (Y = 1.3 เทียบกับ QuickChat ที่ 2.2) ไม่ทับกันเวลาเพื่อนกดคุยด่วน
--   - ซ่อนอัตโนมัติระหว่างคัทซีน (CutsceneRunning == true)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local FONT = Font.fromEnum(Enum.Font.SpecialElite)
local TEXT_COLOR = Color3.fromRGB(205, 196, 178)
local INK = Color3.fromRGB(8, 7, 6)
local MAX_DISTANCE = 11

local folder = Instance.new("Folder")
folder.Name = "PlayerNameplates"
folder.Parent = playerGui

local entries: { [Player]: BillboardGui } = {}
local conns: { [Player]: { RBXScriptConnection } } = {}

local function isCutscene(): boolean
	return ReplicatedStorage:GetAttribute("CutsceneRunning") == true
end

local function clearEntry(target: Player)
	local bb = entries[target]
	if bb then
		bb:Destroy()
		entries[target] = nil
	end
end

local function attach(target: Player, char: Model)
	if target == localPlayer then
		return
	end
	clearEntry(target)

	local anchor = char:FindFirstChild("Head") or char:WaitForChild("Head", 5) or char:FindFirstChild("HumanoidRootPart")
	if not (anchor and anchor:IsA("BasePart") and char.Parent and target.Parent and target.Character == char) then
		return
	end
	clearEntry(target)

	local bb = Instance.new("BillboardGui")
	bb.Name = "Tag_" .. target.UserId
	bb.Adornee = anchor
	bb.Size = UDim2.fromOffset(180, 22)
	bb.StudsOffset = Vector3.new(0, if anchor.Name == "Head" then 1.3 else 2.75, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = MAX_DISTANCE
	bb.LightInfluence = 0.35
	bb.ResetOnSpawn = false
	bb.AutoLocalize = false
	bb.Enabled = not isCutscene()
	bb.Parent = folder

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "DisplayName"
	nameLabel.Size = UDim2.fromScale(1, 1)
	nameLabel.BackgroundTransparency = 1
	nameLabel.FontFace = FONT
	nameLabel.TextSize = 14
	nameLabel.TextColor3 = TEXT_COLOR
	nameLabel.TextTransparency = 0.22
	nameLabel.TextStrokeColor3 = INK
	nameLabel.TextStrokeTransparency = 0.45
	nameLabel.Text = target.DisplayName
	nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
	nameLabel.AutoLocalize = false
	nameLabel.Parent = bb

	entries[target] = bb
end

local function trackPlayer(target: Player)
	if target == localPlayer then
		return
	end
	local list: { RBXScriptConnection } = {}
	conns[target] = list

	table.insert(list, target.CharacterAdded:Connect(function(char)
		task.spawn(attach, target, char)
	end))
	table.insert(list, target.CharacterRemoving:Connect(function()
		clearEntry(target)
	end))

	if target.Character then
		task.spawn(attach, target, target.Character)
	end
end

local function untrackPlayer(target: Player)
	clearEntry(target)
	local list = conns[target]
	if list then
		for _, c in ipairs(list) do
			c:Disconnect()
		end
		conns[target] = nil
	end
end

ReplicatedStorage:GetAttributeChangedSignal("CutsceneRunning"):Connect(function()
	local show = not isCutscene()
	for _, bb in pairs(entries) do
		bb.Enabled = show
	end
end)

Players.PlayerAdded:Connect(trackPlayer)
Players.PlayerRemoving:Connect(untrackPlayer)
for _, p in ipairs(Players:GetPlayers()) do
	trackPlayer(p)
end
