--!strict
-- SamingRaidAmbience.client.luau (Lobby) — บรรยากาศวัดหลังโดนบุก (ผู้ใช้ 2026-12-09: เอาเสียงเสือใน Lobby ออกแล้ว เหลือเฉพาะฝูงนกตกใจตอนเปิดฉาก)
--   เปิด/ปิดตาม ReplicatedStorage attribute "SamingRaid" (server/SamingRaid ENABLED)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CENTER = Vector3.new(0, 6, 32) -- กลางลานวัด

-- ---------------------------------------------------------------- ฝูงนกตกใจบินหนีจากต้นไม้ (ชิ้นส่วนเรียบง่ายบนเครื่องนี้ ไม่มีรูปอัปโหลด)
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

-- ---------------------------------------------------------------- ฉากเปิดตอนเข้า Lobby
--   LobbyIntro: กล้องบินผ่านหมอก 6.5 วิหลัง IntroReady แล้วหมอกเปิด -> นกแตกฝูงบินหนี (ไม่มีเสียงเสือคำรามแล้ว)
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
	task.delay(0.25, function()
		flock(Vector3.new(-22, 17, 62), 9)
		flock(Vector3.new(34, 18, 104), 7)
		flock(Vector3.new(-38, 18, 110), 7)
	end)
end)
