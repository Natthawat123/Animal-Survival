--[[
	CombatService — การโจมตีของผู้เล่น + ดาเมจใส่สัตว์ + กระสุน (ลูกไฟ/ลูกธนู/หินถล่ม)
	ธาตุแพ้ทาง: น้ำ > ไฟ > ลม > ดิน > น้ำ  (ชนะทาง x1.5 / แพ้ทาง x0.75)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Items = require(ReplicatedStorage.Shared.Items)

local CombatService = {}

local BEATS = { Water = "Fire", Fire = "Air", Air = "Earth", Earth = "Water" }
local projectiles = {}
-- สีไฟเผาตามออร่าอาวุธ (ToolFactory)
local function burnColor(toolId, tool)
	local ok, TF = pcall(require, script.Parent.ToolFactory)
	if ok and TF and TF.BurnColor then
		return TF.BurnColor(toolId, tool)
	end
	return nil
end

function CombatService:Init(ctx)
	self.ctx = ctx
	self.lastAttack = {}
	self.rayParams = RaycastParams.new()
	self.rayParams.FilterType = Enum.RaycastFilterType.Exclude
end

function CombatService.ElementMult(weaponElement, targetElement)
	if not weaponElement or not targetElement or targetElement == "None" then
		return 1
	end
	if weaponElement == "All" then
		return 1.25
	end
	if BEATS[weaponElement] == targetElement then
		return 1.5
	elseif BEATS[targetElement] == weaponElement then
		return 0.75
	end
	return 1
end

local function equippedTool(player)
	local char = player.Character
	local tool = char and char:FindFirstChildOfClass("Tool")
	if tool then
		local id = tool:GetAttribute("ItemId")
		return id, Items.Tools[id], tool
	end
	return nil
end
CombatService.EquippedTool = equippedTool

-- ดาเมจใส่สัตว์ (a = ข้อมูลสัตว์จาก AnimalService)
-- ตัวที่อาวุธ/สกิลผู้เล่นตีโดนได้: ไม่นับลูกสัตว์ธาตุ และจิ้งจอกจันทรา (อมตะ -> ห้ามดูดการตี ไม่งั้นตีมอน/ไม้/หินข้างๆ ไม่ได้)
function CombatService.Hittable(a)
	return a ~= nil and not a.Dead and a.Kind ~= "Spirit" and a.Kind ~= "Stalker"
end
local hittable = CombatService.Hittable

function CombatService:DamageAnimal(a, amount, attacker, opts)
	opts = opts or {}
	self.ctx.Services.AnimalService:TakeDamage(a, amount, attacker, opts)
end

function CombatService:PlayerDamage(player, toolId, tool, target)
	local surv = self.ctx.Services.SurvivalService
	local dmg = tool.Damage * surv:Perk(player, "DamageMult", 1)
	local mult = CombatService.ElementMult(tool.Element, target.Info.Element)
	if tool.Element then
		dmg *= surv:Perk(player, "ElementDamageMult", 1)
	end
	-- แวมไพร์: แรงขึ้นตอนกลางคืน
	if self.ctx.State:GetAttribute("Phase") == "Night" then
		dmg *= surv:Perk(player, "NightDamageMult", 1)
	end
	local crit = math.random() < 0.1
	if crit then
		dmg *= 1.6
	end
	local final = dmg * mult
	-- พ่อมดมืด: ทำดาเมจ = หลุดล่องหน
	if player:GetAttribute("Invisible") and self.ctx.Services.SkillService then
		self.ctx.Services.SkillService:BreakVeil(player)
	end
	-- ดูดเลือด: ได้เลือดคืนตามสัดส่วนดาเมจที่ตี (ต่อเป้า 1 ตัว ไม่เกิน 25 ต่อครั้ง)
	local steal = surv:Perk(player, "LifeSteal", 0)
	if steal > 0 and target and not target.Dead then
		surv:Heal(player, math.min(final * steal, 25))
	end
	return final, crit, mult
end

function CombatService:Melee(player, toolId, tool, root, aim)
	local animals = self.ctx.Services.AnimalService
	-- ทิศฟัน = ทิศที่ผู้เล่นเล็ง (กล้อง/เมาส์) ถ้าส่งมาถูกต้อง ไม่งั้นใช้ทิศที่ตัวหัน
	local look = root.CFrame.LookVector
	if typeof(aim) == "Vector3" and aim.Magnitude > 0.5 then
		local flat = Vector3.new(aim.X, 0, aim.Z)
		if flat.Magnitude > 0.2 then
			look = flat.Unit
		end
	end
	local origin = root.Position
	local best, bestScore
	local hits = {}
	local threat = false -- มอนอยู่ตรงหน้าแต่ยังเอื้อมไม่ถึง: ห้ามไปตีต้นไม้/หินแทน (ฟันลม)
	local nearAnimal -- ระยะถึงตัวสัตว์ที่ใกล้สุดตรงหน้า (รวมสัตว์ไม่ดุ): ถ้าใกล้กว่าต้นไม้/หิน = ตั้งใจตีสัตว์
	for _, a in ipairs(animals:InRadius(origin, tool.Range + 10, false)) do
		if hittable(a) then
			local offset = a.Root.Position - origin
			local reach = tool.Range + a.Radius
			local flat = offset * Vector3.new(1, 0.4, 1)
			local d = flat.Magnitude
			local front = d < 0.1 or look:Dot(flat.Unit) > 0.15
			if d <= reach + 6 and a.Info.Behaviour ~= "Passive" and front then
				threat = true
			end
			if front and d <= reach + 6 then
				local gap = d - a.Radius
				if not nearAnimal or gap < nearAnimal then
					nearAnimal = gap
				end
			end
			if d <= reach then
				local dot = d > 0.1 and look:Dot(flat.Unit) or 1
				if dot > 0.15 or d < a.Radius + 3 then
					local score = d - dot * 4
					if not bestScore or score < bestScore then
						best, bestScore = a, score
					end
					table.insert(hits, a)
				end
			end
		end
	end
	if best then
		local targets = tool.Aoe and hits or { best }
		for _, a in ipairs(targets) do
			local dmg, crit, mult = self:PlayerDamage(player, toolId, tool, a)
			self:DamageAnimal(a, dmg, player, { Burn = tool.Burn, BurnColor = tool.Burn and burnColor(toolId, tool), Slow = tool.Slow, Crit = crit, Mult = mult, Knock = look })
			if tool.Fx then
				self.ctx.Remotes.Get("HitFx"):FireAllClients("ClassHit", { Fx = tool.Fx, Position = a.Root.Position, Dir = look, Crit = crit })
			end
		end
		if tool.Aoe then
			self.ctx.Remotes.Get("HitFx"):FireAllClients("Slam", { Position = best.Root.Position, Radius = tool.Aoe, Element = tool.Element })
		end
		return true
	end
	-- ไม่โดนสัตว์ -> ตัดไม้/ทุบหิน (ยกเว้นมีมอนอยู่ตรงหน้า = ตั้งใจตีมอน)
	if threat then
		return false
	end
	-- วงตีต้นไม้/หิน/เหล็ก/ถ่าน = ขนาดตัวจริง (ลำต้น/ก้อน) ระยะเอื้อมถึงผิวไม่เกิน 6 studs
	local node, gap = self.ctx.Services.ResourceService:FindMelee(origin, look, math.clamp(tool.Range * 0.5, 4, 6))
	if node and not (nearAnimal and nearAnimal < gap) then
		return self.ctx.Services.ResourceService:Hit(player, node, tool)
	end
	return false
end

function CombatService:Shoot(player, toolId, tool, aim, char)
	local head = char:FindFirstChild("Head")
	if not head then
		return
	end
	local weather = self.ctx.Services.WeatherService
	if weather and weather.WindAim then
		aim = weather:WindAim(aim) -- ลมแรง: ลูกธนูเบี้ยวตามลม
	end
	local origin = head.Position + aim * 2
	local exclude = { char }
	local pierce = tool.Pierce or 1
	local hitPos = origin + aim * tool.Range
	local hitCount = 0
	local from = origin
	for _ = 1, pierce + 2 do
		self.rayParams.FilterDescendantsInstances = exclude
		local res = Workspace:Raycast(from, aim * tool.Range, self.rayParams)
		if not res then
			break
		end
		hitPos = res.Position
		local model = res.Instance:FindFirstAncestorWhichIsA("Model")
		local a = model and self.ctx.Services.AnimalService:Get(model)
		if a and not hittable(a) then
			-- จิ้งจอก/ลูกสัตว์: ลูกธนูทะลุผ่านไปโดนตัวข้างหลัง
			table.insert(exclude, model)
			from = res.Position
		elseif a then
			local dmg, crit, mult = self:PlayerDamage(player, toolId, tool, a)
			self:DamageAnimal(a, dmg, player, { Crit = crit, Mult = mult, Knock = aim })
			if tool.Fx then
				self.ctx.Remotes.Get("HitFx"):FireAllClients("ClassHit", { Fx = tool.Fx, Position = a.Root.Position, Dir = aim, Crit = crit })
			end
			hitCount += 1
			table.insert(exclude, model)
			from = res.Position
			if hitCount >= pierce then
				break
			end
		else
			break
		end
	end
	self.ctx.Remotes.Get("HitFx"):FireAllClients("Arrow", { From = origin, To = hitPos, Element = tool.Element, Player = player })
end

-- สีเอฟเฟกต์อาวุธประจำคลาส (Items.Tools[].Fx) -> ClassFX ฝั่ง client
local FX_COLOR = {
	Arcane = Color3.fromRGB(170, 70, 255),
	Verdant = Color3.fromRGB(110, 235, 90),
	Blood = Color3.fromRGB(230, 30, 50),
}

-- คทา: ปล่อยลูกไฟไปทางที่เล็งเสมอ (ไม่ฟาดต้นไม้/หิน — เคยไปตีต้นไม้แทนมอนที่อยู่ไกลเกิน 17 studs)
function CombatService:Staff(player, toolId, tool, aim, char, root)
	if typeof(aim) ~= "Vector3" or aim.Magnitude < 0.5 then
		aim = root.CFrame.LookVector
	end
	aim = aim.Unit
	local head = char:FindFirstChild("Head")
	local b = tool.Bolt
	local from = (head and head.Position or root.Position) + aim * 3
	self:Projectile({
		From = from, Velocity = aim * b.Speed, Gravity = 0, Radius = 1.5, Blast = b.Blast, Size = b.Size,
		Owner = "Player", Player = player, ToolId = toolId, Tool = tool, Fire = true, Burn = tool.Burn, BurnColor = tool.Burn and burnColor(toolId, tool),
		Color = FX_COLOR[tool.Fx] or Color3.fromRGB(255, 120, 40), VFX = "StaffBolt", FxScale = b.FxScale, Life = b.Range / b.Speed,
		ImpactFx = "StaffExplosion", ImpactScale = b.ImpactScale, Tint = FX_COLOR[tool.Fx], FxKind = tool.Fx,
	})
end

function CombatService:OnAttack(player, aim)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local surv = self.ctx.Services.SurvivalService
	if not root or not surv:IsAlive(player) then
		return
	end
	local toolId, tool = equippedTool(player)
	if not tool or tool.Kind == "Shield" then -- โล่ตีไม่ได้
		return
	end
	local now = os.clock()
	if now - (self.lastAttack[player] or 0) < tool.Cooldown * 0.85 then
		return
	end
	self.lastAttack[player] = now
	-- ท่าตีให้คนอื่นเห็น (คนตีเล่นเองไปแล้วในเครื่องตัวเอง)
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player then
			self.ctx.Remotes.Get("HitFx"):FireClient(p, "Swing", { Player = player, Id = toolId })
		end
	end
	if tool.Fx then
		local look = root.CFrame.LookVector
		if typeof(aim) == "Vector3" and Vector3.new(aim.X, 0, aim.Z).Magnitude > 0.2 then
			look = Vector3.new(aim.X, 0, aim.Z).Unit
		end
		self.ctx.Remotes.Get("HitFx"):FireAllClients("ClassSwing", { Fx = tool.Fx, Player = player, Position = root.Position, Dir = look, Kind = tool.Kind })
	end
	if tool.Kind == "Bow" then
		if typeof(aim) ~= "Vector3" or aim.Magnitude < 0.5 then
			return
		end
		self:Shoot(player, toolId, tool, aim.Unit, char)
	elseif tool.Kind == "Staff" then
		self:Staff(player, toolId, tool, aim, char, root)
	else
		self:Melee(player, toolId, tool, root, aim)
	end
end

---------------------------------------------------------------- กระสุนฝั่ง server
--[[
	Projectile({
		From, Velocity (Vector3), Gravity (number), Radius (ชน), Damage, Owner ("Animal"/"Player"),
		Color, Size, Burn, OnImpact(position), Life
	})
]]
-- ก้อนหินจริง (โมเดล RockLP) สำหรับหินถล่ม/อุกกาบาต
local function rockPart(size)
	local assets = game:GetService("ReplicatedStorage"):FindFirstChild("Assets")
	local pack = assets and assets:FindFirstChild("Props") and assets.Props:FindFirstChild("RockLP")
	local list = {}
	for _, d in ipairs(pack and pack:GetDescendants() or {}) do
		if d:IsA("MeshPart") then
			table.insert(list, d)
		end
	end
	if #list == 0 then
		return nil
	end
	local r = list[math.random(1, #list)]:Clone()
	r:ClearAllChildren()
	local k = size / math.max(r.Size.X, r.Size.Y, r.Size.Z)
	r.Size *= k
	return r
end

-- หันหน้า (-Z) ไปตามทิศพุ่ง: เอฟเฟกต์ลูกไฟ (VFXPack Ball-01) ออกแบบให้พุ่งไปทาง LookVector
--   (เคยใช้ CFrame ไม่หมุน -> ลูกไฟตอนตกดิ่งเยื้องข้าง หางไฟพ่นออกด้านข้าง ดูเอียง)
local function faceAlong(pos, vel)
	if vel and vel.Magnitude > 0.05 then
		local up = math.abs(vel.Unit.Y) > 0.99 and Vector3.xAxis or Vector3.yAxis
		return CFrame.lookAt(pos, pos + vel, up)
	end
	return CFrame.new(pos)
end

function CombatService:Projectile(spec)
	local p = spec.Model == "Rock" and rockPart(spec.Size or 2)
	if spec.Model == "Arrow" then
		-- ลูกธนู (ชนเผ่า): ก้านไม้ + หัวเหล็ก + ขนนกแดง ชี้ตามทิศที่พุ่ง
		p = Instance.new("Part")
		p.Size = Vector3.new(0.22, 0.22, 3.2)
		p.Material = Enum.Material.Wood
		p.Color = Color3.fromRGB(120, 82, 48)
		local tip = Instance.new("Part")
		tip.Size = Vector3.new(0.4, 0.4, 0.6)
		tip.Color = Color3.fromRGB(200, 200, 205)
		tip.Material = Enum.Material.Metal
		tip.CanCollide, tip.CanQuery, tip.Massless = false, false, true
		tip.CFrame = CFrame.new(0, 0, -1.8)
		local fl = Instance.new("Part")
		fl.Size = Vector3.new(0.05, 0.5, 0.8)
		fl.Color = Color3.fromRGB(200, 30, 30)
		fl.Material = Enum.Material.Fabric
		fl.CanCollide, fl.CanQuery, fl.Massless = false, false, true
		fl.CFrame = CFrame.new(0, 0, 1.3)
		for _, c in ipairs({ tip, fl }) do
			local w = Instance.new("WeldConstraint")
			c.Anchored = false
			c.Parent = p
			w.Part0, w.Part1 = p, c
			w.Parent = c
		end
		local att0, att1 = Instance.new("Attachment"), Instance.new("Attachment")
		att0.Position, att1.Position = Vector3.new(0, 0, -1.5), Vector3.new(0, 0, 1.5)
		att0.Parent, att1.Parent = p, p
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1 = att0, att1
		tr.Lifetime = 0.18
		tr.Color = ColorSequence.new(Color3.fromRGB(255, 240, 220))
		tr.Transparency = NumberSequence.new(0.5, 1)
		tr.Parent = p
		p:SetAttribute("Arrow", true)
	end
	if p and spec.Model == "Arrow" then
		-- (ไม่มีแสง/ไฟ/ประกาย)
	elseif p then
		p.Color = spec.Color or Color3.fromRGB(110, 100, 90)
		p.Material = spec.Fire and Enum.Material.Basalt or Enum.Material.Slate
		if spec.VFX then
			p:SetAttribute("VFX", spec.VFX)
		end
	else
		p = Instance.new("Part")
		p.Shape = Enum.PartType.Ball
		p.Size = Vector3.new(spec.Size or 2, spec.Size or 2, spec.Size or 2)
		p.Material = spec.Fire and Enum.Material.CrackedLava or Enum.Material.Neon
		if spec.VFX then
			p:SetAttribute("VFX", spec.VFX) -- อุกกาบาตไฟ: client ใส่ลูกไฟ/ควันตาม
			p:SetAttribute("FxScale", spec.FxScale)
			if spec.Tint then
				p:SetAttribute("FxTint", spec.Tint) -- อาวุธประจำคลาส: ย้อมสีลูกพลัง
				p:SetAttribute("FxKind", spec.FxKind)
			end
		end
	end
	if spec.Model ~= "Rock" and spec.Model ~= "Arrow" then
		p.Color = spec.Color or Color3.fromRGB(255, 120, 30)
	end
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CFrame = faceAlong(spec.From, spec.Velocity)
	local isArrow = spec.Model == "Arrow"
	local l = Instance.new("PointLight")
	l.Enabled = not isArrow
	l.Color = p.Color
	l.Range = 14
	l.Brightness = 2
	l.Parent = p
	if spec.VFX == "StaffBolt" then
		p.Transparency = 1 -- ตัวลูกจริงซ่อน ให้เห็นแต่เอฟเฟกต์ไฟ
	end
	if spec.Fire and spec.Model ~= "Rock" and spec.VFX ~= "StaffBolt" then
		local f = Instance.new("Fire")
		f.Size = (spec.Size or 2) * 1.5
		f.Heat = 4
		f.Parent = p
	end
	local trail = Instance.new("ParticleEmitter")
	trail.Enabled = spec.Model ~= "Rock" and spec.VFX ~= "StaffBolt" and not isArrow -- ก้อนหิน/ลูกไฟคทาใช้เอฟเฟกต์ฝั่ง client แทน
	trail.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	trail.Rate = 40
	trail.Lifetime = NumberRange.new(0.4, 0.7)
	trail.Speed = NumberRange.new(0, 1)
	trail.LightEmission = 1
	trail.Size = NumberSequence.new((spec.Size or 2) * 0.6, 0)
	trail.Color = ColorSequence.new(p.Color)
	trail.Parent = p
	p.Parent = Workspace:FindFirstChild("FX") or Workspace
	table.insert(projectiles, {
		Part = p, Pos = spec.From, Vel = spec.Velocity, Gravity = spec.Gravity or 0, Spec = spec,
		Die = os.clock() + (spec.Life or 5),
	})
end

function CombatService:StepProjectiles(dt)
	local surv = self.ctx.Services.SurvivalService
	local animals = self.ctx.Services.AnimalService
	-- ลูกไฟผู้เล่นทะลุกำแพงฝั่งตัวเอง (ยิงข้ามกำแพงแคมป์ได้) ชนแค่พื้น
	local playerShotParams = RaycastParams.new()
	playerShotParams.FilterType = Enum.RaycastFilterType.Include
	playerShotParams.FilterDescendantsInstances = { Workspace.Terrain }
	local terrainParams = RaycastParams.new()
	terrainParams.FilterType = Enum.RaycastFilterType.Include
	terrainParams.FilterDescendantsInstances = { Workspace.Terrain, self.ctx.Services.BuildingService.folder }
	for i = #projectiles, 1, -1 do
		local pr = projectiles[i]
		local spec = pr.Spec
		pr.Vel += Vector3.new(0, -pr.Gravity * dt, 0)
		local step = pr.Vel * dt
		local res = Workspace:Raycast(pr.Pos, step, spec.Owner == "Player" and playerShotParams or terrainParams)
		local newPos = res and res.Position or pr.Pos + step
		local impact = res ~= nil or os.clock() > pr.Die
		-- ลูกไฟของผู้เล่น (คทา): ชนสัตว์
		if not impact and spec.Owner == "Player" then
			for _, a in ipairs(animals:InRadius(newPos, (spec.Radius or 1.5) + 12, false)) do
				if hittable(a) and (a.Root.Position - newPos).Magnitude < (spec.Radius or 1.5) + a.Radius then
					impact = true
					break
				end
			end
		end
		-- ชนผู้เล่น
		if not impact and spec.Owner == "Animal" then
			for _, player in ipairs(Players:GetPlayers()) do
				local char = player.Character
				local root = char and char:FindFirstChild("HumanoidRootPart")
				if root and (root.Position - newPos).Magnitude < (spec.Radius or 3) then
					impact = true
					break
				end
			end
		end
		pr.Pos = newPos
		pr.Part.CFrame = faceAlong(newPos, pr.Vel)
		if impact then
			table.remove(projectiles, i)
			pr.Part:Destroy()
			local blast = spec.Blast or 6
			if spec.Owner == "Player" and spec.Player and spec.Player.Parent then
				for _, a in ipairs(animals:InRadius(newPos, blast + 12, false)) do
					if hittable(a) and (a.Root.Position - newPos).Magnitude < blast + a.Radius then
						local dmg, crit, mult = self:PlayerDamage(spec.Player, spec.ToolId, spec.Tool, a)
						self:DamageAnimal(a, dmg, spec.Player, { Burn = spec.Burn, BurnColor = spec.BurnColor, Crit = crit, Mult = mult, Knock = pr.Vel.Unit })
					end
				end
			end
			if spec.Owner == "Animal" then
				for _, player in ipairs(Players:GetPlayers()) do
					local char = player.Character
					local root = char and char:FindFirstChild("HumanoidRootPart")
					if root and (root.Position - newPos).Magnitude < blast then
						surv:Damage(player, spec.Damage, spec.Source or "Projectile", { Burn = spec.Burn })
					end
				end
				local building = self.ctx.Services.BuildingService
				for _, s in ipairs(building:All()) do
					if (s:GetPivot().Position - newPos).Magnitude < blast + 3 then
						building:Damage(s, spec.Damage * 0.5)
					end
				end
			end
			self.ctx.Remotes.Get("HitFx"):FireAllClients("Explosion", { Position = newPos, Radius = blast, Color = pr.Part.Color, Fx = spec.ImpactFx, FxScale = spec.ImpactScale, Tint = spec.Tint, FxKind = spec.FxKind })
			if spec.OnImpact then
				task.spawn(spec.OnImpact, newPos)
			end
		end
	end
end

function CombatService:Start(ctx)
	local fx = Instance.new("Folder")
	fx.Name = "FX"
	fx.Parent = Workspace
	ctx.Remotes.Get("Attack").OnServerEvent:Connect(function(player, aim)
		self:OnAttack(player, aim)
	end)
	RunService.Heartbeat:Connect(function(dt)
		if #projectiles > 0 then
			self:StepProjectiles(dt)
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		self.lastAttack[p] = nil
	end)
end

return CombatService
