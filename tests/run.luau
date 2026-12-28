--!strict

-- Suite pengujian otomatis berbasis Lune untuk logika simulasi murni Liora Roblox.
-- Jalankan: lune run tests/run

local process = require("@lune/process")

local FlowerCare = require("../src/shared/FlowerCare")
local FlowerCatalog = require("../src/shared/FlowerCatalog")
local GiftState = require("../src/shared/GiftState")
local Remotes = require("../src/shared/Remotes")
local Tags = require("../src/shared/Tags")
local Types = require("../src/shared/Types")
local WorldClock = require("../src/shared/WorldClock")

type ProfileData = Types.ProfileData

local passed = 0
local failed = 0

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("  [PASS] " .. name)
	else
		failed += 1
		print("  [FAIL] " .. name .. " -> " .. tostring(err))
	end
end

local function assertEq(actual: any, expected: any, label: string?)
	if actual ~= expected then
		error(
			string.format(
				"%s: expected %s, got %s",
				label or "assertEq",
				tostring(expected),
				tostring(actual)
			)
		)
	end
end

local function makeEmptyProfile(): ProfileData
	return {
		schemaVersion = 1,
		coins = 100,
		inventory = { flowers = {}, fish = {}, furniture = {} },
		flowers = {},
		inbox = {},
		outbox = {},
		processedGiftIds = {},
		pendingGiftAcks = {},
		giftRateLog = { dayKey = "", totalSent = 0, byRecipient = {} },
		memoryAlbum = {},
		decor = { v = 1, slots = {} },
		jobs = { florist = { reputation = 0, dailyDayKey = "", dailyCompleted = 0 } },
		npcs = {},
		miso = { lastFedAt = 0, lastPetAt = 0, mood = 100 },
		processedReceipts = {},
	}
end

print("Menjalankan suite pengujian Liora Roblox...")

