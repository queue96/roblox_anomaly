--!strict
-- PlayerVillager.server.luau
-- ตัวผู้เล่น = ชาวบ้านแบบใหม่ (แม่แบบเดียวกับลูกค้า ServerStorage.HumanTemplates.human_base) ชุดม่อฮ่อม + ทรงผมสุ่มทุกครั้งที่เกิด
--   สร้าง StarterPlayer.StarterCharacter จากแม่แบบตอนเซิร์ฟเวอร์เริ่ม (ไม่ต้องเก็บไว้ในไฟล์ place)
--     - HumanoidRootPart ใหม่ระดับสะโพก (ชิ้นเดิม "RootPart" ที่เท้ายังเป็นแม่ของกระดูกทั้งหมด: ท่าที่ publish อ้างชื่อนี้)
--     - ทุกชิ้นปลด Anchored เชื่อม (WeldConstraint) กับ HumanoidRootPart, ไม่ชน ไม่มีมวล
--     - Humanoid + Animator (ท่าเล่นจาก client: client/VillagerAnimate ใน StarterCharacterScripts)
--     - ชิ้นล่องหน "Head" ที่หัว (โค้ดเดิมหาเสียง/ตำแหน่งจาก Character.Head)
--   ตอนเกิด: ชุดม่อฮ่อมทุกคน ผมสุ่ม ผ้าคาดเอวสีไม่ซ้ำกัน (HumanNPC.Dress ลบชุด/ผม/ผิวที่ไม่ได้ใช้)
-- ถ้าไม่มีแม่แบบ: ใช้ avatar ของ Roblox ตามเดิม
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local HumanNPC = require(script.Parent:WaitForChild("HumanNPC"))
local CollisionGroups = require(script.Parent:WaitForChild("CollisionGroups"))

local HIP = 3.08 -- สะโพก (กระดูก hips) สูงจากพื้นเท่านี้ (studs) ในแม่แบบ
-- หนา (แกน Z) 2 studs: กล้องมุมบุคคลที่หนึ่งอยู่หน้าหัวราว 0.6 จากกลางตัว ต้องอยู่ข้างในกล่องชนเสมอ
-- (เดิม 1: เดินชนกำแพง/รถแล้วกล้องทะลุเข้าไปเห็นข้างใน)
local HRP_SIZE = Vector3.new(2, 2, 2)

local function bone(m: Instance, name: string): Bone?
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("Bone") and d.Name == name then
			return d
		end
	end
	return nil
end

local function buildStarterCharacter(): Model?
	local templates = ServerStorage:FindFirstChild("HumanTemplates")
	local tpl = templates and (templates:FindFirstChild("villager_male") or templates:FindFirstChild("human_base")) :: Model?
	if not tpl then
		return nil
	end
	local raw = tpl:Clone()
	local c = Instance.new("Model")
	c.Name = "StarterCharacter"
	for _, ch in ipairs(raw:GetChildren()) do
		ch.Parent = c
	end
	raw:Destroy()
	local rp = c:FindFirstChild("RootPart") :: BasePart?
	if rp then
		rp.Size = Vector3.new(2, 2, 1)
		c.PrimaryPart = rp
	end
	c:PivotTo(CFrame.new(0, 0, 0))
	local ac = c:FindFirstChildOfClass("AnimationController")
	if ac then
		ac:Destroy() -- Humanoid.Animator ขับกระดูกแทน
	end
	local feet = (c:FindFirstChild("RootPart") :: BasePart).CFrame
	local hrp = Instance.new("Part")
	hrp.Name = "HumanoidRootPart"
	hrp.Size = HRP_SIZE
	hrp.Transparency = 1
	hrp.CanCollide = true
	hrp.CanTouch = true
	hrp.CanQuery = true
	hrp.CFrame = feet * CFrame.new(0, HIP, 0)
	hrp.Parent = c
	for _, d in ipairs(c:GetDescendants()) do
		if d:IsA("BasePart") and d ~= hrp then
			d.Anchored = false
			d.CanCollide = false
			d.CanTouch = false
			d.Massless = true
			local w = Instance.new("WeldConstraint")
			w.Part0 = hrp
			w.Part1 = d
			w.Parent = hrp
		end
	end
	hrp.Anchored = false
	-- ชิ้นล่องหนที่หัว
	local hb = bone(c, "head")
	local head = Instance.new("Part")
	head.Name = "Head"
	head.Size = Vector3.new(1, 1.1, 1)
	head.Transparency = 1
	head.CanCollide = false
	head.CanTouch = false
	head.CanQuery = false
	head.Massless = true
	head.CFrame = CFrame.new((if hb then hb.WorldPosition else feet.Position + Vector3.new(0, 5.5, 0)) + Vector3.new(0, 0.4, 0))
	head.Parent = c
	local hw = Instance.new("WeldConstraint")
	hw.Part0 = hrp
	hw.Part1 = head
	hw.Parent = hrp
	c.PrimaryPart = hrp
	local hum = Instance.new("Humanoid")
	-- สะโพกสูง HIP จากพื้น: ก้นของ HumanoidRootPart อยู่สูงจากพื้น HIP - ครึ่งความสูงของมัน
	-- วัดในเกม 2026-11-06 (เดินเองบนดินและบนพื้นไม้ ไม่ถูกคัทซีนยึดตัว): ค่าเดิม (+0.36) เท้าลอย 0.54 ทุกพื้น
	-- -> ลบชดเชยให้นิ้วเท้าแตะพื้นพอดี
	hum.HipHeight = HIP - HRP_SIZE.Y / 2 - 0.16
	hum.RequiresNeck = false
	hum.BreakJointsOnDeath = false
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.Parent = c
	Instance.new("Animator").Parent = hum
	return c
