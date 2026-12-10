--!strict
-- KrasueWisp.client.luau — ลำแสงกระสือส่องลอดช่องเพิงตอนกระสือบินวน
--   (เดิมมีลูกไฟลางลอยกลางนาก่อนกระสือมา: ผู้ใช้ 2026-11-30 สั่งเอาออก "น่าเกลียด ลอยมาถึงถนน"
--    ลบแล้ว ไม่ต้องทำกลับ · server ยังตั้ง Remotes BigNext / BigDueAt อยู่ ไม่มีใครอ่านแล้ว)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local LightQuality = require(Shared:WaitForChild("LightQuality")) :: any
local WallSlits = require(Shared:WaitForChild("WallSlits")) :: any

local SHOP = Vector3.new(0, 0, 17.5) -- กลางเพิง (BigEvents วัด 2026-11-21)

-- ================================================================ ลำแสงกระสือส่องเข้าร้าน (ผู้ใช้ 2026-11-28 "ทำให้ชัดขึ้น")
-- ตอนกระสือบินวน (Remotes BigEvent == "Krasue"): SpotLight มีเงาที่ตัวกระสือ เล็งเข้ากลางเพิงทุกเฟรม (ฝั่งเครื่องนี้ ลื่นไม่กระตุก)
--   ผนังสังกะสีบังแสง ลอดได้แค่ตามช่อง/รอยต่อ = เส้นแสงคมๆ บนพื้น/ผนังในร้าน ไล่วนตามที่กระสือบินรอบ
local BEAM_AT = Vector3.new(SHOP.X, 3.5, SHOP.Z)
-- แถบกราฟิก 1-5 ไม่มีเงาผนัง (shared/LightQuality · Automatic ได้ลำแสงเต็ม): ลำแสงทะลุเข้ามาทั้งห้อง -> เหลือแสงส้มจางๆ วนตามตัวกระสือ
--   + วาดเส้นแสงลอดร่องเองแทนเงา (shared/WallSlits)
--   ไฟรอบตัวกระสือจาก server (BigEvents glow: PointLight มีเงา ระยะ 26) หดระยะบนเครื่องนี้ไม่ให้ถึงในร้าน
local FLAT_BEAM = 0.02 -- เท่าของความสว่างปกติ
local FLAT_GLOW_RANGE = 10
local slits = WallSlits.new("KrasueSlits", Color3.fromRGB(255, 92, 26), 1.5)
local shadows = LightQuality.MaybeShadows()
LightQuality.Changed(function()
	shadows = LightQuality.MaybeShadows()
end)
local function fitGlow(root: BasePart)
	for _, l in ipairs(root:GetChildren()) do
		if l:IsA("PointLight") and l.Shadows then
			local full = l:GetAttribute("FullRange") :: number?
			if not full then
				full = l.Range
				l:SetAttribute("FullRange", full)
			end
			local want = if shadows then full :: number else math.min(full :: number, FLAT_GLOW_RANGE)
			if l.Range ~= want then
				l.Range = want
			end
		end
	end
end
local beamAtt: Attachment? = nil
local beam: SpotLight? = nil
local function beamRoot(): BasePart?
	local ap = Workspace:FindFirstChild("AnomalyProps")
	local g = ap and ap:FindFirstChild("BigEvent_Krasue")
	local r = g and g:FindFirstChild("RootPart", true)
	return if r and r:IsA("BasePart") then r else nil
end
RunService.RenderStepped:Connect(function()
	local root = if remotes:GetAttribute("BigEvent") == "Krasue" then beamRoot() else nil
	if not root then
		if beamAtt then
			beamAtt:Destroy()
			beamAtt, beam = nil, nil
			slits:Clear()
		end
		return
	end
	if not beamAtt or beamAtt.Parent ~= root then
		if beamAtt then
			beamAtt:Destroy()
		end
		local a = Instance.new("Attachment")
		a.Name = "KrasueBeam"
		local s = Instance.new("SpotLight")
		s.Color = Color3.fromRGB(255, 120, 50)
		s.Shadows = true
		s.Range = 45
		s.Angle = 75
		s.Brightness = 0
		s.Face = Enum.NormalId.Front
		s.Parent = a
		a.Parent = root
		beamAtt, beam = a, s
	end
	fitGlow(root)
	local att = beamAtt :: Attachment
	att.WorldCFrame = CFrame.lookAt(root.Position, BEAM_AT)
	-- ใกล้ร้านยิ่งสว่าง (ตอนบินเข้า/ออกไกลๆ ไม่ส่องทั้งทุ่ง) + ไหววูบๆ เหมือนเปลวไฟ
	local d = (Vector3.new(root.Position.X, 0, root.Position.Z) - Vector3.new(SHOP.X, 0, SHOP.Z)).Magnitude
	local near = math.clamp(1 - (d - 25) / 30, 0, 1)
	local tn = Workspace:GetServerTimeNow() % 3600
	local power = near * (9 + math.noise(tn * 5, 9.1) * 3)
	if beam then
		beam.Brightness = power * (if shadows then 1 else FLAT_BEAM)
	end
	if shadows then
		slits:Clear()
	else
		slits:Update(root.Position, power / 9)
	end
end)
