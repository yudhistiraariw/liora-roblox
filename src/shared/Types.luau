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
	speciesIds: { string },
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

export type ProfileData = {
	schemaVersion: number,
	coins: number,
	flowers: { FlowerInstance },
	inbox: { GiftRecord },
	outbox: { OutboxEntry },
	processedGiftIds: { ProcessedIdEntry },
	giftRateLog: GiftRateLog,
	memoryAlbum: { MemoryAlbumEntry },
	decor: DecorState,
	processedReceipts: { ProcessedIdEntry },
}

return {}
