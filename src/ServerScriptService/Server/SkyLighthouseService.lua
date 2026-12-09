--[[
	SkyLighthouseService — ปราสาทประภาคารลอยฟ้า + ดันเจี้ยนชั้น 1 (รอบละครั้ง)
	  กองไฟถึงเลเวล 5 -> ปราสาทลอยฟ้า (Assets.Props.SkyCitadel · blender/sky_citadel.py) ลอยลงมาเหนือไบโอมดินโซนลึกสุด
	    ฉากเปิด (Cinematics.SkyLighthouse) · โคมคริสตัลบนยอดประภาคารจุดติด + ลำแสงหมุนกวาด · หมุด 🗼 บนแผนที่
	  ใต้เกาะ (บนพื้น) = ประตูวาร์ป + เสาแสงเชื่อมขึ้นไปหาเกาะ -> เข้า = ดันเจี้ยนชั้น 1 (ถ้ำคริสตัลบนฟ้า Y = DUNGEON_Y)
	  ดันเจี้ยนชั้น 1 (ไว้ฟาร์ม):
	    ห้องโถงทางเข้า (ประตูกลับ) -> ถ้ำ 1 -> ถ้ำ 2 -> โถงผู้พิทักษ์ (บอส + หีบสมบัติ)
	    มอนในแต่ละถ้ำ: เกิดเมื่อมีคนเดินเข้าใกล้ · กวาดหมดแล้ว ROOM_RESPAWN วินาทีเกิดชุดใหม่
	    คริสตัล (ResourceNode TerraCrystal + Gems): ทุบแตก = ได้เพชร (Ruby) · งอกใหม่ CRYSTAL_REGROW วินาที
	    บอส (ผู้พิทักษ์คริสตัล) ตาย -> หีบเปิดได้คนละครั้ง (ของระดับทอง + เพชร) · บอสเกิดใหม่ BOSS_RESPAWN -> หีบล็อกใหม่ เปิดได้อีก
	  กลับล็อบบี้ = ลบทั้งหมด
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local PropBuilder = require(ReplicatedStorage.Shared.PropBuilder)

local SkyLighthouseService = {}

local CAMP_LEVEL = 5
local DUNGEON_Y = 4600 -- ถ้ำคริสตัล (AtmosphereController: Y > 4200 = บรรยากาศถ้ำ)
local ROOM_RESPAWN = 90
local BOSS_RESPAWN = 240
local CRYSTAL_REGROW = 150
local TEAL = Color3.fromRGB(90, 235, 255)
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles

-- ห้องในดันเจี้ยน (พิกัดในเฟรมดันเจี้ยน: -Z = ลึกเข้าไป) · W/H/L = กว้าง/สูง/ยาว
local ROOMS = {
	{ Name = "Hall", C = V(0, 0, 150), W = 54, H = 26, L = 50 },
	{ Name = "Cave1", C = V(0, 0, 62), W = 84, H = 32, L = 74, Mobs = { "MossWolf", "MossWolf", "MossWolf", "Thornboar" }, Crystals = 5 },
	{ Name = "Cave2", C = V(34, 0, -34), W = 84, H = 32, L = 74, Mobs = { "Thornboar", "Thornboar", "StoneBear", "MossWolf" }, Crystals = 6 },
	{ Name = "Boss", C = V(0, 0, -140), W = 104, H = 42, L = 86, Crystals = 4 },
}
local CORRIDORS = { -- จาก -> ถึง (กว้าง 16)
	{ V(0, 0, 125), V(0, 0, 99) },
	{ V(0, 0, 25), V(34, 0, 3) },
	{ V(34, 0, -71), V(0, 0, -97) },
}

function SkyLighthouseService:Init(ctx)
	self.ctx = ctx
	self.spawned = false
	self.rooms = {}
	self.fills = {}
end

local function part(parent, props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		p[k] = v
	end
	p.Parent = parent
	return p
end

local function light(p, color, range, bright)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = color, range, bright, false
	l.Parent = p
	return l
end

---------------------------------------------------------------- จุดเกิด: ไบโอมดิน โซนลึกสุด (ไกลแคมป์ที่สุดที่ยังเป็นไบโอมดิน)
function SkyLighthouseService:FindSpot()
	local layout = self.ctx.Layout
	local site = layout.Sites.Earth
	local rng = Random.new()
	local maxR = layout.Half - layout.EdgeOcean - 110
	local best, bestR
	for _ = 1, 500 do
		local a = site.Angle + rng:NextNumber(-0.5, 0.5)
		local r = rng:NextNumber(site.Dist * 0.85, maxR)
		local x, z = math.cos(a) * r, math.sin(a) * r
		local h, biome, lava = layout:HeightAt(x, z)
		local ok = biome == "Earth" and not lava and h > layout.WaterLevel + 4
		if ok then
			for _, o in ipairs({ { 18, 0 }, { -18, 0 }, { 0, 18 }, { 0, -18 }, { 12, 12 }, { -12, -12 } }) do
				if math.abs(layout:HeightAt(x + o[1], z + o[2]) - h) > 4 then
					ok = false
					break
				end
			end
		end
		if ok then
			for _, sp in ipairs(layout.Specials) do
				if (V(x, 0, z) - V(sp.Position.X, 0, sp.Position.Z)).Magnitude < (sp.Radius or 120) + 90 then
					ok = false
					break
				end
			end
		end
		if ok and (not bestR or r > bestR) then
			best, bestR = V(x, h, z), r
		end
	end
	if not best then
		local h = layout:HeightAt(site.X, site.Z)
		best = V(site.X, h, site.Z)
	end
	return best
end

---------------------------------------------------------------- ประตู: กด E ที่ระดับพื้น หรือเดินทะลุม่าน
function SkyLighthouseService:HookGate(veil, groundY, onEnter)
	local last = {}
	local function go(p)
		if last[p] and os.clock() - last[p] < 3 then
			return
		end
		last[p] = os.clock()
		onEnter(p)
	end
	local att = Instance.new("Attachment")
	att.Name = "PromptPoint"
	att.Parent = veil
	att.WorldPosition = V(veil.Position.X, groundY + 3.5, veil.Position.Z)
	local prompt = veil:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		prompt.Parent = att
		prompt.MaxActivationDistance = 16
		prompt.Triggered:Connect(go)
	end
	local pad = part(veil.Parent, {
		Name = "GateTouch", Size = V(math.max(6, veil.Size.X * 0.8), 9, 3),
		CFrame = CF(veil.Position.X, groundY + 4.5, veil.Position.Z) * (veil.CFrame - veil.Position),
		Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = true,
	})
	pad.Touched:Connect(function(hit)
		local p = Players:GetPlayerFromCharacter(hit.Parent)
		if p and hit.Name == "HumanoidRootPart" then
			go(p)
		end
	end)
end

---------------------------------------------------------------- ปราสาทเกาะลอยฟ้า (Terrain จริง: หญ้า/หิน/น้ำ + เสาหินอ่อน + วิหารยอดเกาะ)
--   ชั้นลอยซ้อน 4 ชั้นเรียวขึ้นไป (เมืองลอยฟ้าหลายชั้น) · เสาหินอ่อน + คานค้ำระหว่างชั้น · รากหินกรวยห้อยลง + คริสตัลห้อย
--   ลานหญ้ามีเนิน/ต้นไม้/ดอกไม้/บ้านหลังคาฟ้า/บ่อน้ำ · น้ำตกไหลเป็นทอดๆ จากทุกชั้น · เกาะเล็กลอยรอบๆ · ปุยเมฆรอบฐาน
--   ยอดเกาะ: หอปราสาทหลัก 8 เหลี่ยม + ยอดแหลมหลังคาฟ้า + ป้อม 4 มุม (BuildSummit)
local ISLAND_Y = 160 -- ชั้นล่างสุดสูงจากพื้นกี่ stud
local R0 = 112
local FLOORS = { { 0, 1.0 }, { 42, 0.74 }, { 78, 0.52 }, { 106, 0.32 } } -- (ความสูงจากชั้นล่าง, สัดส่วนรัศมี)
SkyLighthouseService.Floors, SkyLighthouseService.R0 = FLOORS, R0
local MARBLE = Color3.fromRGB(240, 236, 228)
local ROOF = Color3.fromRGB(64, 120, 210)
local M = Enum.Material

-- จดทุกการเติม Terrain ไว้ (ลบตอนจบรอบ = เติม Air ทับที่เดิม ไม่กินพื้นดินรอบๆ)
function SkyLighthouseService:Fill(kind, a, b, c, mat)
	local t = Workspace.Terrain
	if kind == "Ball" then
		t:FillBall(a, b, mat)
	elseif kind == "Cyl" then
		t:FillCylinder(a, b, c, mat)
	else
		t:FillBlock(a, b, mat)
	end
	table.insert(self.fills, { kind, a, b, c })
end

local function column(parent, base, h, d)
	part(parent, { Name = "Column", Shape = Enum.PartType.Cylinder, Size = V(h, d, d), CFrame = CF(base + V(0, h / 2, 0)) * ANG(0, 0, math.pi / 2), Color = MARBLE, Material = M.Marble })
	part(parent, { Name = "ColumnBase", Size = V(d + 1.4, 1.2, d + 1.4), CFrame = CF(base + V(0, 0.6, 0)), Color = MARBLE, Material = M.Marble })
	part(parent, { Name = "ColumnCap", Size = V(d + 1.6, 1.2, d + 1.6), CFrame = CF(base + V(0, h - 0.6, 0)), Color = MARBLE, Material = M.Marble })
end

local function wedgeRoof(parent, cf, w, d, h, color)
	for k = -1, 1, 2 do
		local wedge = Instance.new("WedgePart")
		wedge.Anchored = true
		wedge.Name = "Roof"
		wedge.Size = V(w, h, d / 2)
		wedge.CFrame = cf * CF(0, h / 2, k * d / 4) * ANG(0, k == 1 and math.pi or 0, 0)
		wedge.Color, wedge.Material = color, M.Slate
		wedge.Parent = parent
	end
end

local function cottage(parent, cf, rng)
	local w, d, h = rng:NextNumber(9, 12), rng:NextNumber(8, 10), rng:NextNumber(7, 9)
	part(parent, { Name = "House", Size = V(w, h, d), CFrame = cf * CF(0, h / 2, 0), Color = Color3.fromRGB(244, 238, 224), Material = M.Plaster })
	part(parent, { Name = "Trim", Size = V(w + 0.4, 0.8, d + 0.4), CFrame = cf * CF(0, 0.4, 0), Color = Color3.fromRGB(150, 140, 130), Material = M.Cobblestone })
	part(parent, { Name = "Door", Size = V(2.6, 4.4, 0.4), CFrame = cf * CF(0, 2.6, -d / 2 - 0.1), Color = Color3.fromRGB(110, 76, 48), Material = M.Wood })
	for k = -1, 1, 2 do
		part(parent, { Name = "Window", Size = V(1.8, 1.8, 0.3), CFrame = cf * CF(k * w * 0.3, h * 0.6, -d / 2 - 0.1), Color = Color3.fromRGB(255, 222, 150), Material = M.Neon })
	end
	wedgeRoof(parent, cf * CF(0, h, 0), w + 1.6, d + 2, 4.4, ROOF)
	part(parent, { Name = "Chimney", Size = V(1.6, 3.4, 1.6), CFrame = cf * CF(w * 0.28, h + 3, d * 0.15), Color = Color3.fromRGB(150, 120, 100), Material = M.Brick })
end

-- ศาลาหินอ่อนเล็ก (ลานกลางชั้น) : เสา 4 ต้น + หลังคาฟ้า
local function pavilion(parent, cf)
	part(parent, { Name = "PavilionFloor", Shape = Enum.PartType.Cylinder, Size = V(1, 16, 16), CFrame = cf * CF(0, 0.5, 0) * ANG(0, 0, math.pi / 2), Color = MARBLE, Material = M.Marble })
	for k = 0, 3 do
		local a = k * math.pi / 2 + math.pi / 4
		column(parent, (cf * CF(math.cos(a) * 5.6, 1, math.sin(a) * 5.6)).Position, 9, 1.6)
	end
	part(parent, { Name = "PavilionTop", Size = V(15, 1, 15), CFrame = cf * CF(0, 10.5, 0), Color = MARBLE, Material = M.Marble })
	wedgeRoof(parent, cf * CF(0, 11, 0), 15, 15, 4, ROOF)
end

-- หลังคากรวย (ทรงกระบอกซ้อนเรียวขึ้น) + ยอดทอง
local function cone(parent, base, r, h, color)
	local n = 6
	for k = 0, n - 1 do
		local rr = r * (1 - k / n)
		part(parent, { Name = "Spire", Shape = Enum.PartType.Cylinder, Size = V(h / n + 0.05, rr * 2, rr * 2), CFrame = CF(base + V(0, h / n * (k + 0.5), 0)) * ANG(0, 0, math.pi / 2), Color = color, Material = M.Slate, CanCollide = false })
	end
	part(parent, { Name = "SpireTip", Shape = Enum.PartType.Ball, Size = V(1.4, 1.4, 1.4), CFrame = CF(base + V(0, h + 0.6, 0)), Color = Color3.fromRGB(255, 210, 110), Material = M.Foil, CanCollide = false })
end

local function lantern(parent, pos)
	part(parent, { Name = "LampPost", Size = V(0.5, 5, 0.5), CFrame = CF(pos + V(0, 2.5, 0)), Color = Color3.fromRGB(60, 56, 54), Material = M.Metal })
	local l = part(parent, { Name = "Lamp", Size = V(1.4, 1.6, 1.4), CFrame = CF(pos + V(0, 5.6, 0)), Color = Color3.fromRGB(255, 214, 140), Material = M.Neon, CanCollide = false })
	light(l, Color3.fromRGB(255, 200, 130), 18, 1.2)
end

-- กำแพงหินอ่อนมีใบเสมารอบขอบชั้น (เว้นช่องน้ำตก/บันได) + หอคอยหลังคากรวยฟ้า + โคมไฟ
function SkyLighthouseService:BuildWalls(i, B, model, gaps)
	local f = FLOORS[i]
	local y, R = B.Y + f[1], R0 * f[2]
	local wr = R - 3
	local n = math.floor(2 * math.pi * wr / 7)
	local wh = i == 1 and 5 or 4
	for k = 1, n do
		local a = (k - 0.5) / n * math.pi * 2
		local skip = false
		for _, g in ipairs(gaps) do
			if math.abs((a - g + math.pi) % (2 * math.pi) - math.pi) < 0.1 then
				skip = true
			end
		end
		if not skip then
			local seg = 2 * wr * math.sin(math.pi / n) + 0.3
			local cf = CF(B.X + math.cos(a) * wr, y + 0.6 + wh / 2, B.Z + math.sin(a) * wr) * ANG(0, -a, 0)
			part(model, { Name = "Wall", Size = V(2, wh, seg), CFrame = cf, Color = MARBLE, Material = M.Marble })
			part(model, { Name = "WallTop", Size = V(2.6, 0.6, seg), CFrame = cf * CF(0, wh / 2 + 0.3, 0), Color = Color3.fromRGB(214, 208, 198), Material = M.Marble })
			if k % 2 == 0 then
				part(model, { Name = "Merlon", Size = V(2, 1.6, seg * 0.5), CFrame = cf * CF(0, wh / 2 + 1.4, 0), Color = MARBLE, Material = M.Marble })
			end
			if k % 6 == 0 then
				lantern(model, V(B.X + math.cos(a) * (wr - 3), y + 0.6, B.Z + math.sin(a) * (wr - 3)))
			end
		end
	end
	local towers = i == 1 and 6 or (i == 2 and 4 or 3)
	for k = 1, towers do
		local a = k / towers * math.pi * 2 + 0.26
		local p = V(B.X + math.cos(a) * wr, y + 0.4, B.Z + math.sin(a) * wr)
		local th = i == 1 and 18 or 14
		local tr = i == 1 and 3.6 or 3
		part(model, { Name = "Tower", Shape = Enum.PartType.Cylinder, Size = V(th, tr * 2, tr * 2), CFrame = CF(p + V(0, th / 2, 0)) * ANG(0, 0, math.pi / 2), Color = MARBLE, Material = M.Marble })
		part(model, { Name = "TowerRim", Shape = Enum.PartType.Cylinder, Size = V(1.2, tr * 2 + 1.6, tr * 2 + 1.6), CFrame = CF(p + V(0, th + 0.6, 0)) * ANG(0, 0, math.pi / 2), Color = Color3.fromRGB(214, 208, 198), Material = M.Marble })
		part(model, { Name = "TowerBand", Shape = Enum.PartType.Cylinder, Size = V(0.6, tr * 2 + 0.3, tr * 2 + 0.3), CFrame = CF(p + V(0, th * 0.6, 0)) * ANG(0, 0, math.pi / 2), Color = TEAL, Material = M.Neon })
		for w = 0, 2 do
			local wa = a + math.pi + (w - 1) * 0.7
			part(model, { Name = "TowerWindow", Size = V(0.4, 2, 1.2), CFrame = CF(p + V(math.cos(wa) * tr, th * 0.78, math.sin(wa) * tr)) * ANG(0, -wa, 0), Color = Color3.fromRGB(255, 220, 150), Material = M.Neon })
		end
		cone(model, p + V(0, th + 1.2, 0), tr + 1.4, tr * 3.2, ROOF)
		-- ธงสีฟ้าบนยอด
		part(model, { Name = "FlagPole", Size = V(0.3, 5, 0.3), CFrame = CF(p + V(0, th + 1.2 + tr * 3.2 + 3, 0)), Color = Color3.fromRGB(80, 70, 60), Material = M.Wood })
		part(model, { Name = "Flag", Size = V(0.15, 1.8, 3), CFrame = CF(p + V(0, th + 1.2 + tr * 3.2 + 4.4, 0)) * ANG(0, -a, 0) * CF(0, 0, 1.6), Color = TEAL, Material = M.Fabric, CanCollide = false })
	end
end

-- บันไดหินลอยวนขึ้นจากชั้น i ไปชั้น i+1 (ริมนอกของชั้นบน) · คืนมุมที่บันไดขึ้นถึง (เว้นกำแพงตรงนั้น)
function SkyLighthouseService:BuildStairs(i, B, model, a0)
	local f, nx = FLOORS[i], FLOORS[i + 1]
	local Rn = R0 * nx[2]
	local r = Rn + 5
	local y0, y1 = B.Y + f[1] + 0.8, B.Y + nx[1] + 0.4
	local steps = math.floor((y1 - y0) / 1.4)
	local span = (steps * 3.2) / r
	for k = 0, steps do
		local t = k / steps
		local a = a0 + span * t
		local p = V(B.X + math.cos(a) * r, y0 + (y1 - y0) * t, B.Z + math.sin(a) * r)
		local cf = CF(p) * ANG(0, -a, 0)
		part(model, { Name = "SkyStep", Size = V(7, 1, 3.4), CFrame = cf, Color = k % 2 == 0 and MARBLE or Color3.fromRGB(222, 216, 206), Material = M.Marble })
		part(model, { Name = "StepRock", Size = V(5.6, 2.2, 2.6), CFrame = cf * CF(0, -1.5, 0), Color = Color3.fromRGB(150, 130, 112), Material = M.Sandstone, CanCollide = false })
		if k % 5 == 0 then
			part(model, { Name = "StepGlow", Size = V(0.6, 0.3, 0.6), CFrame = cf * CF(3.2, 0.65, 0), Color = TEAL, Material = M.Neon, CanCollide = false })
		end
	end
	-- ทางขึ้นถึงขอบชั้นบน
	local aTop = a0 + span
	return aTop
end

function SkyLighthouseService:BuildFloor(i, B, rng, model)
	local f = FLOORS[i]
	local y, R = B.Y + f[1], R0 * f[2]
	local nxt = FLOORS[i + 1]
	-- พื้นหิน + ขอบหน้าผาขรุขระ (ต่ำกว่าผิว) + ลานหญ้าหนา + เนิน + หญ้าใบ
	self:Fill("Cyl", CF(B.X, y - 7, B.Z), 14, R, M.Rock)
	local nb = math.floor(R / 6)
	for k = 1, nb do
		local a = k / nb * math.pi * 2 + rng:NextNumber(-0.15, 0.15)
		self:Fill("Ball", V(B.X + math.cos(a) * (R - 2), y - rng:NextNumber(11, 15), B.Z + math.sin(a) * (R - 2)), rng:NextNumber(5, 8), nil, ({ M.Rock, M.Limestone, M.Sandstone, M.Rock })[k % 4 + 1])
	end
	self:Fill("Cyl", CF(B.X, y - 1, B.Z), 6, R - 1.5, M.Grass)
	for _ = 1, math.max(1, math.floor(R / 28)) do
		local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(0.3, 0.65) * R
		self:Fill("Ball", V(B.X + math.cos(a) * r, y - 9, B.Z + math.sin(a) * r), rng:NextNumber(11, 14), nil, M.Grass)
	end
	for _ = 1, math.floor(R / 14) do
		local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(0.1, 0.85) * R
		self:Fill("Cyl", CF(B.X + math.cos(a) * r, y - 0.6, B.Z + math.sin(a) * r), 5, rng:NextNumber(5, 11), M.LeafyGrass)
	end
	-- ทางเดินหินโค้งรอบชั้น (ใต้วงเสา)
	local inner = nxt and R0 * nxt[2] + 6 or 10
	-- ต้นไม้ / พุ่มไม้ / ดอกไม้ (ของประดับ: ไม่ใช่ต้นไม้ที่ตัดได้)
	local n = math.floor(R / 9)
	for k = 1, n do
		local a = k / n * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
		local r = rng:NextNumber(inner + 2, R - 7)
		local p = V(B.X + math.cos(a) * r, y + 1, B.Z + math.sin(a) * r)
		local kind = (k % 4 == 0) and "Bush" or ((k % 3 == 0) and "GiantPine" or "Oak")
		local inst = PropBuilder.Place(kind, p, rng:NextNumber(0, 6.28), kind == "GiantPine" and 0.5 or rng:NextNumber(0.55, 0.8), model, rng)
		if inst then
			CollectionService:RemoveTag(inst, "ResourceNode")
		end
	end
	for _ = 1, math.floor(R / 10) do
		local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(inner, R - 5)
		local inst = PropBuilder.Place("Flowers", V(B.X + math.cos(a) * r, y + 1, B.Z + math.sin(a) * r), rng:NextNumber(0, 6.28), 1.8, model, rng)
		if inst then
			CollectionService:RemoveTag(inst, "ResourceNode")
		end
	end
	-- บ้านหลังคาฟ้า + ศาลา
	local houses = ({ 6, 4, 2, 0 })[i]
	for k = 1, houses do
		local a = k / houses * math.pi * 2 + 0.4 + i
		local r = (inner + R) / 2
		local p = V(B.X + math.cos(a) * r, y + 1, B.Z + math.sin(a) * r)
		cottage(model, CFrame.lookAt(p, V(B.X, p.Y, B.Z)), rng)
	end
	if i <= 2 then
		local a = 2.4 + i
		local r = (inner + R) / 2
		pavilion(model, CF(B.X + math.cos(a) * r, y + 1, B.Z + math.sin(a) * r))
	end
	-- เสาหินอ่อนค้ำชั้นถัดไป + คานรอบ + แกนหินกลาง + เถาวัลย์ห้อยจากขอบชั้นบน
	if nxt then
		local Rn = R0 * nxt[2]
		local top = B.Y + nxt[1] - 14
		local cr = Rn * 0.86
		local cn = math.max(8, math.floor(Rn / 6))
		local pts = {}
		for k = 1, cn do
			local a = k / cn * math.pi * 2
			local p = V(B.X + math.cos(a) * cr, y + 0.6, B.Z + math.sin(a) * cr)
			column(model, p, top - p.Y, i == 1 and 4.4 or 3.6)
			table.insert(pts, V(p.X, top - 0.9, p.Z))
		end
		for k = 1, cn do
			local a, b = pts[k], pts[k % cn + 1]
			part(model, { Name = "Lintel", Size = V(3, 1.8, (b - a).Magnitude + 1.5), CFrame = CFrame.lookAt((a + b) / 2, b), Color = MARBLE, Material = M.Marble })
		end
		self:Fill("Cyl", CF(B.X, (y + top) / 2, B.Z), top - y, Rn * 0.34, M.Rock)
		for _ = 1, math.floor(Rn / 7) do
			local a = rng:NextNumber(0, math.pi * 2)
			local p = V(B.X + math.cos(a) * (Rn - 1), top - 1, B.Z + math.sin(a) * (Rn - 1))
			local h = rng:NextNumber(6, 14)
			part(model, { Name = "Vine", Size = V(1.4, h, 0.4), CFrame = CFrame.lookAt(p - V(0, h / 2, 0), V(B.X, p.Y - h / 2, B.Z)), Color = Color3.fromRGB(74, 130, 52), Material = M.LeafyGrass, CanCollide = false })
		end
	end
	return y, R
end

function SkyLighthouseService:BuildUnderside(B, rng, model)
	-- รากหินกรวยห้อยลง (เป็นชั้นๆ สลับหินชนวน) + ก้อนหินยื่น + คริสตัลห้อย
	for k = 1, 12 do
		local r = R0 * (1 - k / 13) ^ 1.25 + 4
		local y = B.Y - 8 - k * 9
		local jx, jz = rng:NextNumber(-3, 3), rng:NextNumber(-3, 3)
		self:Fill("Cyl", CF(B.X + jx, y, B.Z + jz), 10, r, ({ M.Sandstone, M.Rock, M.Limestone, M.Rock, M.Slate })[k % 5 + 1])
		for _ = 1, 5 do
			local a = rng:NextNumber(0, math.pi * 2)
			self:Fill("Ball", V(B.X + math.cos(a) * r * 0.9, y - 2, B.Z + math.sin(a) * r * 0.9), math.max(3, r * rng:NextNumber(0.18, 0.3)), nil, M.Rock)
		end
	end
	self:Fill("Ball", V(B.X, B.Y - 122, B.Z), 5, nil, M.Rock)
	for _ = 1, 12 do
		local a = rng:NextNumber(0, math.pi * 2)
		local t = rng:NextNumber(0.12, 0.7)
		local r = R0 * (1 - t) ^ 1.25 * 0.95
		local p = V(B.X + math.cos(a) * r, B.Y - 12 - t * 100, B.Z + math.sin(a) * r)
		local c = PropBuilder.Imported(rng:NextNumber() < 0.6 and "CrystalBlue" or "CrystalWhite", CF(p) * ANG(math.pi, rng:NextNumber(0, 6.28), 0), rng:NextNumber(8, 14), model, false)
		if c then
			local host = c:FindFirstChildWhichIsA("BasePart", true)
			if host then
				light(host, TEAL, 26, 1.3)
			end
		end
	end
	-- เกาะเล็กลอยรอบๆ (หินกรวย + หญ้า + ต้นไม้)
	for k = 1, 7 do
		local a = k / 7 * math.pi * 2 + rng:NextNumber(-0.25, 0.25)
		local r = R0 + rng:NextNumber(40, 75)
		local y = B.Y + rng:NextNumber(-50, 60)
		local s = rng:NextNumber(9, 16)
		local c = V(B.X + math.cos(a) * r, y, B.Z + math.sin(a) * r)
		self:Fill("Cyl", CF(c - V(0, 3, 0)), 6, s, M.Rock)
		self:Fill("Ball", c - V(0, s * 0.7, 0), s * 0.75, nil, M.Rock)
		self:Fill("Ball", c - V(0, s * 1.3, 0), s * 0.4, nil, M.Slate)
		self:Fill("Cyl", CF(c), 4, s - 1, M.Grass)
		local inst = PropBuilder.Place(k % 2 == 0 and "Oak" or "Bush", c + V(0, 2, 0), rng:NextNumber(0, 6.28), 0.5, model, rng)
		if inst then
			CollectionService:RemoveTag(inst, "ResourceNode")
		end
	end
	-- ปุยเมฆรอบฐานเกาะ
	for k = 1, 6 do
		local a = k / 6 * math.pi * 2
		local cl = part(model, { Name = "CloudBank", Size = V(60, 14, 60), CFrame = CF(B + V(math.cos(a) * (R0 + 10), -30, math.sin(a) * (R0 + 10))), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Shape = Enum.ParticleEmitterShape.Box
		e.Rate, e.Lifetime, e.Speed = 2, NumberRange.new(10, 14), NumberRange.new(0.5, 1.5)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 18), NumberSequenceKeypoint.new(1, 30) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.55), NumberSequenceKeypoint.new(1, 1) })
		e.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255))
		e.LightInfluence = 0.6
		e.Parent = cl
	end
