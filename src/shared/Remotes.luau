--!strict

-- Kontrak nama RemoteEvent / RemoteFunction untuk Vertical Slice M0.
-- Server membuat instance ini di ReplicatedStorage.LioraRemotes saat startup.

local Remotes = {
	FolderName = "LioraRemotes",

	-- Server -> Client events
	Events = {
		WorldClockSync = "WorldClockSync",
		ProfileSnapshot = "ProfileSnapshot",
		GiftReceived = "GiftReceived",
		GiftStatusUpdated = "GiftStatusUpdated",
	},

	-- Client -> Server request functions (semua divalidasi server)
	Functions = {
		GetInitialState = "GetInitialState",
		CraftAndSendBouquet = "CraftAndSendBouquet",
		CraftSelfBouquet = "CraftSelfBouquet",
		OpenGift = "OpenGift",
		WaterFlower = "WaterFlower",
		SetFlowerLight = "SetFlowerLight",
		DryFlowerToAlbum = "DryFlowerToAlbum",
	},
}

return Remotes
