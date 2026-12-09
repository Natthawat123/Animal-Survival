--[[
	Items — ไอเทมทั้งหมด
	Category: Resource / Food / Essence / Medical / Tool / Structure / Relic / Armor
	Fuel = ค่าเชื้อเพลิงเมื่อโยนเข้ากองไฟ
]]

local Items = {}

Items.Data = {
	-- ทรัพยากรพื้นฐาน
	Wood = { Name = "Wood", Thai = "Wood", Category = "Resource", Fuel = 15, Color = Color3.fromRGB(150, 104, 62) },
	Stone = { Name = "Stone", Thai = "Stone", Category = "Resource", Color = Color3.fromRGB(150, 150, 156) },
	Fiber = { Name = "Fiber", Thai = "Fiber", Category = "Resource", Color = Color3.fromRGB(170, 200, 110) },
	Iron = { Name = "Iron Ore", Thai = "Iron Ore", Category = "Resource", Color = Color3.fromRGB(196, 150, 120) },
	Coal = { Name = "Coal", Thai = "Coal", Category = "Resource", Color = Color3.fromRGB(40, 40, 44) },
	Pelt = { Name = "Pelt", Thai = "Pelt", Category = "Resource", Color = Color3.fromRGB(160, 120, 84) },
	Bone = { Name = "Bone", Thai = "Bone", Category = "Resource", Color = Color3.fromRGB(232, 226, 206) },

	-- อาหาร (Food = เติมความอิ่ม, Heal = เติมเลือด)
	Berries = { Name = "Berries", Thai = "Berries", Category = "Food", Food = 12, Heal = 2, Color = Color3.fromRGB(196, 40, 90) },
	RawMeat = { Name = "Raw Meat", Thai = "Raw Meat", Category = "Food", Food = 8, Heal = -4, CooksInto = "CookedMeat", Color = Color3.fromRGB(220, 90, 90) },
	CookedMeat = { Name = "Cooked Meat", Thai = "Cooked Meat", Category = "Food", Food = 32, Heal = 8, Color = Color3.fromRGB(150, 76, 40) },
	-- ปลา: ตกด้วยเบ็ด (FishingService) -> ย่างที่กองไฟ
	RawFish = { Name = "Raw Fish", Thai = "Raw Fish", Category = "Food", Food = 6, Heal = -2, CooksInto = "CookedFish", Color = Color3.fromRGB(120, 170, 200) },
	CookedFish = { Name = "Grilled Fish", Thai = "Grilled Fish", Category = "Food", Food = 24, Heal = 10, Color = Color3.fromRGB(196, 130, 60) },
	Stew = { Name = "Hearty Stew", Thai = "Hot Stew", Category = "Food", Food = 60, Heal = 35, Color = Color3.fromRGB(214, 130, 60) },
	-- Stamina = เติมสตามิน่าเต็มหลอด · Full = { Mult, Time } หิวช้าลงชั่วคราว
	BerryJuice = { Name = "Berry Juice", Thai = "Berry Juice", Category = "Food", Food = 20, Stamina = true, Color = Color3.fromRGB(150, 40, 110) },
	-- เห็ดเรืองแสง (ฝนสปอร์ในไบโอมดิน) + ยาจากที่ทำยา (BrewStand · BrewService) · กินแล้วได้บัฟชั่วคราว (Potion = ชนิด)
	GlowShroom = { Name = "Glow Shroom", Thai = "Glow Shroom", Category = "Food", Food = 4, Heal = 2, Color = Color3.fromRGB(120, 255, 170), Tint = Color3.fromRGB(110, 235, 170) }, -- โมเดลเห็ด (Assets.Items.GlowShroom) ย้อมเขียวเรือง
	SwiftPotion = { Name = "Swift Potion", Thai = "Swift Potion", Category = "Food", Food = 0, Potion = "Swift", Color = Color3.fromRGB(90, 220, 255) },
	RegenPotion = { Name = "Regen Potion", Thai = "Regen Potion", Category = "Food", Food = 0, Potion = "Regen", Color = Color3.fromRGB(255, 90, 120) },
	SightPotion = { Name = "Night Sight Potion", Thai = "Night Sight Potion", Category = "Food", Food = 0, Potion = "Sight", Color = Color3.fromRGB(255, 230, 90) },
	WardPotion = { Name = "Ward Potion", Thai = "Ward Potion", Category = "Food", Food = 0, Potion = "Ward", Color = Color3.fromRGB(170, 120, 255) },
	BerryPie = { Name = "Berry Pie", Thai = "Berry Pie", Category = "Food", Food = 40, Full = { Mult = 0.5, Time = 120 }, Color = Color3.fromRGB(80, 70, 190) },

	-- พลังธาตุ (ได้จากคริสตัลและสัตว์ธาตุ)
	TerraCore = { Name = "Terra Core", Thai = "Terra Core", Category = "Essence", Element = "Earth", Color = Color3.fromRGB(140, 220, 90) },
	TidePearl = { Name = "Tide Pearl", Thai = "Tide Pearl", Category = "Essence", Element = "Water", Color = Color3.fromRGB(110, 200, 255) },
	GaleFeather = { Name = "Frost Feather", Thai = "Frost Feather", Category = "Essence", Element = "Air", Color = Color3.fromRGB(226, 238, 255) },
	EmberShard = { Name = "Ember Shard", Thai = "Ember Shard", Category = "Essence", Element = "Fire", Color = Color3.fromRGB(255, 120, 40) },
	-- หัวใจอสูร 4 ธาตุ (ดรอปจากบอสธาตุนั้น ทั้งรังบอสและคืนบุก) · Model = ใช้โมเดลของไอเทมอื่น + Tint ย้อมสี
	TerraHeart = { Name = "Terra Heart", Thai = "Earth Beast Heart", Category = "Relic", Element = "Earth", Model = "BeastHeart", Tint = Color3.fromRGB(120, 235, 90), Color = Color3.fromRGB(120, 235, 90) },
	TideHeart = { Name = "Tide Heart", Thai = "Water Beast Heart", Category = "Relic", Element = "Water", Model = "BeastHeart", Tint = Color3.fromRGB(80, 190, 255), Color = Color3.fromRGB(80, 190, 255) },
	FrostHeart = { Name = "Frost Heart", Thai = "Frost Beast Heart", Category = "Relic", Element = "Air", Model = "BeastHeart", Tint = Color3.fromRGB(205, 235, 255), Color = Color3.fromRGB(205, 235, 255) },
	EmberHeart = { Name = "Ember Heart", Thai = "Fire Beast Heart", Category = "Relic", Element = "Fire", Model = "BeastHeart", Tint = Color3.fromRGB(255, 120, 40), Color = Color3.fromRGB(255, 120, 40) },

	-- หินกะโหลกชนเผ่า (หีบหัวหน้าเผ่าในหมู่บ้านดิน/น้ำ/ลม) · ครบ 3 ก้อน = เปิดประตูป้อมชนเผ่าที่ไบโอมไฟ
	SkullStoneEarth = { Quest = true, Name = "Earth Skull Stone", Thai = "Earth Skull Stone", Category = "Relic", Element = "Earth", Model = "Stone", Tint = Color3.fromRGB(120, 235, 90), Color = Color3.fromRGB(120, 235, 90) },
	SkullStoneWater = { Quest = true, Name = "Water Skull Stone", Thai = "Water Skull Stone", Category = "Relic", Element = "Water", Model = "Stone", Tint = Color3.fromRGB(80, 190, 255), Color = Color3.fromRGB(80, 190, 255) },
	PlayerBody = { Quest = true, Name = "Teammate's Body", Thai = "Teammate's Body", Category = "Body", Color = Color3.fromRGB(200, 120, 120) }, -- ร่างเพื่อนที่ตาย (BodyService)
	SkullStoneAir = { Quest = true, Name = "Frost Skull Stone", Thai = "Frost Skull Stone", Category = "Relic", Element = "Air", Model = "Stone", Tint = Color3.fromRGB(215, 240, 255), Color = Color3.fromRGB(215, 240, 255) },

	-- ยา
	Bandage = { Name = "Bandage", Thai = "Bandage", Category = "Medical", Heal = 35, Revive = true, Color = Color3.fromRGB(240, 236, 220) },
	Medkit = { Name = "Medkit", Thai = "First Aid Kit", Category = "Medical", Heal = 100, Revive = true, Color = Color3.fromRGB(230, 60, 60) },
	HerbSalve = { Name = "Herb Salve", Thai = "Herbal Medicine", Category = "Medical", Heal = 20, Color = Color3.fromRGB(90, 190, 200) },

	-- เครื่องมือ / อาวุธ (สร้างเป็น Tool ใน Backpack)
	OldAxe = { Name = "Old Axe", Thai = "Old Axe", Category = "Tool" },
	-- กระสอบ (อยู่ในช่อง Tool ด้านล่าง) — ใส่ของได้ตามความจุ
	OldSack = { Name = "Old Sack", Thai = "Old Sack", Category = "Tool" },
	GoodSack = { Name = "Good Sack", Thai = "Good Sack", Category = "Tool" },
	GiantSack = { Name = "Giant Sack", Thai = "Giant Sack", Category = "Tool" },
	StoneAxe = { Name = "Stone Axe", Thai = "Stone Axe", Category = "Tool" },
	IronAxe = { Name = "Iron Axe", Thai = "Iron Axe", Category = "Tool" },
	Pickaxe = { Name = "Pickaxe", Thai = "Pickaxe", Category = "Tool" },
	BuildHammer = { Name = "Builder's Hammer", Thai = "Builder's Hammer", Category = "Tool" }, -- ย้าย/รื้อสิ่งก่อสร้าง
	Spear = { Name = "Bone Spear", Thai = "Bone Spear", Category = "Tool" },
	Torch = { Name = "Torch", Thai = "Torch", Category = "Tool" },
	FishingRod = { Name = "Fishing Rod", Thai = "Fishing Rod", Category = "Tool" },
	Bow = { Name = "Hunter Bow", Thai = "Hunter's Bow", Category = "Tool" },
	TerraHammer = { Name = "Terra Hammer", Thai = "Terra Hammer", Category = "Tool", Element = "Earth" },
	TidalTrident = { Name = "Tidal Trident", Thai = "Tide Trident", Category = "Tool", Element = "Water" },
	GaleBow = { Name = "Gale Longbow", Thai = "Storm Bow", Category = "Tool", Element = "Air" },
	EmberBlade = { Name = "Ember Greatsword", Thai = "Ember Greatsword", Category = "Tool", Element = "Fire" },
	FourfoldBlade = { Name = "Fourfold Blade", Thai = "Four-Element Sword", Category = "Tool", Element = "All" },
	EmberStaff = { Name = "Ember Staff", Thai = "Fire Staff", Category = "Tool", Element = "Fire" },
	-- อาวุธทั่วไป (Creator Store) · คราฟต์ที่โต๊ะ Lv1-4 + สุ่มได้จากกล่อง 3 ระดับ
	Dagger = { Name = "Hunting Knife", Thai = "Hunting Knife", Category = "Tool" },
	SpikedClub = { Name = "Spiked Club", Thai = "Spiked Club", Category = "Tool" },
	IronSword = { Name = "Iron Sword", Thai = "Iron Sword", Category = "Tool" },
	Mace = { Name = "Morning Star", Thai = "Morning Star", Category = "Tool" },
	Crossbow = { Name = "Crossbow", Thai = "Crossbow", Category = "Tool" },
	Katana = { Name = "Katana", Thai = "Katana", Category = "Tool" },
	WarHammer = { Name = "War Hammer", Thai = "War Hammer", Category = "Tool" },
	Scythe = { Name = "Reaper Scythe", Thai = "Reaper Scythe", Category = "Tool" },
	-- อาวุธประจำคลาส 5 ดาว (ได้ตอนเริ่มรอบ ไม่มีสูตรคราฟต์) · โมเดล Import 3D -> assets/rbxm/Weapons/<Id>
	ArcaneStaff = { Name = "Arcane Staff", Thai = "Arcane Staff", Category = "Tool", Element = "All" },
	BloodScythe = { Name = "Blood Reaper", Thai = "Blood Reaper", Category = "Tool" },
	VerdantStaff = { Name = "Verdant Staff", Thai = "Verdant Staff", Category = "Tool", Element = "Earth" },
	-- อาวุธชนเผ่ากะโหลก (ดรอปจากกล่องบอสในป้อมไบโอมไฟ · Meshy: 3D Model/ชนเผ่า/อาวุธดรอปในกล่องไบโอมไฟ)
	TribeSpear = { Name = "Skull Tribe Spear", Thai = "Skull Tribe Spear", Category = "Tool", Element = "Fire" },
	TribeBow = { Name = "Skull Tribe Bow", Thai = "Skull Tribe Bow", Category = "Tool" },
	TribeShield = { Name = "Skull Tribe Shield", Thai = "Skull Tribe Shield", Category = "Tool" },

	-- เกราะ (คราฟต์แล้วสวมทันที ไม่กินที่กระสอบ · ArmorHP = เลือดสูงสุดเพิ่ม · Tier สูงกว่าเปลี่ยนทับได้)
	WoodArmor = { Name = "Wood Armor", Thai = "Wood Armor", Category = "Armor", ArmorHP = 20, Tier = 1, Color = Color3.fromRGB(150, 104, 62) },
	IronArmor = { Name = "Iron Armor", Thai = "Iron Armor", Category = "Armor", ArmorHP = 40, Tier = 2, Color = Color3.fromRGB(196, 200, 210) },
	GoldArmor = { Name = "Gold Armor", Thai = "Gold Armor", Category = "Armor", ArmorHP = 60, Tier = 3, Color = Color3.fromRGB(240, 196, 70) },
	-- หน้ากากชนเผ่า: ช่องสวมหัวแยกจากเกราะลำตัว (attribute "Mask") · เก็บแล้วสวมเอง (InventoryService.Add) · ดรอปจากกล่องหมู่บ้านชนเผ่า
	TribeMask = { Name = "Skull Tribe Mask", Thai = "Skull Tribe Mask", Category = "Armor", Slot = "Head", ArmorHP = 30, Tier = 0, Color = Color3.fromRGB(234, 224, 198) },

	-- สิ่งก่อสร้าง (เก็บเป็นชุด แล้วกด B เพื่อวาง)
	LogWall = { Name = "Log Wall", Thai = "Wood Wall", Category = "Structure" },
	StoneWall = { Name = "Stone Wall", Thai = "Stone Wall", Category = "Structure" },
	WoodDoor = { Name = "Wood Door", Thai = "Wood Door", Category = "Structure" }, -- ผนังไม้มีประตู เปิด/ปิดได้ · ต่อกับกำแพงได้
	StorageBox = { Name = "Storage Box", Thai = "Storage Box", Category = "Structure" }, -- เก็บของ 20 ชิ้น
	BigStorageBox = { Name = "Big Storage Box", Thai = "Big Storage Box", Category = "Structure" }, -- เก็บของ 40 ชิ้น
	SpikeTrap = { Name = "Spike Trap", Thai = "Spike Trap", Category = "Structure" },
	Lantern = { Name = "Lantern", Thai = "Lantern", Category = "Structure" },
	Ballista = { Name = "Ballista", Thai = "Ballista", Category = "Structure" },
	Bed = { Name = "Bed", Thai = "Bed (+1 Day)", Category = "Structure" },
	Bed2 = { Name = "Royal Bed", Thai = "Royal Bed (+1 Day)", Category = "Structure" }, -- เตียง 2 (โต๊ะเลเวล 4)
	FarmPlot = { Name = "Farm Plot", Thai = "Berry Patch", Category = "Structure" },
	CookPot = { Name = "Cook Pot", Thai = "Stew Pot", Category = "Structure" },
	BrewStand = { Name = "Brewing Cauldron", Thai = "Brewing Cauldron", Category = "Structure" }, -- ที่ทำยา: เห็ดเรืองแสง -> ยา 4 ชนิด (BrewService)
	TerraTotem = { Name = "Terra Totem", Thai = "Earth Pillar", Category = "Structure", Element = "Earth" },
	TideTotem = { Name = "Tide Totem", Thai = "Water Pillar", Category = "Structure", Element = "Water" },
	GaleTotem = { Name = "Gale Totem", Thai = "Frost Pillar", Category = "Structure", Element = "Air" },
	EmberTotem = { Name = "Ember Totem", Thai = "Fire Pillar", Category = "Structure", Element = "Fire" },
	SunBeacon = { Name = "Sun Beacon", Thai = "Solar Beacon", Category = "Structure" },
	Teleporter = { Name = "Waystone", Thai = "Waystone Teleporter", Category = "Structure", IconProp = "RuneStoneLP" }, -- วาร์ประหว่างหินวาร์ป (TeleporterService) · วางได้ทุกที่ในแมพ
}

