--[[
	Config — ค่าตั้งต้นของทั้งเกม (แก้ตรงนี้ที่เดียว)
	109 NIGHTS: The Mysterious Portal (เดิมชื่อ Animal Survival)
]]

local Config = {}

Config.GameName = "109 NIGHTS"
Config.Subtitle = "The Mysterious Portal"

---------------------------------------------------------------- แมพ
-- ขนาดแมพ (ด้านละกี่ studs) 6144 = ~1.7 กม. ต่อด้าน / ใส่ 8192 ได้ถ้าเครื่องเซิร์ฟเวอร์ไหว
Config.MapSize = 6144
Config.VoxelRes = 4 -- ความละเอียด Terrain (ห้ามเปลี่ยน)
Config.ChunkVoxels = 48 -- ขนาดชิ้นที่สร้างทีละครั้ง (48 voxel = 192 studs)
Config.WaterLevel = 20 -- ระดับน้ำทะเล (Y)
Config.Seed = nil -- nil = สุ่มใหม่ทุกเซิร์ฟเวอร์ (ไบโอมสลับตำแหน่งทุกรอบ)
Config.PreviewSeed = 99 -- seed ที่ปลั๊กอินใช้สร้างแมพตัวอย่างตอน Edit
Config.HeartRadius = 260 -- ทุ่งกลางรอบกองไฟ (ราบเรียบ ปลอดภัยตอนกลางวัน)
Config.EdgeOcean = 420 -- ขอบแมพเป็นทะเลลึก กันคนออกนอกแมพ
Config.PropDensity = 1.0 -- ความหนาแน่นต้นไม้/หิน (ลดได้ถ้าเครื่องช้า)

---------------------------------------------------------------- เวลา
Config.TotalNights = 109 -- รอดครบ 109 คืน = "พิชิต" (จบเนื้อเรื่อง) แต่เล่นต่อได้ไม่จำกัดเพื่อทำสถิติ
Config.EndlessBossEvery = 25 -- หลังคืน 99: บอสวนกลับมาบุกทุกกี่คืน (124, 149, ...)
Config.DayLength = 150 -- วินาที (2:30 นาที รวมช่วงพลบค่ำ)
Config.DayMaxLength = 240 -- กลางวันยาวรวมได้ไม่เกิน 4 นาที (รวมเวลาที่ได้เพิ่มจากวิหาร/ศาลเจ้า/ตีบอส + พลบค่ำ)
Config.DuskLength = 25 -- ช่วงพลบค่ำ (ท้ายกลางวัน) เตือนว่าฝูงกำลังมา
Config.NightLength = 90 -- 1:30 นาที
Config.BossHoldMax = 120 -- คืนบอส: บอสยังไม่ตายตอนใกล้เช้า -> หยุดนาฬิการอได้สูงสุดกี่วินาที
Config.FirstDayBonus = 0 -- วันแรกยาวเท่าวันอื่น
Config.KrathongNight = 20 -- อีเวนต์ลอยกระทง: ประตูมิติโผล่คืนที่เท่านี้ (รอบละครั้ง · อยู่ถึงคืนถัดไป)
Config.SkyCitadelEnabled = false -- ปราสาทเกาะลอยฟ้า + ดันเจี้ยนชั้น 1 (SkyLighthouseService) · ปิดไว้ก่อน รอทำต่อเป็นอัปเดตหน้า -> true = เปิด
Config.KrathongMax = 20 -- เก็บกระทงได้คนละกี่อัน (กระทงเข้ากระเป๋ากระทง ไว้แลกของที่ร้านงานวัด · ไม่ได้ Ruby)
-- หม้อรางวัลประจำวัน: ต้องเข้าชุมชน (กลุ่ม Roblox) ก่อนถึงรับได้ · ยังไม่เข้า = เด้งหน้าต่าง "เข้าร่วมชุมชน" ให้กด
--   GroupId 0 = ใช้กลุ่มที่เป็นเจ้าของเกมอัตโนมัติ (game.CreatorId) · เกมของ user / เปิดใน Studio ไฟล์ local = ไม่บังคับ
Config.DailyNeedsGroup = true
-- อีเวนต์คริสต์มาส: ต้นคริสต์มาส + ซานต้า ข้างประตูวาปบานที่ 4 ในล็อบบี้ · กดที่ซานต้ารับ Ruby สุ่ม Min-Max วันละครั้ง (วัน UTC)
Config.Christmas = {
	Enabled = true,
	Min = 2,
	Max = 5,
	-- กล่องเพชรชนเผ่า (โถงหัวหน้าหมู่บ้านชนเผ่า): Ruby สุ่ม Min-Max · คนละครั้งต่อหมู่บ้าน
	TribeGem = { Min = 1, Max = 2 },
	-- โมเดลที่สลับเป็นชุดคริสต์มาสตอนเปิดอีเวนต์ (Assets.Props: Xmas<ชื่อ> -> <ชื่อ>)
	SwapProps = { "Chest1", "Chest2", "Chest3", "Chest1Open", "Chest2Open", "Chest3Open", "TribeBoxMon", "TribeBoxBoss", "TribeBoxMonOpen", "TribeBoxBossOpen" },
}
Config.GroupId = 825659092 -- ชุมชน "Follow My Dream" (roblox.com/share/g/825659092)
Config.TreeRegrowSeconds = 900 -- ต้นไม้ที่โค่นแล้วงอกคืนหลัง 15 นาที (เดิม 7) นับแยกทีละต้น (ต้นไหนตัดก่อนงอกก่อน)
Config.AnimalDropMult = 0.7 -- ของที่สัตว์/มอนดรอป (เนื้อ/หนัง/กระดูก/ฯลฯ) คูณเท่านี้ · ไม่รวมบอส

