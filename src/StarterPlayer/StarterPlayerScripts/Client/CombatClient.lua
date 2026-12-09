--[[
	CombatClient — กดตี/ยิง, วิ่ง (สตามิน่า), และเอฟเฟกต์การต่อสู้ทั้งหมดบนจอ
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Items = require(Shared.Items)
local Classes = require(Shared.Classes)
local Remotes = require(Shared.Remotes)
local UIKit = require(script.Parent.UIKit)
local SwingAnim = require(script.Parent.SwingAnim)
local ItemIcon = require(script.Parent.ItemIcon)

local CombatClient = {}
local player = Players.LocalPlayer
local camera = Workspace.CurrentCamera

-- เสียงในโลก (ProSoundEffects ใช้ได้ทุกเกม) · หลายไฟล์ = สุ่มทีละครั้ง
local function ids(...)
	local t = {}
	for _, n in ipairs({ ... }) do
		table.insert(t, "rbxassetid://" .. n)
	end
	return t
end
local SOUND = {
	Boom = ids(9125404320),
	Splash = ids(9120584388),
	Hurt = ids(9113502506, 9113568548),
	Land = ids(9113225735),
	GetUp = ids(17208327798),
	Slash = ids(9120972444, 9120972457, 9120972323), -- ฟันลม
	Flesh = ids(9113502506, 9113568548), -- โดนตัวสัตว์
	Chop = ids(9120806888, 9120807060, 9120807255), -- ขวานเข้าเนื้อไม้
	Mine = ids(9114084950, 9118597103, 9118598240), -- ทุบหิน/แร่
	Crystal = ids(9116394545, 9116395089),
	Bush = ids(17208405682),
	TreeFall = ids(9113225734, 9113225979),
	Build = ids(9114753310, 9114753327),
	Craft = ids(9114753327),
	Refuel = ids(9114439997, 9114439868),
	Break = ids(9113974103),
	WoodHit = ids(9113225985),
	Chest = ids(17208361335), -- เปิดกล่อง (เสียงรางวัล)
	Warp = ids(9113077334), -- ลมวูบหนัก (จิ้งจอกวาป/หาย)
	Snarl = ids(9120790555, 9120790847), -- หมาป่าแยกเขี้ยว (จิ้งจอกโผล่)
}

function CombatClient.Sound(name, at, volume, pitch)
	local list = SOUND[name]
	if not list then
		return
	end
	local id = list[math.random(1, #list)]
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume or 0.6
	s.PlaybackSpeed = pitch or 1
	s.RollOffMaxDistance = 300
	if typeof(at) == "Vector3" then
		local att = Instance.new("Attachment")
		att.WorldPosition = at
		att.Parent = Workspace.Terrain
		s.Parent = att
		Debris:AddItem(att, 6)
	else
		s.Parent = Workspace.CurrentCamera
		Debris:AddItem(s, 6)
	end
	s:Play()
end

---------------------------------------------------------------- จอสั่น
local shake = 0
CombatClient.ShakeEnabled = false -- ปิดจอสั่นทั้งเกม (ตีโดน/อาวุธ/ฝูงบุก/ฉากคัตซีน) กันผู้เล่นมึนหัว
local function addShake(power, time)
	shake = math.max(shake, power)
	task.delay(time or 0.3, function()
		shake = math.max(0, shake - power)
	end)
end
function CombatClient.Shake(power, time)
	-- ไม่สั่นจอ (ยกเว้นยืนอยู่ในเขตบอสทุบ = CombatClient.ZoneShake)
end
-- บอสทุบ/ระเบิด: สั่นเบา ๆ เฉพาะคนที่ยืนอยู่ในเขตนั้น (BossFX ตัดสินระยะเอง) · นอกเขตไม่สั่น
function CombatClient.ZoneShake(power, time)
	addShake(math.min(power, 0.6), time)
end

---------------------------------------------------------------- ตัวช่วย FX
local fxFolder = Instance.new("Folder")
fxFolder.Name = "ClientFX"
fxFolder.Parent = Workspace.CurrentCamera

local function fxPart(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	for k, v in pairs(props) do
		p[k] = v
	end
	p.Parent = fxFolder
	return p
end

local function ring(pos, radius, color, time, thickness)
	local r = fxPart({
		Shape = Enum.PartType.Cylinder, Size = Vector3.new(thickness or 0.6, 2, 2), Color = color, Transparency = 0.1,
		CFrame = CFrame.new(pos + Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, 0, math.pi / 2),
	})
	TweenService:Create(r, TweenInfo.new(time or 0.5, Enum.EasingStyle.Quad), { Size = Vector3.new(thickness or 0.6, radius * 2, radius * 2), Transparency = 1 }):Play()
	Debris:AddItem(r, (time or 0.5) + 0.1)
end

local function burst(pos, color, count, speed, size, texture)
	local a = Instance.new("Attachment")
	a.WorldPosition = pos
	a.Parent = Workspace.Terrain
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture or "rbxasset://textures/particles/sparkles_main.dds"
	e.Rate = 0
	e.Lifetime = NumberRange.new(0.5, 1.1)
	e.Speed = NumberRange.new(speed * 0.5, speed)
	e.SpreadAngle = Vector2.new(180, 180)
	e.LightEmission = 1
	e.Size = NumberSequence.new(size or 0.6, 0)
	e.Color = ColorSequence.new(color)
	e.Drag = 3
	e.Acceleration = Vector3.new(0, -12, 0)
	e.Parent = a
	e:Emit(count)
	Debris:AddItem(a, 2)
end

local function smoke(pos, color, count, size)
	local a = Instance.new("Attachment")
	a.WorldPosition = pos
	a.Parent = Workspace.Terrain
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Rate = 0
	e.Lifetime = NumberRange.new(1, 2)
	e.Speed = NumberRange.new(4, 10)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.4), NumberSequenceKeypoint.new(1, size) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	e.Color = ColorSequence.new(color)
	e.Drag = 2
	e.Parent = a
	e:Emit(count)
	Debris:AddItem(a, 3)
end

local function flashLight(pos, color, range, time)
	local a = Instance.new("Attachment")
	a.WorldPosition = pos
	a.Parent = Workspace.Terrain
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = 4
	l.Parent = a
	TweenService:Create(l, TweenInfo.new(time or 0.4), { Brightness = 0 }):Play()
	Debris:AddItem(a, (time or 0.4) + 0.1)
end

local function tracer(from, to, color, width, time)
	local dist = (to - from).Magnitude
	local p = fxPart({ Size = Vector3.new(width or 0.25, width or 0.25, dist), Color = color, CFrame = CFrame.lookAt((from + to) / 2, to) })
	TweenService:Create(p, TweenInfo.new(time or 0.25), { Transparency = 1, Size = Vector3.new(0.05, 0.05, dist) }):Play()
	Debris:AddItem(p, (time or 0.25) + 0.05)
end

local function floatText(pos, text, color, size, rise)
	local a = Instance.new("Attachment")
	a.WorldPosition = pos
	a.Parent = Workspace.Terrain
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(200, 50)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.MaxDistance = 220
	bb.Parent = a
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = text
	t.TextColor3 = color
	t.Font = Enum.Font.GothamBlack
	t.TextSize = size or 24
	t.TextStrokeTransparency = 0.2
	t.Parent = bb
	TweenService:Create(bb, TweenInfo.new(0.9, Enum.EasingStyle.Quad), { StudsOffsetWorldSpace = Vector3.new(math.random(-10, 10) / 10, rise or 4, 0) }):Play()
	TweenService:Create(t, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.5), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(a, 1.1)
end
CombatClient.FloatText = floatText

local function hitFlash(model)
	if not (model and model.Parent) then
		return
	end
	local h = model:FindFirstChild("HitFlash")
	if not h then
		h = Instance.new("Highlight")
		h.Name = "HitFlash"
		h.DepthMode = Enum.HighlightDepthMode.Occluded
		h.OutlineTransparency = 1
		h.FillColor = Color3.new(1, 1, 1)
		h.Parent = model
	end
	h.Enabled = true
	h.FillTransparency = 0.2
	TweenService:Create(h, TweenInfo.new(0.18), { FillTransparency = 1 }):Play()
end

-- ขอบจอแดงตอนเจ็บ
local vignette
local function hurtVignette(power)
	if not vignette then
		local gui = UIKit.Screen("HurtFX", 30, true)
		vignette = Instance.new("CanvasGroup")
		vignette.Size = UDim2.fromScale(1, 1)
		vignette.BackgroundTransparency = 1
		vignette.GroupTransparency = 1
		vignette.Parent = gui
		-- ขอบแดง 2 ชั้น (แนวนอน + แนวตั้ง)
		for _, rot in ipairs({ 0, 90 }) do
			local f = Instance.new("Frame")
			f.Size = UDim2.fromScale(1, 1)
			f.BorderSizePixel = 0
			f.BackgroundColor3 = Color3.fromRGB(170, 0, 0)
			f.Parent = vignette
			local grad = Instance.new("UIGradient")
			grad.Rotation = rot
			grad.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.22, 1), NumberSequenceKeypoint.new(0.78, 1), NumberSequenceKeypoint.new(1, 0.1) })
			grad.Parent = f
		end
	end
	vignette.GroupTransparency = math.clamp(1 - power, 0.25, 0.9)
	TweenService:Create(vignette, TweenInfo.new(0.7), { GroupTransparency = 1 }):Play()
end

-- เลือดต่ำจริง (< 25%): ขอบจอแดงเต้นช้าๆ ค้างไว้จนเลือดกลับมา (ไม่ขึ้นตอนเลือดยังเยอะ)
local lowVignette
RunService.Heartbeat:Connect(function()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local frac = hum and hum.Health > 0 and hum.Health / math.max(hum.MaxHealth, 1) or 1
	local low = frac < 0.25 and player:GetAttribute("InRun") == true and not player:GetAttribute("Dead")
	if not low then
		if lowVignette then
			lowVignette.GroupTransparency = 1
		end
		return
	end
	if not lowVignette then
		local gui = UIKit.Screen("LowHealthFX", 29, true)
		lowVignette = Instance.new("CanvasGroup")
		lowVignette.Size = UDim2.fromScale(1, 1)
		lowVignette.BackgroundTransparency = 1
		lowVignette.Parent = gui
		for _, rot in ipairs({ 0, 90 }) do
			local f = Instance.new("Frame")
			f.Size = UDim2.fromScale(1, 1)
			f.BorderSizePixel = 0
			f.BackgroundColor3 = Color3.fromRGB(150, 0, 0)
			f.Parent = lowVignette
			local grad = Instance.new("UIGradient")
			grad.Rotation = rot
			grad.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.18, 1), NumberSequenceKeypoint.new(0.82, 1), NumberSequenceKeypoint.new(1, 0.2) })
			grad.Parent = f
		end
	end
	-- ยิ่งเลือดน้อยยิ่งเข้ม · เต้นตามจังหวะหัวใจ
	local depth = 1 - frac / 0.25
	local beat = 0.5 + 0.5 * math.sin(os.clock() * (4 + depth * 4))
	lowVignette.GroupTransparency = 0.88 - depth * 0.3 - beat * 0.12
