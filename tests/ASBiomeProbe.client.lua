--[[ ASBiomeProbe (client) — ถ่ายภาพแต่ละเหตุการณ์ไบโอม + ป้าย + ผลกับตัวละคร ]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local flag = ReplicatedStorage:FindFirstChild("ASBiomeProbe")
if not flag then
	return
end
local LP = Players.LocalPlayer
flag:GetAttributeChangedSignal("Step"):Connect(function()
	local id = flag:GetAttribute("Step")
	for _, g in ipairs(LP.PlayerGui:GetChildren()) do
		if g:IsA("ScreenGui") and g.Name:find("Daily") then
			g.Enabled = false
		end
	end
	task.wait(id == "Spores" and 22 or 5)
	local pill = LP.PlayerGui:FindFirstChild("HUD") and LP.PlayerGui.HUD:FindFirstChild("WeatherPill", true)
	local L = game:GetService("Lighting")
	local atm = L:FindFirstChildOfClass("Atmosphere")
	local blur = Workspace.CurrentCamera:FindFirstChild("SporeBlur")
	local rates = {}
	for _, b in ipairs({ "WeatherRain", "WeatherAir" }) do
		local box = Workspace.CurrentCamera:FindFirstChild(b)
		for _, e in ipairs(box and box:GetChildren() or {}) do
			if e.Rate > 0 then
				table.insert(rates, e.Name .. "=" .. math.floor(e.Rate))
			end
		end
	end
	print(string.format("[AS] BIOME client %s pill=%s speed=%s exp=%.2f dens=%.2f blur=%.1f fx=%s", id,
		pill and pill.Visible and pill:FindFirstChildOfClass("TextLabel").Text or "none", tostring(LP:GetAttribute("WeatherSpeed")),
		L.ExposureCompensation, atm and atm.Density or -1, blur and blur.Size or -1, table.concat(rates, ",")))
	local cam = Workspace.CurrentCamera
	if id == "Brew" then
		local stand
		for _, m in ipairs(Workspace:GetDescendants()) do
			if m:IsA("Model") and m:GetAttribute("Kind") == "BrewStand" then
				stand = m
			end
		end
		if stand then
			cam.CameraType = Enum.CameraType.Scriptable
			local p = stand:GetPivot().Position
			cam.CFrame = CFrame.lookAt(p + Vector3.new(9, 6, 9), p + Vector3.new(0, 2, 0))
			task.wait(0.5)
		end
	end
	print("[SHOT] biome_" .. id)
	if id == "Brew" then
		task.wait(1.5)
		cam.CameraType = Enum.CameraType.Custom
	end
end)
