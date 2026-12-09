--[[ ASTribeBoxProbe (server) — build_rbxlx.py --tribeboxprobe · กล่องชนเผ่า: หมู่บ้าน/ป้อมละ 1 กล่อง · เปิดแล้วได้ของ (หน้ากาก/อาวุธ 3 ชิ้น) · สวมหน้ากาก · โล่ลดดาเมจ ]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
if not ReplicatedStorage:FindFirstChild("ASTribeBoxProbe") then
	return
end
local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
repeat
	task.wait(1)
until player:GetAttribute("InRun") and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
task.wait(3)
local ctx = require(game:GetService("ServerScriptService").Server.RejoinService).ctx
local S = ctx.Services
for _, v in ipairs(CollectionService:GetTagged("Village")) do
	local n, kinds = 0, {}
	for _, d in ipairs(v:GetDescendants()) do
		if d:IsA("Model") and CollectionService:HasTag(d, "Chest") then
			n += 1
			table.insert(kinds, tostring(d:GetAttribute("TribeBox")))
		end
	end
	print(string.format("[AS] TBOX village=%s chests=%d kinds=%s", v.Name, n, table.concat(kinds, ",")))
end
local function dropsNear(pos)
	local out = {}
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("Model") and d.Name:sub(1, 5) == "Drop_" and (d:GetPivot().Position - pos).Magnitude < 25 then
			out[d.Name:sub(6)] = (out[d.Name:sub(6)] or 0) + 1
		end
	end
	local t = {}
	for k, n in pairs(out) do
		table.insert(t, k .. "x" .. n)
	end
	table.sort(t)
	return table.concat(t, " ")
end
-- โชว์เคสที่แคมป์ (ไม่มีทหารชนเผ่ามากวน): กล่อง Mon/Boss ขนาดจริงในเกม + หน้ากาก + อาวุธ
player:SetAttribute("TestGod", true)
local PropBuilder = require(ReplicatedStorage.Shared.PropBuilder)
local base = ctx.CampPosition + Vector3.new(75, 0, 0)
local gy = PropBuilder.TerrainY(base, 0)
local show = Instance.new("Folder")
show.Name = "TBoxShow"
show.Parent = workspace
for i, info in ipairs({ { "TribeBoxMon", 6.5, -7 }, { "TribeBoxBoss", 9.5, 7 } }) do
	local p = Vector3.new(base.X + info[3], gy, base.Z)
	local m = PropBuilder.Imported(info[1], CFrame.new(p) * CFrame.Angles(0, math.pi, 0), info[2], show, true)
	print(string.format("[AS] TBOX show %s ok=%s", info[1], tostring(m ~= nil)))
end
S.DevService:Teleport(player, Vector3.new(base.X, gy + 4, base.Z - 22))
task.wait(3)
local mid = Vector3.new(base.X, gy + 3, base.Z)
for i, off in ipairs({ Vector3.new(0, 6, -20), Vector3.new(-14, 8, -14), Vector3.new(14, 5, -12) }) do
	ReplicatedStorage:SetAttribute("TBoxCam", CFrame.lookAt(mid + off, mid))
	ReplicatedStorage:SetAttribute("TBoxShot", "tbox_show_" .. i)
	task.wait(3)
end
-- หน้ากาก: เก็บ = สวม + เลือดสูงสุดเพิ่ม
local hum = player.Character:FindFirstChildOfClass("Humanoid")
local hp0 = hum.MaxHealth
S.InventoryService:Add(player, "TribeMask", 1)
task.wait(1)
print(string.format("[AS] TBOX mask attr=%s maxHP %.0f->%.0f visual=%s inBag=%d", tostring(player:GetAttribute("Mask")), hp0, hum.MaxHealth, tostring(player.Character:FindFirstChild("MaskVisual") ~= nil), S.InventoryService:Count(player, "TribeMask")))
S.DevService:Teleport(player, Vector3.new(base.X, gy + 4, base.Z - 22))
task.wait(2)
do
	local mv = player.Character:FindFirstChild("MaskVisual")
	local head = player.Character:FindFirstChild("Head")
	if mv then
		for _, d in ipairs(mv:GetDescendants()) do
			if d:IsA("BasePart") then
				print(string.format("[AS] TBOX maskpart %s size=%s dist=%.2f tr=%.2f anch=%s head=%s hsize=%s", d.Name, tostring(d.Size), (d.Position - head.Position).Magnitude, d.Transparency, tostring(d.Anchored), head.ClassName, tostring(head.Size)))
			end
		end
	end
	ReplicatedStorage:SetAttribute("TBoxMaskCheck", true)
end
do -- ภาพหน้ากากบนหัว: หน้าตรง + ด้านข้าง
	local head = player.Character:FindFirstChild("Head")
	local hrp = player.Character.HumanoidRootPart
	hrp.Anchored = true
	for i, off in ipairs({ CFrame.new(0, 0.3, -4.5), CFrame.new(4.5, 0.3, 0), CFrame.new(-2.5, 1, -3.5), CFrame.new(0, 0.5, 4.5) }) do
		ReplicatedStorage:SetAttribute("TBoxCam", CFrame.lookAt((head.CFrame * off).Position, head.Position))
		ReplicatedStorage:SetAttribute("TBoxShot", "tbox_mask_" .. i)
		task.wait(2.5)
	end
	hrp.Anchored = false
end
-- โล่: ถือแล้วรับดาเมจน้อยลง
player:SetAttribute("TestGod", nil)
S.DevService:Teleport(player, ctx.CampPosition + Vector3.new(0, 4, 8))
task.wait(2)
for _, f in ipairs(player.Character:GetChildren()) do
	if f:IsA("ForceField") then
		f:Destroy()
	end
end
player:SetAttribute("CineSafe", nil)
S.InventoryService:Add(player, "TribeShield", 1)
S.InventoryService:Add(player, "TribeSpear", 1)
S.InventoryService:Add(player, "TribeBow", 1)
hum.Health = hum.MaxHealth
local h0 = hum.Health
S.SurvivalService:Damage(player, 20, "Test")
local plain = h0 - hum.Health
S.InventoryService:EquipItem(player, "TribeShield")
task.wait(1)
do
	local id, spec, t = S.CombatService.EquippedTool(player)
	local tools = {}
	for _, c in ipairs(player.Character:GetChildren()) do
		if c:IsA("Tool") then
			table.insert(tools, tostring(c:GetAttribute("ItemId")))
		end
	end
	print(string.format("[AS] TBOX guard id=%s guard=%s tools=[%s] perk=%s", tostring(id), tostring(spec and spec.Guard), table.concat(tools, ","), tostring(S.SurvivalService:Perk(player, "DamageTakenMult", 1))))
end
hum.Health = hum.MaxHealth
h0 = hum.Health
S.SurvivalService:Damage(player, 20, "Test")
print(string.format("[AS] TBOX shield dmg plain=%.1f withShield=%.1f held=%s", plain, h0 - hum.Health, tostring(player.Character:FindFirstChildOfClass("Tool") and player.Character:FindFirstChildOfClass("Tool").Name)))
hum.Health = hum.MaxHealth
player:SetAttribute("TestGod", true)
player.Character.HumanoidRootPart.Anchored = true
for _, id in ipairs({ "TribeShield", "TribeSpear", "TribeBow" }) do
	S.InventoryService:EquipItem(player, id)
	task.wait(1.2)
	ReplicatedStorage:SetAttribute("TBoxCam", nil)
	ReplicatedStorage:SetAttribute("TBoxShot", "tbox_hold_" .. id)
	task.wait(2.5)
	local hrp = player.Character.HumanoidRootPart
	for j, off in ipairs({ CFrame.new(1.5, 1.5, -7), CFrame.new(7, 1.5, -1) }) do
		ReplicatedStorage:SetAttribute("TBoxCam", CFrame.lookAt((hrp.CFrame * off).Position, hrp.Position + Vector3.new(0, 1, 0)))
		ReplicatedStorage:SetAttribute("TBoxShot", "tbox_hold_" .. id .. "_f" .. j)
		task.wait(2.5)
	end
end
print("[TEST] DONE tribeboxprobe")
