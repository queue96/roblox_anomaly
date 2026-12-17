--!strict
-- SamingPoster.server.luau — แปะประกาศเสือสมิง (ประกาศอำเภอ) เอียงนิดๆ บนผนังสังกะสีด้านซ้ายของป้ายกฎการเฝ้าร้าน
--   ** ตั้งแต่ 2026-12-17 แปะประกาศแจ้งเตือนภัยแม่นาค (mae_nak_2) แทนใบเสือ ** (ชื่อไฟล์คงเดิม)
--   ตกแต่งอย่างเดียว ไม่มี ProximityPrompt (กด E อ่านไม่ได้ตามที่ผู้ใช้สั่ง 2026-12-11)
--   สร้างตอนรันใน ShackStructure ไม่แก้ไฟล์ place
local Workspace = game:GetService("Workspace")

local WIDTH, HEIGHT = 2.7, 3.6 -- สัดส่วน 3:4 เล็กกว่าป้ายกฎ (3.1 x 4.3) นิดหน่อย
type PosterSpec = { name: string, image: string, y: number, z: number, tilt: number }
local POSTERS: { PosterSpec } = {
	-- ประกาศแจ้งเตือนภัยแม่นาค (mae_nak_2) แทนที่ใบเสือสมิง (ผู้ใช้ 2026-12-17 "ของเสือเอาออก เอาแม่นาคมาใส่แทน")
	--   ด้านซ้ายของ ShopRules (z=18, y=6.5) บนแผ่นสังกะสีสนิม · tilt = แปะเอียงนิดๆ เหมือนรีบแปะไว้บนสังกะสี
	{ name = "MaeNakNoticePoster", image = "rbxassetid://99869100199959", y = 6.75, z = 14.25, tilt = -6 },
	-- ใบเสือเดิม (ประกาศอำเภอ notice2 รูปเสือใหญ่): ใส่คืนได้ด้วยบรรทัดนี้
	-- { name = "SamingNoticePoster", image = "rbxassetid://98637418041090", y = 6.75, z = 14.25, tilt = -6 },
}

local env = Workspace:WaitForChild("MapEnvironment", 30)
local shack = env and env:WaitForChild("ShackStructure", 30)
if not shack then
	return
end
local imported = shack:FindFirstChild("ImportedShack")

local function place(spec: PosterSpec)
	-- ยิง ray หาผิวด้านในของแผ่นสังกะสี (ลอนสังกะสีนูนเว้าไม่เท่ากัน) เอาจุดที่ยื่นเข้ามาร้านมากสุดเพื่อไม่ให้กระดาษจมลอน
	local wallX = 16.12
	if imported then
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { imported }
		local minX = math.huge
		for _, dy in ipairs({ -1.3, 0, 1.3 }) do
			for _, dz in ipairs({ -1.0, 0, 1.0 }) do
				local hit = Workspace:Raycast(Vector3.new(13.5, spec.y + dy, spec.z + dz), Vector3.new(4.0, 0, 0), params)
				if hit and hit.Position.X < minX then
					minX = hit.Position.X
				end
			end
		end
		if minX < math.huge then
			wallX = minX - 0.04
		end
	end

	local old = shack:FindFirstChild(spec.name)
	if old then
		old:Destroy()
	end

	local model = Instance.new("Model")
	model.Name = spec.name

	local at = Vector3.new(wallX, spec.y, spec.z)
	-- -Z ของ CFrame นี้ชี้เข้าร้าน (-X) = หน้า Front ของแผ่นกระดาษ
	local paperCF = CFrame.lookAt(at, at + Vector3.new(-1, 0, 0)) * CFrame.Angles(0, 0, math.rad(spec.tilt))

	local paper = Instance.new("Part")
	paper.Name = "NoticePaper"
	paper.Size = Vector3.new(WIDTH, HEIGHT, 0.02)
	paper.CFrame = paperCF
	paper.Color = Color3.fromRGB(202, 186, 148)
	paper.Material = Enum.Material.SmoothPlastic
	paper.Anchored = true
	paper.CanCollide = false
	paper.CanQuery = false
	paper.CanTouch = false
	paper.CastShadow = false
	paper.Parent = model

	local gui = Instance.new("SurfaceGui")
	gui.Name = "NoticeGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 120
	gui.LightInfluence = 1 -- มืดตามไฟร้านและสว่างเมื่อส่องไฟฉายเหมือนป้ายกฎข้างๆ
	gui.Brightness = 1
	gui.AutoLocalize = false
	gui.Parent = paper

	local img = Instance.new("ImageLabel")
	img.Name = "Poster"
	img.Size = UDim2.fromScale(1, 1)
	img.BackgroundTransparency = 1
	img.ScaleType = Enum.ScaleType.Stretch
	img.Image = spec.image
	img.ImageColor3 = Color3.fromRGB(224, 212, 184)
	img.Parent = gui

	-- เทปกาวเก่าแปะเฉียง 2 มุมบน (ให้ดูแปะติดผนังสังกะสีจริง)
	for _, t in ipairs({
		{ x = -WIDTH * 0.42, y = HEIGHT * 0.45, rot = 36 },
		{ x = WIDTH * 0.42, y = HEIGHT * 0.46, rot = -32 },
	}) do
		local tape = Instance.new("Part")
		tape.Name = "MaskingTape"
		tape.Size = Vector3.new(0.62, 0.16, 0.015)
		tape.CFrame = paperCF * CFrame.new(t.x, t.y, -0.016) * CFrame.Angles(0, 0, math.rad(t.rot))
		tape.Color = Color3.fromRGB(178, 164, 126)
		tape.Material = Enum.Material.Fabric
		tape.Transparency = 0.15
		tape.Anchored = true
		tape.CanCollide = false
		tape.CanQuery = false
		tape.CanTouch = false
		tape.CastShadow = false
		tape.Parent = model
	end

	model.Parent = shack
end

for _, spec in ipairs(POSTERS) do
	place(spec)
end
