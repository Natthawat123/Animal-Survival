--[[ ASBiomeProbe (server) — build_rbxlx.py --biomeprobe · ไล่สภาพอากาศเฉพาะไบโอมทั้ง 12 แบบ + ที่ทำยา/ยา 4 ขวด ]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local flag = ReplicatedStorage:FindFirstChild("ASBiomeProbe")
if not flag then
	return
end
local Config = require(ReplicatedStorage.Shared.Config)
task.wait(1)
Config.DayLength = 900
Config.BiomeWeather.Enabled = false
Config.Weather.Enabled = false
Config.BiomeWeather.OrcaEvery = 5
local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
repeat
	task.wait(1)
until player:GetAttribute("InRun") and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
local Server = game:GetService("ServerScriptService").Server
local WS = require(Server.WeatherService)
local BW = require(Server.BiomeWeatherService)
local ctx = BW.ctx
local S = ctx.Services
local st = ctx.State
repeat
	task.wait(1)
until st:GetAttribute("Phase") == "Day"
task.wait(5)
WS:Clear()
BW:StopAll()
-- ตารางจริง 109 วัน: เรียก OnDay ตัวจริงของทั้ง 2 ระบบ (เหมือนตอนเช้าในเกม) แล้วดูว่าวันไหนเกิดอะไร
do
	Config.Weather.Enabled = true
	Config.BiomeWeather.Enabled = true
	WS.runKey, BW.runKey = nil, nil
	local genDays, bioDays, line = {}, { Earth = {}, Water = {}, Air = {}, Fire = {} }, {}
	local anyBio, both = 0, 0
	local savedPlayed = S.DirectorService.played
	for d = 1, 109 do
		-- จำลองตัวคูณ x3 ทุกเช้า: เลขวันกระโดดทีละ 3 แต่วันที่เล่นจริงเดินทีละ 1
		S.DirectorService.played = d - 1
		st:SetAttribute("Night", d * 3)
		local before = table.clone(BW.nextDay)
		WS:OnDay()
		local g = WS.current
		BW:OnDay()
		local got = {}
		for _, el in ipairs({ "Earth", "Water", "Air", "Fire" }) do
			if BW.nextDay[el] ~= before[el] and before[el] ~= nil then
				table.insert(bioDays[el], d)
				table.insert(got, el:sub(1, 2))
			end
		end
		if g then
			table.insert(genDays, d)
		end
		if #got > 0 then
			anyBio += 1
		end
		if g and #got > 0 then
			both += 1
		end
		table.insert(line, d .. ":" .. (g or "-") .. (#got > 0 and ("/" .. table.concat(got, "+")) or ""))
		WS:Clear()
		BW:StopAll()
	end
	local function gaps(list)
		local mn, mx = 999, 0
		for i = 2, #list do
			local gp = list[i] - list[i - 1]
			mn, mx = math.min(mn, gp), math.max(mx, gp)
		end
		return string.format("n=%d gap=%d..%d", #list, mn, mx)
	end
	print("[AS] SCHED general " .. gaps(genDays) .. " days=" .. table.concat(genDays, ","))
	for _, el in ipairs({ "Earth", "Water", "Air", "Fire" }) do
		print("[AS] SCHED " .. el .. " " .. gaps(bioDays[el]) .. " days=" .. table.concat(bioDays[el], ","))
	end
	print(string.format("[AS] SCHED daysWithBiome=%d/109 daysWithGeneral=%d daysBoth=%d", anyBio, #genDays, both))
	print("[AS] SCHED first30 " .. table.concat(line, " ", 1, 30))
	Config.Weather.Enabled = false
	Config.BiomeWeather.Enabled = false
	S.DirectorService.played = savedPlayed
	st:SetAttribute("Night", 1)
	print("[AS] SCHED DONE")
end
local hum = player.Character:FindFirstChildOfClass("Humanoid")
local root = player.Character.HumanoidRootPart
local layout = ctx.Layout
-- บันทึกดาเมจแยกแหล่ง (ดูว่าดาเมจมาจากอากาศจริงไหม)
local dmgLog = {}
local origDamage = S.SurvivalService.Damage
S.SurvivalService.Damage = function(self, p, amount, source, ...)
	local k = tostring(source)
	dmgLog[k] = (dmgLog[k] or 0) + (tonumber(amount) or 0)
	return origDamage(self, p, amount, source, ...)
end
local function logText()
	local t = {}
	for k, v in pairs(dmgLog) do
		table.insert(t, string.format("%s=%.1f", k, v))
	end
	table.clear(dmgLog)
	return table.concat(t, ",")
end

local function drops(id, pos, r)
	local n = 0
	for _, m in ipairs(Workspace.Drops:GetChildren()) do
		if m:GetAttribute("ItemId") == id and (m:GetPivot().Position - pos).Magnitude < r then
			n += 1
		end
	end
	return n
end
local function ground(x, z)
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { Workspace.Terrain }
	local hit = Workspace:Raycast(Vector3.new(x, 600, z), Vector3.new(0, -900, 0), rp)
	return hit and hit.Position or Vector3.new(x, layout:HeightAt(x, z), z)
end

local CASES = {
	{ "Fire", "AshRain", 8 }, { "Fire", "Volcano", 13 }, { "Fire", "FireStorm", 10 },
	{ "Water", "LowTide", 8 }, { "Water", "HighTide", 12 }, { "Water", "SeaStorm", 13 },
	{ "Air", "BlueLightning", 12 }, { "Air", "Blizzard", 10 }, { "Air", "Tornado", 10 },
	{ "Earth", "Spores", 24 }, { "Earth", "DustStorm", 8 }, { "Earth", "Earthquake", 9 },
}
local only = flag:GetAttribute("Only")
for _, c in ipairs(CASES) do
	local el, id, t = c[1], c[2], c[3]
	if only and not tostring(only):find(id) then
		continue
	end
	local site = layout.Sites[el]
	if player:GetAttribute("Downed") then
		S.SurvivalService:Revive(player, 1)
		task.wait(1)
	end
	local spot = id == "LowTide" and BW:SpotNear(el, Vector3.new(site.X, 0, site.Z), 20, 600, function(h)
		return h > layout.WaterLevel + 1 and h < layout.WaterLevel + 8
	end) or BW:SpotNear(el, Vector3.new(site.X, 0, site.Z), 150, 300) or BW:SpotNear(el, Vector3.new(site.X, 0, site.Z), 60, 200)
	if not spot then
		print("[AS] BIOME", id, "NO SPOT")
		continue
	end
	root.CFrame = CFrame.new(spot + Vector3.new(0, 4, 0))
	root.AssemblyLinearVelocity = Vector3.zero
	task.wait(1.5)
	hum.Health = hum.MaxHealth
	local base = root.Position
	local wet0 = 0
	for _, a in ipairs(S.AnimalService:All()) do
		if a.Info and a.Info.Aquatic then
			wet0 += 1
		end
	end
	BW:StartEvent(el, id, 120)
	flag:SetAttribute("Step", id)
	local e = BW.active[el]
	local rabbits, wall = {}, nil
	if id == "FireStorm" or id == "Tornado" then
		for _, p in ipairs(e.Parts) do
			local g = ground(base.X + 16, base.Z)
			p.CFrame = CFrame.new(g + Vector3.new(0, 30, 0))
			p:SetAttribute("Target", base)
		end
		if id == "Tornado" then
			for i = 1, 3 do
				local g = ground(base.X + 16 + i, base.Z + i)
				local a = S.AnimalService:Spawn("SkyLynx", g + Vector3.new(0, 2, 0), { Kind = "Wild" })
				table.insert(rabbits, a)
			end
		end
	elseif id == "Earthquake" then
		local g = ground(base.X + 12, base.Z)
		wall = S.BuildingService:Spawn("LogWall", CFrame.new(g + Vector3.new(0, 5, 0)), 300, 300, player.UserId)
	end
	local guard = (id == "HighTide" or id == "Tornado")
	if guard then
		-- ออร์กา/สัตว์กัด ไม่ใช่ดาเมจอากาศ: กันตัวละครล้ม
		task.spawn(function()
			local t0 = os.clock()
			while os.clock() - t0 < t do
				hum.Health = hum.MaxHealth
				task.wait(0.2)
			end
		end)
	end
	task.wait(t)
	local hpAfter = hum.Health
	local extra = ""
	if id == "Blizzard" then
		-- ไฟใกล้ตัว = อุ่น ไม่หนาว
		local lamp = S.BuildingService:Spawn("Lantern", CFrame.new(ground(root.Position.X + 4, root.Position.Z) + Vector3.new(0, 4.5, 0)), 120, 120, player.UserId)
		task.wait(1.5)
		hum.Health = hum.MaxHealth
		task.wait(7)
		extra = string.format(" warmHp=%.1f warm=%s", hum.Health, tostring(player:GetAttribute("BWWarm")))
		lamp:Destroy()
	elseif id == "Tornado" then
		local dead = 0
		for _, a in ipairs(rabbits) do
			if a and a.Dead then
				dead += 1
			end
		end
		extra = " rabbitsDead=" .. dead .. "/" .. #rabbits
	elseif id == "Earthquake" and wall then
		extra = string.format(" wallHp=%s/300 quakeAt=%s", tostring(wall:GetAttribute("Health")), tostring(st:GetAttribute("BW_QuakeAt")))
	elseif id == "HighTide" then
		local wet = 0
		for _, a in ipairs(S.AnimalService:All()) do
			if a.Info and a.Info.Aquatic then
				wet += 1
			end
		end
		extra = string.format(" aquatic %d->%d", wet0, wet)
		for _, a in ipairs(S.AnimalService:All()) do
			if a.Info and a.Info.Aquatic and not a.Dead then
				S.AnimalService:TakeDamage(a, 1e6, nil, { Silent = true })
			end
		end
	elseif id == "FireStorm" or id == "Tornado" then
		extra = " twisters=" .. #e.Parts
	end
	local p = root.Position
	print(string.format("[AS] BIOME %s/%s biomeAt=%s hp=%.1f/%d attr=%s pearl=%d ember=%d feather=%d shroom=%d iron=%d coal=%d%s",
		el, id, tostring(layout:BiomeAt(p.X, p.Z)), hpAfter, hum.MaxHealth, tostring(st:GetAttribute("BW_" .. el)),
		drops("TidePearl", p, 220), drops("EmberShard", p, 60), drops("GaleFeather", p, 140), drops("GlowShroom", p, 120),
		drops("Iron", p, 60), drops("Coal", p, 60), extra .. " dmg[" .. logText() .. "]"))
	BW:StopEvent(el)
	for _, a in ipairs(rabbits) do
		if a and not a.Dead and a.Model then
			a.Model:Destroy()
		end
	end
	if wall then
		wall:Destroy()
	end
	task.wait(1)
end

-- ที่ทำยา + ยา
if player:GetAttribute("Downed") then
	S.SurvivalService:Revive(player, 1)
	task.wait(1)
end
print("[AS] BIOME state inRun=" .. tostring(player:GetAttribute("InRun")) .. " phase=" .. tostring(st:GetAttribute("Phase")))
local camp = ctx.CampPosition
root.CFrame = CFrame.new(camp + Vector3.new(14, 4, 6))
task.wait(1)
local g = ground(camp.X + 14, camp.Z + 14)
local stand = S.BuildingService:Spawn("BrewStand", CFrame.new(g + Vector3.new(0, 2.5, 0)), 200, 200, player.UserId)
local prompts = 0
for _, d in ipairs(stand:GetDescendants()) do
	if d:IsA("ProximityPrompt") then
		prompts += 1
	end
end
local inv = S.InventoryService
inv:Add(player, "GlowShroom", 8, true)
inv:Add(player, "Berries", 2, true)
inv:Add(player, "CookedMeat", 1, true)
inv:Add(player, "Coal", 1, true)
inv:Add(player, "Bone", 1, true)
local res = {}
for _, r in ipairs({ "SwiftPotion", "RegenPotion", "SightPotion", "WardPotion" }) do
	table.insert(res, r .. "=" .. tostring(S.BrewService:Brew(player, r)) .. "/" .. inv:Count(player, r))
end
local failNoMat = S.BrewService:Brew(player, "SwiftPotion")
print("[AS] BREW prompts=" .. prompts .. " " .. table.concat(res, " ") .. " noMat=" .. tostring(failNoMat) .. " shroomLeft=" .. inv:Count(player, "GlowShroom"))
flag:SetAttribute("Step", "Brew")
task.wait(4)
hum.Health = hum.MaxHealth * 0.5
local hp0 = hum.Health
for _, r in ipairs({ "SwiftPotion", "RegenPotion", "SightPotion", "WardPotion" }) do
	S.SurvivalService:UseItem(player, r)
end
task.wait(5)
local hp1 = hum.Health
local now = Workspace:GetServerTimeNow()
local function left(k)
	return math.floor((player:GetAttribute("Potion_" .. k) or 0) - now)
end
-- ยาป้องกัน: โดน 10 = ลดเหลือ 8
local before = hum.Health
S.SurvivalService:Damage(player, 10, "Test")
print(string.format("[AS] POTION regen %.1f->%.1f swift=%ds regen=%ds sight=%ds ward=%ds wardHit=%.1f (expect 8)", hp0, hp1, left("Swift"), left("Regen"), left("Sight"), left("Ward"), before - hum.Health))
flag:SetAttribute("Step", "Potion")
task.wait(4)
-- ยามองกลางคืน: ถ่ายตอนกลางคืน
st:SetAttribute("Phase", "Night")
task.wait(5)
flag:SetAttribute("Step", "SightNight")
task.wait(6)
-- ตารางสุ่ม 40 วัน (สูตรเดียวกับ OnDay: พัก 4-6 วัน · วันละไม่เกิน 2 ไบโอม)
local c = Config.BiomeWeather
local rng = Random.new(11)
local nextDay, log = {}, {}
for _, el in ipairs({ "Earth", "Water", "Air", "Fire" }) do
	nextDay[el] = 1 + rng:NextInteger(c.FirstMin, c.FirstMax)
end
for d = 1, 40 do
	local got = {}
	for _, el in ipairs({ "Earth", "Water", "Air", "Fire" }) do
		if #got < c.MaxPerDay and d >= nextDay[el] then
			nextDay[el] = d + rng:NextInteger(c.GapMin, c.GapMax)
			table.insert(got, el:sub(1, 2))
		end
	end
	if #got > 0 then
		table.insert(log, d .. ":" .. table.concat(got, "+"))
	end
end
print("[AS] BIOME schedule " .. table.concat(log, " "))
print("[TEST] DONE biomeprobe")
