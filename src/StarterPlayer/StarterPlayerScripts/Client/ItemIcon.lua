--[[
	ItemIcon — รูปไอเทมจากโมเดลจริง (Assets.Items / Assets.Weapons) ใน ViewportFrame
	Make(parent, id, props) -> ViewportFrame (ไม่มีโมเดล = ไอคอนตัวหนังสือตามหมวด)
	Prop(parent, name, props) -> ViewportFrame ของโมเดลใน Assets.Props (เช่น AirdropCrate = กล่องเสบียง)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Items = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Items"))
local ItemThumbs = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ItemThumbs"))
local ItemModels = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ItemModels"))

local ItemIcon = {}

local GLYPH = { Resource = "🪵", Food = "🍖", Essence = "✦", Relic = "❤", Medical = "✚", Tool = "⚒", Structure = "🏠", Armor = "🛡" }
local ID_GLYPH = { RawFish = "🐟", CookedFish = "🍢", FishingRod = "🎣" } -- ไอเทมที่ไม่มีโมเดลจาก Store
local cache = {}

-- โมเดลต้นแบบ (ทำครั้งเดียวต่อไอเทม): ตัดสคริปต์/แสง/อนุภาค ตรึงทุกชิ้น
local function template(id)
	if cache[id] ~= nil then
		return cache[id] or nil
	end
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local src
	local alias = Items.Data[id] and Items.Data[id].Model
	for _, folder in ipairs({ "Items", "Weapons", "Armor" }) do
		local f = assets and assets:FindFirstChild(folder)
		src = src or (f and (f:FindFirstChild(id) or (alias and f:FindFirstChild(alias))))
	end
	local m
	if src then
		m = Instance.new("Model")
		m.Name = id
		local c = src:Clone()
		for _, d in ipairs(c:GetDescendants()) do
			if d:IsA("LuaSourceContainer") or d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("Sound") or d:IsA("Trail") or d:IsA("Beam") then
				d:Destroy()
			elseif d:IsA("BasePart") then
				d.Anchored = true
			end
		end
		if c:IsA("BasePart") then
			c.Anchored = true
		end
		c.Parent = m
		ItemModels.Tint(m, id)
	elseif Items.Structures[id] and not (Items.Data[id] and Items.Data[id].IconProp) then
		-- สิ่งก่อสร้างที่ไม่มีโมเดลไอเทม (ประตู/กล่องเก็บของ) -> ใช้โมเดลสิ่งก่อสร้างจริง
		local ok, sm = pcall(require(ReplicatedStorage.Shared.StructureModels).Build, id)
		if ok and sm then
			m = sm
		end
	end
	cache[id] = m or false
	return m
end

local propCache = {}
function ItemIcon.Prop(parent, name, props)
	local vp = Instance.new("ViewportFrame")
	vp.BackgroundTransparency = 1
	vp.Size = UDim2.fromOffset(40, 40)
	for k, v in pairs(props or {}) do
		vp[k] = v
	end
	local t = propCache[name]
	if t == nil then
		local assets = ReplicatedStorage:FindFirstChild("Assets")
		local src = assets and assets:FindFirstChild("Props") and assets.Props:FindFirstChild(name)
		if src then
			t = Instance.new("Model")
			local c = src:Clone()
			for _, d in ipairs(c:GetDescendants()) do
				if d:IsA("LuaSourceContainer") or d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("Sound") or d:IsA("Trail") or d:IsA("Beam") then
					d:Destroy()
				elseif d:IsA("BasePart") then
					d.Anchored = true
				end
			end
			c.Parent = t
		end
		propCache[name] = t or false
	end
	if t then
		local m = t:Clone()
		m.Parent = vp
		local cf, size = m:GetBoundingBox()
		local r = math.max(size.Magnitude / 2, 0.1)
		local cam = Instance.new("Camera")
		cam.FieldOfView = 30
		cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0.75, 0.55, -1).Unit * (r / math.tan(math.rad(15)) * 1.02), cf.Position)
		cam.Parent = vp
		vp.CurrentCamera = cam
		vp.Ambient = Color3.fromRGB(205, 200, 195)
		vp.LightColor = Color3.fromRGB(255, 250, 240)
		vp.LightDirection = Vector3.new(-0.5, -1, 0.4)
	end
	vp.Parent = parent
	return vp
end

function ItemIcon.Make(parent, id, props)
	-- ค่าคราฟต์ "ธาตุไหนก็ได้" -> ใช้รูปของชิ้นแรกในกลุ่ม
	if Items.AnyGroups[id] then
		id = Items.AnyGroups[id][1]
	end
	local vp = Instance.new("ViewportFrame")
	vp.BackgroundTransparency = 1
	vp.Size = UDim2.fromOffset(40, 40)
	for k, v in pairs(props or {}) do
		vp[k] = v
	end
	local info0 = Items.Data[id]
	-- เกราะ = เสื้อเลเยอร์จากแคตตาล็อก (ArmorModels.LAYERED) -> ใช้รูปของชิ้นจริงจาก Roblox
	local t = not (info0 and info0.Category == "Armor") and template(id) or nil
	-- ไม่มีโมเดลไอเทม แต่ระบุโมเดลฉาก (Items.Data[id].IconProp เช่น หินวาร์ป = หินรูน) -> ใช้รูปโมเดลฉากแทน
	if not t and info0 and info0.IconProp then
		vp:Destroy()
		return ItemIcon.Prop(parent, info0.IconProp, props)
	end
	if info0 and info0.Category == "Armor" then
		local img = Instance.new("ImageLabel")
		img.Size = UDim2.fromScale(1, 1)
		img.BackgroundTransparency = 1
		img.Image = ItemThumbs.Url(id)
		img.ScaleType = Enum.ScaleType.Fit
		img.Parent = vp
	elseif t then
		local m = t:Clone()
		m.Parent = vp
		local cf, size = m:GetBoundingBox()
		local r = math.max(size.Magnitude / 2, 0.1)
		local cam = Instance.new("Camera")
		cam.FieldOfView = 30
		local dist = r / math.tan(math.rad(15)) * 1.02
		cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0.75, 0.55, -1).Unit * dist, cf.Position)
		cam.Parent = vp
		vp.CurrentCamera = cam
		vp.Ambient = Color3.fromRGB(205, 200, 195)
		vp.LightColor = Color3.fromRGB(255, 250, 240)
		vp.LightDirection = Vector3.new(-0.5, -1, 0.4)
	else
		local info = Items.Data[id]
		local t2 = Instance.new("TextLabel")
		t2.Size = UDim2.fromScale(1, 1)
		t2.BackgroundTransparency = 1
		t2.TextScaled = true
		t2.Text = ID_GLYPH[id] or GLYPH[info and info.Category or ""] or "•"
		t2.TextColor3 = info and info.Color or Color3.new(1, 1, 1)
		t2.Parent = vp
	end
	vp.Parent = parent
	return vp
end

return ItemIcon
