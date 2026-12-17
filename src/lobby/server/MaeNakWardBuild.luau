--!strict
-- MaeNakWardBuild.luau (Lobby, ModuleScript) — ธีมอัปเดตแม่นาค: วัดลงอาคมล้อมลาน (ผู้ใช้ 2026-12-14: ชั้น 1 + 2)
--   เรื่อง: เมื่อคืนแม่นาคมาถึงวัด ชาวบ้านกับหลวงพ่อลงอาคมล้อมลานทั้งลาน แนวสายสิญจน์กันไว้ได้
--     ยกเว้นช่วงเดียวฝั่งซ้าย (หันหาศาลางานศพ) ที่ราชวัติล้ม เสาโดนกระชากออกไป สายสิญจน์ขาด และมีของซ่อมวางค้างไว้
--   ชั้น 1 (เห็นทันที): ตาข่ายสายสิญจน์เหนือลาน (โยงจากพระประธานในโบสถ์ แผ่ไปเสาไม้ไผ่รอบลาน) + ผ้ายันต์/ธงผ้าแขวน
--     + รั้วราชวัติไม้ไผ่ตามแนวเขต + ฉัตรขาว/ต้นกล้วย/ต้นอ้อยที่มุมและประตู + เทียนเรียงตามแนวรั้ว
--   ชั้น 2 (จุดเล่าเรื่อง): ราชวัติล้มออกนอกเขต · เสาสายสิญจน์ล้มนอนนอกรั้ว เส้นจากกลางตาข่ายโดนดึงตึงลงไปถึงพื้น
--     · ปลายสายสิญจน์ขาดห้อย · ร่องเล็บยาวลากมาจากนอกวัดหยุดตรงแนวเขตพอดี · มะนาวกลิ้ง · ของซ่อมค้าง (ม้วนด้าย บาตรน้ำมนต์ เทียน)
--   เรียกจาก MaeNakWard.server.luau (ENABLED อยู่ที่นั่น) · ทดสอบใน Edit ได้: require(สำเนาโมดูล).Build(workspace) แล้วลบโฟลเดอร์ทิ้ง
--   ไฟล์ place ไม่ถูกแก้ · ไม่แตะ Lighting · ไม่ขยับของศักดิ์สิทธิ์ (โยงด้ายจากหน้าพระประธานเท่านั้น)
--   ไม่ขวาง: วงสร้างห้อง (x ±32..53) แผงขาย (14,78) ทางเดินกลาง (x ±5) จุดเกิด (14,32.5) ป้ายอันดับ รถเข็น
--   ไม่มีตัวแม่นาค (LobbyServer ลบผีใน Lobby) ไม่มีเลือด/ศพ · ไม่มีรูปอัปโหลด: ลายยันต์วาดด้วย Frame (ลายเรขาคณิตคิดเอง ไม่มีตัวอักษร)
local Workspace = game:GetService("Workspace")

local M = {}

-- ---------------------------------------------------------------- ผังลาน (วัดจาก TempleLobby 2026-12-14)
-- เขตเดินได้: กำแพงล่องหน x ±63, z -20..89 · ช่องประตูหน้า x ±21 (z 89) · ช่องไปโบสถ์ x ±26 (z -20)
local RX = 60.8 -- แนวรั้วด้านข้าง
local ZF = 87.6 -- แนวรั้วด้านหน้า (หลังป้ายอันดับ z 85-87)
local ZB = -18.2 -- แนวรั้วด้านหลัง (ฝั่งโบสถ์)
local GATE_X = 22.5 -- ขอบช่องประตูหน้า
local BACK_X = 27 -- ขอบช่องทางไปโบสถ์
local ALTAR = Vector3.new(-13, 0, 38) -- ลานพิธีกลางลาน (วงทรายเสก) ซ้ายทางเดินกลาง จุดเดียวกับกรงเสือเดิม: เห็นจากประตูและจุดเกิด
local ALTAR_R = 6.5 -- รัศมีวงทราย (แขนเอื้อมมาหยุดตรงขอบนี้)
local KNOT = Vector3.new(-13, 21, 38) -- ปมกลางตาข่ายเหนือลานพิธี
local BUDDHA = Vector3.new(0, 6.2, -72.6) -- หน้าพระประธานในโบสถ์ (BuddhaTrio_Ubosot)
local DOOR = Vector3.new(0, 9.5, -40) -- หน้าประตูโบสถ์
-- จุดที่สายขาด: ฝั่งซ้าย ราชวัติช่วง z 11..23 · เสาสายสิญจน์ที่ z 17
local BREACH_Z0, BREACH_Z1 = 5, 29.5 -- (รอบแรก 11..23.5 เล็กไป ผู้ใช้ 2026-12-14 "ยังไม่ชัดเท่าเสือสมิง")
local BREACH_MAST_Z = 17

local FENCE_H = 3.0
local POST_GAP = 6

-- ---------------------------------------------------------------- สี
local THREAD = Color3.fromRGB(244, 240, 226)
local CLOTH = Color3.fromRGB(236, 230, 212)
local SAFFRON = Color3.fromRGB(232, 150, 46)
local INK = Color3.fromRGB(128, 36, 30)
local BAMBOO = Color3.fromRGB(196, 172, 112)
local BAMBOO_DARK = Color3.fromRGB(150, 124, 76)
local GOLD = Color3.fromRGB(212, 170, 70)
local LEAF = Color3.fromRGB(78, 116, 52)
local CANE = Color3.fromRGB(96, 58, 74)
local WAX = Color3.fromRGB(246, 238, 214)
local FLAME = Color3.fromRGB(255, 186, 86)
local FURROW = Color3.fromRGB(26, 20, 16)
local DIRT = Color3.fromRGB(150, 120, 86) -- ดินสดที่โดนคุ้ยขึ้นมา (อ่อนกว่าพื้นรอบนอกที่มืด)
local LIME = Color3.fromRGB(122, 168, 52)
local BRONZE = Color3.fromRGB(92, 70, 44)

local DOWN = Vector3.new(0, -1, 0)

