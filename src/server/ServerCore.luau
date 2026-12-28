--!strict

-- Inti logika server M0 (server-authoritative) dengan dependency injection penuh.
-- Dapat dijalankan langsung oleh init.server.luau di Roblox maupun diuji penuh di Lune.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FlowerCare = require(Shared:WaitForChild("FlowerCare") :: ModuleScript)
local FlowerCatalog = require(Shared:WaitForChild("FlowerCatalog") :: ModuleScript)
local GiftState = require(Shared:WaitForChild("GiftState") :: ModuleScript)
local Tags = require(Shared:WaitForChild("Tags") :: ModuleScript)
local Types = require(Shared:WaitForChild("Types") :: ModuleScript)
local ProfileSchema = require(script.Parent:WaitForChild("ProfileSchema") :: ModuleScript)

type ActionResult = Types.ActionResult
type ClientSnapshot = Types.ClientSnapshot
type FlowerInstance = Types.FlowerInstance
type GiftNotification = Types.GiftNotification
type GiftRecord = Types.GiftRecord
type GiftStatus = Types.GiftStatus
type GiftStatusUpdate = Types.GiftStatusUpdate
type InitialStateResult = Types.InitialStateResult
type OutboxEntry = Types.OutboxEntry
type ProfileData = Types.ProfileData

export type Connection = {
	Disconnect: (self: Connection) -> (),
}

export type SignalLike<T...> = {
	Connect: (self: any, fn: (T...) -> ()) -> Connection,
}

export type ProfileHandle = {
	Data: ProfileData,
	IsActive: (self: ProfileHandle) -> boolean,
	Save: (self: ProfileHandle) -> (),
	EndSession: (self: ProfileHandle) -> (),
	AddUserId: ((self: ProfileHandle, userId: number) -> ())?,
	Reconcile: ((self: ProfileHandle) -> ())?,
	MessageHandler: (self: ProfileHandle, fn: (message: any, processed: () -> ()) -> ()) -> (),
	OnAfterSave: SignalLike<ProfileData>,
	OnSessionEnd: SignalLike<>,
}

export type StoreAdapter = {
	StartSessionAsync: (self: StoreAdapter, key: string, params: any?) -> ProfileHandle?,
	MessageAsync: (self: StoreAdapter, key: string, message: any) -> boolean,
}

export type FlowerSlotInfo = {
	exists: boolean,
	isOwner: boolean,
	inRange: boolean,
	lightLevel: number,
}

export type WorldAdapter = {
	isNearFlorist: (userId: number) -> boolean,
	getFlowerSlot: (userId: number, slotId: string) -> FlowerSlotInfo,
	onFlowerMoved: (
		userId: number,
		flower: FlowerInstance?,
		target: "Carry" | "Store" | "Slot",
		slotId: string?
	) -> (),
	onPlayerJoined: ((userId: number, flowers: { FlowerInstance }) -> ())?,
	onPlayerLeaving: (userId: number) -> (),
}

export type NotifyAdapter = {
	pushSnapshot: (userId: number, snapshot: ClientSnapshot) -> (),
	notifyGiftReceived: (userId: number, payload: GiftNotification) -> (),
	notifyGiftStatusUpdated: (userId: number, payload: GiftStatusUpdate) -> (),
}

export type ServerDeps = {
	store: StoreAdapter,
	world: WorldAdapter,
	notify: NotifyAdapter,
	now: () -> number,
	clock: () -> number,
	generateId: (prefix: string) -> string,
	validateRecipientUserId: ((userId: number) -> boolean)?,
	allowStudioTestIds: boolean?,
	spawn: ((() -> ()) -> ())?,
	actionCooldownSeconds: number?,
}

type PendingAck = {
	giftId: string,
	senderUserId: number,
	status: "Delivered" | "Opened",
}

type PlayerSession = {
	userId: number,
	displayName: string,
	profile: ProfileHandle,
	revision: number,
	carriedFlowerId: string?,
	lastActionAt: number,
	senderNamesByGiftId: { [string]: string },
	dispatchingGifts: { [string]: boolean },
	pendingAcks: { [string]: PendingAck },
	dispatchingAcks: { [string]: boolean },
	connections: { Connection },
}

local DEFAULT_ACTION_COOLDOWN = 0.2

local function isValidUserId(value: any, allowStudioTestIds: boolean): boolean
	if type(value) ~= "number" or value % 1 ~= 0 or math.abs(value) == math.huge or value == 0 then
		return false
	end
	if allowStudioTestIds then
		return true
	end
	return value >= 1