end)

---------------------------------------------------------------- ตี / ยิง
local lastSwing = 0
local function aimDirection()
	local mouse = UserInputService:GetMouseLocation()
	local ray = camera:ViewportPointToRay(mouse.X, mouse.Y)
	local char = player.Character
	local head = char and char:FindFirstChild("Head")
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { char }
	local res = Workspace:Raycast(ray.Origin, ray.Direction * 400, params)
	local target = res and res.Position or (ray.Origin + ray.Direction * 400)
	if head then
		return (target - head.Position).Unit
	end
	return ray.Direction
end

local function onActivate(tool, noAuto)
	local id = tool:GetAttribute("ItemId")
	local spec = Items.Tools[id]
	if not spec or spec.Kind == "Shield" then -- โล่: ไว้กันอย่างเดียว ไม่ตี
		return
	end
	if spec.Fishing then -- เบ็ดตกปลา: คลิก = เหวี่ยงเบ็ด/ดึงปลา (FishingClient) ไม่ตี · กดค้าง (noAuto) ไม่นับ กันดึงก่อนปลากิน
		if not noAuto and CombatClient.Fishing then
			CombatClient.Fishing.Activate(tool)
		end
		return
	end
	-- สลับเครื่องมืออัตโนมัติ (AutoTool): เล็งต้นไม้/หิน/สัตว์แต่ถือของไม่เหมาะ -> หยิบของที่ดีกว่าแล้วตีด้วยอันนั้น
	if not noAuto and CombatClient.AutoTool and CombatClient.AutoTool.Before(tool, function(t)
		onActivate(t, true)
	end) then
		return
	end
	local now = os.clock()
	if now - lastSwing < spec.Cooldown then
		return
	end
	lastSwing = now
	Remotes.Get("Attack"):FireServer(aimDirection())
	-- ท่าตีประจำอาวุธ (SwingAnim · เครื่องอื่นเล่นตาม HitFx "Swing") · ตัวละคร R6 = ท่าฟันของ Roblox
	if not SwingAnim.Play(player, id) and spec.Kind ~= "Bow" then
		local anim = Instance.new("StringValue")
		anim.Name = "toolanim"
		anim.Value = "Slash"
		anim.Parent = tool
	end
	CombatClient.Sound("Slash", nil, 0.35, 0.9 + math.random() * 0.2)
end

-- กดค้าง = ตีต่อเนื่อง (ตามคูลดาวน์ของอาวุธ) จนกว่าจะปล่อยปุ่ม/นิ้ว หรือเก็บของออกจากมือ
local heldTool = nil
local RELEASE = { [Enum.UserInputType.MouseButton1] = true, [Enum.UserInputType.Touch] = true }
UserInputService.InputEnded:Connect(function(input)
	if RELEASE[input.UserInputType] or input.KeyCode == Enum.KeyCode.ButtonR2 then
		heldTool = nil
	end
end)

-- ตีด้วยเครื่องมือนี้ทันที (ไม่ผ่าน AutoTool) — ใช้ตอนสลับให้อัตโนมัติ
function CombatClient.Swing(tool)
	onActivate(tool, true)
	if UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
		heldTool = tool
	end
end

local function hookTool(c)
	c:SetAttribute("Hooked", true)
	c.Activated:Connect(function()
		-- คลิกโดนของบนพื้น = จับลาก (DragClient) ไม่ฟัน
		local drag = script.Parent:FindFirstChild("DragClient")
		local ok, blocks = pcall(function()
			return drag and require(drag).Blocks()
		end)
		if ok and blocks then
			return
		end
		heldTool = c
		onActivate(c)
	end)
	c.Deactivated:Connect(function()
		if heldTool == c then
			heldTool = nil
		end
	end)
	c.Unequipped:Connect(function()
		if heldTool == c then
			heldTool = nil
		end
	end)
end

local function hookCharacter(char)
	char.ChildAdded:Connect(function(c)
		if c:IsA("Tool") and not c:GetAttribute("Hooked") then
			hookTool(c)
		end
	end)
end

---------------------------------------------------------------- วิ่ง / สตามิน่า
local stamina = 100
local sprinting = false
player:GetAttributeChangedSignal("StaminaRefill"):Connect(function()
	stamina = 100 -- ดื่มน้ำเบอร์รี่
end)
function CombatClient.SetSprint(on)
	sprinting = on == true
end
function CombatClient.IsSprinting()
	return sprinting
end
local function sprintAction(_, inputState)
	sprinting = inputState == Enum.UserInputState.Begin
	return Enum.ContextActionResult.Pass
end

---------------------------------------------------------------- FX จาก server
local Handlers = {}

