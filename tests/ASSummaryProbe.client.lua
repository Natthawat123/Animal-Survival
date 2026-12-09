--[[ ASSummaryProbe (client) — จบเกม: หน้าสถิติต้องค้าง (ยังไม่วาป) จนกด OK · กดแล้วกลับล็อบบี้ ]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local flag = ReplicatedStorage:FindFirstChild("ASSummaryProbe")
if not flag then
	return
end
repeat
	task.wait(0.2)
until flag:GetAttribute("T0")
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local function okButton()
	for _, d in ipairs(pg:GetDescendants()) do
		if d:IsA("TextButton") and d.Text == "OK" and d.Visible and d:FindFirstAncestorWhichIsA("ScreenGui").Name == "Cinematics" then
			return d
		end
	end
end
task.wait(6)
print("[SHOT] summary_gameover6")
task.wait(19)
print(string.format("[AS] SUMMARYPROBE at25 inRun=%s okButton=%s", tostring(player:GetAttribute("InRun")), tostring(okButton() ~= nil)))
print("[SHOT] summary_still25")
task.wait(2)
-- กด OK (สคริปต์กดปุ่มจริงไม่ได้ -> ส่งคำสั่งเดียวกับที่ปุ่มส่ง)
require(ReplicatedStorage.Shared.Remotes).Get("SummaryOK"):FireServer()
task.wait(8)
print(string.format("[AS] SUMMARYPROBE afterOK inRun=%s", tostring(player:GetAttribute("InRun"))))
print("[SHOT] summary_afterOK")
task.wait(2)
print("[TEST] DONE summaryprobe")