test("FlowerCatalog memuat 12 bunga MVP dan makna 1-12 tangkai", function()
	assertEq(#FlowerCatalog.SpeciesList, 12, "jumlah bunga MVP")
	assertEq(FlowerCatalog.MAX_STEMS, 12, "maks tangkai")

	local m1 = FlowerCatalog.getStemMeaning(1)
	local m3 = FlowerCatalog.getStemMeaning(3)
	local m12 = FlowerCatalog.getStemMeaning(12)
	assert(m1 ~= nil and m1.meaning == "Terima kasih sudah hadir", "makna 1 tangkai")
	assert(m3 ~= nil and m3.meaning == "Aku bangga padamu", "makna 3 tangkai")
	assert(m12 ~= nil and m12.meaning == "Kenangan yang berharga", "makna 12 tangkai")
	assertEq(FlowerCatalog.getStemMeaning(0), nil, "0 tangkai tidak valid")
	assertEq(FlowerCatalog.getStemMeaning(13), nil, "13 tangkai tidak valid")
end)

test("FlowerCatalog menghitung harga buket dan menolak input tidak valid", function()
	local ok, total = FlowerCatalog.calculateBouquetCost(
		{ "mawar_merah", "bunga_matahari", "daisy_putih" },
		"linen",
		"cream"
	)
	assertEq(ok, true, "buket valid")
	assertEq(total, 10 + 12 + 8 + 5 + 3, "total harga")

	local badOk = FlowerCatalog.calculateBouquetCost({}, "kraft", "twine")
	assertEq(badOk, false, "buket kosong ditolak")

	local unknownOk = FlowerCatalog.calculateBouquetCost({ "bunga_palsu" }, "kraft", "twine")
	assertEq(unknownOk, false, "bunga palsu ditolak")
end)

test("WorldClock menjalankan siklus 36 menit dan 7 fase pencahayaan", function()
	assertEq(WorldClock.SECONDS_PER_VILLAGE_DAY, 2160, "36 menit per hari desa")

	-- 1 jam desa = 90 detik nyata
	local dawn = WorldClock.getSnapshot(6 * 90, 0)
	assertEq(dawn.phase, "Dawn", "jam 06:00 adalah Dawn")
	assertEq(dawn.nextPhase, "Morning", "fase berikutnya Morning")
	assertEq(dawn.isNight, false, "Dawn bukan malam")

	local golden = WorldClock.getSnapshot(18 * 90, 0)
	assertEq(golden.phase, "GoldenHour", "jam 18:00 adalah GoldenHour")

	local evening = WorldClock.getSnapshot(20 * 90, 0)
	assertEq(evening.phase, "Evening", "jam 20:00 adalah Evening")
	assertEq(evening.isNight, true, "Evening adalah malam")

	local late = WorldClock.getSnapshot(1 * 90, 0)
	assertEq(late.phase, "LateNight", "jam 01:00 adalah LateNight")
	assertEq(late.isNight, true, "LateNight adalah malam")
end)

test("Invarian umur bunga: hadiah yang dibuka 3 hari kemudian tetap mulai hari ke-1", function()
	local profile = makeEmptyProfile()
	local monday = 1700000000
	local thursday = monday + 3 * FlowerCare.SECONDS_PER_DAY

	local received = GiftState.receiveGift(profile, {
		giftId = "gift_001",
		senderUserId = 101,
		senderName = "Alya",
		recipientUserId = 202,
		bouquet = {
			speciesIds = { "mawar_merah", "tulip_merah_muda", "daisy_putih" },
			format = "Bouquet",
			wrapId = "kraft",
			ribbonId = "twine",
		},
		sentAt = monday,
		status = "Queued",
	}, monday + 10)

	assertEq(received, true, "hadiah diterima ke inbox")
	assertEq(#profile.inbox, 1, "jumlah inbox")

	local opened, flower = GiftState.openGift(profile, "gift_001", thursday)
	assertEq(opened, true, "hadiah berhasil dibuka")
	assert(flower ~= nil, "flower instance terbuat")
	assertEq(flower.receivedAt, monday + 10, "waktu masuk inbox dipertahankan")
	assertEq(flower.bornAt, thursday, "bornAt harus sama dengan openedAt")

	local evalOnOpen = FlowerCare.evaluate(flower, thursday)
	assertEq(evalOnOpen.stage, 2, "buket siap mekar saat dibuka")
	assertEq(evalOnOpen.ageDays, 0, "umur hari ke-0 saat baru dibuka")
	assertEq(evalOnOpen.freshness, 100, "kesegaran penuh saat baru dibuka")
	assertEq(evalOnOpen.wilted, false, "tidak boleh layu sebelum dibuka")
end)

test("GiftState menegakkan aturan retry (Pending saja) dan batas anti-spam harian", function()
	local now = 1700000000
	local outbox = GiftState.createPendingOutbox("g_retry", 202, {
		speciesIds = { "daisy_putih" },
		format = "Bouquet",
		wrapId = "kraft",
		ribbonId = "twine",
	}, now)

	assertEq(GiftState.shouldRetryOutbox(outbox), true, "Pending boleh retry")
	local queued = GiftState.transitionOutbox(outbox, "Queued", now + 1)
	assertEq(GiftState.shouldRetryOutbox(queued), false, "Queued dilarang retry otomatis")
	assertEq(queued.attempts, 1, "attempts bertambah saat masuk Queued")

	-- Uji batas 3 hadiah per penerima/hari
	local log = { dayKey = "", totalSent = 0, byRecipient = {} }
	for _ = 1, 3 do
		local ok = GiftState.canSendGift(log, 202, now)
		assertEq(ok, true, "kirim ke-1..3 diizinkan")
		log = GiftState.recordSendAttempt(log, 202, now)
	end
	local fourthOk = GiftState.canSendGift(log, 202, now)
	assertEq(fourthOk, false, "kirim ke-4 ke penerima sama ditolak")

	-- Hari berikutnya reset otomatis
	local nextDayOk = GiftState.canSendGift(log, 202, now + 86400)
	assertEq(nextDayOk, true, "hari UTC berikutnya diizinkan lagi")
end)

test("GiftState deduplikasi tetap aman meski giftId tergusur dari buffer 256", function()
	local profile = makeEmptyProfile()
	local now = 1700000000
	local sampleGift: Types.GiftRecord = {
		giftId = "gift_old_001",
		senderUserId = 101,
		senderName = "Alya",
		recipientUserId = 202,
		bouquet = {
			speciesIds = { "mawar_persik" },
			format = "Bouquet" :: Types.FlowerFormat,
			wrapId = "kraft",
			ribbonId = "twine",
		},
		sentAt = now,
		status = "Queued" :: Types.GiftStatus,
	}

	assertEq(GiftState.receiveGift(profile, sampleGift, now), true, "terima pertama sukses")

	-- Isi buffer hingga lebih dari 256 entri baru untuk menggusur gift_old_001 dari processedGiftIds
	for i = 1, GiftState.MAX_PROCESSED_GIFT_IDS + 10 do
		GiftState.recordProcessedId(profile.processedGiftIds, "other_" .. tostring(i), now + i)
	end
	assertEq(#profile.processedGiftIds, GiftState.MAX_PROCESSED_GIFT_IDS, "buffer terbatas 256")

	-- Tetap terdeteksi duplikat karena ada di inbox
	assertEq(
		GiftState.receiveGift(profile, sampleGift, now + 500),
		false,
		"duplikat di inbox ditolak"
	)

	-- Setelah dibuka dan disimpan ke Memory Album, tetap terdeteksi duplikat
	local opened, flower = GiftState.openGift(profile, "gift_old_001", now + 600)
	assertEq(opened, true, "dibuka")
	assert(flower ~= nil, "bunga ada")
	assertEq(GiftState.receiveGift(profile, sampleGift, now + 700), false, "duplikat saat dirawat")
	table.clear(profile.flowers)
	table.insert(profile.memoryAlbum, FlowerCare.toMemoryAlbumEntry(flower, now, now + 900, 100))
	assertEq(
		GiftState.receiveGift(profile, sampleGift, now + 1000),
		false,
		"duplikat di Memory Album tetap ditolak"
	)
end)

test("Kontrak Tags dan Remotes lengkap dan konsisten", function()
	assertEq(Tags.Names.NPC, "LioraNPC", "tag NPC")
	assertEq(Tags.Names.Door, "LioraDoor", "tag Door")
	assertEq(Tags.LightingPresetFolderName, "LioraPresets", "folder Lighting presets")
	assert(Tags.Schemas[Tags.Names.DecorationSlot] ~= nil, "skema DecorationSlot ada")
	assertEq(Remotes.FolderName, "LioraRemotes", "folder Remotes")
	assert(Remotes.Functions.CraftAndSendBouquet ~= nil, "remote kirim buket ada")
	for _, tag in pairs(Tags.Names :: { [string]: string }) do
		assertEq(Tags.Schemas[tag].tag, tag)
	end
	assertEq(Remotes.Functions.MoveFlower, "MoveFlower")
	assertEq(Remotes.Attributes.WorldClockEpoch, "WorldClockEpoch")
end)

test("Katalog memvalidasi input remote dan hanya menyalin pilihan katalog", function()
	local input: any = {
		format = "Bouquet",
		speciesIds = { "mawar_merah", "daisy_putih", "mawar_merah" },
		wrapId = "kraft",
		ribbonId = "twine",
		price = -1,
	}
	local spec, price = FlowerCatalog.quoteBouquet(input)
	assert(spec and (spec :: any).price == nil)
	assertEq(price, 28)
	input.speciesIds[2] = "mawar_merah"
	assertEq(spec.speciesIds[2], "daisy_putih")
	assertEq(FlowerCatalog.quoteBouquet(false), nil)
	input.format = "bebas"
	assertEq(FlowerCatalog.quoteBouquet(input), nil)
	input.format = "PotBud"
	input.speciesIds = table.create(12, "daisy_putih")
	assert(FlowerCatalog.quoteBouquet(input) ~= nil)
	for _, bad in ipairs({
		false,
		"mawar_merah",
		{ true },
		{ "daisy_putih", [3] = "mawar_merah" },
		{ "mawar_merah", extra = 1 },
		table.create(13, "daisy_putih"),
	}) do
		input.speciesIds = bad
		assertEq(FlowerCatalog.quoteBouquet(input), nil)
	end
end)

test("Transisi tujuh fase tepat di batas jam dan kontinu melewati tengah malam", function()
	local phases =
		{ "Dawn", "Morning", "Midday", "Afternoon", "GoldenHour", "Evening", "LateNight" }
	local epoch = 1700000000
	assertEq(#WorldClock.Phases, #phases)
	for index, hour in ipairs({ 5, 7, 11, 15, 17, 19, 23 }) do
		local snapshot = WorldClock.getSnapshot(epoch + hour * 90, epoch)
		assertEq(snapshot.phase, phases[index])
		assertEq(snapshot.nextPhase, phases[index % #phases + 1])
		assertEq(snapshot.alpha, 0)
	end
	local midnight = WorldClock.getSnapshot(epoch + 2160, epoch)
	assertEq(midnight.alpha, 1 / 6)
	assertEq(midnight.nextPhase, "Dawn")
	assert(WorldClock.getSnapshot(epoch - 0.1, epoch).alpha < midnight.alpha)
end)

test("Kuncup, penyiraman dan riwayat mekar mempertahankan data penempatan", function()
	local bornAt = 1700000000
	local flower = FlowerCare.createFromBouquet("a", {
		format = "VaseBud",
		wrapId = "kraft",
		ribbonId = "twine",
		speciesIds = { "daisy_putih" },
	}, bornAt)
	flower.slotId = "jendela"
	flower.receivedAt = bornAt - 100
	local bloom = bornAt + 43200
	assertEq(FlowerCare.evaluate(flower, bloom - 1).stage, 1)
	assertEq(FlowerCare.evaluate(flower, bloom).stage, 2)
	assertEq(FlowerCare.toMemoryAlbumEntry(flower, bornAt, bloom - 1).firstBloomedAt, nil)
	local watered = FlowerCare.water(flower, bloom)
	assertEq(watered.slotId, "jendela")
	assertEq(watered.freshness, FlowerCare.evaluate(watered, bloom).freshness)
	assertEq(flower.lastCaredAt, bornAt)
	local entry = FlowerCare.toMemoryAlbumEntry(watered, bornAt, bloom + 1)
	assertEq(entry.receivedAt, bornAt - 100)
	assertEq(entry.firstBloomedAt, bloom)
end)

local testClient = require("./Client")
local testStudio = require("./Studio")
testStudio(test)
local testServer = require("./Server")
local createHarness = testServer(test)
testClient(test, createHarness)

print(string.format("Selesai: %d lulus, %d gagal.", passed, failed))
if failed > 0 then
	process.exit(1)
end
