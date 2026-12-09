--[[ ASTrunkProbe (server) — build_rbxlx.py --trunkprobe
	ยืนแนบเปลือกต้นไม้ใหญ่ (หลายต้น) หันเข้าหา -> ต้องตีโดน (ResourceService:FindMelee + CombatService ตีจริง HP ลด)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
if not ReplicatedStorage:FindFirstChild("ASTrunkProbe") then
	return
end
local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
repeat
	task.wait(1)
until player:GetAttribute("InRun") and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
task.wait(4)
player:SetAttribute("TestGod", true)
local ctx = require(game:GetService("ServerScriptService").Server.RejoinService).ctx
local S = ctx.Services
local RS = S.ResourceService
local world = workspace:FindFirstChild("World")
local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Include
-- ต้นไม้ใหญ่สุด 8 ต้นที่ใกล้แคมป์
local trees = {}
for _, n in ipairs(CollectionService:GetTagged("ResourceNode")) do
	if n:GetAttribute("Node") == "Tree" and n:FindFirstChild("Collider") and not n:GetAttribute("Depleted") then
		local d = (n.Collider.Position - ctx.CampPosition).Magnitude
		if d < 700 then
			table.insert(trees, { n, n.Collider.Size.Y })
		end
	end
end
table.sort(trees, function(a, b)
	return a[2] > b[2]
end)
-- เอาต้นใหญ่สุด 2 ต้นของแต่ละชนิด (สน/โอ๊ก/ปาล์ม/ไหม้)
local per, pick = {}, {}
for _, e in ipairs(trees) do
	local k = e[1].Name
	per[k] = (per[k] or 0) + 1
	if per[k] <= 2 then
		table.insert(pick, e)
	end
end
trees = pick
local pass, fail, chopped = 0, 0, 0
for i = 1, math.min(14, #trees) do
	local node = trees[i][1]
	local col = node.Collider
	local c = col.Position
	local y = c.Y - col.Size.X / 2 + 3
	local dir = Vector3.new(math.cos(i), 0, math.sin(i))
	local vis = {}
	for _, d in ipairs(node:GetDescendants()) do
		if d:IsA("BasePart") and d.Name ~= "Collider" and d.Transparency < 0.95 then
			table.insert(vis, d)
		end
	end
	rp.FilterDescendantsInstances = vis
	do -- DIAG: ชิ้นที่มองเห็นของต้นนี้
		local info = {}
		for _, d in ipairs(vis) do
			local f = d:IsA("MeshPart") and tostring(d.CollisionFidelity) or d.ClassName
			table.insert(info, string.format("%s[%s q=%s c=%s grp=%s sz=%.0f,%.0f,%.0f]", d.Name, f:gsub("Enum.CollisionFidelity.", ""), tostring(d.CanQuery), tostring(d.CanCollide), d.CollisionGroup, d.Size.X, d.Size.Y, d.Size.Z))
		end
		print("[AS] TRUNKDIAG", node.Name, #vis, table.concat(info, " "))
		local rp2 = RaycastParams.new()
		rp2.FilterType = Enum.RaycastFilterType.Include
		rp2.FilterDescendantsInstances = { node }
		for _, h in ipairs({ 1, 3, 5 }) do
			local rs = {}
			for k = 0, 7 do
				local a = k / 8 * math.pi * 2
				local dd = Vector3.new(math.cos(a), 0, math.sin(a))
				local o = Vector3.new(c.X, c.Y - col.Size.X / 2 + h, c.Z) + dd * 40
				local hh = workspace:Raycast(o, -dd * 40, rp2)
				table.insert(rs, hh and string.format("%.1f%s", 40 - hh.Distance, hh.Instance.Name == "Collider" and "C" or "") or "-")
			end
			print("[AS] TRUNKDIAG", node.Name, "h=" .. h, table.concat(rs, " "))
		end
	end
	local hit = workspace:Raycast(Vector3.new(c.X, y, c.Z) + dir * 30, -dir * 30, rp)
	local surf = hit and hit.Position or Vector3.new(c.X, y, c.Z) + dir * col.Size.Y / 2
	local barkR = (Vector3.new(surf.X, 0, surf.Z) - Vector3.new(c.X, 0, c.Z)).Magnitude
	local stand = Vector3.new(surf.X, y, surf.Z) + dir * 1.3
	player.Character:PivotTo(CFrame.lookAt(stand, stand - dir))
	task.wait(0.3)
	local origin = player.Character.HumanoidRootPart.Position
	local found, gap = RS:FindMelee(origin, -dir, 4.5)
	local ok = found == node
	-- ตีจริงด้วยขวาน (CombatService:Melee) แล้ว HP ต้องลด
	local hp0 = node:GetAttribute("HP")
	local tool = require(ReplicatedStorage.Shared.Items).Tools.OldAxe
	pcall(function()
		S.CombatService:Melee(player, "OldAxe", tool, player.Character.HumanoidRootPart, -dir)
	end)
	task.wait(0.2)
	local hp1 = node:GetAttribute("HP")
	if hp1 and hp0 and hp1 < hp0 then
		chopped += 1
	end
	if ok then
		pass += 1
	else
		fail += 1
	end
	print(string.format("[AS] TRUNKPROBE tree%d %s colR=%.1f barkR=%.1f found=%s gap=%s hp %s->%s", i, node.Name, col.Size.Y / 2, barkR, tostring(ok), tostring(gap and math.floor(gap * 10) / 10), tostring(hp0), tostring(hp1)))
end
print(string.format("[AS] TRUNKPROBE pass=%d fail=%d chopped=%d", pass, fail, chopped))
print("[TEST] DONE trunkprobe")
