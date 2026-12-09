--[[
	BiomeWeatherService — สภาพอากาศเฉพาะไบโอมธาตุ (แยกลูกเต๋าจากอากาศทั่วไป · WeatherService)
	  แต่ละไบโอมเกิดแล้วพักสุ่ม 4-6 วัน · วันเดียวกันเกิดได้สูงสุด 2 ไบโอม · ช่วงกลางวัน 70-100 วิ
	  ผลโดนเฉพาะคนที่ยืนในไบโอมนั้น · ยิ่งคืนสูงยิ่งเจอแบบแรง (Min = คืนขั้นต่ำ)
	  ดาเมจเบา 1-2 (WeatherService:Hurt หยุดที่เลือด 20% ไม่มีทางล้ม)
	GameState: BW_<ธาตุ> = ชื่อเหตุการณ์ · BW_<ธาตุ>_End = เวลาจบ · BW_QuakeAt (จังหวะแผ่นดินไหว)
	Player: BWWarm (พายุหิมะ: อยู่ใกล้ไฟ = อุ่น)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

local BiomeWeatherService = {}

local ELEMENTS = { "Earth", "Water", "Air", "Fire" }
BiomeWeatherService.Events = {
	Fire = { { Id = "AshRain", Min = 1 }, { Id = "Volcano", Min = 8 }, { Id = "FireStorm", Min = 15 } },
	Water = { { Id = "LowTide", Min = 1 }, { Id = "HighTide", Min = 1 }, { Id = "SeaStorm", Min = 8 } },
	Air = { { Id = "BlueLightning", Min = 1 }, { Id = "Blizzard", Min = 8 }, { Id = "Tornado", Min = 15 } },
	Earth = { { Id = "Spores", Min = 1 }, { Id = "DustStorm", Min = 1 }, { Id = "Earthquake", Min = 8 } },
}
local NAMES = {
	AshRain = "🌋 Ash is falling over the Fire biome",
	Volcano = "🌋 The volcano is erupting! Lava rocks rain on the Fire biome · craters hold Ember Shards",
	FireStorm = "🔥 Fire tornadoes sweep the Fire biome! Keep away",
	LowTide = "🌊 Low tide in the Water biome! Pearls washed up on the shore",
	HighTide = "🌊 High tide in the Water biome! Orcas swim close to shore",
	SeaStorm = "🌊 Sea storm in the Water biome! Waves knock you back",
	BlueLightning = "⚡ Blue lightning strikes the same spots in the Frost biome · Frost Feathers drop there",
	Blizzard = "❄️ Blizzard in the Frost biome! Stay near fire or hold a torch",
	Tornado = "🌪️ A tornado roams the Frost biome! It sucks up animals and drops their loot",
	Spores = "🍄 Spore rain in the Earth biome! Glow Shrooms are sprouting",
	DustStorm = "🟫 Dust storm in the Earth biome! Earth beasts are restless",
	Earthquake = "🪨 Earthquake in the Earth biome! Cracks reveal ore",
}
BiomeWeatherService.Names = NAMES

local function cfg()
	return Config.BiomeWeather or {}
end

function BiomeWeatherService:Init(ctx)
	self.ctx = ctx
	self.rng = Random.new()
	self.token = 0
	self.active = {} -- [el] = { Id, Token, Parts = {}, T = {} }
	self.nextDay = {}
	self.runKey = nil
end

local function W(self)
	return self.ctx.Services.WeatherService
end

---------------------------------------------------------------- ตัวช่วย
function BiomeWeatherService:BiomeAt(pos)
	local layout = self.ctx.Layout
	if not layout then
		return nil
	end
	local b = layout:BiomeAt(pos.X, pos.Z)
	return b ~= "Heart" and b or nil
end

-- เหตุการณ์ที่กำลังเกิดตรงจุดนี้ (nil = ไม่มี)
function BiomeWeatherService:EventAt(pos)
	local el = self:BiomeAt(pos)
	local e = el and self.active[el]
	return e and e.Id or nil, el
end

function BiomeWeatherService:PlayersIn(el)
	local out = {}
	for _, p in ipairs(W(self):RunPlayers()) do
		local char = p.Character
		local head = char and char:FindFirstChild("Head")
		if head and head.Position.Y < 1200 and self:BiomeAt(head.Position) == el then
			table.insert(out, { p, head.Position })
		end
	end
	return out
end

local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Include
local function ground(pos)
	rp.FilterDescendantsInstances = { Workspace.Terrain }
	local hit = Workspace:Raycast(Vector3.new(pos.X, pos.Y + 80, pos.Z), Vector3.new(0, -260, 0), rp)
	return hit and hit.Position or pos, hit and hit.Material
end

-- จุดบนบกในไบโอม el รอบ center (ไม่ใช่น้ำ/ลาวา)
function BiomeWeatherService:SpotNear(el, center, minR, maxR, filter)
	local layout = self.ctx.Layout
	for _ = 1, 30 do
		local a, d = self.rng:NextNumber(0, math.pi * 2), self.rng:NextNumber(minR, maxR)
		local x, z = center.X + math.cos(a) * d, center.Z + math.sin(a) * d
		if layout:BiomeAt(x, z) == el then
			local h, _, lava = layout:HeightAt(x, z)
			local ok = not lava and (filter and filter(h) or (not filter and h > layout.WaterLevel + 1))
			if ok then
				local g = ground(Vector3.new(x, h, z))
				return g
			end
		end
	end
	return nil
end

-- ศูนย์กลางให้เกิดของ: คนในไบโอม (สุ่ม 1 คน) ไม่มีก็กลางไบโอม
function BiomeWeatherService:Focus(el)
	local inside = self:PlayersIn(el)
	if #inside > 0 then
		return inside[self.rng:NextInteger(1, #inside)][2], true
	end
	local s = self.ctx.Layout and self.ctx.Layout.Sites and self.ctx.Layout.Sites[el]
	return s and Vector3.new(s.X, 0, s.Z) or nil, false
end

local function folder()
	local world = Workspace:FindFirstChild("World") or Workspace
	local f = world:FindFirstChild("BiomeWeather")
	if not f then
		f = Instance.new("Folder")
		f.Name = "BiomeWeather"
		f.Parent = world
	end
	return f
end

function BiomeWeatherService:Telegraph(pos, radius, warn, element, onHit)
	local remote = self.ctx.Remotes.Get("HitFx")
	remote:FireAllClients("BossTelegraph", { Pos = pos, Radius = radius, Time = warn, Element = element })
	local tok = self.token
	local ev = self.active[element] -- element = ชื่อไบโอม (Fire/Water/Air) · เหตุการณ์จบก่อนตก = ยกเลิก
	task.delay(warn, function()
		if tok == self.token and self.active[element] == ev then
			onHit()
		end
	end)
end

function BiomeWeatherService:HitPlayers(pos, radius, dmg, source, push)
	for _, p in ipairs(W(self):RunPlayers()) do
		local char = p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root then
			local off = Vector3.new(root.Position.X - pos.X, 0, root.Position.Z - pos.Z)
			if off.Magnitude <= radius and math.abs(root.Position.Y - pos.Y) < 20 then
				local opts
				if push then
					local dir = off.Magnitude > 0.1 and off.Unit or Vector3.new(1, 0, 0)
					opts = { Knockback = dir * push + Vector3.new(0, push * 0.45, 0) }
				end
				if dmg > 0 then
					W(self):Hurt(p, dmg, source, opts)
				elseif opts then
					self.ctx.Remotes.Get("HitFx"):FireClient(p, "Knockback", { Velocity = opts.Knockback })
				end
			end
		end
	end
end

---------------------------------------------------------------- พายุหมุน (ไฟ / ลม)
function BiomeWeatherService:MakeTwister(el, pos, fire)
	local part = Instance.new("Part")
	part.Name = fire and "FireTwister" or "Twister"
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.Transparency = 1
	part.Size = Vector3.new(14, 60, 14)
	part.CFrame = CFrame.new(pos + Vector3.new(0, 30, 0))
	local att = Instance.new("Attachment")
	att.Parent = part
	local function em(props)
		local e = Instance.new("ParticleEmitter")
		e.Shape = Enum.ParticleEmitterShape.Cylinder
		e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
		for k, v in pairs(props) do
			e[k] = v
		end
		e.Parent = part
		return e
	end
	local col = fire and { Color3.fromRGB(255, 190, 80), Color3.fromRGB(255, 60, 20) } or { Color3.fromRGB(235, 240, 250), Color3.fromRGB(170, 180, 200) }
	em({
		Texture = "rbxasset://textures/particles/smoke_main.dds", Rate = 70, Lifetime = NumberRange.new(1.4, 2.2),
		Speed = NumberRange.new(6, 10), EmissionDirection = Enum.NormalId.Top, RotSpeed = NumberRange.new(-260, 260),
		Rotation = NumberRange.new(0, 360), Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 5), NumberSequenceKeypoint.new(1, 14) }),
		Color = ColorSequence.new(col[1], col[2]), LightEmission = fire and 0.8 or 0.1,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.35), NumberSequenceKeypoint.new(1, 1) }),
		SpreadAngle = Vector2.new(10, 10),
	})
	if fire then
		em({
			Texture = "rbxasset://textures/particles/fire_main.dds", Rate = 40, Lifetime = NumberRange.new(0.8, 1.4),
			Speed = NumberRange.new(10, 18), EmissionDirection = Enum.NormalId.Top, Size = NumberSequence.new(4),
			Color = ColorSequence.new(Color3.fromRGB(255, 160, 60)), LightEmission = 1,
		})
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness = Color3.fromRGB(255, 120, 40), 40, 2
		l.Parent = part
	end
	part.Parent = folder()
	return part
