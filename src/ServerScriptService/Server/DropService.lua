--[[
	DropService — ของตกบนพื้นแบบ 99 Nights
	ตัดไม้/ทุบหิน/ล่าสัตว์/เปิดหีบ -> ของเด้งออกมากองบนพื้น -> กด E (หรือคลิกตอนถือกระสอบ) เก็บใส่กระสอบ
	DropService:Spawn(id, n, pos)  ·  ของตกเป็นชิ้นๆ ชิ้นละ 1 (ไม่รวมกอง) แบบ 99 Nights
	· ฟิสิกส์คิดบนเซิร์ฟเวอร์ (กันตกทะลุพื้นที่เครื่องผู้เล่นยังโหลดไม่ถึง) แล้วตรึงลงพื้นด้วย raycast
	· ของในแคมป์ไม่หาย · นอกแคมป์หายเองหลัง 15 นาที
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local ItemModels = require(ReplicatedStorage.Shared.ItemModels)

local DropService = {}

local V = Vector3.new
local CF = CFrame.new
local ANG = CFrame.Angles
local C = Color3.fromRGB

local LIFETIME = 900
local MAX_DROPS = 600 -- (ของเป็นชิ้นละ 1 แล้ว -> เพดานสูงขึ้น)
local STACK_MAX = 1 -- ของบนพื้น 1 โมเดล = 1 ชิ้น (ทิ้งจากกระสอบ/ย่างเนื้อ/ดรอป ไม่สแต็ก)
local MERGE_RADIUS = 3.5
local PICK_RANGE = 20
local PROMPT_RANGE = 12 -- ตรงกับ FOCUS_RANGE ฝั่ง client
local SETTLE_MAX = 4 -- วินาที: ปล่อยฟิสิกส์เด้งได้นานสุดก่อนตรึง
local FALL_LIMIT = 40 -- ตกต่ำกว่าจุดเกิดเกินนี้ = ทะลุโลก -> ย้ายกลับขึ้นพื้น

local folder
local drops = {} -- model -> { Id, Count, Born }
local dragging = {} -- model -> player (กำลังจับลากอยู่)
local DRAG_START = 16 -- ระยะเริ่มจับ
local DRAG_KEEP = 24 -- ลากห่างตัวเกินนี้ = หลุดมือ
local BODY = "PlayerBody"
local order = {}

---------------------------------------------------------------- หาพื้นใต้ของ
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true
rayParams.IgnoreWater = false -- ตกน้ำ = ลอยบนผิวน้ำ ไม่จมหาย

local function groundBelow(x, z, top)
	local ex = { folder }
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(ex, p.Character)
		end
	end
	local animals = Workspace:FindFirstChild("Animals")
	if animals then
		table.insert(ex, animals)
	end
	rayParams.FilterDescendantsInstances = ex
	return Workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, -300, 0), rayParams)
end

-- ผิวดินจริง (Terrain อย่างเดียว ไม่สนกิ่งไม้/หลังคา/โต๊ะ) · น้ำ = ผิวน้ำ
local terrainParams = RaycastParams.new()
terrainParams.FilterType = Enum.RaycastFilterType.Include
terrainParams.IgnoreWater = false
local function terrainTop(x, z, top)
	terrainParams.FilterDescendantsInstances = { Workspace.Terrain }
	return Workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, -600, 0), terrainParams)
end

-- พื้นที่ของควรวาง: ของที่ชนได้ใต้ตัวของ (พื้นอาคาร/โต๊ะ) ถ้าอยู่ไม่ต่ำกว่าผิวดิน · ไม่งั้น = ผิวดิน
--   ของจมดิน/ทะลุลงไป -> ได้ผิวดินเสมอ (ไม่วางไว้ใต้ดิน) · ใต้กิ่งไม้/หลังคา -> ไม่ไปค้างข้างบน
-- จุดนี้มีของชนได้ (ลำต้น หิน กำแพง) ทับอยู่ไหม — ไม่นับพื้นดิน/ของดรอป/ตัวละคร/สัตว์
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude
overlap.RespectCanCollide = false
local function blocked(pos, avoid)
	local ex = { folder, Workspace.Terrain }
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(ex, p.Character)
		end
	end
	local animals = Workspace:FindFirstChild("Animals")
	if animals then
		table.insert(ex, animals)
	end
	overlap.FilterDescendantsInstances = ex
	for _, part in ipairs(Workspace:GetPartBoundsInRadius(pos + V(0, 1.2, 0), 0.9, overlap)) do
		-- ลำต้น/ตัวหินของ node ที่ตีอยู่ (ชนได้หรือไม่ก็ตาม) หรือของแข็งชิ้นอื่น
		if (avoid and part:IsDescendantOf(avoid) and part.Transparency < 1) or (part.CanCollide and part.Transparency < 1) or part.Name == "Collider" then
			return true
		end
	end
	return false
end

local function surfaceFor(pos, origin)
	local T = terrainTop(pos.X, pos.Z, math.max(pos.Y, origin.Y) + 60)
	if T and T.Position.Y > pos.Y + 8 then
		-- เหนือหัวเป็นเพดานดิน (ถ้ำ/เกาะลอย) -> หาผิวที่ใกล้ระดับตัวของแทน
		T = terrainTop(pos.X, pos.Z, pos.Y + 2) or T
	end
	local S = groundBelow(pos.X, pos.Z, pos.Y + 1.5)
	if S and (not T or S.Position.Y >= T.Position.Y - 0.5) then
		return S
	end
	return T
end

-- หาจุดวางของที่ไม่ทับชิ้นอื่น (ตัดไม้/ล่าทีละหลายชิ้น หรือทิ้งของจากกระสอบรัวๆ เคยกองซ้อนกันเป็นตั้ง)
--   ไล่วงรอบจุดกลางทีละชั้น (ในพัดฝั่งผู้เล่นถ้ามี dir) เอาจุดแรกที่ไม่ทับของบนพื้น/ที่กำลังตก และไม่ชนลำต้น/กำแพง
--   ไม่มีจุดว่างเลย = เอาจุดที่ห่างของอื่นมากที่สุด · คืน จุด, รัศมีของชิ้นนี้
local function freeSpot(m, pos, rng, a, dist, dir, avoid)
	local ext = m:GetExtentsSize()
	local myR = math.max(ext.X, ext.Z) * 0.45 + 0.4
	local others = {}
	for om, od in pairs(drops) do
		local op = od.Land or (om.PrimaryPart and om.PrimaryPart.Position)
		if om ~= m and op and ((op - pos) * V(1, 0, 1)).Magnitude < dist + 24 then
			table.insert(others, { op, od.R or 1 })
		end
	end
	local function clearance(p)
		local c = math.huge
		for _, o in ipairs(others) do
			c = math.min(c, ((o[1] - p) * V(1, 0, 1)).Magnitude - o[2])
		end
		return c - myR
	end
	local base = dir and math.atan2(dir.Z, dir.X) or a
	local fan = dir and math.rad(75) or math.pi
	local land = pos + V(math.cos(a) * dist, 0, math.sin(a) * dist)
	local bestP, bestC = nil, -math.huge
	for ringI = 0, 8 do
		local r = dist + ringI * (myR * 1.6)
		local n = r < 0.1 and 1 or math.max(3, math.floor((fan * 2 * r) / (myR * 2.2)))
		local start = rng:NextInteger(0, n - 1) -- เริ่มมุมสุ่ม (ไม่ไปกองที่ขอบพัดก่อน)
		for kk = 0, n - 1 do
			local k = (kk + start) % n
			local t = n == 1 and 0.5 or k / (n - 1)
			local aa = base - fan + t * fan * 2 + (rng:NextNumber() - 0.5) * 0.15
			local cand = pos + V(math.cos(aa) * r, 0, math.sin(aa) * r)
			if not blocked(cand, avoid) then
				local c = clearance(cand)
				if c >= 0 then
					return cand, myR
				elseif c > bestC then
					bestP, bestC = cand, c
				end
			end
		end
	end
	return bestP or land, myR