-- ค่าคราฟต์แบบ "อะไรก็ได้ในกลุ่ม" (ใช้ใน Cost เหมือนไอเทม เช่น AnyEssence = 2 -> แก่นธาตุธาตุไหนก็ได้รวม 2)
Items.AnyGroups = {
	AnyEssence = { "TerraCore", "TidePearl", "GaleFeather", "EmberShard" },
	AnyHeart = { "TerraHeart", "TideHeart", "FrostHeart", "EmberHeart" },
}
Items.AnyThai = { AnyEssence = "Element Essence (any element)", AnyHeart = "Beast Heart (any element)" }
-- ของประจำธาตุ
Items.ElementEssence = { Earth = "TerraCore", Water = "TidePearl", Air = "GaleFeather", Fire = "EmberShard" }
Items.ElementHeart = { Earth = "TerraHeart", Water = "TideHeart", Air = "FrostHeart", Fire = "EmberHeart" }

-- ความจุกระสอบ (หน่วย = ของ 1 ชิ้น) · ใช้ใบที่ดีที่สุดที่มี
Items.Sacks = { OldSack = 10, GoodSack = 20, GiantSack = 30 }
Items.SackColor = { OldSack = Color3.fromRGB(150, 120, 80), GoodSack = Color3.fromRGB(110, 140, 90), GiantSack = Color3.fromRGB(150, 90, 60) }

