--!strict

-- Skema profil pemain v1, rekonsiliasi data tersimpan, dan proyeksi snapshot privat client.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)

type ClientSnapshot = Types.ClientSnapshot
type FlowerInstance = Types.FlowerInstance
type GiftRecord = Types.GiftRecord
type MemoryAlbumEntry = Types.MemoryAlbumEntry
type ProfileData = Types.ProfileData

local ProfileSchema = {}

ProfileSchema.SCHEMA_VERSION = 1
ProfileSchema.STARTING_COINS = 100
ProfileSchema.PROFILE_KEY_PREFIX = "player_"

function ProfileSchema.profileKey(userId: number): string
	return ProfileSchema.PROFILE_KEY_PREFIX .. tostring(userId)
end

function ProfileSchema.createDefault(): ProfileData
	return {
		schemaVersion = ProfileSchema.SCHEMA_VERSION,
		coins = ProfileSchema.STARTING_COINS,
		inventory = {
			flowers = {},
			fish = {},
			furniture = {},
		},
		flowers = {},
		inbox = {},
		outbox = {},
		processedGiftIds = {},
		pendingGiftAcks = {},
		giftRateLog = {
			dayKey = "",
			totalSent = 0,
			byRecipient = {},
		},
		memoryAlbum = {},
		decor = {
			v = 1,
			slots = {},
		},
		jobs = {
			florist = {
				reputation = 0,
				dailyDayKey = "",
				dailyCompleted = 0,
			},
		},
		npcs = {},
		miso = {
			lastFedAt = 0,
			lastPetAt = 0,
			mood = 100,
		},
		processedReceipts = {},
	}
end

-- Memastikan seluruh field wajib tersedia pada save lama atau parsial tanpa menghapus data ada.
function ProfileSchema.reconcile(raw: any): ProfileData
	local defaults = ProfileSchema.createDefault()
	if type(raw) ~= "table" then
		return defaults
	end

	local data = raw :: { [string]: any }
	if type(data.schemaVersion) ~= "number" then
		data.schemaVersion = defaults.schemaVersion
	end
	if type(data.coins) ~= "number" or data.coins < 0 then
		data.coins = defaults.coins
	end

	if type(data.inventory) ~= "table" then
		data.inventory = defaults.inventory
	else
		if type(data.inventory.flowers) ~= "table" then
			data.inventory.flowers = {}
		end
		if type(data.inventory.fish) ~= "table" then
			data.inventory.fish = {}
		end
		if type(data.inventory.furniture) ~= "table" then
			data.inventory.furniture = {}
		end
	end

	if type(data.flowers) ~= "table" then
		data.flowers = {}
	end
	if type(data.inbox) ~= "table" then
		data.inbox = {}
	end
	if type(data.outbox) ~= "table" then
		data.outbox = {}
	end
	if type(data.processedGiftIds) ~= "table" then
		data.processedGiftIds = {}
	end
	if type(data.pendingGiftAcks) ~= "table" then
		data.pendingGiftAcks = {}
	end

	if type(data.giftRateLog) ~= "table" then
		data.giftRateLog = defaults.giftRateLog
	else
		if type(data.giftRateLog.dayKey) ~= "string" then
			data.giftRateLog.dayKey = ""
		end
		if type(data.giftRateLog.totalSent) ~= "number" then
			data.giftRateLog.totalSent = 0
		end
		if type(data.giftRateLog.byRecipient) ~= "table" then
			data.giftRateLog.byRecipient = {}
		end
	end

	if type(data.memoryAlbum) ~= "table" then
		data.memoryAlbum = {}
	end

	if type(data.decor) ~= "table" then
		data.decor = defaults.decor
	else
		if type(data.decor.v) ~= "number" then
			data.decor.v = 1
		end
		if type(data.decor.slots) ~= "table" then
			data.decor.slots = {}
		end
	end

	if type(data.jobs) ~= "table" then
		data.jobs = defaults.jobs
	elseif type(data.jobs.florist) ~= "table" then
		data.jobs.florist = defaults.jobs.florist
	else
		if type(data.jobs.florist.reputation) ~= "number" then
			data.jobs.florist.reputation = 0
		end
		if type(data.jobs.florist.dailyDayKey) ~= "string" then
			data.jobs.florist.dailyDayKey = ""
		end
		if type(data.jobs.florist.dailyCompleted) ~= "number" then
			data.jobs.florist.dailyCompleted = 0
		end
	end

	if type(data.npcs) ~= "table" then
		data.npcs = {}
	end
	if type(data.miso) ~= "table" then
		data.miso = defaults.miso
	end
	if type(data.processedReceipts) ~= "table" then
		data.processedReceipts = {}
	end

	return data :: ProfileData
end

local function cloneBouquet(bouquet: Types.BouquetSpec): Types.BouquetSpec
	return {
		format = bouquet.format,
		speciesIds = table.clone(bouquet.speciesIds),
		wrapId = bouquet.wrapId,
		ribbonId = bouquet.ribbonId,
	}
end

-- Proyeksi privat untuk pemilik sesi. Data internal (attempts, giftRateLog, processedGiftIds,
-- processedReceipts) tetap berada di server.
function ProfileSchema.projectClientSnapshot(
	profile: ProfileData,
	revision: number,
	carriedFlowerId: string?
): ClientSnapshot
	local flowers: { FlowerInstance } = table.create(#profile.flowers)
	for i, flower in ipairs(profile.flowers) do
		local copy = table.clone(flower)
		copy.bouquet = cloneBouquet(flower.bouquet)
		flowers[i] = copy
	end

	local inbox: { GiftRecord } = table.create(#profile.inbox)
	for i, gift in ipairs(profile.inbox) do
		local copy = table.clone(gift)
		copy.bouquet = cloneBouquet(gift.bouquet)
		inbox[i] = copy
	end

	local outbox: { { giftId: string, recipientUserId: number, status: Types.GiftStatus } } =
		table.create(#profile.outbox)
	for i, entry in ipairs(profile.outbox) do
		outbox[i] = {
			giftId = entry.giftId,
			recipientUserId = entry.recipientUserId,
			status = entry.status,
		}
	end

	local memoryAlbum: { MemoryAlbumEntry } = table.create(#profile.memoryAlbum)
	for i, entry in ipairs(profile.memoryAlbum) do
		local copy = table.clone(entry)
		copy.bouquet = cloneBouquet(entry.bouquet)
		memoryAlbum[i] = copy
	end

	return {
		revision = revision,
		coins = profile.coins,
		flowers = flowers,
		carriedFlowerId = carriedFlowerId,
		inbox = inbox,
		outbox = outbox,
		memoryAlbum = memoryAlbum,
	}
end

return ProfileSchema
