--!strict

-- Draf hanya ada di perangkat. Harga dan salinan komposisi divalidasi lagi di server.
local Florist = {}
local formats = { { "Bouquet", "Buket" }, { "VaseBud", "Vas" }, { "PotBud", "Pot" } }
local papers = { "kraft", "linen", "sage", "dusty_rose" }
local ribbons = { "twine", "cream", "terracotta", "indigo" }
local function fresh()
	return {
		speciesIds = {} :: { string },
		format = "Bouquet",
		wrapId = "kraft",
		ribbonId = "twine",
	}
end

function Florist.new(ui: any)
	local stock, P, art = ui.catalog, ui.paper, ui.art
	local C = P.colors
	local editor: any = {}
	local draft = fresh()
	local focus = 1
	local pick = 1
	local recipient: { id: number, name: string }? = nil
	local account = ""
	local search = 0

	local function change(delta: number)
		local ids = draft.speciesIds
		if delta == 0 then
			table.remove(ids, focus)
			focus = math.clamp(focus, 1, math.max(1, #ids))
			if #ids == 0 then
				ui.go("shop")
				return
			end
		elseif ids[focus + delta] then
			ids[focus], ids[focus + delta] = ids[focus + delta], ids[focus]
			focus += delta
		end
		ui.redraw()
	end

	local function preview(left: Instance, selected: boolean)
		local stage = if draft.format == "Bouquet" then "Flowers" else "Buds"
		local picture = P.row(left, ui.height(), C.sage)
		art.draw(picture, draft, stage, if selected then focus else 0, function(i)
			focus = i
			if selected then
				ui.redraw()
			end
		end, ui.atlas)
		local count = #draft.speciesIds
		local _, cost = stock.quoteBouquet(draft)
		P.line(left, count .. " tangkai  /  " .. cost .. " koin", true)
		local meaning = stock.getStemMeaning(count)
		P.line(left, meaning.line, false, C.muted)
		if selected then
			local flower = stock.getSpecies(draft.speciesIds[focus])
			P.line(left, focus .. ". " .. flower.name .. " · " .. flower.meaning, true, C.moss)
			P.actions(left, {
				{ "<", if focus > 1
					then function()
						change(-1)
					end
					else nil },
				{
					"Lepas",
					function()
						change(0)
					end,
					"rose",
				},
				{
					">",
					if focus < count
						then function()
							change(1)
						end
						else nil,
				},
			})
		end
		return cost
	end

	function editor.shop(top: boolean)
		local left, right, footer = ui.page("Toko Bunga", false, top)
		local flower = stock.SpeciesList[pick]
		local display = P.row(left, 112, C.sage)
		art.backdrop(display)
		local icon =
			P.frame(display, "Bunga", nil, UDim2.fromOffset(94, 94), UDim2.new(0.5, -47, 0, 9))
		art.icon(icon, flower.id, "Flowers", ui.atlas)
		P.line(left, flower.name .. " · " .. flower.price .. " koin", true)
		P.line(left, flower.meaning, true, C.rose)
		P.line(left, flower.story)
		local total = P.line(left, "", false, C.moss)
		P.line(right, "Pilih jenis bunga", true)
		for i = 1, #stock.SpeciesList, 2 do
			local items = {}
			for j = i, math.min(#stock.SpeciesList, i + 1) do
				local item = stock.SpeciesList[j]
				table.insert(items, {
					item.name .. "\n" .. item.price .. " koin",
					function()
						pick = j
						ui.redraw(not ui.wide())
					end,
					if pick == j then "moss" else "sheet",
					function(thumb: Frame)
						art.icon(thumb, item.id, "Flowers", ui.atlas)
					end,
				})
			end
			P.actions(right, items, 82)
		end
		-- Menambah tangkai hanya memperbarui total dan dua tombol.
		-- Pertahankan ikon dan posisi gulir katalog di HP.
		local function renderDraft()
			local count = #draft.speciesIds
			local _, cost = stock.quoteBouquet(draft)
			total.Text = "Draf "
				.. count
				.. "/12  ·  "
				.. cost
				.. " dari "
				.. ui.data.coins
				.. " koin"
			local function add()
				if #draft.speciesIds >= stock.MAX_STEMS then
					return
				end
				table.insert(draft.speciesIds, flower.id)
				focus = #draft.speciesIds
				renderDraft()
			end
			footer:ClearAllChildren()
			P.buttons(footer, {
				{
					"+ Tangkai · " .. flower.price,
					if count < stock.MAX_STEMS then add else nil,
					"moss",
				},
				{
					"Susun (" .. count .. ")",
					if count > 0
						then function()
							ui.go("arrange")
						end
						else nil,
					"gold",
				},
			})
		end
		renderDraft()
	end

	local wrapSwatches: { [string]: Color3 } = {
		kraft = Color3.fromHex("cf9059"),
		linen = Color3.fromHex("f3dbaf"),
		sage = Color3.fromHex("9caf79"),
		dusty_rose = Color3.fromHex("df968d"),
	}
	local ribbonSwatches: { [string]: Color3 } = {
		twine = Color3.fromHex("975232"),
		cream = Color3.fromHex("fff4d4"),
		terracotta = Color3.fromHex("b64c33"),
		indigo = Color3.fromHex("555080"),
	}

	function editor.arrange(top: boolean)
		local left, right, footer = ui.page("Susun bunga", true, top)
		local cost = preview(left, true)
		P.line(right, "Bentuk hadiah", true)
		local options = {}
		for _, option in ipairs(formats) do
			table.insert(options, {
				option[2],
				function()
					draft.format = option[1]
					ui.redraw()
				end,
				if draft.format == option[1] then "moss" else "sheet",
			})
		end
		P.actions(right, options)
		P.line(
			right,
			if draft.format == "Bouquet"
				then "Bunga sudah mekar."
				else "Kuncup mulai tumbuh saat dibuka."
		)
		local function accessory(
			label: string,
			ids: { string },
			choices: any,
			selected: string,
			swatches: { [string]: Color3 },
			set: (string) -> ()
		)
			P.line(right, label, true)
			for i = 1, #ids, 2 do
				local row = {}
				for j = i, i + 1 do
					local id = ids[j]
					local item = choices[id]
					table.insert(row, {
						item.name .. "\n+" .. item.price .. " koin",
						function()
							set(id)
							ui.redraw()
						end,
						if id == selected then "moss" else "sheet",
						nil,
						swatches[id],
					})
				end
				P.actions(right, row, 60)
			end
		end
		accessory("Pembungkus", papers, stock.Wraps, draft.wrapId, wrapSwatches, function(id)
			draft.wrapId = id
		end)
		accessory("Pita", ribbons, stock.Ribbons, draft.ribbonId, ribbonSwatches, function(id)
			draft.ribbonId = id
		end)
		P.line(
			right,
			"Ketuk bunga, lalu gunakan < atau > untuk menukar posisi. Kembali untuk menambah tangkai."
		)
		for i, id in ipairs(draft.speciesIds) do
			P.actions(right, {
				{
					i .. ". " .. stock.getSpecies(id).name,
					function()
						focus = i
						ui.redraw(true)
					end,
					if i == focus then "sage" else "sheet",
				},
			})
		end
		local function proceed(gift: boolean)
			if cost > ui.data.coins then
				ui.toast(
					"Kurang "
						.. (cost - ui.data.coins)
						.. " koin. Coba kurangi tangkai atau ganti bungkus."
				)
				return
			end
			recipient = nil
			ui.go(if gift then "recipient" else "order")
		end
		P.buttons(footer, {
			{
				"Untukku",
				function()
					proceed(false)
				end,
				"moss",
			},
			{
				"Kirim hadiah",
				function()
					proceed(true)
				end,
				"rose",
			},
		})
	end

	local function selectRecipient(id: number, name: string)
		search += 1
		if id == ui.players.LocalPlayer.UserId or id == 0 then
			ui.toast("Gunakan Untukku untuk menyimpan bunga sendiri.")
			return
		end
		recipient = { id = id, name = name }
		ui.go("order")
	end

	function editor.recipient(top: boolean)
		local left, right, footer = ui.page("Pilih penerima", true, top)
		P.line(left, "Cari akun Roblox", true)
		P.line(left, "Bunga bisa dikirim walau temanmu belum masuk desa.")
		local input = P.input(left, account)
		input:GetPropertyChangedSignal("Text"):Connect(function()
			account = input.Text
			search += 1
		end)
		local function lookup()
			local query = account:match("^%s*@?([%w_]+)%s*$")
			if not query or #query > 20 then
				ui.toast("Masukkan nama akun atau ID Roblox yang benar.")
				return
			end
			search += 1
			local ticket = search
			ui.toast("Mencari akun Roblox...")
			local ok, id, name = pcall(function()
				local userId = if query:match("^%d+$")
					then tonumber(query)
					else ui.players:GetUserIdFromNameAsync(query)
				return userId, ui.players:GetNameFromUserIdAsync(userId)
			end)
			if ticket ~= search or not input.Parent or ui.current ~= "recipient" then
				return
			end
			if ok and id and name then
				selectRecipient(id, name)
			else
				ui.toast("Akun belum ditemukan. Periksa nama atau ID Roblox.")
			end
		end
		P.actions(left, { { "Cari akun", lookup, "moss" } })
		P.line(right, "Di desa sekarang", true)
		local n = 0
		for _, person in ipairs(ui.players:GetPlayers()) do
			if person ~= ui.players.LocalPlayer then
				n += 1
				P.actions(right, {
					{
						person.DisplayName .. "\n@" .. person.Name,
						function()
							selectRecipient(person.UserId, person.Name)
						end,
						"sheet",
					},
				}, 56)
			end
		end
		if n == 0 then
			P.line(right, "Belum ada pemain lain. Kamu bisa mencari akun temanmu.")
		end
		P.buttons(
			footer,
			{ {
				"Kembali ke rangkaian",
				function()
					ui.go("arrange")
				end,
			} }
		)
	end

	function editor.order(top: boolean)
		local left, right, footer = ui.page("Periksa pesanan", true, top)
		local cost = preview(left, false)
		local target = recipient
		P.line(
			right,
			if target then "Untuk @" .. target.name else "Untuk dirimu sendiri",
			true,
			C.rose
		)
		if target then
			P.line(right, "ID Roblox " .. target.id)
		end
		P.line(
			right,
			ui.format(draft.format)
				.. " · "
				.. stock.Wraps[draft.wrapId].name
				.. " · "
				.. stock.Ribbons[draft.ribbonId].name
		)
		P.line(right, "Saldo " .. ui.data.coins .. " koin. Total " .. cost .. " koin.", true)
		P.line(
			right,
			if target
				then "Pastikan akun ini benar. Pengiriman tidak bisa dibatalkan."
				else "Bunga akan mulai menua setelah pembelian."
		)
		local function order()
			local request: any = { bouquet = draft }
			if target then
				request.recipientUserId = target.id
			end
			local fn = if target then ui.F.CraftAndSendBouquet else ui.F.CraftSelfBouquet
			ui.submit(fn, request, function()
				draft = fresh()
				focus = 1
				account = ""
				ui.toast(
					if target
						then "Pesanan diterima. Pantau status di Kiriman."
						else "Bunga baru tersimpan di buku bunga."
				)
				ui.go(if target then "sent" else "flowers")
			end)
		end
		P.buttons(footer, {
			{
				"Ubah",
				function()
					ui.go("arrange")
				end,
			},
			{
				"Bayar " .. cost .. " koin",
				order,
				"moss",
			},
		})
	end

	function editor.back()
		ui.go(
			if ui.current == "arrange"
				then "shop"
				elseif ui.current == "order" and recipient then "recipient"
				else "arrange"
		)
	end
	return editor
end

return Florist
