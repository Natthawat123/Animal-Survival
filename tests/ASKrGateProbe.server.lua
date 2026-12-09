--[[ ASKrGateProbe (server) — build_rbxlx.py --krgateprobe
	ตัวคูณวันข้ามเลขวันผ่านคืนลอยกระทงตอนเช้า (Phase ยังเป็น Night) -> ประตูต้องเปิดค้าง · ปิดเมื่อกลางคืนที่เล่นจริงถัดไป ]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
if not ReplicatedStorage:FindFirstChild("ASKrGateProbe") then
	return
end
local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
repeat
	task.wait(1)
until player:GetAttribute("InRun") and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
task.wait(3)
local ctx = require(game:GetService("ServerScriptService").Server.RejoinService).ctx
local S = ctx.Services
local st = ctx.State
player:SetAttribute("TestGod", true)
local fails = 0
local function check(name, ok, info)
	if not ok then
		fails += 1
	end
	print(string.format("[AS] KRGATE %s %s %s", ok and "PASS" or "FAIL", name, info or ""))
end
local D = S.DirectorService
local NIGHT = require(ReplicatedStorage.Shared.Config).KrathongNight or 20
-- จำลองเช้าหลังคืน NIGHT-2 ด้วยตัวคูณ x3: Phase = Night ค้าง แล้วเลขวันกระโดด NIGHT-1 -> NIGHT -> NIGHT+1
st:SetAttribute("Phase", "Night")
D.night = NIGHT - 2
st:SetAttribute("Night", D.night)
task.wait(0.5)
D.pendingSkips = 3
D:ApplyPendingSkips()
task.wait(1)
check("open_after_skip", st:GetAttribute("Event_Krathong") ~= nil, "night=" .. tostring(st:GetAttribute("Night")))
-- กลางวันนั้น -> กลางคืนนั้น (คืนที่เล่นจริง +1): ยังเปิด
st:SetAttribute("Phase", "Day")
task.wait(0.5)
D.played = (D.played or 0) + 1
st:SetAttribute("Phase", "Night")
task.wait(0.5)
check("still_open_that_night", st:GetAttribute("Event_Krathong") ~= nil)
-- ภาพ: แบนเนอร์ + หมุด/เข็มทิศ
st:SetAttribute("Phase", "Day")
local pos = st:GetAttribute("Event_Krathong")
if pos then
	print(string.format("[AS] KRGATE gate dist=%d m", math.floor((pos - player.Character:GetPivot().Position).Magnitude / 3.5)))
end
task.wait(1)
ctx.FireRun("WorldEvent", "Krathong", { Position = pos, Max = 20 }) -- แบนเนอร์ซ้ำให้ถ่ายภาพ
task.wait(4)
-- คืนที่เล่นจริงถัดไป: ปิด
D.played += 1
st:SetAttribute("Phase", "Night")
task.wait(3)
check("closed_next_night", st:GetAttribute("Event_Krathong") == nil)
print(string.format("[AS] KRGATE TOTAL fails=%d", fails))
print("[TEST] DONE krgate")
