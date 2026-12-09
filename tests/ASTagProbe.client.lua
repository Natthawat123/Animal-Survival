--[[ ASTagProbe (client) — ถ่ายป้ายบนหัวจากระยะกล้องใกล้/กลาง/ไกล (มุมกล้องผู้เล่นปกติ) ]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local flag = ReplicatedStorage:FindFirstChild("ASTagProbe")
if not flag then
	return
end
repeat
	task.wait(0.5)
until flag:GetAttribute("Ready")
task.wait(3)
local player = Players.LocalPlayer
local root = player.Character:WaitForChild("HumanoidRootPart")
local cam = workspace.CurrentCamera
cam.CameraType = Enum.CameraType.Scriptable
for _, g in ipairs(player.PlayerGui:GetChildren()) do
	if g:IsA("ScreenGui") then
		g.Enabled = false
	end
end
-- เลือกทิศกล้องที่โล่ง (ไม่มีกำแพงบังในระยะ 30)
local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Exclude
rp.FilterDescendantsInstances = { player.Character, workspace:FindFirstChild("TagDummy1"), workspace:FindFirstChild("TagDummy2") }
local look, bestFree = root.CFrame.LookVector, -1
for k = 0, 15 do
	local a = math.rad(k * 22.5)
	local dir = Vector3.new(math.cos(a), 0, math.sin(a))
	local from = root.Position + Vector3.new(0, 1.5, 0)
	local hit = workspace:Raycast(from, (-dir * 30 + Vector3.new(0, 12, 0)), rp)
	local free = hit and (hit.Position - from).Magnitude or 99
	if free > bestFree then
		bestFree, look = free, dir
	end
end
for _, d in ipairs({ 8, 12, 18, 25 }) do
	local at = root.Position + Vector3.new(0, 1.5, 0)
	cam.CFrame = CFrame.lookAt(at - look * d + Vector3.new(0, d * 0.45, 0), at)
	task.wait(1.5)
	print("[SHOT] tag_dist" .. d)
	task.wait(2)
end
print("[TEST] DONE tagprobe")
