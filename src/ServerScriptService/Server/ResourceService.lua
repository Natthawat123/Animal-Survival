--[[
	ResourceService — ของที่เก็บได้ในโลก (แท็ก ResourceNode จาก PropBuilder)
	ตี/ฟัน -> ได้ของตามดาเมจ -> หมดแล้ว (ต้นไม้ล้ม/หินแตก) -> งอกใหม่ภายหลัง
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)

local ResourceService = {}

function ResourceService:Init(ctx)
	self.ctx = ctx
	self.overlap = OverlapParams.new()
	self.overlap.FilterType = Enum.RaycastFilterType.Include
	self.felled = {} -- [ต้นไม้ที่ล้ม] = { Due = os.clock() ที่จะงอกคืน, Night = คืนที่ล้ม (เริ่มรอบใหม่ = งอกหมด) }
end

-- หา node ใกล้จุดนั้นที่สุด
-- รัศมีฐานของ node (ลำต้น/ตัวหิน) แนวนอน: ต้นไม้ใช้ Collider ลำต้น · อื่นๆ ใช้กรอบโมเดล
function ResourceService:Footprint(node)
	local col = node:FindFirstChild("Collider")
	if col and col:IsA("BasePart") then
		return math.max(col.Size.Y, col.Size.Z) / 2
	end
	if node:IsA("Model") then
		local _, size = node:GetBoundingBox()
		return math.clamp(math.min(size.X, size.Z) / 2, 0.5, 8)
	elseif node:IsA("BasePart") then
		return math.clamp(math.min(node.Size.X, node.Size.Z) / 2, 0.5, 8)
	end
	return 1.5
end

function ResourceService:FindNode(position, radius)
	local world = Workspace:FindFirstChild("World")
	if not world then
		return nil
	end
	self.overlap.FilterDescendantsInstances = { world }
	local parts = Workspace:GetPartBoundsInRadius(position, radius, self.overlap)
	local best, bestD
	for _, p in ipairs(parts) do
		local node = p:FindFirstAncestorWhichIsA("Model")
		while node and not CollectionService:HasTag(node, "ResourceNode") do
			node = node.Parent and node.Parent:IsA("Model") and node.Parent or nil
		end
		if node and not node:GetAttribute("Depleted") then
			local d = (p.Position - position).Magnitude
			if not bestD or d < bestD then
				best, bestD = node, d
			end
		end
	end
	return best
end

-- จุดกลาง (แนวนอน) + รัศมีตัวจริง + ช่วงความสูง ของ node สำหรับวงตีประชิด
--   ต้นไม้: ใช้ Collider ลำต้น (ไม่นับใบ/กิ่งที่แผ่กว้าง) · หิน/เหล็ก/ถ่าน: กรอบตัวก้อน
function ResourceService:Body(node)
	local col = node:FindFirstChild("Collider")
	if col and col:IsA("BasePart") then
		local h = col.Size.X -- Collider เป็นทรงกระบอกตั้ง (แกน X = ความสูง)
		return col.Position, math.max(col.Size.Y, col.Size.Z) / 2, col.Position.Y - h / 2, col.Position.Y + h / 2
	end
	local cf, size
	if node:IsA("Model") then
		cf, size = node:GetBoundingBox()
	elseif node:IsA("BasePart") then
		cf, size = node.CFrame, node.Size
	else
		return nil
	end
	local r
	if node:GetAttribute("Node") == "Tree" then
		r = math.clamp(size.Y * 0.04, 1, 3) -- ต้นไม้ไม่มี Collider: เอาแค่ราวๆ ลำต้น
	else
		r = math.clamp(math.min(size.X, size.Z) / 2, 0.5, 8)
	end
	return cf.Position, r, cf.Position.Y - size.Y / 2, cf.Position.Y + size.Y / 2
end

-- หา node ที่ตีประชิดโดน: ผิวลำต้น/ก้อนต้องอยู่ในระยะ reach จากตัว + อยู่ตรงหน้า
--   (เดิมใช้ GetPartBoundsInRadius รัศมี 7+ รอบจุดหน้าตัว -> กรอบใบไม้/กิ่งใหญ่มาก ตีสัตว์อยู่ดีๆ ไปฟันต้นไม้)
-- คืน node, ระยะถึงผิว
function ResourceService:FindMelee(origin, look, reach)
	local world = Workspace:FindFirstChild("World")
	if not world then
		return nil
	end
	-- 1) ยิงทรงกลมไปข้างหน้าชนเนื้อจริงของต้นไม้/หิน (เปลือกลำต้นโมเดลใหญ่กว่า Collider แกนลำต้นมาก
	--    เดิมวัดจาก Collider อย่างเดียว -> ยืนชิดต้นสนใหญ่แล้วตีไม่โดน ต้องมุดเข้าไป)
	if not self.castParams then
		self.castParams = RaycastParams.new()
		self.castParams.FilterType = Enum.RaycastFilterType.Include
	end
	self.castParams.FilterDescendantsInstances = { world }
	for _, dy in ipairs({ 0, -1.6, 1.4 }) do -- ระดับอก / เอว / ไหล่ (พื้นเอียง ก้อนหินเตี้ย)
		-- เริ่มจากหลังตัว 2.5 stud: ยืนแนบลำต้นแล้วทรงกลมยังไม่ทับเปลือกตั้งแต่แรก (ทับตั้งแต่จุดเริ่ม = Spherecast ไม่นับ)
		local from = origin + Vector3.new(0, dy, 0) - look * 2.5
		local hit = Workspace:Spherecast(from, 1.2, look * (reach + 4.5), self.castParams)
		if hit then
			local node = hit.Instance:FindFirstAncestorWhichIsA("Model")
			while node and not CollectionService:HasTag(node, "ResourceNode") do
				node = node.Parent and node.Parent:IsA("Model") and node.Parent or nil
			end
			if node and not node:GetAttribute("Depleted") then
				return node, math.max(0, hit.Distance - 2.5)
			end
		end
	end
	-- 2) ไม่ชนอะไรตรงหน้า: วัดจากแกนลำต้น/ตัวก้อน (หันเฉียงๆ / ยืนข้างๆ)
	self.overlap.FilterDescendantsInstances = { world }
	local seen = {}
	local best, bestScore, bestGap
	for _, p in ipairs(Workspace:GetPartBoundsInRadius(origin, reach + 12, self.overlap)) do
		local node = p:FindFirstAncestorWhichIsA("Model")
		while node and not CollectionService:HasTag(node, "ResourceNode") do
			node = node.Parent and node.Parent:IsA("Model") and node.Parent or nil
		end
		if node and not seen[node] and not node:GetAttribute("Depleted") then
			seen[node] = true
			local center, radius, bottom, top = self:Body(node)
			if center and origin.Y > bottom - 5 and origin.Y < top + 5 then
				local flat = Vector3.new(center.X - origin.X, 0, center.Z - origin.Z)
				local gap = flat.Magnitude - radius -- ระยะจากตัวถึงผิว
				if gap <= reach then
					local dot = flat.Magnitude > 0.1 and look:Dot(flat.Unit) or 1
					if dot > 0.35 or gap < 1 then
						local score = gap - dot * 2
						if not bestScore or score < bestScore then
							best, bestScore, bestGap = node, score, gap
						end
					end
				end
			end
		end
	end
	return best, bestGap