end

function BiomeWeatherService:MoveTwister(e, el, part)
	-- เดินไปหาคนในไบโอม (สุ่มจุดใกล้ๆ) ช้ากว่าคนวิ่ง หลบทัน
	local target = part:GetAttribute("Target")
	local pos = part.Position - Vector3.new(0, 30, 0)
	if typeof(target) ~= "Vector3" or (Vector3.new(target.X - pos.X, 0, target.Z - pos.Z)).Magnitude < 6 or self.rng:NextNumber() < 0.12 then
		local focus = self:Focus(el)
		target = focus and self:SpotNear(el, focus, 5, 45) or pos
		part:SetAttribute("Target", target)
	end
	local dir = Vector3.new(target.X - pos.X, 0, target.Z - pos.Z)
	local step = math.min(dir.Magnitude, cfg().TwisterSpeed or 11)
	local nextPos = pos + (dir.Magnitude > 0.1 and dir.Unit * step or Vector3.zero)
	if self:BiomeAt(nextPos) ~= el then
		part:SetAttribute("Target", nil)
		return
	end
	local g = ground(nextPos)
	TweenService:Create(part, TweenInfo.new(1, Enum.EasingStyle.Linear), { CFrame = CFrame.new(g + Vector3.new(0, 30, 0)) }):Play()
