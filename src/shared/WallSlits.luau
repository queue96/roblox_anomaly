--!strict
-- WallSlits.luau (ReplicatedStorage.Shared) — เส้นแสงลอดร่องผนังเพิง แบบไม่ใช้เงา (ใช้ฝั่ง Client เท่านั้น)
--   ผู้ใช้ 2026-12-10: กราฟิกต่ำ Roblox ไม่วาดเงาไฟ แสงจริงจึงไม่เป็นเส้น -> วาดเส้นเองด้วย Beam
--   ใช้ที่: กระสือ (client/KrasueWisp ไฟเคลื่อนตามตัว) · เสือสมิง (client/SamingFX แสงจันทร์นิ่ง ดับตรงที่เสือบัง)
--   SLITS = ร่องจริงของผนังเพิง วัดจาก mesh (WoodPlankWalls.fbx / CorrugatedPanels.fbx วางตามตำแหน่งในเกม แผ่นที่ซ้อนกัน/ป้ายบังกันแล้ว)
--   ทุกเฟรม: ลากแสงจากต้นแสงผ่านร่อง ไปตกพื้นและผนังฝั่งตรงข้าม
--   ⚠️ ย้าย/เปลี่ยนแผ่นผนังเพิงในฉาก ต้องแก้ SLITS ด้วย
--   local w = WallSlits.new(ชื่อ, สี, ความสว่าง)
--   w:Update(ต้นแสง, ความแรง 0-1, block?) ทุกเฟรมที่ใช้ · w:Clear() เมื่อเลิก
--     ต้นแสง = Vector3 จุดเดียว หรือ { L =, R =, B = } แยกตามผนัง · block(ต้นแสง, ร่อง) = 0 บังมิด ถึง 1 ไม่บัง
local Workspace = game:GetService("Workspace")

local WallSlits = {}
WallSlits.__index = WallSlits

type Slit = { side: string, a: number, w: number, y0: number, y1: number, k: number? }

-- side: L = ผนังซ้าย (x -16.3) R = ขวา (x 16.3) B = หลัง (z 28.35) · a = ตำแหน่งตามแนวผนัง · w = กว้าง · y0-y1 = ช่วงสูง · k = ตัวคูณความสว่าง
local SLITS: { Slit } = {
	{ side = "L", a = 13.74, w = 0.14, y0 = 2.8, y1 = 11.8 },
	{ side = "L", a = 14.41, w = 0.1, y0 = 2.8, y1 = 11.8 },
	{ side = "L", a = 15.28, w = 0.1, y0 = 2.8, y1 = 11.8 },
	{ side = "L", a = 16.16, w = 0.15, y0 = 2.8, y1 = 11.8 },
	{ side = "L", a = 16.94, w = 0.08, y0 = 2.8, y1 = 11.8 },
	-- ขวา: ป้าย WelcomeSign ด้านนอกบังช่วงบน เหลือร่องช่วงล่าง
	{ side = "R", a = 19.11, w = 0.1, y0 = 2.8, y1 = 6.2 },
	{ side = "R", a = 19.88, w = 0.1, y0 = 2.8, y1 = 6.2 },
	{ side = "R", a = 20.73, w = 0.08, y0 = 2.8, y1 = 6.2 },
	{ side = "R", a = 21.6, w = 0.1, y0 = 2.8, y1 = 6.2 },
	{ side = "R", a = 22.28, w = 0.14, y0 = 2.8, y1 = 11.8 },
	-- หลัง: ชั้นวางของ (x -14 ถึง -8 สูง 9.5) บังช่วงล่าง
	{ side = "B", a = -14.38, w = 0.13, y0 = 2.8, y1 = 11.8 },
	{ side = "B", a = -13.76, w = 0.13, y0 = 9.6, y1 = 11.8 },
	{ side = "B", a = -13.1, w = 0.1, y0 = 9.6, y1 = 11.8 },
	{ side = "B", a = -12.22, w = 0.1, y0 = 9.6, y1 = 11.8 },
	{ side = "B", a = -11.32, w = 0.18, y0 = 9.6, y1 = 11.8 },
	{ side = "B", a = -2.3, w = 1.3, y0 = 9, y1 = 11.8, k = 0.45 }, -- สังกะสีขาดมุมบน
	{ side = "B", a = 3.98, w = 0.1, y0 = 2.8, y1 = 11.8 },
	{ side = "B", a = 4.69, w = 0.07, y0 = 2.8, y1 = 11.8 },
	{ side = "B", a = 5.48, w = 0.16, y0 = 2.8, y1 = 11.8 },
	{ side = "B", a = 6.62, w = 0.66, y0 = 2.8, y1 = 11.8, k = 0.6 }, -- แผ่นไม้หายไปหนึ่งแผ่น
	{ side = "B", a = 8.17, w = 0.12, y0 = 2.8, y1 = 11.8 },
}

