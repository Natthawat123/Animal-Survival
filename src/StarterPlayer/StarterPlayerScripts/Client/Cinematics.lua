--[[
	Cinematics — ฉาก/ตัวอักษรใหญ่แบบภาพยนตร์
	  หน้าโหลด, NIGHT X, BLOOD MOON, เปิดตัวบอส (กล้องหมุน), BEAST VANQUISHED, YOU PERISHED, ฉากจบ
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local SoundService = game:GetService("SoundService")
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local UIKit = require(script.Parent.UIKit)

local Cinematics = {}
local player = Players.LocalPlayer
local C = UIKit.Colors
local gui

local TIPS = {
	"The campfire is life — when it goes out, the Moonfang enters the camp",
	"Upgrade the campfire to clear the fog and expand the safe zone",
	"Hold a torch and the Moonfang won't dare come near",
	"Water beats Fire · Fire beats Frost · Frost beats Earth · Earth beats Water",
	"4 Spirit Pups are trapped in the shrines. Rescue them all for the true ending",
	"Every 5 nights a Blood Moon rises and every element's pack attacks at once",
	"Teammate down? Use a bandage within 30 seconds — if nobody is left standing, the whole team loses",
	"No respawning in a run after you die — watch each other's backs",
	"Survive 109 nights = conquered! But you can keep playing endlessly to climb the leaderboard",
	"The Ballista fires on its own. Place them around the campfire",
	"Updrafts in the Frost zone lift you up to the floating islands",
	"Boss lairs are at the heart of each element zone — get ready before you go in",
}

local function bigText(parent)
	return UIKit.Text(parent, {
		Size = UDim2.new(1, 0, 0, 90), TextXAlignment = Enum.TextXAlignment.Center, Font = UIKit.Fonts.Title,
		TextSize = 72, TextStrokeTransparency = 0.4, TextStrokeColor3 = Color3.new(0, 0, 0), TextTransparency = 1,
	})
end

local function fadeTexts(frame, to, time)
	for _, d in ipairs(frame:GetDescendants()) do
		if d:IsA("TextLabel") then
			TweenService:Create(d, TweenInfo.new(time), { TextTransparency = to, TextStrokeTransparency = math.max(to, 0.4) }):Play()
		elseif d:IsA("Frame") and d:GetAttribute("Line") then
			TweenService:Create(d, TweenInfo.new(time), { BackgroundTransparency = to }):Play()
		end
	end
end

-- ข้อความใหญ่กลางจอ (หายเอง)
-- ป้ายใหญ่ขึ้นทีละอัน (เข้าคิว ไม่ซ้อนกัน) · คิวยาวเกิน 6 วิ = ทิ้งอันใหม่ · ระหว่างมีป้าย ซ่อนแถบข้อความ (BannerUp)
local bannerFree = 0
local bannerCount = 0
function Cinematics.Banner(title, subtitle, color, hold, opts)
	local now = os.clock()
	if bannerFree - now > 6 then
		return nil
	end
	local delay = math.max(0, bannerFree - now)
	bannerFree = now + delay + (hold or 3) + 1.3
	if delay > 0 then
		task.delay(delay, Cinematics.ShowBanner, title, subtitle, color, hold, opts)
		return nil
	end
	return Cinematics.ShowBanner(title, subtitle, color, hold, opts)
end

function Cinematics.ShowBanner(title, subtitle, color, hold, opts)
	opts = opts or {}
	title, subtitle = UIKit.StripIcons(title), UIKit.StripIcons(subtitle)
	bannerCount += 1
	Players.LocalPlayer:SetAttribute("BannerUp", true)
	local f = UIKit.Frame(gui, { Size = UDim2.new(1, 0, 0, 170), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, opts.Y or 0.28, 0), BackgroundTransparency = 1 })
	UIKit.AutoScale(f) -- มือถือ: ตัวหนังสือใหญ่กลางจอย่อตามจอ
	local t = bigText(f)
	t.Text = title
	t.TextColor3 = color or C.Gold
	t.TextSize = opts.Size or 72
	local s = UIKit.Text(f, {
		Size = UDim2.new(1, 0, 0, 36), Position = UDim2.fromOffset(0, 100), TextXAlignment = Enum.TextXAlignment.Center, Font = UIKit.Fonts.Bold,
		TextSize = 24, Text = subtitle or "", TextColor3 = C.Text, TextTransparency = 1, TextStrokeTransparency = 1,
	})
	local _ = s
	fadeTexts(f, 0, 0.8)
	task.delay(hold or 3, function()
		fadeTexts(f, 1, 1.2)
		task.wait(1.3)
		f:Destroy()
		bannerCount -= 1
		if bannerCount <= 0 then
			Players.LocalPlayer:SetAttribute("BannerUp", nil)
		end
	end)
	return f
end

-- แถบดำบน-ล่าง
local bars
local function letterbox(on)
	if not bars then
		bars = {
			UIKit.Frame(gui, { Size = UDim2.new(1, 0, 0, 0), Position = UDim2.fromScale(0, 0), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0, ZIndex = 50 }),
			UIKit.Frame(gui, { Size = UDim2.new(1, 0, 0, 0), Position = UDim2.fromScale(0, 1), AnchorPoint = Vector2.new(0, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0, ZIndex = 50 }),
		}
	end
	for _, b in ipairs(bars) do
		UIKit.Tween(b, 0.6, { Size = UDim2.new(1, 0, on and 0.12 or 0, 0) })
	end
end

---------------------------------------------------------------- หน้าโหลด (เข้าเกม + เดินทางลงแมพ)
-- ฉากหลัง 3 มิติ: แคมป์กลางป่ายามค่ำ (โมเดลจริงในเกม) กล้องค่อยๆ หมุนรอบกองไฟ + มังกรเฝ้าอยู่หลังแนวป่า
local function asset(folder, name)
	local a = ReplicatedStorage:FindFirstChild("Assets")
	local f = a and a:FindFirstChild(folder)
	local src = f and f:FindFirstChild(name)
	if not src then
		return nil
	end
	local m = src:Clone()
	if m:IsA("BasePart") then
		local wrap = Instance.new("Model")
		m.Parent = wrap
		wrap.PrimaryPart = m
		m = wrap
	end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
		elseif d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("Humanoid") then
			d:Destroy()
		end
	end
	return m
end

local function placeModel(world, m, height, cf)
	if not m then
		return nil
	end
	m.Parent = world
	local _, size = m:GetBoundingBox()
	if height and size.Y > 0.05 then
		pcall(function()
			m:ScaleTo(m:GetScale() * height / size.Y)
		end)
	end
	local bcf, bsize = m:GetBoundingBox()
	local pivot = m:GetPivot()
	local foot = pivot.Position.Y - (bcf.Position.Y - bsize.Y / 2)
	local off = pivot.Position - bcf.Position
	m:PivotTo(cf * CFrame.new(off.X, foot, off.Z) * (pivot - pivot.Position))
	return m
end

local function campScene(parent)
	local vpf = Instance.new("ViewportFrame")
	-- ใหญ่กว่าจอนิดหน่อย: เลื่อนกรอบภาพช้าๆ แทนการขยับกล้อง (ฉาก 3 มิติวาดครั้งเดียว ไม่ต้องวาดใหม่ทุกเฟรม = ไม่แลค)
	vpf.AnchorPoint = Vector2.new(0.5, 0.5)
	vpf.Position = UDim2.fromScale(0.5, 0.5)
	vpf.Size = UDim2.fromScale(1.12, 1.12)
	vpf.BackgroundTransparency = 1
	vpf.ZIndex = 100
	vpf.Ambient = Color3.fromRGB(70, 74, 120)
	vpf.LightColor = Color3.fromRGB(255, 150, 80)
	vpf.LightDirection = Vector3.new(0.2, -0.35, -1)
	vpf.Parent = parent
	local world = Instance.new("WorldModel")
	world.Parent = vpf
	local rng = Random.new(7)
	-- พื้นดิน
	local ground = Instance.new("Part")
	ground.Anchored = true
	ground.Shape = Enum.PartType.Cylinder
	ground.Size = Vector3.new(1, 220, 220)
	ground.CFrame = CFrame.new(0, -0.5, 0) * CFrame.Angles(0, 0, math.pi / 2)
	ground.Color = Color3.fromRGB(46, 58, 40)
	ground.Material = Enum.Material.Grass
	ground.Parent = world
	-- กองไฟ + ม้านั่ง + เต็นท์
	placeModel(world, asset("Props", "CampfireLogs"), 3, CFrame.new())
	local ember = Instance.new("Part")
	ember.Anchored = true
	ember.Shape = Enum.PartType.Ball
	ember.Size = Vector3.new(2.6, 2.6, 2.6)
	ember.CFrame = CFrame.new(0, 1.6, 0)
	ember.Material = Enum.Material.Neon
	ember.Color = Color3.fromRGB(255, 150, 50)
	ember.Transparency = 0.15
	ember.Parent = world
	for i = 0, 2 do
		local a = i / 3 * math.pi * 2 + 0.4
		placeModel(world, asset("Props", "LogBench"), 1.6, CFrame.new(math.cos(a) * 7, 0, math.sin(a) * 7) * CFrame.Angles(0, -a + math.pi / 2, 0))
	end
	placeModel(world, asset("Props", "SleepingBagStore"), 2, CFrame.new(-11, 0, 6) * CFrame.Angles(0, 1.2, 0))
	placeModel(world, asset("Props", "LogPileStore"), 2.4, CFrame.new(9, 0, -8) * CFrame.Angles(0, 0.6, 0))
	-- ผู้รอดชีวิตรอบกองไฟ (หันหน้าเข้ากองไฟ)
	for i, cls in ipairs({ "Survivor", "Hunter", "Medic", "Lumberjack" }) do
		local a = i / 4 * math.pi * 2 + 1.1
		local okC, ClassAvatars = pcall(require, script.Parent.ClassAvatars)
		if okC then
			local okB, m = pcall(ClassAvatars.Build, cls)
			if okB and m then
				m.Parent = world
				local pos = Vector3.new(math.cos(a) * 4.6, 0, math.sin(a) * 4.6)
				m:PivotTo(CFrame.lookAt(pos, Vector3.new(0, 0, 0)))
			end
		end
	end
	-- แนวป่ารอบแคมป์ 2 ชั้น
	local trees = { "Fir1", "SnowPine", "OakPack", "Fir1", "DeadTree" }
	for ring = 1, 2 do
		local count = ring == 1 and 10 or 14
		for i = 1, count do
			local a = i / count * math.pi * 2 + rng:NextNumber(-0.1, 0.1)
			local r = (ring == 1 and 24 or 40) + rng:NextNumber(-3, 3)
			placeModel(world, asset("Props", trees[rng:NextInteger(1, #trees)]), rng:NextNumber(14, 22) * (ring == 1 and 1 or 1.25),
				CFrame.new(math.cos(a) * r, 0, math.sin(a) * r) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0))
		end
	end
	for i = 1, 6 do
		local a = rng:NextNumber(0, 6.28)
		local r = rng:NextNumber(10, 20)
		placeModel(world, asset("Props", i % 2 == 0 and "RockLP" or "BushLP"), rng:NextNumber(1.2, 2.6), CFrame.new(math.cos(a) * r, 0, math.sin(a) * r))
	end
	local cam = Instance.new("Camera")
	cam.FieldOfView = 52
	cam.Parent = vpf
	vpf.CurrentCamera = cam
	-- กล้องนิ่ง (วาดฉากครั้งเดียว) · ความเคลื่อนไหวมาจาก: กรอบภาพเลื่อนช้าๆ + ประกายไฟ 2 มิติ
	cam.CFrame = CFrame.lookAt(Vector3.new(math.cos(0.3) * 21, 6.5, math.sin(0.3) * 21), Vector3.new(0, 4.5, 0))
	vpf.LightColor = Color3.fromRGB(255, 150, 70)
	local pan = TweenService:Create(vpf, TweenInfo.new(14, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Position = UDim2.fromScale(0.535, 0.48) })
	pan:Play()
	vpf.Destroying:Connect(function()
		pan:Cancel()
	end)
	return vpf
end

-- โครงหน้าโหลด: ฉากแคมป์ 3 มิติ + หมอก/แสงไฟ + โลโก้สี่ธาตุ + ชื่อเกมเงาวิ่ง + แถบความคืบหน้าสี่ธาตุ + ขั้นตอน + เคล็ดลับ
-- คืน { Root, Set(p, text), Close() }
local function sceneLoadingScreen(title, subtitle)
	local f = UIKit.Frame(gui, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(6, 6, 14), BackgroundTransparency = 0, ZIndex = 100 })
	UIKit.Gradient(f, Color3.fromRGB(30, 26, 70), Color3.fromRGB(6, 6, 14), 90)
	pcall(campScene, f)
	-- หมอกบน/ล่าง + ขอบมืด
	local fogTop = UIKit.Frame(f, { Size = UDim2.fromScale(1, 0.55), BackgroundColor3 = Color3.fromRGB(10, 10, 30), BackgroundTransparency = 0, ZIndex = 101 })
	local ft = Instance.new("UIGradient")
	ft.Rotation = 90
	ft.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.55, 0.7), NumberSequenceKeypoint.new(1, 1) })
	ft.Parent = fogTop
	local fogBottom = UIKit.Frame(f, { Size = UDim2.fromScale(1, 0.45), Position = UDim2.fromScale(0, 0.55), BackgroundColor3 = Color3.fromRGB(8, 6, 10), BackgroundTransparency = 0, ZIndex = 101 })
	local fb = Instance.new("UIGradient")
	fb.Rotation = 90
	fb.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.6, 0.35), NumberSequenceKeypoint.new(1, 0) })
	fb.Parent = fogBottom
	-- แสงไฟกองไฟวูบวาบกลางจอ
	local glow = UIKit.Frame(f, { Size = UDim2.fromScale(0.9, 0.7), Position = UDim2.fromScale(0.05, 0.38), BackgroundColor3 = Color3.fromRGB(255, 120, 40), BackgroundTransparency = 0.78, ZIndex = 101 })
	UIKit.Corner(glow, 600)
	local gg = Instance.new("UIGradient")
	gg.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.25), NumberSequenceKeypoint.new(1, 1) })
	gg.Parent = glow
	-- ประกายไฟลอยขึ้น
	for i = 1, 22 do
		local sz = math.random(2, 5)
		local s = UIKit.Frame(f, { Size = UDim2.fromOffset(sz, sz), Position = UDim2.fromScale(0.3 + math.random() * 0.4, 1.02), BackgroundColor3 = Color3.fromRGB(255, math.random(150, 210), 80), BackgroundTransparency = 0.1, ZIndex = 102 })
		UIKit.Corner(s, 3)
		task.spawn(function()
			task.wait(i * 0.12)
			while s.Parent do
				s.Position = UDim2.fromScale(0.3 + math.random() * 0.4, 0.75 + math.random() * 0.2)
				s.BackgroundTransparency = 0.1
				local t = 2.5 + math.random() * 3
				TweenService:Create(s, TweenInfo.new(t, Enum.EasingStyle.Sine), { Position = UDim2.fromScale(s.Position.X.Scale + (math.random() - 0.5) * 0.25, 0.2 + math.random() * 0.35), BackgroundTransparency = 1 }):Play()
				task.wait(t)
			end
		end)
	end
	-- โลโก้: ลูกแก้วสี่ธาตุหมุนรอบเปลวไฟ
	local emblem = UIKit.Frame(f, { Size = UDim2.fromOffset(150, 150), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.17), BackgroundTransparency = 1, ZIndex = 103 })
	local core = UIKit.IconBadge(emblem, "🔥", Color3.fromRGB(255, 150, 40), 70, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 104 })
	core:FindFirstChildOfClass("TextLabel").ZIndex = 105
	local ring = UIKit.Frame(emblem, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 103 })
	local rs = Instance.new("UIStroke")
	rs.Thickness = 3
	rs.Color = Color3.fromRGB(255, 220, 150)
	rs.Transparency = 0.5
	rs.Parent = ring
	UIKit.Corner(ring, 200)
	local orbs = {}
	for i, el in ipairs({ "Earth", "Water", "Air", "Fire" }) do
		local o = UIKit.IconBadge(emblem, UIKit.ElementIcon[el], C.Element[el], 42, { AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 106 })
		o:FindFirstChildOfClass("TextLabel").ZIndex = 107
		orbs[i] = o
	end
	-- ชื่อเกม (ทองไล่สี + เงาวิ่ง) — อยู่ในกล่องเดียวกัน ย่อ/ขยายพร้อมกัน
	local titleBox = UIKit.Frame(f, { Size = UDim2.fromOffset(1100, 170), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.28), BackgroundTransparency = 1, ZIndex = 104 })
	local titleL = UIKit.Text(titleBox, {
		Size = UDim2.new(1, 0, 0, 120), Position = UDim2.new(0, 0, 0, 0), TextXAlignment = Enum.TextXAlignment.Center, Font = UIKit.Fonts.Title,
		TextSize = 110, Text = title, TextColor3 = Color3.new(1, 1, 1), ZIndex = 104,
	})
	titleL:FindFirstChildOfClass("UIStroke").Thickness = 7
	local tg = Instance.new("UIGradient")
	tg.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 180, 50)), ColorSequenceKeypoint.new(0.42, Color3.fromRGB(255, 236, 150)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 255, 255)), ColorSequenceKeypoint.new(0.58, Color3.fromRGB(255, 236, 150)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 150, 40)),
	})
	tg.Parent = titleL
	local sub = UIKit.Text(titleBox, {
		Size = UDim2.new(1, 0, 0, 40), Position = UDim2.new(0, 0, 0, 118), TextXAlignment = Enum.TextXAlignment.Center, Font = UIKit.Fonts.Title,
		TextSize = 32, Text = subtitle, TextColor3 = Color3.fromRGB(236, 220, 190), ZIndex = 104,
	})
	local line = UIKit.Frame(titleBox, { Size = UDim2.new(0, 420, 0, 3), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 164), BackgroundColor3 = C.Gold, BackgroundTransparency = 0, ZIndex = 104 })
	local lg = Instance.new("UIGradient")
	lg.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) })
	lg.Parent = line
	-- แถบความคืบหน้า (สี่ธาตุ + หัวเรืองแสง + แสงวิ่ง)
	local barW = 680
	local barBox = UIKit.Frame(f, { Size = UDim2.fromOffset(barW, 70), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.8), BackgroundTransparency = 1, ZIndex = 104 })
	local track = UIKit.Frame(barBox, { Size = UDim2.new(0, barW, 0, 26), Position = UDim2.fromOffset(0, 0), BackgroundColor3 = Color3.fromRGB(14, 14, 30), BackgroundTransparency = 0.1, ZIndex = 104, ClipsDescendants = true })
	UIKit.Corner(track, 11)
	local trackStroke = Instance.new("UIStroke")
	trackStroke.Thickness = 3
	trackStroke.Color = Color3.fromRGB(255, 214, 120)
	trackStroke.Transparency = 0.35
	trackStroke.Parent = track
	local fill = UIKit.Frame(track, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0, ZIndex = 105 })
	UIKit.Corner(fill, 11)
	local fc = Instance.new("UIGradient")
	fc.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, C.Element.Earth), ColorSequenceKeypoint.new(0.33, C.Element.Water),
		ColorSequenceKeypoint.new(0.66, C.Element.Air), ColorSequenceKeypoint.new(1, C.Element.Fire),
	})
	fc.Parent = fill
	local sheen = UIKit.Frame(fill, { Size = UDim2.fromScale(1, 0.45), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.7, ZIndex = 106 })
	UIKit.Corner(sheen, 8)
	local runner = UIKit.Frame(fill, { Size = UDim2.new(0, 90, 1, 0), Position = UDim2.fromScale(-0.2, 0), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0, ZIndex = 107 })
	local rg = Instance.new("UIGradient")
	rg.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.45), NumberSequenceKeypoint.new(1, 1) })
	rg.Parent = runner
	local head = UIKit.Frame(barBox, { Size = UDim2.fromOffset(34, 34), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(0, 13), BackgroundColor3 = Color3.fromRGB(255, 230, 160), BackgroundTransparency = 0.3, ZIndex = 108 })
	UIKit.Corner(head, 20)
	local pct = UIKit.Text(barBox, { Size = UDim2.new(0, barW, 0, 30), Position = UDim2.fromOffset(0, -36), TextXAlignment = Enum.TextXAlignment.Right, TextSize = 28, Font = UIKit.Fonts.Title, ZIndex = 104, TextColor3 = C.Gold, Text = "0%" })
	local status = UIKit.Text(barBox, { Size = UDim2.new(0, barW - 100, 0, 30), Position = UDim2.fromOffset(0, -36), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 19, Font = UIKit.Fonts.Black, ZIndex = 104, TextColor3 = Color3.fromRGB(230, 216, 194), Text = "" })
	-- ขั้นตอน (ติ๊กถูกเมื่อผ่าน)
	local steps = { { 0.4, "🌍 Building the four-element world" }, { 0.9, "🎨 Loading models and textures" }, { 1, "🔥 Lighting the camp fire" } }
	local stepRow = UIKit.Frame(barBox, { Size = UDim2.new(0, barW, 0, 26), Position = UDim2.fromOffset(0, 34), BackgroundTransparency = 1, ZIndex = 104 })
	local sl = Instance.new("UIListLayout")
	sl.FillDirection = Enum.FillDirection.Horizontal
	sl.HorizontalAlignment = Enum.HorizontalAlignment.Center
	sl.Padding = UDim.new(0, 26)
	sl.Parent = stepRow
	local stepLabels = {}
	for i, st in ipairs(steps) do
		stepLabels[i] = UIKit.Text(stepRow, { Size = UDim2.fromOffset(200, 26), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 16, Font = UIKit.Fonts.Black, ZIndex = 104, TextColor3 = Color3.fromRGB(150, 146, 170), Text = "○ " .. st[2], LayoutOrder = i })
	end
	-- การ์ดเคล็ดลับ
	local tipCard = UIKit.Frame(f, { Size = UDim2.new(0, 760, 0, 46), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.91, 0), BackgroundColor3 = Color3.fromRGB(16, 16, 32), BackgroundTransparency = 0.25, ZIndex = 104 })
	UIKit.Corner(tipCard, 14)
	local tcs = Instance.new("UIStroke")
	tcs.Thickness = 2
	tcs.Color = Color3.fromRGB(255, 214, 120)
	tcs.Transparency = 0.6
	tcs.Parent = tipCard
	local tip = UIKit.Text(tipCard, { Size = UDim2.new(1, -30, 1, 0), Position = UDim2.fromOffset(15, 0), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 18, ZIndex = 105, TextColor3 = Color3.fromRGB(236, 224, 200), TextWrapped = true, Text = "💡 " .. TIPS[math.random(#TIPS)] })
	-- ย่อทั้งชุดบนจอเล็ก (มือถือ)
	for _, obj in ipairs({ emblem, titleBox, barBox, tipCard }) do
		UIKit.AutoScale(obj)
	end
	local t0 = os.clock()
	local animConn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		for i, o in ipairs(orbs) do
			local a = t * 0.9 + (i - 1) * math.pi / 2
			o.Position = UDim2.new(0.5, math.cos(a) * 75, 0.5, math.sin(a) * 75 * 0.45)
			o.ZIndex = math.sin(a) > 0 and 106 or 102
			o:FindFirstChildOfClass("TextLabel").ZIndex = o.ZIndex + 1
		end
		core.Rotation = math.sin(t * 2) * 6
		tg.Offset = Vector2.new(((t * 0.35) % 2) - 1, 0)
		runner.Position = UDim2.new(((t * 0.6) % 1.4) - 0.2, 0, 0, 0)
		glow.BackgroundTransparency = 0.76 + math.noise(t * 2.3, 1.7) * 0.08
		head.Size = UDim2.fromOffset(30 + math.sin(t * 6) * 4, 30 + math.sin(t * 6) * 4)
	end)
	task.spawn(function()
		while f.Parent do
			task.wait(5)
			if not f.Parent then
				break
			end
			UIKit.Tween(tip, 0.3, { TextTransparency = 1 })
			task.wait(0.32)
			tip.Text = "💡 " .. TIPS[math.random(#TIPS)]
			UIKit.Tween(tip, 0.3, { TextTransparency = 0 })
		end
	end)
	local shown, target = 0, 0
	-- แถบไหลไปหาเป้าหมายแบบนุ่มๆ ทุกเฟรม (ไม่กระตุกเป็นขั้นๆ)
	local smoothConn = RunService.RenderStepped:Connect(function(dt)
		if math.abs(target - shown) > 0.0005 then
			shown += (target - shown) * math.min(1, dt * 6)
			fill.Size = UDim2.fromScale(shown, 1)
			head.Position = UDim2.fromOffset(barW * shown, 13)
			pct.Text = math.floor(shown * 100 + 0.5) .. "%"
		end
	end)
	f.Destroying:Connect(function()
		smoothConn:Disconnect()
	end)
	local api = { Root = f }
	function api.Set(p, text)
		p = math.clamp(p, 0, 1)
		if p > target then
			target = p
		end
		for i, st in ipairs(steps) do
			local done = target >= st[1] - 0.001
			local active = not done and (i == 1 or target >= steps[i - 1][1] - 0.001)
			stepLabels[i].Text = (done and "✔ " or (active and "◉ " or "○ ")) .. st[2]
			stepLabels[i].TextColor3 = done and C.Good or (active and C.Gold or Color3.fromRGB(150, 146, 170))
		end
		if text then
			status.Text = text
		end
	end
	function api.Close()
		-- กันค้าง: ถ้าแอนิเมชันปิดพังกลางทาง ก็ต้องลบหน้าโหลดทิ้งเสมอ (ไม่งั้นบังจอจนกดอะไรไม่ได้)
		task.delay(4, function()
			if f.Parent then
				animConn:Disconnect()
				f:Destroy()
			end
		end)
		api.Set(1, "Ready!")
		local tw = os.clock()
		while shown < 0.995 and os.clock() - tw < 1.2 do
			task.wait()
		end
		task.wait(0.25)
		local vpf = f:FindFirstChildOfClass("ViewportFrame")
		for _, d in ipairs(f:GetDescendants()) do
			if d:IsA("TextLabel") then
				UIKit.Tween(d, 0.9, { TextTransparency = 1, TextStrokeTransparency = 1 })
			elseif d:IsA("Frame") then
				UIKit.Tween(d, 0.9, { BackgroundTransparency = 1 })
			elseif d:IsA("UIStroke") then
				UIKit.Tween(d, 0.9, { Transparency = 1 })
			end
		end
		if vpf then
			UIKit.Tween(vpf, 0.9, { ImageTransparency = 1 })
		end
		UIKit.Tween(f, 1, { BackgroundTransparency = 1 })
		task.wait(1.05)
		animConn:Disconnect()
		f:Destroy()
	end
	api.Set(0)
	-- เปิดหน้าโหลดแบบนุ่ม: ชื่อเกมเลื่อนลงมา + กล่องต่างๆ ค่อยๆ ขยาย
	titleBox.Position = UDim2.new(0.5, 0, 0.28, -40)
	UIKit.Tween(titleBox, 0.9, { Position = UDim2.fromScale(0.5, 0.28) }, Enum.EasingStyle.Back)
	for _, obj in ipairs({ emblem, barBox, tipCard }) do
		local sc = obj:FindFirstChild("AutoScale")
		if sc then
			local k = sc.Scale
			sc.Scale = k * 0.7
			UIKit.Tween(sc, 0.7, { Scale = k }, Enum.EasingStyle.Back)
		end
	end
	return api
end

-- หน้าโหลดแบบภาพวาด (Shared/LoadingArt: ค่ายริมกองไฟ + โลโก้) เต็มจอแบบครอป + หลอดโหลด/เคล็ดลับจริงวางทับตำแหน่งในรูป
local function artLoadingScreen(img)
	local LoadingArt = require(ReplicatedStorage.Shared.LoadingArt)
	local f = UIKit.Frame(gui, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(8, 8, 18), BackgroundTransparency = 0, ZIndex = 100, ClipsDescendants = true })
	local canvas = Instance.new("ImageLabel")
	canvas.Name = "Art"
	canvas.AnchorPoint = Vector2.new(0.5, 0.5)
	canvas.Position = UDim2.fromScale(0.5, 0.5)
	canvas.BackgroundTransparency = 1
	canvas.ImageContent = Content.fromObject(img)
	canvas.ZIndex = 101
	canvas.Parent = f
	-- ฉากหลัง: รูปเดียวกันขยายเต็มจอแบบมืด (เติมขอบจอที่ไม่ใช่ 16:9)
	local backdrop = canvas:Clone()
	backdrop.Name = "Backdrop"
	backdrop.ZIndex = 100
	backdrop.ImageColor3 = Color3.fromRGB(90, 90, 110)
	backdrop.Parent = f
	-- รูปหลักเห็นครบทั้งภาพเสมอ (โลโก้บน + หลอดโหลด/เคล็ดลับล่าง ไม่โดนตัด)
	local function fit()
		local sw, sh = f.AbsoluteSize.X, f.AbsoluteSize.Y
		if sw < 2 or sh < 2 then
			return
		end
		local w, h = sw, sw / LoadingArt.Aspect
		if h > sh then
			h, w = sh, sh * LoadingArt.Aspect
		end
		canvas.Size = UDim2.fromOffset(w, h)
		local bw, bh = sw, sw / LoadingArt.Aspect
		if bh < sh then
			bh, bw = sh, sh * LoadingArt.Aspect
		end
		backdrop.Size = UDim2.fromOffset(bw * 1.08, bh * 1.08)
	end
	fit()
	f:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	local zoom = Instance.new("UIScale")
	zoom.Parent = canvas
	local breathe = TweenService:Create(zoom, TweenInfo.new(9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.035 })
	breathe:Play()
	local function rect(r, props)
		local o = UIKit.Frame(canvas, { Position = UDim2.fromScale(r[1], r[2]), Size = UDim2.fromScale(r[3] - r[1], r[4] - r[2]), BackgroundTransparency = 1, ZIndex = 103 })
		for k, v in pairs(props or {}) do
			o[k] = v
		end
		return o
	end
	-- แสงกองไฟวูบวาบ
	local glow = UIKit.Frame(canvas, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.49, 0.64), Size = UDim2.fromScale(0.3, 0.3), BackgroundColor3 = Color3.fromRGB(255, 140, 50), BackgroundTransparency = 0.85, ZIndex = 102 })
	UIKit.Corner(glow, 600)
	local gg = Instance.new("UIGradient")
	gg.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.3), NumberSequenceKeypoint.new(1, 1) })
	gg.Parent = glow
	-- ประกายไฟลอยขึ้นจากกองไฟ
	for i = 1, 16 do
		local sz = math.random(2, 4)
		local sp = UIKit.Frame(canvas, { Size = UDim2.fromOffset(sz, sz), BackgroundColor3 = Color3.fromRGB(255, math.random(160, 220), 90), BackgroundTransparency = 1, ZIndex = 102 })
		UIKit.Corner(sp, 3)
		task.spawn(function()
			task.wait(i * 0.2)
			while sp.Parent do
				sp.Position = UDim2.fromScale(0.47 + math.random() * 0.05, 0.66)
				sp.BackgroundTransparency = 0.1
				local t = 2 + math.random() * 2.5
				TweenService:Create(sp, TweenInfo.new(t, Enum.EasingStyle.Sine), { Position = UDim2.fromScale(0.44 + math.random() * 0.12, 0.32 + math.random() * 0.2), BackgroundTransparency = 1 }):Play()
				task.wait(t)
			end
		end)
	end
	-- หลอดโหลด (เขียวไล่สี + เงาวาว) ในรางของรูป
	local bar = rect(LoadingArt.Bar, { ClipsDescendants = true })
	local barCorner = Instance.new("UICorner")
	barCorner.CornerRadius = UDim.new(1, 0)
	barCorner.Parent = bar
	local fill = UIKit.Frame(bar, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0, ZIndex = 104 })
	local fc = Instance.new("UICorner")
	fc.CornerRadius = UDim.new(1, 0)
	fc.Parent = fill
	local fg = Instance.new("UIGradient")
	fg.Color = LoadingArt.Fill == "Portal" and ColorSequence.new({ -- หลอดม่วงประตูมิติ (รูป 109 NIGHTS)
		ColorSequenceKeypoint.new(0, Color3.fromRGB(140, 60, 230)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(225, 130, 255)), ColorSequenceKeypoint.new(1, Color3.fromRGB(160, 70, 240)),
	}) or ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(70, 200, 60)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(150, 240, 110)), ColorSequenceKeypoint.new(1, Color3.fromRGB(80, 215, 70)),
	})
	fg.Parent = fill
	local sheen = UIKit.Frame(fill, { Size = UDim2.fromScale(1, 0.4), Position = UDim2.fromScale(0, 0.12), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.72, ZIndex = 105 })
	local sc = Instance.new("UICorner")
	sc.CornerRadius = UDim.new(1, 0)
	sc.Parent = sheen
	local pct = rect(LoadingArt.Pct)
	local pctL = UIKit.Text(pct, { Size = UDim2.fromScale(1, 1), TextScaled = true, Font = UIKit.Fonts.Title, TextXAlignment = Enum.TextXAlignment.Center, Text = "0%", ZIndex = 104 })
	local tipBox = rect(LoadingArt.Tip)
	local tip = UIKit.Text(tipBox, { Size = UDim2.fromScale(1, 0.72), Position = UDim2.fromScale(0, 0.14), TextScaled = true, Font = UIKit.Fonts.Bold, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Color3.fromRGB(240, 226, 200), Text = "💡 " .. TIPS[math.random(#TIPS)], ZIndex = 104 })
	local status = UIKit.Text(canvas, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, LoadingArt.Tip[4] + 0.012), Size = UDim2.fromScale(0.4, 0.024), TextScaled = true, Font = UIKit.Fonts.Bold, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Color3.fromRGB(220, 206, 186), Text = "", ZIndex = 104 })
	local t0 = os.clock()
	local animConn = RunService.RenderStepped:Connect(function()
		glow.BackgroundTransparency = 0.82 + math.noise((os.clock() - t0) * 2.3, 1.7) * 0.1
	end)
	task.spawn(function()
		while f.Parent do
			task.wait(5)
			if not f.Parent then
				break
			end
			UIKit.Tween(tip, 0.3, { TextTransparency = 1 })
			task.wait(0.32)
			tip.Text = "💡 " .. TIPS[math.random(#TIPS)]
			UIKit.Tween(tip, 0.3, { TextTransparency = 0 })
		end
	end)
	local shown, target = 0, 0
	local smoothConn = RunService.RenderStepped:Connect(function(dt)
		if math.abs(target - shown) > 0.0005 then
			shown += (target - shown) * math.min(1, dt * 6)
			fill.Size = UDim2.fromScale(math.max(shown, 0.04), 1)
			pctL.Text = math.floor(shown * 100 + 0.5) .. "%"
		end
	end)
	f.Destroying:Connect(function()
		smoothConn:Disconnect()
		animConn:Disconnect()
		breathe:Cancel()
	end)
	local api = { Root = f }
	function api.Set(p, text)
		p = math.clamp(p, 0, 1)
		if p > target then
			target = p
		end
		if text then
			status.Text = text
		end
	end
	function api.Close()
		task.delay(4, function()
			if f.Parent then
				f:Destroy()
			end
		end)
		api.Set(1, "Ready!")
		local tw = os.clock()
		while shown < 0.995 and os.clock() - tw < 1.2 do
			task.wait()
		end
		task.wait(0.25)
		for _, d in ipairs(f:GetDescendants()) do
			if d:IsA("TextLabel") then
				UIKit.Tween(d, 0.9, { TextTransparency = 1 })
			elseif d:IsA("ImageLabel") then
				UIKit.Tween(d, 0.9, { ImageTransparency = 1 })
			elseif d:IsA("Frame") then
				UIKit.Tween(d, 0.9, { BackgroundTransparency = 1 })
			elseif d:IsA("UIStroke") then
				UIKit.Tween(d, 0.9, { Transparency = 1 })
			end
		end
		UIKit.Tween(f, 1, { BackgroundTransparency = 1 })
		task.wait(1.05)
		f:Destroy()
	end
	api.Set(0)
	canvas.ImageTransparency = 1
	UIKit.Tween(canvas, 0.5, { ImageTransparency = 0 })
	return api
end

-- ใช้ภาพวาดเป็นหลัก · วาดรูปไม่ได้ (EditableImage ใช้ไม่ได้ในเครื่องนั้น) -> หน้าโหลดฉาก 3 มิติแบบเดิม
local function loadingScreen(title, subtitle)
	local ok, img = pcall(function()
		return require(ReplicatedStorage.Shared.LoadingArt).Image()
	end)
	if ok and img then
		local ok2, api = pcall(artLoadingScreen, img)
		if ok2 and api then
			return api
		end
		warn("[AS] art loading screen failed", api)
	end
	return sceneLoadingScreen(title, subtitle)
end

-- พื้นใต้เท้าโหลดมาถึงเครื่องแล้วหรือยัง
local function groundReady()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then
		return false
	end
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = { char }
	return Workspace:Raycast(root.Position, Vector3.new(0, -60, 0), rp) ~= nil
end

-- ระหว่างหน้าโหลด (เข้าเกม/เดินทาง) ล็อกการควบคุมตัวละคร: เดิมยังเดิน/กระโดด/ขึ้นแท่นวาร์ปอยู่หลังหน้าโหลดได้
--   ปิดปุ่มควบคุม (PlayerModule) + หยุดเดิน + ไม่ให้ตกพื้นที่ยังโหลดไม่มา · เปิดคืนเองเมื่อหน้าโหลดปิด
local frozen = false
local ctrl
local function controls()
	if not ctrl then
		local ps = player:FindFirstChild("PlayerScripts")
		local mod = ps and ps:FindFirstChild("PlayerModule")
		local ok, pm = pcall(function()
			return mod and require(mod)
		end)
		ctrl = ok and pm and pm:GetControls() or nil
	end
	return ctrl
end
RunService.Heartbeat:Connect(function()
	local hardFreeze = Cinematics.IsLoading == true or Cinematics.Traveling == true
	-- ฉากคัตซีน: ปิดปุ่มบังคับ แต่ยังให้สคริปต์ฉากสั่งเดิน (MoveTo) ได้
	local want = hardFreeze or Cinematics.Cutscene == true
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hardFreeze then
		if hum then
			hum:Move(Vector3.zero)
			hum.Jump = false
		end
	end
	if want == frozen then
		return
	end
	local c = controls()
	if not c then
		return -- PlayerModule ยังไม่มา: ลองใหม่เฟรมหน้า (ระหว่างนี้ hum:Move(0) กันเดินไว้แล้ว)
	end
	frozen = want
	if c then
		if want then
			c:Disable()
		else
			c:Enable()
		end
	end
end)

-- เข้าเกม: โหลดให้ครบก่อนค่อยเปิดจอ (ไม่เข้าไปเจอของค้าง/พื้นยังไม่มา/แมพยังสร้างไม่เสร็จ)
--   ค่าย 0-25% -> พื้นผิว/โมเดลค่าย 25-50% -> เซิร์ฟเวอร์สร้างแมพ 50-85% -> โมเดลในแมพ/บอส/เอฟเฟกต์ 85-97% -> ตัวละคร+พื้นใต้เท้า 97-100%
--   ทุกช่วงมีเวลากันค้างยาวๆ (เน็ตช้ามากก็ยังเข้าได้ในที่สุด) · หลอดเดินหน้าอย่างเดียว ไม่ถอยหลัง
function Cinematics.Loading(state)
	local ui = loadingScreen(Config.GameName, Config.Subtitle)
	Cinematics.IsLoading = true
	task.spawn(function()
	-- ครอบทั้งขั้นตอน: error กลางทาง (ของในแมพยังมาไม่ครบ ฯลฯ) เคยทำให้เธรดตาย -> หน้าโหลดค้างตลอดไป ต้องออกเข้าใหม่
	local okLoad, errLoad = pcall(function()
		local CP = game:GetService("ContentProvider")
		local function collect(root)
			local items = {}
			for _, d in ipairs(root:GetDescendants()) do
				if d:IsA("MeshPart") or d:IsA("SurfaceAppearance") or d:IsA("Decal") or d:IsA("Texture") or d:IsA("ParticleEmitter")
					or d:IsA("Beam") or d:IsA("SpecialMesh") or d:IsA("Sound") or d:IsA("ImageLabel") or d:IsA("ImageButton") then
					table.insert(items, d)
				end
			end
			return items
		end
		-- โหลดทรัพยากรเป็นชุด (เดินหลอดจาก a ถึง b) · เกินเวลาที่กำหนด = ไปต่อ
		local function preload(items, a, b, label, limit)
			local total = math.max(#items, 1)
			local p0 = os.clock()
			for i = 1, #items, 40 do
				if os.clock() - p0 > limit then
					-- หมดเวลา: ที่เหลือโหลดต่อเบื้องหลังระหว่างเล่น (ไม่ให้หน้าโหลดค้างรอเน็ตช้า)
					local rest = table.move(items, i, #items, 1, {})
					task.spawn(function()
						for k = 1, #rest, 40 do
							pcall(function()
								CP:PreloadAsync(table.move(rest, k, math.min(k + 39, #rest), 1, {}))
							end)
						end
					end)
					break
				end
				-- ชุดเดียวค้างนาน (เน็ตช้า) ก็ไม่รอเกินเวลาที่เหลือ — ของที่ยังไม่มาจะโหลดตามมาเองระหว่างเล่น
				local batchDone = false
				task.spawn(function()
					pcall(function()
						CP:PreloadAsync(table.move(items, i, math.min(i + 39, #items), 1, {}))
					end)
					batchDone = true
				end)
				while not batchDone and os.clock() - p0 <= limit do
					task.wait(0.05)
				end
				local done = math.min(i + 39, #items)
				ui.Set(a + (b - a) * done / total, string.format("%s %d/%d", label, done, total))
			end
			ui.Set(b)
		end
		-- เซิร์ฟเวอร์ทีม (มาจากแท่นวาร์ป): ไม่ต้องโหลดค่ายซ้ำ · โมเดลโหลดไว้แล้วตอนอยู่ล็อบบี้ (แคชในเครื่อง) -> ไม่รอนาน
		--   เคยโหลดค่ายใหม่ + รอโหลดโมเดลถึง 90 วิ เครื่องช้าค้างหน้าโหลดนานกว่าเพื่อน แล้วยังเจอหน้าโหลดเดินทางซ้อนอีกรอบ
		local team = state and state:GetAttribute("TeamServer") == true
		-- 1) ค่ายทั้งชุดมาถึงเครื่อง 0-25%
		local w0 = os.clock()
		local lobby
		while not team and os.clock() - w0 < 90 do
			lobby = Workspace:FindFirstChild("Lobby")
			local want = lobby and lobby:GetAttribute("Parts")
			local have = lobby and #lobby:GetDescendants() or 0
			if want and have >= want * 0.98 then
				break
			end
			local k = want and math.clamp(have / want, 0, 1) or 0
			ui.Set(0.25 * k, string.format("Loading camp... %d%%", math.floor(k * 100)))
			task.wait(0.1)
		end
		-- 2) พื้นผิว/โมเดลของค่าย 25-50%
		if not team then
			preload(lobby and collect(lobby) or {}, 0.25, 0.5, "Loading camp", 25)
		end
		-- 3) รอเซิร์ฟเวอร์สร้างแมพเสร็จ 50-85%
		local g0 = os.clock()
		while os.clock() - g0 < 240 do
			local lp = state and state:GetAttribute("LoadProgress") or 1
			if lp >= 1 then
				break
			end
			ui.Set(0.5 + 0.35 * lp, string.format("Generating world... %d%%", math.floor(lp * 100)))
			task.wait(0.2)
		end
		ui.Set(0.85, "World ready")
		-- 4) โมเดลในแมพ/สัตว์/บอส/อาวุธ/เอฟเฟกต์ 85-97%
		local assets = ReplicatedStorage:FindFirstChild("Assets")
		preload(assets and collect(assets) or {}, 0.85, 0.97, "Loading models", team and 8 or 15) -- เดิม 45 วิ (เน็ตช้าค้าง 87-93% นาน) · ที่เหลือโหลดต่อเบื้องหลัง
		-- 5) ตัวละคร + พื้นใต้เท้า 97-100% · เซิร์ฟเวอร์ทีม: รอจนตัวละครไปเกิดในแมพแล้ว (ไม่เปิดจอที่ล็อบบี้แล้วโหลดเดินทางซ้ำ)
		--   เช็ก "ออกห่างล็อบบี้" (ล็อบบี้อยู่นอกแมพไกลมาก) ไม่ใช่ "ใกล้แคมป์" -> กลับเข้ารอบเดิมไปเกิดที่เตียงไกลแคมป์ก็ผ่าน
		ui.Set(0.97, team and "Entering camp..." or "Lighting the campfire...")
		local function atCamp()
			if not team then
				return true
			end
			local lb = Workspace:FindFirstChild("Lobby")
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if not (player:GetAttribute("InRun") and root) then
				return false
			end
			return not lb or (root.Position - lb:GetPivot().Position).Magnitude > 1500
		end
		local t0 = os.clock()
		while os.clock() - t0 < 60 do
			local okC, ready = pcall(function()
				return player.Character ~= nil and atCamp() and groundReady()
			end)
			if okC and ready then
				break
			end
			if os.clock() - t0 > 20 then
				ui.Set(0.98, "Reconnecting to camp...") -- เซิร์ฟเวอร์จะพาลงแมพให้ใหม่เอง (ตัวเฝ้าการเกิด)
			end
			task.wait(0.1)
		end
		task.wait(0.4) -- ให้เฟรมแรกในค่ายวาดเสร็จก่อนค่อยเปิดจอ
	end)
	if not okLoad then
		warn("[AS] loading screen:", errLoad)
	end
		ui.Close()
		Cinematics.IsLoading = false
		if Cinematics.OnLoaded then
			Cinematics.OnLoaded()
		end
	end)
end

-- เดินทางลงแมพ (ออกจากล็อบบี้): รอพื้นแมพรอบตัวโหลดเสร็จก่อนค่อยเปิดจอ
function Cinematics.Travel()
	if Cinematics.Traveling then
		return
	end
	Cinematics.Traveling = true
	local ui = loadingScreen("Setting Out", "To the Land of Four Elements")
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < 25 do
			local k = math.clamp((os.clock() - t0) / 2.5, 0, 1)
			if player:GetAttribute("InRun") and groundReady() and k >= 1 then
				break
			end
			ui.Set(math.min(0.95, k * 0.7 + (groundReady() and 0.25 or 0)), groundReady() and "Entering camp..." or "Loading the area around camp...")
			task.wait(0.1)
		end
		ui.Close()
		Cinematics.Traveling = false
	end)
end

---------------------------------------------------------------- เปิดตัวบอส
-- ฉากเปิดตัวบอส (แต่ละธาตุไม่เหมือนกัน) — เซิร์ฟเวอร์ตรึงบอสไว้ ~7 วิ เครื่องเราขยับตัวบอสเอง แล้วคืนที่เดิมตอนจบ
--   ดิน: แผ่นดินสั่น แตก -> โผล่พุ่งขึ้นจากดิน -> กระแทกลงพื้น -> คำราม
--   น้ำ: น้ำวน -> พุ่งกระโดดขึ้นจากทะเล โค้งกลางอากาศ -> ตกน้ำสาดกระจาย -> คำราม
--   น้ำแข็ง: ถูกแช่ในก้อนน้ำแข็ง -> ร้าว สั่น -> น้ำแข็งแตกกระจาย -> คำราม
--   ไฟ: ดิ่งลงมาจากฟ้า -> บินวนกระพือปีกครู่หนึ่ง -> ลงพื้นไฟระเบิด -> คำราม
local function ease(x)
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function easeOut(x)
	x = math.clamp(x, 0, 1)
	return 1 - (1 - x) * (1 - x)
end
local function easeIn(x)
	x = math.clamp(x, 0, 1)
	return x * x
end

local function bossNameCard(d, color)
	local f = UIKit.Frame(gui, { Size = UDim2.new(1, 0, 0, 200), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.6, 0), BackgroundTransparency = 1, ZIndex = 60 })
	UIKit.AutoScale(f)
	UIKit.Text(f, {
		Size = UDim2.new(1, 0, 0, 26), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 20, Font = UIKit.Fonts.Bold,
		Text = "— Element Boss —", TextColor3 = color, TextTransparency = 1, TextStrokeTransparency = 1, ZIndex = 61,
	})
	local name = UIKit.Text(f, {
		Size = UDim2.new(1, 0, 0, 78), Position = UDim2.fromOffset(0, 26), TextXAlignment = Enum.TextXAlignment.Center, Font = UIKit.Fonts.Title, TextSize = 64,
		Text = d.Name, TextColor3 = Color3.fromRGB(250, 242, 226), TextTransparency = 1, TextStrokeTransparency = 1, ZIndex = 61,
	})
	UIKit.TextStroke(name, 3, 0.1)
	local ng = Instance.new("UIGradient")
	ng.Color = ColorSequence.new(Color3.fromRGB(255, 252, 240), color:Lerp(Color3.new(1, 1, 1), 0.35))
	ng.Rotation = 90
	ng.Parent = name
	local line = UIKit.Frame(f, { Size = UDim2.new(0, 760, 0, 3), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 108), BackgroundColor3 = color, BackgroundTransparency = 1, ZIndex = 61 })
	line.Visible = false -- ไม่มีขีดแนวนอนใต้ชื่อบอส
	line:SetAttribute("Line", true)
	local lg = Instance.new("UIGradient")
	lg.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) })
	lg.Parent = line
	UIKit.Text(f, {
		Size = UDim2.new(1, 0, 0, 34), Position = UDim2.fromOffset(0, 116), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 26,
		Text = d.Thai, TextColor3 = color, TextTransparency = 1, TextStrokeTransparency = 1, ZIndex = 61,
	})
	local sc = Instance.new("UIScale")
	sc.Scale = 1.35
	sc.Parent = f
	local api = {}
	function api.Show()
		fadeTexts(f, 0, 0.5)
		UIKit.Tween(sc, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
	end
	function api.Hide()
		fadeTexts(f, 1, 1)
		task.delay(1.1, function()
			f:Destroy()
		end)
	end
	return api
end

-- ก้อนน้ำแข็งแช่บอส + แตกกระจาย
local function iceBlock(model)
	local BossFX = require(script.Parent:WaitForChild("BossFX"))
	local cf, size = model:GetBoundingBox()
	local block = BossFX.Part({ Name = "IntroIce", Size = size * Vector3.new(1.12, 1.06, 1.12), CFrame = cf, Material = Enum.Material.Glass, Color = Color3.fromRGB(170, 225, 255), Transparency = 0.35, Reflectance = 0.15 })
	local hl = Instance.new("Highlight")
	hl.FillTransparency = 1
	hl.OutlineColor = Color3.fromRGB(220, 245, 255)
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.Parent = block
	local api = { Part = block }
	-- รอยร้าว: เศษน้ำแข็งเล็กๆ ปลิว + ก้อนสั่น
	function api.Crack(k)
		BossFX.Emit(cf.Position + Vector3.new((math.random() - 0.5) * size.X, (math.random() - 0.3) * size.Y, (math.random() - 0.5) * size.Z), {
			Texture = "rbxasset://textures/particles/sparkles_main.dds", Color = ColorSequence.new(Color3.fromRGB(230, 248, 255)), LightEmission = 1,
			Lifetime = NumberRange.new(0.4, 0.8), Speed = NumberRange.new(8, 20), SpreadAngle = Vector2.new(180, 180),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0) }),
		}, math.floor(6 + 14 * k), 2)
		local j = 0.15 + 0.6 * k
		block.CFrame = cf * CFrame.new((math.random() - 0.5) * j, 0, (math.random() - 0.5) * j)
	end
	function api.Shatter()
		local rng = Random.new()
		for _ = 1, 26 do
			local s = Vector3.new(rng:NextNumber(0.12, 0.3) * size.X, rng:NextNumber(0.1, 0.28) * size.Y, rng:NextNumber(0.12, 0.3) * size.Z)
			local p = BossFX.Part({ Size = s, CFrame = cf * CFrame.new(rng:NextNumber(-0.45, 0.45) * size.X, rng:NextNumber(-0.45, 0.45) * size.Y, rng:NextNumber(-0.45, 0.45) * size.Z)
				* CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0), Material = Enum.Material.Glass, Color = Color3.fromRGB(190, 232, 255), Transparency = 0.25 })
			p.Anchored = false
			local out = (p.Position - cf.Position)
			out = Vector3.new(out.X, math.abs(out.Y) * 0.4 + size.Y * 0.2, out.Z).Unit
			p.AssemblyLinearVelocity = out * rng:NextNumber(40, 90)
			p.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-10, 10), rng:NextNumber(-10, 10), rng:NextNumber(-10, 10))
			task.delay(1.6, function()
				if p.Parent then
					BossFX.TweenObj(p, 0.8, { Transparency = 1, Size = p.Size * 0.3 })
				end
			end)
			game:GetService("Debris"):AddItem(p, 2.6)
		end
		block:Destroy()
	end
	return api
