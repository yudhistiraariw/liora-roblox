--!strict

-- Titik masuk server Liora Roblox M0 (Antigravity — T-003).
-- Menghubungkan ProfileStore, WorldAdapter, ServerCore, dan seluruh LioraRemotes.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local WorldClock = require(Shared:WaitForChild("WorldClock") :: ModuleScript)

local ProfileSchema = require(script:WaitForChild("ProfileSchema") :: ModuleScript)
local ServerCore = require(script:WaitForChild("ServerCore") :: ModuleScript)
local WorldAdapter = require(script:WaitForChild("WorldAdapter") :: ModuleScript)
local ProfileStore =
	require(script:WaitForChild("Vendor"):WaitForChild("ProfileStore") :: ModuleScript)

local PROFILE_STORE_NAME = "LioraPlayers_v1"

local function ensureRemotes(): (Folder, { [string]: RemoteEvent }, { [string]: RemoteFunction })
	local existing = ReplicatedStorage:FindFirstChild(Remotes.FolderName)
	local folder: Folder
	if existing ~= nil and existing:IsA("Folder") then
		folder = existing
	else
		folder = Instance.new("Folder")
		folder.Name = Remotes.FolderName
		folder.Parent = ReplicatedStorage
	end

	local events: { [string]: RemoteEvent } = {}
	for _, eventName in pairs(Remotes.Events) do
		local found = folder:FindFirstChild(eventName)
		local remoteEvent: RemoteEvent
		if found ~= nil and found:IsA("RemoteEvent") then
			remoteEvent = found
		else
			remoteEvent = Instance.new("RemoteEvent")
			remoteEvent.Name = eventName
			remoteEvent.Parent = folder
		end
		events[eventName] = remoteEvent
	end

	local functions: { [string]: RemoteFunction } = {}
	for _, fnName in pairs(Remotes.Functions) do
		local found = folder:FindFirstChild(fnName)
		local remoteFn: RemoteFunction
		if found ~= nil and found:IsA("RemoteFunction") then
			remoteFn = found
		else
			remoteFn = Instance.new("RemoteFunction")
			remoteFn.Name = fnName
			remoteFn.Parent = folder
		end
		functions[fnName] = remoteFn
	end

	return folder, events, functions
end

local remoteFolder, events, functions = ensureRemotes()
local worldEpoch = math.floor(workspace:GetServerTimeNow())
remoteFolder:SetAttribute(Remotes.Attributes.WorldClockEpoch, worldEpoch)

local playerStore = ProfileStore.New(PROFILE_STORE_NAME, ProfileSchema.createDefault())
local worldAdapter = WorldAdapter.new()

local function getOnlinePlayer(userId: number): Player?
	return Players:GetPlayerByUserId(userId)
end

local core = ServerCore.new({
	store = playerStore,
	world = worldAdapter,
	notify = {
		pushSnapshot = function(userId, snapshot)
			local player = getOnlinePlayer(userId)
			if player ~= nil then
				events[Remotes.Events.ProfileSnapshot]:FireClient(player, snapshot)
			end
		end,
		notifyGiftReceived = function(userId, payload)
			local player = getOnlinePlayer(userId)
			if player ~= nil then
				events[Remotes.Events.GiftReceived]:FireClient(player, payload)
			end
		end,
		notifyGiftStatusUpdated = function(userId, payload)
			local player = getOnlinePlayer(userId)
			if player ~= nil then
				events[Remotes.Events.GiftStatusUpdated]:FireClient(player, payload)
			end
		end,
	},
	now = os.time,
	clock = os.clock,
	generateId = function(prefix: string): string
		return prefix .. "_" .. HttpService:GenerateGUID(false)
	end,
	allowStudioTestIds = RunService:IsStudio(),
	readCooldownSeconds = 0.1,
	validateRecipientUserId = function(recipientUserId: number): boolean
		if RunService:IsStudio() and recipientUserId < 0 then
			return true
		end
		local ok = pcall(function()
			Players:GetNameFromUserIdAsync(recipientUserId)
		end)
		return ok
	end,
})

-- Sambungkan seluruh RemoteFunction M0 (SPEC.md §4).
functions[Remotes.Functions.GetInitialState].OnServerInvoke = function(player: Player)
	return core.getInitialState(player.UserId)
end

functions[Remotes.Functions.CraftSelfBouquet].OnServerInvoke = function(
	player: Player,
	request: unknown
)
	return core.craftSelfBouquet(player.UserId, request)
end

functions[Remotes.Functions.CraftAndSendBouquet].OnServerInvoke = function(
	player: Player,
	request: unknown
)
	return core.craftAndSendBouquet(player.UserId, request)
end

functions[Remotes.Functions.OpenGift].OnServerInvoke = function(player: Player, request: unknown)
	return core.openGift(player.UserId, request)
end

functions[Remotes.Functions.MoveFlower].OnServerInvoke = function(player: Player, request: unknown)
	return core.moveFlower(player.UserId, request)
end

functions[Remotes.Functions.WaterFlower].OnServerInvoke = function(player: Player, request: unknown)
	return core.waterFlower(player.UserId, request)
end

functions[Remotes.Functions.DryFlowerToAlbum].OnServerInvoke = function(
	player: Player,
	request: unknown
)
	return core.dryFlowerToAlbum(player.UserId, request)
end

local function handlePlayerAdded(player: Player)
	player.CharacterAdded:Connect(function(character: Model)
		WorldAdapter.sanitizeCharacter(character)
		core.onCharacterAdded(player.UserId)
	end)
	if player.Character ~= nil then
		WorldAdapter.sanitizeCharacter(player.Character)
	end

	local displayName = if player.DisplayName ~= "" then player.DisplayName else player.Name
	local started = core.onPlayerAdded(player.UserId, displayName)
	if not started then
		if player.Parent == Players then
			player:Kick("Profil Liora gagal dimuat. Silakan coba masuk kembali.")
		end
		return
	end
	if player.Character ~= nil then
		core.onCharacterAdded(player.UserId)
	end
end

Players.PlayerAdded:Connect(handlePlayerAdded)
Players.PlayerRemoving:Connect(function(player: Player)
	core.onPlayerRemoving(player.UserId)
end)

for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(handlePlayerAdded, player)
end

game:BindToClose(function()
	for _, player in ipairs(Players:GetPlayers()) do
		core.onPlayerRemoving(player.UserId)
	end
end)

local snapshot = WorldClock.getSnapshot(workspace:GetServerTimeNow(), worldEpoch)
print(
	string.format(
		"[Liora Server] M0 aktif (jam desa %.2f, fase %s, store %s)",
		snapshot.villageHour,
		snapshot.phase,
		PROFILE_STORE_NAME
	)
)
