--[[ ASSkyProbe (server) — build_rbxlx.py --skyprobe · ปราสาทประภาคารลอยฟ้า: ฉากเปิด · ประตู · ดันเจี้ยนชั้น 1 (มอน/คริสตัลเพชร/บอส/หีบ) ]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
if not ReplicatedStorage:FindFirstChild("ASSkyProbe") then
	return
end
local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
repeat
	task.wait(1)
until player:GetAttribute("InRun") and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
task.wait(3)
local ctx = require(game:GetService("ServerScriptService").Server.RejoinService).ctx
local S = ctx.Services
local Items = require(ReplicatedStorage.Shared.Items)
local SKY = S.SkyLighthouseService
player:SetAttribute("TestGod", true)
local function shot(name, cf, wait)
	ReplicatedStorage:SetAttribute("SkyCam", cf)
	ReplicatedStorage:SetAttribute("SkyShot", name)
	task.wait(wait or 2.6)
end
-- ฉากเปิด (เรียกตรง: เหมือนกองไฟถึงเลเวล 5)
task.spawn(function()
	SKY:Spawn(true)
end)
repeat
	task.wait(0.2)
until SKY.entry
print(string.format("[AS] SKY spot=%s island=%s parts=%d lamp=%s entry=%s pin=%s", tostring(SKY.spot), tostring(SKY.island and SKY.island.Name), SKY.island and #SKY.island:GetDescendants() or 0, tostring(SKY.summit), tostring(SKY.entry), tostring(ctx.State:GetAttribute("Event_Lighthouse"))))
local biome = select(2, ctx.Layout:HeightAt(SKY.spot.X, SKY.spot.Z))
print(string.format("[AS] SKY biome=%s distFromCamp=%.0f", tostring(biome), (SKY.spot * Vector3.new(1, 0, 1)).Magnitude))
task.wait(1)
local tc = os.clock()
for _, t in ipairs({ 1.8, 3.8, 6.8, 9.2, 11.4, 14.2, 16.4 }) do
	while os.clock() - tc < t do
		task.wait(0.05)
	end
	ReplicatedStorage:SetAttribute("SkyCam", "keep")
	ReplicatedStorage:SetAttribute("SkyShot", "sky_cine_" .. t)
end
repeat
	task.wait(0.2)
until SKY.island and SKY.summit
task.wait(3)
-- มองเกาะจากไกล + ประตูบนพื้น
local spot = SKY.spot
local cf, size = CFrame.new(SKY.islandBase + Vector3.new(0, 40, 0)), Vector3.new(240, 300, 240)
local away = (Vector3.zero - spot) * Vector3.new(1, 0, 1)
away = away.Magnitude > 1 and away.Unit or Vector3.xAxis
S.DevService:Teleport(player, SKY.gateFront + away * 30 + Vector3.new(0, 4, 0))
task.wait(4)
do -- ตรวจ Terrain แต่ละชั้น (พื้นหญ้ามีจริงไหม)
	local B = SKY.islandBase
	for i, h in ipairs({ 0, 42, 78, 106 }) do
		local r = 112 * ({ 1, 0.74, 0.52, 0.32 })[i] * 0.6
		local p = B + Vector3.new(r, h, 0)
		local mats = workspace.Terrain:ReadVoxels(Region3.new(p - Vector3.new(2, 2, 2), p + Vector3.new(2, 2, 2)):ExpandToGrid(4), 4)
		print(string.format("[AS] SKY floor%d mat=%s", i, tostring(mats[1][1][1])))
	end
end
for i, a in ipairs({ 0, 1.6, 3.2, 4.7 }) do
	local d = Vector3.new(math.cos(a), 0, math.sin(a))
	shot("sky_orbit" .. i, CFrame.lookAt(SKY.islandBase + d * 280 + Vector3.new(0, 110, 0), SKY.islandBase + Vector3.new(0, 55, 0)))
end
shot("sky_deck", CFrame.lookAt(SKY.islandBase + Vector3.new(60, 30, 70), SKY.islandBase + Vector3.new(0, 20, 0)))
shot("sky_far", CFrame.lookAt(cf.Position + away * 420 + Vector3.new(0, -20, 0), cf.Position))
shot("sky_far2", CFrame.lookAt(cf.Position + away * 260 + Vector3.new(120, 120, 0), cf.Position + Vector3.new(0, 30, 0)))
shot("sky_top", CFrame.lookAt(SKY.islandBase + away * 70 + Vector3.new(30, 175, 0), SKY.islandBase + Vector3.new(0, 150, 0)))
shot("sky_gate", CFrame.lookAt(SKY.gateFront + away * 46 + Vector3.new(14, 14, 0), SKY.gateFront + Vector3.new(0, 40, 0)))
shot("sky_summit", CFrame.lookAt(SKY.summit + away * 90 + Vector3.new(30, 0, 0), SKY.summit - Vector3.new(0, 30, 0)))
-- เข้าดันเจี้ยน
S.PortalService:Teleport(player, SKY.entry, SKY.entryLook, Color3.new(0, 1, 1), false)
task.wait(6)
local F = SKY.frame
shot("sky_hall", CFrame.lookAt((F * CFrame.new(0, 14, 168)).Position, (F * CFrame.new(0, 6, 120)).Position))
local d0 = player:GetAttribute("Diamonds") or 0
for i, rp in ipairs({ Vector3.new(0, 4, 62), Vector3.new(34, 4, -34), Vector3.new(0, 4, -140) }) do
	S.DevService:Teleport(player, (F * CFrame.new(rp + Vector3.new(0, 0, 20))).Position)
	task.wait(4)
	local st = SKY.rooms[i + 1]
	local my = (st and st.Members[1] and st.Members[1].Root) and st.Members[1].Root.Position.Y or -1
	print(string.format("[AS] SKY room%d mobs=%d mobY=%.1f floorY=%d", i, st and #st.Members or -1, my, 4600))
	shot("sky_room" .. i, CFrame.lookAt((F * CFrame.new(rp + Vector3.new(-18, 16, 40))).Position, (F * CFrame.new(rp)).Position))
end
-- ทุบคริสตัล -> เพชร
local nodes = SKY.dungeon:FindFirstChild("Crystals")
local node = nodes and nodes:GetChildren()[1]
if node then
	S.DevService:Teleport(player, node:GetPivot().Position + Vector3.new(0, 3, 6))
	task.wait(1.5)
	local n = 0
	while not node:GetAttribute("Depleted") and n < 60 do
		S.ResourceService:Hit(player, node, Items.Tools.Pickaxe)
		n += 1
	end
	task.wait(0.5)
	print(string.format("[AS] SKY crystal hits=%d depleted=%s diamonds %d->%d", n, tostring(node:GetAttribute("Depleted")), d0, player:GetAttribute("Diamonds") or 0))
end
-- ฆ่าบอส -> หีบ
local bst = SKY.rooms[4]
for _, a in ipairs(bst and bst.Members or {}) do
	S.AnimalService:Kill(a, player)
end
task.wait(2.5)
local d1 = player:GetAttribute("Diamonds") or 0
S.DevService:Teleport(player, SKY.chestPos + Vector3.new(0, 3, 10))
task.wait(1.5)
SKY:OpenTreasure(player)
task.wait(1.5)
local drops = 0
for _, d in ipairs(workspace:GetDescendants()) do
	if d:IsA("Model") and d.Name:sub(1, 5) == "Drop_" and (d:GetPivot().Position - SKY.chestPos).Magnitude < 25 then
		drops += 1
	end
end
print(string.format("[AS] SKY boss dead=%s prompt=%s diamonds %d->%d chestDrops=%d", tostring(SKY.bossDead), tostring(SKY.chestPrompt.Enabled), d1, player:GetAttribute("Diamonds") or 0, drops))
shot("sky_chest", CFrame.lookAt(SKY.chestPos + Vector3.new(14, 12, 22), SKY.chestPos))
-- กลับออกมา
S.PortalService:Teleport(player, SKY.gateFront + Vector3.new(0, 3, 0), SKY.spot, Color3.new(0, 1, 1), true)
task.wait(5)
local r = player.Character.HumanoidRootPart
print(string.format("[AS] SKY back y=%.1f groundY=%.1f", r.Position.Y, SKY.gateFront.Y))
print("[TEST] DONE skyprobe")