end

function Cinematics.BossIntro(d)
	local model = d.Model
	local cam = Workspace.CurrentCamera
	if not (model and model.Parent) then
		model = nil
	end
	local root = model and (model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart)
	local color = C.Element[d.Element] or C.Gold
	letterbox(true)
	local card = bossNameCard(d, color)
	if not root then
		card.Show()
		task.delay(4, function()
			letterbox(false)
			card.Hide()
		end)
		return
	end
	local BossFX = require(script.Parent:WaitForChild("BossFX"))
	local okA, BossAnimator = pcall(require, script.Parent:FindFirstChild("BossAnimator"))
	local el = d.Element
	local rest = model:GetPivot() -- ตำแหน่งจริงที่เซิร์ฟเวอร์ตรึงไว้
	local size = model:GetExtentsSize()
	local H = math.max(size.Y, 8)
	local Rr = math.max(size.Magnitude * 0.55, 18)
	local fwd = rest.LookVector * Vector3.new(1, 0, 1)
	fwd = fwd.Magnitude > 0.01 and fwd.Unit or Vector3.new(0, 0, -1)
	local feet = rest.Position - Vector3.new(0, H * 0.45, 0)
	local function shake(p, t)
		if BossFX.Shake then
			BossFX.Shake(p, t)
		end
	end
	local function pose(off)
		if model.Parent then
			model:PivotTo(rest * off)
		end
	end
	-- ตาราง: จบฉาก (วิ) / จังหวะคำราม (วิ) / ฟังก์ชันท่าทางตามเวลา / เหตุการณ์ (เอฟเฟกต์) ตามเวลา
	local DUR, ROAR = 5.6, 3.1
	local shapeFn, events
	local ice
	local savedFly, savedGround
	if el == "Earth" then
		-- ใต้ดิน -> แผ่นดินแตก -> พุ่งขึ้น -> ลงกระแทก
		DUR, ROAR = 5.8, 3.2
		shapeFn = function(t)
			if t < 1.6 then
				return CFrame.new(0, -H * 1.05 + math.sin(t * 30) * 0.15, 0)
			elseif t < 2.25 then
				local k = easeOut((t - 1.6) / 0.65)
				return CFrame.new(0, -H * 1.05 + (H * 1.6) * k, 0) * CFrame.Angles(-0.25 * (1 - k), 0, 0)
			elseif t < 2.75 then
				local k = easeIn((t - 2.25) / 0.5)
				return CFrame.new(0, H * 0.55 * (1 - k), 0)
			end
			return CFrame.new()
		end
		events = {
			{ 0.1, function()
				BossFX.Play("Crack", CFrame.new(feet), { Scale = math.clamp(H / 4, 2, 12), Duration = 1.4, Tint = Color3.fromRGB(255, 190, 110) })
			end },
			{ 0.3, function() shake(0.5, 1.4) BossFX.Dust(feet, H * 0.8, el, 20) end },
			{ 0.9, function() BossFX.Dust(feet, H, el, 26) BossFX.Debris(feet, H * 0.6, el, 6) end },
			{ 1.6, function() BossFX.IntroBurst(feet, math.clamp(H * 0.9, 16, 44), el) BossFX.Play("RockRing", CFrame.new(feet), { Scale = math.clamp(H / 5, 2, 10), Duration = 0.5 }) end },
			{ 2.75, function() BossFX.IntroBurst(feet, math.clamp(H, 18, 48), el) shake(1.6, 0.8) end },
		}
	elseif el == "Water" then
		-- ใต้น้ำ -> พุ่งกระโดดโค้งขึ้นจากทะเลเข้าหาผู้เล่น -> ตกน้ำสาด
		DUR, ROAR = 5.4, 3.0
		shapeFn = function(t)
			if t < 0.8 then
				return CFrame.new(0, -H * 1.6, Rr * 0.9)
			elseif t < 2.3 then
				local k = (t - 0.8) / 1.5
				local y = -H * 1.6 + H * 1.6 * k + H * 2.4 * math.sin(math.pi * k)
				local z = Rr * 0.9 * (1 - ease(k))
				local pitch = 0.9 * math.cos(math.pi * k)
				return CFrame.new(0, y, z) * CFrame.Angles(pitch, 0, math.sin(math.pi * k) * 0.2)
			end
			return CFrame.new()
		end
		local surf = rest.Position
		events = {
			{ 0.05, function() BossFX.Play("WaterSwirl", CFrame.new(surf + fwd * -Rr * 0.9), { Scale = math.clamp(H / 3, 3, 12), Duration = 1.2 }) end },
			{ 0.8, function() BossFX.IntroBurst(surf + rest.LookVector * -Rr * 0.9, math.clamp(H, 16, 44), el) shake(0.7, 0.6) end },
			{ 2.3, function() BossFX.IntroBurst(surf, math.clamp(H * 1.1, 18, 50), el) shake(1.4, 0.8) end },
		}
	elseif el == "Air" then
		-- แช่น้ำแข็ง -> ร้าวสั่น -> แตกกระจาย
		DUR, ROAR = 5.2, 2.6
		ice = iceBlock(model)
		shapeFn = function()
			return CFrame.new()
		end
		events = {
			{ 0.6, function() ice.Crack(0.2) shake(0.2, 0.3) end },
			{ 1.0, function() ice.Crack(0.4) shake(0.3, 0.3) end },
			{ 1.35, function() ice.Crack(0.6) shake(0.4, 0.3) end },
			{ 1.65, function() ice.Crack(0.8) shake(0.6, 0.3) end },
			{ 1.9, function() ice.Crack(1) shake(0.8, 0.3) end },
			{ 2.15, function()
				ice.Shatter()
				BossFX.IntroBurst(feet, math.clamp(H, 18, 48), el)
				BossFX.Play("Ice", CFrame.new(feet), { Scale = math.clamp(H / 4, 2, 10), Duration = 0.6 })
				shake(1.5, 0.8)
			end },
		}
	else
		-- ไฟ: ดิ่งจากฟ้า -> บินวนกระพือปีก -> ลงพื้น
		DUR, ROAR = 6.4, 4.2
		savedFly, savedGround = model:GetAttribute("Flying"), model:GetAttribute("Grounded")
		model:SetAttribute("Flying", true)
		model:SetAttribute("Grounded", false)
		local high = CFrame.new(0, H * 7, Rr * 3.2)
		local hover = CFrame.new(0, H * 1.4, 0)
		shapeFn = function(t)
			if t < 1.9 then
				local k = easeOut(t / 1.9)
				local p = high.Position:Lerp(hover.Position, k) + Vector3.new(math.sin(k * math.pi) * Rr * 0.8, 0, 0)
				return CFrame.new(p) * CFrame.Angles(-0.55 * (1 - k), 0, -0.35 * math.sin(k * math.pi))
			elseif t < 3.3 then
				local k = t - 1.9
				return hover * CFrame.new(math.sin(k * 2.2) * 2, math.sin(k * 3.6) * H * 0.06, 0) * CFrame.Angles(0, math.sin(k * 1.4) * 0.15, 0)
			elseif t < 3.9 then
				local k = ease((t - 3.3) / 0.6)
				return hover:Lerp(CFrame.new(), k)
			end
			return CFrame.new()
		end
		events = {
			{ 0.0, function() BossFX.Play("FireBall", CFrame.new(rest.Position + Vector3.new(0, H * 7, 0) + rest.LookVector * -Rr * 3.2), { Scale = math.clamp(H / 5, 2, 8), Duration = 0.8 }) end },
			{ 1.9, function() BossFX.Play("Fire2", CFrame.new(rest.Position + Vector3.new(0, H * 1.4, 0)), { Scale = math.clamp(H / 4, 2, 10), Duration = 1.0 }) shake(0.5, 0.5) end },
			{ 3.0, function() BossFX.Dust(feet, H * 1.2, el, 30) end },
			{ 3.85, function()
				model:SetAttribute("Grounded", true)
				BossFX.IntroBurst(feet, math.clamp(H * 1.1, 18, 50), el)
				shake(1.6, 0.8)
			end },
		}
	end
	pose(shapeFn(0))
	-- คำราม: ท่าคำราม/ทุบ + คลื่นลม + จอสั่น + ป้ายชื่อขึ้น
	local wind = 0.55
	table.insert(events, { ROAR, function()
		if okA and BossAnimator then
			pcall(BossAnimator.PlayIntro, model, wind)
		end
	end })
	table.insert(events, { ROAR + wind, function()
		BossFX.Play("BlastWind", CFrame.new(rest.Position), { Scale = math.clamp(H / 14, 1, 4), Duration = 0.5 })
		shake(1.2, 1.0)
		card.Show()
	end })
	table.sort(events, function(a, b)
		return a[1] < b[1]
	end)
	-- กล้อง: ตามตัวบอสตลอด จากด้านหน้ามุมต่ำ ค่อยๆ วนข้าง · ช่วงคำรามดันเข้าใกล้หน้า
	local prevType, prevFov = cam.CameraType, cam.FieldOfView
	cam.CameraType = Enum.CameraType.Scriptable
	local baseAng = math.atan2(fwd.Z, fwd.X)
	local camPos, camLook
	local t0 = os.clock()
	local nextEv = 1
	local conn
	conn = RunService.RenderStepped:Connect(function(dt)
		local t = os.clock() - t0
		if t > DUR or not model.Parent then
			conn:Disconnect()
			if model.Parent then
				model:PivotTo(rest)
				if savedFly ~= nil or el == "Fire" then
					model:SetAttribute("Flying", savedFly)
					model:SetAttribute("Grounded", savedGround)
				end
			end
			if ice and ice.Part.Parent then
				ice.Part:Destroy()
			end
			cam.CameraType = prevType
			cam.FieldOfView = prevFov
			return
		end
		while events[nextEv] and t >= events[nextEv][1] do
			pcall(events[nextEv][2])
			nextEv += 1
		end
		pose(shapeFn(t))
		local body = model:GetPivot().Position
		local roarK = ease((t - ROAR) / 0.8)
		local orbit = baseAng + math.rad(25) * ease(t / DUR) - math.rad(12)
		local dist = Rr * (1.75 - 0.45 * roarK)
		local want = rest.Position + Vector3.new(math.cos(orbit) * dist, H * (0.12 + 0.18 * (1 - roarK)), math.sin(orbit) * dist)
		local look = body + Vector3.new(0, H * 0.25, 0)
		camPos = camPos and camPos:Lerp(want, 1 - math.exp(-dt * 5)) or want
		camLook = camLook and camLook:Lerp(look, 1 - math.exp(-dt * 7)) or look
		cam.FieldOfView = 58 - 10 * roarK
		cam.CFrame = CFrame.lookAt(camPos, camLook)
	end)
	task.delay(DUR + 0.2, function()
		letterbox(false)
		card.Hide()
	end)
