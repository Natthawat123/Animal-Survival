--[[
	GuideUI — ภารกิจนำทางผู้เล่นใหม่ + คำแนะนำครั้งแรกตามสถานการณ์ (เซิร์ฟเวอร์: GuideService)
	  1) การ์ดภารกิจใต้เข็มทิศกลางบน: "TUTORIAL 2/5" + หัวข้อ + วิธีทำ · ปุ่ม ✖ ข้าม
	     ลูกศรนำทาง: เส้นแสงจากเท้าไปเป้าหมาย + ป้ายลอย ▼ ระยะ (ต้นไม้ใกล้สุด / ไม้บนพื้น / กองไฟ / โต๊ะคราฟต์)
	     ทำขั้นเสร็จ (GuideStep เปลี่ยน) = การ์ดกระพริบเขียว ✔ + เสียงติ๊ง · จบครบ = แบนเนอร์
	  2) คำแนะนำเด้งครั้งแรกที่เจอสถานการณ์ (ใกล้ค่ำ/กลางคืน/เลือดน้อย/หิว/ไฟใกล้ดับ/เพื่อนล้ม/ล้มเอง/หมู่บ้านชนเผ่า/บอส)
	     เห็นแล้วแจ้งเซิร์ฟเวอร์จำไว้ (GuideHints) ไม่เด้งซ้ำทุกรอบ
]]

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Config = require(Shared.Config)
local UIKit = require(script.Parent.UIKit)

local GuideUI = {}
local LP = Players.LocalPlayer
local C = UIKit.Colors

local STEPS = {
	{ Icon = "🪓", Title = "Chop a tree", Text = "Follow the arrow to a tree and hit it with your axe", Target = "Tree" },
	{ Icon = "🎒", Title = "Pick up the wood", Text = "Walk to the wood on the ground and press E (or tap the card) to put it in your sack", Target = "Wood" },
	{ Icon = "🔥", Title = "Feed the campfire", Text = "Go back to the campfire and hold E to throw the wood in. The fire keeps you safe at night", Target = "Fire" },
	{ Icon = "🔨", Title = "Craft at the bench", Text = "Go to the crafting bench, press C (or tap Craft) and make something", Target = "Bench" },
	{ Icon = "🌙", Title = "Survive the night", Text = "When night falls, stay near the campfire and fight off the beasts until morning", Target = "Fire" },
}

-- คำแนะนำครั้งแรก: Key -> ข้อความ (เงื่อนไขอยู่ใน checkHints)
local HINTS = {
	Dusk = "🌆 Night is coming soon — head back to the campfire!",
	Night = "🌙 Night has fallen! Beasts will raid your camp — stay in the firelight and fight back",
	LowHp = "❤️ Low health! Eat food to heal, or back off from the fight",
	Hunger = "🍖 You're getting hungry — eat berries or cooked meat",
	Fuel = "🔥 The campfire is burning low — throw in more wood or coal!",
	MateDown = "🆘 A teammate is down! Go to them and revive them with a bandage",
	SelfDown = "💫 You're down! Wait for a teammate to revive you",
	Tribe = "🏹 Tribe village ahead! Watch out for traps and ambushes",
	Boss = "👹 A boss is near! It's much stronger — bring your team",
}

local state
local gui, card, iconL, headL, titleL, textL, flash
local hintCard, hintL
local beamPart, beam, a0, a1, marker, distL
local curStep = 0
local seen = {}
local hintQueue, hintBusy = {}, false

local function ping(pitch)
	local s = Instance.new("Sound")
	s.SoundId = "rbxasset://sounds/electronicpingshort.wav"
	s.Volume = 0.6
	s.PlaybackSpeed = pitch or 1
	s.Parent = SoundService
	s:Play()
	s.Ended:Connect(function()
		s:Destroy()
	end)
end

---------------------------------------------------------------- เป้าหมายของลูกศร
local function root()
	local char = LP.Character
	return char and char:FindFirstChild("HumanoidRootPart")
end

local function posOf(inst)
	if inst:IsA("Model") then
		return inst:GetPivot().Position
	elseif inst:IsA("BasePart") then
		return inst.Position
	end
end

local function nearestTree(from)
	local best, bestD
	for _, node in ipairs(CollectionService:GetTagged("ResourceNode")) do
		if node:GetAttribute("Node") == "Tree" and not node:GetAttribute("Depleted") and (node:GetAttribute("Yield") or "Wood") == "Wood" then
			local p = posOf(node)
			if p then
				local d = (p - from).Magnitude
				if d < 400 and (not bestD or d < bestD) then
					best, bestD = p, d
				end
			end
		end
	end
	return best
end

