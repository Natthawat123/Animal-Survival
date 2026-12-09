--[[ ASPromo (server) — build_rbxlx.py --promo · บอทเล่นเกมให้กล้องถ่ายคลิปโปรโมต TikTok (tools/promo/record_promo.ps1)
	ฝั่งเซิร์ฟเวอร์ = ผู้กำกับฉาก: จัดแคมป์ · วาร์ปผู้เล่น · เรียกสัตว์บุก/บอส · สั่งตี (CombatService:OnAttack ตรงๆ เล็งเป้าจริง)
	ฝั่ง client (ASPromo.client.lua) = กล้องหมุน 90° (อัดจอแนวนอนแล้วหมุนเป็นแนวตั้ง 9:16) + เดิน/หันตัว + ท่าตี
	ลำดับถ่าย: กลางวัน (แคมป์/ตัดไม้/4 ไบโอม) -> กลางคืน (แคมป์มืด/ฝูงบุก/บอส/เครนขึ้นฟ้า) ]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
if not ReplicatedStorage:FindFirstChild("ASPromo") then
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
player:SetAttribute("TestGod", true)
player:SetAttribute("FogPass", true)
D.paused = true -- กลางวันค้างไว้ระหว่างถ่ายฉากกลางวัน

local clientReady, shotDone = false, {}
remote.OnServerEvent:Connect(function(p, kind, name)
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
	for _, n in ipairs({ "Animals", "Drops", "FX" }) do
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

-- ส่งคำสั่งถ่ายให้ client แล้วรอจนจบ (client ตอบ "done")
local function shot(name, data)
	data.Name = name
	shotDone[name] = nil
	remote:FireClient(player, "shot", data)
	local t0 = os.clock()
	repeat
		task.wait(0.1)
	until shotDone[name] or os.clock() - t0 > (data.Dur or 5) + 8
end

-- ตีจริงเล็งเป้า: เซิร์ฟเวอร์เรียก OnAttack ตรง (ไม่พึ่งเมาส์/กล้องที่หมุนอยู่) + client เล่นท่าตี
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

---------------------------------------------------------------- เตรียมแคมป์ให้ดูมีชีวิต
local inv = S.InventoryService
for _, id in ipairs({ "EmberBlade", "IronAxe" }) do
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
local builds = {
	{ "Lantern", 17, 20 }, { "Lantern", 17, 110 }, { "Lantern", 17, 200 }, { "Lantern", 17, 290 },
	{ "Ballista", 27, 65 }, { "Ballista", 27, 245 },
	{ "EmberTotem", 24, 155 }, { "TideTotem", 24, 335 },
	{ "StorageBox", 14, 160 }, { "CookPot", 13, 250 }, { "Bed", 20, 300 },
}
for _, b in ipairs(builds) do
	local kind, rad, deg = b[1], b[2], math.rad(b[3])
	local p = camp + Vector3.new(math.cos(deg) * rad, 0, math.sin(deg) * rad)
	tp(camp + Vector3.new(math.cos(deg) * (rad - 6), 0, math.sin(deg) * (rad - 6)))
	inv:Add(player, kind, 1, true)
	local cf = CFrame.lookAt(g(p), Vector3.new(camp.X, ground(p.X, p.Z), camp.Z))
	local ok = pcall(function()
		return S.BuildingService:Place(player, kind, cf)
	end)
	if not ok then
		print("[AS] PROMO build fail " .. kind)
	end
end
print("[AS] PROMO camp ready")

-- ต้นไม้ใหญ่ใกล้แคมป์ (ตัดไม้)
local tree
do
	local best
	for _, node in ipairs(CollectionService:GetTagged("ResourceNode")) do
		if node:GetAttribute("Node") == "Tree" and node:GetAttribute("Yield") == "Wood" then
			local p = node:GetPivot().Position
			local d = ((p - camp) * Vector3.new(1, 0, 1)).Magnitude
			if d > 45 and d < 140 and (not best or d < best) then
				best, tree = d, node
			end
		end
	end
end

repeat
	task.wait(0.5)
until clientReady
print("[AS] PROMO client ready")
remote:FireClient(player, "begin")
task.wait(6) -- ให้ ffmpeg เริ่มอัด + แฟลชซิงก์

---------------------------------------------------------------- ฉากกลางวัน
st:SetAttribute("PromoPhase", "Day")
tp(camp + Vector3.new(9, 0, 7))
task.wait(1.5)
-- 1) เครนขึ้นเหนือแคมป์กลางวัน
shot("day_camp", {
	Dur = 6, Fov = 52,
	From0 = camp + Vector3.new(-22, 4, -26), From1 = camp + Vector3.new(-40, 46, -52),
	At0 = camp + Vector3.new(0, 3, 0), At1 = camp + Vector3.new(0, 0, 0),
})

-- 2) ตัดไม้ (มุมต่ำ หมุนรอบ)
if tree then
	local tpv = tree:GetPivot().Position
	local away = ((camp - tpv) * Vector3.new(1, 0, 1)).Unit
	local stand = tpv + away * 5
	tp(stand)
	task.wait(1)
	S.InventoryService:EquipItem(player, "IronAxe")
	player:SetAttribute("PromoFace", tpv)
	local side = away:Cross(Vector3.yAxis)
	swingLoop(function()
		return tree.Parent and tree:GetPivot().Position or tpv
	end, 0.55)
	shot("day_chop", {
		Dur = 7, Fov = 50, Rel = "player",
		From0 = side * 9 + away * 1 + Vector3.new(0, 2.6, 0), From1 = -side * 8 + away * 3 + Vector3.new(0, 4, 0),
		At0 = -away * 1.5 + Vector3.new(0, 3.4, 0), At1 = -away * 1.5 + Vector3.new(0, 3.8, 0),
	})
	stopSwing()
