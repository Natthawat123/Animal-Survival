--[[
	Classes — คลาสตัวละคร (ซื้อด้วย Ruby ♦️ เซฟข้ามรอบ) แบบร้านคลาสของ 99 Nights
	  - ดาว 1-5 (ความหายาก) · เลเวล 1-3 ต่อคลาส: เก็บสถิติตอนเล่นคลาสนั้นจนครบ หรือจ่าย Ruby "ข้าม"
	  - ทักษะเลเวล 1/2/3 ปลดตามเลเวล (Perks ของเลเวลหลังทับค่าของเลเวลก่อน)
	  - สต็อกร้านสุ่มใหม่ทุกวัน (UTC) ต่อผู้เล่น — คลาสที่ "ไม่มีสต๊อค" ซื้อไม่ได้จนกว่าจะรีโรล/วันใหม่

	Perks ที่ระบบอื่นอ่าน:
		ChopMult, MineMult, DamageMult, BuildDiscount, WallHealthMult, SpeedMult, StaminaMult,
		ElementDamageMult, FuelDrainMult, HungerMult, HealMult, DamageTakenMult, ExtraDrops, WildPeace,
		MaxHealthBonus (+เลือดสูงสุด), Regen (ฟื้นเลือด/วินาที)
]]

local Classes = {}

Classes.Order = {
	"Survivor", "Forager", "Lumberjack", "Medic", "Hunter", "Builder", "Scout", "Elementalist", "Vampire",
	"Sage", -- คลาสพาส (ท้ายสุด) · ปลดล็อกด้วย Game Pass เท่านั้น ไม่มีขายด้วย Ruby
}

Classes.MaxLevel = 3