end

local function setVisible(node, visible)
	for _, d in ipairs(node:GetDescendants()) do
		if d:IsA("BasePart") then
			if visible then
				d.Transparency = d:GetAttribute("OrigT") or 0
				d.CanCollide = d:GetAttribute("OrigC") ~= false
			else
				if d:GetAttribute("OrigT") == nil then
					d:SetAttribute("OrigT", d.Transparency)
					d:SetAttribute("OrigC", d.CanCollide)
				end
				d.Transparency = 1
				d.CanCollide = false
			end
			d.CanQuery = visible
		elseif d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("Fire") then
			d.Enabled = visible
		end
	end
end

function ResourceService:Fell(node, from)
	node:SetAttribute("Depleted", true)
	local kind = node:GetAttribute("Node")
	-- แอนิเมชันล้ม/แตกเล่นฝั่งเครื่องผู้เล่น (BreakFX: โคลนโมเดลไปเล่นลื่นๆ ตามวัสดุ — ต้นไม้ล้มตามทิศที่ฟัน/หินแตกเป็นก้อน/คริสตัลแตกเป็นเศษ)
	-- เซิร์ฟเวอร์แค่ซ่อนของจริง (หน่วงนิดให้เครื่องผู้เล่นโคลนทันก่อน)
	self.ctx.Remotes.Get("HitFx"):FireAllClients("NodeBreak", { Node = node, Kind = kind, Position = node:GetPivot().Position, From = from, Yield = node:GetAttribute("Yield") })
	task.delay(0.3, function()
		if node:GetAttribute("Depleted") then
			setVisible(node, false)
		end
	end)
	if kind == "Tree" then
		-- ต้นไม้: แต่ละต้นจับเวลาของตัวเอง งอกคืน Config.TreeRegrowSeconds (15 นาที) หลังต้นนั้นล้ม
		--   (เดิมนับคืน + เช็กทุกต้นพร้อมกันตอนเปลี่ยนวัน -> ตัวคูณวันกระโดดหลายคืน = ป่างอกคืนพร้อมกันทั้งป่า)
		local weather = self.ctx.Services.WeatherService
		self:ScheduleTree(node, (Config.TreeRegrowSeconds or 900) * (weather and weather.RegrowMult and weather:RegrowMult() or 1)) -- ฝนตก = งอกไวขึ้น
		return
	end
	local regrow = node:GetAttribute("Regrow") or 240
	task.delay(regrow, function()
		self:Regrow(node)
	end)