else
	print("[AS] PROMO no tree")
end

-- 3) 4 ไบโอม (โดรนบินเหนือ) — ถ่ายทั้งจุดกลางไบโอมและวิหาร เลือกช็อตสวยตอนตัดต่อ
for _, el in ipairs({ "Water", "Earth", "Air", "Fire" }) do
	for _, key in ipairs({ "Site_", "Sanctum_" }) do
		local pos = st:GetAttribute(key .. el)
		if typeof(pos) == "Vector3" then
			tp(pos + Vector3.new(30, 0, 30))
			task.wait(4) -- รอสตรีมแมพรอบๆ
			local c = g(pos)
			local dir = ((c - camp) * Vector3.new(1, 0, 1))
			dir = dir.Magnitude > 1 and dir.Unit or Vector3.zAxis
			local side = dir:Cross(Vector3.yAxis)
			shot("biome_" .. key .. el, {
				Dur = 5, Fov = 58,
				From0 = c - dir * 120 + side * 30 + Vector3.new(0, 70, 0), From1 = c - dir * 60 - side * 15 + Vector3.new(0, 42, 0),
				At0 = c + Vector3.new(0, 6, 0), At1 = c + dir * 20 + Vector3.new(0, 4, 0),
			})
		else
			print("[AS] PROMO missing " .. key .. el)
		end
	end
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

-- 4) ฮุค: กล้องลอยจากป่ามืดเข้าหากองไฟ
tp(camp + Vector3.new(7, 0, 5))
task.wait(1.5)
shot("night_hook", {
	Dur = 6, Fov = 50,
	From0 = camp + Vector3.new(-70, 14, -70), From1 = camp + Vector3.new(-16, 4, -16),
	At0 = camp + Vector3.new(0, 3, 0), At1 = camp + Vector3.new(0, 3.5, 0),
})