end

-- ตรึงของลงพื้น: ถ้าวางอยู่บนพื้นดีแล้วไม่ขยับ (ท่าล้มตามธรรมชาติ) · ลอย/จมดิน/ทะลุโลก -> วางใหม่บนผิวพื้น
local function place(m, origin, force)
	local root = m.PrimaryPart
	if not (root and m.Parent) then
		return
	end
	root.Anchored = true
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	local pos = root.Position
	local hit = pos.Y > origin.Y - FALL_LIMIT and surfaceFor(pos, origin)
	if not hit then
		pos = origin
		hit = surfaceFor(origin, origin)
	end
	if hit then
		local half = root.Size.Y / 2
		local gap = pos.Y - (hit.Position.Y + half)
		-- จมดินแม้นิดเดียว / ลอยเกินครึ่งตัว -> วางใหม่บนผิว (นอนเอียงตามธรรมชาติบนพื้นปล่อยไว้)
		if force or pos ~= root.Position or gap < -0.35 or gap > math.max(root.Size.X, root.Size.Y, root.Size.Z) * 0.6 then
			local _, ry = root.CFrame:ToEulerAnglesYXZ()
			m:PivotTo(CF(hit.Position + V(0, half, 0)) * ANG(0, ry, 0))
		end
	end
	-- ตรึงแล้วไม่ต้องชนกับผู้เล่น (กล่องใสของโมเดล Store จะได้ไม่ขวางทาง) · เมาส์ยังชี้โดน
	root.CanCollide = false
end

local function settle(m, origin)
	task.spawn(function()
		local root = m.PrimaryPart
		local t0 = os.clock()
		local still = 0
		while m.Parent and root.Parent and not root.Anchored do
			task.wait(0.2)
			local t = os.clock() - t0
			if root.Position.Y < origin.Y - FALL_LIMIT or t > SETTLE_MAX then
				break
			end
			if t > 0.6 and root.AssemblyLinearVelocity.Magnitude < 1 then
				still += 1
				if still >= 2 then
					break
				end
			else
				still = 0
			end
		end
		place(m, origin)
	end)
end

---------------------------------------------------------------- หน้าตาของแต่ละชนิด
local function piece(model, size, color, material, shape, cf)
	local p = Instance.new("Part")
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanTouch = false
	p.CastShadow = true
	p.Massless = true
	p.CFrame = cf or CF()
	p.Parent = model
	return p
end

local function log(m, cf, len)
	local bark = piece(m, V(len, 0.95, 0.95), C(104, 72, 46), Enum.Material.Wood, Enum.PartType.Cylinder, cf)
	for i = -1, 1, 2 do
		piece(m, V(0.06, 0.82, 0.82), C(206, 168, 112), Enum.Material.Wood, Enum.PartType.Cylinder, cf * CF(i * len / 2, 0, 0))
	end
	return bark
end

local function rock(m, cf, color, material, s)
	s = s or 1
	local r = piece(m, V(1.5, 1.05, 1.3) * s, color, material or Enum.Material.Slate, Enum.PartType.Ball, cf)
	piece(m, V(0.9, 0.8, 0.9) * s, color:Lerp(Color3.new(0, 0, 0), 0.12), material or Enum.Material.Slate, Enum.PartType.Ball, cf * CF(0.45 * s, 0.15 * s, 0.2 * s))
	return r
end

