--[[ ASDragProbe (server) — build_rbxlx.py --dropprobe=drag
	1) จับลาก: เสกไม้หน้าผู้เล่น -> client เริ่มลาก (DragClient.TestBegin) -> เช็กสิทธิ์ฟิสิกส์/ไม่ตรึง/ลอยตาม -> ปล่อย -> ตกลงพื้นแล้วตรึง
	2) ร่างเพื่อน: OnDied -> เก็บใส่กระสอบ -> ทิ้งออกนอกแคมป์ -> ย้ายร่างเข้าแคมป์ -> นับถอยหลังแล้วหาย (ฟื้น) ]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local mode = ReplicatedStorage:FindFirstChild("ASDropMode")
if not (mode and mode.Value == "drag") then
	return
end
local Server = game:GetService("ServerScriptService"):WaitForChild("Server")
local function S(n)
	return require(Server:WaitForChild(n))
end
local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
local state = ReplicatedStorage:WaitForChild("GameState")
repeat
	task.wait(1)
until state:GetAttribute("Ready") and player.Character
task.wait(4)
S("LobbyService"):Depart(player)
local t0 = os.clock()
repeat
	task.wait(1)
until (player:GetAttribute("InRun") and player.Character and player.Character:FindFirstChild("HumanoidRootPart")) or os.clock() - t0 > 90
task.wait(8)
player:SetAttribute("TestGod", true)
local drops, inv, bodies = S("DropService"), S("InventoryService"), S("BodyService")
local root = player.Character.HumanoidRootPart
local fails = 0
local function check(name, ok, extra)
	print(string.format("[AS] DRAG %s %s %s", ok and "PASS" or "FAIL", name, extra or ""))
	if not ok then
		fails += 1
	end
end

---------------------------------------------------------------- 1) จับลาก
local m = drops:Spawn("Wood", 1, root.Position + root.CFrame.LookVector * 6, { Place = true })
task.wait(1)
local target = Instance.new("ObjectValue")
target.Name = "ASDragTarget"
target.Value = m
target.Parent = ReplicatedStorage
local start = m.PrimaryPart.Position
player:SetAttribute("DragPhase", "begin")
task.wait(2.5)
local r = m.PrimaryPart
local ok, owner = pcall(r.GetNetworkOwner, r)
check("dragging", drops:IsDragged(m), "")
check("unanchored", not r.Anchored, "")
check("owner", ok and owner == player, tostring(owner))
local moved = (r.Position - start).Magnitude
local fromMe = (r.Position - player.Character.HumanoidRootPart.Position)
check("follows", moved > 0.5 or r.Position.Y > start.Y + 0.5, string.format("moved=%.1f fromMe=%.1f dy=%.1f", moved, (fromMe * Vector3.new(1, 0, 1)).Magnitude, fromMe.Y))
player:SetAttribute("DragPhase", "end")
for k = 1, 10 do
	task.wait(1)
	local okO, own = pcall(r.GetNetworkOwner, r)
	print(string.format("[AS] DRAG trace t=%d anchored=%s dragged=%s owner=%s y=%.1f vel=%.1f coll=%s", k, tostring(r.Anchored), tostring(drops:IsDragged(m)), tostring(okO and own), r.Position.Y, r.AssemblyLinearVelocity.Magnitude, tostring(r.CanCollide)))
end
check("released", not drops:IsDragged(m) and m:GetAttribute("DraggedBy") == nil, "")
check("settled", r.Anchored, string.format("y=%.1f", r.Position.Y))

---------------------------------------------------------------- 2) ร่างเพื่อน
local camp = S("RejoinService").ctx.CampPosition
local away = camp + Vector3.new(260, 0, 0)
local function ground(p)
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { workspace.Terrain }
	local hit = workspace:Raycast(p + Vector3.new(0, 300, 0), Vector3.new(0, -600, 0), rp)
	return hit and hit.Position or p
end
player.Character:PivotTo(CFrame.new(ground(away) + Vector3.new(0, 4, 0)))
task.wait(3)
bodies:OnDied(player)
task.wait(1)
local body
for mm, info in pairs(bodies.bodies) do
	if info.Owner == player.UserId and mm.Parent then
		body = mm
	end
end
check("body spawned", body ~= nil, body and string.format("parts=%d", #body:GetDescendants()) or "")
if body then
	drops:Pickup(player, body)
	task.wait(0.6)
	check("body in sack", inv:Count(player, "PlayerBody") == 1 and #bodies:Carried(player) == 1, string.format("inv=%d carried=%d", inv:Count(player, "PlayerBody"), #bodies:Carried(player)))
	drops:DropFromPlayer(player, "PlayerBody", 1)
	task.wait(1)
	local body2
	for mm, info in pairs(bodies.bodies) do
		if info.Owner == player.UserId and mm.Parent then
			body2 = mm
		end
	end
	check("body dropped", body2 ~= nil and body2:GetAttribute("BodyOf") == player.UserId and inv:Count(player, "PlayerBody") == 0, "")
	if body2 then
		-- ร่างถูกลากเข้าแคมป์ -> นับถอยหลัง -> หาย (ผู้เล่นไม่ได้ตายจริง = แค่ลบร่าง)
		body2:PivotTo(CFrame.new(ground(camp + Vector3.new(12, 0, 0)) + Vector3.new(0, 1, 0)))
		task.wait(5)
		check("body revived at camp", body2.Parent == nil, "")
	end
end
for _, d in ipairs(player.Character:GetDescendants()) do
	if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
		d.Transparency = 0
	end
end
print(string.format("[AS] DRAG TOTAL fails=%d", fails))
print("[TEST] DONE dragprobe")