Handlers.Hit = function(d)
	hitFlash(d.Model)
	local color = d.Crit and Color3.fromRGB(255, 220, 80) or Color3.fromRGB(255, 255, 255)
	local text = tostring(d.Amount)
	if d.Crit then
		text = text .. "!"
	end
	floatText(d.Position + Vector3.new(0, 3, 0), text, color, d.Crit and 30 or 22)
	if d.Mult and d.Mult > 1.1 then
		floatText(d.Position + Vector3.new(0, 5, 0), "Element weakness!", Color3.fromRGB(120, 255, 140), 18, 6)
	elseif d.Mult and d.Mult < 0.9 then
		floatText(d.Position + Vector3.new(0, 5, 0), "Resisted", Color3.fromRGB(170, 170, 180), 16, 6)
	end
	burst(d.Position, Color3.fromRGB(255, 230, 200), 8, 18, 0.4)
	CombatClient.Sound("Flesh", d.Position, 0.5, 0.9 + math.random() * 0.2)
	local char = player.Character
	if char and (char:GetPivot().Position - d.Position).Magnitude < 30 then
		CombatClient.Shake(0.15, 0.12)
	end
end

-- ดาเมจต่อเนื่อง (หิว/ไฟไหม้/ลาวา) มาทีละนิดทุกเฟรม -> ห้ามจอแดง/สั่นทุกครั้ง (เคยกะพริบแดงทั้งที่เลือดแทบไม่ลด)
--   สะสมไว้ ลดจริงครบ 8 ค่อยกะพริบเบาๆ ทีเดียว · ดาเมจโดนตีจริง (ก้อนเดียว >= 3) = จอแดงตามแรง
local TICK_SOURCES = { Hunger = true, Burn = true, Lava = true, Drown = true }
local tickDamage, lastTickFlash = 0, 0
Handlers.Hurt = function(d)
	local amount = tonumber(d.Amount) or 0
	if TICK_SOURCES[d.Source] or amount < 3 then
		tickDamage += amount
		if tickDamage >= 8 and os.clock() - lastTickFlash > 1.5 then
			tickDamage = 0
			lastTickFlash = os.clock()
			hurtVignette(0.22)
		end
		return
	end
	hurtVignette(math.clamp(amount / 40, 0.2, 0.7))
	CombatClient.Shake(math.clamp(d.Amount / 60, 0.15, 0.8), 0.25)
	if d.Amount >= 8 then
		CombatClient.Sound("Hurt", nil, 0.4)
	end
end

-- แรงกระแทก: จำกัดความแรง (แนวนอน 120 / ขึ้น 110) กันกระเด็นหลุดแมพ
local KB_SIDE, KB_UP = 120, 110
Handlers.Knockback = function(d)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root and typeof(d.Velocity) == "Vector3" then
		local v = d.Velocity
		local flat = Vector3.new(v.X, 0, v.Z)
		if flat.Magnitude > KB_SIDE then
			flat = flat.Unit * KB_SIDE
		end
		root.AssemblyLinearVelocity = flat + Vector3.new(0, math.clamp(v.Y, -KB_UP, KB_UP), 0)
	end
end
Handlers.Launch = Handlers.Knockback

Handlers.Pull = function(d)
	local t0 = os.clock()
	local conn
	conn = RunService.Heartbeat:Connect(function()
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not root or os.clock() - t0 > (d.Time or 2) then
			conn:Disconnect()
			return
		end
		local dir = (d.Center - root.Position) * Vector3.new(1, 0, 1)
		-- หยุดดูดที่ขอบตัวบอส (เดิมดูดเข้ากลางตัว -> ชนกล่องชนยักษ์ของเยติแล้วฟิสิกส์ดีดผู้เล่นกระเด็นไกลเป็นพันสตั๊ด)
		local stop = d.Stop or 3
		if dir.Magnitude > stop then
			-- ดูดเข้าแบบลื่นน้ำแข็ง: ยังบังคับเดินได้แต่ช้าลง (เดินหนีสุดแรง = ค่อย ๆ หลุดออก) · กระโดดได้ (ไม่ทับความเร็วแนวตั้ง)
			local v = root.AssemblyLinearVelocity
			local k = math.clamp((dir.Magnitude - stop) / 10, 0.2, 1)
			local hum = player.Character:FindFirstChildOfClass("Humanoid")
			local move = hum and hum.MoveDirection * hum.WalkSpeed * 0.75 or Vector3.zero
			local pull = dir.Unit * 8 * k + dir.Unit:Cross(Vector3.new(0, 1, 0)) * 4 * k
			local flat = Vector3.new(v.X, 0, v.Z)
			local want = move + pull
			flat = flat:Lerp(want, 0.25) -- ลื่น: ความเร็วเปลี่ยนแบบค่อยเป็นค่อยไป
			root.AssemblyLinearVelocity = Vector3.new(flat.X, v.Y, flat.Z)
		end
	end)
end

Handlers.Arrow = function(d)
	local color = d.Element == "Air" and Color3.fromRGB(200, 230, 255) or Color3.fromRGB(255, 236, 190)
	tracer(d.From, d.To, color, d.Element and 0.4 or 0.18, 0.35)
	burst(d.To, color, 6, 10, 0.3)
end

Handlers.Bolt = function(d)
	tracer(d.From, d.To, Color3.fromRGB(230, 220, 200), 0.35, 0.3)
end

Handlers.Slam = function(d)
	local color = UIKit.Colors.Element[d.Element] or Color3.fromRGB(255, 255, 255)
	ring(d.Position - Vector3.new(0, 2, 0), d.Radius or 10, color, 0.45, 1)
	smoke(d.Position, Color3.fromRGB(150, 140, 120), 12, 6)
	CombatClient.Shake(0.4, 0.2)
end

local function bigImpact(d, smokeColor)
	local color = d.Color or Color3.fromRGB(255, 140, 50)
	local r = d.Radius or 8
	ring(d.Position, r, color, 0.55, 1.4)
	burst(d.Position + Vector3.new(0, 2, 0), color, 30, 40, 1.2)
	smoke(d.Position, smokeColor or Color3.fromRGB(70, 60, 60), 14, r * 0.8)
	flashLight(d.Position + Vector3.new(0, 4, 0), color, r * 4, 0.5)
	local char = player.Character
	local dist = char and (char:GetPivot().Position - d.Position).Magnitude or 999
	if dist < 120 then
		CombatClient.Shake(math.clamp((120 - dist) / 120, 0.1, 1) * 0.9, 0.35)
	end
end

Handlers.Explosion = function(d)
	bigImpact(d)
	CombatClient.Sound("Boom", d.Position, 0.7)
end
Handlers.Shockwave = function(d)
	bigImpact(d, Color3.fromRGB(110, 100, 90))
	ring(d.Position, (d.Radius or 10) * 1.3, Color3.fromRGB(255, 255, 255), 0.8, 0.4)
	CombatClient.Sound("Boom", d.Position, 0.9, 0.7)
end
Handlers.Splash = function(d)
	bigImpact(d, Color3.fromRGB(200, 230, 255))
	CombatClient.Sound("Splash", d.Position, 0.9)
end
Handlers.Geyser = function(d)
	local col = fxPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(2, 8, 8), Color = Color3.fromRGB(120, 220, 255), Transparency = 0.3, Material = Enum.Material.Glass, CFrame = CFrame.new(d.Position) * CFrame.Angles(0, 0, math.pi / 2) })
	TweenService:Create(col, TweenInfo.new(0.5, Enum.EasingStyle.Quad), { Size = Vector3.new(50, 12, 12), CFrame = CFrame.new(d.Position + Vector3.new(0, 25, 0)) * CFrame.Angles(0, 0, math.pi / 2), Transparency = 1 }):Play()
	Debris:AddItem(col, 0.6)
	Handlers.Splash(d)
end
Handlers.Lightning = function(d)
	local from = d.Position + Vector3.new(math.random(-10, 10), 160, math.random(-10, 10))
	local prev = from
	for i = 1, 8 do
		local t = i / 8
		local p = from:Lerp(d.Position, t) + (i < 8 and Vector3.new(math.random(-6, 6), 0, math.random(-6, 6)) or Vector3.zero)
		tracer(prev, p, Color3.fromRGB(200, 225, 255), 1.2, 0.35)
		prev = p
	end
	flashLight(d.Position + Vector3.new(0, 10, 0), Color3.fromRGB(190, 220, 255), 120, 0.4)
	local cc = Lighting:FindFirstChild("ASGrade")
	if cc then
		local b = cc.Brightness
		cc.Brightness = b + 0.4
		task.delay(0.08, function()
			cc.Brightness = b
		end)
	end
	bigImpact(d, Color3.fromRGB(120, 130, 160))
	CombatClient.Sound("Boom", d.Position, 1, 1.3)
