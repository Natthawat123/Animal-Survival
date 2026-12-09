--[[ ASPerfProbe (server) — build_rbxlx.py --perfprobe
	วัดความลื่น: กลางวันยืน / กลางวันหมุนกล้อง / กลางคืน + ฝูงบุก 27 ตัว หมุนกล้อง / ยืน
	ฝั่งเซิร์ฟ: เวลา AI (AnimalService.Think) ms/วินาที + Heartbeat ]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
if not ReplicatedStorage:FindFirstChild("ASPerfProbe") then
	return
end
local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
repeat
	task.wait(1)
until player:GetAttribute("InRun") and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
task.wait(4)
local ctx = require(game:GetService("ServerScriptService").Server.RejoinService).ctx
local S = ctx.Services
local st = ctx.State
player:SetAttribute("TestGod", true)
local A = S.AnimalService
local think = A.Think
local aiT, aiN = 0, 0
A.Think = function(...)
	local t0 = os.clock()
	local r = think(...)
	aiT += os.clock() - t0
	aiN += 1
	return r
end
local hb, hbN, hbMax = 0, 0, 0
RunService.Heartbeat:Connect(function(dt)
	hb += dt
	hbN += 1
	hbMax = math.max(hbMax, dt)
end)
local function phase(name, secs)
	ReplicatedStorage:SetAttribute("PerfPhase", name)
	aiT, aiN, hb, hbN, hbMax = 0, 0, 0, 0, 0
	task.wait(secs)
	local n = 0
	for _ in pairs(A.list or {}) do
		n += 1
	end
	print(string.format("[AS] PERF SRV %s ai=%.2fms/s thinks=%d/s hbAvg=%.1fms hbMax=%.0fms animals=%s", name, aiT * 1000 / secs, math.floor(aiN / secs), hb / math.max(hbN, 1) * 1000, hbMax * 1000, tostring(#(A.list or {}))))
end
phase("day_idle", 10)
phase("day_pan", 10)
st:SetAttribute("Phase", "Night")
local ids = { "MossWolf", "Thornboar", "EmberFox", "MagmaRhino", "SkyLynx", "StormRam", "TribeWarrior", "TribeArcher", "GaleHawk" }
local D = S.DirectorService
for i = 1, 27 do
	pcall(D.SpawnRaid, D, ids[(i - 1) % #ids + 1], nil, 15)
end
ReplicatedStorage:SetAttribute("PerfPhase", "settle")
task.wait(8)
phase("night_pan", 15)
phase("night_idle", 10)
ReplicatedStorage:SetAttribute("PerfPhase", "end")
task.wait(9)
print("[TEST] DONE perf")
