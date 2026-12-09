--[[ ASBrewProbe (client) — ภาพหม้อปรุงยา + หน้าต่างปรุงยา ]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
if not ReplicatedStorage:FindFirstChild("ASBrewProbe") then
	return
end
local RunService = game:GetService("RunService")
local cam = workspace.CurrentCamera
local view
RunService:BindToRenderStep("BrewProbeCam", Enum.RenderPriority.Camera.Value + 2, function()
	if view then
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = view
	end
end)
local at = ReplicatedStorage:WaitForChild("BrewShotAt", 900).Value
view = CFrame.lookAt(at + Vector3.new(7, 6, 9), at + Vector3.new(0, 2.5, 0))
task.wait(2.5)
print("[SHOT] brew_stand")
task.wait(3)
print("[SHOT] brew_window")
task.wait(2)
print("[SHOT] brew_after")
for _, g in ipairs(game:GetService("Players").LocalPlayer.PlayerGui:GetChildren()) do
	if g:IsA("ScreenGui") then
		g.Enabled = false
	end
end
view = CFrame.lookAt(at + Vector3.new(6, 5, 8), at + Vector3.new(0, 2.5, 0))
local st = workspace:FindFirstChild("Structures")
for _, m in ipairs(st and st:GetChildren() or {}) do
	if m.Name == "BrewStand" then
		local p = m:GetPivot().Position
		at = p
		view = CFrame.lookAt(p + Vector3.new(6, 5, 8), p + Vector3.new(0, 2.5, 0))
	end
end
task.wait(1.5)
print("[AS] BREWPROBE cam=" .. tostring(cam.CFrame.Position) .. " type=" .. tostring(cam.CameraType) .. " at=" .. tostring(at))
print("[SHOT] brew_stand_clean")
