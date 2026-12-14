--!strict
-- MaeNakWardFX.client.luau (Lobby) — บรรยากาศเขตอาคมแม่นาค เฉพาะเครื่องตัวเอง (server/MaeNakWard สร้างฉาก)
--   · เปลไม้ไผ่นอกรั้วตรงจุดขาด แกว่งเองเบาๆ ตลอด และแรงขึ้นเป็นพักๆ (ไม่มีลมแรงพอจะไกวขนาดนั้น)
--   · เสียงกล่อมเด็กแว่วจากเปล (เพลงเดียวกับแม่นาคในเกม) ได้ยินเมื่อเดินเข้าใกล้จุดขาด ไกลออกไป = เงียบ
--   เปิด/ปิดตาม ReplicatedStorage attribute "MaeNakWard"
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local LULLABY = "rbxassetid://76676091976348" -- MaeNak_Lullaby (server/MaeNakEvent.LullabyId ในแมพปั๊ม)

if ReplicatedStorage:GetAttribute("MaeNakWard") == false then
	return
end
local ward = Workspace:WaitForChild("MaeNakWard", 30)
if not ward then
	return
end
local cradle = ward:WaitForChild("WardCradle", 15)
if not (cradle and cradle:IsA("Model")) then
	return
end
task.wait(1) -- รอชิ้นในเปล replicate ครบ

local pivot = cradle:GetAttribute("SwingAt")
if typeof(pivot) ~= "Vector3" then
	return
end
local parts: { BasePart } = {}
local orig: { CFrame } = {}
for _, d in ipairs(cradle:GetChildren()) do
	if d:IsA("BasePart") and d.Name == "WardCradleSwing" then
		table.insert(parts, d)
		table.insert(orig, d.CFrame)
	end
end

-- ---------------------------------------------------------------- เสียงกล่อม (3 มิติที่ตัวเปล)
local holder = Instance.new("Part")
holder.Name = "WardLullaby"
holder.Anchored = true
holder.CanCollide = false
holder.CanQuery = false
holder.CanTouch = false
holder.Transparency = 1
holder.Size = Vector3.new(0.2, 0.2, 0.2)
holder.Position = Vector3.new(pivot.X, pivot.Y - 3.5, pivot.Z)
holder.Parent = Workspace
local song = Instance.new("Sound")
song.Name = "Lullaby"
song.SoundId = LULLABY
song.Looped = true
song.Volume = 0.55
song.RollOffMode = Enum.RollOffMode.InverseTapered
song.RollOffMinDistance = 6
song.RollOffMaxDistance = 55
song.Parent = holder
local rev = Instance.new("ReverbSoundEffect")
rev.DecayTime = 2.4
rev.WetLevel = -4
rev.DryLevel = -2
rev.Parent = song
song:Play()

-- ---------------------------------------------------------------- เปลแกว่ง (รอบแกนคานบน แนว X)
local rng = Random.new()
local surgeAt = os.clock() + rng:NextNumber(10, 22)
local surge = 0
local cfs = table.create(#parts)
RunService.Heartbeat:Connect(function(dt: number)
	if #parts == 0 then
		return
	end
	local cam = Workspace.CurrentCamera
	if cam and (cam.CFrame.Position - pivot).Magnitude > 140 then
		return -- ไกลมาก มองไม่เห็นอยู่แล้ว
	end
	local now = os.clock()
	if now >= surgeAt then
		surge = 1
		surgeAt = now + rng:NextNumber(14, 30)
	end
	surge = math.max(0, surge - dt * 0.12)
	local ang = math.rad(7 + 16 * surge) * math.sin(now * 1.25)
	local rot = CFrame.new(pivot) * CFrame.Angles(ang, 0, 0) * CFrame.new(-pivot)
	for i, p in ipairs(parts) do
		cfs[i] = rot * orig[i]
	end
	Workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end)