local LOOKS = {
	Wood = function(m, n)
		local root = log(m, CF(), 2.6)
		if n >= 3 then
			log(m, CF(0.2, 0, 0.95) * ANG(0, 0.15, 0), 2.4)
			log(m, CF(0.1, 0.8, 0.48) * ANG(0, -0.1, 0), 2.5)
		elseif n == 2 then
			log(m, CF(0.2, 0, 0.95) * ANG(0, 0.15, 0), 2.4)
		end
		return root
	end,
	Stone = function(m)
		return rock(m, CF(), C(140, 140, 146))
	end,
	Coal = function(m)
		return rock(m, CF(), C(34, 32, 36), Enum.Material.Basalt, 0.85)
	end,
	Iron = function(m)
		local r = rock(m, CF(), C(120, 108, 100))
		for i = 1, 3 do
			piece(m, V(0.3, 0.3, 0.3), C(214, 140, 90), Enum.Material.Metal, Enum.PartType.Ball, CF(math.cos(i * 2) * 0.55, 0.35, math.sin(i * 2) * 0.5))
		end
		return r
	end,
	Fiber = function(m)
		local r = piece(m, V(1.6, 0.7, 0.7), C(150, 186, 92), Enum.Material.Grass, Enum.PartType.Cylinder)
		piece(m, V(0.2, 0.78, 0.78), C(120, 90, 60), Enum.Material.Fabric, Enum.PartType.Cylinder)
		return r
	end,
	Pelt = function(m)
		local r = piece(m, V(2.2, 0.25, 1.6), C(150, 110, 76), Enum.Material.Fabric)
		piece(m, V(1.8, 0.26, 1.2), C(176, 136, 96), Enum.Material.Fabric, nil, CF(0, 0.05, 0))
		return r
	end,
	Bone = function(m)
		local r = piece(m, V(1.8, 0.32, 0.32), C(232, 226, 206), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		for i = -1, 1, 2 do
			piece(m, V(0.5, 0.5, 0.5), C(236, 230, 212), Enum.Material.SmoothPlastic, Enum.PartType.Ball, CF(i * 0.9, 0, 0.15))
			piece(m, V(0.5, 0.5, 0.5), C(236, 230, 212), Enum.Material.SmoothPlastic, Enum.PartType.Ball, CF(i * 0.9, 0, -0.15))
		end
		return r
	end,
	Berries = function(m)
		local leaf = piece(m, V(1.2, 0.15, 1.2), C(70, 130, 60), Enum.Material.Grass)
		for i = 1, 6 do
			local a = i / 6 * math.pi * 2
			piece(m, V(0.42, 0.42, 0.42), C(190, 34, 80), Enum.Material.SmoothPlastic, Enum.PartType.Ball, CF(math.cos(a) * 0.32, 0.25, math.sin(a) * 0.32))
		end
		return leaf
	end,
	RawMeat = function(m)
		local r = piece(m, V(1.4, 0.6, 1), C(206, 80, 84), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		piece(m, V(0.9, 0.18, 0.18), C(240, 232, 214), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, CF(0.8, 0, 0))
		return r
	end,
	-- ปลา: ตัวรี + หางสามเหลี่ยม + ตา (ดิบ = เงินฟ้า · ย่าง = น้ำตาลไหม้ เสียบไม้)
	RawFish = function(m)
		local r = piece(m, V(1.5, 0.55, 0.7), C(120, 170, 200), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		piece(m, V(0.12, 0.6, 0.55), C(90, 130, 170), Enum.Material.SmoothPlastic, nil, CF(-0.85, 0, 0) * ANG(0, 0, math.rad(45)))
		piece(m, V(0.12, 0.12, 0.12), C(20, 20, 24), Enum.Material.SmoothPlastic, Enum.PartType.Ball, CF(0.55, 0.08, 0.26))
		piece(m, V(0.12, 0.12, 0.12), C(20, 20, 24), Enum.Material.SmoothPlastic, Enum.PartType.Ball, CF(0.55, 0.08, -0.26))
		return r
	end,
	CookedFish = function(m)
		local r = piece(m, V(1.5, 0.55, 0.7), C(176, 112, 52), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		piece(m, V(0.12, 0.6, 0.55), C(120, 70, 30), Enum.Material.SmoothPlastic, nil, CF(-0.85, 0, 0) * ANG(0, 0, math.rad(45)))
		piece(m, V(2.4, 0.1, 0.1), C(200, 170, 120), Enum.Material.Wood, Enum.PartType.Cylinder, CF(0.1, 0, 0))
		for i = -1, 1 do
			piece(m, V(0.08, 0.5, 0.08), C(70, 40, 20), Enum.Material.SmoothPlastic, nil, CF(i * 0.35, 0.05, 0) * ANG(0, 0, math.rad(15)))
		end
		return r
	end,
	CookedMeat = function(m)
		local r = piece(m, V(1.4, 0.6, 1), C(136, 70, 36), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		piece(m, V(0.9, 0.18, 0.18), C(240, 232, 214), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, CF(0.8, 0, 0))
		return r
	end,
}

local function gem(m, color)
	local r = piece(m, V(0.9, 1.3, 0.9), color, Enum.Material.Neon, nil, ANG(0, math.rad(45), 0))
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = 10
	l.Brightness = 1.5
	l.Shadows = false
	l.Parent = r
	return r
end

local function bundle(m, color)
	local r = piece(m, V(1.2, 1, 1.2), color, Enum.Material.Fabric)
	piece(m, V(1.25, 0.2, 1.25), C(120, 90, 60), Enum.Material.Fabric, nil, CF(0, 0.2, 0))
	return r
end

-- ขนาดของตก (ด้านยาวสุด, stud) เมื่อใช้โมเดลจาก Creator Store
local STORE_SIZE = {
	RawFish = 2, CookedFish = 1.6,
	Fiber = 1.8, Bone = 1.9, Berries = 1.9, RawMeat = 1.6, CookedMeat = 1.6, Stew = 1.6, Bandage = 1.4, BerryJuice = 1.7, BerryPie = 1.6, HerbSalve = 1.2,
	Wood = 2.4, Pelt = 2, TerraCore = 1.4, TidePearl = 1.3, GaleFeather = 1.8,
	SwiftPotion = 1.4, RegenPotion = 1.4, SightPotion = 1.4, WardPotion = 1.3, GlowShroom = 1.7,
	Stone = 1.8, Iron = 1.7, Coal = 1.8, TerraHeart = 1.5, TideHeart = 1.5, FrostHeart = 1.5, EmberHeart = 1.5, Medkit = 1.4, EmberShard = 1.5,
}

-- โมเดลจาก Store: กล่องใส (Root ชนพื้น) + ชิ้นโมเดลเชื่อมติด
local function storeLook(m, id)
	local src, box = ItemModels.Clone(id, STORE_SIZE[id] or 1.7)
	local root = piece(m, Vector3.new(math.max(box.X, 0.4), math.max(box.Y, 0.4), math.max(box.Z, 0.4)), C(255, 255, 255))
	root.Transparency = 1
	for _, p in ipairs(src:GetDescendants()) do
		if p:IsA("BasePart") then
			p.Anchored, p.CanCollide, p.CanTouch, p.Massless = false, false, false, true
		end
	end
	for _, c in ipairs(src:GetChildren()) do
		c.Parent = m
	end
	src:Destroy()
	-- พลังธาตุ/ของหายาก: เรืองแสงสีของไอเทม (มองเห็นตอนกลางคืน)
	local item = Items.Data[id]
	if item.Category == "Essence" or item.Category == "Relic" then
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness, l.Shadows = item.Color or C(255, 255, 255), 10, 1.5, false
		l.Parent = root
	end
	return root
end

-- ออร่าของพลังธาตุ: เปลวไฟอนิเมะเกาะตัว + ประกายดาว (เหมือนอาวุธธาตุ)
local ESSENCE_AURA = {
	TerraCore = { C(255, 200, 90), C(170, 110, 40) },
	GaleFeather = { C(235, 250, 255), C(150, 215, 255) },
	EmberShard = { C(255, 140, 40), C(255, 40, 20) },
	TerraHeart = { C(170, 255, 120), C(60, 160, 40) },
	TideHeart = { C(150, 225, 255), C(30, 120, 220) },
	FrostHeart = { C(240, 250, 255), C(150, 210, 255) },
	EmberHeart = { C(255, 170, 70), C(230, 50, 20) },
}
local function essenceAura(root, id)
	local col = ESSENCE_AURA[id]
	if not col then
		return
	end
	local seq = ColorSequence.new(col[1], col[2])
	local s = math.max(root.Size.X, root.Size.Y, root.Size.Z)
	local f = Instance.new("ParticleEmitter")
	f.Texture = "rbxassetid://16676455805" -- เปลวไฟ 4x4 (VFXPack Fire-Aura)
	f.FlipbookLayout, f.FlipbookMode = Enum.ParticleFlipbookLayout.Grid4x4, Enum.ParticleFlipbookMode.OneShot
	f.Color, f.LightEmission, f.LightInfluence, f.Brightness = seq, 0.8, 0, 2
	f.Shape, f.LockedToPart, f.ZOffset = Enum.ParticleEmitterShape.Box, true, -0.3
	f.Rate, f.Lifetime, f.Speed = 16, NumberRange.new(0.4, 0.6), NumberRange.new(0.4, 0.9)
	f.EmissionDirection, f.SpreadAngle, f.Acceleration = Enum.NormalId.Top, Vector2.new(15, 15), V(0, 3, 0)
	f.Rotation = NumberRange.new(-20, 20)
	f.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, s * 0.45), NumberSequenceKeypoint.new(0.5, s * 0.6), NumberSequenceKeypoint.new(1, s * 0.2) })
	f.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.2, 0.1), NumberSequenceKeypoint.new(0.7, 0.3), NumberSequenceKeypoint.new(1, 1) })
	f.Parent = root
	local st = Instance.new("ParticleEmitter")
	st.Texture = "rbxassetid://17087151546" -- ประกายดาว (VFXPack RNG-Aura)
	st.Color, st.LightEmission, st.LightInfluence, st.Brightness = seq, 1, 0, 3
	st.Shape, st.Rate, st.Lifetime = Enum.ParticleEmitterShape.Box, 6, NumberRange.new(0.6, 1)
	st.Speed, st.SpreadAngle, st.Drag = NumberRange.new(0.8, 2), Vector2.new(180, 180), 3
	st.Rotation = NumberRange.new(-180, 180)
	st.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.3), NumberSequenceKeypoint.new(1, 0) })
	st.Parent = root