-- Skills[1..3] = ทักษะเลเวล 1/2/3: { Name, Text, Perks } — Perks ของเลเวลหลังทับค่าเดียวกันของเลเวลก่อน
Classes.Data = {
	Survivor = {
		Name = "Survivor", Thai = "Survivor", Role = "All-Rounder", Stars = 1, Price = 0, Icon = "🔥",
		StartItems = { OldAxe = 1, Torch = 1 },
		Skills = {
			{ Name = "Never Give Up", Text = "Max HP +15 · Hunger 10% slower", Perks = { MaxHealthBonus = 15, HungerMult = 0.9 } },
			{ Name = "Traveler", Text = "Run 5% faster · Stamina +15%", Perks = { SpeedMult = 1.05, StaminaMult = 1.15 } },
			{ Name = "Survival Instinct", Text = "Max HP +25 · Regen 0.3 HP/sec", Perks = { MaxHealthBonus = 25, Regen = 0.3 } },
		},
	},
	Forager = {
		Name = "Forager", Thai = "Forager", Role = "Supplies", Stars = 2, Price = 100, Icon = "🍓",
		StartItems = { OldAxe = 1, Berries = 6 },
		Skills = {
			{ Name = "Big Basket", Text = "Hunting drops +1 extra meat/pelt/bone/fiber", Perks = { ExtraDrops = 1 } },
			{ Name = "Food Expert", Text = "Hunger 25% slower · Food and healing 20% stronger", Perks = { HungerMult = 0.75, HealMult = 1.2 } },
			{ Name = "Full Harvest", Text = "Hunting drops +2 extra meat/pelt/bone/fiber", Perks = { ExtraDrops = 2 } },
		},
	},
	Lumberjack = {
		Name = "Lumberjack", Thai = "Lumberjack", Role = "Gathering", Stars = 2, Price = 150, Icon = "🪓",
		StartItems = { StoneAxe = 1 },
		Skills = {
			{ Name = "Log Arms", Text = "Chop wood x1.6", Perks = { ChopMult = 1.6 } },
			{ Name = "Trusty Axe", Text = "Mine rock and ore x1.4 · Stamina +20%", Perks = { MineMult = 1.4, StaminaMult = 1.2 } },
			{ Name = "Forest Feller", Text = "Chop wood x2.2 · Mine rock/ore x1.6", Perks = { ChopMult = 2.2, MineMult = 1.6 } },
		},
	},
	Medic = {
		Name = "Medic", Thai = "Field Medic", Role = "Support", Stars = 2, Price = 200, Icon = "🩹",
		StartItems = { OldAxe = 1, Bandage = 3 },
		Skills = {
			{ Name = "Healer's Hands", Text = "Bandages, medicine and reviving teammates heal x1.5", Perks = { HealMult = 1.5 } },
			{ Name = "Recovery", Text = "Regen 0.5 HP/sec at all times", Perks = { Regen = 0.5 } },
			{ Name = "Battlefield Doctor", Text = "Healing x2 · Max HP +15", Perks = { HealMult = 2, MaxHealthBonus = 15 } },
		},
	},
	Hunter = {
		Name = "Hunter", Thai = "Hunter", Role = "Combat", Stars = 3, Price = 350, Icon = "🏹",
		StartItems = { OldAxe = 1, Bow = 1 },
		Skills = {
			{ Name = "Hawk Eye", Text = "All weapon damage +15%", Perks = { DamageMult = 1.15 } },
			{ Name = "Never Miss", Text = "Damage +25% · Hunting drops +1 extra meat/pelt/bone/fiber", Perks = { DamageMult = 1.25, ExtraDrops = 1 } },
			{ Name = "Alpha Hunter", Text = "Damage +40% · Run 5% faster", Perks = { DamageMult = 1.4, SpeedMult = 1.05 } },
		},
	},
	Builder = {
		Name = "Builder", Thai = "Builder", Role = "Base Defense", Stars = 3, Price = 400, Icon = "🔨",
		StartItems = { OldAxe = 1, LogWall = 2 },
		Skills = {
			{ Name = "Thrifty Builder", Text = "Buildings cost 20% fewer materials", Perks = { BuildDiscount = 0.2 } },
			{ Name = "Hardwood", Text = "Walls and buildings are x1.5 tougher", Perks = { WallHealthMult = 1.5 } },
			{ Name = "Fortress", Text = "35% fewer materials · Buildings x2 tougher", Perks = { BuildDiscount = 0.35, WallHealthMult = 2 } },
		},
	},
	Scout = {
		Name = "Scout", Thai = "Scout", Role = "Exploration", Stars = 4, Price = 650, Icon = "🧭",
		StartItems = { OldAxe = 1, IronArmor = 1 }, -- เกราะเงิน (เกราะเหล็ก) สวมตั้งแต่เริ่ม
		Skills = {
			{ Name = "Quick Feet", Text = "Run 12% faster", Perks = { SpeedMult = 1.12 } },
			{ Name = "Iron Lungs", Text = "Stamina x1.6 · Hunger 10% slower", Perks = { StaminaMult = 1.6, HungerMult = 0.9 } },
			{ Name = "Shadow of the Wilds", Text = "Run 20% faster · Stamina x2 · Hunting drops +1 extra item", Perks = { SpeedMult = 1.2, StaminaMult = 2, ExtraDrops = 1 } },
		},
	},

	-- พ่อมดมืด: ดาเมจทุกอย่าง +30% · เลเวล 2 = สกิลล่องหน · เลเวล 3 = สกิลอุกกาบาตมืด (SkillService)
	Elementalist = {
		Name = "Dark Sorcerer", Thai = "Dark Sorcerer", Role = "Dark Magic", Stars = 5, Price = 1000, Icon = "🔮",
		StartItems = { OldAxe = 1, ArcaneStaff = 1 }, -- ขวาน (ทุกคลาสมี) + คทาอาคม (อาวุธประจำคลาส · ยิงลูกพลังระเบิด)
		Skills = {
			{ Name = "Dark Power", Text = "All damage +30%", Perks = { DamageMult = 1.3 } },
			{ Name = "Shadow Veil", Text = "Skill: turn invisible and run 50% faster for 4s (breaks when you deal damage) · Cooldown 30s", Perks = { DamageMult = 1.3 },
				Active = { Id = "ShadowVeil", Cooldown = 30, Icon = "👻" } },
			{ Name = "Dark Meteor", Text = "Skill: a dark meteor crashes from the sky, heavy damage in a wide area and leaves a dark fire zone for 10s (burns 2% HP/sec, bosses 5% total) · Cooldown 120s", Perks = { DamageMult = 1.3 },
				Active = { Id = "DarkMeteor", Cooldown = 120, Icon = "☄" } },
		},
	},
	-- แวมไพร์: ฆ่ามอนได้เลือดคืน (KillHealPct = สัดส่วนเลือดสูงสุด) · ตีแรง · เลเวล 3 = สกิลกดเรียกฝูงค้างคาว (SkillService)
	Vampire = {
		Name = "Vampire", Thai = "Vampire", Role = "Lifesteal", Stars = 5, Price = 1000, Icon = "🦇",
		StartItems = { OldAxe = 1, BloodScythe = 1 },
		Skills = {
			{ Name = "Blood Bite", Text = "Heal 2% max HP after every monster kill", Perks = { KillHealPct = 0.02 } },
			{ Name = "Blood Moon", Text = "Attack +30%", Perks = { KillHealPct = 0.02, DamageMult = 1.3 } },
			{ Name = "Swarm", Text = "Skill: summon 5 bats (200 HP) that attack monsters (half damage to bosses) · Lasts 80s · Cooldown 120s · Using it again replaces the old swarm", Perks = { KillHealPct = 0.02, DamageMult = 1.3 },
				Active = { Id = "Swarm", Cooldown = 120, Icon = "🦇" } },
		},
	},
	-- คลาส "พงไพร" (ผู้พิทักษ์ป่า): รางวัล Season Pass สายพรีเมียมขั้น SeasonReward (กดรับเองใน Quests) · ซื้อพาสอย่างเดียวยังไม่ได้ · ไม่อยู่ในสต็อกร้าน
	-- รหัสคลาสยังเป็น "Sage" (คนที่ได้คลาสพาสไปแล้วเซฟไว้ด้วยรหัสนี้) · โมเดล Assets.Characters.Sage
	Sage = {
		Name = "Wildwood Druid", Thai = "Wildwood Druid", Role = "Pass Exclusive", Stars = 5, Price = 0, SeasonReward = 30, Icon = "🌿",
		StartItems = { OldAxe = 1, VerdantStaff = 1 },
		Skills = {
			{ Name = "Forest's Embrace", Text = "Regen 3% HP every 2 seconds", Perks = { RegenPct = 0.015 } },
			{ Name = "Wild Stride", Text = "Run 30% faster", Perks = { RegenPct = 0.015, SpeedMult = 1.3 } },
			{ Name = "Thorn Bind", Text = "Skill: stun nearby monsters for 4s (bosses 2s) and poison them — lose 1% HP/sec for 15s (bosses 4% total) · Cooldown 150s", Perks = { RegenPct = 0.015, SpeedMult = 1.3 },
				Active = { Id = "ThornBind", Cooldown = 150, Icon = "🌿" } },
		},
	},
}