end

---------------------------------------------------------------- เริ่ม / จบเหตุการณ์
function BiomeWeatherService:StartEvent(el, id, duration)
	self:StopEvent(el)
	local s = self.ctx.State
	local e = { Id = id, Parts = {}, T = {}, Ends = Workspace:GetServerTimeNow() + duration }
	self.active[el] = e
	s:SetAttribute("BW_" .. el, id)
	s:SetAttribute("BW_" .. el .. "_End", e.Ends)
	self.ctx.Broadcast(NAMES[id] or id, "Info")
	local focus = self:Focus(el)
	local c = cfg()
	if id == "LowTide" and focus then
		-- หอยมุกเกยหาด: จุดริมน้ำ (สูงกว่าน้ำนิดเดียว)
		local layout = self.ctx.Layout
		local n = 0
		for _ = 1, 40 do
			if n >= (c.Pearls or 8) then
				break
			end
			local spot = self:SpotNear(el, focus, 15, 140, function(h)
				return h > layout.WaterLevel + 0.3 and h < layout.WaterLevel + 6
			end)
			if spot then
				self.ctx.Services.DropService:Spawn("TidePearl", 1, spot + Vector3.new(0, 2, 0), {})
				n += 1
			end
		end
		if n < 3 then -- ไม่มีหาด: วางบนบกใกล้คนแทน
			for _ = n + 1, 4 do
				local spot = self:SpotNear(el, focus, 10, 60)
				if spot then
					self.ctx.Services.DropService:Spawn("TidePearl", 1, spot + Vector3.new(0, 2, 0), {})
				end
			end
		end
	elseif id == "Spores" and focus then
		self:SpawnShrooms(el, c.Shrooms or 10)
	elseif id == "FireStorm" or id == "Tornado" then
		for i = 1, (id == "FireStorm" and 2 or 1) do
			local spot = focus and self:SpotNear(el, focus, 40, 90) or focus
			if spot then
				table.insert(e.Parts, self:MakeTwister(el, spot, id == "FireStorm"))
			end
		end
	elseif id == "BlueLightning" and focus then
		e.Spots = {}
		for _ = 1, 2 do
			local spot = self:SpotNear(el, focus, 25, 70)
			if spot then
				table.insert(e.Spots, spot)
			end
		end
	end
