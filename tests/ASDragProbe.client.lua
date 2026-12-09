--[[ ASDragProbe (client) — build_rbxlx.py --dropprobe=drag · เริ่ม/เลิกลากตามที่ server สั่ง (DragPhase) ]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local mode = ReplicatedStorage:WaitForChild("ASDropMode", 20)
if not (mode and mode.Value == "drag") then
	return
end
local player = Players.LocalPlayer
local DragClient = require(player:WaitForChild("PlayerScripts"):WaitForChild("Client"):WaitForChild("DragClient"))
player:GetAttributeChangedSignal("DragPhase"):Connect(function()
	local phase = player:GetAttribute("DragPhase")
	if phase == "begin" then
		local t = ReplicatedStorage:WaitForChild("ASDragTarget", 10)
		if t and t.Value then
			DragClient.TestBegin(t.Value)
			task.wait(1.5)
			print("[AS] DRAG client dragging=" .. tostring(DragClient.IsDragging()))
		end
	elseif phase == "end" then
		DragClient.TestEnd()
	end
end)