-- สกิลกด (เลเวลที่ปลดแล้วสูงสุดที่มี Active) -> { Id, Cooldown, Icon } หรือ nil
function Classes.ActiveSkill(id, level)
	local c = Classes.Data[id]
	if not c then
		return nil
	end
	for lv = math.clamp(level or 1, 1, Classes.MaxLevel), 1, -1 do
		if c.Skills[lv].Active then
			return c.Skills[lv].Active
		end
	end
	return nil
end

-- สกิลกดทั้งหมดที่ปลดแล้ว (เลเวลน้อย -> มาก) -> { {Id, Cooldown, Icon}, ... }
function Classes.ActiveSkills(id, level)
	local c = Classes.Data[id]
	local out = {}
	for lv = 1, math.clamp(level or 1, 1, Classes.MaxLevel) do
		if c and c.Skills[lv].Active then
			table.insert(out, c.Skills[lv].Active)
		end
	end
	return out
end

-- คลาสที่ต้องมี Game Pass (Data.Pass) ใช้ได้ไหม · data = โปรไฟล์ · player = เช็ก attribute Pass_<key>
function Classes.IsOwned(id, data, player)
	local c = Classes.Data[id]
	if not c then
		return false
	end
	if data and data.Owned and data.Owned[id] then
		return true
	end
	return c.Pass ~= nil and player ~= nil and player:GetAttribute("Pass_" .. c.Pass) == true
