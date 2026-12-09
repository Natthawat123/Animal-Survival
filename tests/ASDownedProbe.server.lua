--[[ ASDownedProbe (server) — build_rbxlx.py --downprobe [--lang=th]
	ผู้เล่นล้ม -> ป้าย 🆘 HELP! + ระยะ บนตัว (โหมดเทสโชว์บนตัวเอง) · ถ่ายภาพใกล้/ไกล
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
if not ReplicatedStorage:FindFirstChild("ASDownedProbe") then
	return
end
local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
repeat
	task.wait(1)
until player:GetAttribute("InRun") and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
task.wait(5)
local S = require(game:GetService("ServerScriptService").Server.RejoinService).ctx.Services
S.SurvivalService:Down(player, "Test")
task.wait(2)
print("[AS] DOWNPROBE downed=" .. tostring(player:GetAttribute("Downed")))
local cam = Instance.new("StringValue")
cam.Name = "DownShot"
cam.Parent = ReplicatedStorage
cam.Value = "near"
task.wait(4)
cam.Value = "far"
task.wait(4)
S.SurvivalService:Revive(player, 1)
task.wait(1.5)
print("[AS] DOWNPROBE marker_after_revive=" .. tostring(workspace.Terrain:FindFirstChild("DownedMarker") ~= nil))
print("[TEST] DONE downprobe")
