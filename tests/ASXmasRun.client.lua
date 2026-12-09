--[[ ASXmasRun (client) — ถ่ายภาพ: แถวกล่องคริสต์มาส / แคมป์แต่งคริสต์มาส / กล่องเพชรในโถงหมู่บ้านชนเผ่า ]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local flag = ReplicatedStorage:FindFirstChild("ASXmasRun")
if not flag then
	return
end
local LP = Players.LocalPlayer
local cam = Workspace.CurrentCamera
-- โถงหัวหน้าหมู่บ้าน: ดูฝากล่องชนเผ่า + กล่องเพชรเด้งเปิด
repeat
	task.wait(0.2)
until flag:GetAttribute("HallCam")
for _, g in ipairs(LP.PlayerGui:GetChildren()) do
	if g:IsA("ScreenGui") then
		g.Enabled = false
	end
end
cam.CameraType = Enum.CameraType.Scriptable
local hc, ha = flag:GetAttribute("HallCam"), flag:GetAttribute("HallAt")
cam.CFrame = CFrame.lookAt(ha + (hc - ha).Unit * 10 + Vector3.new(0, 1.5, 0), ha)
repeat
	task.wait()
until flag:GetAttribute("Opened")
task.wait(0.6)
print("[SHOT] xr_lid_mid")
task.wait(3)
print("[SHOT] xr_lid_open")
task.wait(1.5)
repeat
	task.wait(0.5)
until flag:GetAttribute("Ready")
task.wait(3)
for _, g in ipairs(LP.PlayerGui:GetChildren()) do
	if g:IsA("ScreenGui") then
		g.Enabled = false
	end
end
local function shot(name, from, at)
	cam.CameraType = Enum.CameraType.Scriptable
	cam.CFrame = CFrame.lookAt(from, at)
	task.wait(2.5)
	print("[SHOT] " .. name)
	task.wait(1.5)
end
local V = Vector3.new
local row = flag:GetAttribute("Row")
if false and row then
	shot("xr_row_closed", row + V(-20, 7, -26), row + V(-20, 2, 0))
	shot("xr_row_tribe", row + V(28, 10, -24), row + V(28, 3, 0))
end
local camp = flag:GetAttribute("Camp")
if false and camp then
	shot("xr_camp_high", camp + V(40, 46, 62), camp)
	shot("xr_camp_low", camp + V(-6, 8, 30), camp + V(-20, 0, -40))
end
local trm = Workspace:FindFirstChild("Trader", true)
local head = nil
if head then
	shot("xr_trader", (head.CFrame * CFrame.new(0.8, 0.4, -4.5)).Position, head.Position + V(0, 0.4, 0))
	shot("xr_trader_side", (head.CFrame * CFrame.new(4.5, 0.6, -0.5)).Position, head.Position + V(0, 0.4, 0))
end
cam.CameraType = Enum.CameraType.Custom
print("[TEST] DONE xmasrun")
