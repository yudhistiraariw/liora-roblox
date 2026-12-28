--!strict

export type FlowerFormat = "Bouquet" | "VaseBud" | "PotBud"

export type FlowerSpecies = {
	id: string,
	name: string,
	meaning: string,
	price: number,
	days: number,
	thirst: number,
	preferredLight: number, -- 0 = teduh, 1 = lembut, 2 = dekat kaca
	story: string,
}

export type StemMeaning = {
	count: number,
	meaning: string,
	line: string,
}

export type BouquetSpec = {
	speciesIds: { string }, -- urutan posisi tangkai pada rangkaian, termasuk jenis berulang
	format: FlowerFormat,
	wrapId: string,
	ribbonId: string,
}

export type GiftStatus = "Pending" | "Queued" | "Delivered" | "Opened"

export type GiftRecord = {
	giftId: string,
	senderUserId: number,
	senderName: string,
	recipientUserId: number,
	bouquet: BouquetSpec,
	sentAt: number,
	deliveredAt: number?,
	openedAt: number?,
	status: GiftStatus,
}

export type OutboxEntry = {
	giftId: string,
	recipientUserId: number,
	bouquet: BouquetSpec,
	createdAt: number,
	updatedAt: number,
	status: GiftStatus,
	attempts: number,
}

export type FlowerInstance = {
	id: string,
	giftId: string?,
	senderUserId: number?,
	senderName: string?,
	bouquet: BouquetSpec,
	receivedAt: number?, -- saat hadiah masuk inbox, terpisah dari umur bunga
	slotId: string?, -- slot di rumah sendiri, nil jika tersimpan atau dibawa
	bornAt: number, -- selalu diisi saat hadiah dibuka (openedAt) atau saat dibeli sendiri
	lastCaredAt: number,
	water: number, -- 0..100
	lightLevel: number, -- 0..2
	freshness: number, -- 0..100
	dried: boolean,
}

export type MemoryAlbumEntry = {
	id: string,
	giftId: string?,
	senderName: string?,
	bouquet: BouquetSpec,
	receivedAt: number,
	bornAt: number,
	firstBloomedAt: number?,
	peakFreshness: number,
	driedAt: number,
}

export type DecorSlotEntry = {
	itemId: string,
	variantId: string,
}

export type DecorState = {
	v: number,
	slots: { [string]: DecorSlotEntry },
}

export type ProcessedIdEntry = {
	id: string,
	at: number,
}

export type GiftRateLog = {
	dayKey: string,
	totalSent: number,
	byRecipient: { [string]: number },
}

export type LightingPhase =
	"Dawn"
	| "Morning"
	| "Midday"
	| "Afternoon"
	| "GoldenHour"
	| "Evening"
	| "LateNight"

export type WorldClockSnapshot = {
	villageHour: number, -- 0 <= villageHour < 24
	phase: LightingPhase,
	nextPhase: LightingPhase,
	alpha: number, -- 0..1 untuk interpolasi preset Lighting Studio
	isNight: boolean,
}

export type PendingGiftAck = {
	giftId: string,
	senderUserId: number,
	status: "Delivered" | "Opened",
}

export type ProfileData = {
	schemaVersion: number,
	coins: number,
	inventory: {
		flowers: { [string]: number },
		fish: { [string]: number },
		furniture: { [string]: { owned: boolean, unlockedVariants: { string } } },
	},
	flowers: { FlowerInstance },
	inbox: { GiftRecord },
	outbox: { OutboxEntry },
	processedGiftIds: { ProcessedIdEntry },
	pendingGiftAcks: { PendingGiftAck },
	giftRateLog: GiftRateLog,
	memoryAlbum: { MemoryAlbumEntry },
	decor: DecorState,
	jobs: { florist: { reputation: number, dailyDayKey: string, dailyCompleted: number } },
	npcs: { [string]: { hearts: number, points: number, seenEvents: { [string]: boolean } } },
	miso: { lastFedAt: number, lastPetAt: number, mood: number },
	processedReceipts: { ProcessedIdEntry },
}

-- Kontrak M0. Profil lengkap, antrean pengiriman dan catatan transaksi tetap di server.
export type GiftNotification = { giftId: string }
export type GiftStatusUpdate = { giftId: string, status: GiftStatus }
export type ClientSnapshot = {
	revision: number,
	coins: number,
	flowers: { FlowerInstance },
	carriedFlowerId: string?, -- hanya berlaku selama sesi
	inbox: { GiftRecord },
	outbox: { { giftId: string, recipientUserId: number, status: GiftStatus } },
	memoryAlbum: { MemoryAlbumEntry },
}

export type CraftSelfRequest = { bouquet: BouquetSpec }
export type CraftGiftRequest = { bouquet: BouquetSpec, recipientUserId: number }
export type OpenGiftRequest = GiftNotification
export type FlowerRequest = { flowerId: string }
export type MoveFlowerRequest =
	{ flowerId: string, target: "Carry" | "Store" }
	| { flowerId: string, target: "Slot", slotId: string }
export type ActionResult = { ok: true } | { ok: false, message: string }
export type InitialStateResult =
	{ ok: true, state: ClientSnapshot }
	| { ok: false, message: string }

return {}