end

---------------------------------------------------------------- ฉากศาลเจ้า (ช่วยลูกสัตว์ธาตุ)
-- โหมดภาพยนตร์: ซ่อน HUD/หลอดเลือด/ปุ่มกด/ข้อความแจ้งเตือนทั้งหมด + แต่งสีภาพ + ชัดลึก + ขอบจอมืด + หมอกจาง
local cineSaved
local function cinemaMode(on, tint)
	local pg = player:FindFirstChildOfClass("PlayerGui")
	if on and not cineSaved then
		cineSaved = { Guis = {}, Fx = {} }
		for _, g in ipairs(pg and pg:GetChildren() or {}) do
			if g:IsA("ScreenGui") and g ~= gui and g.Enabled then
				g.Enabled = false
				table.insert(cineSaved.Guis, g)
			end
		end
		pcall(function()
			game:GetService("ProximityPromptService").Enabled = false
		end)
		player:SetAttribute("CineMode", true) -- AtmosphereController ลดหมอกให้ภาพใส
		local bars = pg and pg:FindFirstChild("MobBars")
		if bars then
			cineSaved.Bars = bars
			bars.Parent = nil -- หลอดเลือดเหนือหัวสัตว์ไม่ขึ้นในฉาก (ของใหม่ยังเข้าโฟลเดอร์นี้ตามปกติ)
		end
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "ShrineCineGrade"
		cc.Contrast, cc.Saturation, cc.Brightness = 0, 0, 0
		cc.TintColor = Color3.new(1, 1, 1)
		cc.Parent = Lighting
		TweenService:Create(cc, TweenInfo.new(0.8), { Contrast = 0.16, Saturation = 0.2, Brightness = 0.02, TintColor = (tint or Color3.new(1, 1, 1)):Lerp(Color3.new(1, 1, 1), 0.88) }):Play()
		local dof = Instance.new("DepthOfFieldEffect")
		dof.Name = "ShrineCineDof"
		dof.FarIntensity, dof.NearIntensity, dof.FocusDistance, dof.InFocusRadius = 0.28, 0.15, 30, 34
		dof.Parent = Lighting
		local shade = UIKit.Frame(gui, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, ZIndex = 45 })
		local grad = Instance.new("UIGradient")
		grad.Rotation = 90
		grad.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.28, 1), NumberSequenceKeypoint.new(0.72, 1), NumberSequenceKeypoint.new(1, 0.35) })
		grad.Parent = shade
		TweenService:Create(shade, TweenInfo.new(0.6), { BackgroundTransparency = 0 }):Play()
		cineSaved.Fx = { cc, dof, shade }
		cineSaved.Grade = cc
		cineSaved.Dof = dof
	elseif not on and cineSaved then
		for _, g in ipairs(cineSaved.Guis) do
			if g.Parent then
				g.Enabled = true
			end
		end
		pcall(function()
			game:GetService("ProximityPromptService").Enabled = true
		end)
		player:SetAttribute("CineMode", nil)
		if cineSaved.Bars and pg then
			cineSaved.Bars.Parent = pg
		end
		for _, f in ipairs(cineSaved.Fx) do
			if f.Parent then
				f:Destroy()
			end
		end
		cineSaved = nil
	end