local FLOOR = 2.68 -- ผิวพื้นไม้ + ยกหนีพื้นเล็กน้อย
local CEIL = 11.8
local FRONT = 8.5 -- แนวแผงหน้าร้าน
-- ขอบเส้นนุ่มโดยไม่ใช้รูป: ซ้อนแผ่นแสงหลายความกว้าง { กว้างกี่เท่าของเส้น, ความทึบ }
local SOFT = { { 0.6, 0.3 }, { 1.2, 0.22 }, { 2, 0.12 }, { 3.2, 0.06 } }
local WIDE =
	{ { 0.7, 0.1 }, { 0.82, 0.1 }, { 0.94, 0.1 }, { 1.06, 0.1 }, { 1.18, 0.08 }, { 1.3, 0.06 }, { 1.45, 0.04 } } -- ช่องกว้าง: ไล่ขอบถี่ ไม่เห็นเป็นชั้น
local WIDE_FROM = 0.3
local HARD = { { 1, 1 } }

type Line = { a0: Attachment, a1: Attachment, beams: { Beam }, widths: { number } }
type Set = { on: boolean, g: Vector3, out: Vector3, floor: Line, wall: Line, slit: Line, air: Line }

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include

-- fade = ความทึบตามความยาวเส้น (เวลา 0-1, ความทึบ 0-1)
local function newLine(parent: Instance, color: ColorSequence, layers: { { number } }, fade: { { number } }): Line
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Parent = parent
	a1.Parent = parent
	local line: Line = { a0 = a0, a1 = a1, beams = {}, widths = {} }
	for _, layer in ipairs(layers) do
		local keys = {}
		for _, f in ipairs(fade) do
			table.insert(keys, NumberSequenceKeypoint.new(f[1], 1 - f[2] * layer[2]))
		end
		local b = Instance.new("Beam")
		b.Attachment0 = a0
		b.Attachment1 = a1
		b.FaceCamera = false
		b.Segments = 10
		b.Color = color
		b.LightEmission = 1
		b.LightInfluence = 0
		b.Transparency = NumberSequence.new(keys)
		b.Enabled = false
		b.Parent = parent
		table.insert(line.beams, b)
		table.insert(line.widths, layer[1])
	end
	return line
end

local function build(name: string, color: ColorSequence): (Part, { Set })
	local sets: { Set } = {}
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = Vector3.one * 0.1
	p.CFrame = CFrame.identity -- attachment ใช้พิกัดโลกตรงๆ
	for _, s in ipairs(SLITS) do
		local g, out
		if s.side == "L" then
			g, out = Vector3.new(-16, 0, s.a), -Vector3.xAxis
		elseif s.side == "R" then
			g, out = Vector3.new(16, 0, s.a), Vector3.xAxis
		else
			g, out = Vector3.new(s.a, 0, 28), Vector3.zAxis
		end
		local slit = newLine(
			p,
			color,
			{ { 0.8, 0.55 }, { 2, 0.12 } },
			{ { 0, 0 }, { 0.15, 0.8 }, { 0.6, 1 }, { 1, 0.2 } }
		)
		for _, b in ipairs(slit.beams) do
			b.FaceCamera = true
		end
		local soft = if s.w < WIDE_FROM then SOFT else WIDE
		table.insert(sets, {
			on = false,
			g = g,
			out = out,
			floor = newLine(p, color, soft, { { 0, 0 }, { 0.12, 1 }, { 0.5, 0.75 }, { 1, 0.4 } }),
			wall = newLine(p, color, soft, { { 0, 0.4 }, { 0.4, 0.5 }, { 1, 0 } }),
			slit = slit,
			air = newLine(p, color, HARD, { { 0, 0.05 }, { 0.5, 0.02 }, { 1, 0 } }),
		})
	end
	local env = Workspace:FindFirstChild("MapEnvironment")
	local shack = env and env:FindFirstChild("ShackStructure")
	params.FilterDescendantsInstances = if shack then { shack } else {}
	p.Parent = Workspace
	return p, sets
end

local function show(l: Line, on: boolean)
	for _, b in ipairs(l.beams) do
		b.Enabled = on
	end
end

-- แผ่นแสงจาก p0 ไป p1 กว้างตามแกน side (แกน Y ของ attachment = ทิศความกว้างของ Beam)
local function place(l: Line, p0: Vector3, p1: Vector3, side: Vector3, w0: number, w1: number, bright: number)
	local x = (p1 - p0).Unit
	local y = (side - x * side:Dot(x)).Unit
	l.a0.CFrame = CFrame.fromMatrix(p0, x, y)
	l.a1.CFrame = CFrame.fromMatrix(p1, x, y)
	for i, b in ipairs(l.beams) do
		b.Width0, b.Width1 = w0 * l.widths[i], w1 * l.widths[i]
		b.Brightness = bright
	end
	show(l, true)
