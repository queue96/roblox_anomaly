--!strict
-- MaeNakWard.server.luau (Lobby) — ธีมอัปเดตแม่นาค: วัดลงอาคมล้อมลาน (ผู้ใช้ 2026-12-14)
--   ** เปิด/ปิดทั้งหมดที่ ENABLED ค่าเดียว ** · ตัวสร้างฉากอยู่ใน MaeNakWardBuild (โมดูล: ทดสอบใน Edit ได้)
--   ของใหม่สร้างตอนรันใน Workspace.MaeNakWard · ไฟล์ place ไม่ถูกแก้
--   ธีมเสือสมิงเดิม (SamingRaid) ปิดไว้แล้ว: เปิดคู่กันฉากรก (กรงกลางลานทับตาข่ายสายสิญจน์)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ENABLED = true

ReplicatedStorage:SetAttribute("MaeNakWard", ENABLED) -- client (LobbyWind) อ่านค่านี้
if not ENABLED then
	return
end
if not Workspace:WaitForChild("TempleLobby", 30) then
	return
end

local Build = require(script.Parent:WaitForChild("MaeNakWardBuild")) :: any
local folder = Build.Build(Workspace)
print(("🧵 [MaeNakWard] วัดลงอาคมล้อมลาน: %d ชิ้น"):format(#folder:GetDescendants()))
