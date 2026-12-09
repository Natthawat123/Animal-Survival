--[[
	BrewRecipes — สูตรยาของหม้อปรุงยา (BrewStand) ใช้ร่วมกัน server (BrewService) + client (หน้าต่างปรุงยาใน Menus)
	  Cost = วัตถุดิบ (หักจากกระสอบ/คลังแคมป์) · Effect = คำอธิบายฤทธิ์ยาบนการ์ด
]]

local BrewRecipes = {
	{ Id = "SwiftPotion", Cost = { GlowShroom = 2, Berries = 2 }, Effect = "Run 20% faster for 60s" },
	{ Id = "RegenPotion", Cost = { GlowShroom = 2, CookedMeat = 1 }, Effect = "Recover 2 HP every second for 30s" },
	{ Id = "SightPotion", Cost = { GlowShroom = 2, Coal = 1 }, Effect = "See clearly in the dark for 90s" },
	{ Id = "WardPotion", Cost = { GlowShroom = 2, Bone = 1 }, Effect = "Take 20% less damage for 60s" },
}

BrewRecipes.ById = {}
for _, r in ipairs(BrewRecipes) do
	BrewRecipes.ById[r.Id] = r
end

return BrewRecipes
