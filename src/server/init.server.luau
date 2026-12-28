--!strict

-- Titik masuk server Liora Roblox (Antigravity — T-003 akan memperluas layanan di folder ini).
-- Bertanggung jawab membuat folder LioraRemotes dan menyiarkan epoch jam desa bersama.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local WorldClock = require(Shared:WaitForChild("WorldClock") :: ModuleScript)

local function ensureRemotes(): Folder
	local existing = ReplicatedStorage:FindFirstChild(Remotes.FolderName)
	local folder: Folder
	if existing ~= nil and existing:IsA("Folder") then
		folder = existing
	else
		folder = Instance.new("Folder")
		folder.Name = Remotes.FolderName
		folder.Parent = ReplicatedStorage
	end

	for _, eventName in pairs(Remotes.Events) do
		if folder:FindFirstChild(eventName) == nil then
			local remoteEvent = Instance.new("RemoteEvent")
			remoteEvent.Name = eventName
			remoteEvent.Parent = folder
		end
	end

	for _, fnName in pairs(Remotes.Functions) do
		if folder:FindFirstChild(fnName) == nil then
			local remoteFn = Instance.new("RemoteFunction")
			remoteFn.Name = fnName
			remoteFn.Parent = folder
		end
	end

	return folder
end

local remoteFolder = ensureRemotes()
local worldEpoch = os.time()
remoteFolder:SetAttribute("WorldClockEpoch", worldEpoch)

local snapshot = WorldClock.getSnapshot(worldEpoch, worldEpoch)
print(
	string.format(
		"[Liora Server] Bootstrap siap (jam desa %.2f, fase %s)",
		snapshot.villageHour,
		snapshot.phase
	)
)
