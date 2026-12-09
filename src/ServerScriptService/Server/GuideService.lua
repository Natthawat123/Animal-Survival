--[[
	GuideService — ภารกิจนำทางผู้เล่นใหม่ (รอบแรก) + จำคำแนะนำครั้งแรกตามสถานการณ์ (GuideUI ฝั่ง client)
	  ขั้น: 1 ตัดต้นไม้ -> 2 เก็บไม้ -> 3 โยนไม้เข้ากองไฟ -> 4 คราฟต์ที่โต๊ะ -> 5 รอดคืนแรก -> รางวัล Ruby
	  player attribute "GuideStep" = ขั้นที่กำลังทำ (0 = ไม่แสดง: จบแล้ว/ข้าม/อยู่ล็อบบี้)
	  player attribute "GuideHints" = JSON { key = true } คำแนะนำที่เคยเห็นแล้ว (ไม่เด้งซ้ำ)
	  data.Guide: nil = ยังไม่เริ่ม · 1..5 = ขั้นปัจจุบัน · 0 = จบ/ข้ามแล้ว · data.Hints = { key = true }
	  ผู้เล่นเก่า (เคยรอดถึงคืน 2 แล้ว) ข้ามอัตโนมัติ
	  ระบบอื่นแจ้งเหตุการณ์ผ่าน QuestService:Progress (Gather/Fuel/Craft/Night) + DropService:Pickup ("Pickup")
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

local GuideService = {}
GuideService.Steps = { "Chop", "Pickup", "Fuel", "Craft", "Night" }
GuideService.Reward = 0 -- Ruby ตอนจบไกด์ (0 = ไม่ให้)

local MATCH = {
	Chop = function(kind, extra)
		return kind == "Gather" and extra == "Wood"
	end,
	Pickup = function(kind, extra)
		return kind == "Pickup" and extra == "Wood"
	end,
	Fuel = function(kind)
		return kind == "Fuel"
	end,
	Craft = function(kind)
		return kind == "Craft"
	end,
	Night = function(kind)
		return kind == "Night"
	end,
}

local function ds(self)
	return self.ctx.Services.DataService
end

function GuideService:Init(ctx)
	self.ctx = ctx
end

function GuideService:PushHints(player, data)
	local ok, json = pcall(HttpService.JSONEncode, HttpService, type(data.Hints) == "table" and data.Hints or {})
	player:SetAttribute("GuideHints", ok and json or "{}")
end

-- เข้ารอบ: เริ่ม/ต่อไกด์ · ออกรอบ (ล็อบบี้) = ซ่อน
function GuideService:Refresh(player)
	local data = ds(self):Get(player)
	if not data then
		return
	end
	if data.Guide == nil then
		local veteran = (data.BestNight or 0) >= 2 or (data.NightsTotal or 0) >= 3
		data.Guide = veteran and 0 or 1
	end
	self:PushHints(player, data)
	player:SetAttribute("GuideStep", player:GetAttribute("InRun") and data.Guide or 0)
end

function GuideService:OnEvent(player, kind, extra)
	if not (player and player.Parent and player:GetAttribute("InRun")) then
		return
	end
	local data = ds(self):Get(player)
	local step = data and data.Guide
	if not step or step <= 0 then
		return
	end
	local key = GuideService.Steps[step]
	if not (key and MATCH[key](kind, extra)) then
		return
	end
	step += 1
	if step > #GuideService.Steps then
		data.Guide = 0
		player:SetAttribute("GuideStep", 0)
		player:SetAttribute("GuideDoneAt", workspace:GetServerTimeNow()) -- client โชว์ฉลองจบไกด์
		if GuideService.Reward > 0 then
			ds(self):AddDiamonds(player, GuideService.Reward, "Tutorial")
		end
		return
	end
	data.Guide = step
	player:SetAttribute("GuideStep", step)
end

function GuideService:Start()
	Remotes.Get("GuideAction").OnServerEvent:Connect(function(player, action, key)
		local data = ds(self):Get(player)
		if not data then
			return
		end
		if action == "skip" then
			data.Guide = 0
			player:SetAttribute("GuideStep", 0)
		elseif action == "restart" then -- ปุ่ม "วิธีเล่น": เริ่มไกด์ใหม่ในรอบถัดไป/รอบนี้
			data.Guide = 1
			player:SetAttribute("GuideStep", player:GetAttribute("InRun") and 1 or 0)
		elseif action == "hint" and type(key) == "string" and #key <= 24 and key:match("^%w+$") then
			data.Hints = type(data.Hints) == "table" and data.Hints or {}
			local n = 0
			for _ in pairs(data.Hints) do
				n += 1
			end
			if not data.Hints[key] and n < 40 then
				data.Hints[key] = true
				self:PushHints(player, data)
			end
		end
	end)
	local function hook(player)
		player:GetAttributeChangedSignal("InRun"):Connect(function()
			self:Refresh(player)
		end)
		-- โปรไฟล์โหลดช้ากว่า PlayerAdded: รอสักพักแล้วตั้งค่าแรก
		task.spawn(function()
			for _ = 1, 40 do
				if not player.Parent then
					return
				end
				if ds(self):Get(player) then
					self:Refresh(player)
					return
				end
				task.wait(0.5)
			end
		end)
	end
	Players.PlayerAdded:Connect(hook)
	for _, p in ipairs(Players:GetPlayers()) do
		hook(p)
	end
end

return GuideService