end

-- เศษอัคคี: กระจุกคริสตัลแดงแหลม (โมเดลที่เลือกเป็น Union ดึงมาใช้ไม่ได้ เลยปั้นทรงเดียวกัน)
local function emberCrystal(m)
	local glass, core = C(235, 45, 35), C(255, 120, 60)
	local root = piece(m, V(0.42, 1.9, 0.42), glass, Enum.Material.Glass, nil, CF(0, 0.15, 0) * ANG(0, math.rad(45), 0))
	root.Transparency = 0.1
	piece(m, V(0.18, 1.5, 0.18), core, Enum.Material.Neon, nil, CF(0, 0.1, 0))
	for i = 0, 4 do
		local a = i / 5 * math.pi * 2
		local h = 0.8 + (i % 2) * 0.35
		local p = piece(m, V(0.26, h, 0.26), glass, Enum.Material.Glass, nil,
			CF(math.cos(a) * 0.3, -0.75 + h / 2, math.sin(a) * 0.3) * ANG(math.sin(a) * 0.5, a, -math.cos(a) * 0.5))
		p.Transparency = 0.1
	end
	return root
end

-- จัดโมเดล tmp ให้เป็นของตกพื้น: ย่อให้ด้านยาวสุด <= maxLen · flat = วางนอน (ด้านบางสุดชี้ขึ้น) · คืน Root ใส (กล่องชนพื้น)
local function placeLook(m, tmp, maxLen, flat)
	for _, d in ipairs(tmp:GetDescendants()) do
		if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("Sound") then
			d:Destroy()
		end
	end
	-- ชิ้นล่องหน (กล่องชน/จุดยึดในโมเดล) ทำให้กรอบใหญ่เกินจริง -> ของย่อจนเล็กจิ๋ว: ตัดทิ้งถ้าไม่มีเอฟเฟกต์ติดอยู่
	local visible = 0
	for _, p in ipairs(tmp:GetDescendants()) do
		if p:IsA("BasePart") and p.Transparency < 0.99 then
			visible += 1
		end
	end
	if visible > 0 then
		for _, p in ipairs(tmp:GetDescendants()) do
			if p:IsA("BasePart") and p.Transparency >= 0.99 and not p:FindFirstChildWhichIsA("ParticleEmitter", true)
				and not p:FindFirstChildWhichIsA("Fire", true) and not p:FindFirstChildWhichIsA("Light", true) and not p:FindFirstChildWhichIsA("Attachment")
				and not p:FindFirstChildWhichIsA("BasePart", true) then
				p:Destroy()
			end
		end
	end
	local _, size = tmp:GetBoundingBox()
	local long = math.max(size.X, size.Y, size.Z)
	if long <= 0.05 then
		tmp:Destroy()
		return nil
	end
	if long > maxLen then
		pcall(function()
			tmp:ScaleTo(tmp:GetScale() * maxLen / long)
		end)
	end
	local cf
	cf, size = tmp:GetBoundingBox()
	local rot, box = CFrame.identity, size
	if flat then
		if size.X <= size.Y and size.X <= size.Z then
			rot, box = ANG(0, 0, math.pi / 2), V(size.Y, size.X, size.Z)
		elseif size.Z <= size.Y then
			rot, box = ANG(math.pi / 2, 0, 0), V(size.X, size.Z, size.Y)
		end
	end
	local to = rot * cf:Inverse()
	for _, p in ipairs(tmp:GetDescendants()) do
		if p:IsA("BasePart") then
			p.CFrame = to * p.CFrame
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, false, true
			if p.Name == "Handle" then
				p.Name = "Grip"
			end
		end
	end
	for _, c in ipairs(tmp:GetChildren()) do
		c.Parent = m
	end
	tmp:Destroy()
	local root = piece(m, V(math.max(box.X, 0.4), math.max(box.Y, 0.4), math.max(box.Z, 0.4)), C(255, 255, 255))
	root.Transparency = 1
	return root
end

-- อาวุธ/เครื่องมือ: ใช้โมเดลเดียวกับตอนถือ (ToolFactory) วางนอนบนพื้น · เดิมไม่มีโมเดลดรอป = กล่องผ้าสีเข้ม (ดูเหมือนหนังสัตว์)
local function toolLook(m, id)
	local ToolFactory = require(script.Parent.ToolFactory)
	local ok, tool = pcall(ToolFactory.Build, id)
	if not ok or not tool then
		return nil
	end
	local tmp = Instance.new("Model")
	for _, c in ipairs(tool:GetChildren()) do
		c.Parent = tmp
	end
	tool:Destroy()
	return placeLook(m, tmp, 4, true)
end

-- เกราะ: โมเดลเกราะแข็งชุดเดียวกับที่สวม (Assets.Armor/<id>) ตั้งตรงบนพื้น
local function armorLook(m, id)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local src = assets and assets:FindFirstChild("Armor") and assets.Armor:FindFirstChild(id)
	if not src then
		return nil
	end
	local tmp = Instance.new("Model")
	for _, c in ipairs(src:GetChildren()) do
		c:Clone().Parent = tmp
	end
	-- ย่อตามขนาดส่วนที่มองเห็นจริง (ArmorModels.FIT.Ref) · กรอบโมเดลบางชิ้นใหญ่เกินตัวเกราะ (เกราะเหล็กเคยเล็กจิ๋ว)
	local fit = require(ReplicatedStorage.Shared.ArmorModels).FIT[id]
	if fit then
		pcall(function()
			tmp:ScaleTo(tmp:GetScale() * 2.3 / math.max(fit.Ref.X, fit.Ref.Y, fit.Ref.Z))
		end)
		return placeLook(m, tmp, 4, false)
	end
	return placeLook(m, tmp, 2.4, false)
end

-- สิ่งก่อสร้าง (ชุดที่ยังไม่ได้วาง): โมเดลเดียวกับตอนวางจริง (StructureModels) ย่อเหลือชิ้นเล็กตั้งบนพื้น
--   เดิมสิ่งก่อสร้างที่ไม่มีโมเดล Store (ประตู/กล่องเก็บของ/หม้อปรุงยา/หินวาร์ป) = กล่องผ้าสำรอง
local function structLook(m, id)
	local ok, src = pcall(require(ReplicatedStorage.Shared.StructureModels).Build, id)
	if not ok or not src then
		return nil
	end
	local tmp = Instance.new("Model")
	for _, c in ipairs(src:GetChildren()) do
		c.Parent = tmp
	end
	src:Destroy()
	for _, d in ipairs(tmp:GetDescendants()) do
		if d:IsA("ProximityPrompt") or d:IsA("ClickDetector") or d:IsA("BillboardGui") or d:IsA("SurfaceGui") then
			d:Destroy()
		elseif d:IsA("Light") then
			d.Range = math.min(d.Range, 8)
		end
	end
	return placeLook(m, tmp, 3, false)
end

