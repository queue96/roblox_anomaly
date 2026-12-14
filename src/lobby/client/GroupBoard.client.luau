--!strict
-- GroupBoard.client.luau — Lobby: กระดานประกาศของวัด ข้างบันไดโบสถ์ฝั่งขวา (คู่กับตู้ร่วมทำบุญฝั่งซ้าย) กด [E] / แตะ เข้าร่วมกลุ่มของเกม (ผู้ใช้ 2026-12-10)
--   หน้าตา: กระดาษเก่าปักหมุดบนกระดานไม้ + รูปตรากลุ่ม + ตรายางแดงบอกสถานะ
--   กดแล้วขึ้นหน้าต่างเข้ากลุ่มของ Roblox เอง (GroupService:PromptJoinAsync เรียกได้จาก client เท่านั้น) ผู้เล่นยืนยันในนั้น
--   สมาชิกอยู่แล้ว: ปุ่มเปลี่ยนเป็น "เข้าร่วมแล้ว ✓" · ไม่มีของแจก ไม่บังคับเข้า
--   ตัวกระดานเป็นของถาวรในไฟล์ place: Workspace.TempleLobby.GroupBoard (ผู้ใช้ 2026-12-14) ย้าย/แต่งใน Studio ได้เลย
--   สคริปต์นี้แค่ใส่ข้อความตามภาษา + สถานะสมาชิก + ต่อ ProximityPrompt · อย่าเปลี่ยนชื่อชิ้นที่ WaitForChild หาอยู่
local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local LanguageModule = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LanguageModule")) :: any
local player = Players.LocalPlayer

local GROUP_ID = 836396150

-- ---------------------------------------------------------------- ตัวบอร์ด (อยู่ในไฟล์ place แล้ว)
local board = Workspace:WaitForChild("TempleLobby"):WaitForChild("GroupBoard", 30)
if not board then
	warn("[GroupBoard] ไม่เจอกระดานประกาศ (TempleLobby.GroupBoard)")
	return
end
local face = board:WaitForChild("Board") :: BasePart
local gui = face:WaitForChild("Face")
local notice = gui:WaitForChild("Notice")
local title = (board:WaitForChild("Header") :: BasePart):WaitForChild("Face"):WaitForChild("Title") :: TextLabel
local head = notice:WaitForChild("Head") :: TextLabel
local sub = notice:WaitForChild("Sub") :: TextLabel
local sign = notice:WaitForChild("Sign") :: TextLabel
local emblem = gui:WaitForChild("Photo"):WaitForChild("Emblem") :: ImageLabel
local state = gui:WaitForChild("Slip"):WaitForChild("Stamp"):WaitForChild("State") :: TextLabel
local prompt = face:WaitForChild("JoinGroupPrompt") :: ProximityPrompt

-- ---------------------------------------------------------------- ข้อความตามภาษา + สถานะสมาชิก
local status = "Group_Join" -- Group_Join / Group_Joined / Group_Pending
local function refresh()
	local lang = LanguageModule.Normalize((player:GetAttribute("Lang") :: string?) or player.LocaleId)
	title.Text = LanguageModule.GetUI("Group_Title", lang)
	head.Text = LanguageModule.GetUI("Group_Head", lang)
	sub.Text = LanguageModule.GetUI("Group_Sub", lang)
	sign.Text = LanguageModule.GetUI("Group_Sign", lang)
	state.Text = LanguageModule.GetUI(status, lang)
	prompt.ActionText = state.Text
	prompt.ObjectText = title.Text
end
refresh()
player:GetAttributeChangedSignal("Lang"):Connect(refresh)

local busy = false
prompt.Triggered:Connect(function()
	if busy or status == "Group_Joined" then
		return
	end
	busy = true
	local ok, result = pcall(function()
		return GroupService:PromptJoinAsync(GROUP_ID)
	end)
	busy = false
	if not ok then
		warn("[GroupBoard] เปิดหน้าต่างเข้ากลุ่มไม่ได้: " .. tostring(result))
		return
	end
	if result == Enum.GroupMembershipStatus.Joined or result == Enum.GroupMembershipStatus.AlreadyMember then
		status = "Group_Joined"
	elseif result == Enum.GroupMembershipStatus.JoinRequestPending then
		status = "Group_Pending"
	end
	refresh()
end)

task.spawn(function()
	local ok, member = pcall(function()
		return player:IsInGroupAsync(GROUP_ID)
	end)
	if ok and member then
		status = "Group_Joined"
		refresh()
	end
end)
task.spawn(function()
	local ok, info = pcall(function()
		return GroupService:GetGroupInfoAsync(GROUP_ID)
	end)
	local id = if ok then string.match(tostring(info.EmblemUrl), "id=(%d+)") else nil
	if id then
		emblem.Image = "rbxassetid://" .. id
	end
end)
