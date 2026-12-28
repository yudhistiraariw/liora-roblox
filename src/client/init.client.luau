--!strict

-- Titik masuk client Liora Roblox (GPT / Codex — T-004 akan memperluas controller UI, animasi R6, dan Lighting preset).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes") :: ModuleScript)
local WorldClock = require(Shared:WaitForChild("WorldClock") :: ModuleScript)

local remoteFolder = ReplicatedStorage:WaitForChild(Remotes.FolderName)
local epochAttr = remoteFolder:GetAttribute("WorldClockEpoch")
local worldEpoch = if typeof(epochAttr) == "number" then epochAttr else os.time()
local snapshot = WorldClock.getSnapshot(os.time(), worldEpoch)

print(
	string.format(
		"[Liora Client] Bootstrap siap (jam desa %.2f, fase %s)",
		snapshot.villageHour,
		snapshot.phase
	)
)
