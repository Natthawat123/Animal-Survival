--[[ ASZoneProbe (server) — build_rbxlx.py --zoneprobe
	เขตแคมป์สี่เหลี่ยม: วางของที่มุมสี่เหลี่ยม (นอกวงกลมเดิม) ต้องได้ · เลยขอบสี่เหลี่ยมต้องไม่ได้ · ถ่ายเส้นขอบตอนโหมดสร้าง
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
if not ReplicatedStorage:FindFirstChild("ASZoneProbe") then
	return
end
local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
repeat
	task.wait(1)
until player:GetAttribute("InRun") and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
task.wait(4)
player:SetAttribute("TestGod", true)
local ctx = require(game:GetService("ServerScriptService").Server.RejoinService).ctx
local S = ctx.Services
local camp = ctx.CampPosition
local R = S.CampService:CampRadius()
print(string.format("[AS] ZONEPROBE camp=%.0f,%.0f R=%d", camp.X, camp.Z, R))
local fails = 0
local function check(name, ok, info)
	if not ok then
		fails += 1
	end
	print(string.format("[AS] ZONEPROBE %s %s %s", ok and "PASS" or "FAIL", name, info or ""))
end
S.InventoryService:Add(player, "LogWall", 5, true)
local function try(dx, dz)
	local p = camp + Vector3.new(dx, 0, dz)
	player.Character:PivotTo(CFrame.new(p + Vector3.new(0, 6, 4)))
	task.wait(0.4)
	return S.BuildingService:Place(player, "LogWall", CFrame.new(p)) == true
end
check("corner_inside_square", try(R - 6, R - 6), "(นอกวงกลมเดิม ในสี่เหลี่ยม)")
check("edge_inside_square", try(-(R - 4), 0))
check("outside_square", not try(R + 8, 0))
check("outside_corner", not try(R + 8, R + 8))
-- ถ่ายเส้นขอบ: client เข้าโหมดสร้าง
player.Character:PivotTo(CFrame.new(camp + Vector3.new(0, 6, 20)))
S.InventoryService:Add(player, "LogWall", 2, true)
local flag = Instance.new("BoolValue")
flag.Name = "ZoneShotGo"
flag.Parent = ReplicatedStorage
task.wait(14)
print("[AS] ZONEPROBE fails=" .. fails)
print("[TEST] DONE zoneprobe")
