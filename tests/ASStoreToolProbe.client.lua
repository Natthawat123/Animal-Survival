local ReplicatedStorage = game:GetService("ReplicatedStorage")
if not ReplicatedStorage:FindFirstChild("ASStoreToolProbe") then
	return
end
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local ev = ReplicatedStorage:WaitForChild("ASStoreBox", 300)
local box = ev and ev:WaitForChild("Box").Value
local Menus = require(player.PlayerScripts:WaitForChild("Client"):WaitForChild("Menus"))
Menus.OpenStorage(box)
task.wait(2)
print("[SHOT] storetool_before")
task.wait(4)
print("[SHOT] storetool_in_box")
