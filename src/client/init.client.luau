--!strict

local collection = game:GetService("CollectionService")
local storage = game:GetService("ReplicatedStorage")
local run = game:GetService("RunService")
local players = game:GetService("Players")
local shared = storage:WaitForChild("Shared")

-- require relatif tidak menunggu replikasi modul saudara.
for _, name in ipairs({ "Types", "FlowerCatalog", "Tags" }) do
	shared:WaitForChild(name)
end
local tags = require(shared:WaitForChild("Tags"))
local remotes = require(shared:WaitForChild("Remotes"))
local clock = require(shared:WaitForChild("WorldClock"))
local folder = storage:WaitForChild(remotes.FolderName)
local debugScript = if run:IsStudio() then script else nil
local journal = require(script:WaitForChild("Journal"))
local sync = require(script:WaitForChild("ClientSync"))
local prompts = require(script:WaitForChild("WorldPrompts"))
local daylight = require(script:WaitForChild("Daylight"))
local carry = require(script:WaitForChild("CarryPose"))
local bind = require(script:WaitForChild("TagBinder"))
local view = journal.new({
	players = players,
	playerGui = players.LocalPlayer:WaitForChild("PlayerGui"),
	input = game:GetService("UserInputService"),
	debugScript = debugScript,
	remotes = remotes,
	catalog = require(shared:WaitForChild("FlowerCatalog")),
	care = require(shared:WaitForChild("FlowerCare")),
	paper = require(script:WaitForChild("Paper")),
	art = require(script:WaitForChild("FlowerArt")),
	florist = require(script:WaitForChild("Florist")),
	book = require(script:WaitForChild("FlowerBook")),
	atlas = storage:FindFirstChild("LioraArt"),
})

local client = sync.connect(folder, remotes, view, task)
view.submit = client.submit
local stopPrompts =
	prompts.connect(collection, tags, bind, players.LocalPlayer.UserId, view, debugScript)
local stopClock = daylight.connect(
	run,
	game:GetService("Lighting"),
	folder,
	remotes.Attributes.WorldClockEpoch,
	tags.LightingPresetFolderName,
	clock,
	view.clock
)
local stopPose = carry.connect(players, run, storage:FindFirstChild("LioraCarryR6"))
script.Destroying:Connect(function()
	client.destroy()
	stopPrompts()
	stopClock()
	stopPose()
	view.destroy()
end)
