--!strict

-- Mesin status murni untuk transaksi hadiah offline & lintas server (ProfileStore:MessageAsync).
-- Menjamin:
-- 1. Batas anti-spam (3 hadiah per penerima/hari, maks 20 hadiah keluar/hari).
-- 2. Retry otomatis HANYA untuk status Pending, tidak pernah untuk Queued.
-- 3. Deduplikasi aman lewat ring buffer 256 processedGiftIds + cek silang inbox, bunga aktif & memoryAlbum.
-- 4. Umur bunga (bornAt) selalu dimulai pada openedAt saat hadiah dibuka.

local FlowerCare = require("./FlowerCare")
local Types = require("./Types")

type BouquetSpec = Types.BouquetSpec
type FlowerInstance = Types.FlowerInstance
type GiftRateLog = Types.GiftRateLog
type GiftRecord = Types.GiftRecord
type GiftStatus = Types.GiftStatus
type MemoryAlbumEntry = Types.MemoryAlbumEntry
type OutboxEntry = Types.OutboxEntry
type ProcessedIdEntry = Types.ProcessedIdEntry
type ProfileData = Types.ProfileData

local MAX_PROCESSED_GIFT_IDS = 256
local MAX_GIFTS_PER_RECIPIENT_PER_DAY = 3
local MAX_GIFTS_TOTAL_PER_DAY = 20

local GiftState = {}

GiftState.MAX_PROCESSED_GIFT_IDS = MAX_PROCESSED_GIFT_IDS
GiftState.MAX_GIFTS_PER_RECIPIENT_PER_DAY = MAX_GIFTS_PER_RECIPIENT_PER_DAY
GiftState.MAX_GIFTS_TOTAL_PER_DAY = MAX_GIFTS_TOTAL_PER_DAY

function GiftState.getUtcDayKey(nowSeconds: number): string
	local dayNumber = math.floor(nowSeconds / 86400)
	return tostring(dayNumber)
end

function GiftState.canSendGift(
	rateLog: GiftRateLog,
	recipientUserId: number,
	nowSeconds: number
): (boolean, string?)
	local dayKey = GiftState.getUtcDayKey(nowSeconds)
	if rateLog.dayKey ~= dayKey then
		return true, nil
	end

	if rateLog.totalSent >= MAX_GIFTS_TOTAL_PER_DAY then
		return false, "Batas pengiriman harian (20 hadiah) sudah tercapai."
	end

	local recipientKey = tostring(recipientUserId)
	local toRecipient = rateLog.byRecipient[recipientKey] or 0
	if toRecipient >= MAX_GIFTS_PER_RECIPIENT_PER_DAY then
		return false, "Kamu sudah mengirim 3 hadiah ke pemain ini hari ini."
	end

	return true, nil
end

function GiftState.recordSendAttempt(
	rateLog: GiftRateLog,
	recipientUserId: number,
	nowSeconds: number
): GiftRateLog
	local dayKey = GiftState.getUtcDayKey(nowSeconds)
	local byRecipient: { [string]: number } = {}
	local totalSent = 0

	if rateLog.dayKey == dayKey then
		totalSent = rateLog.totalSent
		for k, v in pairs(rateLog.byRecipient) do
			byRecipient[k] = v
		end
	end

	local recipientKey = tostring(recipientUserId)
	byRecipient[recipientKey] = (byRecipient[recipientKey] or 0) + 1

	return {
		dayKey = dayKey,
		totalSent = totalSent + 1,
		byRecipient = byRecipient,
	}
end

function GiftState.createPendingOutbox(
	giftId: string,
	recipientUserId: number,
	bouquet: BouquetSpec,
	nowSeconds: number
): OutboxEntry
	return {
		giftId = giftId,
		recipientUserId = recipientUserId,
		bouquet = bouquet,
		createdAt = nowSeconds,
		updatedAt = nowSeconds,
		status = "Pending",
		attempts = 0,
	}
end

