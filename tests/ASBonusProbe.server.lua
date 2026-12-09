--[[ ASBonusProbe (server) — build_rbxlx.py --bonusprobe · ตัวคูณวันจากช่วยลูกสัตว์: ดิน -> น้ำ -> ลม -> ไฟ ต้องเด้ง x2 x4 x7 x11 ]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local flag = ReplicatedStorage:FindFirstChild("ASBonusProbe")
if not flag then
	return
end
local Config = require(ReplicatedStorage.Shared.Config)
local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
repeat
	task.wait(1)
until player:GetAttribute("InRun") and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
task.wait(5)
local Dir = require(game:GetService("ServerScriptService").Server.DirectorService)
local st = Dir.ctx.State
st:SetAttribute("BonusDays", 0)
task.wait(1)
for _, el in ipairs({ "Earth", "Water", "Air", "Fire" }) do
	-- สูตรเดียวกับ SpiritService:Rescue
	local cur = math.floor(st:GetAttribute("BonusDays") or 0)
	Dir:AddDayMultiplier(Config.SpiritBonusDays[el] + (cur > 0 and 0 or 1), "Spirit Pup")
	print(string.format("[AS] BONUSPROBE %s -> x%d", el, Dir:DayMultiplier()))
	flag:SetAttribute("Step", el)
	task.wait(4)
end
print("[TEST] DONE bonusprobe")
