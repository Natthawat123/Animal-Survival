--[[
	BodyService — ศพเพื่อนแบบ 99 Nights
	· เพื่อนตายในรอบ -> ร่างนอนอยู่ตรงที่ตาย (ของบนพื้นชนิด "PlayerBody" หน้าตาเหมือนตัวละครคนนั้น)
	· เก็บใส่กระสอบได้ (กินที่ 1 ช่อง) / ลากไปได้ (DropService drag) / ทิ้งจากกระสอบได้
	· พาร่างกลับเข้าแคมป์ (ถือในกระสอบเดินเข้าแคมป์ หรือวาง/ลากร่างไว้ในแคมป์) -> เพื่อนฟื้นที่แคมป์ (เลือดครึ่งหลอด)
	  ร่างที่ตายในแคมป์เอง: ต้องมีเพื่อนขยับร่างก่อน (ไม่ฟื้นเองอัตโนมัติ)
	· เจ้าของร่างออกจากเกม = ร่างหาย (ทั้งบนพื้นและในกระสอบ)
]]

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local BodyService = {}

local ID = "PlayerBody"
local REVIVE_DELAY = 3 -- วิ: ร่างวางอยู่ในแคมป์นานเท่านี้ -> ฟื้น

local V = Vector3.new
local CF = CFrame.new
local ANG = CFrame.Angles

function BodyService:Init(ctx)
	self.ctx = ctx
	self.carried = {} -- [player] = { userId, ... } ร่างในกระสอบ (เรียงตามที่เก็บ)
	self.bodies = {} -- [model] = { Owner = userId, Moved = bool, InCampAt = clock }
end

local function ownerPlayer(uid)
	return uid and Players:GetPlayerByUserId(uid) or nil
end

-- ร่างในกระสอบ: ตรงกับจำนวนจริงในกระสอบเสมอ (กระสอบถูกล้าง/ใช้ไป -> ตัดรายการทิ้ง)
function BodyService:Carried(player)
	local list = self.carried[player] or {}
	self.carried[player] = list
	local have = self.ctx.Services.InventoryService:Count(player, ID)
	while #list > have do
		table.remove(list, 1)
	end
	return list
end

function BodyService:PushCarried(player, uid)
	local list = self:Carried(player)
	table.insert(list, uid or 0)
end

function BodyService:PopCarried(player)
	local list = self.carried[player]
	return list and table.remove(list) or nil
end

---------------------------------------------------------------- หน้าตาร่าง (โคลนชิ้นส่วนตัวละครจริง นอนราบ)
local KEEP = { SpecialMesh = true, Decal = true, SurfaceAppearance = true, Texture = true }
local function copyLook(src)
	local p = src:Clone()
	for _, c in ipairs(p:GetChildren()) do
		if not KEEP[c.ClassName] then
			c:Destroy()
		end
	end
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, true, false, true
	return p
end

function BodyService:Dress(m, uid)
	local root = m.PrimaryPart
	if not root then
		return
	end
	local info = { Owner = uid, Moved = false }
	self.bodies[m] = info
	m:SetAttribute("BodyOf", uid)
	local p = ownerPlayer(uid)
	local name = p and p.DisplayName or "Survivor"
	m.Name = "Body_" .. tostring(uid)
	-- ป้ายชื่อ/ปุ่มเก็บ: "ร่างของ ..."
	local label = root:FindFirstChild("Label")
	if label and label:FindFirstChild("Text") then
		label.Text.Text = "💀 " .. name
		label.Text.TextColor3 = Color3.fromRGB(255, 200, 200)
		label.MaxDistance = 60
		label.AlwaysOnTop = true
	end
	local pr = root:FindFirstChild("Pickup")
	if pr then
		pr.ObjectText = name .. " (bring back to camp to revive)"
		pr.ActionText = "Put in Sack"
	end
	-- ร่างเดิมของโมเดลสำรอง (กล่องผ้า) -> ซ่อน แล้วใส่ชิ้นส่วนตัวละครนอนราบแทน
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and d ~= root then
			d:Destroy()
		end
	end
	local base = root.CFrame
	local ground = base.Position - V(0, root.Size.Y / 2, 0)
	root.Size = V(2.4, 1.1, 5.4)
	root.Transparency = 1
	root.CFrame = CF(ground + V(0, 0.55, 0)) * (base - base.Position)
	-- แม่แบบหน้าตา (เก็บไว้ต่อคน: ร่างถูกเก็บใส่กระสอบแล้วทิ้งออกมาใหม่ก็ยังหน้าตาเดิม)
	self.looks = self.looks or {}
	local look = self.looks[uid]
	local char = p and p.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not look and hrp then
		look = Instance.new("Model")
		local pose = ANG(math.rad(-90), 0, 0) -- ท่านอนหงาย
		for _, d in ipairs(char:GetDescendants()) do
			if d:IsA("BasePart") and d ~= hrp and d.Transparency < 1 and d.Size.Magnitude < 12 then
				local c = copyLook(d)
				c.CFrame = pose * hrp.CFrame:ToObjectSpace(d.CFrame)
				c.Parent = look
			end
		end
		self.looks[uid] = look
		-- ร่างตัวละครเดิมที่นอนอยู่: ซ่อน (ไม่ให้มี 2 ร่าง)
		for _, d in ipairs(char:GetDescendants()) do
			if d:IsA("BasePart") or d:IsA("Decal") then
				d.Transparency = 1
			end
		end
	end
	if look and #look:GetChildren() > 0 then
		for _, src in ipairs(look:GetChildren()) do
			local c = src:Clone()
			c.CFrame = root.CFrame * src.CFrame
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1, w.Parent = root, c, c
			c.Parent = m
		end
	else
		-- (ตัวละครหายไปแล้ว) -> หุ่นร่างเรียบง่าย
		local skin = Color3.fromRGB(214, 170, 130)
		for _, s in ipairs({ { V(2, 1, 2), V(0, 0, -2.2), skin }, { V(2, 1, 2.4), V(0, 0, 0), Color3.fromRGB(90, 70, 60) }, { V(2, 1, 2), V(0, 0, 2.1), Color3.fromRGB(60, 60, 70) } }) do
			local c = Instance.new("Part")
			c.Size, c.Color, c.Material = s[1], s[3], Enum.Material.SmoothPlastic
			c.CanCollide, c.Massless = false, true
			c.CFrame = root.CFrame * CF(s[2])
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1, w.Parent = root, c, c
			c.Parent = m
		end
	end
	-- แสงวิญญาณจาง ๆ ให้หาเจอตอนกลางคืน
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = Color3.fromRGB(255, 120, 120), 9, 0.8, false
	l.Parent = root
