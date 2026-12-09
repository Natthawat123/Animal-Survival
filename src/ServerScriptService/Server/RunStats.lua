--[[
	RunStats — สถิติรายคนของรอบนี้ (โชว์ในหน้าสรุปตอนจบรอบ: ทีมตายหมด / กลับบ้าน)
	  RunStats.Add(player, key, n)  key = Kills · Damage · Gathered · Revives · Fuel · Crafts · Bosses
	  RunStats.Summary()            -> รายชื่อเรียงตามคะแนน { Name, Kills, Damage, ..., Score, MVP = true (คนแรก) }
	  RunStats.Reset()              -> ล้างตอนเริ่มรอบใหม่ (DirectorService:ResetRun)
	  เก็บตาม UserId: หลุดแล้วกลับเข้ารอบเดิม (RejoinService) ในเซิร์ฟเวอร์เดิม สถิติยังอยู่
	  QuestService:Progress ส่งต่อมาให้ (Kill/Gather/Revive/Fuel/Craft/Boss) · ดาเมจมาจาก AnimalService:TakeDamage
]]

local RunStats = {}

local KEYS = { "Kills", "Damage", "Gathered", "Revives", "Fuel", "Crafts", "Bosses" }
-- น้ำหนักคะแนน MVP: ช่วยเพื่อน/ฆ่าบอสสำคัญสุด · ดาเมจ/เก็บของ/เติมไฟ ได้ตามปริมาณ
local WEIGHT = { Kills = 10, Damage = 0.05, Gathered = 1, Revives = 60, Fuel = 0.5, Crafts = 4, Bosses = 80 }
-- ชนิดใน QuestService:Progress -> คีย์สถิติ
RunStats.FromQuest = { Kill = "Kills", Gather = "Gathered", Revive = "Revives", Fuel = "Fuel", Craft = "Crafts", Boss = "Bosses" }

local stats = {}

function RunStats.Reset()
	table.clear(stats)
end

function RunStats.Add(player, key, n)
	n = tonumber(n) or 1
	if n <= 0 or not WEIGHT[key] or typeof(player) ~= "Instance" or not player:IsA("Player") or not player:GetAttribute("InRun") then
		return
	end
	local s = stats[player.UserId]
	if not s then
		s = {}
		stats[player.UserId] = s
	end
	s.Name = player.DisplayName
	s[key] = (s[key] or 0) + n
end

-- สถิติของคนนี้ (เก็บไว้ตอนหลุด/เซิร์ฟเวอร์ปิด -> RejoinService) / คืนสถิติตอนกลับเข้ารอบ
function RunStats.Row(uid)
	local s = stats[uid]
	if not s then
		return nil
	end
	local out = { Name = s.Name }
	for _, k in ipairs(KEYS) do
		out[k] = s[k]
	end
	return out
end
function RunStats.Restore(player, row)
	if type(row) ~= "table" or typeof(player) ~= "Instance" then
		return
	end
	local s = stats[player.UserId] or {}
	stats[player.UserId] = s
	s.Name = player.DisplayName
	for _, k in ipairs(KEYS) do
		local v = tonumber(row[k])
		if v and v > (s[k] or 0) then
			s[k] = v
		end
	end
end

-- players (ไม่บังคับ): ทุกคนในรอบได้แถวในตาราง แม้ยังไม่ได้ทำอะไรเลย (เดิมไม่มีสถิติ = ไม่มีแถว -> ตารางหายทั้งตาราง เหลือแต่ปุ่ม OK)
function RunStats.Summary(players)
	for _, p in ipairs(players or {}) do
		if typeof(p) == "Instance" and p:IsA("Player") and not stats[p.UserId] then
			stats[p.UserId] = { Name = p.DisplayName }
		end
	end
	local list = {}
	for uid, s in pairs(stats) do
		local row = { Name = s.Name or "?", UserId = uid, Score = 0 }
		for _, k in ipairs(KEYS) do
			row[k] = math.floor(s[k] or 0)
			row.Score += row[k] * WEIGHT[k]
		end
		table.insert(list, row)
	end
	table.sort(list, function(a, b)
		return a.Score > b.Score
	end)
	if list[1] and list[1].Score > 0 then
		list[1].MVP = true
	end
	return list
end

return RunStats
