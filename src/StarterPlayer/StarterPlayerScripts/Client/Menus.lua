--[[
	Menus — เมนูคราฟต์ (C), โหมดสร้าง (B), กระเป๋า (Tab), เลือกคลาส
	โต๊ะคราฟต์ + พ่อค้าเร่ ใช้หน้าต่างธีมไม้ (WoodKit) แบบเดียวกับหน้าภารกิจ/ร้านค้า
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared.Items)
local Recipes = require(Shared.Recipes)
local Classes = require(Shared.Classes)
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local StructureModels = require(Shared.StructureModels)
local WallSnap = require(Shared.WallSnap)
local Shop = require(Shared.Shop)
local Limits = require(Shared.Limits)
local BrewRecipes = require(Shared.BrewRecipes)
local UIKit = require(script.Parent.UIKit)
local WoodKit = require(script.Parent.WoodKit)
local ClassShop = require(script.Parent.ClassShop)
local LobbyUI = require(script.Parent.LobbyUI)
local StoreUI = require(script.Parent.StoreUI)
local ItemTooltip = require(script.Parent.ItemTooltip)
local PinTracker = require(script.Parent.PinTracker)
local ItemIcon = require(script.Parent.ItemIcon)
local Backpack = require(script.Parent.Backpack)
local ClientSettings = require(script.Parent.ClientSettings)

local Menus = {}
local player = Players.LocalPlayer
local C = UIKit.Colors
local inventory = {} -- กระสอบ + คลังแคมป์ (ใช้เช็กคราฟต์)
local sack = {} -- เฉพาะในกระสอบ
local campStock = {}
local sackUsed, sackCap = 0, 0
local profile = nil

-- Art = ไอคอนภาพวาดบนแท็บ (Shared/PanelArt) · โหลดไม่ได้ใช้อีโมจิใน Thai แทน
local CATS = {
	{ Id = "Tool", Thai = "⚔ Weapons/Tools", Label = "Weapons/Tools", Art = "TabTool" },
	{ Id = "Structure", Thai = "🏗 Buildings", Label = "Buildings", Art = "TabStructure" },
	{ Id = "Medical", Thai = "🩹 Medicine", Label = "Medicine", Art = "TabMedical" },
	{ Id = "Armor", Thai = "🛡 Armor", Label = "Armor" },
}

local function itemDesc(id)
	local t = Items.Tools[id]
	if t then
		local s = string.format("Damage %d · Range %d", t.Damage, t.Range)
		if t.Chop and t.Chop > 0 then
			s ..= " · Chop " .. t.Chop
		end
		if t.Mine and t.Mine > 0 then
			s ..= " · Mine " .. t.Mine
		end
		if t.Element then
			s ..= " · Element " .. (UIKit.ElementThai[t.Element] or t.Element)
		end
		if t.Light then
			s ..= " · Light scares off the Moonfang"
		end
		return s
	end
	local st = Items.Structures[id]
	if st then
		local extra = {
			LogWall = "Blocks animal packs", StoneWall = "Very tough wall", SpikeTrap = "Stabs animals that step on it", Lantern = "Light scares off the Moonfang",
			Ballista = "Shoots animals automatically", Bed = "Place to skip 1 day (+1 day)", Bed2 = "Place to skip 1 day (+1 day)", FarmPlot = "Grows berries", CookPot = "Makes stew", BrewStand = "Brews potions from Glow Shrooms",
			TerraTotem = "Repairs nearby walls", TideTotem = "Slows animals in range", GaleTotem = "Knocks animals back", EmberTotem = "Burns nearby animals",
			SunBeacon = "Massive light", Teleporter = "Warp between Waystones · Place anywhere",
			WoodDoor = "Wall with a door · Open/close it", StorageBox = "Stores 20 items", BigStorageBox = "Stores 40 items",
		}
		return string.format("HP %d · %s", st.Health, extra[id] or "")
	end
	local it = Items.Data[id]
	if it and it.Heal then
		return "Heal " .. it.Heal .. (it.Revive and " · Can revive downed teammates" or "")
	end
	return ""
end

---------------------------------------------------------------- เมนูคราฟต์
local craft = {}
Menus.Craft = craft -- (เทส: เลือกแท็บ/รีเฟรชเมนูคราฟต์)

local CRAFT_CAP = 20 -- ต้องตรงกับ CampService.CraftCap (server จำกัดซ้ำอีกที)
local GOOD_C, BAD_C = Color3.fromRGB(140, 235, 150), Color3.fromRGB(255, 128, 112)

-- ของที่ใช้คราฟต์ได้ = กระสอบ + คลังแคมป์ (คราฟต์ได้เฉพาะในแคมป์ ซึ่งใช้ทั้งสองที่)
local function have(id)
	local group = Items.AnyGroups[id]
	if group then
		local n = 0
		for _, g in ipairs(group) do
			n += inventory[g] or 0
		end
		return n
	end
	return inventory[id] or 0
end

-- ส่วนลดสิ่งก่อสร้างจากทักษะคลาส (server คิดแบบเดียวกัน)
local function craftMult(r)
	local item = Items.Data[r.Id]
	if item and item.Category == "Structure" then
		local perks = Classes.PerksFor(player:GetAttribute("Class") or "Survivor", player:GetAttribute("ClassLevel") or 1)
		return 1 - (perks.BuildDiscount or 0)
	end
	return 1
end

local function needOf(r, n)
	return math.max(1, math.ceil(n * craftMult(r)))
end

-- คราฟต์ได้สูงสุดกี่ชิ้นตอนนี้
local function maxCraft(r)
	local m = CRAFT_CAP
	for id, n in pairs(r.Cost) do
		m = math.min(m, math.floor(have(id) / needOf(r, n)))
	end
	local item = Items.Data[r.Id]
	if item and item.Category == "Tool" then
		m = math.min(m, (have(r.Id) > 0 and not Items.IsMulti(r.Id)) and 0 or 1)
	elseif m > 1 and Items.Bulk(r.Id) then
		m = math.max(1, math.min(m, math.floor(math.max(sackCap - sackUsed, 0) / (r.Amount or 1))))
	end
	return math.max(0, m)
end
Menus.MaxCraft = maxCraft

local function inCampNow()
	local char = player.Character
	local state = Menus.State
	local camp = state and state:GetAttribute("CampPos")
	if not (char and camp) then
		return false
	end
	local radius = state:GetAttribute("CampRadius") or 60
	local off = char:GetPivot().Position - camp
	return math.max(math.abs(off.X), math.abs(off.Z)) <= radius -- เขตแคมป์ = สี่เหลี่ยม
end

local function updatePin()
	PinTracker.Update(have, function(recipeId, n)
		local r = Recipes.ById[recipeId]
		return r and needOf(r, n) or n
	end)
end

local function matches(r, q)
	if q == "" then
		return true
	end
	local item = Items.Data[r.Id]
	local lq = string.lower(q)
	return string.find(item.Thai or "", q, 1, true) ~= nil
		or string.find(string.lower(item.Name or ""), lq, 1, true) ~= nil
		or string.find(string.lower(r.Id), lq, 1, true) ~= nil
end

function craft.Build(gui)
	-- หน้าต่างธีมไม้ (WoodKit): ป้ายชื่อ + หมาป่า/อินทรี + ธง + โคม
	local win = WoodKit.Window(gui, { Name = "CraftWindow", Size = Vector2.new(1000, 640), Title = "🔨 Crafting Bench Lv.1", TitleWidth = 380, OnClose = function()
		Menus.CloseCraft()
	end })
	local panel = win.Frame
	panel.Position = UDim2.fromScale(0.5, 0.52)
	UIKit.AutoScale(panel)
	local body = win.Body
	craft.Title = win.Title
	local tabs = UIKit.Frame(body, { Size = UDim2.new(0, 640, 0, 46), Position = UDim2.fromOffset(32, 42), BackgroundTransparency = 1 })
	local tl = Instance.new("UIListLayout")
	tl.FillDirection = Enum.FillDirection.Horizontal
	tl.Padding = UDim.new(0, 10)
	tl.SortOrder = Enum.SortOrder.LayoutOrder
	tl.Parent = tabs
	craft.Tab = "Tool"
	craft.TabButtons = {}
	for i, cat in ipairs(CATS) do
		local b = WoodKit.Tab(tabs, cat.Thai, i, 146, function()
			craft.Tab = cat.Id
			if craft.Search then
				craft.Search.Text = ""
			end
			craft.Refresh()
		end)
		-- ไอคอนภาพวาด (ดาบไขว้ / ป้ายสิ่งก่อสร้าง / ขวดยา) ชิดซ้าย + ชื่อเว้นที่ให้ไอคอน
		local icon = WoodKit.Art(b, cat.Art, 34, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), ZIndex = 2 })
		if icon then
			icon.Size = UDim2.fromOffset(36, 36)
			icon.ScaleType = Enum.ScaleType.Fit
			-- ชื่อแท็บเป็นป้ายแยกในกรอบหลังไอคอน (ข้อความบนปุ่ม + UIPadding ยังวางภาษาไทยเหลื่อมไปทับไอคอน)
			b.Text = ""
			local pad = b:FindFirstChildOfClass("UIPadding")
			if pad then
				pad:Destroy()
			end
			local label = UIKit.Text(b, { Name = "Label", Size = UDim2.new(1, -56, 1, 0), Position = UDim2.fromOffset(50, 0), Text = cat.Label,
				TextSize = 18, Font = b.Font, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = b.TextColor3, ZIndex = 2 })
			label.TextScaled = true
			local fit = label:FindFirstChildOfClass("UITextSizeConstraint") or Instance.new("UITextSizeConstraint")
			fit.MaxTextSize, fit.MinTextSize = 18, 10
			fit.Parent = label
			b:GetPropertyChangedSignal("TextColor3"):Connect(function()
				label.TextColor3 = b.TextColor3
			end)
		end
		craft.TabButtons[cat.Id] = b
	end
	-- ช่องค้นหา (ชื่อไทย/อังกฤษ) — พิมพ์แล้วค้นทุกหมวด
	local search = Instance.new("TextBox")
	search.Name = "Search"
	search.Size = UDim2.fromOffset(290, 44)
	search.Position = UDim2.new(1, -322, 0, 43)
	search.BackgroundColor3 = Color3.fromRGB(32, 22, 16)
	search.BorderSizePixel = 0
	search.ClearTextOnFocus = false
	search.Text = ""
	search.PlaceholderText = "🔍 Search"
	search.PlaceholderColor3 = Color3.fromRGB(170, 150, 126)
	search.TextColor3 = Color3.fromRGB(255, 244, 224)
	search.Font = UIKit.Fonts.Bold
	search.TextSize = 18
	search.TextXAlignment = Enum.TextXAlignment.Left
	search.Parent = body
	WoodKit.Corner(search, 8)
	WoodKit.Stroke(search, WoodKit.Colors.GoldDark, 2.5, 0)
	local sp = Instance.new("UIPadding")
	sp.PaddingLeft, sp.PaddingRight = UDim.new(0, 12), UDim.new(0, 12)
	sp.Parent = search
	search:GetPropertyChangedSignal("Text"):Connect(function()
		craft.Refresh()
	end)
	craft.Search = search
	craft.Status = UIKit.Text(body, { Size = UDim2.new(1, -64, 0, 24), Position = UDim2.fromOffset(32, 96), Text = "", TextSize = 16, Font = UIKit.Fonts.Bold })
	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.new(1, -56, 1, -150)
	scroll.Position = UDim2.fromOffset(28, 128)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 8
	scroll.ScrollBarImageColor3 = WoodKit.Colors.Gold
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.Parent = body
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingLeft, pad.PaddingRight, pad.PaddingBottom = UDim.new(0, 4), UDim.new(0, 4), UDim.new(0, 14), UDim.new(0, 8)
	pad.Parent = scroll
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0.5, -8, 0, 172)
	grid.CellPadding = UDim2.fromOffset(14, 14)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = scroll
	craft.Grid = grid
	craft.Panel = panel
	craft.Scroll = scroll
	-- จอเปลี่ยนขนาด/หมุนจอ -> จัดการ์ดใหม่ (จำนวนคอลัมน์ + ความสูงการ์ด)
	UIKit.OnResize(function()
		if panel.Visible then
			craft.Refresh()
		end
	end)