end

-- น้ำตกเป็นทอดๆ: ลำน้ำบนลานไหลไปตกขอบ (น้ำ Terrain จริง) · ชั้นบนตกลงชั้นล่าง · ชั้นล่างสุดตกลงฟ้า + ละอองน้ำ
function SkyLighthouseService:BuildWater(B, model, i)
	local f = FLOORS[i]
	local R = R0 * f[2]
	local y = B.Y + f[1]
	local angles = ({ { 0.6, 2.7, 4.6 }, { 1.6, 3.7 }, { 5.4 } })[i] or {}
	for _, a in ipairs(angles) do
		local dir = V(math.cos(a), 0, math.sin(a))
		local yaw = CFrame.lookAt(Vector3.zero, dir)
		local prev = FLOORS[i - 1]
		local fall = prev and (f[1] - prev[1] - 2) or 125
		self:Fill("Block", CF(V(B.X, y, B.Z) + dir * (R * 0.75)) * yaw * CF(0, -0.8, 0), V(8, 2, R * 0.5), nil, M.Water)
		self:Fill("Block", CF(V(B.X, y, B.Z) + dir * (R + 3)) * yaw * CF(0, -fall / 2, 0), V(9, fall, 4), nil, M.Water)
		local mist = part(model, { Name = "FallMist", Size = V(12, 2, 12), CFrame = CF(V(B.X, y - fall, B.Z) + dir * (R + 3)), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Rate, e.Lifetime, e.Speed = 6, NumberRange.new(2, 4), NumberRange.new(1, 3)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 5), NumberSequenceKeypoint.new(1, 12) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
		e.Color = ColorSequence.new(Color3.fromRGB(235, 248, 255))
		e.Parent = mist
	end
end


-- ยอดเกาะ: หอปราสาทหลัก (Keep) หินอ่อน 8 เหลี่ยม + ยอดแหลมหลังคาฟ้าสูง + ป้อมเล็ก 4 มุม + ธง (ไม่มีของกลมลอย)
function SkyLighthouseService:BuildSummit(B, model)
	local f = FLOORS[#FLOORS]
	local c = V(B.X, B.Y + f[1] + 0.6, B.Z)
	local GREY = Color3.fromRGB(214, 208, 198)
	-- ฐานยกพื้น 2 ขั้น
	part(model, { Name = "KeepStep", Size = V(34, 1.4, 34), CFrame = CF(c + V(0, 0.7, 0)) * ANG(0, math.pi / 8, 0), Color = GREY, Material = M.Marble })
	part(model, { Name = "KeepBase", Size = V(28, 1.4, 28), CFrame = CF(c + V(0, 2.1, 0)) * ANG(0, math.pi / 8, 0), Color = MARBLE, Material = M.Marble })
	local y0 = c.Y + 2.8
	-- ตัวหอ 8 เหลี่ยม (กำแพง 8 แผ่น) สูง 30
	local KR, KH = 8, 30
	for k = 0, 7 do
		local a = k / 8 * math.pi * 2
		local cf = CF(c.X + math.cos(a) * KR, y0 + KH / 2, c.Z + math.sin(a) * KR) * ANG(0, -a, 0)
		part(model, { Name = "KeepWall", Size = V(1.6, KH, 2 * KR * math.tan(math.pi / 8) + 0.2), CFrame = cf, Color = MARBLE, Material = M.Marble })
		-- หน้าต่างโค้งเรืองแสง 2 แถว
		for _, wy in ipairs({ KH * 0.45, KH * 0.78 }) do
			part(model, { Name = "KeepWindow", Size = V(0.4, 3.2, 1.6), CFrame = CF(c.X + math.cos(a) * (KR + 0.85), y0 + wy, c.Z + math.sin(a) * (KR + 0.85)) * ANG(0, -a, 0), Color = Color3.fromRGB(255, 220, 150), Material = M.Neon })
		end
		-- เสาค้ำมุม
		local ca = a + math.pi / 8
		part(model, { Name = "KeepButtress", Size = V(1.8, KH + 1, 1.8), CFrame = CF(c.X + math.cos(ca) * (KR + 0.5), y0 + KH / 2, c.Z + math.sin(ca) * (KR + 0.5)), Color = GREY, Material = M.Marble })
	end
	part(model, { Name = "KeepCore", Size = V(KR * 1.7, KH, KR * 1.7), CFrame = CF(c + V(0, 2.8 + KH / 2, 0)), Color = MARBLE, Material = M.Marble })
	part(model, { Name = "KeepBand", Size = V(KR * 2 + 2.4, 0.8, KR * 2 + 2.4), CFrame = CF(c + V(0, 2.8 + KH * 0.62, 0)) * ANG(0, math.pi / 8, 0), Color = TEAL, Material = M.Neon })
	-- ประตูใหญ่
	part(model, { Name = "KeepDoor", Size = V(5, 8, 1), CFrame = CF(c.X + KR + 0.6, y0 + 4, c.Z) * ANG(0, -math.pi / 2, 0), Color = Color3.fromRGB(110, 76, 48), Material = M.Wood })
	-- ระเบียงใบเสมารอบยอดหอ
	local ty = y0 + KH
	part(model, { Name = "KeepParapet", Size = V(KR * 2 + 3, 1.2, KR * 2 + 3), CFrame = CF(c.X, ty + 0.6, c.Z) * ANG(0, math.pi / 8, 0), Color = GREY, Material = M.Marble })
	for k = 0, 15 do
		local a = k / 16 * math.pi * 2
		part(model, { Name = "KeepMerlon", Size = V(1.4, 1.8, 2), CFrame = CF(c.X + math.cos(a) * (KR + 1.2), ty + 2.1, c.Z + math.sin(a) * (KR + 1.2)) * ANG(0, -a, 0), Color = MARBLE, Material = M.Marble })
	end
	-- หอยอดแหลมกลาง (เรียวสูง) + หลังคากรวยฟ้ายาว + ธง
	part(model, { Name = "SpireTower", Shape = Enum.PartType.Cylinder, Size = V(14, 9, 9), CFrame = CF(c.X, ty + 7, c.Z) * ANG(0, 0, math.pi / 2), Color = MARBLE, Material = M.Marble })
	part(model, { Name = "SpireBand", Shape = Enum.PartType.Cylinder, Size = V(0.7, 9.4, 9.4), CFrame = CF(c.X, ty + 11, c.Z) * ANG(0, 0, math.pi / 2), Color = TEAL, Material = M.Neon })
	part(model, { Name = "SpireRim", Shape = Enum.PartType.Cylinder, Size = V(1, 11, 11), CFrame = CF(c.X, ty + 14.5, c.Z) * ANG(0, 0, math.pi / 2), Color = GREY, Material = M.Marble })
	cone(model, V(c.X, ty + 15, c.Z), 6.2, 26, ROOF)
	local top = V(c.X, ty + 15 + 26 + 1.2, c.Z)
	part(model, { Name = "FlagPole", Size = V(0.4, 7, 0.4), CFrame = CF(top + V(0, 3.5, 0)), Color = Color3.fromRGB(80, 70, 60), Material = M.Wood })
	part(model, { Name = "Flag", Size = V(0.15, 2.4, 4.4), CFrame = CF(top + V(0, 5.6, 2.3)), Color = TEAL, Material = M.Fabric, CanCollide = false })
	-- ป้อมเล็ก 4 มุมบนฐาน (หลังคากรวยฟ้า)
	for k = 0, 3 do
		local a = k / 4 * math.pi * 2 + math.pi / 4
		local p = V(c.X + math.cos(a) * 13, y0, c.Z + math.sin(a) * 13)
		part(model, { Name = "Turret", Shape = Enum.PartType.Cylinder, Size = V(18, 5, 5), CFrame = CF(p + V(0, 9, 0)) * ANG(0, 0, math.pi / 2), Color = MARBLE, Material = M.Marble })
		part(model, { Name = "TurretRim", Shape = Enum.PartType.Cylinder, Size = V(1, 6.4, 6.4), CFrame = CF(p + V(0, 18.5, 0)) * ANG(0, 0, math.pi / 2), Color = GREY, Material = M.Marble })
		part(model, { Name = "TurretWindow", Size = V(0.4, 2, 1.2), CFrame = CF(p + V(math.cos(a) * 2.6, 13, math.sin(a) * 2.6)) * ANG(0, -a, 0), Color = Color3.fromRGB(255, 220, 150), Material = M.Neon })
		cone(model, p + V(0, 19, 0), 3.8, 12, ROOF)
	end
	-- แสงอุ่นรอบหอ + แสงฟ้าที่ยอด (เห็นจากไกลตอนกลางคืน)
	local glow = part(model, { Name = "KeepLight", Size = V(1, 1, 1), CFrame = CF(c + V(0, KH * 0.6, 0)), Transparency = 1, CanCollide = false })
	light(glow, Color3.fromRGB(255, 210, 150), 40, 1.4)
	local tip = part(model, { Name = "SpireLight", Size = V(1, 1, 1), CFrame = CF(top), Transparency = 1, CanCollide = false })
	light(tip, TEAL, 60, 1.6)
	return V(c.X, ty + 10, c.Z)
end

-- เสาแสงจากประตูบนพื้นขึ้นไปหาก้นเกาะ
function SkyLighthouseService:BuildPillar(bottom)
	local p0 = part(self.root, { Name = "SkyPillarBase", Size = V(1, 1, 1), CFrame = CF(self.gateTop), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	local b0, b1 = Instance.new("Attachment"), Instance.new("Attachment")
	b0.Parent, b1.Parent = p0, p0
	b1.WorldPosition = bottom
	local pillar = Instance.new("Beam")
	pillar.Attachment0, pillar.Attachment1 = b0, b1
	pillar.Width0, pillar.Width1 = 10, 26
	pillar.FaceCamera = true
	pillar.LightEmission, pillar.LightInfluence = 1, 0
	pillar.Color = ColorSequence.new(TEAL, Color3.fromRGB(220, 255, 255))
	pillar.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.5, 0.6), NumberSequenceKeypoint.new(1, 0.85) })
	pillar.TextureSpeed, pillar.TextureLength = 0.6, 40
	pillar.Texture = "rbxassetid://16664715772"
	pillar.Parent = p0
	local rise = Instance.new("ParticleEmitter")
	rise.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	rise.Rate, rise.Lifetime, rise.Speed = 10, NumberRange.new(4, 6), NumberRange.new(14, 22)
	rise.EmissionDirection = Enum.NormalId.Top
	rise.SpreadAngle = Vector2.new(8, 8)
	rise.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0.2) })
	rise.Color, rise.LightEmission = ColorSequence.new(TEAL), 1
	rise.Parent = p0