-- 5) ฝูงสัตว์บุกแคมป์ + ผู้เล่นสู้
local stand = camp + Vector3.new(30, 0, 0) -- ขอบลานแคมป์ (ไม่มีสิ่งก่อสร้างบังกล้อง) หันออกป่า
tp(stand)
S.InventoryService:EquipItem(player, "EmberBlade")
task.wait(0.5)
local raidIds = { "EmberFox", "MossWolf", "EmberFox", "Thornboar", "SkyLynx", "MossWolf", "EmberFox", "StormRam", "MagmaRhino" }
local function spawnRaid(n, fromDist)
	for i = 1, n do
		local id = raidIds[(i - 1) % #raidIds + 1]
		local ang = math.rad(-35 + (i - 1) * (70 / math.max(1, n - 1)))
		local p = stand + Vector3.new(math.cos(ang) * fromDist, 0, math.sin(ang) * fromDist)
		pcall(function()
			A:Spawn(id, g(p) + Vector3.new(0, 3, 0), { Kind = "Raid", Night = 3 })
		end)
		task.wait(0.08)
	end
end
spawnRaid(9, 70)
-- มุมต่ำหลังผู้เล่น เห็นฝูงวิ่งเข้ามา
shot("raid_charge", {
	Dur = 5, Fov = 54, Rel = "player",
	From0 = Vector3.new(-8, 2.4, 2.5), From1 = Vector3.new(-5.5, 2.8, 3.5),
	At0 = Vector3.new(30, 3, 0), At1 = Vector3.new(18, 3, 0),
})
swingLoop(function()
	local a = nearestAnimal(18)
	return a and a.Root.Position
end, 0.5)
shot("raid_fight", {
	Dur = 7, Fov = 56, Rel = "player",
	From0 = Vector3.new(2, 4.5, -11), From1 = Vector3.new(8, 5, 8),
	At0 = Vector3.new(4, 2.5, 0), At1 = Vector3.new(3, 2.5, 0),
})
spawnRaid(6, 55)
shot("raid_wide", {
	Dur = 6, Fov = 55,
	From0 = camp + Vector3.new(-14, 24, -26), From1 = camp + Vector3.new(-12, 17, 24),
	At0 = stand + Vector3.new(8, 0, 0), At1 = stand + Vector3.new(8, 0, 0),
})
shot("raid_fight2", {
	Dur = 6, Fov = 50, Rel = "player",
	From0 = Vector3.new(-6, 3, 8), From1 = Vector3.new(-9, 3.5, -6),
	At0 = Vector3.new(5, 2.5, 0), At1 = Vector3.new(5, 2.5, 0),
})
stopSwing()
A:ClearKind("Raid")
task.wait(1)

-- 6) บอสโผล่ (ฉากเปิดตัวจริง) + สู้บอส
local bossId = "Solfang"
-- บอสลงกลางลานแคมป์ (โล่ง ไม่มีต้นไม้บัง) · ผู้เล่นยืนอีกฝั่ง
stand = camp + Vector3.new(-16, 0, 6)
tp(stand)
task.wait(1)
local bpos = camp + Vector3.new(20, 0, -4)
local boss
pcall(function()
	local info = Animals.Data[bossId]
	boss = A:Spawn(bossId, g(bpos) + Vector3.new(0, 2, 0), { Kind = "Boss", Night = 3 })
	if boss then
		boss.Model:SetAttribute("IsBoss", true)
		boss.Model:PivotTo(CFrame.lookAt(boss.Model:GetPivot().Position, Vector3.new(stand.X, boss.Model:GetPivot().Position.Y, stand.Z)))
		st:SetAttribute("BossId", bossId)
		st:SetAttribute("BossHP", boss.Hum.MaxHealth)
		st:SetAttribute("BossMaxHP", boss.Hum.MaxHealth)
		A:BeginIntro(boss)
		ctx.FireRun("Cinematic", "BossIntro", { Model = boss.Model, Id = bossId, Name = info.Name, Thai = info.Thai, Element = info.Element })
	end
end)
if boss then
	shot("boss_intro", { Dur = 7, Fov = 52, Rel = "game" }) -- ฉากเปิดตัวบอสของเกมเอง (หมุนเป็นแนวตั้งให้)
	swingLoop(function()
		local a = nearestAnimal(40, true)
		return a and a.Root.Position
	end, 0.5)
	-- ให้ผู้เล่นเดินเข้าไปหาบอส (client เดินตาม PromoChase)
	player:SetAttribute("PromoChase", true)
	shot("boss_fight", { Dur = 8, Fov = 58, Rel = "bossfight" })
	player:SetAttribute("PromoChase", nil)
	stopSwing()
	pcall(function()
		A:Remove(boss)
	end)
	st:SetAttribute("BossId", "")
else
	print("[AS] PROMO no boss")
end

-- 7) เครนขึ้นฟ้าเหนือแคมป์กลางคืน (ตัวนับคืน 1 -> 99)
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