-- ของที่กินที่ในกระสอบ (เครื่องมือ/สิ่งก่อสร้างไม่นับ)
function Items.Bulk(id)
	local d = Items.Data[id]
	-- ยา (ผ้าพันแผล/ชุดปฐมพยาบาล) อยู่ช่องของตัวเองในแถบเครื่องมือ ไม่กินที่กระสอบ
	return d ~= nil and d.Category ~= "Tool" and d.Category ~= "Structure" and d.Category ~= "Medical" and d.Category ~= "Armor"
end

-- เก็บใส่กล่องเก็บของได้ไหม (StorageService): ของในกระสอบ + เครื่องมือ/อาวุธ/ยา/สิ่งก่อสร้างในแถบ
--   ยกเว้น กระสอบ (มีใบเดียว) · เกราะ/หน้ากาก (สวมอยู่) · สิ่งก่อสร้างที่จำกัดจำนวน (Limits) เช็กแยกที่ StorageService/Menus
function Items.Storable(id)
	local d = Items.Data[id]
	return d ~= nil and not Items.Sacks[id] and d.Category ~= "Armor" and d.Category ~= "Body" and d.Slot ~= "Head"
end

-- ค่าของเครื่องมือ: Damage ต่อสัตว์, Chop = ตัดไม้, Mine = ขุดหิน/แร่, Range, Cooldown
Items.Tools = {
	OldAxe = { Damage = 11, Chop = 1, Mine = 0.5, Range = 9, Cooldown = 0.6, Kind = "Axe" },
	StoneAxe = { Damage = 16, Chop = 2, Mine = 1, Range = 9, Cooldown = 0.55, Kind = "Axe" },
	IronAxe = { Damage = 24, Chop = 3, Mine = 1.5, Range = 10, Cooldown = 0.5, Kind = "Axe" },
	Pickaxe = { Damage = 14, Chop = 0.5, Mine = 3, Range = 9, Cooldown = 0.6, Kind = "Pick" },
	-- ค้อนช่าง: ถือแล้วคลิกสิ่งก่อสร้าง = เมนูย้าย/รื้อ (BuildHammer.lua) · ตีสัตว์ได้นิดหน่อย
	BuildHammer = { Damage = 6, Chop = 0, Mine = 0, Range = 8, Cooldown = 0.5, Kind = "Hammer", Builder = true },
	Spear = { Damage = 30, Chop = 0.3, Mine = 0.2, Range = 13, Cooldown = 0.7, Kind = "Spear" },
	Torch = { Damage = 8, Chop = 0, Mine = 0, Range = 8, Cooldown = 0.5, Kind = "Torch", Light = 28, Burn = 4 },
	-- เบ็ดตกปลา: คลิกน้ำ = เหวี่ยงเบ็ด · ปลากินเหยื่อ (!) คลิกอีกที = ดึงขึ้น (FishingClient/FishingService) · ไม่ใช้ตี
	FishingRod = { Damage = 3, Chop = 0, Mine = 0, Range = 7, Cooldown = 0.6, Kind = "Rod", Fishing = true },
	Bow = { Damage = 28, Chop = 0, Mine = 0, Range = 160, Cooldown = 0.9, Kind = "Bow", Projectile = "Arrow" },
	TerraHammer = { Fx = "Terra", Damage = 95, Chop = 2, Mine = 4, Range = 11, Cooldown = 1.0, Kind = "Hammer", Aoe = 12, Element = "Earth" },
	TidalTrident = { Fx = "Tide", Damage = 60, Chop = 0.5, Mine = 0.5, Range = 15, Cooldown = 0.6, Kind = "Spear", Slow = 0.5, Element = "Water" },
	GaleBow = { Fx = "Gale", Damage = 55, Chop = 0, Mine = 0, Range = 220, Cooldown = 0.55, Kind = "Bow", Projectile = "GaleArrow", Pierce = 3, Element = "Air" },
	EmberBlade = { Fx = "Ember", Damage = 78, Chop = 2.5, Mine = 1, Range = 12, Cooldown = 0.75, Kind = "Sword", Burn = 10, Light = 20, Element = "Fire" },
	FourfoldBlade = { Fx = "Prism", Damage = 100, Chop = 4, Mine = 4, Range = 14, Cooldown = 0.6, Kind = "Sword", Aoe = 10, Burn = 12, Slow = 0.6, Light = 30, Element = "All" },
	-- คทา: ตีแล้วปล่อยลูกไฟพุ่งไปทางที่เล็ง (ระเบิดวงเล็ก + ติดไฟ) · ยืนชิดต้นไม้/หิน = ฟาดตัด/ทุบได้ (แทนขวาน)
	EmberStaff = { Damage = 20, Chop = 0, Mine = 0, Range = 9, Cooldown = 0.7, Kind = "Staff", Bolt = { Speed = 150, Range = 140, Blast = 7, Size = 1.6, FxScale = 0.08, ImpactScale = 0.22 }, Burn = 4, Light = 16, Element = "Fire" },
	Dagger = { Damage = 15, Chop = 0.3, Mine = 0.2, Range = 7, Cooldown = 0.32, Kind = "Sword" },
	SpikedClub = { Damage = 26, Chop = 0.5, Mine = 0.8, Range = 9, Cooldown = 0.75, Kind = "Hammer" },
	IronSword = { Damage = 34, Chop = 0.8, Mine = 0.3, Range = 11, Cooldown = 0.55, Kind = "Sword" },
	Mace = { Damage = 40, Chop = 0.5, Mine = 1.5, Range = 10, Cooldown = 0.85, Kind = "Hammer", Aoe = 6 },
	Crossbow = { Damage = 44, Chop = 0, Mine = 0, Range = 200, Cooldown = 1.1, Kind = "Bow", Projectile = "Arrow" },
	Katana = { Damage = 38, Chop = 1, Mine = 0.3, Range = 12, Cooldown = 0.45, Kind = "Sword" },
	WarHammer = { Damage = 68, Chop = 1.5, Mine = 4.5, Range = 12, Cooldown = 1.1, Kind = "Hammer", Aoe = 11 },
	Scythe = { Damage = 44, Chop = 2, Mine = 0.5, Range = 15, Cooldown = 0.8, Kind = "Sword", Aoe = 8 },
	ArcaneStaff = { Fx = "Arcane", Damage = 34, Chop = 0, Mine = 0, Range = 9, Cooldown = 0.6, Kind = "Staff", Bolt = { Speed = 170, Range = 150, Blast = 9, Size = 1.8, FxScale = 0.03, ImpactScale = 0.08 }, Burn = 4, Light = 16, Element = "All" },
	BloodScythe = { Fx = "Blood", Damage = 46, Chop = 1.5, Mine = 0.5, Range = 14, Cooldown = 0.72, Kind = "Sword", Aoe = 8 }, -- ดาเมจเดิม 54 · แวมไพร์ Lv.2+ (+30%) = ตีละ 60
	TribeSpear = { Damage = 64, Chop = 0.5, Mine = 0.3, Range = 15, Cooldown = 0.62, Kind = "Spear", Burn = 6, Element = "Fire" },
	TribeBow = { Damage = 58, Chop = 0, Mine = 0, Range = 210, Cooldown = 0.6, Kind = "Bow", Projectile = "Arrow", Pierce = 2 },
	TribeShield = { Damage = 0, Chop = 0, Mine = 0, Range = 0, Cooldown = 0.75, Kind = "Shield", Guard = 0.5 }, -- โล่: ตีไม่ได้ (Kind Shield) · ถืออยู่รับดาเมจน้อยลง 50% (SurvivalService:Damage)
	VerdantStaff = { Fx = "Verdant", Damage = 30, Chop = 0, Mine = 0, Range = 9, Cooldown = 0.6, Kind = "Staff", Bolt = { Speed = 150, Range = 140, Blast = 8, Size = 1.6, FxScale = 0.03, ImpactScale = 0.07 }, Slow = 0.5, Light = 12, Element = "Earth" },
}