local function build(id, n)
	local item = Items.Data[id]
	local m = Instance.new("Model")
	m.Name = "Drop_" .. id
	-- สตรีมมิ่งส่งทั้งโมเดลทีเดียว (ไม่งั้น client อาจได้ชิ้นส่วนแต่ไม่ได้ Root -> ชี้/เก็บไม่ได้)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local look = LOOKS[id]
	local root
	if ItemModels.Has(id) then
		root = storeLook(m, id)
		m:SetAttribute("LookSource", "Store")
	elseif Items.Tools[id] or Items.Sacks[id] then
		root = toolLook(m, id)
		m:SetAttribute("LookSource", root and "Tool" or nil)
	elseif item.Category == "Armor" then
		root = armorLook(m, id)
		m:SetAttribute("LookSource", root and "Armor" or nil)
	elseif item.Category == "Structure" then
		root = structLook(m, id)
		m:SetAttribute("LookSource", root and "Structure" or nil)
	end
	if root then
		-- (ได้โมเดลแล้ว)
	elseif id == "EmberShard" then
		root = emberCrystal(m)
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness, l.Shadows = item.Color, 10, 1.5, false
		l.Parent = root
	elseif look then
		root = look(m, n)
	elseif item.Category == "Essence" or item.Category == "Relic" then
		root = gem(m, item.Color or C(255, 255, 255))
	else
		root = bundle(m, item.Color or C(200, 190, 170))
		m:SetAttribute("LookSource", "Bundle") -- กล่องผ้าสำรอง (ยังไม่มีโมเดล)
	end
	essenceAura(root, id)
	root.Name = "Root"
	root.CanCollide = true
	root.Massless = false
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") and p ~= root then
			local w = Instance.new("WeldConstraint")
			w.Part0 = root
			w.Part1 = p
			w.Parent = p
		end
	end
	m.PrimaryPart = root
	-- ยา/อาวุธ/เกราะ/สิ่งก่อสร้าง (ไม่กินที่กระสอบ) = เก็บเข้าแถบเครื่องมือได้เลย ไม่ต้องถือกระสอบ (client เปิดปุ่ม E ให้ตลอด)
	m:SetAttribute("Direct", not Items.Bulk(id))
	-- ป้ายชื่อ (เห็นเมื่อเข้าใกล้)
	local bb = Instance.new("BillboardGui")
	bb.Name = "Label"
	bb.Size = UDim2.fromOffset(120, 26)
	bb.StudsOffsetWorldSpace = V(0, 1.8, 0)
	bb.MaxDistance = 28
	bb.AlwaysOnTop = false
	bb.LightInfluence = 0
	local t = Instance.new("TextLabel")
	t.Name = "Text"
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBold
	t.TextSize = 15
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextStrokeTransparency = 0.4
	t.Parent = bb
	bb.Parent = root
	local pr = Instance.new("ProximityPrompt")
	pr.Name = "Pickup"
	pr.ActionText = Items.Bulk(id) and "Put in Sack" or "Pick Up"
	pr.KeyboardKeyCode = Enum.KeyCode.E
	pr.HoldDuration = 0
	pr.MaxActivationDistance = PROMPT_RANGE
	pr.RequiresLineOfSight = false
	pr.Style = Enum.ProximityPromptStyle.Default
	pr.Enabled = false -- client เปิดเฉพาะชิ้นที่โฟกัส (กรอบขาว)
	pr.Parent = root
	if item.Category == "Food" or item.Category == "Medical" then
		local use = Instance.new("ProximityPrompt")
		use.Name = "Use"
		use.ActionText = item.Category == "Food" and "Eat" or "Use"
		use.KeyboardKeyCode = Enum.KeyCode.R
		use.HoldDuration = 0.4
		use.MaxActivationDistance = PROMPT_RANGE
		use.RequiresLineOfSight = false
		use.Enabled = false
		use.UIOffset = Vector2.new(0, 60)
		use.Parent = root
	end
	return m, root
end

local function refresh(m)
	local d = drops[m]
	if not d then
		return
	end
	local name = Items.DisplayName(d.Id)
	local text = d.Count > 1 and (name .. " ×" .. d.Count) or name
	local root = m.PrimaryPart
	root.Label.Text.Text = text
	root.Pickup.ObjectText = text
	m:SetAttribute("Count", d.Count)
end

function DropService:Remove(m)
	drops[m] = nil
	dragging[m] = nil
	m:Destroy()
end

---------------------------------------------------------------- สร้างของตก
-- ดรอปของรางวัล: วัตถุดิบ/แก่นธาตุ x Config.LootMult (เศษ = สุ่มปัด) -> คืนจำนวนที่ออกจริง
local SCALED = { Resource = true, Essence = true }
local lootRng = Random.new()
function DropService:SpawnLoot(id, n, pos, opts)
	local info = Items.Data[id]
	if info and SCALED[info.Category] then
		local x = n * Config.LootMult
		n = math.floor(x) + (lootRng:NextNumber() < x % 1 and 1 or 0)
	end
	if n > 0 then
		self:Spawn(id, n, pos, opts)
	end
	return n
end

