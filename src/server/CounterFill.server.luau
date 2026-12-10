--!strict
-- CounterFill.server.luau — อุดช่องกลวงใต้โต๊ะเคาน์เตอร์ด้วยกล่องล่องหน (ผู้เล่นรายงาน 2026-12: ตัวติดกลางโต๊ะ)
--   โมเดลโต๊ะชนแค่หน้าโต๊ะบางๆ (0.3 studs) ซึ่งสูงระดับสะโพกพอดี: ใครหลุดเข้าไป หน้าโต๊ะจะคากลางตัว ขยับไม่ได้
--   ทำเป็นก้อนตัน = ฟิสิกส์ดันตัวออกมาเองเสมอ · ไม่รับ ray ไม่บังปุ่มกด / กล้อง / แสง · ไม่แตะไฟล์ place
local Workspace = game:GetService("Workspace")

local env = Workspace:WaitForChild("MapEnvironment", 60)
local shack = env and env:WaitForChild("ShackStructure", 60)
if not shack then
	return
end
local counter = shack:FindFirstChild("CounterTable", true)
if not (counter and counter:IsA("BasePart")) then
	warn("[CounterFill] ไม่เจอ CounterTable")
	return
end

local INSET = 0.05 -- เล็กกว่าโต๊ะนิดเดียว ยืนชิดโต๊ะ / ยืนบนโต๊ะได้ระดับเดิม
local fill = Instance.new("Part")
fill.Name = "CounterFill"
fill.Anchored = true
fill.CanCollide = true
fill.CanQuery = false
fill.CanTouch = false
fill.CastShadow = false
fill.Transparency = 1
fill.Size = counter.Size - Vector3.one * INSET * 2
fill.CFrame = counter.CFrame
fill.Parent = counter.Parent