end

local function sfx(name, pitch)
	local ok, Sound = pcall(require, script.Parent:FindFirstChild("SoundController"))
	if ok and Sound then
		pcall(Sound.Play, name, pitch)
	end
end

-- จอมืด/สว่างวาบตอนเปลี่ยนช็อต
local function flash(color, time)
	local f = UIKit.Frame(gui, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = color or Color3.new(1, 1, 1), BackgroundTransparency = 0, ZIndex = 70 })
	TweenService:Create(f, TweenInfo.new(time or 0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { BackgroundTransparency = 1 }):Play()
	game:GetService("Debris"):AddItem(f, (time or 0.5) + 0.1)
end

-- คำบรรยายล่างจอ: ตัวหนังสือขึ้นทีละนิดแบบหนัง (อยู่เหนือแถบดำ)
local function caption(text, color, hold)
	text = UIKit.StripIcons(text)
	local t = UIKit.Text(gui, {
		Size = UDim2.new(1, -40, 0, 46), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.865, 8), TextXAlignment = Enum.TextXAlignment.Center,
		Font = UIKit.Fonts.Bold, TextSize = 32, Text = text, TextColor3 = color or C.Text, TextTransparency = 1, ZIndex = 60,
	})
	local st = t:FindFirstChildOfClass("UIStroke")
	if st then
		st.Transparency = 1
		TweenService:Create(st, TweenInfo.new(0.3), { Transparency = 0.15 }):Play()
	end
	TweenService:Create(t, TweenInfo.new(0.3), { TextTransparency = 0, Position = UDim2.new(0.5, 0, 0.865, 0) }):Play()
	task.delay(hold or 2.2, function()
		TweenService:Create(t, TweenInfo.new(0.35), { TextTransparency = 1 }):Play()
		if st then
			TweenService:Create(st, TweenInfo.new(0.35), { Transparency = 1 }):Play()
		end
		task.wait(0.4)
		t:Destroy()
	end)
end

-- ป้ายใหญ่กลางจอสไตล์หนัง: หัวข้อเด้งเข้า + เส้นคาด + คำรอง (ไม่ทับแถบดำ)
local function titleCard(title, sub, color, hold)
	title, sub = UIKit.StripIcons(title), UIKit.StripIcons(sub)
	local f = UIKit.Frame(gui, { Size = UDim2.new(1, 0, 0, 170), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.29), BackgroundTransparency = 1, ZIndex = 62 })
	UIKit.AutoScale(f)
	local t = UIKit.Text(f, {
		Size = UDim2.new(1, 0, 0, 92), TextXAlignment = Enum.TextXAlignment.Center, Font = UIKit.Fonts.Title, TextSize = 76,
		Text = title, TextColor3 = Color3.fromRGB(255, 250, 235), TextTransparency = 1, ZIndex = 63,
	})
	local tg = Instance.new("UIGradient")
	tg.Color = ColorSequence.new(Color3.fromRGB(255, 252, 240), color:Lerp(Color3.new(1, 1, 1), 0.2))
	tg.Rotation = 90
	tg.Parent = t
	local line = UIKit.Frame(f, { Size = UDim2.new(0, 0, 0, 3), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 98), BackgroundColor3 = color, BackgroundTransparency = 0, ZIndex = 63 })
	line.Visible = false -- ไม่มีขีดแนวนอนใต้หัวข้อ
	local lg = Instance.new("UIGradient")
	lg.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) })
	lg.Parent = line
	local s = UIKit.Text(f, {
		Size = UDim2.new(1, 0, 0, 38), Position = UDim2.fromOffset(0, 108), TextXAlignment = Enum.TextXAlignment.Center, Font = UIKit.Fonts.Bold, TextSize = 28,
		Text = sub or "", TextColor3 = C.Text, TextTransparency = 1, ZIndex = 63,
	})
	local sc = Instance.new("UIScale")
	sc.Scale = 1.3
	sc.Parent = f
	local strokes = {}
	for _, lbl in ipairs({ t, s }) do
		local st = lbl:FindFirstChildOfClass("UIStroke")
		if st then
			st.Transparency = 1
			table.insert(strokes, st)
			TweenService:Create(st, TweenInfo.new(0.3), { Transparency = 0.1 }):Play()
		end
		TweenService:Create(lbl, TweenInfo.new(0.3), { TextTransparency = 0 }):Play()
	end
	UIKit.Tween(sc, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
	TweenService:Create(line, TweenInfo.new(0.5, Enum.EasingStyle.Quad), { Size = UDim2.new(0, 760, 0, 3) }):Play()
	task.delay(hold or 2.4, function()
		for _, lbl in ipairs({ t, s }) do
			TweenService:Create(lbl, TweenInfo.new(0.45), { TextTransparency = 1 }):Play()
		end
		for _, st in ipairs(strokes) do
			TweenService:Create(st, TweenInfo.new(0.45), { Transparency = 1 }):Play()
		end
		TweenService:Create(line, TweenInfo.new(0.45), { BackgroundTransparency = 1 }):Play()
		task.wait(0.5)
		f:Destroy()
	end)
end

local function animalsNear(pos, radius, pred)
	local out = {}
	for _, m in ipairs(CollectionService:GetTagged("Animal")) do
		local r = m:FindFirstChild("HumanoidRootPart")
		if r and (r.Position - pos).Magnitude < radius and pred(m) then
			table.insert(out, m)
		end
	end
	return out
end

local function sparkBurst(pos, color, count, speed)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency = true, false, false, false, 1
	p.Size = Vector3.one
	p.CFrame = CFrame.new(pos)
	p.Parent = Workspace
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	e.LightEmission = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.8), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(0.8, 1.8)
	e.Speed = NumberRange.new(speed or 14, (speed or 14) * 2.2)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, -8, 0)
	e.Rate = 0
	e.Parent = p
	e:Emit(count or 60)
	game:GetService("Debris"):AddItem(p, 3)
end