---------------------------------------------------------------- ผู้เล่น
Config.HungerMax = 100
Config.HungerDrainPerSec = 100 / 900 -- หมดใน ~15 นาที (เดิม 9 นาที)
Config.StarveDamagePerSec = 2.5
Config.BreathMax = 20 -- ดำน้ำได้นานสุด (วิ) · หัวจมน้ำ = ลมหายใจลด 1/วิ
Config.BreathRefillPerSec = 6 -- โผล่พ้นน้ำ = ลมหายใจกลับมาเต็มใน ~3 วิ
Config.DrownDamagePerSec = 10 -- ลมหายใจหมด = เสียเลือดต่อวิ
Config.ReviveTime = 3.5
Config.ReviveRange = 10
Config.BaseWalkSpeed = 18
Config.SprintSpeed = 28
Config.StaminaMax = 100
Config.InteractRange = 14
Config.BuildRange = 60

---------------------------------------------------------------- สัตว์
-- สัตว์เกิดได้เฉพาะตัวที่มีโมเดลแล้ว (assets/rbxm/Animals/<Id>.rbxmx) — ตอนนี้มีแค่บอส 4 ไบโอม
Config.AnimalsEnabled = true
Config.LootMult = 0.7 -- ตัวคูณของดรอปทั้งเกม (วัตถุดิบ/แก่นธาตุ เท่านั้น — อาหาร/ยาไม่ลด)
Config.MonsterDamageScale = 0.5 -- ดาเมจมอนทั่วไป (สัตว์ป่า/บุกแคมป์/ผู้พิทักษ์) ที่ตีผู้เล่น — ลดความยาก (เดิม 0.75)
Config.BossHealthScale = 1.05 -- เลือดบอสทุกตัว +5% (คูณบนเลือดตามจำนวนคน)
Config.BossDamageScale = 1.05 -- (+5%) (ตอนนี้ดาเมจบอสตั้งเป็นตัวเลขจริงใน Animals: Damage/SkillDamage) ดาเมจบอส (ตีธรรมดา + สกิลทุกท่า)
Config.BossSkillCooldown = 15 -- (เดิม 20) คูลดาวน์ของแต่ละสกิล (วินาที นับหลังร่ายจบ) · ท่าเดิมใช้ซ้ำได้เมื่อครบเวลานี้ (บอสทุกตัว ทั้งบุกแคมป์/ในรัง)
Config.BossSkillGap = 3 -- (เดิม 5) เว้นระหว่างสกิล (วินาที หลังร่ายจบก่อนร่ายท่าถัดไป) · ไม่มีท่าไหนพร้อม -> รอจนพร้อม
Config.BossCastMult = 1.6 -- (เดิม 1.82) (เดิม 2.6 · ร่ายเร็วขึ้น 30% = x0.7) ท่าร่ายบอสช้าลงกี่เท่า (คูณเวลาง้าง/วงเตือนทุกสกิล · บอสตั้งเองได้ด้วย Info.CastMult)
Config.StalkerStare = 3 -- จิ้งจอกจันทรา (ตัวไล่): จ้องกี่วินาทีก่อนพุ่งตี (เหยื่อไม่ได้ถือคบเพลิง)
Config.BossFirstSkill = 2 -- วินาทีหลังเกิดก่อนร่ายสกิลแรก (เดิม 6)
Config.MaxWildAnimals = 70 -- สัตว์ป่ากลางวันทั้งแมพ
Config.WildSpawnRadius = { Min = 140, Max = 420 } -- เกิดรอบตัวผู้เล่น
Config.WildDespawnRadius = 900
-- สภาพอากาศทั่วไป (WeatherService) · สุ่มมาทุก MinGap-MaxGap วัน อยู่ช่วงกลางวัน · ดาเมจเบามาก ไม่มีทางทำให้ล้ม
Config.Weather = {
	Enabled = true,
	MinGap = 3, MaxGap = 4, ChanceAtMin = 0.5, -- ห่างครั้งก่อนครบ 3 วัน = ลุ้น 50% · ครบ 4 วัน = มาแน่
	Weights = { Clear = 20, Drizzle = 20, Fog = 15, Wind = 15, Heat = 12, Storm = 10, Hail = 8 },
	DamageFloor = 0.2, -- ดาเมจจากอากาศหยุดเมื่อเลือดเหลือ 20%
	ClearSpeed = 1.08,
	DrizzleFuel = 1.2, DrizzleRegrow = 0.7, DrizzleStop = 0.62, RainbowChance = 0.6, RainbowTime = 75,
	FogDensity = 0.82,
	WindSpeed = 0.15, WindFuel = 1.3, WindArrow = 0.07,
	HeatHunger = 1.3, HeatStamina = 1.25,
	StormEvery = { 6, 10 }, StormWarn = 1.6, StormRadius = 7, StormSpread = 12, StormDamage = 2, StormMetalMult = 2, TreeCoal = { 3, 5 },
	HailEvery = 3, HailDamage = 1, HailTreeSafe = 10,
}

