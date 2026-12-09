--[[ ASTribeBoxProbe (client) — ภาพกล่อง/ของที่ถือ ]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
if not ReplicatedStorage:FindFirstChild("ASTribeBoxProbe") then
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
ReplicatedStorage:GetAttributeChangedSignal("TBoxShot"):Connect(function()
	local s = ReplicatedStorage:GetAttribute("TBoxShot")
	local cf = ReplicatedStorage:GetAttribute("TBoxCam")
	if typeof(cf) == "CFrame" then
		look = cf
	else
		look = nil
		cam.CameraType = Enum.CameraType.Custom
	end
	task.wait(1.2)
	print("[SHOT] " .. s)
end)
ReplicatedStorage:GetAttributeChangedSignal("TBoxMaskCheck"):Connect(function()
	task.wait(1)
	local char = game:GetService("Players").LocalPlayer.Character
	local mv = char and char:FindFirstChild("MaskVisual")
	local head = char and char:FindFirstChild("Head")
	print("[AS] TBOX client mask exists=" .. tostring(mv ~= nil))
	if mv and head then
		for _, d in ipairs(mv:GetDescendants()) do
			if d:IsA("BasePart") then
				print(string.format("[AS] TBOX client maskpart size=%s dist=%.2f tr=%.2f ltm=%.2f mesh=%s", tostring(d.Size), (d.Position - head.Position).Magnitude, d.Transparency, d.LocalTransparencyModifier, d:IsA("MeshPart") and tostring(d.MeshContent.Uri) or "-"))
			end
		end
	end
end)