local function nearestWood(from)
	local folder = Workspace:FindFirstChild("Drops")
	local best, bestD
	for _, m in ipairs(folder and folder:GetChildren() or {}) do
		if m:GetAttribute("ItemId") == "Wood" then
			local p = posOf(m)
			if p then
				local d = (p - from).Magnitude
				if d < 160 and (not bestD or d < bestD) then
					best, bestD = p, d
				end
			end
		end
	end
	return best
end

local function targetFor(step, from)
	local s = STEPS[step]
	if not s then
		return nil
	end
	if s.Target == "Tree" then
		return nearestTree(from)
	elseif s.Target == "Wood" then
		return nearestWood(from) or nearestTree(from) -- ยังไม่มีไม้ตก = ตัดต้นต่อจนล้ม
	elseif s.Target == "Fire" then
		return state:GetAttribute("CampPos")
	elseif s.Target == "Bench" then
		return state:GetAttribute("BenchPos") or state:GetAttribute("CampPos")
	end
end

---------------------------------------------------------------- UI
local function build()
	gui = UIKit.Screen("Guide", 6)
	card = UIKit.Frame(gui, {
		Name = "GuideCard", Size = UDim2.fromOffset(440, 92), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 140),
		BackgroundColor3 = Color3.fromRGB(26, 20, 44), BackgroundTransparency = 0.12, Visible = false,
	})
	UIKit.Corner(card, 14)
	UIKit.Stroke(card, C.Gold, 2, 0.15)
	UIKit.AutoScale(card, { w = 440, h = 92, maxW = 0.46, phoneMaxW = 0.5, maxH = 0.2, phoneMul = 0.9 })
	local iconBg = UIKit.Frame(card, { Size = UDim2.fromOffset(70, 70), Position = UDim2.fromOffset(11, 11), BackgroundColor3 = Color3.fromRGB(70, 40, 120) })
	UIKit.Corner(iconBg, 33)
	UIKit.Stroke(iconBg, C.Gold, 1.5, 0.2)
	iconL = UIKit.Text(iconBg, { Size = UDim2.fromScale(0.8, 0.8), Position = UDim2.fromScale(0.1, 0.1), TextScaled = true, TextXAlignment = Enum.TextXAlignment.Center, Text = "🪓" })
	headL = UIKit.Text(card, { Size = UDim2.new(1, -140, 0, 18), Position = UDim2.fromOffset(92, 7), TextSize = 15, Font = UIKit.Fonts.Title, TextColor3 = C.Gold, Text = "TUTORIAL 1/5" })
	titleL = UIKit.Text(card, { Size = UDim2.new(1, -110, 0, 26), Position = UDim2.fromOffset(92, 24), TextSize = 24, Font = UIKit.Fonts.Title, Text = "" })
	textL = UIKit.Text(card, {
		Size = UDim2.new(1, -104, 0, 38), Position = UDim2.fromOffset(92, 51), TextSize = 17, Font = UIKit.Fonts.Bold, TextColor3 = Color3.fromRGB(226, 220, 244),
		TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Text = "",
	})
	flash = UIKit.Frame(card, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(80, 220, 110), BackgroundTransparency = 1, ZIndex = 5 })
	UIKit.Corner(flash, 14)
	local skip = Instance.new("TextButton")
	skip.Name = "Skip"
	skip.Size = UDim2.fromOffset(30, 30)
	skip.AnchorPoint = Vector2.new(1, 0)
	skip.Position = UDim2.new(1, -6, 0, 6)
	skip.BackgroundColor3 = Color3.fromRGB(60, 50, 80)
	skip.Text = "✖"
	skip.TextColor3 = C.TextDim
	skip.TextSize = 16
	skip.Font = UIKit.Fonts.Bold
	skip.AutoButtonColor = true
	skip.ZIndex = 6
	skip.Parent = card
	UIKit.Corner(skip, 13)
	UIKit.EnsureTouchSize(skip, 40)
	skip.Activated:Connect(function()
		Remotes.Get("GuideAction"):FireServer("skip")
		card.Visible = false
	end)

	-- การ์ดคำแนะนำ (เด้งกลางจอค่อนบน)
	hintCard = UIKit.Frame(gui, {
		Name = "HintCard", Size = UDim2.fromOffset(520, 64), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.3, 0),
		BackgroundColor3 = Color3.fromRGB(20, 18, 34), BackgroundTransparency = 0.1, Visible = false,
	})
	UIKit.Corner(hintCard, 14)
	UIKit.Stroke(hintCard, Color3.fromRGB(120, 200, 255), 2, 0.15)
	UIKit.AutoScale(hintCard, { w = 520, h = 64, maxW = 0.6, phoneMaxW = 0.55, maxH = 0.16, phoneMul = 0.9 })
	hintL = UIKit.Text(hintCard, {
		Size = UDim2.new(1, -28, 1, -12), Position = UDim2.fromOffset(14, 6), TextSize = 19, Font = UIKit.Fonts.Bold,
		TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, Text = "",
	})

	-- ลูกศรนำทาง (ของเฉพาะเครื่องนี้)
	beamPart = Instance.new("Part")
	beamPart.Name = "GuideTarget"
	beamPart.Anchored, beamPart.CanCollide, beamPart.CanQuery, beamPart.CanTouch = true, false, false, false
	beamPart.Transparency = 1
	beamPart.Size = Vector3.new(1, 1, 1)
	a1 = Instance.new("Attachment")
	a1.Parent = beamPart
	a0 = Instance.new("Attachment")
	a0.Name = "GuideFrom"
	beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a0, a1
	beam.FaceCamera = true
	beam.Width0, beam.Width1 = 0.5, 0.9
	beam.LightEmission = 1
	beam.Segments = 1
	beam.Color = ColorSequence.new(Color3.fromRGB(255, 220, 90), Color3.fromRGB(190, 120, 255))
	beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.85), NumberSequenceKeypoint.new(0.25, 0.35), NumberSequenceKeypoint.new(1, 0.15) })
	beam.Parent = beamPart
	marker = Instance.new("BillboardGui")
	marker.Name = "GuideMarker"
	marker.AlwaysOnTop = true
	marker.Size = UDim2.fromOffset(90, 74)
	marker.StudsOffsetWorldSpace = Vector3.new(0, 7, 0)
	marker.LightInfluence = 0
	marker.Adornee = beamPart
	local arrow = UIKit.Text(marker, { Name = "Arrow", Size = UDim2.new(1, 0, 0, 46), TextSize = 42, Font = UIKit.Fonts.Title, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.Gold, Text = "▼" })
	distL = UIKit.Text(marker, { Size = UDim2.new(1, 0, 0, 24), Position = UDim2.fromOffset(0, 46), TextSize = 20, Font = UIKit.Fonts.Title, TextXAlignment = Enum.TextXAlignment.Center, Text = "" })
	marker.Parent = gui
	task.spawn(function()
		while gui.Parent do
			arrow.Position = UDim2.fromOffset(0, math.sin(os.clock() * 5) * 5)
			task.wait(1 / 30)
		end
	end)