end

-- ตั้งเวลางอกคืนของต้นไม้ต้นนี้ (วินาทีจากตอนนี้)
function ResourceService:ScheduleTree(node, seconds, night)
	local entry = { Due = os.clock() + seconds, Night = night or self.ctx.State:GetAttribute("Night") or 1 }
	self.felled[node] = entry
	task.delay(seconds, function()
		if self.felled[node] == entry then -- ยังเป็นรอบตัดเดิม (ไม่ได้งอกไปก่อน/ถูกตัดซ้ำ)
			self:Regrow(node)
		end
	end)
end

function ResourceService:Regrow(node)
	self.felled[node] = nil
	if node.Parent then
		node:SetAttribute("HP", node:GetAttribute("MaxHP"))
		node:SetAttribute("Depleted", false)
		setVisible(node, true)
	end
end

-- เก็บ/คืนต้นไม้ที่ล้มอยู่ (RejoinService ย้ายเซิร์ฟกลางรอบ): แมพสร้างจาก seed เดิม -> ต้นเดิมอยู่ตำแหน่งเดิม
--   เดิมไม่ได้เก็บ -> ย้ายเซิร์ฟแล้วต้นไม้ที่ตัดไปงอกคืนครบ (ปั๊มไม้ได้)
local function nodeKey(node)
	local p = node:GetPivot().Position
	return math.floor(p.X + 0.5) .. "," .. math.floor(p.Z + 0.5)
end

function ResourceService:Serialize()
	local out = {}
	local now = os.clock()
	for node, e in pairs(self.felled) do
		if node.Parent then
			-- { ตำแหน่ง, วินาทีที่เหลือก่อนงอก, "s" = รูปแบบใหม่ (นับวินาที) }
			table.insert(out, { nodeKey(node), math.max(0, math.floor(e.Due - now)), "s" })
		end
	end
	return out
end