end

-- เพื่อนตาย -> วางร่างตรงที่ตาย
function BodyService:OnDied(player)
	if not player:GetAttribute("InRun") then
		return
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return
	end
	self:RemoveBodiesOf(player.UserId) -- (ร่างเก่าที่ค้าง)
	if self.looks then
		self.looks[player.UserId] = nil -- ตัวละครใหม่ = หน้าตาใหม่
	end
	self.ctx.Services.DropService:Spawn(ID, 1, hrp.Position, { Place = true, BodyOf = player.UserId })
end

-- ลบร่างของคนนี้ทั้งหมด (ฟื้นแล้ว / ออกเกม)
function BodyService:RemoveBodiesOf(uid)
	local drops = self.ctx.Services.DropService
	for m, info in pairs(self.bodies) do
		if info.Owner == uid then
			self.bodies[m] = nil
			if m.Parent then
				drops:Remove(m)
			end
		end
	end
	local inv = self.ctx.Services.InventoryService
	for p, list in pairs(self.carried) do
		for i = #list, 1, -1 do
			if list[i] == uid then
				table.remove(list, i)
				inv:Remove(p, ID, 1)
			end
		end
	end
end

-- ชุบเพื่อนที่แคมป์
function BodyService:Revive(uid, by)
	local p = ownerPlayer(uid)
	local surv = self.ctx.Services.SurvivalService
	self:RemoveBodiesOf(uid)
	if self.looks then
		self.looks[uid] = nil
	end
	if not (p and p:GetAttribute("InRun") and p:GetAttribute("Dead")) then
		return
	end
	surv:Spawn(p)
	task.delay(1, function()
		local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.Health = hum.MaxHealth * 0.5
		end
	end)
	local fire = self.ctx.Services.CampService:FirePosition()
	if fire then
		self.ctx.Remotes.Get("HitFx"):FireAllClients("Refuel", { Position = fire })
	end
	if by and by ~= p then
		self.ctx.Broadcast(string.format("%s brought %s back to camp — revived!", by.DisplayName, p.DisplayName), "Good")
		if self.ctx.Services.QuestService then
			pcall(self.ctx.Services.QuestService.Progress, self.ctx.Services.QuestService, by, "Revive", 1)
		end
	else
		self.ctx.Broadcast(string.format("%s was brought back to camp — revived!", p.DisplayName), "Good")
	end
end

function BodyService:OnMoved(m, player)
	local info = self.bodies[m]
	if info then
		info.Moved = true
		info.By = player
	end
end

function BodyService:Tick()
	local drops = self.ctx.Services.DropService
	local inv = self.ctx.Services.InventoryService
	local camp = self.ctx.CampPosition
	local cs = self.ctx.Services.CampService
	local radius = (cs and cs.CampRadius and cs:CampRadius() or 60)
	local now = os.clock()
	-- ร่างบนพื้นในแคมป์ (มีคนขยับมาแล้ว) -> นับถอยหลังแล้วฟื้น
	for m, info in pairs(self.bodies) do
		if not m.Parent then
			self.bodies[m] = nil
		elseif not ownerPlayer(info.Owner) then
			self.bodies[m] = nil
			drops:Remove(m)
		elseif info.Moved and not m:GetAttribute("DraggedBy") and drops:InCamp(m) then
			info.InCampAt = info.InCampAt or now
			local left = REVIVE_DELAY - (now - info.InCampAt)
			local label = m.PrimaryPart and m.PrimaryPart:FindFirstChild("Label")
			if label and label:FindFirstChild("Text") then
				label.Text.Text = string.format("💖 Reviving… %d", math.max(1, math.ceil(left)))
			end
			if left <= 0 then
				self:Revive(info.Owner, info.By)
			end
		else
			info.InCampAt = nil
		end
	end
	-- ถือร่างในกระสอบเดินเข้าแคมป์ -> ฟื้นทันที
	if camp then
		for p in pairs(self.carried) do
			local list = p.Parent and self:Carried(p) or {}
			local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			if #list > 0 and root and ((root.Position - camp) * V(1, 0, 1)).Magnitude <= radius then
				for i = #list, 1, -1 do
					local uid = table.remove(list, i)
					inv:Remove(p, ID, 1)
					self:Revive(uid, p)
				end
			end
		end
	end
end

function BodyService:Start(ctx)
	Players.PlayerRemoving:Connect(function(p)
		self:RemoveBodiesOf(p.UserId)
		self.carried[p] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			local ok, err = pcall(self.Tick, self)
			if not ok then
				warn("[AS] body", err)
			end
		end
	end)
end

return BodyService
