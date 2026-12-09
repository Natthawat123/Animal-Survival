--[[
	WeatherClient — ภาพ/เสียง/ผลของสภาพอากาศฝั่งผู้เล่น (ค่าจาก GameState: Weather / WindDir / Event_Rainbow · WeatherService)
	  - อนุภาครอบกล้อง: ฝน / ลูกเห็บ / ลม+ใบไม้ / หมอก / ฝุ่นร้อน
	  - ปรับแสง (AtmosphereController.WeatherMod): เมฆครึ้ม หมอกหนา โทนร้อน ฟ้าใส
	  - ผลกับตัวละคร (attribute ฝั่งเครื่องตัวเอง -> CombatClient): WeatherSpeed (ฟ้าใส/ลม) · WeatherStamina (ร้อนกลางแจ้ง)
	  - รุ้งกินน้ำ: โค้งรุ้งใหญ่ปักลงที่หีบปลายรุ้ง + ลำแสงชี้ตำแหน่ง
	  - ป้ายอากาศใต้เข็มทิศ (ช่องเดียวกับตัวนับฝูงบุก: ฝูงบุกมีแต่กลางคืน อากาศมีแต่กลางวัน)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local WeatherClient = {}

local player = Players.LocalPlayer
local TEX = {
	Spark = "rbxasset://textures/particles/sparkles_main.dds",
	Smoke = "rbxasset://textures/particles/smoke_main.dds",
	Square = "rbxasset://textures/particles/SquareParticle.png", -- สี่เหลี่ยมขอบคม: บีบเป็นเส้นเม็ดฝน
}
local NS = NumberSequence.new
local NSK = NumberSequenceKeypoint.new

local INFO = {
	Clear = { Icon = "☀️", Name = "Clear Skies", Text = "Move faster", Color = Color3.fromRGB(255, 220, 110) },
	Drizzle = { Icon = "🌧️", Name = "Light Rain", Text = "Fire burns faster · Trees regrow faster", Color = Color3.fromRGB(150, 200, 255) },
	Fog = { Icon = "🌫️", Name = "Thick Fog", Text = "Low visibility · Keep a torch close", Color = Color3.fromRGB(210, 215, 225) },
	Wind = { Icon = "💨", Name = "Strong Wind", Text = "Slow against it · Arrows drift", Color = Color3.fromRGB(200, 240, 255) },
	Heat = { Icon = "🔥", Name = "Heat Wave", Text = "Rest in the shade", Color = Color3.fromRGB(255, 150, 80) },
	Storm = { Icon = "⚡", Name = "Thunderstorm", Text = "Dodge the red circles", Color = Color3.fromRGB(190, 170, 255) },
	Hail = { Icon = "🧊", Name = "Hailstorm", Text = "Get under a roof or tree", Color = Color3.fromRGB(190, 230, 255) },
	-- สภาพอากาศเฉพาะไบโอม (BiomeWeatherService · ทับอากาศทั่วไปเมื่อยืนในไบโอมนั้น)
	AshRain = { Icon = "🌋", Name = "Ash Rain", Text = "Gray skies over the Fire biome", Color = Color3.fromRGB(170, 170, 170) },
	Volcano = { Icon = "🌋", Name = "Eruption", Text = "Dodge falling lava rocks · Craters hold Ember Shards", Color = Color3.fromRGB(255, 110, 50) },
	FireStorm = { Icon = "🔥", Name = "Fire Tornado", Text = "Keep away from the fire twisters", Color = Color3.fromRGB(255, 90, 40) },
	LowTide = { Icon = "🐚", Name = "Low Tide", Text = "Pearls washed up on the shore", Color = Color3.fromRGB(120, 220, 255) },
	HighTide = { Icon = "🌊", Name = "High Tide", Text = "Orcas swim close to shore", Color = Color3.fromRGB(80, 160, 255) },
	SeaStorm = { Icon = "🌊", Name = "Sea Storm", Text = "Dodge the waves (blue circles)", Color = Color3.fromRGB(90, 140, 230) },
	BlueLightning = { Icon = "⚡", Name = "Blue Lightning", Text = "Strikes the same spots · Frost Feathers drop there", Color = Color3.fromRGB(120, 180, 255) },
	Blizzard = { Icon = "❄️", Name = "Blizzard", Text = "Freezing! Stay near fire or hold a torch", Color = Color3.fromRGB(220, 240, 255) },
	Tornado = { Icon = "🌪️", Name = "Tornado", Text = "Sucks up animals · Loot falls from the sky", Color = Color3.fromRGB(200, 210, 225) },
	Spores = { Icon = "🍄", Name = "Spore Rain", Text = "Glow Shrooms sprout · Too much makes you dizzy", Color = Color3.fromRGB(120, 255, 170) },
	DustStorm = { Icon = "🟫", Name = "Dust Storm", Text = "Low visibility · Earth beasts are restless", Color = Color3.fromRGB(205, 160, 100) },
	Earthquake = { Icon = "🪨", Name = "Earthquake", Text = "Cracks reveal ore · Walls take damage", Color = Color3.fromRGB(190, 140, 90) },
}
WeatherClient.Info = INFO

local function emitter(parent, props)
	local e = Instance.new("ParticleEmitter")
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Rate = 0
	for k, v in pairs(props) do
		e[k] = v
	end
	e.Parent = parent
	return e
end

local function box(name, size)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Transparency = 1
	p.Size = size
	p.Parent = Workspace.CurrentCamera
	return p
end

---------------------------------------------------------------- รุ้งกินน้ำ
local RAINBOW = {
	Color3.fromRGB(255, 70, 70), Color3.fromRGB(255, 150, 50), Color3.fromRGB(255, 230, 70), Color3.fromRGB(90, 230, 90),
	Color3.fromRGB(70, 170, 255), Color3.fromRGB(90, 90, 230), Color3.fromRGB(180, 90, 230),
}
local function buildRainbow(foot)
	local m = Instance.new("Model")
	m.Name = "WeatherRainbow"
	-- โค้งพาดข้ามฟ้า ปลายข้างหนึ่งปักที่หีบ · ระนาบตั้งฉากกับแนวแคมป์->หีบ (มองจากแคมป์เห็นเต็มโค้ง)
	local flat = Vector3.new(foot.X, 0, foot.Z)
	local toCamp = flat.Magnitude > 1 and -flat.Unit or Vector3.new(1, 0, 0)
	local dir = Vector3.new(-toCamp.Z, 0, toCamp.X)
	local up = Vector3.new(0, 1, 0)
	local R = 200
	local center = foot + dir * R
	local normal = dir:Cross(up).Unit
	local SEG = 40
	local bandW = 6
	local parts = {}
	for b, col in ipairs(RAINBOW) do
		local r = R - (b - 1) * bandW
		for i = 0, SEG - 1 do
			local t1, t2 = math.pi * i / SEG, math.pi * (i + 1) / SEG
			local p1 = center - dir * (r * math.cos(t1)) + up * (r * math.sin(t1))
			local p2 = center - dir * (r * math.cos(t2)) + up * (r * math.sin(t2))
			local tm = (t1 + t2) / 2
			local radial = (-dir * math.cos(tm) + up * math.sin(tm)).Unit
			local seg = Instance.new("Part")
			seg.Anchored, seg.CanCollide, seg.CanQuery, seg.CanTouch, seg.CastShadow = true, false, false, false, false
			seg.Material = Enum.Material.Neon
			seg.Color = col
			seg.Transparency = 1
			seg.Size = Vector3.new(0.5, bandW, (p2 - p1).Magnitude + 0.6)
			seg.CFrame = CFrame.fromMatrix((p1 + p2) / 2, normal, radial)
			seg.Parent = m
			table.insert(parts, seg)
		end
	end
	-- ลำแสงทองชี้หีบ
	local beam = Instance.new("Part")
	beam.Name = "Beacon"
	beam.Anchored, beam.CanCollide, beam.CanQuery, beam.CanTouch, beam.CastShadow = true, false, false, false, false
	beam.Shape = Enum.PartType.Cylinder
	beam.Material = Enum.Material.Neon
	beam.Color = Color3.fromRGB(255, 225, 140)
	beam.Size = Vector3.new(140, 3, 3)
	beam.CFrame = CFrame.new(foot + Vector3.new(0, 70, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	beam.Transparency = 1
	beam.Parent = m
	m.Parent = Workspace
	local info = TweenInfo.new(2.5, Enum.EasingStyle.Quad)
	for _, p in ipairs(parts) do
		TweenService:Create(p, info, { Transparency = 0.62 }):Play()
	end
	TweenService:Create(beam, info, { Transparency = 0.55 }):Play()
	return m
end

local function fadeRemove(m)
	if not m then
		return
	end
	local info = TweenInfo.new(2, Enum.EasingStyle.Quad)
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") then
			TweenService:Create(p, info, { Transparency = 1 }):Play()
		end
	end
	task.delay(2.2, function()
		m:Destroy()
	end)
end

---------------------------------------------------------------- เริ่มระบบ
function WeatherClient.Init(state, atmosphereController, combatClient)
	local cfg = Config.Weather or {}
	local rainBox = box("WeatherRain", Vector3.new(80, 1, 80))
	local airBox = box("WeatherAir", Vector3.new(130, 40, 130))
	local fx = {
		Rain = emitter(rainBox, {
			Texture = TEX.Square, Lifetime = NumberRange.new(0.6, 0.75), Speed = NumberRange.new(85, 100), SpreadAngle = Vector2.new(2, 2),
			EmissionDirection = Enum.NormalId.Bottom, Orientation = Enum.ParticleOrientation.VelocityParallel,
			Size = NS(0.4), Squash = NS(-2.2), LightEmission = 0.45, LightInfluence = 0.4,
			Color = ColorSequence.new(Color3.fromRGB(215, 230, 250)), Transparency = NS(0.3),
		}),
		Hail = emitter(rainBox, {
			Texture = TEX.Square, Lifetime = NumberRange.new(0.7, 0.9), Speed = NumberRange.new(70, 80), SpreadAngle = Vector2.new(4, 4),
			EmissionDirection = Enum.NormalId.Bottom, Size = NS(0.3), LightEmission = 0.3, LightInfluence = 0.7,
			Color = ColorSequence.new(Color3.fromRGB(235, 245, 255)), RotSpeed = NumberRange.new(-200, 200),
		}),
		Streak = emitter(airBox, {
			Texture = TEX.Smoke, Lifetime = NumberRange.new(1, 1.6), Speed = NumberRange.new(55, 75), SpreadAngle = Vector2.new(3, 3),
			EmissionDirection = Enum.NormalId.Front, Orientation = Enum.ParticleOrientation.VelocityParallel,
			Size = NS({ NSK(0, 0.4), NSK(1, 1) }), Squash = NS(-2.5), LightEmission = 0.3,
			Color = ColorSequence.new(Color3.fromRGB(240, 246, 255)), Transparency = NS({ NSK(0, 1), NSK(0.3, 0.7), NSK(1, 1) }),
		}),
		Leaves = emitter(airBox, {
			Texture = TEX.Spark, Lifetime = NumberRange.new(2.5, 4), Speed = NumberRange.new(25, 40), SpreadAngle = Vector2.new(25, 25),
			EmissionDirection = Enum.NormalId.Front, Size = NS(0.45), LightInfluence = 1,
			Color = ColorSequence.new(Color3.fromRGB(120, 170, 60), Color3.fromRGB(190, 140, 60)),
			RotSpeed = NumberRange.new(-300, 300), Rotation = NumberRange.new(0, 360), Acceleration = Vector3.new(0, -3, 0),
		}),
		Fog = emitter(airBox, {
			Texture = TEX.Smoke, Lifetime = NumberRange.new(8, 12), Speed = NumberRange.new(1, 3), SpreadAngle = Vector2.new(180, 180),
			Size = NS({ NSK(0, 18), NSK(1, 36) }), Color = ColorSequence.new(Color3.fromRGB(215, 220, 228)),
			Transparency = NS({ NSK(0, 1), NSK(0.4, 0.5), NSK(1, 1) }),
		}),
		Heat = emitter(airBox, {
			Texture = TEX.Spark, Lifetime = NumberRange.new(4, 7), Speed = NumberRange.new(0.5, 2), SpreadAngle = Vector2.new(180, 180),
			Size = NS(0.16), LightEmission = 0.8, Color = ColorSequence.new(Color3.fromRGB(255, 210, 140)),
			Transparency = NS({ NSK(0, 1), NSK(0.3, 0.3), NSK(1, 1) }), Acceleration = Vector3.new(0, 1, 0),
		}),
		-- ไบโอม
		Snow = emitter(rainBox, {
			Texture = TEX.Square, Lifetime = NumberRange.new(2.2, 3), Speed = NumberRange.new(12, 18), SpreadAngle = Vector2.new(20, 20),
			EmissionDirection = Enum.NormalId.Bottom, Size = NS(0.28), LightEmission = 0.5, LightInfluence = 0.5,
			Color = ColorSequence.new(Color3.fromRGB(250, 252, 255)), RotSpeed = NumberRange.new(-120, 120),
		}),
		Ash = emitter(rainBox, {
			Texture = TEX.Square, Lifetime = NumberRange.new(3, 4), Speed = NumberRange.new(6, 10), SpreadAngle = Vector2.new(25, 25),
			EmissionDirection = Enum.NormalId.Bottom, Size = NS(0.22), LightInfluence = 1,
			Color = ColorSequence.new(Color3.fromRGB(90, 90, 92), Color3.fromRGB(150, 148, 145)), RotSpeed = NumberRange.new(-200, 200),
		}),
		Ember = emitter(airBox, {
			Texture = TEX.Spark, Lifetime = NumberRange.new(2, 3.5), Speed = NumberRange.new(2, 6), SpreadAngle = Vector2.new(180, 180),
			Size = NS({ NSK(0, 0.35), NSK(1, 0.05) }), LightEmission = 1, Color = ColorSequence.new(Color3.fromRGB(255, 190, 70), Color3.fromRGB(255, 70, 20)),
			Acceleration = Vector3.new(0, 5, 0),
		}),
		Spore = emitter(airBox, {
			Texture = TEX.Spark, Lifetime = NumberRange.new(4, 6), Speed = NumberRange.new(0.5, 2), SpreadAngle = Vector2.new(180, 180),
			Size = NS(0.3), LightEmission = 1, Color = ColorSequence.new(Color3.fromRGB(150, 255, 170), Color3.fromRGB(90, 230, 255)),
			Transparency = NS({ NSK(0, 1), NSK(0.3, 0.2), NSK(1, 1) }), Acceleration = Vector3.new(0, -0.6, 0),
		}),
		Dust = emitter(airBox, {
			Texture = TEX.Smoke, Lifetime = NumberRange.new(4, 6), Speed = NumberRange.new(18, 28), SpreadAngle = Vector2.new(20, 20),
			EmissionDirection = Enum.NormalId.Front, Size = NS({ NSK(0, 12), NSK(1, 26) }),
			Color = ColorSequence.new(Color3.fromRGB(190, 145, 95)), Transparency = NS({ NSK(0, 1), NSK(0.4, 0.45), NSK(1, 1) }),
		}),
	}

	for k, e in pairs(fx) do
		e.Name = "W_" .. k
	end
	-- เสียงฟ้าร้องไกลๆ (พายุ: ฟ้าแลบประกอบฉาก ไม่มีดาเมจ)
	local rumble = Instance.new("Sound")
	rumble.Name = "WeatherThunder"
	rumble.SoundId = "rbxassetid://9120018411"
	rumble.Volume = 0.7
	rumble.Parent = Workspace.CurrentCamera

	-- อากาศที่มีผลกับเราตอนนี้: เหตุการณ์ของไบโอมที่ยืนอยู่ (ถ้ามี) ทับอากาศทั่วไป
	local function biomeEvent()
		local el = atmosphereController.Biome
		if not el or el == "Heart" or el == "Lobby" then
			return nil
		end
		return state:GetAttribute("BW_" .. el), el
	end
	local function current()
		if not player:GetAttribute("InRun") then
			return nil
		end
		local phase = state:GetAttribute("Phase")
		if phase ~= "Day" then
			return nil
		end
		return biomeEvent() or state:GetAttribute("Weather")
	end
	WeatherClient.Current = current

	local function shaded()
		return player:GetAttribute("WeatherShelter") == true
	end

	-- ปรับค่าแสงตามอากาศ (AtmosphereController เรียกทุกเฟรม · Blend ทำให้ค่อยๆ เปลี่ยน)
	atmosphereController.WeatherMod = function(t, night)
		-- ยามองกลางคืน (BrewService · Potion_Sight): ยกแสงรอบตัวตอนมืด
		if (player:GetAttribute("Potion_Sight") or 0) > Workspace:GetServerTimeNow() and night > 0 then
			t.Exposure += 0.75 * night
			t.Density *= 1 - 0.5 * night
			if t.Ambient then
				t.Ambient = t.Ambient:Lerp(Color3.fromRGB(120, 150, 140), 0.6 * night)
			end
			if t.Outdoor then
				t.Outdoor = t.Outdoor:Lerp(Color3.fromRGB(130, 160, 150), 0.6 * night)
			end
		end
		local w = current()
		if not w then
			return
		end
		local function cloud(cover, col)
			if t.CloudCover then
				t.CloudCover = cover
				t.CloudColor = col
			end
		end
		if w == "Clear" then
			cloud(0.3, Color3.fromRGB(255, 255, 255))
			t.Density *= 0.6
			t.Haze *= 0.5
			t.Saturation += 0.12
			t.Exposure += 0.05
		elseif w == "Drizzle" then
			cloud(0.86, Color3.fromRGB(170, 176, 186))
			t.Density += 0.08
			t.Haze += 1
			t.Saturation -= 0.15
			t.Exposure -= 0.15
			t.Tint = t.Tint:Lerp(Color3.fromRGB(200, 215, 235), 0.4)
			if t.SunRays then
				t.SunRays = 0
			end
		elseif w == "Storm" then
			cloud(0.95, Color3.fromRGB(70, 74, 86))
			t.Density += 0.16
			t.Haze += 2
			t.Saturation -= 0.28
			t.Exposure -= 0.35
			t.Tint = t.Tint:Lerp(Color3.fromRGB(170, 185, 215), 0.5)
			if t.SunRays then
				t.SunRays = 0
			end
		elseif w == "Hail" then
			cloud(0.92, Color3.fromRGB(150, 160, 178))
			t.Density += 0.1
			t.Haze += 1.2
			t.Saturation -= 0.2
			t.Exposure -= 0.2
			t.Tint = t.Tint:Lerp(Color3.fromRGB(205, 225, 255), 0.5)
		elseif w == "Fog" then
			t.Density = math.max(t.Density, cfg.FogDensity or 0.82)
			t.Haze = math.max(t.Haze, 6)
			t.Offset = 0
			t.Glare = 0
			t.AtmColor = t.AtmColor:Lerp(Color3.fromRGB(205, 210, 218), 0.7)
			t.Saturation -= 0.15
			cloud(0.8, Color3.fromRGB(210, 214, 220))
		elseif w == "Wind" then
			cloud(0.7, Color3.fromRGB(235, 240, 248))
			t.Haze += 0.6
		elseif w == "Heat" then
			cloud(0.15, Color3.fromRGB(255, 240, 220))
			t.Tint = t.Tint:Lerp(Color3.fromRGB(255, 178, 118), 0.85)
			t.AtmColor = t.AtmColor:Lerp(Color3.fromRGB(255, 190, 140), 0.8)
			t.Density += 0.06
			t.Haze += 3
			t.Saturation += 0.18
			t.Exposure += 0.25
			t.Contrast = (t.Contrast or 0) + 0.06
			if t.SunRays then
				t.SunRays = 0.2
			end
		elseif w == "AshRain" or w == "Volcano" or w == "FireStorm" then
			local red = w ~= "AshRain"
			cloud(0.95, red and Color3.fromRGB(90, 60, 50) or Color3.fromRGB(105, 105, 108))
			t.Density += 0.14
			t.Haze += 3
			t.Saturation -= red and 0.1 or 0.45
			t.Exposure -= 0.2
			t.AtmColor = t.AtmColor:Lerp(red and Color3.fromRGB(150, 80, 60) or Color3.fromRGB(120, 120, 122), 0.7)
			t.Tint = t.Tint:Lerp(red and Color3.fromRGB(255, 160, 120) or Color3.fromRGB(200, 200, 200), 0.6)
			if t.SunRays then
				t.SunRays = 0
			end
		elseif w == "SeaStorm" or w == "BlueLightning" then
			cloud(0.95, w == "SeaStorm" and Color3.fromRGB(70, 78, 92) or Color3.fromRGB(50, 60, 95))
			t.Density += 0.16
			t.Haze += 2
			t.Saturation -= 0.25
			t.Exposure -= 0.35
			t.Tint = t.Tint:Lerp(w == "SeaStorm" and Color3.fromRGB(170, 190, 215) or Color3.fromRGB(150, 175, 255), 0.55)
			if t.SunRays then
				t.SunRays = 0
			end
		elseif w == "HighTide" or w == "LowTide" then
			cloud(0.6, Color3.fromRGB(220, 230, 240))
			t.Saturation += 0.05
		elseif w == "Blizzard" then
			t.Density = math.max(t.Density, 0.78)
			t.Haze = math.max(t.Haze, 6)
			t.Offset = 0
			t.Glare = 0
			t.AtmColor = t.AtmColor:Lerp(Color3.fromRGB(235, 242, 250), 0.85)
			t.Tint = t.Tint:Lerp(Color3.fromRGB(215, 230, 255), 0.5)
			t.Saturation -= 0.25
			cloud(0.95, Color3.fromRGB(225, 230, 238))
		elseif w == "Tornado" then
			cloud(0.9, Color3.fromRGB(110, 115, 125))
			t.Haze += 2
			t.Exposure -= 0.15
			t.Saturation -= 0.15
		elseif w == "Spores" then
			t.Tint = t.Tint:Lerp(Color3.fromRGB(190, 255, 205), 0.45)
			t.AtmColor = t.AtmColor:Lerp(Color3.fromRGB(150, 220, 170), 0.5)
			t.Haze += 2
			t.Saturation += 0.1
		elseif w == "DustStorm" then
			t.Density = math.max(t.Density, 0.8)
			t.Haze = math.max(t.Haze, 6)
			t.Offset = 0
			t.Glare = 0
			t.AtmColor = t.AtmColor:Lerp(Color3.fromRGB(190, 145, 95), 0.85)
			t.Tint = t.Tint:Lerp(Color3.fromRGB(255, 215, 165), 0.6)
			t.Saturation -= 0.2
			cloud(0.9, Color3.fromRGB(190, 160, 120))
		elseif w == "Earthquake" then
			cloud(0.7, Color3.fromRGB(180, 170, 160))
			t.Haze += 1
		end
	end

	---------------------------------------------------------------- ป้ายใต้เข็มทิศ
	local pill, pillText
	local function ensurePill()
		if pill and pill.Parent then
			return pill
		end
		local hud = player.PlayerGui:FindFirstChild("HUD")
		local top = hud and hud:FindFirstChild("TopBar")
		if not top then
			return nil
		end
		pill = Instance.new("Frame")
		pill.Name = "WeatherPill"
		pill.Size = UDim2.fromOffset(400, 34)
		pill.Position = UDim2.new(0.5, -200, 0, 124)
		pill.BackgroundColor3 = Color3.fromRGB(18, 22, 36)
		pill.BackgroundTransparency = 0.25
		pill.Visible = false
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 12)
		corner.Parent = pill
		local stroke = Instance.new("UIStroke")
		stroke.Name = "Stroke"
		stroke.Thickness = 2
		stroke.Color = Color3.fromRGB(150, 200, 255)
		stroke.Parent = pill
		pillText = Instance.new("TextLabel")
		pillText.BackgroundTransparency = 1
		pillText.Size = UDim2.new(1, -16, 1, 0)
		pillText.Position = UDim2.fromOffset(8, 0)
		pillText.Font = Enum.Font.BuilderSansBold
		pillText.TextSize = 18
		pillText.TextScaled = false
		pillText.RichText = true
		pillText:SetAttribute("NoTranslate", true) -- แปลทีละชิ้นเองแล้ว (T) ไม่ให้ Localizer แปลซ้อน
		pillText.TextColor3 = Color3.new(1, 1, 1)
		pillText.TextStrokeTransparency = 0.5
		pillText.Text = ""
		pillText.Parent = pill
		pill.Parent = top
		return pill
	end

	local lastPill = ""
	-- แปลทีละชิ้นก่อนประกอบ (ข้อความมีแท็กสี RichText ระบบแปลทั้งก้อนไม่ได้)
	local okL, Localizer = pcall(require, script.Parent:FindFirstChild("Localizer"))
	local function T(x)
		return (okL and Localizer and Localizer.Translate) and Localizer.Translate(x) or x
	end
	local function updatePill(w)
		if not ensurePill() then
			return
		end
		local raid = pill.Parent:FindFirstChild("RaidCounter")
		local show = w ~= nil and not (raid and raid.Visible)
		pill.Visible = show
		if not show then
			return
		end
		local info = INFO[w]
		if not info then
			pill.Visible = false
			return
		end
		local extra = T(info.Text)
		local good
		if w == "Blizzard" then
			good = player:GetAttribute("BWWarm") and T("Warm near the fire")
		elseif w == "Hail" or w == "Heat" then
			good = shaded() and T("Sheltered")
		end
		if w == "Blizzard" or w == "Hail" or w == "Heat" then
			extra = good and ('<font color="#7CFF8A">✔ ' .. good .. "</font>") or ('<font color="#FF8A7A">⚠ ' .. extra .. "</font>")
		end
		local txt = info.Icon .. " <b>" .. T(info.Name) .. "</b> · " .. extra
		if txt ~= lastPill then
			lastPill = txt
			pillText.Text = txt
			pill.Stroke.Color = info.Color
		end
	end

	---------------------------------------------------------------- รุ้ง
	local rainbow
	local function syncRainbow()
		local pos = state:GetAttribute("Event_Rainbow")
		if typeof(pos) == "Vector3" and player:GetAttribute("InRun") then
			if not rainbow then
				rainbow = buildRainbow(pos)
			end
		elseif rainbow then
			fadeRemove(rainbow)
			rainbow = nil
		end
	end
	state:GetAttributeChangedSignal("Event_Rainbow"):Connect(syncRainbow)
	player:GetAttributeChangedSignal("InRun"):Connect(syncRainbow)
	syncRainbow()

	---------------------------------------------------------------- ทุกเฟรม
	local okA, ambientFX = pcall(require, script.Parent:FindFirstChild("AmbientFX"))
	ambientFX = okA and ambientFX or nil
	local nextFlash = 0
	local pillT = 0
	-- สปอร์: สูดเกิน SporeDizzy วิ (สะสม) = เวียนหัว 5 วิ (กล้องโยก + เบลอ)
	local bcfg = Config.BiomeWeather or {}
	local sporeT, dizzyUntil = 0, 0
	local blur = Instance.new("BlurEffect")
	blur.Name = "SporeBlur"
	blur.Size = 0
	blur.Parent = Workspace.CurrentCamera
	RunService:BindToRenderStep("ASSporeDizzy", Enum.RenderPriority.Camera.Value + 1, function()
		local left = dizzyUntil - os.clock()
		if left > 0 then
			local k = math.clamp(left / 1.2, 0, 1) * math.clamp((5 - left) / 0.6, 0, 1)
			local t = os.clock()
			local cam = Workspace.CurrentCamera
			cam.CFrame = cam.CFrame * CFrame.Angles(math.sin(t * 1.7) * 0.04 * k, math.sin(t * 1.3) * 0.05 * k, math.sin(t * 2.1) * 0.09 * k)
			blur.Size = 7 * k
		elseif blur.Size ~= 0 then
			blur.Size = 0
		end
	end)
	WeatherClient.Dizzy = function(sec)
		dizzyUntil = os.clock() + (sec or 5)
	end
	-- แผ่นดินไหว: จอสั่นเมื่ออยู่ในไบโอมดิน
	state:GetAttributeChangedSignal("BW_QuakeAt"):Connect(function()
		if player:GetAttribute("InRun") and state:GetAttribute("BW_Earth") == "Earthquake" and atmosphereController.Biome == "Earth" then
			if combatClient and combatClient.ZoneShake then
				combatClient.ZoneShake(0.6, 2.4)
			end
		end
	end)
	local lastLobbySnow = nil
	RunService.RenderStepped:Connect(function(dt)
		local cam = Workspace.CurrentCamera
		local cp = cam.CFrame.Position
		local w = current()
		local mult = math.max(0.55, ambientFX and ambientFX.RateMult or 1) -- ตั้งค่ากราฟิก: ต่ำ = ลดอนุภาค (อากาศยังต้องเห็นอยู่)
		-- ใต้ดิน/มิติ/ล็อบบี้ = ไม่มีอากาศ (ล็อบบี้ InRun = false อยู่แล้ว)
		if cp.Y > 1200 then
			w = nil
		end
		local look = cam.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		flat = flat.Magnitude > 0.01 and flat.Unit or Vector3.new(0, 0, -1)
		rainBox.CFrame = CFrame.new(cp + flat * 12 + Vector3.new(0, 24, 0))
		local wind = state:GetAttribute("WindDir")
		wind = typeof(wind) == "Vector3" and wind or Vector3.new(1, 0, 0)
		local center = cp + Vector3.new(0, 2, 0)
		airBox.CFrame = CFrame.lookAt(center - wind * 30, center - wind * 29)
		local rates = {
			Rain = (w == "Drizzle" and 450) or ((w == "Storm" or w == "SeaStorm") and 1100) or (w == "BlueLightning" and 300) or 0,
			Hail = w == "Hail" and 380 or 0,
			Streak = (w == "Wind" and 26) or (w == "Storm" and 8) or (w == "SeaStorm" and 14) or (w == "Tornado" and 40) or (w == "Blizzard" and 20) or 0,
			Leaves = (w == "Wind" and 30) or (w == "Tornado" and 25) or 0,
			Fog = (w == "Fog" and 40) or (w == "Blizzard" and 30) or 0,
			Heat = w == "Heat" and 30 or 0,
			Snow = w == "Blizzard" and 700 or 0,
			Ash = (w == "AshRain" and 380) or (w == "Volcano" and 200) or (w == "FireStorm" and 120) or 0,
			Ember = (w == "Volcano" and 70) or (w == "FireStorm" and 90) or (w == "AshRain" and 12) or 0,
			Spore = w == "Spores" and 80 or 0,
			Dust = w == "DustStorm" and 45 or 0,
		}
		-- หิมะตกเบา ๆ ในล็อบบี้ช่วงคริสต์มาส (Config.Christmas.Enabled · ล็อบบี้อยู่สูง Y > 1200 และไม่ได้อยู่ในรอบ)
		local lobbySnow = Config.Christmas and Config.Christmas.Enabled and cp.Y > 1200 and not player:GetAttribute("InRun")
		if lobbySnow then
			rates.Snow = 110 -- เสริมความถี่รอบตัว (หิมะทั่วค่ายมาจากแผ่น LobbySnow ของเซิร์ฟเวอร์)
		end
		for name, e in pairs(fx) do
			e.Rate = (rates[name] or 0) * mult
		end
		-- ลมเอียงเม็ดฝน
		local tilt = (w == "Storm" or w == "SeaStorm") and wind * 18 or Vector3.zero
		fx.Rain.Acceleration = tilt
		fx.Snow.Acceleration = lobbySnow and Vector3.new(0.12, 0, 0.06) or wind * 14
		if lobbySnow ~= lastLobbySnow then
			lastLobbySnow = lobbySnow
			fx.Snow.Speed = lobbySnow and NumberRange.new(1.4, 1.9) or NumberRange.new(12, 18)
			fx.Snow.Lifetime = lobbySnow and NumberRange.new(13, 15) or NumberRange.new(2.2, 3)
			fx.Snow.Size = lobbySnow and NS({ NSK(0, 0.3, 0.12), NSK(1, 0.25, 0.1) }) or NS(0.28)
			fx.Snow.Texture = lobbySnow and TEX.Smoke or TEX.Square -- ล็อบบี้: เกล็ดนุ่มกลม (เหมือนหิมะทั่วค่ายจาก LobbyService)
		end
		-- สปอร์สะสม
		if w == "Spores" then
			sporeT += dt
			if sporeT >= (bcfg.SporeDizzy or 20) then
				sporeT = 0
				WeatherClient.Dizzy(5)
			end
		end
		-- ผลกับตัวละคร (อ่านใน CombatClient)
		local speed, stam = 1, 1
		if w == "Clear" then
			speed = cfg.ClearSpeed or 1.08
		elseif w == "Wind" then
			local char = player.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hum and hum.MoveDirection.Magnitude > 0.1 then
				local md = Vector3.new(hum.MoveDirection.X, 0, hum.MoveDirection.Z).Unit
				speed = 1 + (cfg.WindSpeed or 0.15) * md:Dot(wind)
			end
		elseif w == "Heat" and not shaded() then
			stam = cfg.HeatStamina or 1.25
		elseif w == "Blizzard" and not player:GetAttribute("BWWarm") then
			speed = bcfg.BlizzardSpeed or 0.8
		end
		if player:GetAttribute("WeatherSpeed") ~= speed then
			player:SetAttribute("WeatherSpeed", speed ~= 1 and speed or nil)
		end
		if player:GetAttribute("WeatherStamina") ~= stam then
			player:SetAttribute("WeatherStamina", stam ~= 1 and stam or nil)
		end
		-- พายุ: ฟ้าแลบไกลๆ + เสียงฟ้าร้อง (ประกอบฉาก)
		if (w == "Storm" or w == "SeaStorm" or w == "BlueLightning") and os.clock() > nextFlash then
			nextFlash = os.clock() + math.random(7, 14)
			local grade = game:GetService("Lighting"):FindFirstChild("ASGrade")
			if grade then
				local b = grade.Brightness
				grade.Brightness = b + 0.35
				task.delay(0.07, function()
					grade.Brightness = b + 0.1
					task.delay(0.08, function()
						grade.Brightness = b
					end)
				end)
			end
			task.delay(math.random() * 1.5 + 0.4, function()
				rumble.PlaybackSpeed = 0.85 + math.random() * 0.3
				rumble:Play()
			end)
		end
		pillT += dt
		if pillT > 0.25 then
			pillT = 0
			updatePill(w)
		end
		WeatherClient.Key = w
	end)
end

return WeatherClient
