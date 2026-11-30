--!strict
-- FirstGhost.server.luau — ผีลูกค้าตัวแรกของคืนผ่านไปแล้วหรือยัง (ทั้งห้อง)
--   แบนเนอร์สอน "เจอผี! ห้ามเติม" (client/TutorialController) ขึ้นได้เฉพาะตอนผีตัวแรกของคืนอยู่ที่ตู้
--   (ผู้ใช้ 2026-11-30: เดิมจำแยกเครื่อง เล่น 4 คน = เฉลยผีให้ 4 ตัว)
--   ดูจาก Remotes "CustomerAtPump" + "IsAnomaly" ที่ CoreLoop.publishState ตั้งอยู่แล้ว (ไม่แตะ CoreLoop: local เต็ม 200)
--   ผีตัวแรกออกจากตู้ (ไล่ / เติม / หนีไป) = Remotes "FirstGhostDone" true · เปิดร้านคืนใหม่ = ล้าง
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local active = false

local function check()
	if remotes:GetAttribute("FirstGhostDone") == true then
		return
	end
	local ghostAtPump = remotes:GetAttribute("CustomerAtPump") == true and remotes:GetAttribute("IsAnomaly") == true
	if ghostAtPump then
		active = true
	elseif active then
		active = false
		remotes:SetAttribute("FirstGhostDone", true)
	end
end

local wasOpen = remotes:GetAttribute("ShopOpen") == true
remotes:GetAttributeChangedSignal("ShopOpen"):Connect(function()
	local open = remotes:GetAttribute("ShopOpen") == true
	if open and not wasOpen then
		active = false
		remotes:SetAttribute("FirstGhostDone", nil)
		check()
	end
	wasOpen = open
end)
remotes:GetAttributeChangedSignal("CustomerAtPump"):Connect(check)
remotes:GetAttributeChangedSignal("IsAnomaly"):Connect(check)
check()
