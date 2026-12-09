--[[ ASZoneProbe (client) — เข้าโหมดสร้าง แล้วถ่ายเส้นขอบเขตแคมป์ (สี่เหลี่ยม) จากมุมสูง ]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
if not ReplicatedStorage:FindFirstChild("ASZoneProbe") then
	return
end
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
ReplicatedStorage:WaitForChild("ZoneShotGo", 900)
local state = ReplicatedStorage:FindFirstChild("GameState") or workspace:FindFirstChild("GameState")
local Menus = require(Players.LocalPlayer.PlayerScripts:WaitForChild("Client"):WaitForChild("Menus"))
task.wait(1)
Menus.StartBuild("LogWall")
local cam = workspace.CurrentCamera
local camp = Vector3.zero
for _, s in ipairs({ ReplicatedStorage, workspace }) do
	for _, d in ipairs(s:GetChildren()) do
		if typeof(d:GetAttribute("CampPos")) == "Vector3" then
			camp = d:GetAttribute("CampPos")
		end
	end
end
local view
RunService:BindToRenderStep("ZoneProbeCam", Enum.RenderPriority.Camera.Value + 1, function()
	if view then
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = view
	end
end)
view = CFrame.lookAt(camp + Vector3.new(0, 190, 70), camp)
task.wait(3)
print("[AS] ZONEPROBE zone_drawn=" .. tostring(workspace.CurrentCamera:FindFirstChild("BuildZone") ~= nil))
print("[SHOT] zone_top")
task.wait(2)
view = CFrame.lookAt(camp + Vector3.new(-40, 30, 110), camp + Vector3.new(30, 0, 0))
task.wait(2)
print("[SHOT] zone_side")
