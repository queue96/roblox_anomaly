--!strict
-- SamingRaidAmbience.client.luau (Lobby) — เสียงเสือสมิงคำรามไกลๆ จากป่ารอบวัดเป็นพักๆ (ผู้ใช้ 2026-12-09 ธีมอัปเดตเสือสมิง)
--   เปิด/ปิดตาม ReplicatedStorage attribute "SamingRaid" (server/SamingRaid ENABLED) · เบา ไม่บ่อย ไม่แตะแสง/เพลง
--   ทุก 90-150 วิ สุ่มทิศรอบวัด ระยะ ~170 studs (ท้ายป่า) · บางครั้งตามด้วยเสียงขู่ต่ำ
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local ROAR_FAR = "rbxassetid://9120048118" -- Tiger Roars 1 (เสียงเดียวกับ client/SamingFX ในปั๊ม)
local GROWL = "rbxassetid://9120040852" -- Tiger Growls 4
local ROAR_BIG = "rbxassetid://9120047949" -- Tiger Roars 6 (จุดพีคในปั๊ม)
local Players = game:GetService("Players")
local CENTER = Vector3.new(0, 6, 32) -- กลางลานวัด

local function play(id: string, at: Vector3, volume: number, speed: number, dur: number, near: boolean?)
	local holder = Instance.new("Part")
	holder.Name = "SamingRaidSound"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.new(0.2, 0.2, 0.2)
	holder.Position = at
	holder.Parent = Workspace
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume
	s.PlaybackSpeed = speed
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = if near then 45 else 60
	s.RollOffMaxDistance = 600
	local g = SoundService:FindFirstChild("SFX")
	if g and g:IsA("SoundGroup") then
		s.SoundGroup = g
	end
	-- ไกลในป่า: ตัดเสียงแหลม เหลือแต่ทุ้มก้อง
	local eq = Instance.new("EqualizerSoundEffect")
	eq.LowGain, eq.MidGain, eq.HighGain = 3, if near then 0 else -4, if near then -6 else -18
	eq.Parent = s
	s.Parent = holder
	s:Play()
	task.delay(dur, function()
		holder:Destroy()
	end)
end

-- ---------------------------------------------------------------- ฝูงนกตกใจบินหนีจากต้นไม้ (ชิ้นส่วนเรียบง่ายบนเครื่องนี้ ไม่มีรูปอัปโหลด)
local RunService = game:GetService("RunService")
local function flock(origin: Vector3, count: number)
	local away = Vector3.new(origin.X - CENTER.X, 0, origin.Z - CENTER.Z)
	away = if away.Magnitude > 1 then away.Unit else Vector3.new(0, 0, 1)
	local birds = {}
	for i = 1, count do
		local m = Instance.new("Model")
		m.Name = "SamingRaidBird"
		local function piece(name: string, size: Vector3): Part
			local p = Instance.new("Part")
			p.Name = name
			p.Size = size
			p.Color = Color3.fromRGB(26, 24, 26)
			p.Material = Enum.Material.SmoothPlastic
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.Parent = m
			return p
		end
		local body = piece("Body", Vector3.new(0.25, 0.22, 0.6))
		local wl = piece("WingL", Vector3.new(0.9, 0.05, 0.35))
		local wr = piece("WingR", Vector3.new(0.9, 0.05, 0.35))
		m.Parent = Workspace
		local start = origin + Vector3.new((math.random() - 0.5) * 10, (math.random() - 0.5) * 4, (math.random() - 0.5) * 10)
		local dir = (away + Vector3.new((math.random() - 0.5) * 0.9, 0.45 + math.random() * 0.4, (math.random() - 0.5) * 0.9)).Unit
		table.insert(birds, { body = body, wl = wl, wr = wr, m = m, p = start, dir = dir, speed = 20 + math.random() * 10, phase = math.random() * 6.28, delay = i * 0.05 })
	end
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function(dt)
		local el = os.clock() - t0
		for _, b in ipairs(birds) do
			if el > b.delay then
				b.p += b.dir * b.speed * dt
				local cf = CFrame.lookAt(b.p, b.p + b.dir)
				local flap = math.sin(el * 22 + b.phase) * math.rad(50)
				b.body.CFrame = cf
				b.wl.CFrame = cf * CFrame.new(-0.12, 0, 0) * CFrame.Angles(0, 0, flap) * CFrame.new(-0.45, 0, 0)
				b.wr.CFrame = cf * CFrame.new(0.12, 0, 0) * CFrame.Angles(0, 0, -flap) * CFrame.new(0.45, 0, 0)
			end
		end
		if el > 6 then
			conn:Disconnect()
			for _, b in ipairs(birds) do
				b.m:Destroy()
			end
		end
	end)
end

-- ---------------------------------------------------------------- ฉากเปิดตอนเข้า Lobby (ผู้ใช้ 2026-12-09: คนกลับมาวันอัปเดตต้องแปลกใจ)
--   LobbyIntro: กล้องบินผ่านหมอก 6.5 วิหลัง IntroReady แล้วหมอกเปิด -> ตอนหมอกเปิด: เสือคำรามสนั่นจากกลางวัด + นกแตกฝูงบินหนี
--   เล่นครั้งเดียวต่อการเข้า (ไม่มีฉากเปิด = ไม่เล่น)
task.spawn(function()
	local lp = Players.LocalPlayer
	local t0 = os.clock()
	while lp:GetAttribute("IntroPending") ~= true and os.clock() - t0 < 20 do
		task.wait(0.2)
	end
	if lp:GetAttribute("IntroPending") ~= true then
		return
	end
	while lp:GetAttribute("IntroReady") ~= true and os.clock() - t0 < 90 do
		task.wait(0.2)
	end
	task.wait(5.4)
	if ReplicatedStorage:GetAttribute("SamingRaid") ~= true then
		return
	end
	play(ROAR_BIG, Vector3.new(-11, 8, 46), 2.4, 0.86, 6, true)
	task.delay(0.25, function()
		flock(Vector3.new(-22, 17, 62), 9)
		flock(Vector3.new(34, 18, 104), 7)
		flock(Vector3.new(-38, 18, 110), 7)
	end)
	task.delay(3.2, function()
		play(GROWL, Vector3.new(-11, 6, 46), 0.9, 0.62, 7, true)
	end)
end)

task.spawn(function()
	task.wait(40 + math.random() * 20) -- ไม่ทับช่วงเข้าเกม/ฉากเปิด
	while true do
		if ReplicatedStorage:GetAttribute("SamingRaid") == true then
			local a = math.random() * 2 * math.pi
			local at = CENTER + Vector3.new(math.cos(a), 0, math.sin(a)) * (160 + math.random() * 30)
			play(ROAR_FAR, at, 0.55, 0.9 + math.random() * 0.1, 7)
			if math.random() < 0.4 then
				task.delay(5 + math.random() * 2, function()
					play(GROWL, at + Vector3.new(math.random(-20, 20), 0, math.random(-20, 20)), 0.35, 0.65, 7)
				end)
			end
		end
		task.wait(90 + math.random() * 60)
	end
end)
