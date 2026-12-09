--[[ ASSummaryProbe (server) — build_rbxlx.py --summaryprobe · ทีมตายหมด -> กลับล็อบบี้ -> หน้าสรุปสถิติต้องค้างจนกดปิด ]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local flag = ReplicatedStorage:FindFirstChild("ASSummaryProbe")
if not flag then
	return
end
local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
repeat
	task.wait(1)
until player:GetAttribute("InRun") and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
task.wait(4)
local Server = game:GetService("ServerScriptService").Server
local RunStats = require(Server.RunStats)
local Dir = require(Server.DirectorService)
RunStats.Add(player, "Kills", 37)
RunStats.Add(player, "Damage", 12840)
RunStats.Add(player, "Gathered", 214)
RunStats.Add(player, "Fuel", 58)
RunStats.Add(player, "Crafts", 9)
RunStats.Add(player, "Revives", 2)
Dir.night = 8
Dir:GameOver()
print("[AS] SUMMARYPROBE gameover fired")
flag:SetAttribute("T0", os.clock())
