--[[ ASGapProbe (client) — ภาพมุมบนวงกำแพง ]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
if not ReplicatedStorage:FindFirstChild("ASGapProbe") then
	return
end
local cam = workspace.CurrentCamera
local look
RunService.RenderStepped:Connect(function()
	if look then
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = look
	end
end)
local shot = ReplicatedStorage:WaitForChild("GapShot", 600)
if not shot then
	return
end
shot:GetPropertyChangedSignal("Value"):Connect(function()
	local c = shot:GetAttribute("Center")
	look = CFrame.lookAt(c + Vector3.new(0, 95, 55), c)
	task.wait(1)
	print("[SHOT] gap_" .. shot.Value)
end)