function DropService:Spawn(id, n, pos, opts)
	n = math.floor(n or 1)
	if n <= 0 or not Items.Data[id] then
		return
	end
	opts = opts or {}
	-- รวมกับกองเดิมที่อยู่ใกล้ (ของที่โยนไม่รวม จะได้ลอยไปถึงเป้า)
	for m, d in pairs((opts.Velocity or opts.Arc) and {} or drops) do
		if d.Id == id and d.Count < STACK_MAX and m.PrimaryPart and (m.PrimaryPart.Position - pos).Magnitude < MERGE_RADIUS then
			local add = math.min(n, STACK_MAX - d.Count)
			d.Count += add
			d.Born = os.clock()
			n -= add
			refresh(m)
			if n <= 0 then
				return m
			end
		end
	end
	local last
	while n > 0 do
		local c = math.min(n, STACK_MAX)
		n -= c
		local m, root = build(id, c)
		local rng = self.rng
		local a = rng:NextNumber() * math.pi * 2
		local spread = opts.Spread or 2.5
		-- ย้ายทั้งโมเดล (PivotTo) ไม่ใช่แค่ Root: ตอนยังไม่อยู่ใน Workspace รอยเชื่อมยังไม่ทำงาน
		-- ถ้าย้ายแค่ Root ชิ้นที่มองเห็นจะค้างอยู่ที่จุด 0,0,0 ใต้ดิน (เห็นแต่ป้ายชื่อ)
		if opts.Velocity or opts.Arc then
			m:PivotTo(CF(pos) * ANG(0, rng:NextNumber() * 6.28, 0))
		else
			m:PivotTo(CF(pos + V(math.cos(a) * spread * rng:NextNumber(), 2.2, math.sin(a) * spread * rng:NextNumber())) * ANG(0, rng:NextNumber() * 6.28, 0))
		end
		m:SetAttribute("ItemId", id)
		m.Parent = folder
		-- เซิร์ฟเวอร์คิดฟิสิกส์เอง: ถ้าให้เครื่องผู้เล่นคิด ของจะตกทะลุพื้นที่ยังสตรีมมาไม่ถึง
		pcall(root.SetNetworkOwner, root, nil)
		local fling = opts.Fling or 7 -- แรงกระเด็นด้านข้าง (ResourceService ใช้ค่าต่ำ ให้ของแต่ละชนิดกองแยกกัน ไม่ปนกัน)
		root.AssemblyLinearVelocity = opts.Velocity or V(math.cos(a) * fling, 16, math.sin(a) * fling)
		root.AssemblyAngularVelocity = V(rng:NextNumber() * 4, rng:NextNumber() * 4, rng:NextNumber() * 4)
		drops[m] = { Id = id, Count = c, Born = os.clock(), By = opts.By, NoStat = opts.NoStat or opts.Place } -- NoStat: ของที่ผู้เล่นทิ้ง/วาง ไม่นับเลเวลคลาสซ้ำ
		table.insert(order, m)
		refresh(m)
		root.Pickup.Triggered:Connect(function(player)
			self:Pickup(player, m)
		end)
		local use = root:FindFirstChild("Use")
		if use then
			use.Triggered:Connect(function(player)
				self:UseDrop(player, m)
			end)
		end
		-- โยนเข้าเป้า (กองไฟ/เครื่องบด): ลอยเป็นเส้นโค้งด้วยสคริปต์ ไม่ใช้ฟิสิกส์
		--   (เดิมใช้ความเร็ว -> ชนตัวผู้เล่น/กระสอบในมือ/ท่อนฟืนแล้วพุ่งขึ้นฟ้า)
		if opts.Arc then
			m:SetAttribute("Thrown", true) -- ของที่โยนเข้ากองไฟ/เครื่องบด: client ไม่เลือกเป็นของโฟกัส (ไม่แย่งปุ่ม E/R ของกองไฟ)
			root.Anchored = true
			root.CanCollide = false
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
			local from, to = pos, opts.Arc
			local dur = math.clamp((to - from).Magnitude / 22, 0.35, 0.9)
			local h = 2.5 + (to - from).Magnitude * 0.12
			local spin = rng:NextNumber() * 6.28
			task.spawn(function()
				local t0 = os.clock()
				while m.Parent and root.Parent do
					local k = math.min((os.clock() - t0) / dur, 1)
					local p = from:Lerp(to, k) + V(0, 4 * h * k * (1 - k), 0)
					m:PivotTo(CF(p) * ANG(k * 4, spin, k * 2))
					if k >= 1 then
						break
					end
					task.wait()
				end
				place(m, to, true)
			end)
			last = m
			continue
		end
		-- หยุดเด้งแล้วตรึงลงพื้น (ประหยัดฟิสิกส์ + ผู้เล่นเตะไม่กระเด็น + กันลอย/จมดิน)
		if opts.Place then
			-- วางลงพื้นทันที ไม่ปล่อยฟิสิกส์ (ของที่ผู้เล่นทิ้ง: ไม่ชนตัว/กระสอบแล้วกระเด็น)
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
			-- วางตรงหน้าตัว ถ้ามีของวางอยู่แล้วขยับไปข้างๆ (ไม่ซ้อนทับกัน)
			local land, myR = freeSpot(m, pos, rng, a, 0, nil, nil)
			m:PivotTo(CF(land + V(0, 2.2, 0)) * ANG(0, rng:NextNumber() * 6.28, 0))
			place(m, land + V(0, 1, 0), true)
			drops[m].Land, drops[m].R = m.PrimaryPart and m.PrimaryPart.Position or land, myR
		elseif opts.Velocity then
			settle(m, pos + V(0, 1, 0))
		else
			-- ดรอปจากการตี/ล่า: เด้งเป็นเส้นโค้งสั้นๆ ด้วยสคริปต์ แล้ววางบนพื้น (ไม่ใช้ฟิสิกส์)
			--   เดิมใช้ฟิสิกส์ -> ชนตัวผู้เล่น/ขวานที่เหวี่ยง/ต้นไม้ที่ล้ม แล้วกระเด็นไปไกล
			root.Anchored = true
			root.CanCollide = false
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
			local from = m:GetPivot().Position
			if opts.Dir then
				-- กระจายเป็นพัดหันไปทางผู้เล่น (±70°) ไม่ย้อนเข้าหาตัว node
				local base = math.atan2(opts.Dir.Z, opts.Dir.X)
				a = base + (rng:NextNumber() * 2 - 1) * math.rad(70)
			end
			local dist = spread * (0.6 + rng:NextNumber() * 0.8)
			local land, myR = freeSpot(m, pos, rng, a, dist, opts.Dir, opts.Avoid)
			local hit = surfaceFor(land + V(0, 3, 0), pos + V(0, 1, 0))
			local to = hit and (hit.Position + V(0, root.Size.Y / 2, 0)) or land
			drops[m].Land, drops[m].R = to, myR
			local spin = rng:NextNumber() * 6.28
			local dur = 0.45
			task.spawn(function()
				local t0 = os.clock()
				while m.Parent and root.Parent do
					local k = math.min((os.clock() - t0) / dur, 1)
					local p = from:Lerp(to, k) + V(0, 3.2 * 4 * k * (1 - k), 0)
					m:PivotTo(CF(p) * ANG(0, spin + k * 3, 0))
					if k >= 1 then
						break
					end
					task.wait()
				end
				place(m, to, true)
			end)
		end
		if id == BODY and self.ctx.Services.BodyService then
			self.ctx.Services.BodyService:Dress(m, opts.BodyOf)
		end
		last = m
	end
	-- จำกัดจำนวนรวม: ทิ้งของเก่านอกแคมป์ก่อน (ของที่กองไว้ในแคมป์ไม่โดน)
	if #order > MAX_DROPS then
		local keep = {}
		local over = -MAX_DROPS
		for _ in pairs(drops) do
			over += 1
		end
		for _, old in ipairs(order) do
			if drops[old] and over > 0 and not self:InCamp(old) and drops[old].Id ~= BODY then
				over -= 1
				self:Remove(old)
			elseif drops[old] then
				table.insert(keep, old)
			end
		end
		while #keep > MAX_DROPS do
			self:Remove(table.remove(keep, 1))
		end
		order = keep
	end
	return last
end

function DropService:InCamp(m)
	local camp = self.ctx.CampPosition
	local r = m.PrimaryPart
	if not (camp and r) then
		return false
	end
	local cs = self.ctx.Services.CampService
	local radius = cs and cs.CampRadius and cs:CampRadius() or 60
	return ((r.Position - camp) * V(1, 0, 1)).Magnitude <= radius + 10
end

