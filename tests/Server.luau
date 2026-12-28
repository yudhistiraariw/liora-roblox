--!strict

-- Pengujian integrasi server M0 di Lune dengan Mock ProfileStore (antrean GlobalUpdates,
-- pembersihan atomik pada Save, OnAfterSave, hadiah offline, retry, MoveFlower, dan privasi).

local fs = require("@lune/fs")
local luau = require("@lune/luau")

local FlowerCare = require("../src/shared/FlowerCare")
local FlowerCatalog = require("../src/shared/FlowerCatalog")
local GiftState = require("../src/shared/GiftState")
local Remotes = require("../src/shared/Remotes")
local Tags = require("../src/shared/Tags")
local Types = require("../src/shared/Types")

local sharedModules: { [string]: any } = {
	FlowerCare = FlowerCare,
	FlowerCatalog = FlowerCatalog,
	GiftState = GiftState,
	Remotes = Remotes,
	Tags = Tags,
	Types = Types,
}

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy: { [any]: any } = {}
	for k, v in pairs(value) do
		copy[k] = deepCopy(v)
	end
	return copy
end

local function loadServerModule(path: string, siblingModules: { [string]: any }): any
	local function child(_, name: string)
		return name
	end
	local env = {
		game = {
			GetService = function(_, serviceName: string)
				if serviceName == "ReplicatedStorage" then
					return {
						WaitForChild = function(_, name: string)
							assert(name == "Shared", "Expected Shared folder")
							return { WaitForChild = child }
						end,
					}
				end
				error("Unexpected service in pure server test: " .. tostring(serviceName))
			end,
		},
		script = {
			Parent = { WaitForChild = child },
		},
		require = function(name: string)
			if sharedModules[name] ~= nil then
				return sharedModules[name]
			end
			if siblingModules[name] ~= nil then
				return siblingModules[name]
			end
			error("Unexpected require: " .. tostring(name))
		end,
		ipairs = ipairs,
		pairs = pairs,
		type = type,
		tostring = tostring,
		table = table,
		string = string,
		math = math,
		task = {
			spawn = function(fn: (...any) -> (), ...: any)
				fn(...)
			end,
		},
	}
	local chunk = luau.load(fs.readFile(path), { environment = env })
	return chunk()
end

local ProfileSchema = loadServerModule("src/server/ProfileSchema.luau", {})
local ServerCore = loadServerModule("src/server/ServerCore.luau", {
	ProfileSchema = ProfileSchema,
})

local function createSignal()
	local listeners: { (...any) -> () } = {}
	return {
		Connect = function(_, fn: (...any) -> ())
			table.insert(listeners, fn)
			return {
				Disconnect = function()
					for i, item in ipairs(listeners) do
						if item == fn then
							table.remove(listeners, i)
							break
						end
					end
				end,
			}
		end,
		fire = function(...: any)
			for _, fn in ipairs(table.clone(listeners)) do
				fn(...)
			end
		end,
	}
end

-- Mock ProfileStore yang meniru sifat kunci ProfileStore.luau:
-- 1. GlobalUpdates disimpan per profileKey hingga dibersihkan lewat processed() + Save().
-- 2. Save() menyalin Data ke LastSavedData lalu memicu OnAfterSave(LastSavedData).
-- 3. MessageAsync() langsung membangunkan sesi aktif jika online, atau mengantre jika offline.
local function createMockStore()
	local persistedData: { [string]: any } = {}
	local globalQueues: { [string]: { { index: number, data: any } } } = {}
	local nextMsgIndex = 0
	local activeProfiles: { [string]: any } = {}
	local store = {
		failMessageAsync = false,
		messageAsyncCalls = 0,
	}

	local function deliverQueued(key: string, profile: any)
		local queue = globalQueues[key]
		if queue == nil then
			return
		end
		for _, item in ipairs(table.clone(queue)) do
			if not profile._locked[item.index] then
				for _, handler in ipairs(profile._handlers) do
					local handled = false
					handler(deepCopy(item.data), function()
						handled = true
						profile._locked[item.index] = true
					end)
					if handled then
						break
					end
				end
			end
		end
	end

	function store:StartSessionAsync(key: string)
		local data = if persistedData[key] ~= nil
			then deepCopy(persistedData[key])
			else ProfileSchema.createDefault()
		persistedData[key] = deepCopy(data)

		local onAfterSave = createSignal()
		local onSessionEnd = createSignal()

		local profile = {
			Data = data,
			LastSavedData = deepCopy(data),
			_active = true,
			_handlers = {} :: { (any, () -> ()) -> () },
			_locked = {} :: { [number]: boolean },
			OnAfterSave = onAfterSave,
			OnSessionEnd = onSessionEnd,
		}

		function profile:IsActive(): boolean
			return self._active
		end

		function profile:AddUserId(_userId: number) end

		function profile:Reconcile()
			self.Data = ProfileSchema.reconcile(self.Data)
		end

		function profile:Save()
			if not self._active then
				return
			end
			-- Hapus pesan yang sudah ditandai processed() dalam penulisan atomik yang sama.
			local queue = globalQueues[key]
			if queue ~= nil then
				local i = 1
				while i <= #queue do
					if self._locked[queue[i].index] then
						table.remove(queue, i)
					else
						i += 1
					end
				end
			end

			local saved = deepCopy(self.Data)
			persistedData[key] = saved
			self.LastSavedData = deepCopy(saved)
			onAfterSave.fire(self.LastSavedData)
		end

		function profile:EndSession()
			if not self._active then
				return
			end
			self:Save()
			self._active = false
			activeProfiles[key] = nil
			onSessionEnd.fire()
		end

		function profile:MessageHandler(fn: (any, () -> ()) -> ())
			table.insert(self._handlers, fn)
			deliverQueued(key, self)
		end

		activeProfiles[key] = profile
		return profile
	end

	function store:MessageAsync(key: string, message: any): boolean
		store.messageAsyncCalls += 1
		if store.failMessageAsync then
			return false
		end
		if globalQueues[key] == nil then
			globalQueues[key] = {}
		end
		nextMsgIndex += 1
		table.insert(globalQueues[key], {
			index = nextMsgIndex,
			data = deepCopy(message),
		})
		local active = activeProfiles[key]
		if active ~= nil and active:IsActive() then
			deliverQueued(key, active)
		end
		return true
	end

	return store
