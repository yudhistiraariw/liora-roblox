--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
Shared:WaitForChild("Types") -- require relatif di WorldClock tidak menunggu replikasi
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local Tags = require(Shared:WaitForChild("Tags") :: ModuleScript)
local WorldClock = require(Shared:WaitForChild("WorldClock") :: ModuleScript)
local bindTag = require(script:WaitForChild("TagBinder") :: ModuleScript)

local remoteFolder = ReplicatedStorage:WaitForChild(Remotes.FolderName)
local epochKey = Remotes.Attributes.WorldClockEpoch
local function syncClock()
	local epoch = remoteFolder:GetAttribute(epochKey)
	if typeof(epoch) == "number" then
		local snapshot = WorldClock.getSnapshot(workspace:GetServerTimeNow(), epoch)
		print(string.format("[Liora] Jam desa %.2f, fase %s", snapshot.villageHour, snapshot.phase))
	end
end

-- Folder dapat muncul sebelum atributnya. Jangan menggunakan waktu lokal HP.
local clockConnection = remoteFolder:GetAttributeChangedSignal(epochKey):Connect(syncClock)
syncClock()

-- T-004 memasang interaksi pada callback yang sama. Hitungan ini hanya untuk
-- memeriksa stream-in/out di Studio, tanpa loop per frame di perangkat pemain.
local unbind: { () -> () } = {}
if RunService:IsStudio() then
	for _, tag in ipairs({ Tags.Names.Shop, Tags.Names.FlowerSlot }) do
		local key = "Bound_" .. tag
		local count = 0
		script:SetAttribute(key, count)
		table.insert(
			unbind,
			bindTag(CollectionService, tag, function(_instance: Instance)
				count += 1
				script:SetAttribute(key, count)
				return function()
					count -= 1
					script:SetAttribute(key, count)
				end
			end)
		)
	end
end

script.Destroying:Connect(function()
	clockConnection:Disconnect()
	for _, stop in ipairs(unbind) do
		stop()
	end
end)