-- สภาพอากาศเฉพาะไบโอม (BiomeWeatherService) · ดาเมจเบา 1-2 · หยุดที่เลือด 20% (Weather.DamageFloor)
Config.BiomeWeather = {
	Enabled = true,
	FirstMin = 2, FirstMax = 5, -- รอบแรกของแต่ละไบโอม: วันที่ +2..5 จากต้นรอบ
	GapMin = 4, GapMax = 6, MaxPerDay = 2,
	StartDelay = { 10, 35 }, Duration = { 70, 100 }, TestDuration = 600,
	VolcanoEvery = 3, LavaDamage = 2, EmberChance = 0.4,
	FireStormDamage = 1, TwisterSpeed = 11,
	Pearls = 8, OrcaEvery = 25, WaveEvery = 4, WaveDamage = 1,
	BoltEvery = 5, BoltDamage = 2, FeatherChance = 0.5,
	ColdEvery = 3, ColdDamage = 1, BlizzardSpeed = 0.8,
	Shrooms = 10, ShroomEvery = 20, SporeDizzy = 20,
	QuakeEvery = 20, QuakeWall = 0.05,
}
Config.MaxWaterAnimals = 6 -- สัตว์น้ำ (วาฬ) ว่ายในน้ำลึกพร้อมกันได้สูงสุด (กลางคืนครึ่งเดียว) · แยกโควตาจากสัตว์บก
Config.WaterSpawnRadius = { Min = 50, Max = 260 } -- เกิดในน้ำลึกรอบตัวผู้เล่น (ใกล้พอให้เห็นจากริมน้ำ)
Config.WaterRespawnDelay = 120 -- วาฬตาย/หายไป -> รอกี่วิ ถึงเกิดตัวใหม่ (เดิมเกิดทันที = ตายแล้วเกิดเลย)
Config.WaterSpawnGap = 30 -- เกิดวาฬได้ทีละตัว ห่างกันอย่างน้อยกี่วิ
-- กล่องทั่วแมพ: จำนวนทั้งหมด + จำนวนแต่ละระดับ (ธรรมดา / หายาก / ตำนาน) · วิหาร = ระดับ 3 เสมอ
Config.CrateCount = 40
Config.CrateTierWeight = { 18, 14, 8 }
-- สัตว์ป่ากลางวันมีถิ่นของตัวเอง (ไม่ใช่ฝูงบุกกลางคืน): ไม่ไล่ตามข้ามแมพจนถึงแคมป์
-- ช่วยลูกสัตว์ธาตุสำเร็จ = ข้ามวันตามธาตุ (Air = ไบโอมน้ำแข็ง) · เตียง = 1 วัน
Config.SpiritBonusDays = { Earth = 1, Water = 2, Air = 3, Fire = 4 } -- ช่วยลูกสัตว์: บวกเข้าตัวคูณวัน (ไม้ +1 · น้ำ +2 · น้ำแข็ง +3 · ไฟ +4) · ยังไม่มีตัวคูณ = เริ่มจาก x1
Config.SpiritFireLevel = { Earth = 2, Water = 3, Air = 4, Fire = 5 } -- ปลดผนึกกรงลูกสัตว์ได้เมื่อกองไฟถึงเลเวลนี้ (ดิน 2 · น้ำ 3 · น้ำแข็ง 4 · ไฟ 5)
Config.FightDayBonus = 60 -- เริ่มสู้บอสในรังตอนกลางวัน = กลางวัน +1 นาที (รังละครั้งต่อวัน · บอสเกิดใหม่ทุก 15 นาที) · ศาลเจ้า/วิหาร +1 นาทีตอนเข้าครั้งแรกเท่านั้น
Config.ShrineGuardianMult = 1.53 -- มอนในดันช่วยลูกสัตว์ (ผู้เฝ้าศาล ทุกเวฟ): เลือด + ดาเมจ x1.53 (เดิม 1.5 เพิ่มอีก 2%)
Config.WildLeash = 70 -- รัศมีถิ่นจากจุดเกิด (stud) · ผู้เล่นออกนอกถิ่น +40 = เลิกไล่ แล้วเดินกลับถิ่น
Config.WildChaseTime = 14 -- ไล่ไม่ถึงตัวนานเกินนี้ (วินาที) = เลิกไล่
Config.WildGiveUpTime = 10 -- เลิกไล่แล้ว ไม่สนใจคนนั้นอีกกี่วินาที
Config.RaidSpawnRadius = { Min = 220, Max = 320 } -- ฝูงบุกเกิดรอบกองไฟ
Config.MaxRaidAnimals = 18 -- สัตว์บุกพร้อมกันสูงสุด (เดิม 55) · คืนบุก x1.5 / พระจันทร์เลือด x2 (Nights.RaidCapMult)
Config.RaidFireHitPct = 0.02 -- ฝูงบุกตีกองไฟ 1 ครั้ง = ลดเชื้อเพลิง 2% ของความจุกองไฟ (บุกกองไฟจนดับ แล้วค่อยหันมาตีคน)
Config.RaidBosses = false -- บอสบุกแคมป์คืน 25/50/75/99 (ปิด: บอสอยู่ในรังเท่านั้น)
Config.AnimalThinkRate = 0.25 -- วินาทีต่อรอบคิดของ AI

