--[[
	DownedMarker — เพื่อนล้ม (Downed): มาร์กตำแหน่งให้ทั้งทีมเห็นจนกว่าจะถูกช่วย/ตาย
	  · ป้ายลอยเหนือตัว (เห็นทะลุกำแพง/ต้นไม้ ไกลแค่ไหนก็เห็น): 🆘 HELP! + รูปหน้า + ชื่อ + "Go revive! · 42m"
	    ใกล้พอจะช่วยได้ -> "Revive now!" (ปุ่ม Revive ของ SurvivalService ขึ้นที่ตัวเพื่อน)
	  · เข็มทิศบนจอ (HUD.ExtraPOI) + หมุดบนแผนที่ใหญ่
	  ข้อความอังกฤษ -> Localizer แปลเอง (assets/i18n)
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local UIKit = require(script.Parent.UIKit)

local DownedMarker = {}
local player = Players.LocalPlayer
local RED = Color3.fromRGB(255, 70, 70)
local deps = {}
local SELF_TEST = ReplicatedStorage:FindFirstChild("ASDownedProbe") ~= nil -- เทส (คนเดียว): โชว์ป้ายบนตัวเอง
local active = {} -- [Player] = { Attachment, Billboard, Status, MapMarker }

local function clear(p)
	local e = active[p]
	if not e then
		return
	end
	active[p] = nil
	e.Attachment:Destroy()
	if e.MapMarker then
		e.MapMarker:Destroy()
	end
	if deps.HUD and deps.HUD.ExtraPOI then
		deps.HUD.ExtraPOI["down_" .. p.UserId] = nil
	end
end

local function make(p)
	local att = Instance.new("Attachment")
	att.Name = "DownedMarker"
	att.Parent = Workspace.Terrain
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(190, 96)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 5, 0)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.MaxDistance = 1e5
	bb.Adornee = att
	bb.Parent = att
	local title = UIKit.Text(bb, {
		Size = UDim2.new(1, 0, 0, 34), Text = "🆘 HELP!", TextSize = 30, Font = UIKit.Fonts.Black,
		TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = RED,
	})
	local stroke = Instance.new("UIStroke")
	stroke.Thickness, stroke.Color = 2.5, Color3.fromRGB(40, 0, 0)
	stroke.Parent = title
	-- รูปหน้า + ชื่อ
	local av = Instance.new("ImageLabel")
	av.Size = UDim2.fromOffset(26, 26)
	av.Position = UDim2.fromOffset(4, 36)
	av.BackgroundColor3 = Color3.fromRGB(24, 22, 30)
	av.Image = "rbxthumb://type=AvatarHeadShot&id=" .. p.UserId .. "&w=48&h=48"
	av.Parent = bb
	UIKit.Corner(av, 13)
	local avs = Instance.new("UIStroke")
	avs.Color, avs.Thickness = RED, 2
	avs.Parent = av
	local name = UIKit.Text(bb, {
		Size = UDim2.new(1, -36, 0, 26), Position = UDim2.fromOffset(34, 36), Text = p.DisplayName, TextSize = 17, Font = UIKit.Fonts.Black,
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.new(1, 1, 1),
	})
	name.AutoLocalize = false
	local ns = Instance.new("UIStroke")
	ns.Thickness = 2
	ns.Parent = name
	local status = UIKit.Text(bb, {
		Size = UDim2.new(1, 0, 0, 26), Position = UDim2.fromOffset(0, 64), Text = "", TextSize = 17, Font = UIKit.Fonts.Black,
		TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Color3.fromRGB(255, 220, 120),
	})
	local ss = Instance.new("UIStroke")
	ss.Thickness = 2
	ss.Parent = status
	-- ป้าย HELP! เต้นตุบๆ ดึงสายตา
	local sc = Instance.new("UIScale")
	sc.Parent = title
	task.spawn(function()
		while att.Parent do
			UIKit.Tween(sc, 0.45, { Scale = 1.18 })
			task.wait(0.45)
			UIKit.Tween(sc, 0.45, { Scale = 1 })
			task.wait(0.45)
		end
	end)
	local e = { Attachment = att, Billboard = bb, Status = status }
	local map = deps.Map and deps.Map.MapFrame
	if map then
		e.MapMarker = UIKit.Text(map, {
			Size = UDim2.fromOffset(26, 26), Text = "🆘", TextSize = 22, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = RED, ZIndex = 7,
		})
	end
	active[p] = e
	return e
end

local function tick()
	local meIn = player:GetAttribute("InRun") == true
	local char = player.Character
	local me = char and char:GetPivot().Position
	local size = deps.State and deps.State:GetAttribute("MapSize") or 6144
	local reach = (Config.ReviveRange or 10) + 4
	for _, p in ipairs(Players:GetPlayers()) do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		local down = meIn and (p ~= player or SELF_TEST) and p:GetAttribute("InRun") and p:GetAttribute("Downed") == true and not p:GetAttribute("Dead") and root
		if down then
			local e = active[p] or make(p)
			local pos = root.Position
			e.Attachment.WorldPosition = pos
			local d = me and (pos - me).Magnitude or 0
			if d <= reach then
				e.Status.Text = "Revive now!"
			else
				e.Status.Text = string.format("Go revive! · %dm", math.floor(d * 0.28))
			end
			if e.MapMarker then
				e.MapMarker.Position = UDim2.new(pos.X / size + 0.5, -13, pos.Z / size + 0.5, -13)
			end
			if deps.HUD and deps.HUD.ExtraPOI then
				deps.HUD.ExtraPOI["down_" .. p.UserId] = { Position = pos, Icon = "🆘", Color = RED, Expire = os.clock() + 1 }
			end
		elseif active[p] then
			clear(p)
		end
	end
	for p in pairs(active) do
		if not p.Parent then
			clear(p)
		end
	end
end

function DownedMarker.Init(state, hud, map)
	deps.State, deps.HUD, deps.Map = state, hud, map
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.15 then
			acc = 0
			tick()
		end
	end)
end

return DownedMarker
