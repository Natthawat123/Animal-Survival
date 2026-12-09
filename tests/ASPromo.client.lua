--[[ ASPromo (client) — กล้องถ่ายคลิปโปรโมต TikTok
	กล้องหมุน (roll) 90° -> อัดจอ Studio แนวนอนเต็มความละเอียด แล้วหมุนวิดีโอกลับเป็นแนวตั้ง 9:16 ตอนตัดต่อ
	ซ่อน UI ทั้งหมด (ข้อความใส่ทีหลังใน tools/promo/make_promo.py) · แฟลชสีชมพู = จุดซิงก์เวลา + หาขอบวิวพอร์ต
	log: [REC] BEGIN / FLASH t / SHOT name t dur / END  (tools/promo/record_promo.ps1 อ่านแล้วอัด/ตัด) ]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local Lighting = game:GetService("Lighting")
if not ReplicatedStorage:FindFirstChild("ASPromo") then
	return
end
local player = Players.LocalPlayer
local cam = workspace.CurrentCamera
local remote = ReplicatedStorage:WaitForChild("PromoCmd", 600)
local ROLL = CFrame.Angles(0, 0, math.rad(90))
local SwingAnim
pcall(function()
	SwingAnim = require(player:WaitForChild("PlayerScripts"):WaitForChild("Client"):WaitForChild("SwingAnim"))
end)

---------------------------------------------------------------- ซ่อน UI ทั้งหมด
local hideUI = false
local function hideCore()
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
	end)
	pcall(function()
		StarterGui:SetCore("TopbarEnabled", false)
	end)
end
local billboards = {}
local function track(d)
	if d:IsA("BillboardGui") or d:IsA("SurfaceGui") and d:FindFirstAncestorWhichIsA("PlayerGui") then
		billboards[d] = true
	end
end
for _, d in ipairs(workspace:GetDescendants()) do
	track(d)
end
workspace.DescendantAdded:Connect(track)
local pg = player:WaitForChild("PlayerGui")
for _, d in ipairs(pg:GetDescendants()) do
	track(d)
end
pg.DescendantAdded:Connect(track)

---------------------------------------------------------------- กล้อง
local cur -- ช็อตที่กำลังถ่าย
local base -- ตำแหน่งอ้างอิง (ผู้เล่น) แบบนุ่ม
local want -- CFrame กล้องที่ต้องการเฟรมนี้ (nil = ปล่อยกล้องของเกม)
local applying = false

local function ease(a)
	return 0.5 - math.cos(math.pi * math.clamp(a, 0, 1)) / 2
end

local function myRoot()
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart"), c and c:FindFirstChildOfClass("Humanoid")
end

local function bossModel()
	local f = workspace:FindFirstChild("Animals")
	-- บอสที่สคริปต์ถ่ายเรียกมา (มีบอสประจำรังตัวอื่นในแมพด้วย)
	for _, m in ipairs(f and f:GetChildren() or {}) do
		if m:GetAttribute("PromoBoss") then
			return m
		end
	end
	for _, m in ipairs(f and f:GetChildren() or {}) do
		if m:GetAttribute("IsBoss") then
			return m
		end
	end
end

local function camFor(s, a)
	local e = ease(a)
	local r = myRoot()
	if s.Rel == "player" then
		if r then
			base = base and base:Lerp(r.Position, 0.08) or r.Position
		end
		local b = base or Vector3.zero
		return b + s.From0:Lerp(s.From1, e), b + s.At0:Lerp(s.At1, e)
	elseif s.Rel == "boss" or s.Rel == "bossfight" then
		local m = bossModel()
		if not m then
			return nil
		end
		local bcf, size = m:GetBoundingBox()
		local center = bcf.Position
		local big = math.clamp(math.max(size.X, size.Y, size.Z), 8, 120)
		local look = m:GetPivot().LookVector * Vector3.new(1, 0, 1)
		look = look.Magnitude > 0.1 and look.Unit or Vector3.zAxis
		local side = look:Cross(Vector3.yAxis)
		local floor = center.Y - size.Y / 2
		if s.Rel == "boss" then
			-- มุมต่ำจากด้านหน้าเฉียง ดันกล้องเข้าหา (บอสดูยิ่งใหญ่)
			local d = big * (1.9 - 0.75 * e)
			local from = center + look * d + side * big * (0.55 - 0.35 * e)
			from = Vector3.new(from.X, floor + 2 + big * 0.06, from.Z)
			return from, center + Vector3.new(0, size.Y * (0.12 + 0.1 * e), 0)
		end
		-- สู้บอส: มุมข้างเห็นทั้งผู้เล่น+บอส หมุนช้าๆ
		local pp = r and r.Position or center
		local mid = center:Lerp(pp, 0.45)
		local dir = (pp - center) * Vector3.new(1, 0, 1)
		dir = dir.Magnitude > 0.1 and dir.Unit or look
		local sd = dir:Cross(Vector3.yAxis)
		local ang = math.rad(-25 + 50 * e)
		local orb = (sd * math.cos(ang) - dir * 0.35 + dir * math.sin(ang) * 0.3).Unit
		local dist = math.min(big, 60) * 0.35 + 18
		base = base and base:Lerp(mid, 0.06) or mid
		return base + orb * dist + Vector3.new(0, math.min(big, 60) * 0.12 + 6, 0), base + Vector3.new(0, size.Y * 0.2, 0)
	end
	return s.From0:Lerp(s.From1, e), s.At0:Lerp(s.At1, e)
