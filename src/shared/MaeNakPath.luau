--!strict
-- MaeNakPath.luau (ReplicatedStorage.Shared) — ทางแขนแม่นาค "ในร้าน" (server/MaeNakEvent + client/MaeNakFX ใช้ตัวเดียวกัน)
--   ผู้ใช้ 2026-12-13: แขนลอดช่องเหนือแผงแล้วกินพื้นที่ร้านไล่จนเกือบชิดผนังหลัง = ที่ปลอดภัยเหลือแถบแคบๆ ชิดผนังหลัง
--   ผู้ใช้ 2026-12-13 (รอบ 2): "แทนที่จะซ้ายขวาๆ ทำให้เป็นธรรมชาติกว่านี้" -> เลิกพาดเป็นแนวยาวซ้าย-ขวา
--     แขนขดคดเคี้ยวไปมาเต็มพื้นที่ (เลี้ยวเข้าซอก วกกลับ แตกเป็นแฉก) สุ่มใหม่ทุกครั้ง ไม่พาดทับตัวเอง
--   วิธี: แบ่งพื้นที่อันตรายเป็นช่อง COLS x ROWS (~1.9 x 2 studs) แล้วให้แขนผ่าน "กลางทุกช่อง" ครั้งเดียว
--     (สุ่มต้นไม้แบบเขาวงกตบนตารางหยาบครึ่งหนึ่ง แล้วเดินเลียบรอบต้นไม้ = เส้นคดเคี้ยวที่ผ่านทุกช่องไม่ซ้ำ)
--     กลางช่องอยู่บนแขนเสมอ -> ทุกจุดในร้านห่างแขน <= ครึ่งเส้นทแยงช่อง 1.37 < BODY_R = ยืนหลบตรงไหนก็โดน ยกเว้นแถบชิดผนังหลัง
--   server สุ่มทาง (Generate) แล้วส่งจุดคุม (สตริง) ให้ client ทาง attribute -> ทั้งคู่สร้างเส้นจริงด้วย FromCtl ตัวเดียวกัน
local P = {}

P.Z0_OFF = 1.4 -- แถวหน้าสุดห่างแผงเท่านี้
P.DEPTH = 13.8 -- แถวลึกสุด = แถวหน้า + 13.8 (เท่าเดิม: อันตรายถึง z ~24.9 ผนังหลังด้านใน ~28 แถบปลอดภัย ~2.5 studs)
P.X_C = 16.2 -- กลางช่องริมสุด x ±16.2 (ผิวแขน ±16.5 ผนังข้างด้านใน ±17.7)
P.COLS = 18 -- ต้องเป็นเลขคู่
P.ROWS = 10 -- ต้องเป็นเลขคู่ · ช่อง 1.91 x 1.53 -> ครึ่งเส้นทแยง 1.22 (เหลือที่ให้บิดเส้นได้)
P.WARP = 1.0 -- บิดทั้งตารางแบบนุ่มๆ (ไม่เป็นเส้นตรง/มุมฉากแบบเขาวงกต) · บิดแล้วมีจุดหลุดรัศมีคว้า = ลดลงเองจนไม่หลุด
P.WARP_L = 5.5 -- ความยาวคลื่นของการบิด (studs)
-- ความสูง (ผู้ใช้ 2026-12-13: "มือระดับความสูงมันต่ำกันหมด อยากให้มีสูงต่ำ ดูเป็นธรรมชาติ"):
--   ขึ้นลงเป็นเนิน/แอ่งต่อเนื่องทั้งร้าน (Y_AMP) + ลูกคลื่นตามความยาวแขน (Y_WAVE) บางช่วงพาดพื้น บางช่วงสูงเหนือหัว
--   ริมผนังข้างไต่ผนังขึ้นสูง (Y_WALL) · ข้ามเคาน์เตอร์ (หน้าโต๊ะ 5.8) · ไม่ทะลุพื้น (~2.5) ไม่ชนเพดาน (~11.9) วัดใน Studio 2026-12-13
--   สุ่มตาม PathCtl (server กับ client ได้ความสูงเท่ากัน แต่การคว้าดูแค่ XZ อยู่แล้ว: แขนสูงเหนือหัวหรือพาดพื้นก็คว้า)
P.Y_MID = 5.4
P.Y_AMP = 4.4
P.Y_WAVE = 2.0
P.Y_WALL = 2.8
P.Y_FLOOR = 2.85 -- พื้น 2.5 + รัศมีแขน
P.Y_MAX = 10.4
P.Y_COUNTER = 6.6 -- ต่ำสุดบนเคาน์เตอร์
P.COUNTER = { x = 7.6, z0 = 10.6, z1 = 15.4 }
P.SPACING = 0.5
P.BODY_R = 1.45 -- ตัวแขนถึงตัวผู้เล่น (XZ) ที่นับว่าคว้า
P.HEAD_R = 1.9