end

-- มุมมองของผู้เล่น (character/Animate ส่งมา ~10 ครั้ง/วินาที) -> attribute "HeadYaw"/"HeadPitch" ของตัวละคร ให้คนอื่นเห็น
-- (client/HeadTurnOthers หมุนคอ หัว ลำตัว แขนไฟฉายตามค่านี้)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local remotes = ReplicatedStorage:FindFirstChild("Remotes") or Instance.new("Folder")
remotes.Name = "Remotes"
remotes.Parent = ReplicatedStorage
local headRemote: RemoteEvent = (remotes:FindFirstChild("HeadTurn") or Instance.new("RemoteEvent")) :: any
headRemote.Name = "HeadTurn"
headRemote.Parent = remotes
local HEAD_LIMIT = math.rad(45)
local function angle(v: any, lo: number, hi: number): number?
	if type(v) ~= "number" or v ~= v then
		return nil
	end
	return math.floor(math.clamp(v, lo, hi) * 100 + 0.5) / 100
end
headRemote.OnServerEvent:Connect(function(p: Player, yaw: any, pitch: any)
	local char = p.Character
	local y = angle(yaw, -HEAD_LIMIT, HEAD_LIMIT)
	if not (char and y) then
		return
	end
	char:SetAttribute("HeadYaw", y)
	char:SetAttribute("HeadPitch", angle(pitch, math.rad(-65), math.rad(70)) or 0)
end)

local starter: Model? = nil