-- Aturan wajib SPEC.md §4: hanya status Pending yang boleh dicoba ulang otomatis.
-- Status Queued tidak pernah dikirim ulang agar tidak membanjiri antrean 1.000 pesan ProfileStore.
function GiftState.shouldRetryOutbox(entry: OutboxEntry): boolean
	return entry.status == "Pending"
end

function GiftState.transitionOutbox(
	entry: OutboxEntry,
	nextStatus: GiftStatus,
	nowSeconds: number
): OutboxEntry
	local order: { [GiftStatus]: number } = {
		Pending = 1,
		Queued = 2,
		Delivered = 3,
		Opened = 4,
	}

	local currentRank = order[entry.status]
	local nextRank = order[nextStatus]
	if nextRank < currentRank then
		return entry
	end

	return {
		giftId = entry.giftId,
		recipientUserId = entry.recipientUserId,
		bouquet = entry.bouquet,
		createdAt = entry.createdAt,
		updatedAt = nowSeconds,
		status = nextStatus,
		attempts = if nextStatus == "Queued" and entry.status == "Pending"
			then entry.attempts + 1
			else entry.attempts,
	}
end

-- Cek duplikasi di 4 tempat: ring buffer 256 terakhir + inbox + memoryAlbum + bunga aktif.
function GiftState.isDuplicateGift(profile: ProfileData, giftId: string): boolean
	for _, item in ipairs(profile.processedGiftIds) do
		if item.id == giftId then
			return true
		end
	end

	for _, gift in ipairs(profile.inbox) do
		if gift.giftId == giftId then
			return true
		end
	end

	for _, flower in ipairs(profile.flowers) do
		if flower.giftId == giftId then
			return true
		end
	end

	for _, mem in ipairs(profile.memoryAlbum) do
		if mem.giftId == giftId then
			return true
		end
	end

	return false
end

function GiftState.recordProcessedId(
	list: { ProcessedIdEntry },
	giftId: string,
	nowSeconds: number
): ()
	table.insert(list, { id = giftId, at = nowSeconds })
	while #list > MAX_PROCESSED_GIFT_IDS do
		table.remove(list, 1)
	end
end

-- Menerima hadiah dari Profile:MessageHandler ke inbox penerima (belum dibuka).
-- Mengembalikan true bila hadiah baru disimpan, false bila duplikat.
function GiftState.receiveGift(
	profile: ProfileData,
	incoming: GiftRecord,
	deliveredAt: number
): boolean
	if GiftState.isDuplicateGift(profile, incoming.giftId) then
		return false
	end

	local stored: GiftRecord = {
		giftId = incoming.giftId,
		senderUserId = incoming.senderUserId,
		senderName = incoming.senderName,
		recipientUserId = incoming.recipientUserId,
		bouquet = incoming.bouquet,
		sentAt = incoming.sentAt,
		deliveredAt = deliveredAt,
		openedAt = nil,
		status = "Delivered",
	}

	table.insert(profile.inbox, stored)
	GiftState.recordProcessedId(profile.processedGiftIds, incoming.giftId, deliveredAt)
	return true
end

-- Membuka hadiah dari inbox penerima -> menjadi bunga aktif dengan bornAt = openedAt.
function GiftState.openGift(
	profile: ProfileData,
	giftId: string,
	openedAt: number
): (boolean, FlowerInstance?, string?)
	local targetIndex: number? = nil
	local targetGift: GiftRecord? = nil

	for i, gift in ipairs(profile.inbox) do
		if gift.giftId == giftId then
			targetIndex = i
			targetGift = gift
			break
		end
	end

	if targetIndex == nil or targetGift == nil then
		return false, nil, "Hadiah tidak ditemukan di kotak masuk."
	end

	table.remove(profile.inbox, targetIndex)

	local flower = FlowerCare.createFromBouquet(
		"flw_" .. targetGift.giftId,
		targetGift.bouquet,
		openedAt, -- INVARIAN WAJIB: umur bunga baru mulai saat hadiah dibuka
		targetGift.giftId,
		targetGift.senderUserId,
		targetGift.senderName
	)

	flower.receivedAt = targetGift.deliveredAt
	table.insert(profile.flowers, flower)
	return true, flower, nil
end

return GiftState
