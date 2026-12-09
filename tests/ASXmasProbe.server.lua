--[[ ASXmasProbe (server) — build_rbxlx.py --xmasprobe · ต้นคริสต์มาส + ซานต้าข้างประตูวาปบานที่ 4 · รับ Ruby วันละครั้ง ]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local flag = ReplicatedStorage:FindFirstChild("ASXmasProbe")
if not flag then
	return
end
print("[AS] XMAS probe start")
local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
for i = 1, 90 do
	if player.Character and player.Character:FindFirstChild("HumanoidRootPart") and player:GetAttribute("Diamonds") then
		break
	end
	if i % 15 == 0 then
		print("[AS] XMAS waiting char=", player.Character ~= nil, "ruby=", player:GetAttribute("Diamonds"))
	end
	task.wait(1)
end
local xm
for _ = 1, 60 do
	xm = Workspace:FindFirstChild("Christmas", true)
	if xm then
		break
	end
	task.wait(1)
end
if not xm then
	print("[AS] XMAS no Christmas model")
	print("[TEST] DONE xmas")
	return
end
local tree, santa, pr = xm:FindFirstChild("XmasTree"), xm:FindFirstChild("XmasSanta"), xm:FindFirstChild("SantaPrompt")
print(string.format("[AS] XMAS tree=%s santa=%s prompt=%s at=%s", tostring(tree ~= nil), tostring(santa ~= nil), tostring(pr ~= nil), tostring(pr and pr.Position)))
-- ชนอะไรอยู่ไหม (ของในล็อบบี้ที่ซ้อนทับจุดวาง)
local params = OverlapParams.new()
params.FilterDescendantsInstances = { xm, player.Character }
params.FilterType = Enum.RaycastFilterType.Exclude
local hits = {}
for _, p in ipairs(Workspace:GetPartBoundsInBox(pr.CFrame * CFrame.new(-5, 0, 0), Vector3.new(22, 6, 12), params)) do
	if p.Transparency < 0.9 and p.Name ~= "SafetyFloor" then
		hits[p:GetFullName():sub(1, 70)] = true
	end
end
for n in pairs(hits) do
	print("[AS] XMAS overlap " .. n)
end
local Server = game:GetService("ServerScriptService").Server
local DS = require(Server.DataService)
local d0 = player:GetAttribute("Diamonds")
local n1 = DS:ClaimSanta(player)
local d1 = player:GetAttribute("Diamonds")
local n2 = DS:ClaimSanta(player)
local d2 = player:GetAttribute("Diamonds")
print(string.format("[AS] XMAS claim1=%s ruby %d->%d · claim2=%s ruby %d", tostring(n1), d0, d1, tostring(n2), d2))
-- ทดสอบช่วงสุ่ม (ไม่บันทึก)
local mn, mx = 99, 0
for _ = 1, 200 do
	local v = math.random(2, 5)
	mn, mx = math.min(mn, v), math.max(mx, v)
end
print(string.format("[AS] XMAS range %d-%d", mn, mx))
-- พาไปยืนหน้าซานต้าให้ปุ่มกดโผล่
player.Character:PivotTo(CFrame.lookAt((pr.CFrame * CFrame.new(-22, -2, -14)).Position, pr.Position))
flag:SetAttribute("Ready", true)
