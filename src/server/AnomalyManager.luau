-- AnomalyManager.luau (ModuleScript ฝั่ง Server)
-- Phase 4: รวมสิ่งผิดปกติ (Anomaly) ทั้งหมดของเกม "ปั๊มหลอดท้ายทุ่ง"
--   แต่ละผีมี apply(vehicle) = ทำให้รถ/ฉากผิดปกติ  และ reset() = คืนฉากให้ปกติ (ถ้าแตะของในฉาก)
--   CoreLoop สุ่มชื่อผีจาก AnomalyManager.Keys แล้วเรียก Apply(key, vehicle)
--   พอรถขี่ออกไปแล้ว CoreLoop เรียก ResetAnomalies() คืนวิทยุ หุ่นไล่กา ผีตานี น้ำมัน ให้กลับเป็นปกติ
-- ชื่อผี = คีย์บทพูดใน LanguageModule.Dialogues ด้วย
-- ระบบพนมมือ (เพิ่มเมื่อ 2026-10-28): ของผีทุกชิ้นติด tag "GhostOnly" (เห็นเฉพาะคนที่กำลังพนมมือ)
--   ส่วนของปกติที่ผีมาแทนที่ติด tag "NormalOnly" (หายไปตอนพนมมือ) — Client (PrayerController) สลับให้เฉพาะเครื่องตัวเอง
--   Server เก็บสถานะ "ไม่ได้พนมมือ" ไว้เสมอ: ของผีล่องหน ของปกติแสดงตามเดิม

local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local SoundBank = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SoundBank"))
local GhostFloat = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GhostFloat")) :: any
local Bilingual = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Bilingual")) -- ป้ายทะเบียนผีตามภาษาของแต่ละคน
local LanguageModule = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LanguageModule")) -- ชื่อลูกค้าบนป้ายมรณะ
local HumanNPC = require(script.Parent:WaitForChild("HumanNPC"))
local GhostNPC = require(script.Parent:WaitForChild("GhostNPC"))

local AnomalyManager = {}

-- ชื่อเดือนย่อบนป้ายมรณะ (Anomaly_Cemetery)
local TH_MONTHS = { "ม.ค.", "ก.พ.", "มี.ค.", "เม.ย.", "พ.ค.", "มิ.ย.", "ก.ค.", "ส.ค.", "ก.ย.", "ต.ค.", "พ.ย.", "ธ.ค." }
local EN_MONTHS = { "JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC" }

-- ---------------------------------------------------------------- เสียง (Creator Store ฟรี)
local SOUNDS = {
	RadioMusic = "rbxassetid://101156490081905", -- radio_song
	MonkChant = "rbxassetid://118042869785522", -- เสียงสวดมนต์นะโม ตัสสะ ที่นำเข้าใหม่ (ไม่ใช้ในวิทยุแล้ว)
	-- funeral_music_2 (เจ้าของเกมอัปโหลด 2026-11-08) ยาว 94.8 วิ: วิทยุผีเล่นเพลงงานศพแทนเสียงสวด
	-- (ไฟล์แรก funeral_music 109680101637101 ยาวแค่ 30 วิ วนซ้ำเร็วเกิน)
	FuneralMusic = "rbxassetid://92787263614050",
	RadioStatic = "rbxassetid://9117159106", -- Old Radio Click/Tuning/Buzz
	DogHowl = "rbxassetid://93714483057730", -- หมาหอน (ไฟล์ที่เจ้าของเกมอัปโหลด)
}

