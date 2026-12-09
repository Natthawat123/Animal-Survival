--[[ ASFishProbe (client) — ถือเบ็ด / เหวี่ยง / ปลากิน / ดึงขึ้น / ปลาบนพื้น / หน้าคราฟต์ -> ภาพ fish_* ]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
if not ReplicatedStorage:FindFirstChild("ASFishProbe") then
	return
end
local Client = script.Parent:WaitForChild("Client")
local player = Players.LocalPlayer
local cam = workspace.CurrentCamera
local view
local lookAt = CFrame.new(0, 1, -4)
RunService.RenderStepped:Connect(function()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if view and root then
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = CFrame.lookAt((root.CFrame * view).Position, (root.CFrame * lookAt).Position)
	end
end)
local function shot(name, v, la)
	view = v
	lookAt = la or CFrame.new(0, 1, -4)
	task.wait(0.5)
	print("[SHOT] " .. name)
	task.wait(1.6)
end
repeat
	task.wait(0.3)
until ReplicatedStorage:GetAttribute("FishGo")
task.wait(2)
local char = player.Character
local hum = char:FindFirstChildOfClass("Humanoid")
hum.AutoRotate = false
local rod
for _ = 1, 20 do
	for _, t in ipairs(player.Backpack:GetChildren()) do
		if t:IsA("Tool") and t:GetAttribute("ItemId") == "FishingRod" then
			rod = t
		end
	end
	if rod then
		break
	end
	task.wait(0.3)
end
print("[AS] FISH rod", rod, rod and rod:FindFirstChild("RodTip", true))
hum:EquipTool(rod)
task.wait(1)
shot("fish_hold_side", CFrame.new(7, 2, -1))
shot("fish_hold_front", CFrame.new(3, 2.5, -8))
local g0 = rod.Grip
rod.Grip = g0 * CFrame.Angles(math.rad(55), 0, 0)
task.wait(0.5)
shot("fish_tiltA", CFrame.new(7, 2, -1))
rod.Grip = g0 * CFrame.Angles(math.rad(-55), 0, 0)
task.wait(0.5)
shot("fish_tiltB", CFrame.new(7, 2, -1))
rod.Grip = g0
local Fishing = require(Client:WaitForChild("FishingClient"))
Fishing.Activate(rod)
task.wait(1)
shot("fish_cast", CFrame.new(3, 6, 10), CFrame.new(0, 0, -16))
local t0 = os.clock()
local bite = false
while os.clock() - t0 < 12 do
	local b = workspace:FindFirstChild("FishingBobber")
	local g = b and b:FindFirstChild("Bobber") and b.Bobber:FindFirstChildOfClass("BillboardGui")
	if g and g.Enabled then
		bite = true
		break
	end
	task.wait(0.1)
end
print("[AS] FISH bite", bite)
print("[SHOT] fish_bite")
task.wait(0.3)
Fishing.Activate(rod)
task.wait(1.2)
shot("fish_caught", CFrame.new(3, 6, 10), CFrame.new(0, 0, -16))
shot("fish_drops", CFrame.new(0, 6, 3))
local Menus = require(Client:WaitForChild("Menus"))
pcall(Menus.OpenCraft, true)
task.wait(1.5)
shot("fish_craft", CFrame.new(0, 6, 3))
ReplicatedStorage:SetAttribute("FishDone", true)
