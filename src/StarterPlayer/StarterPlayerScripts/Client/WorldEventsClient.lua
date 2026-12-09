--[[
	WorldEventsClient — ฝั่งผู้เล่นของ EventService / SanctumService (Remotes "WorldEvent")
	  ☄ อุกกาบาต: ลูกไฟพุ่งจากฟ้าพร้อมหางไฟ -> ระเบิด/คลื่นกระแทก/ฝุ่น/แสงวาบ/จอสั่น (วาดในเครื่องผู้เล่นเอง ลื่นทุกจอ)
	  ป้ายประกาศ (Cinematics.Banner) · หมุดบนแผนที่ (MapUI.ExtraMarkers) · หมุดลอยบอกระยะในโลก
	  วิหารโบราณ: ป้ายคำใบ้ตอนเข้าใกล้ครั้งแรก + ค้นพบบนแผนที่ + นับถอยหลังปริศนา
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
local UIKit = require(script.Parent.UIKit)
local Cinematics = require(script.Parent.Cinematics)
local ItemIcon = require(script.Parent.ItemIcon)
local Audio = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Audio"))

local WorldEventsClient = {}
local player = Players.LocalPlayer
local C = UIKit.Colors
local ELEMENTS = { "Earth", "Water", "Air", "Fire" }
local THAI = UIKit.ElementThai
local EVENTS = {
	{ Kind = "Meteor", Icon = "☄", Color = Color3.fromRGB(255, 170, 80), Name = "Meteor" },
	{ Kind = "Migration", Icon = "🦌", Color = Color3.fromRGB(230, 200, 140), Name = "Animal Migration" },
	{ Kind = "Supply", Icon = "", Prop = "AirdropCrate", Color = Color3.fromRGB(255, 90, 70), Name = "Supply Chest" }, -- ไอคอน = โมเดลกล่องแอร์ดรอปจริง
	{ Kind = "Krathong", Icon = "🌸", Color = Color3.fromRGB(255, 160, 210), Name = "Loy Krathong" }, -- ประตูเทศกาลลอยกระทง (KrathongService)
	{ Kind = "Rainbow", Icon = "🌈", Color = Color3.fromRGB(255, 220, 120), Name = "Rainbow Chest" }, -- ปลายรุ้งหลังฝน (WeatherService)
	{ Kind = "Lighthouse", Icon = "🏰", Color = Color3.fromRGB(90, 235, 255), Name = "Sky Citadel" }, -- ปราสาทประภาคารลอยฟ้า + ประตูดันเจี้ยน (SkyLighthouseService)
}

local fxFolder
local function folder()
	if not (fxFolder and fxFolder.Parent) then
		fxFolder = Instance.new("Folder")
		fxFolder.Name = "WorldEventFX"
		fxFolder.Parent = Workspace
	end
	return fxFolder
end

local function part(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if props.Shape then
		p.Shape = props.Shape
	end
	for k, v in pairs(props) do
		if k ~= "Parent" and k ~= "Shape" then
			p[k] = v
		end
	end
	p.Parent = props.Parent or folder()
	return p
end

local function sound3d(at, id, volume, speed, maxDist)
	local holder = part({ Size = Vector3.new(1, 1, 1), Transparency = 1, Position = at })
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume or 1
	s.PlaybackSpeed = speed or 1
	s.RollOffMinDistance = 40
	s.RollOffMaxDistance = maxDist or 1500
	s.Parent = holder
	s:Play()
	task.delay(8, function()
		holder:Destroy()
	end)
end

local function myPos()
	local c = player.Character
	return c and c:GetPivot().Position
end

---------------------------------------------------------------- ☄ อุกกาบาต
local function impact(pos, col, combat)
	local ball = part({ Shape = Enum.PartType.Ball, Size = Vector3.new(4, 4, 4), Position = pos + Vector3.new(0, 3, 0), Color = col, Material = Enum.Material.SmoothPlastic })
	TweenService:Create(ball, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(70, 70, 70), Transparency = 1 }):Play()
	local core = part({ Shape = Enum.PartType.Ball, Size = Vector3.new(24, 24, 24), Position = pos + Vector3.new(0, 3, 0), Color = Color3.new(1, 1, 1), Material = Enum.Material.SmoothPlastic })
	TweenService:Create(core, TweenInfo.new(0.5), { Size = Vector3.new(2, 2, 2), Transparency = 1 }):Play()
	local ring = part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.6, 8, 8), CFrame = CFrame.new(pos + Vector3.new(0, 1, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color = col, Material = Enum.Material.SmoothPlastic, Transparency = 0.15 })
	TweenService:Create(ring, TweenInfo.new(1.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.3, 170, 170), Transparency = 1 }):Play()
	local l = Instance.new("PointLight")
	l.Color = col
	l.Range = 90
	l.Brightness = 12
	l.Parent = core
	TweenService:Create(l, TweenInfo.new(0.5), { Brightness = 0 }):Play()
	-- ฝุ่น + ประกายไฟ
	local emitterHost = part({ Size = Vector3.new(6, 1, 6), Transparency = 1, Position = pos + Vector3.new(0, 2, 0) })
	local dust = Instance.new("ParticleEmitter")
	dust.Texture = "rbxasset://textures/particles/smoke_main.dds"
	dust.Lifetime = NumberRange.new(2.5, 4)
	dust.Speed = NumberRange.new(25, 55)
	dust.SpreadAngle = Vector2.new(85, 85)
	dust.Drag = 2.5
	dust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 8), NumberSequenceKeypoint.new(1, 26) })
	dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	dust.Color = ColorSequence.new(Color3.fromRGB(110, 96, 86))
	dust.Enabled = false
	dust.Parent = emitterHost
	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Lifetime = NumberRange.new(1, 2)
	sparks.Speed = NumberRange.new(40, 90)
	sparks.SpreadAngle = Vector2.new(70, 70)
	sparks.Acceleration = Vector3.new(0, -60, 0)
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 0) })
	sparks.Color = ColorSequence.new(col, Color3.new(1, 1, 1))
	sparks.Enabled = false
	sparks.Parent = emitterHost
	dust:Emit(45)
	sparks:Emit(80)
	-- เศษหินกระเด็น
	for _ = 1, 10 do
		local s = math.random(10, 26) / 10
		local rock = part({ Size = Vector3.new(s, s, s), Position = pos + Vector3.new(math.random(-3, 3), 4, math.random(-3, 3)), Color = Color3.fromRGB(50, 44, 42), Material = Enum.Material.Slate })
		rock.Anchored = false
		rock.AssemblyLinearVelocity = Vector3.new(math.random(-60, 60), math.random(50, 95), math.random(-60, 60))
		rock.AssemblyAngularVelocity = Vector3.new(math.random(-8, 8), math.random(-8, 8), math.random(-8, 8))
		task.delay(2.5, function()
			TweenService:Create(rock, TweenInfo.new(0.6), { Transparency = 1 }):Play()
		end)
		task.delay(3.2, function()
			rock:Destroy()
		end)
	end
	sound3d(pos, "rbxasset://sounds/impact_explosion_03.mp3", 3, 0.7, 2200)
	task.delay(5, function()
		ball:Destroy()
		core:Destroy()
		ring:Destroy()
		emitterHost:Destroy()
	end)
	local me = myPos()
	if me and combat and combat.Shake then
		local power = math.clamp(1 - (me - pos).Magnitude / 700, 0, 1)
		if power > 0.05 then
			combat.Shake(power * 1.3, 0.4 + power)
		end
	end
