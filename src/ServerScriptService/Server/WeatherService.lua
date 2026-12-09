--[[
	WeatherService — สภาพอากาศทั่วไป (ทั้งแมพ) สุ่มมาทุก 3-4 วัน · อยู่ช่วงกลางวัน หายตอนพลบค่ำ
	  Clear   ท้องฟ้าแจ่มใส : เดินเร็วขึ้นนิด (client อ่าน GameState.Weather)
	  Drizzle ฝนปรอย       : กองไฟกินเชื้อเพลิงเร็วขึ้น · ต้นไม้ที่ตัดแล้วงอกไวขึ้น · ฝนหยุดแล้วมีโอกาสขึ้นรุ้ง (หีบระดับ 2 ที่ปลายรุ้ง ใครถึงก่อนได้)
	  Fog     หมอกหนา       : มองเห็นใกล้ (client)
	  Wind    ลมแรง         : ทวนลมช้า/ตามลมเร็ว (client) · ลูกธนูเบี้ยวตามลม · ไฟแรง เชื้อเพลิงหมดไว
	  Heat    คลื่นความร้อน  : หิวไว + สตามิน่าหมดไว (ยืนใต้ร่มไม้/หลังคา = ไม่โดน)
	  Storm   พายุฟ้าผ่า     : ฟ้าผ่าสุ่มรอบผู้เล่นนอกแคมป์ (วงแดงเตือนก่อน) · ถือดาบ/ของเหล็กโดนเล็งบ่อยกว่า · ผ่าโดนต้นไม้ = ได้ถ่าน
	  Hail    ลูกเห็บ        : ยืนกลางแจ้งโดนเจ็บนิดๆ (ใต้หลังคา/ใบไม้/ใกล้ต้นไม้/ในแคมป์ = ปลอดภัย)
	ดาเมจจากอากาศเบามาก (Config.Weather) และไม่มีทางทำให้ใครล้ม: เลือดต่ำกว่า DamageFloor ของเลือดสูงสุด = ไม่โดนอีก
	GameState: Weather / WeatherEnd / WindDir · Event_Rainbow (หมุดปลายรุ้ง) · Player: WeatherShelter (อยู่ในที่หลบ)
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

local WeatherService = {}

local function cfg()
	return Config.Weather or {}
end

function WeatherService:Init(ctx)
	self.ctx = ctx
	self.rng = Random.new()
	self.token = 0
	self.current = nil
	self.lastDay = nil
	self.runKey = nil
	self.shelter = {} -- [player] = { Shade = bool, Safe = bool }
	self.rayParams = RaycastParams.new()
	self.rayParams.FilterType = Enum.RaycastFilterType.Exclude
	self.overlap = OverlapParams.new()
	self.overlap.FilterType = Enum.RaycastFilterType.Include
end

---------------------------------------------------------------- ตัวช่วย
function WeatherService:RunPlayers()
	local out = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p:GetAttribute("InRun") and not p:GetAttribute("Dead") and not p:GetAttribute("Downed") then
			table.insert(out, p)
		end
	end
	return out
end

function WeatherService:Is(id)
	return self.current == id
end

local function headOf(player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local head = char and char:FindFirstChild("Head")
	if hum and head and hum.Health > 0 then
		return head, hum, char
	end
end

function WeatherService:InCamp(pos)
	local camp = self.ctx.CampPosition or Vector3.zero
	local cs = self.ctx.Services.CampService
	local r = (cs and cs.CampRadius and cs:CampRadius() or 60) + 4
	return math.abs(pos.X - camp.X) <= r and math.abs(pos.Z - camp.Z) <= r
end

-- ต้นไม้ (ยังไม่ล้ม) ที่ใกล้จุดนี้ที่สุดในระยะ radius
function WeatherService:NearestTree(pos, radius)
	local world = Workspace:FindFirstChild("World")
	if not world then
		return nil
	end
	self.overlap.FilterDescendantsInstances = { world }
	local best, bestD
	for _, p in ipairs(Workspace:GetPartBoundsInRadius(pos, radius, self.overlap)) do
		local node = p:FindFirstAncestorWhichIsA("Model")
		while node and not CollectionService:HasTag(node, "ResourceNode") do
			node = node.Parent and node.Parent:IsA("Model") and node.Parent or nil
		end
		if node and node:GetAttribute("Node") == "Tree" and not node:GetAttribute("Depleted") then
			local np = node:GetPivot().Position
			local d = Vector3.new(np.X - pos.X, 0, np.Z - pos.Z).Magnitude
			if not bestD or d < bestD then
				best, bestD = node, d
			end
		end
	end
	return best, bestD
end

-- มีอะไรบังหัวไหม (หลังคา/ใบไม้/หินยื่น/ถ้ำ) · ใกล้ลำต้นไม้ก็นับ (พุ่มโปร่ง ยิงขึ้นไม่โดน)
function WeatherService:Shade(player)
	local head, _, char = headOf(player)
	if not head then
		return false
	end
	local ignore = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	local drops = Workspace:FindFirstChild("Drops")
	if drops then
		table.insert(ignore, drops)
	end
	self.rayParams.FilterDescendantsInstances = ignore
	local from = head.Position + Vector3.new(0, 1, 0)
	for _, off in ipairs({ Vector3.zero, Vector3.new(1.5, 0, 0), Vector3.new(-1.5, 0, 0) }) do
		local hit = Workspace:Raycast(from + off, Vector3.new(0, 150, 0), self.rayParams)
		if hit then
			return true
		end
	end
	local _, d = self:NearestTree(char:GetPivot().Position, cfg().HailTreeSafe or 10)
	return d ~= nil
end

-- ดาเมจเบาๆ จากอากาศ · ไม่ลดต่ำกว่า DamageFloor ของเลือดสูงสุด (ไม่มีทางล้ม/ตายเพราะอากาศ)
function WeatherService:Hurt(player, amount, source, opts)
	local _, hum = headOf(player)
	if not hum then
		return
	end
	local floor = hum.MaxHealth * (cfg().DamageFloor or 0.2)
	if hum.Health - amount < floor then
		amount = hum.Health - floor
	end
	if amount >= 0.5 then
		self.ctx.Services.SurvivalService:Damage(player, amount, source, opts)
	elseif opts and opts.Knockback then
		self.ctx.Remotes.Get("HitFx"):FireClient(player, "Knockback", { Velocity = opts.Knockback })
	end
end

-- ยืนในไบโอมที่มีสภาพอากาศเฉพาะไบโอมอยู่ = อากาศทั่วไปไม่ซ้อน
function WeatherService:Overridden(pos)
	local bw = self.ctx.Services.BiomeWeatherService
	return pos ~= nil and bw ~= nil and bw:EventAt(pos) ~= nil
end

---------------------------------------------------------------- ตัวคูณที่ระบบอื่นเรียก
function WeatherService:FuelMult()
	local c = cfg()
	if self.current == "Drizzle" or self.current == "Storm" then
		return c.DrizzleFuel or 1.2
	elseif self.current == "Wind" then
		return c.WindFuel or 1.3
	end
	return 1
end

function WeatherService:HungerMult(player)
	if self.current == "Heat" then
		local s = self.shelter[player]
		if not (s and s.Shade) then
			return cfg().HeatHunger or 1.3
		end
	end
	return 1
end

function WeatherService:RegrowMult()
	if self.current == "Drizzle" or self.current == "Storm" then
		return cfg().DrizzleRegrow or 0.7
	end
	return 1
end

-- ลูกธนูเบี้ยวตามลม (aim = ทิศหน่วย)
function WeatherService:WindAim(aim)
	if self.current ~= "Wind" then
		return aim
	end
	local w = self.ctx.State:GetAttribute("WindDir")
	if typeof(w) ~= "Vector3" then
		return aim
	end
	return (aim + w * (cfg().WindArrow or 0.07)).Unit
end

---------------------------------------------------------------- เลือก/ตั้งสภาพอากาศ
function WeatherService:Pick()
	local list, total = {}, 0
	for id, w in pairs(cfg().Weights or {}) do
		table.insert(list, { id, w })
		total += w
	end
	table.sort(list, function(a, b)
		return a[1] < b[1]
	end)
	local roll = self.rng:NextNumber() * total
	for _, e in ipairs(list) do
		roll -= e[2]
		if roll <= 0 then
			return e[1]
		end
	end
	return list[1] and list[1][1]
end

function WeatherService:Set(id, duration)
	local s = self.ctx.State
	self.token += 1
	local token = self.token
	self.current = id
	s:SetAttribute("Weather", id)
	local now = Workspace:GetServerTimeNow()
	local phaseEnd = s:GetAttribute("PhaseEnd") or (now + 150)
	local untilT = duration and (now + duration) or phaseEnd
	s:SetAttribute("WeatherEnd", untilT)
	if id == "Wind" then
		local a = self.rng:NextNumber(0, math.pi * 2)
		s:SetAttribute("WindDir", Vector3.new(math.cos(a), 0, math.sin(a)))
	else
		s:SetAttribute("WindDir", nil)
	end
	if not id then
		return
	end
	local c = cfg()
	local NAMES = {
		Clear = "☀️ Clear skies today: you move a little faster",
		Drizzle = "🌧️ Light rain today: the fire burns faster, trees regrow faster",
		Fog = "🌫️ Thick fog today: keep a torch close, beasts sneak up",
		Wind = "💨 Strong wind today: slow against it, fast with it, arrows drift",
		Heat = "🔥 Heat wave today: hunger and stamina drain faster, rest in the shade",
		Storm = "⚡ Thunderstorm today: watch for red circles, metal weapons attract lightning",
		Hail = "🧊 Hailstorm today: stay under roofs or trees",
	}
	self.ctx.Broadcast(NAMES[id] or id, "Info")
	-- ฝน: ต้นไม้ที่ล้มอยู่งอกไวขึ้น (เร่งเวลาที่เหลือ)
	if id == "Drizzle" or id == "Storm" then
		local rs = self.ctx.Services.ResourceService
		if rs and rs.felled then
			local nowC = os.clock()
			for node, entry in pairs(rs.felled) do
				local left = entry.Due - nowC
				if left > 5 then
					rs:ScheduleTree(node, left * self:RegrowMult(), entry.Night)
				end
			end
		end
	end
	-- ฝนปรอย: หยุดก่อนค่ำ แล้วอาจมีรุ้ง
	if id == "Drizzle" then
		local stopAt = now + (phaseEnd - now) * (c.DrizzleStop or 0.62)
		s:SetAttribute("WeatherEnd", stopAt)
		task.delay(math.max(1, stopAt - now), function()
			if token ~= self.token or self.current ~= "Drizzle" then
				return
			end
			self.current = nil
			s:SetAttribute("Weather", nil)
			if self.rng:NextNumber() < (c.RainbowChance or 0.6) then
				self:Rainbow(token)
			end
		end)
	end
end

function WeatherService:Clear()
	self.token += 1
	self.current = nil
	local s = self.ctx.State
	s:SetAttribute("Weather", nil)
	s:SetAttribute("WeatherEnd", nil)
	s:SetAttribute("WindDir", nil)
	s:SetAttribute("Event_Rainbow", nil)
	if self.rainbowChest then
		self.rainbowChest:Destroy()
		self.rainbowChest = nil
	end
	for _, p in ipairs(Players:GetPlayers()) do
		p:SetAttribute("WeatherShelter", nil)
	end
end

-- ตอนเช้า: ห่างครั้งก่อน >= MinGap วัน = ลุ้น · >= MaxGap = มาแน่
--   นับ "วันที่เล่นจริง" (DirectorService.played เหมือนฝูงบุก) ไม่ใช่เลขวัน: ตัวคูณ x วันกระโดดเลขวัน ไม่ทำให้อากาศมาทุกวัน
function WeatherService:OnDay()
	local s = self.ctx.State
	local day = (self.ctx.Services.DirectorService.played or 0) + 1
	local key = tostring(s:GetAttribute("Seed")) .. ":" .. tostring(self.ctx.Services.DirectorService.runId)
	if key ~= self.runKey or not self.lastDay or day < self.lastDay then
		self.runKey = key
		self.lastDay = day -- เริ่มรอบใหม่: นับจากวันนี้
	end
	local c = cfg()
	local forced = s:GetAttribute("ForceWeather")
	if forced then
		self.lastDay = day
		self:Set(forced)
		return
	end
	if c.Enabled == false then
		return
	end
	local gap = day - self.lastDay
	local go = gap >= (c.MaxGap or 4) or (gap >= (c.MinGap or 3) and self.rng:NextNumber() < (c.ChanceAtMin or 0.5))
	if go then
		self.lastDay = day
		self:Set(self:Pick())
	end
end

---------------------------------------------------------------- รุ้งกินน้ำ: หีบระดับ 2 ที่ปลายรุ้ง (คนแรกที่ถึงได้)
function WeatherService:Rainbow(token)
	local ev = self.ctx.Services.EventService
	local pos = ev and ev:FindSpot(140, 520, 20)
	if not pos then
		return
	end
	local s = self.ctx.State
	local PropBuilder = require(ReplicatedStorage.Shared.PropBuilder)
	local folder = ev:Folder()
	local cf = CFrame.new(pos) * CFrame.Angles(0, self.rng:NextNumber(0, math.pi * 2), 0)
	-- หีบระดับ 2 (เดิมระดับ 3 — ของดีเกินไป)
	local chest = PropBuilder.Imported("Chest2Open", cf, 6.4, folder, true) or PropBuilder.Imported("Chest2", cf, 6.4, folder, true)
	if not chest then
		chest = Instance.new("Model")
		local box = Instance.new("Part")
		box.Name = "Body"
		box.Size = Vector3.new(4, 3.6, 3)
		box.CFrame = cf * CFrame.new(0, 1.8, 0)
		box.Anchored = true
		box.Color = Color3.fromRGB(240, 200, 80)
		box.Material = Enum.Material.WoodPlanks
		box.Parent = chest
		chest.PrimaryPart = box
		chest.Parent = folder
	end
	chest.Name = "RainbowChest"
	self.rainbowChest = chest
	local body = chest.PrimaryPart or chest:FindFirstChildWhichIsA("BasePart", true)
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 220, 140)
	glow.Range = 24
	glow.Brightness = 1.6
	glow.Parent = body
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Open"
	prompt.ObjectText = "Rainbow Chest"
	prompt.HoldDuration = 1
	prompt.MaxActivationDistance = 13
	prompt.RequiresLineOfSight = false
	prompt.Parent = body
	s:SetAttribute("Event_Rainbow", pos)
	self.ctx.Broadcast("🌈 A rainbow appeared! A treasure chest waits at its end, first one there takes it", "Success")
	local taken = false
	prompt.Triggered:Connect(function(player)
		if taken or not player:GetAttribute("InRun") or self.ctx.Services.SurvivalService:IsIncapacitated(player) then
			return
		end
		taken = true
		prompt.Enabled = false
		local loot = self.ctx.Services.LootService
		local p = chest:GetPivot().Position + Vector3.new(0, 2, 0)
		local got = loot:GiveTierLoot(2, p, Random.new())
		self.ctx.Remotes.Get("HitFx"):FireClient(player, "Loot", { Items = got, Position = p, Chest = true })
		loot:ChestFx(chest, p, 2)
		self.ctx.Broadcast(string.format("🌈 %s found the rainbow treasure!", player.DisplayName), "Success")
		s:SetAttribute("Event_Rainbow", nil)
		task.delay(4, function()
			if chest.Parent then
				chest:Destroy()
			end
		end)
	end)
	-- รุ้งจางตอนค่ำ (Clear ตอนเปลี่ยนเฟส) หรือครบเวลา
	task.delay(cfg().RainbowTime or 75, function()
		if self.rainbowChest == chest and not taken then
			s:SetAttribute("Event_Rainbow", nil)
			chest:Destroy()
			self.rainbowChest = nil
		end
	end)
	return token
end

---------------------------------------------------------------- พายุ / ลูกเห็บ / ที่หลบ
local function holdsMetal(player)
	local char = player.Character
	local tool = char and char:FindFirstChildOfClass("Tool")
	if not tool then
		return false
	end
	local id = tostring(tool:GetAttribute("ItemId") or "")
	local kind = tool:GetAttribute("Kind")
	return id:find("Iron") ~= nil or id:find("Sword") ~= nil or id:find("Blade") ~= nil or kind == "Sword"
end

function WeatherService:Strike(token)
	local c = cfg()
	local pool, total = {}, 0
	for _, p in ipairs(self:RunPlayers()) do
		local head = headOf(p)
		if head and not self:InCamp(head.Position) and not self:Overridden(head.Position) then
			local w = holdsMetal(p) and (c.StormMetalMult or 2) or 1
			table.insert(pool, { p, w, head.Position })
			total += w
		end
	end
	if #pool == 0 then
		return
	end
	local roll = self.rng:NextNumber() * total
	local pick = pool[1]
	for _, e in ipairs(pool) do
		roll -= e[2]
		if roll <= 0 then
			pick = e
			break
		end
	end
	local base = pick[3]
	-- ลงใกล้ต้นไม้ (ถ้ามี) บางครั้ง: ต้นไม้ไหม้ = ถ่าน
	local tree = self.rng:NextNumber() < 0.45 and self:NearestTree(base, 26) or nil
	local target
	if tree then
		target = tree:GetPivot().Position
	else
		local a, d = self.rng:NextNumber(0, math.pi * 2), self.rng:NextNumber(0, c.StormSpread or 12)
		target = base + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
	end
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { Workspace.Terrain }
	local hit = Workspace:Raycast(Vector3.new(target.X, target.Y + 60, target.Z), Vector3.new(0, -200, 0), rp)
	local ground = hit and hit.Position or target
	local radius = c.StormRadius or 7
	local warn = c.StormWarn or 1.6
	local remote = self.ctx.Remotes.Get("HitFx")
	remote:FireAllClients("BossTelegraph", { Pos = ground, Radius = radius, Time = warn, Element = "Air" })
	task.delay(warn, function()
		if token ~= self.token or self.current ~= "Storm" then
			return
		end
		remote:FireAllClients("Lightning", { Position = ground })
		for _, p in ipairs(self:RunPlayers()) do
			local head = headOf(p)
			if head and Vector3.new(head.Position.X - ground.X, 0, head.Position.Z - ground.Z).Magnitude <= radius and math.abs(head.Position.Y - ground.Y) < 18 then
				self:Hurt(p, c.StormDamage or 2, "Lightning")
			end
		end
		if tree and tree.Parent and not tree:GetAttribute("Depleted") then
			local rs = self.ctx.Services.ResourceService
			rs:Fell(tree, ground + Vector3.new(4, 0, 0))
			local n = self.rng:NextInteger(c.TreeCoal and c.TreeCoal[1] or 3, c.TreeCoal and c.TreeCoal[2] or 5)
			self.ctx.Services.DropService:Spawn("Coal", n, ground + Vector3.new(0, 3, 0), { Spread = 4 })
			remote:FireAllClients("Slam", { Position = ground, Radius = 10, Element = "Fire" })
		end
	end)
end

function WeatherService:Start(ctx)
	ctx.State:GetAttributeChangedSignal("Phase"):Connect(function()
		local phase = ctx.State:GetAttribute("Phase")
		self:Clear()
		if phase == "Day" and ctx.Services.DirectorService:IsRunning() then
			task.delay(2, function()
				if ctx.State:GetAttribute("Phase") == "Day" then
					self:OnDay()
				end
			end)
		end
	end)
	ctx.Remotes.Get("HitFx") -- สร้างไว้ก่อน
	-- ลูปหลัก: ที่หลบ (ทุก 1 วิ) · ลูกเห็บ (ทุก HailEvery วิ) · ฟ้าผ่า (สุ่มทุก StormEvery วิ)
	task.spawn(function()
		local hailT, stormT = 0, 4
		while true do
			task.wait(1)
			local cur = self.current
			local c = cfg()
			if cur == "Hail" or cur == "Heat" then
				for _, p in ipairs(Players:GetPlayers()) do
					if p:GetAttribute("InRun") then
						local ok, shade = pcall(self.Shade, self, p)
						shade = ok and shade or false
						local head = headOf(p)
						local safe = shade or (cur == "Hail" and head ~= nil and self:InCamp(head.Position))
						self.shelter[p] = { Shade = shade, Safe = safe }
						if p:GetAttribute("WeatherShelter") ~= safe then
							p:SetAttribute("WeatherShelter", safe)
						end
					end
				end
			else
				if next(self.shelter) then
					self.shelter = {}
				end
			end
			if cur == "Hail" then
				hailT += 1
				if hailT >= (c.HailEvery or 3) then
					hailT = 0
					for _, p in ipairs(self:RunPlayers()) do
						local s = self.shelter[p]
						local hd = headOf(p)
						if s and not s.Safe and not self:Overridden(hd and hd.Position) then
							self:Hurt(p, c.HailDamage or 1, "Hail")
						end
					end
				end
			end
			if cur == "Storm" then
				stormT -= 1
				if stormT <= 0 then
					local ev = c.StormEvery or { 6, 10 }
					stormT = self.rng:NextInteger(ev[1], ev[2])
					local ok, err = pcall(self.Strike, self, self.token)
					if not ok then
						warn("[AS] weather strike", err)
					end
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		self.shelter[p] = nil
	end)
end

return WeatherService