-- คลื่นแสงแผ่จากพื้น (เสาโผล่สุด / ลูกสัตว์ถึงบ้าน)
local function shockRing(pos, color, radius)
	local r = Instance.new("Part")
	r.Anchored, r.CanCollide, r.CanQuery, r.CanTouch = true, false, false, false
	r.Shape = Enum.PartType.Cylinder
	r.Material = Enum.Material.Neon
	r.Color = color
	r.Size = Vector3.new(0.4, 6, 6)
	r.CFrame = CFrame.new(pos + Vector3.new(0, 0.6, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	r.Transparency = 0.15
	r.Parent = Workspace
	TweenService:Create(r, TweenInfo.new(1.1, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = Vector3.new(0.2, radius * 2, radius * 2), Transparency = 1 }):Play()
	game:GetService("Debris"):AddItem(r, 1.3)
end

local function centroid(models, fallback)
	local sum, n = Vector3.zero, 0
	for _, m in ipairs(models) do
		if m.Parent then
			sum += m:GetPivot().Position
			n += 1
		end
	end
	return n > 0 and sum / n or fallback
end

-- อนุสาวรีย์ลูกสัตว์ธาตุ = เมช+เท็กซ์เจอร์ที่อัปโหลดไว้ (ต้องดาวน์โหลดจากเซิร์ฟ Roblox) ส่วนประกาย/ลำแสงเป็นไฟล์ในเครื่อง
--   ยังโหลดไม่เสร็จตอนเสาผุด = เห็นแค่ประกายไม่มีรูปปั้น -> โหลดไว้ตั้งแต่เข้าเกม + โหลดซ้ำตอนเข้าศาลเจ้า (เครื่องแรมน้อยอาจล้างแคชทิ้ง)
local function preloadMonument(el)
	task.spawn(function()
		local assets = ReplicatedStorage:FindFirstChild("Assets")
		local props = assets and assets:FindFirstChild("Props")
		if not props then
			return
		end
		local list = {}
		for _, e in ipairs(el and { el } or { "Earth", "Water", "Air", "Fire" }) do
			local m = props:FindFirstChild("Monument" .. e)
			if m then
				table.insert(list, m)
			end
		end
		pcall(function()
			game:GetService("ContentProvider"):PreloadAsync(list)
		end)
	end)
end

local CLEAR_VIEW = { Guard = true, Run = true, Turn = true, Home = true, SkyC = true, SkyD = true }
-- กล้องตามบท: shotFn(t) -> ตำแหน่ง, จุดมอง, fov, รหัสช็อต · เปลี่ยนรหัส = ตัดภาพ · กล้องสั่นเบาๆ แบบถือมือ + ระยะชัดตามจุดมอง
local function runShots(dur, shotFn, onDone)
	local cam = Workspace.CurrentCamera
	local prevType, prevFov = cam.CameraType, cam.FieldOfView
	cam.CameraType = Enum.CameraType.Scriptable
	local t0 = os.clock()
	local camPos, camLook, lastShot, fovNow
	local conn
	conn = RunService.RenderStepped:Connect(function(dt)
		local t = os.clock() - t0
		if t > dur then
			conn:Disconnect()
			cam.CameraType = prevType
			cam.FieldOfView = prevFov
			local ok, err = pcall(onDone)
			if not ok then
				warn("[AS] cine done", err)
			end
			return
		end
		local ok, want, look, fov, shot = pcall(shotFn, t)
		if not ok then
			warn("[AS] cine shot", want)
			return
		end
		if not want then
			return
		end
		-- ช็อตที่ถ่ายผู้เล่น/ผู้เฝ้า/สัตว์: มีของบังระหว่างกล้องกับตัวละคร -> ขยับกล้องเข้ามาหน้าของที่บัง
		if CLEAR_VIEW[shot] then
			local ignore = CollectionService:GetTagged("Animal")
			if player.Character then
				table.insert(ignore, player.Character)
			end
			local rp = RaycastParams.new()
			rp.FilterType = Enum.RaycastFilterType.Exclude
			rp.FilterDescendantsInstances = ignore
			rp.RespectCanCollide = true
			local span = want - look
			local hit = span.Magnitude > 1 and Workspace:Raycast(look, span, rp)
			if hit then
				want = hit.Position - span.Unit * 1.5
			end
		end
		if shot ~= lastShot then
			camPos, camLook, fovNow, lastShot = want, look, fov or 60, shot
		end
		camPos = camPos:Lerp(want, 1 - math.exp(-dt * 9))
		camLook = camLook:Lerp(look, 1 - math.exp(-dt * 9))
		fovNow += ((fov or 60) - fovNow) * math.min(1, dt * 7)
		cam.FieldOfView = fovNow
		cam.CFrame = CFrame.lookAt(camPos, camLook) -- นิ่ง (ไม่ส่าย/สั่น)
		if cineSaved and cineSaved.Dof then
			cineSaved.Dof.FocusDistance = (camPos - camLook).Magnitude
		end
	end)
end

-- เรียงเหตุการณ์ตามเวลา (คืนฟังก์ชันเรียกทุกเฟรม)
local function timeline(events)
	table.sort(events, function(a, b)
		return a[1] < b[1]
	end)
	local i = 1
	return function(t)
		while events[i] and t >= events[i][1] do
			local ok, err = pcall(events[i][2])
			if not ok then
				warn("[AS] cine event", err)
			end
			i += 1
		end
	end
end

-- ฉากเปิด: ศาลเจ้า -> ลูกสัตว์ในกรง -> ผู้เฝ้าเดินไปหา -> เราวิ่งเข้าไป -> ผู้เฝ้าเห็นเรา หันมาคำราม
function Cinematics.ShrineIntro(d)
	if Cinematics.ShrineCut then
		return
	end
	preloadMonument(d.Element) -- สู้ผู้เฝ้าอีกนาน -> รูปปั้นโหลดเสร็จก่อนฉากเสาผุดแน่
	local col = C.Element[d.Element] or C.Gold
	local cage = d.Cage
	local toEntry = ((d.Entry or (cage + Vector3.new(0, 0, -80))) - cage) * Vector3.new(1, 0, 1)
	toEntry = toEntry.Magnitude > 0.1 and toEntry.Unit or Vector3.new(0, 0, -1)
	local side = toEntry:Cross(Vector3.new(0, 1, 0))
	local DUR, TURN = d.Dur or 12, d.Turn or 9
	local name = d.Name or "Spirit Pup"
	local elThai = UIKit.ElementThai and UIKit.ElementThai[d.Element] or ""
	Cinematics.ShrineCut = true
	Cinematics.Cutscene = true
	letterbox(true)
	cinemaMode(true, col)
	local function guards()
		return animalsNear(cage, 90, function(m)
			return m:GetAttribute("Guardian") == true
		end)
	end
	local function myRoot()
		local ch = player.Character
		return ch and ch:FindFirstChild("HumanoidRootPart")
	end
	local leadGuard
	local function lead()
		-- ผู้เฝ้าที่ถ่ายได้ไม่ติดกรง = ตัวข้างลาน (ตัวหลังกรงมีกรงบังอยู่) เลือกตัวเดิมตลอดฉาก
		if leadGuard and leadGuard.Parent then
			return leadGuard
		end
		local best, bd
		for _, g in ipairs(guards()) do
			local dd = math.abs((g:GetPivot().Position - cage):Dot(side))
			if not bd or dd > bd then
				best, bd = g, dd
			end
		end
		leadGuard = best
		return best
	end
	local cageSpark = false
	local run = timeline({
		{ 0.1, function() sfx("Dusk", 0.7) end },
		{ 0.35, function() titleCard(elThai .. " Shrine", "Cries are coming from the middle of the plaza...", col, 1.7) end },
		{ 2.6, function() flash(Color3.new(0, 0, 0), 0.45) sfx("StalkerWarn", 1.5) end },
		{ 2.9, function() caption(name .. " is trapped in a sealed cage...", col, 1.9) end },
		{ 4.9, function() flash(Color3.new(0, 0, 0), 0.4) sfx("WaveIncoming", 0.8) end },
		{ 5.1, function() caption("The shrine guardians are closing in on it!", Color3.fromRGB(255, 130, 110), 2.1) end },
		{ 7.4, function()
			flash(Color3.new(1, 1, 1), 0.3)
			caption("Hurry, go save it!", C.Gold, 1.5)
			player:SetAttribute("CineRun", 1.6)
			local ch = player.Character
			local hum = ch and ch:FindFirstChildOfClass("Humanoid")
			if hum then
				hum:MoveTo(cage + toEntry * 26)
			end
		end },
		{ TURN, function()
			flash(Color3.new(0, 0, 0), 0.25)
			sfx("BossIntro", 1.15)
		end },
		{ TURN + 0.55, function()
			if Cinematics.Combat then
				Cinematics.Combat.Shake(0.7, 1)
			end
			flash(Color3.new(1, 0.5, 0.4), 0.3)
			titleCard("The guardians have spotted you!", "Defeat them all to unseal the cage and save " .. name, Color3.fromRGB(255, 110, 90), 1.9)
		end },
	})
	runShots(DUR, function(t)
		run(t)
		local baseAng = math.atan2(toEntry.Z, toEntry.X)
		if t < 2.6 then
			-- 1: มุมกว้างจากฟ้าลงสู่ลาน กรงอยู่กลางภาพ ผู้เฝ้าเริ่มเดินจากขอบลาน
			local k = ease(t / 2.6)
			local ang = baseAng + math.rad(14 - 28 * k)
			local dist = 62 - 22 * k
			return cage + Vector3.new(math.cos(ang) * dist, 34 - 22 * k, math.sin(ang) * dist), cage + Vector3.new(0, 4 + 2 * k, 0), 58, "Wide"
		elseif t < 4.9 then
			-- 2: ใกล้กรง กล้องต่ำดันเข้าหาลูกสัตว์ที่ก้มหน้าตัวสั่น (มองผ่านซี่กรง)
			if not cageSpark then
				cageSpark = true
				sparkBurst(cage + Vector3.new(0, 3, 0), col, 14, 4)
			end
			local k = ease((t - 2.6) / 2.3)
			local ang = baseAng + math.rad(-24 + 22 * k)
			local dist = 15 - 6 * k
			return cage + Vector3.new(math.cos(ang) * dist, 3.4, math.sin(ang) * dist), cage + Vector3.new(0, 2.6, 0), 42 - 6 * k, "Pup"
		elseif t < 7.4 then
			-- 3: หลังไหล่ผู้เฝ้าที่กำลังเดินเข้าหากรง (กรงอยู่ข้างหน้า ตัวมันใหญ่กินภาพ)
			local g = lead()
			local gp = g and g:GetPivot().Position or (cage - toEntry * 20)
			local dir = (cage - gp) * Vector3.new(1, 0, 1)
			dir = dir.Magnitude > 0.5 and dir.Unit or toEntry
			local s2 = dir:Cross(Vector3.new(0, 1, 0))
			local sz = g and g:GetExtentsSize().Y or 6
			return gp - dir * (sz * 1.5 + 7) + s2 * (sz * 0.8 + 2) + Vector3.new(0, sz * 0.75 + 1.5, 0), cage + Vector3.new(0, 2.5, 0), 50, "Guard"
		end
		local r = myRoot()
		local me = r and r.Position or (cage + toEntry * 60)
		local dir = (cage - me) * Vector3.new(1, 0, 1)
		dir = dir.Magnitude > 0.1 and dir.Unit or -toEntry
		if t < TURN then
			-- 4: กล้องอยู่ข้างหน้า วิ่งถอยไปด้วย เห็นหน้าเราวิ่งเข้ามา + ฉากหลังประตูมิติ
			local k = (t - 7.4) / (TURN - 7.4)
			return me + dir * (11 + 2 * k) + side * (4 - 7 * k) + Vector3.new(0, 2.2, 0), me + Vector3.new(0, 1.5, 0), 66, "Run"
		end
		-- 5: ซูมเข้าหน้าผู้เฝ้าตอนหันขวับมาหาเรา + คำราม
		local k = ease((t - TURN) / 1.8)
		local g = lead()
		local gp = g and g:GetPivot().Position or cage
		local sz = g and g:GetExtentsSize().Y or 6
		local toMe = (me - gp) * Vector3.new(1, 0, 1)
		toMe = toMe.Magnitude > 0.5 and toMe.Unit or toEntry
		local s3 = toMe:Cross(Vector3.new(0, 1, 0))
		return gp + toMe * (sz * 2.8 + 12 - 8 * k) + s3 * (sz * 0.7) + Vector3.new(0, sz * 0.25, 0), gp + Vector3.new(0, sz * 0.55, 0), 44 - 12 * k, "Turn"
	end, function()
		letterbox(false)
		cinemaMode(false)
		player:SetAttribute("CineRun", nil)
		local ch = player.Character
		local hum = ch and ch:FindFirstChildOfClass("Humanoid")
		local r = myRoot()
		if hum and r then
			hum:MoveTo(r.Position)
		end
		Cinematics.Cutscene = false
		Cinematics.ShrineCut = false
	end)
end

-- ฉากจบ: กรงแตก ลูกสัตว์ดีใจ -> เสาผลึกธาตุพุ่งจากดิน ลำแสงทะลุฟ้า "เคลียร์แล้ว" -> ลูกสัตว์ไปโผล่ที่บ้าน ดีใจ + 1 วัน
-- ทั้งทีมได้บัพ (เคลียร์วิหาร): ทุกคนเห็นบนตัวเอง — แสงพุ่งจากพื้น + ประกาย + คลื่นแสง + หัวข้อบอกบัพ (~3.5 วิ)
--   ช่วงนี้ server กันสัตว์เล็ง/ดาเมจให้แล้ว (SurvivalService:Protect)
function Cinematics.TeamBuff(d)
	local col = C.Element[d.Element] or C.Gold
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	flash(col:Lerp(Color3.new(1, 1, 1), 0.6), 0.4)
	sfx("CampUpgrade")
	if root then
		local feet = root.Position - Vector3.new(0, 3, 0)
		shockRing(feet, col, 18)
		sparkBurst(root.Position, col, 70, 16)
		-- เสาแสงห่อตัว แล้วหดหาย
		local beam = Instance.new("Part")
		beam.Anchored, beam.CanCollide, beam.CanQuery, beam.CanTouch, beam.CastShadow = true, false, false, false, false
		beam.Shape = Enum.PartType.Cylinder
		beam.Material = Enum.Material.Neon
		beam.Color = col
		beam.Transparency = 0.35
		beam.Size = Vector3.new(40, 7, 7)
		beam.CFrame = CFrame.new(feet + Vector3.new(0, 20, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		beam.Parent = Workspace
		TweenService:Create(beam, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = Vector3.new(40, 0.4, 0.4), Transparency = 1 }):Play()
		game:GetService("Debris"):AddItem(beam, 1.8)
		task.delay(0.9, function()
			if root.Parent then
				sparkBurst(root.Position + Vector3.new(0, 2, 0), Color3.new(1, 1, 1):Lerp(col, 0.5), 40, 8)
			end
		end)
	end
	if Cinematics.Combat then
		Cinematics.Combat.Shake(0.25, 0.4)
	end
	titleCard(d.Title or "BUFF GAINED", d.Text or "", col, 2.6)
end

function Cinematics.ShrineCleared(d)
	local col = C.Element[d.Element] or C.Gold
	local cage, pillar, home = d.Cage, d.Pillar, d.Home
	local PA, HA = d.PillarAt or 3.6, d.HomeAt or 8.6
	local DUR = HA + 4.2
	Cinematics.ShrineCut = true
	Cinematics.Cutscene = true
	letterbox(true)
	cinemaMode(true, col)
	local pup = animalsNear(cage, 16, function(m)
		return m:GetAttribute("Kind") == "Spirit"
	end)[1]
	local rest = pup and pup:GetPivot()
	if pup then
		pup:SetAttribute("Cheer", true)
	end
	local name = d.Name or "Spirit Pup"
	local elThai = UIKit.ElementThai and UIKit.ElementThai[d.Element] or ""
	local away = (pillar - home) * Vector3.new(1, 0, 1)
	away = away.Magnitude > 1 and away.Unit or Vector3.new(1, 0, 0)
	local pSide = away:Cross(Vector3.new(0, 1, 0))
	local pet, homeYaw
	local function findPet()
		if not (pet and pet.Parent) then
			-- หาตัวของศาลเจ้านี้ตามชนิด (ที่บ้านอาจมีตัวที่ช่วยมาก่อนอยู่แล้ว)
			pet = animalsNear(home, 80, function(m)
				return m:GetAttribute("Pet") == true and m:GetAttribute("AnimalId") == d.PetId
			end)[1]
			if pet then
				pet:SetAttribute("Cheer", true)
			end
		end
		return pet
	end
	local run = timeline({
		{ 0, function()
			flash(col:Lerp(Color3.new(1, 1, 1), 0.5), 0.45)
			sfx("Spirit")
			sfx("Reward")
			sparkBurst(cage + Vector3.new(0, 4, 0), col, 90, 18)
			shockRing(cage, col, 30)
			if Cinematics.Combat then
				Cinematics.Combat.Shake(0.45, 0.5)
			end
		end },
		{ 0.5, function() titleCard("Unsealed!", name .. " is free", col, 2.2) end },
		{ PA - 0.25, function() flash(Color3.new(1, 1, 1), 0.55) end },
		{ PA, function()
			sfx("NightStart", 0.65)
			if Cinematics.Combat then
				Cinematics.Combat.Shake(0.5, 3)
			end
			caption("The ground is shaking...", C.Text, 1.8)
		end },
		{ PA + 3.1, function()
			-- เสาโผล่สุด: คลื่นแสง + ประกาศเคลียร์
			flash(col:Lerp(Color3.new(1, 1, 1), 0.7), 0.5)
			shockRing(pillar, col, 90)
			sparkBurst(pillar + Vector3.new(0, 40, 0), col, 120, 30)
			sfx("CampUpgrade")
			titleCard("Shrine cleared: " .. elThai .. "!", "The crystal pillar of " .. elThai .. " shines over the biome", col, 1.6)
		end },
		{ HA - 0.25, function() flash(col:Lerp(Color3.new(1, 1, 1), 0.6), 0.55) end },
		{ HA + 0.15, function()
			sparkBurst(home + Vector3.new(0, 3, 0), col, 80, 16)
			shockRing(home, col, 22)
			sfx("Reward", 1.1)
		end },
		{ HA + 0.8, function()
			-- กลางวัน/พลบค่ำ บวกทันที · กลางคืนเก็บไว้นับตอนเช้า (DirectorService:SkipDay) · จำนวนวันตามธาตุ
			-- ตัวคูณมีผลตั้งแต่เช้าถัดไปเสมอ (DirectorService:AddDayMultiplier) — เดิมกลางวันขึ้น "Now day N" ซึ่งไม่ตรง
			local dayText = "Counted in the morning"
			titleCard(string.format("x%d days", d.Mult or d.Days or 1), dayText .. " · " .. name .. " is now living at camp", C.Gold, 1.7)
		end },
		{ HA + 2.6, function() caption("Buff: " .. (d.Buff or "") .. " · Press E on it to ride", C.Text, 1.5) end },
	})
	runShots(DUR, function(t)
		run(t)
		if t < PA then
			-- 1: ลูกสัตว์กระโดดดีใจหมุนตัว กล้องวนต่ำรอบมัน (ภาพเฉพาะเครื่องนี้)
			if pup and pup.Parent and rest then
				local hop = math.abs(math.sin(t * 5.2)) * 2.6
				pup:PivotTo(rest * CFrame.new(0, hop, 0) * CFrame.Angles(0, t * 2.2, 0))
			end
			local ang = math.rad(25) + t * 0.45
			local at = pup and pup.Parent and pup:GetPivot().Position or (cage + Vector3.new(0, 3, 0))
			return cage + Vector3.new(math.cos(ang) * 13, 4.5, math.sin(ang) * 13), at + Vector3.new(0, 0.5, 0), 48, "Free"
		elseif t < PA + 3.1 then
			-- 2: ติดพื้นใกล้เสา มองขึ้น เสาพุ่งผ่านจอ (ประตูศาลเจ้าอยู่ฝั่งแคมป์ ไม่บัง)
			local k = ease((t - PA) / 3.1)
			return pillar + pSide * (46 + 4 * k) + away * 10 + Vector3.new(0, 5 + 6 * k, 0), pillar + Vector3.new(0, 6 + 42 * k, 0), 62, "Rise"
		elseif t < HA then
			-- 3: ถอยออกมุมกว้าง เห็นเสาทั้งแท่งกับลำแสงทะลุฟ้าเหนือป่า
			local k = ease((t - PA - 3.1) / (HA - PA - 3.1))
			return pillar + pSide * (58 + 70 * k) + away * (14 + 20 * k) + Vector3.new(0, 14 + 34 * k, 0), pillar + Vector3.new(0, 44 + 20 * k, 0), 60, "Beam"
		end
		-- 4: ที่บ้าน: ตามตัวลูกสัตว์ที่โตแล้วกำลังดีใจ
		local m = findPet()
		local at = m and m:GetPivot().Position or home
		local k = (t - HA) / (DUR - HA)
		-- กล้องอยู่ด้านหน้าตัวมัน (เห็นหน้า) ค่อยๆ เคลื่อนเข้าใกล้
		local fwd = m and (m:GetPivot().LookVector * Vector3.new(1, 0, 1)) or Vector3.new(0, 0, -1)
		fwd = fwd.Magnitude > 0.1 and fwd.Unit or Vector3.new(0, 0, -1)
		-- สัตว์ตัวอื่นที่ช่วยมาก่อนเดินอยู่แถวนี้: เลือกมุมหน้าที่ไม่มีตัวไหนบัง (เลือกครั้งเดียว ไม่ให้กล้องกระตุก)
		if m and not homeYaw then
			homeYaw = 0
			for _, a in ipairs({ 0, 40, -40, 80, -80 }) do
				local dir = CFrame.Angles(0, math.rad(a), 0):VectorToWorldSpace(fwd)
				local blocked = false
				for _, o2 in ipairs(animalsNear(at, 45, function(x)
					return x ~= m and x:GetAttribute("Pet") == true
				end)) do
					local rel = (o2:GetPivot().Position - at) * Vector3.new(1, 0, 1)
					local along = rel:Dot(dir)
					if along > 0 and along < 24 and (rel - dir * along).Magnitude < 9 then
						blocked = true
					end
				end
				if not blocked then
					homeYaw = a
					break
				end
			end
		end
		fwd = CFrame.Angles(0, math.rad(homeYaw or 0), 0):VectorToWorldSpace(fwd)
		local sd = fwd:Cross(Vector3.new(0, 1, 0))
		return at + fwd * (20 - 7 * k) + sd * (6 - 8 * k) + Vector3.new(0, 5 - 1.5 * k, 0), at + Vector3.new(0, 3, 0), 48, "Home"
	end, function()
		letterbox(false)
		cinemaMode(false)
		if pup and pup.Parent and rest then
			pup:SetAttribute("Cheer", nil)
			pup:PivotTo(rest)
		end
		if pet and pet.Parent then
			pet:SetAttribute("Cheer", nil)
		end
		Cinematics.Cutscene = false
		Cinematics.ShrineCut = false
	end)
end

---------------------------------------------------------------- จอดำตาย
local deathFrame
local function clearDeath(time)
	if not deathFrame then
		return
	end
	local df = deathFrame
	deathFrame = nil
	for _, d in ipairs(df:GetDescendants()) do
		if d:IsA("TextLabel") then
			UIKit.Tween(d, time, { TextTransparency = 1 })
		elseif d:IsA("Frame") then
			UIKit.Tween(d, time, { BackgroundTransparency = 1 })
		end
	end
	task.delay(time + 0.1, function()
		df:Destroy()
	end)
end

-- ตายในรอบ: ไม่เกิดใหม่ -> จอ YOU PERISHED สั้นๆ แล้วไปโหมดดูเพื่อน (DeathClient)
function Cinematics.Died(d)
	if deathFrame then
		deathFrame:Destroy()
	end
	deathFrame = UIKit.Frame(gui, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, ZIndex = 70 })
	local band = UIKit.Frame(deathFrame, { Size = UDim2.new(1, 0, 0, 170), Position = UDim2.new(0, 0, 0.5, -85), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, ZIndex = 71 })
	UIKit.Gradient(band, Color3.new(0, 0, 0), Color3.new(0, 0, 0), 90).Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.2), NumberSequenceKeypoint.new(0.7, 0.2), NumberSequenceKeypoint.new(1, 1),
	})
	local inner = UIKit.Frame(band, { Size = UDim2.fromScale(1, 1), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, ZIndex = 71 })
	UIKit.AutoScale(inner)
	local t = UIKit.Text(inner, {
		Size = UDim2.new(1, 0, 0, 110), Position = UDim2.fromOffset(0, 20), TextXAlignment = Enum.TextXAlignment.Center, Font = UIKit.Fonts.Title,
		TextSize = 96, Text = "YOU PERISHED", TextColor3 = Color3.fromRGB(150, 16, 20), TextTransparency = 1, TextStrokeTransparency = 1, ZIndex = 72,
	})
	local alive = d and d.Alive or 0
	local s = UIKit.Text(inner, {
		Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 124), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 20,
		Text = alive > 0 and string.format("You died... no respawning this run · %d teammates still alive", alive) or "You died... no respawning this run",
		TextColor3 = Color3.fromRGB(200, 170, 160), TextTransparency = 1, ZIndex = 72,
	})
	UIKit.Tween(band, 1.5, { BackgroundTransparency = 0 })
	UIKit.Tween(t, 2.2, { TextTransparency = 0, TextSize = 104 })
	task.delay(1.4, function()
		UIKit.Tween(s, 1, { TextTransparency = 0 })
	end)
	task.delay(3.4, function()
		if alive > 0 then
			clearDeath(0.8)
		end
		if Cinematics.Death then
			Cinematics.Death.StartSpectate(d)
		end
	end)
	player.CharacterAdded:Once(function()
		clearDeath(0.8)
	end)