end

local function hide(s: Set)
	if s.on then
		s.on = false
		show(s.floor, false)
		show(s.wall, false)
		show(s.slit, false)
		show(s.air, false)
	end
end

function WallSlits.new(name: string, color: Color3, bright: number): any
	return setmetatable(
		{ name = name, color = ColorSequence.new(color), bright = bright, holder = nil, sets = {} },
		WallSlits
	)
end

function WallSlits.Update(self: any, source: any, power: number, block: ((Vector3, Vector3) -> number)?)
	if not self.holder then
		self.holder, self.sets = build(self.name, self.color)
	end
	for i, s in ipairs(self.sets :: { Set }) do
		local def = SLITS[i]
		local pos: Vector3 = if typeof(source) == "Vector3" then source else source[def.side]
		local flat = Vector3.new(s.g.X - pos.X, 0, s.g.Z - pos.Z)
		local d = flat.Magnitude
		local dir = if d > 0.1 then flat / d else -s.out
		local facing = -dir:Dot(s.out) -- 1 = ส่องตรงร่อง, 0 = เฉียดผนัง
		local k = power * math.clamp((facing - 0.12) / 0.5, 0, 1) * (def.k or 1)
		if block and k >= 0.02 then
			k *= block(pos, s.g)
		end
		if k < 0.02 then
			hide(s)
			continue
		end
		s.on = true
		local bright = self.bright * k
		-- ระยะถึงสิ่งที่บังฝั่งตรงข้าม (ผนัง เสา ชั้นวาง) ไม่เลยแนวแผงหน้าร้าน
		local reach = 45
		if dir.Z < -1e-3 then
			reach = math.min(reach, (FRONT - s.g.Z) / dir.Z)
		end
		local from = s.g + dir * 0.6 + Vector3.new(0, 10, 0)
		local hit = Workspace:Raycast(from, dir * reach, params)
		if hit then
			reach = math.min(reach, hit.Distance + 0.6)
		end
		reach = math.max(reach - 0.12, 0.5)

		-- ความสูงของแสงที่ผ่านร่องตรงความสูง y เมื่อไปไกลจากผนัง r
		local function at(y: number, r: number): number
			return y + (y - pos.Y) / d * r
		end
		local function grow(r: number): number
			return def.w * (d + r) / d
		end
		local across = Vector3.new(dir.Z, 0, -dir.X) -- ขวางแนวแสง ขนานพื้น

		-- เส้นบนพื้น: จากจุดที่ขอบล่างร่องตกถึงพื้น ไปจนขอบบนตก หรือชนผนัง
		local r0 = if pos.Y > def.y0 then (def.y0 - FLOOR) * d / (pos.Y - def.y0) else math.huge
		local r1 = if pos.Y > def.y1 then (def.y1 - FLOOR) * d / (pos.Y - def.y1) else math.huge
		r1 = math.min(r1, reach)
		if r1 - r0 > 0.3 then
			local base = Vector3.new(s.g.X, FLOOR, s.g.Z)
			place(s.floor, base + dir * r0, base + dir * r1, across, grow(r0), grow(r1), bright)
		else
			show(s.floor, false)
		end
		-- เส้นตั้งบนผนังฝั่งตรงข้าม ต่อจากปลายเส้นบนพื้น
		local low, high = math.max(at(def.y0, reach), FLOOR), math.min(at(def.y1, reach), CEIL)
		local far = s.g + dir * reach
		if high - low > 0.3 then
			local w = grow(reach)
			place(s.wall, far + Vector3.new(0, low, 0), far + Vector3.new(0, high, 0), across, w, w, bright * 0.8)
		else
			show(s.wall, false)
		end
		-- ตัวร่องเรืองบนผนัง + แผ่นแสงจางๆ ในอากาศ
		if def.w < WIDE_FROM then -- ช่องกว้างมองทะลุได้ ไม่เรืองทั้งแผ่น
			place(
				s.slit,
				s.g + Vector3.new(0, def.y0, 0),
				s.g + Vector3.new(0, def.y1, 0),
				across,
				def.w,
				def.w,
				bright
			)
		end
		local mid0, mid1 = (def.y0 + def.y1) / 2, (at(def.y0, reach) + at(def.y1, reach)) / 2
		place(
			s.air,
			s.g + Vector3.new(0, mid0, 0),
			far + Vector3.new(0, mid1, 0),
			Vector3.yAxis,
			def.y1 - def.y0,
			at(def.y1, reach) - at(def.y0, reach),
			bright
		)
	end
end

function WallSlits.Clear(self: any)
	if self.holder then
		self.holder:Destroy()
		self.holder = nil
		self.sets = {}
	end
end

return WallSlits