function ResourceService:Restore(list)
	if type(list) ~= "table" or #list == 0 then
		return 0
	end
	local want = {}
	local full = Config.TreeRegrowSeconds or 900
	for _, e in ipairs(list) do
		if type(e) == "table" and type(e[1]) == "string" then
			-- เซฟเก่า (เก็บเป็นเลขคืน) = นับใหม่เต็มเวลา
			want[e[1]] = e[3] == "s" and math.clamp(tonumber(e[2]) or full, 1, full) or full
		end
	end
	local n = 0
	for _, node in ipairs(CollectionService:GetTagged("ResourceNode")) do
		if node:GetAttribute("Node") == "Tree" and not node:GetAttribute("Depleted") then
			local left = want[nodeKey(node)]
			if left then
				node:SetAttribute("Depleted", true)
				node:SetAttribute("HP", 0)
				setVisible(node, false)
				self:ScheduleTree(node, left)
				n += 1
			end
		end
	end
	return n
end

-- วันเปลี่ยน: งอกคืนเฉพาะตอนเริ่มรอบใหม่ (คืนนับถอยกลับ) · ปกติแต่ละต้นงอกตามเวลาของตัวเอง (ScheduleTree)
function ResourceService:CheckTrees()
	local night = self.ctx.State:GetAttribute("Night") or 1
	for node, e in pairs(self.felled) do
		if not node.Parent then
			self.felled[node] = nil -- แมพใหม่ (รอบใหม่) ลบต้นเก่าไปแล้ว
		elseif night < e.Night then
			self:Regrow(node)
		end
	end
end

-- ตี node: power = แรงของเครื่องมือ (Chop/Mine) · พุ่มเบอร์รี่ = ฟันไม่พัง ไม่ได้อะไร
function ResourceService:Hit(player, node, tool)
	local kind = node:GetAttribute("Node")
	local surv = self.ctx.Services.SurvivalService
	if kind == "Bush" then
		return false -- พุ่มเบอร์รี่: ฟันไม่ได้อะไร (กินที่พุ่มอย่างเดียว)
	end
	local power
	if kind == "Tree" then
		power = (tool.Chop or 0) * surv:Perk(player, "ChopMult", 1)
	else
		power = (tool.Mine or 0) * surv:Perk(player, "MineMult", 1)
	end
	if power <= 0 then
		self.ctx.Notify(player, kind == "Tree" and "You need an axe to chop wood" or "You need an axe/pickaxe to break this", "Error")
		return false
	end
	if kind == "Tree" or kind == "Rock" then
		power = math.max(power, 1) -- เครื่องมืออ่อนสุดก็ตีครบ 6/10 ครั้ง ไม่ลากยาวกว่านั้น · เครื่องมือแรงกว่า = เร็วกว่า
	end
	local hp = node:GetAttribute("HP") or 1
	local dealt = math.min(hp, power)
	hp -= dealt
	node:SetAttribute("HP", hp)
	local yield = node:GetAttribute("Yield")
	local per = node:GetAttribute("YieldPerHP") or 1
	-- เก็บเศษไว้ (ทศนิยม) ต่อ node ต่อคน
	local key = "Frac_" .. player.UserId
	local amount = dealt * per * Config.LootMult + (node:GetAttribute(key) or 0)
	local whole = hp <= 0 and math.floor(amount + 0.5) or math.floor(amount) -- ทุบจบ = ปัดเศษที่ค้าง
	node:SetAttribute(key, hp <= 0 and 0 or amount - whole)
	local drops = self.ctx.Services.DropService
	local nodePos = node:GetPivot().Position
	local toward = player.Character and player.Character:GetPivot().Position or nodePos
	-- ของต้องตกนอกตัว node ฝั่งที่ผู้เล่นยืน (ต้นใหญ่/หินก้อนโต เคยตกเข้าไปในลำต้น/ในหิน)
	local dir = (toward - nodePos) * Vector3.new(1, 0, 1)
	dir = dir.Magnitude > 0.1 and dir.Unit or Vector3.xAxis
	local radius = self:Footprint(node)
	local dropPos = nodePos + dir * (radius + 2)
	local dropOpts = { Dir = dir, Avoid = node, Spread = 2 }
	-- node ที่มีของแถม (แร่เหล็ก/ถ่าน + หิน, ต้นถ่าน + ไม้): แยกเป็น 2 กองซ้าย-ขวา ไม่ตกปนกองเดียว
	local bonusPos, bonusOpts = dropPos, dropOpts
	if node:GetAttribute("Bonus") then
		local side = Vector3.new(-dir.Z, 0, dir.X)
		dropOpts = { Dir = dir, Avoid = node, Spread = 1, Fling = 1.5 }
		bonusOpts = dropOpts
		bonusPos = dropPos - side * 3.5
		dropPos = dropPos + side * 3.5
	end
	if whole > 0 then
		drops:Spawn(yield, whole, dropPos, dropOpts)
	end
	local quests = self.ctx.Services.QuestService
	if quests and whole > 0 then
		quests:Progress(player, "Gather", whole, yield)
	end
	if whole > 0 and yield == "Wood" then
		self.ctx.Services.DataService:AddClassStat(player, "Wood", whole) -- เลเวลคลาส (Lumberjack: ตัดไม้)
	end
	self.ctx.Remotes.Get("HitFx"):FireAllClients("NodeHit", { Position = node:GetPivot().Position, Kind = kind, Node = node })
	if hp <= 0 then
		local bonus = node:GetAttribute("Bonus")
		if bonus then
			drops:SpawnLoot(bonus, 2, bonusPos, bonusOpts)
			if quests then
				quests:Progress(player, "Gather", 2, bonus)
			end
		end
		if kind == "Tree" and yield == "Wood" then
			drops:Spawn("Wood", 1, dropPos, dropOpts) -- ต้นไม้ปกติ (ต้นถ่าน Yield = Coal ไม่เข้าเงื่อนไขนี้)
			self.ctx.Services.DataService:AddClassStat(player, "Wood", 1)
			if quests then
				quests:Progress(player, "Gather", 1, "Wood")
			end
		end
		-- คริสตัลในดันเจี้ยนประภาคารลอยฟ้า (Gems): ทุบแตก = ได้เพชร
		local gems = node:GetAttribute("Gems")
		if gems and gems > 0 then
			self.ctx.Services.DataService:AddDiamonds(player, math.random(1, gems), "Sky Crystal")
		end
		local pos = player.Character and player.Character:GetPivot().Position or node:GetPivot().Position
		self:Fell(node, pos)
	end
	return true