end

-- การ์ดอยู่ใต้กรอบกลางบนของ HUD (เข็มทิศ + แถบบอส) เสมอ ไม่ทับกัน
local function placeCard()
	local hud = LP.PlayerGui:FindFirstChild("HUD")
	local top = hud and hud:FindFirstChild("TopBar")
	if top and top.AbsoluteSize.Y > 0 then
		-- ขอบล่างของของที่มองเห็นจริงในกรอบ (เข็มทิศ/แถบเวลา/แถบบอส ยื่นเลยกรอบลงมา)
		local bottom = top.AbsolutePosition.Y + top.AbsoluteSize.Y
		for _, d in ipairs(top:GetDescendants()) do
			if d:IsA("GuiObject") and d.Visible and d.AbsoluteSize.Y > 2 then
				local shown, p = true, d.Parent
				while p and p ~= top do
					if p:IsA("GuiObject") and not p.Visible then
						shown = false
						break
					end
					p = p.Parent
				end
				if shown then
					bottom = math.max(bottom, d.AbsolutePosition.Y + d.AbsoluteSize.Y)
				end
			end
		end
		-- AbsolutePosition นับจากใต้แถบเมนู Roblox -> แปลงเป็นพิกัดใน ScreenGui ของการ์ด
		card.Position = UDim2.new(0.5, 0, 0, bottom - gui.AbsolutePosition.Y + 6)
	end
end