end

SkyLighthouseService.Land = 5.4 -- ฉากเปิด: วินาทีที่เกาะกระแทกลงจุด (สร้าง Terrain จริงตอนนี้ ใต้แสงวาบ)
function SkyLighthouseService:BuildIsland(spot)
	local B = V(spot.X, spot.Y + ISLAND_Y, spot.Z)
	self.islandBase = B
	local model = Instance.new("Model")
	model.Name = "SkyCitadel"
	CollectionService:AddTag(model, "SkyCitadel")
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- เสา/บ้าน/วิหาร ส่งถึงทุกคนทันที (ฉากเปิดดูจากแคมป์ที่อยู่ไกล)
	self.island = model
	local rng = Random.new(math.floor(spot.X * 7 + spot.Z * 3))
	self:BuildUnderside(B, rng, model)
	for i = 1, #FLOORS do
		self:BuildFloor(i, B, rng, model)
	end
	for i = 1, #FLOORS do
		self:BuildWater(B, model, i)
	end
	local stairTop = {}
	for i = 1, #FLOORS - 1 do
		stairTop[i] = self:BuildStairs(i, B, model, 0.9 + i * 1.7)
	end
	self:BuildWalls(1, B, model, { 0.6, 2.7, 4.6 })
	self:BuildWalls(2, B, model, { 1.6, 3.7, stairTop[1] or 0 })
	self:BuildWalls(3, B, model, { 5.4, stairTop[2] or 0 })
	-- วงเวทย์เรืองแสงใต้ปลายรากเกาะ (เห็นจากพื้น) + แสงส่องลง
	local rc = B - V(0, 128, 0)
	for _, ring in ipairs({ { 34, 36 }, { 24, 28 } }) do
		local rr, n = ring[1], ring[2]
		for k = 1, n do
			local a = k / n * math.pi * 2
			part(model, { Name = "RuneRing", Size = V(1.6, 0.6, 2 * rr * math.sin(math.pi / n) + 0.5), CFrame = CF(rc + V(math.cos(a) * rr, 0, math.sin(a) * rr)) * ANG(0, -a, 0), Color = TEAL, Material = M.Neon, CanCollide = false, CastShadow = false })
		end
	end
	for k = 1, 6 do
		local a = k / 6 * math.pi * 2
		part(model, { Name = "RuneSpoke", Size = V(10, 0.5, 1.2), CFrame = CF(rc + V(math.cos(a) * 29, 0, math.sin(a) * 29)) * ANG(0, -a, 0), Color = Color3.fromRGB(210, 250, 255), Material = M.Neon, CanCollide = false, CastShadow = false })
	end
	local rl = part(model, { Name = "RuneLight", Size = V(1, 1, 1), CFrame = CF(rc), Transparency = 1, CanCollide = false })
	light(rl, TEAL, 60, 2)
	self.summit = self:BuildSummit(B, model)
	self:BuildPillar(B - V(0, 120, 0))
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CanTouch, d.CanQuery = false, false
		end
	end
	model.Parent = self.root
	return B
