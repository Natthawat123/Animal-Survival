--[[ ASSkyProbe (client) — ภาพฉากเปิด/เกาะ/ดันเจี้ยน ]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
if not ReplicatedStorage:FindFirstChild("ASSkyProbe") then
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
ReplicatedStorage:GetAttributeChangedSignal("SkyShot"):Connect(function()
	local s = ReplicatedStorage:GetAttribute("SkyShot")
	local cf = ReplicatedStorage:GetAttribute("SkyCam")
	if typeof(cf) == "CFrame" then
		look = cf
	elseif cf == "keep" then
		look = nil -- ฉากคัตซีนคุมกล้องเอง
	else
		look = nil
		cam.CameraType = Enum.CameraType.Custom
	end
	task.wait(1.2)
	print("[SHOT] " .. s)
end)