end

local function meteor(d, combat)
	local col = C.Element[d.Element] or Color3.fromRGB(255, 140, 60)
	local ground = d.Position
	local fall = d.Fall or 12
	local remaining = (d.ImpactAt or 0) - Workspace:GetServerTimeNow()
	if remaining < -2 then
		return
	end
	if remaining < 0.4 then
		impact(ground, col, combat)
		return
	end
	local yaw = d.Yaw or 0
	local start = ground + Vector3.new(math.cos(yaw) * 950, 1150, math.sin(yaw) * 950)
	local dir = (ground - start).Unit
	local rock = part({ Shape = Enum.PartType.Ball, Size = Vector3.new(14, 14, 14), Position = start, Color = col, Material = Enum.Material.SmoothPlastic })
	local shell = part({ Shape = Enum.PartType.Ball, Size = Vector3.new(11, 11, 11), Position = start, Color = Color3.fromRGB(40, 30, 28), Material = Enum.Material.Slate })
	local halo = part({ Shape = Enum.PartType.Ball, Size = Vector3.new(30, 30, 30), Position = start, Color = col, Material = Enum.Material.SmoothPlastic, Transparency = 0.75 })
	local up = math.abs(dir.Y) < 0.99 and Vector3.yAxis or Vector3.xAxis
	local side = dir:Cross(up).Unit
	local a0 = Instance.new("Attachment")
	a0.Position = side * 7
	a0.Parent = rock
	local a1 = Instance.new("Attachment")
	a1.Position = -side * 7
	a1.Parent = rock
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 1.4
	trail.LightEmission = 1
	trail.FaceCamera = true
	trail.Color = ColorSequence.new(Color3.new(1, 1, 1), col)
	trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	trail.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.1) })
	trail.Parent = rock
	local fire = Instance.new("Fire")
	fire.Size = 25
	fire.Heat = 25
	fire.Color = col
	fire.SecondaryColor = Color3.fromRGB(255, 220, 160)
	fire.Parent = rock
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Rate = 45
	smoke.Lifetime = NumberRange.new(2, 3.5)
	smoke.Speed = NumberRange.new(2, 5)
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 9), NumberSequenceKeypoint.new(1, 30) })
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	smoke.Color = ColorSequence.new(Color3.fromRGB(90, 76, 70))
	smoke.Parent = rock
	local l = Instance.new("PointLight")
	l.Color = col
	l.Range = 70
	l.Brightness = 5
	l.Parent = rock
	local whoosh = Instance.new("Sound")
	whoosh.SoundId = "rbxasset://sounds/action_falling.ogg"
	whoosh.Volume = 2
	whoosh.PlaybackSpeed = 0.5
	whoosh.Looped = true
	whoosh.RollOffMinDistance = 60
	whoosh.RollOffMaxDistance = 1600
	whoosh.Parent = rock
	whoosh:Play()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local left = (d.ImpactAt or 0) - Workspace:GetServerTimeNow()
		local t = math.clamp(1 - left / fall, 0, 1)
		local p = start:Lerp(ground + Vector3.new(0, 4, 0), t ^ 1.35)
		local cf = CFrame.lookAt(p, p + dir) * CFrame.Angles(0, 0, t * 20)
		rock.CFrame = cf
		shell.CFrame = cf * CFrame.new(0, 0, -2)
		halo.CFrame = cf
		if t >= 1 then
			conn:Disconnect()
			rock:Destroy()
			shell:Destroy()
			halo:Destroy()
			impact(ground, col, combat)
		end
	end)
	task.delay(fall + 4, function()
		if conn.Connected then
			conn:Disconnect()
		end
		for _, x in ipairs({ rock, shell, halo }) do
			if x.Parent then
				x:Destroy()
			end
		end
	end)