---------------------------------------------------------------- เก็บ
function DropService:Pickup(player, m)
	local d = drops[m]
	local char = player.Character
	if not (d and char and m.PrimaryPart) or self.ctx.Services.SurvivalService:IsIncapacitated(player) then
		return
	end
	if (char:GetPivot().Position - m.PrimaryPart.Position).Magnitude > PICK_RANGE then
		return
	end
	-- ต้องถือกระสอบในมือก่อนถึงจะเก็บได้ (แบบ 99 Nights)
	local inv = self.ctx.Services.InventoryService
	-- ยา/อาวุธ/เกราะ/สิ่งก่อสร้าง เข้าแถบเครื่องมือเลย (ไม่ต้องถือกระสอบ ไม่กินที่กระสอบ — กระสอบเต็มก็เก็บได้)
	if not Items.Bulk(d.Id) then
		if Items.Data[d.Id].Category == "Tool" and not Items.IsMulti(d.Id) and inv:Count(player, d.Id) > 0 then
			-- อาวุธมีได้ชิ้นเดียวต่อชนิด: ไม่เก็บซ้ำ (ไม่งั้นชิ้นที่เก็บหายไปเฉยๆ)
			self.ctx.Notify(player, "You already have " .. Items.DisplayName(d.Id) .. "", "Info")
			return
		end
		-- ลบของบนพื้นก่อนแล้วค่อยใส่กระเป๋า: กดเก็บรัวระหว่างสร้าง Tool = ไม่ได้ซ้ำ (กันของงอก)
		local id, count = d.Id, d.Count
		self:Remove(m)
		inv:Add(player, id, count)
		return
	end
	-- Auto Sack: หยิบกระสอบขึ้นมือให้เอง (ปิดในตั้งค่าได้) · ปิดอยู่ก็ยังเก็บเข้ากระสอบได้ ขอแค่มีกระสอบ
	if not inv:EquipSack(player) and inv:Capacity(player) <= 0 then
		self.ctx.Notify(player, "🎒 You need a sack to carry materials", "Info")
		return
	end
	local got = inv:AddToSack(player, d.Id, d.Count)
	if got > 0 and d.Id == BODY and self.ctx.Services.BodyService then
		self.ctx.Services.BodyService:PushCarried(player, m:GetAttribute("BodyOf")) -- จำว่าร่างในกระสอบเป็นของใคร
	end
	if got > 0 and self.ctx.Services.GuideService then
		pcall(self.ctx.Services.GuideService.OnEvent, self.ctx.Services.GuideService, player, "Pickup", d.Id) -- ไกด์ขั้น "เก็บไม้"
	end
	if got <= 0 then
		self.ctx.Notify(player, string.format("🎒 Sack is full (%d/%d) — unload it at the crafting bench in camp", inv:Used(player), inv:Capacity(player)), "Warn")
		return
	end
	if Items.Data[d.Id].Category == "Food" and not d.NoStat and not d.By then
		self.ctx.Services.DataService:AddClassStat(player, "Food", got) -- เลเวลคลาส (Forager: เก็บอาหารจากสัตว์/หีบ)
	end
	d.Count -= got
	if d.Count <= 0 then
		self:Remove(m)
	else
		refresh(m)
	end
end

-- กิน/ใช้ของบนพื้น 1 ชิ้น
function DropService:UseDrop(player, m)
	local d = drops[m]
	local char = player.Character
	if not (d and char and m.PrimaryPart) or self.ctx.Services.SurvivalService:IsIncapacitated(player)
		or (char:GetPivot().Position - m.PrimaryPart.Position).Magnitude > PICK_RANGE then
		return
	end
	local inv = self.ctx.Services.InventoryService
	local before = inv:Count(player, d.Id)
	inv:Add(player, d.Id, 1, true)
	self.ctx.Services.SurvivalService:UseItem(player, d.Id)
	if inv:Count(player, d.Id) > before then
		-- ใช้ไม่สำเร็จ (เช่นเลือดเต็ม) -> เอาคืนออกจากกระสอบ ของยังอยู่บนพื้น
		inv:Remove(player, d.Id, 1)
		return
	end
	d.Count -= 1
	if d.Count <= 0 then
		self:Remove(m)
	else
		refresh(m)
	end
end

-- ของตกในรัศมี (ใช้กับกองไฟ)
function DropService:Near(pos, radius, height)
	local out = {}
	for m, d in pairs(drops) do
		local r = m.PrimaryPart
		if r and not dragging[m] then
			local off = r.Position - pos
			if Vector3.new(off.X, 0, off.Z).Magnitude < radius and math.abs(off.Y) < (height or radius) then
				table.insert(out, { Model = m, Id = d.Id, Count = d.Count, By = d.By })
			end
		end
	end
	return out
end

-- โยนของจากมือเป็นวิถีโค้งไปตกที่ target
function DropService:Throw(player, id, n, target)
	local char = player.Character
	local head = char and char:FindFirstChild("Head")
	if not head then
		return
	end
	local from = head.Position + Vector3.new(0, 1, 0)
	self:Spawn(id, n, from, { Arc = target, By = player })
end

-- ทิ้งของจากกระสอบ: ยืนชิดกองไฟและหันหน้าเข้าหา -> โยนเข้ากองไฟ (ตั้งใจโยนเอง) ไม่งั้นวางหน้าตัว
--   (เดิมยืนห่าง 18 สตัดก็โยนเข้าไฟ = เหมือนกองไฟดูดของ)
function DropService:DropFromPlayer(player, id, n)
	local inv = self.ctx.Services.InventoryService
	n = math.clamp(math.floor(tonumber(n) or 1), 1, 999)
	if not inv:HoldingSack(player) then
		return
	end
	if id == nil then
		id = inv:LastItem(player)
	end
	if not (id and Items.Data[id] and Items.Bulk(id)) then
		return
	end
	n = math.min(n, inv:Count(player, id))
	local char = player.Character
	if n <= 0 or not char then
		return
	end
	inv:Remove(player, id, n)
	inv:PopOrder(player, id)
	local cf = char:GetPivot()
	local fire = self.ctx.Services.CampService:FirePosition()
	local toFire = fire and (fire - cf.Position) * Vector3.new(1, 0, 1)
	local fireOk = self.ctx.Services.CampService.FireItems[id]
	if fireOk and toFire and toFire.Magnitude < 10 and (toFire.Magnitude < 3 or cf.LookVector:Dot(toFire.Unit) > 0.5) then
		self:Throw(player, id, n, fire + Vector3.new(0, 1, 0))
	else
		-- ของที่เข้ากองไฟไม่ได้: วางหน้าตัว แต่ถ้าตกในวงกองไฟ -> ดันออกไปวางนอกวง
		local pos = cf.Position + cf.LookVector * 5
		if fire then
			local off = (pos - fire) * Vector3.new(1, 0, 1)
			if off.Magnitude < 8 then
				local away = (cf.Position - fire) * Vector3.new(1, 0, 1)
				away = away.Magnitude > 0.5 and away.Unit or (off.Magnitude > 0.1 and off.Unit or Vector3.xAxis)
				pos = Vector3.new(fire.X, pos.Y, fire.Z) + away * 8
				if not fireOk and toFire and toFire.Magnitude < 10 then
					self.ctx.Notify(player, "Only wood and raw meat can go into the fire", "Info")
				end
			end
		end
		if id == BODY then
			-- ร่างเพื่อน: ทีละร่าง พร้อมเจ้าของ (วางในแคมป์ = นับถอยหลังฟื้น)
			local bs = self.ctx.Services.BodyService
			for _ = 1, n do
				local m = self:Spawn(id, 1, pos, { Spread = 0.5, Place = true, BodyOf = bs and bs:PopCarried(player) or 0 })
				if m and bs then
					bs:OnMoved(m, player)
				end
			end
			return
		end
		self:Spawn(id, n, pos, { Spread = 0.5, Place = true })
	end
end

