--[[
	CampService — กองไฟกลางแคมป์ + โต๊ะคราฟต์ + การคราฟต์
	  - กองไฟกินเชื้อเพลิงตลอด (กลางคืนเร็วขึ้น) ไฟดับ = เขตปลอดภัยหาย ปีศาจกวางเข้าได้
	  - สัตว์บุกที่ถึงกองไฟจะกัดกินเชื้อเพลิง (DamageFire)
	  - อัปเกรดกองไฟ = เขตปลอดภัยกว้างขึ้น + หมอกเปิดกว้างขึ้น
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Recipes = require(ReplicatedStorage.Shared.Recipes)

local CampService = {}

-- กองไฟรับแค่ไม้ (เชื้อเพลิง) กับเนื้อดิบ (ไปย่าง) เท่านั้น — ของอื่นโยนเข้าไม่ได้
local FUEL_ORDER = { "Wood" }
CampService.FireItems = { Wood = true, RawMeat = true, RawFish = true }

function CampService:Init(ctx)
	self.lastThrow = {}
	self.ctx = ctx
	self.level = 1
	self.bench = 1
	self.fuel = Recipes.Campfire[1].MaxFuel * 0.75
end

function CampService:Info()
	return Recipes.Campfire[self.level]
end

-- รัศมีกำแพงหมอก (สตัด จากกลางแมพ = แคมป์)
function CampService:RevealRadius()
	return math.floor(self:Info().Reveal * Config.MapSize / 2)
end

function CampService:SafeRadius()
	if self.fuel <= 0 then
		return 0
	end
	return self:Info().SafeRadius
end

function CampService:IsLit()
	return self.fuel > 0
end

-- รัศมี "ในแคมป์" (คราฟต์/ใช้คลังแคมป์ได้) = เขตกองไฟตามเลเวล (ไม่ขึ้นกับไฟติด/ดับ) อย่างน้อย 60
CampService.CraftCap = 20 -- คราฟต์ทีเดียวได้สูงสุดกี่ชิ้น
function CampService:CampRadius()
	return math.max(self:Info().SafeRadius, 60)
end

function CampService:InCamp(player)
	local char = player and player.Character
	if not char or not player:GetAttribute("InRun") then
		return false
	end
	local pos = char:GetPivot().Position
	local campPos = self.ctx.CampPosition
	local off = campPos and (pos - campPos)
	if off and math.max(math.abs(off.X), math.abs(off.Z)) <= self:CampRadius() then -- เขตแคมป์ = สี่เหลี่ยม
		return true
	end
	return self.benchPos ~= nil and (pos - self.benchPos).Magnitude <= 40
end

-- ยืนอยู่ที่โต๊ะคราฟต์ (คราฟต์ได้เฉพาะตรงนี้ แบบ 99 Nights · ปุ่ม C ที่อื่นเปิดเมนูไม่ได้)
CampService.BenchRange = 20
function CampService:AtBench(player)
	local char = player and player.Character
	if not char or not player:GetAttribute("InRun") or not self.benchTopPos then
		return false
	end
	return (char:GetPivot().Position - self.benchTopPos).Magnitude <= self.BenchRange
end

function CampService:Publish()
	local s = self.ctx.State
	local info = self:Info()
	s:SetAttribute("CampLevel", self.level)
	s:SetAttribute("CampFuel", math.floor(self.fuel))
	s:SetAttribute("CampMaxFuel", info.MaxFuel)
	s:SetAttribute("CampSafeRadius", self:SafeRadius())
	s:SetAttribute("CampReveal", self:RevealRadius())
	s:SetAttribute("BenchLevel", self.bench)
	s:SetAttribute("CampRadius", self:CampRadius())
end

-- หน้าตาไฟตามเชื้อเพลิง/เลเวล
function CampService:UpdateVisual()
	local core = self.fireCore
	if not core then
		return
	end
	local info = self:Info()
	local f = core:FindFirstChildOfClass("Fire")
	local l = core:FindFirstChildOfClass("PointLight")
	local frac = math.clamp(self.fuel / info.MaxFuel, 0, 1)
	local lit = self.fuel > 0
	if f then
		f.Enabled = lit
		f.Size = 2 + (2 + self.level) * frac
		f.Heat = 8 + self.level * 2
	end
	if l then
		l.Enabled = lit
		l.Range = math.max(12, info.Light * (0.4 + 0.6 * frac))
		l.Brightness = 1.5 + frac * 2
	end
	for _, e in ipairs(core:GetChildren()) do
		if e:IsA("ParticleEmitter") and e:GetAttribute("RealFire") then
			e.Enabled = lit
			e.TimeScale = 0.7 + 0.3 * frac
		end
	end
	-- เปลวไฟโตตามเชื้อเพลิง/เลเวล แต่ไม่ใหญ่เกินกองฟืน (0.55x - 1.35x)
	local mul = 0.55 + 0.45 * frac + 0.08 * self.level
	for _, name in ipairs({ "FlameCore", "Flames" }) do
		local e = core:FindFirstChild(name)
		local base = e and e:GetAttribute("BaseSize")
		if e then
			e.Enabled = lit
			e.Rate = (name == "Flames" and 14 or 18) + 16 * frac + self.level * 3
			if typeof(base) == "NumberSequence" then
				local ks = {}
				for _, k in ipairs(base.Keypoints) do
					table.insert(ks, NumberSequenceKeypoint.new(k.Time, k.Value * mul))
				end
				e.Size = NumberSequence.new(ks)
			end
		end
	end
	local sparks = core:FindFirstChild("Sparks")
	if sparks then
		sparks.Enabled = lit
		sparks.Rate = 4 + self.level * 3
	end
	local embers = self.campfire and self.campfire:FindFirstChild("Embers")
	if embers then
		embers.Color = lit and Color3.fromRGB(255, 120, 30) or Color3.fromRGB(60, 50, 46)
	end
end

function CampService:AddFuel(amount)
	local max = self:Info().MaxFuel
	local wasOut = self.fuel <= 0
	self.fuel = math.clamp(self.fuel + amount, 0, max)
	if wasOut and self.fuel > 0 then
		self.ctx.Broadcast("The campfire is burning again", "Good")
	end
	self:UpdateVisual()
	self:Publish()
end

-- สัตว์ที่บุกถึงกองไฟ
function CampService:DamageFire(amount)
	local before = self.fuel
	self.fuel = math.max(0, self.fuel - amount)
	if before > 0 and self.fuel <= 0 then
		self.ctx.FireRun("Cinematic", "FireOut", {})
	end
	self:UpdateVisual()
	self:Publish()
end

-- ผู้เล่นโยนเชื้อเพลิง: ใส่ทีละไอเทมจนเต็ม
function CampService:Refuel(player)
	local inv = self.ctx.Services.InventoryService
	local max = self:Info().MaxFuel
	local used = {}
	local before = self.fuel
	for _, id in ipairs(FUEL_ORDER) do
		local fuel = Items.Data[id].Fuel
		while self.fuel < max - fuel * 0.5 and inv:Available(player, id) > 0 do
			inv:Spend(player, { [id] = 1 })
			self.fuel = math.min(max, self.fuel + fuel)
			used[id] = (used[id] or 0) + 1
		end
	end
	if next(used) == nil then
		if self.fuel >= max - 6 then
			self.ctx.Notify(player, "The campfire is full", "Info")
		else
			self.ctx.Notify(player, "No wood in your sack", "Error")
		end
		return
	end
	local parts = {}
	for id, n in pairs(used) do
		table.insert(parts, Items.DisplayName(id) .. " x" .. n)
	end
	self.ctx.Notify(player, "🔥 Fuel added: " .. table.concat(parts, ", "), "Good")
	if self.ctx.Services.QuestService then
		self.ctx.Services.QuestService:Progress(player, "Fuel", math.floor(self.fuel - before))
	end
	self.ctx.Remotes.Get("HitFx"):FireAllClients("Refuel", { Position = self.ctx.CampPosition })
	self:UpdateVisual()
	self:Publish()
end

function CampService:UpgradeFire(player)
	local nextInfo = Recipes.Campfire[self.level + 1]
	if not nextInfo then
		self.ctx.Notify(player, "The campfire is already max level", "Info")
		return
	end
	local inv = self.ctx.Services.InventoryService
	if not inv:Spend(player, nextInfo.Cost) then
		self.ctx.Notify(player, "Not enough materials to upgrade the campfire", "Error")
		return
	end
	self.level += 1
	self.fuel = math.max(self.fuel, nextInfo.MaxFuel * 0.6)
	self.ctx.FireRun("Cinematic", "CampUpgrade", { Level = self.level })
	self:UpdateVisual()
	self:Publish()
	self:RefreshPrompts()
end

function CampService:UpgradeBench(player)
	local cost = Recipes.BenchUpgrade[self.bench + 1]
	if not cost then
		self.ctx.Notify(player, "The crafting bench is already max level", "Info")
		return
	end
	if not self.ctx.Services.InventoryService:Spend(player, cost) then
		self.ctx.Notify(player, "Not enough materials to upgrade the bench", "Error")
		return
	end
	self.bench += 1
	self.ctx.Broadcast(string.format("Crafting Bench Lv.%d · New recipes", self.bench), "Reward")
	-- เสียงค้อนตอก + เสียงพิณอัปเลเวล + ประกายที่โต๊ะ (ทุกคนในรอบ)
	self.ctx.FireRun("Cinematic", "BenchUpgrade", { Level = self.bench, Position = self.benchTopPos })
	self:Publish()
	self:RefreshPrompts()
end

-- คราฟต์ count ชิ้น (1..CraftCap) · ใช้ของในกระสอบก่อน แล้วค่อยคลังแคมป์ (ต้องอยู่ในแคมป์)
function CampService:Craft(player, recipeId, count)
	local r = Recipes.ById[recipeId]
	if not r then
		return
	end
	if player:GetAttribute("Riding") then -- ขี่สัตว์อยู่ = คราฟต์ไม่ได้
		self.ctx.Notify(player, "Get off your mount to craft", "Error")
		return
	end
	if not self:AtBench(player) then
		self.ctx.Notify(player, "Go to the crafting bench to craft", "Error")
		return
	end
	if r.Bench > self.bench then
		self.ctx.Notify(player, string.format("Upgrade the bench to level %d first", r.Bench), "Error")
		return
	end
	local inv = self.ctx.Services.InventoryService
	local item = Items.Data[r.Id]
	if not item then
		return
	end
	-- เกราะ: คราฟต์แล้วสวมทันที (ไม่เข้ากระสอบ) · มีเกราะระดับเท่ากัน/สูงกว่าอยู่แล้ว = ไม่ต้องทำ
	if item.Category == "Armor" then
		local wornId = player:GetAttribute("Armor")
		local cur = Items.Data[wornId or ""]
		if cur and (cur.Tier or 0) >= (item.Tier or 0) then
			self.ctx.Notify(player, "Already wearing " .. Items.DisplayName(wornId) .. " (same or better)", "Info")
			return
		end
		if not inv:Spend(player, r.Cost) then
			self.ctx.Notify(player, "Not enough materials", "Error")
			return
		end
		self.ctx.Services.SurvivalService:EquipArmor(player, r.Id)
		if self.ctx.Services.QuestService then
			self.ctx.Services.QuestService:Progress(player, "Craft", 1)
		end
		self.ctx.Notify(player, string.format("🛡 Equipped %s! Max HP +%d", Items.DisplayName(r.Id), item.ArmorHP or 0), "Good")
		self.ctx.Remotes.Get("HitFx"):FireAllClients("Craft", { Position = self.benchPos })
		return
	end
	if item.Category == "Tool" and not Items.IsMulti(r.Id) and inv:Count(player, r.Id) > 0 then
		self.ctx.Notify(player, "You already have " .. Items.DisplayName(r.Id) .. "", "Info")
		return
	end
	local sack = Items.Sacks[r.Id] and inv:BestSack(player)
	if sack and Items.Sacks[sack] >= Items.Sacks[r.Id] then
		self.ctx.Notify(player, "You already have " .. Items.DisplayName(sack) .. " or a bigger one", "Info")
		return
	end
	local mult = 1
	if item.Category == "Structure" then
		mult = 1 - self.ctx.Services.SurvivalService:Perk(player, "BuildDiscount", 0)
	end
	-- จำนวนที่ขอ (ไม่เชื่อ client): จำนวนเต็ม 1..CraftCap · เครื่องมือได้ทีละ 1
	local want = tonumber(count) or 1
	if want ~= want then
		want = 1
	end
	want = math.clamp(math.floor(want), 1, CampService.CraftCap)
	if item.Category == "Tool" then
		want = 1
	end
	local amount = r.Amount or 1
	-- จำนวนสูงสุดของสิ่งก่อสร้าง (Limits): ครบแล้วคราฟต์ไม่ได้ ไม่เสียวัตถุดิบ
	local room = inv:Room(player, r.Id)
	if room < amount then
		self.ctx.Notify(player, inv:LimitText(r.Id) .. " — maxed out", "Error")
		return
	end
	want = math.min(want, math.floor(room / amount))
	-- ของกินที่ในกระสอบ (ยา ฯลฯ): หลายชิ้นได้ไม่เกินที่ว่างในกระสอบ (ชิ้นเดียวทำได้เสมอเหมือนเดิม)
	if want > 1 and Items.Bulk(r.Id) then
		want = math.max(1, math.min(want, math.floor(inv:Space(player) / amount)))
	end
	-- ทำได้กี่ชิ้นจากของที่มี
	local inCamp = true
	local per = {}
	local can = want
	for id, n in pairs(r.Cost) do
		local need = math.max(1, math.ceil(n * mult))
		per[id] = need
		can = math.min(can, math.floor(inv:Available(player, id, inCamp) / need))
	end
	if can <= 0 then
		self.ctx.Notify(player, "Not enough materials", "Error")
		return
	end
	local total = {}
	for id, need in pairs(per) do
		total[id] = need * can
	end
	if not inv:Spend(player, total) then
		self.ctx.Notify(player, "Not enough materials", "Error")
		return
	end
	-- ของที่คราฟต์เสร็จเข้าแถบไอเทมล่างจอ (เครื่องมือ/สิ่งก่อสร้าง/ยา) — ช่องเต็มก็อยู่ในกระเป๋า
	inv:Add(player, r.Id, amount * can)
	if self.ctx.Services.QuestService then
		self.ctx.Services.QuestService:Progress(player, "Craft", can)
	end
	local suffix = can > 1 and (" x" .. can) or ""
	self.ctx.Notify(player, "🔨 Crafted: " .. Items.DisplayName(r.Id) .. suffix .. (item.Category == "Structure" and "  (in the hotbar at the bottom, tap to place)" or ""), "Good")
	self.ctx.Remotes.Get("HitFx"):FireAllClients("Craft", { Position = self.benchPos })
end

-- ย่างเนื้อที่กองไฟ
function CampService:FirePosition()
	return self.fireCore and self.fireCore.Position
end

-- ระยะที่ต้องเดินเข้าไปถึงจะโยนของเข้ากองไฟได้ (ไม่ดูดของจากไกล ๆ)
CampService.ThrowRange = 12

-- โยนของจากกระสอบเข้ากองไฟ 1 ชิ้น · what = "Fuel" (ไม้/ถ่าน) / "Meat" (เนื้อดิบไปย่าง) / nil (เชื้อเพลิงก่อน ไม่มีค่อยเนื้อ)
function CampService:ThrowFrom(player, what)
	local inv = self.ctx.Services.InventoryService
	local char = player.Character
	local fire = self:FirePosition()
	if not (char and fire) or ((char:GetPivot().Position - fire) * Vector3.new(1, 0, 1)).Magnitude > self.ThrowRange then
		if char and fire then
			self.ctx.Notify(player, "Walk closer to the campfire first, then throw", "Info")
		end
		return
	end
	local now = os.clock()
	if (self.lastThrow[player] or 0) > now - 0.22 then -- โยนรัว ๆ ได้ (แบบ 99 Nights) กันแค่สแปมเกินเหตุ
		return
	end
	self.lastThrow[player] = now
	local pick
	if what ~= "Meat" then
		for _, id in ipairs(FUEL_ORDER) do
			if inv:Count(player, id) > 0 then
				pick = id
				break
			end
		end
	end
	if not pick and what ~= "Fuel" then
		for _, raw in ipairs({ "RawMeat", "RawFish" }) do
			if inv:Count(player, raw) > 0 then
				pick = raw
				break
			end
		end
	end
	if not pick then
		self.ctx.Notify(player, what == "Meat" and "No raw meat in your sack (go hunting first)"
			or what == "Fuel" and "No wood in your sack" or "No wood or raw meat in your sack to throw into the fire", "Info")
		return
	end
	inv:Remove(player, pick, 1)
	self.ctx.Services.DropService:Throw(player, pick, 1, fire + Vector3.new(0, 1, 0))
end

-- เครื่องย่อย: ของที่บดได้ (วัตถุดิบ/แก่นธาตุ/ของหายาก)
local GRINDABLE = { Resource = true, Essence = true, Relic = true }
local GRIND_RANGE = 16 -- รัศมีรอบเครื่องบดที่ของบนพื้นถูกดูดเข้าไปบด

-- อาวุธที่ย่อยได้: อาวุธทุกชิ้นที่มีสูตรคราฟต์ -> ได้วัตถุดิบตามสูตรนั้นคืนเข้าคลังแคมป์
-- (รวมขวาน/อีเต้อ/คบไฟ/ค้อนช่างด้วย · ยกเว้นกระสอบ · ของที่ไม่มีสูตรคราฟต์ เช่น ขวานเก่า/อาวุธประจำอาชีพ = ไม่รู้ว่าจะคืนอะไร ย่อยไม่ได้)
local NOT_WEAPON = Items.Sacks -- กระสอบไม่ใช่อาวุธ
local function salvageCost(id)
	if NOT_WEAPON[id] or not Items.Tools[id] then
		return nil
	end
	local r = Recipes.ById[id]
	return r and r.Cost
end
CampService.SalvageCost = salvageCost

-- ของในสูตรที่เป็น "ธาตุไหนก็ได้" (AnyEssence/AnyHeart): อาวุธมีธาตุ = ได้ของธาตุนั้น · ไม่มี = สุ่ม
local function salvageMat(mat, weaponId)
	local group = Items.AnyGroups[mat]
	if not group then
		return mat
	end
	local el = Items.Data[weaponId] and Items.Data[weaponId].Element
	local ess = el and Items.ElementEssence[el]
	if mat == "AnyEssence" and ess then
		return ess
	end
	return group[math.random(1, #group)]
end

-- ย่อยอาวุธ 1 ชิ้น: ใส่วัตถุดิบเข้าคลังแคมป์ + บันทึกลง got (ให้ฟีด/เอฟเฟกต์โชว์ของที่ได้)
function CampService:SalvageInto(weaponId, count, got)
	local cost = salvageCost(weaponId)
	if not cost then
		return false
	end
	local camp = self.ctx.Services.InventoryService.Camp
	for _ = 1, count do
		for mat, n in pairs(cost) do
			local real = salvageMat(mat, weaponId)
			camp[real] = (camp[real] or 0) + n
			got[real] = (got[real] or 0) + n
		end
	end
	return true
end

-- [V ค้าง] ถืออาวุธอยู่ -> โยนอาวุธในมือลงเครื่องย่อย
function CampService:SalvageHeld(player)
	local hopper = self.hopper
	local char = player.Character
	if not hopper or not char or (char:GetPivot().Position - hopper.Position).Magnitude > 34 then
		return
	end
	local tool = char:FindFirstChildOfClass("Tool")
	local id = tool and not tool:GetAttribute("StructureKind") and tool:GetAttribute("ItemId")
	local inv = self.ctx.Services.InventoryService
	if not (id and salvageCost(id)) then
		self.ctx.Notify(player, "Hold a weapon in your hand to salvage it (gives back its crafting materials)", "Info")
		return
	end
	if inv:Count(player, id) <= 0 or not inv:Remove(player, id, 1) then
		return
	end
	inv:DestroyTool(player, id)
	self.ctx.Services.DropService:Throw(player, id, 1, hopper.Position + Vector3.new(0, hopper.Size.Y * 0.2, 0))
end

function CampService:FeedGrinder(player, all)
	local hopper = self.hopper
	if not hopper then
		local n, got = self.ctx.Services.InventoryService:Deposit(player)
		if n > 0 then
			self.ctx.Notify(player, string.format("🔥 Stored %d items in the camp storage", n), "Good")
			self.ctx.Remotes.Get("HitFx"):FireClient(player, "Stored", { Items = got }) -- ฟีดขวาจอ: รูปไอเทมจริงที่เทลงคลัง
		end
		return
	end
	local char = player.Character
	if not char or (char:GetPivot().Position - hopper.Position).Magnitude > 34 then
		return
	end
	local now = os.clock()
	if (self.lastThrow[player] or 0) > now - 0.15 then
		return
	end
	self.lastThrow[player] = now
	local inv = self.ctx.Services.InventoryService
	local list = {}
	for id, n in pairs(inv:Get(player)) do
		local d = Items.Data[id]
		if d and GRINDABLE[d.Category] and not d.Quest and n > 0 then -- ไม่โยนของภารกิจ (หินกะโหลก) ลงเครื่องย่อย
			table.insert(list, { id, n })
		end
	end
	if #list == 0 then
		self.ctx.Notify(player, "No materials in your sack to grind (wood, stone, ore, pelt, bone ...)", "Info")
		return
	end
	local target = hopper.Position + Vector3.new(0, hopper.Size.Y * 0.2, 0)
	if not all then
		local id = list[1][1]
		inv:Remove(player, id, 1)
		self.ctx.Services.DropService:Throw(player, id, 1, target)
		return
	end
	-- โยนทั้งกระสอบทีละกอง (เห็นของลอยเข้าเครื่อง)
	task.spawn(function()
		for _, e in ipairs(list) do
			local left = e[2]
			while left > 0 do
				local k = math.min(left, 5)
				if inv:Remove(player, e[1], k) then
					self.ctx.Services.DropService:Throw(player, e[1], k, target)
				end
				left -= k
				task.wait(0.18)
			end
		end
	end)
end

-- ป้ายบนเครื่องบด: จำนวนไม้/เหล็กในคลังแคมป์
function CampService:UpdateStockSign()
	local bench = self.campModel and self.campModel:FindFirstChild("Workbench")
	if not bench then
		return
	end
	local camp = self.ctx.Services.InventoryService.Camp
	-- จำนวนในคลังแคมป์ -> HUD มุมขวาบน (ใต้การ์ดกองไฟ)
	for _, id in ipairs({ "Wood", "Stone", "Iron" }) do
		self.ctx.State:SetAttribute("Stock" .. id, camp[id] or 0)
	end
	for name, id in pairs({ StockWood = "Wood", StockIron = "Iron" }) do
		local part = bench:FindFirstChild(name)
		local gui = part and part:FindFirstChildOfClass("SurfaceGui")
		if gui then
			gui.Label.Text = tostring(camp[id] or 0)
		end
	end
end

function CampService:GrindDrops()
	local hopper = self.hopper
	if not hopper then
		return
	end
	local drops = self.ctx.Services.DropService
	local got = {}
	-- ดูดของที่ตกรอบเครื่องบดทั้งวง (ราว 16 studs จากกลางเครื่อง) ไม่ใช่แค่ในช่องกรวย
	local range = math.max(GRIND_RANGE, math.max(hopper.Size.X, hopper.Size.Z) * 0.6)
	for _, d in ipairs(drops:Near(hopper.Position, range, hopper.Size.Y + 14)) do
		local item = Items.Data[d.Id]
		if item and GRINDABLE[item.Category] and not item.Quest then -- ของภารกิจ (หินกะโหลก) ไม่โดนดูดเข้าคลัง
			drops:Remove(d.Model)
			local camp = self.ctx.Services.InventoryService.Camp
			camp[d.Id] = (camp[d.Id] or 0) + d.Count
			got[d.Id] = (got[d.Id] or 0) + d.Count
		elseif d.By and salvageCost(d.Id) then
			-- อาวุธที่ผู้เล่นโยน/ทิ้งลงเครื่อง (ของตกจากที่อื่นไม่โดนดูด) -> ได้วัตถุดิบตามสูตรคราฟต์คืน
			drops:Remove(d.Model)
			self:SalvageInto(d.Id, d.Count, got)
			if d.By.Parent then
				self.ctx.Notify(d.By, "🔧 Weapon salvaged — its materials went to the camp storage", "Good")
			end
		end
	end
	if next(got) then
		self:UpdateStockSign()
		self.ctx.Services.InventoryService:MarkAll()
		self.ctx.Remotes.Get("HitFx"):FireAllClients("Grind", { Bench = self.campModel:FindFirstChild("Workbench"), Items = got })
	end
end

local COOK = { RawMeat = "CookedMeat", RawFish = "CookedFish" }
function CampService:BurnDrops()
	local fire = self:FirePosition()
	if not fire then
		return
	end
	local drops = self.ctx.Services.DropService
	for _, d in ipairs(drops:Near(fire - Vector3.new(0, 1.5, 0), 5.5, 6)) do
		local item = Items.Data[d.Id]
		if COOK[d.Id] then
			if not self:IsLit() and d.Model:GetAttribute("Thrown") then
				d.Model:SetAttribute("Thrown", nil) -- ไฟดับ: เนื้อค้างในกองไฟ -> ให้เก็บคืนได้ตามปกติ
			end
			if self:IsLit() and not d.Model:GetAttribute("Cooking") then
				-- ย่างอยู่ในไฟ 2.5 วิ (เห็นชิ้นเนื้อในกองไฟ) แล้วสุกเด้งออกไปทางคนโยน
				d.Model:SetAttribute("Cooking", true)
				self.ctx.Remotes.Get("HitFx"):FireAllClients("Refuel", { Position = fire })
				local by = d.By
				task.delay(2.5, function()
					if not d.Model.Parent then
						return
					end
					local count = d.Model:GetAttribute("Count") or d.Count
					drops:Remove(d.Model)
					local root = by and by.Character and by.Character:FindFirstChild("HumanoidRootPart")
					local dir = root and (root.Position - fire) * Vector3.new(1, 0, 1)
					dir = dir and dir.Magnitude > 0.5 and dir.Unit or Vector3.new(1, 0, 0)
					-- เด้งออกห่างกองไฟ (ไม่ตกข้างกองไฟแล้วแย่งปุ่มโยนชิ้นต่อไป)
					drops:Spawn(COOK[d.Id], count, fire + dir * 8 + Vector3.new(0, 1, 0), { Spread = 1.5 })
					self.ctx.Remotes.Get("HitFx"):FireAllClients("Refuel", { Position = fire })
					if by and by.Parent then
						self.ctx.Notify(by, d.Id == "RawFish" and "🐟 Fish is grilled! Put it in your sack or press R to eat"
							or "🍖 Meat is cooked! Put it in your sack or press R to eat", "Good")
					end
				end)
			end
		elseif item and item.Fuel and CampService.FireItems[d.Id] then
			drops:Remove(d.Model)
			local before = self.fuel
			self:AddFuel(item.Fuel * d.Count)
			if d.By and self.ctx.Services.QuestService then
				self.ctx.Services.QuestService:Progress(d.By, "Fuel", math.floor(self.fuel - before))
			end
			self.ctx.Remotes.Get("HitFx"):FireAllClients("Refuel", { Position = fire })
		end
	end
end

function CampService:Cook(player)
	if not self:IsLit() then
		self.ctx.Notify(player, "The fire is out, can't cook", "Error")
		return
	end
	local inv = self.ctx.Services.InventoryService
	local n, f = inv:Count(player, "RawMeat"), inv:Count(player, "RawFish")
	if n <= 0 and f <= 0 then
		self.ctx.Notify(player, "No raw meat", "Error")
		return
	end
	if n > 0 then
		inv:Remove(player, "RawMeat", n)
		inv:Add(player, "CookedMeat", n)
		self.ctx.Notify(player, "🍖 Cooking meat x" .. n, "Good")
	end
	if f > 0 then
		inv:Remove(player, "RawFish", f)
		inv:Add(player, "CookedFish", f)
		self.ctx.Notify(player, ("🐟 Grilling fish x%d"):format(f), "Good")
	end
end

local function costText(cost)
	local parts = {}
	for id, n in pairs(cost) do
		table.insert(parts, Items.DisplayName(id) .. " " .. n)
	end
	table.sort(parts)
	return table.concat(parts, ", ")
end

function CampService:RefreshPrompts()
	if self.upgradePrompt then
		local nextInfo = Recipes.Campfire[self.level + 1]
		self.upgradePrompt.ObjectText = "Campfire Lv." .. self.level
		self.upgradePrompt.ActionText = nextInfo and ("Upgrade: " .. costText(nextInfo.Cost)) or "Max Level"
	end
	if self.benchUpgradePrompt then
		local cost = Recipes.BenchUpgrade[self.bench + 1]
		self.benchUpgradePrompt.ObjectText = "Crafting Bench Lv." .. self.bench
		self.benchUpgradePrompt.ActionText = cost and ("Upgrade: " .. costText(cost)) or "Max Level"
	end
end

local function prompt(parent, name, action, object, key, hold, dist)
	local p = Instance.new("ProximityPrompt")
	p.Name = name
	p.ActionText = action
	p.ObjectText = object
	p.KeyboardKeyCode = key
	p.HoldDuration = hold or 0
	p.MaxActivationDistance = dist or 14
	p.RequiresLineOfSight = false
	p.Parent = parent
	return p
end

-- กำแพงหมอก: ฝั่งผู้เล่นกันไว้นุ่มๆ อยู่แล้ว (FogWall.lua) · เซิร์ฟเวอร์กันซ้ำถ้าหลุดไปไกล (แลค/โกง)
function CampService:StartFogWall(ctx)
	local RS = game:GetService("ReplicatedStorage")
	if RS:FindFirstChild("ASAutoTest") and not RS:FindFirstChild("ASFogProbe") then
		return
	end
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { workspace.Terrain }
	local warned = {}
	task.spawn(function()
		while true do
			task.wait(0.5)
			local reveal = self:RevealRadius()
			for _, p in ipairs(game:GetService("Players"):GetPlayers()) do
				local char = p.Character
				local root = char and char:FindFirstChild("HumanoidRootPart")
				if root and p:GetAttribute("InRun") and not p:GetAttribute("FogPass") then
					local flat = root.Position * Vector3.new(1, 0, 1)
					if flat.Magnitude > reveal + 25 then
						local to = flat.Unit * (reveal - 8)
						local hit = workspace:Raycast(Vector3.new(to.X, 1500, to.Z), Vector3.new(0, -3000, 0), rp)
						local y = math.max(hit and hit.Position.Y or root.Position.Y, Config.WaterLevel) + 4
						char:PivotTo(CFrame.new(Vector3.new(to.X, y, to.Z), Vector3.new(0, y, 0)))
						root.AssemblyLinearVelocity = Vector3.zero
						if not warned[p] or os.clock() - warned[p] > 5 then
							warned[p] = os.clock()
							ctx.Notify(p, "🌫 The fog is too thick — upgrade the campfire to explore further", "Error")
						end
					end
				end
			end
		end
	end)
end

function CampService:Start(ctx)
	local camp = workspace.World.Sites:WaitForChild("Camp")
	self.campModel = camp
	self.campfire = camp:WaitForChild("Campfire")
	self.fireCore = self.campfire:WaitForChild("FireCore")
	local bench = camp:WaitForChild("Workbench")
	self.benchPos = bench:GetPivot().Position

	local benchTop = bench.PrimaryPart
	self.benchTopPos = benchTop.Position
	self.ctx.State:SetAttribute("BenchPos", benchTop.Position) -- GuideUI ชี้ลูกศรไปโต๊ะคราฟต์
	local craft = prompt(benchTop, "Craft", "Open Crafting Menu", "Crafting Bench", Enum.KeyCode.E, 0, 14)
	craft.Triggered:Connect(function(p)
		if p:GetAttribute("Riding") then
			ctx.Notify(p, "Get off your mount to craft", "Error")
			return
		end
		ctx.Remotes.Get("Cinematic"):FireClient(p, "OpenCraft", {})
	end)
	-- เครื่องย่อย (ซ้าย): โยนวัตถุดิบลงช่อง -> บด -> เข้าคลังแคมป์ (ทุกคนใช้ร่วมกัน)
	self.hopper = bench:FindFirstChild("Hopper")
	local depositHost = self.hopper or benchTop
	local deposit = prompt(depositHost, "Deposit", "Throw materials into the grinder (one at a time)", "Grinder", Enum.KeyCode.G, 0, 20)
	if not self.hopper then
		deposit.UIOffset = Vector2.new(0, 70)
	end
	deposit.Triggered:Connect(function(p)
		self:FeedGrinder(p, false) -- กด 1 ครั้ง = โยน 1 ชิ้น
	end)
	-- ย่อยอาวุธในมือ (กดค้าง กันกดพลาด) -> ได้วัตถุดิบที่ใช้คราฟต์อาวุธนั้นคืน
	local salvage = prompt(depositHost, "Salvage", "Salvage held weapon (get its materials back)", "Grinder", Enum.KeyCode.V, 0.8, 20)
	salvage.UIOffset = Vector2.new(0, self.hopper and 70 or 140)
	salvage.Triggered:Connect(function(p)
		if not ctx.Services.SurvivalService:IsIncapacitated(p) then
			self:SalvageHeld(p)
		end
	end)
	-- กองไฟ: เดินเข้าไปใกล้แล้วกดโยนเอง (ไม่ดูดของจากไกล ๆ) · [E] โยนไม้/ถ่าน · [R] โยนเนื้อดิบไปย่าง
	local fuelPrompt = prompt(self.fireCore, "FireFuel", "Throw wood into the fire", "Campfire", Enum.KeyCode.E, 0, self.ThrowRange - 2)
	local cookPrompt = prompt(self.fireCore, "FireCook", "Cook Meat", "Campfire", Enum.KeyCode.R, 0, self.ThrowRange - 2)
	cookPrompt.UIOffset = Vector2.new(0, 70)
	for _, pp in ipairs({ { fuelPrompt, "Fuel" }, { cookPrompt, "Meat" } }) do
		pp[1].Triggered:Connect(function(p)
			if not ctx.Services.SurvivalService:IsIncapacitated(p) and p:GetAttribute("InRun") then
				self:ThrowFrom(p, pp[2])
			end
		end)
	end
	self:RefreshPrompts()
	self:StartFogWall(ctx)

	ctx.Remotes.Get("Craft").OnServerEvent:Connect(function(player, recipeId, count)
		if ctx.Services.SurvivalService:IsIncapacitated(player) then
			return
		end
		if recipeId == "UpgradeFire" or recipeId == "UpgradeBench" then
			-- อัปเกรดจากเมนูคราฟต์ (ต้องอยู่ในแคมป์)
			if player:GetAttribute("Riding") then
				self.ctx.Notify(player, "Get off your mount to craft", "Error")
			elseif not self:AtBench(player) then
				self.ctx.Notify(player, "Go to the crafting bench to craft", "Error")
			elseif recipeId == "UpgradeFire" then
				self:UpgradeFire(player)
			else
				self:UpgradeBench(player)
			end
		elseif type(recipeId) == "string" and recipeId:sub(1, 9) == "StructUp_" then
			-- อัปเกรดหอธนู/เสาธาตุจากเมนูคราฟต์ (ทุกตัวที่วาง + ที่จะวาง · BuildingService:UpgradeKind)
			if player:GetAttribute("Riding") then
				self.ctx.Notify(player, "Get off your mount to craft", "Error")
			elseif not self:AtBench(player) then
				self.ctx.Notify(player, "Go to the crafting bench to craft", "Error")
			else
				ctx.Services.BuildingService:UpgradeKind(player, recipeId:sub(10))
			end
		elseif type(recipeId) == "string" then
			self:Craft(player, recipeId, count)
		end
	end)
	-- ถือกระสอบแล้วคลิกกองไฟ = โยนเชื้อเพลิงจากกระสอบเข้าไป (ไม่มีก็โยนเนื้อดิบไปย่าง)
	-- what = "Fuel"/"Meat" (กดค้างปุ่ม E/R ที่กองไฟ = โยนต่อเนื่อง) · nil = คลิกกองไฟตอนถือกระสอบ (เชื้อเพลิงก่อน)
	ctx.Remotes.Get("ThrowFuel").OnServerEvent:Connect(function(player, what)
		if ctx.Services.SurvivalService:IsIncapacitated(player) or not player:GetAttribute("InRun") then
			return
		end
		self:ThrowFrom(player, (what == "Fuel" or what == "Meat") and what or nil)
	end)
	task.spawn(function()
		while true do
			self:UpdateStockSign()
			task.wait(1)
		end
	end)
	ctx.Remotes.Get("ThrowGrind").OnServerEvent:Connect(function(player)
		if ctx.Services.SurvivalService:IsIncapacitated(player) then
			return
		end
		self:FeedGrinder(player, false)
	end)
	-- ของที่ตกลงในกองไฟ: เชื้อเพลิงไหม้ / เนื้อดิบสุกเด้งออกมา · ของที่ตกลงช่องเครื่องย่อย: บดเข้าคลัง
	task.spawn(function()
		while true do
			task.wait(0.25)
			self:BurnDrops()
			self:GrindDrops()
		end
	end)

	self:UpdateVisual()
	self:Publish()
	-- เชื้อเพลิงลดลงตามเวลา
	task.spawn(function()
		local dt = 1
		while true do
			task.wait(dt)
			if ctx.Services.DirectorService:IsRunning() and ctx.State:GetAttribute("Phase") ~= "Ended" then
				local night = ctx.State:GetAttribute("Phase") == "Night"
				local drain = (night and Recipes.CampfireDrainNight or Recipes.CampfireDrainDay) * (1 + (self.level - 1) * 0.15)
				-- ผู้พิทักษ์เปลวไฟ / วิญญาณน้ำ ลดการกินเชื้อเพลิง
				for _, p in ipairs(Players:GetPlayers()) do
					local m = ctx.Services.SurvivalService:Perk(p, "FuelDrainMult", 1)
					if m < 1 then
						drain *= m
						break
					end
				end
				if ctx.State:GetAttribute("SpiritWater") then
					drain *= 0.75
				end
				-- สภาพอากาศ: ฝน/พายุ/ลมแรง = กินเชื้อเพลิงเร็วขึ้น (WeatherService)
				local weather = ctx.Services.WeatherService
				if weather and weather.FuelMult then
					drain *= weather:FuelMult()
				end
				-- อัตรากินเชื้อเพลิงต่อวินาที (HUD ใช้ประมาณเวลาที่เหลือ) · ส่งเฉพาะตอนเปลี่ยน
				local rounded = math.floor(drain * 1000 + 0.5) / 1000
				if ctx.State:GetAttribute("CampDrain") ~= rounded then
					ctx.State:SetAttribute("CampDrain", rounded)
				end
				local before = self.fuel
				self.fuel = math.max(0, self.fuel - drain * dt)
				if before > 0 and self.fuel <= 0 then
					ctx.FireRun("Cinematic", "FireOut", {})
				end
				-- เชื้อเพลิงต่ำกว่า 20%: HUD ของผู้เล่นในรอบเตือนเอง (กะพริบ + เสียง + ข้อความพร้อมเวลาที่เหลือ)
				self:UpdateVisual()
				self:Publish()
			end
		end
	end)
end

function CampService:Restore(level, bench, fuel)
	self.level = math.clamp(math.floor(tonumber(level) or 1), 1, #Recipes.Campfire)
	self.bench = math.max(1, math.floor(tonumber(bench) or 1))
	self.fuel = math.clamp(tonumber(fuel) or 0, 0, self:Info().MaxFuel)
	self:UpdateVisual()
	self:Publish()
	self:RefreshPrompts()
	self:UpdateStockSign()
end

function CampService:Reset()
	self.level = 1
	self.bench = 1
	self.fuel = Recipes.Campfire[1].MaxFuel * 0.75
	self:UpdateVisual()
	self:Publish()
	self:RefreshPrompts()
end

return CampService
