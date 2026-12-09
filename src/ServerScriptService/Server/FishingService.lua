--[[
	FishingService — เบ็ดตกปลา (Items.Tools.FishingRod.Fishing)
	  ผู้เล่นถือเบ็ดคลิกน้ำ -> Remote "Fish" ("Cast", จุดบนผิวน้ำ)
	  เซิร์ฟเวอร์ตรวจ: ถือเบ็ดอยู่ · จุดนั้นเป็นน้ำ (Terrain Water) · ไม่ไกลเกิน CAST_RANGE
	  รอ 3-8 วิ -> ปลากินเหยื่อ ("Bite") -> ผู้เล่นต้องกด "Reel" ภายใน BITE_WINDOW วิ
	    ทัน = ได้ปลาดิบ (เข้ากระสอบ · กระสอบเต็ม = ตกที่เท้า) · ช้า = ปลาหลุด · กดก่อนปลากิน = ปลาตกใจหนี
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Items = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Items"))

local FishingService = {}

local CAST_RANGE = 48 -- ระยะเหวี่ยงเบ็ดสูงสุด (แนวราบ จากตัวผู้เล่น)
local BITE_MIN, BITE_MAX = 3, 8 -- รอปลากินเหยื่อ (วิ)
local BITE_WINDOW = 1.8 -- เวลาให้กดดึงหลังปลากิน (รวมเผื่อแลค)
local DOUBLE_CHANCE = 0.2 -- โอกาสได้ปลา 2 ตัว

local function rodOf(player)
	local char = player.Character
	local tool = char and char:FindFirstChildOfClass("Tool")
	local spec = tool and Items.Tools[tool:GetAttribute("ItemId")]
	return spec and spec.Fishing and tool or nil
end

-- จุดนี้เป็นผิวน้ำไหม (ยิงลงจากด้านบน ไม่ข้ามน้ำ)
local function waterAt(pos)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	params.IgnoreWater = false
	local res = Workspace:Raycast(pos + Vector3.new(0, 25, 0), Vector3.new(0, -50, 0), params)
	return res and res.Material == Enum.Material.Water and res.Position or nil
end
FishingService.WaterAt = waterAt

function FishingService:Init(ctx)
	self.ctx = ctx
	self.state = {} -- [player] = { Token, Pos, BiteAt? }
	self.rng = Random.new()
end

function FishingService:Clear(player)
	self.state[player] = nil
end

function FishingService:Cast(player, pos)
	local remote = self.ctx.Remotes.Get("Fish")
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not (root and rodOf(player) and typeof(pos) == "Vector3") then
		return
	end
	local flat = (pos - root.Position) * Vector3.new(1, 0, 1)
	local surface = flat.Magnitude <= CAST_RANGE + 4 and waterAt(pos)
	if not surface then
		remote:FireClient(player, "Escape", "NoWater")
		return
	end
	local token = (self.state[player] and self.state[player].Token or 0) + 1
	local st = { Token = token, Pos = surface }
	self.state[player] = st
	task.delay(self.rng:NextNumber(BITE_MIN, BITE_MAX), function()
		if self.state[player] ~= st or not player.Parent then
			return
		end
		if not rodOf(player) then
			self:Clear(player)
			return
		end
		st.BiteAt = os.clock()
		remote:FireClient(player, "Bite")
		task.delay(BITE_WINDOW + 0.3, function()
			if self.state[player] == st then
				self:Clear(player)
				remote:FireClient(player, "Escape")
			end
		end)
	end)
end

function FishingService:Reel(player)
	local remote = self.ctx.Remotes.Get("Fish")
	local st = self.state[player]
	if not st then
		return
	end
	self:Clear(player)
	if not st.BiteAt then
		remote:FireClient(player, "Early")
		return
	end
	if os.clock() - st.BiteAt > BITE_WINDOW or not rodOf(player) then
		remote:FireClient(player, "Escape")
		return
	end
	local n = self.rng:NextNumber() < DOUBLE_CHANCE and 2 or 1
	local inv = self.ctx.Services.InventoryService
	local fit = inv:AddToSack(player, "RawFish", n)
	if fit < n then
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			self.ctx.Services.DropService:Spawn("RawFish", n - fit, root.Position + root.CFrame.LookVector * 3, { Spread = 1, By = player })
		end
		self.ctx.Notify(player, "Your sack is full — the fish dropped at your feet", "Info")
	end
	remote:FireClient(player, "Caught", n)
end

function FishingService:Start(ctx)
	local remote = ctx.Remotes.Get("Fish")
	remote.OnServerEvent:Connect(function(player, action, pos)
		if not player:GetAttribute("InRun") then
			return
		end
		if action == "Cast" then
			self:Cast(player, pos)
		elseif action == "Reel" then
			self:Reel(player)
		elseif action == "Cancel" then
			self:Clear(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		self:Clear(player)
	end)
end

return FishingService