end

---------------------------------------------------------------- พุ่มเบอร์รี่
-- พุ่มไม่มีวันพัง: พุ่มละ 6-7 ลูก (ลูกจริงในโมเดล ชื่อ "Berry") · ผู้เล่นชี้ลูกบนต้นแล้วคลิก/แตะ = เก็บลูกนั้น (client: BerryPicker ใน Main)
--   เก็บหมดพุ่มแล้ว -> รอ BERRY_COOLDOWN วัน (นับจาก State.Night) ถึงงอกคืนเต็มพุ่มทีเดียว
--   แท็ก "BerrySource" = ของที่ชี้เก็บลูกได้ (พุ่มในป่า + แปลงเบอร์รี่ใน BuildingService)
local BERRY_MIN, BERRY_MAX = 6, 7
local BERRY_COOLDOWN = 4 -- วัน
local PICK_RANGE = 18 -- ระยะเอื้อมเก็บลูก (เผื่อแลค)
local bushes = {} -- [node] = { Berries = {part}, Max, Count, EmptyNight }

-- ลูกเบอร์รี่ = ชิ้นเล็กในโมเดลพุ่ม (เล็กกว่า 30% ของใบพุ่ม) · โมเดลที่ไม่มีลูกแยก -> ปั้นลูกกลมวางรอบพุ่ม
local function berryParts(node)
	local parts, biggest = {}, 0
	for _, d in ipairs(node:GetDescendants()) do
		if d:IsA("BasePart") then
			table.insert(parts, d)
			biggest = math.max(biggest, d.Size.Magnitude)
		end
	end
	local out = {}
	for _, d in ipairs(parts) do
		if d.Size.Magnitude < biggest * 0.3 then
			table.insert(out, d)
		end
	end
	if #out >= 3 then
		return out
	end
	for _, d in ipairs(parts) do
		if d.Name == "Berries" then
			d.Transparency = 1
		end
	end
	local cf, size = node:GetBoundingBox()
	local rng = Random.new(math.floor(cf.X * 7 + cf.Z * 13))
	out = {}
	for i = 1, 6 do
		local ang = i / 6 * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
		local h = rng:NextNumber(-0.15, 0.3)
		local r = math.sqrt(math.max(0.05, 1 - (h * 2) ^ 2)) * 0.48
		local b = Instance.new("Part")
		b.Shape = Enum.PartType.Ball
		b.Size = Vector3.one * math.clamp(size.Y * 0.14, 0.5, 1.1)
		b.Color = Color3.fromRGB(214, 40, 90)
		b.Material = Enum.Material.SmoothPlastic
		b.Anchored, b.CanCollide, b.CanQuery, b.CanTouch = true, false, false, false
		b.CFrame = CFrame.new(cf.Position + Vector3.new(math.cos(ang) * size.X * r, h * size.Y, math.sin(ang) * size.Z * r))
		b.Parent = node
		table.insert(out, b)
	end
	return out
