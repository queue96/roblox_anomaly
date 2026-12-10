--!strict
-- CollisionGroups.luau (ModuleScript ฝั่ง Server)
-- ผู้เล่นเดินทะลุลูกค้า / รถลูกค้า / คนหลบฝน / ขาจรบนถนนได้ ไม่ชนกัน (ไม่ติดขวางตอนเดินรอบตู้ปั๊ม)
--   กลุ่ม "Players" = ตัวผู้เล่น (server/PlayerVillager), กลุ่ม "NPC" = ทุกอย่างที่ CoreLoop เสกขึ้นมา
--   สองกลุ่มนี้ไม่ชนกัน ส่วนกับพื้น / ฉาก / ของอื่น ยังชนตามปกติ
-- ผู้เล่นด้วยกันเองก็เดินทะลุกันได้ (ผู้เล่นรายงาน 2026-12: เดินดันกันแล้วตัวหลุดเข้าไปติดกลางโต๊ะ / มุมเสา)
--   ทำซ้ำได้ใน Studio 2026-12-11: เพื่อนเดินชนหลังคนที่ยืนชิดโต๊ะ = ตัวทะลุเข้าใต้หน้าโต๊ะ ขยับไม่ได้ทุกทิศ
--   โดนผีหลอกล้ม เพื่อนเดินมายืนทับ (กล่องชนอยู่ระดับสะโพก ข้ามคนนอนได้) พอลุกขึ้นก็ซ้อนกันแล้วถูกดีด
--   (โต๊ะกลวงอุดไว้อีกชั้นที่ server/CounterFill)
local PhysicsService = game:GetService("PhysicsService")

local CollisionGroups = {}

CollisionGroups.PLAYERS = "Players"
CollisionGroups.NPC = "NPC"

for _, g in ipairs({ CollisionGroups.PLAYERS, CollisionGroups.NPC }) do
	if not PhysicsService:IsCollisionGroupRegistered(g) then
		PhysicsService:RegisterCollisionGroup(g)
	end
end
PhysicsService:CollisionGroupSetCollidable(CollisionGroups.PLAYERS, CollisionGroups.NPC, false)
PhysicsService:CollisionGroupSetCollidable(CollisionGroups.PLAYERS, CollisionGroups.PLAYERS, false)

-- ใส่ทุกชิ้นในโมเดลลงกลุ่ม รวมชิ้นที่ถูกเพิ่มทีหลัง (ร่ม แกลลอน จักรยานที่เข็นมา ฯลฯ)
function CollisionGroups.Set(model: Instance, group: string)
	local function apply(d: Instance)
		if d:IsA("BasePart") then
			d.CollisionGroup = group
		end
	end
	apply(model)
	for _, d in ipairs(model:GetDescendants()) do
		apply(d)
	end
	model.DescendantAdded:Connect(apply)
end

return CollisionGroups