end

local function isNonEmptyString(value: any): boolean
	return type(value) == "string" and string.match(value, "%S") ~= nil
end

local function ackKey(giftId: string, status: "Delivered" | "Opened"): string
	return giftId .. ":" .. status
end

local function hasPersistedOutbox(saved: ProfileData, giftId: string): boolean
	if type(saved) ~= "table" or type(saved.outbox) ~= "table" then
		return false
	end
	for _, entry in ipairs(saved.outbox) do
		if entry.giftId == giftId then
			return true
		end
	end
	return false
end

local function hasPersistedGift(
	saved: ProfileData,
	giftId: string,
	status: "Delivered" | "Opened"
): boolean
	if type(saved) ~= "table" then
		return false
	end

	if type(saved.flowers) == "table" then
		for _, flower in ipairs(saved.flowers) do
			if flower.giftId == giftId then
				return true
			end
		end
	end

	if type(saved.memoryAlbum) == "table" then
		for _, mem in ipairs(saved.memoryAlbum) do
			if mem.giftId == giftId then
				return true
			end
		end
	end

	if status == "Delivered" then
		if type(saved.inbox) == "table" then
			for _, gift in ipairs(saved.inbox) do
				if gift.giftId == giftId then
					return true
				end
			end
		end
		if type(saved.processedGiftIds) == "table" then
			for _, item in ipairs(saved.processedGiftIds) do
				if item.id == giftId then
					return true
				end
			end
		end
	end

	return false
end

local ServerCore = {}

