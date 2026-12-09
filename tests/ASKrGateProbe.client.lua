local ReplicatedStorage = game:GetService("ReplicatedStorage")
if not ReplicatedStorage:FindFirstChild("ASKrGateProbe") then
	return
end
require(ReplicatedStorage.Shared.Remotes).Get("WorldEvent").OnClientEvent:Connect(function(kind)
	if kind == "Krathong" then
		task.wait(1.2)
		print("[SHOT] krgate_banner")
		task.wait(3)
		print("[SHOT] krgate_compass")
	end
end)