-- อาวุธที่เก็บซ้ำได้หลายชิ้น: แต่ละชิ้นเป็น Tool แยกช่องในแถบ (ไม่รวมกอง) · เครื่องมือ/กระสอบ/อาวุธอาชีพ = ชนิดละ 1 เหมือนเดิม
Items.MultiTools = {
	Spear = true, Bow = true, Dagger = true, SpikedClub = true, IronSword = true, Mace = true,
	Crossbow = true, Katana = true, WarHammer = true, Scythe = true,
	TerraHammer = true, TidalTrident = true, GaleBow = true, EmberBlade = true, FourfoldBlade = true,
	TribeSpear = true, TribeBow = true, TribeShield = true,
}
function Items.IsMulti(id)
	return Items.MultiTools[id] == true
end

-- ค่าของสิ่งก่อสร้าง
-- Breakable = true: สัตว์/บอสตีพังได้ (ทุกอย่าง ยกเว้นเตียง 2 แบบ ที่ไม่มีวันพัง)
Items.Structures = {
	LogWall = { Health = 300, Breakable = true, Size = Vector3.new(12, 10, 2.5) },
	StoneWall = { Health = 600, Breakable = true, Size = Vector3.new(12, 12, 3.5) },
	WoodDoor = { Health = 300, Breakable = true, Size = Vector3.new(12, 10, 2.5) }, -- ผนังไม้ + บานประตู (StorageService เปิด/ปิด)
	StorageBox = { Health = 200, Breakable = true, Size = Vector3.new(4.6, 4, 3.6), Storage = 20 }, -- Storage = เก็บได้กี่ชิ้น (ของในกระสอบ)
	BigStorageBox = { Health = 300, Breakable = true, Size = Vector3.new(8.8, 4, 3.6), Storage = 40 },
	SpikeTrap = { Health = 200, Breakable = true, Size = Vector3.new(8, 2, 8), Damage = 3, Tick = 0.8 },
	Lantern = { Health = 120, Breakable = true, Size = Vector3.new(2, 9, 2), Light = 45 },
	Ballista = { Health = 400, Breakable = true, Size = Vector3.new(9, 16, 9), Damage = 15, Range = 120, Cooldown = 1.6 },
	Bed = { Health = 150, Size = Vector3.new(6.8, 5.2, 8) }, -- เตียงไม้ (3D Model/bad · Cozy Wooden Bed)
	Bed2 = { Health = 250, Size = Vector3.new(7.6, 6, 8) }, -- เตียงม่านม่วง (3D Model/bad · Royal Violet Canopy)
	FarmPlot = { Health = 150, Breakable = true, Size = Vector3.new(10, 1.5, 10), GrowTime = 180, Yield = 12 }, -- ปลูก 3 นาที ลูกออก 12 ลูก (ต้นละ 2)
	CookPot = { Health = 200, Breakable = true, Size = Vector3.new(5, 5, 5) },
	BrewStand = { Health = 200, Breakable = true, Size = Vector3.new(5, 5, 5) },
	TerraTotem = { Health = 600, Breakable = true, Size = Vector3.new(5, 10, 5), GroundLow = 1.7, Radius = 70, Element = "Earth", Heal = 20, HealEvery = 2 }, -- ซ่อมสิ่งก่อสร้างรอบๆ ทุก 2 วิ ครั้งละ 20
	TideTotem = { Health = 600, Breakable = true, Size = Vector3.new(5, 10, 5), GroundLow = 1.7, Radius = 70, Element = "Water", Slow = 0.15 }, -- สัตว์ในรัศมีเดินช้าลง 15%
	GaleTotem = { Health = 600, Breakable = true, Size = Vector3.new(5, 10, 5), GroundLow = 1.7, Radius = 60, Element = "Air", GustEvery = 5 }, -- ผลักสัตว์ออกทุก 5 วิ
	EmberTotem = { Health = 600, Breakable = true, Size = Vector3.new(5, 10, 5), GroundLow = 1.7, Radius = 55, Element = "Fire", Damage = 6, Tick = 1 }, -- เผาสัตว์รอบๆ ทุก 1 วิ ครั้งละ 6 (มีเลขเด้ง)
	SunBeacon = { Health = 2000, Breakable = true, Size = Vector3.new(10, 40, 10), Light = 160 },
	Teleporter = { Health = 500, Breakable = true, Size = Vector3.new(10, 4, 10), Anywhere = true, GroundRadius = 4.6 }, -- GroundRadius = ลานกว้าง: วางที่ระดับพื้นต่ำสุดใต้ขอบลาน (ไม่ลอยบนพื้นเอียง) -- Anywhere = วางนอกเขตแคมป์ได้ (ทั่วแมพ)
}