local function smooth(a: number): number
	a = math.clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

-- 1 = อยู่เหนือเคาน์เตอร์ (ไล่นุ่มๆ 1 stud ที่ขอบ)
local function counterMask(x: number, z: number): number
	local c = P.COUNTER
	local kx = smooth((c.x + 1 - math.abs(x)) / 1)
	local kz = math.min(smooth((z - (c.z0 - 1)) / 1), smooth(((c.z1 + 1) - z) / 1))
	return math.min(kx, kz)
end

-- max/min แบบมน (ไม่หักมุมตรงที่แขนแตะพื้น/เพดาน)
local function smax(a: number, b: number, k: number): number
	local h = math.max(k - math.abs(a - b), 0) / k
	return math.max(a, b) + h * h * k * 0.25
end
local function smin(a: number, b: number, k: number): number
	return -smax(-a, -b, k)
end

export type Path = { pts: { Vector3 }, cum: { number }, len: number, turns: { number }, lastZ: number }

local function frontZ(entry: Vector3): number
	return entry.Z - 0.3 + P.Z0_OFF
end

local function catmull(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: number): Vector2
	local t2, t3 = t * t, t * t * t
	return (p1 * 2 + (p2 - p0) * t + (p0 * 2 - p1 * 5 + p2 * 4 - p3) * t2 + (p1 * 3 - p0 - p2 * 3 + p3) * t3) * 0.5
end