end

function BiomeWeatherService:SpawnShrooms(el, n)
	local focus = self:Focus(el)
	if not focus then
		return
	end
	for _ = 1, n do
		local spot = self:SpotNear(el, focus, 8, 70)
		if spot then
			self.ctx.Services.DropService:Spawn("GlowShroom", 1, spot + Vector3.new(0, 1.5, 0), {})
		end
	end
end

function BiomeWeatherService:StopEvent(el)
	local e = self.active[el]
	if e then
		for _, p in ipairs(e.Parts) do
			p:Destroy()
		end
	end
	self.active[el] = nil
	local s = self.ctx.State
	s:SetAttribute("BW_" .. el, nil)
	s:SetAttribute("BW_" .. el .. "_End", nil)
end

function BiomeWeatherService:StopAll()
	self.token += 1
	for _, el in ipairs(ELEMENTS) do
		self:StopEvent(el)
	end
	for _, p in ipairs(Players:GetPlayers()) do
		p:SetAttribute("BWWarm", nil)
	end
end

-- ตอนเช้า: ไบโอมไหนครบรอบพักแล้ว = เกิด (สูงสุด MaxPerDay ไบโอม)
function BiomeWeatherService:OnDay()
	local s = self.ctx.State
	-- รอบพักนับ "วันที่เล่นจริง" (เหมือนฝูงบุก · ตัวคูณ x วันไม่ทำให้ถี่ขึ้น) · ปลดล็อกแบบแรงใช้เลขคืน (ความยากตามคืน)
	local day = (self.ctx.Services.DirectorService.played or 0) + 1
	local night = s:GetAttribute("Night") or 1
	local c = cfg()
	local key = tostring(s:GetAttribute("Seed")) .. ":" .. tostring(self.ctx.Services.DirectorService.runId)
	if key ~= self.runKey then
		self.runKey = key
		for _, el in ipairs(ELEMENTS) do
			self.nextDay[el] = day + self.rng:NextInteger(c.FirstMin or 2, c.FirstMax or 5)
		end
	end
	local forced = s:GetAttribute("ForceBiomeWeather") -- "Fire:Volcano" (เทส)
	if typeof(forced) == "string" then
		local el, id = forced:match("(%a+):(%a+)")
		if el and id then
			self:StartEvent(el, id, c.TestDuration or 600)
		end
		return
	end
	if c.Enabled == false then
		return
	end
	-- 7 วันแรกที่เล่นจริง: อากาศทั่วไปแย่อยู่แล้ว = ไม่ซ้อน (คนใหม่ตายง่าย)
	local general = W(self).current
	if day < 8 and (general == "Storm" or general == "Hail" or general == "Fog" or general == "Heat") then
		return
	end
	local order = table.clone(ELEMENTS)
	for i = #order, 2, -1 do
		local j = self.rng:NextInteger(1, i)
		order[i], order[j] = order[j], order[i]
	end
	local started = 0
	for _, el in ipairs(order) do
		if started >= (c.MaxPerDay or 2) then
			break
		end
		if day >= (self.nextDay[el] or 0) then
			local pool = {}
			for _, ev in ipairs(self.Events[el]) do
				if night >= ev.Min then
					table.insert(pool, ev.Id)
				end
			end
			if #pool > 0 then
				local id = pool[self.rng:NextInteger(1, #pool)]
				self.nextDay[el] = day + self.rng:NextInteger(c.GapMin or 4, c.GapMax or 6)
				started += 1
				local tok = self.token
				local delayS = self.rng:NextNumber(c.StartDelay and c.StartDelay[1] or 10, c.StartDelay and c.StartDelay[2] or 30)
				local dur = self.rng:NextNumber(c.Duration and c.Duration[1] or 70, c.Duration and c.Duration[2] or 100)
				task.delay(delayS, function()
					if tok == self.token and s:GetAttribute("Phase") == "Day" then
						self:StartEvent(el, id, dur)
					end
				end)
			end
		end
	end
end

---------------------------------------------------------------- ทุกวินาที
function BiomeWeatherService:Tick()
	local c = cfg()
	local now = Workspace:GetServerTimeNow()
	local remote = self.ctx.Remotes.Get("HitFx")
	for _, el in ipairs(ELEMENTS) do
		local e = self.active[el]
		if e and now >= e.Ends then
			self:StopEvent(el)
			e = nil
		end
		if e then
			local id = e.Id
			local function every(key, sec)
				e.T[key] = (e.T[key] or 0) + 1
				if e.T[key] >= sec then
					e.T[key] = 0
					return true
				end
				return false
			end
			if id == "Volcano" and every("rock", c.VolcanoEvery or 3) then
				for _, it in ipairs(self:PlayersIn(el)) do
					local a, d = self.rng:NextNumber(0, math.pi * 2), self.rng:NextNumber(0, 10)
					local g = ground(it[2] + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d))
					self:Telegraph(g, 6, 1.6, "Fire", function()
						remote:FireAllClients("Slam", { Position = g, Radius = 9, Element = "Fire" })
						remote:FireAllClients("BossImpact", { Pos = g, Radius = 7, Element = "Fire" })
						self:HitPlayers(g, 6, c.LavaDamage or 2, "Lava")
						if self.rng:NextNumber() < (c.EmberChance or 0.4) then
							self.ctx.Services.DropService:Spawn("EmberShard", 1, g + Vector3.new(0, 2, 0), { Spread = 2 })
						end
					end)
				end
			elseif id == "FireStorm" or id == "Tornado" then
				local animals = self.ctx.Services.AnimalService
				for _, part in ipairs(e.Parts) do
					if part.Parent then
						self:MoveTwister(e, el, part)
						local base = part.Position - Vector3.new(0, 30, 0)
						if id == "FireStorm" then
							self:HitPlayers(base, 12, c.FireStormDamage or 1, "FireStorm", 55)
						else
							self:HitPlayers(base, 12, 0, "Tornado", 70)
							-- ดูดสัตว์ป่าลอยขึ้นฟ้า -> ร่วงเป็นของดรอป
							for _, a in ipairs(animals:InRadius(base, 14)) do
								if a.Kind == "Wild" and not a.Dead and not (a.Info and (a.Info.Behaviour == "Boss" or a.Info.Behaviour == "Spirit")) then
									remote:FireAllClients("Cyclone", { Position = a.Root.Position, Radius = 10 })
									animals:TakeDamage(a, 1e6, nil, { Source = "Tornado" })
								end
							end
						end
					end
				end
			elseif id == "HighTide" and every("orca", c.OrcaEvery or 25) then
				local inside = self:PlayersIn(el)
				if #inside > 0 then
					self.ctx.Services.AnimalService:SpawnAquaticNear(inside[self.rng:NextInteger(1, #inside)][1])
				end
			elseif id == "SeaStorm" and every("wave", c.WaveEvery or 4) then
				for _, it in ipairs(self:PlayersIn(el)) do
					local a = self.rng:NextNumber(0, math.pi * 2)
					local g = ground(it[2] + Vector3.new(math.cos(a) * 3, 0, math.sin(a) * 3))
					self:Telegraph(g, 7, 1.6, "Water", function()
						remote:FireAllClients("Splash", { Position = g })
						self:HitPlayers(g, 7, c.WaveDamage or 1, "Wave", 60)
					end)
				end
			elseif id == "BlueLightning" and every("bolt", c.BoltEvery or 5) then
				for _, spot in ipairs(e.Spots or {}) do
					self:Telegraph(spot, 7, 1.4, "Air", function()
						remote:FireAllClients("Lightning", { Position = spot })
						self:HitPlayers(spot, 7, c.BoltDamage or 2, "Lightning")
						if self.rng:NextNumber() < (c.FeatherChance or 0.5) then
							self.ctx.Services.DropService:Spawn("GaleFeather", 1, spot + Vector3.new(0, 2, 0), { Spread = 3 })
						end
					end)
				end
			elseif id == "Blizzard" then
				local cold = every("cold", c.ColdEvery or 3)
				local lights = self.ctx.Services.BuildingService:LightSources()
				local inside = {}
				for _, it in ipairs(self:PlayersIn(el)) do
					inside[it[1]] = true
					local p, pos = it[1], it[2]
					local warm = W(self):InCamp(pos)
					local _, spec = self.ctx.Services.CombatService.EquippedTool(p)
					if spec and spec.Light then -- คบไฟ/อาวุธมีแสง
						warm = true
					end
					for _, l in ipairs(lights) do
						if (l[1] - pos).Magnitude < math.max(18, l[2] * 0.5) then
							warm = true
						end
					end
					if p:GetAttribute("BWWarm") ~= warm then
						p:SetAttribute("BWWarm", warm)
					end
					if cold and not warm then
						W(self):Hurt(p, c.ColdDamage or 1, "Cold")
					end
				end
				for _, p in ipairs(Players:GetPlayers()) do
					if not inside[p] and p:GetAttribute("BWWarm") ~= nil then
						p:SetAttribute("BWWarm", nil)
					end
				end
			elseif id == "Spores" and every("shroom", c.ShroomEvery or 20) then
				self:SpawnShrooms(el, 4)
			elseif id == "Earthquake" and (e.T.first == nil or every("quake", c.QuakeEvery or 20)) then
				e.T.first = true
				self.ctx.State:SetAttribute("BW_QuakeAt", now)
				-- กำแพง/สิ่งก่อสร้างในไบโอมดิน: เสียเล็กน้อย (ไม่ต่ำกว่า 10%)
				for _, st in ipairs(self.ctx.Services.BuildingService:All()) do
					local pos = st:GetPivot().Position
					if self:BiomeAt(pos) == el then
						local maxHp = st:GetAttribute("MaxHealth") or 100
						local hp = st:GetAttribute("Health") or maxHp
						local dmg = math.min(maxHp * (c.QuakeWall or 0.05), hp - maxHp * 0.1)
						if dmg > 0 then
							self.ctx.Services.BuildingService:Damage(st, dmg)
						end
					end
				end
				-- พื้นแยก = โพรงแร่
				for _, it in ipairs(self:PlayersIn(el)) do
					local spot = self:SpotNear(el, it[2], 8, 22)
					if spot then
						remote:FireAllClients("Slam", { Position = spot, Radius = 10, Element = "Earth" })
						self.ctx.Services.DropService:Spawn("Iron", self.rng:NextInteger(1, 2), spot + Vector3.new(0, 2, 0), { Spread = 3 })
						self.ctx.Services.DropService:Spawn("Coal", self.rng:NextInteger(1, 2), spot + Vector3.new(0, 2, 0), { Spread = 3 })
					end
				end
			end
		end
	end
end

function BiomeWeatherService:Start(ctx)
	ctx.State:GetAttributeChangedSignal("Phase"):Connect(function()
		local phase = ctx.State:GetAttribute("Phase")
		self:StopAll()
		if phase == "Day" and ctx.Services.DirectorService:IsRunning() then
			task.delay(3, function()
				if ctx.State:GetAttribute("Phase") == "Day" then
					self:OnDay()
				end
			end)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			local ok, err = pcall(self.Tick, self)
			if not ok then
				warn("[AS] biome weather tick", err)
			end
		end
	end)
end

return BiomeWeatherService