end

local function createHarness(options: {
	allowStudioTestIds: boolean?,
	validateRecipientUserId: ((number) -> boolean)?,
	canSendToRecipient: ((number, number) -> (boolean, string?))?,
	readCooldownSeconds: number?,
	spawn: ((() -> ()) -> ())?,
}?)
	local store = createMockStore()
	local nowTime = 1700000000
	local clockTime = 100
	local idCounter = 0

	local nearFlorist: { [number]: boolean } = {}
	local slotMap: { [string]: { owner: number, lightLevel: number, inRange: boolean } } = {}
	local movedEvents: { { userId: number, flowerId: string?, target: string, slotId: string? } } =
		{}
	local snapshots: { [number]: { Types.ClientSnapshot } } = {}
	local giftReceived: { [number]: { Types.GiftNotification } } = {}
	local giftStatusUpdates: { [number]: { Types.GiftStatusUpdate } } = {}

	local core = ServerCore.new({
		store = store,
		world = {
			isNearFlorist = function(userId: number)
				return nearFlorist[userId] == true
			end,
			getFlowerSlot = function(userId: number, slotId: string)
				local slot = slotMap[slotId]
				if slot == nil then
					return { exists = false, isOwner = false, inRange = false, lightLevel = 1 }
				end
				return {
					exists = true,
					isOwner = slot.owner == userId,
					inRange = slot.inRange,
					lightLevel = slot.lightLevel,
				}
			end,
			onFlowerMoved = function(userId, flower, target, slotId)
				table.insert(movedEvents, {
					userId = userId,
					flowerId = if flower ~= nil then flower.id else nil,
					target = target,
					slotId = slotId,
				})
			end,
			onPlayerLeaving = function() end,
		},
		notify = {
			pushSnapshot = function(userId, snapshot)
				if snapshots[userId] == nil then
					snapshots[userId] = {}
				end
				table.insert(snapshots[userId], snapshot)
			end,
			notifyGiftReceived = function(userId, payload)
				if giftReceived[userId] == nil then
					giftReceived[userId] = {}
				end
				table.insert(giftReceived[userId], payload)
			end,
			notifyGiftStatusUpdated = function(userId, payload)
				if giftStatusUpdates[userId] == nil then
					giftStatusUpdates[userId] = {}
				end
				table.insert(giftStatusUpdates[userId], payload)
			end,
		},
		now = function()
			return nowTime
		end,
		clock = function()
			return clockTime
		end,
		generateId = function(prefix: string)
			idCounter += 1
			return prefix .. "_" .. tostring(idCounter)
		end,
		validateRecipientUserId = if options ~= nil then options.validateRecipientUserId else nil,
		canSendToRecipient = if options ~= nil then options.canSendToRecipient else nil,
		allowStudioTestIds = if options ~= nil then options.allowStudioTestIds else false,
		actionCooldownSeconds = 0.2,
		readCooldownSeconds = if options ~= nil then options.readCooldownSeconds else 0,
		spawn = if options ~= nil and options.spawn ~= nil
			then options.spawn
			else function(fn: () -> ())
				fn()
			end,
	})

	return {
		core = core,
		store = store,
		nearFlorist = nearFlorist,
		slotMap = slotMap,
		movedEvents = movedEvents,
		snapshots = snapshots,
		giftReceived = giftReceived,
		giftStatusUpdates = giftStatusUpdates,
		setNow = function(t: number)
			nowTime = t
		end,
		stepClock = function(dt: number)
			clockTime += dt
		end,
	}
end

local sampleBouquet: Types.BouquetSpec = {
	format = "Bouquet",
	speciesIds = { "mawar_merah", "tulip_merah_muda", "daisy_putih" }, -- 10 + 10 + 8 = 28
	wrapId = "kraft", -- 0
	ribbonId = "twine", -- 0
}