end

---------------------------------------------------------------- หมุดลอยในโลก (ไอคอน + ระยะ)
local pins = {}
local hudRef
local function updatePins(state)
	local me = myPos()
	local inRun = player:GetAttribute("InRun")
	for _, ev in ipairs(EVENTS) do
		local pos = state:GetAttribute("Event_" .. ev.Kind)
		local pin = pins[ev.Kind]
		if pos and inRun and me then
			if not pin then
				local holder = part({ Size = Vector3.new(1, 1, 1), Transparency = 1, Position = pos })
				local bb = Instance.new("BillboardGui")
				bb.Size = UDim2.fromOffset(120, 54)
				bb.AlwaysOnTop = true
				bb.LightInfluence = 0
				bb.StudsOffsetWorldSpace = Vector3.new(0, 14, 0)
				bb.Parent = holder
				local t = Instance.new("TextLabel")
				t.Size = UDim2.fromScale(1, 1)
				t.BackgroundTransparency = 1
				t.Font = Enum.Font.BuilderSansBold
				t.TextSize = 20
				t.TextStrokeTransparency = 0.3
				t.TextColor3 = ev.Color
				t.Parent = bb
				if ev.Prop then
					bb.Size = UDim2.fromOffset(130, 94)
					t.Size = UDim2.new(1, 0, 0, 54)
					t.Position = UDim2.fromOffset(0, 40)
					ItemIcon.Prop(bb, ev.Prop, { Size = UDim2.fromOffset(40, 40), Position = UDim2.new(0.5, -20, 0, 0) })
				end
				pin = { Holder = holder, Label = t }
				pins[ev.Kind] = pin
			end
			if ev.Kind == "Meteor" then
				pin.Label.TextColor3 = C.Element[state:GetAttribute("Event_MeteorElement")] or ev.Color
			end
			pin.Holder.Position = pos
			local dist = (me - pos).Magnitude
			pin.Label.Text = string.format("%s%s\n%d m", ev.Icon ~= "" and ev.Icon .. " " or "", ev.Name, math.floor(dist / 3.5))
			pin.Holder.Parent = dist > 45 and folder() or nil
			-- เข็มทิศบนจอ: ไอคอนอีเวนต์ + ระยะ (หมดอายุเองถ้าอีเวนต์จบ)
			if hudRef and hudRef.ExtraPOI and ev.Icon ~= "" then
				hudRef.ExtraPOI["ev_" .. ev.Kind] = { Position = pos, Icon = ev.Icon, Color = ev.Color, Expire = os.clock() + 2 }
			end
		elseif pin then
			pin.Holder:Destroy()
			pins[ev.Kind] = nil
			if hudRef and hudRef.ExtraPOI then
				hudRef.ExtraPOI["ev_" .. ev.Kind] = nil
			end
		end
	end
