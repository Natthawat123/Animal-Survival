--[[ ASStoreToolProbe (server) — build_rbxlx.py --storetoolprobe
	กล่องเก็บของรับเครื่องมือ/อาวุธ/ยา/สิ่งก่อสร้างในแถบได้ (เดิมได้แค่ของในกระสอบ) · หยิบคืนกลับเข้าแถบ ]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
if not ReplicatedStorage:FindFirstChild("ASStoreToolProbe") then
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
	print(string.format("[AS] STORETOOL %s %s %s", ok and "PASS" or "FAIL", name, info or ""))
end
local inv = S.InventoryService
local St = S.StorageService
for id, n in pairs({ IronAxe = 1, Bandage = 3, Wood = 5 }) do
	inv:Add(player, id, n, true)
end
task.wait(1)
local root = player.Character.HumanoidRootPart
local box = S.BuildingService:Spawn("StorageBox", root.CFrame * CFrame.new(0, 0, -6), 300, 300, player.UserId)
local function toolCount(id)
	local n = 0
	for _, h in ipairs(inv:ToolHolders(player)) do
		for _, t in ipairs(h:GetChildren()) do
			if t:IsA("Tool") and (t:GetAttribute("ItemId") == id or t:GetAttribute("MedKind") == id) then
				n += 1
			end
		end
	end
	return n
end
check("has_axe_tool", toolCount("IronAxe") == 1)
local ev = Instance.new("BoolValue")
ev.Name = "ASStoreBox"
ev:SetAttribute("Ready", true)
local ref = Instance.new("ObjectValue")
ref.Name = "Box"
ref.Value = box
ref.Parent = ev
ev.Parent = ReplicatedStorage -- client เปิดหน้าต่างกล่อง
task.wait(4)
-- ใส่ขวานเหล็ก + ผ้าพันแผล 2 + ไม้ 5 ผ่านรีโมตเดียวกับปุ่ม (ทำที่ server ตรงๆ)
check("put_axe", St:Put(player, box, "IronAxe", 1) == 1)
check("put_bandage", St:Put(player, box, "Bandage", 2) == 2)
St:PutAll(player, box)
task.wait(1)
local c = St.Contents(box)
check("box_contents", c.IronAxe == 1 and c.Bandage == 2 and c.Wood == 5, game:GetService("HttpService"):JSONEncode(c))
check("axe_tool_gone", toolCount("IronAxe") == 0 and inv:Count(player, "IronAxe") == 0)
check("bandage_left", inv:Count(player, "Bandage") == 1)
check("no_sack_store", St:Put(player, box, "Sack", 1) == 0 or inv:Count(player, "Sack") == 0)
task.wait(4) -- ภาพ: ขวาน/ผ้าพันแผลอยู่ในกล่อง
check("take_axe", St:Take(player, box, "IronAxe", 1) == 1)
task.wait(1)
check("axe_tool_back", toolCount("IronAxe") == 1 and inv:Count(player, "IronAxe") == 1)
St:TakeAll(player, box)
task.wait(1)
check("bandage_back", inv:Count(player, "Bandage") == 3, tostring(inv:Count(player, "Bandage")))
task.wait(3)
print(string.format("[AS] STORETOOL TOTAL fails=%d", fails))
print("[TEST] DONE storetool")