end
Handlers.Cyclone = function(d)
	for i = 1, 4 do
		task.delay(i * 0.25, function()
			ring(d.Position, (d.Radius or 40) * (1 - i * 0.18), Color3.fromRGB(220, 235, 255), 0.6, 0.5)
		end)
	end
	smoke(d.Position, Color3.fromRGB(220, 230, 240), 30, 14)
end
Handlers.Gust = function(d)
	ring(d.Position, d.Radius or 40, Color3.fromRGB(220, 235, 255), 0.6, 0.6)
end

Handlers.Death = function(d)
	local color = UIKit.Colors.Element[d.Element] or Color3.fromRGB(230, 220, 200)
	burst(d.Position, color, d.Boss and 80 or 20, d.Boss and 60 or 20, d.Boss and 2 or 0.7)
	if d.Boss then
		smoke(d.Position, Color3.fromRGB(40, 36, 40), 40, 30)
		CombatClient.Shake(1, 0.8)
		CombatClient.Sound("Boom", d.Position, 1, 0.5)
	end
end
Handlers.Vanish = function(d)
	smoke(d.Position, Color3.fromRGB(30, 30, 36), 14, 6)
end
Handlers.Immune = function(d)
	floatText(d.Position, "Can't be killed... drive it off with light!", Color3.fromRGB(200, 200, 220), 20, 5)
end
-- ขอบจอมืดแวบ (ความหลอน ไม่ใช่เจ็บ — สีแดงสงวนไว้ให้ดาเมจ/เลือดต่ำ)
local dread
local function dreadVignette(power)
	if not dread then
		local gui = UIKit.Screen("DreadFX", 28, true)
		dread = Instance.new("CanvasGroup")
		dread.Size = UDim2.fromScale(1, 1)
		dread.BackgroundTransparency = 1
		dread.GroupTransparency = 1
		dread.Parent = gui
		for _, rot in ipairs({ 0, 90 }) do
			local f = Instance.new("Frame")
			f.Size = UDim2.fromScale(1, 1)
			f.BorderSizePixel = 0
			f.BackgroundColor3 = Color3.fromRGB(6, 2, 14)
			f.Parent = dread
			local grad = Instance.new("UIGradient")
			grad.Rotation = rot
			grad.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.25, 1), NumberSequenceKeypoint.new(0.75, 1), NumberSequenceKeypoint.new(1, 0) })
			grad.Parent = f
		end
	end
	dread.GroupTransparency = 1 - power
	TweenService:Create(dread, TweenInfo.new(1.6), { GroupTransparency = 1 }):Play()
end

-- จิ้งจอกจันทรา: โผล่ (วาป) — ควันม่วงดำพุ่ง + วงพื้น + เสียงวูบ/แยกเขี้ยว · เหยื่อ = ขอบจอมืด + สั่น
Handlers.StalkerWarp = function(d)
	local pos = d.Position
	smoke(pos + Vector3.new(0, 3, 0), Color3.fromRGB(40, 16, 60), 30, 14)
	smoke(pos + Vector3.new(0, 1, 0), Color3.fromRGB(8, 4, 14), 18, 18)
	burst(pos + Vector3.new(0, 4, 0), Color3.fromRGB(190, 110, 255), 26, 26, 0.7)
	ring(pos, 16, Color3.fromRGB(150, 70, 230), 0.6, 0.5)
	CombatClient.Sound("Warp", pos, 1.2, 0.55)
	task.delay(0.15, function()
		CombatClient.Sound("Snarl", pos, 1.4, 0.8)
	end)
	if d.Prey == player then
		task.delay(0.1, function()
			dreadVignette(0.75)
			CombatClient.Shake(0.35, 1.2)
		end)
	end
end
-- จิ้งจอกจันทรา: ตะปบ — รอยกรงเล็บม่วง 3 เส้นเฉียง + ประกาย + เสียงแยกเขี้ยว
-- จิ้งจอกจันทรา: ตะปบ — กรงเล็บแสงจันทร์ 3 เส้น + เสี้ยวจันทร์เรืองแสง + คลื่นเงาม่วง + ประกายดาว
local MOON = Color3.fromRGB(196, 120, 255)
local MOON_CORE = Color3.fromRGB(240, 215, 255)
Handlers.StalkerPounce = function(d)
	local pos, dir = d.Position, d.Dir or Vector3.new(0, 0, -1)
	local side = dir:Cross(Vector3.new(0, 1, 0))
	local VL = require(script.Parent:WaitForChild("VFXLib"))
	-- รอยกรงเล็บ: เส้นขาวอมม่วงตรงกลาง + ขอบม่วงหนา (เฉียงลงตามท่าตะปบ)
	for k = -1, 1 do
		local c = pos + side * k * 1.5
		local a0, a1 = c + Vector3.new(0, 3.6, 0) - side * 2.6, c - Vector3.new(0, 2.6, 0) + side * 2.6
		tracer(a0, a1, MOON, 0.55, 0.35)
		tracer(a0, a1, MOON_CORE, 0.18, 0.22)
	end
	local look = CFrame.lookAt(pos, pos + dir)
	VL.Play("VFXPack/Anime/Slashes-01", look, { Scale = 1.6, Duration = 0.35, Tint = MOON })
	VL.Play("VFXPack/Anime/Slash-Impact-01", look * CFrame.new(0, 0, -1.5), { Scale = 1.4, Duration = 0.3, Tint = MOON })
	-- เสี้ยวจันทร์เรืองแสงวาบหลังรอยเล็บ (อนุภาคบวกแสง: พื้นดำของภาพไม่โผล่)
	local tex
	local dcl = VL.Find("VFXPack/cresent")
	dcl = dcl and (dcl:IsA("Decal") and dcl or dcl:FindFirstChildWhichIsA("Decal", true))
	tex = dcl and dcl.Texture
	local at = Instance.new("Attachment")
	at.WorldPosition = pos + Vector3.new(0, 1, 0)
	at.Parent = Workspace.Terrain
	if tex then
		local e = Instance.new("ParticleEmitter")
		e.Texture = tex
		e.Rate = 0
		e.LightEmission = 1
		e.LightInfluence = 0
		e.Speed = NumberRange.new(0)
		e.Lifetime = NumberRange.new(0.45)
		e.Rotation = NumberRange.new(-40, 40)
		e.Color = ColorSequence.new(MOON_CORE, MOON)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 9) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
		e.Parent = at
		e:Emit(1)
	end
	-- ประกายดาวกระจาย + หมอกเงาม่วงม้วน
	local sp = Instance.new("ParticleEmitter")
	sp.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sp.Rate = 0
	sp.LightEmission = 1
	sp.Speed = NumberRange.new(12, 26)
	sp.SpreadAngle = Vector2.new(180, 180)
	sp.Lifetime = NumberRange.new(0.4, 0.8)
	sp.Drag = 4
	sp.Color = ColorSequence.new(MOON_CORE, MOON)
	sp.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.1), NumberSequenceKeypoint.new(1, 0) })
	sp.Parent = at
	sp:Emit(26)
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = MOON, 18, 6
	light.Parent = at
	TweenService:Create(light, TweenInfo.new(0.45), { Brightness = 0 }):Play()
	Debris:AddItem(at, 1.2)
	smoke(pos, Color3.fromRGB(40, 16, 60), 8, 8)
	burst(pos, MOON, 14, 18, 0.55)
	CombatClient.Sound("Snarl", pos, 1.2, 1)
end
-- จิ้งจอกจันทรา: หายตัว — ควันดำม้วน + เสียงวูบต่ำ
Handlers.StalkerFade = function(d)
	smoke(d.Position + Vector3.new(0, 2, 0), Color3.fromRGB(20, 10, 30), 26, 16)
	burst(d.Position + Vector3.new(0, 4, 0), Color3.fromRGB(150, 80, 220), 14, 14, 0.5)
	CombatClient.Sound("Warp", d.Position, 0.9, 0.42)