function ServerCore.new(deps: ServerDeps)
	local sessions: { [number]: PlayerSession } = {}
	local cooldown = deps.actionCooldownSeconds or DEFAULT_ACTION_COOLDOWN
	local allowStudioTestIds = deps.allowStudioTestIds == true
	local spawnTask = deps.spawn or function(fn: () -> ())
		task.spawn(fn)
	end

	local function buildSnapshot(session: PlayerSession): ClientSnapshot
		return ProfileSchema.projectClientSnapshot(
			session.profile.Data,
			session.revision,
			session.carriedFlowerId
		)
	end

	local function pushSnapshot(session: PlayerSession)
		session.revision += 1
		deps.notify.pushSnapshot(session.userId, buildSnapshot(session))
	end

	local function getActiveSession(userId: number): (PlayerSession?, string?)
		local session = sessions[userId]
		if session == nil or not session.profile:IsActive() then
			return nil, "Sesi profil belum siap."
		end
		return session, nil
	end

	local function checkRateLimit(session: PlayerSession): (boolean, string?)
		local nowClock = deps.clock()
		if cooldown > 0 and (nowClock - session.lastActionAt) < cooldown then
			return false, "Terlalu cepat. Tunggu sebentar lalu coba lagi."
		end
		session.lastActionAt = nowClock
		return true, nil
	end

	local function findFlower(
		flowers: { FlowerInstance },
		flowerId: string
	): (number?, FlowerInstance?)
		for index, flower in ipairs(flowers) do
			if flower.id == flowerId then
				return index, flower
			end
		end
		return nil, nil
	end

	local function findOutbox(outbox: { OutboxEntry }, giftId: string): (number?, OutboxEntry?)
		for index, entry in ipairs(outbox) do
			if entry.giftId == giftId then
				return index, entry
			end
		end
		return nil, nil
	end

	-- Hanya mencoba ulang status Pending yang sudah terkonfirmasi tersimpan di DataStore.
	-- Status Queued tidak pernah dikirim ulang otomatis.
	local function flushPendingOutbox(session: PlayerSession, savedData: ProfileData)
		if not session.profile:IsActive() then
			return
		end

		for _, entry in ipairs(session.profile.Data.outbox) do
			if
				GiftState.shouldRetryOutbox(entry)
				and hasPersistedOutbox(savedData, entry.giftId)
				and not session.dispatchingGifts[entry.giftId]
			then
				local giftId = entry.giftId
				local recipientUserId = entry.recipientUserId
				local payload = {
					kind = "Gift",
					giftId = giftId,
					senderUserId = session.userId,
					senderName = session.senderNamesByGiftId[giftId] or session.displayName,
					recipientUserId = recipientUserId,
					bouquet = {
						format = entry.bouquet.format,
						speciesIds = table.clone(entry.bouquet.speciesIds),
						wrapId = entry.bouquet.wrapId,
						ribbonId = entry.bouquet.ribbonId,
					},
					sentAt = entry.createdAt,
				}
				session.dispatchingGifts[giftId] = true

				spawnTask(function()
					local ok =
						deps.store:MessageAsync(ProfileSchema.profileKey(recipientUserId), payload)
					session.dispatchingGifts[giftId] = nil

					if not ok then
						return
					end
					if sessions[session.userId] ~= session or not session.profile:IsActive() then
						return
					end

					local idx, current = findOutbox(session.profile.Data.outbox, giftId)
					if idx ~= nil and current ~= nil and current.status == "Pending" then
						local updated = GiftState.transitionOutbox(current, "Queued", deps.now())
						session.profile.Data.outbox[idx] = updated
						pushSnapshot(session)
						deps.notify.notifyGiftStatusUpdated(session.userId, {
							giftId = giftId,
							status = "Queued",
						})
					end
				end)
			end
		end
	end

	-- Kirim konfirmasi Delivered / Opened balik ke pengirim hanya setelah tersimpan di lastSavedData.
	local function flushPendingAcks(session: PlayerSession, savedData: ProfileData)
		if not session.profile:IsActive() then
			return
		end

		for key, ack in pairs(session.pendingAcks) do
			if
				not session.dispatchingAcks[key]
				and hasPersistedGift(savedData, ack.giftId, ack.status)
			then
				session.dispatchingAcks[key] = true
				local ackPayload = {
					kind = "GiftAck",
					giftId = ack.giftId,
					recipientUserId = session.userId,
					status = ack.status,
				}

				spawnTask(function()
					local ok = deps.store:MessageAsync(
						ProfileSchema.profileKey(ack.senderUserId),
						ackPayload
					)
					session.dispatchingAcks[key] = nil
					if ok then
						session.pendingAcks[key] = nil
					end
				end)
			end
		end
	end

	local function handleIncomingMessage(session: PlayerSession, message: any, processed: () -> ())
		if sessions[session.userId] ~= session or not session.profile:IsActive() then
			return
		end
		if type(message) ~= "table" then
			processed()
			return
		end

		if message.kind == "Gift" then
			if
				not isNonEmptyString(message.giftId)
				or not isValidUserId(message.senderUserId, allowStudioTestIds)
				or type(message.senderName) ~= "string"
				or type(message.sentAt) ~= "number"
			then
				processed()
				return
			end

			local spec = FlowerCatalog.quoteBouquet(message.bouquet)
			if spec == nil then
				processed()
				return
			end

			local incoming: GiftRecord = {
				giftId = message.giftId,
				senderUserId = message.senderUserId,
				senderName = message.senderName,
				recipientUserId = session.userId,
				bouquet = spec,
				sentAt = message.sentAt,
				status = "Queued",
			}

			local received = GiftState.receiveGift(session.profile.Data, incoming, deps.now())
			processed()

			-- Selalu jadwalkan konfirmasi Delivered (termasuk saat duplikat akibat ack hilang)
			-- agar pengirim tidak tertahan di status Queued.
			local key = ackKey(incoming.giftId, "Delivered")
			session.pendingAcks[key] = {
				giftId = incoming.giftId,
				senderUserId = incoming.senderUserId,
				status = "Delivered",
			}

			if received then
				pushSnapshot(session)
				deps.notify.notifyGiftReceived(session.userId, { giftId = incoming.giftId })
			end

			session.profile:Save()
		elseif message.kind == "GiftAck" then
			if
				not isNonEmptyString(message.giftId)
				or not isValidUserId(message.recipientUserId, allowStudioTestIds)
				or (message.status ~= "Delivered" and message.status ~= "Opened")
			then
				processed()
				return
			end

			local idx, entry = findOutbox(session.profile.Data.outbox, message.giftId)
			if idx ~= nil and entry ~= nil and entry.recipientUserId == message.recipientUserId then
				local previousStatus = entry.status
				local nextStatus: GiftStatus = message.status
				local updated = GiftState.transitionOutbox(entry, nextStatus, deps.now())
				session.profile.Data.outbox[idx] = updated
				if updated.status ~= previousStatus then
					pushSnapshot(session)
					deps.notify.notifyGiftStatusUpdated(session.userId, {
						giftId = updated.giftId,
						status = updated.status,
					})
				end
			end

			processed()
		else
			processed()
		end
	end

	local core = {}

	function core.onPlayerAdded(userId: number, displayName: string): boolean
		if sessions[userId] ~= nil then
			return true
		end

		local key = ProfileSchema.profileKey(userId)
		local profile = deps.store:StartSessionAsync(key)
		if profile == nil then
			return false
		end

		if profile.AddUserId ~= nil then
			profile:AddUserId(userId)
		end
		if profile.Reconcile ~= nil then
			profile:Reconcile()
		end
		profile.Data = ProfileSchema.reconcile(profile.Data)

		local session: PlayerSession = {
			userId = userId,
			displayName = displayName,
			profile = profile,
			revision = 0,
			carriedFlowerId = nil,
			lastActionAt = -cooldown,
			senderNamesByGiftId = {},
			dispatchingGifts = {},
			pendingAcks = {},
			dispatchingAcks = {},
			connections = {},
		}
		sessions[userId] = session

		local afterSaveConn = profile.OnAfterSave:Connect(function(savedData: ProfileData)
			if sessions[userId] ~= session then
				return
			end
			flushPendingOutbox(session, savedData)
			flushPendingAcks(session, savedData)
		end)
		table.insert(session.connections, afterSaveConn)

		local sessionEndConn = profile.OnSessionEnd:Connect(function()
			if sessions[userId] == session then
				for _, conn in ipairs(session.connections) do
					conn:Disconnect()
				end
				sessions[userId] = nil
				deps.world.onPlayerLeaving(userId)
			end
		end)
		table.insert(session.connections, sessionEndConn)

		if deps.world.onPlayerJoined ~= nil then
			deps.world.onPlayerJoined(userId, profile.Data.flowers)
		end

		profile:MessageHandler(function(message: any, processed: () -> ())
			handleIncomingMessage(session, message, processed)
		end)

		-- Coba ulang otomatis hanya untuk outbox Pending yang sudah tersimpan dari sesi sebelumnya.
		flushPendingOutbox(session, profile.Data)

		return true
	end

	function core.onPlayerRemoving(userId: number)
		local session = sessions[userId]
		if session == nil then
			return
		end
		for _, conn in ipairs(session.connections) do
			conn:Disconnect()
		end
		sessions[userId] = nil
		deps.world.onPlayerLeaving(userId)
		if session.profile:IsActive() then
			session.profile:EndSession()
		end
	end

	function core.getInitialState(userId: number): InitialStateResult
		local session, err = getActiveSession(userId)
		if session == nil then
			return { ok = false, message = err or "Sesi tidak tersedia." }
		end
		return { ok = true, state = buildSnapshot(session) }
	end

	function core.craftSelfBouquet(userId: number, request: unknown): ActionResult
		local session, err = getActiveSession(userId)
		if session == nil then
			return { ok = false, message = err or "Sesi tidak tersedia." }
		end
		local rateOk, rateErr = checkRateLimit(session)
		if not rateOk then
			return { ok = false, message = rateErr or "Terlalu cepat." }
		end
		if type(request) ~= "table" then
			return { ok = false, message = "Permintaan rangkai bunga tidak valid." }
		end
		if not deps.world.isNearFlorist(userId) then
			return { ok = false, message = "Dekati meja Toko Bunga terlebih dahulu." }
		end

		local req = request :: { [string]: any }
		local spec, price, quoteErr = FlowerCatalog.quoteBouquet(req.bouquet)
		if spec == nil then
			return { ok = false, message = quoteErr or "Rangkaian bunga tidak valid." }
		end
		if session.profile.Data.coins < price then
			return { ok = false, message = "Koin belum cukup untuk rangkaian ini." }
		end

		local nowSeconds = deps.now()
		session.profile.Data.coins -= price
		local flower =
			FlowerCare.createFromBouquet(deps.generateId("flw"), spec, nowSeconds, nil, nil, nil)
		table.insert(session.profile.Data.flowers, flower)

		pushSnapshot(session)
		return { ok = true }
	end

	function core.craftAndSendBouquet(userId: number, request: unknown): ActionResult
		local session, err = getActiveSession(userId)
		if session == nil then
			return { ok = false, message = err or "Sesi tidak tersedia." }
		end
		local rateOk, rateErr = checkRateLimit(session)
		if not rateOk then
			return { ok = false, message = rateErr or "Terlalu cepat." }
		end
		if type(request) ~= "table" then
			return { ok = false, message = "Permintaan kirim bunga tidak valid." }
		end
		if not deps.world.isNearFlorist(userId) then
			return { ok = false, message = "Dekati meja Toko Bunga terlebih dahulu." }
		end

		local req = request :: { [string]: any }
		local recipientUserId = req.recipientUserId
		if not isValidUserId(recipientUserId, allowStudioTestIds) then
			return { ok = false, message = "ID penerima tidak valid." }
		end
		if recipientUserId == userId then
			return {
				ok = false,
				message = "Gunakan rangkai untuk diri sendiri jika ingin menyimpan buket ini.",
			}
		end
		if
			deps.validateRecipientUserId ~= nil
			and not deps.validateRecipientUserId(recipientUserId)
		then
			return { ok = false, message = "Penerima tidak ditemukan." }
		end

		local spec, price, quoteErr = FlowerCatalog.quoteBouquet(req.bouquet)
		if spec == nil then
			return { ok = false, message = quoteErr or "Rangkaian bunga tidak valid." }
		end

		local nowSeconds = deps.now()
		local canSend, limitErr =
			GiftState.canSendGift(session.profile.Data.giftRateLog, recipientUserId, nowSeconds)
		if not canSend then
			return { ok = false, message = limitErr or "Batas kirim hadiah tercapai." }
		end

		if session.profile.Data.coins < price then
			return { ok = false, message = "Koin belum cukup untuk mengirim rangkaian ini." }
		end

		local giftId = deps.generateId("gift")
		session.profile.Data.coins -= price
		session.profile.Data.giftRateLog = GiftState.recordSendAttempt(
			session.profile.Data.giftRateLog,
			recipientUserId,
			nowSeconds
		)

		local entry = GiftState.createPendingOutbox(giftId, recipientUserId, spec, nowSeconds)
		table.insert(session.profile.Data.outbox, entry)
		session.senderNamesByGiftId[giftId] = session.displayName

		pushSnapshot(session)
		-- Simpan dulu; OnAfterSave baru mengirim MessageAsync setelah potongan koin & outbox tersimpan.
		session.profile:Save()
		return { ok = true }
	end

	function core.openGift(userId: number, request: unknown): ActionResult
		local session, err = getActiveSession(userId)
		if session == nil then
			return { ok = false, message = err or "Sesi tidak tersedia." }
		end
		local rateOk, rateErr = checkRateLimit(session)
		if not rateOk then
			return { ok = false, message = rateErr or "Terlalu cepat." }
		end
		if type(request) ~= "table" then
			return { ok = false, message = "Permintaan buka hadiah tidak valid." }
		end

		local req = request :: { [string]: any }
		if not isNonEmptyString(req.giftId) then
			return { ok = false, message = "ID hadiah tidak valid." }
		end

		local ok, flower, openErr = GiftState.openGift(session.profile.Data, req.giftId, deps.now())
		if not ok or flower == nil then
			return { ok = false, message = openErr or "Hadiah gagal dibuka." }
		end

		if flower.senderUserId ~= nil and flower.giftId ~= nil then
			local key = ackKey(flower.giftId, "Opened")
			session.pendingAcks[key] = {
				giftId = flower.giftId,
				senderUserId = flower.senderUserId,
				status = "Opened",
			}
		end

		pushSnapshot(session)
		session.profile:Save()
		return { ok = true }
	end

	function core.moveFlower(userId: number, request: unknown): ActionResult
		local session, err = getActiveSession(userId)
		if session == nil then
			return { ok = false, message = err or "Sesi tidak tersedia." }
		end
		local rateOk, rateErr = checkRateLimit(session)
		if not rateOk then
			return { ok = false, message = rateErr or "Terlalu cepat." }
		end
		if type(request) ~= "table" then
			return { ok = false, message = "Permintaan pindah bunga tidak valid." }
		end

		local req = request :: { [string]: any }
		if not isNonEmptyString(req.flowerId) then
			return { ok = false, message = "ID bunga tidak valid." }
		end

		local _, flower = findFlower(session.profile.Data.flowers, req.flowerId)
		if flower == nil then
			return { ok = false, message = "Bunga tidak ditemukan." }
		end
		if flower.dried then
			return { ok = false, message = "Bunga ini sudah dikeringkan." }
		end

		local target = req.target
		if target == "Carry" then
			local previousSlot = flower.slotId
			flower.slotId = nil
			flower.lightLevel = Tags.DefaultLightLevel
			session.carriedFlowerId = flower.id
			if previousSlot ~= nil then
				deps.world.onFlowerMoved(userId, nil, "Store", previousSlot)
			end
			deps.world.onFlowerMoved(userId, flower, "Carry", nil)
		elseif target == "Store" then
			local previousSlot = flower.slotId
			if session.carriedFlowerId == flower.id then
				session.carriedFlowerId = nil
			end
			flower.slotId = nil
			flower.lightLevel = Tags.DefaultLightLevel
			deps.world.onFlowerMoved(userId, flower, "Store", previousSlot)
		elseif target == "Slot" then
			local slotId = req.slotId
			if not isNonEmptyString(slotId) then
				return { ok = false, message = "Slot bunga tidak valid." }
			end

			-- Validasi pemilik, jarak, dan ketersediaan SEBELUM melepas posisi lama.
			local slotInfo = deps.world.getFlowerSlot(userId, slotId)
			if not slotInfo.exists then
				return { ok = false, message = "Slot bunga tidak ditemukan." }
			end
			if not slotInfo.isOwner then
				return { ok = false, message = "Kamu hanya bisa memajang bunga di rumahmu sendiri." }
			end
			if not slotInfo.inRange then
				return { ok = false, message = "Dekati tempat bunga terlebih dahulu." }
			end

			for _, other in ipairs(session.profile.Data.flowers) do
				if other.id ~= flower.id and other.slotId == slotId then
					return { ok = false, message = "Slot ini sudah terisi rangkaian lain." }
				end
			end

			local previousSlot = flower.slotId
			if session.carriedFlowerId == flower.id then
				session.carriedFlowerId = nil
			end
			if previousSlot ~= nil and previousSlot ~= slotId then
				deps.world.onFlowerMoved(userId, nil, "Store", previousSlot)
			end

			flower.slotId = slotId
			flower.lightLevel = slotInfo.lightLevel
			deps.world.onFlowerMoved(userId, flower, "Slot", slotId)
		else
			return { ok = false, message = "Tujuan pindah bunga tidak dikenal." }
		end

		pushSnapshot(session)
		return { ok = true }
	end

	function core.waterFlower(userId: number, request: unknown): ActionResult
		local session, err = getActiveSession(userId)
		if session == nil then
			return { ok = false, message = err or "Sesi tidak tersedia." }
		end
		local rateOk, rateErr = checkRateLimit(session)
		if not rateOk then
			return { ok = false, message = rateErr or "Terlalu cepat." }
		end
		if type(request) ~= "table" then
			return { ok = false, message = "Permintaan siram tidak valid." }
		end

		local req = request :: { [string]: any }
		if not isNonEmptyString(req.flowerId) then
			return { ok = false, message = "ID bunga tidak valid." }
		end

		local index, flower = findFlower(session.profile.Data.flowers, req.flowerId)
		if index == nil or flower == nil then
			return { ok = false, message = "Bunga tidak ditemukan." }
		end
		if flower.dried then
			return { ok = false, message = "Bunga yang sudah kering tidak bisa disiram." }
		end

		session.profile.Data.flowers[index] = FlowerCare.water(flower, deps.now())
		pushSnapshot(session)
		return { ok = true }
	end

	function core.dryFlowerToAlbum(userId: number, request: unknown): ActionResult
		local session, err = getActiveSession(userId)
		if session == nil then
			return { ok = false, message = err or "Sesi tidak tersedia." }
		end
		local rateOk, rateErr = checkRateLimit(session)
		if not rateOk then
			return { ok = false, message = rateErr or "Terlalu cepat." }
		end
		if type(request) ~= "table" then
			return { ok = false, message = "Permintaan simpan kenangan tidak valid." }
		end

		local req = request :: { [string]: any }
		if not isNonEmptyString(req.flowerId) then
			return { ok = false, message = "ID bunga tidak valid." }
		end

		local index, flower = findFlower(session.profile.Data.flowers, req.flowerId)
		if index == nil or flower == nil then
			return { ok = false, message = "Bunga tidak ditemukan." }
		end

		local previousSlot = flower.slotId
		local wasCarried = session.carriedFlowerId == flower.id
		if wasCarried then
			session.carriedFlowerId = nil
		end
		if wasCarried or previousSlot ~= nil then
			deps.world.onFlowerMoved(userId, flower, "Store", previousSlot)
		end

		table.remove(session.profile.Data.flowers, index)
		local nowSeconds = deps.now()
		local entry = FlowerCare.toMemoryAlbumEntry(
			flower,
			flower.receivedAt or flower.bornAt,
			nowSeconds,
			nil
		)
		table.insert(session.profile.Data.memoryAlbum, entry)

		pushSnapshot(session)
		return { ok = true }
	end

	return core
end

return ServerCore