---------------------------------------------------------------- นักพัฒนา
-- UserId ที่ใช้เครื่องมือ DEV (F8) ในเกมจริงได้ (ใน Studio และเจ้าของเกมใช้ได้เสมอ)
Config.DevUserIds = {}

---------------------------------------------------------------- อันดับ (ทั้งเกม ทุกเซิร์ฟเวอร์)
Config.LeaderboardStore = "BestNight_v2" -- OrderedDataStore ของ "คืนที่รอดนานสุด"
Config.LeaderboardSize = 10

---------------------------------------------------------------- ร้านค้า Robux / Game Pass / Badge
-- ⚠ ต้องสร้างของจริงใน Creator Hub ก่อน แล้วเอาเลข ID มาใส่ตรงนี้ (0 = ยังไม่ตั้ง → ปุ่มขึ้นว่า "เร็วๆ นี้" ไม่พัง)
--   Developer Product: Creator Hub → เกม → การสร้างรายได้ → ผลิตภัณฑ์สำหรับนักพัฒนา
--   Game Pass       : Creator Hub → เกม → การสร้างรายได้ → บัตรผ่าน
--   Badge           : Creator Hub → เกม → การมีส่วนร่วม → ป้าย
Config.DiamondPacks = {
	{ Id = "Pack1", ProductId = 3726330739, Diamonds = 60, Bonus = 0, Robux = 59, Icon = "♦️", Name = "Small Ruby Pouch" },
	{ Id = "Pack2", ProductId = 3726331233, Diamonds = 150, Bonus = 15, Robux = 149, Icon = "♦️", Name = "Ruby Pouch" },
	{ Id = "Pack3", ProductId = 3726331718, Diamonds = 320, Bonus = 50, Robux = 299, Icon = "💰", Name = "Ruby Chest", Tag = "Popular" },
	{ Id = "Pack4", ProductId = 3726332457, Diamonds = 700, Bonus = 150, Robux = 599, Icon = "👑", Name = "Huge Ruby Pile" },
	{ Id = "Pack5", ProductId = 3726332759, Diamonds = 1500, Bonus = 400, Robux = 1199, Icon = "🏆", Name = "King's Treasure", Tag = "Best Value" },
}
-- Game Pass (ซื้อครั้งเดียว) · PassId 0 = ยังไม่ได้สร้างใน Creator Hub
Config.GamePasses = {
	{ Id = "SeasonPass", PassId = 2063569631, Robux = 599, Icon = "🎟", Name = "Season Pass", Desc = "Unlocks the Season Pass premium track every season · More Ruby + special titles/title colors · Wildwood Druid class" },
	{ Id = "SaveRun", PassId = 2064000575, Robux = 799, Icon = "💾", Name = "Save Run", Desc = "Retired — owners got 1 free world (Worlds menu)" }, -- เลิกขาย: แทนด้วยสร้างโลกจ่ายต่อครั้ง (Config.WorldProductId)
}
-- คืนชีพทันที (Developer Product ซื้อซ้ำได้) · 0 = ยังไม่ได้สร้าง -> ไม่มีปุ่มซื้อ
Config.ReviveProductId = 3726412294
-- ชุบทั้งทีมจ่ายทีเดียว (ราคาเดียว 129 Robux ไม่ว่ากี่คน): Developer Product "Revive All" · 0 = ยังไม่ตั้ง -> ซื้อทีละคนแทน
Config.ReviveAllProductId = 3728747675
Config.ReviveAllRobux = 129 -- ราคาที่โชว์ระหว่างรอดึงราคาจริงจาก Roblox
Config.WorldRobux = 399 -- ราคาที่โชว์ระหว่างรอดึงราคาจริง
Config.WorldProductId = 3728749227 -- Developer Product "Create World" 399 Robux (จ่ายต่อ 1 โลก) · 0 = Studio สร้างฟรี / เกมจริงปิดปุ่มสร้าง
Config.WorldMaxSlots = 5 -- เก็บโลกได้สูงสุดกี่โลกต่อคน
Config.WorldNightGate = 20 -- เข้าห้องโลกได้ถึงคืน = คืนที่ตัวเองเคยรอดไกลสุด + เท่านี้ (ยังไม่เคยเล่น = คืน 20)
Config.WorldMaxSize = 8 -- คนในห้องโลกสูงสุด (เซิร์ฟเวอร์ทีมต้องรับได้ >= เท่านี้: Creator Hub > Places > Server size)
-- ล้มหมดทั้งทีม: รอให้กดคืนชีพก่อนแพ้กี่วินาที (มีสินค้าคืนชีพ/ตั๋วคืนชีพ) · ไม่มี = 2 วินาทีเหมือนเดิม
Config.WipeGrace = 30
-- ป้าย Roblox: Stat = ค่าในเซฟที่ใช้เช็ก, Need = ต้องถึงเท่าไร
Config.Badges = {
	{ Id = "Welcome", BadgeId = 0, Name = "Welcome to the Wilds", Stat = "Joined", Need = 1 },
	{ Id = "Night5", BadgeId = 0, Name = "Survive to Night 5", Stat = "BestNight", Need = 5 },
	{ Id = "Night10", BadgeId = 0, Name = "Survive to Night 10", Stat = "BestNight", Need = 10 },
	{ Id = "Night25", BadgeId = 0, Name = "Survive to Night 25", Stat = "BestNight", Need = 25 },
	{ Id = "Night50", BadgeId = 0, Name = "Survive to Night 50", Stat = "BestNight", Need = 50 },
	{ Id = "Night109", BadgeId = 0, Name = "Conquer 109 Nights", Stat = "BestNight", Need = 109 },
	{ Id = "Night150", BadgeId = 0, Name = "Legend of the Wilds (150 Nights)", Stat = "BestNight", Need = 150 },
	{ Id = "Boss1", BadgeId = 0, Name = "Beast Slayer", Stat = "BossKills", Need = 1 },
	{ Id = "Spirits4", BadgeId = 0, Name = "Guardian of Four Elements", Stat = "TrueEndings", Need = 1 },
	{ Id = "Kills250", BadgeId = 0, Name = "Master Hunter (250 kills)", Stat = "Kills", Need = 250 },
}

---------------------------------------------------------------- การทดสอบ
-- ReplicatedStorage.ASAutoTest มีอยู่ = โหมดทดสอบ: แมพเล็ก เวลาเร็ว
function Config.ApplyTestOverrides()
	Config.MapSize = 2048
	Config.DayLength = 80
	Config.FirstDayBonus = 0
	Config.NightLength = 35
	Config.DuskLength = 8
	Config.PropDensity = 0.5
end

return Config
