--[[ ASGapProbe (server) — build_rbxlx.py --gapprobe · สัตว์บุกลอดช่องกำแพง
	วงกำแพงไม้รอบกองไฟ (รัศมี 40) เว้นช่อง 1 ท่อนที่มุม 0
	A: หมาป่าเกิดใกล้ช่อง (มุม 0.45) -> ต้องลอดช่องเข้าไป ไม่ตีกำแพง
	B: หมาป่าเกิดฝั่งตรงข้าม (มุม pi) -> ช่องไกลเกิน -> ต้องตีกำแพงตรงหน้า
	C: ระหว่าง B ตีอยู่ ทำลายกำแพงข้างๆ 2 ท่อน -> ต้องเปลี่ยนไปลอดช่องที่เพิ่งพังแทน (ไม่ตีต่อ)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
if not ReplicatedStorage:FindFirstChild("ASGapProbe") then
	return
end
local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
repeat
	task.wait(1)
until player:GetAttribute("InRun") and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
task.wait(4)
local ctx = require(game:GetService("ServerScriptService").Server.RejoinService).ctx
local S = ctx.Services
local PropBuilder = require(ReplicatedStorage.Shared.PropBuilder)
player:SetAttribute("TestGod", true)
local fire = S.CampService:FirePosition()
local camp = ctx.CampPosition
-- คนไปยืนไกลๆ (หมาป่าเล็งกองไฟ ไม่ใช่คน)
S.DevService:Teleport(player, camp + Vector3.new(0, 4, 320))
task.wait(2)
local fails = 0
local function check(name, ok, info)
	if not ok then
		fails += 1
	end
	print(string.format("[AS] GAP %s %s %s", ok and "PASS" or "FAIL", name, tostring(info or "")))
end
-- วงกำแพง
local R, N = 40, 21
local walls = {}
for k = 0, N - 1 do
	local a = k / N * math.pi * 2
	if k ~= 0 then -- ช่องที่มุม 0
		local p = Vector3.new(fire.X + math.cos(a) * R, 0, fire.Z + math.sin(a) * R)
		local gy = PropBuilder.TerrainY(p, 0)
		local cf = CFrame.lookAt(Vector3.new(p.X, gy, p.Z), Vector3.new(fire.X, gy, fire.Z))
		local m = S.BuildingService:Spawn("LogWall", cf, 300, 300)
		-- แนวยาวของกำแพงต้องเรียงตามวง (ตั้งฉากกับทิศเข้าหากองไฟ)
		local bcf, bsz = m:GetBoundingBox()
		local long = bsz.X >= bsz.Z and bcf.RightVector or bcf.LookVector
		if math.abs(long:Dot(cf.LookVector)) > 0.5 then
			m:PivotTo(m:GetPivot() * CFrame.Angles(0, math.pi / 2, 0))
		end
		walls[k] = m
	end
end
local function wallHp()
	local t = 0
	for _, m in pairs(walls) do
		if m.Parent and not m:GetAttribute("Broken") then
			t += m:GetAttribute("Health") or 0
		end
	end
	return t
end
local function campDist(a)
	local p = a.Root.Position
	return Vector3.new(p.X - fire.X, 0, p.Z - fire.Z).Magnitude
end
local function spawnAt(ang)
	local p = Vector3.new(fire.X + math.cos(ang) * 62, fire.Y + 4, fire.Z + math.sin(ang) * 62)
	return S.AnimalService:Spawn("MossWolf", p, { Kind = "Raid" })
end
local shot = Instance.new("StringValue")
shot.Name = "GapShot"
shot:SetAttribute("Center", fire)
shot.Parent = ReplicatedStorage
-- A: ใกล้ช่อง
local hp0 = wallHp()
local a = spawnAt(0.45)
local entered, t0 = false, os.clock()
while os.clock() - t0 < 22 do
	task.wait(0.5)
	if a.Dead or not a.Root.Parent then
		break
	end
	if campDist(a) < R - 5 then
		entered = true
		break
	end
end
shot.Value = "A"
task.wait(2)
check("A_enters_gap", entered, string.format("dist=%.1f t=%.1f", campDist(a), os.clock() - t0))
check("A_no_wall_hits", wallHp() >= hp0, string.format("hp %d -> %d", hp0, wallHp()))
S.AnimalService:Remove(a)
-- B: ฝั่งตรงข้าม (ช่องไกลเกิน)
hp0 = wallHp()
local b = spawnAt(math.pi)
t0 = os.clock()
local hit = false
while os.clock() - t0 < 25 do
	task.wait(0.5)
	if wallHp() < hp0 then
		hit = true
		break
	end
end
shot.Value = "B"
task.wait(2)
check("B_attacks_wall", hit, string.format("goal=%s hp %d -> %d dist=%.1f", tostring(b.RaidGoal), hp0, wallHp(), campDist(b)))
-- C: ทำลายกำแพงข้างๆ ที่ B ตีอยู่ (เยื้องไป 2 ท่อน = ช่องใหม่ในระยะหา) -> ต้องลอดเข้าไป
local target = b.RaidWall
local tk
for k, m in pairs(walls) do
	if m == target then
		tk = k
	end
end
local gapK = tk and ((tk + 2) % N) or math.floor(N / 2) + 2
if walls[gapK] then
	S.BuildingService:Damage(walls[gapK], 99999)
end
task.wait(0.5)
local hpC = wallHp()
t0 = os.clock()
entered = false
while os.clock() - t0 < 22 do
	task.wait(0.5)
	if b.Dead or not b.Root.Parent then
		break
	end
	if campDist(b) < R - 5 then
		entered = true
		break
	end
end
shot.Value = "C"
task.wait(2)
check("C_enters_broken_gap", entered, string.format("dist=%.1f t=%.1f gapK=%s targetK=%s", campDist(b), os.clock() - t0, tostring(gapK), tostring(tk)))
check("C_stops_hitting", wallHp() >= hpC - 40, string.format("hp %d -> %d", hpC, wallHp()))
print(string.format("[AS] GAP TOTAL fails=%d", fails))
print("[TEST] DONE gapprobe")