end

---------------------------------------------------------------- จบเกม
-- ตารางสถิติรายคนของรอบ (RunStats ฝั่งเซิร์ฟเวอร์) ใต้ข้อความจบเกม · แถวเรา = พื้นสว่าง · คนคะแนนสูงสุด = MVP สีทอง
local STAT_COLS = { { "Kills", "Kills" }, { "Damage", "Damage" }, { "Gathered", "Gathered" }, { "Fuel", "Fuel" }, { "Crafts", "Crafted" }, { "Revives", "Revives" } }
local STAT_W, STAT_NAME_W, STAT_COL_W, STAT_ROW_H = 820, 250, 95, 32
local function shortNum(n)
	n = math.floor(tonumber(n) or 0)
	if n >= 100000 then
		return string.format("%dk", math.floor(n / 1000))
	elseif n >= 10000 then
		return string.format("%.1fk", n / 1000)
	end
	return tostring(n)
end
local function statTable(parent, team, top, delay)
	local me = Players.LocalPlayer.UserId
	local tbl = UIKit.Frame(parent, { Size = UDim2.new(0, STAT_W, 0, STAT_ROW_H * (#team + 1)), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, top), BackgroundTransparency = 1, ZIndex = 91 })
	local labels = {}
	local function cell(row, x, w, text, props)
		local p = { Size = UDim2.new(0, w, 0, STAT_ROW_H), Position = UDim2.new(0, x, 0, row * STAT_ROW_H), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 20, Text = text, TextColor3 = C.Text, TextTransparency = 1, ZIndex = 93 }
		for k, v in pairs(props or {}) do
			p[k] = v
		end
		table.insert(labels, UIKit.Text(tbl, p))
	end
	cell(0, 12, STAT_NAME_W - 12, "Player", { TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.GoldDim, TextSize = 18 })
	for i, col in ipairs(STAT_COLS) do
		cell(0, STAT_NAME_W + (i - 1) * STAT_COL_W, STAT_COL_W, col[2], { TextColor3 = C.GoldDim, TextSize = 18 })
	end
	local rows = {}
	for r, s in ipairs(team) do
		if s.UserId == me or s.MVP then
			local bg = UIKit.Frame(tbl, { Name = "StatRow", Size = UDim2.new(1, 0, 0, STAT_ROW_H - 2), Position = UDim2.new(0, 0, 0, r * STAT_ROW_H + 1), BackgroundColor3 = s.MVP and C.Gold or Color3.new(1, 1, 1), BackgroundTransparency = 1, ZIndex = 92 })
			UIKit.Corner(bg, 6)
			table.insert(rows, { bg, s.MVP and 0.82 or 0.88 })
		end
		local col = s.MVP and C.Gold or C.Text
		local name = s.Name or "?"
		if #name > 18 then
			name = string.sub(name, 1, 17) .. "…"
		end
		cell(r, 12, STAT_NAME_W - 12, s.MVP and (name .. "  MVP") or name, { TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = col, Font = UIKit.Fonts.Title })
		for i, c in ipairs(STAT_COLS) do
			cell(r, STAT_NAME_W + (i - 1) * STAT_COL_W, STAT_COL_W, shortNum(s[c[1]]), { TextColor3 = col })
		end
	end
	task.delay(delay, function()
		for _, l in ipairs(labels) do
			UIKit.Tween(l, 1, { TextTransparency = 0 })
		end
		for _, r in ipairs(rows) do
			UIKit.Tween(r[1], 1, { BackgroundTransparency = r[2] })
		end
	end)
end

-- onOK (ไม่บังคับ): หน้าสรุปจบรอบค้างไว้จนผู้เล่นกด OK (ไม่หายเอง) แล้วค่อยเรียก onOK (ส่งกลับล็อบบี้)
function Cinematics.FullScreen(title, lines, color, time, team, onOK)
	title = UIKit.StripIcons(title)
	for i, l in ipairs(lines) do
		lines[i] = UIKit.StripIcons(l)
	end
	if type(team) ~= "table" or #team == 0 then
		team = nil
	end
	local f = UIKit.Frame(gui, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, ZIndex = 90 })
	UIKit.Tween(f, 2, { BackgroundTransparency = 0.15 })
	-- เนื้อหาอยู่ในกล่องกลางจอ (ย่อทั้งกล่องบนมือถือ) · มีตารางสถิติ = กล่องกว้างคงที่ ให้ย่อทั้งชุดพอดีจอ
	local textH = 120 + #lines * 34
	local okH = onOK and 90 or 0
	local boxSize = team and UDim2.new(0, STAT_W, 0, textH + 14 + STAT_ROW_H * (#team + 1) + okH) or UDim2.new(onOK and 0 or 1, onOK and STAT_W or 0, 0, textH + okH)
	local box = UIKit.Frame(f, { Size = boxSize, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, team and 0.5 or 0.45), BackgroundTransparency = 1, ZIndex = 90 })
	if team then
		statTable(box, team, textH + 14, 2.2)
	end
	UIKit.AutoScale(box)
	local t = UIKit.Text(box, {
		Size = UDim2.new(1, 0, 0, 100), Position = UDim2.new(0, 0, 0, 0), TextXAlignment = Enum.TextXAlignment.Center, Font = UIKit.Fonts.Title,
		TextSize = 80, Text = title, TextColor3 = color, TextTransparency = 1, ZIndex = 91,
	})
	UIKit.Tween(t, 2.5, { TextTransparency = 0 })
	for i, line in ipairs(lines) do
		local l = UIKit.Text(box, {
			Size = UDim2.new(1, 0, 0, 30), Position = UDim2.new(0, 0, 0, 76 + i * 34), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 22,
			Text = line, TextColor3 = C.Text, TextTransparency = 1, ZIndex = 91,
		})
		task.delay(1.5 + i * 0.8, function()
			UIKit.Tween(l, 1, { TextTransparency = 0 })
		end)
	end
	local function fadeOut()
		UIKit.Tween(f, 1.5, { BackgroundTransparency = 1 })
		for _, d in ipairs(f:GetDescendants()) do
			if d:IsA("TextLabel") then
				UIKit.Tween(d, 1.2, { TextTransparency = 1 })
			elseif d.Name == "StatRow" then
				UIKit.Tween(d, 1.2, { BackgroundTransparency = 1 })
			end
		end
		task.wait(1.6)
		f:Destroy()
	end
	if onOK then
		-- ปุ่ม OK โผล่หลังตารางขึ้นครบ · กดแล้วเซิร์ฟเวอร์ส่งกลับล็อบบี้ (จอค้างไว้จนวาป)
		local pressed = false
		local ok = UIKit.ColorButton(box, Color3.fromRGB(70, 190, 90), {
			Size = UDim2.fromOffset(240, 58), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Text = "OK", TextSize = 30, ZIndex = 95, Visible = false,
		}, function()
			if pressed then
				return
			end
			pressed = true
			onOK()
		end)
		-- กลับถึงล็อบบี้แล้ว (เซิร์ฟเวอร์เดียวกัน) -> ปิดหน้าสรุป · ย้ายเซิร์ฟเวอร์ = จอหายไปเองตอนวาป
		local conn
		conn = player:GetAttributeChangedSignal("InRun"):Connect(function()
			if not player:GetAttribute("InRun") then
				conn:Disconnect()
				if f.Parent then
					fadeOut()
				end
			end
		end)
		task.delay(3, function()
			ok.Visible = true
			UIKit.Pop(ok)
		end)
		return
	end
	task.delay(time or 12, fadeOut)
end

---------------------------------------------------------------- ประตูกลับบ้าน (หลังรอดครบ 99 คืน · EscapeService)
local ESC_GOLD = Color3.fromRGB(255, 214, 130)
CLEAR_VIEW.Walk = true
CLEAR_VIEW.Pets = true
CLEAR_VIEW.Behind = true

local function campfirePos(fallback)
	local camp = Workspace:FindFirstChild("World") and Workspace.World:FindFirstChild("Sites") and Workspace.World.Sites:FindFirstChild("Camp")
	local core = camp and camp:FindFirstChild("Campfire") and camp.Campfire:FindFirstChild("FireCore", true)
	return core and core.Position or fallback
end

local function hostileNear(pos, radius)
	for _, m in ipairs(animalsNear(pos, radius, function(m)
		local k = m:GetAttribute("Kind")
		return k == "Raid" or k == "Boss" or k == "Stalker" or k == "Wild"
	end)) do
		local h = m:FindFirstChildOfClass("Humanoid")
		if not h or h.Health > 0 then
			return true
		end
	end
	return false
end

-- แผ่นแสงวงกลมกลางซุ้ม (เฉพาะเครื่องนี้): ประตู "ตื่น" สว่างขึ้นตอนฉาก
local function gateGlow(center, normal, gate)
	local d = 16
	if gate then
		local _, s = gate:GetBoundingBox()
		d = math.clamp(math.min(s.Y, math.max(s.X, s.Z)) * 0.72, 8, 30)
	end
	local disc = Instance.new("Part")
	disc.Name = "EscapeGlow"
	disc.Anchored, disc.CanCollide, disc.CanQuery, disc.CanTouch, disc.CastShadow = true, false, false, false, false
	disc.Shape = Enum.PartType.Cylinder
	disc.Material = Enum.Material.Neon
	disc.Color = ESC_GOLD
	disc.Transparency = 1
	disc.Size = Vector3.new(0.4, d * 0.3, d * 0.3)
	disc.CFrame = CFrame.fromMatrix(center, normal, Vector3.yAxis)
	disc.Parent = Workspace
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = ESC_GOLD, 40, 0, false
	light.Parent = disc
	local swirl = Instance.new("ParticleEmitter")
	swirl.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	swirl.Color = ColorSequence.new(ESC_GOLD, Color3.new(1, 1, 1))
	swirl.LightEmission = 1
	swirl.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) })
	swirl.Lifetime = NumberRange.new(1, 2)
	swirl.Speed = NumberRange.new(2, 6)
	swirl.SpreadAngle = Vector2.new(180, 180)
	swirl.Rate = 0
	swirl.Parent = disc
	return {
		Part = disc,
		Wake = function(time)
			TweenService:Create(disc, TweenInfo.new(time or 1.2, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Transparency = 0.55, Size = Vector3.new(0.4, d, d) }):Play()
			TweenService:Create(light, TweenInfo.new(time or 1.2), { Brightness = 2.5 }):Play()
			swirl.Rate = 60
		end,
		Destroy = function()
			disc:Destroy()
		end,
	}
end

-- ซ่อนตัวละครที่เดินทะลุประตูแล้ว (เฉพาะเครื่องนี้) · show = คืน
local function charVisible(char, show)
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") or d:IsA("Decal") then
			d.LocalTransparencyModifier = show and 0 or 1
		end
	end
end

-- ประตูเปิด: ซุ้มทองโผล่ขอบแคมป์ (ฉากสั้น ~6.5 วิ · กำลังสู้อยู่ = แค่ป้าย ไม่ยึดกล้อง)
function Cinematics.EscapeGateOpen(d)
	local center, normal = d.Center, d.Normal
	if typeof(center) ~= "Vector3" or typeof(normal) ~= "Vector3" then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local busy = Cinematics.Cutscene or Cinematics.ShrineCut or player:GetAttribute("Dead") or player:GetAttribute("Downed")
		or (root and hostileNear(root.Position, 80))
	if busy then
		Cinematics.Banner("A PORTAL HOME", "It opened at the edge of camp — vote there to leave, or keep surviving", ESC_GOLD, 4.5, { Size = 64 })
		return
	end
	local DUR = 6.8
	local side = Vector3.yAxis:Cross(normal).Unit
	local glow = gateGlow(center, normal, d.Gate)
	Cinematics.Cutscene = true
	Cinematics.ShrineCut = true
	letterbox(true)
	cinemaMode(true, ESC_GOLD)
	local run = timeline({
		{ 0.35, function()
			flash(ESC_GOLD:Lerp(Color3.new(1, 1, 1), 0.5), 0.5)
			sfx("CampUpgrade")
			glow.Wake(1.4)
			shockRing(Vector3.new(center.X, d.Ground or center.Y, center.Z), ESC_GOLD, 40)
			sparkBurst(center, ESC_GOLD, 90, 18)
		end },
		{ 0.8, function() titleCard("A PORTAL HOME", "The 109th night is over — a way out of the wilds has opened", ESC_GOLD, 2.6) end },
		{ 3.7, function() caption("Gather at the portal and vote — leave together, or stay and keep surviving", C.Text, 2.8) end },
	})
	runShots(DUR, function(t)
		run(t)
		local k = ease(math.clamp(t / DUR, 0, 1))
		return center + normal * (44 - 14 * k) + side * (14 - 6 * k) + Vector3.new(0, 12 - 7 * k, 0), center + Vector3.new(0, 1 - 2 * k, 0), 58, "Reveal"
	end, function()
		letterbox(false)
		cinemaMode(false)
		Cinematics.Cutscene = false
		Cinematics.ShrineCut = false
		task.delay(1.5, glow.Destroy)
	end)
end

-- ปราสาทประภาคารลอยฟ้า (SkyLighthouseService): เกาะลอยลงมาจากฟ้า -> วนรอบเกาะ โคมคริสตัลจุดติด ลำแสงกวาด -> กล้องลงมาที่ประตูดันเจี้ยนบนพื้น
local SKY_TEAL = Color3.fromRGB(90, 235, 255)
-- ฉากเปิดแบบอนิเมะ: ฟ้าแยก วงเวทย์หมุน -> เกาะ (ร่างจำลองในเครื่องนี้) พุ่งลงมาจากฟ้าผ่านวงเวทย์ มีออร่า/ละอองไหลตาม
--   -> หยุดกลางฟ้า แสงวาบ + คลื่นกระแทก (เซิร์ฟเวอร์สร้างเกาะจริงตอนนี้) -> วนรอบเกาะจริง + ป้ายชื่อ -> กล้องลงมาที่ประตูดันเจี้ยน
function Cinematics.SkyLighthouse(d)
	local center, ground, normal, base = d.Center, d.Ground, d.Normal, d.Base
	if typeof(center) ~= "Vector3" or typeof(ground) ~= "Vector3" or typeof(normal) ~= "Vector3" or typeof(base) ~= "Vector3" then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local busy = Cinematics.Cutscene or Cinematics.ShrineCut or player:GetAttribute("Dead") or player:GetAttribute("Downed")
		or (root and hostileNear(root.Position, 80))
	if busy then
		Cinematics.Banner("THE SKY CITADEL", "A floating citadel descended over the Earth wilds — a dungeon gate opened beneath it", SKY_TEAL, 5, { Size = 60 })
		return
	end
	local H = d.Height or 300
	local LAND = d.Land or 5.4
	local floors = d.Floors or { { 0, 1 }, { 42, 0.74 }, { 78, 0.52 }, { 106, 0.32 } }
	local R0 = d.R0 or 112
	local DROP = 950
	local DUR = LAND + 10.5
	local side = Vector3.yAxis:Cross(normal).Unit
	-- ร่างจำลองเกาะ (ชิ้นส่วนธรรมดา: พื้นหิน + หญ้า + เสา + รากหิน + วิหาร) ใช้ตอนพุ่งลงมา (เร็ว + มีออร่า ดูไม่ออกว่าหยาบ)
	local proxy = Instance.new("Model")
	proxy.Name = "SkyProxy"
	local function pp(props)
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		for k, v in pairs(props) do
			p[k] = v
		end
		p.Parent = proxy
		return p
	end
	local up = CFrame.Angles(0, 0, math.pi / 2)
	for i, f in ipairs(floors) do
		local R = R0 * f[2]
		pp({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(14, R * 2, R * 2), CFrame = CFrame.new(base + Vector3.new(0, f[1] - 7, 0)) * up, Color = Color3.fromRGB(96, 92, 98), Material = Enum.Material.Rock })
		pp({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(3, R * 2 - 3, R * 2 - 3), CFrame = CFrame.new(base + Vector3.new(0, f[1] + 0.5, 0)) * up, Color = Color3.fromRGB(96, 156, 70), Material = Enum.Material.Grass })
		local nxt = floors[i + 1]
		if nxt then
			local Rn = R0 * nxt[2]
			local h = nxt[1] - f[1] - 14
			for k = 1, 10 do
				local a = k / 10 * math.pi * 2
				pp({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(h, 4, 4), CFrame = CFrame.new(base + Vector3.new(math.cos(a) * Rn * 0.86, f[1] + h / 2, math.sin(a) * Rn * 0.86)) * up, Color = Color3.fromRGB(240, 236, 228), Material = Enum.Material.Marble })
			end
		end
	end
	for k = 1, 10 do
		local r = R0 * (1 - k / 11) ^ 1.25 + 4
		pp({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(10, r * 2, r * 2), CFrame = CFrame.new(base + Vector3.new(0, -8 - k * 10, 0)) * up, Color = k % 3 == 0 and Color3.fromRGB(70, 74, 86) or Color3.fromRGB(92, 88, 94), Material = Enum.Material.Rock })
	end
	local top = floors[#floors][1]
	pp({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(32, 18, 18), CFrame = CFrame.new(base + Vector3.new(0, top + 18, 0)) * up, Color = Color3.fromRGB(240, 236, 228), Material = Enum.Material.Marble })
	for k = 0, 5 do
		local rr = 6.5 * (1 - k / 6)
		pp({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(4.4, rr * 2, rr * 2), CFrame = CFrame.new(base + Vector3.new(0, top + 36 + k * 4.4, 0)) * up, Color = Color3.fromRGB(64, 120, 210), Material = Enum.Material.Slate })
	end
	local glow = pp({ Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(base + Vector3.new(0, top + 30, 0)), Transparency = 1 })
	local pl = Instance.new("PointLight")
	pl.Color, pl.Range, pl.Brightness = SKY_TEAL, 120, 4
	pl.Parent = glow
	local hl = Instance.new("Highlight")
	hl.FillColor, hl.FillTransparency = SKY_TEAL, 0.82
	hl.OutlineColor, hl.OutlineTransparency = Color3.fromRGB(230, 255, 255), 0.1
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.Parent = proxy
	-- ละอองแสง/ปุยเมฆไหลตามหลังเกาะ (พุ่งขึ้นจากเกาะ = เส้นความเร็ว)
	local tail = pp({ Size = Vector3.new(R0 * 1.6, 6, R0 * 1.6), CFrame = CFrame.new(base + Vector3.new(0, 30, 0)), Transparency = 1 })
	for _, spec in ipairs({
		{ "rbxasset://textures/particles/sparkles_main.dds", 120, { 3, 1 }, { 120, 200 }, SKY_TEAL, 1 },
		{ "rbxasset://textures/particles/smoke_main.dds", 40, { 30, 60 }, { 60, 110 }, Color3.fromRGB(255, 255, 255), 0 },
	}) do
		local e = Instance.new("ParticleEmitter")
		e.Texture = spec[1]
		e.Shape = Enum.ParticleEmitterShape.Box
		e.Rate = spec[2]
		e.Lifetime = NumberRange.new(0.8, 1.4)
		e.Speed = NumberRange.new(spec[4][1], spec[4][2])
		e.EmissionDirection = Enum.NormalId.Top
		e.SpreadAngle = Vector2.new(6, 6)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, spec[3][1]), NumberSequenceKeypoint.new(1, spec[3][2]) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
		e.Color, e.LightEmission = ColorSequence.new(spec[5]), spec[6]
		e.Parent = tail
	end
	proxy.WorldPivot = CFrame.new(base)
	-- วงเวทย์บนฟ้า (2 วง + ซี่แสง) ที่จุดเกาะพุ่งผ่าน
	local circle = Instance.new("Model")
	circle.Name = "SkyCircle"
	local cpos = base + Vector3.new(0, DROP * 0.62, 0)
	local function neon(size, cf, col)
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Size, p.CFrame, p.Color, p.Material = size, cf, col, Enum.Material.Neon
		p.Parent = circle
	end
	for _, ring in ipairs({ { R0 * 1.7, 48, 4, SKY_TEAL }, { R0 * 1.35, 40, 2.4, Color3.fromRGB(220, 255, 255) }, { R0 * 0.9, 32, 2, SKY_TEAL } }) do
		local r, n = ring[1], ring[2]
		for k = 1, n do
			local a = k / n * math.pi * 2
			neon(Vector3.new(ring[3], 1.2, 2 * r * math.sin(math.pi / n) + 1), CFrame.new(cpos + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)) * CFrame.Angles(0, -a, 0), ring[4])
		end
	end
	for k = 1, 12 do
		local a = k / 12 * math.pi * 2
		neon(Vector3.new(R0 * 0.8, 1, 2), CFrame.new(cpos + Vector3.new(math.cos(a) * R0 * 1.3, 0, math.sin(a) * R0 * 1.3)) * CFrame.Angles(0, -a, 0), Color3.fromRGB(200, 250, 255))
	end
	circle.WorldPivot = CFrame.new(cpos)
	circle.Parent = Workspace
	local t0 = os.clock()
	local lift = DROP + 200
	local conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		circle:PivotTo(CFrame.new(cpos) * CFrame.Angles(0, t * 0.6, 0))
		if proxy.Parent then
			if t < 1.4 then
				lift = DROP + 200 -- ยังอยู่เหนือเมฆ (ไม่เห็น)
			else
				local k = math.clamp((t - 1.4) / (LAND - 1.4), 0, 1)
				lift = DROP * (1 - k) ^ 2.6 -- พุ่งลงเร็ว แล้วเบรกนุ่มๆ ก่อนหยุดกลางฟ้า
			end
			proxy:PivotTo(CFrame.new(base + Vector3.new(0, lift, 0)))
		end
	end)
	proxy.Parent = Workspace
	Cinematics.Cutscene = true
	Cinematics.ShrineCut = true
	letterbox(true)
	cinemaMode(true, SKY_TEAL)
	local run = timeline({
		{ 0.15, function()
			flash(Color3.fromRGB(220, 255, 255), 0.5)
			sfx("CampUpgrade", 0.6)
			sparkBurst(cpos, SKY_TEAL, 120, 60)
			shockRing(cpos, Color3.fromRGB(220, 255, 255), R0 * 2.2)
		end },
		{ 0.5, function() caption("The sky is splitting open over the Earth wilds...", C.Text, 2.4) end },
		{ 1.5, function()
			sfx("CampUpgrade", 0.8)
			sparkBurst(cpos, Color3.fromRGB(255, 255, 255), 160, 90)
		end },
		{ LAND, function()
			flash(Color3.new(1, 1, 1), 0.9)
			sfx("CampUpgrade", 1.15)
			if Cinematics.Combat then
				pcall(Cinematics.Combat.Shake, 0.8, 1.1)
			end
			shockRing(base, SKY_TEAL, R0 * 2.6)
			shockRing(base + Vector3.new(0, -40, 0), Color3.fromRGB(255, 255, 255), R0 * 2)
			sparkBurst(base, SKY_TEAL, 160, 70)
		end },
		{ LAND + 0.7, function()
			proxy:Destroy()
			circle:Destroy()
		end },
		{ LAND + 0.8, function() titleCard("THE SKY CITADEL", "A floating citadel descends from the heavens", SKY_TEAL, 2.8) end },
		{ LAND + 6.2, function()
			shockRing(ground, SKY_TEAL, 46)
			sparkBurst(ground + Vector3.new(0, 6, 0), SKY_TEAL, 70, 20)
		end },
		{ LAND + 6.6, function() caption("A dungeon gate opened beneath it — Floor 1 awaits: monsters, crystals and treasure", C.Text, 3.4) end },
	})
	runShots(DUR, function(t)
		run(t)
		if t < 1.6 then
			-- จากพื้นมองขึ้นฟ้า: ฟ้าแยก วงเวทย์ปรากฏ
			return ground + normal * 140 + side * 50 + Vector3.new(0, 40, 0), cpos, 78, "SkyA"
		elseif t < LAND + 0.2 then
			-- กล้องห่างออกมาด้านข้าง จับเกาะที่พุ่งลงมา
			local c = base + Vector3.new(0, lift + 40, 0)
			local k = ease(math.clamp((t - 1.6) / (LAND - 1.4), 0, 1))
			return base + normal * (560 - 120 * k) + side * 160 + Vector3.new(0, 160 + 220 * (1 - k), 0), c, 62, "SkyB"
		elseif t < LAND + 2.2 then
			-- หลังกระแทก: ถอยกล้องออกไกลช้าๆ (ระหว่างนี้ Terrain เกาะจริงส่งมาครบ)
			local k = ease(math.clamp((t - LAND - 0.2) / 2, 0, 1))
			return base + normal * (440 + 120 * k) + side * 160 + Vector3.new(0, 160, 0), base + Vector3.new(0, 40, 0), 62, "SkyB2"
		elseif t < LAND + 6.2 then
			-- วนรอบเกาะจริง
			local k = ease(math.clamp((t - LAND - 2.2) / 4, 0, 1))
			local a = 0.3 + k * 1.1
			local dir = (normal * math.cos(a) + side * math.sin(a))
			return center + dir * (H * 1.1) + Vector3.new(0, H * 0.3, 0), center + Vector3.new(0, H * 0.05, 0), 62, "SkyC"
		end
		-- กล้องลงมาหาประตูบนพื้น
		local k = ease(math.clamp((t - LAND - 6.2) / 4, 0, 1))
		return ground + normal * (90 - 30 * k) + side * (30 - 10 * k) + Vector3.new(0, 80 - 50 * k, 0), ground + Vector3.new(0, 12 + 60 * (1 - k), 0), 62, "SkyD"
	end, function()
		conn:Disconnect()
		if proxy.Parent then
			proxy:Destroy()
		end
		if circle.Parent then
			circle:Destroy()
		end
		letterbox(false)
		cinemaMode(false)
		Cinematics.Cutscene = false
		Cinematics.ShrineCut = false
	end)