return function(test: (string, () -> ()) -> ())
	test("Server memvalidasi jarak florist, koin, dan menyaring snapshot privat", function()
		local h = createHarness()
		assert(h.core.onPlayerAdded(101, "Alya"))

		local initRes = h.core.getInitialState(101)
		assert(initRes.ok == true and initRes.state.coins == 100)
		assert((initRes.state :: any).processedGiftIds == nil, "processedGiftIds tidak bocor")
		assert((initRes.state :: any).giftRateLog == nil, "giftRateLog tidak bocor")

		-- Jauh dari Toko Bunga ditolak tanpa memotong koin
		local farRes = h.core.craftSelfBouquet(101, { bouquet = sampleBouquet })
		assert(farRes.ok == false)
		h.stepClock(1)

		-- Dekat Toko Bunga berhasil, koin berkurang 28, revision naik
		h.nearFlorist[101] = true
		local okRes = h.core.craftSelfBouquet(101, { bouquet = sampleBouquet })
		assert(okRes.ok == true)

		local after = h.core.getInitialState(101)
		assert(after.ok == true)
		assert(after.state.coins == 72)
		assert(#after.state.flowers == 1)
		assert(after.state.revision == 1)
		assert(h.snapshots[101][1].revision == 1)
	end)

	test(
		"Hadiah offline penuh: Pending -> Queued -> Delivered -> Opened dengan bornAt = openedAt",
		function()
			local h = createHarness()
			local monday = 1700000000
			local thursday = monday + 3 * FlowerCare.SECONDS_PER_DAY
			h.setNow(monday)

			assert(h.core.onPlayerAdded(101, "Alya"))
			h.nearFlorist[101] = true

			-- Alya mengirim hadiah saat Budi (202) sedang offline
			local sendRes = h.core.craftAndSendBouquet(101, {
				bouquet = sampleBouquet,
				recipientUserId = 202,
			})
			assert(sendRes.ok == true)

			local alyaAfterSend = h.core.getInitialState(101)
			assert(alyaAfterSend.ok == true)
			assert(alyaAfterSend.state.coins == 72)
			assert(#alyaAfterSend.state.outbox == 1)
			assert(alyaAfterSend.state.outbox[1].status == "Queued")
			assert((alyaAfterSend.state.outbox[1] :: any).attempts == nil, "attempts tidak bocor")

			-- Tiga hari kemudian (Kamis), Budi login
			h.setNow(thursday)
			assert(h.core.onPlayerAdded(202, "Budi"))

			local budiInit = h.core.getInitialState(202)
			assert(budiInit.ok == true and #budiInit.state.inbox == 1)
			assert(#h.giftReceived[202] == 1)
			local giftId = budiInit.state.inbox[1].giftId

			-- Karena OnAfterSave Budi sudah mengirim ack Delivered, outbox Alya naik ke Delivered
			local alyaAfterDeliver = h.core.getInitialState(101)
			assert(alyaAfterDeliver.ok == true)
			assert(alyaAfterDeliver.state.outbox[1].status == "Delivered")

			-- Budi membuka hadiah pada hari Kamis -> umur bunga baru dimulai Kamis
			h.stepClock(1)
			local openRes = h.core.openGift(202, { giftId = giftId })
			assert(openRes.ok == true)

			local budiOpened = h.core.getInitialState(202)
			assert(budiOpened.ok == true)
			assert(#budiOpened.state.inbox == 0)
			assert(#budiOpened.state.flowers == 1)
			local openedFlower = budiOpened.state.flowers[1]
			assert(openedFlower.bornAt == thursday, "bornAt harus sama dengan openedAt")
			assert(openedFlower.receivedAt == thursday, "receivedAt tersimpan terpisah")
			assert(FlowerCare.evaluate(openedFlower, thursday).freshness == 100)

			-- Status outbox Alya naik ke Opened
			local alyaAfterOpen = h.core.getInitialState(101)
			assert(alyaAfterOpen.ok == true)
			assert(alyaAfterOpen.state.outbox[1].status == "Opened")
		end
	)

	test(
		"Retry hanya untuk Pending, Queued tidak pernah dikirim ulang, batas 3/hari aktif",
		function()
			local h = createHarness()
			assert(h.core.onPlayerAdded(101, "Alya"))
			h.nearFlorist[101] = true

			-- Simulasikan MessageAsync gagal saat pertama kirim -> harus bertahan di Pending
			h.store.failMessageAsync = true
			local send1 = h.core.craftAndSendBouquet(101, {
				bouquet = sampleBouquet,
				recipientUserId = 202,
			})
			assert(send1.ok == true)
			local statePending = h.core.getInitialState(101)
			assert(statePending.ok == true and statePending.state.outbox[1].status == "Pending")

			-- Keluar dan login lagi setelah MessageAsync pulih -> Pending dicoba ulang dan naik ke Queued
			h.core.onPlayerRemoving(101)
			h.store.failMessageAsync = false
			local callsBeforeRelog = h.store.messageAsyncCalls
			assert(h.core.onPlayerAdded(101, "Alya"))
			assert(h.store.messageAsyncCalls == callsBeforeRelog + 1, "Pending dicoba ulang sekali")

			local stateQueued = h.core.getInitialState(101)
			assert(stateQueued.ok == true and stateQueued.state.outbox[1].status == "Queued")

			-- Keluar dan login lagi saat status sudah Queued -> DILARANG kirim ulang
			local callsAfterQueued = h.store.messageAsyncCalls
			h.core.onPlayerRemoving(101)
			assert(h.core.onPlayerAdded(101, "Alya"))
			assert(h.store.messageAsyncCalls == callsAfterQueued, "Queued tidak boleh retry")

			-- Uji batas 3 hadiah ke penerima sama dalam sehari (sudah 1 di atas -> 2 lagi sukses, ke-4 gagal)
			local cheapBouquet: Types.BouquetSpec = {
				format = "Bouquet",
				speciesIds = { "daisy_putih" }, -- 8 koin
				wrapId = "kraft",
				ribbonId = "twine",
			}
			h.stepClock(1)
			assert(
				h.core.craftAndSendBouquet(101, { bouquet = cheapBouquet, recipientUserId = 202 }).ok
					== true
			)
			h.stepClock(1)
			assert(
				h.core.craftAndSendBouquet(101, { bouquet = cheapBouquet, recipientUserId = 202 }).ok
					== true
			)
			h.stepClock(1)
			local fourth =
				h.core.craftAndSendBouquet(101, { bouquet = cheapBouquet, recipientUserId = 202 })
			assert(fourth.ok == false, "hadiah ke-4 ke penerima sama ditolak")
		end
	)

	test(
		"MoveFlower memvalidasi pemilik, jarak, ketersediaan slot, WaterFlower, dan DryFlowerToAlbum",
		function()
			local h = createHarness()
			assert(h.core.onPlayerAdded(101, "Alya"))
			h.nearFlorist[101] = true
			h.slotMap["jendela"] = { owner = 101, lightLevel = 2, inRange = true }
			h.slotMap["tamu"] = { owner = 202, lightLevel = 2, inRange = true }
			h.slotMap["jauh"] = { owner = 101, lightLevel = 0, inRange = false }

			local cheap: Types.BouquetSpec = {
				format = "VaseBud",
				speciesIds = { "daisy_putih" },
				wrapId = "kraft",
				ribbonId = "twine",
			}
			assert(h.core.craftSelfBouquet(101, { bouquet = cheap }).ok == true)
			h.stepClock(1)
			assert(h.core.craftSelfBouquet(101, { bouquet = cheap }).ok == true)

			local st = h.core.getInitialState(101)
			assert(st.ok == true and #st.state.flowers == 2)
			local f1 = st.state.flowers[1].id
			local f2 = st.state.flowers[2].id

			-- Bawa f1 ke tangan
			h.stepClock(1)
			assert(h.core.moveFlower(101, { flowerId = f1, target = "Carry" }).ok == true)
			local carried = h.core.getInitialState(101)
			assert(carried.ok == true and carried.state.carriedFlowerId == f1)

			-- Gagal pasang di slot milik orang lain atau di luar jangkauan -> posisi tangan tetap terjaga
			h.stepClock(1)
			assert(
				h.core.moveFlower(101, { flowerId = f1, target = "Slot", slotId = "tamu" }).ok
					== false
			)
			h.stepClock(1)
			assert(
				h.core.moveFlower(101, { flowerId = f1, target = "Slot", slotId = "jauh" }).ok
					== false
			)
			local stillCarried = h.core.getInitialState(101)
			assert(stillCarried.ok == true and stillCarried.state.carriedFlowerId == f1)

			-- Pasang f1 ke slot jendela (LightLevel = 2) -> tangan kosong, slotId & lightLevel terisi
			h.stepClock(1)
			assert(
				h.core.moveFlower(101, { flowerId = f1, target = "Slot", slotId = "jendela" }).ok
					== true
			)
			local placed = h.core.getInitialState(101)
			assert(placed.ok == true and placed.state.carriedFlowerId == nil)
			assert(placed.state.flowers[1].slotId == "jendela")
			assert(placed.state.flowers[1].lightLevel == 2)

			-- f2 gagal menempati slot jendela yang sudah terisi f1
			h.stepClock(1)
			assert(
				h.core.moveFlower(101, { flowerId = f2, target = "Slot", slotId = "jendela" }).ok
					== false
			)

			-- WaterFlower mempertahankan slotId & lightLevel
			h.setNow(1700000000 + 43200)
			h.stepClock(1)
			assert(h.core.waterFlower(101, { flowerId = f1 }).ok == true)
			local watered = h.core.getInitialState(101)
			assert(watered.ok == true and watered.state.flowers[1].slotId == "jendela")
			assert(watered.state.flowers[1].lightLevel == 2)

			-- DryFlowerToAlbum melepaskan slot dan menyimpan ke Memory Album
			h.stepClock(1)
			assert(h.core.dryFlowerToAlbum(101, { flowerId = f1 }).ok == true)
			local dried = h.core.getInitialState(101)
			assert(dried.ok == true and #dried.state.flowers == 1 and #dried.state.memoryAlbum == 1)

			-- Sekarang f2 boleh memakai slot jendela yang sudah kosong
			h.stepClock(1)
			assert(
				h.core.moveFlower(101, { flowerId = f2, target = "Slot", slotId = "jendela" }).ok
					== true
			)
		end
	)

	test(
		"Anti-flood menolak aksi beruntun terlalu cepat dan mendukung UserId negatif di Studio",
		function()
			local h = createHarness({ allowStudioTestIds = true })
			assert(h.core.onPlayerAdded(-1, "Player1"))
			assert(h.core.onPlayerAdded(-2, "Player2"))
			h.nearFlorist[-1] = true

			local first = h.core.craftAndSendBouquet(-1, {
				bouquet = sampleBouquet,
				recipientUserId = -2,
			})
			assert(first.ok == true, "Studio Local Server -1 -> -2 diizinkan")

			-- Panggilan kedua tanpa jeda cooldown ditolak
			local spam = h.core.craftSelfBouquet(-1, { bouquet = sampleBouquet })
			assert(spam.ok == false, "Aksi terlalu cepat ditolak cooldown")

			-- Di luar Studio, ID negatif ditolak
			local prod = createHarness({ allowStudioTestIds = false })
			assert(prod.core.onPlayerAdded(101, "Alya"))
			prod.nearFlorist[101] = true
			local badId = prod.core.craftAndSendBouquet(101, {
				bouquet = sampleBouquet,
				recipientUserId = -2,
			})
			assert(badId.ok == false, "ID negatif ditolak di produksi")
		end
	)

	test(
		"Pembacaan awal dibatasi terpisah dari aksi pemain dan pendingGiftAcks tidak bocor",
		function()
			local h = createHarness({ readCooldownSeconds = 0.1 })
			assert(h.core.onPlayerAdded(101, "Alya"))
			h.nearFlorist[101] = true

			local firstRead = h.core.getInitialState(101)
			assert(firstRead.ok == true)
			assert((firstRead.state :: any).pendingGiftAcks == nil, "pendingGiftAcks tetap privat")

			-- Baca kedua langsung tanpa jeda ditolak, tetapi aksi CraftSelfBouquet tetap langsung diterima
			assert(h.core.getInitialState(101).ok == false)
			assert(h.core.craftSelfBouquet(101, { bouquet = sampleBouquet }).ok == true)
		end
	)

	-- Regresi P1 #1: reproduksi persis review Codex untuk ACK Delivered & Opened.
	for _, expected in ipairs({ "Delivered", "Opened" }) do
		test(
			"Regresi P1: ACK " .. expected .. " pulih setelah keluar saat save tertunda",
			function()
				local h = createHarness()
				local c = h.core
				assert(c.onPlayerAdded(101, "Alya"))
				h.nearFlorist[101] = true
				assert(
					c.craftAndSendBouquet(101, { bouquet = sampleBouquet, recipientUserId = 202 }).ok
				)

				local start = h.store.StartSessionAsync
				local remaining = if expected == "Delivered" then 1 else 2
				h.store.StartSessionAsync = function(self, ...)
					local p = start(self, ...)
					local save = p.Save
					p.Save = function(profile)
						remaining -= 1
						if remaining ~= 0 then
							save(profile)
						end
					end
					return p
				end

				assert(c.onPlayerAdded(202, "Budi"))
				if expected == "Opened" then
					local init = c.getInitialState(202)
					assert(init.ok == true)
					local giftId = init.state.inbox[1].giftId
					h.stepClock(1)
					assert(c.openGift(202, { giftId = giftId }).ok)
				end
				c.onPlayerRemoving(202) -- EndSession menyimpan perubahan terakhir beserta pendingGiftAcks

				assert(c.onPlayerAdded(202, "Budi"))
				local budiState = c.getInitialState(202)
				assert(
					budiState.ok == true and #budiState.state.flowers + #budiState.state.inbox == 1
				)
				local alyaState = c.getInitialState(101)
				assert(alyaState.ok == true)
				assert(
					alyaState.state.outbox[1].status == expected,
					"expected " .. expected .. ", got " .. alyaState.state.outbox[1].status
				)
			end
		)
	end

	test(
		"Regresi P1: ACK Delivered yang selesai saat Opened menunggu tetap mengirim Opened",
		function()
			local queue: { () -> () } = {}
			local h = createHarness({
				spawn = function(fn: () -> ())
					table.insert(queue, fn)
				end,
			})
			local function drainOne()
				local fn = table.remove(queue, 1)
				if fn ~= nil then
					fn()
				end
			end

			assert(h.core.onPlayerAdded(101, "Alya"))
			h.nearFlorist[101] = true
			assert(
				h.core.craftAndSendBouquet(101, { bouquet = sampleBouquet, recipientUserId = 202 }).ok
			)
			drainOne() -- dispatch Gift Alya -> antrean Budi

			assert(h.core.onPlayerAdded(202, "Budi"))
			local budiInit = h.core.getInitialState(202)
			assert(budiInit.ok == true and #budiInit.state.inbox == 1)
			assert(#queue == 1, "ACK Delivered sedang antre")

			h.stepClock(1)
			assert(h.core.openGift(202, { giftId = budiInit.state.inbox[1].giftId }).ok)

			drainOne() -- ACK Delivered selesai -> harus lanjut menjadwalkan ACK Opened
			assert(#queue == 1, "ACK Opened wajib dijadwalkan")
			drainOne()

			local alyaState = h.core.getInitialState(101)
			assert(alyaState.ok == true and alyaState.state.outbox[1].status == "Opened")
		end
	)

	test("20 hadiah offline pada login digabung menjadi satu Save dan satu snapshot", function()
		local h = createHarness()
		for i = 1, 20 do
			h.store:MessageAsync(ProfileSchema.profileKey(202), {
				kind = "Gift",
				giftId = "batch_" .. tostring(i),
				senderUserId = 1000 + i,
				senderName = "Pengirim" .. tostring(i),
				recipientUserId = 202,
				bouquet = sampleBouquet,
				sentAt = 1700000000 + i,
			})
		end

		local saveCalls = 0
		local origStart = h.store.StartSessionAsync
		h.store.StartSessionAsync = function(self, ...)
			local p = origStart(self, ...)
			local origSave = p.Save
			p.Save = function(profile)
				saveCalls += 1
				origSave(profile)
			end
			return p
		end

		assert(h.core.onPlayerAdded(202, "Budi"))
		local st = h.core.getInitialState(202)
		assert(st.ok == true and #st.state.inbox == 20)
		assert(saveCalls == 1, "expected 1 Save, got " .. tostring(saveCalls))
		assert(#h.snapshots[202] == 1, "expected 1 snapshot, got " .. tostring(#h.snapshots[202]))
	end)

	test(
		"Regresi P1: pemain keluar saat StartSessionAsync berjalan membatalkan & melepas sesi",
		function()
			local h = createHarness()
			local origStart = h.store.StartSessionAsync
			local releasedStale = false
			local cancelSawTrue = false

			h.store.StartSessionAsync = function(self, key: string, params: any)
				local handle = origStart(self, key, params)
				local origEnd = handle.EndSession
				handle.EndSession = function(p)
					releasedStale = true
					origEnd(p)
				end
				h.core.onPlayerRemoving(303)
				if params ~= nil and type(params.Cancel) == "function" then
					cancelSawTrue = params.Cancel()
				end
				return handle
			end

			assert(h.core.onPlayerAdded(303, "Citra") == false)
			assert(cancelSawTrue == true, "params.Cancel harus mengembalikan true")
			assert(releasedStale == true, "Handle basi wajib segera EndSession()")
			assert(h.core.getInitialState(303).ok == false)
		end
	)

	test(
		"Regresi P1: kiriman sesi lama pasca-yield tidak mengubah saldo atau mendorong snapshot ke sesi baru",
		function()
			local h: any
			local triggerRelog = true
			h = createHarness({
				validateRecipientUserId = function(_recipientId: number): boolean
					if triggerRelog then
						triggerRelog = false
						h.core.onPlayerRemoving(101)
						assert(h.core.onPlayerAdded(101, "Alya"))
					end
					return true
				end,
			})

			assert(h.core.onPlayerAdded(101, "Alya"))
			h.nearFlorist[101] = true
			local res = h.core.craftAndSendBouquet(101, {
				bouquet = sampleBouquet,
				recipientUserId = 202,
			})
			assert(res.ok == false, "Kiriman sesi lama wajib ditolak")

			local fresh = h.core.getInitialState(101)
			assert(fresh.ok == true)
			assert(fresh.state.coins == 100, "Saldo sesi baru harus tetap 100")
			assert(#fresh.state.outbox == 0, "Outbox sesi baru harus tetap kosong")
			assert(
				h.snapshots[101] == nil or #h.snapshots[101] == 0,
				"Snapshot basi dilarang terkirim"
			)

			-- Hook izin / blokir penerima
			local blocked = createHarness({
				canSendToRecipient = function()
					return false, "Penerima membatasi kiriman."
				end,
			})
			assert(blocked.core.onPlayerAdded(101, "Alya"))
			blocked.nearFlorist[101] = true
			assert(blocked.core.craftAndSendBouquet(101, {
				bouquet = sampleBouquet,
				recipientUserId = 202,
			}).ok == false)
		end
	)

	test(
		"Regresi P1: WorldAdapter menyalin seluruh slot lintas furnitur dan memakai ulang plot",
		function()
			local vecMt = {}
			vecMt.__index = vecMt
			local function vec3(x: number, y: number, z: number): any
				return setmetatable({
					X = x,
					Y = y,
					Z = z,
					Magnitude = math.sqrt(x * x + y * y + z * z),
				}, vecMt)
			end
			function vecMt.__add(a: any, b: any)
				return vec3(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
			end
			function vecMt.__sub(a: any, b: any)
				return vec3(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
			end

			local cfMt = {}
			cfMt.__index = cfMt
			local function cf(pos: any): any
				return setmetatable({ Position = pos }, cfMt)
			end
			function cfMt.__add(a: any, b: any)
				return cf(a.Position + b)
			end
			function cfMt.__mul(a: any, b: any)
				return cf(a.Position + b.Position)
			end

			local taggedByTag: { [string]: { any } } = {}
			local function addTag(inst: any, tag: string)
				inst._tags[tag] = true
				if taggedByTag[tag] == nil then
					taggedByTag[tag] = {}
				end
				table.insert(taggedByTag[tag], inst)
			end

			local function makeNode(className: string, name: string, pos: any?): any
				local p = pos or vec3(0, 0, 0)
				local node: any = {
					ClassName = className,
					Name = name,
					Parent = nil,
					Position = p,
					CFrame = cf(p),
					Size = vec3(2, 2, 2),
					PrimaryPart = nil,
					_children = {},
					_attrs = {},
					_tags = {},
				}
				local function setParent(child: any, newParent: any)
					if child.Parent ~= nil and child.Parent._children ~= nil then
						for i, c in ipairs(child.Parent._children) do
							if c == child then
								table.remove(child.Parent._children, i)
								break
							end
						end
					end
					rawset(child, "Parent", newParent)
					if newParent ~= nil and newParent._children ~= nil then
						table.insert(newParent._children, child)
					end
				end
				function node:IsA(cls: string): boolean
					if cls == "BasePart" then
						return self.ClassName == "Part" or self.ClassName == "BasePart"
					end
					return self.ClassName == cls
				end
				function node:IsDescendantOf(ancestor: any): boolean
					local cur = self.Parent
					while cur ~= nil do
						if cur == ancestor then
							return true
						end
						cur = cur.Parent
					end
					return false
				end
				function node:GetChildren()
					return table.clone(self._children)
				end
				function node:GetDescendants()
					local out = {}
					local function walk(parent: any)
						for _, child in ipairs(parent._children) do
							table.insert(out, child)
							walk(child)
						end
					end
					walk(self)
					return out
				end
				function node:FindFirstChild(childName: string)
					for _, child in ipairs(self._children) do
						if child.Name == childName then
							return child
						end
					end
					return nil
				end
				function node:GetAttribute(k: string)
					return self._attrs[k]
				end
				function node:SetAttribute(k: string, v: any)
					self._attrs[k] = v
				end
				function node:GetPivot()
					return self.CFrame
				end
				function node:PivotTo(newCf: any)
					local delta = newCf.Position - self.CFrame.Position
					self.CFrame = newCf
					self.Position = newCf.Position
					for _, desc in ipairs(self:GetDescendants()) do
						desc.CFrame = cf(desc.CFrame.Position + delta)
						desc.Position = desc.CFrame.Position
					end
				end
				function node:Clone()
					local copy = makeNode(self.ClassName, self.Name, self.Position)
					copy.Size = self.Size
					for k, v in pairs(self._attrs) do
						copy._attrs[k] = v
					end
					for tag in pairs(self._tags) do
						addTag(copy, tag)
					end
					for _, child in ipairs(self._children) do
						local childCopy = child:Clone()
						setParent(childCopy, copy)
					end
					return copy
				end
				function node:Destroy()
					setParent(self, nil)
				end
				return setmetatable(node, {
					__newindex = function(tbl, key, val)
						if key == "Parent" then
							setParent(tbl, val)
						else
							rawset(tbl, key, val)
						end
					end,
				})
			end

			local fakeWorkspace = makeNode("Workspace", "Workspace", vec3(0, 0, 0))
			local fakeServerStorage = makeNode("ServerStorage", "ServerStorage", vec3(0, 0, 0))
			local playersById: { [number]: any } = {}

			-- Susunan House > Meja > slot jendela dan House > Rak > slot rak
			local house = makeNode("Model", "House", vec3(0, 0, 0))
			house.Parent = fakeWorkspace
			local meja = makeNode("Model", "Meja", vec3(0, 0, 0))
			meja.Parent = house
			local rak = makeNode("Model", "Rak", vec3(6, 0, 0))
			rak.Parent = house

			local slotJendela = makeNode("Part", "SlotJendela", vec3(0, 2, 0))
			slotJendela:SetAttribute("SlotId", "jendela")
			slotJendela:SetAttribute("LightLevel", 2)
			addTag(slotJendela, Tags.Names.FlowerSlot)
			slotJendela.Parent = meja

			local slotRak = makeNode("Part", "SlotRak", vec3(6, 2, 0))
			slotRak:SetAttribute("SlotId", "rak")
			slotRak:SetAttribute("LightLevel", 1)
			addTag(slotRak, Tags.Names.FlowerSlot)
			slotRak.Parent = rak

			local function child(_, name: string)
				return name
			end
			local services: { [string]: any } = {
				CollectionService = {
					GetTagged = function(_, tag: string)
						return table.clone(taggedByTag[tag] or {})
					end,
					HasTag = function(_, inst: any, tag: string)
						return inst._tags ~= nil and inst._tags[tag] == true
					end,
				},
				Players = {
					GetPlayerByUserId = function(_, uid: number)
						return playersById[uid]
					end,
				},
				ReplicatedStorage = {
					WaitForChild = function(_, name: string)
						assert(name == "Shared")
						return { WaitForChild = child }
					end,
				},
				ServerStorage = fakeServerStorage,
			}
			local WorldAdapter = luau.load(fs.readFile("src/server/WorldAdapter.luau"), {
				environment = {
					game = {
						GetService = function(_, s: string)
							return services[s]
						end,
					},
					workspace = fakeWorkspace,
					require = function(name: string)
						return sharedModules[name]
					end,
					Vector3 = { new = vec3 },
					CFrame = {
						new = function(x: number, y: number, z: number)
							return cf(vec3(x, y, z))
						end,
						Angles = function()
							return cf(vec3(0, 0, 0))
						end,
					},
					Color3 = {
						fromRGB = function(r: number, g: number, b: number)
							return { r = r, g = g, b = b }
						end,
					},
					Enum = {
						Material = { SmoothPlastic = "SmoothPlastic" },
						SurfaceType = { Smooth = "Smooth" },
						PartType = { Ball = "Ball" },
					},
					Instance = {
						new = function(cls: string)
							return makeNode(cls, cls, vec3(0, 0, 0))
						end,
					},
					ipairs = ipairs,
					pairs = pairs,
					type = type,
					tostring = tostring,
					table = table,
					math = math,
				},
			})()

			local adapter = WorldAdapter.new()
			local function makePlayer(uid: number, pos: any)
				local char = makeNode("Model", "Char_" .. tostring(uid), pos)
				local hrp = makeNode("Part", "HumanoidRootPart", pos)
				hrp.Parent = char
				playersById[uid] = { UserId = uid, Character = char }
			end
			makePlayer(101, vec3(0, 2, 0))
			makePlayer(202, vec3(48, 2, 0))

			adapter.onPlayerJoined(101, {})
			adapter.onPlayerJoined(202, {})

			assert(adapter.getFlowerSlot(101, "jendela").isOwner == true)
			assert(adapter.getFlowerSlot(101, "rak").isOwner == true)
			assert(adapter.getFlowerSlot(202, "jendela").isOwner == true)
			assert(adapter.getFlowerSlot(202, "rak").isOwner == true)
			assert(adapter.getFlowerSlot(202, "jendela").inRange == true, "Plot 1 berada di X=48")

			for _ = 1, 10 do
				adapter.onPlayerLeaving(202)
				adapter.onPlayerJoined(202, {})
			end
			assert(
				adapter.getFlowerSlot(202, "jendela").inRange == true,
				"Plot 1 dipakai ulang pada X=48 setelah 10 siklus keluar/masuk"
			)
		end
	)

	test(
		"Regresi P2: Carry -> Respawn (onCharacterAdded) -> Slot menjaga model dan status sinkron",
		function()
			local h = createHarness()
			assert(h.core.onPlayerAdded(101, "Alya"))
			h.nearFlorist[101] = true
			h.slotMap["jendela"] = { owner = 101, lightLevel = 2, inRange = true }

			assert(h.core.craftSelfBouquet(101, { bouquet = sampleBouquet }).ok)
			local st = h.core.getInitialState(101)
			assert(st.ok == true)
			local flowerId = st.state.flowers[1].id

			h.stepClock(1)
			assert(h.core.moveFlower(101, { flowerId = flowerId, target = "Carry" }).ok)
			local beforeRespawn = #h.movedEvents

			h.core.onCharacterAdded(101)
			assert(#h.movedEvents == beforeRespawn + 1, "Respawn wajib memasang ulang model buket")
			assert(h.movedEvents[#h.movedEvents].target == "Carry")
			assert(h.movedEvents[#h.movedEvents].flowerId == flowerId)

			h.stepClock(1)
			assert(
				h.core.moveFlower(101, { flowerId = flowerId, target = "Slot", slotId = "jendela" }).ok
			)
			local afterSlot = h.core.getInitialState(101)
			assert(afterSlot.ok == true and afterSlot.state.carriedFlowerId == nil)
			assert(afterSlot.state.flowers[1].slotId == "jendela")
		end
	)

	test("Regresi P1: hadiah offline menunggu bukti simpan sebelum mengirim Delivered", function()
		local h = createHarness()
		local c = h.core
		assert(c.onPlayerAdded(101, "Alya"))
		h.nearFlorist[101] = true
		assert(c.craftAndSendBouquet(101, { bouquet = sampleBouquet, recipientUserId = 202 }).ok)

		local start, commit: (() -> ())? = h.store.StartSessionAsync, nil
		h.store.StartSessionAsync = function(self, ...)
			local p = start(self, ...)
			local save = p.Save
			p.Save = function()
				commit = function()
					save(p)
				end
			end
			return p
		end

		assert(c.onPlayerAdded(202, "Budi"))
		local beforeState = c.getInitialState(101)
		assert(beforeState.ok == true)
		local before = beforeState.state.outbox[1].status
		assert(commit ~= nil, "Save harus terjadwal")
		commit()
		local afterState = c.getInitialState(101)
		assert(afterState.ok == true)
		local after = afterState.state.outbox[1].status
		assert(before == "Queued" and after == "Delivered", before .. " -> " .. after)
	end)

	test(
		"Regresi P1: batch 20 hadiah offline mengirim 0 ACK sebelum save dan 20 setelah commit",
		function()
			local h = createHarness()
			for i = 1, 20 do
				h.store:MessageAsync(ProfileSchema.profileKey(202), {
					kind = "Gift",
					giftId = "held_batch_" .. tostring(i),
					senderUserId = 2000 + i,
					senderName = "Pengirim" .. tostring(i),
					recipientUserId = 202,
					bouquet = sampleBouquet,
					sentAt = 1700000000 + i,
				})
			end

			local start, commit: (() -> ())? = h.store.StartSessionAsync, nil
			h.store.StartSessionAsync = function(self, ...)
				local p = start(self, ...)
				local save = p.Save
				p.Save = function()
					commit = function()
						save(p)
					end
				end
				return p
			end

			local callsBeforeLogin = h.store.messageAsyncCalls
			assert(h.core.onPlayerAdded(202, "Budi"))
			assert(
				h.store.messageAsyncCalls - callsBeforeLogin == 0,
				"Tidak boleh ada ACK sebelum Save commit"
			)
			assert(commit ~= nil)
			commit()
			assert(
				h.store.messageAsyncCalls - callsBeforeLogin == 20,
				"Tepat 20 ACK dikirim setelah Save commit"
			)
		end
	)

	test(
		"Regresi P1: membuka hadiah sebelum save commit tidak mengirim Opened lebih awal",
		function()
			local queue: { () -> () } = {}
			local h = createHarness({
				spawn = function(fn: () -> ())
					table.insert(queue, fn)
				end,
			})
			local function drainAll()
				while #queue > 0 do
					local fn = table.remove(queue, 1)
					if fn ~= nil then
						fn()
					end
				end
			end

			assert(h.core.onPlayerAdded(101, "Alya"))
			h.nearFlorist[101] = true
			assert(
				h.core.craftAndSendBouquet(101, { bouquet = sampleBouquet, recipientUserId = 202 }).ok
			)
			drainAll() -- Alya -> antrean Budi (status Queued)

			local start = h.store.StartSessionAsync
			local commits: { () -> () } = {}
			h.store.StartSessionAsync = function(self, ...)
				local p = start(self, ...)
				local save = p.Save
				p.Save = function()
					table.insert(commits, function()
						save(p)
					end)
				end
				return p
			end

			assert(h.core.onPlayerAdded(202, "Budi"))
			local budiInit = h.core.getInitialState(202)
			assert(budiInit.ok == true and #budiInit.state.inbox == 1)

			-- Buka hadiah sebelum save pertama commit, lalu jalankan seluruh tugas tertunda
			h.stepClock(1)
			assert(h.core.openGift(202, { giftId = budiInit.state.inbox[1].giftId }).ok)
			drainAll()

			local beforeCommit = h.core.getInitialState(101)
			assert(beforeCommit.ok == true)
			assert(
				beforeCommit.state.outbox[1].status == "Queued",
				"Status pengirim harus tetap Queued sebelum save commit, dapat "
					.. beforeCommit.state.outbox[1].status
			)

			-- Commit save -> baru mengirim Opened
			assert(#commits > 0)
			commits[#commits]()
			drainAll()

			local afterCommit = h.core.getInitialState(101)
			assert(afterCommit.ok == true and afterCommit.state.outbox[1].status == "Opened")
		end
	)

	test("Regresi P2: batas waktu pemuatan profil memicu Cancel setelah 120 detik", function()
		local h = createHarness()
		local sawCancelBefore = true
		local sawCancelAfter = false
		h.store.StartSessionAsync = function(_self, _key: string, params: any)
			assert(params ~= nil and type(params.Cancel) == "function")
			sawCancelBefore = params.Cancel()
			h.stepClock(120)
			sawCancelAfter = params.Cancel()
			return nil
		end

		assert(h.core.onPlayerAdded(404, "Dina") == false)
		assert(sawCancelBefore == false, "Cancel harus false sebelum tenggat 120 detik")
		assert(sawCancelAfter == true, "Cancel harus true setelah melewati 120 detik")
	end)
	return createHarness
end