end

-- จำนวนคลาสที่สะสมได้ด้วย Ruby (ภารกิจ "สะสมครบทุกคลาส" ไม่นับคลาสพาส)
Classes.CollectCount = 0
for _, id in ipairs(Classes.Order) do
	if not (Classes.Data[id].Pass or Classes.Data[id].SeasonReward) then
		Classes.CollectCount += 1
	end
end

-- ใช้กับโค้ดเก่า: Perks / Desc = ทักษะเลเวล 1
for _, c in pairs(Classes.Data) do
	c.Perks = c.Skills[1].Perks
	c.Desc = c.Skills[1].Name .. ": " .. c.Skills[1].Text
end

-- Perks รวมถึงเลเวลที่ปลดแล้ว
function Classes.PerksFor(id, level)
	local c = Classes.Data[id] or Classes.Data.Survivor
	local out = {}
	for lv = 1, math.clamp(level or 1, 1, Classes.MaxLevel) do
		for k, v in pairs(c.Skills[lv].Perks) do
			out[k] = v
		end
	end
	return out
end

---------------------------------------------------------------- เลเวล
-- ข้อกำหนดขึ้นเลเวล (สถิติสะสมตอนสวมคลาสนั้น · ยอด Lv.3 = ยอดรวมตั้งแต่ Lv.1 · ต้องครบทุกข้อ)
--   แต่ละคลาสมี "งานของคลาส" + รอดกี่คืน (คลาสสายเก็บของไม่ต้องไล่ฆ่า) · ฆ่า = ทุกคนที่ช่วยตีได้นับ (AnimalService:Kill)
--   สถิติ: Kills ฆ่า · Nights รอดคืน · Food เก็บอาหาร · Wood ตัดไม้ · Heals รักษา/ชุบ · Builds วางสิ่งก่อสร้าง · Chests เปิดหีบ/กล่อง
Classes.StatNames = {
	Kills = "Hunt", Nights = "Survive nights", Food = "Gather food", Wood = "Chop wood",
	Heals = "Heal / revive", Builds = "Place buildings", Chests = "Open chests",
}
Classes.StatOrder = { "Kills", "Food", "Wood", "Heals", "Builds", "Chests", "Nights" } -- งานของคลาสก่อน แล้วค่อยรอดคืน

local FIVE_STAR = { [2] = { Kills = 360, Nights = 24 }, [3] = { Kills = 1200, Nights = 60 } }
Classes.LevelReq = {
	Survivor = { [2] = { Kills = 126, Nights = 10 }, [3] = { Kills = 420, Nights = 24 } },
	Forager = { [2] = { Food = 162, Nights = 12 }, [3] = { Food = 540, Nights = 31 } },
	Lumberjack = { [2] = { Wood = 360, Nights = 12 }, [3] = { Wood = 1200, Nights = 31 } },
	Medic = { [2] = { Heals = 48, Nights = 12 }, [3] = { Heals = 156, Nights = 31 } },
	Hunter = { [2] = { Kills = 216, Nights = 16 }, [3] = { Kills = 720, Nights = 38 } },
	Builder = { [2] = { Builds = 60, Nights = 16 }, [3] = { Builds = 192, Nights = 38 } },
	Scout = { [2] = { Chests = 42, Nights = 19 }, [3] = { Chests = 132, Nights = 48 } },
	Elementalist = FIVE_STAR,
	Vampire = FIVE_STAR,
	Sage = FIVE_STAR,
}
-- ราคา Ruby ข้ามเลเวล ตามดาว: [ดาว] = { Lv.2, Lv.3 }
Classes.SkipByStars = { [1] = { 40, 120 }, [2] = { 80, 240 }, [3] = { 120, 360 }, [4] = { 160, 480 }, [5] = { 300, 800 } }