end

-- ฉากจบ: ค่ำคืนที่ 99 ผ่านไป -> กองไฟ -> ลูกสัตว์มาส่ง -> ประตูตื่น -> ทุกคนเดินเข้าแสง -> จอสรุป -> กลับล็อบบี้
function Cinematics.Escape(d)
	if Cinematics.EscapeCut then
		return
	end
	local center, normal = d.Center, d.Normal
	if typeof(center) ~= "Vector3" or typeof(normal) ~= "Vector3" then
		return
	end
	Cinematics.EscapeCut = true
	Cinematics.ShrineCut = true
	Cinematics.Cutscene = true
	if Cinematics.Death then
		pcall(Cinematics.Death.StopSpectate)
	end
	clearDeath(0.3)
	local gy = d.Ground or (center.Y - 8)
	local side = Vector3.yAxis:Cross(normal).Unit
	local camp = typeof(d.Camp) == "Vector3" and d.Camp or Vector3.zero
	local fire = campfirePos(camp)
	local g2f = (fire - center) * Vector3.new(1, 0, 1)
	g2f = g2f.Magnitude > 1 and g2f.Unit or normal
	local nights, spirits = tonumber(d.Nights) or 99, tonumber(d.Spirits) or 0
	local glow = gateGlow(center, normal, d.Gate)
	local pets = animalsNear(camp, 400, function(m)
		return m:GetAttribute("Pet") == true
	end)
	for _, m in ipairs(pets) do
		m:SetAttribute("Cheer", true)
	end
	local T_FIRE, T_PETS, T_GATE, T_WALK, T_OUT, DUR = 6.5, 12, 17.5, 21, 29.2, 31
	local total = tonumber(d.Time) or 40
	-- จอดำค่อยๆ เปิด (ซ่อนตอนเซิร์ฟเวอร์ย้ายทุกคนไปยืนหน้าประตู)
	local cover = UIKit.Frame(gui, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0, ZIndex = 80 })
	TweenService:Create(cover, TweenInfo.new(1.8, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { BackgroundTransparency = 1 }):Play()
	letterbox(true)
	cinemaMode(true, ESC_GOLD)
	local gone = {}
	local walking = false
	local function walkIn()
		walking = true
		-- ซุ้มไม่บังทาง (เฉพาะเครื่องนี้: ตัวเราเดินทะลุขอบวงแหวนได้)
		if d.Gate then
			for _, p in ipairs(d.Gate:GetDescendants()) do
				if p:IsA("BasePart") then
					p.CanCollide = false
				end
			end
		end
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if hum and root and not player:GetAttribute("Dead") then
			root.Anchored = false
			-- เดินช้าๆ ตรงเข้าม่าน (เบียดเข้าหากลางวงนิดหน่อย) ทะลุไปอีกฝั่ง · สั่งทุกเฟรม (ระบบวิ่ง/ความเร็วตั้ง WalkSpeed ทับได้)
			local lateral = (root.Position - center):Dot(side) * 0.4
			local goal = Vector3.new(center.X, root.Position.Y, center.Z) - normal * 12 + side * lateral
			local conn
			conn = RunService.Heartbeat:Connect(function()
				if not (root.Parent and hum.Parent) or not Cinematics.EscapeCut then
					conn:Disconnect()
					return
				end
				local to = (goal - root.Position) * Vector3.new(1, 0, 1)
				if to.Magnitude < 1.5 then
					hum:Move(Vector3.zero)
					conn:Disconnect()
					return
				end
				hum.WalkSpeed = 6.5
				hum:Move(to.Unit)
			end)
		end
	end
	local function checkThrough()
		for _, p in ipairs(Players:GetPlayers()) do
			local ch = p.Character
			local r = ch and ch:FindFirstChild("HumanoidRootPart")
			if r and not gone[ch] and (r.Position - center):Dot(normal) < 0.3 and ((r.Position - center) * Vector3.new(1, 0, 1)).Magnitude < 16 then
				gone[ch] = true
				sparkBurst(r.Position + Vector3.new(0, 1, 0), ESC_GOLD, 50, 12)
				sfx("Spirit", 1.25)
				charVisible(ch, false)
			end
		end
	end
	local white
	local run = timeline({
		{ 0.9, function() caption("Night 109 has passed...", C.Text, 2.4) end },
		{ 3.6, function() caption("For the first time, the forest is silent", C.Text, 2.6) end },
		{ T_FIRE + 0.4, function() caption("The campfire that kept you alive burns bright one last time", C.Text, 2.4) end },
		{ T_FIRE + 3, function() caption("Night after night, it held back the dark", C.Text, 2.4) end },
		{ T_PETS + 0.3, function()
			if #pets > 0 then
				caption("The Spirit Pups you rescued gather to say goodbye", C.Text, 2.5)
			else
				caption("Somewhere in the dark, the beasts watch you leave", C.Text, 2.5)
			end
		end },
		{ T_PETS + 3, function()
			if #pets > 0 then
				caption("From now on, they will guard the forest", C.Text, 2.3)
			else
				caption("But tonight, none of them dare to follow", C.Text, 2.3)
			end
		end },
		{ T_GATE - 0.2, function() flash(ESC_GOLD:Lerp(Color3.new(1, 1, 1), 0.6), 0.6) end },
		{ T_GATE, function()
			sfx("CampUpgrade")
			glow.Wake(1.6)
			shockRing(Vector3.new(center.X, gy, center.Z), ESC_GOLD, 46)
			sparkBurst(center, ESC_GOLD, 120, 20)
			if Cinematics.Combat then
				Cinematics.Combat.Shake(0.25, 0.8)
			end
		end },
		{ T_GATE + 0.4, function() titleCard("THE WAY HOME", string.format("%d nights survived", nights), ESC_GOLD, 2.6) end },
		{ T_WALK + 1.2, walkIn },
		{ T_WALK + 0.5, function() caption("Together, you step into the light", C.Text, 3.2) end },
		{ T_WALK + 4.2, function() caption("Home is waiting on the other side", C.Text, 3) end },
		{ T_WALK + 5.5, function()
			local ok, Sound = pcall(require, script.Parent:FindFirstChild("SoundController"))
			if ok and Sound then
				pcall(Sound.Sting, "Victory")
			end
		end },
		{ T_OUT, function()
			-- ถูกดูดเข้าแสง: จอขาวทอง -> ค่อยๆ ดำ -> จอสรุป
			local s = Instance.new("Sound")
			s.SoundId = "rbxassetid://9113077334"
			s.Volume = 0.7
			s.Parent = SoundService
			s:Play()
			game:GetService("Debris"):AddItem(s, 4)
			white = UIKit.Frame(gui, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 0.97, 0.88), BackgroundTransparency = 1, ZIndex = 88 })
			TweenService:Create(white, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { BackgroundTransparency = 0 }):Play()
			TweenService:Create(Workspace.CurrentCamera, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { FieldOfView = 100 }):Play()
		end },
	})
	local function cleanup()
		if not Cinematics.EscapeCut then
			return
		end
		Cinematics.EscapeCut = false
		Cinematics.ShrineCut = false
		Cinematics.Cutscene = false
		letterbox(false)
		cinemaMode(false)
		glow.Destroy()
		for ch in pairs(gone) do
			if ch.Parent then
				charVisible(ch, true)
			end
		end
		for _, m in ipairs(pets) do
			if m.Parent then
				m:SetAttribute("Cheer", nil)
			end
		end
		for _, f in ipairs({ cover, white }) do
			if f and f.Parent then
				UIKit.Tween(f, 1, { BackgroundTransparency = 1 })
				game:GetService("Debris"):AddItem(f, 1.2)
			end
		end
	end
	runShots(DUR, function(t)
		run(t)
		if walking then
			checkThrough()
		end
		if t < T_FIRE then
			-- 1: มุมสูงเหนือแคมป์ ค่อยๆ ลดลงหากองไฟ (ประตูทองอยู่ฉากหลัง)
			local k = ease(t / T_FIRE)
			return fire + g2f * (50 - 12 * k) + side * 10 + Vector3.new(0, 30 - 12 * k, 0), fire:Lerp(center, 0.25) + Vector3.new(0, 2, 0), 55, "Camp"
		elseif t < T_PETS then
			-- 2: วนต่ำรอบกองไฟ
			local a = math.atan2(g2f.Z, g2f.X) + (t - T_FIRE) * 0.32
			return fire + Vector3.new(math.cos(a) * 12, 4, math.sin(a) * 12), fire + Vector3.new(0, 2.2, 0), 50, "Fire"
		elseif t < T_GATE then
			local k = ease((t - T_PETS) / (T_GATE - T_PETS))
			if #pets > 0 then
				-- 3: ลูกสัตว์ธาตุที่ช่วยมา (ตัวโต) ยืนดีใจ
				local at = centroid(pets, camp)
				local fwd = (fire - at) * Vector3.new(1, 0, 1)
				fwd = fwd.Magnitude > 1 and fwd.Unit or g2f
				local sd = fwd:Cross(Vector3.yAxis)
				return at + fwd * (26 - 8 * k) + sd * (8 - 10 * k) + Vector3.new(0, 7 - 2 * k, 0), at + Vector3.new(0, 3, 0), 50, "Pets"
			end
			-- 3 (ไม่มีลูกสัตว์): มองออกไปป่ามืดนอกแคมป์
			return fire + side * (18 + 6 * k) + Vector3.new(0, 6, 0), fire + side * 140 + Vector3.new(0, 10 - 4 * k, 0), 52, "Forest"
		elseif t < T_WALK then
			-- 4: ประตูตื่น: หน้าซุ้ม กล้องยกขึ้นช้าๆ
			local k = ease((t - T_GATE) / (T_WALK - T_GATE))
			return center + normal * (36 - 6 * k) + side * (12 - 4 * k) + Vector3.new(0, -4 + 7 * k, 0), center + Vector3.new(0, 1, 0), 58, "Gate"
		elseif t < T_OUT - 1.2 then
			-- 5: ด้านหลังกลุ่ม ทุกคนเดินเข้าแสง
			local k = (t - T_WALK) / (T_OUT - 1.2 - T_WALK)
			return center + normal * (32 - 10 * k) + side * 3 + Vector3.new(0, 7 - 3 * k, 0), center + Vector3.new(0, -1, 0), 60, "Walk"
		end
		-- 6: กล้องตามเข้าไปในแสง
		local k = easeIn(math.clamp((t - (T_OUT - 1.2)) / (DUR - T_OUT + 1.2), 0, 1))
		return center + normal * (22 - 20 * k) + Vector3.new(0, 4 - 3 * k, 0), center - normal * 20, 62, "Behind"
	end, function()
		-- จอสรุปเรื่อง (บนจอขาว -> ดำ)
		if white and white.Parent then
			TweenService:Create(white, TweenInfo.new(1.4), { BackgroundColor3 = Color3.new(0, 0, 0) }):Play()
		end
		local lines = {
			string.format("You survived %d nights in the wilds and found the way home", nights),
			spirits >= 4 and "All 4 Spirit Pups are free — the forest is at peace again" or string.format("Spirit Pups rescued: %d/4", spirits),
			"The campfire's last embers fade... but your story lives on",
			"Thank you for playing!",
		}
		Cinematics.FullScreen(spirits >= 4 and "THE TRUE ENDING" or "HOME AT LAST", lines, ESC_GOLD, math.max(5, total - DUR - 0.8), d.Team, function()
			Remotes.Get("SummaryOK"):FireServer()
		end)
		task.delay(math.max(5, total - DUR) + 1.5, cleanup)
	end)
	-- กันค้าง: กลับล็อบบี้ในเซิร์ฟนี้ (Studio) / ยังอยู่ที่เดิมนานเกิน -> คืนจอ
	local st = Cinematics.State
	if st then
		local conn
		conn = st:GetAttributeChangedSignal("Phase"):Connect(function()
			if st:GetAttribute("Phase") == "Lobby" then
				conn:Disconnect()
				task.delay(0.5, cleanup)
			end
		end)
	end
	task.delay(total + 25, cleanup)
end

---------------------------------------------------------------- ตัวจัดการ
local ELEMENT_NIGHT_TEXT = {
	Earth = "The whole forest awakens... the beasts of Earth are coming",
	Water = "The waves roar... the beasts of Water rise from the sea",
	Air = "The wind howls... the hunters of the sky swoop down",
	Fire = "The volcano erupts... the fire beasts spread",
	All = "Every element is enraged...",
}

-- กวางกลวงกำลังจะออกล่า (เตือนก่อน ~5 วินาที): ขอบจอมืดเต้นแบบหลอน + ป้ายเตือน (เสียงเล่นจาก SoundController)
--   ห้ามใช้สีแดง: แดง = เจ็บ/เลือดต่ำเท่านั้น (เคยแดงกะพริบทุกคืน ผู้เล่นนึกว่าเลือดจะหมด)
function Cinematics.StalkerWarning(d, combat)
	local holder = UIKit.Frame(gui, { Name = "StalkerVignette", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	local red = Color3.fromRGB(8, 4, 18)
	local specs = {
		{ UDim2.new(1, 0, 0.24, 0), UDim2.fromScale(0, 0), 90 },
		{ UDim2.new(1, 0, 0.24, 0), UDim2.fromScale(0, 0.76), -90 },
		{ UDim2.new(0.16, 0, 1, 0), UDim2.fromScale(0, 0), 0 },
		{ UDim2.new(0.16, 0, 1, 0), UDim2.fromScale(0.84, 0), 180 },
	}
	local edges = {}
	for _, sp in ipairs(specs) do
		local e = UIKit.Frame(holder, { Size = sp[1], Position = sp[2], BackgroundColor3 = red, BackgroundTransparency = 1 })
		local g = Instance.new("UIGradient")
		g.Rotation = sp[3]
		g.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.55, 0.7), NumberSequenceKeypoint.new(1, 1),
		})
		g.Parent = e
		table.insert(edges, e)
	end
	Cinematics.Banner("Something is coming...", "", Color3.fromRGB(255, 70, 60), 2.5, { Size = 50, Y = UIKit.IsPhone() and 0.46 or 0.36 }) -- (0.2 ทับชื่อคืน/การ์ดมุมบนบนจอเตี้ย)
	if combat and combat.Shake then
		combat.Shake(0.12, 0.5)
	end
	task.spawn(function()
		local pulses = math.clamp(math.floor((tonumber(d.In) or 5) / 1.05 + 0.5), 2, 6)
		for _ = 1, pulses do
			for _, e in ipairs(edges) do
				UIKit.Tween(e, 0.35, { BackgroundTransparency = 0.25 })
			end
			task.wait(0.4)
			for _, e in ipairs(edges) do
				UIKit.Tween(e, 0.6, { BackgroundTransparency = 0.7 })
			end
			task.wait(0.65)
		end
		for _, e in ipairs(edges) do
			UIKit.Tween(e, 0.8, { BackgroundTransparency = 1 })
		end
		task.wait(0.9)
		holder:Destroy()
	end)
