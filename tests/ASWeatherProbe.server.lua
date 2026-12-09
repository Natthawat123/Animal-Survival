--[[ ASWeatherProbe (server) — build_rbxlx.py --weatherprobe · ไล่สภาพอากาศทุกแบบ + เช็กดาเมจลูกเห็บ/ฟ้าผ่า + รุ้ง ]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local flag = ReplicatedStorage:FindFirstChild("ASWeatherProbe")
if not flag then
	return
end
local Config = require(ReplicatedStorage.Shared.Config)
task.wait(1)
Config.DayLength = 900 -- กลางวันยาวพอให้เทสครบ
local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
repeat
	task.wait(1)
until player:GetAttribute("InRun") and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
local Server = game:GetService("ServerScriptService").Server
local WS = require(Server.WeatherService)
local EV = require(Server.EventService)
local st = WS.ctx.State
repeat
	task.wait(1)
until st:GetAttribute("Phase") == "Day"
task.wait(6)
local hum = player.Character:FindFirstChildOfClass("Humanoid")
local root = player.Character.HumanoidRootPart
-- ไปยืนที่โล่งนอกแคมป์ (ลูกเห็บ/ฟ้าผ่าโดนได้)
local spot = EV:FindSpot(150, 260, 12)
print("[AS] WEATHER spot", spot)
if spot then
	root.CFrame = CFrame.new(spot + Vector3.new(0, 4, 0))
end
task.wait(3)
local LIST = flag:FindFirstChild("Only") and { "Drizzle", "Heat", "Hail", "Storm" } or { "Clear", "Drizzle", "Fog", "Wind", "Heat", "Hail", "Storm" }
for _, id in ipairs(LIST) do
	hum.Health = hum.MaxHealth
	WS:Set(id)
	flag:SetAttribute("Step", id)
	if id == "Storm" then
		task.delay(5.3, function()
			WS:Strike(WS.token) -- ให้ภาพติดวงแดงเตือน
		end)
	end
	local t = id == "Storm" and 24 or (id == "Hail" and 12 or 11)
	task.wait(t)
	print(string.format("[AS] WEATHER %s hp=%.1f/%d shelter=%s fuelMult=%.2f hunger=%.2f", id, hum.Health, hum.MaxHealth,
		tostring(player:GetAttribute("WeatherShelter")), WS:FuelMult(), WS:HungerMult(player)))
end
-- ลูกเห็บตอนอยู่ในแคมป์ = ปลอดภัย
root.CFrame = CFrame.new(WS.ctx.CampPosition + Vector3.new(8, 4, 8))
hum.Health = hum.MaxHealth
WS:Set("Hail")
task.wait(8)
print(string.format("[AS] WEATHER HailInCamp hp=%.1f/%d shelter=%s", hum.Health, hum.MaxHealth, tostring(player:GetAttribute("WeatherShelter"))))
-- รุ้ง
WS:Set("Drizzle")
WS.current = nil
st:SetAttribute("Weather", nil)
WS:Rainbow(WS.token)
print("[AS] WEATHER rainbow at", st:GetAttribute("Event_Rainbow"), WS.rainbowChest and WS.rainbowChest:GetFullName())
flag:SetAttribute("Step", "Rainbow")
task.wait(8)
-- จำลองตารางวัน 40 วัน (สูตรเดียวกับ OnDay)
local rng, last, days = Random.new(7), 1, {}
for d = 1, 40 do
	local gap = d - last
	if gap >= Config.Weather.MaxGap or (gap >= Config.Weather.MinGap and rng:NextNumber() < Config.Weather.ChanceAtMin) then
		last = d
		table.insert(days, d)
	end
end
print("[AS] WEATHER schedule days: " .. table.concat(days, ","))
print("[TEST] DONE weatherprobe")