function Classes.Requirement(id, level)
	local t = Classes.LevelReq[id]
	if not t then -- คลาสใหม่ที่ยังไม่ได้ตั้ง: ใช้ตามดาว
		local s = (Classes.Data[id] or Classes.Data.Survivor).Stars
		t = s >= 5 and FIVE_STAR or Classes.LevelReq.Survivor
	end
	return t[level]
end

-- เงื่อนไขของเลเวลนั้นเรียงตาม StatOrder (หน้าร้านคลาสแสดงทีละแถบ)
function Classes.ReqKeys(req)
	local out = {}
	for _, k in ipairs(Classes.StatOrder) do
		if req and req[k] then
			table.insert(out, k)
		end
	end
	return out
end

-- จ่าย Ruby ข้ามไปเลเวลถัดไป
function Classes.SkipPrice(id, level)
	local s = (Classes.Data[id] or Classes.Data.Survivor).Stars
	local p = Classes.SkipByStars[s] or Classes.SkipByStars[5]
	return level == 2 and p[1] or p[2]
end

---------------------------------------------------------------- สต็อกร้าน
Classes.RerollPrice = 25
Classes.StockOdds = { [1] = 0.9, [2] = 0.75, [3] = 0.55, [4] = 0.35, [5] = 0.2 } -- โอกาสมีของต่อดาว
Classes.StarColor = {
	[1] = Color3.fromRGB(170, 176, 186), [2] = Color3.fromRGB(110, 210, 90), [3] = Color3.fromRGB(70, 160, 255),
	[4] = Color3.fromRGB(190, 100, 255), [5] = Color3.fromRGB(255, 160, 40),
}

function Classes.Day(now)
	return math.floor((now or os.time()) / 86400)
end

-- วินาทีที่เหลือก่อนสต็อกรีเซ็ต
function Classes.SecondsToRestock(now)
	now = now or os.time()
	return (Classes.Day(now) + 1) * 86400 - now
end

-- ชุดคลาสที่มีของในวัน/รอบรีโรลนี้ (ผลเหมือนกันทั้ง server และ client)
function Classes.Stock(day, roll, userId)
	local rng = Random.new(day * 7919 + (roll or 0) * 104729 + ((userId or 0) % 100000))
	local stock = {}
	local count = 0
	for _, id in ipairs(Classes.Order) do
		local c = Classes.Data[id]
		if c.Price > 0 and rng:NextNumber() < Classes.StockOdds[c.Stars] then
			stock[id] = true
			count += 1
		end
	end
	if count == 0 then
		stock.Forager = true
	end
	return stock
end

---------------------------------------------------------------- Ruby
-- Ruby ที่ได้ตอนรอดถึงคืน
Classes.NightRewards = { [5] = 5, [10] = 10, [25] = 20, [50] = 40, [75] = 60, [99] = 150 } -- ตอนนี้ไม่ได้ใช้ (DirectorService ปิด Ruby รอดคืนไว้)
Classes.BossReward = { Earth = 2, Water = 3, Air = 4, Fire = 5 } -- Ruby ต่อการฆ่าบอส 1 ครั้ง ตามธาตุ (ทุกคนในระยะได้)
Classes.SpiritReward = { Earth = 1, Water = 2, Air = 3, Fire = 4 } -- Ruby ต่อการช่วยลูกสัตว์ธาตุ 1 ตัว (ทุกคนในรอบได้)
Classes.DailyReward = 5 -- หม้อรางวัลประจำวันในล็อบบี้

return Classes
