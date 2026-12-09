--[[ ASStructUpProbe (server) — build_rbxlx.py --structupprobe
	อัปเกรดหอธนู/เสาธาตุที่โต๊ะคราฟต์: จ่ายครั้งเดียว -> ทุกตัวที่วาง + ตัวที่วางใหม่ได้เลเวลนั้น · ไม่มีปุ่มกดที่ตัวสิ่งก่อสร้างแล้ว ]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
if not ReplicatedStorage:FindFirstChild("ASStructUpProbe") then
	return
end
local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
repeat
	task.wait(1)
until player:GetAttribute("InRun") and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
task.wait(3)
local ctx = require(game:GetService("ServerScriptService").Server.RejoinService).ctx
local S = ctx.Services
player:SetAttribute("TestGod", true)
local fails = 0
local function check(name, ok, info)
	if not ok then
		fails += 1
	end
	print(string.format("[AS] STRUCTUP %s %s %s", ok and "PASS" or "FAIL", name, info or ""))
end
local camp = S.CampService
camp.bench = 4
camp:Publish()
for id, n in pairs({ Wood = 80, Stone = 80, TerraCore = 6, Ballista = 3 }) do
	S.InventoryService:Add(player, id, n, true)
end
-- ไปยืนที่โต๊ะคราฟต์
local top = camp.benchTopPos
player.Character:PivotTo(CFrame.new(top + Vector3.new(0, 2, 5), top + Vector3.new(0, 2, 0)))
task.wait(1)
-- วางหอธนู 2 ตัวก่อนอัป
local placed = {}
for i, off in ipairs({ Vector3.new(-30, 0, 30), Vector3.new(30, 0, 30) }) do
	local p = ctx.CampPosition + off
	local m = S.BuildingService:Spawn("Ballista", CFrame.new(p + Vector3.new(0, 3, 0)), 400, 400, player.UserId)
	placed[i] = m
end
check("no_prompt", placed[1]:FindFirstChild("UpgradePrompt", true) == nil)
local hp0 = placed[1]:GetAttribute("MaxHealth")
-- อัปผ่านรีโมตเดียวกับปุ่มในเมนู (ต้องยืนที่โต๊ะ)
local wood0 = S.InventoryService:Count(player, "Wood")
local t0 = os.clock() -- รอ client กดอัปผ่านรีโมต Craft (เหมือนปุ่มในเมนู)
repeat
	task.wait(0.3)
until (ctx.State:GetAttribute("StructLv_Ballista") or 1) >= 2 or os.clock() - t0 > 40
task.wait(1)
check("kind_lv2", (ctx.State:GetAttribute("StructLv_Ballista") or 1) == 2, tostring(ctx.State:GetAttribute("StructLv_Ballista")))
check("placed_lv2", placed[1]:GetAttribute("Level") == 2 and placed[2]:GetAttribute("Level") == 2)
check("hp_up", (placed[1]:GetAttribute("MaxHealth") or 0) > hp0, string.format("%s -> %s", tostring(hp0), tostring(placed[1]:GetAttribute("MaxHealth"))))
check("paid", S.InventoryService:Count(player, "Wood") == wood0 - 10, string.format("wood %d -> %d", wood0, S.InventoryService:Count(player, "Wood")))
-- อัปอีกครั้ง (Lv3) ตรงจากเซิร์ฟ + เสาดิน
S.BuildingService:UpgradeKind(player, "Ballista")
S.BuildingService:UpgradeKind(player, "TerraTotem")
check("lv3", placed[1]:GetAttribute("Level") == 3)
check("terra_lv2", (ctx.State:GetAttribute("StructLv_TerraTotem") or 1) == 2)
-- วางใหม่หลังอัป = ได้ Lv3 ทันที
local ok = S.BuildingService:Place(player, "Ballista", CFrame.new(ctx.CampPosition + Vector3.new(0, 3, 40)))
local newest
for _, m in ipairs(S.BuildingService.folder:GetChildren()) do
	if m:GetAttribute("Kind") == "Ballista" and m ~= placed[1] and m ~= placed[2] then
		newest = m
	end
end
check("new_place_lv3", newest ~= nil and newest:GetAttribute("Level") == 3, "placed=" .. tostring(ok) .. " lv=" .. tostring(newest and newest:GetAttribute("Level")))
task.wait(2)
print(string.format("[AS] STRUCTUP TOTAL fails=%d", fails))
print("[TEST] DONE structup")