-- อัปเกรดสิ่งก่อสร้าง 3 เลเวล (ที่โต๊ะคราฟต์ แท็บสิ่งก่อสร้าง · BuildingService:UpgradeKind)
--   จ่ายครั้งเดียวต่อชนิด = ทุกตัวที่วางอยู่ + ที่จะวางต่อจากนี้ ขึ้นเลเวลนั้น (เดิม: กด E ค้างทีละตัว + ใช้เหล็ก ยากไป)
--   [lv] = Cost + ค่าที่ทับ Items.Structures เดิม (Health = เลือดเต็มที่เลเวลนั้น)
--   หอธนู: ไม้ + หิน · เสาธาตุ: หิน + แก่นธาตุของเสานั้น
Items.MaxStructLevel = 3
Items.StructUpgrades = {
	Ballista = {
		[2] = { Cost = { Wood = 30, Stone = 20, Fiber = 12 }, Health = 550, Damage = 22, Cooldown = 1.4, Range = 135 },
		[3] = { Cost = { Wood = 55, Stone = 40, Fiber = 24, Iron = 10 }, Health = 700, Damage = 30, Cooldown = 1.2, Range = 150 },
	},
	TerraTotem = {
		[2] = { Cost = { Stone = 25, Iron = 8, TerraCore = 5 }, Health = 750, Heal = 30, Radius = 78 },
		[3] = { Cost = { Stone = 45, Iron = 16, Coal = 10, TerraCore = 10 }, Health = 900, Heal = 40, Radius = 86 },
	},
	TideTotem = {
		[2] = { Cost = { Stone = 25, Iron = 8, TidePearl = 5 }, Health = 750, Slow = 0.22, Radius = 78 },
		[3] = { Cost = { Stone = 45, Iron = 16, Coal = 10, TidePearl = 10 }, Health = 900, Slow = 0.3, Radius = 86 },
	},
	GaleTotem = {
		[2] = { Cost = { Stone = 25, Iron = 8, GaleFeather = 5 }, Health = 750, GustEvery = 4.2, Radius = 68 },
		[3] = { Cost = { Stone = 45, Iron = 16, Coal = 10, GaleFeather = 10 }, Health = 900, GustEvery = 3.5, Radius = 76 },
	},
	EmberTotem = {
		[2] = { Cost = { Stone = 25, Iron = 8, EmberShard = 5 }, Health = 750, Damage = 9, Radius = 62 },
		[3] = { Cost = { Stone = 45, Iron = 16, Coal = 10, EmberShard = 10 }, Health = 900, Damage = 12, Radius = 70 },
	},
}
Items.StructUpgradeOrder = { "Ballista", "TerraTotem", "TideTotem", "GaleTotem", "EmberTotem" }

