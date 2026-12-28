--!strict

-- Simulasi murni pertumbuhan & perawatan bunga berbasis waktu nyata (os.time()).
-- Invarian wajib Liora: umur bunga baru berjalan saat hadiah pertama kali dibuka (bornAt = openedAt).

local FlowerCatalog = require("./FlowerCatalog")
local Tags = require("./Tags")
local Types = require("./Types")

type BouquetSpec = Types.BouquetSpec
type FlowerInstance = Types.FlowerInstance
type MemoryAlbumEntry = Types.MemoryAlbumEntry

local SECONDS_PER_DAY = 86400

local FlowerCare = {}

FlowerCare.SECONDS_PER_DAY = SECONDS_PER_DAY

function FlowerCare.createFromBouquet(
	id: string,
	bouquet: BouquetSpec,
	bornAt: number,
	giftId: string?,
	senderUserId: number?,
	senderName: string?
): FlowerInstance
	return {
		id = id,
		giftId = giftId,
		senderUserId = senderUserId,
		senderName = senderName,
		bouquet = bouquet,
		bornAt = bornAt,
		lastCaredAt = bornAt,
		water = 80,
		lightLevel = Tags.DefaultLightLevel,
		freshness = 100,
		dried = false,
	}
end

-- Menghitung rata-rata umur hidup & tingkat haus dari seluruh tangkai dalam buket.
function FlowerCare.getBouquetProfile(bouquet: BouquetSpec): (number, number, number)
	local count = #bouquet.speciesIds
	if count == 0 then
		return 7, 1.0, 1
	end

	local totalDays = 0
	local totalThirst = 0
	local totalLight = 0
	local valid = 0

	for _, speciesId in ipairs(bouquet.speciesIds) do
		local species = FlowerCatalog.getSpecies(speciesId)
		if species ~= nil then
			totalDays += species.days
			totalThirst += species.thirst
			totalLight += species.preferredLight
			valid += 1
		end
	end

	if valid == 0 then
		return 7, 1.0, 1
	end

	return totalDays / valid, totalThirst / valid, math.round(totalLight / valid)
end

local function bloomTime(flower: FlowerInstance): number
	return if flower.bouquet.format == "Bouquet"
		then flower.bornAt
		else flower.bornAt + SECONDS_PER_DAY / 2
end

-- Mengevaluasi kondisi bunga pada waktu nyata `nowSeconds` tanpa mengubah tabel input.
export type CareEvaluation = {
	ageDays: number,
	stage: number, -- 1 = kuncup, 2 = mekar, 3 = puncak/layu lembut
	water: number,
	freshness: number,
	needsWater: boolean,
	wilted: boolean,
}

function FlowerCare.evaluate(flower: FlowerInstance, nowSeconds: number): CareEvaluation
	local avgDays, avgThirst, preferredLight = FlowerCare.getBouquetProfile(flower.bouquet)
	local ageSeconds = math.max(0, nowSeconds - flower.bornAt)
	local ageDays = ageSeconds / SECONDS_PER_DAY

	local sinceCareDays = math.max(0, nowSeconds - flower.lastCaredAt) / SECONDS_PER_DAY
	local waterLoss = sinceCareDays * 35 * avgThirst
	local currentWater = math.clamp(flower.water - waterLoss, 0, 100)

	local naturalRatio = math.clamp(1 - (ageDays / math.max(1, avgDays)), 0, 1)
	local dehydrationPenalty = if currentWater < 25 then (25 - currentWater) * 1.2 else 0
	local lightPenalty = if math.abs(flower.lightLevel - preferredLight) >= 2 then 8 else 0

	local freshness = math.clamp(naturalRatio * 100 - dehydrationPenalty - lightPenalty, 0, 100)

	local stage = 1
	if ageDays >= avgDays * 0.65 or freshness <= 20 then
		stage = 3
	elseif nowSeconds >= bloomTime(flower) then
		stage = 2
	end

	return {
		ageDays = ageDays,
		stage = stage,
		water = currentWater,
		freshness = freshness,
		needsWater = currentWater < 45,
		wilted = freshness <= 0 or flower.dried,
	}
end

function FlowerCare.water(flower: FlowerInstance, nowSeconds: number): FlowerInstance
	local eval = FlowerCare.evaluate(flower, nowSeconds)
	local watered = table.clone(flower)
	watered.lastCaredAt = nowSeconds
	watered.water = math.clamp(eval.water + 45, 0, 100)
	-- Simpan hasil yang sama dengan yang dilihat pemain saat membuka kembali detail.
	watered.freshness = FlowerCare.evaluate(watered, nowSeconds).freshness
	return watered
end

function FlowerCare.toMemoryAlbumEntry(
	flower: FlowerInstance,
	receivedAt: number,
	driedAt: number,
	peakFreshness: number?
): MemoryAlbumEntry
	local bloomAt = bloomTime(flower)
	return {
		id = "mem_" .. flower.id,
		giftId = flower.giftId,
		senderName = flower.senderName,
		bouquet = flower.bouquet,
		receivedAt = flower.receivedAt or receivedAt,
		bornAt = flower.bornAt,
		firstBloomedAt = if bloomAt <= driedAt then bloomAt else nil,
		peakFreshness = peakFreshness or math.max(flower.freshness, 100),
		driedAt = driedAt,
	}
end

return FlowerCare