end

-- สัตว์เลี้ยง (ลูกสัตว์ธาตุที่ช่วยแล้ว): หมุดลอยบอกชื่อ + ระยะในโลก + เข็มทิศ (ตำแหน่งจาก State "PetPos_<ธาตุ>" — SpiritService)
local Animals = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Animals"))
local petPins = {}
local function petName(el)
	local info = Animals.Data[Animals.Spirits[el]]
	return info and info.Thai or "Pet"
end
local function updatePetPins(state)
	local me = myPos()
	local inRun = player:GetAttribute("InRun")
	for _, el in ipairs(ELEMENTS) do
		local pos = state:GetAttribute("PetPos_" .. el)
		local pin = petPins[el]
		local col = C.Element[el] or Color3.fromRGB(255, 230, 150)
		if pos and inRun and me then
			if not pin then
				local holder = part({ Size = Vector3.new(1, 1, 1), Transparency = 1, Position = pos })
				local bb = Instance.new("BillboardGui")
				bb.Size = UDim2.fromOffset(130, 50)
				bb.AlwaysOnTop = true
				bb.LightInfluence = 0
				bb.MaxDistance = 2500
				bb.StudsOffsetWorldSpace = Vector3.new(0, 9, 0)
				bb.Parent = holder
				local t = Instance.new("TextLabel")
				t.Size = UDim2.fromScale(1, 1)
				t.BackgroundTransparency = 1
				t.Font = Enum.Font.BuilderSansBold
				t.TextSize = 18
				t.TextStrokeTransparency = 0.3
				t.TextColor3 = col
				t.Parent = bb
				local name = Instance.new("TextLabel") -- ชื่อแยกบรรทัด (Localizer แปลชื่อ)
				name.Name = "PetName"
				name.Size = UDim2.new(1, 0, 0.5, 0)
				name.BackgroundTransparency = 1
				name.Font = Enum.Font.BuilderSansBold
				name.TextSize = 18
				name.TextStrokeTransparency = 0.3
				name.TextColor3 = col
				name.Text = petName(el)
				name.Parent = bb
				t.Size = UDim2.new(1, 0, 0.5, 0)
				t.Position = UDim2.fromScale(0, 0.5)
				pin = { Holder = holder, Label = t }
				petPins[el] = pin
			end
			pin.Holder.Position = pos
			local dist = (me - pos).Magnitude
			pin.Label.Text = string.format("🐾 %d m", math.floor(dist / 3.5))
			pin.Holder.Parent = dist > 40 and folder() or nil -- ใกล้แล้วเห็นตัวจริง ไม่ต้องมีหมุด
			if hudRef and hudRef.ExtraPOI then
				hudRef.ExtraPOI["pet_" .. el] = { Position = pos, Icon = "🐾", Color = col, Expire = os.clock() + 2 }
			end
		elseif pin then
			pin.Holder:Destroy()
			petPins[el] = nil
			if hudRef and hudRef.ExtraPOI then
				hudRef.ExtraPOI["pet_" .. el] = nil
			end
		end
	end
end

