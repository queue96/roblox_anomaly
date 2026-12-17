--!strict
-- LightningFX.client.luau — ฟ้าแลบตรงจังหวะสำคัญของผีใหญ่ (Remotes.BigFX "flash")
--   ผู้ใช้ 2026-12-13: ผีใหญ่ต้องปิดไฟร้าน ผู้เล่นกลัวจนไม่กล้าเปิดไฟฉาย = มองไม่เห็นอะไรเลย ไม่ได้ประสบการณ์เต็มที่
--   -> ฟ้าแลบแวบสั้นๆ ทั้งในร้านและบนถนน ให้เห็นผีชัดตรงจังหวะที่น่ากลัวที่สุด แล้วกลับมามืดเหมือนเดิม + ฟ้าร้องตามมา
--   ใช้ไฟจริง (PointLight ฝั่งผู้เล่น ทำเงาได้) ไม่ใช่แค่ทำจอขาว: จอขาวเฉยๆ บนฉากมืดสนิทจะเห็นแค่สีเทา ไม่เห็นรูปร่าง
--   ไม่แตะ Lighting ที่ server ตั้ง (ไฟดับ/สะพานไฟ) และไม่แตะไฟร้าน = ไม่ทำให้ไฟร้านติดค้าง
--   server: fx:FireAllClients("flash", แรง 0..1?, ตำแหน่งแสงนอกร้าน?, แรงแสงในร้าน 0..1?, ฟ้าร้อง?) · MaeNakEvent / BigEvents (เปรต)
--   เปรตเอามือควานบนหลังคา: แสงนอกร้านย้ายไปอยู่เหนือมือ + แสงในร้าน 70-80% (ผู้ใช้ 2026-12-13 ให้แลบตรงจังหวะมือ)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local DeviceInfo = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DeviceInfo")) :: any
local IS_PHONE = DeviceInfo.IsPhone() == true

local THUNDER_ID = "rbxassetid://9120016037" -- เสียงฟ้าร้องเดิมของเกม (ระบบฝนที่ตัดออก 2026-11-16)
local COLOR = Color3.fromRGB(205, 218, 255)
-- จุดแสง: กลางร้านใต้หลังคา (เห็นแขนแม่นาคในร้าน) + เหนือถนนระหว่างร้านกับผี (ส่องหน้าเปรต/ผู้หญิงบนถนน)
--   เดิมวางไว้หลังเปรต (z -42): ด้านหน้าที่หันเข้าร้านอยู่ในเงา คนในร้านเห็นแค่ดำ (ทดสอบ 2026-12-13)
local SPOTS = {
	{ pos = Vector3.new(0, 10.6, 18), range = 28, peak = 5 },
	{ pos = Vector3.new(0, 30, -3), range = 50, peak = 8 },
}

type Rig = { folder: Folder, lights: { PointLight }, cc: ColorCorrectionEffect, frame: Frame, thunder: Sound }
local rig: Rig? = nil

local function build(): Rig
	local cur = rig
	if cur and cur.folder.Parent then
		return cur
	end
	if cur then
		if cur.cc.Parent then
			cur.cc:Destroy()
		end
		if cur.frame.Parent then
			cur.frame.Parent:Destroy()
		end
	end
	local folder = Instance.new("Folder")
	folder.Name = "LightningFX_Local"
	local lights = {}
	for _, sp in ipairs(SPOTS) do
		local p = Instance.new("Part")
		p.Name = "Flash"
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Transparency = 1
		p.Size = Vector3.one * 0.2
		p.Position = sp.pos
		local l = Instance.new("PointLight")
		l.Color = COLOR
		l.Range = sp.range
		l.Brightness = 0
		l.Shadows = not IS_PHONE -- มือถือปิดเงาไฟฟ้าแลบชั่วคราว (0.5 วิ) กันเฟรมกระตุกจังหวะผีใหญ่บุก
		l.Enabled = false
		l.Parent = p
		p.Parent = folder
		table.insert(lights, l)
	end
	-- ฟ้าร้อง: Sound ใต้ Folder ใน Workspace = เสียง 2D ได้ยินเท่ากันทั้งแมพ
	local thunder = Instance.new("Sound")
	thunder.Name = "Thunder"
	thunder.SoundId = THUNDER_ID
	thunder.Volume = 0.5
	local sfx = SoundService:FindFirstChild("SFX")
	if sfx and sfx:IsA("SoundGroup") then
		thunder.SoundGroup = sfx
	end
	local eq = Instance.new("EqualizerSoundEffect")
	eq.LowGain = 3
	eq.MidGain = 0
	eq.HighGain = -2
	eq.Parent = thunder
	thunder.Parent = folder
	folder.Parent = Workspace

	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "LightningFlash"
	cc.TintColor = Color3.new(1, 1, 1)
	cc.Enabled = false
	cc.Parent = Lighting

	local gui = Instance.new("ScreenGui")
	gui.Name = "LightningFlash"
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.ResetOnSpawn = false
	gui.DisplayOrder = -4
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = COLOR
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local made: Rig = { folder = folder, lights = lights, cc = cc, frame = frame, thunder = thunder }
	rig = made
	return made
