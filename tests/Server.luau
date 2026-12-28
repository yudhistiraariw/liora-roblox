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
			onAfterSave.fire(deepCopy(saved))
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

local function createHarness(options: { allowStudioTestIds: boolean? }?)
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
		allowStudioTestIds = if options ~= nil then options.allowStudioTestIds else false,
		actionCooldownSeconds = 0.2,
		spawn = function(fn: () -> ())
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
end
