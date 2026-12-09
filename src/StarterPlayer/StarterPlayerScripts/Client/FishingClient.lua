--[[
	FishingClient — เบ็ดตกปลา ฝั่งผู้เล่น (CombatClient ส่งการคลิกตอนถือเบ็ดมาที่ Activate)
	  คลิก/แตะน้ำ (หรือมีน้ำอยู่ข้างหน้า) = เหวี่ยงเบ็ด: ทุ่นลอย + สายเบ็ด (Beam จากปลายคัน)
	  ปลากินเหยื่อ = ทุ่นจม + "!" เหนือทุ่น -> คลิก/แตะอีกที = ดึงขึ้น (FishingService ตัดสินว่าได้ปลาไหม)
	  เก็บเบ็ด / เดินห่างทุ่นเกิน 70 stud = ยกเลิก
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local SwingAnim = require(script.Parent.SwingAnim)

local FishingClient = {}
local player = Players.LocalPlayer

local CAST_RANGE = 46
local hud
local state = "idle" -- idle | wait | bite | reel
local bobber, line, mark, rodTool, conn
local castAt = 0

local function notify(text, kind)
	if hud and hud.Notify then
		hud.Notify(text, kind or "Info")
	end
end

local function cleanup()
	state = "idle"
	if conn then
		conn:Disconnect()
		conn = nil
	end
	if bobber then
		bobber:Destroy()
		bobber = nil
	end
	line, mark, rodTool = nil, nil, nil
end

local function waterParams()
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Include
	p.FilterDescendantsInstances = { Workspace.Terrain }
	p.IgnoreWater = false
	return p
end

-- ผิวน้ำใต้จุด (ยิงลงจากด้านบน)
local function waterBelow(pos)
	local res = Workspace:Raycast(pos + Vector3.new(0, 25, 0), Vector3.new(0, -60, 0), waterParams())
	return res and res.Material == Enum.Material.Water and res.Position or nil
end

-- หาจุดเหวี่ยงเบ็ด: จุดที่เล็ง (เมาส์/นิ้ว) ถ้าเป็นน้ำในระยะ · ไม่งั้นหาน้ำตรงหน้าตัวละคร
local function findTarget(root)
	local cam = Workspace.CurrentCamera
	local m = UserInputService:GetMouseLocation()
	local ray = cam:ViewportPointToRay(m.X, m.Y)
	local res = Workspace:Raycast(ray.Origin, ray.Direction * 300, waterParams())
	if res and res.Material == Enum.Material.Water then
		local flat = (res.Position - root.Position) * Vector3.new(1, 0, 1)
		if flat.Magnitude <= CAST_RANGE then
			return res.Position
		end
	end
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = look.Magnitude > 0.01 and look.Unit or Vector3.new(0, 0, -1)
	for d = 10, CAST_RANGE, 4 do
		local p = waterBelow(root.Position + look * d)
		if p then
			return p
		end
	end
	return nil
end

local function makeBobber(pos, tool)
	local m = Instance.new("Model")
	m.Name = "FishingBobber"
	local b = Instance.new("Part")
	b.Name = "Bobber"
	b.Shape = Enum.PartType.Ball
	b.Size = Vector3.new(1, 1, 1)
	b.Color = Color3.fromRGB(220, 50, 40)
	b.Material = Enum.Material.SmoothPlastic
	b.Anchored, b.CanCollide, b.CanQuery, b.CanTouch = true, false, false, false
	b.CFrame = CFrame.new(pos)
	b.Parent = m
	local top = Instance.new("Part")
	top.Shape = Enum.PartType.Ball
	top.Size = Vector3.new(0.6, 0.6, 0.6)
	top.Color = Color3.fromRGB(245, 245, 245)
	top.Material = Enum.Material.SmoothPlastic
	top.Anchored, top.CanCollide, top.CanQuery, top.CanTouch = true, false, false, false
	top.CFrame = CFrame.new(pos + Vector3.new(0, 0.5, 0))
	top.Parent = m
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, 0.3, 0)
	a1.Parent = b
	local a0 = tool:FindFirstChild("RodTip", true)
	if a0 then
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = a0, a1
		beam.Width0, beam.Width1 = 0.05, 0.05
		beam.Color = ColorSequence.new(Color3.fromRGB(235, 235, 235))
		beam.Transparency = NumberSequence.new(0.15)
		beam.CurveSize0 = -2 -- สายหย่อนลง
		beam.FaceCamera = true
		beam.Segments = 12
		beam.Parent = b
		line = beam
	end
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(60, 60)
	gui.StudsOffset = Vector3.new(0, 2.6, 0)
	gui.AlwaysOnTop = true
	gui.Enabled = false
	gui.Parent = b
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = "!"
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = Color3.fromRGB(255, 220, 60)
	t:SetAttribute("NoTranslate", true)
	local s = Instance.new("UIStroke")
	s.Thickness = 3
	s.Color = Color3.fromRGB(80, 30, 10)
	s.Parent = t
	t.Parent = gui
	mark = gui
	m.Parent = Workspace
	return m, b, top
end

local function cast(tool)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local target = findTarget(root)
	if not target then
		notify("Aim at water nearby to cast your line", "Info")
		return
	end
	cleanup()
	SwingAnim.Play(player, "FishingRod")
	state = "wait"
	rodTool = tool
	castAt = os.clock()
	local model, b, top = makeBobber(target, tool)
	bobber = model
	Remotes.Get("Fish"):FireServer("Cast", target)
	notify("🎣 Cast! Wait for a bite...", "Info")
	conn = RunService.RenderStepped:Connect(function()
		if not (bobber and bobber.Parent) then
			return
		end
		-- เลิกตกเมื่อเก็บเบ็ด / เดินไกลเกิน / ตาย
		local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not (r and rodTool and rodTool.Parent == player.Character) or (r.Position - target).Magnitude > 70 then
			Remotes.Get("Fish"):FireServer("Cancel")
			cleanup()
			return
		end
		local t = os.clock()
		local y
		if state == "bite" then
			y = -0.35 + math.sin(t * 22) * 0.18 -- ทุ่นจมกระตุก
		else
			y = math.sin(t * 2.4) * 0.08 -- ทุ่นลอยขึ้นลงเบา ๆ
		end
		-- ทุ่นตกจากปลายคันลงน้ำช่วงแรก (โค้งตามเวลา)
		local k = math.clamp((t - castAt) / 0.45, 0, 1)
		local lift = (1 - k) * 6
		b.CFrame = CFrame.new(target + Vector3.new(0, y + lift, 0))
		top.CFrame = CFrame.new(target + Vector3.new(0, y + lift + 0.5, 0))
	end)
end

function FishingClient.Activate(tool)
	if state == "idle" then
		cast(tool)
	elseif state == "wait" or state == "bite" then
		if os.clock() - castAt < 0.6 then
			return -- กันกดเบิ้ลตอนเหวี่ยง
		end
		state = "reel"
		SwingAnim.Play(player, "FishingRod")
		Remotes.Get("Fish"):FireServer("Reel")
	end
end

function FishingClient.Init(hudRef)
	hud = hudRef
	Remotes.Get("Fish").OnClientEvent:Connect(function(kind, n)
		if kind == "Bite" then
			if state == "wait" then
				state = "bite"
				if mark then
					mark.Enabled = true
				end
				notify(UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled and "❗ A fish is biting! Tap to reel it in!"
					or "❗ A fish is biting! Click to reel it in!", "Good")
			end
		elseif kind == "Caught" then
			cleanup()
			notify(("🐟 You caught %d fish!"):format(n or 1), "Good")
		elseif kind == "Early" then
			cleanup()
			notify("Too early — the fish swam away", "Info")
		elseif kind == "Escape" then
			cleanup()
			notify(n == "NoWater" and "Aim at water nearby to cast your line" or "The fish got away...", "Info")
		end
	end)
	player.CharacterAdded:Connect(cleanup)
end

return FishingClient
