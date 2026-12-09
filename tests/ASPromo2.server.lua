--[[ ASPromo2 (server) — build_rbxlx.py --promo2 · คลิปโปรโมตชุด 2: คลาส 5 ดาว (สกิลกด) + บอสธาตุ 4 ตัว + หมู่บ้าน/ป้อมชนเผ่า
	ใช้กล้อง/ซ่อน UI/แฟลชซิงก์ของ ASPromo.client.lua ตัวเดิม · อัดด้วย tools/promo/record_promo.ps1 -PlaceName AnimalSurvival_PROMO2.rbxlx -OutDir build\promo2
	ตัดต่อ: python tools/promo/make_promo2.py
	ลำดับถ่าย: กลางวัน (หมู่บ้าน -> ป้อม -> บอส 4 ตัวในไบโอมของมัน) -> กลางคืน (ฮุค -> 3 คลาสใช้สกิลใส่ฝูงสัตว์ -> เครนขึ้นฟ้า) ]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
if not ReplicatedStorage:FindFirstChild("ASPromo2") then
	return
end
local remote = Instance.new("RemoteEvent")
remote.Name = "PromoCmd"
remote.Parent = ReplicatedStorage

local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
repeat
	task.wait(1)
until player:GetAttribute("InRun") and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
task.wait(4)
local ctx = require(game:GetService("ServerScriptService").Server.RejoinService).ctx
local S = ctx.Services
local D, A, C = S.DirectorService, S.AnimalService, S.CombatService
local st = ctx.State
local Animals = require(ReplicatedStorage.Shared.Animals)
local camp = ctx.CampPosition
local inv = S.InventoryService
player:SetAttribute("TestGod", true)
player:SetAttribute("FogPass", true)
D.paused = true

local clientReady, shotDone = false, {}
remote.OnServerEvent:Connect(function(_, kind, name)
	if kind == "ready" then
		clientReady = true
	elseif kind == "done" then
		shotDone[name] = true
	end
end)

local function root()
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end

local function ground(x, z)
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	local ex = { player.Character }
	for _, n in ipairs({ "Animals", "Drops", "FX", "Summons" }) do
		if workspace:FindFirstChild(n) then
			table.insert(ex, workspace[n])
		end
	end
	rp.FilterDescendantsInstances = ex
	local hit = workspace:Raycast(Vector3.new(x, 900, z), Vector3.new(0, -1800, 0), rp)
	return hit and hit.Position.Y or (ctx.Layout and ctx.Layout:HeightAt(x, z) or camp.Y)
end

local function g(v)
	return Vector3.new(v.X, ground(v.X, v.Z), v.Z)
end

local function tp(pos)
	S.DevService:Teleport(player, pos)
	task.wait(0.3)
end

local function shot(name, data)
	data.Name = name
	shotDone[name] = nil
	remote:FireClient(player, "shot", data)
	local t0 = os.clock()
	repeat
		task.wait(0.1)
	until shotDone[name] or os.clock() - t0 > (data.Dur or 5) + 8
end

local swinging
local function swingLoop(getTarget, period)
	local token = {}
	swinging = token
	task.spawn(function()
		while swinging == token do
			local r = root()
			local tpos = getTarget()
			if r and tpos then
				local dir = (tpos - r.Position)
				if dir.Magnitude > 0.1 then
					player:SetAttribute("PromoFace", tpos)
					pcall(function()
						C.lastAttack[player] = 0
						C:OnAttack(player, dir.Unit)
					end)
					player:SetAttribute("PromoSwing", os.clock())
				end
			end
			task.wait(period or 0.62)
		end
	end)
end
local function stopSwing()
	swinging = nil
	player:SetAttribute("PromoFace", nil)
end

local function nearestAnimal(radius, bossOnly)
	local r = root()
	if not r then
		return nil
	end
	local best, bd
	for _, a in ipairs(A:All()) do
		if not a.Dead and a.Root and C.Hittable(a) and a.Info.Behaviour ~= "Passive" and (not bossOnly or a.Kind == "Boss") then
			local d = (a.Root.Position - r.Position).Magnitude
			if d < radius and (not bd or d < bd) then
				best, bd = a, d
			end
		end
	end
	return best, bd
end

local function equip(id)
	inv:Add(player, id, 1, true)
	task.wait(0.2)
	pcall(function()
		inv:EquipItem(player, id)
	end)
end

local function setClass(id)
	player:SetAttribute("Class", id)
	player:SetAttribute("ClassLevel", 3)
	pcall(function()
		S.SurvivalService:OnClassChosen(player, id)
	end)
	task.wait(0.3)
	S.SkillService:Refresh(player)
end

local function useSkill(id, aim)
	player:SetAttribute("SkillReady_" .. id, 0)
	local ok, res = pcall(function()
		return S.SkillService:Use(player, id, aim)
	end)
	print("[AS] PROMO skill " .. id .. " -> " .. tostring(ok and res))
end

---------------------------------------------------------------- แคมป์ (ให้ฉากกลางคืนมีไฟ/สิ่งก่อสร้าง)
for _, id in ipairs({ "EmberBlade" }) do
	inv:Add(player, id, 1, true)
end
pcall(function()
	local cs = S.CampService
	cs.level = 3
	cs.fuel = cs:Info().MaxFuel
	cs:UpdateVisual()
	cs:Publish()
	cs:AddFuel(1e6)
end)
for _, b in ipairs({
	{ "Lantern", 17, 20 }, { "Lantern", 17, 110 }, { "Lantern", 17, 200 }, { "Lantern", 17, 290 },
	{ "Ballista", 27, 65 }, { "Ballista", 27, 245 }, { "EmberTotem", 24, 155 }, { "TideTotem", 24, 335 },
}) do
	local kind, rad, deg = b[1], b[2], math.rad(b[3])
	local p = camp + Vector3.new(math.cos(deg) * rad, 0, math.sin(deg) * rad)
	tp(camp + Vector3.new(math.cos(deg) * (rad - 6), 0, math.sin(deg) * (rad - 6)))
	inv:Add(player, kind, 1, true)
	pcall(function()
		S.BuildingService:Place(player, kind, CFrame.lookAt(g(p), Vector3.new(camp.X, ground(p.X, p.Z), camp.Z)))
	end)
end
print("[AS] PROMO camp ready")

repeat
	task.wait(0.5)
until clientReady
remote:FireClient(player, "begin")
task.wait(6)

---------------------------------------------------------------- กลางวัน: หมู่บ้านชนเผ่า + ป้อม
st:SetAttribute("PromoPhase", "Day")
local villages = {}
for _, v in ipairs(CollectionService:GetTagged("Village")) do
	if v:IsDescendantOf(workspace) then
		table.insert(villages, v)
	end
end
local pickV = {}
for _, want in ipairs({ "Earth", "Water", "Air" }) do
	for _, v in ipairs(villages) do
		if not v:GetAttribute("Capital") and v:GetAttribute("Element") == want and #pickV == 0 then
			table.insert(pickV, v)
		end
	end
end
for _, v in ipairs(villages) do
	if v:GetAttribute("Capital") then
		table.insert(pickV, v)
		break
	end
end
print("[AS] PROMO villages " .. #villages .. " picked " .. #pickV)
equip("EmberBlade")
if ReplicatedStorage:FindFirstChild("ASPromo2Retake") then
	pickV = {} -- ถ่ายซ่อม: หมู่บ้านใช้เทคแรก
end
for i, v in ipairs(pickV) do
	local cap = v:GetAttribute("Capital")
	local c = v:GetAttribute("Center")
	c = typeof(c) == "Vector3" and c or v:GetPivot().Position
	c = g(c)
	local dir = ((c - camp) * Vector3.new(1, 0, 1))
	dir = dir.Magnitude > 1 and dir.Unit or Vector3.zAxis
	local side = dir:Cross(Vector3.yAxis)
	local R = cap and 150 or 95
	-- ยืนหน้าหมู่บ้าน (ทหารตื่น) รอสตรีม + ทหารออกมาประจำหอ
	tp(c - dir * (R * 0.55))
	task.wait(6)
	shot("village" .. i .. "_drone", {
		Dur = 6, Fov = 60,
		From0 = c - dir * R * 1.5 + side * R * 0.5 + Vector3.new(0, R * 0.75, 0),
		From1 = c - dir * R * 0.9 - side * R * 0.35 + Vector3.new(0, R * 0.42, 0),
		At0 = c + Vector3.new(0, 4, 0), At1 = c + dir * 10 + Vector3.new(0, 2, 0),
	})
	-- เดินเข้าลาน สู้ทหาร (มุมต่ำหลังผู้เล่น -> หมุนข้าง)
	tp(c - dir * (cap and 40 or 22))
	task.wait(1.2)
	swingLoop(function()
		local a = nearestAnimal(20)
		return a and a.Root.Position
	end, 0.5)
	player:SetAttribute("PromoFace", c)
	shot("village" .. i .. "_fight", {
		Dur = 7, Fov = 58, Rel = "player",
		From0 = -dir * 10 + side * 4 + Vector3.new(0, 4, 0), From1 = side * 11 - dir * 3 + Vector3.new(0, 5, 0),
		At0 = dir * 14 + Vector3.new(0, 3, 0), At1 = dir * 6 + Vector3.new(0, 2.5, 0),
	})
	stopSwing()
end
A:ClearKind("Village")

---------------------------------------------------------------- กลางวัน: บอส 4 ตัว ในไบโอมของมัน
local BOSSES = { { "Terragon", "Earth" }, { "Leviathan", "Water" }, { "TempestRoc", "Air" }, { "Solfang", "Fire" } }
for _, bk in ipairs(BOSSES) do
	local bossId, el = bk[1], bk[2]
	-- ใช้บอสประจำรังตัวจริง (เดิมเรียกบอสเพิ่ม -> รังตื่นด้วย = บอสซ้อน 2 ตัว)
	local lair = S.SpiritService.lairs and S.SpiritService.lairs[el]
	if not lair then
		print("[AS] PROMO missing lair " .. el)
		continue
	end
	local c = g(lair.Pos)
	local dir = ((c - camp) * Vector3.new(1, 0, 1))
	dir = dir.Magnitude > 1 and dir.Unit or Vector3.zAxis
	local stand = g(c - dir * 40)
	-- ไปรอนอกรัง (ยังไม่ตื่น) ให้แมพสตรีม แล้วค่อยเดินเข้าระยะ
	tp(g(c - dir * 260))
	task.wait(4)
	if lair.Boss and not lair.Boss.Dead then
		pcall(function()
			A:Remove(lair.Boss)
		end)
		lair.Boss = nil
	end
	tp(stand)
	local t0 = os.clock()
	repeat
		task.wait(0.1)
	until (lair.Boss and lair.Boss.Model) or os.clock() - t0 > 2.5
	if not (lair.Boss and lair.Boss.Model) then
		pcall(function()
			S.SpiritService:WakeLair(lair, player)
		end)
	end
	local boss = lair.Boss
	if not (boss and boss.Model) then
		print("[AS] PROMO no boss " .. bossId)
		continue
	end
	boss.Model:SetAttribute("PromoBoss", true)
	local n = 0
	for _, m in ipairs(workspace.Animals:GetChildren()) do
		if m:GetAttribute("IsBoss") then
			n += 1
		end
	end
	print("[AS] PROMO boss " .. bossId .. " bosses in world=" .. n)
	shot("boss_" .. bossId .. "_intro", { Dur = 7, Fov = 52, Rel = "game" })
	-- สู้: บังคับให้บอสร่ายสกิลถี่ๆ (ไม่ต้องรอคูลดาวน์) ให้เห็นท่าในคลิป
	local forcing = true
	task.spawn(function()
		while forcing do
			if not boss.Casting then
				boss.NextAbility = 0
				boss.SkillReady = {}
			end
			task.wait(0.4)
		end
	end)
	swingLoop(function()
		local a = nearestAnimal(45, true)
		return a and a.Root.Position
	end, 0.5)
	player:SetAttribute("PromoChase", true)
	shot("boss_" .. bossId .. "_fight", { Dur = 11, Fov = 60, Rel = "bossfight" })
	player:SetAttribute("PromoChase", nil)
	forcing = false
	stopSwing()
	local bm = boss.Model
	if bm then
		bm:SetAttribute("IsBoss", nil)
		bm:SetAttribute("PromoBoss", nil)
	end
	pcall(function()
		A:Remove(boss)
	end)
	task.wait(0.5)
	if bm and bm.Parent then
		bm:Destroy()
	end
	st:SetAttribute("BossId", "")
	task.wait(1)
end

if ReplicatedStorage:FindFirstChild("ASPromo2BossOnly") then -- ถ่ายซ่อมเฉพาะบอส
	remote:FireClient(player, "end")
	task.wait(3)
	print("[TEST] DONE promo")
	return
end

---------------------------------------------------------------- ข้ามไปกลางคืน
tp(camp + Vector3.new(10, 0, 8))
D.paused = false
for _ = 1, 4 do
	if st:GetAttribute("Phase") == "Night" then
		break
	end
	D.skip = true
	task.wait(1)
end
local t = 0
repeat
	task.wait(0.5)
	t += 0.5
until st:GetAttribute("Phase") == "Night" or t > 20
D.paused = true
A:ClearKind("Raid")
task.wait(3)
st:SetAttribute("PromoPhase", "Night")
print("[AS] PROMO night phase=" .. tostring(st:GetAttribute("Phase")))

-- ฮุค: ป่ามืดเข้าหากองไฟ
tp(camp + Vector3.new(7, 0, 5))
task.wait(1.5)
shot("night_hook", {
	Dur = 6, Fov = 50,
	From0 = camp + Vector3.new(-70, 14, -70), From1 = camp + Vector3.new(-16, 4, -16),
	At0 = camp + Vector3.new(0, 3, 0), At1 = camp + Vector3.new(0, 3.5, 0),
})

---------------------------------------------------------------- กลางคืน: คลาส 5 ดาว ใช้สกิลใส่ฝูงสัตว์
local stand = camp + Vector3.new(44, 0, 0) -- นอกรั้วแคมป์ (รั้วไม่บังกล้อง)
do -- ไฟส่องตัวผู้เล่น+ฝูงสัตว์ (นอกแคมป์มืด)
	local r = root()
	if r then
		local l = Instance.new("PointLight")
		l.Name = "PromoLight"
		l.Range = 42
		l.Brightness = 1.6
		l.Color = Color3.fromRGB(255, 226, 190)
		l.Parent = r
	end
end
local raidIds = { "EmberFox", "MossWolf", "Thornboar", "SkyLynx", "MossWolf", "EmberFox", "StormRam", "MagmaRhino" }
local function spawnRaid(n, fromDist, spread)
	spread = spread or 70
	for i = 1, n do
		local id = raidIds[(i - 1) % #raidIds + 1]
		local ang = math.rad(-spread / 2 + (i - 1) * (spread / math.max(1, n - 1)))
		local p = stand + Vector3.new(math.cos(ang) * fromDist, 0, math.sin(ang) * fromDist)
		pcall(function()
			A:Spawn(id, g(p) + Vector3.new(0, 3, 0), { Kind = "Raid", Night = 3 })
		end)
		task.wait(0.06)
	end
end
local function fightMobs()
	swingLoop(function()
		local a = nearestAnimal(22)
		return a and a.Root.Position
	end, 0.55)
end

-- 1) พ่อมดมืด: ล่องหน -> อุกกาบาตมืด
setClass("Elementalist")
tp(stand)
equip("ArcaneStaff")
task.wait(0.5)
player:SetAttribute("PromoFace", stand + Vector3.new(40, 0, 0))
task.delay(1.4, function()
	useSkill("ShadowVeil")
end)
shot("cls_sorc_veil", {
	Dur = 4.5, Fov = 46, Rel = "player",
	From0 = Vector3.new(9, 3.2, 5), From1 = Vector3.new(7, 2.6, -6),
	At0 = Vector3.new(0, 2.8, 0), At1 = Vector3.new(0, 2.4, 0),
})
player:SetAttribute("SkillVeilUntil", 0)
pcall(function()
	S.SkillService:BreakVeil(player)
end)
spawnRaid(8, 46)
task.wait(1.8)
player:SetAttribute("PromoFace", stand + Vector3.new(40, 0, 0))
task.delay(1.0, function()
	local a = nearestAnimal(100)
	useSkill("DarkMeteor", a and a.Root.Position or stand + Vector3.new(30, 0, 0))
end)
shot("cls_sorc_meteor", {
	Dur = 7, Fov = 60, Rel = "player",
	From0 = Vector3.new(4, 9, -24), From1 = Vector3.new(10, 14, -28),
	At0 = Vector3.new(20, 2, 0), At1 = Vector3.new(24, 0, 0),
})
fightMobs()
shot("cls_sorc_fight", {
	Dur = 5, Fov = 56, Rel = "player",
	From0 = Vector3.new(2, 4, 12), From1 = Vector3.new(-3, 4.5, 10),
	At0 = Vector3.new(8, 2.5, 0), At1 = Vector3.new(8, 2.5, 0),
})
stopSwing()
A:ClearKind("Raid")
task.wait(1)

-- 2) แวมไพร์: ฝูงค้างคาว
setClass("Vampire")
tp(stand)
equip("BloodScythe")
spawnRaid(7, 34)
task.wait(0.8)
task.delay(0.8, function()
	useSkill("Swarm")
end)
fightMobs()
shot("cls_vamp_swarm", {
	Dur = 8, Fov = 56, Rel = "player",
	From0 = Vector3.new(0, 3.5, 10), From1 = Vector3.new(2, 9, -16),
	At0 = Vector3.new(8, 3.5, 0), At1 = Vector3.new(12, 2, 0),
})
shot("cls_vamp_fight", {
	Dur = 5, Fov = 52, Rel = "player",
	From0 = Vector3.new(7, 3, -8), From1 = Vector3.new(9, 3.5, 6),
	At0 = Vector3.new(4, 2.5, 0), At1 = Vector3.new(4, 2.5, 0),
})
stopSwing()
pcall(function()
	S.SkillService:Dismiss(player)
end)
A:ClearKind("Raid")
task.wait(1)

-- 3) ผู้พิทักษ์ป่า: หนามพันธนาการ (ฝูงเข้ามาใกล้ก่อนแล้วตรึงทั้งฝูง)
setClass("Sage")
tp(stand)
equip("VerdantStaff")
spawnRaid(9, 30, 140)
task.wait(2.2)
task.delay(1.0, function()
	useSkill("ThornBind")
end)
shot("cls_druid_bind", {
	Dur = 7, Fov = 62, Rel = "player",
	From0 = Vector3.new(0, 18, -22), From1 = Vector3.new(4, 24, 22),
	At0 = Vector3.new(8, 0, 0), At1 = Vector3.new(8, 0, 0),
})
fightMobs()
shot("cls_druid_fight", {
	Dur = 5, Fov = 54, Rel = "player",
	From0 = Vector3.new(1, 3, -11), From1 = Vector3.new(-2, 3.5, 11),
	At0 = Vector3.new(7, 2.5, 0), At1 = Vector3.new(7, 2.5, 0),
})
stopSwing()
A:ClearKind("Raid")
task.wait(1)

-- เครนขึ้นฟ้าเหนือแคมป์กลางคืน (ตัวนับคืน 1 -> 109)
tp(camp + Vector3.new(7, 0, 5))
task.wait(1.5)
shot("night_crane", {
	Dur = 6, Fov = 55,
	From0 = camp + Vector3.new(10, 5, 12), From1 = camp + Vector3.new(30, 95, 36),
	At0 = camp + Vector3.new(0, 3, 0), At1 = camp + Vector3.new(0, 0, 0),
})

remote:FireClient(player, "end")
task.wait(3)
print("[TEST] DONE promo")
