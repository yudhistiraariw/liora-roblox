--!strict

-- Suatu buket yang tampak di server juga terlihat di client pengamat.
-- Ikuti model yang direplikasi, termasuk bila karakter diganti saat respawn.
local CarryPose = {}

local function carrying(character: Model): boolean
	for _, child in ipairs(character:GetChildren()) do
		if
			child:IsA("Model")
			and child.Name:sub(1, 12) == "LioraFlower_"
			and child:GetAttribute("FlowerId") ~= nil
		then
			return true
		end
	end
	return false
end

-- Pose tangan R6 tanpa aset eksternal. Hanya bahu yang berubah sehingga
-- langkah kaki dan gerakan tubuh dari Animator bawaan tetap terlihat.
local function shoulders(character: Model, run: RunService)
	local original: { [Motor6D]: CFrame } = {}
	local function reset()
		for motor, transform in pairs(original) do
			if motor.Parent then
				motor.Transform = transform
			end
		end
		table.clear(original)
	end
	local elapsed = 0
	local before = run.PreAnimation:Connect(reset)
	local after = run.PreSimulation:Connect(function(dt)
		local torso = character:FindFirstChild("Torso")
		if not torso then
			return
		end
		elapsed += dt
		local weight = math.min(1, elapsed * 4)
		local lift = math.rad(52 + math.sin(elapsed * 2.1) * 1.8)
		for side = -1, 1, 2 do
			local motor =
				torso:FindFirstChild(if side == 1 then "Right Shoulder" else "Left Shoulder")
			if motor and motor:IsA("Motor6D") then
				local basis = motor.C0.Rotation
				local pose = basis:Inverse() * CFrame.Angles(lift, 0, math.rad(-side * 22)) * basis
				original[motor] = motor.Transform
				motor.Transform = motor.Transform:Lerp(pose, weight)
			end
		end
	end)
	return function()
		before:Disconnect()
		after:Disconnect()
		reset()
	end
end

local function observe(player: Player, run: RunService, asset: Animation?, localPlayer: Player)
	local current: Model? = nil
	local stop: (() -> ())? = nil
	local signals: { RBXScriptConnection } = {}
	local function clear()
		current = nil
		for _, connection in ipairs(signals) do
			connection:Disconnect()
		end
		table.clear(signals)
		if stop then
			stop()
		end
		stop = nil
	end
	local function watch(character: Model)
		clear()
		current = character
		local function sync()
			if current ~= character then
				return
			end
			if not carrying(character) then
				if stop then
					stop()
				end
				stop = nil
			elseif not stop then
				-- Track yang dimulai pemilik melalui Animator server direplikasi Roblox.
				local clip = asset
				if clip and clip.AnimationId ~= "" then
					if player ~= localPlayer then
						return
					end
					local humanoid = character:FindFirstChildOfClass("Humanoid")
					local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
					if animator then
						local ok, track = pcall(function()
							return animator:LoadAnimation(clip)
						end)
						if ok and track then
							track.Looped = true
							track.Priority = Enum.AnimationPriority.Action
							track:Play(0.2)
							stop = function()
								track:Stop(0.15)
								track:Destroy()
							end
							return
						end
					end
				end
				stop = shoulders(character, run)
			end
		end
		table.insert(signals, character.ChildAdded:Connect(sync))
		table.insert(signals, character.ChildRemoved:Connect(sync))
		sync()
	end
	local join = player.CharacterAdded:Connect(watch)
	local leave = player.CharacterRemoving:Connect(function(character)
		if current == character then
			clear()
		end
	end)
	if player.Character then
		watch(player.Character)
	end
	return function()
		join:Disconnect()
		leave:Disconnect()
		clear()
	end
end

function CarryPose.connect(players: Players, run: RunService, asset: Instance?)
	local clips = if asset and asset:IsA("Animation") then asset else nil
	local watchers: { [Player]: () -> () } = {}
	local function add(player: Player)
		if not watchers[player] then
			watchers[player] = observe(player, run, clips, players.LocalPlayer)
		end
	end
	local function remove(player: Player)
		if watchers[player] then
			watchers[player]()
		end
		watchers[player] = nil
	end
	local joined = players.PlayerAdded:Connect(add)
	local left = players.PlayerRemoving:Connect(remove)
	for _, player in ipairs(players:GetPlayers()) do
		add(player)
	end
	return function()
		joined:Disconnect()
		left:Disconnect()
		for player in pairs(watchers) do
			remove(player)
		end
	end
end

return CarryPose
