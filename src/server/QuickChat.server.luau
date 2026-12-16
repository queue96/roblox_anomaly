--!strict
-- QuickChat.server.luau
-- ข้อความด่วน (ผู้ใช้ 2026-12-06: คนแปลกหน้าที่ไม่มีไมค์คุยกันไม่ได้): ส่งต่อเลขข้อความให้ทุกคน
--   Client ส่งแค่เลขลำดับ 1..MAX (client/QuickChat) แต่ละเครื่องแปลเป็นภาษาของตัวเองเอง
--   ไม่มีข้อความที่ผู้เล่นพิมพ์เอง = ไม่ต้องผ่านตัวกรองแชท
--   กันสแปม: ห่างกันอย่างน้อย 1.2 วิ และไม่เกิน 6 ครั้งใน 10 วิ
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MAX = 8 -- จำนวนข้อความในวงล้อ (QC_ORDER ใน client/QuickChat)
-- เลขพิเศษ: ข้อความตามสถานการณ์ (client/QuickChat QC_EXTRA) ส่งได้เฉพาะตอนเข้าเงื่อนไขจริง
local EXTRA: { [number]: (Player) -> boolean } = {
	[9] = function(p: Player): boolean -- "ผีขี่คอ! มาสวดให้หน่อย" = คนส่งโดนผีขี่คออยู่
		return p:GetAttribute("ShoulderGhost") == true
	end,
	[10] = function(_p: Player): boolean -- "เก็บไฟฉาย! ผีโพง ห้ามส่อง!" = ไฟดับเป็นผีโพง / ผีโพงอยู่ในฉาก
		return ReplicatedStorage:GetAttribute("PhiPhongActive") == true
			or (ReplicatedStorage:GetAttribute("PowerOn") == false and ReplicatedStorage:GetAttribute("PowerOutPattern") == "PhiPhong")
	end,
}
local MIN_GAP = 1.2
local WINDOW, WINDOW_MAX = 10, 6

local remotes = ReplicatedStorage:FindFirstChild("Remotes") or Instance.new("Folder")
remotes.Name = "Remotes"
remotes.Parent = ReplicatedStorage
local remote = remotes:FindFirstChild("QuickChat") or Instance.new("RemoteEvent")
remote.Name = "QuickChat"
remote.Parent = remotes

local sent: { [Player]: { number } } = {}
local TARGET_RANGE = 300 -- studs จากตัวคนส่ง

-- ตัวที่ชี้ได้ (ข้อความ "ตัวนี้ผี!" / "ตัวนี้คนปกติ"): Model ลูกตรงของ Workspace ที่ไม่ใช่ตัวผู้เล่น
--   client/QuickChat เลือกตามชื่อ (ลูกค้า / คนหลบฝน / ขาจร / ผี) ฝั่งนี้ตรวจแค่ว่าเป็นของในฉากจริง ไม่ไกลเกิน
local function validTarget(player: Player, target: any): Model?
	if typeof(target) ~= "Instance" or not target:IsA("Model") or target.Parent ~= workspace then
		return nil
	end
	if Players:GetPlayerFromCharacter(target) then
		return nil
	end
	local root = player.Character and player.Character.PrimaryPart
	if root and (target:GetPivot().Position - root.Position).Magnitude > TARGET_RANGE then
		return nil
	end
	return target
end

remote.OnServerEvent:Connect(function(player: Player, index: any, target: any)
	if type(index) ~= "number" or index ~= math.floor(index) or index < 1 then
		return
	end
	if index > MAX then
		local ok = EXTRA[index]
		if not (ok and ok(player)) then
			return
		end
	end
	local now = os.clock()
	local list = sent[player] or {}
	sent[player] = list
	if list[#list] and now - list[#list] < MIN_GAP then
		return
	end
	while list[1] and now - list[1] > WINDOW do
		table.remove(list, 1)
	end
	if #list >= WINDOW_MAX then
		return
	end
	table.insert(list, now)
	remote:FireAllClients(player, index, validTarget(player, target))
end)

Players.PlayerRemoving:Connect(function(p)
	sent[p] = nil
end)
