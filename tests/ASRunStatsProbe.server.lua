--[[ ASRunStatsProbe (server) — build_rbxlx.py --runstatsprobe
	1) Auto Sack: ไม่ได้ถือกระสอบ -> เก็บของ = หยิบกระสอบขึ้นมือ + ของเข้ากระสอบ · ปิดตั้งค่า = ไม่หยิบให้
	2) RunStats: นับดาเมจ/ฆ่า/เก็บของ แล้วจอสรุปจบรอบ (ALL HAVE PERISHED + ตาราง MVP) + ภาพ ]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
if not ReplicatedStorage:FindFirstChild("ASRunStatsProbe") then
	return
end
local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
repeat
	task.wait(1)
until player:GetAttribute("InRun") and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
task.wait(4)
local Server = game:GetService("ServerScriptService").Server
local ctx = require(Server.RejoinService).ctx
local S = ctx.Services
local RunStats = require(Server.RunStats)
local inv, drops = S.InventoryService, S.DropService
player:SetAttribute("TestGod", true)
local fails = 0
local function check(name, ok, info)
	if not ok then
		fails += 1
	end
	print(string.format("[AS] RUNSTATS %s %s %s", ok and "PASS" or "FAIL", name, tostring(info or "")))
end

local hum = player.Character:FindFirstChildOfClass("Humanoid")
local function dropWood()
	local pos = player.Character:GetPivot().Position + player.Character:GetPivot().LookVector * 4
	drops:Spawn("Fiber", 1, pos)
	task.wait(1.5)
	local near = drops:Near(pos, 10, 30)
	return near[1] and near[1].Model
end

-- ให้มีกระสอบแน่ ๆ แล้วถือมือเปล่า
inv:Add(player, "OldSack", 1, true)
task.wait(1)
hum:UnequipTools()
task.wait(0.5)
local data = S.DataService:Get(player)
if data then
	data.Settings = data.Settings or {}
	data.Settings.AutoSack = nil -- ค่าเริ่มต้น = เปิด
end
check("not-holding-start", not inv:HoldingSack(player))
local before = inv:Count(player, "Fiber")
local m = dropWood()
check("drop-spawned", m ~= nil)
if m then
	drops:Pickup(player, m)
	task.wait(0.3)
	check("auto-sack-equipped", inv:HoldingSack(player))
	check("auto-sack-picked", inv:Count(player, "Fiber") == before + 1, inv:Count(player, "Fiber"))
end

-- ปิดตั้งค่า -> ไม่หยิบกระสอบให้ ของยังอยู่บนพื้น
hum:UnequipTools()
task.wait(0.5)
if data then
	data.Settings.AutoSack = false
end
before = inv:Count(player, "Fiber")
m = dropWood()
if m then
	drops:Pickup(player, m)
	task.wait(0.3)
	check("off-not-equipped", not inv:HoldingSack(player))
	check("off-not-picked", inv:Count(player, "Fiber") == before, inv:Count(player, "Fiber"))
end
if data then
	data.Settings.AutoSack = nil
end

-- สถิติ: ส่งผ่านระบบเควสจริง (QuestService:Progress -> RunStats) + ดาเมจ
S.QuestService:Progress(player, "Kill", 7)
S.QuestService:Progress(player, "Gather", 42, "Wood")
S.QuestService:Progress(player, "Revive", 2)
S.QuestService:Progress(player, "Fuel", 30)
S.QuestService:Progress(player, "Craft", 5)
RunStats.Add(player, "Damage", 12345)
local sum = RunStats.Summary()
local me = sum[1]
check("summary-row", me ~= nil and me.Kills == 7 and me.Gathered >= 42 and me.Revives == 2 and me.Damage == 12345,
	me and string.format("K%d G%d R%d D%d F%d C%d", me.Kills, me.Gathered, me.Revives, me.Damage, me.Fuel, me.Crafts))
check("summary-mvp", me ~= nil and me.MVP == true)

-- ป้ายบอกคืนบุกล่วงหน้า: ตารางรอบ 7 คืน (3 สัตว์ · 5 จันทร์เลือด · 7 ชนเผ่า) + ภาพป้ายเช้า/พลบค่ำ
local Nights = require(ReplicatedStorage.Shared.Nights)
local sched = {}
for p = 1, 14 do
	table.insert(sched, p .. "=" .. tostring(Nights.RaidKind(p) or "-"))
end
print("[AS] RUNSTATS raidkind " .. table.concat(sched, " "))
check("raidkind-cycle", Nights.RaidKind(3) == "Animal" and Nights.RaidKind(5) == "Blood" and Nights.RaidKind(7) == "Tribe" and Nights.RaidKind(1) == nil and Nights.RaidKind(14) == "Tribe")
task.wait(8) -- รอคิวป้ายตอนเริ่มรอบว่างก่อน (Banner ทิ้งป้ายที่ต้องรอเกิน 6 วิ)
ctx.FireRun("Cinematic", "DayStart", { Day = 7, Raid = "Tribe" })
task.wait(1.5)
print("[SHOT] raid_day_tribe")
task.wait(4)
ctx.FireRun("Cinematic", "Dusk", { Night = 3, Raid = "Animal" })
task.wait(2)
print("[SHOT] raid_dusk_animal")
task.wait(4)

print(string.format("[AS] RUNSTATS fails=%d", fails))
-- จอสรุปจบรอบ (เรียก GameOver ตรง ๆ)
S.DirectorService:GameOver()
task.wait(6.5)
print("[SHOT] runstats_gameover")
task.wait(1.5)
print("[TEST] DONE runstats")