end
task.defer(build) -- สร้างล่วงหน้า: เสียงฟ้าร้องโหลดเสร็จก่อนใช้จริง

local busy = false
local function strike(power: number, outPos: Vector3?, insideK: number, thunder: boolean)
	if busy then
		return
	end
	busy = true
	local r = build()
	-- แสงนอกร้าน: ตำแหน่งที่ server ระบุ (เหนือมือเปรต) หรือจุดเดิมเหนือถนน
	local outPart = r.lights[2].Parent :: BasePart
	outPart.Position = outPos or SPOTS[2].pos
	r.lights[2].Range = if outPos then 36 else SPOTS[2].range
	local mult = { insideK, 1 }
	local function set(k: number)
		for i, l in ipairs(r.lights) do
			l.Enabled = k > 0.01
			l.Brightness = SPOTS[i].peak * k * power * mult[i]
		end
		r.cc.Enabled = k > 0.01
		r.cc.Brightness = 0.1 * k * power
		r.cc.TintColor = Color3.new(1, 1, 1):Lerp(COLOR, k)
		r.frame.BackgroundTransparency = 1 - 0.22 * k * power
	end
	task.spawn(function()
		-- แวบ-ดับ-แวบยาว แล้วจางเร็ว (เหมือนฟ้าแลบจริง ไม่ใช่ไฟเปิดปิด)
		set(1)
		task.wait(0.06)
		set(0.15)
		task.wait(0.07 + math.random() * 0.05)
		set(1)
		task.wait(0.14 + math.random() * 0.08)
		local t0 = os.clock()
		while true do
			local k = 1 - (os.clock() - t0) / 0.35
			if k <= 0 then
				break
			end
			set(k * k)
			task.wait()
		end
		set(0)
		busy = false
	end)
	-- ฟ้าร้องตามมา (แสงมาก่อนเสียง) · แลบติดๆ กันหลายครั้ง: server ปิดเสียงบางครั้งไม่ให้ฟ้าร้องซ้อนกัน
	if not thunder then
		return
	end
	task.delay(0.6 + math.random() * 0.9, function()
		local s = r.thunder:Clone()
		s.PlaybackSpeed = 0.9 + math.random() * 0.15
		s.Volume = r.thunder.Volume * (0.7 + 0.3 * power)
		s.Parent = r.folder
		s:Play()
		s.Ended:Once(function()
			s:Destroy()
		end)
		task.delay(20, function()
			if s.Parent then
				TweenService:Create(s, TweenInfo.new(1), { Volume = 0 }):Play()
				task.delay(1.1, function()
					s:Destroy()
				end)
			end
		end)
	end)
end

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local remote = remotes:WaitForChild("BigFX", 60)
if remote and remote:IsA("RemoteEvent") then
	remote.OnClientEvent:Connect(function(kind: any, a: any, b: any, c: any, d: any)
		if kind == "flash" then
			strike(
				if type(a) == "number" then math.clamp(a, 0.2, 1) else 1,
				if typeof(b) == "Vector3" then b else nil,
				if type(c) == "number" then math.clamp(c, 0, 1) else 1,
				d ~= false
			)
		end
	end)
end