end

function craft.UpdateStatus()
	if not craft.Status then
		return
	end
	if inCampNow() then
		craft.Status.Text = "🔥 In camp: uses items in your sack first, then takes from camp storage"
		craft.Status.TextColor3 = GOOD_C
	else
		craft.Status.Text = "⚠ Outside camp: go back to camp to craft (counts include camp storage)"
		craft.Status.TextColor3 = Color3.fromRGB(255, 196, 110)
	end
end

-- ป้ายวัตถุดิบทีละชิ้น (ป้ายไม้เข้ม · เขียว = พอ, แดง = ขาด · มี/ต้องใช้) ชี้/กดค้างดูรายละเอียดได้
local function costChips(parent, cost, r, pos, size)
	local holder = UIKit.Frame(parent, { Size = size or UDim2.new(1, -24, 0, 64), Position = pos, BackgroundTransparency = 1 })
	local l = Instance.new("UIListLayout")
	l.FillDirection = Enum.FillDirection.Horizontal
	l.Wraps = true
	l.Padding = UDim.new(0, 6)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = holder
	local list = {}
	for id, n in pairs(cost) do
		table.insert(list, { id, r and needOf(r, n) or n })
	end
	table.sort(list, function(a, b)
		return a[1] < b[1]
	end)
	local all = true
	local phone = UIKit.IsPhone()
	local chipH, iconS, textS = phone and 38 or 30, phone and 32 or 26, phone and 20 or 15
	for i, cn in ipairs(list) do
		local h = have(cn[1])
		local ok = h >= cn[2]
		all = all and ok
		-- ป้าย = รูปวัตถุดิบ + ชื่อ มี/ต้องใช้
		local chip = WoodKit.Frame(holder, {
			Size = UDim2.fromOffset(0, chipH), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = i,
			BackgroundColor3 = ok and Color3.fromRGB(46, 62, 34) or Color3.fromRGB(78, 36, 28),
		})
		WoodKit.Corner(chip, 6)
		WoodKit.Stroke(chip, ok and Color3.fromRGB(110, 150, 70) or Color3.fromRGB(150, 70, 50), 1.5, 0.2)
		local cp = Instance.new("UIPadding")
		cp.PaddingLeft, cp.PaddingRight = UDim.new(0, 4), UDim.new(0, 6)
		cp.Parent = chip
		local cl = Instance.new("UIListLayout")
		cl.FillDirection = Enum.FillDirection.Horizontal
		cl.VerticalAlignment = Enum.VerticalAlignment.Center
		cl.SortOrder = Enum.SortOrder.LayoutOrder
		cl.Padding = UDim.new(0, 3)
		cl.Parent = chip
		ItemIcon.Make(chip, cn[1], { Size = UDim2.fromOffset(iconS, iconS), LayoutOrder = 1 })
		UIKit.Text(chip, {
			Size = UDim2.fromOffset(0, iconS), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 2, TextSize = textS, Font = UIKit.Fonts.Bold,
			BackgroundTransparency = 1, TextColor3 = ok and GOOD_C or BAD_C, Text = string.format("%s %d/%d", Items.DisplayName(cn[1]), h, cn[2]),
		})
		ItemTooltip.Attach(chip, cn[1])
	end
	return all, holder
end

-- การ์ดในกริดสูงเท่ากันหมด -> วัดว่าป้ายวัตถุดิบตัดขึ้นกี่แถวจริง แล้วขยายทุกการ์ดให้พอ
--   (เดิมสูงตายตัว: จอแคบ/มือถือ ป้ายตัดลง 2-3 แถว แล้วปุ่ม "คราฟต์/มีแล้ว/อัปเกรด" ทับจำนวนของ)
--   fits = { { holder, top = y ของป้าย, min = ความสูงการ์ดขั้นต่ำ } } · ปุ่มอยู่ใต้ป้าย 54 px
local fitToken = {} -- แยกต่อกริด (คราฟต์/พ่อค้ารีเฟรชพร้อมกันได้)
local function fitCards(grid, fits)
	fitToken[grid] = (fitToken[grid] or 0) + 1
	local token = fitToken[grid]
	task.defer(function()
		RunService.Heartbeat:Wait() -- รอเอนจินจัดวาง (ตัดแถว) ก่อนวัด
		if token ~= fitToken[grid] then
			return
		end
		local cellH = 0
		for _, f in ipairs(fits) do
			local h = f.holder
			local lay = h.Parent and h:FindFirstChildOfClass("UIListLayout")
			local ratio = h.Size.Y.Offset > 0 and h.AbsoluteSize.Y / h.Size.Y.Offset or 0
			local need = f.min
			if lay and ratio > 0 then
				local contentH = math.max(30, math.ceil(lay.AbsoluteContentSize.Y / ratio))
				h.Size = UDim2.new(h.Size.X.Scale, h.Size.X.Offset, 0, contentH)
				need = math.max(need, f.top + contentH + (f.below or 62))
			end
			cellH = math.max(cellH, need)
		end
		if cellH > 0 then
			grid.CellSize = UDim2.new(grid.CellSize.X.Scale, grid.CellSize.X.Offset, 0, cellH)
		end
	end)
end

-- กรอบรูปเข้ม (รูปของจริงจาก ItemIcon หรืออีโมจิ)
local function picBox(parent, id, glyph, size, pos)
	local pic = WoodKit.Board(parent, { Size = UDim2.fromOffset(size, size), Position = pos, ZIndex = 2 }, Color3.fromRGB(34, 24, 18), WoodKit.Colors.GoldDark)
	if id then
		ItemIcon.Make(pic, id, { Size = UDim2.new(1, -8, 1, -8), Position = UDim2.fromOffset(4, 4), ZIndex = 3 })
	else
		UIKit.Text(pic, { Size = UDim2.fromScale(1, 1), Text = glyph or "", TextSize = math.floor(size * 0.55), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 3 })
	end
	return pic
end

