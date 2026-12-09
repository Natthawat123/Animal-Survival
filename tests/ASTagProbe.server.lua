--[[ ASTagProbe (server) — build_rbxlx.py --tagprobe · ป้ายบนหัวในล็อบบี้ (คลาส/วัน): โคลนตัวผู้เล่น 2 ตัวยืนข้างๆ ให้ client ถ่ายหลายระยะ ]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
if not ReplicatedStorage:FindFirstChild("ASTagProbe") then
	return
end
local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
local root
repeat
	task.wait(0.5)
	local c = player.Character
	root = c and c:FindFirstChild("HumanoidRootPart")
until root and root:FindFirstChild("ASTag")
task.wait(2)
local char = player.Character
char.Archivable = true
for i, off in ipairs({ Vector3.new(6, 0, 3), Vector3.new(-5, 0, 5) }) do
	local c = char:Clone()
	c.Name = "TagDummy" .. i
	local hum = c:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayName = "Player" .. i
	end
	c:PivotTo(char:GetPivot() + off)
	c.Parent = workspace
	c.HumanoidRootPart.Anchored = true
end
root.Anchored = true
ReplicatedStorage.ASTagProbe:SetAttribute("Ready", true)
print("[AS] TAGPROBE ready")
