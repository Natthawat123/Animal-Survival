--[[ ASXmasRun (server) — build_rbxlx.py --xmasrun · อีเวนต์คริสต์มาสในรอบเล่น:
	หีบ 3 ระดับ (ปิด/ฝาเปิด) + กล่องชนเผ่า 2 แบบ + กล่องเพชรชนเผ่า วางเรียงใกล้แคมป์ · เปิดกล่องเพชรในหมู่บ้านจริง (ต้องได้ Ruby 1-2) · แคมป์แต่งคริสต์มาส ]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local flag = ReplicatedStorage:FindFirstChild("ASXmasRun")
if not flag then
	return
end
local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
repeat
	task.wait(1)
until player:GetAttribute("InRun") and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
task.wait(4)
local ctx = require(game:GetService("ServerScriptService").Server.RejoinService).ctx
local S = ctx.Services
local PropBuilder = require(ReplicatedStorage.Shared.PropBuilder)
local ChestLid = require(ReplicatedStorage.Shared.ChestLid)
player:SetAttribute("TestGod", true)
local props = ReplicatedStorage.Assets.Props
for _, n in ipairs({ "Chest1", "Chest1Open", "Chest3Open", "TribeBoxMon", "TribeBoxBoss", "XmasTribeBoxGem", "Chest1_Normal", "TribeBoxMon_Normal" }) do
	print("[AS] XMASRUN asset", n, props:FindFirstChild(n) ~= nil)
end
local camp = Workspace:FindFirstChild("XmasCamp", true)
print("[AS] XMASRUN camp decor", camp and #camp:GetChildren() or -1)

local base = ctx.CampPosition + Vector3.new(70, 0, 50)
local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Include
rp.FilterDescendantsInstances = { Workspace.Terrain }
local folder = Instance.new("Folder")
folder.Name = "XmasRunRow"
folder.Parent = Workspace
local row = { { "Chest1", 5.4 }, { "Chest2", 6.2 }, { "Chest3", 7.2 }, { "Chest1Open", 5.4 }, { "Chest2Open", 6.2 }, { "Chest3Open", 7.2 }, { "TribeBoxMonOpen", 6.5 }, { "TribeBoxBossOpen", 9.5 }, { "XmasTribeBoxGemOpen", 5 } }
for i, e in ipairs(row) do
	local p = base + Vector3.new((i - 5) * 10, 0, 0)
	local hit = Workspace:Raycast(p + Vector3.new(0, 200, 0), Vector3.new(0, -400, 0), rp)
	local m = PropBuilder.Imported(e[1], CFrame.new(hit and hit.Position or p), e[2], folder, true)
	local lid, hinge
	if m then
		lid, hinge = ChestLid.Find(m)
	end
	if lid and (i == 4 or i == 5 or i >= 7) then
		lid.CFrame = ChestLid.CFrameAt(ChestLid.Closed(lid), hinge, 1)
	end
	print(string.format("[AS] XMASRUN row %s model=%s lid=%s", e[1], tostring(m ~= nil), tostring(lid ~= nil)))
end
flag:SetAttribute("Row", base)
flag:SetAttribute("Camp", ctx.CampPosition)

-- กล่องเพชรในหมู่บ้านจริง
local gem
for _, c in ipairs(CollectionService:GetTagged("Chest")) do
	if c:GetAttribute("TribeBox") == "Gem" then
		gem = c
		break
	end
end
print("[AS] XMASRUN gem chest", gem and gem:GetFullName() or "MISSING")
if gem then
	local v = gem.Parent
	while v and not CollectionService:HasTag(v, "Village") do
		v = v.Parent
	end
	if v then
		v:SetAttribute("ClearedAt", os.clock())
		v:SetAttribute("GuardsLeft", 0)
	end
	local tb
	for _, c in ipairs(v and v:GetDescendants() or {}) do
		if c:GetAttribute("TribeBox") == "Mon" then
			tb = c
		end
	end
	local mp = tb and tb:GetPivot() or gem:GetPivot()
	-- กล้อง/ผู้เล่นไปรอในโถงก่อน (แอนิเมชันฝาเล่นเฉพาะเมื่อกล้องอยู่ใกล้ < 400 stud)
	S.DevService:Teleport(player, (mp * CFrame.new(0, 0, 16)).Position)
	flag:SetAttribute("HallCam", (mp * CFrame.new(2, 5, 13)).Position)
	flag:SetAttribute("HallAt", (mp * CFrame.new(3.5, 0.5, -1)).Position)
	task.wait(7)
	if v then
		v:SetAttribute("ClearedAt", os.clock())
		v:SetAttribute("GuardsLeft", 0)
	end
	print("[AS] XMASRUN inrun", player:GetAttribute("InRun"), v and v:GetAttribute("GuardsLeft"))
	local before = player:GetAttribute("Diamonds") or 0
	S.LootService:Open(gem, player)
	if tb then
		S.LootService:Open(tb, player) -- กล่องชนเผ่าหมู่บ้าน: ฝาต้องเด้งเปิด
	end
	flag:SetAttribute("Opened", true)
	task.wait(0.5)
	local mid = player:GetAttribute("Diamonds") or 0
	S.LootService:Open(gem, player)
	task.wait(0.5)
	print(string.format("[AS] XMASRUN gem ruby %d -> %d (second open -> %d)", before, mid, player:GetAttribute("Diamonds") or 0))
	flag:SetAttribute("Gem", gem:GetPivot().Position)
	task.wait(6)
end
S.DevService:Teleport(player, ctx.CampPosition + Vector3.new(-10, 0, 14))
-- พ่อค้าเดินทาง (หมวกซานต้า)
if not S.TraderService.root then
	pcall(function()
		S.TraderService:Arrive(true)
	end)
end
task.wait(3)
local tr = S.TraderService.root
print("[AS] XMASRUN trader", tr ~= nil, tr and (tr.Parent:FindFirstChild("SantaHat") ~= nil))
if tr then
	tr.Anchored = true
	flag:SetAttribute("Trader", tr.Position)
	flag:SetAttribute("TraderLook", tr.CFrame.LookVector)
	task.wait(1)
	flag:SetAttribute("Trader", tr.Position)
	flag:SetAttribute("TraderLook", tr.CFrame.LookVector)
end
flag:SetAttribute("Ready", true)
