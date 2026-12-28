--!strict

local FlowerBook = {}
local tabs =
	{ { "flowers", "Bunga" }, { "inbox", "Masuk" }, { "sent", "Kiriman" }, { "album", "Album" } }
local titles: { [string]: string } = {
	flowers = "Bunga milikku",
	inbox = "Kotak hadiah",
	sent = "Riwayat kiriman",
	album = "Album kenangan",
}
local states: { [string]: string } = {
	Pending = "Menunggu",
	Queued = "Dalam antrean",
	Delivered = "Sudah tiba",
	Opened = "Sudah dibuka",
}
local lights: { [number]: string } = { [0] = "Teduh", [1] = "Cahaya lembut", [2] = "Dekat kaca" }
local pageSize = 6

local function find(items: { any }, key: string, id: string): any
	for _, item in ipairs(items) do
		if item[key] == id then
			return item
		end
	end
	return nil
end

local function date(at: number): string
	return os.date("!%d/%m/%Y", at) :: string
end

function FlowerBook.new(ui: any)
	local P, stock, care = ui.paper, ui.catalog, ui.care
	local C = P.colors
	local book: any = {}
	local index = 1
	local lastList = ""
	local selectedId = ""
	local stem = 1
	local slotId = ""
	local slotLight = 1
	local waitingGift: string? = nil
	local function show(item: any, archived: boolean)
		selectedId = item.id
		stem = 1
		ui.go(if archived then "memory" else "detail")
	end

	function book.onSnapshot()
		if waitingGift then
			local opened = find(ui.data.flowers, "giftId", waitingGift)
			if opened then
				waitingGift = nil
				show(opened, false)
				return true
			end
		end
		return false
	end

	function book.stopWaiting()
		waitingGift = nil
	end

	function book.openSlot(id: string, light: number)
		slotId = id
		slotLight = light
		local flower = find(ui.data.flowers, "slotId", id)
		if flower then
			show(flower, false)
		else
			index = 1
			ui.go("slot")
		end
	end
	function book.lostSlot(id: string)
		if id == slotId and ui.current == "slot" then
			ui.close()
		end
	end

	local function summary(item: any)
		local ids = item.bouquet.speciesIds
		local first = stock.getSpecies(ids[1])
		return first.name .. (if #ids > 1 then "  +" .. (#ids - 1) else "")
	end

	local function location(item: any)
		if ui.data.carriedFlowerId == item.id then
			return "Dibawa"
		end
		if item.slotId then
			return "Di " .. item.slotId
		end
		return "Tersimpan"
	end

	local function move(item: any, target: string)
		ui.submit(ui.F.MoveFlower, {
			flowerId = item.id,
			target = target,
			slotId = if target == "Slot" then slotId else nil,
		}, function()
			if target == "Slot" then
				ui.close()
				ui.toast("Bunga dipajang di " .. slotId .. ".")
			elseif target == "Carry" then
				ui.close()
				ui.toast("Dekati tempat bunga di rumahmu untuk memajangnya.")
			else
				ui.toast("Bunga kembali tersimpan.")
				ui.go("flowers")
			end
		end)
	end

	local function rowFor(item: any, kind: string)
		if kind == "inbox" then
			return "Dari "
				.. item.senderName
				.. "  ·  "
				.. date(item.deliveredAt or item.sentAt)
				.. "\nBuka hadiah",
				function()
					ui.submit(ui.F.OpenGift, { giftId = item.giftId }, function()
						waitingGift = item.giftId
						if not book.onSnapshot() then
							ui.redraw()
						end
					end)
				end
		elseif kind == "album" then
			return summary(item) .. "\nDikeringkan " .. date(item.driedAt),
				function()
					show(item, true)
				end
		elseif kind == "slot" then
			return summary(item) .. "\n" .. location(item) .. "  ·  Pajang",
				function()
					move(item, "Slot")
				end
		end
		local condition = care.evaluate(item, ui.now())
		local label = if condition.wilted
			then "Layu"
			elseif condition.needsWater then "Butuh air"
			else ui.format(item.bouquet.format)
		return summary(item) .. "\n" .. location(item) .. "  ·  " .. label,
			function()
				show(item, false)
			end
	end

	local function list(top: boolean)
		local kind = ui.current
		if kind ~= lastList then
			index = 1
			lastList = kind
		end
		local placing = kind == "slot"
		local left, right, footer =
			ui.page(if placing then "Pajang bunga" else titles[kind], false, top)
		local data = ui.data
		local items = if kind == "sent"
			then data.outbox
			elseif kind == "album" then data.memoryAlbum
			elseif kind == "inbox" then data.inbox
			else data.flowers
		local total = #items
		if placing then
			P.line(left, slotId .. " · " .. (lights[slotLight] or lights[1]), true, C.moss)
			P.line(left, "Pilih bunga yang ingin dipajang di sini. Posisi semula akan diganti.")
			local held = find(items, "id", data.carriedFlowerId or "")
			if held then
				P.actions(left, {
					{
						"Pajang yang dibawa",
						function()
							move(held, "Slot")
						end,
						"moss",
					},
				})
			end
		else
			P.line(left, "L I O R A    /    " .. data.coins .. " koin", true, C.moss)
			local intro = if kind == "flowers"
				then "Dekati meja Toko Bunga untuk merangkai. Di rumah, pilih tempat untuk memajangnya."
				elseif kind == "inbox" then "Umur bunga baru berjalan saat hadiah dibuka."
				elseif
					kind == "sent"
				then "Status kiriman diperbarui saat temanmu menerima atau membuka hadiah."
				else "Bunga yang dikeringkan menyimpan cerita dan tanggal kenanganmu."
			P.line(left, intro)
		end
		if total == 0 then
			local empty = P.row(right, 118, C.sage)
			local icon =
				P.frame(empty, "Kuncup", nil, UDim2.fromOffset(86, 86), UDim2.new(0.5, -43, 0, 10))
			ui.art.icon(icon, "tulip_merah_muda", "Buds", ui.atlas)
			P.line(
				right,
				if kind == "inbox"
					then "Belum ada hadiah baru."
					elseif kind == "sent" then "Belum ada kiriman."
					elseif kind == "album" then "Album masih kosong."
					else "Belum ada bunga.",
				true
			)
		else
			local pages = math.ceil(total / pageSize)
			index = math.clamp(index, 1, pages)
			local last = total - (index - 1) * pageSize
			if pages > 1 then
				P.actions(right, {
					{
						"<",
						if index > 1
							then function()
								index -= 1
								ui.redraw(true)
							end
							else nil,
					},
					{ index .. " / " .. pages },
					{
						">",
						if index < pages
							then function()
								index += 1
								ui.redraw(true)
							end
							else nil,
					},
				})
			end
			for i = last, math.max(1, last - pageSize + 1), -1 do
				local item = items[i]
				if kind == "sent" then
					P.line(
						right,
						"ID " .. item.recipientUserId .. " · " .. states[item.status],
						true,
						C.moss
					)
				else
					local label, choose = rowFor(item, kind)
					local thumbFn: ((Frame) -> ())? = nil
					if item.bouquet and item.bouquet.speciesIds and item.bouquet.speciesIds[1] then
						local leadSpecies = item.bouquet.speciesIds[1]
						local thumbStage = if kind == "album"
							then "Dried"
							elseif kind == "inbox" then "Buds"
							else "Flowers"
						thumbFn = function(thumb: Frame)
							ui.art.icon(thumb, leadSpecies, thumbStage, ui.atlas)
						end
					end
					P.actions(
						right,
						{ { label, choose, if kind == "inbox" then "gold" else "sheet", thumbFn } },
						76
					)
				end
			end
		end
		if placing then
			P.buttons(footer, { { "Batal", ui.close } })
		else
			local actions = {}
			for _, tab in ipairs(tabs) do
				local label = tab[2]
				if tab[1] == "inbox" and #data.inbox > 0 then
					label = "Masuk (" .. #data.inbox .. ")"
				end
				table.insert(actions, {
					label,
					function()
						index = 1
						ui.go(tab[1])
					end,
					if kind == tab[1] then "moss" else "sheet",
				})
			end
			P.buttons(footer, actions)
		end
	end

	local function detail(top: boolean)
		local archived = ui.current == "memory"
		local item =
			find(if archived then ui.data.memoryAlbum else ui.data.flowers, "id", selectedId)
		if not item then
			ui.go(if archived then "album" else "flowers")
			return
		end
		local bouquet = item.bouquet
		local left, right, footer =
			ui.page(if archived then "Kenangan" else ui.format(bouquet.format), true, top)
		local condition = if archived then nil else care.evaluate(item, ui.now())
		local stage = "Flowers"
		if archived or condition.wilted then
			stage = "Dried"
		elseif condition.stage == 1 then
			stage = if condition.ageDays >= 0.25 then "Opening" else "Buds"
		end
		local picture = P.row(left, ui.height(), if archived then C.peach else C.sage)
		ui.art.draw(picture, bouquet, stage, stem, function(i)
			stem = i
			ui.redraw(true)
		end, ui.atlas)
		local count = #bouquet.speciesIds
		local species = stock.getSpecies(bouquet.speciesIds[stem])
		P.line(
			left,
			if item.senderName then "Dari " .. item.senderName else "Untuk diriku",
			true,
			C.rose
		)
		P.line(left, stock.getStemMeaning(count).line)
		if count > 1 then
			P.actions(right, {
				{
					"<",
					function()
						stem = (stem - 2) % count + 1
						ui.redraw()
					end,
				},
				{ stem .. " / " .. count },
				{
					">",
					function()
						stem = stem % count + 1
						ui.redraw()
					end,
				},
			})
		end
		if count > 1 then
			local tile = P.row(right, 102, C.sage)
			local zoom = P.frame(
				tile,
				"DetailTangkai",
				nil,
				UDim2.fromOffset(90, 90),
				UDim2.new(0.5, -45, 0, 6)
			)
			ui.art.icon(zoom, species.id, stage, ui.atlas)
		end
		P.line(right, species.name, true)
		P.line(right, species.meaning, true, C.moss)
		P.line(right, species.story)
		if archived then
			P.line(
				right,
				"Diterima " .. date(item.receivedAt) .. "\nDikeringkan " .. date(item.driedAt),
				false,
				C.muted
			)
			if item.firstBloomedAt then
				P.line(right, "Mekar " .. date(item.firstBloomedAt))
			end
			P.buttons(
				footer,
				{ {
					"Kembali ke album",
					function()
						ui.go("album")
					end,
				} }
			)
			return
		end
		P.line(right, location(item) .. "  ·  Hari " .. (math.floor(condition.ageDays) + 1), true)
		P.meter(right, "Air", condition.water, C.sky)
		P.meter(right, "Kesegaran", condition.freshness, C.moss)
		P.line(
			right,
			"Cahaya saat ini · "
				.. lights[item.lightLevel]
				.. "\nKesukaan tangkai ini · "
				.. lights[species.preferredLight]
		)
		if condition.wilted then
			P.line(right, "Bunga mulai layu. Kamu bisa mengeringkannya untuk album.", false, C.rose)
		elseif condition.needsWater then
			P.line(right, "Airnya mulai berkurang. Saatnya menyiram.", false, C.rose)
		end
		if ui.data.carriedFlowerId ~= item.id and item.slotId then
			P.actions(right, {
				{
					"Kembalikan ke simpanan",
					function()
						move(item, "Store")
					end,
				},
			})
		end
		local carrying = ui.data.carriedFlowerId == item.id
		P.buttons(footer, {
			{
				"Siram",
				function()
					ui.submit(ui.F.WaterFlower, { flowerId = item.id }, function()
						ui.toast("Bunga sudah disiram.")
						ui.redraw()
					end)
				end,
				"moss",
			},
			{
				if carrying then "Simpan" else "Bawa",
				function()
					move(item, if carrying then "Store" else "Carry")
				end,
				"gold",
			},
			{
				"Keringkan",
				function()
					ui.go("dry")
				end,
				"sheet",
			},
		})
	end

	function book.render(top: boolean)
		if titles[ui.current] or ui.current == "slot" then
			list(top)
		elseif ui.current == "dry" then
			local left, right, footer = ui.page("Keringkan bunga?", true, top)
			P.line(left, "Bunga akan masuk ke album dan tidak bisa dirawat lagi.", true, C.rose)
			P.line(right, "Rangkaian, pengirim dan tanggalnya akan tersimpan sebagai kenangan.")
			P.buttons(footer, {
				{
					"Batal",
					function()
						ui.go("detail")
					end,
				},
				{
					"Keringkan",
					function()
						ui.submit(ui.F.DryFlowerToAlbum, { flowerId = selectedId }, function()
							index = 1
							ui.go("album")
						end)
					end,
					"rose",
				},
			})
		else
			detail(top)
		end
	end
	function book.back()
		ui.go(
			if ui.current == "dry"
				then "detail"
				elseif ui.current == "memory" then "album"
				else "flowers"
		)
	end
	return book
end

return FlowerBook