end

---------------------------------------------------------------- ดันเจี้ยนชั้น 1 (ถ้ำคริสตัล)
function SkyLighthouseService:BuildDungeon(spot)
	local terrain = Workspace.Terrain
	local fx, fz = math.floor(spot.X / 4 + 0.5) * 4, math.floor(spot.Z / 4 + 0.5) * 4
	local F = CF(fx, DUNGEON_Y, fz)
	self.frame = F
	local m = Instance.new("Model")
	m.Name = "SkyDungeon1"
	self.dungeon = m
	-- ก้อนหินใหญ่ทั้งก้อน แล้วคว้านห้อง/ทางเดินออก (พื้นราบ เพดานโดม)
	self.region = { F * CF(0, 30, 0), V(200, 120, 400) }
	terrain:FillBlock(self.region[1], self.region[2], Enum.Material.Rock)
	local rng = Random.new(fx * 3 + fz)
	local function carveRoom(r)
		local c = F * CF(r.C)
		terrain:FillBlock(c * CF(0, r.H / 2, 0), V(r.W, r.H, r.L), Enum.Material.Air)
		terrain:FillBall((c * CF(0, r.H * 0.55, 0)).Position, math.min(r.W, r.L) * 0.5, Enum.Material.Air)
		terrain:FillBlock(c * CF(0, -1, 0), V(r.W + 6, 2, r.L + 6), Enum.Material.Slate) -- พื้นหินชนวน
		-- หินงอกริมผนัง + หินย้อยเพดาน
		for _ = 1, 8 do
			local px = (rng:NextNumber() < 0.5 and -1 or 1) * rng:NextNumber(r.W * 0.32, r.W * 0.46)
			local pz = rng:NextNumber(-r.L * 0.45, r.L * 0.45)
			terrain:FillBall((c * CF(px, 1, pz)).Position, rng:NextNumber(3, 6), Enum.Material.Basalt)
		end
	end
	for _, r in ipairs(ROOMS) do
		carveRoom(r)
	end
	for _, c in ipairs(CORRIDORS) do
		local a, b = F * CF(c[1]), F * CF(c[2])
		local mid = (a.Position + b.Position) / 2
		local len = (b.Position - a.Position).Magnitude + 12
		local cf = CFrame.lookAt(mid, b.Position)
		terrain:FillBlock(cf * CF(0, 8, 0), V(16, 16, len), Enum.Material.Air)
		terrain:FillBlock(cf * CF(0, -1, 0), V(18, 2, len), Enum.Material.Slate)
		-- คบไฟคริสตัลตามทางเดิน
		for k = -1, 1, 2 do
			local lp = (cf * CF(k * 7.2, 6, 0)).Position
			local cr = part(m, { Name = "WallGem", Size = V(1.2, 2.6, 1.2), CFrame = CF(lp) * ANG(0, 0, k * 0.4), Color = TEAL, Material = Enum.Material.Neon, CanCollide = false, CanQuery = false })
			light(cr, TEAL, 22, 1.4)
		end
	end
	-- ของตกแต่ง + แสง: คริสตัลนีออนเกาะผนังทุกห้อง
	for _, r in ipairs(ROOMS) do
		local c = F * CF(r.C)
		for k = 1, 6 do
			local side = (k % 2 == 0) and 1 or -1
			local pz = (k / 6 - 0.55) * r.L * 0.8
			local p = (c * CF(side * (r.W / 2 - 2.5), rng:NextNumber(4, r.H * 0.6), pz)).Position
			local col = (k % 3 == 0) and Color3.fromRGB(170, 120, 255) or TEAL
			local cr = part(m, { Name = "WallGem", Size = V(1.6, 4.5, 1.6), CFrame = CF(p) * ANG(rng:NextNumber(-0.5, 0.5), 0, side * 0.5), Color = col, Material = Enum.Material.Neon, CanCollide = false, CanQuery = false })
			light(cr, col, 34, 1.3)
		end
	end
	-- ความสวย: เส้นแร่คริสตัลน้ำแข็งตามผนัง/เพดาน · ทางเดินปูหิน · มอส · เห็ดเรืองแสง · คริสตัลก้อนใหญ่ · ลำแสงจากเพดาน · ละอองแสง
	local BIG = { "CrystalBlue", "CrystalWhite", "CrystalBlue", "CrystalRed" }
	for ri, r in ipairs(ROOMS) do
		local c = F * CF(r.C)
		local domeY, domeR = r.H * 0.55, math.min(r.W, r.L) * 0.5
		for k = 1, 18 do
			local side = (k % 2 == 0) and 1 or -1
			terrain:FillBall((c * CF(side * (r.W / 2 + 0.5), rng:NextNumber(2, r.H * 0.85), rng:NextNumber(-r.L * 0.45, r.L * 0.45))).Position, rng:NextNumber(2.5, 4.5), Enum.Material.Glacier)
		end
		for _ = 1, 7 do
			local x, z = rng:NextNumber(-domeR * 0.6, domeR * 0.6), rng:NextNumber(-domeR * 0.6, domeR * 0.6)
			local y = domeY + math.sqrt(math.max(0, domeR * domeR - x * x - z * z))
			terrain:FillBall((c * CF(x, y, z)).Position, rng:NextNumber(3, 5.5), Enum.Material.Glacier)
		end
		if r.Name ~= "Boss" then
			terrain:FillBlock(c * CF(0, -0.5, 0), V(r.Name == "Hall" and r.W - 8 or 9, 1, r.L), Enum.Material.Pavement)
		end
		for _ = 1, 6 do
			local side = rng:NextNumber() < 0.5 and -1 or 1
			terrain:FillCylinder(c * CF(side * rng:NextNumber(r.W * 0.3, r.W * 0.44), -0.4, rng:NextNumber(-r.L * 0.4, r.L * 0.4)), 1, rng:NextNumber(4, 8), Enum.Material.LeafyGrass)
		end
		-- คริสตัลก้อนใหญ่ประดับมุมห้อง (ไม่ใช่ของขุด) + แสง
		for k = 1, 4 do
			local sx, sz = (k <= 2) and -1 or 1, (k % 2 == 0) and -1 or 1
			local p = (c * CF(sx * (r.W / 2 - 5), 0, sz * (r.L / 2 - 6))).Position
			local cm = PropBuilder.Imported(BIG[(k + ri) % #BIG + 1], CF(p) * ANG(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(9, 15), m, true)
			if cm then
				local host = cm:FindFirstChildWhichIsA("BasePart", true)
				if host then
					light(host, host.Color:Lerp(TEAL, 0.4), 30, 1.6)
				end
			end
		end
		-- เห็ดเรืองแสงเป็นกลุ่มริมผนัง
		for k = 1, 7 do
			local side = (k % 2 == 0) and 1 or -1
			local inst = PropBuilder.Place("GlowShroom", (c * CF(side * rng:NextNumber(r.W * 0.36, r.W * 0.46), 0.2, rng:NextNumber(-r.L * 0.42, r.L * 0.42))).Position, rng:NextNumber(0, 6.28), rng:NextNumber(0.8, 1.4), m, rng)
			if inst then
				CollectionService:RemoveTag(inst, "ResourceNode")
			end
		end
		-- ลำแสงส่องลงจากเพดาน (god rays)
		for k = 1, 2 do
			local x, z = (k == 1 and -1 or 1) * r.W * 0.18, (k == 1 and 1 or -1) * r.L * 0.15
			local ray = part(m, { Name = "LightShaft", Size = V(1, 1, 1), CFrame = c * CF(x, domeY + domeR * 0.8, z), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
			local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
			a0.Parent, a1.Parent = ray, ray
			a1.WorldPosition = (c * CF(x * 1.2, 0, z * 1.2)).Position
			local b = Instance.new("Beam")
			b.Attachment0, b.Attachment1 = a0, a1
			b.Width0, b.Width1 = 6, 16
			b.FaceCamera = true
			b.LightEmission, b.LightInfluence = 1, 0
			b.Color = ColorSequence.new(Color3.fromRGB(210, 250, 255), TEAL)
			b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.75), NumberSequenceKeypoint.new(0.7, 0.85), NumberSequenceKeypoint.new(1, 1) })
			b.Parent = ray
		end
		-- ละอองแสงลอยทั้งห้อง
		local dust = part(m, { Name = "Motes", Size = V(r.W * 0.8, r.H * 0.6, r.L * 0.8), CFrame = c * CF(0, r.H * 0.4, 0), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Shape = Enum.ParticleEmitterShape.Box
		e.Rate, e.Lifetime, e.Speed = 14, NumberRange.new(4, 7), NumberRange.new(0.2, 0.8)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.35), NumberSequenceKeypoint.new(1, 0) })
		e.Color, e.LightEmission = ColorSequence.new(Color3.fromRGB(180, 250, 255)), 1
		e.Parent = dust
		if r.Name == "Cave1" then -- บ่อน้ำใสในถ้ำแรก
			terrain:FillBlock(c * CF(-r.W * 0.26, -1.5, -r.L * 0.2), V(24, 3, 20), Enum.Material.Water)
		end
	end
	for _, cdef in ipairs(CORRIDORS) do
		local a, b = F * CF(cdef[1]), F * CF(cdef[2])
		local len = (b.Position - a.Position).Magnitude + 12
		terrain:FillBlock(CFrame.lookAt((a.Position + b.Position) / 2, b.Position) * CF(0, -0.5, 0), V(8, 1, len), Enum.Material.Pavement)
	end
	-- โถงทางเข้า: เสาหินอ่อนเรียงสองข้าง + กระถางไฟข้างประตูกลับ
	local hallCF = F * CF(ROOMS[1].C)
	for _, z in ipairs({ -16, -4, 8 }) do
		for side = -1, 1, 2 do
			column(m, (hallCF * CF(side * 19, 0, z)).Position, ROOMS[1].H - 8, 3.2)
		end
	end
	for side = -1, 1, 2 do
		local br = PropBuilder.Imported("BrazierLP", hallCF * CF(side * 9, 0, 16), 5, m, true)
		local host = br and br:FindFirstChildWhichIsA("BasePart", true)
		if host then
			light(host, Color3.fromRGB(255, 170, 90), 24, 1.6)
		end
	end
	-- โถงผู้พิทักษ์: ลานหินกลม + วงเสาหินอ่อนหัวเสาเรืองแสง + กระถางไฟ 4 มุม
	local bossCF = F * CF(ROOMS[4].C)
	PropBuilder.Imported("PlazaCircleLP", bossCF * CF(0, 0.05, 0), 54, m, true)
	for k = 1, 10 do
		local a = k / 10 * math.pi * 2
		local p = (bossCF * CF(math.cos(a) * 40, 0, math.sin(a) * 34)).Position
		column(m, p, 22, 3.6)
		local cap = part(m, { Name = "ColumnGlow", Size = V(2.4, 2.4, 2.4), CFrame = CF(p + V(0, 23.4, 0)) * ANG(0.6, a, 0.6), Color = TEAL, Material = Enum.Material.Neon, CanCollide = false, CanQuery = false })
		light(cap, TEAL, 26, 1.2)
	end
	for k = 0, 3 do
		local a = math.rad(45 + k * 90)
		local br = PropBuilder.Imported("BrazierLP", bossCF * CF(math.cos(a) * 24, 0, math.sin(a) * 24), 5.5, m, true)
		local host = br and br:FindFirstChildWhichIsA("BasePart", true)
		if host then
			light(host, Color3.fromRGB(255, 170, 90), 26, 1.6)
		end
	end
	-- คริสตัลขุดได้ (ResourceNode) -> ได้เพชร
	local nodes = Instance.new("Model")
	nodes.Name = "Crystals"
	nodes.Parent = m
	for _, r in ipairs(ROOMS) do
		for i = 1, r.Crystals or 0 do
			local a = i / (r.Crystals) * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
			local p = (F * CF(r.C) * CF(math.cos(a) * r.W * 0.3, 0, math.sin(a) * r.L * 0.3)).Position
			local inst = PropBuilder.Place("TerraCrystal", p, rng:NextNumber(0, 6.28), rng:NextNumber(1.0, 1.3), nodes, rng)
			if inst then
				inst:SetAttribute("Gems", 2)
				inst:SetAttribute("Regrow", CRYSTAL_REGROW)
			end
		end
	end
	-- ป้ายชั้น
	local hall = F * CF(ROOMS[1].C)
	local sign = part(m, { Name = "FloorSign", Size = V(16, 6, 1), CFrame = hall * CF(0, 14, -24), Transparency = 1, CanCollide = false, CanQuery = false })
	local bb = Instance.new("SurfaceGui")
	bb.Face = Enum.NormalId.Back
	bb.PixelsPerStud = 40
	bb.LightInfluence = 0
	bb.Parent = sign
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = Color3.fromRGB(200, 255, 255)
	t.TextStrokeTransparency = 0.4
	t.Text = "SKY CITADEL · FLOOR 1"
	t.Parent = bb
	-- ประตูกลับ (หลังโถงทางเข้า หันเข้าโถง)
	local backPos = (hall * CF(0, 0, 21)).Position
	local _, backVeil = PropBuilder.BuildPortal(CFrame.lookAt(backPos, hall.Position), "Earth", m, {
		Name = "SkyDungeonBack", Floor = DUNGEON_Y, Label = "Sky Citadel", Action = "Go Back Outside", Model = "GateMystic", Width = 22, Color = TEAL, NoTag = true,
	})
	self.entry = (hall * CF(0, 4, 8)).Position
	self.entryLook = (hall * CF(0, 4, -20)).Position
	-- หีบสมบัติในโถงผู้พิทักษ์ (ล็อกจนกว่าบอสตาย)
	local boss = F * CF(ROOMS[4].C)
	local chestCF = boss * CF(0, 0, -ROOMS[4].L * 0.36) * ANG(0, math.pi, 0)
	local chest = PropBuilder.Imported("TribeBoxBoss", chestCF, 10, m, true) or part(m, { Name = "Chest", Size = V(7, 5, 5), CFrame = chestCF * CF(0, 2.5, 0), Color = Color3.fromRGB(120, 80, 40), Material = Enum.Material.WoodPlanks })
	local cpart = chest:IsA("BasePart") and chest or chest.PrimaryPart or chest:FindFirstChildWhichIsA("BasePart", true)
	local ca = Instance.new("Attachment")
	ca.Parent = cpart
	ca.WorldPosition = chestCF.Position + V(0, 4, 0)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Open"
	prompt.ObjectText = "Guardian's Treasure"
	prompt.HoldDuration = 0.6
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false
	prompt.Parent = ca
	prompt.Triggered:Connect(function(p)
		self:OpenTreasure(p)
	end)
	local glow = part(m, { Name = "ChestGlow", Size = V(1, 1, 1), CFrame = chestCF * CF(0, 3, 0), Transparency = 1, CanCollide = false, CanQuery = false })
	self.chestLight = light(glow, Color3.fromRGB(255, 210, 120), 26, 0)
	self.chestPrompt, self.chestPos = prompt, chestCF.Position
	self.opened = {}
	m.Parent = Workspace:FindFirstChild("World") or Workspace -- คริสตัลต้องอยู่ใต้ World (ResourceService.FindNode)
	return backVeil
