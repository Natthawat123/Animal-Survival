--[[ ASXmasProbe (client) â€” à¸–à¹ˆà¸²à¸¢à¸ à¸²à¸žà¸•à¹‰à¸™à¸„à¸£à¸´à¸ªà¸•à¹Œà¸¡à¸²à¸ª + à¸‹à¸²à¸™à¸•à¹‰à¸²: à¸¡à¸¸à¸¡à¸ˆà¸²à¸à¸ˆà¸¸à¸”à¹€à¸à¸´à¸” / à¸«à¸™à¹‰à¸²à¸•à¸£à¸‡ / à¸¡à¸¸à¸¡à¸ªà¸¹à¸‡ ]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local flag = ReplicatedStorage:FindFirstChild("ASXmasProbe")
if not flag then
	return
end
local LP = Players.LocalPlayer
repeat
	task.wait(0.5)
until flag:GetAttribute("Ready")
task.wait(3)
local xm = Workspace:FindFirstChild("Christmas", true)
local pr = xm:FindFirstChild("SantaPrompt")
local cam = Workspace.CurrentCamera
local function shot(name, from, at)
	cam.CameraType = Enum.CameraType.Scriptable
	cam.CFrame = CFrame.lookAt(from, at)
	task.wait(2)
	print("[SHOT] " .. name)
	task.wait(2)
end
local c = pr.Position
local f = pr.CFrame
for _, g in ipairs(LP.PlayerGui:GetChildren()) do
	if g:IsA("ScreenGui") then
		g.Enabled = false
	end
end
shot("xmas_front", (f * CFrame.new(0, 14, -60)).Position, c + Vector3.new(0, 18, 14))
shot("xmas_close", (f * CFrame.new(4, 5, -16)).Position, c + Vector3.new(0, 4, 8))
shot("xmas_high", (f * CFrame.new(-10, 60, -80)).Position, c + Vector3.new(0, 12, 14))
-- คนขายคลาส (ชุดคริสต์มาส)
local npc = Workspace:FindFirstChild("CounselorModel", true)
print("[AS] seller", npc and npc:GetFullName(), npc and npc:GetExtentsSize())
if npc then
	local pv = npc:GetPivot()
	local top = pv.Position + Vector3.new(0, 3, 0)
	shot("seller_front", (pv * CFrame.new(0, 4, -11)).Position, top)
	shot("seller_back", (pv * CFrame.new(0, 4, 11)).Position, top)
	shot("seller_wide", (pv * CFrame.new(6, 9, -26)).Position, top)
end
cam.CameraType = Enum.CameraType.Custom
task.wait(2)
print("[SHOT] xmas_prompt")
task.wait(2)
print("[TEST] DONE xmas")
