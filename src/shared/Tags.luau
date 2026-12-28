--!strict

-- Kontrak tunggal tag CollectionService antara Roblox Studio (Game Director)
-- dan kode Luau (Antigravity & GPT/Codex).

export type TagSchema = {
	tag: string,
	requiredAttributes: { string },
	optionalAttributes: { string },
	description: string,
}

local Tags = {
	NPC = "LioraNPC",
	RoutinePoint = "LioraRoutinePoint",
	Shop = "LioraShop",
	Job = "LioraJob",
	FishingSpot = "LioraFishingSpot",
	FlowerSlot = "LioraFlowerSlot",
	DecorationSlot = "LioraDecorationSlot",
	Door = "LioraDoor",
	Lamp = "LioraLamp",
	Seat = "LioraSeat",
	Tint = "Tint",
}

local Schemas: { [string]: TagSchema } = {
	[Tags.NPC] = {
		tag = Tags.NPC,
		requiredAttributes = { "NpcId" },
		optionalAttributes = { "HomeZone" },
		description = "Karakter NPC dan titik interaksi dialog.",
	},
	[Tags.RoutinePoint] = {
		tag = Tags.RoutinePoint,
		requiredAttributes = { "NpcId", "PointId" },
		optionalAttributes = {},
		description = "Tujuan rutinitas unik per NPC.",
	},
	[Tags.Shop] = {
		tag = Tags.Shop,
		requiredAttributes = { "ShopId" },
		optionalAttributes = { "DisplayName" },
		description = "Counter toko (Toko Bunga, Furnitur, Peti Jual Ikan).",
	},
	[Tags.Job] = {
		tag = Tags.Job,
		requiredAttributes = { "JobId" },
		optionalAttributes = { "StationId" },
		description = "Stasiun kerja per pesanan (mis. meja rangkai Florist).",
	},
	[Tags.FishingSpot] = {
		tag = Tags.FishingSpot,
		requiredAttributes = { "SpotId" },
		optionalAttributes = { "DockName" },
		description = "Titik melempar kail di dermaga Pantai Seruni.",
	},
	[Tags.FlowerSlot] = {
		tag = Tags.FlowerSlot,
		requiredAttributes = { "SlotId" },
		optionalAttributes = { "LightLevel", "OwnerUserId" },
		description = "Titik meletakkan vas atau pot bunga di rumah.",
	},
	[Tags.DecorationSlot] = {
		tag = Tags.DecorationSlot,
		requiredAttributes = { "SlotId", "SlotCategory" },
		optionalAttributes = { "DefaultItemId" },
		description = "Titik dekorasi Curated Anchor Slots (01..08).",
	},
	[Tags.Door] = {
		tag = Tags.Door,
		requiredAttributes = { "DoorId", "TargetDoorId" },
		optionalAttributes = { "ZoneName", "AccessRule" },
		description = "Pintu fisik dan transisi antar area.",
	},
	[Tags.Lamp] = {
		tag = Tags.Lamp,
		requiredAttributes = { "LampId" },
		optionalAttributes = { "Warmth" },
		description = "Lampu jalan atau jendela otomatis menyala saat malam.",
	},
	[Tags.Seat] = {
		tag = Tags.Seat,
		requiredAttributes = { "SeatId" },
		optionalAttributes = { "Pose" },
		description = "Bangku desa atau dudukan dermaga.",
	},
	[Tags.Tint] = {
		tag = Tags.Tint,
		requiredAttributes = {},
		optionalAttributes = {},
		description = "Bagian dekorasi yang mengikuti warna varian.",
	},
}

return {
	FloristShopId = "florist",
	DefaultLightLevel = 1,
	Names = Tags,
	Schemas = Schemas,
	LightingPresetFolderName = "LioraPresets",
}