end
-- คนอื่นตี: เล่นท่าตีของอาวุธนั้นบนตัวเขา (ตัวเองเล่นไปแล้วตอนกด)
Handlers.Swing = function(d)
	if d.Player ~= player then
		SwingAnim.Play(d.Player, d.Id)
	end
end

Handlers.StalkerStare = function(d)
	dreadVignette(0.6)
	CombatClient.Shake(0.2, 2)
	local hb = Instance.new("Sound")
	hb.SoundId = SOUND.Land
	hb.Volume = 1
	hb.PlaybackSpeed = 0.4
	hb.Parent = Workspace.CurrentCamera
	local beats = math.floor((d.Time or 2.2) / 0.55) -- หัวใจเต้นตลอดช่วงที่โดนจ้อง (ครบเวลา = พุ่งตี)
	for i = 0, beats do
		task.delay(i * 0.55, function()
			hb:Play()
		end)
	end
	Debris:AddItem(hb, beats * 0.55 + 1)
end
Handlers.BossCast = function(d)
	local model = d.Model
	local root = model and model:FindFirstChild("HumanoidRootPart")
	if root then
		floatText(root.Position + Vector3.new(0, model:GetExtentsSize().Y * 0.6, 0), d.Text, Color3.fromRGB(255, 120, 100), 34, 6)
	end
end
Handlers.NodeHit = function(d)
	local colors = { Tree = Color3.fromRGB(150, 110, 70), Rock = Color3.fromRGB(170, 170, 170), Crystal = Color3.fromRGB(200, 240, 255), Bush = Color3.fromRGB(110, 200, 90) }
	burst(d.Position + Vector3.new(0, 3, 0), colors[d.Kind] or Color3.new(1, 1, 1), 8, 14, 0.5, "rbxasset://textures/particles/smoke_main.dds")
	local snd = ({ Tree = "Chop", Rock = "Mine", Crystal = "Crystal", Bush = "Bush" })[d.Kind]
	if snd then
		CombatClient.Sound(snd, d.Position, 0.55, 0.92 + math.random() * 0.16)
	end
	local node = d.Node
	if node and node.Parent then
		local cf = node:GetPivot()
		node:PivotTo(cf * CFrame.Angles(0, 0, math.rad(2)))
		task.delay(0.06, function()
			if node.Parent then
				node:PivotTo(cf)
			end
		end)
	end
end
-- เก็บเบอร์รี่จากต้น: ลูกเด้งออกจากต้นลอยโค้งเข้าตัวคนเก็บ (กิน = เข้าปาก)
Handlers.BerryPick = function(d)
	local from = d.From
	local char = d.Player and d.Player.Character
	local head = char and (char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart"))
	if typeof(from) ~= "Vector3" or not head then
		return
	end
	local b = Instance.new("Part")
	b.Shape = Enum.PartType.Ball
	b.Size = Vector3.one * 0.7
	b.Color = Color3.fromRGB(160, 80, 190)
	b.Material = Enum.Material.SmoothPlastic
	b.Anchored, b.CanCollide, b.CanQuery, b.CanTouch, b.CastShadow = true, false, false, false, false
	b.Position = from
	b.Parent = workspace
	burst(from, Color3.fromRGB(110, 200, 90), 5, 8, 0.35, "rbxasset://textures/particles/smoke_main.dds")
	local t0, dur = os.clock(), 0.32
	local conn
	conn = game:GetService("RunService").RenderStepped:Connect(function()
		local a = math.min(1, (os.clock() - t0) / dur)
		if not head.Parent or a >= 1 then
			conn:Disconnect()
			b:Destroy()
			return
		end
		local to = head.Position + Vector3.new(0, d.Eat and 0 or -1.2, 0)
		b.Position = from:Lerp(to, a) + Vector3.new(0, math.sin(a * math.pi) * 2.2, 0)
		b.Size = Vector3.one * (0.7 * (1 - a * 0.5))
	end)
	if d.Player == game:GetService("Players").LocalPlayer then
		CombatClient.Sound("Bush", from, 0.4, 1.25)
	end
end
-- พัง/วางของ: ท่าแยกตามวัสดุ (BreakFX)
local BreakFX = require(script.Parent:WaitForChild("BreakFX"))
BreakFX.Init({
	Sound = CombatClient.Sound, Shake = CombatClient.Shake, Burst = burst, Smoke = smoke, Ring = ring, Flash = flashLight,
	ElementColors = UIKit.Colors.Element,
})
for _, name in ipairs({ "NodeBreak", "StructureBreak", "Build" }) do
	Handlers[name] = function(d)
		task.spawn(BreakFX[name], d)
	end
end
-- หินวาร์ป: วงแสงแผ่ + ประกายพุ่งขึ้น (ต้นทาง = ตอนหายไป · ปลายทาง = ตอนโผล่)
Handlers.WarpPad = function(d)
	local pos = d.Position
	if typeof(pos) ~= "Vector3" then
		return
	end
	local col = d.Color or Color3.fromRGB(110, 220, 255)
	ring(pos + Vector3.new(0, 0.4, 0), 9, col, 0.6, 0.4)
	burst(pos + Vector3.new(0, 2.5, 0), col, d.Arrive and 30 or 22, 14, 0.45)
	flashLight(pos + Vector3.new(0, 3, 0), col, 28, 0.6)
	CombatClient.Sound("Craft", pos, 0.35)
end
Handlers.Craft = function(d)
	burst(d.Position + Vector3.new(0, 4, 0), Color3.fromRGB(255, 220, 140), 16, 12, 0.4)
	CombatClient.Sound("Craft", d.Position, 0.55)
end
Handlers.Refuel = function(d)
	burst(d.Position + Vector3.new(0, 4, 0), Color3.fromRGB(255, 160, 60), 30, 22, 0.6)
	flashLight(d.Position + Vector3.new(0, 4, 0), Color3.fromRGB(255, 170, 80), 50, 0.8)
	CombatClient.Sound("Refuel", d.Position, 0.6)
end
Handlers.FireHit = function(d)
	burst(d.Position + Vector3.new(0, 3, 0), Color3.fromRGB(255, 120, 40), 6, 10, 0.4)
end
Handlers.StructureHit = function(d)
	local s = d.Structure
	if not (s and s.Parent) then
		return
	end
	-- หลอดเลือดสิ่งก่อสร้าง: ป้ายชื่อ + หลอดใหญ่ขอบดำ สีตามเลือดที่เหลือ (เขียว -> เหลือง -> แดง) + ตัวเลข
	--   โดนตี = โผล่ 6 วิ · เลือดเปลี่ยน (โดนตี/เสาดินซ่อม) อัปเดตทันที
	local bb = s:FindFirstChild("HPBar")
	if not bb then
		bb = Instance.new("BillboardGui")
		bb.Name = "HPBar"
		bb.Size = UDim2.fromOffset(170, 44)
		bb.StudsOffsetWorldSpace = Vector3.new(0, s:GetExtentsSize().Y + 2.5, 0)
		bb.AlwaysOnTop = true
		bb.MaxDistance = 160
		bb.LightInfluence = 0
		bb.Adornee = s.PrimaryPart or s:FindFirstChildWhichIsA("BasePart")
		bb.Parent = s
		local name = Instance.new("TextLabel")
		name.Name = "Title"
		name.Size = UDim2.new(1, 0, 0, 18)
		name.BackgroundTransparency = 1
		name.Font = Enum.Font.GothamBlack
		name.TextSize = 15
		name.TextColor3 = Color3.new(1, 1, 1)
		name.TextStrokeTransparency = 0.2
		name.Text = Items.DisplayName(s:GetAttribute("Kind") or "")
		name.Parent = bb
		local back = Instance.new("Frame")
		back.Name = "Back"
		back.Position = UDim2.fromOffset(0, 20)
		back.Size = UDim2.new(1, 0, 0, 20)
		back.BackgroundColor3 = Color3.fromRGB(25, 22, 20)
		back.BackgroundTransparency = 0.1
		back.BorderSizePixel = 0
		back.ClipsDescendants = true
		back.Parent = bb
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 6)
		corner.Parent = back
		local stroke = Instance.new("UIStroke")
		stroke.Color = Color3.new(0, 0, 0)
		stroke.Thickness = 2
		stroke.Parent = back
		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.Size = UDim2.fromScale(1, 1)
		fill.BorderSizePixel = 0
		fill.Parent = back
		local fc = Instance.new("UICorner")
		fc.CornerRadius = UDim.new(0, 6)
		fc.Parent = fill
		local shine = Instance.new("UIGradient")
		shine.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(170, 170, 170))
		shine.Rotation = 90
		shine.Parent = fill
		local txt = Instance.new("TextLabel")
		txt.Name = "Num"
		txt.Size = UDim2.fromScale(1, 1)
		txt.BackgroundTransparency = 1
		txt.Font = Enum.Font.GothamBold
		txt.TextSize = 14
		txt.TextColor3 = Color3.new(1, 1, 1)
		txt.TextStrokeTransparency = 0
		txt.ZIndex = 3
		txt.Parent = back
		local function update()
			local hp = math.max(0, s:GetAttribute("Health") or 0)
			local mx = math.max(s:GetAttribute("MaxHealth") or 1, 1)
			local frac = math.clamp(hp / mx, 0, 1)
			fill.Size = UDim2.fromScale(frac, 1)
			fill.BackgroundColor3 = frac > 0.6 and Color3.fromRGB(80, 210, 90) or frac > 0.3 and Color3.fromRGB(240, 200, 60) or Color3.fromRGB(230, 60, 50)
			txt.Text = string.format("%d / %d", math.ceil(hp), math.floor(mx + 0.5))
			local lv = s:GetAttribute("Level") or 1
			name.Text = Items.DisplayName(s:GetAttribute("Kind") or "") .. (Items.StructUpgrades[s:GetAttribute("Kind") or ""] and (" Lv." .. lv) or "")
		end
		s:GetAttributeChangedSignal("Health"):Connect(update)
		s:GetAttributeChangedSignal("Level"):Connect(update)
		update()
	end
	bb.Enabled = true
	local token = (bb:GetAttribute("Shown") or 0) + 1
	bb:SetAttribute("Shown", token)
	task.delay(6, function()
		if bb.Parent and bb:GetAttribute("Shown") == token then
			bb.Enabled = false
		end
	end)
