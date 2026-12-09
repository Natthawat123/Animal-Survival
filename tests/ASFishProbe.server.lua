--[[ ASFishProbe (server) — build_rbxlx.py --fishprobe · พาไปริมน้ำ ให้เบ็ด + วางปลาดิบ/ปลาย่าง แล้ว client ถือ/เหวี่ยง/ดึง/ถ่ายภาพ ]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
if not ReplicatedStorage:FindFirstChild("ASFishProbe") then
	return
end
local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
repeat
	task.wait(1)
until player:GetAttribute("InRun") and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
task.wait(3)
local ctx = require(game:GetService("ServerScriptService").Server.RejoinService).ctx
player:SetAttribute("TestGod", true)
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { workspace.Terrain }
params.IgnoreWater = false
local function down(x, z)
	return workspace:Raycast(Vector3.new(x, 800, z), Vector3.new(0, -1200, 0), params)
end
local camp = ctx.CampPosition
local water, land
for r = 80, 2000, 30 do
	for a = 0, 47 do
		local ang = a / 48 * math.pi * 2
		local res = down(camp.X + math.cos(ang) * r, camp.Z + math.sin(ang) * r)
		if res and res.Material == Enum.Material.Water then
			-- เดินกลับหาแคมป์จนเจอฝั่ง (ไม่ใช่น้ำ)
			local dir = (camp - res.Position) * Vector3.new(1, 0, 1)
			dir = dir.Unit
			for s = 4, 40, 3 do
				local p = res.Position + dir * s
				local g = down(p.X, p.Z)
				if g and g.Material ~= Enum.Material.Water and g.Position.Y > res.Position.Y - 1 and g.Position.Y < res.Position.Y + 6 then
					water, land = res.Position - dir * 10, g.Position
					break
				end
			end
		end
		if land then
			break
		end
	end
	if land then
		break
	end
end
print("[AS] FISH water", water, "land", land)
if not land then
	print("[TEST] DONE fish (no water)")
	return
end
ctx.Services.DevService:Teleport(player, land + Vector3.new(0, 3, 0))
task.wait(1.5)
local look = Vector3.new(water.X, land.Y + 3, water.Z)
player.Character:PivotTo(CFrame.lookAt(land + Vector3.new(0, 3, 0), look))
ctx.Services.InventoryService:Add(player, "FishingRod", 1, true)
local cf = player.Character:GetPivot()
ctx.Services.DropService:Spawn("RawFish", 1, (cf * CFrame.new(-3, 0, -3)).Position, { Spread = 0, Fling = 0 })
ctx.Services.DropService:Spawn("CookedFish", 1, (cf * CFrame.new(3, 0, -3)).Position, { Spread = 0, Fling = 0 })
ReplicatedStorage:SetAttribute("FishGo", true)
task.wait(55) -- client ตั้ง attribute แล้วไม่ส่งมาเซิร์ฟเวอร์ -> รอเวลาแทน
print("[AS] FISH sack RawFish", ctx.Services.InventoryService:Count(player, "RawFish"))
print("[TEST] DONE fish")
