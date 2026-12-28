--!strict

local Harness = require("./ClientHarness")
local rb = require("@lune/roblox")
local remotes = require("../src/shared/Remotes")
local stock = require("../src/shared/FlowerCatalog")
local sync = require("../src/client/ClientSync")

return function(test: (string, () -> ()) -> (), newServer: any)
	test("Client menunggu epoch, memasang ulang tag sekali dan melepas pendengar", function()
		local app = Harness.new(newServer())(101, 360, 720)
		assert(app.find("Jam").Text == "L I O R A")
		app.setEpoch(1700000000 - 6 * 90)
		assert(app.lighting.ClockTime == 6 and app.find("Jam").Text == "06.00  ·  Fajar")
		assert(app.Bound_LioraShop == 1 and app.Bound_LioraFlowerSlot == 0)
		app.slot:SetAttribute("OwnerUserId", 101)
		app.fire(app.slot, "OwnerUserId").fire()
		assert(app.Bound_LioraFlowerSlot == 1)
		app.interact(app.slot)
		assert(app.find("Tirai").Visible)
		app.removed.LioraFlowerSlot.fire(app.slot)
		app.removed.LioraFlowerSlot.fire(app.slot)
		assert(not app.find("Tirai").Visible and app.Bound_LioraFlowerSlot == 0)
		app.added.LioraFlowerSlot.fire(app.slot)
		assert(app.Bound_LioraFlowerSlot == 1)
		app.stop()
		app.added.LioraShop.fire(app.shop)
		app.setEpoch(1700000000)
		assert(
			app.Bound_LioraShop == 0
				and app.Bound_LioraFlowerSlot == 0
				and app.lighting.ClockTime == 6
		)
	end)

	test(
		"Meja toko dalam Model yang masuk bertahap tetap bisa dipakai tanpa prompt ganda",
		function()
			local app = Harness.new(newServer())(101, 360, 720)
			app.removed.LioraShop.fire(app.shop)
			local shop = rb.Instance.new("Model")
			shop:SetAttribute("ShopId", "florist")
			shop.Parent = app.shop.Parent
			app.added.LioraShop.fire(shop)
			assert(app.Bound_LioraShop == 0)
			local counter = rb.Instance.new("Part")
			counter.Parent = shop
			shop.DescendantAdded.fire(counter)
			shop.DescendantAdded.fire(counter)
			assert(app.Bound_LioraShop == 1)
			app.interact(counter)
			assert(app.find("Judul").Text == "Toko Bunga")
			counter.Parent = nil
			shop.DescendantRemoving.fire(counter)
			assert(app.Bound_LioraShop == 0)
			app.stop()
		end
	)

	test("Jawaban pembayaran yang hilang menutup tombol Bayar dan mengarahkan ke buku", function()
		local server = newServer()
		local app = Harness.new(server)(101, 360, 720)
		app.interact(app.shop)
		app.click("+ Tangkai · 10")
		app.click("Susun (1)")
		app.click("Untukku")
		app.loseReply = "CraftSelfBouquet"
		app.click("Bayar 10 koin")
		assert(not app.gui:FindFirstChild("Bayar 10 koin", true))
		assert(app.find("Koin").Text == "90 koin" and app.find("Judul").Text == "Bunga milikku")
		assert(#server.core.getInitialState(101).state.flowers == 1)
		app.stop()
	end)

	test("Dua layar M0 merangkai, mengirim, membuka, merawat, memajang dan mengarsipkan", function()
		local server = newServer()
		local launch = Harness.new(server)
		local a = launch(101, 844, 390)
		local b = launch(202, 320, 568)
		server.slotMap.jendela = { owner = 202, lightLevel = 2, inRange = true }
		a.interact(a.shop)
		assert(a.find("Kanan").Visible)
		a.click("+ Tangkai · 10")
		a.click("Daisy Putih\n8 koin")
		a.click("+ Tangkai · 8")
		a.click("Susun (2)")
		a.click("<")
		a.click("Pita Krem\n+3 koin")
		a.click("Kirim hadiah")
		a.click("Budi\n@Budi")
		a.click("Bayar 21 koin")
		assert(a.find("Koin").Text == "79 koin")
		assert(b.find("Jurnal").Text == "Hadiah (1)")
		b.click("Jurnal")
		assert(not b.find("Kanan").Visible)
		b.delayEvents = true
		b.click("Dari Alya  ·  14/11/2023\nBuka hadiah")
		b.delayEvents = false
		b.deliver()
		assert(b.find("Judul").Text == "Buket")
		b.click("Tangkai2")
		b.click("Siram")
		b.click("Bawa")
		b.interact(b.slot)
		b.click("Pajang yang dibawa")
		local state = server.core.getInitialState(202).state
		assert(state.flowers[1].slotId == "jendela" and state.flowers[1].water == 100)
		assert(state.flowers[1].bouquet.speciesIds[1] == "daisy_putih")
		assert(server.core.getInitialState(101).state.outbox[1].status == "Opened")
		b.interact(b.slot)
		b.click("Keringkan")
		b.click("Batal")
		assert(#server.core.getInitialState(202).state.flowers == 1)
		b.click("Keringkan")
		b.click("Keringkan")
		assert(b.find("Judul").Text == "Album kenangan")
		assert(#server.core.getInitialState(202).state.memoryAlbum == 1)
		b.click("Daisy Putih  +1\nDikeringkan 14/11/2023")
		assert(b.find("Judul").Text == "Kenangan")
		a.stop()
		b.stop()
	end)
	test(
		"Draf 12 tangkai bertahan saat layar berputar dan validasi jarak menolak pembayaran",
		function()
			local server = newServer()
			local app = Harness.new(server)(101, 360, 740)
			app.interact(app.shop)
			app.click("Daisy Putih\n8 koin")
			local example = app.find("Contoh")
			for _ = 1, 12 do
				app.click("+ Tangkai · 8")
			end
			assert(app.find("Contoh") == example)
			assert(not app.find("+ Tangkai · 8").Active)
			app.click("Susun (12)")
			app.click("Pot")
			app.resize(844, 390)
			assert(app.find("Kanan").Visible and app.find("Tangkai12"))
			app.click("Untukku")
			server.nearFlorist[101] = false
			app.click("Bayar 96 koin")
			assert(
				app.find("Koin").Text == "100 koin" and app.find("Judul").Text == "Periksa pesanan"
			)
			server.nearFlorist[101] = true
			app.click("Bayar 96 koin")
			local data = server.core.getInitialState(101).state
			assert(data.coins == 4 and #data.flowers == 1)
			local bouquet = data.flowers[1].bouquet
			assert(#bouquet.speciesIds == 12 and bouquet.format == "PotBud")
			app.stop()
		end
	)

	test("Penerima offline ditemukan lewat nama akun dan mendapat kuncup vas saat masuk", function()
		local server = newServer()
		local launch = Harness.new(server)
		local a = launch(101, 360, 740)
		a.interact(a.shop)
		a.click("+ Tangkai · 10")
		a.click("Susun (1)")
		a.click("Vas")
		a.click("Kirim hadiah")
		local input = a.find("Akun")
		input.Text = "@Budi"
		a.fire(input, "Text").fire()
		a.click("Cari akun")
		assert(a.find("Judul").Text == "Periksa pesanan")
		a.click("Bayar 10 koin")
		assert(server.core.getInitialState(101).state.outbox[1].status == "Queued")
		local b = launch(202, 360, 740)
		assert(b.find("Jurnal").Text == "Hadiah (1)")
		local state = server.core.getInitialState(202).state
		assert(#state.flowers == 0 and state.inbox[1].bouquet.format == "VaseBud")
		a.stop()
		b.stop()
	end)

	test("Seluruh katalog memiliki sel pixel art unik di tiga tahap", function()
		local app = Harness.new(newServer())(101, 400, 816)
		local art = app.modules.FlowerArt
		local atlas = rb.Instance.new("Folder")
		local cells = {}
		for _, stage in ipairs({ "Buds", "Opening", "Flowers" }) do
			for _, item in ipairs(stock.SpeciesList) do
				local key, size, x, y = art.cell(item.id, stage)
				local cell = key .. "/" .. x .. "/" .. y
				assert(not cells[cell])
				cells[cell] = true
				local extra = key:sub(1, 2) == "V9"
				assert(
					x + size <= (if extra then 800 else 1254)
						and y + size <= (if extra then 480 else 1254)
				)
				atlas:SetAttribute(key, "rbxassetid://123")
				local icon = rb.Instance.new("Frame")
				art.icon(icon, item.id, stage, atlas)
				assert(icon.Kelopak.ResampleMode == rb.Enum.ResamplerMode.Pixelated)
				assert(icon.Kelopak.ImageRectOffset == rb.Vector2.new(x, y))
				assert(icon.Kelopak.ImageRectSize == rb.Vector2.new(size, size))
				icon:Destroy()
			end
		end
		app.stop()
	end)

	test(
		"Pukul 06.00 memakai pertengahan preset tanpa mengubah properti yang tidak berpasangan",
		function()
			local app = Harness.new(newServer())(101, 360, 720)
			local function folder(parent, name)
				local f = rb.Instance.new("Folder")
				f.Name = name
				f.Parent = parent
				return f
			end
			local presets = folder(app.lighting, "LioraPresets")
			local bloom = rb.Instance.new("BloomEffect")
			bloom.Parent = app.lighting
			app.lighting.FogEnd = 500
			for i, phase in ipairs({ "Dawn", "Morning" }) do
				local f = folder(presets, phase)
				f:SetAttribute("Brightness", i * 2)
				folder(f, "BloomEffect"):SetAttribute("Intensity", i)
				local value = rb.Instance.new("Color3Value")
				value.Name = "Ambient"
				value.Value = rb.Color3.new(i / 2, 0, 0)
				value.Parent = f
			end
			presets.Dawn:SetAttribute("FogEnd", 800)
			app.setEpoch(1700000000 - 6 * 90)
			assert(app.lighting.Brightness == 3 and bloom.Intensity == 1.5)
			assert(app.lighting.Ambient.R == 0.75 and app.lighting.FogEnd == 500)
			assert(presets.Morning:GetAttribute("Brightness") == 4)
			app.stop()
		end
	)

	test("Kedua bahu R6 ikut membawa bunga dan kembali normal saat dilepas atau respawn", function()
		local app = Harness.new(newServer())(101, 360, 720)
		local avatar = rb.Instance.new("Model")
		local torso = rb.Instance.new("Part")
		torso.Name = "Torso"
		torso.Parent = avatar
		local identity = rb.CFrame.new()
		for _, side in ipairs({ "Left", "Right" }) do
			local motor = rb.Instance.new("Motor6D")
			motor.Name = side .. " Shoulder"
			motor.C0 = identity
			motor.Transform = identity
			motor.Parent = torso
		end
		local left, right = torso["Left Shoulder"], torso["Right Shoulder"]
		app.me.CharacterAdded.fire(avatar)
		local flower = rb.Instance.new("Model")
		flower.Name = "LioraFlower_f1"
		flower:SetAttribute("FlowerId", "f1")
		flower.Parent = avatar
		avatar.ChildAdded.fire(flower)
		app.run.PreSimulation.fire(0.25)
		assert(left.Transform ~= identity and right.Transform ~= identity)
		app.run.PreAnimation.fire()
		assert(left.Transform == identity and right.Transform == identity)
		app.run.PreSimulation.fire(0.25)
		flower.Parent = nil
		avatar.ChildRemoved.fire(flower)
		assert(left.Transform == identity and right.Transform == identity)
		flower.Parent = avatar
		app.me.CharacterAdded.fire(avatar)
		app.run.PreSimulation.fire(0.25)
		assert(right.Transform ~= identity)
		app.me.CharacterRemoving.fire(avatar)
		assert(left.Transform == identity and right.Transform == identity)
		app.stop()
	end)

	test(
		"Revisi tertinggi menang, satu transaksi aktif dan gangguan koneksi hanya mengulang baca",
		function()
			local queue: { () -> () } = {}
			local function schedule(fn)
				table.insert(queue, fn)
			end
			local function nextTask()
				assert(table.remove(queue, 1))()
			end
			local events: { [string]: any } = {}
			for _, name in pairs(remotes.Events) do
				events[name] = Harness.signal()
			end
			local reads, writes, applied, toasts = 0, 0, 0, 0
			local revision, busy = -1, false
			local client = sync.connect(
				{
					WaitForChild = function(_, name)
						if events[name] then
							return { OnClientEvent = events[name] }
						end
						return {
							InvokeServer = function()
								if name == "GetInitialState" then
									reads += 1
									if reads == 1 then
										return { ok = false }
									end
									if reads == 2 then
										events.ProfileSnapshot.fire({ revision = 5 })
									end
									return {
										ok = true,
										state = {
											revision = if reads == 2 then 1 else 6,
										},
									}
								end
								writes += 1
								error("Koneksi putus sesudah pembayaran")
							end,
						}
					end,
				},
				remotes,
				{
					snapshot = function(state)
						revision = state.revision
						applied += 1
					end,
					uncertain = function(name)
						assert(name == "CraftSelfBouquet")
					end,
					busy = function(value)
						busy = value
					end,
					loading = function(retry)
						assert(retry)
					end,
					toast = function()
						toasts += 1
					end,
				},
				{
					delay = function(_, fn)
						schedule(fn)
					end,
					spawn = schedule,
				}
			)
			local function pay()
				client.submit("CraftSelfBouquet", {}, function()
					error("Belum ada jawaban server")
				end)
			end
			nextTask()
			pay()
			assert(not busy and reads == 1)
			nextTask()
			nextTask()
			events.ProfileSnapshot.fire({ revision = 5 })
			assert(revision == 5 and applied == 1)
			pay()
			pay()
			assert(busy and #queue == 1)
			nextTask()
			nextTask()
			assert(not busy and writes == 1 and reads == 3 and revision == 6)
			for _ = 1, 20 do
				events.GiftReceived.fire({})
			end
			assert(#queue == 1)
			nextTask()
			assert(toasts == 2)
			client.destroy()
			events.ProfileSnapshot.fire({ revision = 7 })
			pay()
			assert(revision == 6 and #queue == 0)
		end
	)

	test(
		"UI Cozy Tactile: tombol SimpanCepat di dock, lencana hadiah, dan label dalam Wajah sinkron",
		function()
			local server = newServer()
			local launch = Harness.new(server)
			local a = launch(101, 360, 740)
			local b = launch(202, 360, 740)

			-- Awalnya tidak membawa bunga dan tidak ada hadiah
			assert(not a.find("SimpanCepat").Visible)
			assert(not b.find("LencanaHadiah").Visible)

			-- A beli bunga sendiri lalu klik Bawa -> SimpanCepat muncul di dock bawah
			a.interact(a.shop)
			a.click("+ Tangkai · 10")
			a.click("Susun (1)")
			a.click("Untukku")
			a.click("Bayar 10 koin")
			a.click("Mawar Merah\nTersimpan  ·  Buket")
			a.click("Bawa")
			assert(a.find("SimpanCepat").Visible)
			assert(server.core.getInitialState(101).state.carriedFlowerId ~= nil)

			-- 1 klik SimpanCepat langsung menyimpan bunga tanpa buka buku
			a.click("SimpanCepat")
			assert(not a.find("SimpanCepat").Visible)
			assert(server.core.getInitialState(101).state.carriedFlowerId == nil)

			-- A kirim hadiah ke B -> LencanaHadiah dan LabelTombol di dalam Wajah ikut terbarui
			a.interact(a.shop)
			a.click("+ Tangkai · 10")
			a.click("Susun (1)")
			a.click("Kirim hadiah")
			a.click("Budi\n@Budi")
			a.click("Bayar 10 koin")
			assert(b.find("LencanaHadiah").Visible)
			local jurnal = b.find("Jurnal")
			local label = jurnal:FindFirstChild("LabelTombol", true)
			assert(label and label.Text == "Hadiah (1)")
			a.stop()
			b.stop()
		end
	)

	test("Daylight menemukan efek via ClassName dan FlowerArt mendukung CellSize kustom", function()
		local app = Harness.new(newServer())(101, 844, 390)
		local lighting = app.lighting
		local bloom = rb.Instance.new("BloomEffect")
		bloom.Name = "Bloom"
		bloom.Parent = lighting

		local presets = rb.Instance.new("Folder")
		presets.Name = "LioraPresets"
		presets.Parent = lighting
		for _, spec in ipairs({ { "Dawn", 0.2 }, { "Morning", 0.6 } }) do
			local folder = rb.Instance.new("Folder")
			folder.Name = spec[1]
			folder.Parent = presets
			local fx = rb.Instance.new("BloomEffect")
			fx.Name = "Bloom" -- nama default Roblox Studio tanpa diganti menjadi BloomEffect
			fx:SetAttribute("Intensity", spec[2])
			fx.Parent = folder
		end

		app.setEpoch(1700000000 - 6 * 90)
		assert(math.abs(bloom.Intensity - 0.4) < 1e-4)

		-- Uji CellSize 320 (lembar 960x960 ramah batas 1024px Roblox)
		local atlas = rb.Instance.new("Folder")
		atlas:SetAttribute("CellSize", 320)
		local key, size, x, y = app.modules.FlowerArt.cell("mawar_persik", "Flowers", atlas)
		assert(key == "Flowers" and size == 320 and x == 320 and y == 640)
		app.stop()
	end)
end