end

function SkyLighthouseService:OpenTreasure(p)
	if not self.bossDead or self.opened[p.UserId] or not p:GetAttribute("InRun") then
		return
	end
	self.opened[p.UserId] = true
	local ctx = self.ctx
	ctx.Services.LootService:GiveTierLoot(3, self.chestPos + V(0, 3, 0))
	ctx.Services.DataService:AddDiamonds(p, math.random(5, 9), "Sky Citadel Treasure")
	ctx.Remotes.Get("Cinematic"):FireClient(p, "Flash", { Color = Color3.fromRGB(255, 230, 160), Time = 0.5 })
	ctx.Notify(p, "🏰 Guardian's Treasure claimed! It refills when the Guardian returns", "Good")
end

-- มอน/บอสในดันเจี้ยน: เกิดเมื่อมีคนอยู่ใกล้ห้อง · ตายหมด -> นับถอยหลังเกิดใหม่ (ไว้ฟาร์ม)
function SkyLighthouseService:PlayersNear(pos, radius)
	local n = 0
	for _, p in ipairs(Players:GetPlayers()) do
		local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if r and (r.Position - pos).Magnitude < radius then
			n += 1
		end
	end
	return n
end

function SkyLighthouseService:Tick()
	if not self.frame then
		return
	end
	local animals = self.ctx.Services.AnimalService
	local night = self.ctx.State:GetAttribute("Night") or 1
	local scale = 1 + math.min(night, require(ReplicatedStorage.Shared.Config).TotalNights) * 0.03
	local now = os.clock()
	for i, r in ipairs(ROOMS) do
		local mobs = r.Mobs
		if r.Name == "Boss" then
			mobs = { "StoneBear" }
		end
		if mobs then
			local st = self.rooms[i] or { Members = {} }
			self.rooms[i] = st
			local c = (self.frame * CF(r.C)).Position
			local alive = 0
			for _, a in ipairs(st.Members) do
				if not a.Dead and a.Model and a.Model.Parent then
					alive += 1
				end
			end
			if #st.Members > 0 and alive == 0 then
				st.Members = {}
				st.ClearedAt = now
				if r.Name == "Boss" then
					self.bossDead = true
					self.chestPrompt.Enabled = true
					self.chestLight.Brightness = 2.5
					self.ctx.Broadcast("🏰 The Crystal Guardian fell — its treasure is open!", "Good")
				end
			end
			local wait = r.Name == "Boss" and BOSS_RESPAWN or ROOM_RESPAWN
			if #st.Members == 0 and (not st.ClearedAt or now - st.ClearedAt > wait) and self:PlayersNear(c, math.max(r.W, r.L) * 0.5 + 40) > 0 then
				st.ClearedAt = nil
				for k, id in ipairs(mobs) do
					local ang = k / #mobs * math.pi * 2
					-- วางบนพื้นถ้ำตรงๆ (NoSnap): ยิงหาพื้นจากด้านบนจะชนหลังคาถ้ำ -> มอนไปเกิดบนหลังคาข้างนอก
					local pos = V(c.X + math.cos(ang) * r.W * 0.18, DUNGEON_Y + 0.3, c.Z + math.sin(ang) * r.L * 0.18)
					local isBoss = r.Name == "Boss"
					local a = animals:Spawn(id, pos, {
						Kind = "Village", Home = V(c.X, DUNGEON_Y + 1, c.Z), Leash = math.max(r.W, r.L) * 0.5, NoSnap = true,
						HealthMult = scale * (isBoss and 9 or 1.3), DamageMult = scale * (isBoss and 1.8 or 1.1), SizeMult = isBoss and 2.2 or nil,
					})
					if a then
						table.insert(st.Members, a)
						if isBoss then
							a.Model:SetAttribute("DisplayName", "Crystal Guardian")
							a.Model:SetAttribute("IsBoss", true)
						end
					end
				end
				if r.Name == "Boss" and #st.Members > 0 then
					self.bossDead = false
					self.opened = {}
					self.chestPrompt.Enabled = false
					self.chestLight.Brightness = 0
				end
			end
		end
	end
