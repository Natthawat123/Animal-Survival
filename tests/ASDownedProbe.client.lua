--[[ ASDownedProbe (client) — กล้องถ่ายป้ายคนล้ม ใกล้/ไกล ]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
if not ReplicatedStorage:FindFirstChild("ASDownedProbe") then
	return
end
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local cam = workspace.CurrentCamera
local view
RunService:BindToRenderStep("DownProbeCam", Enum.RenderPriority.Camera.Value + 2, function()
	if view then
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = view
	end
end)
local shot = ReplicatedStorage:WaitForChild("DownShot", 900)
local function go(v)
	local root = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local p = root.Position
	if v == "near" then
		view = CFrame.lookAt(p + Vector3.new(10, 7, 14), p + Vector3.new(0, 3, 0))
	else
		view = CFrame.lookAt(p + Vector3.new(120, 45, 160), p)
	end
	-- ซ่อนหน้าจอ (ทีมล้มหมด -> แผงชุบทับป้าย) ให้เห็นป้ายในโลกชัดๆ
	for _, g in ipairs(Players.LocalPlayer.PlayerGui:GetChildren()) do
		if g:IsA("ScreenGui") then
			g.Enabled = false
		end
	end
	task.wait(1.5)
	local m = workspace.Terrain:FindFirstChild("DownedMarker")
	local st = m and m:FindFirstChildWhichIsA("BillboardGui")
	local texts = {}
	for _, d in ipairs(st and st:GetDescendants() or {}) do
		if d:IsA("TextLabel") then
			table.insert(texts, d.Text)
		end
	end
	print("[AS] DOWNPROBE " .. v .. " marker=" .. tostring(m ~= nil) .. " text=" .. table.concat(texts, " | "))
	print("[SHOT] down_" .. v)
end
go(shot.Value)
shot.Changed:Connect(go)
