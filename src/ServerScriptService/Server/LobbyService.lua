--[[
	LobbyService — ล็อบบี้แบบ 99 Nights in the Forest
	  ค่ายฟาร์มกลางป่ายามค่ำคืน: พื้นดิน + ทางเดินไม้กระดาน, รั้วไม้สูงรอบค่าย, โรงนา/กังหันลม/ต้นไม้ใบเหลี่ยมเป็นฉากหลัง
	  ทางเข้า (ใต้): ลานไม้จุดเกิด + ซุ้มประตูไม้ซุง "WILDHEART CAMP"
	  กลาง: เต็นท์ "Classes" (ร้านคลาส + เวทีโชว์หุ่นที่กล้องร้านคลาสเล็ง) + กระดานข่าว
	  ซ้าย: หม้อรางวัลประจำวัน (Ruby ฟรี) + กระดานคนรอดนานสุด + แคมป์ไฟ
	  ขวา: แท่น "เริ่มเกม" เรืองแสง 4 แท่น — ขึ้นไปยืน เลือกขนาดทีม 1-5 คน -> คนครบ/หมดเวลา = ออกเดินทาง

	ออกเดินทาง:
	  - เกม publish แล้ว: ทั้งทีมถูกส่งไปเซิร์ฟเวอร์ส่วนตัวของทีม (TeleportService reserved server) เหมือนต้นฉบับ
	  - ใน Studio / เซิร์ฟเวอร์ของทีมเอง: ลงแมพในเซิร์ฟเวอร์นี้เลย
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local TeleportService = game:GetService("TeleportService")
local TweenService = game:GetService("TweenService")
local UserService = game:GetService("UserService")
local Workspace = game:GetService("Workspace")

local Shop = require(ReplicatedStorage.Shared.Shop)
local MeshProps = require(ReplicatedStorage.Shared.MeshProps)
local BaseDecor = require(ReplicatedStorage.Shared.BaseDecor)
local PropBuilder = require(ReplicatedStorage.Shared.PropBuilder)
local Config = require(ReplicatedStorage.Shared.Config)
local Classes = require(ReplicatedStorage.Shared.Classes)

local LobbyService = {}

local V = Vector3.new
local CF = CFrame.new
local ANG = CFrame.Angles
local C = Color3.fromRGB

LobbyService.Position = V(12000, 1799, 12000) -- ไกลนอกแมพ · Y 1799 = ผิวพื้น (y+1) ตรงเส้นตาราง voxel 4 studs ของ Terrain พอดี (หญ้าไม่ล้นขึ้นมาท่วมของ)
local COUNTDOWN = 20
local COUNTDOWN_FULL = 5
local COUNTDOWN_JOIN = 4

function LobbyService:Init(ctx)
	self.ctx = ctx
	self.boxes = {}
	-- เซิร์ฟเวอร์ที่ถูกจองให้ทีม (มาจากล็อบบี้) = เริ่มเล่นเลย ไม่ต้องมีล็อบบี้
	self.IsTeamServer = game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0
	-- หน้าโหลดฝั่งผู้เล่นใช้: เซิร์ฟเวอร์ทีม = ข้ามการโหลดค่าย แล้วรอจนลงแมพจริงค่อยเปิดจอ (ไม่โหลด 2 รอบ)
	ctx.State:SetAttribute("TeamServer", self.IsTeamServer)
end

local function P(parent, props)
	local p = Instance.new(props.ClassName or "Part")
	props.ClassName = nil
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		p[k] = v
	end
	p.Parent = parent
	return p
end

local function cyl(parent, h, d, cf, color, mat)
	return P(parent, { Shape = Enum.PartType.Cylinder, Size = V(h, d, d), CFrame = cf * ANG(0, 0, math.pi / 2), Color = color, Material = mat })
end

local function label(parent, face, text, color, font)
	local sg = Instance.new("SurfaceGui")
	sg.Face = face
	sg.PixelsPerStud = 30
	sg.Parent = parent
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = text
	t.TextScaled = true
	t.Font = font or Enum.Font.GothamBlack
	t.TextColor3 = color or C(255, 224, 150)
	t.Parent = sg
	return t
end

local function sign(parent, text, cf, size, color)
	local board = P(parent, { Size = size or V(14, 4, 0.6), CFrame = cf, Color = C(60, 44, 32), Material = Enum.Material.Wood })
	local a = label(board, Enum.NormalId.Front, text, color)
	label(board, Enum.NormalId.Back, text, color)
	return board, a
end

local function prompt(parent, action, object, key, dist)
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.KeyboardKeyCode = key or Enum.KeyCode.E
	p.MaxActivationDistance = dist or 14
	p.RequiresLineOfSight = false
	p.Parent = parent
	return p
end

local function mesh(kind, cf, parent, scale)
	if not MeshProps.Has(kind) then
		return nil
	end
	local m = MeshProps.Build(kind)
	if scale and scale ~= 1 then
		pcall(function()
			m:ScaleTo(scale)
		end)
	end
	m:PivotTo(cf)
	m.Parent = parent
	return m
end

-- คนในเต็นท์คลาส (ที่ปรึกษาค่าย)
local function shopkeeper(parent, cf)
	local m = Instance.new("Model")
	m.Name = "Counselor"
	local coat = C(70, 90, 60)
	local body = P(m, { Name = "Body", Size = V(2.4, 3.2, 1.6), CFrame = cf * CF(0, 3.6, 0), Color = coat, Material = Enum.Material.Fabric })
	P(m, { Shape = Enum.PartType.Ball, Size = V(1.8, 1.8, 1.8), CFrame = cf * CF(0, 6, 0), Color = C(224, 184, 150) })
	P(m, { Size = V(2.6, 0.4, 2.6), CFrame = cf * CF(0, 6.9, 0), Color = C(90, 60, 40), Material = Enum.Material.Fabric })
	P(m, { Size = V(1.6, 1.2, 1.6), CFrame = cf * CF(0, 7.4, 0), Color = C(90, 60, 40), Material = Enum.Material.Fabric })
	P(m, { Size = V(2.2, 0.5, 0.4), CFrame = cf * CF(0, 5.3, -0.9), Color = C(150, 120, 90), Material = Enum.Material.Fabric })
	for _, x in ipairs({ -0.6, 0.6 }) do
		P(m, { Size = V(0.8, 2, 0.8), CFrame = cf * CF(x, 1, 0), Color = C(60, 46, 36) })
	end
	m.PrimaryPart = body
	m.Parent = parent
	return m, body
end

---------------------------------------------------------------- ชิ้นส่วนค่ายแบบ 99 Nights (ฟาร์ม/แคมป์ยามค่ำคืน)
local WOOD = { C(112, 80, 54), C(98, 70, 48), C(124, 90, 60), C(88, 62, 42) }
local LEAF = { C(44, 92, 52), C(52, 104, 56), C(38, 80, 48), C(60, 112, 60) }

local function light(part, color, range, brightness, shadows)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = color, range, brightness, shadows == true
	l.Parent = part
	return l
end

local function fireOn(part, size)
	if PropBuilder.RealFire(part, size / 4) then
		return part
	end
	local f = Instance.new("Fire")
	f.Size = size
	f.Heat = size * 1.3
	f.Parent = part
	return f
end

-- ลานไม้ (ดาดฟ้า) สี่เหลี่ยม
local function deck(parent, cf, w, d, rng)
	for x = -w / 2 + 1, w / 2 - 1, 2.1 do
		P(parent, { Size = V(1.95, 0.5, d), CFrame = cf * CF(x, 0.25, rng:NextNumber(-0.3, 0.3)), Color = WOOD[rng:NextInteger(1, #WOOD)], Material = Enum.Material.WoodPlanks })
	end
	for _, z in ipairs({ -d / 2 + 0.6, d / 2 - 0.6 }) do
		P(parent, { Size = V(w + 0.6, 0.7, 1), CFrame = cf * CF(0, 0.35, z), Color = C(78, 56, 40), Material = Enum.Material.Wood })
	end
end

-- เสาตะเกียง
-- เปลวไฟวิญญาณสีฟ้า (VFX): แกนเปลวขาวฟ้า + เปลวฟ้าพลิ้ว + ประกายลอยขึ้น + ออร่าเรืองนุ่มๆ · ก้อนนีออนเดิมกลายเป็นคริสตัลโปร่ง
local function seqN(t)
	local ks = {}
	for _, k in ipairs(t) do
		table.insert(ks, NumberSequenceKeypoint.new(k[1], k[2]))
	end
	return NumberSequence.new(ks)
end
local function spiritFlame(host, scale)
	scale = scale or 1
	-- ก้อนคริสตัลเดิมซ่อน (ไม่มีแท่งนีออน) เหลือแค่เปลวไฟเกิดตรงฐานคริสตัล = บนหัวเสาหิน
	host.Transparency = 1
	host.CastShadow = false
	local att = Instance.new("Attachment")
	att.Parent = host
	att.WorldCFrame = CFrame.new(host.Position - V(0, host.Size.Y * 0.45, 0))
	-- เปลวไฟฟ้าจาก Creator Store (Assets.VFX.BlueSoul) ขยายตามสเกล · จำกัด Rate ไม่ให้หนักเครื่อง
	local src = ReplicatedStorage:FindFirstChild("Assets") and ReplicatedStorage.Assets:FindFirstChild("VFX")
	src = src and src:FindFirstChild("BlueSoul")
	if src then
		for _, e in ipairs(src:GetDescendants()) do
			if e:IsA("ParticleEmitter") then
				local c = e:Clone()
				local ks = {}
				for _, k in ipairs(e.Size.Keypoints) do
					table.insert(ks, NumberSequenceKeypoint.new(k.Time, k.Value * 1.6 * scale, k.Envelope * 1.6 * scale))
				end
				c.Size = NumberSequence.new(ks)
				c.Speed = NumberRange.new(e.Speed.Min * scale, e.Speed.Max * scale)
				c.Rate = math.min(e.Rate, 220)
				c.Enabled = true
				c.Parent = att
			end
		end
	end
	-- ประกายลอยขึ้นช้าๆ รอบเปลว
	local sp = Instance.new("ParticleEmitter")
	sp.Name = "SpiritSparks"
	sp.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sp.LightEmission, sp.LightInfluence = 1, 0
	sp.Rate = 5
	sp.Lifetime = NumberRange.new(1.4, 2.4)
	sp.Speed = NumberRange.new(1.5 * scale, 3 * scale)
	sp.SpreadAngle = Vector2.new(35, 35)
	sp.Drag = 1
	sp.Size = seqN({ { 0, 0.2 * scale }, { 1, 0 } })
	sp.Color = ColorSequence.new(C(190, 245, 255), C(120, 160, 255))
	sp.Parent = att
	light(host, C(110, 210, 255), 18 * scale, 1.6)
end

local function lanternPost(parent, cf, h)
	h = h or 8
	P(parent, { Size = V(0.8, h, 0.8), CFrame = cf * CF(0, h / 2, 0), Color = C(70, 50, 36), Material = Enum.Material.Wood })
	P(parent, { Size = V(0.4, 0.4, 2.2), CFrame = cf * CF(0, h - 0.4, -0.9), Color = C(70, 50, 36), Material = Enum.Material.Wood })
	local lamp = P(parent, { Size = V(1, 1.3, 1), CFrame = cf * CF(0, h - 1.5, -1.8), Color = C(255, 206, 130), Material = Enum.Material.Neon, CanCollide = false })
	P(parent, { Size = V(1.3, 0.2, 1.3), CFrame = cf * CF(0, h - 0.75, -1.8), Color = C(40, 36, 34), Material = Enum.Material.Metal, CanCollide = false })
	light(lamp, C(255, 186, 110), 22, 1.8)
	return lamp
end

-- ตอไม้มีไฟลุก (แบบหน้าเต็นท์ Classes)
local function fireStump(parent, cf, brightness, range)
	cyl(parent, 3, 3.4, cf * CF(0, 1.5, 0), C(120, 86, 58), Enum.Material.Wood)
	P(parent, { Shape = Enum.PartType.Cylinder, Size = V(0.1, 3, 3), CFrame = cf * CF(0, 3.02, 0) * ANG(0, 0, math.pi / 2), Color = C(70, 50, 36), Material = Enum.Material.Wood })
	local core = P(parent, { Size = V(1, 1, 1), CFrame = cf * CF(0, 3.6, 0), Transparency = 1, CanCollide = false })
	fireOn(core, 4)
	light(core, C(255, 150, 70), range or 26, brightness or 2.4, true)
end

local function crate(parent, cf, s)
	s = s or 3
	P(parent, { Size = V(s, s, s), CFrame = cf * CF(0, s / 2, 0), Color = C(150, 110, 70), Material = Enum.Material.WoodPlanks })
	P(parent, { Size = V(s * 1.42, 0.3, 0.32), CFrame = cf * CF(0, s / 2, -s / 2 - 0.05) * ANG(0, 0, math.rad(45)), Color = C(110, 78, 50), Material = Enum.Material.Wood })
end

-- กล่องชนของกระท่อม Classes: สแกนจากเมชจริงใน Blender (เสา ผนังหลัง ราวข้าง โต๊ะหน้า ชั้นวาง)
-- { x0, x1, z0, z1 } เป็นสัดส่วนของขนาดกระท่อม (กลาง = 0, หน้า = -z) สูงจากพื้นไม้ ~7.5 stud
local HUT_COLLIDERS = {
	{ 0.365, 0.392, -0.417, -0.362 }, { 0.392, 0.419, -0.390, -0.224 }, { 0.338, 0.365, -0.390, -0.362 }, { -0.308, -0.227, -0.390, -0.362 },
	{ 0.419, 0.446, -0.334, -0.307 }, { 0.311, 0.392, -0.334, -0.279 }, { -0.308, -0.281, -0.334, 0.301 }, { -0.254, -0.173, -0.307, -0.224 },
	{ 0.419, 0.446, -0.279, -0.058 }, { 0.311, 0.365, -0.279, -0.252 }, { -0.120, 0.231, -0.279, -0.169 }, { -0.281, -0.254, -0.279, -0.252 },
	{ -0.335, -0.308, -0.279, -0.252 }, { 0.446, 0.473, -0.252, -0.141 }, { 0.365, 0.392, -0.252, -0.196 }, { 0.338, 0.365, -0.224, -0.141 },
	{ -0.443, -0.308, -0.224, -0.113 }, { 0.365, 0.392, -0.169, -0.003 }, { -0.173, -0.147, -0.169, -0.141 }, { 0.338, 0.365, -0.113, -0.003 },
	{ -0.362, -0.308, -0.113, 0.301 }, { -0.443, -0.389, -0.113, -0.086 }, { -0.416, -0.362, -0.086, -0.058 }, { -0.416, -0.389, -0.058, 0.329 },
	{ 0.392, 0.446, -0.030, 0.080 }, { 0.150, 0.177, -0.030, 0.025 }, { 0.338, 0.365, 0.025, 0.163 }, { -0.039, -0.012, 0.025, 0.053 },
	{ -0.281, -0.254, 0.053, 0.301 }, { 0.392, 0.419, 0.080, 0.301 }, { -0.389, -0.362, 0.080, 0.329 }, { -0.443, -0.416, 0.135, 0.246 },
	{ -0.254, -0.227, 0.163, 0.218 }, { 0.446, 0.473, 0.191, 0.274 }, { -0.200, -0.173, 0.218, 0.329 }, { 0.365, 0.392, 0.246, 0.274 },
	{ 0.231, 0.284, 0.246, 0.329 }, { 0.123, 0.204, 0.246, 0.357 }, { -0.120, -0.012, 0.246, 0.301 }, { -0.173, -0.147, 0.246, 0.329 },
	{ -0.227, -0.200, 0.246, 0.357 }, { 0.419, 0.446, 0.274, 0.301 }, { -0.012, 0.123, 0.274, 0.329 }, { -0.443, -0.416, 0.274, 0.329 },
	{ 0.284, 0.392, 0.301, 0.329 }, { 0.204, 0.231, 0.301, 0.357 }, { -0.147, -0.039, 0.301, 0.357 }, { -0.470, -0.443, 0.301, 0.329 },
	{ 0.069, 0.123, 0.329, 0.357 }, { -0.039, 0.042, 0.329, 0.357 },
}

-- เต็นท์ Classes (ผ้าใบสีเขียวขี้ม้า หน้าเปิด) + เวทีโชว์หุ่น
local function classesTent(self, parent, cf)
	local W, D, H, E = 40, 32, 22, 9
	local canvas, canvasDark = C(134, 130, 70), C(108, 104, 56)
	local rng = Random.new(77)
	-- กระท่อม Classes (โมเดล Import) แทนเต็นท์ผ้าใบ: ของตกแต่งที่ทำเองข้างล่างจะซ่อนไว้ ใช้แค่ภายใน (เคาน์เตอร์ เวที)
	-- Import 3D ของ Roblox หมุนโมเดลให้หน้า (ป้าย Classes) อยู่ทาง -Z แล้ว = ทางเดียวกับหน้าเต็นท์ · ยกให้พ้นพื้นไม้ของลาน
	local hut = PropBuilder.Imported("ClassHut", cf * CF(0, 1.3, 0), W + 6, parent)
	local tentFolder = parent
	local hutDeck, hutSize, hutUnit
	if hut then
		hut.Name = "ClassHut"
		for _, d in ipairs(hut:GetDescendants()) do
			if d:IsA("BasePart") then
				d.CanCollide = false -- เดินเข้าได้ (พื้น/ผนังชนด้วยกล่องล่องหนด้านล่าง)
			end
		end
		-- เมชนี้ถูกดึงลงตามกระดูกราก (Y -0.83 ของความสูง 1.7) -> ยกกลับให้ฐานจริงแตะพื้น
		local mesh = hut:FindFirstChildWhichIsA("MeshPart", true)
		local unit = mesh and mesh.Size.Y / 1.7 or 14
		hut:PivotTo(hut:GetPivot() + V(0, 0.832 * unit, 0))
		local _, hs = hut:GetBoundingBox()
		-- พื้นไม้ในกระท่อม (วัดจากโมเดล: สูง 0.13 จากฐาน)
		hutDeck = 1.3 + 0.13 * unit
		hutSize = hs
		hutUnit = unit
		P(parent, { Name = "HutFloor", Size = V(hs.X * 0.9, 1, hs.Z * 0.85), CFrame = cf * CF(0, hutDeck - 0.5, 0), Transparency = 1 })
		-- ผนัง/เสา/โต๊ะ ชนได้จริง (เมชกระท่อมปิดการชนไว้ เพราะการชนแบบเมชจะอุดทางเข้าทั้งหลัง)
		local walls = Instance.new("Folder")
		walls.Name = "HutColliders"
		for _, b in ipairs(HUT_COLLIDERS) do
			local sx, sz = (b[2] - b[1]) * hs.X, (b[4] - b[3]) * hs.Z
			P(walls, {
				Name = "HutWall", Size = V(math.max(sx, 0.6), 7.5, math.max(sz, 0.6)),
				CFrame = cf * CF((b[1] + b[2]) / 2 * hs.X, hutDeck + 3.75, (b[3] + b[4]) / 2 * hs.Z),
				Transparency = 1, CanQuery = false, CanTouch = false,
			})
		end
		-- หลังคาจั่ว (สันหลังคาวิ่งหน้า-หลัง) ชนได้: วัดจากเมชใน Blender เป็นสัดส่วนของกล่องกระท่อม
		-- ชายคาซ้าย x -0.50 สูง 0.55 · สัน x -0.05 สูง 0.91 · ชายคาขวา x 0.42 สูง 0.52 · ยาว z -0.44..0.47
		local bcf = hut:GetBoundingBox()
		local by = bcf.Y - hs.Y / 2
		for _, s in ipairs({ { -0.50, 0.55, -0.05, 0.91 }, { -0.05, 0.91, 0.42, 0.52 } }) do
			local p0 = V(s[1] * hs.X, by - cf.Y + s[2] * hs.Y, 0)
			local p1 = V(s[3] * hs.X, by - cf.Y + s[4] * hs.Y, 0)
			local d = p1 - p0
			local n = V(-d.Y, d.X, 0).Unit
			if n.Y < 0 then
				n = -n
			end
			local mid = (p0 + p1) / 2 - n * 0.6 + V(0, 0, 0.015 * hs.Z)
			P(walls, {
				Name = "HutRoof", Size = V(d.Magnitude + 1, 1.2, 0.91 * hs.Z),
				CFrame = cf * CF(mid) * ANG(0, 0, math.atan2(d.Y, d.X)),
				Transparency = 1, CanQuery = false, CanTouch = false,
			})
		end
		walls.Parent = parent
		tentFolder = Instance.new("Folder")
		tentFolder.Name = "TentHidden"
	end
	-- พื้นไม้ในเต็นท์
	deck(tentFolder, cf * CF(0, 1, 0), W - 2, D - 2, rng)
	-- หลังคาสองฝั่ง
	local slope = math.atan2(H - E, W / 2)
	local slen = math.sqrt((H - E) ^ 2 + (W / 2) ^ 2)
	for _, s in ipairs({ -1, 1 }) do
		P(tentFolder, { Size = V(slen + 1.5, 0.4, D + 3), CFrame = cf * CF(s * W / 4, (H + E) / 2 + 1, 0) * ANG(0, 0, -s * slope), Color = canvas, Material = Enum.Material.Fabric })
		-- ชายผ้าห้อยด้านหน้า
		P(tentFolder, { Size = V(slen + 1.5, 1.6, 0.2), CFrame = cf * CF(s * W / 4, (H + E) / 2 + 0.2, -D / 2 - 1.5) * ANG(0, 0, -s * slope), Color = canvasDark, Material = Enum.Material.Fabric })
		-- ผนังข้าง
		P(tentFolder, { Size = V(0.4, E, D), CFrame = cf * CF(s * W / 2, E / 2 + 1, 0), Color = canvasDark, Material = Enum.Material.Fabric })
	end
	-- ผนังหลัง + จั่ว
	P(tentFolder, { Size = V(W, E, 0.4), CFrame = cf * CF(0, E / 2 + 1, D / 2), Color = canvasDark, Material = Enum.Material.Fabric })
	for _, s in ipairs({ -1, 1 }) do
		P(tentFolder, { ClassName = "WedgePart", Size = V(0.4, H - E, W / 2), CFrame = cf * CF(s * W / 4, E + 1 + (H - E) / 2, D / 2) * ANG(0, s * -math.pi / 2, 0), Color = canvasDark, Material = Enum.Material.Fabric })
	end
	-- เสา + คานสัน
	for _, x in ipairs({ -W / 2, 0, W / 2 }) do
		local ph = (x == 0) and H + 1 or E + 1
		P(tentFolder, { Size = V(0.9, ph, 0.9), CFrame = cf * CF(x, ph / 2, -D / 2 - 0.5), Color = C(84, 62, 44), Material = Enum.Material.Wood })
	end
	P(tentFolder, { Size = V(0.8, 0.8, D + 4), CFrame = cf * CF(0, H + 1.4, 0), Color = C(84, 62, 44), Material = Enum.Material.Wood })
	-- เชือกยึด + หมุด
	for _, s in ipairs({ -1, 1 }) do
		for _, z in ipairs({ -D / 2, 0, D / 2 }) do
			local a = (cf * CF(s * W / 2, E + 1, z)).Position
			local b = (cf * CF(s * (W / 2 + 7), 1, z)).Position
			P(tentFolder, { Size = V(0.12, 0.12, (b - a).Magnitude), CFrame = CFrame.lookAt((a + b) / 2, b), Color = C(214, 204, 170), CanCollide = false, CanQuery = false })
			P(tentFolder, { Size = V(0.5, 1.2, 0.5), CFrame = CF(b + V(0, 0.4, 0)), Color = C(84, 62, 44), Material = Enum.Material.Wood })
		end
	end
	-- ป้าย "Classes" ไฟนีออนเขียว
	local signCf = cf * CF(0, 15.5, -D / 2 - 1.8)
	for _, x in ipairs({ -6, 6 }) do
		P(tentFolder, { Size = V(0.15, 4.5, 0.15), CFrame = signCf * CF(x, 4.2, 0), Color = C(40, 36, 34), Material = Enum.Material.Metal })
	end
	local board = P(tentFolder, { Size = V(17, 5.6, 0.6), CFrame = signCf, Color = C(80, 52, 34), Material = Enum.Material.WoodPlanks })
	P(tentFolder, { Size = V(17.8, 6.4, 0.4), CFrame = signCf * CF(0, 0, 0.2), Color = C(56, 38, 26), Material = Enum.Material.Wood })
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local sg = Instance.new("SurfaceGui")
		sg.Face = face
		sg.PixelsPerStud = 30
		sg.LightInfluence = 0
		sg.Parent = board
		local t = Instance.new("TextLabel")
		t.Size = UDim2.fromScale(1, 0.72)
		t.BackgroundTransparency = 1
		t.Text = "Classes"
		t.TextScaled = true
		t.Font = Enum.Font.FredokaOne
		t.TextColor3 = C(110, 255, 110)
		t.Parent = sg
		local st = Instance.new("UIStroke")
		st.Color, st.Thickness, st.Parent = C(20, 60, 20), 4, t
		local t2 = Instance.new("TextLabel")
		t2.Size = UDim2.fromScale(1, 0.26)
		t2.Position = UDim2.fromScale(0, 0.72)
		t2.BackgroundTransparency = 1
		t2.Text = "Class Shop · Walk in to talk"
		t2.TextScaled = true
		t2.Font = Enum.Font.GothamBold
		t2.TextColor3 = C(255, 236, 190)
		t2.Parent = sg
	end
	light(board, C(120, 255, 120), 16, 1.2)
	-- ภายใน: เคาน์เตอร์ + คนดูแลคลาส + ไวท์บอร์ด + ลังไม้ + โคมแขวน
	local counterCf = cf * CF(-11, 1.5, -6)
	P(tentFolder, { Size = V(10, 3.2, 3), CFrame = counterCf * CF(0, 1.6, 0), Color = C(110, 78, 50), Material = Enum.Material.WoodPlanks })
	P(tentFolder, { Size = V(10.6, 0.4, 3.6), CFrame = counterCf * CF(0, 3.3, 0), Color = C(140, 100, 64), Material = Enum.Material.WoodPlanks })
	-- ในกระท่อม: ที่ปรึกษายืนหลังโต๊ะยาวด้านหน้า หันออกทางเข้า
	local keeperCf = counterCf * CF(0, 0, 3.2) * ANG(0, math.pi, 0)
	if hutDeck then
		-- โต๊ะยาวในโมเดลอยู่ที่ x -0.75..0.25, y -0.85..-0.55 (หน่วยโมเดล, ด้านหน้า = -y) -> ยืนหลังโต๊ะ หันออกทางเข้า
		keeperCf = cf * CF(0.25 * hutUnit, hutDeck, -0.36 * hutUnit)
	end
	local keeper, kbody = shopkeeper(parent, keeperCf)
	-- ใช้ตัวละคร Roblox จริง (เจ้าหน้าที่อุทยาน) แทนหุ่นบล็อก
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local chars = assets and assets:FindFirstChild("Characters")
	-- คนขายคลาส: ลุงโพกผ้า (Arbang · Import จาก 3D Model/home/arbang.glb) · ยังไม่ได้ Import = เจ้าหน้าที่อุทยานเดิม
	-- ช่วงคริสต์มาส (Config.Christmas.Enabled) ใช้ชุดคริสต์มาส ArbangXmas (3D Model/class/ตัวขายคลาส/คริสมัส/arbang.glb)
	local xmasOn = Config.Christmas and Config.Christmas.Enabled
	local src = chars and ((xmasOn and chars:FindFirstChild("ArbangXmas")) or chars:FindFirstChild("Arbang") or chars:FindFirstChild("Scout"))
	if src then
		local npc = src:Clone()
		npc.Name = "CounselorModel"
		local mn, mx
		for _, d in ipairs(npc:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				if d.Transparency < 1 and d.Name ~= "HumanoidRootPart" then
					mn = mn and mn:Min(d.Position - d.Size / 2) or d.Position - d.Size / 2
					mx = mx and mx:Max(d.Position + d.Size / 2) or d.Position + d.Size / 2
				end
			end
		end
		local face = npc:FindFirstChild("HumanoidRootPart") or npc:FindFirstChild("Head")
		local foot = Vector3.new((mn.X + mx.X) / 2, mn.Y, (mn.Z + mx.Z) / 2)
		if face then
			local look = face.CFrame.LookVector * Vector3.new(1, 0, 1)
			npc.PrimaryPart = face
			face.PivotOffset = face.CFrame:ToObjectSpace(CFrame.lookAt(foot, foot + look.Unit))
		else
			-- โมเดล Import ชิ้นเดียว (ไม่มีหัว/ราก): จุดหมุน = กลางเท้า หน้าหัน -Z · ย่อ/ขยายให้สูงเท่าคน
			npc.PrimaryPart = nil
			npc.WorldPivot = CFrame.new(foot)
			local h = mx.Y - mn.Y
			if h > 0.1 then
				pcall(function()
					npc:ScaleTo(npc:GetScale() * 5.6 / h)
				end)
			end
		end
		-- โมเดล Import 3D ชิ้นเดียว: หน้าเมชตรงกับ -Z ของจุดหมุนอยู่แล้ว (ภาพเทสแล้ว) -> วางตรงๆ หันออกหาคนเดินเข้ามา
		npc:PivotTo(keeperCf)
		npc.Parent = parent
		for _, d in ipairs(keeper:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Transparency = 1
				d.CanCollide = false
			end
		end
	end
	prompt(kbody, "View Classes", "Camp Advisor", Enum.KeyCode.E, 18).Triggered:Connect(function(p)
		self.ctx.Remotes.Get("Cinematic"):FireClient(p, "OpenClasses", {})
	end)
	if hut then
		-- ป้ายเดิมซ่อน แต่เก็บปุ่มเปิดร้านไว้ที่จุดเดิม
		board.Parent = parent
		board.Transparency = 1
		board.CanCollide = false
		board:ClearAllChildren()
	end
	if not hut then
		prompt(board, "Class Shop", "Classes", Enum.KeyCode.E, 30).Triggered:Connect(function(p)
			self.ctx.Remotes.Get("Cinematic"):FireClient(p, "OpenClasses", {})
		end)
	end
	-- ไวท์บอร์ดบนขาตั้ง (หลังเวที ซ้าย)
	local wbCf = cf * CF(-9, 1.5, D / 2 - 4) * ANG(0, math.rad(15), 0)
	local wb = P(tentFolder, { Size = V(9, 5.5, 0.3), CFrame = wbCf * CF(0, 6, 0), Color = C(196, 192, 200), Material = Enum.Material.SmoothPlastic })
	for _, x in ipairs({ -3.5, 3.5 }) do
		P(tentFolder, { Size = V(0.3, 8, 0.3), CFrame = wbCf * CF(x, 4, 0.4) * ANG(math.rad(8), 0, 0), Color = C(200, 200, 206), Material = Enum.Material.Metal })
	end
	-- กระดานเล่าเรื่อง (ตรงกับฉากเปิดเรื่อง Client/Story · ฉากจบ 99 คืน = ประตูกลับบ้าน)
	label(wb, Enum.NormalId.Front, "Our story:\nOur time machine broke and threw us into the ancient past!\n1. Survive the Moonfang\n2. Rescue the 4 Spirit Pups\n3. Go home when the portal opens on night 109", C(40, 60, 160), Enum.Font.GothamBold)
	-- ตอไม้มีไฟ (หลังเวที ขวา) + ลังไม้
	fireStump(tentFolder, cf * CF(10, 1.5, D / 2 - 4), 0.7, 14) -- ไฟอ่อนๆ ไม่ให้หน้าตัวละครบนเวทีสว่างจ้า
	crate(tentFolder, cf * CF(16, 1.5, D / 2 - 3))
	crate(tentFolder, cf * CF(16.5, 4.5, D / 2 - 3) * ANG(0, 0.5, 0), 2.4)
	crate(tentFolder, cf * CF(-16, 1.5, -10) * ANG(0, 0.3, 0))
	for _, z in ipairs({ -8, 6 }) do
		local lamp = P(tentFolder, { Size = V(1.2, 1.6, 1.2), CFrame = cf * CF(0, H - 4, z), Color = C(255, 214, 150), Material = Enum.Material.Neon, CanCollide = false })
		P(tentFolder, { Size = V(0.1, 4, 0.1), CFrame = cf * CF(0, H - 1.6, z), Color = C(40, 36, 34), CanCollide = false })
		light(lamp, C(255, 196, 130), 24, 0.8, true)
	end
	-- เวทีโชว์หุ่นคลาส (กล้องร้านคลาสเล็งมาที่นี่) หันหน้าเข้าหาทางเข้าเต็นท์
	local stageCf = cf * CF(0, 1.5, D / 2 - 7)
	if hutDeck then
		-- บนพื้นกระท่อม ด้านขวา-หลัง (กล้องร้านคลาสอยู่หน้าเวที 16 studs ไม่ติดที่ปรึกษา/โต๊ะ)
		stageCf = cf * CF(0.97 * hutUnit, hutDeck - 1.1, 0.35 * hutUnit)
	end
	cyl(parent, 1.2, 8, stageCf * CF(0, 0.6, 0), C(120, 84, 56), Enum.Material.WoodPlanks)
	cyl(parent, 0.5, 9, stageCf * CF(0, 0.25, 0), C(84, 60, 42), Enum.Material.Wood)
	P(parent, { Name = "ClassStage", Size = V(6, 0.2, 6), CFrame = stageCf * CF(0, 1.1, 0), Transparency = 1, CanCollide = false, CanQuery = false })
	local spot = P(parent, { Size = V(0.6, 0.6, 0.6), CFrame = stageCf * CF(0, 13, -6), Transparency = 1, CanCollide = false })
	local sl = Instance.new("SpotLight")
	sl.Face = Enum.NormalId.Bottom
	sl.Angle = 50
	sl.Range = 24
	sl.Brightness = 0.25
	sl.Color = C(255, 236, 210)
	sl.Parent = spot
end

-- คริสต์มาส: ต้นคริสต์มาส + ซานต้า (โมเดลจาก 3D Model/lobby/คริสมัส -> Import 3D -> assets/rbxm/Props/Xmas*.rbxmx)
--   วางกลางลานหินระหว่างประตูวาป 4 บาน หันหน้าหาจุดเกิด · ต้นไม้หลัง ซานต้าหน้า · แต่งลูกบอล/ไฟเกลียว/ดาว/กล่องของขวัญ · กดที่ซานต้า = Ruby 2-5 วันละครั้ง (DataService:ClaimSanta)
local XMAS_TREE_H, SANTA_H = 54, 5.6 -- ความสูง (stud) · ต้นคริสต์มาสใหญ่ 3 เท่าของรอบแรก · ซานต้าสูงเท่าคนขายคลาส (5.6)
local SANTA_YAW, TREE_YAW = 0, 0 -- มุมแก้ทิศหน้าโมเดล (องศา) ถ้า Import 3D แล้วหันผิดทาง
local TREE_RATIO = 1.082 / 1.7 -- กว้าง/สูง ของโมเดลต้นไม้ (ตามไฟล์)
local XMAS_BALL = { C(220, 30, 40), C(255, 196, 40), C(225, 230, 240), C(40, 110, 230), C(200, 40, 160) }
local XMAS_LIGHT = { C(255, 70, 70), C(255, 220, 80), C(90, 220, 255), C(120, 255, 120), C(255, 130, 230) }
local XMAS_GIFT = { { C(210, 40, 50), C(255, 215, 80) }, { C(40, 150, 70), C(255, 60, 60) }, { C(60, 110, 220), C(255, 255, 255) },
	{ C(255, 200, 60), C(200, 40, 60) }, { C(160, 70, 200), C(255, 220, 120) }, { C(240, 240, 245), C(220, 30, 40) } }

local function xmasBit(parent, props)
	props.CanCollide, props.CanQuery, props.CanTouch, props.CastShadow = false, false, false, false
	return P(parent, props)
end

local function sparkleEmitter(color, rate, size)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = typeof(color) == "ColorSequence" and color or ColorSequence.new(color)
	e.Size = NumberSequence.new(size or 0.8)
	e.Lifetime = NumberRange.new(0.8, 1.6)
	e.Rate = rate or 8
	e.Speed = NumberRange.new(0.3, 1)
	e.SpreadAngle = Vector2.new(180, 180)
	e.LightEmission = 1
	return e
end

-- ต้นคริสต์มาส 1 ต้น (โมเดล XmasTree) + แต่ง: ลูกบอลเงาวาว / ไฟเกลียว / ดาวทอง / ประกาย · bulbs = เก็บหลอดไว้กระพริบ
local function xmasTree(parent, treeCf, H, rng, bulbs, opts)
	opts = opts or {}
	local W = H * TREE_RATIO
	local function radius(h) -- รัศมีพุ่มที่ความสูง h (0-1): พุ่มเริ่ม ~17% แหลมที่ยอด
		return h < 0.17 and 0 or W / 2 * (1 - h) / 0.83
	end
	local tree = PropBuilder.Imported("XmasTree", treeCf * ANG(0, math.rad(TREE_YAW), 0), W, parent, true)
	if not tree then
		warn("[AS] XmasTree model missing (Import 3D 3D Model/lobby/พร้อมImport/XmasTree.glb then tools/extract_imported.py)")
	end
	local deco = Instance.new("Folder")
	deco.Name = "TreeDeco"
	deco.Parent = parent
	local rows = H >= 30 and 7 or 4
	for r = 0, rows - 1 do
		local h = 0.24 + r * (0.62 / (rows - 1))
		local rad = radius(h) * 0.86
		local n = math.max(4, math.floor(rad * 1.25))
		local off = rng:NextNumber(0, math.pi * 2)
		for k = 1, n do
			local a = off + k / n * math.pi * 2 + rng:NextNumber(-0.15, 0.15)
			local size = 0.7 + rad * 0.07
			xmasBit(deco, { Name = "Ornament", Shape = Enum.PartType.Ball, Size = V(size, size, size),
				CFrame = treeCf * CF(math.cos(a) * rad, H * h - size * 0.3, math.sin(a) * rad),
				Color = XMAS_BALL[(k + r) % #XMAS_BALL + 1], Material = Enum.Material.SmoothPlastic, Reflectance = 0.35 })
		end
	end
	local steps = math.floor(H * 2.2)
	local turns = H >= 30 and 4.5 or 3
	for i = 0, steps do
		local t = i / steps
		local h = 0.2 + t * 0.74
		local rad = radius(h) * 0.93
		local a = t * turns * math.pi * 2
		local b = xmasBit(deco, { Name = "Bulb", Shape = Enum.PartType.Ball, Size = V(0.55, 0.55, 0.55),
			CFrame = treeCf * CF(math.cos(a) * rad, H * h, math.sin(a) * rad), Color = XMAS_LIGHT[i % #XMAS_LIGHT + 1], Material = Enum.Material.Neon })
		if bulbs then
			table.insert(bulbs, b)
		end
	end
	-- ดาวทองบนยอด (ป้ายรูปดาวหันหาผู้เล่นเสมอ) + แสง
	local top = (treeCf * CF(0, H + H * 0.022, 0)).Position
	local star = xmasBit(deco, { Name = "XmasStar", Shape = Enum.PartType.Ball, Size = V(1, 1, 1) * (H / 30), CFrame = CF(top), Color = C(255, 222, 90), Material = Enum.Material.Neon })
	local sg = Instance.new("BillboardGui")
	sg.Size = UDim2.fromScale(H / 5, H / 5)
	sg.LightInfluence = 0
	sg.MaxDistance = 500
	sg.Parent = star
	local st = Instance.new("TextLabel")
	st.Size = UDim2.fromScale(1, 1)
	st.BackgroundTransparency = 1
	st.Text = "⭐"
	st.TextScaled = true
	st.Parent = sg
	st:SetAttribute("NoTranslate", true)
	light(star, C(255, 214, 120), H * 0.8, 2)
	sparkleEmitter(C(255, 230, 130), 8, 0.9).Parent = star
	if opts.Glow ~= false then
		local cloud = xmasBit(deco, { Name = "XmasGlow", Size = V(W * 0.8, H * 0.7, W * 0.8), CFrame = treeCf * CF(0, H * 0.5, 0), Transparency = 1 })
		sparkleEmitter(ColorSequence.new({ ColorSequenceKeypoint.new(0, XMAS_LIGHT[1]), ColorSequenceKeypoint.new(0.5, XMAS_LIGHT[2]), ColorSequenceKeypoint.new(1, XMAS_LIGHT[3]) }), 14, 0.6).Parent = cloud
		light(cloud, C(255, 190, 140), H * 0.6, 1)
	end
	return tree, W
end

-- กล่องของขวัญ (ริบบิ้นไขว้ + โบว์)
local function xmasGift(parent, cf, s, col)
	xmasBit(parent, { Name = "Gift", Size = V(s, s, s), CFrame = cf * CF(0, s / 2, 0), Color = col[1], Material = Enum.Material.SmoothPlastic })
	xmasBit(parent, { Name = "Ribbon", Size = V(s * 0.2, s + 0.04, s + 0.04), CFrame = cf * CF(0, s / 2, 0), Color = col[2], Material = Enum.Material.SmoothPlastic })
	xmasBit(parent, { Name = "Ribbon", Size = V(s + 0.04, s + 0.04, s * 0.2), CFrame = cf * CF(0, s / 2, 0), Color = col[2], Material = Enum.Material.SmoothPlastic })
	for _, yaw in ipairs({ 45, -45 }) do
		xmasBit(parent, { Name = "Bow", Shape = Enum.PartType.Ball, Size = V(s * 0.45, s * 0.25, s * 0.25), CFrame = cf * CF(0, s + 0.08, 0) * ANG(0, math.rad(yaw), 0) * CF(s * 0.16, 0, 0),
			Color = col[2], Material = Enum.Material.SmoothPlastic })
	end
end

-- หิมะตกทั่วล็อบบี้: แผ่นล่องหนเหนือค่าย ปล่อยเกล็ดนุ่ม (ควันขาว) + เกล็ดวิบวับ ลงมาทั้งค่าย
local function lobbySnow(parent, cf, size)
	local sky = xmasBit(parent, { Name = "LobbySnow", Size = size, CFrame = cf, Transparency = 1 })
	local flake = Instance.new("ParticleEmitter")
	flake.Name = "Flakes"
	flake.Texture = "rbxasset://textures/particles/smoke_main.dds"
	flake.EmissionDirection = Enum.NormalId.Bottom
	flake.Rate = 110
	flake.Lifetime = NumberRange.new(26, 30)
	flake.Speed = NumberRange.new(1.4, 1.9)
	flake.SpreadAngle = Vector2.new(12, 12)
	flake.Acceleration = V(0.12, 0, 0.06)
	flake.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55, 0.25), NumberSequenceKeypoint.new(1, 0.45, 0.2) })
	flake.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.06, 0.05), NumberSequenceKeypoint.new(0.9, 0.1), NumberSequenceKeypoint.new(1, 1) })
	flake.Color = ColorSequence.new(C(255, 255, 255), C(225, 240, 255))
	flake.LightEmission = 0.35
	flake.LightInfluence = 0.4
	flake.Rotation = NumberRange.new(0, 360)
	flake.RotSpeed = NumberRange.new(-60, 60)
	flake.Parent = sky
	local glint = flake:Clone()
	glint.Name = "Glints"
	glint.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	glint.Rate = 14
	glint.Size = NumberSequence.new(0.7)
	glint.LightEmission = 1
	glint.Parent = sky
	return sky
end

local function xmasCorner(self, parent, base, cf, faceTo)
	local cfg = Config.Christmas
	if not (cfg and cfg.Enabled) then
		return
	end
	local m = Instance.new("Model")
	m.Name = "Christmas"
	m.Parent = parent
	local rng = Random.new(1225)
	local bulbs = {}
	-- frame หันหน้า (-Z) ไปทางจุดเกิด: ต้นไม้อยู่หลัง (+Z) ซานต้ายืนหน้า (-Z)
	local c = cf.Position
	local frame = CFrame.lookAt(c, V(faceTo.X, c.Y, faceTo.Z))
	local treeCf = frame * CF(0, 0, 6)
	local _, W = xmasTree(m, treeCf, XMAS_TREE_H, rng, bulbs)
	local santaCf = frame * CF(0, 0, 6 - W / 2 - 1.5) -- ยืนหน้าขอบพุ่มต้นไม้
	local santa = PropBuilder.Imported("XmasSanta", santaCf * ANG(0, math.rad(SANTA_YAW), 0), SANTA_H * 1.521 / 1.7, m, true)
	if not santa then
		warn("[AS] XmasSanta model missing (Import 3D 3D Model/lobby/พร้อมImport/XmasSanta.glb then tools/extract_imported.py)")
	end
	local deco = Instance.new("Folder")
	deco.Name = "LobbyDeco"
	deco.Parent = m
	-- กองของขวัญรอบโคนต้นใหญ่ (ด้านหน้า)
	local gi = 0
	for _, g in ipairs({ { -150, 1.0 }, { -115, 0.8 }, { -75, 1.15 }, { -40, 0.9 }, { 140, 0.85 }, { 100, 1.05 }, { 60, 0.75 }, { 20, 0.95 } }) do
		gi += 1
		local a = math.rad(g[1] + 90)
		local s = g[2] * 2.6
		local d = W * 0.3 + s * 0.5
		xmasGift(deco, treeCf * CF(math.cos(a) * d, 0, -math.abs(math.sin(a)) * d) * ANG(0, rng:NextNumber(-0.6, 0.6), 0), s, XMAS_GIFT[(gi - 1) % #XMAS_GIFT + 1])
	end
	-- กำแพงค่าย: หิมะเกาะบนกำแพง + ไฟสายห้อยโค้งด้านใน (กำแพงสูง 11 + ขอบ 0.8)
	local FX, FZ0, FZ1 = 120, -112, 104
	local WALL_TOP = 1 + 11 + 0.8
	local center = V(0, 0, (FZ0 + FZ1) / 2)
	for _, run in ipairs({ { -FX, FZ0, FX, FZ0 }, { FX, FZ0, FX, FZ1 }, { FX, FZ1, -FX, FZ1 }, { -FX, FZ1, -FX, FZ0 } }) do
		local a, b = V(run[1], 0, run[2]), V(run[3], 0, run[4])
		local len = (b - a).Magnitude
		local dir = (b - a).Unit
		local mid = (a + b) / 2
		local inward = (center - mid) * V(1, 0, 1)
		inward = inward.Unit
		local runCf = base * CFrame.lookAt(mid, mid + dir)
		xmasBit(deco, { Name = "WallSnow", Size = V(4.4, 0.45, len + 4), CFrame = runCf * CF(0, WALL_TOP + 0.2, 0), Color = C(248, 251, 255), Material = Enum.Material.Snow })
		local SPAN = 16
		local nSpan = math.floor(len / SPAN)
		for k = 0, nSpan - 1 do
			for j = 0, 7 do
				local t = j / 8
				local p = a + dir * (len * (k + t) / nSpan) + inward * 2.4
				local y = WALL_TOP - 0.6 - math.sin(t * math.pi) * 1.8
				xmasBit(deco, { Name = "WallBulb", Shape = Enum.PartType.Ball, Size = V(0.6, 0.6, 0.6), CFrame = base * CF(p.X, y, p.Z),
					Color = XMAS_LIGHT[(k * 8 + j) % #XMAS_LIGHT + 1], Material = Enum.Material.Neon })
			end
		end
	end
	-- หิมะเกาะพื้น = เปลี่ยนวัสดุ Terrain หญ้า -> หิมะ (ReplaceMaterial ไม่แตะรูปทรงพื้น -> แนบพื้นจริง ไม่ลอย ไม่นูน)
	--   หย่อมหิมะกระจายทั่วลาน + แนวหิมะตามโคนกำแพงด้านใน + รอบโคนต้นใหญ่ (เว้นวงแท่นประตูวาป)
	local terrain = Workspace.Terrain
	local function snowBox(x0, z0, x1, z1, mats)
		local p0 = (base * CF(math.min(x0, x1), -8, math.min(z0, z1))).Position
		local p1 = (base * CF(math.max(x0, x1), 6, math.max(z0, z1))).Position
		local region = Region3.new(p0, p1):ExpandToGrid(4)
		for _, mat in ipairs(mats or { Enum.Material.Grass }) do
			pcall(function()
				terrain:ReplaceMaterial(region, 4, mat, Enum.Material.Snow)
			end)
		end
	end
	local function snowBlob(x, z, r, mats)
		for _ = 1, 3 do
			local ox, oz = rng:NextNumber(-r * 0.5, r * 0.5), rng:NextNumber(-r * 0.5, r * 0.5)
			local hx, hz = rng:NextNumber(r * 0.35, r * 0.7), rng:NextNumber(r * 0.35, r * 0.7)
			snowBox(x + ox - hx, z + oz - hz, x + ox + hx, z + oz + hz, mats)
		end
	end
	for _, run in ipairs({ { -FX, FZ0, FX, FZ0 }, { FX, FZ0, FX, FZ1 }, { FX, FZ1, -FX, FZ1 }, { -FX, FZ1, -FX, FZ0 } }) do
		local a, b = V(run[1], 0, run[2]), V(run[3], 0, run[4])
		local len = (b - a).Magnitude
		local dir = (b - a).Unit
		local inward = ((center - (a + b) / 2) * V(1, 0, 1)).Unit
		for k = 0, math.floor(len / 8) do
			local p = a + dir * (k * 8) + inward * rng:NextNumber(3, 7)
			snowBlob(p.X, p.Z, rng:NextNumber(5, 9))
		end
	end
	local GX, GZ = 52, 8
	local placed = 0
	for _ = 1, 400 do
		if placed >= 55 then
			break
		end
		local x, z = rng:NextNumber(-FX + 8, FX - 8), rng:NextNumber(FZ0 + 8, FZ1 - 8)
		local dg = (V(x, 0, z) - V(GX, 0, GZ)).Magnitude
		if dg > 26 and not (dg > 32 and dg < 62) then
			placed += 1
			snowBlob(x, z, rng:NextNumber(6, 12))
		end
	end
	local tp = base:PointToObjectSpace(treeCf.Position)
	for k = 1, 8 do
		local a = k / 8 * math.pi * 2
		snowBlob(tp.X + math.cos(a) * W * 0.4, tp.Z + math.sin(a) * W * 0.4, 6, { Enum.Material.Grass, Enum.Material.Cobblestone })
	end
	-- หิมะตกทั่วค่าย
	lobbySnow(m, base * CF(0, 48, (FZ0 + FZ1) / 2), V(FX * 2 + 30, 1, FZ1 - FZ0 + 30))
	-- ไฟต้นไม้กระพริบ: สลับสว่าง/หรี่ทีละกลุ่ม (ทุก 0.8 วิ)
	task.spawn(function()
		local tick = 0
		while m.Parent do
			tick += 1
			for i, b in ipairs(bulbs) do
				local dim = (i + tick) % 3 == 0
				if (b.Transparency > 0) ~= dim then
					b.Transparency = dim and 0.65 or 0
				end
			end
			task.wait(1.4)
		end
	end)
	-- จุดกดรับของขวัญ (ตัวซานต้า · ถ้าโมเดลยังไม่มีก็ยังกดได้ที่จุดเดิม)
	local anchor = P(m, { Name = "SantaPrompt", Size = V(5, SANTA_H, 5), CFrame = santaCf * CF(0, SANTA_H / 2, 0), Transparency = 1, CanCollide = false, CanQuery = false })
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromScale(14, 4)
	bb.StudsOffset = V(0, SANTA_H / 2 + 3, 0)
	bb.MaxDistance = 140
	bb.LightInfluence = 0
	bb.Parent = anchor
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 0.6)
	t.BackgroundTransparency = 1
	t.Text = "Merry Christmas! 🎅"
	t.TextScaled = true
	t.Font = Enum.Font.GothamBlack
	t.TextColor3 = C(255, 96, 96)
	t.Parent = bb
	local s1 = Instance.new("UIStroke")
	s1.Thickness, s1.Color, s1.Parent = 2.5, C(255, 255, 255), t
	local t2 = Instance.new("TextLabel")
	t2.Size = UDim2.fromScale(1, 0.38)
	t2.Position = UDim2.fromScale(0, 0.62)
	t2.BackgroundTransparency = 1
	t2.Text = string.format("- Free %d-%d Ruby every day -", cfg.Min or 2, cfg.Max or 5)
	t2.TextScaled = true
	t2.Font = Enum.Font.GothamBold
	t2.TextColor3 = C(255, 255, 255)
	t2.Parent = bb
	local s2 = Instance.new("UIStroke")
	s2.Thickness, s2.Color, s2.Parent = 2, C(20, 90, 40), t2
	prompt(anchor, "Claim Gift", "Santa", Enum.KeyCode.E, 14).Triggered:Connect(function(p)
		local n = self.ctx.Services.DataService:ClaimSanta(p)
		if n then
			self.ctx.Remotes.Get("Cinematic"):FireClient(p, "Purchased", { Kind = "Santa", Diamonds = n })
		end
	end)
	return m
end

-- หม้อรางวัลประจำวัน (หม้อดำ น้ำเขียวเรืองแสง)
-- ป้ายโค้ดเล็ก ๆ ข้างจุดเกิด: โค้ดที่ตั้ง Sign ไว้ใน Codes.lua (เรียงตามเลข · หมดอายุไม่ขึ้น)
local function codesSign(parent, cf, faceTo)
	local ok, Codes = pcall(require, script.Parent:WaitForChild("Codes"))
	if not ok then
		return
	end
	local list = {}
	for code, info in pairs(Codes) do
		if info.Sign and not (info.Expires and os.time() >= info.Expires) and not (info.Starts and os.time() < info.Starts) then
			table.insert(list, { code, info })
		end
	end
	table.sort(list, function(a, b)
		return a[2].Sign < b[2].Sign
	end)
	if #list == 0 then
		return
	end
	-- ธีมฤดูหนาว/คริสต์มาส (เข้ากับล็อบบี้หิมะ + ไฟประดับ): เสาลายลูกกวาด · หิมะบนหลังคา · ไฟประดับ · กล่องของขวัญ
	local at = CFrame.lookAt(cf.Position, Vector3.new(faceTo.X, cf.Position.Y, faceTo.Z))
	local W, H = 12, 2.9 + #list * 1.25
	local postH = 3.2
	local RED, WHITE = C(214, 40, 44), C(250, 246, 240)
	for _, x in ipairs({ -W / 2 + 0.45, W / 2 - 0.45 }) do
		local n = math.ceil((postH + H) / 0.7)
		for k = 0, n - 1 do
			local y = k * 0.7 + 0.35
			cyl(parent, 0.72, 0.55, at * CF(x, y, 0.15), k % 2 == 0 and RED or WHITE, Enum.Material.SmoothPlastic)
		end
		P(parent, { Shape = Enum.PartType.Ball, Size = V(0.8, 0.8, 0.8), CFrame = at * CF(x, n * 0.7 + 0.25, 0.15), Color = C(255, 205, 70), Material = Enum.Material.Neon, CanCollide = false })
	end
	-- ป้ายไม้ + กรอบไม้เข้ม
	local board = P(parent, { Name = "CodesSign", Size = V(W, H, 0.35), CFrame = at * CF(0, postH + H / 2, 0), Color = C(74, 46, 28), Material = Enum.Material.WoodPlanks })
	for _, e in ipairs({ { 0, H / 2, W + 0.3, 0.3 }, { 0, -H / 2, W + 0.3, 0.3 } }) do
		P(parent, { Size = V(e[3], e[4], 0.5), CFrame = at * CF(e[1], postH + H / 2 + e[2], 0), Color = C(110, 66, 36), Material = Enum.Material.Wood })
	end
	-- หลังคา + หิมะ
	P(parent, { ClassName = "WedgePart", Size = V(W + 1.2, 0.8, 1.1), CFrame = at * CF(0, postH + H + 0.55, 0), Color = C(120, 40, 36), Material = Enum.Material.WoodPlanks })
	P(parent, { Size = V(W + 1.3, 0.35, 1.25), CFrame = at * CF(0, postH + H + 1.02, 0.02), Color = WHITE, Material = Enum.Material.Snow })
	for k = -2, 2 do
		P(parent, { Shape = Enum.PartType.Ball, Size = V(1.1, 0.6, 1.1), CFrame = at * CF(k * (W / 5), postH + H + 1.15, 0), Color = WHITE, Material = Enum.Material.Snow, CanCollide = false })
	end
	-- ไฟประดับตามขอบบน (สลับสี)
	local BULB = { C(255, 70, 70), C(80, 230, 110), C(255, 210, 70), C(90, 170, 255) }
	local nb = 9
	for k = 0, nb - 1 do
		local x = -W / 2 + 0.6 + k * (W - 1.2) / (nb - 1)
		local sag = math.sin(k / (nb - 1) * math.pi) * 0.25
		local bulb = P(parent, { Shape = Enum.PartType.Ball, Size = V(0.32, 0.42, 0.32), CFrame = at * CF(x, postH + H - 0.05 - sag, -0.32), Color = BULB[k % 4 + 1], Material = Enum.Material.Neon, CanCollide = false })
		if k % 3 == 1 then
			light(bulb, BULB[k % 4 + 1], 6, 0.7)
		end
	end
	-- กล่องของขวัญที่ฐานเสา
	for _, g in ipairs({ { -W / 2 - 0.3, 1.1, C(200, 40, 50), C(255, 220, 80) }, { -W / 2 + 0.9, 0.8, C(40, 140, 70), C(250, 250, 250) }, { W / 2 + 0.2, 1.0, C(60, 110, 210), C(255, 80, 80) } }) do
		local cf0 = at * CF(g[1], g[2] / 2, -0.9) * ANG(0, (g[1] % 1) * 0.6, 0)
		P(parent, { Size = V(g[2], g[2], g[2]), CFrame = cf0, Color = g[3], Material = Enum.Material.SmoothPlastic })
		P(parent, { Size = V(g[2] + 0.04, g[2] + 0.04, 0.18), CFrame = cf0, Color = g[4], Material = Enum.Material.SmoothPlastic, CanCollide = false })
		P(parent, { Size = V(0.18, g[2] + 0.04, g[2] + 0.04), CFrame = cf0, Color = g[4], Material = Enum.Material.SmoothPlastic, CanCollide = false })
	end
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 50
	sg.LightInfluence = 0.15
	sg.Parent = board
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 10), UDim.new(0, 22), UDim.new(0, 22)
	pad.Parent = sg
	local lay = Instance.new("UIListLayout")
	lay.SortOrder = Enum.SortOrder.LayoutOrder
	lay.HorizontalAlignment = Enum.HorizontalAlignment.Center
	lay.Padding = UDim.new(0, 8)
	lay.Parent = sg
	local function text(parent2, props)
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.TextScaled = true
		t.Font = Enum.Font.FredokaOne
		for k, v in pairs(props) do
			t[k] = v
		end
		local st = Instance.new("UIStroke")
		st.Color, st.Thickness, st.Parent = C(30, 14, 6), 2, t
		t.Parent = parent2
		return t
	end
	-- หัวป้าย: ริบบิ้นแดง
	local head = Instance.new("Frame")
	head.LayoutOrder = 0
	head.Size = UDim2.new(0.62, 0, 0, 58)
	head.BackgroundColor3 = C(190, 30, 40)
	head.Parent = sg
	local hc = Instance.new("UICorner")
	hc.CornerRadius = UDim.new(0, 12)
	hc.Parent = head
	local hs = Instance.new("UIStroke")
	hs.Color, hs.Thickness, hs.Parent = C(255, 210, 80), 3, head
	text(head, { Size = UDim2.fromScale(1, 0.9), Position = UDim2.fromScale(0, 0.05), Text = "🎁 CODES 🎄", TextColor3 = C(255, 236, 150) })
	-- แถวโค้ด: ตั๋วสลับเขียว/แดง · ซ้าย = โค้ด · ขวา = รางวัล
	local ROW = { C(26, 92, 52), C(150, 32, 40) }
	for i, e in ipairs(list) do
		local row = Instance.new("Frame")
		row.LayoutOrder = i
		row.Size = UDim2.new(1, 0, 0, 52)
		row.BackgroundColor3 = ROW[(i - 1) % 2 + 1]
		row.Parent = sg
		local rc = Instance.new("UICorner")
		rc.CornerRadius = UDim.new(0, 10)
		rc.Parent = row
		local rs = Instance.new("UIStroke")
		rs.Color, rs.Thickness, rs.Transparency, rs.Parent = C(255, 240, 210), 2, 0.35, row
		local code = text(row, { Size = UDim2.new(0.66, -14, 0.78, 0), Position = UDim2.new(0, 14, 0.11, 0), Text = e[1], TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C(255, 255, 255), Font = Enum.Font.GothamBlack })
		code:SetAttribute("NoTranslate", true)
		code.AutoLocalize = false -- ตัวโค้ดห้ามแปล
		local gift = text(row, { Size = UDim2.new(0.34, -26, 0.78, 0), Position = UDim2.new(0.66, 0, 0.11, 0), Text = "+" .. e[2].Ruby .. " ♦️", TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = C(255, 214, 90) })
		gift:SetAttribute("NoTranslate", true)
		gift.AutoLocalize = false
	end
	text(sg, { LayoutOrder = #list + 1, Size = UDim2.new(1, 0, 0, 34), Text = "Redeem: Quests > Codes", TextColor3 = C(170, 235, 255), Font = Enum.Font.GothamBold })
end

local function dailyCauldron(self, parent, cf)
	-- โมเดลบ่อทับทิม (Import 3D ชื่อ RubyWell) แทนหม้อ · ไม่มีโมเดล = หม้อเดิม
	local well = PropBuilder.Imported("RubyWell", cf * ANG(0, math.pi, 0), 12, parent, true) -- หมุนกลับให้ด้านหน้าหันเข้าหาลาน · ชนได้ (ไม่เดินทะลุ)
	local pot
	if well then
		pot = P(parent, { Name = "WellAnchor", Size = V(6, 6, 6), CFrame = cf * CF(0, 3, 0), Transparency = 1, CanCollide = false, CanQuery = false })
		light(pot, C(255, 90, 130), 18, 1.4)
	else
	for i = 0, 2 do
		local a = i / 3 * math.pi * 2
		P(parent, { Size = V(0.6, 3, 0.6), CFrame = cf * CF(math.cos(a) * 3, 1.4, math.sin(a) * 3) * ANG(math.sin(a) * 0.3, 0, -math.cos(a) * 0.3), Color = C(30, 30, 34), Material = Enum.Material.Metal })
	end
	pot = cyl(parent, 4, 7.5, cf * CF(0, 4, 0), C(32, 32, 36), Enum.Material.Metal)
	P(parent, { Shape = Enum.PartType.Ball, Size = V(7.8, 4, 7.8), CFrame = cf * CF(0, 2.6, 0), Color = C(32, 32, 36), Material = Enum.Material.Metal })
	cyl(parent, 0.6, 8.2, cf * CF(0, 6, 0), C(46, 46, 52), Enum.Material.Metal)
	local liquid = P(parent, { Shape = Enum.PartType.Cylinder, Size = V(0.3, 7, 7), CFrame = cf * CF(0, 5.9, 0) * ANG(0, 0, math.pi / 2), Color = C(90, 255, 110), Material = Enum.Material.Neon, CanCollide = false })
	light(liquid, C(90, 255, 120), 22, 2.6)
	local bubbles = Instance.new("ParticleEmitter")
	bubbles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	bubbles.Rate = 14
	bubbles.Lifetime = NumberRange.new(0.8, 1.6)
	bubbles.Speed = NumberRange.new(1, 3)
	bubbles.SpreadAngle = Vector2.new(20, 20)
	bubbles.LightEmission = 1
	bubbles.Size = NumberSequence.new(0.6, 0)
	bubbles.Color = ColorSequence.new(C(150, 255, 150))
	bubbles.EmissionDirection = Enum.NormalId.Right
	bubbles.Parent = liquid
	-- ไฟใต้หม้อ
	local under = P(parent, { Size = V(1, 1, 1), CFrame = cf * CF(0, 0.6, 0), Transparency = 1, CanCollide = false })
	fireOn(under, 3)
	for i = 0, 3 do
		cyl(parent, 4, 0.8, cf * CF(0, 0.5, 0) * ANG(0, i * math.pi / 4, 0) * ANG(0, 0, -math.pi / 2), C(90, 64, 44), Enum.Material.Wood)
	end
	end
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromScale(15, 4.4)
	bb.StudsOffset = V(0, 9, 0)
	bb.MaxDistance = 160
	bb.LightInfluence = 0
	bb.Parent = pot
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 0.6)
	t.BackgroundTransparency = 1
	t.Text = "Daily Reward ♦️"
	t.TextScaled = true
	t.Font = Enum.Font.GothamBlack
	t.TextColor3 = C(130, 255, 120)
	t.Parent = bb
	local s1 = Instance.new("UIStroke")
	s1.Thickness, s1.Parent = 2.5, t
	local t2 = Instance.new("TextLabel")
	t2.Size = UDim2.fromScale(1, 0.38)
	t2.Position = UDim2.fromScale(0, 0.62)
	t2.BackgroundTransparency = 1
	t2.Text = "- Free Ruby every day -"
	t2.TextScaled = true
	t2.Font = Enum.Font.GothamBold
	t2.TextColor3 = C(255, 255, 255)
	t2.Parent = bb
	local s2 = Instance.new("UIStroke")
	s2.Thickness, s2.Parent = 2, t2
	prompt(pot, "Claim Daily Reward", "Magic Cauldron", Enum.KeyCode.E, 14).Triggered:Connect(function(p)
		self.ctx.Services.DataService:ClaimDaily(p)
	end)
end

-- ประตูมิติ (โมเดลหินจาก tools/lobby_art.py) -> ใส่ไฟ อนุภาค ป้าย 0/4 กลางม่าน เลขบนพื้น และโซนยืน
local PORTAL_IDLE, PORTAL_VEIL, PORTAL_GO, PORTAL_GO_VEIL = C(70, 230, 255), C(30, 190, 255), C(110, 245, 140), C(80, 230, 130)
local function portalHook(art, parent, i)
	local center = art:FindFirstChild("PortalCenter" .. i, true)
	local ring = art:FindFirstChild("PortalRing" .. i, true)
	local veil = art:FindFirstChild("PortalVeil" .. i, true)
	if not (center and ring and veil) then
		return nil
	end
	-- เลขประตูกลางลาน
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Top
	sg.PixelsPerStud = 30
	sg.LightInfluence = 0
	sg.Parent = center
	local num = Instance.new("TextLabel")
	num.Size = UDim2.fromScale(0.8, 0.8)
	num.Position = UDim2.fromScale(0.1, 0.1)
	num.BackgroundTransparency = 1
	num.Font = Enum.Font.FredokaOne
	num.TextScaled = true
	num.Text = tostring(i)
	num.TextColor3 = C(235, 252, 255)
	num.Parent = sg
	local ns = Instance.new("UIStroke")
	ns.Thickness = 5
	ns.Color = C(10, 60, 90)
	ns.Parent = num
	-- แสงม่าน + ประกายลอยออกจากม่าน
	local glow = light(veil, PORTAL_VEIL, 26, 2.2)
	local att = Instance.new("Attachment")
	att.Parent = veil
	local motes = Instance.new("ParticleEmitter")
	motes.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	motes.Shape = Enum.ParticleEmitterShape.Disc
	motes.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	motes.Rate = 8
	motes.Lifetime = NumberRange.new(1.5, 3)
	motes.Speed = NumberRange.new(1, 3)
	motes.SpreadAngle = Vector2.new(40, 40)
	motes.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.45), NumberSequenceKeypoint.new(1, 0) })
	motes.LightEmission = 1
	motes.Color = ColorSequence.new(C(190, 245, 255))
	motes.Parent = att
	for _, tag in ipairs({ "L", "R" }) do
		local lamp = art:FindFirstChild("PortalBrazier" .. i .. tag, true)
		if lamp then
			spiritFlame(lamp, 0.75)
		end
	end
	-- ป้ายกลางม่าน (ตัวหนังสือขาวขอบเข้ม แบบภาพต้นแบบ)
	-- ป้ายลอยหน้าม่าน (เดิมจมอยู่ในม่าน/โดนเสาบัง = เห็นแค่ครึ่ง ๆ "4 / pad to start")
	local toPad = (center.Position - veil.Position) * V(1, 0, 1)
	toPad = toPad.Magnitude > 0.1 and toPad.Unit or veil.CFrame.LookVector
	local anchor = Instance.new("Attachment")
	anchor.Name = "PortalLabelAnchor"
	anchor.Parent = veil
	anchor.WorldPosition = veil.Position + toPad * 3.5
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromScale(9, 4)
	bb.MaxDistance = 140
	bb.LightInfluence = 0
	bb.AlwaysOnTop = true -- ไม่โดนเสา/ม่าน/ต้นไม้บัง
	bb.Adornee = anchor
	bb.Parent = veil
	local function line(y, h, txt, font)
		local t = Instance.new("TextLabel")
		t.Position = UDim2.fromScale(0, y)
		t.Size = UDim2.fromScale(1, h)
		t.BackgroundTransparency = 1
		t.Text = txt
		t.TextScaled = true
		t.Font = font
		t.TextColor3 = C(255, 255, 255)
		t.Parent = bb
		local st = Instance.new("UIStroke")
		st.Thickness = 3
		st.Color = C(8, 40, 70)
		st.Parent = t
		return t
	end
	local count = line(0.0, 0.5, "0/4", Enum.Font.FredokaOne)
	local sub = line(0.52, 0.24, "Step on the pad to start", Enum.Font.GothamBold)
	local names = line(0.78, 0.2, "", Enum.Font.GothamBold)
	names.TextColor3 = C(170, 245, 255)
	-- วงฟ้าเรืองแสงบนลานหน้าประตู (เขตยืนรอ เห็นชัดว่าใครอยู่ในวง แบบเกมเอาชีวิตรอดซอมบี้) + ประกายลอยขึ้นจากวง
	local cp = center.Position
	local disc = P(parent, { Name = "PortalZone" .. i, Shape = Enum.PartType.Cylinder, Size = V(0.06, 19.6, 19.6), CFrame = CF(cp.X, cp.Y + 0.02, cp.Z) * ANG(0, 0, math.pi / 2),
		Color = PORTAL_IDLE, Material = Enum.Material.Neon, Transparency = 0.62, CanCollide = false, CanQuery = false, CastShadow = false })
	local edge = ring -- ขอบวงเรืองแสงรอบลาน (จากโมเดล)
	TweenService:Create(disc, TweenInfo.new(1.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Transparency = 0.8 }):Play()
	local rise = Instance.new("ParticleEmitter")
	rise.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	rise.Shape = Enum.ParticleEmitterShape.Disc
	rise.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	rise.EmissionDirection = Enum.NormalId.Right -- แกนกระบอก = ขึ้นด้านบน
	rise.Rate = 10
	rise.Lifetime = NumberRange.new(1.6, 2.6)
	rise.Speed = NumberRange.new(2.5, 4.5)
	rise.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.4), NumberSequenceKeypoint.new(1, 0) })
	rise.LightEmission = 1
	rise.Color = ColorSequence.new(C(170, 245, 255))
	rise.Parent = disc
	local zone = P(parent, { Name = "MatchBox" .. i, Size = V(21, 12, 21), CFrame = CF(cp.X, cp.Y + 5, cp.Z), Transparency = 1, CanCollide = false, CanQuery = false })
	zone:SetAttribute("PadIndex", i)
	zone:SetAttribute("Size", 4)
	zone:SetAttribute("Count", 0)
	zone:SetAttribute("Countdown", -1)
	return { Index = i, Zone = zone, Size = 4, Text = count, Sub = sub, Names = names, Countdown = nil, Pad = veil, Ring = ring, Disc = disc, Edge = edge, Rise = rise, Runes = {}, Pillar = glow, Motes = motes }
end

---------------------------------------------------------------- สร้างล็อบบี้: ป่าโบราณศักดิ์สิทธิ์ (ประตูมิติหินโบราณ 4 ประตู + ซากรูน + ป่าดิบ + น้ำตก)
-- ฉากหิน/ต้นไม้/พืชทั้งหมดมาจาก ServerStorage.LobbyArt.LobbyRuins (สร้างด้วย tools/lobby_art.py) · ที่นี่ใส่ของที่ใช้งานได้ + ไฟ/อนุภาค
function LobbyService:Build()
	local old = Workspace:FindFirstChild("Lobby")
	if old then
		old:Destroy()
	end
	local m = Instance.new("Model")
	m.Name = "Lobby"
	local base = CF(self.Position)
	m.WorldPivot = base
	local rng = Random.new(2024)
	-- หินใต้เกาะ (พื้นหญ้าด้านบน = Terrain ด้านล่าง)
	cyl(m, 8, 560, base * CF(0, -4, 0), C(96, 80, 60), Enum.Material.Ground)
	for i = 1, 5 do
		cyl(m, 16, 560 - i * 90, base * CF(0, -8 - i * 14, 0), C(60 - i * 5, 64 - i * 5, 60 - i * 5), Enum.Material.Rock)
	end

	local FX, FZ0, FZ1 = 120, -112, 104 -- ขอบค่าย (กำแพงหินพังในฉาก + กำแพงล่องหนกันตก)
	local deco = Instance.new("Folder")
	deco.Name = "Decor"
	deco.Parent = m

	------------------------------------------------ ฉากหลักจากโมเดล
	local art
	local src = ServerStorage:FindFirstChild("LobbyArt")
	src = src and src:FindFirstChild("LobbyRuins")
	if src then
		art = src:Clone()
		local origin = art:FindFirstChild("Origin")
		if origin then
			art.PrimaryPart = origin -- จุด 0,0,0 ของฉาก = จุดกลางล็อบบี้ (กันโมเดลเลื่อน/จมจากจุดหมุนกลางกล่อง)
		end
		art:PivotTo(base)
		art.Parent = m
		for _, d in ipairs(art:GetDescendants()) do
			if d:IsA("BasePart") then
				if d.Name == "CrystalLamp" then
					spiritFlame(d, 1)
				elseif d.Name == "WaterfallFoam" then
					local mist = Instance.new("ParticleEmitter")
					mist.Texture = "rbxasset://textures/particles/smoke_main.dds"
					mist.Rate = 14
					mist.Lifetime = NumberRange.new(2, 3.5)
					mist.Speed = NumberRange.new(2, 5)
					mist.SpreadAngle = Vector2.new(60, 60)
					mist.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 9) })
					mist.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
					mist.Color = ColorSequence.new(C(235, 248, 255))
					mist.Parent = d
				end
			end
		end
		local campSign = art:FindFirstChild("CampSign", true)
		if campSign then
			-- ป้ายไม้แขวนใต้คานซุ้ม (สไตล์ป้ายแคมป์ 99 Nights) แทนแผ่นหินเดิม: ซ่อนแผ่นหิน + เถาวัลย์ที่ห้อยบังตัวหนังสือ
			local sp = campSign.Position
			for _, d in ipairs(art:GetDescendants()) do
				if d:IsA("BasePart") then
					local o = d.Position - sp
					if d == campSign or (math.abs(o.X) < 12 and o.Y > -4.5 and o.Y < 2.6 and math.abs(o.Z) < 3) then
						d.Transparency, d.CanCollide, d.CanQuery = 1, false, false
					end
				end
			end
			local sc = CF(sp.X, sp.Y - 0.3, sp.Z)
			local WOOD, LOG, ROPE = C(158, 104, 62), C(92, 60, 38), C(196, 168, 120)
			local board = P(deco, { Name = "CampSignBoard", Size = V(22, 5, 0.6), CFrame = sc, Color = WOOD, Material = Enum.Material.WoodPlanks })
			for _, y in ipairs({ -2.7, 2.7 }) do
				P(deco, { Size = V(23.4, 0.6, 0.9), CFrame = sc * CF(0, y, 0), Color = LOG, Material = Enum.Material.Wood })
			end
			for _, x in ipairs({ -11.4, 11.4 }) do
				P(deco, { Size = V(0.6, 6, 0.9), CFrame = sc * CF(x, 0, 0), Color = LOG, Material = Enum.Material.Wood })
				P(deco, { Size = V(0.25, 1.4, 0.25), CFrame = sc * CF(x * 0.8, 3.6, 0), Color = ROPE, Material = Enum.Material.Fabric, CanCollide = false })
			end
			for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
				local sg = Instance.new("SurfaceGui")
				sg.Face = face
				sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
				sg.PixelsPerStud = 40
				sg.Parent = board
				local title = Instance.new("TextLabel")
				-- ตัวอักษรบรรทัดเดียว (ไม่ตัดขึ้นบรรทัดใหม่) อยู่กลางป้าย เว้นขอบที่เสาซุ้มบัง
				title.Size = UDim2.fromScale(0.72, 0.5)
				title.Position = UDim2.fromScale(0.14, 0.1)
				title.TextWrapped = false
				title.BackgroundTransparency = 1
				title.Text = "109 NIGHTS"
				title.TextScaled = true
				title.Font = Enum.Font.FredokaOne
				title.TextColor3 = C(255, 236, 190)
				title.Parent = sg
				local st = Instance.new("UIStroke")
				st.Color, st.Thickness, st.Parent = C(58, 32, 16), 3, title
				local sub = Instance.new("TextLabel")
				sub.Size = UDim2.fromScale(0.56, 0.2)
				sub.Position = UDim2.fromScale(0.22, 0.66)
				sub.TextWrapped = false
				sub.BackgroundTransparency = 1
				sub.Text = "~ THE MYSTERIOUS PORTAL ~"
				sub.TextScaled = true
				sub.Font = Enum.Font.FredokaOne
				sub.TextColor3 = C(255, 200, 110)
				sub.Parent = sg
				local st2 = Instance.new("UIStroke")
				st2.Color, st2.Thickness, st2.Parent = C(58, 32, 16), 2, sub
			end
		end
		local groveSign = art:FindFirstChild("GroveSign", true)
		local signModel = groveSign and PropBuilder.Imported("LobbySign", CFrame.new(groveSign.Position.X, base.Y + 1, groveSign.Position.Z) * groveSign.CFrame.Rotation, 10.5, m, true) -- ชนได้ (ไม่เดินทะลุ)
		if signModel then
			-- ซ่อนป้ายหินเดิม + ฐานหิน
			local gp = groveSign.Position
			for _, d in ipairs(art:GetDescendants()) do
				if d:IsA("BasePart") and ((d.Position - gp) * V(1, 0, 1)).Magnitude < 4.2 and d.Position.Y < gp.Y + 3 then
					d.Transparency, d.CanCollide, d.CanQuery = 1, false, false
				end
			end
		elseif groveSign then
			for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
				local t = label(groveSign, face, "⚔ Walk through the portal to start the game", C(150, 240, 255), Enum.Font.GothamBlack)
				local st = Instance.new("UIStroke")
				st.Color, st.Thickness, st.Parent = C(8, 40, 60), 2, t
			end
		end
	else
		warn("[AS] ServerStorage.LobbyArt.LobbyRuins not found (run python tools/lobby_art.py then rebuild)")
	end
	-- กำแพงหินรอบค่าย (มองเห็นจริง สูง 11) + กำแพงล่องหนสูง 300 ทับอีกชั้น -> ปีน/กระโดดออกนอกค่ายไม่ได้ (กันตกแมพ)
	local walls = Instance.new("Folder")
	walls.Name = "CampWall"
	walls.Parent = m
	local WALL_H, WALL_T = 11, 3
	local STONE, STONE2, CAP = C(112, 108, 100), C(96, 92, 86), C(132, 128, 118)
	local function wallRun(x0, z0, x1, z1)
		local a, b = V(x0, 0, z0), V(x1, 0, z1)
		local len = (b - a).Magnitude
		local dir = (b - a).Unit
		local n = math.max(1, math.floor(len / 20 + 0.5))
		for k = 0, n - 1 do
			local p0, p1 = a + dir * (len * k / n), a + dir * (len * (k + 1) / n)
			local mid = (p0 + p1) / 2
			local cf = base * CFrame.lookAt(mid, mid + dir) -- แกน Z ตามแนวกำแพง
			P(walls, { Name = "Wall", Size = V(WALL_T, WALL_H, (p1 - p0).Magnitude + 0.1), CFrame = cf * CF(0, 1 + WALL_H / 2, 0),
				Color = (k % 2 == 0) and STONE or STONE2, Material = Enum.Material.Cobblestone })
			P(walls, { Name = "WallCap", Size = V(WALL_T + 1, 0.8, (p1 - p0).Magnitude + 0.1), CFrame = cf * CF(0, 1 + WALL_H + 0.4, 0), Color = CAP, Material = Enum.Material.Slate })
			-- เสาหินทุกช่วง
			local post = base * CF(p0.X, 0, p0.Z)
			P(walls, { Name = "WallPost", Size = V(WALL_T + 2, WALL_H + 3, WALL_T + 2), CFrame = post * CF(0, 1 + (WALL_H + 3) / 2, 0), Color = STONE2, Material = Enum.Material.Slate })
		end
		local mid = (a + b) / 2
		P(m, { Name = "Boundary", Size = V(4, 300, len + 8), CFrame = base * CFrame.lookAt(mid, mid + dir) * CF(0, 150, 0), Transparency = 1, CanQuery = false })
	end
	wallRun(-FX, FZ0, FX, FZ0)
	wallRun(FX, FZ0, FX, FZ1)
	wallRun(FX, FZ1, -FX, FZ1)
	wallRun(-FX, FZ1, -FX, FZ0)
	for _, c in ipairs({ { -FX, FZ0 }, { FX, FZ0 }, { FX, FZ1 }, { -FX, FZ1 } }) do
		P(walls, { Name = "WallPost", Size = V(WALL_T + 3, WALL_H + 5, WALL_T + 3), CFrame = base * CF(c[1], 1 + (WALL_H + 5) / 2, c[2]), Color = STONE2, Material = Enum.Material.Slate })
	end
	-- เพดานล่องหนกันกระโดดจากหลังคาออกไป (สูงเกินที่ผู้เล่นจะไปถึง)
	P(m, { Name = "Boundary", Size = V(FX * 2 + 20, 4, FZ1 - FZ0 + 20), CFrame = base * CF(0, 300, (FZ0 + FZ1) / 2), Transparency = 1, CanQuery = false })

	------------------------------------------------ พื้น Terrain: หญ้าจริง (มีใบหญ้าขึ้น) + ทางหินปูถนน/ลานหิน
	local terrain = Workspace.Terrain
	local GX, GZ, GR = 52, 8, 50 -- ลานประตูมิติ (ตรงกับ tools/lobby_art.py)
	-- ดินหนา 3 ช่อง (ชั้นเดียวบางๆ มีอากาศใต้ล่าง Terrain จะวาดผิวโป่งขึ้น ~2 stud -> ของทั้งล็อบบี้ดูจม)
	terrain:FillCylinder(base * CF(0, -5, 0), 12, 278, Enum.Material.Ground)
	terrain:FillCylinder(base * CF(0, -1, 0), 4, 278, Enum.Material.Grass)
	-- พื้นกันตกล่องหน (ใต้ผิวหญ้านิดเดียว) เผื่อ Terrain ยังสตรีมมาไม่ถึงเครื่องผู้เล่น
	P(m, { Name = "SafetyFloor", Shape = Enum.PartType.Cylinder, Size = V(1, 556, 556), CFrame = base * CF(0, 0.4, 0) * ANG(0, 0, math.pi / 2), Transparency = 1, CanQuery = false })
	local function road(x0, z0, x1, z1, w, mat)
		local a, b = Vector3.new(x0, 0, z0), Vector3.new(x1, 0, z1)
		local mid = (a + b) / 2
		terrain:FillBlock(base * CFrame.lookAt(mid + Vector3.new(0, -1, 0), b + Vector3.new(0, -1, 0)), V(w, 4, (b - a).Magnitude + w * 0.5), mat or Enum.Material.Cobblestone)
	end
	local function plaza(x, z, r, mat)
		terrain:FillCylinder(base * CF(x, -1, z), 4, r, mat or Enum.Material.Cobblestone)
	end
	plaza(0, 88, 15)
	road(0, 76, 0, -30, 10)
	plaza(0, -34, 12)
	road(-86, 44, GX - 18, 44, 9)
	road(-42, 44, -42, -8, 8)
	plaza(-42, -16, 10)
	road(-42, 6, -76, 6, 7)
	plaza(-78, 6, 9)
	road(-62, 44, -62, 64, 6)
	plaza(-62, 74, 11)
	plaza(GX, GZ, 19)
	for _, ad in ipairs({ -60, -20, 20, 60 }) do
		local a = math.rad(ad)
		road(GX + math.cos(a) * 16, GZ + math.sin(a) * 16, GX + math.cos(a) * (GR - 10), GZ + math.sin(a) * (GR - 10), 7)
	end
	-- ล้าง Terrain ทุกช่องที่สูงกว่าผิวพื้น ด้วย FillRegion (ทั้งช่อง voxel พอดีกริด)
	-- FillBlock/FillCylinder ที่ขอบตรงเส้นกริดจะเหลือช่องบนครึ่งๆ -> ผิวหญ้านูนขึ้นมา ~2 stud ทำให้ของทั้งล็อบบี้ดูจม
	local top = base.Y + 1
	local p0 = Vector3.new(base.X - 300, top, base.Z - 300)
	local p1 = Vector3.new(base.X + 300, top + 32, base.Z + 300)
	terrain:FillRegion(Region3.new(p0, p1):ExpandToGrid(4), 4, Enum.Material.Air)

	------------------------------------------------ ต้นไม้/พุ่มไม้/เฟิร์น/หิน/เห็ด = โมเดลเมชชุดเดียวกับในแมพ (ไม่ใช่ลูกบอล)
	local veg = Instance.new("Folder")
	veg.Name = "Vegetation"
	veg.Parent = m
	local function plant(kind, x, z, scale)
		local inst = PropBuilder.Place(kind, (base * CF(x, 0.6, z)).Position, rng:NextNumber(0, math.pi * 2), scale or 1, nil, rng)
		if inst then
			CollectionService:RemoveTag(inst, "ResourceNode") -- ล็อบบี้: ตัด/เก็บไม่ได้
			CollectionService:RemoveTag(inst, "Hazard")
			inst:SetAttribute("Node", nil)
			inst.Parent = veg
		end
		return inst
	end
	local function outside(x, z)
		return math.abs(x) > FX + 10 or z < FZ0 - 10 or z > FZ1 + 10
	end
	-- ป่ารอบนอกกำแพง (ทึบ บังขอบเกาะ)
	for _ = 1, 90 do
		local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(128, 232)
		local x, z = math.cos(a) * r, math.sin(a) * r
		if outside(x, z) and z > FZ0 - 30 and not (math.abs(x) < 26 and z > FZ1) then
			local k = rng:NextNumber()
			plant(k < 0.45 and "AncientOak" or (k < 0.85 and "Oak" or "Palm"), x, z, rng:NextNumber(0.9, 1.35))
		end
	end
	for _ = 1, 40 do -- พุ่มไม้ใต้ต้นไม้นอกกำแพง
		local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(124, 160)
		local x, z = math.cos(a) * r, math.sin(a) * r
		if outside(x, z) and z > FZ0 - 20 and not (math.abs(x) < 26 and z > FZ1) then
			plant("Bush", x, z, rng:NextNumber(1.2, 1.8))
		end
	end
	-- ในค่าย: ไม่มีต้นไม้/พุ่มไม้ (บังทาง บังกล้อง) — มีแค่ป่าด้านนอกกำแพงเป็นฉากหลัง

	-- ของตกแต่งโทนเดียวกับกระท่อม Classes (โมเดลจริง): ม้านั่งท่อนซุง ลังไม้ กองฟืน โรงเก็บของ
	PropBuilder.StoreModel("CampShack", base * CF(-96, 1, -70) * ANG(0, math.rad(60), 0), deco)
	for _, info in ipairs({ { 22, -36, 0.4 }, { 25, -38, 1.2 }, { -30, 62, 0.3 }, { 110, 46, 0.9 }, { -104, 8, 0.2 } }) do
		PropBuilder.StoreModel("Crate", base * CF(info[1], 1, info[2]) * ANG(0, info[3], 0), deco)
	end

	------------------------------------------------ กลาง: เต็นท์ Classes
	classesTent(self, deco, base * CF(0, 0, -54) * ANG(0, math.pi, 0)) -- หน้าเต็นท์หันมาทางจุดเกิด

	-- ป้ายเรื่องราวใหญ่ (ซ้าย ข้างกระดานผู้รอดนานสุด ฝั่งจุดเกิด): เนื้อเรื่องเต็มจาก Shared/StoryText (คำแปลไทย LangData/th · Localizer แปลป้ายในโลกให้เอง)
	local nbCf = base * CF(-82, 1, 50) * ANG(0, math.rad(-112), 0) -- หน้าป้ายหันมาทางจุดเกิด
	local SW, SH = 30, 30 -- ขนาดป้าย (stud)
	for _, x in ipairs({ -SW / 2 - 0.8, SW / 2 + 0.8 }) do
		P(deco, { Size = V(1.4, SH + 6, 1.4), CFrame = nbCf * CF(x, (SH + 6) / 2, 0), Color = C(74, 52, 38), Material = Enum.Material.Wood })
		P(deco, { Size = V(2.2, 1, 2.2), CFrame = nbCf * CF(x, 0.5, 0), Color = C(96, 92, 88), Material = Enum.Material.Slate })
	end
	local nb = P(deco, { Name = "StoryBoard", Size = V(SW, SH, 0.6), CFrame = nbCf * CF(0, 4 + SH / 2, 0), Color = C(46, 32, 24), Material = Enum.Material.WoodPlanks })
	P(deco, { Size = V(SW + 1.6, SH + 1.6, 0.4), CFrame = nbCf * CF(0, 4 + SH / 2, 0.3), Color = C(96, 64, 40), Material = Enum.Material.Wood })
	for _, y in ipairs({ 4 - 0.1, 4 + SH + 0.1 }) do
		P(deco, { Size = V(SW + 0.4, 0.2, 0.9), CFrame = nbCf * CF(0, y, -0.1), Color = C(255, 196, 70), Material = Enum.Material.Neon })
	end
	P(deco, { ClassName = "WedgePart", Size = V(SW + 4, 2.4, 3.2), CFrame = nbCf * CF(0, 4 + SH + 1.4, 0), Color = C(120, 64, 40), Material = Enum.Material.WoodPlanks })
	local nbg = Instance.new("SurfaceGui")
	nbg.Face = Enum.NormalId.Front
	nbg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud -- ค่าเริ่มต้นคือ FixedSize 800x600 → ตัวหนังสือเล็กจิ๋ว
	nbg.PixelsPerStud = 30 -- ป้าย 30x30 = 900x900 px
	nbg.LightInfluence = 0.3
	nbg.Parent = nb
	local body = Instance.new("Frame")
	body.BackgroundTransparency = 1
	body.Size = UDim2.new(1, -60, 1, -40)
	body.Position = UDim2.fromOffset(30, 20)
	body.Parent = nbg
	local lay = Instance.new("UIListLayout")
	lay.Padding = UDim.new(0, 16)
	lay.SortOrder = Enum.SortOrder.LayoutOrder
	lay.HorizontalAlignment = Enum.HorizontalAlignment.Center
	lay.Parent = body
	local story = require(ReplicatedStorage.Shared.StoryText)
	for i, text in ipairs(story) do
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.LayoutOrder = i
		t.Size = UDim2.new(1, 0, 0, 0)
		t.AutomaticSize = Enum.AutomaticSize.Y
		t.TextWrapped = true
		t.Text = text
		if i == 1 then -- ชื่อเรื่อง
			t.Font, t.TextSize, t.TextColor3 = Enum.Font.FredokaOne, 66, C(255, 214, 90)
		elseif i == 2 then -- รอง
			t.Font, t.TextSize, t.TextColor3 = Enum.Font.FredokaOne, 36, C(140, 230, 255)
		elseif i == #story then -- ปิดท้าย
			t.Font, t.TextSize, t.TextColor3 = Enum.Font.GothamBold, 26, C(140, 255, 140)
		else
			t.Font, t.TextSize, t.TextColor3 = Enum.Font.GothamMedium, 23, C(255, 242, 214) -- ภาษาไทยยาวกว่า: ขนาดนี้ยังไม่ล้นป้าย
			t.TextXAlignment = Enum.TextXAlignment.Left
		end
		local st = Instance.new("UIStroke")
		st.Color, st.Thickness, st.Parent = C(30, 16, 8), i <= 2 and 3 or 1.4, t
		t.Parent = body
	end
	for _, x in ipairs({ -SW / 2 + 2, SW / 2 - 2 }) do
		local lamp = P(deco, { Size = V(0.9, 0.9, 0.9), CFrame = nbCf * CF(x, 4 + SH + 0.2, -1.6), Color = C(255, 214, 150), Material = Enum.Material.Neon, CanCollide = false })
		light(lamp, C(255, 196, 130), 22, 1.4)
	end

	------------------------------------------------ ซ้าย: หม้อรางวัลประจำวัน + กระดานผู้รอดนานสุด + แคมป์ไฟ
	dailyCauldron(self, deco, base * CF(-42, 1, -16))
	xmasCorner(self, deco, base, base * CF(52, 1, 8), (base * CF(20, 1, 71)).Position) -- คริสต์มาส: กลางลานหินระหว่างประตูวาป 4 บาน (GX, GZ) หันหาจุดเกิด
	codesSign(deco, base * CF(46, 1, 86), (base * CF(20, 1, 71)).Position) -- ริมกำแพงใต้ (z=104) ระหว่างจุดเกิดกับประตูมิติบานที่ 4 หันหน้าหาจุดเกิด
	local boardCf = base * CF(-88, 1, 6) * ANG(0, math.rad(90), 0)
	-- กระดานใหญ่ (กว้าง 26 x สูง 17) กรอบไม้หนา + ขอบทอง + หลังคา + โคมสองข้าง
	local board = P(deco, { Size = V(26, 17, 0.8), CFrame = boardCf * CF(0, 11, 0), Color = C(28, 26, 44), Material = Enum.Material.SmoothPlastic })
	for _, x in ipairs({ -13.6, 13.6 }) do
		P(deco, { Size = V(1.4, 21.5, 1.4), CFrame = boardCf * CF(x, 10.75, 0), Color = C(96, 64, 40), Material = Enum.Material.Wood })
		P(deco, { Size = V(2, 1, 2), CFrame = boardCf * CF(x, 0.5, 0), Color = C(96, 92, 88), Material = Enum.Material.Slate })
	end
	for _, y in ipairs({ 2.15, 19.85 }) do
		P(deco, { Size = V(27.6, 1.1, 1.3), CFrame = boardCf * CF(0, y, 0), Color = C(96, 64, 40), Material = Enum.Material.Wood })
	end
	for _, y in ipairs({ 2.75, 19.25 }) do
		P(deco, { Size = V(26.2, 0.18, 1.0), CFrame = boardCf * CF(0, y, 0), Color = C(255, 196, 70), Material = Enum.Material.Neon })
	end
	P(deco, { ClassName = "WedgePart", Size = V(30, 2.4, 3.2), CFrame = boardCf * CF(0, 21.6, 0), Color = C(120, 64, 40), Material = Enum.Material.WoodPlanks })
	self.boardGuis = { self:BuildBoardGui(board, Enum.NormalId.Back), self:BuildBoardGui(board, Enum.NormalId.Front) }
	-- แคมป์ไฟเล็ก + ม้านั่งท่อนซุง + เต็นท์นอน
	local fcf = base * CF(-62, 1, 74)
	-- ฟืนกระโจม + หินล้อม (โมเดล Store ชุดเดียวกับกองไฟแคมป์) — ไม่มีฟืน ไฟจะลอยเป็นพุ่มกลางลาน
	local ring = PropBuilder.CampfireLogs(fcf * CF(0, -0.15, 0), 7, deco) or mesh("Campfire", fcf, deco)
	if ring then
		ring.Name = "LobbyFireRing"
	end
	local core = P(deco, { Name = "LobbyFire", Size = V(1.6, 0.4, 1.6), CFrame = fcf * CF(0, 1.4, 0), Transparency = 1, CanCollide = false, CanQuery = false })
	fireOn(core, 5.6)
	light(core, C(255, 150, 70), 40, 2.8, true)
	-- ม้านั่งท่อนซุง 4 ด้านล้อมกองไฟเป็นสี่เหลี่ยม (ท่อนวางขวางรัศมี) + ที่นั่งจริง 2 ที่ต่อท่อน หันหน้าเข้ากองไฟ
	for i = 0, 3 do
		local a = i / 4 * math.pi * 2
		local bcf = fcf * CF(math.cos(a) * 8.5, 0, math.sin(a) * 8.5) * ANG(0, -a + math.pi / 2, 0)
		local log = PropBuilder.StoreModel("LogBench", bcf, deco)
		if not log then
			local m = Instance.new("Model")
			m.Name = "LogBench"
			m.Parent = deco
			cyl(m, 7, 1.8, bcf * CF(0, 0.9, 0) * ANG(0, math.pi / 2, 0) * ANG(0, 0, -math.pi / 2), C(104, 74, 50), Enum.Material.Wood)
			log = m
		end
		-- ที่นั่งอยู่ในโมเดลท่อนซุง (ขั้นวางของให้แตะพื้นด้านล่างขยับไปพร้อมกัน)
		local bb, bs = log:GetBoundingBox()
		local along = (bs.X >= bs.Z) and bb.XVector or bb.ZVector
		along = Vector3.new(along.X, 0, along.Z).Unit
		local len = math.max(bs.X, bs.Z)
		local center = Vector3.new(bb.Position.X, bb.Position.Y + bs.Y / 2, bb.Position.Z)
		for _, off in ipairs({ -len * 0.22, len * 0.22 }) do
			local at = center + along * off
			local face = Vector3.new(fcf.Position.X - at.X, 0, fcf.Position.Z - at.Z)
			local seat = Instance.new("Seat")
			seat.Name = "LogSeat"
			seat.Size = V(2, 0.4, 2)
			seat.CFrame = CFrame.lookAt(at - V(0, 0.15, 0), at - V(0, 0.15, 0) + face)
			seat.Anchored = true
			seat.CanCollide = false
			seat.Transparency = 1
			seat.Parent = log
		end
	end
	BaseDecor.CanvasTent(deco, base * CF(-90, 1, 78) * ANG(0, math.rad(-70), 0), C(70, 104, 150))
	BaseDecor.CanvasTent(deco, base * CF(-80, 1, 96) * ANG(0, math.rad(-130), 0), C(196, 110, 52))

	------------------------------------------------ ประตูมิติ 4 ประตู (ลานฝั่งตะวันออก)
	self.boxes = {}
	if art then
		for i = 1, 4 do
			local box = portalHook(art, deco, i)
			if box then
				table.insert(self.boxes, box)
			end
		end
	end

	------------------------------------------------ ลังไม้ประปราย
	for _, info in ipairs({ { 24, -40 }, { 27, -44 }, { -26, -40 }, { 40, 60 }, { -102, 30 } }) do
		crate(deco, base * CF(info[1], 1, info[2]) * ANG(0, rng:NextNumber(0, 1), 0))
	end

	------------------------------------------------ วางของให้แตะพื้นพอดี (โมเดลแต่ละชิ้นมีจุดหมุนต่างกัน -> บางชิ้นจม/ลอย)
	local groundY = base.Y + 1
	local SKIP = { ClassHut = true, Counselor = true, CounselorModel = true } -- ที่ปรึกษายืนบนพื้นไม้กระท่อม ไม่ใช่พื้นหญ้า
	local function lowest(model)
		local y
		for _, p in ipairs(model:GetDescendants()) do
			if p:IsA("BasePart") and p.Transparency < 1 then
				local cf, s = p.CFrame, p.Size
				local half = 0.5 * (math.abs(cf.XVector.Y) * s.X + math.abs(cf.YVector.Y) * s.Y + math.abs(cf.ZVector.Y) * s.Z)
				y = math.min(y or math.huge, p.Position.Y - half)
			end
		end
		return y
	end
	local function settle(container, embed)
		for _, c in ipairs(container:GetChildren()) do
			if c:IsA("Folder") then
				settle(c, embed)
			elseif c:IsA("Model") and not SKIP[c.Name] then
				local bottom = lowest(c)
				local _, size = c:GetBoundingBox()
				local gap = bottom and bottom - groundY
				-- แตะพื้นแค่ของที่ตั้งใจวางบนพื้น (ลอยไม่เกิน 4 stud / จมไม่เกินครึ่งตัว) · ของแขวน/ฝังตั้งใจไม่ยุ่ง
				if gap and math.abs(gap + embed) > 0.1 and gap < 4 and gap > -size.Y * 0.5 then
					c:PivotTo(c:GetPivot() - V(0, gap + embed, 0))
				end
			end
		end
	end
	settle(deco, 0.05)
	settle(veg, 0.5) -- ต้นไม้/พุ่ม: ฝังโคนลงดินนิดหน่อย (ไม่เห็นโคนลอย)

	-- ผิวหญ้าที่ Roblox วาดจริงสูงกว่าขอบ voxel ~1.8-2 stud -> วัดผิวจริงแล้วยกทั้งล็อบบี้ขึ้นให้ของแตะพื้นพอดี (เดิมจมทั้งล็อบบี้)
	local lift = 0
	do
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Include
		rp.FilterDescendantsInstances = { Workspace.Terrain }
		local ys = {}
		for _, xz in ipairs({ { 30, 30 }, { -60, 0 }, { 60, -60 }, { -100, 60 }, { 90, 80 } }) do
			local o = base * CF(xz[1], 40, xz[2])
			local hit = Workspace:Raycast(o.Position, V(0, -80, 0), rp)
			if hit then
				table.insert(ys, hit.Position.Y - groundY)
			end
		end
		table.sort(ys)
		lift = ys[math.ceil(#ys / 2)] or 0
		-- วัดไม่ได้ (Terrain เพิ่งสร้าง ฟิสิกส์ยังไม่พร้อม) -> ใช้ค่าที่วัดจากในเกมจริง: หญ้า +2.0 ทางหิน +1.8
		if lift < 0.15 or lift > 6 then
			lift = 1.9
		end
		m:PivotTo(m:GetPivot() + V(0, lift, 0))
	end
	self.spawnCf = base * CF(0, 4 + lift, 88)
	-- ส่งล็อบบี้ทั้งชุดถึงทุกเครื่องทันที (ไม่สตรีมทีละส่วน) + บอกจำนวนชิ้น ให้หน้าโหลดรอจนครบก่อนเข้า
	pcall(function()
		m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	end)
	m:SetAttribute("Parts", #m:GetDescendants())
	m.Parent = Workspace
	self.model = m
	return m
end

function LobbyService:SpawnPoint()
	local a = math.random() * math.pi * 2
	return (self.spawnCf * CF(math.cos(a) * 8, 0, math.sin(a) * 5)).Position
end

function LobbyService:InLobby(player)
	return not player:GetAttribute("InRun")
end

-- ลงแมพในเซิร์ฟเวอร์นี้
function LobbyService:Depart(player)
	local ctx = self.ctx
	if player:GetAttribute("InRun") then
		return
	end
	player:SetAttribute("InRun", true)
	local surv = ctx.Services.SurvivalService
	-- รอโหลดเซฟเสร็จก่อนแจกของเริ่มต้น (เซิร์ฟเวอร์ทีม: ผู้เล่นมาถึงตอนโลกพร้อมแล้ว แต่เซฟยังโหลดไม่เสร็จ
	--   -> เคยแจกของของ "ผู้รอดชีวิต" แทนคลาสจริง และแจกครั้งเดียวจบ ส่วนสกิลมาทีหลังเพราะอ่านคลาสสดๆ)
	local t0 = os.clock()
	while player.Parent and not ctx.Services.DataService:Get(player) and os.clock() - t0 < 20 do
		task.wait(0.25)
	end
	if not player.Parent then
		return
	end
	surv:OnClassChosen(player, player:GetAttribute("Class") or "Survivor")
	surv:GiveStartItems(player)
	ctx.Services.MonetizationService:GiveRunPerks(player)
	local data = ctx.Services.DataService:Get(player)
	if data and data.PendingKits then
		for kitId in pairs(data.PendingKits) do
			local kit = Shop.KitById[kitId]
			if kit then
				for id, n in pairs(kit.Items) do
					ctx.Services.InventoryService:Add(player, id, n, true)
				end
				ctx.Notify(player, "🎒 Received " .. kit.Name, "Reward")
			end
		end
		data.PendingKits = {}
	end
	if ctx.Services.QuestService then
		ctx.Services.QuestService:Progress(player, "Run", 1)
	end
	ctx.Remotes.Get("Cinematic"):FireClient(player, "Depart", {})
	surv:Spawn(player)
	if not ctx.Services.DirectorService:IsRunning() then
		ctx.Services.DirectorService:StartRun()
	end
end

-- ส่งทั้งทีม: publish แล้ว -> เซิร์ฟเวอร์ส่วนตัวของทีม / Studio -> ลงแมพที่นี่
-- ทีมที่กำลังเทเลพอร์ต: [player] = { Opts, Tries, At } — ระหว่างรอ (หลายวินาที) ห้ามขึ้นแท่น/นับถอยหลังซ้ำ
--   (เคยนับใหม่ 5 วิแล้วจองเซิร์ฟเวอร์ที่ 2 ส่งคนที่ยังไม่ไป -> ทีมแยกกันคนละเซิร์ฟ เข้าได้ไม่ครบ)
local TELEPORT_RETRIES = 3
local TELEPORT_TIMEOUT = 25

function LobbyService:RetryTeleport(player, reason)
	local d = self.departing and self.departing[player]
	if not d or not player.Parent then
		return
	end
	if d.Tries >= TELEPORT_RETRIES then
		-- ลองครบแล้วไม่ได้: เลิกล็อก กลับมายืนในล็อบบี้ได้ (แจ้งให้ขึ้นแท่นใหม่)
		self.departing[player] = nil
		player:SetAttribute("Departing", nil)
		warn("[AS] teleport gave up", player.Name, reason)
		self.ctx.Notify(player, "Couldn't send you to the team server (" .. tostring(reason or "") .. ") — step on the pad again", "Error")
		return
	end
	d.Tries += 1
	d.At = os.clock()
	task.spawn(function()
		task.wait(1.5)
		if self.departing[player] ~= d or not player.Parent then
			return
		end
		local ok, err = pcall(TeleportService.TeleportAsync, TeleportService, game.PlaceId, { player }, d.Opts)
		if not ok then
			self:RetryTeleport(player, err)
		end
	end)
end

-- worldOwner/worldId = เจ้าของโลก + โลกไหน (ห้องโลก WorldService) -> เซิร์ฟเวอร์ทีมเซฟโลกทุกเช้า
function LobbyService:DepartTeam(list, resumeFrom, worldOwner, worldId)
	local canTeleport = not RunService:IsStudio() and game.PlaceId ~= 0 and not self.IsTeamServer
	-- เล่นต่อจากเซฟ (Save Run ของหัวหน้าแท่น): โหลดรอบที่เซฟไว้ แล้วฝากให้เซิร์ฟเวอร์ใหม่ของทีมอ่านตอนเปิด
	local resumeRun
	if resumeFrom and resumeFrom.Parent then
		if canTeleport then
			resumeRun = worldId and self.ctx.Services.DataService:LoadWorld(resumeFrom.UserId, worldId)
				or self.ctx.Services.DataService:LoadRun(resumeFrom.UserId)
		end
		if not resumeRun then
			for _, p in ipairs(list) do
				self.ctx.Notify(p, canTeleport and "Couldn't load the saved run — starting a new run" or "Continue only works in the published game — starting a new run", "Warn")
			end
		end
	end
	if canTeleport then
		self.departing = self.departing or {}
		for _, p in ipairs(list) do
			self:LeavePad(p)
			p:SetAttribute("Departing", true)
			self.departing[p] = { Tries = 0, At = os.clock() }
			self.ctx.Services.DataService:Save(p)
			self.ctx.Remotes.Get("Cinematic"):FireClient(p, "Teleporting", {})
		end
		local ok, err = pcall(function()
			local code, privateServerId = TeleportService:ReserveServer(game.PlaceId)
			-- จำรหัสเซิร์ฟเวอร์ไว้ (RejoinService) ให้คนที่หลุดกลางรอบกลับเข้ามาได้
			local rejoin = self.ctx.Services.RejoinService
			if rejoin then
				rejoin:RegisterServer(privateServerId, code)
				if resumeRun then
					-- เซิร์ฟเวอร์ใหม่อ่าน run_<PrivateServerId> ตอนเปิด (RejoinService.LoadHeldRun) -> แมพเดิม คืนเดิม ของเดิม
					resumeRun.Expire = os.time() + rejoin.TTL
					if not rejoin:MSet("run_" .. privateServerId, resumeRun, rejoin.TTL) then
						error("couldn't hand the saved run to the team server")
					end
				end
			end
			local opts = Instance.new("TeleportOptions")
			opts.ReservedServerAccessCode = code
			opts:SetTeleportData({ Team = true, Resumed = resumeRun ~= nil, World = worldOwner, WorldId = worldId })
			for _, p in ipairs(list) do
				if self.departing[p] then
					self.departing[p].Opts = opts -- คนที่ล้มเหลวลองใหม่เข้าเซิร์ฟเวอร์เดียวกับทีม
				end
			end
			TeleportService:TeleportAsync(game.PlaceId, list, opts)
		end)
		if ok then
			return
		end
		warn("[AS] teleport failed, play here instead:", err)
		for _, p in ipairs(list) do
			self.departing[p] = nil
			if p.Parent then
				p:SetAttribute("Departing", nil)
			end
		end
	end
	for _, p in ipairs(list) do
		task.spawn(self.Depart, self, p)
	end
end

function LobbyService:ReturnAll()
	for _, p in ipairs(Players:GetPlayers()) do
		p:SetAttribute("InRun", false)
		self:RefreshTag(p)
	end
end

-- เซิร์ฟเวอร์ของทีม -> ส่งกลับล็อบบี้หลัก (เซิร์ฟเวอร์สาธารณะของเกมเดียวกัน) · คืน true ถ้าเริ่มส่งได้
function LobbyService:ReturnToMainLobby(list, info)
	if RunService:IsStudio() or game.PlaceId == 0 or #list == 0 then
		return false
	end
	for _, p in ipairs(list) do
		self.ctx.Services.DataService:Save(p)
		self.ctx.Remotes.Get("Cinematic"):FireClient(p, "Teleporting", { Back = true })
	end
	local ok, err = pcall(function()
		local opts = Instance.new("TeleportOptions")
		opts:SetTeleportData({ Back = true, Result = info and info.Result, Night = info and info.Night })
		TeleportService:TeleportAsync(game.PlaceId, list, opts)
	end)
	if not ok then
		warn("[AS] return to lobby failed:", err)
	end
	return ok
end

-- คนที่ตายแล้ว (กำลังดูเพื่อน) กดกลับล็อบบี้เอง
function LobbyService:LeaveRun(player)
	local surv = self.ctx.Services.SurvivalService
	if not player:GetAttribute("InRun") or not player:GetAttribute("Dead") then
		return
	end
	if self.IsTeamServer and self:ReturnToMainLobby({ player }, { Result = "Left" }) then
		return
	end
	surv:ResetPlayer(player)
	self:RefreshTag(player)
	surv:CheckWipe()
end

---------------------------------------------------------------- ป้ายบนหัว (ล็อบบี้): คืนที่รอดนานสุด + VIP
local function tierColor(best)
	if best >= Config.TotalNights then
		return C(255, 214, 90), "👑"
	elseif best >= 50 then
		return C(255, 120, 90), "🔥"
	elseif best >= 25 then
		return C(190, 140, 255), "🌕"
	elseif best >= 10 then
		return C(120, 210, 255), "🌙"
	end
	return C(225, 225, 235), "🌙"
end

function LobbyService:RefreshTag(player)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	-- ติดป้ายไว้ที่ HumanoidRootPart (ไม่ใช่ Head): อวาตาร์บางคน (หัวไดนามิก/หัวพิเศษ) ถูกสลับชิ้น Head หลังโหลดชุด
	-- ป้ายที่อยู่ในหัวเก่าจะหายไปด้วย -> บางคนไม่มีวันบนหัว · ความสูงป้ายวัดจากหัวจริงทุกครั้งที่รีเฟรช
	local head = char:FindFirstChild("Head")
	local headUp = head and head:IsA("BasePart") and (head.Position.Y - root.Position.Y) or 1.6
	local bb = root:FindFirstChild("ASTag")
	if not bb then
		bb = Instance.new("BillboardGui")
		bb.Name = "ASTag"
		-- ขนาดเป็นสตัด (ไม่ใช่พิกเซล): ป้ายติดหัวเหมือนเป็นส่วนหนึ่งของตัว ซูมออกแล้วเล็กลงตามตัวละคร ไม่บังจอ
		local TAG_H = 86
		bb.MaxDistance = 80
		bb.LightInfluence = 0
		local list = Instance.new("UIListLayout")
		list.HorizontalAlignment = Enum.HorizontalAlignment.Center
		list.VerticalAlignment = Enum.VerticalAlignment.Bottom
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Parent = bb
		-- ตัวหนังสือล้วน + ขอบดำบาง (ไม่มีกรอบพื้นหลัง)
		local function line(name, order, size)
			local t = Instance.new("TextLabel")
			t.Name = name
			t.LayoutOrder = order
			t.Size = UDim2.new(1, 0, size / TAG_H, 0)
			t.BackgroundTransparency = 1
			t.Font = Enum.Font.FredokaOne
			t.TextScaled = true
			t.TextColor3 = C(255, 255, 255)
			t.Parent = bb
			local st = Instance.new("UIStroke")
			st.Thickness = 2
			st.Color = C(10, 10, 22)
			st.Parent = t
			return t
		end
		line("Title", 0, 15).Visible = false
		line("VIP", 1, 16)
		line("Class", 2, 17)
		line("Best", 3, 22)
		bb.Size = UDim2.new(4.2, 0, 4.2 * TAG_H / 240, 0) -- กว้าง 4.2 สตัด (สัดส่วนเดิม 240x86) · ใหญ่กว่านี้บังตัวละครตอนกล้องใกล้
		bb.Parent = root
	end
	bb.StudsOffsetWorldSpace = Vector3.new(0, math.clamp(headUp, 0.5, 12) + 2.4, 0)
	local best = player:GetAttribute("BestNight") or 0
	local color, icon = tierColor(best)
	local bestL = bb:FindFirstChild("Best")
	bestL.Text = string.format("%s %d days", icon, best)
	bestL.TextColor3 = color
	-- คลาสที่ใช้ + เลเวลคลาส
	local classL = bb:FindFirstChild("Class")
	if classL then
		local cid = player:GetAttribute("Class") or "Survivor"
		local cd = Classes.Data[cid]
		classL.Text = string.format("%s %s · Lv.%d", cd and cd.Icon or "🎒", cd and cd.Name or cid, player:GetAttribute("ClassLevel") or 1)
		classL.TextColor3 = C(170, 230, 255)
	end
	local vip = bb:FindFirstChild("VIP")
	vip.Visible = player:GetAttribute("Pass_VIP") == true
	vip.Text = "👑 VIP"
	vip.TextColor3 = C(255, 214, 90)
	-- ฉายาจาก Season Pass / โค้ด (SeasonService ตั้ง attribute "Title" + "TitleColor")
	local titleL = bb:FindFirstChild("Title")
	if titleL then
		local title = player:GetAttribute("Title")
		titleL.Visible = type(title) == "string" and title ~= ""
		titleL.Text = titleL.Visible and title or ""
		local tc = player:GetAttribute("TitleColor")
		titleL.TextColor3 = typeof(tc) == "Color3" and tc or C(255, 236, 170)
	end
	-- โชว์เฉพาะในล็อบบี้ (ในแมพไม่รกจอ)
	bb.Enabled = not player:GetAttribute("InRun")
end

---------------------------------------------------------------- กระดานอันดับทั้งเกม (ทุกเซิร์ฟเวอร์)
function LobbyService:BuildBoardGui(board, face)
	local sg = Instance.new("SurfaceGui")
	sg.Face = face
	sg.PixelsPerStud = 36
	sg.LightInfluence = 0
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.Parent = board
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = C(255, 255, 255)
	bg.Parent = sg
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(C(54, 60, 104), C(22, 24, 44))
	g.Rotation = 90
	g.Parent = bg
	-- หัวป้าย: ริบบิ้นทอง
	local head = Instance.new("Frame")
	head.Size = UDim2.fromScale(0.86, 0.15)
	head.Position = UDim2.fromScale(0.07, 0.035)
	head.BackgroundColor3 = C(255, 255, 255)
	head.Parent = bg
	local hc = Instance.new("UICorner")
	hc.CornerRadius = UDim.new(0.35, 0)
	hc.Parent = head
	local hg = Instance.new("UIGradient")
	hg.Color = ColorSequence.new(C(255, 214, 90), C(230, 140, 30))
	hg.Rotation = 90
	hg.Parent = head
	local hs = Instance.new("UIStroke")
	hs.Thickness = 5
	hs.Color = C(70, 34, 8)
	hs.Parent = head
	local title = Instance.new("TextLabel")
	title.Size = UDim2.fromScale(0.94, 0.86)
	title.Position = UDim2.fromScale(0.03, 0.07)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.FredokaOne
	title.TextScaled = true
	title.Text = "🏆 Longest Survivors of All Time"
	title.TextColor3 = C(255, 255, 255)
	title.Parent = head
	local ts = Instance.new("UIStroke")
	ts.Thickness = 4
	ts.Color = C(70, 34, 8)
	ts.Parent = title
	title.Name = "Title"
	local sub = Instance.new("TextLabel")
	sub.Name = "Sub"
	sub.Size = UDim2.fromScale(1, 0.045)
	sub.Position = UDim2.fromScale(0, 0.195)
	sub.BackgroundTransparency = 1
	sub.Font = Enum.Font.GothamBold
	sub.TextScaled = true
	sub.Text = "Loading leaderboard..."
	sub.TextColor3 = C(200, 205, 235)
	sub.Parent = bg
	local rows = {}
	local n = Config.LeaderboardSize
	local top, h = 0.255, 0.725 / n
	local medal = { C(255, 205, 60), C(214, 222, 236), C(222, 146, 84) }
	for i = 1, n do
		local r = Instance.new("Frame")
		r.Size = UDim2.new(0.92, 0, h * 0.84, 0)
		r.Position = UDim2.new(0.04, 0, top + (i - 1) * h, 0)
		r.BackgroundColor3 = i <= 3 and C(70, 64, 120) or C(40, 44, 78)
		r.Parent = bg
		local rc = Instance.new("UICorner")
		rc.CornerRadius = UDim.new(0.3, 0)
		rc.Parent = r
		if i <= 3 then
			local st = Instance.new("UIStroke")
			st.Thickness = 3
			st.Color = medal[i]
			st.Parent = r
		end
		local rank = Instance.new("TextLabel")
		rank.Size = UDim2.fromScale(0.08, 0.9)
		rank.Position = UDim2.fromScale(0.01, 0.05)
		rank.BackgroundTransparency = 1
		rank.Font = Enum.Font.FredokaOne
		rank.TextScaled = true
		rank.Text = tostring(i)
		rank.TextColor3 = medal[i] or C(210, 214, 236)
		rank.Parent = r
		local face2 = Instance.new("ImageLabel")
		face2.Size = UDim2.fromScale(0.07, 0.9)
		face2.Position = UDim2.fromScale(0.095, 0.05)
		face2.BackgroundColor3 = C(24, 26, 44)
		face2.Image = ""
		face2.Parent = r
		local ar = Instance.new("UIAspectRatioConstraint")
		ar.AspectRatio = 1
		ar.Parent = face2
		local fc = Instance.new("UICorner")
		fc.CornerRadius = UDim.new(1, 0)
		fc.Parent = face2
		local name = Instance.new("TextLabel")
		name.Size = UDim2.fromScale(0.5, 0.78)
		name.Position = UDim2.fromScale(0.19, 0.11)
		name.BackgroundTransparency = 1
		name.Font = Enum.Font.GothamBold
		name.TextScaled = true
		name.TextXAlignment = Enum.TextXAlignment.Left
		name.Text = "—"
		name.TextColor3 = C(244, 244, 252)
		name.Parent = r
		local val = Instance.new("TextLabel")
		val.Size = UDim2.fromScale(0.28, 0.82)
		val.Position = UDim2.fromScale(0.7, 0.09)
		val.BackgroundTransparency = 1
		val.Font = Enum.Font.FredokaOne
		val.TextScaled = true
		val.TextXAlignment = Enum.TextXAlignment.Right
		val.Text = ""
		val.TextColor3 = C(255, 214, 90)
		val.Parent = r
		rows[i] = { Row = r, Face = face2, Name = name, Value = val }
	end
	return { Sub = sub, Rows = rows, Title = title }
end

local nameCache, thumbCache = {}, {}
local function displayName(userId)
	if nameCache[userId] then
		return nameCache[userId]
	end
	local p = Players:GetPlayerByUserId(userId)
	if p then
		nameCache[userId] = p.DisplayName
		return p.DisplayName
	end
	local ok, infos = pcall(UserService.GetUserInfosByUserIdsAsync, UserService, { userId })
	if ok and infos and infos[1] then
		nameCache[userId] = infos[1].DisplayName
	else
		local ok2, n = pcall(Players.GetNameFromUserIdAsync, Players, userId)
		nameCache[userId] = ok2 and n or ("Player " .. userId)
	end
	return nameCache[userId]
end
local function thumb(userId)
	if thumbCache[userId] == nil then
		local ok, url = pcall(Players.GetUserThumbnailAsync, Players, userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
		thumbCache[userId] = ok and url or ""
	end
	return thumbCache[userId]
end
local function rowsFromServer(self, weekly)
	local list = {}
	local qs = self.ctx.Services.QuestService
	for _, p in ipairs(Players:GetPlayers()) do
		local d = self.ctx.Services.DataService:Get(p)
		if d and p.UserId > 0 then
			local v = d.BestNight or 0
			if weekly then
				v = qs and qs:WeekBestOf(p) or 0
			end
			table.insert(list, { UserId = p.UserId, Value = v })
		end
	end
	table.sort(list, function(a, b)
		return a.Value > b.Value
	end)
	return list
end

local function inside(zone, pos)
	local rel = zone.CFrame:PointToObjectSpace(pos)
	return math.abs(rel.X) < zone.Size.X / 2 and math.abs(rel.Y) < zone.Size.Y / 2 and math.abs(rel.Z) < zone.Size.Z / 2
end

function LobbyService:Tick(dt)
	local s = self.ctx.State
	-- เทเลพอร์ตค้างนานเกิน (ไม่มี error แต่ยังไม่ไป) -> ลองส่งใหม่เข้าเซิร์ฟเวอร์เดิมของทีม
	for p, d in pairs(self.departing or {}) do
		if not p.Parent then
			self.departing[p] = nil
		elseif d.Opts and os.clock() - d.At > TELEPORT_TIMEOUT then
			self:RetryTeleport(p, "timeout")
		end
	end
	local worldReady = s:GetAttribute("Ready")
	local running = self.ctx.Services.DirectorService:IsRunning()
	local anyCountdown = -1
	local anyCount = 0
	-- สมาชิกแท่นแบบ "ติดแท่น": ขึ้นแท่นแล้วอยู่ในกลุ่มจนกว่าจะกดออก (LeavePad) / ออกเดินทาง / ออกเกม
	self.padOf = self.padOf or {}
	for p, box in pairs(self.padOf) do
		local r = p.Parent and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if not (r and self:InLobby(p)) then
			self:LeavePad(p)
		else
			-- กันหลุดวง (แลค/ถูกดัน): ไกลเกินขอบวงมาก = ดึงกลับกลางแท่น (ฝั่งผู้เล่นคุมวงนุ่มๆ อยู่แล้ว)
			local rel = box.Zone.CFrame:PointToObjectSpace(r.Position)
			if V(rel.X, 0, rel.Z).Magnitude > 13 then
				r.CFrame = CF(box.Zone.Position + V(0, -2, 0))
			end
		end
	end
	self.padBlock = self.padBlock or {}
	for _, p in ipairs(Players:GetPlayers()) do
		local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if r and self:InLobby(p) then
			-- เพิ่งกดออกจากกลุ่ม: ห้ามถูกดึงกลับเข้าแท่นเดิม จนกว่าจะเดินพ้นแท่นนั้นจริงๆ (และอย่างน้อย 2 วิ)
			local block = self.padBlock[p]
			if block and os.clock() - block.At > 2 and not inside(block.Box.Zone, r.Position) then
				self.padBlock[p] = nil
				block = nil
			end
			if not self.padOf[p] and not (self.departing and self.departing[p]) and not p:GetAttribute("WorldRoom") then
				for _, box in ipairs(self.boxes) do
					-- มีหัวหน้าแท่นแล้วแต่ยังไม่เลือกจำนวน = คนอื่นยังเข้ากลุ่มไม่ได้ (ยืนรอบนแท่น เลือกแล้วเข้าเอง)
					local waitPick = #(box.Order or {}) > 0 and not box.Picked and not running
					if waitPick and not (block and block.Box == box) and inside(box.Zone, r.Position) then
						self.padWaitMsg = self.padWaitMsg or setmetatable({}, { __mode = "k" })
						if os.clock() - (self.padWaitMsg[p] or -99) > 5 then
							self.padWaitMsg[p] = os.clock()
							self.ctx.Notify(p, "Waiting for the pad leader to choose the team size", "Info")
						end
					end
					if not waitPick and not (block and block.Box == box) and inside(box.Zone, r.Position) and #(box.Order or {}) < box.Size then
						box.Order = box.Order or {}
						table.insert(box.Order, p)
						self.padOf[p] = box
						p:SetAttribute("Pad", box.Index)
						break
					end
				end
			end
			if r.Position.Y < self.Position.Y - 150 then
				r.CFrame = CFrame.new(self:SpawnPoint())
			end
		end
	end
	for _, box in ipairs(self.boxes) do
		local members, list = {}, {}
		for _, p in ipairs(box.Order or {}) do
			members[p] = true
			table.insert(list, p)
		end
		box.Members = members
		box.List = list
		local n = #list
		box.Text.Text = string.format("%d/%d", n, box.Size)
		if box.Names then
			local nm = {}
			for _, p in ipairs(list) do
				table.insert(nm, p.DisplayName)
			end
			box.Names.Text = table.concat(nm, " · ")
		end
		box.Zone:SetAttribute("Size", box.Size)
		box.Zone:SetAttribute("Count", n)
		box.Zone:SetAttribute("Countdown", box.Countdown and math.max(0, math.ceil(box.Countdown)) or -1)
		box.Zone:SetAttribute("Host", list[1] and list[1].UserId or 0)
		box.Zone:SetAttribute("Picked", box.Picked == true)
		-- เล่นต่อจากเซฟ: ใช้ได้เฉพาะตอนคนเลือกยังเป็นหัวหน้าแท่น
		if box.Resume and list[1] ~= box.Resume then
			box.Resume = nil
		end
		box.Zone:SetAttribute("ResumeNight", box.Resume and box.Resume:GetAttribute("SavedNight") or nil)
		if not worldReady then
			box.Sub.Text = string.format("⏳ Generating world %d%%", math.floor((s:GetAttribute("LoadProgress") or 0) * 100))
			box.Countdown = nil
		elseif s:GetAttribute("Phase") == "Ended" then
			box.Sub.Text = "Waiting for the previous run to end..."
			box.Countdown = nil
		elseif n == 0 then
			box.Countdown = nil
			box.Picked = false
			box.WaitSince = nil
			box.Resume = nil
			box.Sub.Text = running and "⚔ Join the team in progress" or "Step on the pad to start"
			box.Pad.Color = PORTAL_VEIL
			box.Ring.Color = PORTAL_IDLE
			if box.Disc then
				box.Disc.Color, box.Edge.Color, box.Rise.Rate = PORTAL_IDLE, PORTAL_IDLE, 10
			end
			box.Pillar.Color = PORTAL_VEIL
			box.Motes.Color = ColorSequence.new(C(190, 245, 255))
			box.Motes.Rate = 8
		elseif not box.Picked and not running then
			-- ยังไม่เลือกจำนวนคน: ยังไม่นับถอยหลัง (หัวหน้าแท่นเลือกก่อน แล้วค่อยเริ่มนับ)
			box.Countdown = nil
			box.Sub.Text = "Waiting for the pad leader to choose the team size"
			-- หัวหน้าไม่เลือกนาน 30 วิ (AFK) = ตั้ง 4 คนให้เอง ไม่ให้แท่นค้างจนคนอื่นเข้าไม่ได้
			box.WaitSince = box.WaitSince or os.clock()
			if os.clock() - box.WaitSince > 30 then
				box.Size = math.max(4, n)
				box.Picked = true
			end
			box.Pad.Color = PORTAL_VEIL
			box.Ring.Color = PORTAL_IDLE
			if box.Disc then
				box.Disc.Color, box.Edge.Color, box.Rise.Rate = PORTAL_IDLE, PORTAL_IDLE, 16
			end
			anyCount += n
		else
			local target = running and COUNTDOWN_JOIN or ((n >= box.Size) and COUNTDOWN_FULL or COUNTDOWN)
			box.Countdown = math.min(box.Countdown or target, target) - dt
			box.Sub.Text = string.format("Departing in %d", math.max(0, math.ceil(box.Countdown)))
			box.Pad.Color = PORTAL_GO_VEIL
			box.Ring.Color = PORTAL_GO
			if box.Disc then
				box.Disc.Color, box.Edge.Color, box.Rise.Rate = PORTAL_GO, PORTAL_GO, 30
			end
			box.Pillar.Color = PORTAL_GO_VEIL
			box.Motes.Color = ColorSequence.new(C(170, 255, 180))
			box.Motes.Rate = 24
			anyCountdown = math.max(anyCountdown, math.ceil(box.Countdown))
			anyCount += n
			if box.Countdown <= 0 then
				box.Countdown = nil
				local resume = not running and box.Resume or nil
				box.Resume = nil
				self:DepartTeam(list, resume)
			end
		end
	end
	s:SetAttribute("PortalCount", anyCount)
	s:SetAttribute("PortalCountdown", anyCountdown)
end

-- ออกจากกลุ่มแท่น: เอาออกจากรายชื่อ · ถ้ายังยืนบนแท่นอยู่ ส่งไปยืนนอกวง (ฝั่งจุดเกิด) จะได้ไม่ถูกดึงกลับเข้ากลุ่มทันที
function LobbyService:LeavePad(player, moveOut)
	local box = self.padOf and self.padOf[player]
	if not box then
		return
	end
	self.padOf[player] = nil
	local order = box.Order or {}
	local i = table.find(order, player)
	if i then
		table.remove(order, i)
	end
	if #order == 0 then
		box.Countdown = nil
		box.Size = 4
		box.Picked = false
		box.WaitSince = nil
	end
	if player.Parent then
		player:SetAttribute("Pad", nil)
	end
	if moveOut then
		self.padBlock = self.padBlock or {}
		self.padBlock[player] = { Box = box, At = os.clock() }
	end
	local r = moveOut and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if r then
		local c = box.Zone.Position
		local d = (self.spawnCf.Position - c) * V(1, 0, 1)
		d = d.Magnitude > 0.1 and d.Unit or V(0, 0, 1)
		local p = c + d * 17 -- พ้นกล่องแท่น (21x21) แม้ออกแนวทแยง
		r.CFrame = CF(V(p.X, c.Y - 2, p.Z), V(p.X, c.Y - 2, p.Z) + d)
	end
end

-- ดึงอันดับใหม่ทั้ง 2 แบบ (ทั้งเกม + สัปดาห์นี้) แล้วโชว์แบบที่กำลังเปิดอยู่ (ป้ายสลับเองทุก BOARD_FLIP วินาที)
local BOARD_FLIP = 12
function LobbyService:RefreshBoard()
	if not self.boardGuis then
		return
	end
	local list = self.ctx.Services.DataService:GetTop(Config.LeaderboardSize)
	local qs = self.ctx.Services.QuestService
	local week = qs and qs:GetTopWeekly(Config.LeaderboardSize)
	self.boardLists = {
		All = { List = list or rowsFromServer(self, false), Global = list ~= nil },
		Week = { List = week or rowsFromServer(self, true), Global = week ~= nil },
	}
	self:ShowBoard()
end

function LobbyService:ShowBoard()
	local mode = self.boardMode or "All"
	local info = self.boardLists and self.boardLists[mode]
	if not (self.boardGuis and info) then
		return
	end
	local list, global = info.List, info.Global
	local vipNames = {}
	local nameColors = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p:GetAttribute("Pass_VIP") then
			vipNames[p.UserId] = true
		end
		local nc = p:GetAttribute("NameColor")
		if typeof(nc) == "Color3" then
			nameColors[p.UserId] = nc
		end
	end
	for _, gui in ipairs(self.boardGuis) do
		if gui.Title then
			gui.Title.Text = mode == "Week" and "📅 Longest Survivors This Week" or "🏆 Longest Survivors of All Time"
		end
		local tabs = mode == "Week" and "All Time · [ This Week ]" or "[ All Time ] · This Week"
		gui.Sub.Text = tabs .. "  —  " .. (global and "All servers · Updates every minute" or "This server only (save system not connected yet)")
		for i, r in ipairs(gui.Rows) do
			local e = list[i]
			if e and (e.Value or 0) > 0 then
				r.Name.Text = displayName(e.UserId)
				r.Name.TextColor3 = vipNames[e.UserId] and Color3.fromRGB(255, 214, 90) or nameColors[e.UserId] or Color3.fromRGB(240, 240, 250)
				r.Value.Text = string.format("%d days", e.Value)
				r.Face.Image = thumb(e.UserId)
				r.Row.Visible = true
			else
				r.Name.Text = "—"
				r.Value.Text = ""
				r.Face.Image = ""
				r.Row.Visible = i <= 3
			end
		end
	end
end

function LobbyService:Start(ctx)
	ctx.Remotes.Get("LeaveRun").OnServerEvent:Connect(function(player)
		self:LeaveRun(player)
	end)
	-- ป้ายบนหัว: สร้างทุกครั้งที่เกิด + อัปเดตเมื่อสถิติ/สถานะเปลี่ยน
	local function hookTag(player)
		player.CharacterAdded:Connect(function(char)
			char:WaitForChild("Head", 10)
			self:RefreshTag(player)
		end)
		player:GetAttributeChangedSignal("BestNight"):Connect(function()
			self:RefreshTag(player)
		end)
		player:GetAttributeChangedSignal("InRun"):Connect(function()
			self:RefreshTag(player)
		end)
		for _, attr in ipairs({ "Class", "ClassLevel" }) do
			player:GetAttributeChangedSignal(attr):Connect(function()
				self:RefreshTag(player)
			end)
		end
		if player.Character then
			self:RefreshTag(player)
		end
		-- กลับมาจากเซิร์ฟเวอร์ของทีม: สรุปผลรอบที่แล้ว
		local okJoin, join = pcall(function()
			return player:GetJoinData()
		end)
		local td = okJoin and join and join.TeleportData
		if type(td) == "table" and td.Back and not self.IsTeamServer then
			task.delay(6, function()
				if player.Parent and td.Result == "Defeat" then
					ctx.Notify(player, string.format("🔥 Last run: the team reached night %d — try again!", tonumber(td.Night) or 0), "Info")
				elseif player.Parent and td.Result == "Escape" then
					ctx.Notify(player, string.format("🏆 Last run: you escaped the wilds after %d nights!", tonumber(td.Night) or 0), "Reward")
				end
			end)
		end
	end
	Players.PlayerAdded:Connect(hookTag)
	for _, p in ipairs(Players:GetPlayers()) do
		task.spawn(hookTag, p)
	end
	-- กันพลาด: ไล่เช็กป้ายบนหัวทุกคนทุก 3 วิ (ตัวละครโหลดช้า/ชุดเปลี่ยน/หัวถูกสลับ)
	task.spawn(function()
		while true do
			task.wait(3)
			for _, p in ipairs(Players:GetPlayers()) do
				pcall(self.RefreshTag, self, p)
			end
		end
	end)
	-- เทเลพอร์ตบางคนล้มเหลว (เน็ตหลุด/เซิร์ฟเวอร์ยังไม่พร้อม) -> ลองใหม่เข้าเซิร์ฟเวอร์เดียวกับทีม
	pcall(function()
		TeleportService.TeleportInitFailed:Connect(function(player, result, msg)
			if self.departing and self.departing[player] then
				warn("[AS] teleport init failed", player.Name, tostring(result), tostring(msg))
				self:RetryTeleport(player, msg or tostring(result))
			end
		end)
	end)
	ctx.Remotes.Get("PadSize").OnServerEvent:Connect(function(player, index, n)
		local box = self.boxes and self.boxes[tonumber(index) or 0]
		n = math.floor(tonumber(n) or 0)
		if not box or n < 1 or n > 8 or not (box.Members and box.Members[player]) then
			return
		end
		if box.List and box.List[1] ~= player then
			ctx.Notify(player, "Only the pad leader (first one on) can choose the team size", "Info")
			return
		end
		box.Size = math.max(n, #(box.List or {}))
		box.Countdown = nil
		box.Picked = true -- เริ่มนับถอยหลังหลังเลือกจำนวนแล้วเท่านั้น
		box.WaitSince = nil
	end)
	-- หัวหน้าแท่นที่มี Save Run: เลือกเล่นต่อจากรอบที่เซฟไว้ (on = false ยกเลิก)
	ctx.Remotes.Get("PadResume").OnServerEvent:Connect(function(player, index, on)
		local box = self.boxes and self.boxes[tonumber(index) or 0]
		if not box or not (box.List and box.List[1] == player) then
			return
		end
		-- แท่นธรรมดาไม่มีเล่นต่อจากเซฟแล้ว (โลกที่เซฟไว้เปิดจากเมนู Worlds -> WorldService)
		box.Resume = nil
	end)
	ctx.Remotes.Get("LeavePad").OnServerEvent:Connect(function(player)
		self:LeavePad(player, true)
	end)
	ctx.Remotes.Get("BuyKit").OnServerEvent:Connect(function(player, kitId)
		local kit = Shop.KitById[kitId]
		local data = ctx.Services.DataService:Get(player)
		if not (kit and data) then
			return
		end
		if player:GetAttribute("InRun") then
			ctx.Notify(player, "Starter kits can only be bought in the lobby", "Error")
			return
		end
		data.PendingKits = data.PendingKits or {}
		if data.PendingKits[kitId] then
			ctx.Notify(player, "You already bought this kit (you'll get it when you depart)", "Info")
			return
		end
		if data.Diamonds < kit.Price then
			ctx.Notify(player, "♦️ Not enough Ruby", "Error")
			return
		end
		data.Diamonds -= kit.Price
		data.PendingKits[kitId] = true
		player:SetAttribute("Diamonds", data.Diamonds)
		ctx.Notify(player, "🛒 Bought " .. kit.Name .. " — you'll get it when you depart", "Reward")
		ctx.Remotes.Get("Profile"):FireClient(player, data)
	end)
	-- เซิร์ฟเวอร์ของทีม: ไม่มีล็อบบี้ ลงแมพทันทีที่โลกพร้อม
	if self.IsTeamServer then
		local function arrive(p)
			task.spawn(function()
				while not ctx.State:GetAttribute("Ready") do
					task.wait(0.5)
				end
				-- หลุดกลางรอบแล้วกลับมา: คืนสถานะเดิม (RejoinService) แทนการเริ่มใหม่
				local rejoin = ctx.Services.RejoinService
				local okR, back = pcall(function()
					return p.Parent and rejoin and rejoin:OnTeamArrive(p)
				end)
				if not okR then
					warn("[AS] team arrive (rejoin):", back)
				elseif back then
					return
				end
				if p.Parent then
					local okD, errD = pcall(self.Depart, self, p)
					if not okD then
						warn("[AS] team arrive (depart):", errD) -- ตัวเฝ้าการเกิดด้านล่างจะลองใหม่ให้
					end
				end
			end)
		end
		Players.PlayerAdded:Connect(arrive)
		for _, p in ipairs(Players:GetPlayers()) do
			arrive(p)
		end
	end
	-- ตัวเฝ้าการเกิด: ผู้เล่นไม่มีตัวละครนานเกิน 15 วิ (หลังโลกพร้อม) = พาลงแมพ/เกิดใหม่ให้เอง
	--   (เดิมขั้นพาลงแมพพังเงียบ -> หน้าโหลดค้าง "กำลังเข้าแคมป์..." 97% จนต้องออกเข้าใหม่)
	task.spawn(function()
		local missing = setmetatable({}, { __mode = "k" })
		while true do
			task.wait(3)
			if ctx.State:GetAttribute("Ready") then
				for _, p in ipairs(Players:GetPlayers()) do
					local c = p.Character
					if c and c.Parent then
						missing[p] = nil
					else
						missing[p] = (missing[p] or 0) + 3
						if missing[p] >= 15 then
							missing[p] = 0
							warn("[AS] spawn watchdog: no character for " .. p.Name .. " -> respawn")
							local okW, errW = pcall(function()
								if self.IsTeamServer and not p:GetAttribute("InRun") then
									self:Depart(p)
								else
									ctx.Services.SurvivalService:Spawn(p)
								end
							end)
							if not okW then
								warn("[AS] spawn watchdog:", errW)
							end
						end
					end
				end
			end
		end
	end)
	task.spawn(function()
		local t, flip = 0, 0
		while true do
			local dt = task.wait(0.25)
			t += dt
			flip += dt
			if flip >= BOARD_FLIP and self.boardLists then
				flip = 0
				self.boardMode = self.boardMode == "Week" and "All" or "Week"
				task.spawn(function()
					local ok, err = pcall(self.ShowBoard, self)
					if not ok then
						warn("[AS] board", err)
					end
				end)
			end
			local ok, err = pcall(self.Tick, self, dt)
			if not ok then
				warn("[AS] lobby", err)
			end
			if t > 60 or not self.boardOnce then
				t = 0
				self.boardOnce = true
				task.spawn(function()
					local ok, err = pcall(self.RefreshBoard, self)
					if not ok then
						warn("[AS] board", err)
					end
				end)
			end
		end
	end)
end

return LobbyService
