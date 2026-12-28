--!strict

-- Snapshot pemilik satu-satunya sumber data. Notifikasi hanya memberi kabar.
local ClientSync = {}

type View = {
	snapshot: (any) -> (),
	toast: (string) -> (),
	loading: (boolean) -> (),
	busy: (boolean) -> (),
	uncertain: (string) -> (),
}

function ClientSync.connect(folder: any, remotes: any, view: View, scheduler: any)
	local api = {}
	local active = true
	local busy = false
	local revision = -1
	local reading = false
	local generation = 0
	local connections: { { Disconnect: (any) -> () } } = {}
	local functions: { [string]: any } = {}
	local F = remotes.Functions
	local E = remotes.Events
	for _, name in pairs(F) do
		functions[name] = folder:WaitForChild(name)
	end

	local function apply(state: any)
		if
			active
			and type(state) == "table"
			and type(state.revision) == "number"
			and state.revision > revision
		then
			revision = state.revision
			view.snapshot(state)
		end
	end

	local function listen(name: string, fn: (any) -> ())
		local event = folder:WaitForChild(name)
		local connection = event.OnClientEvent:Connect(fn)
		table.insert(connections, connection)
	end

	-- Bisa ada hadiah yang diproses server sebelum InvokeServer selesai.
	listen(E.ProfileSnapshot, apply)
	local received = 0
	listen(E.GiftReceived, function()
		received += 1
		if received == 1 then
			scheduler.delay(0.4, function()
				if active then
					view.toast(
						if received == 1
							then "Ada hadiah baru di buku bunga!"
							else received .. " hadiah baru menantimu!"
					)
				end
				received = 0
			end)
		end
	end)
	listen(E.GiftStatusUpdated, function(info)
		if active and info.status == "Opened" then
			view.toast("Hadiahmu sudah dibuka!")
		elseif active and info.status == "Delivered" then
			view.toast("Hadiahmu sudah sampai.")
		end
	end)

	function api.refresh()
		if reading or not active then
			return
		end
		reading = true
		generation += 1
		local ticket = generation
		scheduler.spawn(function()
			local ok, result = pcall(function()
				return functions[F.GetInitialState]:InvokeServer()
			end)
			if not active or ticket ~= generation then
				return
			end
			reading = false
			if ok and type(result) == "table" and result.ok then
				apply(result.state)
			end
			if revision < 0 then
				view.loading(true)
				scheduler.delay(2, function()
					if active and revision < 0 and generation == ticket then
						api.refresh()
					end
				end)
			end
		end)
	end

	function api.submit(name: string, request: any, success: () -> ())
		if
			not active
			or revision < 0
			or busy
			or name == F.GetInitialState
			or not functions[name]
		then
			return
		end
		busy = true
		view.busy(true)
		local before = revision
		scheduler.spawn(function()
			local ok, result = pcall(function()
				return functions[name]:InvokeServer(request)
			end)
			if not active then
				return
			end
			busy = false
			view.busy(false)
			if not ok or type(result) ~= "table" then
				-- Tidak pernah mengulang transaksi yang mungkin sudah berhasil.
				view.uncertain(name)
				view.toast("Koneksi terganggu. Periksa buku bunga sebelum mencoba lagi.")
				api.refresh()
			elseif not result.ok then
				view.toast(result.message or "Tindakan belum berhasil.")
			else
				success()
				-- RemoteFunction dapat selesai sebelum event revisi berikutnya.
				scheduler.delay(0.8, function()
					if active and revision == before then
						api.refresh()
					end
				end)
			end
		end)
	end

	function api.destroy()
		active = false
		for _, connection in ipairs(connections) do
			connection:Disconnect()
		end
	end

	api.refresh()
	return api
end

return ClientSync
