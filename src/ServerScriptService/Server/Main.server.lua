--[[
	109 NIGHTS: The Mysterious Portal
	Main (server): สุ่ม seed -> สร้างแมพยักษ์ 4 ธาตุ -> วางพร็อพ/สถานที่ -> เปิดทุกระบบ -> ให้ผู้เล่นเกิด
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
if ReplicatedStorage:FindFirstChild("ASAutoTest") and not ReplicatedStorage:FindFirstChild("ASSiteProbe") then -- ถ่ายเช็กจุดสำคัญใช้แมพขนาดจริง
	Config.ApplyTestOverrides()
end
-- อีเวนต์คริสต์มาส: สลับโมเดลกล่อง (หีบ 3 ระดับ + กล่องชนเผ่า) เป็นชุดคริสต์มาส ก่อนสร้างแมพ/ผู้เล่นเข้า
--   Assets.Props.Xmas<ชื่อ> -> <ชื่อ> · ของเดิมเปลี่ยนชื่อเป็น <ชื่อ>_Normal (ปิดอีเวนต์ = ใช้ของเดิม)
if Config.Christmas and Config.Christmas.Enabled then
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local props = assets and assets:FindFirstChild("Props")
	if props then
		for _, n in ipairs(Config.Christmas.SwapProps or {}) do
			local x = props:FindFirstChild("Xmas" .. n)
			if x then
				local o = props:FindFirstChild(n)
				if o then
					o.Name = n .. "_Normal"
				end
				x.Name = n
			end
		end
	end
end
local Remotes = require(Shared.Remotes)
local MapLayout = require(Shared.MapLayout)
local MapGenerator = require(Shared.MapGenerator)
local PropBuilder = require(Shared.PropBuilder)
local Atmosphere = require(Shared.Atmosphere)
local Items = require(Shared.Items)

Players.CharacterAutoLoads = false
Remotes.Init()

---------------------------------------------------------------- สถานะเกม (client อ่านจาก attributes)
local State = Instance.new("Folder")
State.Name = "GameState"
State:SetAttribute("Ready", false)
State:SetAttribute("Phase", "Loading")
State:SetAttribute("LoadProgress", 0)
State:SetAttribute("Night", 1)
State.Parent = ReplicatedStorage

-- เซิร์ฟเวอร์ทีมที่เปิดใหม่เพื่อเล่นรอบเดิมต่อ (ทุกคนหลุดออกไปก่อนหน้า) -> ใช้ seed เดิม = แมพเดิม
local resume = require(script.Parent:WaitForChild("RejoinService")).LoadHeldRun()
-- เทสต์ (--resumejson): เปิดจากข้อมูลเซฟโลกที่ฝังไว้ เหมือนเซิร์ฟเวอร์ทีมที่โหลดโลกเดิม
local resumeJson = ReplicatedStorage:FindFirstChild("ASResumeJSON")
if resumeJson then
	local ok, v = pcall(game:GetService("HttpService").JSONDecode, game:GetService("HttpService"), resumeJson.Value)
	resume = ok and type(v) == "table" and v or resume
end
local seedValue = ReplicatedStorage:FindFirstChild("ASSeed")
local seed = (resume and resume.Seed) or (seedValue and seedValue.Value) or Config.Seed or Random.new():NextInteger(1, 2 ^ 30)
State:SetAttribute("Seed", seed)
State:SetAttribute("MapSize", Config.MapSize)
State:SetAttribute("WaterLevel", Config.WaterLevel)
print(string.format("[AS] seed=%d map=%d", seed, Config.MapSize))

local layout = MapLayout.new(seed, Config.MapSize, Config)

-- ลบแมพตัวอย่างจากปลั๊กอิน (ถ้าเซฟติดมา)
Workspace.Terrain:Clear()
local old = Workspace:FindFirstChild("World")
if old then
	old:Destroy()
end
Atmosphere.Install(Lighting)
Atmosphere.Apply(Lighting, Atmosphere.Values("Heart", 0))

---------------------------------------------------------------- บริการทั้งหมด
local Server = script.Parent
local ctx = {
	Config = Config,
	Layout = layout,
	Seed = seed,
	Resume = resume,
	State = State,
	Remotes = Remotes,
	Services = {},
	CampPosition = Vector3.new(0, layout:HeightAt(0, 0) + 0.5, 0),
}
State:SetAttribute("CampPos", ctx.CampPosition)
function ctx.Notify(player, text, kind)
	Remotes.Get("Notify"):FireClient(player, text, kind or "Info")
end
-- ส่งให้เฉพาะผู้เล่นที่อยู่ในรอบ (ในแมพ) — คนในล็อบบี้ไม่ต้องเห็นเหตุการณ์ในเกม
function ctx.FireRun(remoteName, ...)
	local remote = Remotes.Get(remoteName)
	for _, p in ipairs(game:GetService("Players"):GetPlayers()) do
		if p:GetAttribute("InRun") then
			remote:FireClient(p, ...)
		end
	end
end
-- except = ไม่ส่งให้คนนี้ (เช่น คนที่ล้มเองไม่ต้องเห็น "X ล้มลง")
function ctx.Broadcast(text, kind, except)
	local remote = Remotes.Get("Notify")
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= except and p:GetAttribute("InRun") then
			remote:FireClient(p, text, kind or "Info")
		end
	end
end

local order = {
	"DataService", "DevService", "InventoryService", "DropService", "SurvivalService", "LobbyService", "MonetizationService", "ResourceService", "CampService", "BuildingService",
	"CombatService", "AnimalService", "SkillService", "SpiritService", "MountService", "LootService", "TraderService", "TeleporterService", "KrathongService", "DirectorService",
	"FriendService", "SeasonService", "QuestService", "GuideService",
	"PingService", "RejoinService",
	"EventService", "WeatherService", "BiomeWeatherService", "BrewService", "SanctumService", "PortalService", "WorldService", "EscapeService", "StorageService", "VillageService", "SkyLighthouseService", "BodyService", "FishingService",
}
for _, name in ipairs(order) do
	ctx.Services[name] = require(Server:WaitForChild(name))
end
for _, name in ipairs(order) do
	ctx.Services[name]:Init(ctx)
end
local function start(names)
	for _, name in ipairs(names) do
		local ok, err = pcall(function()
			ctx.Services[name]:Start(ctx)
		end)
		if not ok then
			warn("[AS] start " .. name .. " failed:", err)
		end
	end
end

-- ช่วงที่ 1: ล็อบบี้พร้อมทันที (ผู้เล่นเกิดในล็อบบี้ระหว่างรอสร้างแมพ)
ctx.Services.LobbyService:Build()
start({ "DataService", "DevService", "InventoryService", "SurvivalService", "LobbyService", "MonetizationService", "RejoinService", "WorldService" })
start({ "FriendService", "SeasonService", "QuestService", "GuideService" }) -- ภารกิจ / ล็อกอิน / Season Pass / โค้ด / โบนัสเพื่อน

---------------------------------------------------------------- สร้างโลก
local t0 = os.clock()
-- Studio (กด Play) เซิร์ฟเวอร์กับผู้เล่นอยู่โปรแกรมเดียวกัน -> แบ่งเวลาสร้างโลกต่อเฟรมให้น้อยลง หน้าโหลด/ล็อบบี้จะไม่กระตุก
local genBudget = game:GetService("RunService"):IsStudio() and 0.016 or 0.04
MapGenerator.Generate(layout, {
	Yield = true,
	Budget = genBudget,
	Progress = function(done, total)
		State:SetAttribute("LoadProgress", done / total * 0.8)
	end,
})
State:SetAttribute("LoadProgress", 0.85)
print(string.format("[AS] terrain %.1fs", os.clock() - t0))
local world = PropBuilder.BuildWorld(layout, { Density = Config.PropDensity, Yield = true, Budget = genBudget * 0.75 })
-- แคมป์วางบนพื้นจริง (สูงกว่า HeightAt ได้) -> อัปเดตตำแหน่งแคมป์ให้ตรง
local campModel = world:FindFirstChild("Sites") and world.Sites:FindFirstChild("Camp")
if campModel and campModel:GetAttribute("GroundY") then
	ctx.CampPosition = Vector3.new(0, campModel:GetAttribute("GroundY") + 0.5, 0)
	State:SetAttribute("CampPos", ctx.CampPosition)
end
State:SetAttribute("LoadProgress", 1)
print(string.format("[AS] world ready %.1fs props=%d", os.clock() - t0, world:GetAttribute("PropCount") or 0))
for _, sp in ipairs(layout.Specials) do
	if sp.Kind == "Shrine" or sp.Kind == "Lair" or sp.Kind == "Village" or sp.Kind == "Stronghold" then
		State:SetAttribute(sp.Kind .. "_" .. sp.Element, sp.Position)
	end
end
for _, site in ipairs(layout.SiteList) do
	State:SetAttribute("Site_" .. site.Element, Vector3.new(site.X, 0, site.Z))
end

-- ช่วงที่ 2: ระบบในแมพ
start({ "DropService", "ResourceService", "CampService", "BuildingService", "CombatService", "AnimalService", "SkillService", "SpiritService", "MountService", "LootService", "TraderService", "DirectorService", "PingService", "EventService", "WeatherService", "BiomeWeatherService", "BrewService", "SanctumService", "PortalService", "TeleporterService", "EscapeService", "StorageService", "KrathongService", "VillageService", "SkyLighthouseService", "BodyService", "FishingService" })

-- โหมดลองเล่น: ของเต็มกระเป๋า
if ReplicatedStorage:FindFirstChild("ASSandbox") then
	local function stock(p)
		task.wait(3)
		for id, item in pairs(Items.Data) do
			ctx.Services.InventoryService:Add(p, id, item.Category == "Tool" and 1 or 50, true)
		end
	end
	Players.PlayerAdded:Connect(stock)
	for _, p in ipairs(Players:GetPlayers()) do
		task.spawn(stock, p)
	end
end

Remotes.Get("Ping").OnServerEvent:Connect(function(player, msg)
	print("[AS] ping from", player.Name, msg)
end)

State:SetAttribute("Ready", true)
print("[AS] READY")