-- ---------------------------------------------------------------- ของในฉาก
local interactive = Workspace:WaitForChild("InteractiveProps")
local anomalyProps = Workspace:WaitForChild("AnomalyProps")
local radio = interactive:FindFirstChild("Radio")
local gasPump = (interactive:FindFirstChild("FuelPumps") or interactive):FindFirstChild("GasPump")
local fuelLiquid = gasPump and gasPump:FindFirstChild("FuelLiquid") :: BasePart?
local scarecrow = anomalyProps:FindFirstChild("Scarecrow") :: Model?
local tani = anomalyProps:FindFirstChild("PhiTaniGhost") :: Model?
-- rigged Tani (ServerStorage.GhostTemplates.ghost_tani) replaces the part ghost: feet on the ground where it stood,
-- facing the shop like the old one (its front was -Z of the torso)
if tani and GhostNPC.Has("ghost_tani") then
	local old = tani
	local p = old:GetPivot()
	local hit = Workspace:Raycast(p.Position + Vector3.new(0, 10, 0), Vector3.new(0, -40, 0), (function()
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Include
		rp.FilterDescendantsInstances = { Workspace.Terrain }
		return rp
	end)())
	local y = if hit then hit.Position.Y else p.Position.Y - 2.25
	-- face the spot where customers stop (tani_peek points at the driver); the old part ghost's pivot faced away
	local wps = Workspace:FindFirstChild("VehicleWaypoints")
	local stop = wps and wps:FindFirstChild("StopPoint") :: BasePart?
	local feet = Vector3.new(p.Position.X, y, p.Position.Z)
	local face = if stop then CFrame.lookAt(feet, Vector3.new(stop.Position.X, y, stop.Position.Z)) else CFrame.new(feet) * p.Rotation
	local m = GhostNPC.Spawn("ghost_tani", face, "tani_peek")
	if m then
		m.Name = "PhiTaniGhostModel"
		m.Parent = anomalyProps
		for _, d in ipairs(old:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Transparency = 1
				d.CanQuery = false
			elseif d:IsA("BillboardGui") then
				d.Enabled = false
			end
		end
		tani = m
	end
end

-- ค่าเดิมสำหรับ reset
local fuelColor = fuelLiquid and fuelLiquid.Color
local fuelMaterial = fuelLiquid and fuelLiquid.Material
local fuelSA = fuelLiquid and fuelLiquid:FindFirstChildOfClass("SurfaceAppearance") :: any
local fuelSAColor = fuelSA and fuelSA.Color
local scarecrowPivot = scarecrow and scarecrow:GetPivot()
local TANI_HIDDEN = 1
local TANI_SHOWN = 0.1

-- ---------------------------------------------------------------- helpers
local function setTransparency(root: Instance, t: number)
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") or d:IsA("Decal") then
			(d :: any).Transparency = t
		end
	end
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.FilterDescendantsInstances = { Workspace.Terrain }
local function groundAt(p: Vector3): number
	local hit = Workspace:Raycast(Vector3.new(p.X, p.Y + 40, p.Z), Vector3.new(0, -80, 0), groundParams)
	return if hit then hit.Position.Y else p.Y
end

-- ---------------------------------------------------------------- ม่านตาทิพย์ (เห็นเฉพาะตอนพนมมือ)
-- attribute ที่ Client ใช้: VeilProp (ชื่อ property) / VeilShow (ค่าตอนมองเห็น) / VeilHide (ค่าตอนซ่อน) / VeilFade (วินาที)
local GHOST_TAG = "GhostOnly"
local NORMAL_TAG = "NormalOnly"

local function veilProp(d: Instance): string?
	if d:IsA("BasePart") or d:IsA("Decal") then
		return "Transparency"
	elseif d:IsA("SurfaceGui") or d:IsA("BillboardGui") or d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("Beam") then
		return "Enabled"
	elseif d:IsA("Sound") then
		return "Volume"
	end
	return nil
end

local function veil(d: Instance, tag: string, prop: string, shown: any, hidden: any, fade: number?)
	d:SetAttribute("VeilProp", prop)
	d:SetAttribute("VeilShow", shown)
	d:SetAttribute("VeilHide", hidden)
	d:SetAttribute("VeilFade", fade);
	(d :: any)[prop] = if tag == GHOST_TAG then hidden else shown
	CollectionService:AddTag(d, tag)
end

local function selfAndDescendants(root: Instance): { Instance }
	local list = root:GetDescendants()
	table.insert(list, 1, root)
	return list
end

-- ของผี: เห็นเฉพาะตอนพนมมือ
--   showT = ความโปร่งตอนเห็น (ไม่ใส่ = ใช้ค่าปัจจุบัน ข้ามชิ้นที่ล่องหนอยู่แล้ว)
--   useShowAttr = ใช้ attribute ShowTransparency ของชิ้นส่วนผีที่ซ่อนไว้ในแม่แบบรถ (เฉพาะชิ้นที่มี)
local function ghostOnly(root: Instance, showT: number?, useShowAttr: boolean?, fade: number?)
	for _, d in ipairs(selfAndDescendants(root)) do
		local prop = veilProp(d)
		if prop == "Transparency" then
			local cur = (d :: any).Transparency
			local s = if useShowAttr then d:GetAttribute("ShowTransparency") elseif showT then showT elseif cur < 1 then cur else nil
			if s ~= nil then
				veil(d, GHOST_TAG, prop, s, 1, fade)
			end
		elseif prop == "Enabled" and not useShowAttr then
			if (d :: any).Enabled then
				veil(d, GHOST_TAG, prop, true, false, fade)
			end
		elseif prop == "Volume" then
			veil(d, GHOST_TAG, prop, (d :: any).Volume, 0, fade)
		end
	end
end

-- ของปกติ: หายไปตอนพนมมือ (เห็นของจริงที่ผีบังไว้)
local function normalOnly(root: Instance)
	for _, d in ipairs(selfAndDescendants(root)) do
		local prop = veilProp(d)
		if prop == "Transparency" then
			if (d :: any).Transparency < 1 then
				veil(d, NORMAL_TAG, prop, (d :: any).Transparency, 1)
			end
		elseif prop == "Enabled" then
			if (d :: any).Enabled then
				veil(d, NORMAL_TAG, prop, true, false)
			end
		elseif prop == "Volume" then
			veil(d, NORMAL_TAG, prop, (d :: any).Volume, 0)
		end
	end
end

-- เอา tag ออก (Client คืนค่าเอง: GhostOnly -> VeilHide, NormalOnly -> VeilShow)
local function unveil(root: Instance?)
	if not root then
		return
	end
	for _, d in ipairs(selfAndDescendants(root)) do
		CollectionService:RemoveTag(d, GHOST_TAG)
		CollectionService:RemoveTag(d, NORMAL_TAG)
	end
end

-- Clone ของในฉากเป็น "ร่างผี" แยกชิ้น (ไม่แตะ CFrame ของจริง เพราะ Client ทับ CFrame ของ Server ไม่ได้)
local function apparition(src: Instance, name: string): Instance
	local c = src:Clone()
	for _, d in ipairs(c:GetDescendants()) do
		if d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("Script") or d:IsA("ProximityPrompt") then
			d:Destroy()
		end
	end
	c.Name = name
	return c
end

local function driverOf(v: Model): Model?
	return v:FindFirstChild("DriverNPC") :: Model?
end

-- ชาวบ้านแบบใหม่ (HumanNPC, skinned mesh): ผีที่แก้หัว/หน้าใช้ร่างผีซ้อนแทนการแก้ชิ้นส่วน
--   ร่างผีเห็นตอนพนมมือ ตัวจริงหายไป
local function humanGhost(v: Model, kind: string): boolean
	local d = driverOf(v)
	if not (d and d:GetAttribute("Human")) then
		return false
	end
	local double, real = HumanNPC.MakeDouble(v, kind)
	if double then
		ghostOnly(double)
		for _, p in ipairs(real) do
			normalOnly(p)
		end
	end
	return true
end

-- วิทยุ: Sound อยู่ในชิ้นที่ใหญ่ที่สุดของโมเดลวิทยุ (เสียง 3D ได้ยินเฉพาะแถวร้าน)
local radioPart: BasePart? = nil
if radio then
	local best = 0
	for _, d in ipairs(radio:GetDescendants()) do
		if d:IsA("BasePart") then
			local s = d.Size.X * d.Size.Y * d.Size.Z
			if s > best then
				best = s
				radioPart = d
			end
		end
	end
end

local function radioSound(name: string, id: string, volume: number, looped: boolean): Sound?
	if not radioPart then
		return nil
	end
	local s = radioPart:FindFirstChild(name) :: Sound?
	if not s then
		s = Instance.new("Sound")
		s.Name = name
		s.Parent = radioPart
	end
	local snd = s :: Sound
	snd.SoundId = id
	snd.Volume = volume
	snd.Looped = looped
	snd.RollOffMode = Enum.RollOffMode.InverseTapered
	-- ได้ยินไกลขึ้น (เดิม 5/35: เดินห่างร้านนิดเดียวก็เงียบ) แต่เบาลง (RADIO_GAIN)
	snd.RollOffMinDistance = 8
	snd.RollOffMaxDistance = 70
	return snd
end
-- ความดังรวมของวิทยุ: ลด 30% (ทุกเสียงจากวิทยุ ทั้งค่าเริ่มต้นนี้และความดังของแต่ละสถานี SoundBank.RadioStations)
local RADIO_GAIN = 0.7
-- chant = เพลงงานศพของผีวิทยุ: ดังเองโดยไม่ต้องเปิดวิทยุ เบากว่าเสียงสวดเดิม (0.52 -> 0.32; ลอง 1.8 แล้วดังไป ผู้ใช้ 2026-11-08)
local RADIO_VOLUME = { music = 0.35 * RADIO_GAIN, chant = 0.32 * RADIO_GAIN, static = 0.38 * RADIO_GAIN }
local radioMusic = radioSound("RadioMusic", SOUNDS.RadioMusic, RADIO_VOLUME.music, true)
-- (ชื่อ Sound ยังเป็น "MonkChant" ให้ SettingsController จัดเข้ากลุ่มเพลง แต่เล่นเพลงงานศพแล้ว)
local radioChant = radioSound("MonkChant", SOUNDS.FuneralMusic, RADIO_VOLUME.chant, true)
local radioStatic = radioSound("RadioStatic", SOUNDS.RadioStatic, RADIO_VOLUME.static, false)
-- (เอาเสียงผีร้องโอเปร่าที่สุ่มดังจากวิทยุ pumpt_ghostsingging 127709670953007 ออกแล้ว ผู้ใช้สั่ง 2026-11-03)
if radioMusic then
	local eq = Instance.new("EqualizerSoundEffect") -- ตัดเสียงเบสออกให้เหมือนลำโพงวิทยุสังกะสีแตกๆ
	eq.LowGain = -20
	eq.MidGain = 8
	eq.HighGain = -10
	eq.Parent = radioMusic
	local dist = Instance.new("DistortionSoundEffect") -- เพิ่มความซ่าเหมือนคลื่นแทรกต่างจังหวัด
	dist.Level = 0.25
	dist.Parent = radioMusic
end
if radioChant then
	-- อู้อี้หนักๆ เหมือนดังลอดมาจากที่ไกล/ข้างฝา (ผู้ใช้ 2026-11-08): ตัดเสียงแหลมเกือบหมด เหลือทุ้มกับกลางตุ้บๆ
	local eq = Instance.new("EqualizerSoundEffect")
	eq.LowGain = -4
	eq.MidGain = -2
	eq.HighGain = -40
	eq.Parent = radioChant
	local dist = Instance.new("DistortionSoundEffect")
	dist.Level = 0.18
	dist.Parent = radioChant
	-- ระยะได้ยินเท่าเสียงวิทยุอื่น (radioSound 8-70 studs) ไม่ดังเต็มทั่วลานปั๊ม
end
if radioStatic then
	local eq = Instance.new("EqualizerSoundEffect")
	eq.LowGain = -10
	eq.MidGain = 0
	eq.HighGain = -20 -- ตัดเสียงซ่าแหลมๆ ออกให้ฟังสบายหู
	eq.Parent = radioStatic
end

-- ระบบเปิด/ปิดและสลับสถานีวิทยุลูกทุ่ง 5 คลื่น (เริ่มเกมมาปิดวิทยุให้เงียบ ถ้าผู้เล่นอยากฟังค่อยเดินไปกดเปิดเอง)
local currentStationIdx = 0
local radioUserOn = false
local radioOmenOn = false -- ลางผีใหญ่กำลังเล่นทางวิทยุ (ดูด้านล่าง): ห้ามเพลงลูกทุ่งดังทับ
local tunePrompt: ProximityPrompt? = nil

local function updateRadioPromptText()
	if tunePrompt then
		-- ข้อความจริงแต่ละภาษา: HUDController แปลตาม attribute "RadioOn"
		tunePrompt.ActionText = if radioUserOn then "Turn Off Radio" else "Turn On Radio"
		tunePrompt:SetAttribute("RadioOn", radioUserOn)
	end
end

local function turnOffRadio()
	radioUserOn = false
	if radioStatic then
		radioStatic.TimePosition = 0
		radioStatic:Play()
		task.delay(0.2, function()
			if radioStatic then
				radioStatic:Stop()
			end
		end)
	end
	if radioMusic and radioMusic.IsPlaying then
		radioMusic:Stop()
	end
	updateRadioPromptText()
end

local function tuneLukThungStation(idx: number?)
	if not radioMusic then
		return
	end
	radioUserOn = true
	if radioOmenOn then
		-- ลางผีใหญ่อยู่: จำไว้ว่าเปิด แล้วเพลงค่อยดังหลังลางจบ
		updateRadioPromptText()
		return
	end
	if radioChant and radioChant.IsPlaying then
		radioChant:Stop()
	end
	local stations = SoundBank.RadioStations
	if #stations == 0 then
		return
	end
	currentStationIdx = idx or ((currentStationIdx % #stations) + 1)
	local st = stations[currentStationIdx]
	if radioStatic then
		radioStatic.TimePosition = 0
		radioStatic:Play()
		task.delay(0.45, function()
			if radioStatic then
				radioStatic:Stop()
			end
		end)
	end
	local resolvedId = SoundBank.ResolveId(st :: any)
	radioMusic.SoundId = resolvedId
	radioMusic.Volume = st.volume * RADIO_GAIN
	radioMusic.PlaybackSpeed = st.speed or 1
	SoundBank.ApplyWarmEffects(radioMusic, st)
	if not radioMusic.IsPlaying then
		radioMusic:Play()
	end
	updateRadioPromptText()
end

function AnomalyManager.SetGhostPresent(_isGhost: boolean)
	-- (สถานะผีส่งผ่าน Remotes:SetAttribute("IsAnomaly") ให้ฝั่ง Client ใช้ปรับเสียงสวดมนต์ของตัวผู้เล่นเอง)
end

-- ให้ผู้เล่นเดินไปกดเปิด/ปิดวิทยุในเพิงเองได้ (เริ่มเกมมาปิดเงียบไว้ก่อน)
if radioPart then
	tunePrompt = radioPart:FindFirstChild("TuneRadioPrompt") :: ProximityPrompt?
	if not tunePrompt then
		tunePrompt = Instance.new("ProximityPrompt")
		tunePrompt.Name = "TuneRadioPrompt"
		tunePrompt.ObjectText = "Radio"
		tunePrompt.KeyboardKeyCode = Enum.KeyCode.E
		tunePrompt.HoldDuration = 0.2
		tunePrompt.MaxActivationDistance = 8
		tunePrompt.RequiresLineOfSight = false
		tunePrompt.Parent = radioPart
	end
	-- ทุกปุ่มในเกมใช้ E (ปุ่มที่บันทึกค้างในไฟล์ place อาจยังเป็น R)
	(tunePrompt :: ProximityPrompt).KeyboardKeyCode = Enum.KeyCode.E
	updateRadioPromptText()
	tunePrompt.Triggered:Connect(function()
		if radioUserOn then
			turnOffRadio()
		else
			tuneLukThungStation()
		end
	end)
end

-- วิทยุผี (เดิมเสียงสวดแว่วแป๊บเดียว ผู้ใช้ 2026-11-05)
-- (2026-11-07/08 ผู้ใช้สั่ง: เปลี่ยนเสียงสวดเป็นเพลงงานศพ SOUNDS.FuneralMusic เปิดค้างตลอดตอนผีอยู่ ไม่ขาดๆ หายๆ
--  เสียงอู้อี้แบบลำโพงวิทยุ: EQ + Distortion ที่ใส่ไว้กับ radioChant ด้านบน)
local chantToken = 0

local function radioNormal()
	chantToken += 1
	if radioChant then
		radioChant:Stop()
		unveil(radioChant)
	end
	if radioStatic then
		unveil(radioStatic)
	end
	if radioMusic then
		unveil(radioMusic)
		if radioUserOn then
			if currentStationIdx == 0 then
				tuneLukThungStation(1)
			elseif not radioMusic.IsPlaying then
				radioMusic:Play()
			end
		else
			radioMusic:Stop()
		end
	end
end

-- ลางผีใหญ่ทางวิทยุ (ผู้ใช้ 2026-11-22): จิ้งหรีดเงียบ (Remotes "BigOmen") -> วิทยุในเพิงซ่าขึ้นมาเอง
--   แล้วกลายเป็นเสียงสวดนะโมแว่วๆ ช้าๆ อู้อี้ (เปิดเองแม้ผู้เล่นปิดวิทยุไว้ ทุกคนได้ยิน ไม่ใช่ veil แบบผีวิทยุ)
--   ผีใหญ่มาถึง (Remotes "BigEvent") หรือลางยกเลิก = ซ่าแว่บแล้วเงียบ เพลงเดิมกลับมาถ้าผู้เล่นเปิดวิทยุไว้
--   ใช้ Sound แยก OmenChant / OmenStatic: ไม่ยุ่งกับ radioChant ของผีวิทยุ (Anomaly_MonkRadio)
do
	local omenChant = radioSound("OmenChant", SOUNDS.MonkChant, 0, true)
	local omenStatic = radioSound("OmenStatic", SOUNDS.RadioStatic, 0, true)
	local CHANT_VOL = RADIO_VOLUME.chant * 1.7 -- ผู้ใช้ 2026-11-28 "ดังขึ้นหน่อย" (เดิม 1.1 ≈ 0.25 -> 0.38)
	local STATIC_VOL = RADIO_VOLUME.static * 1.2
	if omenChant then
		omenChant.PlaybackSpeed = 0.86 -- ช้าลง เสียงต่ำ หลอนกว่าเสียงสวดตอนพนมมือ
		local eq = Instance.new("EqualizerSoundEffect") -- ลำโพงวิทยุเก่า: ตัดทุ้มกับแหลม
		eq.LowGain = -14
		eq.MidGain = 4
		eq.HighGain = -24
		eq.Parent = omenChant
		local dist = Instance.new("DistortionSoundEffect")
		dist.Level = 0.3
		dist.Parent = omenChant
		local echo = Instance.new("EchoSoundEffect") -- แว่วเหมือนดังมาจากที่ไกล
		echo.Delay = 0.35
		echo.Feedback = 0.25
		echo.WetLevel = -8
		echo.Parent = omenChant
	end
	if omenStatic then
		local eq = Instance.new("EqualizerSoundEffect")
		eq.LowGain = -10
		eq.MidGain = 0
		eq.HighGain = -20
		eq.Parent = omenStatic
	end
	local token = 0
	local pausedMusic = false
	local function fadeTo(s: Sound?, vol: number, t: number)
		if s then
			game:GetService("TweenService"):Create(s, TweenInfo.new(t), { Volume = vol }):Play()
		end
	end
	local function start()
		if radioOmenOn or not (omenChant and omenStatic) then
			return
		end
		radioOmenOn = true
		token += 1
		local my = token
		pausedMusic = false
		if radioMusic and radioMusic.IsPlaying then
			radioMusic:Pause()
			pausedMusic = true
		end
		-- ซ่าดังขึ้นมาเอง 1.6 วิ แล้วจางลงเหลือเสียงฟู่ใต้เสียงสวดที่ค่อยๆ ดังขึ้น
		omenStatic.Volume = STATIC_VOL
		omenStatic.TimePosition = 0
		omenStatic:Play()
		task.delay(1.6, function()
			if token ~= my then
				return
			end
			fadeTo(omenStatic, STATIC_VOL * 0.18, 2.5)
			omenChant.Volume = 0
			local len = omenChant.TimeLength
			omenChant.TimePosition = if len > 0 then math.random() * len * 0.6 else 0
			omenChant:Play()
			fadeTo(omenChant, CHANT_VOL, 3.5)
		end)
	end
	local function stop()
		if not radioOmenOn then
			return
		end
		token += 1
		local my = token
		-- ซ่าแว่บ แล้วเงียบ
		if omenStatic then
			omenStatic.Volume = STATIC_VOL
		end
		fadeTo(omenChant, 0, 0.5)
		task.delay(0.6, function()
			if token ~= my then
				return
			end
			if omenChant then
				omenChant:Stop()
			end
			if omenStatic then
				omenStatic:Stop()
			end
			radioOmenOn = false
			if radioUserOn and radioMusic then
				if pausedMusic then
					radioMusic:Resume()
				elseif currentStationIdx == 0 then
					tuneLukThungStation(1)
				elseif not radioMusic.IsPlaying then
					radioMusic:Play()
				end
			end
			pausedMusic = false
		end)
	end
	local remotesF = game:GetService("ReplicatedStorage"):WaitForChild("Remotes")
	local function update()
		local omen = remotesF:GetAttribute("BigOmen") == true
		local event = remotesF:GetAttribute("BigEvent") ~= nil
		if omen and not event then
			start()
		else
			stop()
		end
	end
	remotesF:GetAttributeChangedSignal("BigOmen"):Connect(update)
	remotesF:GetAttributeChangedSignal("BigEvent"):Connect(update)
end

-- ---------------------------------------------------------------- รายชื่อผี
-- apply(v) รับรถที่ Clone แล้ว (ยังไม่ขี่เข้ามา)  reset() คืนของในฉาก (ไม่ต้องคืนรถ เพราะรถถูก Destroy)
type Anomaly = { apply: (Model) -> (), reset: (() -> ())? }

-- ผีซ้อนท้าย (หัวขาด / มองกระจก): ใต้ Torso ผีเก่า 1.05 = แค่ 0.05 เหนือเบาะ แต่ก้นร่าง v2 อยู่ต่ำกว่ากระดูก hips ~0.45
-- -> ยกขึ้นให้ก้นวางบนเบาะพอดี (วัดใน Studio 2026-11-13: CustomerBike / Saleng เบาะ Chassis; ผู้ใช้: ก้นจมเบาะ)
local PILLION_LIFT = 0.42

-- ผีขี่แทนคนขับ (ตาโขน): มือ/เท้าจับแฮนด์ วางเท้าบนที่พักเท้า ด้วย IK ชุดเดียวกับคนขับที่ซ่อนไว้
-- (Target/Pole เป็น Attachment ใน DriverNPC.IKTargets ซึ่งยังอยู่ ขยับไปกับรถ) ผู้ใช้ 2026-11-13: มือไม่กำแฮนด์
local function copyRiderIK(driver: Model, ghost: Model)
	local dac = driver:FindFirstChildOfClass("AnimationController")
	local gac = ghost:FindFirstChildOfClass("AnimationController")
	if not dac then
		return
	end
	if not gac then
		gac = Instance.new("AnimationController")
		gac.Parent = ghost
	end
	-- IKControl ทำงานผ่าน Animator (ท่า mocap ไม่สร้าง Animator ให้ ต้องมีเอง)
	if not (gac :: Instance):FindFirstChildOfClass("Animator") then
		Instance.new("Animator").Parent = gac
	end
	local bones: { [string]: Bone } = {}
	for _, b in ipairs(ghost:GetDescendants()) do
		if b:IsA("Bone") then
			bones[b.Name] = b
		end
	end
	for _, ik in ipairs(dac:GetChildren()) do
		if ik:IsA("IKControl") and ik.ChainRoot and ik.EndEffector then
			local root, tip = bones[ik.ChainRoot.Name], bones[ik.EndEffector.Name]
			if root and tip then
				local c = ik:Clone()
				c.ChainRoot = root
				c.EndEffector = tip
				c.Parent = gac
			end
		end
	end
end

local activeRelatives: Model? = nil
local activeFieldEyes: Model? = nil
local fieldEyesLockConn: RBXScriptConnection? = nil
local fieldEyesDestConn: RBXScriptConnection? = nil

AnomalyManager.Anomalies = {
	-- 1. ผีไม่มีหัวซ้อนท้าย
	Anomaly_Headless = {
		apply = function(v)
			local g = v:FindFirstChild("GhostPassenger")
			-- rigged ghost (ServerStorage.GhostTemplates.ghost_headless) sits where the old part ghost sat
			local torso = g and g:FindFirstChild("Torso") :: BasePart?
			if torso and GhostNPC.Has("ghost_headless") then
				local hip = CFrame.new(torso.CFrame:PointToWorldSpace(Vector3.new(0, -1.05 + PILLION_LIFT, 0))) * v:GetPivot().Rotation
				local m = GhostNPC.SpawnSeated("ghost_headless", hip, "pillion_hug")
				if m then
					m.Name = "GhostPassengerModel"
					m.Parent = v
					ghostOnly(m)
					return
				end
			end
			if g then
				ghostOnly(g, nil, true)
			end
		end,
	},
	-- 2. ป้ายทะเบียน 4444 ป่าช้า
	Anomaly_Cemetery = {
		-- ป้ายมรณะของลูกค้า (ผู้ใช้ 2026-11-16: "4444 ตาย" บอกตรงเกิน ไม่หลอน): คนขับเป็นคนปกติ พนมมือแล้วป้ายทะเบียนกลายเป็น
		-- ป้ายชื่อหน้าศพ ขาวตัวหนังสือดำ เขียนชื่อคนที่กำลังคุยกับเราอยู่ (ชื่อเดียวกับในซับ) + "มรณะ <วันนี้>" ตามภาษาของแต่ละคน
		-- ชื่อ: CoreLoop.spawnCustomer ตั้ง attribute CustomerNameKey ไว้ที่รถก่อน Apply (ไม่มี = "ไม่ทราบชื่อ")
		apply = function(v)
			local plate = v:FindFirstChild("LicensePlate")
			if plate then
				-- ป้ายในแม่แบบรถ (ไฟล์ place) ยังเป็นป้ายแดงเรือง "4444 / ป่าช้า CEMETERY" + แถบเลือดหยด: แต่งทับตอนใช้จริง
				local ghostGui = plate:FindFirstChild("GhostPlate")
				local frame = ghostGui and ghostGui:FindFirstChildOfClass("Frame")
				if ghostGui and ghostGui:IsA("SurfaceGui") and frame then
					local nameKey = v:GetAttribute("CustomerNameKey")
					local names = (LanguageModule :: any).Names
					local entry = if type(nameKey) == "string" then names[nameKey] else nil
					local nameTH = if entry then entry.th else "ไม่ทราบชื่อ"
					local nameEN = if entry then entry.en else "Name unknown"
					-- ภาษาอื่น: ชื่อ + คำว่า "มรณะ" ตามคำแปลใน LanguageModule (ยังไม่แปล = อังกฤษ)
					local nameMore, diedMore = {}, {}
					for _, l in ipairs(LanguageModule.Langs) do
						if l ~= "th" and l ~= "en" then
							nameMore[l] = if entry then LanguageModule.Pick(entry, l) else LanguageModule.GetUI("TombNoName", l)
							diedMore[l] = LanguageModule.GetUI("TombDied", l)
						end
					end
					-- วันนี้ตามเวลาไทย (UTC+7) ปี พ.ศ.
					local d = os.date("!*t", os.time() + 7 * 3600)
					local dateTH = string.format("%d %s %d", d.day, TH_MONTHS[d.month], d.year + 543)
					local dateEN = string.format("%d %s %d", d.day, EN_MONTHS[d.month], d.year)
					ghostGui.Brightness = 0.95 -- ไม่ขาวฟุ้งเกินตอนตาทิพย์เร่งแสง (PRAY_EXPOSURE=1.2) ตัวหนังสือชื่อ+วันมรณะอ่านคมชัดบนมือถือ
					frame.BackgroundColor3 = Color3.fromRGB(226, 222, 208)
					local ink = Color3.fromRGB(18, 16, 16)
					for _, t in ipairs(frame:GetChildren()) do
						if t:IsA("TextLabel") then
							t.TextColor3 = ink
							if t.Position.Y.Scale > 0.3 then
								t.Font = Enum.Font.SourceSans
								local more = {}
								for l, w in pairs(diedMore) do
									more[l] = w .. " " .. dateEN
								end
								Bilingual.Text(t, "มรณะ " .. dateTH, "DIED " .. dateEN, more)
							else
								t.Font = Enum.Font.SourceSansBold
								Bilingual.Text(t, nameTH, nameEN, nameMore)
							end
						elseif t:IsA("Frame") then
							t.Visible = false -- แถบเลือดหยดของป้ายเดิม
						end
					end
					-- ขอบดำแบบป้ายไว้ทุกข์
					if not frame:FindFirstChild("MourningBorder") then
						local stroke = Instance.new("UIStroke")
						stroke.Name = "MourningBorder"
						stroke.Color = ink
						stroke.Thickness = 7
						stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
						stroke.Parent = frame
					end
				end
				-- ของไว้ทุกข์ท้ายรถ (เห็นเฉพาะตอนพนมมือ): พวงมาลัยดอกดาวเรืองปั้นกลีบซ้อน + โบว์ผ้าขาวดำพลิ้วปลายตัดแฉก + กระถางธูปทรงถ้วยขาตั้งมีหูจับ
				if plate:IsA("BasePart") and not v:FindFirstChild("CemeteryMourningDecor") then
					local decor = Instance.new("Model")
					decor.Name = "CemeteryMourningDecor"
					local pcf = plate.CFrame
					local ps = plate.Size
					local halfW, halfH = ps.X * 0.5, ps.Y * 0.5
					local backZ = ps.Z * 0.5 + 0.035 -- ฝั่งด้านหลังป้าย (NormalId.Back = +Z ของป้าย)

					local function mkPart(name: string, shape: Enum.PartType, size: Vector3, cf: CFrame, col: Color3, mat: Enum.Material?): Part
						local p = Instance.new("Part")
						p.Name = name
						p.Shape = shape
						p.Size = size
						p.CFrame = cf
						p.Color = col
						p.Material = mat or Enum.Material.SmoothPlastic
						p.Anchored = true
						p.CanCollide = false
						p.CanTouch = false
						p.CanQuery = false
						p.CastShadow = false
						p.Parent = decor
						return p
					end

					-- วงรี/ทรงกลมยืดได้ (Roblox PartType.Ball บังคับทรงกลมเท่ากันทุกแกน -> ใช้ SpecialMesh Sphere สำหรับกลีบดอก/ตัวถ้วย/ปมผ้า)
					local function mkEllipsoid(name: string, size: Vector3, cf: CFrame, col: Color3, mat: Enum.Material?): Part
						local p = mkPart(name, Enum.PartType.Block, size, cf, col, mat)
						local sm = Instance.new("SpecialMesh")
						sm.MeshType = Enum.MeshType.Sphere
						sm.Parent = p
						return p
					end

					-- ดอกดาวเรืองปั้นกลีบซ้อน 3 ชั้น + กลีบเลี้ยงสีเขียว (แทนลูกกลมเรียบๆ)
					local marigoldDeep = Color3.fromRGB(216, 108, 14)
					local marigoldMid = Color3.fromRGB(244, 168, 20)
					local marigoldBright = Color3.fromRGB(255, 204, 46)
					local jasmineCol = Color3.fromRGB(238, 236, 228)
					local leafCol = Color3.fromRGB(50, 84, 40)
					local stemCol = Color3.fromRGB(46, 74, 38)

					local function addMarigold(tag: string, cf: CFrame, scale: number)
						-- กลีบเลี้ยงสีเขียวด้านหลัง
						mkEllipsoid(tag .. "_Calyx", Vector3.new(0.085, 0.085, 0.045) * scale, cf * CFrame.new(0, 0, -0.025 * scale), leafCol)
						-- กลีบชั้นนอก 2 กลีบไขว้ (สีส้มเข้ม)
						mkEllipsoid(tag .. "_OutA", Vector3.new(0.135, 0.095, 0.075) * scale, cf * CFrame.Angles(0, 0, 0.35), marigoldDeep)
						mkEllipsoid(tag .. "_OutB", Vector3.new(0.095, 0.135, 0.075) * scale, cf * CFrame.Angles(0, 0, -0.35), marigoldDeep)
						-- กลีบชั้นกลาง (สีทองดาวเรือง)
						mkEllipsoid(tag .. "_MidA", Vector3.new(0.108, 0.082, 0.068) * scale, cf * CFrame.new(0, 0, 0.022 * scale) * CFrame.Angles(0, 0, 0.9), marigoldMid)
						mkEllipsoid(tag .. "_MidB", Vector3.new(0.082, 0.108, 0.068) * scale, cf * CFrame.new(0, 0, 0.022 * scale) * CFrame.Angles(0, 0, 0.15), marigoldMid)
						-- เกสรยอดกลาง (เหลืองสว่าง)
						mkEllipsoid(tag .. "_Crown", Vector3.new(0.065, 0.065, 0.055) * scale, cf * CFrame.new(0, 0, 0.042 * scale), marigoldBright)
					end

					-- 1) พวงมาลัยดอกดาวเรือง + ดอกมะลิคล้องโค้งธรรมชาติตามขอบบนป้าย + อุบะห้อย 2 ชั้นสองข้าง
					local topPoints = 11
					for i = 0, topPoints - 1 do
						local u = (i / (topPoints - 1)) * 2 - 1 -- -1 .. +1
						local x = u * (halfW + 0.09)
						-- โค้งคล้องหย่อนกลางนิดๆ เหมือนพวงมาลัยพาดบนกรอบป้ายจริง
						local archY = halfH + 0.07 + (1 - u * u) * 0.075 - (1 - math.abs(u)) * 0.025
						local zOff = backZ + 0.025 + (1 - u * u) * 0.02
						local tilt = CFrame.Angles(0.08, -u * 0.18, -u * 0.25)
						if i % 2 == 0 then
							addMarigold("GarlandTop_" .. i, pcf * CFrame.new(x, archY, zOff) * tilt, 0.92)
						else
							-- ดอกมะลิขาวแซมระหว่างดอกดาวเรือง
							mkEllipsoid("GarlandJas_" .. i, Vector3.new(0.068, 0.082, 0.062), pcf * CFrame.new(x, archY, zOff + 0.01) * tilt, jasmineCol)
							mkEllipsoid("GarlandLeaf_" .. i, Vector3.new(0.085, 0.038, 0.03), pcf * CFrame.new(x, archY + 0.04, zOff - 0.01) * CFrame.Angles(0, 0, u * 0.5), leafCol)
						end
					end

					-- อุบะดอกมะลิ+ดาวเรืองห้อยข้างป้ายสองข้าง (สายหลัก + สายสั้นซ้อนด้านใน พลิ้วโค้งเข้าหาตัวป้ายนิดๆ)
					for _, side in ipairs({ -1, 1 }) do
						local baseX = side * (halfW + 0.085)
						-- ก้านสีเขียวบาง
						mkPart("UbaStem_" .. side, Enum.PartType.Cylinder, Vector3.new(0.56, 0.016, 0.016), pcf * CFrame.new(baseX, halfH - 0.25, backZ + 0.025) * CFrame.Angles(0, 0, math.pi / 2 + side * 0.04), stemCol)
						-- เม็ดดอกมะลิขาวร้อยเรียงถี่ 5 เม็ด
						for k = 1, 5 do
							local t = (k - 1) / 4
							local dx = baseX - side * (t * 0.025)
							local dy = halfH - 0.04 - k * 0.088
							mkEllipsoid("UbaBud_" .. side .. "_" .. k, Vector3.new(0.056, 0.072, 0.056), pcf * CFrame.new(dx, dy, backZ + 0.032) * CFrame.Angles(0, 0, side * 0.12), jasmineCol)
						end
						-- ดอกดาวเรืองตูมใหญ่ที่ปลายอุบะ
						addMarigold("UbaEnd_" .. side, pcf * CFrame.new(baseX - side * 0.03, halfH - 0.56, backZ + 0.038) * CFrame.Angles(0.1, side * -0.15, 0), 0.95)
						-- อุบะเส้นสั้นด้านใน (เพิ่มมิติพวงมาลัยไทยแท้)
						for k = 1, 3 do
							local dy = halfH - 0.06 - k * 0.08
							mkEllipsoid("UbaIn_" .. side .. "_" .. k, Vector3.new(0.048, 0.062, 0.048), pcf * CFrame.new(baseX - side * 0.07, dy, backZ + 0.02) * CFrame.Angles(0, 0, side * -0.15), jasmineCol)
						end
						addMarigold("UbaInEnd_" .. side, pcf * CFrame.new(baseX - side * 0.08, halfH - 0.36, backZ + 0.025), 0.72)
					end

					-- 2) โบว์ผ้าขาวดำไว้ทุกข์ปั้นหูโบว์โค้ง 2 ชั้น + ชายผ้าพลิ้วโค้งปลายตัดแฉกตัว V (ไม่แข็งเป็นแผ่นตรง)
					local clothWhite = Color3.fromRGB(228, 226, 218)
					local clothBlack = Color3.fromRGB(22, 22, 25)
					local bowY = halfH + 0.14
					local bowZ = backZ + 0.075
					-- ปมผ้าตรงกลางโบว์ + แถบขาวคาดปม
					mkEllipsoid("MourningKnot", Vector3.new(0.11, 0.095, 0.075), pcf * CFrame.new(0, bowY, bowZ), clothBlack, Enum.Material.Fabric)
					mkEllipsoid("MourningKnotTrim", Vector3.new(0.055, 0.098, 0.078), pcf * CFrame.new(0, bowY, bowZ + 0.004), clothWhite, Enum.Material.Fabric)
					for _, side in ipairs({ -1, 1 }) do
						-- หูโบว์สีดำ (มีมิติโค้งพอง) + หูโบว์สีขาวซ้อนด้านหน้า
						mkEllipsoid("BowLoopB_" .. side, Vector3.new(0.24, 0.105, 0.055), pcf * CFrame.new(side * 0.135, bowY + 0.015, bowZ - 0.005) * CFrame.Angles(0, side * 0.22, side * -0.22), clothBlack, Enum.Material.Fabric)
						mkEllipsoid("BowLoopW_" .. side, Vector3.new(0.19, 0.072, 0.052), pcf * CFrame.new(side * 0.125, bowY - 0.01, bowZ + 0.014) * CFrame.Angles(0, side * 0.22, side * -0.14), clothWhite, Enum.Material.Fabric)
						-- ชายผ้าไว้ทุกข์ขาว-ดำห้อยพาดข้างกรอบป้ายแบบพลิ้ว S-wave 4 ท่อน + ปลายตัดแฉก V
						local rx0 = side * (halfW + 0.175)
						local wave = {
							{ x = 0.00, y = 0.12, z = 0.00, rz = side * 0.09, rx = 0.05 },
							{ x = side * 0.022, y = -0.06, z = 0.012, rz = side * -0.05, rx = -0.06 },
							{ x = side * 0.012, y = -0.24, z = 0.004, rz = side * 0.07, rx = 0.07 },
							{ x = side * 0.032, y = -0.41, z = 0.016, rz = side * -0.04, rx = -0.04 },
						}
						for sIdx, seg in ipairs(wave) do
							local segCF = pcf * CFrame.new(rx0 + seg.x, seg.y, backZ + 0.01 + seg.z) * CFrame.Angles(seg.rx, side * -0.18, seg.rz)
							mkPart("RibB_" .. side .. "_" .. sIdx, Enum.PartType.Block, Vector3.new(0.088, 0.20, 0.016), segCF, clothBlack, Enum.Material.Fabric)
							mkPart("RibW_" .. side .. "_" .. sIdx, Enum.PartType.Block, Vector3.new(0.044, 0.195, 0.018), segCF * CFrame.new(side * 0.01, 0, 0.006), clothWhite, Enum.Material.Fabric)
						end
						-- ปลายตัดแฉกตัว V (swallowtail) ที่ปลายชายผ้า
						local tipBase = pcf * CFrame.new(rx0 + side * 0.035, -0.52, backZ + 0.025) * CFrame.Angles(0, side * -0.18, 0)
						mkPart("RibTipL_" .. side, Enum.PartType.Block, Vector3.new(0.038, 0.085, 0.016), tipBase * CFrame.new(-0.024, 0, 0) * CFrame.Angles(0, 0, -0.22), clothBlack, Enum.Material.Fabric)
						mkPart("RibTipR_" .. side, Enum.PartType.Block, Vector3.new(0.038, 0.085, 0.016), tipBase * CFrame.new(0.024, 0, 0) * CFrame.Angles(0, 0, 0.22), clothBlack, Enum.Material.Fabric)
					end

					-- 3) กระถางธูปทองเหลือง/เซรามิกทรงถ้วยขาตั้งมีหูจับ (วางแนบบังโคลนเหนือป้าย ไม่เป็นกระป๋องตรงๆ) + ธูปเรียวสมจริง 3 ดอก
					local brassBody = Color3.fromRGB(128, 98, 56)
					local brassDark = Color3.fromRGB(88, 66, 38)
					local brassRim = Color3.fromRGB(154, 120, 72)
					local ashCol = Color3.fromRGB(170, 166, 158)
					local potBaseCF = pcf * CFrame.new(0, halfH + 0.24, -0.10)
					-- ฐานขาตั้งบาน -> คอคอด -> ตัวถ้วยป่องกลม -> คอบน -> ปากขอบม้วน
					mkPart("UrnFoot", Enum.PartType.Cylinder, Vector3.new(0.045, 0.30, 0.30), potBaseCF * CFrame.new(0, 0.02, 0) * CFrame.Angles(0, 0, math.pi / 2), brassDark, Enum.Material.Metal)
					mkPart("UrnFootStep", Enum.PartType.Cylinder, Vector3.new(0.04, 0.22, 0.22), potBaseCF * CFrame.new(0, 0.06, 0) * CFrame.Angles(0, 0, math.pi / 2), brassBody, Enum.Material.Metal)
					mkPart("UrnStem", Enum.PartType.Cylinder, Vector3.new(0.05, 0.16, 0.16), potBaseCF * CFrame.new(0, 0.10, 0) * CFrame.Angles(0, 0, math.pi / 2), brassDark, Enum.Material.Metal)
					mkEllipsoid("UrnBelly", Vector3.new(0.38, 0.23, 0.38), potBaseCF * CFrame.new(0, 0.21, 0), brassBody, Enum.Material.Metal)
					mkPart("UrnBand", Enum.PartType.Cylinder, Vector3.new(0.025, 0.385, 0.385), potBaseCF * CFrame.new(0, 0.22, 0) * CFrame.Angles(0, 0, math.pi / 2), brassRim, Enum.Material.Metal)
					mkPart("UrnNeck", Enum.PartType.Cylinder, Vector3.new(0.055, 0.29, 0.29), potBaseCF * CFrame.new(0, 0.31, 0) * CFrame.Angles(0, 0, math.pi / 2), brassDark, Enum.Material.Metal)
					mkPart("UrnRim", Enum.PartType.Cylinder, Vector3.new(0.045, 0.35, 0.35), potBaseCF * CFrame.new(0, 0.35, 0) * CFrame.Angles(0, 0, math.pi / 2), brassRim, Enum.Material.Metal)
					-- หูจับโค้งสองข้างกระถางธูป
					for _, side in ipairs({ -1, 1 }) do
						mkEllipsoid("UrnEar_" .. side, Vector3.new(0.075, 0.12, 0.05), potBaseCF * CFrame.new(side * 0.20, 0.23, 0) * CFrame.Angles(0, 0, side * 0.2), brassRim, Enum.Material.Metal)
					end
					-- ขี้เถ้าธูปนูนกลางถ้วย
					mkEllipsoid("UrnAsh", Vector3.new(0.28, 0.075, 0.28), potBaseCF * CFrame.new(0, 0.355, 0), ashCol, Enum.Material.Sand)

					-- ธูป 3 ดอกเรียวสมจริง (ก้านไม้แดง + ตัวธูปสีน้ำตาลอ่อน + เถ้าปลายธูปสีเทา + ปลายไฟแดงเล็กพอดีตา)
					local tipHost: Part? = nil
					local stickSpecs = {
						{ x = -0.055, z = 0.01, rz = 0.11, rx = -0.04, h = 0.56 },
						{ x = 0.0, z = -0.015, rz = 0.0, rx = 0.03, h = 0.62 },
						{ x = 0.055, z = 0.015, rz = -0.11, rx = -0.03, h = 0.54 },
					}
					for idx, sp in ipairs(stickSpecs) do
						local sBase = potBaseCF * CFrame.new(sp.x, 0.37, sp.z) * CFrame.Angles(sp.rx, 0, sp.rz)
						-- ก้านไม้แดงด้านล่าง
						mkPart("IncenseRed_" .. idx, Enum.PartType.Cylinder, Vector3.new(0.14, 0.014, 0.014), sBase * CFrame.new(0, 0.07, 0) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(148, 42, 36), Enum.Material.Wood)
						-- เนื้อธูปสีน้ำตาลอ่อน
						local bodyLen = sp.h - 0.20
						mkPart("IncenseBody_" .. idx, Enum.PartType.Cylinder, Vector3.new(bodyLen, 0.020, 0.020), sBase * CFrame.new(0, 0.14 + bodyLen * 0.5, 0) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(178, 148, 102), Enum.Material.Sand)
						-- ขี้เถ้าปลายธูปสีเทาเข้ม
						mkPart("IncenseChar_" .. idx, Enum.PartType.Cylinder, Vector3.new(0.055, 0.019, 0.019), sBase * CFrame.new(0, sp.h - 0.03, 0) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(68, 66, 64), Enum.Material.Sand)
						-- ปลายไฟธูปสีส้มแดงขนาดเล็กสมจริง (ไม่โตเป็นลูกแก้ว)
						local ember = mkPart("IncenseEmber_" .. idx, Enum.PartType.Ball, Vector3.one * 0.026, sBase * CFrame.new(0, sp.h, 0), Color3.fromRGB(255, 112, 28), Enum.Material.Neon)
						if idx == 2 then
							tipHost = ember
						end
					end
					if tipHost then
						-- แสงธูปอุ่นๆ นวลตา ส่องพวงมาลัยและป้ายมรณะให้ชัดโดยไม่ฟุ้งขาว
						local glow = Instance.new("PointLight")
						glow.Name = "MourningGlow"
						glow.Color = Color3.fromRGB(255, 178, 108)
						glow.Range = 5.0
						glow.Brightness = 0.48
						glow.Shadows = false
						glow.Parent = tipHost

						-- ควันธูปลอยสูง ~3.5-4.5 studs ให้สังเกตเห็นได้ทันทีตั้งแต่ยืนคุยอยู่หน้าเคาน์เตอร์ร้าน
						local smoke = Instance.new("ParticleEmitter")
						smoke.Name = "IncenseSmoke"
						smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
						smoke.Color = ColorSequence.new(Color3.fromRGB(228, 232, 236), Color3.fromRGB(185, 192, 198))
						smoke.Size = NumberSequence.new({
							NumberSequenceKeypoint.new(0, 0.14),
							NumberSequenceKeypoint.new(0.45, 0.52),
							NumberSequenceKeypoint.new(1, 1.10),
						})
						smoke.Transparency = NumberSequence.new({
							NumberSequenceKeypoint.new(0, 0.74),
							NumberSequenceKeypoint.new(0.25, 0.44),
							NumberSequenceKeypoint.new(1, 1),
						})
						smoke.Lifetime = NumberRange.new(2.2, 3.2)
						smoke.Rate = 12
						smoke.Speed = NumberRange.new(1.1, 1.7)
						smoke.SpreadAngle = Vector2.new(14, 14)
						smoke.RotSpeed = NumberRange.new(-28, 28)
						smoke.LightInfluence = 0.35
						smoke.Parent = tipHost
					end

					decor.Parent = v
					ghostOnly(decor)
				end
				normalOnly((plate :: any).NormalPlate)
				veil((plate :: any).GhostPlate, GHOST_TAG, "Enabled", true, false)
			end
		end,
	},
	-- 4. คนขับหันหัวกลับหลัง 180°
	Anomaly_NeckTwist = {
		apply = function(v)
			if humanGhost(v, "twist") then
				return
			end
			local d = driverOf(v)
			local head = d and d:FindFirstChild("Head") :: BasePart?
			if not head then
				return
			end
			-- หัวที่หันกลับเป็นชิ้น Clone แยก (เห็นตอนพนมมือ) หัวจริงหายไปแทน
			local twisted = apparition(head, "TwistedHead") :: BasePart
			local c = head.CFrame
			local rot = c * CFrame.Angles(0, math.pi, 0)
			local parts = { twisted }
			for _, x in ipairs(twisted:GetDescendants()) do
				if x:IsA("BasePart") then
					table.insert(parts, x)
				end
			end
			for _, p in ipairs(parts) do
				p.CFrame = rot * c:ToObjectSpace(p.CFrame)
			end
			twisted.Parent = d
			ghostOnly(twisted)
			normalOnly(head)
		end,
	},
	-- 8. คนขับใส่หน้ากากผีตาโขน (ร่างผี ghost_ta_khon นั่งทับคนขับ เห็นตอนพนมมือ คนขับจริงหายไป)
	Anomaly_TaKhon = {
		apply = function(v)
			local d = driverOf(v)
			if not (d and GhostNPC.Has("ghost_ta_khon")) then
				return
			end
			local hipPos: Vector3? = nil
			for _, x in ipairs(d:GetDescendants()) do
				if x:IsA("Bone") and x.Name == "hips" then
					hipPos = x.WorldPosition
					break
				end
			end
			local torso = d:FindFirstChild("Torso") :: BasePart?
			if not hipPos and torso then
				hipPos = (torso.CFrame * CFrame.new(0, -torso.Size.Y / 2, 0)).Position
			end
			if not hipPos then
				return
			end
			local m = GhostNPC.SpawnSeated("ghost_ta_khon", CFrame.new(hipPos) * v:GetPivot().Rotation, "mask_tilt")
			if m then
				m.Name = "GhostRiderModel"
				copyRiderIK(d, m)
				m.Parent = v
				ghostOnly(m)
				normalOnly(d)
			end
		end,
	},
	-- 11. ผีผู้หญิงนั่งซ้อนท้าย ค่อยๆ หันหน้าไปมองกระจกมองข้าง (ghost_mirror ที่เบาะหลังแบบผีหัวขาด)
	Anomaly_MirrorGhost = {
		apply = function(v)
			local g = v:FindFirstChild("GhostPassenger")
			local torso = g and g:FindFirstChild("Torso") :: BasePart?
			if not (torso and GhostNPC.Has("ghost_mirror")) then
				return
			end
			local hip = CFrame.new(torso.CFrame:PointToWorldSpace(Vector3.new(0, -1.05 + PILLION_LIFT, 0))) * v:GetPivot().Rotation
			local m = GhostNPC.SpawnSeated("ghost_mirror", hip, "pillion_look")
			if m then
				m.Name = "GhostPassengerModel"
				m.Parent = v
				ghostOnly(m)
			end
		end,
	},
	-- ผีไม่แปลงร่าง เดินมาซื้อทั้งร่างผี (CoreLoop สร้างตัวด้วย AnomalyManager.BuildWalkIn ไม่ต้องแก้อะไรเพิ่ม)
	Anomaly_GhostWalkIn = {
		apply = function(_v) end,
	},
	-- 7. วิทยุในร้านเปลี่ยนจากเพลงเป็นเสียงพระสวดศพ (ใช้เสียงพระสวดวัดของวิทยุ ไม่เอาเสียงพูดของผู้เล่นมาปน)
	Anomaly_MonkRadio = {
		-- คนไม่ได้พนมมือยังได้ยินเพลงวิทยุตามปกติ คนพนมมือได้ยินเสียงสวดศพแทน
		-- เพลงงานศพเปิดค้างวนตลอด (Looped) จนผีไป: ลูกค้าผีออกจากร้าน / ผีที่สวดเรียกหมดเวลา -> reset = radioNormal (ผู้ใช้ 2026-11-08)
		apply = function(_v)
			chantToken += 1
			local my = chantToken
			if radioStatic then
				veil(radioStatic, GHOST_TAG, "Volume", RADIO_VOLUME.static, 0)
				radioStatic:Play()
			end
			if radioMusic and radioUserOn then
				veil(radioMusic, NORMAL_TAG, "Volume", RADIO_VOLUME.music, 0)
			end
			task.delay(0.8, function()
				if chantToken ~= my or not radioChant then
					return
				end
				radioChant.SoundId = SOUNDS.FuneralMusic
				radioChant.PlaybackSpeed = 1
				veil(radioChant, GHOST_TAG, "Volume", RADIO_VOLUME.chant, 0)
				radioChant:SetAttribute("VeilFade", nil)
				radioChant:Play()
				-- เริ่มจากจุดสุ่มในเพลง (ช่วงแรก 75%) เจอผีนี้หลายรอบก็ได้ยินคนละท่อน ไม่เริ่มแบบเดิมทุกครั้ง
				local len = radioChant.TimeLength
				radioChant.TimePosition = if len > 0 then math.random() * len * 0.75 else 0
			end)
		end,
		reset = radioNormal,
	},
	-- (ผีตานีหลังกอกล้วย / หุ่นไล่กาย้ายมาใกล้ร้าน ย้ายไปเป็น "ผีฉาก" ด้านล่าง: ไม่นับเป็นผีของลูกค้า 2026-11-03)
	-- 10. น้ำมันในหลอดแก้วกลายเป็นเลือด
	Anomaly_BloodFuel = {
		-- หลอดน้ำมันทั้ง 2 ตู้ (เบนซิน + ดีเซล) ค่อยๆ กลายเป็นสีเลือดเมื่อตาทิพย์เปิด (BLOOD_FADE วินาที ผู้ใช้ 2026-11-07)
		-- ตัวลูกค้าไม่แปลงร่างผี (เอาออกจาก CUSTOMER_GHOST_FORM แล้ว)
		apply = function(_v)
			-- เลือดเป็นชิ้น Clone ทับน้ำมันจริง (CoreLoop เลื่อนระดับตามน้ำมันจริงด้วย) เห็นเฉพาะตอนพนมมือ
			local group = interactive:FindFirstChild("FuelPumps") or interactive
			for _, pumpName in ipairs({ "GasPump", "DieselPump" }) do
				local pump = group:FindFirstChild(pumpName)
				local liquid = pump and pump:FindFirstChild("FuelLiquid") :: BasePart?
				if pump and liquid and not pump:FindFirstChild("BloodFuel") then
					-- ค่อยๆ แดงไวขึ้น (1.1 วิ แทน 3 วิ) + เดือดปุดๆ + ควัน/ไอดำลอย + ไฟตู้ปั๊มกระพริบ (สู้ฟิลเตอร์ Saturation=-0.55 ตอนพนมมือ)
					local BLOOD_TINT = 1.1
					local blood = apparition(liquid, "BloodFuel") :: BasePart
					local red = Color3.fromRGB(110, 8, 12)
					blood:SetAttribute("VeilTintFrom", liquid.Color)
					blood:SetAttribute("VeilTintTo", red)
					blood:SetAttribute("VeilTintTime", BLOOD_TINT)
					blood.Color = red
					blood.CanCollide = false
					blood.CanQuery = false
					-- น้ำมันเป็น MeshPart ที่มี SurfaceAppearance (เท็กซ์เจอร์ส้ม/เขียว) ต้องย้อมที่ SurfaceAppearance.Color ด้วย
					local sa = blood:FindFirstChildOfClass("SurfaceAppearance") :: any
					if sa then
						local saRed = Color3.fromRGB(150, 10, 14)
						blood:SetAttribute("VeilTintSAFrom", sa.Color)
						blood:SetAttribute("VeilTintSATo", saRed)
						sa.Color = saRed
					end

					-- 1) ฟองเดือดปุดๆ แบบ 3D ทึบ (Transparency = 0 เพื่อให้มองทะลุ GlassTube ของ Roblox ได้จริงบนทุกกราฟิก/มือถือ!)
					--    PrayerController ขยับฟองขึ้นลง-ขยายยุบตาม tag "GhostBoilBubble" เฉพาะตอนตาทิพย์เปิด
					local topY = math.max(0.35, blood.Size.Y * 0.48)
					local bubColors = { Color3.fromRGB(145, 22, 24), Color3.fromRGB(95, 14, 18), Color3.fromRGB(175, 42, 36) }
					for i = 1, 8 do
						local ang = (i / 8) * math.pi * 2 + (i % 2) * 0.25
						local rad = if i % 2 == 0 then 0.18 else 0.31
						local bx, bz = math.cos(ang) * rad, math.sin(ang) * rad
						local bub = Instance.new("Part")
						bub.Name = "BoilBubble_" .. i
						bub.Shape = Enum.PartType.Ball
						local sz = 0.13 + (i % 3) * 0.045
						bub.Size = Vector3.one * sz
						bub.Color = bubColors[((i - 1) % #bubColors) + 1]
						bub.Material = Enum.Material.SmoothPlastic
						bub.Reflectance = 0.25
						bub.Transparency = 0
						bub.Anchored = true
						bub.CanCollide = false
						bub.CanTouch = false
						bub.CanQuery = false
						bub.CastShadow = false
						local baseCF = blood.CFrame * CFrame.new(bx, topY - 0.04, bz)
						bub.CFrame = baseCF
						bub:SetAttribute("BoilBaseCF", baseCF)
						bub:SetAttribute("BoilBaseSize", sz)
						bub:SetAttribute("BoilPhase", i * 0.85)
						bub.Parent = blood
						CollectionService:AddTag(bub, "GhostBoilBubble")
					end

					-- จุดปล่อยควัน/ไอดำเหนือฝาครอบหลอดแก้ว (นอก GlassTube ไม่โดนวัสดุ Glass บัง ParticleEmitter)
					local topAtt = Instance.new("Attachment")
					topAtt.Name = "BoilTop"
					topAtt.Position = Vector3.new(0, topY + 0.55, 0)
					topAtt.Parent = blood

					local boilSparks = Instance.new("ParticleEmitter")
					boilSparks.Name = "BoilVapor"
					boilSparks.Color = ColorSequence.new(Color3.fromRGB(165, 42, 38), Color3.fromRGB(65, 18, 22))
					boilSparks.Size = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.14),
						NumberSequenceKeypoint.new(0.5, 0.24),
						NumberSequenceKeypoint.new(1, 0.04),
					})
					boilSparks.Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.15),
						NumberSequenceKeypoint.new(0.7, 0.35),
						NumberSequenceKeypoint.new(1, 1),
					})
					boilSparks.Lifetime = NumberRange.new(0.45, 0.85)
					boilSparks.Rate = 22
					boilSparks.Speed = NumberRange.new(0.7, 1.5)
					boilSparks.EmissionDirection = Enum.NormalId.Top
					boilSparks.SpreadAngle = Vector2.new(34, 34)
					boilSparks.LightInfluence = 0.25
					boilSparks.Parent = topAtt

					-- 2) ควัน/ไอดำ-เทาเข้มลอยพวยพุ่งเหนือหลอดแก้ว เห็นชัดทันทีแม้จอมือถือและฟิลเตอร์สีซีด
					local mist = Instance.new("ParticleEmitter")
					mist.Name = "DarkMist"
					mist.Texture = "rbxasset://textures/particles/smoke_main.dds"
					mist.Color = ColorSequence.new(Color3.fromRGB(96, 78, 82), Color3.fromRGB(26, 20, 22))
					mist.Size = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.55),
						NumberSequenceKeypoint.new(0.45, 1.25),
						NumberSequenceKeypoint.new(1, 2.05),
					})
					mist.Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.68),
						NumberSequenceKeypoint.new(0.25, 0.24),
						NumberSequenceKeypoint.new(1, 1),
					})
					mist.Lifetime = NumberRange.new(1.6, 2.6)
					mist.Rate = 18
					mist.Speed = NumberRange.new(1.05, 1.95)
					mist.SpreadAngle = Vector2.new(28, 28)
					mist.RotSpeed = NumberRange.new(-40, 40)
					mist.LightInfluence = 0.25
					mist.Parent = topAtt

					-- 3) ไฟตู้ปั๊มกระพริบวางชิดด้านหน้านอกหลอดแก้ว สาดแสงกระพริบลงตัวตู้และพื้นหน้าร้านให้เห็นชัดจากหางตา
					local lampAtt = Instance.new("Attachment")
					lampAtt.Name = "PumpFlickerAtt"
					lampAtt.Position = Vector3.new(0, 0.35, 0.72)
					lampAtt.Parent = blood
					local flickerLight = Instance.new("PointLight")
					flickerLight.Name = "BloodPumpFlicker"
					flickerLight.Color = Color3.fromRGB(205, 58, 42)
					flickerLight.Range = 14
					flickerLight.Brightness = 2.4
					flickerLight.Shadows = false
					flickerLight:SetAttribute("BaseBrightness", 2.4)
					flickerLight.Parent = lampAtt
					CollectionService:AddTag(flickerLight, "GhostFlickerLight")

					-- เสียงน้ำมันเดือดปุดๆ 3D เบาๆ (ใช้เสียง FuelGlugLoop ที่มีอยู่แล้วปรับช้าลง — ได้ยินเฉพาะตอนพนมมือ)
					local glugPreset = SoundBank.Presets and SoundBank.Presets.FuelGlugLoop
					if glugPreset then
						local boilId = SoundBank.ResolveId(glugPreset :: any)
						if type(boilId) == "string" and boilId ~= "" then
							local boilSnd = Instance.new("Sound")
							boilSnd.Name = "BloodBoilSound"
							boilSnd.SoundId = boilId
							boilSnd.Volume = 0.42
							boilSnd.PlaybackSpeed = 0.66
							boilSnd.Looped = true
							boilSnd.RollOffMode = Enum.RollOffMode.InverseTapered
							boilSnd.RollOffMinDistance = 4
							boilSnd.RollOffMaxDistance = 26
							local eq = Instance.new("EqualizerSoundEffect")
							eq.LowGain = 2
							eq.MidGain = 0
							eq.HighGain = -12
							eq.Parent = boilSnd
							boilSnd.Parent = blood
							boilSnd:Play()
						end
					end

					blood.Parent = pump
					ghostOnly(blood, nil, nil, 0)
					flickerLight:SetAttribute("VeilFade", 0.35)
					normalOnly(liquid)
					liquid:SetAttribute("VeilFade", 0)
				end
			end
		end,
		reset = function()
			local group = interactive:FindFirstChild("FuelPumps") or interactive
			for _, pumpName in ipairs({ "GasPump", "DieselPump" }) do
				local pump = group:FindFirstChild(pumpName)
				local blood = pump and pump:FindFirstChild("BloodFuel")
				if blood then
					blood:Destroy()
				end
				local liquid = pump and pump:FindFirstChild("FuelLiquid")
				if liquid and liquid ~= fuelLiquid then
					unveil(liquid)
				end
			end
			unveil(fuelLiquid)
			if fuelLiquid and fuelColor and fuelMaterial then
				fuelLiquid.Color = fuelColor
				fuelLiquid.Material = fuelMaterial
			end
			if fuelSA and fuelSAColor then
				fuelSA.Color = fuelSAColor
			end
		end,
	},
	-- 11. ศพไฟคลอกมาซื้อน้ำมัน: มองปกติเห็นชาวบ้าน พอพนมมือเห็นร่างจริงเป็นศพไหม้เกรียมมีควันดำคุกรุ่น
	Anomaly_BurnedCorpse = {
		apply = function(v)
			if humanGhost(v, "burned") then
				return
			end
			local d = driverOf(v)
			if not d then
				return
			end
			local charred = apparition(d, "BurnedCorpseDouble") :: Model
			for _, p in ipairs(charred:GetDescendants()) do
				if p:IsA("BasePart") then
					p.Color = Color3.fromRGB(45, 22, 18)
					p.Material = Enum.Material.Slate
				end
			end
			charred.Parent = v
			ghostOnly(charred)
			normalOnly(d)
		end,
	},
	-- 12. ผีเด็กขี่คอ: มองปกติเห็นลูกค้ามาคนเดียว พอพนมมือเห็นผีเด็ก (ghost_child) นั่งขี่คอเกาะหัวลูกค้าจ้องลงมา
	Anomaly_ShoulderChild = {
		apply = function(v)
			local d = driverOf(v)
			if not (d and GhostNPC.Has("ghost_child")) then
				return
			end
			-- ถอดหมวกงอบ (Hat_ngob) ออกเพื่อไม่ให้ปีกงอบกว้างๆ ตัดทะลุคอ/ลำตัวของผีเด็กที่นั่งขี่คอ (ทรงผมจริง Hair_* ยังอยู่ครบ)
			for _, ch in ipairs(d:GetChildren()) do
				if ch:IsA("BasePart") and (string.sub(ch.Name, 1, 4) == "Hat_" or string.find(string.lower(ch.Name), "ngob")) then
					ch:Destroy()
				end
			end
			local neckPos: Vector3? = nil
			local headPos: Vector3? = nil
			for _, x in ipairs(d:GetDescendants()) do
				if x:IsA("Bone") then
					if x.Name == "neck" then
						neckPos = x.WorldPosition
					elseif x.Name == "head" then
						headPos = x.WorldPosition
					end
				end
			end
			local headPart = d:FindFirstChild("Head") :: BasePart?
			local basePos = neckPos or headPos or (headPart and headPart.Position)
			if not basePos then
				return
			end
			local rot = v:GetPivot().Rotation
			-- ผิวไหล่บน (BodyUpper top) อยู่สูงกว่ากระดูก neck +0.30 และหลังหัว (BodyHead back) อยู่ที่ +0.35
			--   วางสะโพกที่ (0, +0.32, +0.34) เทียบ neck เพื่อให้ต้นขาพาดบนบ่าพอดี ตัวไม่จมเข้าหัว และมือวางบนกระหม่อมหัวลูกค้า
			local seatClip = d:GetAttribute("SeatClip")
			local off = if seatClip == "ride_moto" then Vector3.new(0, 0.22, 0.08) else Vector3.new(0, 0.32, 0.34)
			local hip = (CFrame.new(basePos) * rot) * CFrame.new(off)
			local m = GhostNPC.SpawnSeated("ghost_child", hip, "shoulder_ride")
			if m then
				m.Name = "GhostPassengerModel"
				m:SetAttribute("FocusBone", "head")
				m:SetAttribute("ShoulderRider", true)
				m.Parent = v
				ghostOnly(m)
			end
		end,
	},
	-- 13. ศพห่อผ้าท้ายกระบะ (ผู้ใช้ 2026-11-16): มองปกติท้ายกระบะว่าง พอพนมมือเห็นศพห่อผ้าขาวมัดตราสัง (ghost_shroud) ยืนอยู่ในคอกท้ายกระบะ
	--   หัวหันตามคนที่มอง (client/GhostAnimRunner.lookAtCamera) · คนขับเป็นคนปกติ ต้องเดินอ้อมไปดูท้ายรถเอง · เกิดกับกระบะเท่านั้น (PICKUP_ONLY)
	Anomaly_ShroudPickup = {
		apply = function(v)
			if not GhostNPC.Has("ghost_shroud") then
				return
			end
			-- พื้นกระบะของ ThaiPickupOld (PickupVersion 2) สูง 3.7 เหนือ pivot ยาว z 1.8..10 (หน้ารถ = -Z) วัดใน Studio 2026-11-16
			-- ยืนกลางกระบะค่อนไปท้าย หันหน้าออกท้ายรถ (หัวหันซ้ายขวาได้ 80° จึงมองตามได้ทั้งสองข้างรถ)
			local cf = v:GetPivot() * CFrame.new(0, 3.7, 6.4) * CFrame.Angles(0, math.pi, 0)
			local m = GhostNPC.Spawn("ghost_shroud", cf, "shroud_idle")
			if m then
				m.Name = "GhostPassengerModel"
				m:SetAttribute("FocusBone", "head")
				m:SetAttribute("LookAtCamera", true)
				m.Parent = v
				ghostOnly(m)
			end
		end,
	},
	-- 14. ผีเท้ากลับหลัง (ผู้ใช้ 2026-11-16): มองปกติเป็นชาวบ้านเดินมา พอพนมมือเห็นเท้าสองข้างบิดชี้ไปข้างหลัง (ร่างซ้อน HumanNPC.MakeDouble "backfeet")
	--   ที่เหลือเหมือนคนเดิมทุกอย่าง ต้องก้มมองเท้า · เกิดกับคนเดิน/คนเข็นจักรยานเท่านั้น (WALKER_ONLY: คนบนรถมองไม่เห็นเท้า)
	Anomaly_BackFeet = {
		apply = function(v)
			humanGhost(v, "backfeet")
		end,
	},
	-- 15. คนเงาดำ (2026-12-09): มองปกติเป็นลูกค้าธรรมดา พอพนมมือตัวลูกค้ากลายเป็นเงาดำสนิททั้งตัว เหลือแค่ตาขาวอมฟ้าเรืองแสง 2 จุดจ้องมา
	--   เกิดได้กับลูกค้าทุกแบบ (มอไซค์ ซาเล้ง ตุ๊กตุ๊ก เก๋ง กระบะ คนเดิน/จักรยาน)
	Anomaly_Shadow = {
		apply = function(v)
			humanGhost(v, "shadow")
		end,
	},
	-- 16. ญาติมารับ (2026-12-09): มองปกติเป็นลูกค้าธรรมดา พอพนมมือมีคนชุดขาวผิวซีด 3–4 คนยืนนิ่งเรียงแถวอยู่หลังรถ/หลังลูกค้า จ้องมาที่ร้าน
	--   เกิดได้กับลูกค้าทุกแบบ · มี reset() -> IsWorld = true -> CoreLoop วางตอนลูกค้าจอดที่ตู้แล้ว (ไม่ลากตามรถตอนขับเข้า)
	--   และลบออกทันทีตอนลูกค้าเริ่มออกจากร้าน (CoreLoop เรียก AnomalyManager.ClearRelatives)
	Anomaly_Relatives = {
		apply = function(v)
			if not (v and v.Parent) then
				return
			end
			AnomalyManager.ClearRelatives(v)
			v:SetAttribute("RelativesCancelled", nil)
			-- หน่วง 0.75 วิ (ระหว่างที่ VeilLock ยังล็อกอยู่ 0.8-1.0 วิ) ให้ NetSmooth / SmoothDrive ฝั่ง Client หมุนและหยุดรถ/คนเดินเสร็จสมบูรณ์ก่อน
			-- ไม่งั้นตอน Client หันตัวคนเดิน (Pedestrian.Face) ย้อนหลัง จะเหวี่ยง RelativesGroup ที่อยู่ใต้ v หมุนตามไปด้วย 90°
			task.delay(0.75, function()
				if not (v and v.Parent) or v:GetAttribute("RelativesCancelled") == true then
					return
				end
				local pool = {}
				for _, name in ipairs({ "ghost_funeral_man", "ghost_funeral_woman", "ghost_funeral_elder_man", "ghost_funeral_elder_woman" }) do
					if GhostNPC.Has(name) then
						table.insert(pool, name)
					end
				end
				if #pool == 0 then
					return
				end
				-- สุ่มสลับไม่ซ้ำหน้าตา
				for i = #pool, 2, -1 do
					local j = math.random(i)
					pool[i], pool[j] = pool[j], pool[i]
				end

				local bbCF, bbSize = v:GetBoundingBox()
				local piv = v:GetPivot()
				local fwd = Vector3.new(piv.LookVector.X, 0, piv.LookVector.Z)
				fwd = if fwd.Magnitude > 0.01 then fwd.Unit else Vector3.new(1, 0, 0)
				local rearDir = -fwd
				local sideDir = Vector3.new(-rearDir.Z, 0, rearDir.X).Unit

				local rearHalf = math.abs(rearDir:Dot(bbCF.RightVector)) * (bbSize.X * 0.5)
					+ math.abs(rearDir:Dot(bbCF.UpVector)) * (bbSize.Y * 0.5)
					+ math.abs(rearDir:Dot(bbCF.LookVector)) * (bbSize.Z * 0.5)

				local centerXZ = Vector3.new(bbCF.Position.X, 0, bbCF.Position.Z)
				local REAR_GAP = 2.6
				local SPACING = 2.35

				-- จุดอ้างอิงหน้าร้านสำหรับหันหน้าจ้องเข้าหาร้าน และจัดแนวแถวไม่ให้ยืนบังกันเองหรือหลบหลังตู้ปั๊ม
				local shutter = interactive:FindFirstChild("ShutterDoor")
				local env = Workspace:FindFirstChild("MapEnvironment")
				local shack = env and env:FindFirstChild("ShackStructure") :: Model?
				local shopPos = if shutter and shutter:IsA("BasePart")
					then shutter.Position
					elseif shack then shack:GetPivot().Position
					elseif gasPump then (gasPump :: Model):GetPivot().Position
					else Vector3.new(0, 0, 10)
				local shopXZ = Vector3.new(shopPos.X, 0, shopPos.Z)
				local awayVec = centerXZ - shopXZ
				local awayShop = if awayVec.Magnitude > 0.1 then awayVec.Unit else Vector3.new(0, 0, -1)

				-- คนเดิน/จักรยานหันหน้าร้านอยู่แล้ว -> เรียงแถวขวางด้านหลังตรงๆ (sideDir)
				-- รถจอดขวางถนน -> เรียงแนวขนานถนนต่อท้ายรถ (rearDir) เพื่อให้มองจากหน้าร้านเห็นครบทุกตัวเรียงหน้ากระดาน ไม่ยืนซ้อนหลังกันและไม่บังตู้ปั๊ม
				local facingShop = rearDir:Dot(awayShop) > 0.6
				local rowDir = if facingShop then sideDir else rearDir
				local rowAnchor = if facingShop
					then centerXZ + rearDir * (rearHalf + REAR_GAP)
					else centerXZ + rearDir * (rearHalf + REAR_GAP) + awayShop * 0.5

				local group = Instance.new("Model")
				group.Name = "RelativesGroup"
				group.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
				group.Parent = v
				activeRelatives = group

				local overlap = OverlapParams.new()
				overlap.FilterType = Enum.RaycastFilterType.Exclude
				local exclude: { Instance } = { Workspace.Terrain, group }
				for _, pl in ipairs(game:GetService("Players"):GetPlayers()) do
					if pl.Character then
						table.insert(exclude, pl.Character)
					end
				end
				overlap.FilterDescendantsInstances = exclude

				local function isClear(posXZ: Vector3, gy: number): boolean
					local hits = Workspace:GetPartBoundsInBox(CFrame.new(posXZ.X, gy + 3.0, posXZ.Z), Vector3.new(1.6, 4.8, 1.6), overlap)
					for _, p in ipairs(hits) do
						if p:IsDescendantOf(v) or (p.CanCollide and p.Transparency < 1) then
							return false
						end
					end
					return true
				end

				local count = if math.random() < 0.35 then 4 else 3
				local spawned: { Model } = {}
				for i = 1, count do
					local along = if facingShop then (i - (count + 1) / 2) * SPACING else (i - 1) * SPACING
					local chosenPos: Vector3? = nil
					local chosenY = bbCF.Position.Y
					for _, tryOff in ipairs({
						Vector3.zero,
						awayShop * 1.6,
						rearDir * 2.0,
						rearDir * 2.0 + awayShop * 1.6,
					}) do
						local cand = rowAnchor + rowDir * along + tryOff
						local gy = groundAt(Vector3.new(cand.X, bbCF.Position.Y, cand.Z))
						if isClear(cand, gy) then
							chosenPos = cand
							chosenY = gy
							break
						end
					end
					if chosenPos then
						local tplName = pool[((i - 1) % #pool) + 1]
						local feet = Vector3.new(chosenPos.X, chosenY, chosenPos.Z)
						local look = Vector3.new(shopPos.X, chosenY, shopPos.Z)
						local cf = if (look - feet).Magnitude > 0.1 then CFrame.lookAt(feet, look) else CFrame.new(feet)
						local m = GhostNPC.Spawn(tplName, cf, "ghost_idle")
						if m then
							CollectionService:RemoveTag(m, "NetSmooth") -- ยืนนิ่ง ไม่ต้องเกลี่ยตำแหน่ง
							m.Name = "Relative_" .. i
							m:SetAttribute("FocusBone", "head")
							m:SetAttribute("LookAtCamera", true)
							-- ยืนตรงนิ่งสนิท แขนห้อยข้างลำตัว มีแค่หัวที่ค่อยๆ หันมองตามคนสวด (ไม่ค่อมแขนแบบท่าซอมบี้)
							m:SetAttribute("StillBones", "hips,spine,chest,thigh.L,shin.L,foot.L,thigh.R,shin.R,foot.R,upper_arm.L,forearm.L,hand.L,upper_arm.R,forearm.R,hand.R")
							m:SetAttribute("ArmsDown", 0.88)
							for _, ch in ipairs(m:GetChildren()) do
								if ch:IsA("MeshPart") and ch.Name ~= "RootPart" then
									ch.Transparency = 0
									if ch.Name == "BodyHead" or ch.Name == "Body" or string.sub(ch.Name, 1, 5) == "Skin_" then
										local sa = ch:FindFirstChildOfClass("SurfaceAppearance")
										if sa then
											pcall(function()
												(sa :: any).Color = Color3.fromRGB(168, 188, 178)
											end)
										else
											ch.Color = Color3.fromRGB(168, 188, 178)
										end
									elseif string.sub(ch.Name, 1, 7) == "Outfit_" or string.sub(ch.Name, 1, 6) == "Cloth_" then
										for _, sub in ipairs(ch:GetChildren()) do
											if sub:IsA("SurfaceAppearance") then
												sub:Destroy()
											end
										end
										ch.TextureID = ""
										ch.Color = Color3.fromRGB(230, 228, 220)
										ch.Material = Enum.Material.SmoothPlastic
									elseif ch.Name == "BodyUpper" or ch.Name == "BodyLower" or ch.Name == "LowerWide" or ch.Name == "LowerSkirt" then
										local sa = ch:FindFirstChildOfClass("SurfaceAppearance")
										if sa then
											pcall(function()
												(sa :: any).Color = Color3.fromRGB(238, 240, 236)
											end)
										else
											ch.Color = Color3.fromRGB(230, 228, 220)
										end
									end
								end
							end
							m.Parent = group
							table.insert(spawned, m)
						end
					end
				end

				if #spawned == 0 then
					group:Destroy()
					if activeRelatives == group then
						activeRelatives = nil
					end
					return
				end

				-- แสงเย็นอ่อนๆ ที่คนกลางให้เห็นชุดขาวชัดแม้ยืนห่างหลังท้ายกระบะ
				local mid = spawned[math.ceil(#spawned / 2)]
				local midRoot = mid:FindFirstChild("RootPart") :: BasePart?
				if midRoot then
					local a = Instance.new("Attachment")
					a.Position = Vector3.new(0, 3.6, 0)
					a.Parent = midRoot
					local l = Instance.new("PointLight")
					l.Color = Color3.fromRGB(185, 215, 210)
					l.Range = 10
					l.Brightness = 0.55
					l.Shadows = false
					l.Parent = a
				end
				ghostOnly(group)
			end)
		end,
		reset = function()
			AnomalyManager.ClearRelatives(nil)
		end,
	},
	-- 17. คนไร้หน้า (2026-12-10): มองปกติเป็นลูกค้าธรรมดา พนมมือแล้วใบหน้าเรียบเกลี้ยงไร้ตา จมูก ปาก
	--   เกิดได้กับลูกค้าทุกแบบ (มอไซค์ ซาเล้ง ตุ๊กตุ๊ก เก๋ง กระบะ คนเดิน/จักรยาน)
	Anomaly_Faceless = {
		apply = function(v)
			humanGhost(v, "faceless")
		end,
	},
	-- 18. ลูกค้าหัวขาดถือหัวแทนแกลลอน (2026-12-10): มองปกติเป็นลูกค้าเดินถือแกลลอนน้ำมัน
	--   พนมมือแล้วหัวบนบ่าหายไป และแกลลอนในมือซ้ายกลายเป็นหัวของลูกค้าเอง (ใช้ tag NpcGallon ให้ HeldItems ล็อกเข้ามือซ้ายทุกเฟรม)
	--   เกิดกับคนเดินถือแกลลอนเท่านั้น (GALLON_ONLY) · ไม่มีเลือด/บาดแผล (กฎข้อ 0)
	Anomaly_CarryHead = {
		apply = function(v)
			humanGhost(v, "headless_carry")
			local d = driverOf(v)
			local origHead = d and d:FindFirstChild("BodyHead")
			if not (d and origHead and origHead:IsA("MeshPart")) then
				return
			end
			local prev = v:FindFirstChild("GhostCarriedHead")
			if prev then
				prev:Destroy()
			end
			local carried = Instance.new("Model")
			carried.Name = "GhostCarriedHead"
			-- Handle ล่องหนที่จุดอ้างอิงเดียวกับแกลลอน (HeldItems ล็อก (0, 0.79, 0.15) ของ Handle เข้ากำมือซ้ายจริงทุกเฟรม)
			local handle = Instance.new("Part")
			handle.Name = "Handle"
			handle.Size = Vector3.new(0.2, 0.2, 0.2)
			handle.CFrame = CFrame.identity
			handle.Transparency = 1
			handle.Anchored = true
			handle.CanCollide = false
			handle.CanQuery = false
			handle.CanTouch = false
			handle.CastShadow = false
			handle.Parent = carried

			-- ใช้หัวผีหน้าซีดจาก GhostTemplates ตามเพศ/วัยของลูกค้า (ไม่ใช่หน้าคนปกติ · ไม่มีเลือด/บาดแผลตามกฎข้อ 0)
			local GHOST_HEAD_OF: { [string]: string } = {
				human_base = "ghost_funeral_man",
				human_female = "ghost_funeral_woman",
				human_elder_male = "ghost_funeral_elder_man",
				human_elder_female = "ghost_funeral_elder_woman",
				human_child = "ghost_child",
				human_ajarn_dam = "ghost_funeral_elder_man",
			}
			local charName = d:GetAttribute("Char")
			local gPool = game:GetService("ServerStorage"):FindFirstChild("GhostTemplates")
			local gTplName = if type(charName) == "string" then (GHOST_HEAD_OF[charName] or "ghost_funeral_man") else "ghost_funeral_man"
			local gTpl = gPool and gPool:FindFirstChild(gTplName)
			local srcModel: Model = if gTpl and gTpl:IsA("Model") and gTpl:FindFirstChild("BodyHead") then gTpl else d
			local srcHead = (srcModel:FindFirstChild("BodyHead") or origHead) :: MeshPart

			-- วางกลางหัวใต้กำมือ (0, 0.79, 0.15) ให้ยอดผม/ศีรษะอยู่ในมือพอดี และหันหน้าเยื้องออกหาร้านเล็กน้อย
			local refCF = CFrame.new(srcHead.Position) * srcModel:GetPivot().Rotation
			local headH = srcHead.Size.Y
			local targetCF = CFrame.new(0, 0.74 - headH * 0.46, 0.15) * CFrame.Angles(math.rad(-10), math.rad(14), 0)
			for _, c in ipairs(srcModel:GetChildren()) do
				if c:IsA("MeshPart") and (c == srcHead or string.sub(c.Name, 1, 5) == "Hair_") and c.Transparency < 1 then
					local cl = c:Clone()
					-- ล้าง tag NormalOnly ที่ติดมาจาก humanGhost บน DriverNPC (ไม่งั้นตอนพนมมือ NormalOnly จะซ่อนหัวที่ถืออยู่!)
					unveil(cl)
					for _, sub in ipairs(cl:GetDescendants()) do
						if sub:IsA("JointInstance") or sub:IsA("WeldConstraint") or sub:IsA("LuaSourceContainer") or sub:IsA("ProximityPrompt") then
							sub:Destroy()
						end
					end
					cl.Anchored = true
					cl.CanCollide = false
					cl.CanQuery = false
					cl.CanTouch = false
					cl.CastShadow = true
					cl.Transparency = 0
					cl.CFrame = targetCF * refCF:ToObjectSpace(c.CFrame)
					if c == srcHead then
						local sa = cl:FindFirstChildOfClass("SurfaceAppearance")
						if sa then
							pcall(function()
								(sa :: any).Color = Color3.fromRGB(160, 182, 174)
							end)
						else
							cl.Color = Color3.fromRGB(160, 182, 174)
						end
					end
					cl.Parent = carried
				end
			end
			carried.Parent = v
			ghostOnly(carried)
			CollectionService:AddTag(carried, "NpcGallon")
			local gallon = v:FindFirstChild("Gallon")
			if gallon then
				normalOnly(gallon)
			end
		end,
	},
	-- 19. ฝูงแมลงวันตอม (2026-12-15): มองปกติเป็นลูกค้าธรรมดา พนมมือแล้วผิวซีด มีแมลงวันดำบินวนรอบหัว + ไอหมอกจาง + เสียงหึ่ง 3D
	--   เกิดได้กับลูกค้าทุกแบบ (มอไซค์ ซาเล้ง ตุ๊กตุ๊ก เก๋ง กระบะ คนเดิน/จักรยาน)
	Anomaly_Flies = {
		apply = function(v)
			humanGhost(v, "flies")
		end,
	},
	-- 20. ผีคอยาว (2026-12-15): มองปกติเป็นลูกค้าธรรมดา พนมมือแล้วคอยืดยาวสูงขึ้นผิดธรรมชาติ (~1.8 studs) พร้อมหัวเอียงก้มจ้องลงมา
	--   เกิดกับรถไม่มีหลังคาและคนเดิน (NOT_CAR) กันหัวทะลุหลังคาเก๋ง/กระบะ
	Anomaly_LongNeck = {
		apply = function(v)
			humanGhost(v, "longneck")
		end,
	},
	-- 21. หุ่นเชิดสายสิญจน์ (2026-12-15): มองปกติเป็นลูกค้าธรรมดา พนมมือแล้วหัวพับห้อยเอียงข้าง พร้อมเส้นด้ายสายสิญจน์สีขาว 5 เส้นพุ่งตรงขึ้นฟ้ามืด
	--   เกิดกับรถไม่มีหลังคาและคนเดิน (NOT_CAR) กันเส้นด้ายทะลุหลังคาเก๋ง/กระบะ
	Anomaly_Puppet = {
		apply = function(v)
			humanGhost(v, "puppet")
		end,
	},
	-- 22. ผีพนมมือสวนกลับ (2026-12-15): มองปกติเป็นลูกค้าธรรมดา พนมมือแล้วลูกค้าปล่อยมือมายกพนมมือสวดมนต์จ้องหน้าผู้เล่นกลับ + เสียงสวดทุ้มหลอน 3D
	--   เกิดกับรถไม่มีหลังคาและคนเดิน (NOT_CAR) · ซ่อนแกลลอนในมือคนเดินตอนพนมมือ
	Anomaly_PrayBack = {
		apply = function(v)
			humanGhost(v, "prayback")
			local gallon = v:FindFirstChild("Gallon")
			if gallon then
				normalOnly(gallon)
			end
		end,
	},
	-- 23. ฝูงเงาดำในทุ่งนา (2026-12-15, อัปเกรด Hybrid 2026-12-16): สังเกตสภาพแวดล้อม — ตัวลูกค้าปกติทุกอย่าง
	--   พอพนมมือ ลึกเข้าไปในความมืดกลางทุ่งนาฝั่งตรงข้ามถนนมีฝูงเงาดำจางมากๆ ยืนตัวตรงเรียงเต็มคันนา 36 ร่าง (แถวหน้า 10 ร่างใช้ ghost_shadow
	--   ยืนตรงหันแค่คอตาม + โหมด StaticLookOnly ประหยัด CPU มือถือ, แถวกลาง-ลึก 26 ร่างใช้เงาเบา+ตาขาวเรือง · เดินเข้าใกล้จะค่อยๆ เลือนหาย)
	--   เกิดได้กับลูกค้าทุกแบบ · มี reset() -> IsWorld = true -> CoreLoop วางตอนลูกค้าจอดที่ตู้แล้ว และลบทิ้งตอนลูกค้าออก
	Anomaly_FieldEyes = {
		apply = function(v)
			AnomalyManager.ClearFieldEyes()
			local grp = Instance.new("Model")
			grp.Name = "FieldEyesGroup"
			grp.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

			local shutter = interactive:FindFirstChild("ShutterDoor")
			local env = Workspace:FindFirstChild("MapEnvironment")
			local shack = env and env:FindFirstChild("ShackStructure") :: Model?
			local shopPos = if shutter and shutter:IsA("BasePart")
				then Vector3.new(shutter.Position.X, 5.5, shutter.Position.Z)
				elseif shack then Vector3.new(shack:GetPivot().Position.X, 5.5, shack:GetPivot().Position.Z)
				else Vector3.new(0, 5.5, 12)

			local STILL_FULL = "root,hips,spine,chest,neck,head,thigh.L,shin.L,foot.L,thigh.R,shin.R,foot.R,shoulder.L,shoulder.R,upper_arm.L,forearm.L,hand.L,upper_arm.R,forearm.R,hand.R"
			local EYE_COLOR = Color3.fromRGB(255, 252, 232)
			local SHADOW_COL = Color3.fromRGB(5, 6, 8)
			local pairIdx = 0

			-- แถวหน้า (10 ร่าง, Z = -26..-33): ใช้โมเดล ghost_shadow ตัวจริง (ยืนตัวตรง + แขนห้อย + หันแค่คอตาม + StaticLookOnly)
			if GhostNPC.Has("ghost_shadow") then
				local frontCount = 10
				local frontSpan = 34
				local step = (frontSpan * 2) / frontCount
				for i = 1, frontCount do
					pairIdx += 1
					local baseX = -frontSpan + step * (i - 0.5)
					local x = baseX + (math.random() - 0.5) * (step * 0.58)
					local z = -26 - math.random() * 7
					local gy = groundAt(Vector3.new(x, 4, z))
					local feet = Vector3.new(x, gy, z)
					local look = Vector3.new(shopPos.X - x, 0, shopPos.Z - z)
					look = if look.Magnitude > 0.01 then look.Unit else Vector3.new(0, 0, 1)
					local cf = CFrame.lookAt(feet, feet + look)
					local m = GhostNPC.Spawn("ghost_shadow", cf, "ghost_idle")
					if not m then
						continue
					end
					CollectionService:RemoveTag(m, "NetSmooth")
					m.Name = string.format("FieldShadow_%d", pairIdx)
					local varScale = 0.94 + math.random() * 0.18
					pcall(function()
						m:ScaleTo(m:GetScale() * varScale)
					end)
					m:PivotTo(cf)
					m:SetAttribute("GhostClipSpeed", 0)
					m:SetAttribute("StillBones", STILL_FULL)
					m:SetAttribute("ArmsDown", 0.88)
					m:SetAttribute("StaticLookOnly", true)
					m:SetAttribute("LookAtCamera", true)
					m:SetAttribute("EyePair", pairIdx)
					m:SetAttribute("ShadowFeet", feet)
					local bodyTrans = 0.72 + math.random() * 0.12
					for _, d in ipairs(m:GetDescendants()) do
						if d:IsA("BasePart") then
							d.CastShadow = false
							if d.Name == "Eyes" then
								d.Size *= 1.5
								d.Color = EYE_COLOR
								d.Transparency = 0.08
								d:SetAttribute("IsFieldEye", true)
								d:SetAttribute("EyePair", pairIdx)
								d:SetAttribute("VeilSimpleFade", true)
							elseif d.Name ~= "RootPart" then
								d.Transparency = bodyTrans
								d:SetAttribute("VeilSimpleFade", true)
							end
						end
					end
					m.Parent = grp
				end
			end

			-- แถวกลาง-ลึกในความมืด (26 ร่าง, Z = -35..-62): ใช้เงาเบา (ไร้ 52 กระดูก) + ตาขาวเรืองโทนเดียวกับแถวหน้า
			local backRows = {
				{ zMin = -35, zMax = -42, count = 9, xSpan = 40, eyeSize = 0.21, eyeSpace = 0.34, hMin = 5.0, hMax = 6.2 },
				{ zMin = -44, zMax = -52, count = 9, xSpan = 46, eyeSize = 0.24, eyeSpace = 0.38, hMin = 5.3, hMax = 6.8 },
				{ zMin = -54, zMax = -62, count = 8, xSpan = 52, eyeSize = 0.27, eyeSpace = 0.42, hMin = 5.6, hMax = 7.4 },
			}
			for _, row in ipairs(backRows) do
				local step = (row.xSpan * 2) / row.count
				for i = 1, row.count do
					pairIdx += 1
					local baseX = -row.xSpan + step * (i - 0.5)
					local x = baseX + (math.random() - 0.5) * (step * 0.62)
					local z = row.zMin + math.random() * (row.zMax - row.zMin)
					local gy = groundAt(Vector3.new(x, 4, z))
					local feet = Vector3.new(x, gy, z)
					local eyeH = row.hMin + math.random() * (row.hMax - row.hMin)
					local scale = eyeH / 5.4
					local headSize = 0.90 * scale
					local headPos = Vector3.new(x, gy + eyeH, z)
					local cf = CFrame.lookAt(headPos, Vector3.new(shopPos.X, headPos.Y, shopPos.Z))
					local bodyTrans = 0.72 + math.random() * 0.12

					local lite = Instance.new("Model")
					lite.Name = string.format("FieldShadowLite_%d", pairIdx)
					lite:SetAttribute("EyePair", pairIdx)
					lite:SetAttribute("ShadowFeet", feet)

					local head = Instance.new("Part")
					head.Name = "ShadowHead"
					head.Size = Vector3.new(headSize * 0.84, headSize * 1.08, headSize * 0.88)
					head.Material = Enum.Material.SmoothPlastic
					head.Color = SHADOW_COL
					head.Transparency = bodyTrans
					head.Anchored = true
					head.CanCollide = false
					head.CanTouch = false
					head.CanQuery = false
					head.CastShadow = false
					head.CFrame = cf
					local hm = Instance.new("SpecialMesh")
					hm.MeshType = Enum.MeshType.Sphere
					hm.Parent = head
					head:SetAttribute("VeilSimpleFade", true)
					head.Parent = lite

					local bodyTop = gy + eyeH - headSize * 0.50
					local bodyH = math.max(2.4, bodyTop - gy)
					local body = Instance.new("Part")
					body.Name = "ShadowBody"
					body.Size = Vector3.new(1.48 * scale, bodyH * 1.08, 0.70 * scale)
					body.Material = Enum.Material.SmoothPlastic
					body.Color = SHADOW_COL
					body.Transparency = bodyTrans
					body.Anchored = true
					body.CanCollide = false
					body.CanTouch = false
					body.CanQuery = false
					body.CastShadow = false
					body.CFrame = CFrame.lookAt(Vector3.new(x, gy + bodyH * 0.48, z), Vector3.new(shopPos.X, gy + bodyH * 0.48, shopPos.Z))
					local bm = Instance.new("SpecialMesh")
					bm.MeshType = Enum.MeshType.Sphere
					bm.Parent = body
					body:SetAttribute("VeilSimpleFade", true)
					body.Parent = lite

					local eyeSpace = row.eyeSpace + (math.random() - 0.5) * 0.04
					local eyeSize = row.eyeSize + (math.random() - 0.5) * 0.03
					for _, side in ipairs({ -1, 1 }) do
						local eye = Instance.new("Part")
						eye.Name = if side < 0 then "EyeL" else "EyeR"
						eye.Shape = Enum.PartType.Ball
						eye.Size = Vector3.new(eyeSize, eyeSize * 0.76, eyeSize)
						eye.Material = Enum.Material.Neon
						eye.Color = EYE_COLOR
						eye.Transparency = 0.08
						eye.Anchored = true
						eye.CanCollide = false
						eye.CanTouch = false
						eye.CanQuery = false
						eye.CastShadow = false
						eye.CFrame = cf * CFrame.new(side * eyeSpace * 0.5, 0.04 * scale, -headSize * 0.42)
						eye:SetAttribute("IsFieldEye", true)
						eye:SetAttribute("EyePair", pairIdx)
						eye:SetAttribute("VeilSimpleFade", true)
						eye.Parent = lite
					end
					lite.Parent = grp
				end
			end

			grp.Parent = anomalyProps
			activeFieldEyes = grp
			-- ล็อก VeilLock ตามรถคันนี้เพื่อไม่ให้เห็นก่อน RevealDelay หมด
			if v and CollectionService:HasTag(v, "VeilLock") then
				CollectionService:AddTag(grp, "VeilLock")
				fieldEyesLockConn = CollectionService:GetInstanceRemovedSignal("VeilLock"):Connect(function(inst)
					if inst == v then
						if activeFieldEyes == grp and grp.Parent then
							CollectionService:RemoveTag(grp, "VeilLock")
						end
						if fieldEyesLockConn then
							fieldEyesLockConn:Disconnect()
							fieldEyesLockConn = nil
						end
					end
				end)
			end
			-- ล้างฝูงดวงตาทันทีเมื่อตัวรถ/ลูกค้าถูกลบ (กันค้างช่วง 2 วิหลังจอผีหลอก)
			if v then
				fieldEyesDestConn = v.Destroying:Connect(function()
					if activeFieldEyes == grp then
						AnomalyManager.ClearFieldEyes()
					end
				end)
			end
			ghostOnly(grp)
			CollectionService:AddTag(grp, "FieldEyes")
		end,
		reset = function()
			AnomalyManager.ClearFieldEyes()
		end,
	},
	-- 24. ผีร่างบิด (2026-12-16, แทน Anomaly_UpsideDown): ตาเปล่าปกติ พอพนมมือร่างกายบิดเบี้ยวผิดรูป แขน/คอ/สันหลังพับหักผิดมุมพร้อมกระตุกเป็นระยะ
	--   ใช้ได้ทั้งคนเดิน จักรยาน มอไซค์ ซาเล้ง ตุ๊กตุ๊ก (ยกเว้นรถเก๋ง/กระบะมีหลังคา) · ซ่อนแกลลอนในมือตอนพนมมือไม่ให้ทับแขนที่บิด
	Anomaly_Contorted = {
		apply = function(v)
			humanGhost(v, "contorted")
			local gallon = v:FindFirstChild("Gallon")
			if gallon then
				normalOnly(gallon)
			end
		end,
	},
} :: { [string]: Anomaly }

function AnomalyManager.ClearFieldEyes()
	if fieldEyesLockConn then
		fieldEyesLockConn:Disconnect()
		fieldEyesLockConn = nil
	end
	if fieldEyesDestConn then
		fieldEyesDestConn:Disconnect()
		fieldEyesDestConn = nil
	end
	local grp = activeFieldEyes
	activeFieldEyes = nil
	if grp and grp.Parent then
		CollectionService:RemoveTag(grp, "FieldEyes")
		CollectionService:RemoveTag(grp, "VeilLock")
		unveil(grp)
		grp:Destroy()
	end
end

function AnomalyManager.ClearRelatives(v: Model?)
	AnomalyManager.ClearFieldEyes()
	if v then
		v:SetAttribute("RelativesCancelled", true)
		local grp = v:FindFirstChild("RelativesGroup")
		if grp then
			unveil(grp)
			grp:Destroy()
		end
	end
	local active = activeRelatives
	if active and (not v or active.Parent == v or not active.Parent) then
		activeRelatives = nil
		if active.Parent then
			unveil(active)
			active:Destroy()
		end
	end
end

-- ---------------------------------------------------------------- ผีฉาก (ไม่เกี่ยวกับลูกค้า / งานในร้าน)
-- โผล่นานๆ ครั้ง (CoreLoop.sceneryLoop) ให้เห็นเฉยๆ ทุกคนเห็นได้โดยไม่ต้องพนมมือ ปกติซ่อนไว้ ไม่ค้างในฉาก
--   Tani      ผีตานียืนหลังกอกล้วย (AnomalyProps.PhiTaniGhost)
--   Scarecrow หุ่นไล่กาย้ายมายืนใกล้ร้าน หันมาทางร้าน ตาแดง (ร่างแยก ScarecrowApparition ตัวจริงกลางทุ่งอยู่ที่เดิม)
--   Shadow    เงาดำตาแดงยืนหลังต้นไทร (AnomalyProps.BanyanShadowAnomaly)
-- โมเดลที่โผล่ติด tag "SceneryGhost" + attribute SceneryKind / ShowId: client/SceneryGhostWatch เล่นเสียงตอนเห็น
-- และมองค้างนานเกิน = ผีพุ่งใส่หน้าคนที่มองคนเดียว
local SCENERY_TAG = "SceneryGhost"
local banyanShadow = anomalyProps:FindFirstChild("BanyanShadowAnomaly") :: Model?
local SHADOW_SHOWN = 0.35
local sceneryShown: { [string]: Instance } = {}
local showCount = 0

local function fadeParts(root: Instance, t: number, time: number)
	for _, d in ipairs(selfAndDescendants(root)) do
		if d:IsA("BasePart") and d.Name ~= "RootPart" then -- RootPart of a rigged ghost stays invisible
			if time > 0 then
				TweenService:Create(d, TweenInfo.new(time), { Transparency = t }):Play()
			else
				d.Transparency = t
			end
			d.CanQuery = t < 1
		end
	end
end

-- ซ่อนผีฉากทั้งหมดตอนเริ่ม (เดิมโมเดลค้างโผล่อยู่ในฉาก)
local function hideAllScenery()
	if tani then
		unveil(tani)
		fadeParts(tani, 1, 0)
	end
	if banyanShadow then
		unveil(banyanShadow)
		fadeParts(banyanShadow, 1, 0)
	end
	local ghost = anomalyProps:FindFirstChild("ScarecrowApparition")
	if ghost then
		ghost:Destroy()
	end
	for _, m in pairs(sceneryShown) do
		CollectionService:RemoveTag(m, SCENERY_TAG)
	end
	table.clear(sceneryShown)
end

AnomalyManager.SceneryKinds = {
	"Tani",
	"Scarecrow",
	"Shadow",
}

function AnomalyManager.ShowScenery(kind: string): Instance?
	if sceneryShown[kind] then
		return sceneryShown[kind]
	end
	local m: Instance? = nil
	if kind == "Tani" and tani then
		unveil(tani)
		fadeParts(tani, TANI_SHOWN, 3)
		m = tani
	elseif kind == "Shadow" and banyanShadow then
		unveil(banyanShadow)
		fadeParts(banyanShadow, SHADOW_SHOWN, 3)
		m = banyanShadow
	elseif kind == "Scarecrow" and scarecrow and scarecrowPivot and gasPump then
		local from = scarecrowPivot.Position
		local pump = (gasPump :: Model):GetPivot().Position
		local p = from:Lerp(pump, 0.55)
		p = Vector3.new(p.X, groundAt(p) + (from.Y - groundAt(from)), p.Z)
		local ghost = apparition(scarecrow, "ScarecrowApparition") :: Model
		-- หน้าของหุ่นไล่กาอยู่ฝั่ง -LookVector ของ pivot จึงหมุนกลับ 180° ให้หน้ามองร้าน
		ghost:PivotTo(CFrame.lookAt(p, Vector3.new(pump.X, p.Y, pump.Z)) * CFrame.Angles(0, math.pi, 0))
		for _, d in ipairs(ghost:GetDescendants()) do
			if d:IsA("BasePart") and string.find(d.Name, "Eye") then
				d.Color = Color3.fromRGB(26, 22, 20)
				d.Material = Enum.Material.SmoothPlastic
			end
		end
		fadeParts(ghost, 1, 0)
		ghost.Parent = anomalyProps
		for _, d in ipairs(selfAndDescendants(ghost)) do
			if d:IsA("BasePart") then
				TweenService:Create(d, TweenInfo.new(2), { Transparency = 0 }):Play()
				d.CanQuery = true
			end
		end
		m = ghost
	end
	if m then
		showCount += 1
		m:SetAttribute("SceneryKind", kind)
		m:SetAttribute("ShowId", showCount)
		CollectionService:AddTag(m, SCENERY_TAG)
		sceneryShown[kind] = m
	end
	return m
end

function AnomalyManager.HideScenery(kind: string)
	local m = sceneryShown[kind]
	sceneryShown[kind] = nil
	if not m then
		return
	end
	CollectionService:RemoveTag(m, SCENERY_TAG)
	if m.Name == "ScarecrowApparition" then
		fadeParts(m, 1, 1.5)
		task.delay(1.6, function()
			m:Destroy()
		end)
	else
		fadeParts(m, 1, 1.5)
	end
end

-- ผีที่ใช้ได้เฉพาะกับรถ (ต้องมีคนซ้อน / ป้ายทะเบียน / ล้อ)
local VEHICLE_ONLY = {
	Anomaly_Headless = true,
	Anomaly_Cemetery = true,
	Anomaly_TaKhon = true,
	Anomaly_MirrorGhost = true,
}
-- ผีที่ไม่สุ่มกับรถยนต์มีหลังคา (หัวเด็ก/คอยาว/สายสิญจน์/พนมมือ/ร่างบิดจะทะลุหลังคาหรือประตูเก๋ง/กระบะ) ใช้กับมอไซค์ ซาเล้ง และคนเดินเท้า/จักรยาน
local NOT_CAR = {
	Anomaly_ShoulderChild = true,
	Anomaly_LongNeck = true,
	Anomaly_Puppet = true,
	Anomaly_PrayBack = true,
	Anomaly_Contorted = true,
}

-- ลูกค้าแบบไหนที่ผีตัวนี้เกิดได้ (ใช้ตอน admin เรียกผีเฉพาะตัว): "vehicle" | "walker"
function AnomalyManager.KindFor(key: string): string
	if key == "Anomaly_GhostWalkIn" or key == "Anomaly_CarryHead" or key == "Anomaly_BackFeet" or key == "Anomaly_Contorted" then
		return "walker"
	end
	return "vehicle"
end

-- ศพห่อผ้าท้ายกระบะ: ต้องมีกระบะท้ายเปิด (ThaiPickupOld) เท่านั้น
local PICKUP_ONLY = { Anomaly_ShroudPickup = true }
-- ผีเท้ากลับหลัง: ต้องเป็นคนเดินเท้า / คนเข็นจักรยาน (คนบนรถมองไม่เห็นเท้า)
local WALKER_ONLY = { Anomaly_BackFeet = true }
-- ลูกค้าหัวขาดถือหัวแทนแกลลอน: ต้องเป็นคนเดินเท้าที่ถือแกลลอนน้ำมันเท่านั้น (ไม่รวมคนเข็นจักรยาน)
local GALLON_ONLY = { Anomaly_CarryHead = true }

-- ผีตัวนี้เกิดกับลูกค้าแบบนี้ได้ไหม
--   kind = "vehicle" มอไซค์/ซาเล้ง | "walker" คนเดินถือแกลลอน | "bicycle" คนเข็นจักรยาน | "car" เก๋ง/ตุ๊กตุ๊ก | "pickup" กระบะ
-- ใช้ทั้งตอนสุ่มผีในเกมจริง (RandomFor) และตอน admin เรียกผีเฉพาะตัว (CoreLoop.devSpawn "ghost")
function AnomalyManager.Fits(key: string, kind: string): boolean
	if PICKUP_ONLY[key] then
		return kind == "pickup"
	end
	if GALLON_ONLY[key] then
		return kind == "walker"
	end
	if WALKER_ONLY[key] then
		return kind == "walker" or kind == "bicycle"
	end
	if VEHICLE_ONLY[key] then
		return kind == "vehicle"
	end
	if NOT_CAR[key] then
		return kind ~= "car" and kind ~= "pickup"
	end
	return true
end

-- สุ่มผีที่เข้ากับลูกค้าแบบนี้ (kind = "vehicle" | "walker" | "car" | "pickup")
-- (ผู้ใช้ 2026-11-16: 1 คืนไม่อยากให้เจอผีลูกค้าซ้ำ) เดิมสุ่มแบบไม่จำ: คืนที่มีผี 4 ตัวซ้ำกันราวครึ่งหนึ่ง และผีที่มากับลูกค้าได้ทุกแบบ
-- (คอหัก วิทยุสวดศพ น้ำมันเลือด ศพไฟคลอก) ออกรวมกัน 2 ใน 3 ส่วนผีเฉพาะทางแทบไม่ออก
--   1) usedTonight: ผีที่ออกไปแล้วในคืนนี้ไม่ออกซ้ำ จนกว่าผีที่เข้ากับลูกค้าแบบนั้นจะออกครบทุกตัว (แล้วเริ่มรอบใหม่) · ล้างตอนเริ่มคืน (NewNight)
--   2) น้ำหนัก: ผีเฉพาะทางได้น้ำหนักมากกว่าเมื่อลูกค้าแบบของมันมา (กระบะมา = ส่วนใหญ่เป็นศพห่อผ้าท้ายกระบะ) ผีทั่วไป = 1
local usedTonight: { [string]: boolean } = {}
local function weightOf(key: string): number
	if PICKUP_ONLY[key] then
		return 4
	elseif GALLON_ONLY[key] then
		return 3
	elseif WALKER_ONLY[key] or VEHICLE_ONLY[key] then
		return 2
	elseif NOT_CAR[key] then
		return 1.5
	end
	return 1
end

-- เริ่มคืนใหม่: ลืมว่าผีตัวไหนออกไปแล้ว (CoreLoop.resetGame)
function AnomalyManager.NewNight()
	table.clear(usedTonight)
	-- ร่องรอยเสือสมิงค้างทั้งคืน (ผนังฉีก รูหลังคา รอยตีน): ล้างตอนเริ่มคืนใหม่
	local saming = script.Parent:FindFirstChild("SamingEvent")
	if saming then
		(require(saming) :: any).ResetNight()
	end
	-- มะนาวที่แม่นาคทิ้งไว้บนเคาน์เตอร์ (server/MaeNakEvent)
	local maenak = script.Parent:FindFirstChild("MaeNakEvent")
	if maenak then
		(require(maenak) :: any).ResetNight()
	end
end

-- ผีตัวนี้ออกไปแล้วในคืนนี้ (สุ่มได้ / admin บังคับ / สวดเรียกมา)
function AnomalyManager.MarkUsed(key: string)
	usedTonight[key] = true
end

function AnomalyManager.RandomFor(kind: string, _raining: boolean?): string
	local pool, fresh = {}, {}
	for _, k in ipairs(AnomalyManager.Keys) do
		-- ผีเดินมาทั้งร่าง: CoreLoop สุ่มแยกเอง (WalkInChance)
		if k ~= "Anomaly_GhostWalkIn" and AnomalyManager.Fits(k, kind) then
			table.insert(pool, k)
			if not usedTonight[k] then
				table.insert(fresh, k)
			end
		end
	end
	if #fresh == 0 then
		-- ผีที่เข้ากับลูกค้าแบบนี้ออกครบแล้ว: เริ่มรอบใหม่เฉพาะกลุ่มนี้
		for _, k in ipairs(pool) do
			usedTonight[k] = nil
		end
		fresh = pool
	end
	local total = 0
	for _, k in ipairs(fresh) do
		total += weightOf(k)
	end
	local r = math.random() * total
	local chosen = fresh[#fresh]
	for _, k in ipairs(fresh) do
		r -= weightOf(k)
		if r <= 0 then
			chosen = k
			break
		end
	end
	usedTonight[chosen] = true
	return chosen
end

-- ผีที่เดินมาซื้อทั้งร่าง (ไม่แปลงร่าง): ท่าเดิน / ท่ายืนของแต่ละตัว
--   float = ลอยมา (ลอยสูงจากพื้นกี่ studs): ไม่เดินตรงดิ่ง ลอยโค้งอ้อมมา ส่ายซ้ายขวา ขึ้นลง (AnomalyManager.FloatTo)
local WALK_IN = {
	{ name = "Pop", walk = "TwitchWalk", idle = "LickLips" },
	{ name = "ghost_child", walk = "ghost_glide", idle = "ghost_idle", float = 0.3 },
	{ name = "ghost_shroud", walk = "shroud_glide", idle = "shroud_idle", float = 0.5 },
	{ name = "ghost_funeral_woman", walk = "ghost_glide", idle = "ghost_glide", float = 0.4 },
	{ name = "ghost_kuman_thong", walk = "kuman_run", idle = "kuman_giggle" },
	-- ตานี: เดิมเดินด้วยท่ายืน (ghost_idle) ตัวไถลมาเฉยๆ ดูแปลก (ผู้ใช้ 2026-11-13) -> ลอยร่อนมาแบบผีหญิงงานศพ ยืนท่าแอบมอง
	{ name = "ghost_tani", walk = "ghost_glide", idle = "tani_peek", float = 0.35 },
}

function AnomalyManager.BuildWalkIn(): Model?
	local list = {}
	for _, w in ipairs(WALK_IN) do
		if GhostNPC.Has(w.name) then
			table.insert(list, w)
		end
	end
	if #list == 0 then
		return nil
	end
	local w = list[math.random(#list)]
	local m = GhostNPC.Spawn(w.name, CFrame.new(), w.walk)
	if not m then
		return nil
	end
	m:SetAttribute("WalkClip", w.walk)
	m:SetAttribute("IdleClip", w.idle)
	m:SetAttribute("FocusBone", "head")
	if w.float then
		m:SetAttribute("FloatLift", w.float)
	end
	-- ชิ้นล่องหนตรงหัว (กล่องคำพูดลอยเหนือหัว / CoreLoop.getHead หาชื่อ "Head")
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("Bone") and d.Name == "head" then
			local h = Instance.new("Part")
			h.Name = "Head"
			h.Size = Vector3.new(0.8, 0.8, 0.8)
			h.Transparency = 1
			h.Anchored = true
			h.CanCollide = false
			h.CanQuery = false
			h.CanTouch = false
			h.CFrame = d.WorldCFrame
			h.Parent = m
			break
		end
	end
	return m
end

-- ผีลอยที่เดินมาซื้อทั้งร่าง (FloatLift): ลอยไปจุดหมายแบบผี แทน Pedestrian.WalkTo ที่เดินเส้นตรง
-- (ผู้ใช้ 2026-11-06) ไม่ตรงดิ่งมาที่ร้าน: ลอยเป็นเส้นโค้งอ้อมออกห่างตัวร้าน + ส่ายซ้ายขวา ขึ้นลง เอียงตัว พุ่งเป็นพักๆ (shared/GhostFloat)
-- คืน false = ตัวนี้ไม่ใช่ผีลอย (ให้ผู้เรียกใช้ Pedestrian.WalkTo ตามเดิม) · ถึงที่แล้ววางตัวลอยนิ่งที่จุดหมายพอดี
function AnomalyManager.FloatTo(m: Model, target: Vector3, speed: number): boolean
	local lift = m:GetAttribute("FloatLift")
	if type(lift) ~= "number" then
		return false
	end
	-- ลอยด้วย Server ทุกเฟรม: เครื่องผู้เล่นเกลี่ยให้ลื่น (shared/NetSmooth)
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("NetSmooth")).Track(m)
	local p0 = m:GetPivot().Position
	local a = Vector3.new(p0.X, 0, p0.Z)
	local b = Vector3.new(target.X, 0, target.Z)
	local dist = (b - a).Magnitude
	if dist < 0.3 then
		return true
	end
	local fwd = (b - a).Unit
	local perp = Vector3.new(-fwd.Z, 0, fwd.X)
	-- โค้งออกด้านที่ห่างจากตัวร้าน (อ้อมร้าน ไม่พุ่งตรงเข้าหา) ระยะสั้นโค้งน้อย ระยะไกลโค้งกว้าง
	local mid = (a + b) / 2
	local env = Workspace:FindFirstChild("MapEnvironment")
	local shack = env and env:FindFirstChild("ShackStructure") :: Model?
	local sc = if shack then shack:GetPivot().Position else Vector3.new(0, 0, 8)
	local away = Vector3.new(mid.X - sc.X, 0, mid.Z - sc.Z)
	local sign = if math.abs(away:Dot(perp)) < 0.5 then (if math.random() < 0.5 then -1 else 1) elseif away:Dot(perp) > 0 then 1 else -1
	local ctrl = mid + perp * sign * math.clamp(dist * 0.45, 1.5, 18)
	local function at(s: number): Vector3
		local u = 1 - s
		return a * (u * u) + ctrl * (2 * u * s) + b * (s * s)
	end
	local len = 0
	local prev = a
	for i = 1, 16 do
		local p = at(i / 16)
		len += (p - prev).Magnitude
		prev = p
	end
	local fury = GhostFloat.Fury()
	local spd = speed * (0.85 + fury * 0.55)
	local seed = math.random() * 100
	local t0 = os.clock()
	local s = 0
	local function place(k: number, w: number)
		local p = at(k)
		local ahead = at(math.min(1, k + 0.02)) - p
		local look = if ahead.Magnitude > 0.01 then ahead.Unit else fwd
		local off, rot = GhostFloat.Offset(seed, os.clock() - t0, look, fury)
		-- ส่ายเต็มที่กลางทาง ค่อยๆ หยุดส่ายตอนใกล้ถึง (หยุดตรงจุดคิว/ตู้พอดี)
		local ground = groundAt(p)
		local y = ground + lift * math.min(1, (os.clock() - t0) / 0.6)
		local pos = Vector3.new(p.X, y, p.Z) + off * w
		-- ลอยลงต่ำสุดได้แค่เฉียดพื้น (เท้าไม่จมดิน) ส่วนที่เกินดันกลับขึ้นไปลอยสูงแทน
		if pos.Y < ground + 0.05 then
			pos = Vector3.new(pos.X, ground + 0.05 + (ground + 0.05 - pos.Y) * 0.5, pos.Z)
		end
		m:PivotTo(CFrame.lookAt(pos, pos + look) * CFrame.new():Lerp(rot, w))
	end
	local done = false
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function(dt)
		if not m.Parent then
			done = true
			conn:Disconnect()
			return
		end
		s = math.min(1, s + spd * GhostFloat.Surge(seed, os.clock() - t0, fury) * dt / math.max(len, 0.1))
		place(s, math.clamp(math.min(s, 1 - s) * 6, 0, 1))
		if s >= 1 then
			done = true
			conn:Disconnect()
		end
	end)
	while not done do
		task.wait()
	end
	return true
end

-- เดิน / หยุด (เฉพาะผีที่เดินมาทั้งร่าง: ตัวอื่นไม่ทำอะไร)
function AnomalyManager.WalkInMoving(m: Model, moving: boolean)
	local clip = m:GetAttribute(if moving then "WalkClip" else "IdleClip")
	if type(clip) == "string" then
		GhostNPC.Play(m, clip)
	end
end

-- ตัดตาเรืองแสงของหุ่นไล่กาออกทั้งหมด (ผู้ใช้ 2026-11-18: ตาเป็นสีดำด้านปกติ ไม่เรืองแสง)
if scarecrow then
	for _, d in ipairs(scarecrow:GetDescendants()) do
		if d:IsA("BasePart") and string.find(d.Name, "Eye") then
			d.Color = Color3.fromRGB(26, 22, 20)
			d.Material = Enum.Material.SmoothPlastic
			d:SetAttribute("BaseColor", d.Color)
		elseif d:IsA("Light") then
			d.Enabled = false
		end
	end
end

-- ตัดออกจากการสุ่ม (ยังเรียกทดสอบผ่าน ForceAnomaly ได้):
--   Anomaly_GhostWalkIn: ผีเดินมาซื้อทั้งร่าง เห็นได้โดยไม่ต้องพนมมือ ไม่ได้ทดสอบอะไร ผู้ใช้สั่งตัด 2026-11-16
--     (CoreLoop.CONFIG.WalkInChance = 0 · ForceAnomaly "Anomaly_GhostWalkIn" ยังสร้างร่างผีเดินมาได้)
--   Anomaly_NoUmbrella: ตัดระบบฝนตกออกแล้ว 2026-11-16
local RETIRED = { Anomaly_GhostWalkIn = true, Anomaly_NoUmbrella = true }

AnomalyManager.Keys = {}
for k in pairs(AnomalyManager.Anomalies) do
	if not RETIRED[k] then
		table.insert(AnomalyManager.Keys, k)
	end
end
table.sort(AnomalyManager.Keys)

function AnomalyManager.Random(): string
	return AnomalyManager.Keys[math.random(#AnomalyManager.Keys)]
end

-- ผีที่แตะของในฉาก (มี reset) เช่น วิทยุ หุ่นไล่กา ต้อง Apply ตอนรถถึงตู้ปั๊ม ไม่ใช่ตอนต่อคิว
-- (ไม่งั้นลูกค้าคันหน้าที่ปกติจะโดนเข้าใจผิดว่าเป็นผี)
function AnomalyManager.IsWorld(key: string): boolean
	local a = AnomalyManager.Anomalies[key]
	return a ~= nil and a.reset ~= nil
end

-- ผีที่ตัวลูกค้าเองไม่แปลงร่าง (ผิดปกติที่ป้าย/ล้อ/น้ำมัน/วิทยุ/ร่ม): ลูกค้าคือผี พนมมือแล้วต้องเห็นร่างผีของตัวลูกค้าด้วย
-- และตอนหลอกใช้ร่างผีนี้ ไม่ใช่ร่างคน (ผู้ใช้ 2026-11-06) ผีที่มีร่างของตัวเองอยู่แล้ว (กระสือ ตาโขน หันหัว ยิ้ม) ไม่ต้องใส่
-- ผีซ้อนท้าย (หัวขาด / มองกระจก): ตัวผีคือคนซ้อน คนขับเป็นคนปกติ
-- (ป้ายป่าช้า / วิทยุสวดศพ: เอาออกแล้ว คนขับเป็นคนปกติ จับผิดจากป้าย/วิทยุอย่างเดียว ผู้ใช้ 2026-11-07)
local CUSTOMER_GHOST_FORM: { [string]: boolean } = {}

function AnomalyManager.Apply(key: string, vehicle: Model): boolean
	local a = AnomalyManager.Anomalies[key]
	if not a then
		warn("[AnomalyManager] ไม่รู้จักผี " .. tostring(key))
		return false
	end
	usedTonight[key] = true -- รวมผีที่ admin บังคับและผีที่สวดเรียกมา: คืนนี้ไม่สุ่มซ้ำ
	a.apply(vehicle)
	if vehicle and CUSTOMER_GHOST_FORM[key] then
		local d = driverOf(vehicle)
		if d and not d:FindFirstChild("GhostDouble") then
			humanGhost(vehicle, "ghost")
		end
	end
	return true
end

-- คืนของในฉากเฉพาะผีตัวเดียว (ผีที่สวดเรียกมาเอง หมดเวลาแล้ว)
function AnomalyManager.Reset(key: string)
	local a = AnomalyManager.Anomalies[key]
	if a and a.reset then
		a.reset()
	end
end

-- คืนของในฉากทุกอย่างให้ปกติ (เรียกตอนรถขี่ออกไป / ตอนเริ่มเกม)
function AnomalyManager.ResetAnomalies()
	for _, a in pairs(AnomalyManager.Anomalies) do
		if a.reset then
			a.reset()
		end
	end
end

-- ---------------------------------------------------------------- บรรยากาศทุ่ง: ระบบเสียงธรรมชาติสุ่มรอบแมพ (Field Recordings จาก ProSoundEffects)
-- เสียงเล่นฝั่ง Server (ทุกคนได้ยินเหมือนกัน เป็นเสียง 3D จากจุดนั้นจริงๆ)
local AMBIENT = {
	-- 1. เสียงหมาหอนแว่วมาจากหลังเขา (ไฟล์ที่เจ้าของเกมอัปโหลด) เล่นจากต้นคลิปจนจบ ความเร็วเดิม
	--    ดังจากหลังแนวเขารอบทุ่ง (HILL_SPOTS) ได้ยินไกลกว่าเสียงอื่น (minDist/maxDist) ตัดเสียงแหลมให้อู้อี้เหมือนลอดเขามา
	--    (ก่อนหน้า: 748228812 หอนยาวรำคาญ -> ProSoundEffects coyote 9113956884 / 9113952977)
	--    (weight 3 -> 1 ผู้ใช้ 2026-11-08: หมาหอนเป็นลางก่อนผีใหญ่มา AnomalyManager.Omen สุ่มเองบ่อยไปลางจะไม่มีความหมาย)
	{ name = "DogHowl", id = "rbxassetid://93714483057730", weight = 1, volume = 0.42, hill = true, minDist = 90, maxDist = 480, highGain = -14, speed = 1, fromStart = true },
	-- (เอาเสียงหลอนแนวธี่หยด EerieFx 116827997071173 ออกแล้ว ผู้ใช้สั่ง 2026-11-03)
	-- 2. ลมหนาวพัดวูบผ่านยอดไม้/ใบกล้วยเสียดสีกัน (Leaves Rustle Wind Blowing Through Trees 1 & 2)
	{ name = "WindLeaves1", id = "rbxassetid://9116258071", weight = 3, volume = 0.65, near = true, segment = 5.5, fade = true },
	{ name = "WindLeaves2", id = "rbxassetid://9116258282", weight = 2, volume = 0.60, near = true, segment = 5.0, fade = true },
	-- 3. ลมทุ่งพัดกรรโชกเอื่อยๆ (Ambient Wind)
	{ name = "WindGust", id = "rbxassetid://5799870105", weight = 2, volume = 0.55, segment = 6.0, fade = true },
	-- 4. เสียงกบ/เขียดร้องแว่วจากคันนาไกลๆ (Jungle Frogs)
	{ name = "NightFrogs", id = "rbxassetid://9112807844", weight = 2, volume = 0.45, segment = 5.0, fade = true },
	-- 5. เสียงกิ่งไม้ใหญ่แถวต้นไทร/หลังร้านลั่นตามแรงลม (Wood Creaking)
	{ name = "TreeBranchCreak", id = "rbxassetid://9125407169", weight = 2, volume = 0.50, near = true },
	-- 6. เสียงโครงไม้และแผ่นสังกะสีเพิงร้านขยับเบาๆ ตอนลมตี (Wood & Metal Creaking)
	{ name = "ShackTinWoodCreak", id = "rbxassetid://9126282474", weight = 2, volume = 0.42, near = true, segment = 3.2, fade = true },
	-- 7. เสียงนกกลางคืนกระพือปีกบินผ่านยอดไม้ไปเงียบๆ (Bird Wings Flap Flutter)
	{ name = "NightBirdWings", id = "rbxassetid://9114787449", weight = 1, volume = 0.48, near = true, segment = 2.5, fade = true },
}
local THUNDER_ID = "rbxassetid://9120016037"
local AMBIENT_SCALE = 0.65 -- ความดังรวมของเสียงสุ่มรอบทุ่ง
local FAR_SPOTS = {
	Vector3.new(-90, 4, 70),
	Vector3.new(80, 4, -70),
	Vector3.new(60, 4, 90),
	Vector3.new(-80, 4, -60),
	Vector3.new(30, 4, -90), -- กลางทุ่งหลังหุ่นไล่กา
	Vector3.new(-40, 4, 40), -- แถวต้นไทร
}
-- หลังแนวเขา: เขารอบทุ่งสูง ~25 studs ที่ระยะ 160-200 จากร้าน (ทิศตามถนน ตะวันออก/ตก เป็นที่ราบ ไม่ใช้)
local HILL_SPOTS = {
	Vector3.new(0, 4, 260),
	Vector3.new(130, 4, 225),
	Vector3.new(225, 4, 130),
	Vector3.new(225, 4, -130),
	Vector3.new(130, 4, -225),
	Vector3.new(0, 4, -260),
	Vector3.new(-130, 4, -225),
	Vector3.new(-225, 4, -130),
	Vector3.new(-225, 4, 130),
	Vector3.new(-130, 4, 225),
}
local NEAR_SPOTS = {
	Vector3.new(14, 4, 20), -- หลังร้าน
	Vector3.new(-14, 4, 18),
	Vector3.new(20, 4, -2), -- ข้างร้าน
	Vector3.new(-20, 4, 4),
}

local ambienceStarted = false
function AnomalyManager.StartAmbience()
	if ambienceStarted then
		return
	end
	ambienceStarted = true
	local emitter = Instance.new("Part")
	emitter.Name = "AmbienceEmitter"
	emitter.Anchored = true
	emitter.CanCollide = false
	emitter.CanQuery = false
	emitter.CanTouch = false
	emitter.Transparency = 1
	emitter.Size = Vector3.new(1, 1, 1)
	emitter.Parent = Workspace
	local sounds: { [string]: Sound } = {}
	for _, a in ipairs(AMBIENT) do
		local snd = Instance.new("Sound")
		snd.Name = a.name
		snd.SoundId = a.id
		snd.Volume = a.volume * AMBIENT_SCALE
		snd.PlaybackSpeed = 1.0
		snd.RollOffMode = Enum.RollOffMode.Linear
		snd.RollOffMinDistance = a.minDist or (if a.near then 12 else 65)
		snd.RollOffMaxDistance = a.maxDist or (if a.near then 80 else 300)
		local warmEq = Instance.new("EqualizerSoundEffect")
		warmEq.Name = "WarmAmbientEQ"
		warmEq.LowGain = 1
		warmEq.MidGain = 0
		warmEq.HighGain = a.highGain or -8 -- ตัดย่านแหลมเบาๆ ไม่ให้เสียงยืดหรืออู้อี้
		warmEq.Parent = snd
		snd.Parent = emitter
		sounds[a.name] = snd
	end
	-- (ตัดฟ้าร้องและระบบฝนตกออกแล้ว 2026-11-16)
	local function pickAmbient()
		local isWanPhra = ReplicatedStorage:GetAttribute("NightMode") == "nightmare"
		local total = 0
		for _, a in ipairs(AMBIENT) do
			local w = if isWanPhra and a.name == "DogHowl" then a.weight * 2 else a.weight
			total += w
		end
		local r = math.random() * total
		for _, a in ipairs(AMBIENT) do
			local w = if isWanPhra and a.name == "DogHowl" then a.weight * 2 else a.weight
			r -= w
			if r <= 0 then
				return a
			end
		end
		return AMBIENT[1]
	end

	-- เล่นเสียงหนึ่งจากจุดสุ่ม: segment = เล่นไม่เกินกี่วินาที (สุ่มช่วงกลางคลิป เว้นแต่ fromStart), fade = ค่อยๆ เข้า/ออก
	local function playAmbient(a)
		local snd = sounds[a.name]
		local list = if a.hill then HILL_SPOTS elseif a.near then NEAR_SPOTS else FAR_SPOTS
		emitter.Position = list[math.random(#list)]
		local targetVol = a.volume * AMBIENT_SCALE
		snd.PlaybackSpeed = (a.speed or 0.99) - 0.05 + math.random() * 0.10
		if a.segment and not a.fromStart and snd.TimeLength > a.segment + 1 then
			snd.TimePosition = math.random() * (snd.TimeLength - a.segment)
		else
			snd.TimePosition = 0
		end
		if a.fade then
			snd.Volume = 0
			snd:Play()
			TweenService:Create(snd, TweenInfo.new(0.9, Enum.EasingStyle.Sine), { Volume = targetVol }):Play()
		else
			snd.Volume = targetVol
			snd:Play()
		end
		if a.segment then
			local seg = a.segment
			if a.fade and seg > 1.5 then
				task.delay(seg - 1.2, function()
					TweenService:Create(snd, TweenInfo.new(1.1, Enum.EasingStyle.Sine), { Volume = 0 }):Play()
				end)
			end
			task.delay(seg, function()
				snd:Stop()
			end)
		end
	end

	-- ลางก่อนผีใหญ่มา (CoreLoop.Big.run): หมาหอนแว่วจากหลังเขา (เสียงเดียวกับที่สุ่ม แต่ตั้งใจเล่นตรงจังหวะ)
	AnomalyManager.Omen = function()
		playAmbient(AMBIENT[1])
	end

	task.spawn(function()
		-- ตอนเริ่มเกม: หน่วง 25 วินาทีแล้วเปิดด้วยเสียงหมาหอนแว่วจากหลังเขา
		-- (คัทซีนเปิด/จบคืน: เงียบ ไม่สุ่มเสียง — ReplicatedStorage.CutsceneRunning จาก Cutscene.luau)
		local function inCutscene(): boolean
			return game:GetService("ReplicatedStorage"):GetAttribute("CutsceneRunning") == true
		end
		game:GetService("ReplicatedStorage"):GetAttributeChangedSignal("CutsceneRunning"):Connect(function()
			if inCutscene() then
				for _, s in pairs(sounds) do
					s:Stop()
				end
			end
		end)
		task.delay(25, function()
			if not inCutscene() then
				playAmbient(AMBIENT[1])
			end
		end)
		-- สุ่มเสียงธรรมชาติรอบทุ่งทุกๆ 45 วินาที
		while true do
			task.wait(45)
			if not inCutscene() then
				playAmbient(pickAmbient())
			end
		end
	end)
	-- สุ่มหมุนเปลี่ยนคลื่นวิทยุลูกทุ่งเหงาๆ อัตโนมัติทุกๆ 70 - 130 วินาที (เฉพาะตอนที่ผู้เล่นเปิดวิทยุไว้ และไม่ได้เป็นเสียงสวดศพ)
	task.spawn(function()
		while true do
			task.wait(math.random(70, 130))
			if radioUserOn and not radioOmenOn and radioChant and not radioChant.IsPlaying then
				tuneLukThungStation()
			end
		end
	end)
end

function AnomalyManager.Init()
	AnomalyManager.ResetAnomalies()
	hideAllScenery()
	radioNormal()
	AnomalyManager.StartAmbience()
end

return AnomalyManager
