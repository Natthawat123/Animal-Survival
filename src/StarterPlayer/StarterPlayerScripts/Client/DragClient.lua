--[[
	DragClient — จับ/ลากของบนพื้นแบบ 99 Nights
	· คอม: กดเมาส์ซ้ายค้างที่ของบนพื้น (ไม่ได้ถือกระสอบ) -> ของลอยตามเมาส์ · ปล่อย = วางลง
	· มือถือ: แตะค้างที่ของ -> ของลอยตามนิ้ว · ยกนิ้ว = วางลง
	· ลากเข้ากองไฟ = เผาเป็นฟืน/ย่างเนื้อ · ลากเข้าเครื่องบด = เข้าคลังแคมป์ · ลากร่างเพื่อนเข้าแคมป์ = ฟื้น
	· ฟิสิกส์คิดที่เครื่องผู้เล่น (server ยกสิทธิ์ NetworkOwner ให้ตอนเริ่มลาก) · server ตรวจระยะ/ปล่อยเองถ้าลากไกลเกิน
	· ถือกระสอบ: คลิก/แตะสั้น = เก็บเข้ากระสอบ · กดค้าง (HOLD_DRAG วิ) = ลาก (ของทุกชนิด) · คลิกโดนของตอนถืออาวุธ = ลาก ไม่ฟัน (CombatClient เช็ก DragClient.Blocks)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local DragClient = {}

local player = Players.LocalPlayer
local mouse = player:GetMouse()
local RANGE = 14 -- ระยะเริ่มลาก (server ยอมถึง 16)
local MAX_FLAT = 10 -- ของลอยห่างตัวได้ไกลสุด (แนวราบ)
local MIN_FLAT = 3.5
local active = nil
local pending = nil -- ถือกระสอบ: กดค้างที่ของ รอดูว่าจะลาก (ค้าง) หรือเก็บ (ปล่อยเร็ว)
local HOLD_DRAG = 0.25

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

local function dropOf(inst)
	local drops = Workspace:FindFirstChild("Drops")
	while inst and drops and inst.Parent ~= drops do
		inst = inst.Parent
	end
	return drops and inst and inst:IsA("Model") and inst or nil
end

local function holdingSack()
	local char = player.Character
	local t = char and char:FindFirstChildOfClass("Tool")
	return t ~= nil and t:GetAttribute("Kind") == "Sack"
end

local function myRoot()
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart")
end

local function canDrag(m)
	if not (m and m.Parent and m.PrimaryPart) or m:GetAttribute("Thrown") or m:GetAttribute("Cooking") then
		return false
	end
	local by = m:GetAttribute("DraggedBy")
	if by and by ~= player.UserId then
		return false
	end
	if not player:GetAttribute("InRun") or player:GetAttribute("Dead") or player:GetAttribute("Downed") then
		return false
	end
	local root = myRoot()
	return root ~= nil and (m.PrimaryPart.Position - root.Position).Magnitude <= RANGE
end

local function rayFrom(pos, viewport)
	local cam = Workspace.CurrentCamera
	if viewport then
		return cam:ViewportPointToRay(pos.X, pos.Y)
	end
	return cam:ScreenPointToRay(pos.X, pos.Y)
end

local function cast(ray, extra)
	local ex = { player.Character }
	if extra then
		table.insert(ex, extra)
	end
	params.FilterDescendantsInstances = ex
	return Workspace:Raycast(ray.Origin, ray.Direction * 90, params)
end

local function pickAt(pos, viewport)
	local hit = cast(rayFrom(pos, viewport))
	return hit and dropOf(hit.Instance) or nil
end

-- คลิกนี้จะเป็นการลาก (ไม่ใช่ฟันอาวุธ) ไหม
function DragClient.Blocks()
	if active then
		return true
	end
	if holdingSack() then
		return false
	end
	return canDrag(dropOf(mouse.Target)) or canDrag(pickAt(UserInputService:GetMouseLocation(), true))
end

function DragClient.IsDragging()
	return active ~= nil
end
-- ถือกระสอบแล้วกดที่ของอยู่ (ยังไม่ตัดสินว่าเก็บหรือลาก) -> Main.client รอก่อนค่อยเก็บ
function DragClient.Pending()
	return pending ~= nil
end

local function stop(tell)
	local a = active
	if not a then
		return
	end
	active = nil
	for _, o in ipairs({ a.Align, a.Orient, a.Att, a.Hl }) do
		if o then
			o:Destroy()
		end
	end
	if tell and a.Model.Parent then
		Remotes.Get("DragDrop"):FireServer(a.Model, false)
	end
end

local function begin(m, input)
	stop(true)
	local root = m.PrimaryPart
	local att = Instance.new("Attachment")
	att.Name = "DragAtt"
	att.Parent = root
	local align = Instance.new("AlignPosition")
	align.Mode = Enum.PositionAlignmentMode.OneAttachment
	align.Attachment0 = att
	align.MaxForce = 1e6
	align.MaxVelocity = 80
	align.Responsiveness = 35
	align.ApplyAtCenterOfMass = true
	align.Position = root.Position + Vector3.new(0, 2, 0)
	align.Parent = root
	local orient = Instance.new("AlignOrientation")
	orient.Mode = Enum.OrientationAlignmentMode.OneAttachment
	orient.Attachment0 = att
	orient.MaxTorque = 1e6
	orient.Responsiveness = 18
	orient.CFrame = root.CFrame - root.Position
	orient.Parent = root
	local hl = Instance.new("Highlight")
	hl.FillTransparency, hl.OutlineColor = 1, Color3.fromRGB(255, 230, 140)
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.Adornee = m
	hl.Parent = m
	local _, yaw = root.CFrame:ToOrientation()
	active = {
		Model = m, Root = root, Att = att, Align = align, Orient = orient, Hl = hl, Input = input,
		Touch = input.UserInputType == Enum.UserInputType.Touch, Pos = input.Position, Started = os.clock(),
		Yaw = yaw - select(2, Workspace.CurrentCamera.CFrame:ToOrientation()),
	}
	Remotes.Get("DragDrop"):FireServer(m, true)
end

local function step()
	if pending and os.clock() - pending.T >= HOLD_DRAG then
		local p = pending
		pending = nil
		if canDrag(p.Model) then
			begin(p.Model, p.Input)
		end
	end
	local a = active
	if not a then
		return
	end
	local root = myRoot()
	if not (a.Model.Parent and a.Root.Parent and root) or not canDrag(a.Model)
		or (os.clock() - a.Started > 0.8 and a.Model:GetAttribute("DraggedBy") ~= player.UserId) then
		stop(a.Model.Parent ~= nil)
		return
	end
	local ray
	if a.Touch then
		ray = rayFrom(a.Pos, false)
	else
		ray = rayFrom(UserInputService:GetMouseLocation(), true)
	end
	local hit = cast(ray, a.Model)
	local size = a.Model:GetExtentsSize()
	local lift = math.max(size.Y * 0.5, 0.8) + 0.4
	local target
	if hit then
		target = hit.Position + Vector3.new(0, lift, 0)
	else
		target = ray.Origin + ray.Direction * ((Workspace.CurrentCamera.CFrame.Position - root.Position).Magnitude + 6)
	end
	-- จำกัดให้อยู่รอบตัว: ไม่ไกลเกิน / ไม่ทับตัว / ไม่สูงต่ำเกิน
	local off = target - root.Position
	local flat = Vector3.new(off.X, 0, off.Z)
	if flat.Magnitude > MAX_FLAT then
		flat = flat.Unit * MAX_FLAT
	elseif flat.Magnitude < MIN_FLAT then
		local look = root.CFrame.LookVector
		local dir = flat.Magnitude > 0.2 and flat.Unit or Vector3.new(look.X, 0, look.Z).Unit
		flat = dir * MIN_FLAT
	end
	local y = math.clamp(off.Y, -2.5, 5)
	a.Align.Position = root.Position + flat + Vector3.new(0, y, 0)
	local _, camYaw = Workspace.CurrentCamera.CFrame:ToOrientation()
	a.Orient.CFrame = CFrame.Angles(0, camYaw + a.Yaw, 0)
end

-- (เทส --dropprobe=drag) เริ่ม/เลิกลากเหมือนแตะค้างกลางจอ
function DragClient.TestBegin(m)
	local vp = Workspace.CurrentCamera.ViewportSize
	begin(m, { UserInputType = Enum.UserInputType.Touch, Position = Vector3.new(vp.X / 2, vp.Y * 0.6, 0) })
end
function DragClient.TestEnd()
	stop(true)
end

function DragClient.Init()
	UserInputService.InputBegan:Connect(function(input, gp)
		if gp or active then
			return
		end
		local t = input.UserInputType
		if t ~= Enum.UserInputType.MouseButton1 and t ~= Enum.UserInputType.Touch then
			return
		end
		local m
		if t == Enum.UserInputType.Touch then
			m = pickAt(input.Position, false)
		else
			m = pickAt(UserInputService:GetMouseLocation(), true) or dropOf(mouse.Target)
		end
		if not canDrag(m) then
			return
		end
		if holdingSack() then
			-- ถือกระสอบ: ปล่อยเร็ว = เก็บเข้ากระสอบ (Main.client) · กดค้าง = ลาก
			pending = { Model = m, Input = input, T = os.clock() }
			return
		end
		begin(m, input)
	end)
	UserInputService.InputChanged:Connect(function(input)
		if active and active.Touch and input == active.Input then
			active.Pos = input.Position
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if pending and (input == pending.Input or (input.UserInputType == Enum.UserInputType.MouseButton1 and pending.Input.UserInputType == Enum.UserInputType.MouseButton1)) then
			pending = nil -- ปล่อยก่อนครบเวลา = คลิกเก็บธรรมดา
		end
		if not active then
			return
		end
		if input == active.Input or (not active.Touch and input.UserInputType == Enum.UserInputType.MouseButton1) then
			stop(true)
		end
	end)
	RunService.RenderStepped:Connect(step)
	player.CharacterRemoving:Connect(function()
		stop(true)
	end)
end

return DragClient
