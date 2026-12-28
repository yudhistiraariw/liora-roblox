--!strict

local Journal = {}
local phases: { [string]: string } = {
	Dawn = "Fajar",
	Morning = "Pagi",
	Midday = "Siang",
	Afternoon = "Sore",
	GoldenHour = "Senja",
	Evening = "Malam",
	LateNight = "Larut",
}
local formats: { [string]: string } =
	{ Bouquet = "Buket", VaseBud = "Kuncup vas", PotBud = "Kuncup pot" }

function Journal.new(deps: any)
	local ui: any = {
		current = "",
		data = nil,
		catalog = deps.catalog,
		care = deps.care,
		paper = deps.paper,
		art = deps.art,
		atlas = deps.atlas,
		players = deps.players,
		F = deps.remotes.Functions,
		now = function()
			return math.floor(workspace:GetServerTimeNow())
		end,
		format = function(key: string)
			return formats[key]
		end,
	}
	local busy = false
	local pending = false
	local dirtySnapshot = false
	local lastCoins: number? = nil
	local function open()
		if ui.current ~= "" or busy then
			return
		end
		if not ui.data then
			ui.toast("Menunggu profil Liora. Buku akan terbuka saat profil siap.")
			pending = true
			return
		end
		ui.go(if #ui.data.inbox > 0 then "inbox" else "flowers")
	end
	local function quickStore()
		if busy or not ui.data or not ui.data.carriedFlowerId then
			return
		end
		ui.submit(ui.F.MoveFlower, {
			flowerId = ui.data.carriedFlowerId,
			target = "Store",
		}, function()
			ui.toast("Bunga kembali tersimpan.")
		end)
	end
	local shell = deps.paper.new(deps.playerGui, open, function()
		ui.back()
	end, function()
		ui.close()
	end, quickStore)
	ui.page = shell.page
	ui.toast = shell.toast
	ui.wide = function()
		return shell.root.AbsoluteSize.X >= 644
	end
	ui.height = function()
		return math.clamp(math.floor(shell.root.AbsoluteSize.Y * 0.38), 172, 252)
	end
	local book = deps.book.new(ui)
	local florist = deps.florist.new(ui)
	local function render(top: boolean?)
		if ui.current == "" then
			return
		end
		local page: ((boolean) -> ())? = florist[ui.current]
		if page then
			page(top == true)
		else
			book.render(top == true)
		end
	end
	ui.redraw = render

	function ui.go(name: string)
		book.stopWaiting()
		dirtySnapshot = false
		ui.current = name
		render(true)
	end
	function ui.close()
		if busy then
			return
		end
		book.stopWaiting()
		dirtySnapshot = false
		ui.current = ""
		shell.close()
	end
	function ui.back()
		if busy then
			return
		end
		if florist[ui.current] and ui.current ~= "shop" then
			florist.back()
		elseif ui.current == "detail" or ui.current == "memory" or ui.current == "dry" then
			book.back()
		else
			ui.close()
		end
	end
	local function ready()
		if not ui.data then
			ui.toast("Profil sedang dimuat. Coba lagi sebentar.")
		end
		return ui.current == "" and ui.data ~= nil and not busy
	end
	function ui.shop()
		if ready() then
			ui.go("shop")
		end
	end
	function ui.slot(id: string, light: number)
		if ready() then
			book.openSlot(id, light)
		end
	end
	ui.lostSlot = book.lostSlot

	function ui.loading(retrying: boolean)
		if not ui.data then
			shell.balance.Text = if retrying then "Menghubungkan..." else "Memuat..."
		end
	end
	local blocker = deps.paper.frame(
		shell.root,
		"Menunggu",
		deps.paper.colors.ink,
		UDim2.fromScale(1, 1),
		nil,
		0
	)
	blocker.Active = true
	blocker.Visible = false
	blocker.BackgroundTransparency = 0.62
	blocker.ZIndex = 4
	function ui.busy(value: boolean)
		busy = value
		blocker.Visible = value
		if not value and dirtySnapshot then
			dirtySnapshot = false
			if not book.onSnapshot() and ui.current ~= "" and ui.current ~= "recipient" then
				render()
			end
		end
	end

	function ui.uncertain(name: string)
		-- Hindari ketukan kedua pada Bayar bila jawaban hilang.
		ui.go(
			if name == ui.F.CraftAndSendBouquet
				then "sent"
				elseif name == ui.F.DryFlowerToAlbum then "album"
				else "flowers"
		)
	end

	function ui.snapshot(state: any)
		local coinsChanged = lastCoins ~= nil and lastCoins ~= state.coins
		lastCoins = state.coins
		ui.data = state
		shell.balance.Text = state.coins .. " koin"
		if coinsChanged then
			shell.popCoins()
		end
		shell.setBookText(
			if #state.inbox > 0 then "Hadiah (" .. #state.inbox .. ")" else "Buku bunga"
		)
		shell.setInboxCount(#state.inbox)
		shell.setCarrying(state.carriedFlowerId ~= nil)
		if pending then
			pending = false
			open()
		elseif busy then
			dirtySnapshot = true
		elseif not book.onSnapshot() and ui.current ~= "recipient" then
			render()
		end
	end

	local lastMinute = -1
	local lastCare = ui.now()
	function ui.clock(snapshot: any)
		local minute = math.floor(snapshot.villageHour * 60)
		if minute ~= lastMinute then
			lastMinute = minute
			shell.clock.Text = string.format(
				"%02d.%02d  ·  %s",
				math.floor(minute / 60),
				minute % 60,
				phases[snapshot.phase]
			)
			shell.setSkyNight(snapshot.isNight == true)
		end
		if
			(ui.current == "detail" or ui.current == "flowers")
			and not busy
			and ui.now() - lastCare >= 60
		then
			lastCare = ui.now()
			render()
		end
	end

	local wide = ui.wide()
	local resize = shell.root:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if wide ~= ui.wide() then
			wide = ui.wide()
			render(true)
		end
	end)
	local debugLabel: TextLabel? = nil
	local key = deps.input.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.ButtonB or input.KeyCode == Enum.KeyCode.Backspace then
			ui.back()
		elseif input.KeyCode == Enum.KeyCode.B and ui.current == "" then
			open()
		elseif input.KeyCode == Enum.KeyCode.F6 and deps.debugScript then
			if debugLabel then
				debugLabel:Destroy()
				debugLabel = nil
			else
				local info = Instance.new("TextLabel")
				info.Name = "BindingStudio"
				info.Size = UDim2.fromOffset(210, 34)
				info.Position = UDim2.fromOffset(10, 68)
				info.BackgroundColor3 = deps.paper.colors.edge
				info.TextColor3 = deps.paper.colors.paper
				info.TextSize = 16
				info.Parent = shell.root
				debugLabel = info
			end
		end
	end)
	local function counts()
		if debugLabel then
			debugLabel.Text = string.format(
				"Toko %d   /   Slot sendiri %d",
				deps.debugScript:GetAttribute("Bound_LioraShop") or 0,
				deps.debugScript:GetAttribute("Bound_LioraFlowerSlot") or 0
			)
		end
	end
	local clock = ui.clock
	ui.clock = function(snapshot)
		clock(snapshot)
		counts()
	end
	function ui.destroy()
		resize:Disconnect()
		key:Disconnect()
		shell.gui:Destroy()
	end
	return ui
end

return Journal
