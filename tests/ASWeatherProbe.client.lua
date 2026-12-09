--[[ ASWeatherProbe (client) — ถ่ายภาพแต่ละสภาพอากาศ + ป้ายใต้เข็มทิศ + รุ้ง ]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local flag = ReplicatedStorage:FindFirstChild("ASWeatherProbe")
if not flag then
	return
end
local LP = Players.LocalPlayer
flag:GetAttributeChangedSignal("Step"):Connect(function()
	local id = flag:GetAttribute("Step")
	-- ปิดหน้าต่างที่บังจอ (รางวัลรายวัน ฯลฯ) ยกเว้น HUD
	for _, g in ipairs(LP.PlayerGui:GetChildren()) do
		if g:IsA("ScreenGui") and g.Name ~= "HUD" and g.Name ~= "Backpack" and g.Name:find("Daily") then
			g.Enabled = false
		end
	end
	if id == "Rainbow" then
		task.wait(3)
		local pos = Workspace:FindFirstChild("WeatherRainbow") and Workspace.WeatherRainbow:FindFirstChild("Beacon")
		local cam = Workspace.CurrentCamera
		local char = LP.Character
		if pos and char then
			cam.CameraType = Enum.CameraType.Scriptable
			local from = char:GetPivot().Position + Vector3.new(0, 25, 0)
			local target = pos.Position + Vector3.new(0, 40, 0)
			cam.CFrame = CFrame.lookAt(from + (from - target).Unit * 60, target)
		end
		print("[AS] WEATHER client rainbow parts", Workspace:FindFirstChild("WeatherRainbow") and #Workspace.WeatherRainbow:GetChildren())
		task.wait(1.5)
		print("[SHOT] weather_rainbow")
		task.wait(2)
		cam.CameraType = Enum.CameraType.Custom
		return
	end
	task.wait(id == "Storm" and 6 or 4)
	local pill = LP.PlayerGui:FindFirstChild("HUD") and LP.PlayerGui.HUD:FindFirstChild("WeatherPill", true)
	print(string.format("[AS] WEATHER client %s pill=%s speed=%s stam=%s", id, pill and pill.Visible and pill:FindFirstChildOfClass("TextLabel").Text or "none",
		tostring(LP:GetAttribute("WeatherSpeed")), tostring(LP:GetAttribute("WeatherStamina"))))
	local L = game:GetService("Lighting")
	local g = L:FindFirstChild("ASGrade")
	local atm = L:FindFirstChildOfClass("Atmosphere")
	local rb = Workspace.CurrentCamera:FindFirstChild("WeatherRain")
	local rates = {}
	for _, e in ipairs(rb and rb:GetChildren() or {}) do
		table.insert(rates, e.Name .. "=" .. tostring(e.Rate) .. "/" .. tostring(e.Enabled))
	end
	print(string.format("[AS] WEATHER dbg %s tint=%s exp=%.2f dens=%.2f rainbox=%s cam=%s rates=%s", id, g and tostring(g.TintColor) or "?", L.ExposureCompensation,
		atm and atm.Density or -1, rb and tostring(rb.Position) or "nil", tostring(Workspace.CurrentCamera.CFrame.Position), table.concat(rates, ",")))
	print("[SHOT] weather_" .. id)
end)