end

---------------------------------------------------------------- เกิด / ลบ
function SkyLighthouseService:Spawn(cinematic)
	if self.spawned then
		return
	end
	self.spawned = true
	local ctx = self.ctx
	local spot = self:FindSpot()
	local camp = ctx.CampPosition or Vector3.zero
	local face = CFrame.lookAt(spot, V(camp.X, spot.Y, camp.Z))
	local root = Instance.new("Model")
	root.Name = "SkyLighthouse"
	self.root = root
	local _, veil, gateBase = PropBuilder.BuildPortal(face, "Earth", root, {
		Name = "SkyGate", Label = "Sky Citadel · Floor 1", Action = "Enter Dungeon", Model = "GateMystic", Width = 30, Color = TEAL, NoTag = true,
	})
	-- ลานหน้าประตู: ล้างต้นไม้/หิน (ResourceNode) รัศมี 42 ไม่ให้บังประตูและกล้องฉากเปิด
	for _, node in ipairs(CollectionService:GetTagged("ResourceNode")) do
		if node:IsA("Model") and node:IsDescendantOf(Workspace) and not node:IsDescendantOf(root) then
			local np = node:GetPivot().Position
			if (V(np.X, 0, np.Z) - V(spot.X, 0, spot.Z)).Magnitude < 42 then
				node:Destroy()
			end
		end
	end
	local front = (face * CF(0, 0, -14)).Position
	self.gateFront = V(front.X, PropBuilder.TerrainY(front, 0), front.Z)
	self.gateTop = gateBase.Position + V(0, 22, 0)
	self.spot = spot
	self.fills = self.fills or {}
	local backVeil = self:BuildDungeon(spot)
	root.Parent = Workspace
	self:HookGate(veil, gateBase.Position.Y + 1.5, function(p)
		if p:GetAttribute("InRun") and not ctx.Services.SurvivalService:IsIncapacitated(p) then
			ctx.Services.PortalService:Teleport(p, self.entry, self.entryLook, TEAL, false)
		end
	end)
	self:HookGate(backVeil, DUNGEON_Y + 1, function(p)
		ctx.Services.PortalService:Teleport(p, self.gateFront + V(0, 3, 0), spot, TEAL, true)
	end)
	ctx.State:SetAttribute("Event_Lighthouse", spot)
	local B = V(spot.X, spot.Y + ISLAND_Y, spot.Z)
	if cinematic then
		-- ReplicationFocus = กลางเกาะ ระหว่างฉาก -> Terrain รอบเกาะส่งมาแบบละเอียด (ไกลๆ ได้แบบหยาบ ช่องระหว่างชั้นถูกถมตัน)
		local focus = part(root, { Name = "SkyFocus", Size = V(1, 1, 1), CFrame = CF(B + V(0, 40, 0)), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
		for _, p in ipairs(Players:GetPlayers()) do
			if p:GetAttribute("InRun") then
				p.ReplicationFocus = focus
				task.delay(18, function()
					if p.Parent and p.ReplicationFocus == focus then
						p.ReplicationFocus = nil
					end
				end)
				task.spawn(function()
					pcall(function()
						p:RequestStreamAroundAsync(B, 4)
					end)
				end)
			end
		end
		task.wait(1.2)
		-- ฉากเปิดแบบอนิเมะ: ฟ้าแยก วงเวทย์ -> เกาะพุ่งลงมาจากฟ้า (ร่างจำลองในเครื่องผู้เล่น) -> กระแทกจุด แสงวาบ = เกาะจริงโผล่
		ctx.FireRun("Cinematic", "SkyLighthouse", {
			Center = B + V(0, 40, 0), Base = B, Height = 300, Ground = gateBase.Position, Normal = face.LookVector,
			Land = self.Land, Floors = FLOORS, R0 = R0,
		})
		task.wait(self.Land)
		self:BuildIsland(spot)
	else
		self:BuildIsland(spot)
	end
	ctx.Broadcast("🏰 The Sky Citadel descended over the Earth wilds — a dungeon gate opened beneath it!", "Good")
end

function SkyLighthouseService:Reset()
	local ctx = self.ctx
	for _, st in pairs(self.rooms) do
		for _, a in ipairs(st.Members or {}) do
			if not a.Dead and a.Model and a.Model.Parent then
				ctx.Services.AnimalService:Remove(a)
			end
		end
	end
	self.rooms = {}
	if self.root then
		self.root:Destroy()
		self.root = nil
	end
	if self.dungeon then
		self.dungeon:Destroy()
		self.dungeon = nil
	end
	if self.region then
		pcall(function()
			Workspace.Terrain:FillBlock(self.region[1], self.region[2] + V(8, 8, 8), Enum.Material.Air)
		end)
		self.region = nil
	end
	-- เกาะ: เติม Air ทับทุกจุดที่เคยเติม (ย้อนลำดับ) ไม่กินพื้นดินรอบๆ
	local t = Workspace.Terrain
	for i = #(self.fills or {}), 1, -1 do
		local f = self.fills[i]
		pcall(function()
			if f[1] == "Ball" then
				t:FillBall(f[2], f[3] + 1, Enum.Material.Air)
			elseif f[1] == "Cyl" then
				t:FillCylinder(f[2], f[3] + 1, f[4] + 1, Enum.Material.Air)
			else
				t:FillBlock(f[2], f[3] + V(1, 1, 1), Enum.Material.Air)
			end
		end)
	end
	self.fills = {}
	self.frame, self.island, self.spot = nil, nil, nil
	self.spawned = false
	self.bossDead = false
	ctx.State:SetAttribute("Event_Lighthouse", nil)
end

function SkyLighthouseService:Start(ctx)
	local st = ctx.State
	-- ปิดไว้ก่อน (Config.SkyCitadelEnabled = false): เกาะไม่ลงมา ไม่มีหมุด ไม่มีดันเจี้ยน · เทส --skyprobe เรียก Spawn ตรงได้อยู่
	if not require(ReplicatedStorage.Shared.Config).SkyCitadelEnabled and not ReplicatedStorage:FindFirstChild("ASSkyProbe") then
		return
	end
	local function check()
		if not self.spawned and (st:GetAttribute("CampLevel") or 0) >= CAMP_LEVEL and ctx.Services.DirectorService:IsRunning() then
			task.spawn(function()
				self:Spawn(true)
			end)
		end
	end
	st:GetAttributeChangedSignal("CampLevel"):Connect(check)
	st:GetAttributeChangedSignal("Phase"):Connect(function()
		if st:GetAttribute("Phase") == "Lobby" then
			self:Reset()
		else
			check()
		end
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			local ok, err = pcall(self.Tick, self)
			if not ok then
				warn("[AS] SkyLighthouse tick", err)
			end
		end
	end)
end

return SkyLighthouseService