end

local function setBerry(b, on)
	if b:GetAttribute("OrigT") == nil then
		b:SetAttribute("OrigT", b.Transparency)
	end
	b.Transparency = on and b:GetAttribute("OrigT") or 1
	b:SetAttribute("Picked", not on)
end
ResourceService.SetBerry = setBerry

local function refresh(st)
	local n = 0
	for _, b in ipairs(st.Berries) do
		if not b:GetAttribute("Picked") then
			n += 1
		end
	end
	st.Count = n
	st.Node:SetAttribute("Berries", n)
end

-- ให้เบอร์รี่ 1 ลูก: how = "Sack" (ใส่กระสอบ) / "Eat" (กินเลย) · กระสอบเต็ม = ลูกหล่นข้างตัว
function ResourceService:GiveBerry(player, from, how)
	local inv = self.ctx.Services.InventoryService
	if how == "Eat" then
		inv:Add(player, "Berries", 1, true)
		self.ctx.Services.SurvivalService:UseItem(player, "Berries")
	elseif inv:Space(player) >= 1 then
		inv:AddToSack(player, "Berries", 1)
	else
		local toward = player.Character and player.Character:GetPivot().Position or from
		local dir = (toward - from) * Vector3.new(1, 0, 1)
		dir = dir.Magnitude > 0.1 and dir.Unit or Vector3.xAxis
		self.ctx.Services.DropService:Spawn("Berries", 1, from + dir * 3, { Dir = dir, Spread = 1, NoStat = true }) -- นับไปแล้วตอนเก็บจากพุ่ม
	end
	if self.ctx.Services.QuestService then
		self.ctx.Services.QuestService:Progress(player, "Gather", 1, "Berries")
	end
	self.ctx.Services.DataService:AddClassStat(player, "Food", 1) -- เลเวลคลาส (Forager: เก็บอาหาร)
	-- ลูกลอยจากต้นเข้าตัวผู้เล่น (ClassFX/CombatClient: BerryPick)
	self.ctx.Remotes.Get("HitFx"):FireAllClients("BerryPick", { From = from, Player = player, Eat = how == "Eat" })
end

