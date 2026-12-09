--[[ ASDropProbe (client) — เข้าแมพ -> ขอเสกของตก -> log ว่าเครื่องผู้เล่นได้ชิ้นส่วนครบไหม/อยู่ตรงไหน + กรอบขาว + ถ่ายภาพ ]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
if not ReplicatedStorage:FindFirstChild("ASDropProbe") or (ReplicatedStorage:FindFirstChild("ASDropMode") and ReplicatedStorage.ASDropMode.Value == "drag") then
	return -- (--dropprobe=drag: ASDragProbe.*)
end
local dm = ReplicatedStorage:FindFirstChild("ASDropMode")
if dm and dm.Value == "overlap" then
	return -- โหมดวัดของทับกัน: เซิร์ฟเวอร์ทำเองทั้งหมด
end
if dm and (dm.Value == "salvage" or dm.Value == "bossfling") then
	return
end
if dm and dm.Value == "guide" then
	local LP = Players.LocalPlayer
	local n = 0
	local function shot(name)
		-- ปิดหน้าต่างที่เด้งบัง (ล็อกอินรายวัน ฯลฯ) แต่ไม่ปิด HUD/Guide
		local ok, UIKit = pcall(require, LP.PlayerScripts.Client.UIKit)
		for _ = 1, 4 do
			if ok and UIKit.AnyWindowOpen and UIKit.AnyWindowOpen() then
				pcall(UIKit.CloseTopWindow)
			end
		end
		print("[SHOT] " .. name)
	end
	LP:GetAttributeChangedSignal("GuideStep"):Connect(function()
		n += 1
		local s = LP:GetAttribute("GuideStep")
		task.delay(2.5, function()
			shot(string.format("guide_%02d_step%s", n, tostring(s)))
		end)
	end)
	LP:GetAttributeChangedSignal("GuideHints"):Connect(function()
		task.delay(1.2, function()
			shot("guide_hint_" .. tostring(os.clock()):gsub("%.", "_"))
		end)
	end)
	LP:GetAttributeChangedSignal("GuideDoneAt"):Connect(function()
		task.delay(1.5, function()
			shot("guide_done")
		end)
	end)
	return
end
if dm and dm.Value == "story" then
	local board = Workspace:WaitForChild("Lobby", 120) and Workspace.Lobby:FindFirstChild("StoryBoard", true)
	for _ = 1, 60 do
		board = board or Workspace:FindFirstChild("StoryBoard", true)
		if board then
			break
		end
		task.wait(1)
	end
	task.wait(8)
	local cam = Workspace.CurrentCamera
	local Loc = require(Players.LocalPlayer.PlayerScripts:WaitForChild("Client"):WaitForChild("Localizer"))
	local function shoot(name)
		-- ซ่อนหน้าจอทั้งหมด (ล็อกอินรายวันเด้งบังป้าย)
		for _, g in ipairs(Players.LocalPlayer.PlayerGui:GetChildren()) do
			if g:IsA("ScreenGui") then
				g.Enabled = false
			end
		end
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = CFrame.lookAt((board.CFrame * CFrame.new(0, 0, -34)).Position, board.Position)
		task.wait(2)
		print("[SHOT] " .. name)
		task.wait(2.5)
	end
	if board then
		Loc.Set("en")
		shoot("story_en")
		Loc.Set("th")
		task.wait(1)
		shoot("story_th")
		cam.CFrame = CFrame.lookAt((board.CFrame * CFrame.new(-20, 4, -60)).Position, board.Position - Vector3.new(0, 8, 0))
		task.wait(2)
		print("[SHOT] story_wide")
		task.wait(2.5)
		local hrp = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
		if hrp then
			cam.CFrame = CFrame.lookAt(hrp.Position + Vector3.new(0, 14, 10), board.Position - Vector3.new(0, 6, 0))
			task.wait(2)
			print("[SHOT] story_fromspawn")
		end
		task.wait(2.5)
	else
		print("[AS] STORY missing board")
	end
	print("[AS] STORY FINISHED")
	return
end
if dm and (dm.Value == "worldsave" or dm.Value == "worldresume") then
	return -- เทสต์เซฟ/โหลดโลก: เซิร์ฟเวอร์ทำเองทั้งหมด
end
if dm and dm.Value == "ride" then
	-- กล้องข้างตัวสัตว์ ให้เห็นระดับน้ำเทียบหัว
	local RunService = game:GetService("RunService")
	local cam = workspace.CurrentCamera
	RunService.RenderStepped:Connect(function()
		local c = Players.LocalPlayer.Character
		local r = c and c:FindFirstChild("HumanoidRootPart")
		if r and Players.LocalPlayer:GetAttribute("Riding") then
			cam.CameraType = Enum.CameraType.Scriptable
			cam.CFrame = CFrame.lookAt(r.Position + r.CFrame.RightVector * 22 + Vector3.new(0, 3, 0), r.Position - Vector3.new(0, 3, 0))
		else
			cam.CameraType = Enum.CameraType.Custom
		end
	end)
	return
end
if dm and dm.Value == "world" then
	-- ฟัง log ของเซิร์ฟเวอร์ไม่ได้ -> ดูสถานะเอง: มีห้อง = เปิดเมนูถ่าย · WipeAt = ถ่ายหน้าต่างชุบ
	local WorldUI = require(script.Parent:FindFirstChild("WorldUI") or Players.LocalPlayer.PlayerScripts:WaitForChild("Client"):WaitForChild("WorldUI"))
	local UIKitP = require(Players.LocalPlayer.PlayerScripts:WaitForChild("Client"):WaitForChild("UIKit"))
	local function openClean()
		-- ปิดหน้าต่างที่เด้งเองตอนเข้าเกม (ล็อกอินรายวัน ฯลฯ) ก่อนเปิดเมนู Worlds
		for _ = 1, 6 do
			if UIKitP.AnyWindowOpen() then
				UIKitP.CloseTopWindow()
			end
		end
		WorldUI.Open()
		task.delay(0.5, function()
			local win = Players.LocalPlayer.PlayerGui:FindFirstChild("WorldsWindow", true)
			local texts = {}
			for _, d in ipairs(win and win:GetDescendants() or {}) do
				if (d:IsA("TextButton") or d:IsA("TextLabel") or d:IsA("TextBox")) and d.Visible and (d.Text ~= "" or d:IsA("TextBox")) then
					table.insert(texts, d.ClassName:sub(5, 7) .. ":" .. (d:IsA("TextBox") and ("[" .. d.PlaceholderText .. "]") or d.Text))
				end
			end
			print("[AS] WORLDPROBE ui visible=" .. tostring(win and win.Visible) .. " | " .. table.concat(texts, " | "))
		end)
	end
	local state = ReplicatedStorage:WaitForChild("GameState")
	local me = Players.LocalPlayer
	me:GetAttributeChangedSignal("WorldRoom"):Wait()
	task.wait(20)
	openClean()
	task.wait(1.5)
	print("[SHOT] world_room")
	me:GetAttributeChangedSignal("WorldRoom"):Wait()
	task.wait(1.5)
	openClean()
	task.wait(1.5)
	print("[SHOT] world_menu")
	task.wait(3) -- ภาพจากปลั๊กอินช้า: ปิดหน้าต่างหลังถ่ายเสร็จ
	WorldUI.OpenCreate()
	task.wait(1.5)
	print("[SHOT] world_setup")
	task.wait(3)
	WorldUI.Close()
	state:GetAttributeChangedSignal("WipeAt"):Wait()
	task.wait(1.5)
	print("[SHOT] world_wipe")
	task.wait(3)
	WorldUI.ShowHostLeft({ Name = "NightmareX", Seconds = 6, InWorld = true })
	task.wait(1.5)
	print("[SHOT] world_hostleft")
	task.wait(6)
	WorldUI.ShowHostLeft({ Name = "NightmareX", Text = "🌍 The host closed the world room" })
	task.wait(1.5)
	print("[SHOT] world_roomclosed")
	return
end
local player = Players.LocalPlayer
local state = ReplicatedStorage:WaitForChild("GameState")
while not state:GetAttribute("Ready") do
	task.wait(0.5)
end
local lobby = Workspace:WaitForChild("Lobby", 30)
local zone = lobby and lobby:FindFirstChild("MatchBox1", true)
local t0 = os.clock()
while not player:GetAttribute("InRun") and os.clock() - t0 < 60 do
	local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if zone and r then
		r.CFrame = zone.CFrame
	end
	-- ขึ้นแท่นแล้ว: เลือกจำนวน 1 คน (แท่นเริ่มนับถอยหลังหลังเลือกจำนวนเท่านั้น)
	if zone and player:GetAttribute("Pad") and not zone:GetAttribute("Picked") and os.clock() - (_G.ASPadPickAt or 0) > 2 then
		_G.ASPadPickAt = os.clock()
		require(game:GetService("ReplicatedStorage").Shared.Remotes).Get("PadSize"):FireServer(zone:GetAttribute("PadIndex"), 1)
	end
	task.wait(0.5)
end
print("[AS] DROP inRun", player:GetAttribute("InRun"))
task.wait(8)
-- หน้าคราฟต์: แท็บไอคอน + ชื่อต้องไม่ทับกัน
do
	local Menus = require(script.Parent:WaitForChild("Client"):WaitForChild("Menus"))
	Menus.OpenCraft()
	task.wait(1.5)
	print("[SHOT] craft_tabs")
	task.wait(1.5)
	Menus.CloseCraft()
end
local char = player.Character
local root = char:WaitForChild("HumanoidRootPart")
local ev = ReplicatedStorage:WaitForChild("DropProbe")
ev:FireServer("spawn")

local function report(tag)
	local hl = Workspace.Drops:FindFirstChild("PickupHighlight", true)
	print("[AS] DROP " .. tag .. " highlight=" .. tostring(hl and hl.Enabled) .. " adornee=" .. tostring(hl and hl.Adornee and hl.Adornee.Name))
	for _, m in ipairs(Workspace.Drops:GetChildren()) do
		local r = m.PrimaryPart
		local n, vis, lo = 0, 0, math.huge
		for _, p in ipairs(m:GetDescendants()) do
			if p:IsA("BasePart") then
				n += 1
				if p.Transparency < 1 then
					vis += 1
					lo = math.min(lo, p.Position.Y)
				end
			end
		end
		local gy = "?"
		if r then
			local hit = Workspace:Raycast(r.Position + Vector3.new(0, 20, 0), Vector3.new(0, -60, 0), (function()
				local rp = RaycastParams.new()
				rp.FilterType = Enum.RaycastFilterType.Exclude
				rp.FilterDescendantsInstances = { Workspace.Drops, char }
				return rp
			end)())
			gy = hit and string.format("%.2f", hit.Position.Y) or "none"
		end
		local pr = r and r:FindFirstChild("Pickup")
		print(string.format("[AS] DROP client@%s %s parts=%d vis=%d root=%s visLowY=%.2f groundY=%s prompt=%s",
			tag, m.Name, n, vis, r and tostring(r.Position) or "nil", lo, gy, tostring(pr and pr.Enabled)))
	end
end

local cam = Workspace.CurrentCamera
for _, t in ipairs({ 0.3, 2, 6 }) do
	task.wait(t == 0.3 and 0.3 or (t == 2 and 1.7 or 4))
	report(tostring(t))
end
cam.CameraType = Enum.CameraType.Scriptable
local look = root.CFrame.LookVector
cam.CFrame = CFrame.lookAt(root.Position - look * 6 + Vector3.new(0, 7, 0), root.Position + look * 8)
task.wait(1)
pcall(function()
	require(script.Parent:WaitForChild("Client"):WaitForChild("Backpack")).ToggleInventory(true)
end)
task.wait(0.5)
print("[SHOT] drop_view")
task.wait(1.5)
-- เดินไปหาของแล้วกดเก็บผ่านปุ่ม E (ProximityPrompt)
local hum = char:FindFirstChildOfClass("Humanoid")
hum:MoveTo(root.Position + look * 6)
task.wait(1.5)
task.wait(0.5)
local hlm = Workspace.Drops:FindFirstChild("PickupHighlight", true)
local fm = hlm and hlm.Parent
local fp = fm and fm.PrimaryPart and fm.PrimaryPart.Position or root.Position + look * 4
cam.CFrame = CFrame.lookAt(fp + Vector3.new(5, 6, 5), fp)
task.wait(0.5)
report("near")
print("[SHOT] drop_near")
task.wait(1.5)
for _, m in ipairs(Workspace.Drops:GetChildren()) do
	local pr = m.PrimaryPart and m.PrimaryPart:FindFirstChild("Pickup")
	if pr and pr.Enabled then
		pr:InputHoldBegin()
		task.wait(0.05)
		pr:InputHoldEnd()
		print("[AS] DROP fired prompt on", m.Name)
	end
end
task.wait(1)
ev:FireServer("inv")
task.wait(1)
print("[AS] DROP DONE")