-- โค้งลื่นผ่านจุดคุมทุกจุด แล้วซอยทุก ~SPACING · โค้งกลับที่แถวลึกสุดเลยออกไปได้นิด = ตัดไว้ที่ zMax (แถบปลอดภัยไม่แคบลง)
local function spline(c: { Vector2 }, zMax: number): { Vector2 }
	local flat: { Vector2 } = { c[1] }
	local xl = P.X_C + 0.3
	for i = 1, #c - 1 do
		local p0, p1, p2, p3 = c[math.max(1, i - 1)], c[i], c[i + 1], c[math.min(#c, i + 2)]
		local n = math.max(1, math.ceil((p2 - p1).Magnitude / P.SPACING))
		for k = 1, n do
			local q = catmull(p0, p1, p2, p3, k / n)
			table.insert(flat, Vector2.new(math.clamp(q.X, -xl, xl), math.min(q.Y, zMax)))
		end
	end
	return flat
end

-- ---------------------------------------------------------------- server: สุ่มทาง
-- คืนสตริงจุดคุม "x,z;x,z;..." (XZ) ตั้งแต่ช่องเหนือแผง · seed เดิม = ทางเดิม
function P.Generate(entry: Vector3, seed: number): (string, number)
	-- สุ่มเอง (MINSTD) ไม่ใช้ Random: ทดสอบนอก Studio ได้
	local st = math.floor(math.abs(seed)) % 2147483646 + 1
	local function rnd(): number
		st = (st * 48271) % 2147483647
		return st / 2147483647
	end
	local W, H = P.COLS // 2, P.ROWS // 2 -- ตารางหยาบ
	local function id(i: number, j: number): number
		return j * W + i
	end
	-- ต้นไม้แบบเขาวงกต (เดินลึกก่อน ชอบไปทางเดิมต่อ = ทางยาวคดเคี้ยว ไม่แตกแฉกสั้นๆ ถี่)
	local right: { [number]: boolean } = {} -- เชื่อม (i,j)-(i+1,j)
	local up: { [number]: boolean } = {} -- เชื่อม (i,j)-(i,j+1)
	local seen: { [number]: boolean } = {}
	local fx = math.clamp(math.floor((entry.X + P.X_C) / (2 * P.X_C) * P.COLS + 0.5), 0, P.COLS - 1)
	local si = fx // 2
	local stack: { { number } } = { { si, 0, 0, 0 } }
	seen[id(si, 0)] = true
	local DIRS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
	while #stack > 0 do
		local top = stack[#stack]
		local i, j, pdx, pdz = top[1], top[2], top[3], top[4]
		local opts: { { number } } = {}
		for _, d in ipairs(DIRS) do
			local ni, nj = i + d[1], j + d[2]
			if ni >= 0 and ni < W and nj >= 0 and nj < H and not seen[id(ni, nj)] then
				table.insert(opts, d)
			end
		end
		if #opts == 0 then
			table.remove(stack)
		else
			local pick = opts[math.floor(rnd() * #opts) + 1]
			for _, d in ipairs(opts) do
				if d[1] == pdx and d[2] == pdz and rnd() < 0.3 then
					pick = d
				end
			end
			local ni, nj = i + pick[1], j + pick[2]
			if pick[1] == 1 then
				right[id(i, j)] = true
			elseif pick[1] == -1 then
				right[id(ni, nj)] = true
			elseif pick[2] == 1 then
				up[id(i, j)] = true
			else
				up[id(ni, nj)] = true
			end
			seen[id(ni, nj)] = true
			table.insert(stack, { ni, nj, pick[1], pick[2] })
		end
	end
	-- วงรอบต้นไม้บนตารางละเอียด (ทุกช่องมีเพื่อนบ้าน 2 ช่อง = วงเดียวผ่านทุกช่อง)
	local adj: { [number]: { number } } = {}
	local function fid(x: number, z: number): number
		return z * P.COLS + x
	end
	local function link(x0: number, z0: number, x1: number, z1: number)
		local a, b = fid(x0, z0), fid(x1, z1)
		adj[a] = adj[a] or {}
		adj[b] = adj[b] or {}
		table.insert(adj[a], b)
		table.insert(adj[b], a)
	end
	for j = 0, H - 1 do
		for i = 0, W - 1 do
			local x, z = 2 * i, 2 * j
			if i < W - 1 and right[id(i, j)] then
				link(x + 1, z, x + 2, z)
				link(x + 1, z + 1, x + 2, z + 1)
			else
				link(x + 1, z, x + 1, z + 1)
			end
			if i == 0 or not right[id(i - 1, j)] then
				link(x, z, x, z + 1)
			end
			if j < H - 1 and up[id(i, j)] then
				link(x, z + 1, x, z + 2)
				link(x + 1, z + 1, x + 1, z + 2)
			else
				link(x, z + 1, x + 1, z + 1)
			end
			if j == 0 or not up[id(i, j - 1)] then
				link(x, z, x + 1, z)
			end
		end
	end
	-- ตัดวงที่ช่องหน้าใต้ช่องลอด: เริ่มที่นั่น ไปทางที่ลึกกว่าก่อน
	local start = fid(fx, 0)
	local nb = adj[start]
	local first = if nb[1] // P.COLS >= nb[2] // P.COLS then nb[1] else nb[2]
	local order = { start, first }
	local prev, cur = start, first
	for _ = 1, P.COLS * P.ROWS do
		local a = adj[cur]
		local nxt = if a[1] == prev then a[2] else a[1]
		if nxt == start then
			break
		end
		table.insert(order, nxt)
		prev, cur = cur, nxt
	end
	local z0 = frontZ(entry)
	local zMax = z0 + P.DEPTH
	local dx = 2 * P.X_C / (P.COLS - 1)
	local dz = P.DEPTH / (P.ROWS - 1)
	-- บิดนุ่มๆ: value noise 2 มิติ (ทิศ x และ z แยกกัน)
	local LN = 16
	local lat: { number } = table.create(LN * LN * 2, 0)
	for k = 1, LN * LN * 2 do
		lat[k] = rnd() * 2 - 1
	end
	local function vnoise(x: number, z: number, ch: number): number
		local ix, iz = math.floor(x), math.floor(z)
		local fx2, fz2 = x - ix, z - iz
		fx2, fz2 = fx2 * fx2 * (3 - 2 * fx2), fz2 * fz2 * (3 - 2 * fz2)
		local function v(a: number, b: number): number
			return lat[((b % LN) * LN + (a % LN)) * 2 + ch]
		end
		local top = v(ix, iz) + (v(ix + 1, iz) - v(ix, iz)) * fx2
		local bot = v(ix, iz + 1) + (v(ix + 1, iz + 1) - v(ix, iz + 1)) * fx2
		return top + (bot - top) * fz2
	end
	local ox, oz = rnd() * 50, rnd() * 50
	-- จุดที่ต้องอยู่ในรัศมีคว้า: ทั้งพื้นที่ร้านถึงแถวลึกสุด (แถบชิดแผงไม่นับ: แถวหน้าไม่บิดในแนว z อยู่แล้ว)
	local samples: { Vector2 } = {}
	for z = z0 - 0.5 * dz, zMax + 1e-6, 0.3 do
		for x = -P.X_C - 0.6, P.X_C + 0.6 + 1e-6, 0.3 do
			table.insert(samples, Vector2.new(x, z))
		end
	end
	local function covered(flat: { Vector2 }): boolean
		local hash: { [number]: { Vector2 } } = {}
		for _, q in ipairs(flat) do
			local key = math.floor(q.X) * 4096 + math.floor(q.Y)
			local list = hash[key]
			if not list then
				list = {}
				hash[key] = list
			end
			table.insert(list, q)
		end
		local lim = (P.BODY_R - 0.1) ^ 2
		for _, sp in ipairs(samples) do
			local hx, hz = math.floor(sp.X), math.floor(sp.Y)
			local ok = false
			for ax = -2, 2 do
				for az = -2, 2 do
					local list = hash[(hx + ax) * 4096 + (hz + az)]
					if list then
						for _, q in ipairs(list) do
							local d = q - sp
							if d.X * d.X + d.Y * d.Y <= lim then
								ok = true
								break
							end
						end
					end
					if ok then
						break
					end
				end
				if ok then
					break
				end
			end
			if not ok then
				return false
			end
		end
		return true
	end
	local amp = P.WARP
	local ctl: { Vector2 } = {}
	for attempt = 1, 5 do
		if attempt == 5 then
			amp = 0 -- ไม่บิด = ครอบคลุมแน่นอน (ครึ่งเส้นทแยงช่อง 1.22)
		end
		ctl = { Vector2.new(entry.X, entry.Z) }
		for idx, f in ipairs(order) do
			local gx, gz = f % P.COLS, f // P.COLS
			local x, z = -P.X_C + gx * dx, z0 + gz * dz
			if idx > 1 then -- ช่องแรก (ใต้ช่องลอด) ไม่บิด
				-- แถว/คอลัมน์ริมสุดไม่บิดออกจากขอบ (ริมร้านต้องอยู่ในรัศมีคว้าเสมอ)
				local u, w = (x + ox) / P.WARP_L, (z + oz) / P.WARP_L
				local kx = if gx == 0 or gx == P.COLS - 1 then 0 elseif gx == 1 or gx == P.COLS - 2 then 0.6 else 1
				local kz = if gz == 0 or gz == P.ROWS - 1 then 0 elseif gz == 1 or gz == P.ROWS - 2 then 0.6 else 1
				x += amp * kx * vnoise(u, w, 1)
				z += amp * kz * vnoise(u, w, 2)
			end
			-- ไม่ลึกกว่าแถวสุดท้าย (แถบปลอดภัยชิดผนังหลังไม่แคบลง) ไม่ชนผนัง
			x = math.clamp(x, -P.X_C - 0.2, P.X_C + 0.2)
			z = math.clamp(z, z0 - 0.3, zMax)
			table.insert(ctl, Vector2.new(math.floor(x * 100 + 0.5) / 100, math.floor(z * 100 + 0.5) / 100))
		end
		if amp == 0 or covered(spline(ctl, zMax)) then
			break
		end
		amp *= 0.6
	end
	local out = table.create(#ctl)
	for _, q in ipairs(ctl) do
		table.insert(out, string.format("%.2f,%.2f", q.X, q.Y))
	end
	return table.concat(out, ";"), amp
end

-- ---------------------------------------------------------------- server + client: เส้นจริงจากจุดคุม

function P.FromCtl(entry: Vector3, ctl: string): Path
	local c: { Vector2 } = {}
	for xs, zs in string.gmatch(ctl, "([%-%d%.]+),([%-%d%.]+)") do
		local x, z = tonumber(xs), tonumber(zs)
		if x and z then
			table.insert(c, Vector2.new(x, z))
		end
	end
	if #c < 2 then
		c = { Vector2.new(entry.X, entry.Z), Vector2.new(entry.X, frontZ(entry)) }
	end
	local flat = spline(c, frontZ(entry) + P.DEPTH)
	local N = #flat
	-- สุ่มความสูงจากตัว PathCtl เอง (ทางเดิม = ความสูงเดิม)
	local st = 7
	for k = 1, math.min(#ctl, 240) do
		st = (st * 31 + string.byte(ctl, k)) % 2147483647
	end
	st = st % 2147483646 + 1
	local function rnd(): number
		st = (st * 48271) % 2147483647
		return st / 2147483647
	end
	local LN = 16
	local lat: { number } = table.create(LN * LN, 0)
	for k = 1, LN * LN do
		lat[k] = rnd() * 2 - 1
	end
	local function vnoise(x: number, z: number): number
		local ix, iz = math.floor(x), math.floor(z)
		local fx, fz = x - ix, z - iz
		fx, fz = fx * fx * (3 - 2 * fx), fz * fz * (3 - 2 * fz)
		local function v(a: number, b: number): number
			return lat[(b % LN) * LN + (a % LN) + 1]
		end
		local top = v(ix, iz) + (v(ix + 1, iz) - v(ix, iz)) * fx
		local bot = v(ix, iz + 1) + (v(ix + 1, iz + 1) - v(ix, iz + 1)) * fx
		return top + (bot - top) * fz
	end
	local ox, oz, os_ = rnd() * 40, rnd() * 40, rnd() * 40
	local flatS: { number } = table.create(N, 0)
	for i = 2, N do
		flatS[i] = flatS[i - 1] + (flat[i] - flat[i - 1]).Magnitude
	end
	local ys: { number } = table.create(N, P.Y_MID)
	for i, q in ipairs(flat) do
		local a = vnoise(q.X / 7 + ox, q.Y / 7 + oz)
		local area = math.sign(a) * math.abs(a) ^ 0.75 -- เนิน/แอ่งทั้งร้าน (ดันให้สูง/ต่ำชัดขึ้น)
		local wave = vnoise(flatS[i] / 6 + os_, 3.5) -- ลูกคลื่นตามแขน
		local wall = smooth((math.abs(q.X) - 13.6) / 2.6) -- ริมผนังข้าง: ไต่ผนัง
		local y = P.Y_MID + P.Y_AMP * area + P.Y_WAVE * wave + P.Y_WALL * wall * (0.75 + 0.5 * wave)
		ys[i] = y + math.max(0, P.Y_COUNTER + 1.0 - y) * counterMask(q.X, q.Y) -- เผื่อไว้ให้เกลี่ยแล้วยังพ้นโต๊ะ (ไต่ขึ้นโต๊ะไม่ชันเกิน)
	end
	-- เกลี่ยตามความยาวแขน (~1.5 studs) ไม่ให้ขึ้นลงหักศอก
	local tmp: { number } = table.create(N, 0)
	for _ = 1, 16 do
		for i = 1, N do
			tmp[i] = (ys[math.max(1, i - 1)] + 2 * ys[i] + ys[math.min(N, i + 1)]) * 0.25
		end
		ys, tmp = tmp, ys
	end
	local pts: { Vector3 } = table.create(N)
	local cum: { number } = table.create(N, 0)
	local total = 0
	for i, q in ipairs(flat) do
		local y = smin(smax(ys[i], P.Y_FLOOR, 0.8), P.Y_MAX, 0.8)
		local m = counterMask(q.X, q.Y)
		if m > 0 then
			y += (smax(y, P.Y_COUNTER, 0.5) - y) * m
		end
		y = entry.Y + (y - entry.Y) * smooth(flatS[i] / 2.2) -- ช่วงลงจากช่อง ไล่จาก entry.Y
		local p = Vector3.new(q.X, y, q.Y)
		if i > 1 then
			total += (p - pts[i - 1]).Magnitude
		end
		pts[i] = p
		cum[i] = total
	end
	return { pts = pts, cum = cum, len = total, turns = {}, lastZ = frontZ(entry) + P.DEPTH }
end

-- จุดบนทางที่ระยะ s (studs จากช่อง) + index ของจุดสุดท้ายก่อน s
function P.At(path: Path, s: number): (Vector3, number)
	local cum = path.cum
	if s <= 0 then
		return path.pts[1], 1
	end
	if s >= path.len then
		return path.pts[#path.pts], #path.pts
	end
	-- ค้นแบบ binary
	local lo, hi = 1, #cum
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if cum[mid] <= s then
			lo = mid
		else
			hi = mid
		end
	end
	local a = (s - cum[lo]) / math.max(1e-6, cum[hi] - cum[lo])
	return path.pts[lo]:Lerp(path.pts[hi], a), lo
end

return P