-- เก็บลูกจากพุ่มในป่า: part = ลูกที่ชี้ (nil/ใช้ไม่ได้ = ลูกไหนก็ได้ที่เหลือ)
function ResourceService:PickBerry(player, node, how, part)
	local st = bushes[node]
	if not st or st.Count <= 0 then
		return false
	end
	if not (part and table.find(st.Berries, part) and not part:GetAttribute("Picked")) then
		part = nil
		for i = #st.Berries, 1, -1 do
			if not st.Berries[i]:GetAttribute("Picked") then
				part = st.Berries[i]
				break
			end
		end
	end
	if not part then
		return false
	end
	local from = part.Position
	setBerry(part, false)
	refresh(st)
	if st.Count <= 0 then
		st.EmptyNight = self.ctx.State:GetAttribute("Night") or 1 -- เริ่มนับคูลดาวน์ตอนพุ่มหมด
	end
	self:GiveBerry(player, from, how)
	self.ctx.Remotes.Get("HitFx"):FireAllClients("NodeHit", { Position = node:GetPivot().Position, Kind = "Bush", Node = node })
	return true
end

function ResourceService:SetupBush(node)
	if node:GetAttribute("Node") ~= "Bush" or bushes[node] then
		return
	end
	local world = Workspace:FindFirstChild("World")
	if not (world and node:IsDescendantOf(world)) then
		return
	end
	local berries = berryParts(node)
	local cf = node:GetPivot()
	local max = math.min(#berries, Random.new(math.floor(cf.X * 7 + cf.Z * 13)):NextInteger(BERRY_MIN, BERRY_MAX))
	-- ลูกในโมเดลเกิน -> ซ่อนลูกส่วนเกินถาวร
	for i = #berries, max + 1, -1 do
		berries[i].Transparency = 1
		table.remove(berries, i)
	end
	for _, b in ipairs(berries) do
		b.Name = "Berry"
		setBerry(b, true)
	end
	local st = { Node = node, Berries = berries, Max = max, Count = max }
	bushes[node] = st
	node:SetAttribute("Depleted", false)
	node:SetAttribute("MaxBerries", max)
	refresh(st)
	CollectionService:AddTag(node, "BerrySource")
	node.Destroying:Connect(function()
		bushes[node] = nil
	end)
end

-- client ชี้ลูกแล้วกด: ตรวจระยะ/สถานะก่อนให้ของ
local lastPick = {}
function ResourceService:OnPickRequest(player, source, part, how)
	if typeof(source) ~= "Instance" or typeof(part) ~= "Instance" or not part:IsA("BasePart") or not part:IsDescendantOf(source) then
		return
	end
	if not player:GetAttribute("InRun") or self.ctx.Services.SurvivalService:IsIncapacitated(player) then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root or (root.Position - part.Position).Magnitude > PICK_RANGE then
		return
	end
	local now = os.clock()
	if (lastPick[player] or 0) > now - 0.12 then
		return
	end
	lastPick[player] = now
	how = how == "Eat" and "Eat" or "Sack"
	if bushes[source] then
		self:PickBerry(player, source, how, part)
	elseif source:FindFirstChild("Crops") then
		self.ctx.Services.BuildingService:PickCrop(player, source, part, how)
	end
end

function ResourceService:Start(ctx)
	self.ctx.State:GetAttributeChangedSignal("Night"):Connect(function()
		self:CheckTrees()
		-- พุ่มที่หมด: ครบ BERRY_COOLDOWN วัน -> งอกคืนเต็มพุ่ม · คืนนับย้อน (เริ่มรอบใหม่) = เต็มทันที
		local night = self.ctx.State:GetAttribute("Night") or 1
		for _, st in pairs(bushes) do
			if st.EmptyNight and (night - st.EmptyNight >= BERRY_COOLDOWN or night < st.EmptyNight) then
				st.EmptyNight = nil
				for _, b in ipairs(st.Berries) do
					setBerry(b, true)
				end
				refresh(st)
			end
		end
	end)
	CollectionService:GetInstanceAddedSignal("ResourceNode"):Connect(function(node)
		task.defer(self.SetupBush, self, node)
	end)
	for _, node in ipairs(CollectionService:GetTagged("ResourceNode")) do
		self:SetupBush(node)
	end
	ctx.Remotes.Get("PickBerry").OnServerEvent:Connect(function(player, source, part, how)
		self:OnPickRequest(player, source, part, how)
	end)
end

return ResourceService
