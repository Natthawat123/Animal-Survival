--[[
	Quests — ข้อมูลกลาง (ใช้ทั้ง server และ client) ของระบบ "ภารกิจ"
	  · ภารกิจรายวัน 3 อัน (สุ่มต่อคน ต่อวัน UTC) + รายสัปดาห์ 3 อัน (สัปดาห์เริ่มวันจันทร์ UTC)
	  · ล็อกอิน 7 วันติด (รวมกับหม้อรางวัลประจำวันในล็อบบี้ = รับวันละครั้งที่ไหนก็ได้)
	  · Season Pass 30 วัน: สายฟรี + สายพรีเมียม (Game Pass "SeasonPass" ใน Config.GamePasses)
	  · ความสำเร็จ (หน้า "ป้าย"): ถึงเกณฑ์แล้วกดรับ Ruby ได้ครั้งเดียว
	ความคืบหน้าทั้งหมดนับฝั่ง server (QuestService) แล้วเก็บในเซฟ — client ใช้ไฟล์นี้แค่แสดงผล
]]

local Classes = require(script.Parent.Classes)

local Quests = {}

---------------------------------------------------------------- เวลา (UTC)
function Quests.Day(now)
	return math.floor((now or os.time()) / 86400)
end

-- สัปดาห์ (นับจาก 1970) เริ่มวันจันทร์ 00:00 UTC — วันที่ 0 (1 ม.ค. 1970) เป็นวันพฤหัส
function Quests.Week(now)
	return math.floor((Quests.Day(now) + 3) / 7)
end

function Quests.SecondsToDayReset(now)
	now = now or os.time()
	return (Quests.Day(now) + 1) * 86400 - now
end

function Quests.SecondsToWeekReset(now)
	now = now or os.time()
	return ((Quests.Week(now) + 1) * 7 - 3) * 86400 - now
end

