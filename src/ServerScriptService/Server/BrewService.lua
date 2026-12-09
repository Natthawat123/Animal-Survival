--[[
	BrewService — ที่ทำยา (สิ่งก่อสร้าง BrewStand) + ผลของยา
	  สูตร (Recipes): ใช้เห็ดเรืองแสงจากฝนสปอร์ (ไบโอมดิน) เป็นหลัก
	  ผลยา (Player attribute Potion_<ชนิด> = เวลาเซิร์ฟเวอร์ที่หมดฤทธิ์):
	    Swift = วิ่งเร็วขึ้น (client CombatClient อ่าน) · Regen = ฟื้นเลือดทุกวิ (ลูปนี้)
	    Sight = มองในที่มืด (client AtmosphereController) · Ward = รับดาเมจน้อยลง (SurvivalService:Damage)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Items = require(ReplicatedStorage.Shared.Items)
local BrewRecipes = require(ReplicatedStorage.Shared.BrewRecipes)

local BrewService = {}

BrewService.Recipes = BrewRecipes -- สูตร: Shared/BrewRecipes (หน้าต่างปรุงยาฝั่ง client ใช้ชุดเดียวกัน)

BrewService.Effects = {
	Swift = { Time = 60, Text = "💨 Swift Potion: run 20% faster for 60s", Speed = 1.2 },
	Regen = { Time = 30, Text = "❤️ Regen Potion: +2 HP every second for 30s", Heal = 2 },
	Sight = { Time = 90, Text = "👁 Night Sight Potion: see in the dark for 90s" },
	Ward = { Time = 60, Text = "🛡 Ward Potion: take 20% less damage for 60s", Taken = 0.8 },
}

function BrewService:Init(ctx)
	self.ctx = ctx
	ctx.Remotes.Get("Brew").OnServerEvent:Connect(function(player, action, id)
		if action == "Brew" and type(id) == "string" then
			self:Brew(player, id)
		end
	end)
end

function BrewService:Setup(model)
	local host = model:FindFirstChild("Pot", true) or model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	if not host then
		return
	end
	-- ปุ่มเดียว (E) -> เปิดหน้าต่างปรุงยา (เลือกยา + ดูวัตถุดิบ) เหมือนโต๊ะคราฟต์ · เดิม 4 ปุ่ม F/R/T/E ติดหม้อ
	local p = Instance.new("ProximityPrompt")
	p.Name = "BrewOpen"
	p.ActionText = "Brew Potions"
	p.ObjectText = "Brewing Cauldron"
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.HoldDuration = 0
	p.MaxActivationDistance = 12
	p.RequiresLineOfSight = false
	p.Parent = host
	p.Triggered:Connect(function(player)
		if player:GetAttribute("InRun") then
			self.ctx.Remotes.Get("Brew"):FireClient(player, "Open", host.Position)
		end
	end)
end

function BrewService:Brew(player, id)
	local recipe
	for _, r in ipairs(self.Recipes) do
		if r.Id == id then
			recipe = r
		end
	end
	if not recipe or not player:GetAttribute("InRun") then
		return false
	end
	local inv = self.ctx.Services.InventoryService
	if not inv:Spend(player, recipe.Cost) then
		self.ctx.Notify(player, "Not enough ingredients", "Error")
		return false
	end
	inv:Add(player, id, 1)
	self.ctx.Notify(player, "⚗️ Brewed: " .. (Items.DisplayName and Items.DisplayName(id) or id), "Success")
	return true
end

-- ดื่มยา (SurvivalService:UseItem เรียกเมื่อ item.Potion)
function BrewService:Apply(player, kind)
	local e = self.Effects[kind]
	if not e then
		return
	end
	player:SetAttribute("Potion_" .. kind, Workspace:GetServerTimeNow() + e.Time)
	self.ctx.Notify(player, e.Text, "Success")
end

function BrewService:Active(player, kind)
	return (player:GetAttribute("Potion_" .. kind) or 0) > Workspace:GetServerTimeNow()
end

-- ตัวคูณดาเมจที่รับ (ยาป้องกัน)
function BrewService:TakenMult(player)
	return self:Active(player, "Ward") and self.Effects.Ward.Taken or 1
end

function BrewService:Start(ctx)
	task.spawn(function()
		while true do
			task.wait(1)
			local now = Workspace:GetServerTimeNow()
			for _, p in ipairs(Players:GetPlayers()) do
				if (p:GetAttribute("Potion_Regen") or 0) > now then
					ctx.Services.SurvivalService:Heal(p, self.Effects.Regen.Heal)
				end
				-- หมดฤทธิ์ / ออกจากรอบ = ล้างค่า
				for kind in pairs(self.Effects) do
					local t = p:GetAttribute("Potion_" .. kind)
					if t and (t <= now or not p:GetAttribute("InRun")) then
						p:SetAttribute("Potion_" .. kind, nil)
					end
				end
			end
		end
	end)
end

return BrewService