-- ค่าสิ่งก่อสร้างตามเลเวล (เลเวล 1 = Items.Structures เดิม) · แคชไว้ ไม่สร้างตารางใหม่ทุกครั้ง
local specCache = {}
function Items.StructSpec(kind, level)
	local base = Items.Structures[kind]
	local ups = Items.StructUpgrades[kind]
	level = math.clamp(math.floor(level or 1), 1, Items.MaxStructLevel)
	if not (base and ups and level > 1) then
		return base
	end
	local key = kind .. level
	if specCache[key] then
		return specCache[key]
	end
	local out = table.clone(base)
	for lv = 2, level do
		for k, v in pairs(ups[lv] or {}) do
			if k ~= "Cost" then
				out[k] = v
			end
		end
	end
	specCache[key] = out
	return out
end

-- คำอธิบายสั้น (ภาษาไทย) ใช้ในกล่องรายละเอียดไอเทม (ItemTooltip)
Items.Desc = {
	Wood = "Wood from trees. Used for almost everything and can be thrown into the campfire",
	Stone = "Mined from rocks. Used for tools and walls",
	Fiber = "Fiber from hunting (hare, crocodile, crab, octopus, snow bull, fire ram) / chests / supply crates · Used for bandages, bows and sacks",
	Iron = "Iron ore from ore rocks. Used for weapons and high-level items",
	Coal = "Coal. Premium fuel that keeps the campfire burning long",
	Pelt = "Animal pelt. Used for sacks/beds and trading with the wandering trader",
	Bone = "Animal bone. Used for spears and the Giant Sack",
	Berries = "Fresh berries. Eat to ease hunger · Make berry juice/herbal medicine (Bench Lv.1) · Plant patches · Pies and stew at the Stew Pot",
	BerryJuice = "Fresh-squeezed berry juice. Eases hunger and fully refills stamina",
	BerryPie = "Berry pie from the Stew Pot. Very filling, hunger drops half as fast for 2 minutes",
	RawMeat = "Raw meat. Edible but costs HP — cook it at the campfire first",
	CookedMeat = "Juicy cooked meat. Eases a lot of hunger",
	RawFish = "Raw fish. Edible but costs HP — grill it at the campfire first",
	CookedFish = "Grilled fish. Eases hunger and heals a little",
	Stew = "Hot stew from the Stew Pot. Keeps you full for long and heals a lot",
	TerraCore = "Earth essence · Break green crystals in the Earth forest / chests / meteors / sanctums / Earth boss · Used for the Terra Hammer, Earth Pillar, bench and campfire upgrades",
	TidePearl = "Water essence · Break blue crystals in Whirlpool Lake / chests / meteors / sanctums / Water boss · Used for the Trident, Water Pillar, bench and campfire upgrades",
	GaleFeather = "Frost essence · Break white crystals in Skyreach Highlands / chests / meteors / sanctums / Frost boss · Used for the Storm Bow, Frost Pillar, bench and campfire upgrades",
	EmberShard = "Fire essence · Break orange crystals in the volcano / chests / meteors / sanctums / Fire boss · Used for the Ember Greatsword, Fire Pillar, Beacon · Strong fuel",
	TerraHeart = "Heart of the Earth boss (Golgran) · Used for the Terra Hammer and the Four-Element Sword",
	TideHeart = "Heart of the Water boss (Tyrannomosa) · Used for the Tide Trident and the Four-Element Sword",
	FrostHeart = "Heart of the Frost boss (Frostmaw) · Used for the Storm Bow and the Four-Element Sword",
	EmberHeart = "Heart of the Fire boss (Ignarax) · Used for the Ember Greatsword and the Four-Element Sword",
	SkullStoneEarth = "On the glowing altar in the center of the Earth tribe village · Bring all 3 Skull Stones to the Fire stronghold gate",
	SkullStoneWater = "On the glowing altar in the center of the Water tribe village · Bring all 3 Skull Stones to the Fire stronghold gate",
	PlayerBody = "A fallen teammate · Put it in your sack (or drag it) and bring it back to camp to revive them",
	SkullStoneAir = "On the glowing altar in the center of the Frost tribe village · Bring all 3 Skull Stones to the Fire stronghold gate",
	Bandage = "Bandage up to heal, and revive downed teammates",
	Medkit = "Fully heals HP, and revives downed teammates",
	HerbSalve = "Herbal medicine from berries. Heals a little (cannot revive teammates)",
	OldAxe = "Starter axe. Chops wood slowly",
	OldSack = "Sack that holds 10 items — hold it and click items to collect",
	GoodSack = "Sack that holds 20 items",
	GiantSack = "Sack that holds 30 items",
	StoneAxe = "Stone axe. Chops wood twice as fast",
	IronAxe = "Iron axe. The fastest axe for chopping wood",
	Pickaxe = "Pickaxe. Mines rock and ore fast",
	BuildHammer = "Builder's hammer. Hold it and click a building to move it or remove it (picks it up whole)",
	Spear = "Bone spear. Long reach, high damage",
	Torch = "Torch for light. Scares off the Moonfang",
	FishingRod = "Fishing rod. Click on water to cast, then click again when a fish bites to reel it in",
	Bow = "Long-range bow for hunting from a safe distance",
	TerraHammer = "Earth hammer. Smashes in a wide area",
	TidalTrident = "Water trident. Slows animals down",
	GaleBow = "Wind bow. Arrows pierce through several enemies",
	EmberBlade = "Fire sword. Burns enemies and gives light",
	FourfoldBlade = "Four-Element Sword. The ultimate weapon in the game",
	Dagger = "Light, fast hunting knife · Very quick strikes",
	SpikedClub = "Heavy wooden club with iron spikes · Cracks rocks too",
	IronSword = "Balanced iron sword · Fast, solid damage",
	Mace = "Spiked morning star · Hits everything around the target",
	Crossbow = "Heavy crossbow · Slow to reload, powerful long-range bolts",
	Katana = "Sharp katana · Very fast, high-damage slashes",
	WarHammer = "Huge war hammer · Crushing area damage, smashes ore rocks",
	Scythe = "Reaper scythe · Widest reach, sweeps groups of enemies",
	ArcaneStaff = "Elementalist's signature staff · Fires exploding arcane bolts (strong against every element)",
	BloodScythe = "Vampire's signature scythe · Huge reach, sweeps groups of enemies",
	TribeSpear = "Skull tribe war spear · Long reach and sets enemies on fire",
	TribeBow = "Skull tribe bone bow · Long range, arrows pierce 2 enemies",
	TribeShield = "Skull tribe shield · Block only (can't attack) · take 50% less damage while holding it",
	VerdantStaff = "Wildwood Druid's signature staff · Fires thorn bolts that slow monsters · Can't chop trees or mine rocks",
	EmberStaff = "The Elementalist's fire staff. Hits launch exploding fireballs at enemies · Can't chop trees or mine rocks",
	LogWall = "Wood wall. Blocks animal packs",
	WoodDoor = "Wood wall with a door you can open and close · Connects to walls · Animals can break it",
	StorageBox = "Wooden box that stores 20 items from your sack",
	BigStorageBox = "Big wooden box that stores 40 items from your sack",
	StoneWall = "Stone wall. Very sturdy",
	SpikeTrap = "Spike trap. Stabs animals that step on it",
	Lantern = "Lantern. Lights the area and scares off the Moonfang",
	Ballista = "Ballista. Shoots animals automatically",
	WoodArmor = "Wood armor. Equips right after crafting, raises Max HP",
	IronArmor = "Iron armor with shoulder plates. Sturdy, raises Max HP a lot",
	GoldArmor = "Engraved gold warrior armor. Raises Max HP the most",
	TribeMask = "Skull tribe war mask · Worn on the head (on top of body armor) · Max HP +30",
	Bed = "Place it to rest: day multiplier +1 (no bonus yet = x2) · every morning the day counter moves by the multiplier · Max 1 bed per server per run",
	Bed2 = "Place it to rest: day multiplier +1 (no bonus yet = x2) · every morning the day counter moves by the multiplier · Max 1 bed per server per run",
	FarmPlot = "Grows berries you can keep picking",
	CookPot = "Stew pot. Makes stew (meat + berries) and berry pie (berries + wood)",
	BrewStand = "Brewing cauldron. Turns Glow Shrooms into potions: Swift, Regen, Night Sight, Ward",
	GlowShroom = "Glowing mushroom from the spore rain (Earth biome). Brew it into potions",
	SwiftPotion = "Run 20% faster for 60s",
	RegenPotion = "Recover 2 HP every second for 30s",
	SightPotion = "See clearly in the dark for 90s",
	WardPotion = "Take 20% less damage for 60s",
	TerraTotem = "Earth pillar. Repairs nearby walls",
	TideTotem = "Water pillar. Slows animals in range",
	GaleTotem = "Frost pillar. Pushes animals away",
	EmberTotem = "Fire pillar. Burns nearby animals",
	SunBeacon = "Solar beacon. Gives off massive light",
	Teleporter = "Waystone teleporter. Place it anywhere on the map, not just in camp · Stand on it, press E and pick any other Waystone to warp there · Max 8 per server",
}

-- ชื่อหมวดภาษาไทย
Items.CategoryThai = {
	Resource = "Materials", Food = "Food", Essence = "Elemental Power", Medical = "Medicine", Tool = "Tools/Weapons", Structure = "Buildings", Relic = "Rare Items", Body = "Teammate",
}

function Items.Get(id)
	return Items.Data[id]
end

function Items.DisplayName(id)
	if Items.AnyThai[id] then
		return Items.AnyThai[id]
	end
	local d = Items.Data[id]
	return d and (d.Thai or d.Name) or id
end

return Items
