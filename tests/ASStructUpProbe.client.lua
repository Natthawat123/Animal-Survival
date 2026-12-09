--[[ ASStructUpProbe (client) — เปิดเมนูคราฟต์แท็บสิ่งก่อสร้าง ถ่ายภาพ แล้วกดอัปหอธนูผ่านรีโมตเดียวกับปุ่ม ]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
if not ReplicatedStorage:FindFirstChild("ASStructUpProbe") then
	return
end
local Players = game:GetService("Players")
local player = Players.LocalPlayer
repeat
	task.wait(1)
until player:GetAttribute("InRun")
task.wait(9)
local Menus = require(player.PlayerScripts:WaitForChild("Client"):WaitForChild("Menus"))
Menus.Craft.Tab = "Structure"
Menus.OpenCraft(true)
task.wait(2)
print("[SHOT] structup_menu_lv1")
task.wait(2)
require(ReplicatedStorage.Shared.Remotes).Get("Craft"):FireServer("StructUp_Ballista")
task.wait(2.5)
print("[SHOT] structup_menu_lv2")