local function showStep(step)
	local s = STEPS[step]
	if not s then
		card.Visible = false
		return
	end
	iconL.Text = s.Icon
	headL.Text = string.format("TUTORIAL %d/%d", step, #STEPS)
	titleL.Text = s.Title
	textL.Text = s.Text
	if not card.Visible then
		card.Visible = true
		UIKit.Pop(card)
	end
end

local function onStep()
	local step = LP:GetAttribute("GuideStep") or 0
	local prev = curStep
	curStep = step
	if step > 0 and prev > 0 and step == prev + 1 then
		-- ทำขั้นเสร็จ: กระพริบเขียว ✔ แล้วค่อยเปลี่ยนเป็นขั้นถัดไป
		ping(1.2)
		titleL.Text = "✔ " .. titleL.Text
		flash.BackgroundTransparency = 0.35
		UIKit.Tween(flash, 0.7, { BackgroundTransparency = 1 })
		task.delay(0.8, function()
			if curStep == step then
				showStep(step)
				UIKit.Pop(card)
			end
		end)
	elseif step > 0 then
		showStep(step)
	else
		card.Visible = false
	end
end

local function onDone()
	ping(1.4)
	card.Visible = false
	local ok, Cin = pcall(require, script.Parent.Cinematics)
	if ok and Cin and Cin.Banner then
		Cin.Banner("TUTORIAL COMPLETE!", "Now survive all 109 nights!", C.Gold, 4)
	end
end

---------------------------------------------------------------- คำแนะนำครั้งแรก
local function readSeen()
	local ok, t = pcall(HttpService.JSONDecode, HttpService, LP:GetAttribute("GuideHints") or "{}")
	if ok and type(t) == "table" then
		for k, v in pairs(t) do
			if v then
				seen[k] = true
			end
		end
	end
end

local function runHints()
	if hintBusy then
		return
	end
	hintBusy = true
	task.spawn(function()
		while #hintQueue > 0 do
			local key = table.remove(hintQueue, 1)
			hintL.Text = HINTS[key]
			hintCard.Visible = true
			UIKit.Pop(hintCard)
			ping(0.9)
			task.wait(7)
			hintCard.Visible = false
			task.wait(0.6)
		end
		hintBusy = false
	end)
end

local function hint(key)
	if seen[key] or not HINTS[key] then
		return
	end
	seen[key] = true
	Remotes.Get("GuideAction"):FireServer("hint", key)
	table.insert(hintQueue, key)
	runHints()
end
GuideUI.Hint = hint

local function nearModel(folder, from, radius, test)
	for _, m in ipairs(folder and folder:GetChildren() or {}) do
		if m:IsA("Model") and test(m) then
			local ok, p = pcall(m.GetPivot, m)
			if ok and (p.Position - from).Magnitude < radius then
				return true
			end
		end
	end
	return false
end

local function checkHints()
	if not LP:GetAttribute("InRun") then
		return
	end
	local phase = state:GetAttribute("Phase")
	if phase == "Dusk" then
		hint("Dusk")
	elseif phase == "Night" and curStep ~= 5 then -- ขั้นที่ 5 ของไกด์สอนเรื่องกลางคืนอยู่แล้ว
		hint("Night")
	end
	local char = LP.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if LP:GetAttribute("Downed") then
		hint("SelfDown")
	elseif hum and hum.Health > 0 and hum.Health < hum.MaxHealth * 0.35 then
		hint("LowHp")
	end
	local h = LP:GetAttribute("Hunger")
	if h and h < (Config.HungerMax or 100) * 0.3 then
		hint("Hunger")
	end
	local fuel, maxFuel = state:GetAttribute("CampFuel"), state:GetAttribute("CampMaxFuel")
	if fuel and maxFuel and maxFuel > 0 and fuel > 0 and fuel < maxFuel * 0.2 then
		hint("Fuel")
	end
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LP and p:GetAttribute("Downed") and p:GetAttribute("InRun") then
			hint("MateDown")
			break
		end
	end
	local r = root()
	if r then
		local animals = Workspace:FindFirstChild("Animals")
		if not seen.Boss and nearModel(animals, r.Position, 170, function(m)
			return m:GetAttribute("IsBoss") == true
		end) then
			hint("Boss")
		end
		if not seen.Tribe and nearModel(animals, r.Position, 100, function(m)
			return m:GetAttribute("Kind") == "Village"
		end) then
			hint("Tribe")
		end
	end
end

---------------------------------------------------------------- ลูป
local function updateArrow()
	local r = root()
	local step = curStep
	if step <= 0 or not card.Visible or not r then
		beamPart.Parent = nil
		marker.Enabled = false
		return
	end
	if a0.Parent ~= r then
		a0.Parent = r
		a0.Position = Vector3.new(0, -2.2, 0)
	end
	local target = targetFor(step, r.Position)
	if not target then
		beamPart.Parent = nil
		marker.Enabled = false
		return
	end
	beamPart.Position = target + Vector3.new(0, 1, 0)
	beamPart.Parent = Workspace.CurrentCamera
	local d = (target - r.Position) * Vector3.new(1, 0, 1)
	local dist = d.Magnitude
	beam.Enabled = dist > 9
	marker.Enabled = dist > 6
	distL.Text = string.format("%dm", math.floor(dist / 3.5 + 0.5)) -- 1 เมตร ~ 3.5 stud (ขนาดตัวละคร)
end

function GuideUI.Init()
	state = ReplicatedStorage:WaitForChild("GameState")
	build()
	LP:GetAttributeChangedSignal("GuideStep"):Connect(onStep)
	LP:GetAttributeChangedSignal("GuideDoneAt"):Connect(onDone)
	LP:GetAttributeChangedSignal("GuideHints"):Connect(readSeen)
	readSeen()
	curStep = LP:GetAttribute("GuideStep") or 0
	if curStep > 0 then
		showStep(curStep)
	end
	task.spawn(function()
		while gui.Parent do
			pcall(placeCard)
			pcall(updateArrow)
			pcall(checkHints)
			task.wait(0.5)
		end
	end)
end

return GuideUI
