--[[ ASBonusProbe (client) — ถ่ายตอนตัวเลข xN เด้งข้างเลขวัน ]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local flag = ReplicatedStorage:FindFirstChild("ASBonusProbe")
if not flag then
	return
end
flag:GetAttributeChangedSignal("Step"):Connect(function()
	local el = flag:GetAttribute("Step")
	task.wait(0.7)
	print("[SHOT] bonus_" .. el .. "_fly")
	task.wait(2.2)
	print("[SHOT] bonus_" .. el .. "_after")
end)