---------------------------------------------------------------- จับ/ลากของ (แบบ 99 Nights · ฝั่ง client: DragClient)
function DropService:StartDrag(player, m)
	local d = drops[m]
	local char = player.Character
	local root = m and m.PrimaryPart
	if not (d and root and char) or m:GetAttribute("Thrown") or m:GetAttribute("Cooking") or not player:GetAttribute("InRun") then
		return
	end
	if (dragging[m] and dragging[m] ~= player) or self.ctx.Services.SurvivalService:IsIncapacitated(player) then
		return
	end
	if (char:GetPivot().Position - root.Position).Magnitude > DRAG_START then
		return
	end
	for om, op in pairs(dragging) do
		if op == player and om ~= m then
			self:StopDrag(player, om) -- จับได้ทีละชิ้น
		end
	end
	dragging[m] = player
	d.By, d.Land = player, nil
	m:SetAttribute("DraggedBy", player.UserId)
	root.Anchored = false
	root.CanCollide = true
	pcall(root.SetNetworkOwner, root, player)
	if d.Id == BODY and self.ctx.Services.BodyService then
		self.ctx.Services.BodyService:OnMoved(m, player)
	end
end

function DropService:StopDrag(player, m)
	if dragging[m] ~= player then
		return
	end
	dragging[m] = nil
	m:SetAttribute("DraggedBy", nil)
	local d = drops[m]
	local root = m.PrimaryPart
	if not (d and root and m.Parent) then
		return
	end
	d.Born = os.clock()
	pcall(root.SetNetworkOwner, root, nil)
	settle(m, root.Position) -- ตกลงพื้นตามฟิสิกส์แล้วตรึง
end

function DropService:IsDragged(m)
	return dragging[m] ~= nil
end

-- [Backspace] ทิ้งของในมือ: ถือกระสอบ = ทิ้งชิ้นล่าสุดในกระสอบ · ถืออาวุธ/เครื่องมือ = ทิ้งทั้งชิ้น · สิ่งปลูกสร้าง/ยา = ทิ้งทีละ 1
-- pick = Tool ที่ลากออกจากแถบ (มือถือ/คอม: ลากไปปล่อยนอกแถบ = ทิ้งชิ้นนั้น · ไม่ต้องถือในมือ)
function DropService:DropHeld(player, pick)
	local inv = self.ctx.Services.InventoryService
	local char = player.Character
	local tool = char and char:FindFirstChildOfClass("Tool")
	-- ของที่ลากมาต้องเป็น Tool ของผู้เล่นคนนี้จริง (อยู่ในมือหรือในเป้ของเขา) กันยิงรีโมตทิ้งของคนอื่น
	if typeof(pick) == "Instance" and pick:IsA("Tool") and pick.Parent
		and (pick.Parent == char or (pick.Parent:IsA("Backpack") and pick.Parent.Parent == player)) then
		tool = pick
	end
	if not tool or not player:GetAttribute("InRun") then
		return
	end
	if tool:GetAttribute("Kind") == "Sack" then
		self:DropFromPlayer(player, nil, 1)
		return
	end
	local id = tool:GetAttribute("StructureKind") or tool:GetAttribute("MedKind") or tool:GetAttribute("ItemId")
	if not (id and Items.Data[id]) or Items.Sacks[id] or inv:Count(player, id) <= 0 then
		return
	end
	if not inv:Remove(player, id, 1) then
		return
	end
	if Items.Data[id].Category == "Tool" then
		if tool:GetAttribute("ItemId") == id and Items.IsMulti(id) then
			tool:Destroy() -- อาวุธซ้ำได้: ลบชิ้นที่เลือกทิ้งพอดี (ไม่ใช่ชิ้นอื่น)
		else
			inv:DestroyTool(player, id)
		end
	else
		inv:SyncStructureTools(player)
	end
	local cf = char:GetPivot()
	self:Spawn(id, 1, cf.Position + cf.LookVector * 5, { Spread = 0.5, Place = true, By = player })
end

function DropService:Init(ctx)
	self.ctx = ctx
	self.rng = Random.new()
	folder = Instance.new("Folder")
	folder.Name = "Drops"
	folder.Parent = Workspace
end

function DropService:Start(ctx)
	ctx.Remotes.Get("PickupDrop").OnServerEvent:Connect(function(player, m)
		if ctx.Services.SurvivalService:IsIncapacitated(player) then
			return
		end
		if typeof(m) == "Instance" and drops[m] then
			self:Pickup(player, m)
		end
	end)
	ctx.Remotes.Get("DragDrop").OnServerEvent:Connect(function(player, m, on)
		if typeof(m) ~= "Instance" or not drops[m] then
			return
		end
		if on == true then
			self:StartDrag(player, m)
		else
			self:StopDrag(player, m)
		end
	end)
	-- ตรวจคนลาก: ออกเกม/ล้ม/ลากห่างตัวเกิน -> หลุดมือ
	task.spawn(function()
		while true do
			task.wait(0.25)
			for m, p in pairs(dragging) do
				local char = p.Parent and p.Character
				local r = m.PrimaryPart
				if not (m.Parent and r) then
					dragging[m] = nil
				elseif not char or ctx.Services.SurvivalService:IsIncapacitated(p)
					or (char:GetPivot().Position - r.Position).Magnitude > DRAG_KEEP then
					self:StopDrag(p, m)
				end
			end
		end
	end)
	ctx.Remotes.Get("DropHeld").OnServerEvent:Connect(function(player, pick)
		if not ctx.Services.SurvivalService:IsIncapacitated(player) then
			self:DropHeld(player, pick)
		end
	end)
	ctx.Remotes.Get("DropItem").OnServerEvent:Connect(function(player, id, n)
		if ctx.Services.SurvivalService:IsIncapacitated(player) then
			return
		end
		if id == nil or type(id) == "string" then
			self:DropFromPlayer(player, id, n)
		end
	end)
	-- หายเองเมื่อเก่าเกิน (ยกเว้นในแคมป์) + เช็กของที่ตรึงแล้วลอยค้าง (เช่นพื้นเดิมเป็นต้นไม้ที่โดนตัดไป)
	task.spawn(function()
		while true do
			task.wait(15)
			local now = os.clock()
			for m, d in pairs(drops) do
				local r = m.PrimaryPart
				if not (m.Parent and r) then
					self:Remove(m)
				elseif dragging[m] then
					-- (กำลังลากอยู่)
				elseif now - d.Born > LIFETIME and not self:InCamp(m) and d.Id ~= BODY then
					self:Remove(m)
				elseif not r.Anchored and not m:GetAttribute("Thrown") and r.AssemblyLinearVelocity.Magnitude < 2 then
					place(m, r.Position) -- (ตัวกันพลาด) ปล่อยมือแล้วไม่ถูกตรึง -> ตรึงลงพื้น
				elseif r.Anchored then
					local surf = surfaceFor(r.Position, r.Position)
					local gap = surf and (r.Position.Y - r.Size.Y / 2 - surf.Position.Y)
					if not surf or gap > 1.5 or gap < -1 then
						place(m, r.Position, true) -- ลอย/จมดิน -> วางใหม่บนผิว
					end
				end
			end
			local keep = {}
			for _, m in ipairs(order) do
				if drops[m] then
					table.insert(keep, m)
				end
			end
			order = keep
		end
	end)
end

return DropService