function M.Build(parent: Instance): Folder
	local lobby = Workspace:FindFirstChild("TempleLobby")
	local folder = Instance.new("Folder")
	folder.Name = "MaeNakWard"
	local rng = Random.new(1412) -- สุ่มแบบเดิมทุกเซิร์ฟเวอร์

	-- ------------------------------------------------------------ ตัวช่วย
	local function plain(name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material, transp: number?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = mat
		p.Transparency = transp or 0
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.Parent = folder
		return p
	end
	local function rod(name: string, a: Vector3, b: Vector3, dia: number, color: Color3, mat: Enum.Material, shadow: boolean?): Part
		local d = b - a
		local cf = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0)
		local p = plain(name, Vector3.new(d.Magnitude, dia, dia), cf, color, mat)
		p.Shape = Enum.PartType.Cylinder
		p.CastShadow = shadow == true
		return p
	end
	local function oval(name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material, transp: number?): Part
		local p = plain(name, size, cf, color, mat, transp)
		local m = Instance.new("SpecialMesh")
		m.MeshType = Enum.MeshType.Sphere
		m.Parent = p
		return p
	end
	-- จานแบน (ทรงกระบอกแกนตั้ง)
	local function disc(name: string, center: Vector3, dia: number, thick: number, color: Color3, mat: Enum.Material): Part
		local p = plain(name, Vector3.new(thick, dia, dia), CFrame.new(center) * CFrame.Angles(0, 0, math.rad(90)), color, mat)
		p.Shape = Enum.PartType.Cylinder
		return p
	end

	local groundParams = RaycastParams.new()
	groundParams.FilterType = Enum.RaycastFilterType.Include
	local groundList = {}
	if lobby then
		for _, n in ipairs({ "TemplePlaza", "TemplePath", "TempleGround" }) do
			local g = lobby:FindFirstChild(n)
			if g then
				table.insert(groundList, g)
			end
		end
	end
	groundParams.FilterDescendantsInstances = groundList
	local function groundY(x: number, z: number): number
		local h = Workspace:Raycast(Vector3.new(x, 20, z), Vector3.new(0, -40, 0), groundParams)
		return if h then h.Position.Y else 0.1
	end
	local function onGround(x: number, z: number): Vector3
		return Vector3.new(x, groundY(x, z), z)
	end

	-- ------------------------------------------------------------ สายสิญจน์ (Beam หย่อนลงตามแรงโน้มถ่วง)
	-- Beam โค้งตามจุดคุม 2 จุด: ใส่ใน Model ที่ตั้ง Persistent เพื่อไม่ให้ StreamingEnabled ดูดจุด (0,0,0) หายจนสายสิญจน์ทั้งลานดับ
	local threadModel = Instance.new("Model")
	threadModel.Name = "WardThreadsModel"
	threadModel.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	threadModel.Parent = folder
	local holder = plain("WardThreads", Vector3.new(0.2, 0.2, 0.2), CFrame.identity, THREAD, Enum.Material.SmoothPlastic, 1)
	holder.Parent = threadModel
	local function att(pos: Vector3): Attachment
		local a = Instance.new("Attachment")
		a.CFrame = CFrame.fromMatrix(pos, DOWN, Vector3.xAxis)
		a.Parent = holder
		return a
	end
	local function bez(a: Vector3, b: Vector3, sag: number, t: number): Vector3
		local p1, p2 = a + DOWN * sag, b + DOWN * sag
		local u = 1 - t
		return a * (u * u * u) + p1 * (3 * u * u * t) + p2 * (3 * u * t * t) + b * (t * t * t)
	end
	local function thread(a: Vector3, b: Vector3, sag: number, width: number?): Beam
		local bm = Instance.new("Beam")
		bm.Attachment0 = att(a)
		bm.Attachment1 = att(b)
		bm.CurveSize0 = sag
		bm.CurveSize1 = -sag
		bm.Width0 = width or 0.1
		bm.Width1 = width or 0.1
		bm.FaceCamera = true
		bm.Segments = if math.abs(sag) > 0.05 then 16 else 1
		bm.Color = ColorSequence.new(THREAD)
		-- เรืองน้อยๆ พอเห็นเส้นกลางคืน (รอบแรก 0.35/1.4: ใกล้กล้องเป็นหลอดไฟเรืองหนา ทดสอบ 2026-12-14)
		bm.LightEmission = 0.12
		bm.LightInfluence = 0.45
		bm.Brightness = 1
		bm.Transparency = NumberSequence.new(0.05)
		bm.Parent = holder
		return bm
	end

	-- ------------------------------------------------------------ ผ้ายันต์ (ลายเรขาคณิตคิดเอง ไม่มีตัวอักษร) + ธงผ้า
	local function stroke(f: GuiObject, px: number)
		local s = Instance.new("UIStroke")
		s.Color = INK
		s.Thickness = px
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		s.Parent = f
	end
	local function frame(gui: Instance, x: number, y: number, w: number, h: number, filled: boolean, square: boolean?, round: boolean?, rot: number?): Frame
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(x, y)
		f.Size = UDim2.fromScale(w, h)
		f.BackgroundColor3 = INK
		f.BackgroundTransparency = if filled then 0 else 1
		f.BorderSizePixel = 0
		f.Rotation = rot or 0
		if square then
			local ar = Instance.new("UIAspectRatioConstraint")
			ar.AspectRatio = 1
			ar.Parent = f
		end
		if round then
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(1, 0)
			c.Parent = f
		end
		if not filled then
			stroke(f, 2)
		end
		f.Parent = gui
		return f
	end
	local function yantra(part: BasePart, face: Enum.NormalId, variant: number)
		local g = Instance.new("SurfaceGui")
		g.Face = face
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 48
		g.LightInfluence = 0.55
		g.Parent = part
		frame(g, 0.5, 0.5, 0.84, 0.88, false) -- กรอบ
		if variant == 1 then
			frame(g, 0.5, 0.5, 0.56, 0.56, false, true, false, 45) -- สี่เหลี่ยมขนมเปียกปูน
			frame(g, 0.5, 0.5, 0.3, 0.3, false, true, true) -- วงกลม
			frame(g, 0.5, 0.5, 0.08, 0.08, true, true, true) -- จุดกลาง
		elseif variant == 2 then
			frame(g, 0.5, 0.5, 0.5, 0.5, false, true, true)
			frame(g, 0.5, 0.5, 0.025, 0.7, true) -- เส้นตั้ง
			frame(g, 0.5, 0.5, 0.62, 0.02, true) -- เส้นนอน
			for _, c in ipairs({ { 0.24, 0.2 }, { 0.76, 0.2 }, { 0.24, 0.8 }, { 0.76, 0.8 } }) do
				frame(g, c[1], c[2], 0.07, 0.07, true, true, true)
			end
		else
			frame(g, 0.5, 0.5, 0.6, 0.6, false, true)
			frame(g, 0.5, 0.5, 0.34, 0.34, false, true, false, 45)
			frame(g, 0.5, 0.5, 0.1, 0.1, true, true, true)
			frame(g, 0.5, 0.12, 0.3, 0.02, true)
			frame(g, 0.5, 0.88, 0.3, 0.02, true)
		end
	end
	-- n = ทิศหน้าผ้า (แนวนอน ตั้งฉากกับเส้นด้าย) · top = จุดที่ผูกกับสายสิญจน์ (LobbyWind แกว่งรอบจุดนี้)
	local clothCount = 0
	local function cloth(top: Vector3, along: Vector3, big: number?)
		local s = big or 1
		local flat = Vector3.new(along.X, 0, along.Z)
		local n = if flat.Magnitude > 0.01 then Vector3.new(0, 1, 0):Cross(flat.Unit) else Vector3.zAxis
		local size = Vector3.new(1.0 * s, 1.3 * s, 0.04)
		local c = top - Vector3.new(0, size.Y / 2 + 0.03, 0)
		local p = plain("WardCloth", size, CFrame.lookAt(c, c + n), CLOTH, Enum.Material.Fabric)
		p:SetAttribute("HangAt", top)
		clothCount += 1
		local v = (clothCount % 3) + 1
		yantra(p, Enum.NormalId.Front, v)
		yantra(p, Enum.NormalId.Back, v)
	end
	local function flag(top: Vector3, along: Vector3, color: Color3)
		local flat = Vector3.new(along.X, 0, along.Z)
		local n = if flat.Magnitude > 0.01 then Vector3.new(0, 1, 0):Cross(flat.Unit) else Vector3.zAxis
		local size = Vector3.new(0.5, 0.95, 0.03)
		local c = top - Vector3.new(0, size.Y / 2 + 0.03, 0)
		local p = plain("WardCloth", size, CFrame.lookAt(c, c + n) * CFrame.Angles(0, 0, math.rad((rng:NextNumber() - 0.5) * 8)), color, Enum.Material.Fabric)
		p:SetAttribute("HangAt", top)
	end

	-- ------------------------------------------------------------ เทียนบนจานใบตอง (ทุก LIGHT_EVERY เล่มมีแสงจริง + กะพริบ: tag FlickerLamp)
	local candleCount = 0
	local LIGHT_EVERY = 6
	local function candle(at: Vector3, lit: boolean?)
		disc("WardCandleLeaf", at + Vector3.new(0, 0.03, 0), 0.75, 0.06, LEAF, Enum.Material.Grass)
		local h = 0.6 + rng:NextNumber() * 0.35
		local stick = plain("WardCandle", Vector3.new(h, 0.2, 0.2), CFrame.new(at + Vector3.new(0, 0.06 + h / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)), WAX, Enum.Material.SmoothPlastic)
		stick.Shape = Enum.PartType.Cylinder
		if lit == false then
			return
		end
		local flame = oval("WardFlame", Vector3.new(0.13, 0.26, 0.13), CFrame.new(at + Vector3.new(0, 0.06 + h + 0.13, 0)), FLAME, Enum.Material.Neon)
		candleCount += 1
		if candleCount % LIGHT_EVERY == 1 then
			local l = Instance.new("PointLight")
			l.Color = Color3.fromRGB(255, 176, 96)
			l.Range = 11
			l.Brightness = 1.2
			l.Shadows = false
			l.Parent = flame
			flame:AddTag("FlickerLamp")
		end
	end

	-- ------------------------------------------------------------ รั้วราชวัติ (ไม้ไผ่ขัดตาราง) ระหว่างจุด a -> b บนพื้น
	-- base: จุดเริ่มบนพื้น แกน X ตามแนวรั้ว แกน Y ขึ้น · tilt = ล้มออกนอกเขตกี่องศา (0 = ตั้ง)
	local CENTER2 = Vector3.new(0, 0, 34) -- กลางลาน (ไว้หาทิศเข้า/ออกเขต)
	local function lattice(a: Vector3, b: Vector3, tilt: number?)
		local along = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
		local L = along.Magnitude
		local base = CFrame.fromMatrix(a, along.Unit, Vector3.yAxis)
		if tilt and tilt ~= 0 then
			-- แกน Z ของ base = X x Y · ล้มไปทางนอกเขต (ห่างจากกลางลาน)
			local outSign = if (base.ZVector:Dot(Vector3.new(a.X, 0, a.Z) - CENTER2)) > 0 then 1 else -1
			base = base * CFrame.Angles(math.rad(tilt) * outSign, 0, 0)
		end
		local function p(u: number, v: number): Vector3
			return (base * CFrame.new(u, v, 0)).Position
		end
		rod("WardRail", p(0, FENCE_H), p(L, FENCE_H), 0.16, BAMBOO_DARK, Enum.Material.Wood)
		rod("WardRail", p(0, 0.45), p(L, 0.45), 0.14, BAMBOO_DARK, Enum.Material.Wood)
		-- ไม้ระแนงทแยงสองทิศ (ช่องตาราง) ตัดให้อยู่ในกรอบ [0,L] x [0.45,H]
		local v0, v1 = 0.45, FENCE_H
		local span = v1 - v0
		local step = 1.5
		for dir = -1, 1, 2 do
			local u0 = if dir == 1 then -span + 0.4 else 0.4
			local uEnd = if dir == 1 then L - 0.4 else L + span - 0.4
			while u0 <= uEnd do
				-- เส้น u = u0 + dir * (v - v0)
				local va, vb = v0, v1
				if dir == 1 then
					va = math.max(v0, v0 - u0)
					vb = math.min(v1, v0 + (L - u0))
				else
					va = math.max(v0, v0 + (u0 - L))
					vb = math.min(v1, v0 + u0)
				end
				if vb - va > 0.35 then
					rod("WardSlat", p(u0 + dir * (va - v0), va), p(u0 + dir * (vb - v0), vb), 0.08, BAMBOO, Enum.Material.Wood)
				end
				u0 += step
			end
		end
	end
	local function post(at: Vector3, h: number): Vector3
		rod("WardPost", at, at + Vector3.new(0, h, 0), 0.26, BAMBOO_DARK, Enum.Material.Wood, true)
		return at + Vector3.new(0, h, 0)
	end

	-- ------------------------------------------------------------ ฉัตรขาว + ต้นกล้วย + ต้นอ้อย (มุมเขตและข้างประตู)
	local bananaSrc: Instance? = nil
	if lobby then
		local decor = lobby:FindFirstChild("SpookyDecor")
		bananaSrc = decor and decor:FindFirstChild("BananaTree_Lobby_1")
	end
	local bananaN = 0
	local function banana(at: Vector3, yaw: number)
		if not (bananaSrc and bananaSrc:IsA("Model")) then
			return
		end
		local m = bananaSrc:Clone()
		bananaN += 1
		m.Name = "BananaTree_Ward_" .. bananaN -- LobbyWind โยกตามลมจากชื่อนี้
		m:ScaleTo(m:GetScale() * 0.3)
		local cf, size = m:GetBoundingBox()
		local footOff = m:GetPivot():PointToObjectSpace(Vector3.new(cf.Position.X, cf.Position.Y - size.Y / 2, cf.Position.Z))
		m:PivotTo(CFrame.new(at) * CFrame.Angles(0, yaw, 0) * CFrame.new(-footOff))
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
			end
		end
		m.Parent = folder
	end
	local function sugarcane(at: Vector3)
		for k = 1, 2 do
			local base = at + Vector3.new((k - 1.5) * 0.35, 0, (rng:NextNumber() - 0.5) * 0.3)
			local lean = Vector3.new((rng:NextNumber() - 0.5) * 0.25, 1, (rng:NextNumber() - 0.5) * 0.25).Unit
			local prev = base
			for j = 1, 6 do
				local nxt = base + lean * (j * 1.35)
				rod("WardCane", prev, nxt, 0.22, CANE:Lerp(LEAF, (j % 2) * 0.12), Enum.Material.Wood)
				disc("WardCaneJoint", nxt, 0.27, 0.08, Color3.fromRGB(186, 168, 120), Enum.Material.Wood)
				prev = nxt
			end
			for j = 1, 4 do
				local a = j / 4 * 6.28 + rng:NextNumber()
				local dir = Vector3.new(math.cos(a), 0.35, math.sin(a)).Unit
				local tipP = prev + dir * 2.6 + Vector3.new(0, -0.9, 0)
				local leaf = rod("WardCaneLeaf", prev, tipP, 0.06, LEAF, Enum.Material.Grass)
				leaf.Size = Vector3.new(leaf.Size.X, 0.05, 0.28)
			end
		end
	end
	local function chat(at: Vector3, outward: Vector3)
		local top = post(at, 10.4)
		for i = 0, 4 do
			local r = 1.75 - i * 0.3
			local y = 7.4 + i * 0.62
			disc("WardChat", at + Vector3.new(0, y, 0), r * 2, 0.14, CLOTH, Enum.Material.Fabric)
			disc("WardChatRim", at + Vector3.new(0, y - 0.09, 0), r * 2 + 0.14, 0.05, GOLD, Enum.Material.Metal)
		end
		local finial = plain("WardChatTop", Vector3.new(0.34, 0.34, 0.34), CFrame.new(top + Vector3.new(0, 0.1, 0)), GOLD, Enum.Material.Metal)
		finial.Shape = Enum.PartType.Ball
		rod("WardChatSpike", top + Vector3.new(0, 0.2, 0), top + Vector3.new(0, 1.1, 0), 0.08, GOLD, Enum.Material.Metal)
		-- ต้นกล้วย + ต้นอ้อยมัดคู่เสา (ฝั่งนอกเขต: ไม่บังป้าย/รถเข็นข้างใน)
		local out = Vector3.new(outward.X, 0, outward.Z).Unit
		local side = Vector3.new(0, 1, 0):Cross(out)
		banana(onGround(at.X + out.X * 1.3 + side.X * 0.9, at.Z + out.Z * 1.3 + side.Z * 0.9), rng:NextNumber() * 6.28)
		sugarcane(onGround(at.X + out.X * 1.1 - side.X * 0.9, at.Z + out.Z * 1.1 - side.Z * 0.9))
		-- ด้ายขาวมัดรวบเสา (วงเล็กๆ 2 ชั้น)
		disc("WardTie", at + Vector3.new(0, 2.4, 0), 0.34, 0.06, THREAD, Enum.Material.Fabric)
		disc("WardTie", at + Vector3.new(0, 2.6, 0), 0.34, 0.06, THREAD, Enum.Material.Fabric)
		return at + Vector3.new(0, 6.9, 0) -- จุดผูกด้าย (ใต้ชั้นฉัตร)
	end

	-- เสาไม้ไผ่ทั้งลำ (มีกอใบที่ยอด) สำหรับขึงตาข่าย
	local function mast(at: Vector3, h: number): Vector3
		local top = at + Vector3.new(0, h, 0)
		rod("WardMast", at, top, 0.34, BAMBOO, Enum.Material.Wood, true)
		for j = 1, 5 do
			local a = j / 5 * 6.28 + rng:NextNumber() * 0.6
			local dir = Vector3.new(math.cos(a), 0.6 + rng:NextNumber() * 0.4, math.sin(a)).Unit
			local leaf = rod("WardMastLeaf", top, top + dir * 1.8, 0.05, LEAF, Enum.Material.Grass)
			leaf.Size = Vector3.new(leaf.Size.X, 0.04, 0.32)
		end
		disc("WardTie", top + Vector3.new(0, -0.35, 0), 0.42, 0.08, THREAD, Enum.Material.Fabric)
		return top + Vector3.new(0, -0.35, 0)
	end

	-- ============================================================ 1) แนวเขต: ราชวัติ + สายสิญจน์รอบเขต + เทียน
	-- 2 แนว (ซ้าย/ขวา) เว้นช่องประตูหน้ากับช่องไปโบสถ์
	local runs: { { Vector2 } } = {
		{ Vector2.new(GATE_X, ZF), Vector2.new(RX, ZF), Vector2.new(RX, ZB), Vector2.new(BACK_X, ZB) },
		{ Vector2.new(-BACK_X, ZB), Vector2.new(-RX, ZB), Vector2.new(-RX, ZF), Vector2.new(-GATE_X, ZF) },
	}
	local function inBreach(x: number, z: number): boolean
		return x < -RX + 0.5 and z > BREACH_Z0 and z < BREACH_Z1
	end
	local looseEnds: { Vector3 } = {} -- ปลายสายสิญจน์รอบเขตที่ขาด (ไว้ห้อย/ต่อด้ายซ่อม)
	for _, run in ipairs(runs) do
		local posts: { Vector3 } = {}
		for i = 1, #run - 1 do
			local a, b = run[i], run[i + 1]
			local n = math.max(1, math.floor((b - a).Magnitude / POST_GAP + 0.5))
			for k = (if i == 1 then 0 else 1), n do
				local q = a:Lerp(b, k / n)
				table.insert(posts, onGround(q.X, q.Y))
			end
		end
		local tops: { Vector3 } = {}
		for i, at in ipairs(posts) do
			local brokenHere = inBreach(at.X, at.Z)
			if brokenHere then
				-- เสาหักเหลือตอ ท่อนบนกระเด็นออกนอกเขต
				post(at, 1.1)
				rod("WardPostBroken", at + Vector3.new(-1.2, 0.15, 0.6), at + Vector3.new(-3.6, 0.15, 1.8), 0.26, BAMBOO_DARK, Enum.Material.Wood)
				tops[i] = at + Vector3.new(0, 1.1, 0)
			else
				tops[i] = post(at, FENCE_H + 0.5) + Vector3.new(0, -0.15, 0)
			end
			-- เทียนด้านในแนวรั้ว (ตรงที่ขาด: ล้มดับ)
			local inward = (Vector3.new(CENTER2.X, 0, CENTER2.Z) - Vector3.new(at.X, 0, at.Z)).Unit
			local cAt = at + inward * 0.8
			if brokenHere then
				disc("WardWax", cAt + Vector3.new(0.3, 0.02, 0.1), 0.6, 0.03, WAX, Enum.Material.SmoothPlastic)
				local fallen = plain("WardCandle", Vector3.new(0.8, 0.2, 0.2), CFrame.new(cAt + Vector3.new(0.2, 0.12, 0.3)) * CFrame.Angles(0, rng:NextNumber() * 6.28, 0), WAX, Enum.Material.SmoothPlastic)
				fallen.Shape = Enum.PartType.Cylinder
			else
				candle(cAt)
			end
		end
		for i = 1, #posts - 1 do
			local a, b = posts[i], posts[i + 1]
			local mid = (a + b) / 2
			if inBreach(mid.X, mid.Z) then
				-- ราชวัติล้มนอนออกนอกเขต (ช่วงกลางล้มราบ ช่วงริมเอียง)
				lattice(a, b, if inBreach(a.X, a.Z) and inBreach(b.X, b.Z) then 84 else 68)
				continue
			end
			lattice(a, b)
			local ta, tb = tops[i], tops[i + 1]
			local aBroken, bBroken = inBreach(a.X, a.Z), inBreach(b.X, b.Z)
			if aBroken or bBroken then
				-- ฝั่งที่ติดจุดขาด: สายสิญจน์ขาดห้อยจากเสาที่ยังตั้งอยู่ลงไปกองที่พื้น
				local good = if aBroken then tb else ta
				local toward = (if aBroken then ta else tb) - good
				local hang = Vector3.new(good.X + toward.X * 0.3, groundY(good.X, good.Z) + 0.08, good.Z + toward.Z * 0.3)
				thread(good, hang, 0.2)
				table.insert(looseEnds, hang)
				-- ปลายด้ายแตกเป็นฝอย
				for f = 1, 3 do
					local sp = hang + Vector3.new((rng:NextNumber() - 0.5) * 0.9, 0.02, (rng:NextNumber() - 0.5) * 0.9)
					thread(hang, sp, 0, 0.05)
				end
				continue
			end
			thread(ta, tb, 0.35)
			local along = tb - ta
			if i % 2 == 0 then
				cloth(bez(ta, tb, 0.35, 0.5), along)
			else
				flag(bez(ta, tb, 0.35, 0.33), along, SAFFRON)
				flag(bez(ta, tb, 0.35, 0.67), along, CLOTH)
			end
		end
	end

	-- ============================================================ 2) ฉัตร + กล้วย + อ้อย: ข้างประตูหน้า มุมหน้า มุมหลัง ข้างทางไปโบสถ์
	local gateL = chat(onGround(-GATE_X, ZF + 0.7), Vector3.new(0, 0, 1))
	local gateR = chat(onGround(GATE_X, ZF + 0.7), Vector3.new(0, 0, 1))
	chat(onGround(-RX - 0.7, ZF + 0.4), Vector3.new(-1, 0, 1))
	chat(onGround(RX + 0.7, ZF + 0.4), Vector3.new(1, 0, 1))
	chat(onGround(-RX - 0.3, ZB - 0.3), Vector3.new(-1, 0, -1))
	chat(onGround(RX + 0.3, ZB - 0.3), Vector3.new(1, 0, -1))
	chat(onGround(-BACK_X, ZB - 0.6), Vector3.new(0, 0, -1))
	chat(onGround(BACK_X, ZB - 0.6), Vector3.new(0, 0, -1))
	-- สายสิญจน์ขึงข้ามช่องประตูหน้า (เห็นจากฉากเปิดผ่านซุ้มประตู) + ผ้ายันต์ห้อย
	thread(gateL, gateR, 1.4, 0.14)
	for k = 1, 5 do
		local t = k / 6
		cloth(bez(gateL, gateR, 1.4, t), gateR - gateL, if k == 3 then 1.25 else 1)
	end

	-- ============================================================ 3) ตาข่ายสายสิญจน์เหนือลาน: จากพระประธาน -> ปมกลาง -> เสารอบลาน
	type Radial = { from: Vector3, to: Vector3, sag: number, ang: number, broken: boolean? }
	local radials: { Radial } = {}
	local function addRadial(from: Vector3, sag: number)
		table.insert(radials, { from = from, to = KNOT, sag = sag, ang = math.atan2(from.X - KNOT.X, from.Z - KNOT.Z) })
		thread(from, KNOT, sag, 0.14)
	end
	-- เส้นเริ่ม: จากหน้าพระประธาน ออกประตูโบสถ์ ขึ้นไปที่ปมกลาง
	thread(BUDDHA, DOOR, 0.3, 0.12)
	addRadial(DOOR, 2.2)
	-- เสาไม้ไผ่รอบลาน (หลบป้ายอันดับ/รถเข็น: ด้านขวามีป้าย z 17-48 ใช้ z 4/58/78 · ด้านหน้าใช้ข้างช่องประตู)
	local MAST_H = 15
	for _, spec in ipairs({
		{ 26.5, 88.6 },
		{ -26.5, 88.6 },
		{ 59.6, 4 },
		{ 59.6, 58 },
		{ 59.6, 78 },
		{ -59.6, 44 },
		{ -59.6, 66 },
		{ 33, -16.9 },
		{ -33, -16.9 },
		{ 54, -16.9 },
		{ -54, -16.9 },
	}) do
		addRadial(mast(onGround(spec[1], spec[2]), MAST_H), 1.1)
	end
	-- เสาที่จุดขาด: ล้มนอนออกไปนอกเขต · เส้นจากปมกลางโดนกระชากตึงลงไปถึงยอดเสาบนพื้น
	local fallenBase = onGround(-RX + 1.2, BREACH_MAST_Z)
	local fallenTop = onGround(-RX - 13.5, BREACH_MAST_Z + 3.8) + Vector3.new(0, 0.35, 0)
	rod("WardMast", fallenBase + Vector3.new(0, 0.3, 0), fallenTop, 0.34, BAMBOO, Enum.Material.Wood, true)
	for j = 1, 5 do
		local a = j / 5 * 6.28
		local leaf = rod("WardMastLeaf", fallenTop, fallenTop + Vector3.new(-1.4 + math.cos(a) * 0.4, 0.05, math.sin(a) * 1.3), 0.05, LEAF, Enum.Material.Grass)
		leaf.Size = Vector3.new(leaf.Size.X, 0.04, 0.32)
	end
	-- หลุมที่เสาโดนถอนขึ้น + ดินกระจาย
	disc("WardHole", fallenBase + Vector3.new(0.4, 0.03, 0), 1.6, 0.05, FURROW, Enum.Material.Ground)
	for _ = 1, 6 do
		local s = 0.2 + rng:NextNumber() * 0.3
		plain("WardDirt", Vector3.new(s * 1.3, s * 0.6, s), CFrame.new(fallenBase + Vector3.new(-0.5 - rng:NextNumber() * 2.5, s * 0.3, (rng:NextNumber() - 0.5) * 2)) * CFrame.Angles(rng:NextNumber(), rng:NextNumber() * 6, rng:NextNumber()), DIRT, Enum.Material.Ground)
	end
	table.insert(radials, { from = fallenTop, to = KNOT, sag = 0, ang = math.atan2(fallenTop.X - KNOT.X, fallenTop.Z - KNOT.Z), broken = true })
	-- เส้นนี้ขาดกลางอากาศ: ท่อนจากปมกลางห้อยลงมาค้างเหนือหัว (สูง ~9) อีกท่อนติดยอดเสาที่ล้มกองบนพื้นนอกรั้ว
	--   (รอบแรกขึงตึงจากปมลงถึงพื้น: เส้นผ่านลานระดับหัวคน ใกล้กล้องเป็นแท่งเรืองหนา ทดสอบ 2026-12-14)
	local snapAt = KNOT:Lerp(fallenTop, 0.42)
	thread(KNOT, Vector3.new(snapAt.X, 9.2, snapAt.Z), 1.2, 0.1)
	local lying = fallenTop:Lerp(Vector3.new(KNOT.X, fallenTop.Y, KNOT.Z), 0.06)
	thread(fallenTop, Vector3.new(lying.X, groundY(lying.X, lying.Z) + 0.06, lying.Z), 0, 0.08)

	-- วงตาข่าย 2 ชั้นเชื่อมเส้นรัศมี (เรียงตามมุมรอบปม) + ผ้ายันต์/ธงห้อย
	table.sort(radials, function(a, b)
		return a.ang < b.ang
	end)
	for ringIdx, t in ipairs({ 0.38, 0.68 }) do
		for i = 1, #radials do
			local r1, r2 = radials[i], radials[i % #radials + 1]
			local a = bez(r1.from, r1.to, r1.sag, t)
			local b = bez(r2.from, r2.to, r2.sag, t)
			local sag = if ringIdx == 1 then 1.2 else 0.7
			if r1.broken or r2.broken then
				-- วงตาข่ายขาดตรงเส้นที่โดนกระชาก: ปลายด้ายห้อยลงจากฝั่งที่ยังอยู่ (ไม่ลงมาต่ำถึงหัวคน)
				local good = if r1.broken then b else a
				local lost = if r1.broken then a else b
				thread(good, good:Lerp(lost, 0.3) + Vector3.new(0, -3.2, 0), 0, 0.08)
				continue
			end
			thread(a, b, sag, 0.09)
			if ringIdx == 1 then
				cloth(bez(a, b, sag, 0.5), b - a)
			else
				flag(bez(a, b, sag, 0.5), b - a, if i % 2 == 0 then SAFFRON else CLOTH)
			end
		end
	end
	-- ผ้ายันต์กลางเส้นรัศมี (ระหว่างวงนอกกับเสา)
	for _, r in ipairs(radials) do
		if r.sag > 0 then
			cloth(bez(r.from, r.to, r.sag, 0.18), r.to - r.from)
		end
	end
	-- ปมกลาง: ลูกด้ายขาว + ผ้ายันต์ผืนใหญ่ + พู่ด้าย
	local knotBall = plain("WardKnot", Vector3.new(0.8, 0.8, 0.8), CFrame.new(KNOT), THREAD, Enum.Material.Fabric)
	knotBall.Shape = Enum.PartType.Ball
	cloth(KNOT + Vector3.new(0, -0.3, 0), Vector3.xAxis, 2.6)
	for k = 1, 6 do
		local a = k / 6 * 6.28
		thread(KNOT, KNOT + Vector3.new(math.cos(a) * 0.6, -2.4 - rng:NextNumber() * 0.8, math.sin(a) * 0.6), 0, 0.06)
	end

	-- ============================================================ 4) จุดที่ขาด: ร่องเล็บยาวจากนอกวัดมาหยุดตรงแนวเขต + มะนาว + ของซ่อม
	do
		-- ร่องเล็บ 4 เส้น ลากมาจากมุมนอกวัด (เลี่ยงศาลางานศพ z 14-51) มาหยุดที่ขอบราชวัติพอดี
		local from = Vector2.new(-118, -12)
		local to = Vector2.new(-RX - 1.0, BREACH_MAST_Z - 0.5)
		local dir = (to - from).Unit
		local side = Vector2.new(-dir.Y, dir.X)
		local total = (to - from).Magnitude
		local segLen = 3.4
		local nSeg = math.floor(total / segLen)
		for f = 1, 4 do
			local off = (f - 2.5) * 0.75
			local prev: Vector2? = nil
			for s = 0, nSeg do
				local t = s / nSeg
				local wob = math.sin(t * 9 + f) * 0.25 + math.sin(t * 23 + f * 2) * 0.08
				local q = from + dir * (t * total) + side * (off * (0.75 + 0.25 * t) + wob)
				if prev then
					local a3 = onGround(prev.X, prev.Y)
					local b3 = onGround(q.X, q.Y)
					local mid = (a3 + b3) / 2
					local d3 = b3 - a3
					-- ใกล้แนวเขต = ลึก/กว้าง/สดกว่า (เพิ่งลากมาหยุดตรงนี้)
					local w = 0.34 + 0.3 * t
					local cf = CFrame.lookAt(mid + Vector3.new(0, 0.03, 0), mid + Vector3.new(0, 0.03, 0) + d3)
					plain("WardFurrow", Vector3.new(w, 0.05, d3.Magnitude + 0.1), cf, FURROW, Enum.Material.Ground, 0.1 + (1 - t) * 0.35)
					plain("WardFurrowLip", Vector3.new(0.16, 0.1, d3.Magnitude), cf * CFrame.new(w / 2 + 0.09, 0.02, 0), DIRT, Enum.Material.Ground, (1 - t) * 0.4)
					plain("WardFurrowLip", Vector3.new(0.1, 0.07, d3.Magnitude), cf * CFrame.new(-w / 2 - 0.06, 0.01, 0), DIRT, Enum.Material.Ground, 0.2 + (1 - t) * 0.4)
				end
				prev = q
			end
		end
		-- ดินพูนตรงที่ร่องหยุด (หยุดกะทันหันที่แนวเขต)
		for _ = 1, 9 do
			local s = 0.25 + rng:NextNumber() * 0.35
			local at = onGround(to.X - 0.4 + rng:NextNumber() * 0.5, to.Y + (rng:NextNumber() - 0.5) * 3.2)
			plain("WardDirt", Vector3.new(s * 1.3, s * 0.6, s), CFrame.new(at + Vector3.new(0, s * 0.3, 0)) * CFrame.Angles(rng:NextNumber(), rng:NextNumber() * 6, rng:NextNumber()), DIRT, Enum.Material.Ground)
		end

		-- มะนาวกลิ้งกระจาย: ส่วนใหญ่อยู่นอกเขตตามร่อง 2 ลูกหลุดเข้ามาในเขต
		local function lime(x: number, z: number)
			local g = onGround(x, z)
			oval("WardLime", Vector3.new(0.36, 0.33, 0.42), CFrame.new(g + Vector3.new(0, 0.16, 0)) * CFrame.Angles(0, rng:NextNumber() * 6.28, math.rad((rng:NextNumber() - 0.5) * 30)), LIME:Lerp(Color3.fromRGB(170, 190, 70), rng:NextNumber() * 0.4), Enum.Material.SmoothPlastic)
		end
		for k = 1, 7 do
			local q = to - dir * (1.5 + k * 1.6) + side * ((rng:NextNumber() - 0.5) * 3)
			lime(q.X, q.Y)
		end
		lime(-RX + 1.4, BREACH_MAST_Z + 1.2)
		lime(-RX + 2.6, BREACH_MAST_Z - 2.1)

		-- ของซ่อมวางค้างไว้ในเขตหน้าจุดที่ขาด (บนเสื่อ): ม้วนด้ายสายสิญจน์ใหม่ บาตรน้ำมนต์ + เทียนบนขอบ กำหญ้าคา เสาไม้ไผ่ลำใหม่
		local kit = onGround(-RX + 3.6, BREACH_MAST_Z + 0.5)
		plain("WardMat", Vector3.new(2.6, 0.04, 3.4), CFrame.new(kit + Vector3.new(0, 0.02, 0)) * CFrame.Angles(0, math.rad(8), 0), Color3.fromRGB(198, 170, 116), Enum.Material.Fabric)
		-- ม้วนด้าย (แกนไม้ + ด้ายขาวพัน) + ด้ายใหม่ที่ลากไปผูกปลายที่ขาดแต่ยังไม่เสร็จ
		local spool = kit + Vector3.new(0.6, 0.3, 0.9)
		local core = plain("WardSpool", Vector3.new(0.7, 0.5, 0.5), CFrame.new(spool) * CFrame.Angles(0, math.rad(30), 0), THREAD, Enum.Material.Fabric)
		core.Shape = Enum.PartType.Cylinder
		for _, sx in ipairs({ -0.38, 0.38 }) do
			local cap = plain("WardSpoolEnd", Vector3.new(0.06, 0.7, 0.7), CFrame.new(spool) * CFrame.Angles(0, math.rad(30), 0) * CFrame.new(sx, 0, 0), BAMBOO_DARK, Enum.Material.Wood)
			cap.Shape = Enum.PartType.Cylinder
		end
		if looseEnds[1] then
			thread(spool, looseEnds[1], 0.15, 0.07)
		end
		-- บาตรน้ำมนต์ + น้ำ + เทียนติดขอบ (ยังจุดอยู่)
		local bowl = kit + Vector3.new(-0.5, 0, -0.6)
		oval("WardBowl", Vector3.new(1.3, 1.0, 1.3), CFrame.new(bowl + Vector3.new(0, 0.42, 0)), BRONZE, Enum.Material.Metal)
		disc("WardBowlWater", bowl + Vector3.new(0, 0.86, 0), 1.0, 0.03, Color3.fromRGB(150, 170, 176), Enum.Material.Glass)
		disc("WardBowlWax", bowl + Vector3.new(0.48, 0.9, 0), 0.35, 0.05, WAX, Enum.Material.SmoothPlastic)
		candle(bowl + Vector3.new(0.48, 0.87, 0))
		-- กำหญ้าคา (พรมน้ำมนต์) พาดขอบบาตร
		for k = 1, 7 do
			local a = bowl + Vector3.new(-0.3, 0.88, 0.1 + k * 0.03)
			local b = a + Vector3.new(-1.4, -0.75 + rng:NextNumber() * 0.2, (rng:NextNumber() - 0.5) * 0.5)
			local blade = rod("WardGrass", a, b, 0.04, Color3.fromRGB(150, 160, 84), Enum.Material.Grass)
			blade.Size = Vector3.new(blade.Size.X, 0.03, 0.1)
		end
		disc("WardGrassTie", bowl + Vector3.new(-0.75, 0.62, 0.2), 0.18, 0.12, THREAD, Enum.Material.Fabric)
		-- เสาไม้ไผ่ลำใหม่ วางพิงรอปักแทนต้นที่ล้ม
		rod("WardMastNew", kit + Vector3.new(1.4, 0.2, -1.8), kit + Vector3.new(1.1, 0.2, 5.4), 0.3, Color3.fromRGB(150, 156, 96), Enum.Material.Wood, true)
		-- ผ้ายันต์ที่หลุดตกอยู่บนพื้นแถวราชวัติที่ล้ม
		for k = 1, 3 do
			local at = onGround(-RX - 1.5 - rng:NextNumber() * 2.5, BREACH_Z0 + 2 + k * 2.6)
			local p = plain("WardClothFallen", Vector3.new(1.0, 0.03, 1.3), CFrame.new(at + Vector3.new(0, 0.03, 0)) * CFrame.Angles(0, rng:NextNumber() * 6.28, 0), CLOTH, Enum.Material.Fabric)
			yantra(p, Enum.NormalId.Top, k)
		end
	end

	-- ============================================================ 5) ลานพิธีกลางลาน: วงทรายเสก + โต๊ะบูชา + อาสนะว่าง (จุดเด่นแทนกรงเสือเดิม)
	--   ในวงทรายยังเรียบร้อย (อาคมกันไว้ได้) เทียนชัยยังจุดอยู่ = แสงกลางลาน · ด้ายจากปมกลางลงมาที่บาตรน้ำมนต์
	do
		local c = onGround(ALTAR.X, ALTAR.Z)
		-- วงทรายเสก (ก้อนทรายรีต่อกันเป็นวง)
		local SAND = Color3.fromRGB(226, 214, 184)
		local nRing = 56
		for i = 1, nRing do
			local a = i / nRing * 6.28
			local r = ALTAR_R + (rng:NextNumber() - 0.5) * 0.15
			local at = c + Vector3.new(math.cos(a) * r, 0.04, math.sin(a) * r)
			oval("WardSand", Vector3.new(0.95, 0.09, 0.75), CFrame.new(at) * CFrame.Angles(0, -a, 0), SAND, Enum.Material.Sand)
		end
		-- เสื่อ + โต๊ะบูชาเตี้ย (ไม้แดงขอบทอง) หันหน้าไปทางประตู (+Z)
		plain("WardAltarMat", Vector3.new(7.2, 0.05, 6.4), CFrame.new(c + Vector3.new(0, 0.03, 0.4)), Color3.fromRGB(188, 160, 108), Enum.Material.Fabric)
		local tableTop = c + Vector3.new(0, 1.7, -1.2)
		plain("WardAltarTable", Vector3.new(3.4, 0.22, 1.7), CFrame.new(tableTop), Color3.fromRGB(110, 34, 28), Enum.Material.Wood)
		plain("WardAltarTrim", Vector3.new(3.5, 0.08, 1.8), CFrame.new(tableTop + Vector3.new(0, -0.12, 0)), GOLD, Enum.Material.Metal)
		for _, lx in ipairs({ -1.5, 1.5 }) do
			for _, lz in ipairs({ -0.7, 0.7 }) do
				plain("WardAltarLeg", Vector3.new(0.18, 1.6, 0.18), CFrame.new(c + Vector3.new(lx, 0.8, -1.2 + lz)), Color3.fromRGB(96, 30, 24), Enum.Material.Wood)
			end
		end
		-- บาตรน้ำมนต์ใบใหญ่ + ด้ายจากปมกลางลงมา
		local bowl = tableTop + Vector3.new(0, 0.11, 0)
		oval("WardAltarBowl", Vector3.new(1.3, 1.0, 1.3), CFrame.new(bowl + Vector3.new(0, 0.42, 0)), BRONZE, Enum.Material.Metal)
		disc("WardAltarWater", bowl + Vector3.new(0, 0.86, 0), 1.0, 0.03, Color3.fromRGB(150, 170, 176), Enum.Material.Glass)
		thread(KNOT, bowl + Vector3.new(0, 0.9, 0), 0, 0.1)
		-- เทียนชัย (ใหญ่) ยังจุดอยู่ + แสงอุ่นกลางลาน
		local tc = tableTop + Vector3.new(1.15, 0.11, 0)
		local stick = plain("WardBigCandle", Vector3.new(2.2, 0.42, 0.42), CFrame.new(tc + Vector3.new(0, 1.1, 0)) * CFrame.Angles(0, 0, math.rad(90)), WAX, Enum.Material.SmoothPlastic)
		stick.Shape = Enum.PartType.Cylinder
		local bigFlame = oval("WardFlame", Vector3.new(0.26, 0.6, 0.26), CFrame.new(tc + Vector3.new(0, 2.5, 0)), FLAME, Enum.Material.Neon)
		local bl = Instance.new("PointLight")
		bl.Color = Color3.fromRGB(255, 170, 90)
		bl.Range = 18
		bl.Brightness = 1.6
		bl.Shadows = true
		bl.Parent = bigFlame
		bigFlame:AddTag("FlickerLamp")
		-- พานดอกไม้ (ทองหน้าโต๊ะซ้าย) ดอกขาวเป็นกอง
		local tray = tableTop + Vector3.new(-1.1, 0.11, 0)
		disc("WardAltarTray", tray + Vector3.new(0, 0.25, 0), 0.9, 0.06, GOLD, Enum.Material.Metal)
		rod("WardAltarTrayStem", tray, tray + Vector3.new(0, 0.25, 0), 0.22, GOLD, Enum.Material.Metal)
		for _ = 1, 9 do
			local f = plain("WardFlower", Vector3.new(0.2, 0.2, 0.2), CFrame.new(tray + Vector3.new((rng:NextNumber() - 0.5) * 0.5, 0.36 + rng:NextNumber() * 0.15, (rng:NextNumber() - 0.5) * 0.5)), Color3.fromRGB(244, 242, 232), Enum.Material.SmoothPlastic)
			f.Shape = Enum.PartType.Ball
		end
		-- อาสนะว่าง 5 ที่ เรียงโค้งหันเข้าโต๊ะ (คนที่นั่งสวดเมื่อคืนลุกไปหมดแล้ว)
		for k = -2, 2 do
			local a = math.rad(90 + k * 24)
			local at = c + Vector3.new(math.cos(a) * 3.6, 0.15, -1.2 + math.sin(a) * 3.6)
			plain("WardSeat", Vector3.new(1.5, 0.22, 1.5), CFrame.lookAt(at, Vector3.new(c.X, at.Y, c.Z - 1.2)), Color3.fromRGB(170, 104, 48), Enum.Material.Fabric)
		end
		-- ผ้ายันต์ผืนใหญ่ปักหลักหน้าโต๊ะ (ไม้ไผ่ 2 ต้น) หันไปทางประตู
		for _, sx in ipairs({ -1.9, 1.9 }) do
			rod("WardBannerPole", c + Vector3.new(sx, 0, 2.6), c + Vector3.new(sx, 4.2, 2.6), 0.16, BAMBOO, Enum.Material.Wood)
		end
		rod("WardBannerBar", c + Vector3.new(-1.9, 4.0, 2.6), c + Vector3.new(1.9, 4.0, 2.6), 0.1, BAMBOO, Enum.Material.Wood)
		cloth(c + Vector3.new(0, 4.0, 2.6), Vector3.xAxis, 2.4)
	end

	-- ============================================================ 6) รอยแขนยาวเอื้อมจากจุดขาดข้ามลานมาหยุดที่ขอบวงทราย (5 นิ้ว)
	--   ทางเลี่ยงวงสร้างห้อง (ลอดช่องระหว่างวง 3 กับวง 2 ที่ z 14..22) · ยิ่งใกล้วงทรายนิ้วยิ่งกางและลึก แล้วหยุดตรงขอบพอดี
	do
		local PLAZA_SCAR = Color3.fromRGB(40, 32, 28)
		local DUST = Color3.fromRGB(128, 120, 106) -- (รอบแรก 176: ขอบร่องขาวเป็นเส้นคู่ ดูเหมือนรางรถไฟ ทดสอบ 2026-12-14)
		local pts = { Vector2.new(-61.5, 17.5), Vector2.new(-50, 18.2), Vector2.new(-37, 18.6), Vector2.new(-27.5, 23.5) }
		-- จุดสุดท้าย = ขอบวงทรายด้านที่หันมาทางรอย
		local last = pts[#pts]
		local toLast = (last - Vector2.new(ALTAR.X, ALTAR.Z)).Unit
		table.insert(pts, Vector2.new(ALTAR.X, ALTAR.Z) + toLast * (ALTAR_R + 0.5))
		-- แบ่งทางเป็นจุดถี่ๆ
		local path: { Vector2 } = {}
		for i = 1, #pts - 1 do
			local a, b = pts[i], pts[i + 1]
			local n = math.max(1, math.floor((b - a).Magnitude / 2.2))
			for k = 0, n - 1 do
				table.insert(path, a:Lerp(b, k / n))
			end
		end
		table.insert(path, pts[#pts])
		local total = 0
		local cum = { 0 }
		for i = 2, #path do
			total += (path[i] - path[i - 1]).Magnitude
			cum[i] = total
		end
		for f = 1, 5 do
			local off = f - 3
			local prev: Vector3? = nil
			for i = 1, #path do
				local t = cum[i] / total
				local here = path[i]
				local nxt = path[math.min(i + 1, #path)]
				local prv = path[math.max(i - 1, 1)]
				local dir = (nxt - prv).Unit
				local side = Vector2.new(-dir.Y, dir.X)
				-- ต้นทาง: แขนลากเป็นแนวแคบ · ปลายทาง: นิ้วกางออกตะกุย
				local spread = 0.62 + t ^ 2.2 * 0.95
				local wob = math.sin(t * (9 + f * 2.3) + f * 1.7) * 0.22 + math.sin(t * (27 + f * 5) + f) * 0.07
				local q = here + side * (off * spread + wob)
				local g = onGround(q.X, q.Y) + Vector3.new(0, 0.035, 0)
				if prev and f ~= 1 or (prev and t > 0.55) then -- นิ้วโป้ง (f=1) แตะพื้นเฉพาะช่วงท้าย
					local d3 = g - (prev :: Vector3)
					local w = (0.3 + t * 0.42) * (0.8 + 0.4 * math.abs(math.sin(t * 17 + f * 2.1)))
					local cf = CFrame.lookAt(((prev :: Vector3) + g) / 2, g)
					plain("WardArmScar", Vector3.new(w, 0.05, d3.Magnitude + 0.08), cf, PLAZA_SCAR, Enum.Material.Ground, 0.05 + (1 - t) * 0.3)
					if (i + f) % 3 ~= 0 then -- ฝุ่นขอบร่องเป็นช่วงๆ ไม่ต่อเป็นเส้นยาว
						plain("WardArmDust", Vector3.new(0.14, 0.05, d3.Magnitude * 0.8), cf * CFrame.new((w / 2 + 0.09) * (if f % 2 == 0 then 1 else -1), 0.01, 0), DUST, Enum.Material.Sand, 0.45)
					end
				end
				prev = g
			end
			-- ปลายเล็บจิกลงพื้นตรงขอบวงทราย: ร่องลึกสั้น + เศษปูน
			if prev then
				local tipP = prev :: Vector3
				for _ = 1, 3 do
					local s = 0.16 + rng:NextNumber() * 0.2
					plain("WardArmChip", Vector3.new(s * 1.3, s * 0.6, s), CFrame.new(tipP + Vector3.new((rng:NextNumber() - 0.5) * 0.8, s * 0.3, (rng:NextNumber() - 0.5) * 0.8)) * CFrame.Angles(rng:NextNumber(), rng:NextNumber() * 6, rng:NextNumber()), DUST, Enum.Material.Concrete)
				end
			end
		end
		-- มะนาวที่หล่นตามทางแขน + เทียนรอบนอกวงทรายที่โดนปัดล้ม
		for k = 1, 4 do
			local q = path[math.floor(#path * (0.25 + k * 0.16))] or last
			local g = onGround(q.X + (rng:NextNumber() - 0.5) * 3, q.Y + (rng:NextNumber() - 0.5) * 3)
			oval("WardLime", Vector3.new(0.36, 0.33, 0.42), CFrame.new(g + Vector3.new(0, 0.16, 0)) * CFrame.Angles(0, rng:NextNumber() * 6.28, 0), LIME, Enum.Material.SmoothPlastic)
		end
		local endP = pts[#pts]
		for k = 1, 6 do
			local a = math.atan2(toLast.Y, toLast.X) + (k - 3.5) * 0.22
			local r = ALTAR_R + 1.2 + rng:NextNumber() * 1.5
			local at = onGround(ALTAR.X + math.cos(a) * r, ALTAR.Z + math.sin(a) * r)
			local fallen = plain("WardCandle", Vector3.new(0.8, 0.2, 0.2), CFrame.new(at + Vector3.new(0, 0.11, 0)) * CFrame.Angles(0, rng:NextNumber() * 6.28, 0), WAX, Enum.Material.SmoothPlastic)
			fallen.Shape = Enum.PartType.Cylinder
		end
		-- เทียนที่ยังตั้งอยู่รอบวงทรายด้านใน (ฝั่งที่ไม่โดนปัด)
		for k = 1, 10 do
			local a = math.atan2(toLast.Y, toLast.X) + math.pi * 0.35 + k / 10 * math.pi * 1.3
			candle(onGround(ALTAR.X + math.cos(a) * (ALTAR_R - 0.8), ALTAR.Z + math.sin(a) * (ALTAR_R - 0.8)))
		end
		local _ = endP
	end

	-- ============================================================ 7) ของเซ่นที่ชาวบ้านเอามาวางขอขมาตรงจุดขาด: ราวชุดไทย ตุ๊กตา ของเล่นเด็ก
	do
		local base = onGround(-RX + 3.2, BREACH_Z1 - 3.2)
		-- ราวไม้ไผ่ (เสา 2 ต้น + คาน) แขวนชุดไทย 2 ชุด (เสื้อ + ผ้าซิ่นยาว) หันเข้าลาน
		local a1, a2 = base + Vector3.new(0, 0, -1.6), base + Vector3.new(0, 0, 1.6)
		rod("WardRackPole", a1, a1 + Vector3.new(0, 3.6, 0), 0.16, BAMBOO, Enum.Material.Wood)
		rod("WardRackPole", a2, a2 + Vector3.new(0, 3.6, 0), 0.16, BAMBOO, Enum.Material.Wood)
		rod("WardRackBar", a1 + Vector3.new(0, 3.5, 0), a2 + Vector3.new(0, 3.5, 0), 0.1, BAMBOO, Enum.Material.Wood)
		for k, col in ipairs({ { Color3.fromRGB(150, 40, 60), Color3.fromRGB(64, 46, 96) }, { Color3.fromRGB(214, 168, 70), Color3.fromRGB(46, 90, 70) } }) do
			local hz = (k - 1.5) * 1.6
			local top = base + Vector3.new(0, 3.45, hz)
			-- รวมเสื้อ + ผ้าซิ่น + เชิงทองเป็น Model เดียว ("WardDress") แกว่งรอบแกนคานราว (Z) ไปพร้อมกันไม่หลุดแยกชิ้น
			local dress = Instance.new("Model")
			dress.Name = "WardDress"
			dress:SetAttribute("HangAt", top)
			dress:SetAttribute("SwingAxis", Vector3.zAxis)
			dress.Parent = folder
			local blouse = plain("WardDressPart", Vector3.new(0.05, 1.0, 1.2), CFrame.new(top + Vector3.new(0, -0.55, 0)), col[1], Enum.Material.Fabric)
			blouse.Parent = dress
			local skirtTop = top + Vector3.new(0.05, -1.0, 0)
			local skirt = plain("WardDressPart", Vector3.new(0.05, 1.7, 1.0), CFrame.new(skirtTop + Vector3.new(0, -0.85, 0)), col[2], Enum.Material.Fabric)
			skirt.Parent = dress
			-- ลายเชิงผ้าซิ่น (แถบทอง)
			local hem = plain("WardSkirtHem", Vector3.new(0.06, 0.18, 1.02), CFrame.new(skirtTop + Vector3.new(0, -1.55, 0)), GOLD, Enum.Material.Fabric)
			hem.Parent = dress
		end
		-- ตุ๊กตาผ้า (ไม่มีหน้า) นั่งพิงเสาราว + รถลากไม้ของเล่น + พวงมาลัย
		local dollAt = a1 + Vector3.new(0.6, 0, 0.3)
		plain("WardDoll", Vector3.new(0.45, 0.55, 0.35), CFrame.new(dollAt + Vector3.new(0, 0.3, 0)), Color3.fromRGB(226, 206, 190), Enum.Material.Fabric)
		local head = plain("WardDoll", Vector3.new(0.38, 0.38, 0.38), CFrame.new(dollAt + Vector3.new(0, 0.78, 0)), Color3.fromRGB(232, 214, 196), Enum.Material.Fabric)
		head.Shape = Enum.PartType.Ball
		plain("WardDoll", Vector3.new(0.5, 0.12, 0.5), CFrame.new(dollAt + Vector3.new(0, 1.0, 0)), Color3.fromRGB(40, 30, 28), Enum.Material.Fabric) -- ผมดำ
		local toy = base + Vector3.new(0.8, 0, 0.6)
		plain("WardToy", Vector3.new(0.8, 0.3, 0.45), CFrame.new(toy + Vector3.new(0, 0.32, 0)) * CFrame.Angles(0, math.rad(25), 0), Color3.fromRGB(170, 70, 52), Enum.Material.Wood)
		for _, w in ipairs({ { -0.28, -0.25 }, { 0.28, -0.25 }, { -0.28, 0.25 }, { 0.28, 0.25 } }) do
			local wheel = plain("WardToy", Vector3.new(0.08, 0.26, 0.26), CFrame.new(toy) * CFrame.Angles(0, math.rad(25), 0) * CFrame.new(w[1], 0.14, w[2]) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(70, 50, 36), Enum.Material.Wood)
			wheel.Shape = Enum.PartType.Cylinder
		end
		for k = 1, 8 do
			local a = k / 8 * 6.28
			local f = plain("WardGarland", Vector3.new(0.22, 0.22, 0.22), CFrame.new(base + Vector3.new(0.9 + math.cos(a) * 0.4, 0.1, -0.9 + math.sin(a) * 0.4)), if k % 2 == 0 then Color3.fromRGB(244, 240, 226) else Color3.fromRGB(236, 160, 60), Enum.Material.SmoothPlastic)
			f.Shape = Enum.PartType.Ball
		end
		candle(base + Vector3.new(1.4, 0, 0.1))
		candle(base + Vector3.new(1.3, 0, -1.6))
	end

	-- ============================================================ 8) เปลไม้ไผ่นอกรั้วตรงจุดขาด (แกว่งเองบนเครื่องผู้เล่น: client/MaeNakWardFX)
	do
		local at = onGround(-RX - 4.6, BREACH_Z0 + 1.5)
		local cradle = Instance.new("Model")
		cradle.Name = "WardCradle"
		cradle.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		local H = 5.2
		local half = 1.9
		local top = at + Vector3.new(0, H, 0)
		-- ขาไม้ไผ่ทรง A สองข้าง + คานบน (แนว X)
		for _, sx in ipairs({ -half, half }) do
			local p1 = rod("WardCradleFrame", at + Vector3.new(sx, 0, -1.3), top + Vector3.new(sx, 0, 0), 0.2, BAMBOO_DARK, Enum.Material.Wood, true)
			local p2 = rod("WardCradleFrame", at + Vector3.new(sx, 0, 1.3), top + Vector3.new(sx, 0, 0), 0.2, BAMBOO_DARK, Enum.Material.Wood, true)
			p1.Parent, p2.Parent = cradle, cradle
		end
		rod("WardCradleFrame", top + Vector3.new(-half - 0.2, 0, 0), top + Vector3.new(half + 0.2, 0, 0), 0.2, BAMBOO_DARK, Enum.Material.Wood, true).Parent = cradle
		-- ส่วนที่แกว่ง: เชือก 2 เส้น + ตัวเปลสาน + ผ้าขาวในเปล
		local swingY = at.Y + 1.4
		for _, sx in ipairs({ -1.0, 1.0 }) do
			rod("WardCradleSwing", top + Vector3.new(sx, 0, 0), Vector3.new(at.X + sx, swingY + 0.45, at.Z), 0.05, Color3.fromRGB(190, 166, 120), Enum.Material.Fabric).Parent = cradle
		end
		plain("WardCradleSwing", Vector3.new(2.3, 0.5, 1.0), CFrame.new(at.X, swingY, at.Z), Color3.fromRGB(176, 140, 90), Enum.Material.Fabric).Parent = cradle
		for _, sz in ipairs({ -0.5, 0.5 }) do
			plain("WardCradleSwing", Vector3.new(2.3, 0.18, 0.08), CFrame.new(at.X, swingY + 0.32, at.Z + sz), Color3.fromRGB(150, 116, 72), Enum.Material.Wood).Parent = cradle
		end
		plain("WardCradleSwing", Vector3.new(1.9, 0.12, 0.8), CFrame.new(at.X, swingY + 0.24, at.Z), CLOTH, Enum.Material.Fabric).Parent = cradle
		cradle:SetAttribute("SwingAt", top)
		cradle.Parent = folder
	end

	-- ============================================================ 9) ป้ายไม้ (5 ภาษา): หน้าทางเข้าลาน + ตรงจุดขาด
	do
		local okB, Bilingual = pcall(function()
			return require(game:GetService("ReplicatedStorage"):WaitForChild("Shared", 5):WaitForChild("Bilingual", 5)) :: any
		end)
		local function sign(name: string, center: Vector3, face: Vector3, w: number, h: number, lines: { { any } })
			local y0 = center.Y
			local f = Vector3.new(face.X, 0, face.Z).Unit
			local side = Vector3.new(0, 1, 0):Cross(f)
			for _, sx in ipairs({ -w / 2 + 0.3, w / 2 - 0.3 }) do
				local at = center + side * sx - f * 0.12
				rod(name .. "Post", Vector3.new(at.X, y0, at.Z), Vector3.new(at.X, y0 + 2.4 + h, at.Z), 0.26, Color3.fromRGB(110, 84, 56), Enum.Material.Wood, true)
			end
			local mid = center + Vector3.new(0, 2.2 + h / 2, 0)
			local b = plain(name, Vector3.new(w, h, 0.22), CFrame.lookAt(mid, mid + f), Color3.fromRGB(176, 140, 96), Enum.Material.WoodPlanks)
			b.CastShadow = true
			-- ผ้ายันต์มัดมุมป้าย + ด้ายสายสิญจน์คาด
			cloth((b.CFrame * CFrame.new(w / 2 - 0.4, h / 2, -0.14)).Position, side, 0.6)
			local gui = Instance.new("SurfaceGui")
			gui.Face = Enum.NormalId.Front
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud = 60
			gui.LightInfluence = 0.6
			gui.AutoLocalize = false
			gui.Parent = b
			for _, ln in ipairs(lines) do
				local l = Instance.new("TextLabel")
				l.BackgroundTransparency = 1
				l.Position = UDim2.fromScale(0.05, ln[1])
				l.Size = UDim2.fromScale(0.9, ln[2])
				l.TextScaled = true
				l.FontFace = Font.fromEnum(Enum.Font.SpecialElite)
				l.TextColor3 = ln[3]
				l.Text = ln[4]
				l.Parent = gui
				if okB then
					Bilingual.Text(l, ln[4], ln[5], ln[6])
				end
			end
		end
		local RED = Color3.fromRGB(150, 24, 18)
		local BROWN = Color3.fromRGB(44, 30, 20)
		-- ป้ายใหญ่ หน้าลานพิธี หันไปทางประตู (เห็นตอนเดินเข้ามา)
		sign("WardSign", onGround(-13, 50.5), Vector3.new(0, 0, 1), 8.5, 3.6, {
			{ 0.08, 0.44, RED, "เขตพิธี ห้ามข้ามสายสิญจน์", "SACRED WARD — DO NOT CROSS THE THREAD", { id = "AREA UPACARA — JANGAN MELEWATI BENANG", pt = "ÁREA SAGRADA — NÃO ATRAVESSE O FIO", es = "ZONA SAGRADA — NO CRUCES EL HILO" } },
			{ 0.58, 0.32, BROWN, "ได้ยินเสียงกล่อมเด็กจากนอกวัด อย่าเดินตามไป", "If you hear a lullaby outside the temple, don't follow it", { id = "Jika mendengar nina bobo di luar kuil, jangan diikuti", pt = "Se ouvir uma canção de ninar fora do templo, não a siga", es = "Si oyes una canción de cuna fuera del templo, no la sigas" } },
		})
		-- ป้ายเล็กตรงจุดขาด หันเข้าลาน
		sign("WardSignBreach", onGround(-RX + 4.2, BREACH_Z0 + 0.6), Vector3.new(1, 0, 0.25), 5.2, 2.4, {
			{ 0.08, 0.46, RED, "ด้ายขาด!", "THE THREAD IS BROKEN!", { id = "BENANGNYA PUTUS!", pt = "O FIO ARREBENTOU!", es = "¡EL HILO SE ROMPIÓ!" } },
			{ 0.6, 0.3, BROWN, "รอหลวงพ่อมาซ่อม ห้ามเข้าใกล้", "Wait for the abbot to mend it. Keep away", { id = "Tunggu kepala biara memperbaikinya. Jangan mendekat", pt = "Espere o abade consertar. Afaste-se", es = "Espera a que el abad lo repare. Aléjate" } },
		})
	end

	-- ============================================================ 10) โปสเตอร์ประกาศแม่นาค 2 ใบ แม็กติดเสาไฟไม้ (ผู้ใช้อัปโหลดเอง 2026-12-17, Image, queue966)
	--   เสา 2 ต้นเดิมของประกาศเสือสมิง (SamingRaid ปิดอยู่ ใบเสือไม่ถูกสร้าง) · กด [E] อ่านเต็มจอ: tag "RaidPoster" -> client/SamingRaidPosters
	do
		local POSTERS = {
			{ pole = "PlazaPole_7", image = "rbxassetid://132255051915081", face = Vector3.new(0, 0, 1) }, -- mae_nak_1 ประกาศเขตอาคมวัดท้ายทุ่ง: ขวาบนใกล้โบสถ์ หันหาลาน
			{ pole = "PlazaPole_5", image = "rbxassetid://99869100199959", face = Vector3.new(1, 0, 0) }, -- mae_nak_2 ประกาศแจ้งเตือนภัยแม่นาค: ซ้ายล่าง หันหาจุดเกิด (14,32.5)
		}
		local decor = lobby and lobby:FindFirstChild("SpookyDecor")
		for _, spec in ipairs(POSTERS) do
			local pole = decor and decor:FindFirstChild(spec.pole)
			if pole and pole:IsA("Model") then
				local params = RaycastParams.new()
				params.FilterType = Enum.RaycastFilterType.Include
				params.FilterDescendantsInstances = { pole }
				local cf0 = pole:GetBoundingBox()
				local guess = Vector3.new(cf0.Position.X, groundY(cf0.Position.X, cf0.Position.Z) + 5.0, cf0.Position.Z)
				-- กลางกล่องเยื้องจากลำเสาเพราะแขนโคม: หาแกนเสาจริงจากการยิงรอบทิศ 12 ทาง
				local sum, n = Vector3.zero, 0
				for i = 0, 11 do
					local a = i / 12 * 2 * math.pi
					local d = Vector3.new(math.cos(a), 0, math.sin(a))
					local h = Workspace:Raycast(guess + d * 6, -d * 12, params)
					if h then
						sum += h.Position
						n += 1
					end
				end
				local f = spec.face
				local hit = if n > 0 then Workspace:Raycast(sum / n + f * 6, -f * 12, params) else nil
				if hit then
					local c = hit.Position + f * 0.04
					local cf = CFrame.lookAt(c, c + f) * CFrame.Angles(0, 0, math.rad(-3))
					local paper = plain("MaeNakPoster", Vector3.new(2.7, 3.6, 0.03), cf, Color3.fromRGB(96, 84, 62), Enum.Material.SmoothPlastic)
					paper:SetAttribute("PosterKind", "notice")
					paper:SetAttribute("PosterImage", spec.image)
					game:GetService("CollectionService"):AddTag(paper, "RaidPoster")
					local pg = Instance.new("SurfaceGui")
					pg.Face = Enum.NormalId.Front
					pg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
					pg.PixelsPerStud = 90
					pg.LightInfluence = 0.25 -- แบบใบเสือเดิม: ใต้โคมไม่ขาวจ้า สว่างเท่ากันทุกใบ
					pg.Brightness = 1
					pg.AutoLocalize = false
					pg.Parent = paper
					local img = Instance.new("ImageLabel")
					img.Name = "Poster"
					img.BackgroundTransparency = 1
					img.Size = UDim2.fromScale(1, 1)
					img.ScaleType = Enum.ScaleType.Fit
					img.Image = spec.image
					img.ImageColor3 = Color3.fromRGB(182, 164, 128)
					img.Parent = pg
					for _, sx in ipairs({ -1.15, 1.15 }) do
						plain("PosterStaple", Vector3.new(0.14, 0.04, 0.05), cf * CFrame.new(sx, 1.68, -0.02), Color3.fromRGB(150, 150, 150), Enum.Material.Metal)
					end
				end
			end
		end
	end

	folder.Parent = parent
	return folder
end

return M