end

-- เครื่องย่อย: ลูกกลิ้งหมุน เครื่องสั่น ขี้เลื่อย/ประกายไฟ/ฝุ่นหินพุ่ง + ตัวเลขของที่ได้
local grindState = {}
Handlers.Grind = function(d)
	local bench = d.Bench
	local hopper = bench and bench:FindFirstChild("Hopper")
	if not hopper then
		return
	end
	local st = grindState[bench]
	if not st then
		st = { Until = 0 }
		grindState[bench] = st
	end
	local already = os.clock() < st.Until
	st.Until = os.clock() + 1.6
	-- อนุภาคตามชนิดของ
	local hasWood, hasHard = false, false
	local got = {}
	for id, n in pairs(d.Items or {}) do
		if id == "Wood" or id == "Fiber" then
			hasWood = true
		else
			hasHard = true
		end
		table.insert(got, { id, n })
	end
	table.sort(got, function(a, b)
		return a[1] < b[1]
	end)
	local outPart = bench:FindFirstChild("GrindOut")
	local top = outPart and outPart.Position or (hopper.Position + Vector3.new(0, hopper.Size.Y * 0.4, 0))
	if hasWood then
		burst(top, Color3.fromRGB(214, 170, 110), 30, 18, 0.5, "rbxasset://textures/particles/smoke_main.dds")
		burst(top, Color3.fromRGB(170, 120, 70), 20, 22, 0.35)
	end
	if hasHard then
		burst(top, Color3.fromRGB(255, 200, 110), 28, 26, 0.3)
		smoke(top, Color3.fromRGB(150, 145, 140), 10, 4)
	end
	-- ป้ายลอยขึ้น: รูปไอเทมจริง (ItemIcon) + "+n ชื่อ" ต่อชนิด
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(420, 52)
	bb.StudsOffsetWorldSpace = Vector3.new(0, hopper.Size.Y * 0.9, 0)
	bb.AlwaysOnTop = true
	bb.Adornee = hopper
	local lay = Instance.new("UIListLayout")
	lay.FillDirection = Enum.FillDirection.Horizontal
	lay.HorizontalAlignment = Enum.HorizontalAlignment.Center
	lay.VerticalAlignment = Enum.VerticalAlignment.Center
	lay.SortOrder = Enum.SortOrder.LayoutOrder
	lay.Padding = UDim.new(0, 6)
	lay.Parent = bb
	local fade = TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	for i, g in ipairs(got) do
		local vp = ItemIcon.Make(bb, g[1], { Size = UDim2.fromOffset(44, 44), LayoutOrder = i * 2 })
		TweenService:Create(vp, fade, { ImageTransparency = 1 }):Play()
		local t = Instance.new("TextLabel")
		t.Size = UDim2.fromOffset(0, 44)
		t.AutomaticSize = Enum.AutomaticSize.X
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.GothamBlack
		t.TextSize = 30
		t.TextColor3 = Color3.fromRGB(150, 255, 160)
		t.TextStrokeTransparency = 0.3
		t.Text = "+" .. g[2] .. " " .. Items.DisplayName(g[1]) .. (i < #got and "  " or "")
		t.LayoutOrder = i * 2 + 1
		t.Parent = bb
		TweenService:Create(t, fade, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end
	bb.Parent = hopper
	TweenService:Create(bb, TweenInfo.new(1.6), { StudsOffsetWorldSpace = Vector3.new(0, hopper.Size.Y + 6, 0) }):Play()
	Debris:AddItem(bb, 1.7)
	if already then
		return
	end
	-- ลูกกลิ้งหมุน + เครื่องสั่น (ฝั่งนี้เท่านั้น)
	local rollers = {}
	for _, r in ipairs(bench:GetChildren()) do
		if r:IsA("BasePart") and r:GetAttribute("Spin") then
			table.insert(rollers, { r, r.CFrame, r:GetAttribute("Spin") })
		end
	end
	local model = bench:FindFirstChild("CrafterModel")
	local base = model and model:GetPivot()
	task.spawn(function()
		local a = 0
		while os.clock() < st.Until and bench.Parent do
			local dt = RunService.RenderStepped:Wait()
			a += dt * 14
			for _, e in ipairs(rollers) do
				e[1].CFrame = e[2] * CFrame.Angles(a * e[3], 0, 0)
			end
			if model and base then
				model:PivotTo(base * CFrame.new(math.sin(a * 3.1) * 0.06, math.abs(math.sin(a * 2.3)) * 0.05, math.cos(a * 2.7) * 0.06))
			end
		end
		for _, e in ipairs(rollers) do
			e[1].CFrame = e[2]
		end
		if model and base then
			model:PivotTo(base)
		end
	end)
	CombatClient.Sound("Land", hopper.Position, 0.6, 0.8)
end

-- เอฟเฟกต์จากคลัง VFX (แพ็ก Creator Store) สำหรับตี/ตัด/ทุบ/คราฟต์
local VFXLib = require(script.Parent:WaitForChild("VFXLib"))
local function vfx(name, pos, opts)
	pcall(VFXLib.Play, name, CFrame.new(pos), opts or {})
end
local VFX_NAMES = {
	RockRing = "VFXPack/vfx pack/f", Crack = "VFXPack/Anime/Crack-01", Shiny = "VFXPack/Anime/Shiny-01", Charge = "VFXPack/Anime/Charge-01",
	ShieldBreak = "VFXPack/Anime/Shield-Break-01", Fire = "VFXPack/Anime/Fire-02", Punch = "VFXPack/Anime/Blood-Punch-01", Ice = "IceStomp",
}

-- ระเบิดของกระสุนที่มีเอฟเฟกต์เฉพาะ (คทาเพลิง: Store "ExplosionCharge") แทนลูกระเบิดพื้นฐาน
local baseExplosion = Handlers.Explosion
Handlers.Explosion = function(d)
	if d.FxKind and CombatClient.ClassFX and CombatClient.ClassFX.Impact(d) then
		return
	end
	if d.Fx then
		vfx(d.Fx, d.Position, { Scale = d.FxScale or 0.3, Duration = 0.35, Burst = 1 })
		CombatClient.Sound("Boom", d.Position, 0.6, 1.15)
		return
	end
	baseExplosion(d)
end

-- เอฟเฟกต์สกิลบอส (BossFX)
local BossFX = require(script.Parent:WaitForChild("BossFX"))
BossFX.Init(function(power, time)
	CombatClient.Shake(power, time)
end, CombatClient.ZoneShake)
for k, fn in pairs(BossFX.Handlers) do
	Handlers[k] = fn
end
local function wrap(name, extra)
	local base = Handlers[name]
	Handlers[name] = function(d)
		if base then
			base(d)
		end
		pcall(extra, d)
	end
end
wrap("Hit", function(d)
	vfx(VFX_NAMES.Punch, d.Position, { Scale = d.Crit and 1.6 or 1, Duration = 0.15 })
end)
wrap("NodeHit", function(d)
	local p = d.Position + Vector3.new(0, 3, 0)
	if d.Kind == "Rock" then
		vfx(VFX_NAMES.Crack, p, { Scale = 1.2, Duration = 0.15 })
	elseif d.Kind == "Crystal" then
		vfx(VFX_NAMES.Shiny, p, { Scale = 1.4, Duration = 0.2 })
	elseif d.Kind == "Tree" then
		burst(p + Vector3.new(0, 3, 0), Color3.fromRGB(90, 150, 70), 10, 12, 0.5)
	end
end)
wrap("Craft", function(d)
	vfx(VFX_NAMES.Shiny, d.Position + Vector3.new(0, 4, 0), { Scale = 2, Duration = 0.25 })
end)
-- เปิดกล่อง (ทุกกล่องในเกม): สั่น -> เด้งขึ้น + ยืด -> แสงพุ่งขึ้นฟ้า + ประกาย + วงคลื่น · Tier 1-3 ยิ่งสูงยิ่งอลัง
local ChestLid = require(game:GetService("ReplicatedStorage").Shared.ChestLid)
-- ฝาหีบ: สั่นในที่ -> ดีดเปิดเกินนิด แล้วตีกลับมาค้างที่มุมเปิด (เซิร์ฟเวอร์ตั้งค่าเดียวกันตามมา)
local function swingLid(model, lid, hinge, tier, color)
	local closed = ChestLid.Closed(lid)
	local base = model:GetPivot()
	local t0 = os.clock()
	while model.Parent and lid.Parent do
		local t = os.clock() - t0
		if t < 0.38 then
			-- สั่นทั้งกล่อง + ฝากระพือ (มีอะไรดันอยู่ข้างใน)
			local k = t / 0.38
			model:PivotTo(base * CFrame.Angles(0, 0, math.sin(t * 55) * 0.05 * k))
			lid.CFrame = ChestLid.CFrameAt(closed, hinge, math.max(0, math.sin(t * 42)) * 0.05 * k)
		elseif t < 1.05 then
			if t - 0.38 < 0.02 then
				model:PivotTo(base)
			end
			-- easeOutBack: พุ่งเปิดเกินไปนิดแล้วตีกลับ
			local k = math.clamp((t - 0.38) / 0.67, 0, 1)
			local s = 1.9
			local e = 1 + (s + 1) * (k - 1) ^ 3 + s * (k - 1) ^ 2
			lid.CFrame = ChestLid.CFrameAt(closed, hinge, e)
		else
			break
		end
		RunService.RenderStepped:Wait()
	end
	if lid.Parent then
		lid.CFrame = ChestLid.CFrameAt(closed, hinge, 1)
	end
	-- แสงจากข้างในหีบ ค่อยๆ จางลง
	local body = model:FindFirstChild("Body", true)
	if body and body:IsA("BasePart") then
		local l = Instance.new("PointLight")
		l.Color = color
		l.Range = 12 + tier * 4
		l.Brightness = 3
		l.Parent = body
		TweenService:Create(l, TweenInfo.new(3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Brightness = 0 }):Play()
		Debris:AddItem(l, 3.2)
	end
end

Handlers.ChestOpen = function(d)
	local tier = math.clamp(d.Tier or 1, 1, 3)
	local color = typeof(d.Color) == "Color3" and d.Color or Color3.fromRGB(255, 214, 110)
	local model = typeof(d.Model) == "Instance" and d.Model:IsA("Model") and d.Model or nil
	local pos = typeof(d.Position) == "Vector3" and d.Position or (model and model:GetPivot().Position)
	if not pos then
		return
	end
	local cam = Workspace.CurrentCamera
	if cam and (cam.CFrame.Position - pos).Magnitude > 400 then
		return
	end
	-- หีบฝาเปิดได้: ฝาดีดเปิดจริง · หีบรุ่นเก่า: ตัวกล่องสั่น -> เด้ง (ขยับเฉพาะบนเครื่องเรา ไม่กระทบเซิร์ฟเวอร์)
	local lid, hinge = ChestLid.Find(model)
	if lid then
		task.spawn(swingLid, model, lid, hinge, tier, color)
		local _, size = model:GetBoundingBox()
		pos = model:GetPivot().Position + Vector3.new(0, size.Y * 0.45, 0) -- แสงพุ่งออกจากปากหีบ
	elseif model then
		task.spawn(function()
			local base = model:GetPivot()
			local ok, scale0 = pcall(model.GetScale, model)
			scale0 = ok and scale0 or nil
			local t0 = os.clock()
			while model.Parent do
				local t = os.clock() - t0
				if t < 0.4 then
					local k = t / 0.4
					model:PivotTo(base * CFrame.Angles(0, 0, math.sin(t * 60) * 0.07 * k))
				elseif t < 0.95 then
					local k = (t - 0.4) / 0.55
					local hop = math.sin(k * math.pi)
					model:PivotTo(base * CFrame.new(0, hop * (1.2 + tier * 0.4), 0) * CFrame.Angles(0, hop * 0.4, 0))
					if scale0 then
						pcall(model.ScaleTo, model, scale0 * (1 + hop * 0.14))
					end
				else
					break
				end
				RunService.RenderStepped:Wait()
			end
			if model.Parent then
				if scale0 then
					pcall(model.ScaleTo, model, scale0)
				end
				model:PivotTo(base)
			end
		end)
	end
	-- จังหวะกล่องเด้ง = แสงระเบิดออก
	task.delay(0.45, function()
		local top = pos + Vector3.new(0, 2.5, 0)
		flashLight(top, color, 26 + tier * 10, 1.1)
		burst(top, color, 30 + tier * 20, 22 + tier * 6, 0.9)
		burst(top, Color3.fromRGB(255, 245, 210), 18 + tier * 8, 14, 0.5)
		ring(pos, 9 + tier * 4, color, 0.7, 0.5)
		vfx(VFX_NAMES.Shiny, top, { Scale = 2.2 + tier * 0.8, Duration = 0.3 })
		if tier >= 3 then
			vfx("LightBlast/SUPER ANIME LIGHT GOLDEN BLAST/FireMegaExplosion", pos, { Scale = 0.9, Duration = 0.25, Tint = color })
			CombatClient.Shake(0.25, 0.4)
		end
		-- ลำแสงพุ่งขึ้นฟ้า
		local h = 26 + tier * 14
		local beam = fxPart({
			Shape = Enum.PartType.Cylinder, Size = Vector3.new(h, 2.4 + tier * 0.6, 2.4 + tier * 0.6), Color = color, Transparency = 0.25,
			CFrame = CFrame.new(pos + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		})
		TweenService:Create(beam, TweenInfo.new(1.4, Enum.EasingStyle.Quad), { Size = Vector3.new(h, 0.2, 0.2), Transparency = 1 }):Play()
		Debris:AddItem(beam, 1.5)
		CombatClient.Sound("Chest", pos, 0.7, 0.95 + tier * 0.05)
	end)
end

-- กล่องเปิดได้ทุกคน (คนละรอบ): เซิร์ฟเวอร์ติด attribute "Opened_<UserId>" ให้คนที่เปิดแล้ว
--   เครื่องเราเท่านั้นที่ปิดปุ่ม / ฝาค้างเปิด / กล่องเสบียงจางหาย · คนอื่นยังเห็นกล่องปิดและเปิดเองได้
--   attribute หาย (เริ่มรอบใหม่) = คืนสภาพเดิมบนเครื่องเรา
do
	local CollectionService = game:GetService("CollectionService")
	local KEY = "Opened_" .. player.UserId
	local function setShown(model, shown, instant)
		local fade = CollectionService:HasTag(model, "SupplyCrate") or CollectionService:HasTag(model, "SkullAltar")
		local lid, hinge = ChestLid.Find(model)
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("ProximityPrompt") then
				d.Enabled = shown
			end
		end
		if shown then
			if lid then
				lid.CFrame = ChestLid.Closed(lid)
			end
			for _, d in ipairs(model:GetDescendants()) do
				if d:IsA("BasePart") and d:GetAttribute("LocalBaseT") ~= nil then
					d.Transparency = d:GetAttribute("LocalBaseT")
					d.CanCollide = d:GetAttribute("LocalBaseC")
					d:SetAttribute("LocalBaseT", nil)
					d:SetAttribute("LocalBaseC", nil)
				elseif d:IsA("Light") or d:IsA("ParticleEmitter") then
					d.Enabled = true
				end
			end
			return
		end
		if instant and lid then
			lid.CFrame = ChestLid.CFrameAt(ChestLid.Closed(lid), hinge, 1)
		end
		if not fade then
			return -- หีบในซาก: ฝาค้างเปิดไว้ ไม่หาย
		end
		task.delay(instant and 0 or (lid and 2.6 or 1.3), function()
			if not (model:GetAttribute(KEY) or model:GetAttribute("Taken")) then
				return
			end
			for _, d in ipairs(model:GetDescendants()) do
				if d:IsA("BasePart") then
					if d:GetAttribute("LocalBaseT") == nil then
						d:SetAttribute("LocalBaseT", d.Transparency)
						d:SetAttribute("LocalBaseC", d.CanCollide)
					end
					if instant then
						d.Transparency = 1
					else
						TweenService:Create(d, TweenInfo.new(0.8), { Transparency = 1 }):Play()
					end
					d.CanCollide = false
				elseif d:IsA("Light") or d:IsA("ParticleEmitter") then
					d.Enabled = false
				end
			end
		end)
	end
	local function watch(model)
		if not model:IsA("Model") then
			return
		end
		-- แท่นหินกะโหลก: มีคนเก็บไปแล้ว (Taken) = หายจากจอทุกคน ไม่ใช่แค่คนเก็บ
		local function gone()
			return model:GetAttribute(KEY) or model:GetAttribute("Taken")
		end
		if gone() then
			setShown(model, false, true)
		end
		model:GetAttributeChangedSignal(KEY):Connect(function()
			setShown(model, not gone(), false)
		end)
		model:GetAttributeChangedSignal("Taken"):Connect(function()
			setShown(model, not gone(), false)
		end)
	end
	for _, tag in ipairs({ "SupplyCrate", "Chest", "SkullAltar" }) do
		for _, m in ipairs(CollectionService:GetTagged(tag)) do
			watch(m)
		end
		CollectionService:GetInstanceAddedSignal(tag):Connect(watch)
	end
end
wrap("Refuel", function(d)
	vfx(VFX_NAMES.Fire, d.Position + Vector3.new(0, 2, 0), { Scale = 3.5, Duration = 0.4 })
end)

function CombatClient.HandleFx(kind, data, hud)
	if kind == "Pickup" then
		hud.Pickup(data.Item, data.Count)
		return
	elseif kind == "Loot" or kind == "Stored" then
		for id, n in pairs(data.Items or {}) do
			hud.Pickup(id, n, kind == "Stored")
		end
		return
	elseif kind == "Eat" or kind == "Heal" then
		local char = player.Character
		if char then
			burst(char:GetPivot().Position, kind == "Heal" and Color3.fromRGB(120, 255, 140) or Color3.fromRGB(255, 200, 120), 12, 8, 0.4)
		end
		return
	end
	local h = Handlers[kind]
	if h then
		local ok, err = pcall(h, data)
		if not ok then
			warn("[AS] fx", kind, err)
		end
	end
end

---------------------------------------------------------------- Init
function CombatClient.Init(state, hud)
	SwingAnim.Init(CombatClient.Shake)
	if player.Character then
		hookCharacter(player.Character)
		for _, c in ipairs(player.Character:GetChildren()) do
			if c:IsA("Tool") and not c:GetAttribute("Hooked") then
				hookTool(c)
			end
		end
	end
	player.CharacterAdded:Connect(hookCharacter)
	-- กดค้าง: ตีซ้ำทุกครั้งที่คูลดาวน์หมด (onActivate กันตีถี่เอง)
	RunService.Heartbeat:Connect(function()
		local t = heldTool
		if not t then
			return
		end
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if t.Parent ~= char or not hum or hum.Health <= 0 or player:GetAttribute("Downed") then
			heldTool = nil
			return
		end
		onActivate(t, true)
	end)
	-- มือถือใช้ปุ่ม "วิ่ง" ของ MobileControls (จัดวางรอบปุ่มกระโดด ไม่ซ้อนกัน) แทนปุ่มอัตโนมัติของ ContextActionService
	local touchOnly = UIKit.IsTouch
	ContextActionService:BindAction("ASSprint", sprintAction, not touchOnly, Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3)
	if not touchOnly then
		ContextActionService:SetTitle("ASSprint", "Sprint")
		ContextActionService:SetPosition("ASSprint", UDim2.new(1, -170, 1, -170))
	end

	RunService.RenderStepped:Connect(function(dt)
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 and not player:GetAttribute("Downed") then
			local perks = Classes.PerksFor(player:GetAttribute("Class") or "Survivor", player:GetAttribute("ClassLevel") or 1)
			local speedMult = (perks.SpeedMult or 1) * (state:GetAttribute("SpiritAir") and 1.1 or 1) * (player:GetAttribute("DevSpeed") or 1) * (player:GetAttribute("MountSpeed") or 1) * (player:GetAttribute("CineRun") or 1) * (player:GetAttribute("SkillSpeed") or 1) * (player:GetAttribute("WeatherSpeed") or 1) * (((player:GetAttribute("Potion_Swift") or 0) > Workspace:GetServerTimeNow()) and 1.2 or 1) -- WeatherSpeed: ฟ้าแจ่มใส/ลมแรง (WeatherClient)
			local staminaMult = (perks.StaminaMult or 1) / (player:GetAttribute("Aura_Air") and 0.85 or 1) -- ออร่าวิหารน้ำแข็ง
			staminaMult /= player:GetAttribute("WeatherStamina") or 1 -- คลื่นความร้อน (ไม่อยู่ใต้ร่ม) = สตามิน่าหมดไว
			local moving = hum.MoveDirection.Magnitude > 0.1
			-- กำลังพันแผล/ใช้ยา (MedUse จากเซิร์ฟเวอร์): เดินได้แต่ช้าลงเหลือ 45% และวิ่งไม่ได้
			local healing = player:GetAttribute("MedUse") ~= nil
			if healing then
				speedMult *= 0.45
			end
			speedMult *= player:GetAttribute("FearSlow") or 1 -- โดนจิ้งจอกจันทราหอนใส่ = ช้าลงชั่วคราว
			speedMult *= player:GetAttribute("Chill") or 1 -- โดนสกิลเยติ = ตัวเย็นเดินช้า
			if sprinting and moving and stamina > 0 and not healing then
				stamina = math.max(0, stamina - 5 / staminaMult * dt) -- วิ่งได้ ~20 วิ ต่อหลอด (เดิม 10/วิ = 10 วิ)
				hum.WalkSpeed = Config.SprintSpeed * speedMult
				if stamina <= 0 then
					sprinting = false
				end
			else
				stamina = math.min(100, stamina + 14 * dt)
				hum.WalkSpeed = Config.BaseWalkSpeed * speedMult
			end
		end
		hud.Stamina = stamina
		-- จอสั่น
		if shake > 0 then
			local s = shake * 0.35
			camera.CFrame = camera.CFrame * CFrame.Angles(math.rad((math.random() - 0.5) * s * 4), math.rad((math.random() - 0.5) * s * 4), 0)
		end
	end)
end

return CombatClient