-- "5 ชม. 12 นาที" / "2 วัน 3 ชม."
function Quests.FormatTime(s)
	s = math.max(0, math.floor(s))
	if s >= 86400 then
		return string.format("%dd %dh", s // 86400, (s % 86400) // 3600)
	elseif s >= 3600 then
		return string.format("%dh %dm", s // 3600, (s % 3600) // 60)
	end
	return string.format("%d min", math.max(1, s // 60)) -- ไม่ใช้ "%dm" (= ระยะเมตร ในลูกศร/ป้าย)
end

---------------------------------------------------------------- ภารกิจ
-- Daily/Weekly = { เป้าต่ำสุด, เป้าสูงสุด, Ruby ต่ำสุด, Ruby สูงสุด } · Step = ปัดเป้าเป็นเลขกลมๆ · Weight = โอกาสถูกสุ่ม
Quests.Pool = {
	{ Id = "Kill", Icon = "🐾", Text = "Hunt %d animals", Daily = { 8, 20, 6, 12 }, Weekly = { 80, 150, 30, 45 }, Step = 1 },
	{ Id = "Night", Icon = "🌙", Text = "Survive %d nights", Daily = { 2, 4, 6, 12 }, Weekly = { 15, 25, 35, 50 }, Step = 1 },
	{ Id = "Fuel", Icon = "🔥", Text = "Add %d fuel to the campfire", Daily = { 120, 300, 5, 10 }, Weekly = { 1200, 2000, 30, 45 }, Step = 10 },
	{ Id = "Wood", Icon = "🪵", Text = "Gather %d wood", Daily = { 30, 60, 5, 9 }, Weekly = { 250, 400, 30, 40 }, Step = 5 },
	{ Id = "Stone", Icon = "🪨", Text = "Gather %d stone", Daily = { 15, 35, 5, 9 }, Weekly = { 150, 250, 30, 40 }, Step = 5 },
	{ Id = "Craft", Icon = "🔨", Text = "Craft %d items", Daily = { 3, 6, 5, 9 }, Weekly = { 20, 30, 30, 40 }, Step = 1 },
	{ Id = "Revive", Icon = "🩹", Text = "Revive downed teammates %d times", Daily = { 1, 2, 8, 12 }, Weekly = { 4, 6, 35, 45 }, Step = 1, Weight = 0.6 },
	{ Id = "FriendNight", Icon = "🤝", Text = "Survive %d nights with friends", Daily = { 1, 3, 8, 12 }, Weekly = { 8, 12, 35, 50 }, Step = 1, Weight = 0.6 },
	{ Id = "Run", Icon = "🚪", Text = "Go on %d expeditions", Daily = { 1, 2, 4, 6 }, Step = 1 },
	{ Id = "Spirit", Icon = "✨", Text = "Rescue %d element spirits", Weekly = { 1, 2, 40, 60 }, Step = 1 },
	{ Id = "Boss", Icon = "👹", Text = "Defeat %d element bosses", Weekly = { 1, 3, 40, 60 }, Step = 1 },
}
Quests.ById = {}
for _, q in ipairs(Quests.Pool) do
	Quests.ById[q.Id] = q
end
Quests.PerDay = 3
Quests.PerWeek = 3
-- Ruby รวมของภารกิจทั้งชุด (สุ่มแบ่งให้แต่ละภารกิจ ไม่ต่ำกว่า MinEach) · รายวัน 3 อัน = 10 · รายสัปดาห์ 3 อัน = 60
Quests.RubyTotal = { Daily = 10, Weekly = 60 }
Quests.RubyMinEach = { Daily = 1, Weekly = 10 }
-- เปลี่ยนเลขนี้ทุกครั้งที่ปรับ RubyTotal/RubyMinEach -> ภารกิจที่สุ่มไว้แล้วในเซฟ (ยังไม่รีเซ็ต) ถูกปรับ Ruby ตามเกณฑ์ใหม่ตอนโหลด
Quests.RubyVersion = 2

-- ปรับ Ruby ของชุดที่สุ่มไว้ก่อนเปลี่ยนเกณฑ์: อันที่กดรับแล้วคงเดิม · อันที่ยังไม่รับ แบ่งงบที่เหลือ (รวม - ที่รับไปแล้ว)
-- ตามสัดส่วนเดิม ไม่ต่ำกว่า MinEach · คืน true ถ้ามีการเปลี่ยน
function Quests.Rebalance(scope, list)
	local total = Quests.RubyTotal[scope]
	if not total or type(list) ~= "table" or #list == 0 then
		return false
	end
	local minEach = math.min(Quests.RubyMinEach[scope] or 0, total // #list)
	local claimed, open, weight = 0, {}, 0
	for _, e in ipairs(list) do
		if e.Claimed then
			claimed += tonumber(e.Ruby) or 0
		else
			table.insert(open, e)
			weight += math.max(tonumber(e.Ruby) or 1, 1)
		end
	end
	if #open == 0 then
		return false
	end
	local budget = math.max(total - claimed, minEach * #open)
	local left = budget - minEach * #open
	local given, changed = 0, false
	for i, e in ipairs(open) do
		local add = (i == #open) and (left - given) or math.floor(left * math.max(tonumber(e.Ruby) or 1, 1) / weight)
		given += add
		local ruby = minEach + add
		if e.Ruby ~= ruby then
			e.Ruby = ruby
			changed = true
		end
	end
	return changed
end
Quests.DailyXP = 60 -- Season XP ต่อภารกิจรายวันที่กดรับ
Quests.WeeklyXP = 250

-- สุ่มภารกิจชุดใหม่ (ผลเหมือนเดิมทุกครั้งสำหรับคน/วันเดียวกัน) -> { { Id, Need, Ruby, Prog = 0 } x count }
function Quests.Roll(scope, period, userId, count)
	local rng = Random.new(period * 7919 + (userId % 1000003) * 31 + (scope == "Weekly" and 17 or 3))
	local bag = {}
	for _, q in ipairs(Quests.Pool) do
		if q[scope] then
			table.insert(bag, q)
		end
	end
	local out = {}
	while #out < count and #bag > 0 do
		local total = 0
		for _, q in ipairs(bag) do
			total += q.Weight or 1
		end
		local r = rng:NextNumber() * total
		local pick = #bag
		for i, q in ipairs(bag) do
			r -= q.Weight or 1
			if r <= 0 then
				pick = i
				break
			end
		end
		local q = table.remove(bag, pick)
		local spec = q[scope]
		local t = rng:NextNumber()
		local step = q.Step or 1
		local need = math.max(step, math.floor((spec[1] + (spec[2] - spec[1]) * t) / step + 0.5) * step)
		local ruby = math.floor(spec[3] + (spec[4] - spec[3]) * t + 0.5)
		table.insert(out, { Id = q.Id, Need = need, Ruby = ruby, Prog = 0, Claimed = false })
	end
	-- แบ่ง Ruby รวมของทั้งชุดแบบสุ่ม (ทุกอันได้อย่างน้อย MinEach · รวมครบพอดี)
	local total = Quests.RubyTotal[scope]
	if total and #out > 0 then
		local minEach = math.min(Quests.RubyMinEach[scope] or 0, total // #out)
		local left = total - minEach * #out
		local w, sum = {}, 0
		for i = 1, #out do
			w[i] = rng:NextNumber() + 0.25
			sum += w[i]
		end
		local given = 0
		for i, e in ipairs(out) do
			local add = (i == #out) and (left - given) or math.floor(left * w[i] / sum)
			given += add
			e.Ruby = minEach + add
		end
	end
	return out
end

function Quests.Describe(entry)
	local q = Quests.ById[entry.Id]
	if not q then
		return "❔", "Quests"
	end
	return q.Icon, string.format(q.Text, entry.Need or 0)
end

---------------------------------------------------------------- ล็อกอิน 7 วัน (วันที่ 7 = รางวัลใหญ่ แล้ววนกลับวันที่ 1)
Quests.LoginRewards = { 5, 10, 15, 20, 25, 30, 35 }
Quests.LoginXP = 40

---------------------------------------------------------------- Season Pass
Quests.SeasonEpoch = 1796083200 -- 1 ธ.ค. 2026 00:00 UTC = เริ่มซีซั่น 1 (เดิม 31 ต.ค. -> เคยขึ้นซีซั่น 2 · เซฟ Id=2 ย้ายเป็น 1 ใน SeasonService:Ensure)
Quests.SeasonLength = 30 * 86400
Quests.SeasonTiers = 30
Quests.XPPerTier = 300
Quests.SeasonPassKey = "SeasonPass" -- Config.GamePasses[].Id
Quests.XP = { Night = 25, Kill = 3, Boss = 60, Spirit = 80 } -- XP ที่ได้ระหว่างเล่น

function Quests.Season(now)
	now = now or os.time()
	return math.max(1, math.floor((now - Quests.SeasonEpoch) / Quests.SeasonLength) + 1)
end

function Quests.SecondsToSeasonEnd(now)
	now = now or os.time()
	return Quests.SeasonEpoch + Quests.Season(now) * Quests.SeasonLength - now
end

function Quests.TierOf(xp)
	return math.min(Quests.SeasonTiers, math.floor((xp or 0) / Quests.XPPerTier))
end

-- ฉายา (โชว์บนหัวในล็อบบี้) และสีฉายา
Quests.Titles = {
	Camper = { Text = "Camper", Icon = "⛺" },
	NightOwl = { Text = "Night Owl", Icon = "🦉" },
	SeasonHero = { Text = "Season Hero", Icon = "🏅" },
	Firekeeper = { Text = "Flamekeeper", Icon = "🔥" },
	BeastSlayer = { Text = "Beast Hunter", Icon = "⚔" },
	ElementLord = { Text = "Lord of Four Elements", Icon = "🔮" },
	Legend = { Text = "Legend of the Wilds", Icon = "👑" },
	Pioneer = { Text = "Pioneer", Icon = "🧭" },
}
Quests.TitleOrder = { "Camper", "NightOwl", "SeasonHero", "Pioneer", "Firekeeper", "BeastSlayer", "ElementLord", "Legend" }
Quests.Colors = {
	Sky = { Text = "Sky Blue", Color = Color3.fromRGB(120, 210, 255) },
	Gold = { Text = "Gold", Color = Color3.fromRGB(255, 214, 90) },
	Ember = { Text = "Ember Red", Color = Color3.fromRGB(255, 120, 70) },
	Frost = { Text = "Ice", Color = Color3.fromRGB(190, 240, 255) },
	Jade = { Text = "Jade", Color = Color3.fromRGB(110, 235, 150) },
	Violet = { Text = "Amethyst", Color = Color3.fromRGB(196, 140, 255) },
	Crimson = { Text = "Blood Moon", Color = Color3.fromRGB(255, 70, 100) },
}
Quests.ColorOrder = { "Sky", "Gold", "Ember", "Frost", "Jade", "Violet", "Crimson" }

-- รางวัลแต่ละขั้น: { Ruby = n } / { Title = id } / { Color = id } / { Class = id } (ใส่ Ruby คู่กับอย่างอื่นได้)
-- สายฟรี: ทุกขั้น 3 Ruby · สายเติม: ทุกขั้น 10 Ruby · ฉายา/สีฉายาแถมแค่บางขั้น (ไม่ให้เยอะ)
-- คลาสในพาสมีตัวเดียว = "พงไพร" (Sage / Wildwood Druid) ขั้นสุดท้ายของสายเติม · มีแล้ว = ได้ Ruby ตามขั้นอย่างเดียว
Quests.Track = { Free = {}, Prem = {} }
Quests.FreeRuby, Quests.PremRuby = 3, 10
do
	local freeSpecial = {
		[10] = { Title = "Camper" }, [30] = { Title = "SeasonHero" },
	}
	local premSpecial = {
		[5] = { Color = "Gold" }, [12] = { Title = "Firekeeper" }, [20] = { Color = "Ember" }, [25] = { Title = "Legend" },
		[30] = { Class = "Sage" },
	}
	for t = 1, Quests.SeasonTiers do
		local f, p = table.clone(freeSpecial[t] or {}), table.clone(premSpecial[t] or {})
		f.Ruby, p.Ruby = Quests.FreeRuby, Quests.PremRuby
		Quests.Track.Free[t], Quests.Track.Prem[t] = f, p
	end
end

function Quests.ClassRefund(id)
	local c = Classes.Data[id]
	return c and math.floor(c.Price / 2) or 0
end

-- ข้อความสั้นของรางวัล (ใช้ใน UI / แจ้งเตือน)
function Quests.RewardText(r)
	local parts = {}
	if r.Ruby then
		table.insert(parts, "♦️ " .. r.Ruby)
	end
	if r.Title and Quests.Titles[r.Title] then
		table.insert(parts, Quests.Titles[r.Title].Icon .. " Title " .. Quests.Titles[r.Title].Text)
	end
	if r.Color and Quests.Colors[r.Color] then
		table.insert(parts, "🎨 Color: " .. Quests.Colors[r.Color].Text)
	end
	if r.Class and Classes.Data[r.Class] then
		table.insert(parts, Classes.Data[r.Class].Icon .. " Class " .. Classes.Data[r.Class].Thai)
	end
	return table.concat(parts, " + ")
end

---------------------------------------------------------------- ความสำเร็จ (หน้า "ป้าย")
-- Stat = ช่องในเซฟ (หรือค่าคำนวณ OwnedCount / MaxClassLevel) · Need = เป้า · Ruby = รางวัลครั้งเดียว
Quests.Achievements = {
	{ Id = "Night5", Text = "🌙 Survive to Night 5", Stat = "BestNight", Need = 5, Ruby = 4 },
	{ Id = "Night10", Text = "🌙 Survive to Night 10", Stat = "BestNight", Need = 10, Ruby = 8 },
	{ Id = "Night25", Text = "🌕 Survive to Night 25", Stat = "BestNight", Need = 25, Ruby = 15 },
	{ Id = "Night50", Text = "🌕 Survive to Night 50", Stat = "BestNight", Need = 50, Ruby = 30 },
	{ Id = "Night109", Text = "👑 Conquer the Final Night", Stat = "BestNight", Need = 109, Ruby = 80 },
	{ Id = "Kills50", Text = "🐾 Hunt 50 animals", Stat = "Kills", Need = 50, Ruby = 4 },
	{ Id = "Kills250", Text = "🐾 Hunt 250 animals", Stat = "Kills", Need = 250, Ruby = 12 },
	{ Id = "Kills1000", Text = "🐺 Hunt 1000 animals", Stat = "Kills", Need = 1000, Ruby = 30 },
	{ Id = "Nights20", Text = "🔥 Survive 20 nights total", Stat = "NightsTotal", Need = 20, Ruby = 6 },
	{ Id = "Nights100", Text = "🔥 Survive 100 nights total", Stat = "NightsTotal", Need = 100, Ruby = 20 },
	{ Id = "Owned3", Text = "🎒 Own 3 classes", Stat = "OwnedCount", Need = 3, Ruby = 6 },
	{ Id = "Owned6", Text = "🎒 Own 6 classes", Stat = "OwnedCount", Need = 6, Ruby = 12 },
	{ Id = "OwnedAll", Text = "🏆 Collect every class", Stat = "OwnedCount", Need = "AllClasses", Ruby = 40 },
	{ Id = "ClassLv3", Text = "⭐ Class level 3", Stat = "MaxClassLevel", Need = 3, Ruby = 8 },
	{ Id = "Revive10", Text = "🩹 Revive teammates 10 times", Stat = "Revives", Need = 10, Ruby = 10 },
	{ Id = "Revive50", Text = "🩹 Revive teammates 50 times", Stat = "Revives", Need = 50, Ruby = 25 },
	{ Id = "Fuel1000", Text = "🔥 Add 1,000 fuel", Stat = "FuelAdded", Need = 1000, Ruby = 6 },
	{ Id = "Fuel10000", Text = "🔥 Add 10,000 fuel", Stat = "FuelAdded", Need = 10000, Ruby = 20 },
	{ Id = "Craft50", Text = "🔨 Craft 50 items", Stat = "Crafts", Need = 50, Ruby = 10 },
	{ Id = "Craft250", Text = "🔨 Craft 250 items", Stat = "Crafts", Need = 250, Ruby = 25 },
	{ Id = "Gather1000", Text = "🪵 Gather 1,000 materials", Stat = "Gathered", Need = 1000, Ruby = 12 },
	{ Id = "Runs20", Text = "🚪 Go on 20 expeditions", Stat = "Runs", Need = 20, Ruby = 10 },
	{ Id = "Runs100", Text = "🚪 Go on 100 expeditions", Stat = "Runs", Need = 100, Ruby = 30 },
	{ Id = "Spirits4", Text = "✨ Rescue 4 element spirits", Stat = "SpiritsSaved", Need = 4, Ruby = 15 },
	{ Id = "Boss10", Text = "👹 Defeat 10 bosses", Stat = "BossKills", Need = 10, Ruby = 25 },
	{ Id = "Quest30", Text = "📜 Complete 30 quests", Stat = "QuestsDone", Need = 30, Ruby = 15 },
	{ Id = "Streak7", Text = "📅 Log in 7 days in a row", Stat = "BestStreak", Need = 7, Ruby = 12 },
}
Quests.AchievementById = {}
for _, a in ipairs(Quests.Achievements) do
	Quests.AchievementById[a.Id] = a
end

-- ค่าเป้าที่ขึ้นกับข้อมูลอื่น (จำนวนคลาสทั้งหมด) — ส่ง classCount มาจาก Classes.Order
function Quests.NeedOf(a, classCount)
	if a.Need == "AllClasses" then
		return classCount or 10
	end
	return a.Need
end

function Quests.StatOf(data, key)
	data = data or {}
	if key == "OwnedCount" then
		local n = 0
		for _, v in pairs(data.Owned or {}) do
			if v then
				n += 1
			end
		end
		return n
	elseif key == "MaxClassLevel" then
		local best = 1
		for _, lv in pairs(data.ClassLevel or {}) do
			best = math.max(best, tonumber(lv) or 1)
		end
		return best
	end
	return tonumber(data[key]) or 0
end

return Quests