-- แจก 6 ลุคชาวบ้านที่มี texture เสื้อคนละสีใน HumanNPC อยู่แล้วให้ไม่ซ้ำกันตามลำดับคนในห้อง (ไม่ต้องมีระบบสกิน/DataStore)
--   ทุกชุดเป็นกางเกง (ไม่ใช่ผ้าถุง/โสร่ง) เดินด้วยแอนิเมชันปกติ · ตัวเสื้อไม่ย้อมสี BodyUpper ตรงๆ (กันสีผิวแขนเพี้ยน)
--   tagColor = สีจุดประจำตัวบนป้ายชื่อระยะใกล้ (client/PlayerNameplates)
local SASH_PARTS = { "Sash_pakama", "Cloth_mohom_sash", "Cloth_mohom_sash_tails" }
type PlayerLook = {
	outfit: string,
	hair: string,
	sash: Color3?,
	tagColor: Color3,
}
local PLAYER_LOOKS: { PlayerLook } = {
	{ outfit = "mohom", hair = "side_part", sash = Color3.fromRGB(255, 255, 255), tagColor = Color3.fromRGB(255, 165, 185) }, -- 1: ม่อฮ่อมกรมท่า + ผ้าขาวม้าชมพู
	{ outfit = "wan_baggy", hair = "student", tagColor = Color3.fromRGB(255, 205, 95) }, -- 2: เสื้อวัยรุ่นกางเกงขากว้าง (ไม่ใส่งอบ กันชนผีขี่คอ)
	{ outfit = "red_shirt", hair = "rong_song_sung", tagColor = Color3.fromRGB(255, 115, 105) }, -- 3: เสื้อแดงกางเกงขากว้าง
	{ outfit = "white_shirt", hair = "side_part", tagColor = Color3.fromRGB(130, 225, 155) }, -- 4: เสื้อขาวครีมกางเกงขากว้าง
	{ outfit = "wan_denim", hair = "student", tagColor = Color3.fromRGB(125, 195, 255) }, -- 5: เสื้อวัยรุ่นกางเกงยีนส์
	{ outfit = "wan_flannel", hair = "rong_song_sung", tagColor = Color3.fromRGB(215, 155, 255) }, -- 6: เสื้อแดงกางเกงยีนส์
	{ outfit = "mohom", hair = "student", sash = Color3.fromRGB(120, 200, 255), tagColor = Color3.fromRGB(115, 235, 235) }, -- สำรอง 7: ม่อฮ่อม + ผ้าขาวม้าฟ้า
	{ outfit = "white_shirt", hair = "rong_song_sung", tagColor = Color3.fromRGB(210, 210, 210) }, -- สำรอง 8
}
local slotOf: { [Player]: number } = {}

local function slotIndex(p: Player): number
	if slotOf[p] then
		return slotOf[p]
	end
	local used: { [number]: boolean } = {}
	for _, i in pairs(slotOf) do
		used[i] = true
	end
	local pick = math.random(#PLAYER_LOOKS)
	for i = 1, #PLAYER_LOOKS do
		if not used[i] then
			pick = i
			break
		end
	end
	slotOf[p] = pick
	local look = PLAYER_LOOKS[pick]
	p:SetAttribute("PlayerSlot", pick)
	p:SetAttribute("PlayerColor", look.tagColor)
	p:SetAttribute("PlayerOutfit", look.outfit)
	p:SetAttribute("PlayerHair", look.hair)
	p:SetAttribute("PlayerSashColor", look.sash)
	return pick
end

local function dress(char: Model, p: Player)
	if not char:FindFirstChild("RootPart") or char:GetAttribute("Human") then
		return
	end
	local look = PLAYER_LOOKS[slotIndex(p)]
	HumanNPC.Dress(char, { outfit = look.outfit, hair = look.hair, noHelmet = true, noHat = true })
	char:SetAttribute("PlayerColor", look.tagColor)
	if look.sash then
		for _, n in ipairs(SASH_PARTS) do
			local part = char:FindFirstChild(n)
			local sa = part and part:FindFirstChildOfClass("SurfaceAppearance")
			if sa then
				(sa :: any).Color = look.sash
			end
		end
	end
end

local function onPlayer(p: Player)
	slotIndex(p)
	local function onCharacter(char: Model)
		CollisionGroups.Set(char, CollisionGroups.PLAYERS) -- เดินทะลุลูกค้า/รถลูกค้าได้ (กลุ่ม NPC)
		if char.Name ~= "StarterCharacter" and char:FindFirstChild("RootPart") then
			dress(char, p)
		end
	end
	p.CharacterAdded:Connect(onCharacter)
	if p.Character then
		onCharacter(p.Character)
	end
end
Players.PlayerRemoving:Connect(function(p)
	slotOf[p] = nil -- คืนลุค/สีให้คนที่เข้ามาใหม่
end)

local ok, err = pcall(function()
	starter = buildStarterCharacter()
end)
if not ok then
	warn("[PlayerVillager] สร้างตัวผู้เล่นไม่ได้:", err)
end
if starter then
	local old = StarterPlayer:FindFirstChild("StarterCharacter")
	if old then
		old:Destroy()
	end
	starter.Parent = StarterPlayer
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in ipairs(Players:GetPlayers()) do
		onPlayer(p)
		-- เกิดไปแล้วด้วย avatar เดิม (สคริปต์นี้เริ่มช้ากว่า): เกิดใหม่เป็นชาวบ้าน
		if p.Character and not p.Character:FindFirstChild("RootPart") then
			task.spawn(function()
				p:LoadCharacter()
			end)
		end
	end
end