---------------------------------------------------------------- เริ่ม
function WorldEventsClient.Init(state, hud, mapUI, combat)
	hudRef = hud
	-- ประภาคารลอยฟ้า: ลำแสงโคมหมุนกวาด (หมุนในเครื่องผู้เล่น) · จุดโคมตามเวลา LitAt (ฉากเปิดจุดตรงจังหวะ)
	local lampAngle = 0
	RunService.RenderStepped:Connect(function(dt)
		lampAngle = (lampAngle + dt * 0.45) % (math.pi * 2)
		for _, pv in ipairs(CollectionService:GetTagged("LighthouseLamp")) do
			local island = pv.Parent
			local lit = island and (island:GetAttribute("LitAt") or 0) <= Workspace:GetServerTimeNow()
			for _, b in ipairs(pv:GetChildren()) do
				if b:IsA("Beam") then
					b.Enabled = lit
				end
			end
			local core = island and island:FindFirstChild("LampCrystal")
			if core then
				core.LocalTransparencyModifier = lit and 0 or 1
				for _, c in ipairs(core:GetChildren()) do
					if c:IsA("PointLight") or c:IsA("ParticleEmitter") then
						c.Enabled = lit
					end
				end
			end
			pv.CFrame = CFrame.new(pv.Position) * CFrame.Angles(0, lampAngle, 0)
		end
		-- คริสตัลยักษ์ลอยหมุน + ขึ้นลงช้าๆ เหนือวิหารยอดเกาะ
		for _, m in ipairs(CollectionService:GetTagged("SkyCrystal")) do
			local b = m:GetAttribute("Base")
			if typeof(b) == "Vector3" and m:IsA("Model") then
				m:PivotTo(CFrame.new(b + Vector3.new(0, math.sin(os.clock() * 0.8) * 3, 0)) * CFrame.Angles(0, lampAngle * 0.8, 0))
			end
		end
	end)
	local gui = UIKit.Screen("WorldEvents", 22)
	local timerFrame = UIKit.Frame(gui, { Size = UDim2.fromOffset(420, 44), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.13, 0), BackgroundTransparency = 1 })
	UIKit.AutoScale(timerFrame)
	local timer = UIKit.Text(timerFrame, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, Font = UIKit.Fonts.Bold, TextSize = 28, TextStrokeTransparency = 0.3, Text = "", Visible = false })

	Remotes.Get("WorldEvent").OnClientEvent:Connect(function(kind, d)
		d = d or {}
		local ok, err = pcall(function()
			if kind == "Meteor" then
				local col = C.Element[d.Element] or C.Fire
				Cinematics.Banner("METEOR STRIKE", string.format("A %s element meteor fell · Go mine its crystal core", THAI[d.Element] or ""), col, 3.5, { Size = 58, Y = 0.2 })
				meteor(d, combat)
			elseif kind == "MeteorClaimed" then
				local col = C.Element[d.Element] or C.Gold
				local b = part({ Shape = Enum.PartType.Ball, Size = Vector3.new(4, 4, 4), Position = d.Position, Color = col, Material = Enum.Material.SmoothPlastic })
				TweenService:Create(b, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(26, 26, 26), Transparency = 1 }):Play()
				task.delay(1, function()
					b:Destroy()
				end)
				sound3d(d.Position, "rbxasset://sounds/volume_slider.ogg", 1.5, 1.4, 300)
			elseif kind == "Migration" then
				Cinematics.Banner("THE GREAT MIGRATION", "An animal herd is passing near camp", Color3.fromRGB(230, 200, 140), 3.5, { Size = 54, Y = 0.2 })
			elseif kind == "Supply" then
				Cinematics.Banner("SUPPLY DROP", "Look for the red smoke", Color3.fromRGB(255, 110, 80), 3.5, { Size = 58, Y = 0.2 })
				-- เสียงเครื่องบินบินผ่าน (ได้ยินทั้งแมพ): ค่อยดังขึ้น -> ค้าง -> ค่อยเบาลงก่อนกล่องถึงพื้น
				local a = Audio.Sfx.SupplyPlane
				if a and a.Id ~= "" then
					local s = Instance.new("Sound")
					s.Name = "SupplyPlane"
					s.SoundId = a.Id
					s.Looped = true
					s.Volume = 0
					s.PlaybackSpeed = a.Pitch or 1
					s.Parent = game:GetService("SoundService")
					s:Play()
					TweenService:Create(s, TweenInfo.new(2.5), { Volume = a.Volume }):Play()
					task.delay(7, function()
						TweenService:Create(s, TweenInfo.new(5), { Volume = 0 }):Play()
						task.delay(5.2, function()
							s:Destroy()
						end)
					end)
				end
			elseif kind == "SanctumOpened" then
				local col = C.Element[d.Element] or C.Gold
				Cinematics.Banner("SEAL BROKEN", string.format("The %s Sanctum is open", THAI[d.Element] or ""), col, 4, { Size = 64 })
				local me = myPos()
				if me and d.Position and (me - d.Position).Magnitude < 250 and combat and combat.Shake then
					combat.Shake(0.6, 2.5)
				end
			end
		end)
		if not ok then
			warn("[AS] world event", kind, err)
		end
	end)

	-- หมุดบนแผนที่
	if mapUI then
		mapUI.ExtraMarkers = mapUI.ExtraMarkers or {}
		table.insert(mapUI.ExtraMarkers, function(marker, place, discovered, seen)
			for _, ev in ipairs(EVENTS) do
				local pos = state:GetAttribute("Event_" .. ev.Kind)
				local m = marker("ev_" .. ev.Kind, ev.Icon, ev.Color, 22)
				if ev.Prop and not m:FindFirstChild("Pic") then
					ItemIcon.Prop(m, ev.Prop, { Name = "Pic", Size = UDim2.fromScale(1.4, 1.4), Position = UDim2.fromScale(-0.2, -0.2), ZIndex = m.ZIndex })
				end
				m.Visible = pos ~= nil
				if pos then
					if ev.Kind == "Meteor" then
						m.TextColor3 = C.Element[state:GetAttribute("Event_MeteorElement")] or ev.Color
					end
					place(m, pos)
				end
			end
			-- สัตว์เลี้ยง: เห็นบนแผนที่เสมอ (ไม่ติดหมอก) สีตามธาตุ
			for _, el in ipairs(ELEMENTS) do
				local pos = state:GetAttribute("PetPos_" .. el)
				local m = marker("pet_" .. el, "🐾", C.Element[el], 20)
				m.Visible = pos ~= nil
				if pos then
					m.ZIndex = 7
					place(m, pos)
				end
			end
			for _, el in ipairs(ELEMENTS) do
				local pos = state:GetAttribute("Sanctum_" .. el)
				local key = "Sanctum_" .. el
				local m = marker(key, "🏛", C.Element[el], 20)
				m.Visible = pos ~= nil and (discovered[key] or (seen ~= nil and seen(pos, key)))
				if m.Visible then
					m.Text = state:GetAttribute("Sanctum" .. el .. "Solved") and "✓" or "🏛"
					place(m, pos)
				end
			end
		end)
	end

	-- ค้นพบวิหาร / ป้ายคำใบ้ / นับถอยหลัง / หมุดลอย
	local hinted = {}
	state:GetAttributeChangedSignal("Phase"):Connect(function()
		if state:GetAttribute("Phase") == "Lobby" then
			table.clear(hinted)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			local ok, err = pcall(function()
				updatePins(state)
				updatePetPins(state)
				local me = myPos()
				local showTimer = false
				if me and player:GetAttribute("InRun") then
					for _, el in ipairs(ELEMENTS) do
						local pos = state:GetAttribute("Sanctum_" .. el)
						if pos then
							local dist = ((me - pos) * Vector3.new(1, 0, 1)).Magnitude
							local key = "Sanctum_" .. el
							local discovered = hud and hud.Discovered
							if discovered and not discovered[key] and dist < 320 then
								discovered[key] = true
								if hud.Notify then
									hud.Notify("🗺 Discovered: Ancient Sanctum of " .. (THAI[el] or ""), "Reward")
								end
							end
							if dist < 140 and not hinted[el] then
								hinted[el] = true
								local solved = state:GetAttribute("Sanctum" .. el .. "Solved")
								Cinematics.Banner("ANCIENT SANCTUM", solved and (THAI[el] .. " Sanctum · Unsealed")
									or (THAI[el] .. " Sanctum · Awaken the rune pillars in the order of the lights"), C.Element[el], 4.5, { Size = 60, Y = 0.2 })
							end
							local deadline = state:GetAttribute("Sanctum" .. el .. "Deadline")
							if deadline and dist < 160 then
								local left = math.max(0, deadline - Workspace:GetServerTimeNow())
								timer.Text = string.format("⏳ Awaken all the rune pillars: %d seconds", math.ceil(left))
								timer.TextColor3 = left < 8 and Color3.fromRGB(255, 90, 80) or (C.Element[el] or C.Gold)
								showTimer = true
							end
						end
					end
				end
				timer.Visible = showTimer
			end)
			if not ok then
				warn("[AS] world events loop", err)
			end
		end
	end)
end

return WorldEventsClient