end

RunService:BindToRenderStep("ASPromoCam", Enum.RenderPriority.Last.Value + 50, function()
	if hideUI then
		for _, g in ipairs(pg:GetChildren()) do
			if g:IsA("ScreenGui") and g.Name ~= "PromoFlash" and g.Enabled then
				g.Enabled = false
			end
		end
		for b in pairs(billboards) do
			if b.Parent then
				if b.Enabled then
					b.Enabled = false
				end
			else
				billboards[b] = nil
			end
		end
		for _, e in ipairs(Lighting:GetChildren()) do
			if e:IsA("BlurEffect") and e.Enabled then
				e.Enabled = false
			end
		end
	end
	-- หันตัวหาเป้า (ตัดไม้/สู้)
	local r, hum = myRoot()
	local face = player:GetAttribute("PromoFace")
	if r and hum then
		if typeof(face) == "Vector3" then
			hum.AutoRotate = false
			local flat = Vector3.new(face.X, r.Position.Y, face.Z)
			if (flat - r.Position).Magnitude > 0.5 then
				r.CFrame = CFrame.lookAt(r.Position, flat)
			end
		elseif not hum.AutoRotate then
			hum.AutoRotate = true
		end
	end
	if not cur or cur.Rel == "game" then
		want = nil
		return
	end
	local a = (os.clock() - cur.T0) / cur.Dur
	local from, at = camFor(cur, a)
	if from and at and (at - from).Magnitude > 0.05 then
		want = CFrame.lookAt(from, at) * ROLL
		cam.CameraType = Enum.CameraType.Scriptable
		cam.FieldOfView = cur.Fov or 55
		applying = true
		cam.CFrame = want
		applying = false
	end
end)

-- ฉากในเกม (เปิดตัวบอส ฯลฯ) ตั้งกล้องผ่าน RenderStepped ทีหลังเรา -> ดักทุกครั้งที่กล้องถูกเปลี่ยน
--   ช็อตของเรา = บังคับกลับเป็นมุมของเรา · ช็อต "game" = ปล่อยมุมของเกมแต่หมุน 90° ให้เป็นแนวตั้ง
cam:GetPropertyChangedSignal("CFrame"):Connect(function()
	if applying or not hideUI then
		return
	end
	applying = true
	if want then
		if cam.CFrame ~= want then
			cam.CFrame = want
		end
	elseif math.abs(cam.CFrame.RightVector.Y) < 0.2 then
		cam.CFrame = cam.CFrame * ROLL
	end
	applying = false
end)
cam:GetPropertyChangedSignal("FieldOfView"):Connect(function()
	if applying or not want or not cur then
		return
	end
	applying = true
	cam.FieldOfView = cur.Fov or 55
	applying = false
end)

-- ท่าตี (เซิร์ฟเวอร์ตีจริงแล้ว ฝั่งนี้เล่นท่าให้เห็น)
player:GetAttributeChangedSignal("PromoSwing"):Connect(function()
	local c = player.Character
	local tool = c and c:FindFirstChildOfClass("Tool")
	if tool and SwingAnim then
		pcall(SwingAnim.Play, player, tool:GetAttribute("ItemId"))
	end
end)

-- เดินเข้าหาบอส
task.spawn(function()
	while true do
		task.wait(0.3)
		if player:GetAttribute("PromoChase") then
			local r, hum = myRoot()
			local m = bossModel()
			if r and hum and m then
				local bcf, size = m:GetBoundingBox()
				local c = bcf.Position
				local dir = (r.Position - c) * Vector3.new(1, 0, 1)
				dir = dir.Magnitude > 0.1 and dir.Unit or Vector3.xAxis
				local want = c + dir * (math.max(size.X, size.Z) * 0.45 + 7)
				if ((want - r.Position) * Vector3.new(1, 0, 1)).Magnitude > 4 then
					hum:MoveTo(Vector3.new(want.X, r.Position.Y, want.Z))
				end
			end
		end
	end
end)

---------------------------------------------------------------- คำสั่งจากเซิร์ฟเวอร์
remote.OnClientEvent:Connect(function(kind, data)
	if kind == "begin" then
		hideUI = true
		hideCore()
		print("[REC] BEGIN")
		task.wait(4)
		local gui = Instance.new("ScreenGui")
		gui.Name = "PromoFlash"
		gui.IgnoreGuiInset = true
		gui.DisplayOrder = 1000000
		gui.ScreenInsets = Enum.ScreenInsets.None
		local f = Instance.new("Frame")
		f.Size = UDim2.fromScale(1, 1)
		f.BackgroundColor3 = Color3.fromRGB(255, 0, 255)
		f.BorderSizePixel = 0
		f.Parent = gui
		gui.Parent = pg
		RunService.RenderStepped:Wait()
		print(string.format("[REC] FLASH %.3f", os.clock()))
		task.wait(0.6)
		gui:Destroy()
	elseif kind == "shot" then
		hideCore()
		base = nil
		data.T0 = os.clock()
		cur = data
		print(string.format("[REC] SHOT %s %.3f %.2f", data.Name, data.T0, data.Dur))
		task.wait(data.Dur)
		remote:FireServer("done", data.Name)
	elseif kind == "end" then
		print(string.format("[REC] END %.3f", os.clock()))
	end
end)

repeat
	task.wait(0.5)
until myRoot()
task.wait(2)
remote:FireServer("ready")