end

-- ระหว่างฉากศาลเจ้า: งดป้ายใหญ่ของระบบ (ไม่ทับตัวหนังสือในฉาก / แถบดำไม่หดกลางฉาก)
local RAID_BANNER = {
	Animal = { "ANIMAL RAID!", "Animals are attacking the camp", Color3.fromRGB(255, 150, 60) },
	Blood = { "BLOOD MOON!", "Crazed beasts are attacking the camp", Color3.fromRGB(235, 40, 40) },
	Tribe = { "TRIBE RAID!", "The Skull Tribe is attacking the camp", Color3.fromRGB(240, 210, 150) },
	Boss = { "BOSS NIGHT!", "The boss is coming", Color3.fromRGB(200, 110, 255) },
}
-- ป้ายเช้า (DAY X) / พลบค่ำ (DUSK): บอกล่วงหน้าว่าคืนนี้อะไรบุก (เซิร์ฟเวอร์ส่ง d.Raid จาก Nights.RaidKind)
local RAID_TONIGHT = {
	Animal = "Tonight: Animal Raid!",
	Tribe = "Tonight: Skull Tribe Raid!",
	Blood = "Tonight: Blood Moon!",
	Boss = "Tonight: Boss Night!",
}
local RAID_DUSK = {
	Animal = "Animals are coming — back to the campfire!",
	Tribe = "The Skull Tribe is coming — back to the campfire!",
	Blood = "The Blood Moon rises — back to the campfire!",
	Boss = "The boss is coming — back to the campfire!",
}
local QUIET_IN_CUT = { NightStart = true, DayStart = true, Dusk = true, Dawn = true, WaveIncoming = true, CampUpgrade = true, FireOut = true }
function Cinematics.Handle(kind, d, menus, combat)
	Cinematics.Combat = combat
	if Cinematics.ShrineCut and QUIET_IN_CUT[kind] then
		return
	end
	if kind == "NightStart" then
		local color = d.BloodMoon and Color3.fromRGB(220, 40, 40) or (C.Element[d.Element] or C.Gold)
		local title = d.BloodMoon and "BLOOD MOON" or ("NIGHT " .. d.Night)
		-- ข้อความสั้น: บอกแค่ธาตุ/บอส · ไม่มีแถบดำบน-ล่าง (เคยบังปุ่มและแถบของบนมือถือ)
		local sub = "Night of " .. (UIKit.ElementThai[d.Element] or "")
		if type(d.Elements) == "table" and #d.Elements > 0 then
			sub = "Every element attacks at once"
		end
		if d.Boss then
			sub = "The boss is coming"
		end
		local raid = d.Raid and RAID_BANNER[d.Raid]
		if raid then
			-- คืนบุก: ตัวใหญ่กว่าปกติ + บอกว่าคืนที่เท่าไร
			Cinematics.Banner(raid[1], "NIGHT " .. d.Night .. " · " .. (d.Boss and sub or raid[2]), raid[3], 4, { Size = 104, Y = 0.24 })
			combat.Shake(0.5, 1.4)
		else
			Cinematics.Banner(title, sub, color, 3)
			combat.Shake(0.3, 1)
		end
	elseif kind == "DayStart" then
		-- คืนนี้มีบุก: ป้ายเช้าบอกประเภทเลย (สีตามป้ายคืนบุก)
		local tonight = d.Raid and RAID_TONIGHT[d.Raid]
		if tonight then
			Cinematics.Banner("DAY " .. d.Day, tonight, RAID_BANNER[d.Raid][3], 3.5, { Size = 56, Y = 0.22 })
		elseif d.Day > 1 then
			Cinematics.Banner("DAY " .. d.Day, "", C.Gold, 2, { Size = 54, Y = 0.22 })
		else
			Cinematics.Banner("DAY 1", "Keep the fire burning", C.Gold, 3, { Size = 60, Y = 0.22 })
		end
	elseif kind == "Dusk" then
		local tonight = d.Raid and RAID_DUSK[d.Raid]
		Cinematics.Banner("DUSK", tonight or "Return to the campfire", tonight and RAID_BANNER[d.Raid][3] or C.Fire, tonight and 3 or 2.5, { Size = 50, Y = 0.22 })
	elseif kind == "Dawn" then
		-- ไม่มีป้าย DAWN: ซ้ำกับป้าย DAY ที่ขึ้นตามมาทันที
	elseif kind == "WaveIncoming" then
		combat.Shake(0.15, 0.6)
	elseif kind == "BossIntro" then
		task.spawn(function()
			local t0 = os.clock()
			while not (d.Model and d.Model.Parent and (d.Model:FindFirstChild("HumanoidRootPart") or d.Model.PrimaryPart)) and os.clock() - t0 < 3 do
				local animals = Workspace:FindFirstChild("Animals")
				for _, m in ipairs(animals and animals:GetChildren() or {}) do
					if m:GetAttribute("AnimalId") == d.Id and m:GetAttribute("IsBoss") then
						d.Model = m
					end
				end
				task.wait(0.1)
			end
			Cinematics.BossIntro(d)
		end)
	elseif kind == "BossFelled" then
		Cinematics.Banner("BEAST VANQUISHED", "Defeated " .. (d.Thai or "") .. "!", Color3.fromRGB(255, 214, 120), 3.5, { Size = 76 })
	elseif kind == "Died" then
		Cinematics.Died(d)
	elseif kind == "Downed" then
		combat.Shake(0.5, 0.4)
		-- ไม่มีป้าย DOWNED: ข้อความติดจอ "ล้มแล้ว — รอเพื่อนมาช่วย" บอกอยู่แล้ว
	elseif kind == "Revived" then
		Cinematics.Banner("", "You were revived", C.Good, 1.5, { Size = 10, Y = 0.5 })
	elseif kind == "GameOver" then
		clearDeath(0.3)
		if Cinematics.Death then
			Cinematics.Death.StopSpectate()
		end
		local lines = {
			string.format("The whole team fell on night %d", d.Night or 1),
			string.format("Survived %d nights · Your best is %d nights", d.Survived or 0, d.Best or 0),
			"The campfire died out... the forest swallowed everything",
		}
		Cinematics.FullScreen("ALL HAVE PERISHED", lines, Color3.fromRGB(170, 20, 24), 11, d.Team, function()
			Remotes.Get("SummaryOK"):FireServer()
		end)
	elseif kind == "Ending" then
		local tail = d.Continue and "🌀 A portal home will open at camp — vote to leave together, or keep playing endlessly" or ""
		if d.Kind == "True" then
			Cinematics.FullScreen("THE FOUR SPIRITS REUNITE", {
				"All 4 Spirit Pups are back together", "You conquered 109 nights — the true ending", "♦️ +10 Ruby", tail,
			}, Color3.fromRGB(255, 226, 150), 12)
		else
			Cinematics.FullScreen("109 NIGHTS CONQUERED", {
				"You conquered 109 Nights in the Wilds!", string.format("Spirit Pups rescued %d/4 — rescue them all for the true ending", d.Spirits or 0),
				tail,
			}, C.Gold, 12)
		end
	elseif kind == "Purchased" then
		if d.Kind == "Gift" then
			Cinematics.Banner("+" .. tostring(d.Diamonds or 0) .. " Ruby", (d.Name or "A friend") .. " sent you a gift!", Color3.fromRGB(120, 230, 255), 3.5, { Size = 72, Y = 0.3 })
		elseif d.Kind == "Santa" then
			Cinematics.Banner("🎁 +" .. tostring(d.Diamonds or 0) .. " Ruby", "Santa's Gift · Merry Christmas!", Color3.fromRGB(255, 110, 110), 3.5, { Size = 72, Y = 0.3 })
		elseif d.Kind == "TribeGem" then
			Cinematics.Banner("💎 +" .. tostring(d.Diamonds or 0) .. " Ruby", "Tribe Gem Chest · Merry Christmas!", Color3.fromRGB(255, 120, 150), 3.2, { Size = 72, Y = 0.3 })
		elseif d.Kind == "Pack" then
			Cinematics.Banner("♦️ +" .. tostring(d.Diamonds or 0), "Top-up: " .. (d.Name or "Ruby") .. "!", Color3.fromRGB(120, 230, 255), 3, { Size = 72, Y = 0.3 })
		else
			Cinematics.Banner("🎫 " .. (d.Name or "GAME PASS"), "Unlocked", C.Gold, 3, { Size = 64, Y = 0.3 })
		end
	elseif kind == "SpiritFreed" then
		Cinematics.Banner("SPIRIT UNSEALED", "Bring " .. (d.Name or "") .. " back to the campfire", C.Element[d.Element] or C.Gold, 3.5, { Size = 56 })
	elseif kind == "SpiritRescued" then
		if not Cinematics.ShrineCut then -- คนที่ดูฉากจบศาลเจ้าอยู่เห็นข้อความในฉากแล้ว
			Cinematics.Banner("SPIRIT RETURNED", string.format("%s returned to camp (%d/4)", d.Name or "", d.Count or 0), C.Element[d.Element] or C.Gold, 4.5, { Size = 60 })
		end
	elseif kind == "ShrineIntro" then
		Cinematics.ShrineIntro(d)
	elseif kind == "ShrineCleared" then
		Cinematics.ShrineCleared(d)
	elseif kind == "TeamBuff" then
		Cinematics.TeamBuff(d)
	elseif kind == "CampUpgrade" then
		Cinematics.Banner("BONFIRE LV." .. d.Level, "Safe zone expanded", C.Fire, 3, { Size = 54, Y = 0.22 })
	elseif kind == "BenchUpgrade" then
		-- อัปโต๊ะคราฟต์: ค้อนตอก 3 ที (เสียงสูงขึ้นทีละนิด) + ประกายที่โต๊ะ แล้วเสียงพิณอัปเลเวล (SoundController)
		Cinematics.Banner(string.format("CRAFTING BENCH LV.%d", d.Level or 1), "New recipes unlocked", C.Gold, 3, { Size = 54, Y = 0.22 })
		for i = 0, 2 do
			task.delay(i * 0.22, function()
				sfx(i == 2 and "Build" or "Craft", 1 + i * 0.12)
				if typeof(d.Position) == "Vector3" then
					sparkBurst(d.Position + Vector3.new(0, 1.5, 0), Color3.fromRGB(255, 214, 120), 18 + i * 10, 10 + i * 4)
				end
			end)
		end
	elseif kind == "FireOut" then
		Cinematics.Banner("THE FIRE IS OUT", "Add wood, quick", Color3.fromRGB(255, 80, 60), 3, { Size = 56 })
		combat.Shake(0.3, 0.5)
	elseif kind == "OpenCraft" then
		menus.OpenCraft(true) -- กด E ที่โต๊ะคราฟต์ (เซิร์ฟเวอร์ตรวจระยะแล้ว)
	elseif kind == "OpenShop" then
		menus.OpenShop("Diamonds")
	elseif kind == "OpenClasses" then
		menus.OpenShop("Classes")
	elseif kind == "SaveRunOffer" then
		menus.SaveRunOffer(d)
	elseif kind == "OpenTrader" then
		menus.OpenTrader()
	elseif kind == "Teleporting" then
		if d.Back then
			Cinematics.Banner("RETURNING", "Returning to camp...", C.Gold, 8, { Size = 60, Y = 0.62 })
		else
			Cinematics.Banner("DEPARTING", "Traveling...", C.Gold, 6, { Size = 60 })
		end
	elseif kind == "Depart" then
		Cinematics.Banner("INTO THE WILDS", "Survive 109 nights until the portal home opens", C.Gold, 3, { Size = 64 })
	elseif kind == "Shake" then
		combat.Shake(d.Power or 0.5, d.Time or 0.5)
	elseif kind == "Flash" then
		-- วาร์ปผ่านประตูมิติ: จอขาวแวบแล้วจางออก
		local pg = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
		if pg then
			local g = Instance.new("ScreenGui")
			g.IgnoreGuiInset = true
			g.DisplayOrder = 90
			g.ResetOnSpawn = false
			local f = Instance.new("Frame")
			f.Size = UDim2.fromScale(1, 1)
			f.BorderSizePixel = 0
			f.BackgroundColor3 = d.Color or Color3.new(1, 1, 1)
			f.BackgroundTransparency = 0
			f.Parent = g
			g.Parent = pg
			TweenService:Create(f, TweenInfo.new(d.Time or 0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { BackgroundTransparency = 1 }):Play()
			game:GetService("Debris"):AddItem(g, (d.Time or 0.6) + 0.2)
		end
	elseif kind == "Warp" then
		Cinematics.Warp(d)
	elseif kind == "EscapeGateOpen" then
		Cinematics.EscapeGateOpen(d)
	elseif kind == "SkyLighthouse" then
		Cinematics.SkyLighthouse(d)
	elseif kind == "Escape" then
		Cinematics.Escape(d)
	elseif kind == "StalkerWarning" then
		Cinematics.StalkerWarning(d, combat)
	end
end

---------------------------------------------------------------- วาร์ปผ่านประตูมิติ
-- In : ถูกดูดเข้าม่าน — มุมกล้องยืด, เส้นแสงพุ่งเข้ากลางจอ, จอค่อยๆ เป็นสีธาตุ, วงวน VFX ที่ตัว, เสียงลมหวีด
-- Out: โผล่ปลายทาง — สีจางออก, มุมกล้องเด้งกลับ, วงแสงระเบิดรอบตัว
local warpGui
function Cinematics.Warp(d)
	local col = d.Color or Color3.fromRGB(200, 230, 255)
	local cam = Workspace.CurrentCamera
	local pg = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local char = Players.LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local okV, VFXLib = pcall(require, script.Parent:WaitForChild("VFXLib"))
	local function burst()
		if okV and root then
			pcall(VFXLib.Play, "VFXPack/Anime/Portal-Enter-01", CFrame.new(root.Position) * CFrame.Angles(0, 0, 0), { Scale = 1.4, Duration = 0.8, Tint = col })
		end
	end
	if d.Phase == "In" then
		if warpGui then
			warpGui:Destroy()
		end
		local s = Instance.new("Sound")
		s.SoundId = "rbxassetid://9113077334"
		s.Volume = 0.7
		s.Parent = SoundService
		s:Play()
		game:GetService("Debris"):AddItem(s, 4)
		burst()
		Cinematics.WarpFov = Cinematics.WarpFov or cam.FieldOfView
		TweenService:Create(cam, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { FieldOfView = 115 }):Play()
		if not pg then
			return
		end
		local g = Instance.new("ScreenGui")
		g.Name = "ASWarp"
		g.IgnoreGuiInset = true
		g.DisplayOrder = 90
		g.ResetOnSpawn = false
		g.Parent = pg
		warpGui = g
		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.Size = UDim2.fromScale(1, 1)
		fill.BorderSizePixel = 0
		fill.BackgroundColor3 = col:Lerp(Color3.new(1, 1, 1), 0.35)
		fill.BackgroundTransparency = 1
		fill.ZIndex = 2
		fill.Parent = g
		TweenService:Create(fill, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { BackgroundTransparency = 0 }):Play()
		-- เส้นแสงพุ่งเข้าหากลางจอ (เหมือนถูกดูดเข้าอุโมงค์)
		for i = 1, 28 do
			local a = (i / 28) * 360 + math.random(-6, 6)
			local line = Instance.new("Frame")
			line.AnchorPoint = Vector2.new(0.5, 0.5)
			line.Position = UDim2.fromScale(0.5, 0.5)
			line.Size = UDim2.fromOffset(math.random(80, 200), math.random(2, 5))
			line.Rotation = a
			line.BorderSizePixel = 0
			line.BackgroundColor3 = Color3.new(1, 1, 1):Lerp(col, 0.3)
			line.BackgroundTransparency = 0.2
			line.Parent = g
			local r = math.rad(a)
			local far = UDim2.new(0.5, math.cos(r) * 900, 0.5, math.sin(r) * 900)
			local near = UDim2.new(0.5, math.cos(r) * 60, 0.5, math.sin(r) * 60)
			line.Position = far
			TweenService:Create(line, TweenInfo.new(0.45 + math.random() * 0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{ Position = near, BackgroundTransparency = 0.9, Size = UDim2.fromOffset(line.Size.X.Offset * 0.3, line.Size.Y.Offset) }):Play()
		end
		game:GetService("Debris"):AddItem(g, 3)
	else
		task.delay(0.08, burst)
		TweenService:Create(cam, TweenInfo.new(0.8, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { FieldOfView = Cinematics.WarpFov or 70 }):Play()
		Cinematics.WarpFov = nil
		local g = warpGui
		warpGui = nil
		if g and g.Parent then
			for _, c in ipairs(g:GetChildren()) do
				if c:IsA("Frame") and c.Name ~= "Fill" then
					c:Destroy()
				end
			end
			local fill = g:FindFirstChild("Fill")
			if fill then
				fill.BackgroundTransparency = 0
				TweenService:Create(fill, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
			end
			game:GetService("Debris"):AddItem(g, 0.9)
		end
	end
end

function Cinematics.Init(state)
	Cinematics.State = state
	-- โหลดอนุสาวรีย์ลูกสัตว์ธาตุไว้ล่วงหน้า (เมช/เท็กซ์เจอร์ใหญ่): ไม่งั้นช่วยลูกสัตว์ครั้งแรก เสาผุด 3 วิแต่โมเดลยังโหลดไม่เสร็จ = เห็นแค่ประกาย
	task.spawn(function()
		local assets = ReplicatedStorage:WaitForChild("Assets", 60)
		if assets then
			assets:WaitForChild("Props", 60)
		end
		preloadMonument()
	end)
	gui = UIKit.Screen("Cinematics", 40, true)
	Cinematics.Gui = gui
	-- หน้าโหลดเสมอตอนเข้าเกม (ปิดเองเมื่อโหลดทุกอย่างครบ) · ลงแมพ = หน้าโหลดเดินทาง
	local testing = ReplicatedStorage:FindFirstChild("ASAutoTest") ~= nil -- เทสต์อัตโนมัติ: ไม่บังจอ
	if not testing then
		Cinematics.Loading(state)
	else
		task.defer(function()
			if Cinematics.OnLoaded then
				Cinematics.OnLoaded()
			end
		end)
	end
	player:GetAttributeChangedSignal("InRun"):Connect(function()
		if player:GetAttribute("InRun") and not Cinematics.IsLoading and not testing then
			Cinematics.Travel()
		end
	end)
end

-- ใช้ทดสอบหน้าตาหน้าโหลด (tests/ASLobbyProbe)
Cinematics.PreviewLoading = function(title, subtitle)
	return loadingScreen(title, subtitle)
end

return Cinematics