function craft.Refresh()
	if not craft.Panel then
		return
	end
	updatePin()
	if not craft.Panel.Visible then
		return
	end
	local state = Menus.State
	local bench = state:GetAttribute("BenchLevel") or 1
	craft.Title.Text = string.format("🔨 Crafting Bench Lv.%d", bench)
	craft.UpdateStatus()
	local query = craft.Search and craft.Search.Text or ""
	query = string.match(query, "^%s*(.-)%s*$") or ""
	local searching = query ~= ""
	for id, b in pairs(craft.TabButtons) do
		WoodKit.SetTab(b, id == craft.Tab and not searching)
	end
	for _, c in ipairs(craft.Scroll:GetChildren()) do
		if c:IsA("Frame") then
			c:Destroy()
		end
	end
	-- มือถือ (จอแคบ) = การ์ดเต็มแถว 1 คอลัมน์ -> ป้ายวัตถุดิบไม่ต้องตัดหลายแถว ตัวเลขอ่านง่าย
	local oneCol = UIKit.IsPhone() or (craft.Scroll.AbsoluteSize.X > 0 and craft.Scroll.AbsoluteSize.X / math.max(UIKit.GetScale(craft.Panel), 0.3) < 700)
	craft.Grid.CellSize = oneCol and UDim2.new(1, -4, 0, 172) or UDim2.new(0.5, -8, 0, 172)
	local fits = {}
	-- อัปเกรดกองไฟ / โต๊ะ (อยู่บนสุดทุกแท็บ แทนปุ่มกดที่กองไฟ) — ซ่อนตอนค้นหา
	local fireLv = state:GetAttribute("CampLevel") or 1
	local upgrades = {}
	if not searching then
		upgrades = {
			{ Id = "UpgradeFire", Glyph = "🔥", Art = "Campfire", Title = "🔥 Upgrade Campfire", Lv = fireLv, Next = Recipes.Campfire[fireLv + 1], Desc = "Bigger fire, wider safe zone, less fog" },
			{ Id = "UpgradeBench", Glyph = "🔨", Art = "Bench", Title = "⚒ Upgrade Crafting Bench", Lv = bench, Next = Recipes.BenchUpgrade[bench + 1] and { Cost = Recipes.BenchUpgrade[bench + 1] }, Desc = "Unlocks more craftable items" },
		}
		-- แท็บสิ่งก่อสร้าง: อัปเกรดหอธนู/เสาธาตุ (จ่ายครั้งเดียว = ทุกตัวที่วาง + ที่จะวาง · เดิมต้องกด E ค้างทีละตัว)
		if craft.Tab == "Structure" then
			local STAT = { { "Health", "❤ %d" }, { "Damage", "⚔ %d" }, { "Range", "🎯 %d" }, { "Heal", "✚ %d" }, { "Radius", "⭕ %d" } }
			for _, kind in ipairs(Items.StructUpgradeOrder) do
				local r = Recipes.ById[kind]
				local ups = Items.StructUpgrades[kind]
				if r and ups and r.Bench <= bench then
					local lv = state:GetAttribute("StructLv_" .. kind) or 1
					local nxt = ups[lv + 1]
					local stats = {}
					for _, s in ipairs(STAT) do
						if nxt and nxt[s[1]] then
							table.insert(stats, string.format(s[2], nxt[s[1]]))
						end
					end
					if nxt and nxt.Slow then
						table.insert(stats, string.format("🐢 %d%%", math.floor(nxt.Slow * 100 + 0.5)))
					end
					if nxt and nxt.GustEvery then
						table.insert(stats, "💨 " .. tostring(nxt.GustEvery) .. "s")
					end
					table.insert(upgrades, { Id = "StructUp_" .. kind, Item = kind, Title = "⬆ " .. Items.DisplayName(kind), Lv = lv, Next = nxt,
						Desc = "Upgrades all built + future ones" .. (#stats > 0 and (" · " .. table.concat(stats, "  ")) or "") })
				end
			end
		end
	end
	for i, up in ipairs(upgrades) do
		-- การ์ดม่วงเข้มขอบทอง (แบบป้ายอัปเกรดในภาพอ้างอิง)
		local card = WoodKit.Board(craft.Scroll, { LayoutOrder = -10 + i }, Color3.fromRGB(64, 46, 92), WoodKit.Colors.Gold)
		-- ภาพวาดกองไฟ/โต๊ะคราฟต์วางบนการ์ดตรงๆ (แบบภาพอ้างอิง) · โหลดภาพไม่ได้ = กรอบอีโมจิ
		local art = up.Art and WoodKit.Art(card, up.Art, 104, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(62, 86), ZIndex = 3 })
		if up.Item then -- หอธนู/เสาธาตุ: รูปโมเดลจริง
			picBox(card, up.Item, nil, 100, UDim2.fromOffset(12, 14))
			ItemTooltip.Attach(card, up.Item)
		elseif art then
			art.Size = UDim2.fromOffset(112, 140)
			art.ScaleType = Enum.ScaleType.Fit
		else
			picBox(card, nil, up.Glyph, 100, UDim2.fromOffset(12, 14))
		end
		UIKit.Text(card, { Size = UDim2.new(1, -132, 0, 28), Position = UDim2.fromOffset(122, 10), Text = string.format("%s  Lv.%d → %s", up.Title, up.Lv, up.Next and tostring(up.Lv + 1) or "MAX"), TextSize = 20, Font = UIKit.Fonts.Title })
		UIKit.Text(card, { Size = UDim2.new(1, -132, 0, 18), Position = UDim2.fromOffset(122, 40), Text = up.Desc, TextSize = 13, TextColor3 = Color3.fromRGB(226, 214, 236), Font = UIKit.Fonts.Body })
		local can = up.Next ~= nil
		if up.Next then
			local ok, holder = costChips(card, up.Next.Cost, nil, UDim2.fromOffset(122, 66), UDim2.new(1, -134, 0, 66))
			can = ok and can
			table.insert(fits, { holder = holder, top = 66, min = 172 })
		end
		WoodKit.Button(card, can and "Night" or "Off", { Size = UDim2.fromOffset(150, 44), Position = UDim2.new(1, -162, 1, -54), Text = up.Next and "⚒ Upgrade" or "Max", TextSize = 18, ZIndex = 4 }, function()
			if up.Next then
				Remotes.Get("Craft"):FireServer(up.Id)
			end
		end)
	end
	local pinned = PinTracker.Get()
	local shown = 0
	for order, r in ipairs(Recipes.List) do
		local item = Items.Data[r.Id]
		if item and ((searching and matches(r, query)) or (not searching and item.Category == craft.Tab)) then
			shown += 1
			local locked = r.Bench > bench
			local isTool = item.Category == "Tool" or item.Category == "Armor"
			local worn = Items.Data[player:GetAttribute("Armor") or ""]
			local owned = (item.Category == "Tool" and not Items.IsMulti(r.Id) and have(r.Id) > 0) or (item.Category == "Armor" and worn ~= nil and (worn.Tier or 0) >= (item.Tier or 0))
			local maxN = locked and 0 or maxCraft(r)
			-- จำนวนสูงสุด (Limits): ถือ + วางอยู่ / สูงสุด
			local lim = Limits.Structures[r.Id]
			local limN = lim and (player:GetAttribute(Limits.AttrName(r.Id)) or 0) or 0
			local full = lim ~= nil and limN >= lim.Max
			if lim then
				maxN = math.min(maxN, math.floor(math.max(0, lim.Max - limN) / (r.Amount or 1)))
			end
			local can = not locked and not owned and maxN > 0
			-- การ์ดกระดาษ: คราฟต์ได้ = กระดาษทองสว่าง · ล็อก = กระดาษหม่น
			local tint = can and Color3.fromRGB(255, 232, 160) or (locked and Color3.fromRGB(200, 186, 160) or nil)
			local card = WoodKit.Parchment(craft.Scroll, { LayoutOrder = order + (can and 0 or 100) }, tint)
			ItemTooltip.Attach(card, r.Id)
			-- รูปของที่จะคราฟต์ (โมเดลจริง)
			picBox(card, r.Id, nil, 100, UDim2.fromOffset(12, 14))
			WoodKit.Ink(card, { Size = UDim2.new(1, -192, 0, 26), Position = UDim2.fromOffset(122, 10), Text = item.Thai .. (lim and string.format("  (%d/%d%s)", limN, lim.Max, lim.Scope == "Server" and " whole server" or "") or "") .. (can and "  ✔" or ""), TextSize = 21, TextColor3 = locked and WoodKit.Colors.InkDim or (can and WoodKit.Colors.Good or WoodKit.Colors.Ink) })
			WoodKit.Ink(card, { Size = UDim2.new(1, -192, 0, 18), Position = UDim2.fromOffset(122, 36), Text = item.Name, TextSize = 14, Font = UIKit.Fonts.Bold, TextColor3 = WoodKit.Colors.InkDim })
			WoodKit.Ink(card, { Size = UDim2.new(1, -134, 0, UIKit.IsPhone() and 40 or 32), Position = UDim2.fromOffset(122, 55), Text = itemDesc(r.Id), TextSize = UIKit.IsPhone() and 18 or 15, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Font = UIKit.Fonts.Bold, TextColor3 = Color3.fromRGB(96, 66, 40), TextTruncate = Enum.TextTruncate.AtEnd }) -- 2 บรรทัด (คำอธิบายอาวุธยาวเคยย่อจนอ่านไม่ออก)
			-- 📌 ปักหมุดสูตร (แถบติดตามบนจอ)
			WoodKit.Button(card, pinned == r.Id and "Red" or "Parch", { Size = UDim2.fromOffset(46, 46), Position = UDim2.new(1, -58, 0, 10), Text = "📌", TextSize = 22, ZIndex = 4 }, function()
				PinTracker.Toggle(r.Id)
				craft.Refresh()
			end)
			-- วัตถุดิบ (ความสูงจริงวัดทีหลังใน fitCards)
			local chipTop = UIKit.IsPhone() and 98 or 90
			local _, holder = costChips(card, r.Cost, r, UDim2.fromOffset(122, chipTop), UDim2.new(1, -134, 0, 36))
			table.insert(fits, { holder = holder, top = chipTop, min = 142 })
			-- ปุ่มคราฟต์: x1 / x5 / สูงสุด
			local row = UIKit.Frame(card, { Size = UDim2.new(1, -134, 0, 44), Position = UDim2.new(0, 122, 1, -54), BackgroundTransparency = 1 })
			local rl = Instance.new("UIListLayout")
			rl.FillDirection = Enum.FillDirection.Horizontal
			rl.HorizontalAlignment = Enum.HorizontalAlignment.Right
			rl.Padding = UDim.new(0, 6)
			rl.SortOrder = Enum.SortOrder.LayoutOrder
			rl.Parent = row
			local function craftButton(i, text, width, enabled, count)
				return WoodKit.Button(row, enabled and "Green" or "Off", { Size = UDim2.fromOffset(width, 44), Text = text, TextSize = 17, LayoutOrder = i, ZIndex = 4 }, function()
					if enabled then
						Remotes.Get("Craft"):FireServer(r.Id, count)
					end
				end)
			end
			if locked then
				craftButton(1, "🔒 Needs bench Lv." .. r.Bench, 160, false, 1)
			elseif isTool then
				local done = item.Category == "Armor" and (player:GetAttribute("Armor") == r.Id and "🛡 Wearing" or "✔ Have a better one") or "✔ Owned"
				craftButton(1, owned and done or (item.Category == "Armor" and "🛡 Craft + Equip" or "⚒ Craft"), 150, can, 1)
			elseif full then
				craftButton(1, string.format("✔ Done %d/%d", limN, lim.Max), 160, false, 1)
			else
				craftButton(1, "⚒ Craft x1", 120, can, 1)
				craftButton(2, "x5", 56, maxN >= 5, 5)
				craftButton(3, maxN > 1 and ("Max x" .. maxN) or "Max", 110, maxN > 1, CRAFT_CAP)
			end
		end
	end
	fitCards(craft.Grid, fits)
	if searching and shown == 0 then
		local f = UIKit.Frame(craft.Scroll, { BackgroundTransparency = 1, LayoutOrder = 1 })
		UIKit.Text(f, { Size = UDim2.fromScale(1, 1), Text = "No recipes match your search", TextSize = 18, TextColor3 = Color3.fromRGB(226, 206, 176), TextXAlignment = Enum.TextXAlignment.Center })
	end
end

-- คราฟต์ได้เฉพาะตอนยืนที่โต๊ะคราฟต์ในแคมป์ (ปุ่ม C / ปุ่ม E ที่โต๊ะ) · เดินออกจากโต๊ะ = เมนูปิดเอง
local BENCH_RANGE = 16
function Menus.NearBench(range)
	local char = player.Character
	local camp = Workspace:FindFirstChild("World") and Workspace.World:FindFirstChild("Sites") and Workspace.World.Sites:FindFirstChild("Camp")
	local bench = camp and camp:FindFirstChild("Workbench")
	local top = bench and (bench.PrimaryPart or bench:FindFirstChildWhichIsA("BasePart", true))
	if not (char and top) or not player:GetAttribute("InRun") then
		return false
	end
	return (char:GetPivot().Position - top.Position).Magnitude <= (range or BENCH_RANGE)
end

function Menus.OpenCraft(fromBench)
	if player:GetAttribute("Riding") then -- ขี่สัตว์อยู่ = เปิดเมนูคราฟต์ไม่ได้ (ลงจากหลังก่อน)
		if Menus.Hud then
			Menus.Hud.Notify("Get off your mount to craft", "Info")
		end
		return
	end
	if not fromBench and not Menus.NearBench() then
		if Menus.Hud then
			Menus.Hud.Notify("Go to the crafting bench to craft", "Info")
		end
		return
	end
	craft.Panel.Visible = true
	craft.Refresh()
end

function Menus.CloseCraft()
	craft.Panel.Visible = false
	if craft.Search then
		craft.Search:ReleaseFocus()
	end
	ItemTooltip.Hide()
end

---------------------------------------------------------------- กระเป๋า
local bag = {}

function bag.Build(gui)
	local panel = UIKit.Frame(gui, { Size = UDim2.fromOffset(520, 440), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 0.08, Visible = false })
	UIKit.AutoScale(panel)
	UIKit.Corner(panel, 14)
	UIKit.Stroke(panel, C.Outline, 3, 0)
	UIKit.Gradient(panel, Color3.fromRGB(52, 58, 100), Color3.fromRGB(26, 28, 50), 90)
	UIKit.Text(panel, { Size = UDim2.new(1, -40, 0, 40), Position = UDim2.fromOffset(20, 8), Font = UIKit.Fonts.Title, TextSize = 28, TextColor3 = C.Gold, Text = "🎒 Sack" })
	bag.Title = panel:FindFirstChildWhichIsA("TextLabel")
	UIKit.CloseButton(panel, function()
		panel.Visible = false
		ItemTooltip.Hide()
	end)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.new(1, -40, 1, -70)
	scroll.Position = UDim2.fromOffset(20, 56)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 6
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.Parent = panel
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(150, 64)
	grid.CellPadding = UDim2.fromOffset(8, 8)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = scroll
	bag.Panel = panel
	bag.Scroll = scroll
end

local CAT_ORDER = { Food = 1, Medical = 2, Resource = 3, Essence = 4, Relic = 5, Structure = 6, Tool = 7 }
function bag.Refresh()
	if not (bag.Panel and bag.Panel.Visible) then
		return
	end
	for _, c in ipairs(bag.Scroll:GetChildren()) do
		if c:IsA("Frame") then
			c:Destroy()
		end
	end
	if bag.Title then
		bag.Title.Text = string.format("🎒 Sack  %d/%d", sackUsed, sackCap)
	end
	local ids = {}
	for id, n in pairs(sack) do
		-- ยาอยู่ช่องแยกในแถบเครื่องมือ ไม่โชว์ในกระสอบ
		if n > 0 and Items.Data[id] and Items.Data[id].Category ~= "Tool" and Items.Data[id].Category ~= "Medical" then
			table.insert(ids, id)
		end
	end
	table.sort(ids, function(a, b)
		local ca, cb = CAT_ORDER[Items.Data[a].Category] or 9, CAT_ORDER[Items.Data[b].Category] or 9
		if ca ~= cb then
			return ca < cb
		end
		return a < b
	end)
	for i, id in ipairs(ids) do
		local item = Items.Data[id]
		local card = UIKit.Frame(bag.Scroll, { BackgroundColor3 = Color3.fromRGB(50, 56, 94), BackgroundTransparency = 0.1, LayoutOrder = i })
		UIKit.Corner(card, 8)
		UIKit.Stroke(card, item.Color or C.GoldDim, 1, 0.5)
		ItemIcon.Make(card, id, { Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(5, 12) })
		ItemTooltip.Attach(card, id)
		UIKit.Text(card, { Size = UDim2.new(1, -54, 0, 20), Position = UDim2.fromOffset(50, 6), Text = item.Thai, TextSize = 14, TextTruncate = Enum.TextTruncate.AtEnd })
		UIKit.Text(card, { Size = UDim2.new(0, 34, 0, 18), Position = UDim2.fromOffset(50, 36), Text = "x" .. sack[id], TextSize = 14, TextColor3 = C.Gold })
		if Items.Bulk(id) then
			UIKit.Button(card, { Size = UDim2.fromOffset(36, 22), Position = UDim2.new(1, -42, 0, 4), Text = "Drop", TextSize = 11 }, function()
				Remotes.Get("DropItem"):FireServer(id, 1)
			end)
		end
		if item.Category == "Food" or item.Category == "Medical" then
			UIKit.Button(card, { Size = UDim2.fromOffset(64, 26), Position = UDim2.new(1, -70, 1, -32), Text = item.Category == "Food" and "Eat" or "Use", TextSize = 13 }, function()
				Remotes.Get("UseItem"):FireServer(id)
			end)
		elseif item.Category == "Structure" then
			UIKit.Button(card, { Size = UDim2.fromOffset(64, 26), Position = UDim2.new(1, -70, 1, -32), Text = "Place", TextSize = 13 }, function()
				bag.Panel.Visible = false
				Menus.StartBuild(id)
			end)
		end
	end

	-- คลังแคมป์ (ของที่เทไว้ ทุกคนใช้คราฟต์ร่วมกัน)
	local campIds = {}
	for id, n in pairs(campStock) do
		if n > 0 and Items.Data[id] then
			table.insert(campIds, id)
		end
	end
	table.sort(campIds)
	for i, id in ipairs(campIds) do
		local item = Items.Data[id]
		local card = UIKit.Frame(bag.Scroll, { BackgroundColor3 = Color3.fromRGB(36, 92, 76), BackgroundTransparency = 0.1, LayoutOrder = 1000 + i })
		UIKit.Corner(card, 8)
		UIKit.Stroke(card, Color3.fromRGB(120, 200, 140), 1, 0.6)
		ItemIcon.Make(card, id, { Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(5, 12) })
		ItemTooltip.Attach(card, id)
		UIKit.Text(card, { Size = UDim2.new(1, -54, 0, 20), Position = UDim2.fromOffset(50, 6), Text = item.Thai, TextSize = 14, TextTruncate = Enum.TextTruncate.AtEnd })
		UIKit.Text(card, { Size = UDim2.new(1, -54, 0, 18), Position = UDim2.fromOffset(50, 36), Text = "Camp storage x" .. campStock[id], TextSize = 12, TextColor3 = Color3.fromRGB(150, 230, 170), TextTruncate = Enum.TextTruncate.AtEnd })
	end
end

function Menus.ToggleBag(force)
	if force == nil then
		bag.Panel.Visible = not bag.Panel.Visible
	else
		bag.Panel.Visible = force
	end
	bag.Refresh()
end

---------------------------------------------------------------- กล่องเก็บของ (StorageService)
--   ซ้าย = ของในกล่อง (กด "Take" = หยิบ 1 · "All" = หยิบทั้งกอง) · ขวา = ของในกระสอบ (กด "Store" / "All" เก็บใส่กล่อง)
local storage = {}
local STORAGE_RANGE = 18

local function storageCard(list, id, n, order, color, label, onOne, onAll)
	local item = Items.Data[id]
	local card = UIKit.Frame(list, { BackgroundColor3 = color, BackgroundTransparency = 0.1, LayoutOrder = order })
	UIKit.Corner(card, 8)
	UIKit.Stroke(card, item.Color or C.GoldDim, 1, 0.5)
	ItemIcon.Make(card, id, { Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(5, 8) })
	ItemTooltip.Attach(card, id)
	UIKit.Text(card, { Size = UDim2.new(1, -54, 0, 20), Position = UDim2.fromOffset(50, 4), Text = Items.DisplayName(id), TextSize = 14, TextTruncate = Enum.TextTruncate.AtEnd })
	UIKit.Text(card, { Size = UDim2.new(0, 46, 0, 18), Position = UDim2.fromOffset(50, 32), Text = "x" .. n, TextSize = 14, TextColor3 = C.Gold })
	UIKit.Button(card, { Size = UDim2.fromOffset(56, 24), Position = UDim2.new(1, -114, 1, -30), Text = label, TextSize = 12 }, onOne)
	UIKit.Button(card, { Size = UDim2.fromOffset(46, 24), Position = UDim2.new(1, -52, 1, -30), Text = "All", TextSize = 12 }, onAll)
end

local function storageList(panel, x, title)
	UIKit.Text(panel, { Size = UDim2.new(0.5, -30, 0, 26), Position = UDim2.new(x, x == 0 and 20 or 10, 0, 50), Text = title, TextSize = 18, TextColor3 = C.Gold })
	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.new(0.5, -30, 1, -140)
	scroll.Position = UDim2.new(x, x == 0 and 20 or 10, 0, 80)
	scroll.BackgroundTransparency = 0.6
	scroll.BackgroundColor3 = Color3.fromRGB(20, 22, 40)
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 6
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.Parent = panel
	UIKit.Corner(scroll, 8)
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(1, -12, 0, 62)
	grid.CellPadding = UDim2.fromOffset(6, 6)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = scroll
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingLeft = UDim.new(0, 6), UDim.new(0, 6)
	pad.Parent = scroll
	return scroll
end

function storage.Build(gui)
	local panel = UIKit.Frame(gui, { Size = UDim2.fromOffset(640, 460), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 0.08, Visible = false })
	UIKit.AutoScale(panel)
	UIKit.Corner(panel, 14)
	UIKit.Stroke(panel, C.Outline, 3, 0)
	UIKit.Gradient(panel, Color3.fromRGB(92, 66, 44), Color3.fromRGB(44, 32, 24), 90)
	storage.Title = UIKit.Text(panel, { Size = UDim2.new(1, -80, 0, 40), Position = UDim2.fromOffset(20, 6), Font = UIKit.Fonts.Title, TextSize = 26, TextColor3 = C.Gold, Text = "📦 Storage Box" })
	UIKit.CloseButton(panel, function()
		Menus.CloseStorage()
	end)
	storage.BoxList = storageList(panel, 0, "📦 In the box")
	storage.SackList = storageList(panel, 0.5, "🎒 Your items")
	UIKit.Button(panel, { Size = UDim2.new(0.5, -30, 0, 40), Position = UDim2.new(0, 20, 1, -52), Text = "⬆ Take all", TextSize = 16 }, function()
		if storage.Box then
			Remotes.Get("Storage"):FireServer("TakeAll", storage.Box)
		end
	end)
	UIKit.Button(panel, { Size = UDim2.new(0.5, -30, 0, 40), Position = UDim2.new(0.5, 10, 1, -52), Text = "⬇ Store all", TextSize = 16 }, function()
		if storage.Box then
			Remotes.Get("Storage"):FireServer("PutAll", storage.Box)
		end
	end)
	storage.Panel = panel
end

local function boxContents(box)
	local raw = box and box:GetAttribute("Contents")
	if type(raw) ~= "string" or raw == "" then
		return {}
	end
	local HttpService = game:GetService("HttpService")
	local ok, t = pcall(HttpService.JSONDecode, HttpService, raw)
	return ok and type(t) == "table" and t or {}
end

local function sortedIds(t, filter)
	local ids = {}
	for id, n in pairs(t) do
		if n > 0 and Items.Data[id] and (not filter or filter(id)) then
			table.insert(ids, id)
		end
	end
	table.sort(ids, function(a, b)
		local ca, cb = CAT_ORDER[Items.Data[a].Category] or 9, CAT_ORDER[Items.Data[b].Category] or 9
		if ca ~= cb then
			return ca < cb
		end
		return a < b
	end)
	return ids
end

function storage.Refresh()
	if not (storage.Panel and storage.Panel.Visible and storage.Box) then
		return
	end
	local box = storage.Box
	local spec = Items.Structures[box:GetAttribute("Kind")]
	local cap = spec and spec.Storage or 0
	local t = boxContents(box)
	local usedN = 0
	for _, n in pairs(t) do
		usedN += n
	end
	storage.Title.Text = string.format("📦 %s  %d/%d", Items.DisplayName(box:GetAttribute("Kind")), usedN, cap)
	for _, list in ipairs({ storage.BoxList, storage.SackList }) do
		for _, c in ipairs(list:GetChildren()) do
			if c:IsA("Frame") then
				c:Destroy()
			end
		end
	end
	for i, id in ipairs(sortedIds(t)) do
		storageCard(storage.BoxList, id, t[id], i, Color3.fromRGB(96, 70, 46), "Take", function()
			Remotes.Get("Storage"):FireServer("Take", box, id, 1)
		end, function()
			Remotes.Get("Storage"):FireServer("Take", box, id, t[id])
		end)
	end
	-- ของในกระสอบ + เครื่องมือ/อาวุธ/ยา/สิ่งก่อสร้างในแถบ (ไม่รวมกระสอบ/เกราะ/สิ่งก่อสร้างจำกัดจำนวน = StorageService.CanStore)
	local sackIds = sortedIds(sack, function(id)
		return Items.Storable(id) and not Limits.Structures[id]
	end)
	for i, id in ipairs(sackIds) do
		storageCard(storage.SackList, id, sack[id], i, Color3.fromRGB(50, 56, 94), "Put in", function()
			Remotes.Get("Storage"):FireServer("Put", box, id, 1)
		end, function()
			Remotes.Get("Storage"):FireServer("Put", box, id, sack[id])
		end)
	end
	if sackCap <= 0 and #sackIds == 0 then
		local hint = UIKit.Frame(storage.SackList, { BackgroundTransparency = 1, LayoutOrder = 0 })
		UIKit.Text(hint, { Size = UDim2.fromScale(1, 1), Text = "You need a sack to carry items", TextSize = 14, TextColor3 = C.GoldDim, TextWrapped = true })
	end
end

function Menus.OpenStorage(box)
	if not (box and box.Parent and storage.Panel) then
		return
	end
	storage.Box = box
	storage.Panel.Visible = true
	if storage.Conn then
		storage.Conn:Disconnect()
	end
	storage.Conn = box:GetAttributeChangedSignal("Contents"):Connect(storage.Refresh)
	storage.Refresh()
	-- เดินออกห่าง / กล่องถูกรื้อ = ปิดหน้าต่างเอง
	task.spawn(function()
		while storage.Panel.Visible and storage.Box == box do
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if not box.Parent or box:GetAttribute("Broken") or not root or (root.Position - box:GetPivot().Position).Magnitude > STORAGE_RANGE then
				Menus.CloseStorage()
				break
			end
			task.wait(0.3)
		end
	end)
end

function Menus.StorageBox()
	return storage.Panel and storage.Panel.Visible and storage.Box or nil
end

function Menus.CloseStorage()
	if storage.Panel then
		storage.Panel.Visible = false
	end
	storage.Box = nil
	if storage.Conn then
		storage.Conn:Disconnect()
		storage.Conn = nil
	end
	ItemTooltip.Hide()
end

---------------------------------------------------------------- โหมดสร้าง
local build = { Active = false, Yaw = 0 }

local OK_COLOR = Color3.fromRGB(90, 255, 120)
local BAD_COLOR = Color3.fromRGB(255, 70, 70)
local NO_BUILD_R = 9 -- ห้ามวางใกล้กองไฟ (ตรงกับ BuildingService)

local function previewPart(parent, size, color, transparency)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Transparency = transparency
	p.Size = size
	p.Parent = parent
	return p
end

-- เส้นวงกลมแนบพื้น (ต่อจากท่อนสั้นๆ) — ขอบเขตแคมป์สีเขียว / เขตห้ามวางรอบกองไฟสีแดง
local function groundRing(parent, center, radius, color, segments)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	local len = 2 * math.pi * radius / segments * 1.08
	for i = 1, segments do
		local a = (i - 0.5) / segments * math.pi * 2
		local p = center + Vector3.new(math.cos(a) * radius, 0, math.sin(a) * radius)
		local hit = Workspace:Raycast(p + Vector3.new(0, 80, 0), Vector3.new(0, -200, 0), params)
		p = (hit and hit.Position or p) + Vector3.new(0, 0.35, 0)
		local seg = previewPart(parent, Vector3.new(0.6, 0.35, len), color, 0.25)
		seg.CFrame = CFrame.lookAt(p, p + Vector3.new(-math.sin(a), 0, math.cos(a)))
	end
end

-- ขอบเขตแคมป์ = สี่เหลี่ยมจัตุรัส (ครึ่งด้าน = half) เส้นต่อเนื่องแนบพื้นตามเนิน + เสาไฟตรงมุม 4 ต้น
--   (เดิมเป็นวงกลมท่อนสั้นๆ วางราบ -> บนเนินท่อนลอย/จม ดูไม่ออกว่าเป็นรูปอะไร)
local function groundSquare(parent, center, half, color)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	local function ground(x, z)
		local p = Vector3.new(x, center.Y, z)
		local hit = Workspace:Raycast(p + Vector3.new(0, 80, 0), Vector3.new(0, -200, 0), params)
		return (hit and hit.Position or p) + Vector3.new(0, 0.5, 0)
	end
	local corners = {
		{ center.X - half, center.Z - half }, { center.X + half, center.Z - half },
		{ center.X + half, center.Z + half }, { center.X - half, center.Z + half },
	}
	local steps = math.max(4, math.ceil(half * 2 / 4)) -- ท่อนละ ~4 studs
	for i = 1, 4 do
		local a, b = corners[i], corners[i % 4 + 1]
		local prev = ground(a[1], a[2])
		for s = 1, steps do
			local t = s / steps
			local nxt = ground(a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)
			local len = (nxt - prev).Magnitude
			if len > 0.05 then
				local seg = previewPart(parent, Vector3.new(1, 0.4, len + 0.5), color, 0.15)
				seg.CFrame = CFrame.lookAt((prev + nxt) / 2, nxt)
			end
			prev = nxt
		end
		local c = ground(a[1], a[2])
		local post = previewPart(parent, Vector3.new(1.6, 10, 1.6), color, 0.2)
		post.CFrame = CFrame.new(c + Vector3.new(0, 5, 0))
	end
end

-- ทำให้ทั้งอันเป็นสีเดียว (เขียว = วางได้ / แดง = วางไม่ได้)
local function tintGhost(color)
	if build.Tint == color then
		return
	end
	build.Tint = color
	for _, d in ipairs(build.GhostParts) do
		d.Color = color
	end
	for _, d in ipairs(build.Footprint:GetChildren()) do
		d.Color = color
	end
	build.Highlight.FillColor = color
	build.Highlight.OutlineColor = color
end

-- moving = สิ่งก่อสร้างที่ตั้งอยู่แล้ว (ค้อนช่างสั่งย้าย) · ไม่ต้องมีชุดในกระเป๋า
function Menus.StartBuild(kind, moving)
	Menus.StopBuild()
	if not moving and (inventory[kind] or 0) <= 0 then
		return
	end
	build.Move = moving
	if moving then
		-- ซ่อนของเดิมเฉพาะเครื่องนี้ระหว่างเลือกจุดใหม่ (เห็นแต่เงา)
		for _, d in ipairs(moving:GetDescendants()) do
			if d:IsA("BasePart") then
				d.LocalTransparencyModifier = 0.75
			end
		end
		local _, yaw = moving:GetPivot():ToOrientation()
		build.Yaw = yaw
	end
	build.Kind = kind
	build.Active = true
	build.Tint = nil
	local parts = {}
	local ghost = StructureModels.Build(kind)
	for _, d in ipairs(ghost:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Transparency = d.Transparency >= 0.95 and 1 or 0.45
			d.CanCollide = false
			d.CanQuery = false
			d.CastShadow = false
			d.Material = Enum.Material.SmoothPlastic
			if d:IsA("MeshPart") then
				d.TextureID = ""
			elseif d:IsA("UnionOperation") then
				d.UsePartColor = true -- ไม่งั้นยูเนียนจากโมเดล Store ไม่เปลี่ยนสีตาม
			end
			table.insert(parts, d)
		elseif d:IsA("SpecialMesh") then
			d.TextureId = ""
		elseif d:IsA("Light") or d:IsA("Fire") or d:IsA("Smoke") or d:IsA("Sparkles") or d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail")
			or d:IsA("SurfaceAppearance") or d:IsA("Decal") or d:IsA("LayerCollector") or d:IsA("Sound") or d:IsA("BaseScript") then
			d:Destroy()
		end
	end
	build.GhostParts = parts
	local hl = Instance.new("Highlight")
	hl.FillTransparency = 0.6
	hl.OutlineTransparency = 0.1
	hl.Parent = ghost
	ghost.Parent = Workspace.CurrentCamera
	build.Ghost = ghost
	build.Highlight = hl
	-- แผ่นรองพื้นตามขนาดจริงของสิ่งก่อสร้าง (พื้นจาง + ขอบเข้ม)
	local spec = Items.Structures[kind]
	local sz = spec and spec.Size or ghost:GetExtentsSize()
	local fx, fz = sz.X + 1, sz.Z + 1
	local fp = Instance.new("Model")
	fp.Name = "BuildFootprint"
	previewPart(fp, Vector3.new(fx, 0.12, fz), OK_COLOR, 0.6)
	for _, e in ipairs({ { 0, fz / 2, fx, 0.4 }, { 0, -fz / 2, fx, 0.4 }, { fx / 2, 0, 0.4, fz }, { -fx / 2, 0, 0.4, fz } }) do
		local bar = previewPart(fp, Vector3.new(e[3], 0.25, e[4]), OK_COLOR, 0.1)
		bar:SetAttribute("Offset", Vector3.new(e[1], 0.08, e[2]))
	end
	fp.Parent = Workspace.CurrentCamera
	build.Footprint = fp
	if moving then
		Menus.BuildHint.Text = Menus.TouchMode and string.format("🔨 Move %s — aim at the center of the screen and tap ✔", Items.DisplayName(kind))
			or string.format("🔨 Move %s  ·  Click = place here  ·  R = rotate  ·  Esc = cancel", Items.DisplayName(kind))
	else
		Menus.BuildHint.Text = Menus.TouchMode and string.format("🏗 Place %s (%d left) — aim at the center of the screen and tap ✔", Items.DisplayName(kind), inventory[kind] or 0)
			or string.format("🏗 Place %s (%d left)  ·  Click = place  ·  R = rotate  ·  B/Esc = cancel", Items.DisplayName(kind), inventory[kind] or 0)
	end
	Menus.BuildHint.Visible = true
	if Menus.RotateButton then
		Menus.RotateButton.Visible = not UIKit.IsTouch
	end
end

function Menus.IsMoving()
	return build.Active and build.Move ~= nil
end

-- เวลาที่เพิ่งออกจากโหมดวาง (คลิกที่ใช้วาง ไม่ให้ค้อนช่างเปิดเมนูซ้ำ)
function Menus.BuildStoppedAt()
	return build.StoppedAt or 0
end

function Menus.StopBuild()
	if build.Active then
		build.StoppedAt = os.clock()
	end
	build.Active = false
	if build.Move then
		for _, d in ipairs(build.Move:GetDescendants()) do
			if d:IsA("BasePart") then
				d.LocalTransparencyModifier = 0
			end
		end
		build.Move = nil
	end
	for _, k in ipairs({ "Ghost", "Footprint", "Zone" }) do
		if build[k] then
			build[k]:Destroy()
			build[k] = nil
		end
	end
	build.ZoneKey = nil
	build.SnapCF = nil
	if Menus.BuildHint then
		Menus.BuildHint.Visible = false
	end
end

-- มือถือ (Menus.TouchMode): เล็งด้วยกลางจอ (มีปุ่มวาง/หมุน/เปลี่ยน/ยกเลิก ใน MobileControls)
Menus.TouchMode = false
local function buildTarget()
	local cam = Workspace.CurrentCamera
	local mouse = Menus.TouchMode and (cam.ViewportSize / 2) or UserInputService:GetMouseLocation()
	local ray = cam:ViewportPointToRay(mouse.X, mouse.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	local res = Workspace:Raycast(ray.Origin, ray.Direction * 300, params)
	return res
end

function Menus.ToggleBuildPicker()
	if build.Active then
		Menus.StopBuild()
		return
	end
	-- เลือกชุดสิ่งก่อสร้างที่มี
	for _, r in ipairs(Recipes.List) do
		if Items.Data[r.Id].Category == "Structure" and (inventory[r.Id] or 0) > 0 then
			Menus.StartBuild(r.Id)
			return
		end
	end
	if inventory.LogWall and inventory.LogWall > 0 then
		Menus.StartBuild("LogWall")
		return
	end
	Menus.Hud.Notify("No buildings in your bag yet — craft one at the crafting bench first", "Error")
end

-- เลื่อนชนิดถัดไป
function Menus.CycleBuild()
	if build.Move then
		return -- กำลังย้ายของชิ้นเดิม เปลี่ยนชนิดไม่ได้
	end
	local kinds = {}
	for _, r in ipairs(Recipes.List) do
		if Items.Data[r.Id].Category == "Structure" and (inventory[r.Id] or 0) > 0 then
			table.insert(kinds, r.Id)
		end
	end
	if #kinds == 0 then
		return
	end
	local idx = table.find(kinds, build.Kind) or 0
	Menus.StartBuild(kinds[idx % #kinds + 1])
end

function Menus.IsBuilding()
	return build.Active
end

function Menus.BuildKind()
	return build.Active and build.Kind or nil
end

function Menus.RotateBuild()
	if build.Active then
		build.Yaw += math.rad(45)
	end
end

function Menus.PlaceBuild()
	if not build.Active then
		return
	end
	local res = buildTarget()
	if res and build.Valid then
		-- กำแพงที่ดูดต่อกับกำแพงเดิม: ใช้ตำแหน่งที่ดูดแล้ว (ตรงกับเงาที่เห็น)
		local cf = build.SnapCF or CFrame.new(res.Position) * CFrame.Angles(0, build.Yaw, 0)
		if build.Move then
			Remotes.Get("MoveStructure"):FireServer(build.Move, cf)
			Menus.StopBuild()
		else
			Remotes.Get("PlaceStructure"):FireServer(build.Kind, cf)
		end
	end
end

function Menus.ToggleCraft()
	if not player:GetAttribute("InRun") and not craft.Panel.Visible then
		return -- ล็อบบี้: ไม่มีคราฟต์
	end
	if craft.Panel.Visible then
		Menus.CloseCraft()
	else
		Menus.OpenCraft()
	end
end

---------------------------------------------------------------- ร้านค้า (ล็อบบี้)
-- ร้านคลาส = ClassShop · ร้านค้า (เติม Ruby) = StoreUI
function Menus.OpenShop(tab)
	if tab == nil or tab == "Classes" then
		StoreUI.Close()
		ClassShop.Open()
		return
	end
	ClassShop.Close()
	StoreUI.Open(tab == "Shop" and "Diamonds" or tab)
end

function Menus.SaveRunOffer(d)
	StoreUI.ShowSaveRunOffer(d)
end

function Menus.OpenClasses()
	Menus.OpenShop("Classes")
end

---------------------------------------------------------------- พ่อค้าเร่ (ในแมพ)
local trader = {}

function trader.Build(gui)
	-- หน้าต่างธีมไม้เดียวกับโต๊ะคราฟต์
	local panel
	local win = WoodKit.Window(gui, { Name = "TraderWindow", Size = Vector2.new(960, 600), Title = "🐾 Wandering Trader", TitleWidth = 320, OnClose = function()
		panel.Visible = false
	end })
	panel = win.Frame
	panel.Position = UDim2.fromScale(0.5, 0.52)
	UIKit.AutoScale(panel)
	local quote = WoodKit.Parchment(win.Body, { Size = UDim2.new(1, -64, 0, 44), Position = UDim2.fromOffset(32, 44) })
	WoodKit.Ink(quote, { Size = UDim2.new(1, -20, 1, 0), Position = UDim2.fromOffset(10, 0), TextSize = 17, Font = UIKit.Fonts.Bold, TextColor3 = WoodKit.Colors.InkDim, TextXAlignment = Enum.TextXAlignment.Center, Text = "\"Good pelts get you what you need, friend... be quick, I'm leaving before sundown\"" })
	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.new(1, -56, 1, -128)
	scroll.Position = UDim2.fromOffset(28, 104)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 8
	scroll.ScrollBarImageColor3 = WoodKit.Colors.Gold
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.Parent = win.Body
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingLeft, pad.PaddingRight, pad.PaddingBottom = UDim.new(0, 4), UDim.new(0, 4), UDim.new(0, 14), UDim.new(0, 8)
	pad.Parent = scroll
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0.5, -8, 0, 132)
	grid.CellPadding = UDim2.fromOffset(14, 14)
	grid.Parent = scroll
	trader.Grid = grid
	trader.Panel = panel
	trader.Scroll = scroll
	UIKit.OnResize(function()
		if panel.Visible then
			trader.Refresh()
		end
	end)
end

local function listText(t, have)
	local parts = {}
	for id, n in pairs(t) do
		if have then
			local ok = (inventory[id] or 0) >= n
			table.insert(parts, string.format('<font color="#%s">%s %d/%d</font>', ok and "8CEB96" or "FF8070", Items.DisplayName(id), inventory[id] or 0, n))
		else
			table.insert(parts, Items.DisplayName(id) .. " x" .. n)
		end
	end
	table.sort(parts)
	return table.concat(parts, "  ")
end

function trader.Refresh()
	if not (trader.Panel and trader.Panel.Visible) then
		return
	end
	for _, c in ipairs(trader.Scroll:GetChildren()) do
		if c:IsA("Frame") then
			c:Destroy()
		end
	end
	-- มือถือ = 1 คอลัมน์ · การ์ดสูงพอให้ป้ายของที่ต้องจ่ายครบทุกแถว (ปุ่มแลกอยู่ขวา ไม่ทับ)
	trader.Grid.CellSize = UIKit.IsPhone() and UDim2.new(1, -4, 0, 132) or UDim2.new(0.5, -8, 0, 132)
	local fits = {}
	for i, o in ipairs(Shop.Trader) do
		local okAll = true
		for id, n in pairs(o.Cost) do
			okAll = okAll and (inventory[id] or 0) >= n
		end
		local left = Limits.TradesPerVisit - (player:GetAttribute("Trade_" .. o.Id) or 0)
		okAll = okAll and left > 0
		-- การ์ดกระดาษ (แลกได้ = กระดาษทองสว่าง)
		local f = WoodKit.Parchment(trader.Scroll, { LayoutOrder = i }, okAll and Color3.fromRGB(255, 232, 160) or nil)
		-- รูปของที่ได้ (ชิ้นแรก) + ชื่อ
		local giveId = next(o.Give)
		picBox(f, giveId, "🎁", 100, UDim2.fromOffset(12, 16))
		ItemTooltip.Attach(f, giveId) -- ชี้/กดค้าง = การ์ดรายละเอียด + หาได้จากไหน
		WoodKit.Ink(f, { Size = UDim2.new(1, -134, 0, 26), Position = UDim2.fromOffset(122, 12), Text = "Get: " .. listText(o.Give), TextSize = 19, TextTruncate = Enum.TextTruncate.AtEnd })
		WoodKit.Ink(f, { Size = UDim2.new(1, -134, 0, 16), Position = UDim2.fromOffset(122, 40), Text = "Pay:", TextSize = 14, Font = UIKit.Fonts.Bold, TextColor3 = WoodKit.Colors.InkDim })
		-- ป้ายของที่ต้องจ่าย (รูป + มี/ต้องใช้ จากกระสอบ)
		local _, holder = costChips(f, o.Cost, nil, UDim2.fromOffset(122, 58), UDim2.new(1, -262, 0, 66))
		table.insert(fits, { holder = holder, top = 58, min = 132, below = 12 })
		WoodKit.Ink(f, { Size = UDim2.fromOffset(116, 18), Position = UDim2.new(1, -128, 1, -82), Text = left > 0 and string.format("%d/%d trades left", left, Limits.TradesPerVisit) or "Sold out", TextSize = 14, Font = UIKit.Fonts.Bold, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = left > 0 and WoodKit.Colors.InkDim or Color3.fromRGB(170, 50, 40) })
		WoodKit.Button(f, okAll and "Red" or "Off", { Size = UDim2.fromOffset(116, 48), Position = UDim2.new(1, -128, 1, -60), Text = "🤝 Trade", TextSize = 20, ZIndex = 4 }, function()
			Remotes.Get("Trade"):FireServer(o.Id)
		end)
	end
	fitCards(trader.Grid, fits)
end

function Menus.OpenTrader()
	trader.Panel.Visible = true
	trader.Refresh()
end

---------------------------------------------------------------- หม้อปรุงยา (BrewStand): เลือกยา + ดูวัตถุดิบ แล้วกดปรุง
local brew = {}

function brew.Build(gui)
	local panel
	local win = WoodKit.Window(gui, { Name = "BrewWindow", Size = Vector2.new(960, 560), Title = "⚗️ Brewing Cauldron", TitleWidth = 340, OnClose = function()
		panel.Visible = false
	end })
	panel = win.Frame
	panel.Position = UDim2.fromScale(0.5, 0.52)
	UIKit.AutoScale(panel)
	local tip = WoodKit.Parchment(win.Body, { Size = UDim2.new(1, -64, 0, 44), Position = UDim2.fromOffset(32, 44) })
	WoodKit.Ink(tip, { Size = UDim2.new(1, -20, 1, 0), Position = UDim2.fromOffset(10, 0), TextSize = 17, Font = UIKit.Fonts.Bold, TextColor3 = WoodKit.Colors.InkDim, TextXAlignment = Enum.TextXAlignment.Center,
		Text = "Glow Shrooms grow in the Earth biome during spore rain. Drink a potion from your sack to get its effect" })
	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.new(1, -56, 1, -128)
	scroll.Position = UDim2.fromOffset(28, 104)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 8
	scroll.ScrollBarImageColor3 = WoodKit.Colors.Gold
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.Parent = win.Body
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingLeft, pad.PaddingRight, pad.PaddingBottom = UDim.new(0, 4), UDim.new(0, 4), UDim.new(0, 14), UDim.new(0, 8)
	pad.Parent = scroll
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0.5, -8, 0, 150)
	grid.CellPadding = UDim2.fromOffset(14, 14)
	grid.Parent = scroll
	brew.Grid, brew.Panel, brew.Scroll = grid, panel, scroll
	UIKit.OnResize(function()
		if panel.Visible then
			brew.Refresh()
		end
	end)
	-- เดินออกห่างหม้อ = ปิดเอง
	task.spawn(function()
		while true do
			task.wait(0.4)
			local char = player.Character
			if panel.Visible and brew.At and (not char or (char:GetPivot().Position - brew.At).Magnitude > 22 or not player:GetAttribute("InRun")) then
				panel.Visible = false
			end
		end
	end)
end

function brew.Refresh()
	if not (brew.Panel and brew.Panel.Visible) then
		return
	end
	for _, c in ipairs(brew.Scroll:GetChildren()) do
		if c:IsA("Frame") then
			c:Destroy()
		end
	end
	brew.Grid.CellSize = UIKit.IsPhone() and UDim2.new(1, -4, 0, 150) or UDim2.new(0.5, -8, 0, 150)
	local fits = {}
	for i, r in ipairs(BrewRecipes) do
		local ok = true
		for id, n in pairs(r.Cost) do
			ok = ok and have(id) >= n
		end
		local f = WoodKit.Parchment(brew.Scroll, { LayoutOrder = i }, ok and Color3.fromRGB(255, 232, 160) or nil)
		picBox(f, r.Id, "⚗️", 100, UDim2.fromOffset(12, 16)) -- รูปขวดยา (โมเดลจริง Assets.Items)
		ItemTooltip.Attach(f, r.Id)
		WoodKit.Ink(f, { Size = UDim2.new(1, -134, 0, 26), Position = UDim2.fromOffset(122, 10), Text = Items.DisplayName(r.Id), TextSize = 21, TextTruncate = Enum.TextTruncate.AtEnd })
		WoodKit.Ink(f, { Size = UDim2.new(1, -134, 0, 18), Position = UDim2.fromOffset(122, 36), Text = r.Effect, TextSize = 15, Font = UIKit.Fonts.Bold, TextColor3 = Color3.fromRGB(60, 110, 60), TextTruncate = Enum.TextTruncate.AtEnd })
		WoodKit.Ink(f, { Size = UDim2.new(1, -134, 0, 16), Position = UDim2.fromOffset(122, 58), Text = "Ingredients:", TextSize = 14, Font = UIKit.Fonts.Bold, TextColor3 = WoodKit.Colors.InkDim })
		local _, holder = costChips(f, r.Cost, nil, UDim2.fromOffset(122, 76), UDim2.new(1, -262, 0, 66))
		table.insert(fits, { holder = holder, top = 76, min = 150, below = 12 })
		WoodKit.Button(f, ok and "Red" or "Off", { Size = UDim2.fromOffset(116, 48), Position = UDim2.new(1, -128, 1, -60), Text = "⚗️ Brew", TextSize = 20, ZIndex = 4 }, function()
			Remotes.Get("Brew"):FireServer("Brew", r.Id)
		end)
	end
	fitCards(brew.Grid, fits)
end

function Menus.OpenBrew(at)
	brew.At = typeof(at) == "Vector3" and at or nil
	brew.Panel.Visible = true
	brew.Refresh()
end

---------------------------------------------------------------- Init
function Menus.SetInventory(inv, bagOnly, camp, used, cap)
	inventory = inv
	sack = bagOnly or inv
	campStock = camp or {}
	sackUsed, sackCap = used or 0, cap or 0
	-- craft.Refresh อัปเดตแถบติดตามสูตรที่ปักหมุดด้วย (แม้เมนูปิดอยู่)
	craft.Refresh()
	bag.Refresh()
	storage.Refresh()
	trader.Refresh()
	brew.Refresh()
	if build.Active and (inventory[build.Kind] or 0) <= 0 then
		Menus.StopBuild()
	elseif build.Active then
		Menus.BuildHint.Text = Menus.TouchMode and string.format("🏗 Place %s (%d left) — aim at the center of the screen and tap ✔", Items.DisplayName(build.Kind), inventory[build.Kind] or 0)
			or string.format("🏗 Place %s (%d left)  ·  Click = place  ·  R = rotate  ·  Q = change type  ·  B = cancel", Items.DisplayName(build.Kind), inventory[build.Kind] or 0)
	end
end

function Menus.SetProfile(p)
	profile = p
	StoreUI.SetProfile(p)
	ClassShop.SetProfile(p)
	LobbyUI.SetProfile(p)
end

local function updateLobbyUI()
	LobbyUI.SetVisible(not player:GetAttribute("InRun") and not ClassShop.IsOpen())
end

function Menus.Init(state, hud)
	Menus.State = state
	Menus.Hud = hud
	local gui = UIKit.Screen("Menus", 20)
	task.spawn(Backpack.Build) -- แถบเครื่องมือ + กระเป๋า (แบบ Roblox ปุ่มกระเป๋าโชว์ตลอด จัดลำดับได้)
	craft.Build(gui)
	player:GetAttributeChangedSignal("Armor"):Connect(craft.Refresh) -- สวมเกราะแล้ว ปุ่มเปลี่ยนเป็น "สวมอยู่"
	bag.Build(gui)
	trader.Build(gui)
	brew.Build(gui)
	Remotes.Get("Brew").OnClientEvent:Connect(function(action, at)
		if action == "Open" then
			Menus.OpenBrew(at)
		end
	end)
	storage.Build(gui)
	UIKit.RegisterWindow(storage.Panel, Menus.CloseStorage, { Backdrop = false })
	Remotes.Get("Storage").OnClientEvent:Connect(function(action, box)
		if action == "Open" then
			Menus.OpenStorage(box)
		end
	end)
	-- Esc = ปิด (หน้าต่างระหว่างเล่น: ไม่ใส่พื้นหลังรับแตะ เพื่อให้ยังเดิน/โจมตี/ใช้จอยมือถือได้ตอนเปิดอยู่)
	UIKit.RegisterWindow(craft.Panel, Menus.CloseCraft, { Backdrop = false })
	UIKit.RegisterWindow(bag.Panel, function()
		Menus.ToggleBag(false)
	end, { Backdrop = false })
	UIKit.RegisterWindow(trader.Panel, nil, { Backdrop = false })
	UIKit.RegisterWindow(brew.Panel, nil, { Backdrop = false })
	StoreUI.Init(UIKit.Screen("Store", 32))
	-- ร้านคลาส (เต็มจอ) + ปุ่มล็อบบี้ด้านซ้าย
	local shopGui = UIKit.Screen("ClassShop", 30)
	ClassShop.Init(shopGui)
	local lobbyGui = UIKit.Screen("LobbyUI", 15)
	LobbyUI.Init(lobbyGui, {
		Classes = function()
			Menus.OpenShop("Classes")
		end,
		Shop = function()
			Menus.OpenShop("Diamonds")
		end,
		Settings = function()
			if Menus.OnSettings then
				Menus.OnSettings()
			end
		end,
	})
	LobbyUI.Closers.Classes = ClassShop.Close
	LobbyUI.Closers.Shop = StoreUI.Close
	ClassShop.OnVisibility = function(open)
		if hud and hud.Gui then
			hud.Gui.Enabled = not open
		end
		updateLobbyUI()
	end
	player:GetAttributeChangedSignal("InRun"):Connect(function()
		updateLobbyUI()
		if player:GetAttribute("InRun") then
			StoreUI.Close()
		end
	end)
	updateLobbyUI()
	Menus.BuildHint = UIKit.Text(gui, {
		Size = UDim2.new(0, 700, 0, 30), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -120), TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = 16, TextColor3 = C.Gold, Visible = false, BackgroundTransparency = 0.4, BackgroundColor3 = C.Panel,
	})
	-- ปุ่มหมุนสิ่งก่อสร้าง (คอม: นอกจากปุ่ม R) — มือถือมีปุ่มหมุนในแถบโหมดสร้างอยู่แล้ว
	local rot = UIKit.Button(Menus.BuildHint, { Size = UDim2.fromOffset(120, 36), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -6), Text = "⟳ Rotate (R)", TextSize = 16, BackgroundColor3 = Color3.fromRGB(72, 120, 200) }, function()
		Menus.RotateBuild()
	end)
	rot.Visible = not UIKit.IsTouch
	Menus.RotateButton = rot -- ค้อนช่างใช้แถบคำแนะนำนี้ด้วย (ตอนนั้นซ่อนปุ่มหมุน)
	UIKit.AutoScale(Menus.BuildHint, { maxW = 0.8 })
	UIKit.Corner(Menus.BuildHint, 8)
	state:GetAttributeChangedSignal("CampLevel"):Connect(function()
		if craft.Panel and craft.Panel.Visible then
			craft.Refresh()
		end
	end)
	state:GetAttributeChangedSignal("BenchLevel"):Connect(function()
		if craft.Panel.Visible then
			craft.Refresh()
		end
	end)
	state.AttributeChanged:Connect(function(a)
		if a:sub(1, 9) == "StructLv_" and craft.Panel and craft.Panel.Visible then
			craft.Refresh() -- อัปเกรดหอธนู/เสาธาตุแล้ว (เลเวล/ราคาถัดไป)
		end
	end)
	-- สถานะ "อยู่ในแคมป์ไหม" บนเมนูคราฟต์ + แถบปักหมุดตามคลาส (ส่วนลดสิ่งก่อสร้าง)
	task.spawn(function()
		while true do
			task.wait(0.5)
			if craft.Panel.Visible then
				craft.UpdateStatus()
			end
		end
	end)
	player:GetAttributeChangedSignal("ClassLevel"):Connect(craft.Refresh)
	player:GetAttributeChangedSignal("Class"):Connect(craft.Refresh)
	ClientSettings.OnChanged(function(key)
		if key == "PinRecipe" and craft.Panel.Visible then
			craft.Refresh()
		end
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		local k = input.KeyCode
		-- ล็อบบี้ (นอกรอบ): ปุ่มในเกม (C คราฟต์ / B สิ่งก่อสร้าง / R Q หมุน-สลับ) ไม่ทำอะไรเลย ไม่ขึ้นข้อความ
		local inRun = player:GetAttribute("InRun")
		if not inRun and (k == Enum.KeyCode.C or k == Enum.KeyCode.B or k == Enum.KeyCode.R or k == Enum.KeyCode.Q) then
			return
		end
		if k == Enum.KeyCode.C then
			if craft.Panel.Visible then
				Menus.CloseCraft()
			else
				Menus.OpenCraft()
			end
		elseif false then
		elseif k == Enum.KeyCode.B then
			Menus.ToggleBuildPicker()
		elseif k == Enum.KeyCode.R and build.Active then
			build.Yaw += math.rad(45)
		elseif k == Enum.KeyCode.Q and build.Active then
			Menus.CycleBuild()
		elseif k == Enum.KeyCode.Escape then
			Menus.StopBuild()
			Menus.CloseCraft()
			bag.Panel.Visible = false
			ItemTooltip.Hide()
			ClassShop.Close()
			StoreUI.Close()
		-- (เดิม K = เปิดร้านคลาสในล็อบบี้ -> เอาออก: ล็อบบี้ไม่มีปุ่มลัด เดินไปเต็นท์ Classes เอง)
		elseif k == Enum.KeyCode.Tab and player:GetAttribute("InRun") then
			Menus.ToggleBag()
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 and build.Active and not Menus.TouchMode then
			Menus.PlaceBuild()
		end
	end)

	-- Tool สิ่งก่อสร้างในแถบเครื่องมือ Roblox: ถือ = เข้าโหมดวาง, คลิก/แตะ = วาง, เก็บ = ออก
	local function hookChar(char)
		char.ChildAdded:Connect(function(t)
			local kind = t:IsA("Tool") and t:GetAttribute("StructureKind")
			if kind then
				Menus.StartBuild(kind)
				if not t:GetAttribute("BuildHooked") then
					t:SetAttribute("BuildHooked", true)
					t.Activated:Connect(function()
						Menus.PlaceBuild()
					end)
				end
			end
		end)
		char.ChildRemoved:Connect(function(t)
			local kind = t:IsA("Tool") and t:GetAttribute("StructureKind")
			if kind and build.Active and build.Kind == kind then
				-- เปลี่ยนชื่อ (จำนวนลด) ไม่นับ: ยังถืออยู่ = ยังไม่ออก
				task.defer(function()
					if t.Parent ~= char then
						Menus.StopBuild()
					end
				end)
			end
		end)
	end
	if player.Character then
		hookChar(player.Character)
	end
	player.CharacterAdded:Connect(hookChar)
	-- เมนูคราฟต์เปิดค้างแล้วเดินออกห่างโต๊ะ -> ปิดเอง
	task.spawn(function()
		while true do
			task.wait(0.3)
			if craft.Panel and craft.Panel.Visible and (player:GetAttribute("Riding") or not Menus.NearBench(BENCH_RANGE + 6)) then
				Menus.CloseCraft()
			end
		end
	end)
	RunService.RenderStepped:Connect(function()
		if not build.Active or not build.Ghost then
			return
		end
		local res = buildTarget()
		local char = player.Character
		if res and char then
			local d = (res.Position - char:GetPivot().Position).Magnitude
			local camp = state:GetAttribute("CampPos") or Vector3.zero
			local fromCamp = (res.Position - camp) * Vector3.new(1, 0, 1)
			local campR = state:GetAttribute("CampRadius") or 60
			-- เส้นขอบเขตแคมป์ (สร้างใหม่เมื่อกองไฟย้าย/อัปเกรด)
			local key = string.format("%d,%d,%d", math.floor(camp.X), math.floor(camp.Z), math.floor(campR))
			if build.ZoneKey ~= key then
				if build.Zone then
					build.Zone:Destroy()
				end
				local zone = Instance.new("Model")
				zone.Name = "BuildZone"
				groundSquare(zone, camp, campR, OK_COLOR)
				groundRing(zone, camp, NO_BUILD_R, BAD_COLOR, 24)
				zone.Parent = Workspace.CurrentCamera
				build.Zone = zone
				build.ZoneKey = key
			end
			local cf = CFrame.new(res.Position) * CFrame.Angles(0, build.Yaw, 0)
			-- กำแพงไม้/หิน: เล็งใกล้ปลายกำแพงเดิม = ดูดไปต่อกันเอง (ต่อตรง/หักมุม 90° ตามจุดที่เล็ง)
			build.SnapCF = nil
			if WallSnap.IsWall(build.Kind) then
				local snap = WallSnap.Find(build.Kind, res.Position, Workspace:FindFirstChild("Structures"), build.Move)
				if snap then
					local gp = RaycastParams.new()
					gp.FilterType = Enum.RaycastFilterType.Include
					gp.FilterDescendantsInstances = { Workspace.Terrain }
					local g = Workspace:Raycast(Vector3.new(snap.X, res.Position.Y + 20, snap.Z), Vector3.new(0, -60, 0), gp)
					cf = CFrame.new(snap.X, g and g.Position.Y or res.Position.Y, snap.Z) * snap.Rotation
					build.SnapCF = cf
					local _, ry = cf:ToOrientation()
					build.Yaw = ry -- ปล่อยจากจุดดูดแล้วยังหันตามกำแพงที่ต่อ
				end
			end
			local ok = d <= Config.BuildRange and res.Material ~= Enum.Material.Water and res.Material ~= Enum.Material.CrackedLava and (res.Position - camp).Magnitude > NO_BUILD_R
				and (math.max(math.abs(fromCamp.X), math.abs(fromCamp.Z)) <= campR or (Items.Structures[build.Kind] and Items.Structures[build.Kind].Anywhere)) -- นอกเขตแคมป์ = วางไม่ได้ (แดง) · หินวาร์ปวางได้ทุกที่
				-- เตียงข้ามวันไม่ได้ช่วงคืนสุดท้าย (ตรงกับ DirectorService:CanSkipDay)
				and ((build.Kind ~= "Bed" and build.Kind ~= "Bed2") or build.Move or (state:GetAttribute("Night") or 0) + 1 < Config.TotalNights)
			-- ทับกับสิ่งก่อสร้างอื่น (เช็กเหมือนฝั่ง server) · ของที่กำลังย้ายไม่นับทับตัวเอง
			local spec = Items.Structures[build.Kind]
			local folder = Workspace:FindFirstChild("Structures")
			if ok and spec and folder then
				local params = OverlapParams.new()
				params.FilterType = Enum.RaycastFilterType.Include
				params.FilterDescendantsInstances = { folder }
				local boxCf, boxSize = cf * CFrame.new(0, spec.Size.Y / 2 + 0.5, 0), spec.Size * 0.85
				if WallSnap.IsWall(build.Kind) then
					boxCf, boxSize = WallSnap.OverlapBox(build.Kind, cf, spec.Size.Y * 0.85)
				end
				for _, p in ipairs(Workspace:GetPartBoundsInBox(boxCf, boxSize, params)) do
					if not (build.Move and p:IsDescendantOf(build.Move)) then
						ok = false
						break
					end
				end
			end
			build.Valid = ok
			build.Ghost:PivotTo(cf)
			-- แผ่นรองพื้นเอียงตามพื้น
			local up = res.Normal
			local look = cf.LookVector - up * cf.LookVector:Dot(up)
			look = look.Magnitude > 0.01 and look.Unit or cf.LookVector
			local fpPos = build.SnapCF and build.SnapCF.Position or res.Position
			local base = CFrame.lookAt(fpPos, fpPos + look, up)
			for _, part in ipairs(build.Footprint:GetChildren()) do
				part.CFrame = base * CFrame.new(part:GetAttribute("Offset") or Vector3.new(0, 0.06, 0))
			end
			tintGhost(ok and OK_COLOR or BAD_COLOR)
		end
	end)
end

return Menus
