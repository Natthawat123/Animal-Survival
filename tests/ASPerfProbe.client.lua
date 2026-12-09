--[[ ASPerfProbe (client) — เก็บเวลาเฟรม / กระตุก / จำนวนของในฉาก ต่อช่วง ]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
if not ReplicatedStorage:FindFirstChild("ASPerfProbe") then
	return
end
local player = Players.LocalPlayer
local Client = player:WaitForChild("PlayerScripts"):WaitForChild("Client", 60)
local okC, Clip = pcall(require, Client:WaitForChild("ClipAnimator", 30))
local clipT, clipN = 0, 0
if okC and Clip and Clip.Animate then
	local f = Clip.Animate
	Clip.Animate = function(...)
		local t0 = os.clock()
		local a, b = f(...)
		clipT += os.clock() - t0
		clipN += 1
		return a, b
	end
end
local frames = {}
local cur
local t0 = os.clock()
local function stat(name)
	local ok, v = pcall(function()
		return game:GetService("Stats")[name]
	end)
	return ok and v or -1
end
local function counts()
	local c = { Part = 0, Mesh = 0, Shadow = 0, Light = 0, LightSh = 0, Particle = 0, Beam = 0, Trail = 0, Sound = 0, Bill = 0, Hl = 0, Hum = 0, Desc = 0 }
	for _, d in ipairs(Workspace:GetDescendants()) do
		c.Desc += 1
		if d:IsA("BasePart") then
			c.Part += 1
			if d:IsA("MeshPart") then
				c.Mesh += 1
			end
			if d.CastShadow and d.Transparency < 1 then
				c.Shadow += 1
			end
		elseif d:IsA("Light") then
			if d.Enabled then
				c.Light += 1
				if d.Shadows then
					c.LightSh += 1
				end
			end
		elseif d:IsA("ParticleEmitter") then
			if d.Enabled then
				c.Particle += 1
			end
		elseif d:IsA("Beam") then
			c.Beam += 1
		elseif d:IsA("Trail") then
			c.Trail += 1
		elseif d:IsA("Sound") then
			if d.IsPlaying then
				c.Sound += 1
			end
		elseif d:IsA("BillboardGui") then
			if d.Enabled then
				c.Bill += 1
			end
		elseif d:IsA("Highlight") then
			if d.Enabled then
				c.Hl += 1
			end
		elseif d:IsA("Humanoid") then
			c.Hum += 1
		end
	end
	local gui = #player.PlayerGui:GetDescendants()
	return string.format("desc=%d parts=%d mesh=%d shadowParts=%d lights=%d lightShadows=%d particles=%d beams=%d trails=%d sounds=%d billboards=%d highlights=%d humanoids=%d animals=%d gui=%d", c.Desc, c.Part, c.Mesh, c.Shadow, c.Light, c.LightSh, c.Particle, c.Beam, c.Trail, c.Sound, c.Bill, c.Hl, c.Hum, #CollectionService:GetTagged("Animal"), gui)
end
local function keyOf(d)
	local top, m = d, nil
	while top.Parent and top.Parent ~= Workspace do
		if not m and top:IsA("Model") then
			m = top
		end
		top = top.Parent
	end
	return top.Name .. "/" .. (m and m.Name or "-")
end
local function topN(t, n)
	local arr = {}
	for k, v in pairs(t) do
		table.insert(arr, { k, v })
	end
	table.sort(arr, function(a, b)
		return a[2] > b[2]
	end)
	local out = {}
	for i = 1, math.min(n, #arr) do
		table.insert(out, arr[i][1] .. "=" .. arr[i][2])
	end
	return table.concat(out, " ")
end
local function groups()
	local pe, li, sh, bucket = {}, {}, {}, { 0, 0, 0, 0 }
	local cam = Workspace.CurrentCamera.CFrame.Position
	local peFar = 0
	for _, d in ipairs(Workspace:GetDescendants()) do
		if d:IsA("ParticleEmitter") and d.Enabled then
			local k = keyOf(d)
			pe[k] = (pe[k] or 0) + 1
			local par = d.Parent
			local pos = par and (par:IsA("BasePart") and par.Position or par:IsA("Attachment") and par.WorldPosition)
			if pos and (pos - cam).Magnitude > 250 then
				peFar += 1
			end
		elseif d:IsA("Light") and d.Enabled then
			local k = keyOf(d)
			li[k] = (li[k] or 0) + 1
		elseif d:IsA("BasePart") and d.CastShadow and d.Transparency < 1 then
			local m = math.max(d.Size.X, d.Size.Y, d.Size.Z)
			local b = m < 1.5 and 1 or m < 4 and 2 or m < 10 and 3 or 4
			bucket[b] += 1
			local k = keyOf(d)
			sh[k] = (sh[k] or 0) + 1
		end
	end
	print("[AS] PERF GRP particles far>250=" .. peFar .. " :: " .. topN(pe, 14))
	print("[AS] PERF GRP lights :: " .. topN(li, 10))
	print(string.format("[AS] PERF GRP shadowSize <1.5=%d 1.5-4=%d 4-10=%d >10=%d :: %s", bucket[1], bucket[2], bucket[3], bucket[4], topN(sh, 12)))
end
local function report(name, secs)
	table.sort(frames)
	local n = #frames
	if n == 0 then
		return
	end
	local sum, hitch = 0, 0
	for _, d in ipairs(frames) do
		sum += d
		if d > 0.05 then
			hitch += 1
		end
	end
	print(string.format("[AS] PERF CLI %s fps=%.0f avg=%.1fms p95=%.1fms max=%.0fms hitches>50ms=%d clip=%.2fms/s (%d/s) mem=%.0fMB inst=%d prim=%d moving=%d contacts=%d hbMs=%.1f phys=%.1f",
		name, n / secs, sum / n * 1000, frames[math.max(1, math.floor(n * 0.95))] * 1000, frames[n] * 1000, hitch, clipT * 1000 / secs, math.floor(clipN / secs),
		game:GetService("Stats"):GetTotalMemoryUsageMb(), stat("InstanceCount"), stat("PrimitivesCount"), stat("MovingPrimitivesCount"), stat("ContactsCount"), stat("HeartbeatTimeMs"), stat("PhysicsStepTimeMs")))
	print("[AS] PERF CNT " .. name .. " " .. counts())
	if name == "day_pan" or name == "night_idle" then
		groups()
	end
end
RunService.RenderStepped:Connect(function(dt)
	local ph = ReplicatedStorage:GetAttribute("PerfPhase")
	if ph ~= cur then
		if cur and cur ~= "settle" then
			report(cur, os.clock() - t0)
		end
		cur, t0, frames, clipT, clipN = ph, os.clock(), {}, 0, 0
		if cur == "end" then
			task.spawn(function()
				-- อนุภาคไกลถูกปิด -> เดินเข้าใกล้แล้วต้องเปิดคืน
				local okL, LOD = pcall(require, Client:WaitForChild("PerfLOD"))
				print("[AS] PERF LOD culled=" .. tostring(okL and LOD.Culled))
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				local target
				for _, d in ipairs(Workspace.World:GetDescendants()) do
					if d:IsA("ParticleEmitter") and not d.Enabled and d.Parent:IsA("BasePart") and (d.Parent.Position - root.Position).Magnitude > 600 then
						target = d
						break
					end
				end
				if not target then
					print("[AS] PERF LOD FAIL no_culled_emitter")
					return
				end
				local old = root.CFrame
				root.Anchored = true
				root.CFrame = CFrame.new(target.Parent.Position + Vector3.new(0, 30, 40))
				task.wait(2)
				print(string.format("[AS] PERF LOD %s reenable_near %s", target.Enabled and "PASS" or "FAIL", target:GetFullName()))
				root.CFrame = old
				task.wait(2)
				print(string.format("[AS] PERF LOD %s recull_far", not target.Enabled and "PASS" or "FAIL"))
				root.Anchored = false
			end)
		end
	end
	if cur and cur ~= "settle" and cur ~= "end" then
		table.insert(frames, dt)
	end
	local cam = Workspace.CurrentCamera
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root and (cur == "day_pan" or cur == "night_pan") then
		cam.CameraType = Enum.CameraType.Scriptable
		local a = (os.clock() - t0) * 0.9
		local p = root.Position
		cam.CFrame = CFrame.lookAt(p + Vector3.new(math.sin(a) * 22, 9, math.cos(a) * 22), p + Vector3.new(0, 2, 0))
		local hum = player.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			hum:Move(Vector3.new(math.cos(a * 0.5), 0, math.sin(a * 0.5)), false)
		end
	elseif cur == "day_idle" or cur == "night_idle" or cur == "end" then
		cam.CameraType = Enum.CameraType.Custom
	end
end)
