--[[ ASBrewProbe (server) — build_rbxlx.py --brewprobe [--lang=th]
	หม้อปรุงยาใหม่: วางหม้อ -> ปุ่มเดียว -> หน้าต่างเลือกยา -> ปรุงแล้วได้ขวดยา + ถ่ายภาพหม้อ/หน้าต่าง
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
if not ReplicatedStorage:FindFirstChild("ASBrewProbe") then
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
local inv = S.InventoryService
local camp = ctx.CampPosition
local fails = 0
local function check(name, ok, info)
	if not ok then
		fails += 1
	end
	print(string.format("[AS] BREWPROBE %s %s %s", ok and "PASS" or "FAIL", name, info or ""))
end
inv:Add(player, "BrewStand", 1, true)
inv:Add(player, "GlowShroom", 4, true)
inv:Add(player, "Berries", 2, true)
local spot = camp + Vector3.new(16, 0, 14)
player.Character:PivotTo(CFrame.new(spot + Vector3.new(0, 4, 8)))
task.wait(0.5)
check("place", S.BuildingService:Place(player, "BrewStand", CFrame.new(spot)) == true)
task.wait(1)
local stand
for _, m in ipairs(workspace.Structures:GetChildren()) do
	if m.Name == "BrewStand" or m:GetAttribute("Kind") == "BrewStand" then
		stand = m
	end
end
check("stand_found", stand ~= nil)
local prompts = {}
for _, d in ipairs(stand and stand:GetDescendants() or {}) do
	if d:IsA("ProximityPrompt") then
		table.insert(prompts, d.Name .. ":" .. d.KeyboardKeyCode.Name)
	end
end
check("one_prompt", #prompts == 1, table.concat(prompts, ","))
local neon = 0
for _, d in ipairs(stand and stand:GetDescendants() or {}) do
	if d:IsA("BasePart") and d.Material == Enum.Material.Neon and d.Transparency < 0.9 then
		neon += 1
	end
end
check("no_neon", neon == 0, "neon=" .. neon)
local sv = Instance.new("Vector3Value")
sv.Name = "BrewShotAt"
sv.Value = spot
sv.Parent = ReplicatedStorage
task.wait(4) -- client ถ่ายภาพหม้อ
local host = stand and stand:FindFirstChild("Pot", true)
ctx.Remotes.Get("Brew"):FireClient(player, "Open", host and host.Position or spot)
task.wait(4) -- client ถ่ายภาพหน้าต่าง
local before = inv:Count(player, "SwiftPotion") or 0
S.BrewService:Brew(player, "SwiftPotion")
task.wait(0.5)
check("brewed", (inv:Count(player, "SwiftPotion") or 0) == before + 1, "shroom_left=" .. tostring(inv:Count(player, "GlowShroom")))
check("blocked_no_mats", S.BrewService:Brew(player, "RegenPotion") == false)
task.wait(6)
print("[AS] BREWPROBE fails=" .. fails)
print("[TEST] DONE brewprobe")
