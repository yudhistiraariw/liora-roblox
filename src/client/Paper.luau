--!strict

-- Sistem UI Cozy Tactile Roblox untuk Liora:
-- Panel berlapis hangat, tombol 3D dengan bibir bawah & highlight (label di dalam Wajah agar
-- tidak pernah tertutup ZIndexBehavior.Sibling dan ikut turun saat ditekan), font FredokaOne + Nunito,
-- HUD pil + dock jempol bawah, header pita menonjol, tombol tutup bulat, dan animasi TweenService.

local TweenService = game:GetService("TweenService")

local Paper = {}
local hex = Color3.fromHex

local colors = {
	ink = hex("4A2E2B"),
	edge = hex("5B362E"),
	wood = hex("8F523E"),
	woodDark = hex("69382B"),
	paper = hex("FBEAC7"),
	paperLow = hex("F2D7A4"),
	sheet = hex("FFFDF5"),
	sheetLow = hex("F7EBD2"),
	peach = hex("FCE0AE"),
	peachLow = hex("EFC27B"),
	moss = hex("4E9368"),
	mossLow = hex("377450"),
	rose = hex("DF6F79"),
	roseLow = hex("BE4E5B"),
	muted = hex("7D5D50"),
	sage = hex("D8ECC3"),
	sageLow = hex("BEDBA2"),
	gold = hex("FFD16E"),
	goldLow = hex("F0AA3E"),
	sky = hex("58A7AD"),
	skyLow = hex("3E858C"),
	creamBorder = hex("DEC397"),
	shadow = hex("3A211C"),
}
Paper.colors = colors

type ToneSpec = {
	top: Color3,
	bottom: Color3,
	lip: Color3,
	text: Color3,
	stroke: Color3,
	textOutline: boolean,
}

local tones: { [string]: ToneSpec } = {
	moss = {
		top = hex("59A174"),
		bottom = hex("3D7D57"),
		lip = hex("255238"),
		text = colors.sheet,
		stroke = hex("2A4E38"),
		textOutline = true,
	},
	gold = {
		top = hex("FFDA80"),
		bottom = hex("F0AA3D"),
		lip = hex("BA761D"),
		text = colors.ink,
		stroke = hex("784A1A"),
		textOutline = false,
	},
	rose = {
		top = hex("E87E88"),
		bottom = hex("C35260"),
		lip = hex("8A313D"),
		text = colors.sheet,
		stroke = hex("6B2530"),
		textOutline = true,
	},
	wood = {
		top = hex("9E5D47"),
		bottom = hex("774132"),
		lip = hex("51281E"),
		text = colors.sheet,
		stroke = colors.ink,
		textOutline = true,
	},
	peach = {
		top = hex("FFE8BE"),
		bottom = hex("F2C887"),
		lip = hex("C69351"),
		text = colors.ink,
		stroke = hex("7B5233"),
		textOutline = false,
	},
	sage = {
		top = hex("E0F2CC"),
		bottom = hex("C2DFA4"),
		lip = hex("8DAF6E"),
		text = colors.ink,
		stroke = hex("4E6D3B"),
		textOutline = false,
	},
	sheet = {
		top = colors.sheet,
		bottom = hex("F8EDD7"),
		lip = hex("DEC499"),
		text = colors.ink,
		stroke = hex("A78764"),
		textOutline = false,
	},
}

local function safeTween(obj: Instance, info: TweenInfo, props: { [string]: any })
	if TweenService == nil then
		return
	end
	pcall(function()
		TweenService:Create(obj, info, props):Play()
	end)
end

local function addCorner(obj: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = obj
end

local function addStroke(obj: GuiObject, thickness: number, color: Color3, transparency: number?)
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Transparency = transparency or 0
	stroke.Parent = obj
	return stroke
end

local function addTextStroke(
	obj: GuiObject,
	thickness: number,
	color: Color3,
	transparency: number?
)
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Transparency = transparency or 0.15
	stroke.Parent = obj
	return stroke
end

local function addGradient(obj: GuiObject, topColor: Color3, bottomColor: Color3)
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new(topColor, bottomColor)
	grad.Parent = obj
	return grad
end

local function panel(obj: GuiObject, color: Color3, radius: number?)
	obj.BackgroundColor3 = color
	obj.BorderSizePixel = 0
	addCorner(obj, radius or 12)
end

local function frame(
	parent: Instance,
	name: string,
	color: Color3?,
	size: UDim2,
	pos: UDim2?,
	radius: number?
): Frame
	local obj = Instance.new("Frame")
	obj.Name = name
	obj.Size = size
	obj.Position = pos or UDim2.new()
	obj.BorderSizePixel = 0
	if color then
		panel(obj, color, radius)
	else
		obj.BackgroundTransparency = 1
	end
	obj.Parent = parent
	return obj
end
Paper.frame = frame

local function text(
	parent: Instance,
	name: string,
	value: string,
	size: number,
	color: Color3,
	display: boolean?
): TextLabel
	local obj = Instance.new("TextLabel")
	obj.Name = name
	obj.BackgroundTransparency = 1
	obj.Size = UDim2.fromScale(1, 1)
	obj.Font = if display then Enum.Font.FredokaOne else Enum.Font.Nunito
	obj.TextSize = size
	obj.TextColor3 = color
	obj.TextWrapped = true
	obj.Text = value
	obj.Parent = parent
	return obj
end

-- Tombol 3D tactile bergaya Cozy Roblox:
-- Wajah tombol (Wajah) duduk 4px di atas bibir 3D bawah, dan teks hidup di dalam Wajah
-- (LabelTombol) agar selalu tampil tajam di atas Wajah dan ikut turun saat ditekan.
local function button(
	parent: Instance,
	name: string,
	value: string,
	fn: (() -> ())?,
	toneName: string?,
	radius: number?
): (TextButton, Frame?, TextLabel?)
	local cornerRadius = radius or 13
	local tone = tones[toneName or "peach"] or tones.peach

	local obj = Instance.new("TextButton")
	obj.Name = name
	obj.Size = UDim2.fromScale(1, 1)
	obj.Font = Enum.Font.FredokaOne
	obj.TextSize = 16
	obj.TextWrapped = true
	obj.Text = value
	obj.AutoButtonColor = false
	obj.Selectable = fn ~= nil
	obj.Active = fn ~= nil

	local face: Frame? = nil
	local faceLabel: TextLabel? = nil

	if fn then
		panel(obj, tone.lip, cornerRadius)
		addStroke(obj, 2, tone.stroke)
		obj.TextColor3 = tone.text
		obj.TextTransparency = 1

		local surface = Instance.new("Frame")
		surface.Name = "Wajah"
		surface.Size = UDim2.new(1, 0, 1, -4)
		surface.Position = UDim2.fromOffset(0, 0)
		surface.ZIndex = 1
		panel(surface, tone.top, math.max(6, cornerRadius - 1))
		addGradient(surface, tone.top, tone.bottom)
		surface.Parent = obj
		face = surface

		local gloss = Instance.new("Frame")
		gloss.Name = "Kilau"
		gloss.Size = UDim2.new(1, -12, 0, 4)
		gloss.Position = UDim2.fromOffset(6, 3)
		gloss.BackgroundColor3 = Color3.new(1, 1, 1)
		gloss.BackgroundTransparency = 0.72
		gloss.BorderSizePixel = 0
		gloss.ZIndex = 1
		addCorner(gloss, 99)
		gloss.Parent = surface

		local label = text(surface, "LabelTombol", value, obj.TextSize, tone.text, true)
		label.Position = UDim2.fromOffset(6, 0)
		label.Size = UDim2.new(1, -12, 1, 0)
		label.ZIndex = 2
		if tone.textOutline then
			addTextStroke(label, 1.5, tone.stroke, 0.25)
		end
		faceLabel = label

		obj:GetPropertyChangedSignal("Text"):Connect(function()
			label.Text = obj.Text
		end)
		obj:GetPropertyChangedSignal("TextSize"):Connect(function()
			label.TextSize = obj.TextSize
		end)

		local scale = Instance.new("UIScale")
		scale.Scale = 1
		scale.Parent = obj

		local hoverInfo = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		local pressInfo = TweenInfo.new(0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		local releaseInfo = TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

		obj.MouseEnter:Connect(function()
			safeTween(scale, hoverInfo, { Scale = 1.03 })
		end)
		obj.MouseLeave:Connect(function()
			safeTween(scale, hoverInfo, { Scale = 1 })
			safeTween(surface, hoverInfo, { Position = UDim2.fromOffset(0, 0) })
		end)
		obj.MouseButton1Down:Connect(function()
			safeTween(scale, pressInfo, { Scale = 0.95 })
			safeTween(surface, pressInfo, { Position = UDim2.fromOffset(0, 3) })
		end)
		obj.MouseButton1Up:Connect(function()
			safeTween(scale, releaseInfo, { Scale = 1 })
			safeTween(surface, releaseInfo, { Position = UDim2.fromOffset(0, 0) })
		end)
		obj.Activated:Connect(function()
			fn()
		end)
	else
		panel(obj, hex("ECDAB8"), cornerRadius)
		addStroke(obj, 1.5, hex("CDB289"), 0.25)
		obj.TextColor3 = colors.muted
	end

	obj.Parent = parent
	return obj, face, faceLabel
end

-- Angka urut ditetapkan per baris agar urutan tetap sama saat font dimuat ulang.
function Paper.row(parent: Instance, height: number, color: Color3?): Frame
	local obj = frame(parent, "Baris", color, UDim2.new(1, 0, 0, height), nil, 14)
	if color then
		addStroke(obj, 1.5, colors.creamBorder, 0.25)
	end
	obj.LayoutOrder = #parent:GetChildren()
	return obj
end

function Paper.line(parent: Instance, value: string, title: boolean?, color: Color3?)
	local obj = text(parent, "Teks", value, if title then 19 else 16, color or colors.ink, title)
	obj.LayoutOrder = #parent:GetChildren()
	obj.Size = UDim2.new(1, 0, 0, if title then 22 else 20)
	obj.AutomaticSize = Enum.AutomaticSize.Y
	obj.TextXAlignment = Enum.TextXAlignment.Left
	return obj
end

-- Item tombol:
-- [1] = label/name, [2] = callback, [3] = tone, [4] = optional renderThumb(frame), [5] = optional swatchColor
function Paper.buttons(parent: Instance, items: { any })
	local width = 1 / #items
	local compactCard = #items >= 2
	for i, item in ipairs(items) do
		local obj, face, faceLabel = button(parent, item[1], item[1], item[2], item[3])
		local host: Instance = face or obj
		if #items == 4 then
			obj.TextSize = 14
			if faceLabel then
				faceLabel.TextSize = 14
			end
		end
		if item[4] then
			-- Kartu bunga visual di dalam Wajah agar seluruh isi kartu ikut turun saat ditekan.
			obj.Text = ""
			if faceLabel then
				faceLabel.Text = ""
			end
			local lines = string.split(item[1], "\n")
			local titleText = lines[1] or item[1]
			local subText = lines[2]

			local medSize = if compactCard then 40 else 48
			local leftOffset = medSize + 14

			local medallion = frame(
				host,
				"Medali",
				colors.sage,
				UDim2.fromOffset(medSize, medSize),
				UDim2.new(0, 7, 0.5, -math.floor(medSize / 2)),
				11
			)
			addGradient(medallion, hex("E7F5D8"), colors.sageLow)
			addStroke(medallion, 1.5, hex("95B87B"), 0.2)
			medallion.ZIndex = 2

			local iconInset = 4
			local thumb = frame(
				medallion,
				"Contoh",
				nil,
				UDim2.fromOffset(medSize - iconInset * 2, medSize - iconInset * 2),
				UDim2.fromOffset(iconInset, iconInset)
			)
			thumb.ZIndex = 3
			item[4](thumb)

			local label =
				text(host, "Jenis", titleText, if compactCard then 13 else 15, obj.TextColor3, true)
			label.Size = UDim2.new(1, -(leftOffset + 6), 0, if subText then 34 else 42)
			label.Position = UDim2.fromOffset(leftOffset, if subText then 7 else 14)
			label.TextXAlignment = Enum.TextXAlignment.Left
			label.TextYAlignment = Enum.TextYAlignment.Center
			label.ZIndex = 2

			if subText then
				local pill = frame(
					host,
					"HargaPil",
					if item[3] == "moss" then hex("2D6646") else hex("FCE4B4"),
					UDim2.new(1, -(leftOffset + 10), 0, 21),
					UDim2.fromOffset(leftOffset, 44),
					99
				)
				pill.ZIndex = 2
				local priceLabel = text(
					pill,
					"Harga",
					subText,
					12,
					if item[3] == "moss" then colors.gold else colors.ink,
					true
				)
				priceLabel.ZIndex = 3
			end
		elseif item[5] then
			-- Kartu pilihan pembungkus / pita dengan contoh warna nyata.
			obj.Text = ""
			if faceLabel then
				faceLabel.Text = ""
			end
			local lines = string.split(item[1], "\n")
			local swatch = frame(
				host,
				"Warna",
				item[5],
				UDim2.fromOffset(24, 24),
				UDim2.new(0, 9, 0.5, -12),
				99
			)
			addStroke(swatch, 2, colors.ink, 0.2)
			swatch.ZIndex = 2

			local label = text(host, "Nama", lines[1] or item[1], 13, obj.TextColor3, true)
			label.Size = UDim2.new(1, -44, 0, 24)
			label.Position = UDim2.fromOffset(39, 5)
			label.TextXAlignment = Enum.TextXAlignment.Left
			label.ZIndex = 2

			if lines[2] then
				local sub = text(
					host,
					"Harga",
					lines[2],
					12,
					if item[3] == "moss" then colors.gold else colors.muted,
					false
				)
				sub.Size = UDim2.new(1, -44, 0, 18)
				sub.Position = UDim2.fromOffset(39, 29)
				sub.TextXAlignment = Enum.TextXAlignment.Left
				sub.ZIndex = 2
			end
		end
		obj.Size = UDim2.new(width, -8, 1, 0)
		obj.Position = UDim2.new((i - 1) * width, 4, 0, 0)
	end
end

function Paper.actions(parent: Instance, items: { any }, height: number?)
	Paper.buttons(Paper.row(parent, height or 48), items)
end

function Paper.meter(parent: Instance, name: string, value: number, tone: Color3)
	local row = Paper.row(parent, 32, colors.sheet)
	local caption =
		text(row, "Nilai", name .. "  " .. math.round(value) .. "%", 15, colors.ink, true)
	caption.Size = UDim2.fromOffset(132, 32)
	caption.Position = UDim2.fromOffset(10, 0)
	caption.TextXAlignment = Enum.TextXAlignment.Left
	local track =
		frame(row, "Skala", hex("EAD4AC"), UDim2.new(1, -152, 0, 14), UDim2.fromOffset(142, 9), 99)
	addStroke(track, 1.5, hex("C8AA7D"), 0.25)
	local fill =
		frame(track, "Isi", tone, UDim2.fromScale(math.clamp(value / 100, 0, 1), 1), nil, 99)
	addGradient(fill, tone:Lerp(Color3.new(1, 1, 1), 0.18), tone)
	local shine = frame(
		fill,
		"Kilau",
		Color3.new(1, 1, 1),
		UDim2.new(1, -6, 0, 3),
		UDim2.fromOffset(3, 2),
		99
	)
	shine.BackgroundTransparency = 0.6
end

function Paper.input(parent: Instance, value: string): TextBox
	local row = Paper.row(parent, 50, colors.sheet)
	addStroke(row, 2, colors.creamBorder)
	local field = Instance.new("TextBox")
	field.Name = "Akun"
	field.ClearTextOnFocus = false
	field.Position = UDim2.fromOffset(12, 0)
	field.Size = UDim2.new(1, -24, 1, 0)
	field.BackgroundTransparency = 1
	field.Font = Enum.Font.Nunito
	field.TextSize = 17
	field.PlaceholderText = "@nama akun atau ID Roblox"
	field.PlaceholderColor3 = colors.muted
	field.TextColor3 = colors.ink
	field.Text = value
	field.Parent = row
	return field
end

local function column(parent: Instance, name: string)
	local list = Instance.new("ScrollingFrame")
	list.Name = name
	list.BorderSizePixel = 0
	list.BackgroundTransparency = 1
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.ScrollBarThickness = 5
	list.ScrollBarImageColor3 = hex("B4885F")
	list.Parent = parent
	return list
end

local function reset(list: ScrollingFrame, top: boolean)
	list:ClearAllChildren()
	if top then
		list.CanvasPosition = Vector2.zero
	end
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 10)
	padding.PaddingBottom = UDim.new(0, 14)
	padding.PaddingLeft = UDim.new(0, 10)
	padding.PaddingRight = UDim.new(0, 12)
	padding.Parent = list
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 10)
	layout.Parent = list
end

function Paper.new(
	playerGui: PlayerGui,
	open: () -> (),
	back: () -> (),
	close: () -> (),
	quickStore: (() -> ())?
)
	local gui = Instance.new("ScreenGui")
	gui.Name = "Liora"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.DisplayOrder = 20

	local root = frame(gui, "Layar", nil, UDim2.fromScale(1, 1))

	-- HUD Kiri Atas: dua pil hangat (Jam Desa + Dompet Koin) tanpa menutupi dunia 3D.
	local hud = frame(root, "Desa", nil, UDim2.fromOffset(220, 82), UDim2.fromOffset(12, 10))

	local clockPill =
		frame(hud, "PilJam", hex("4C2F2B"), UDim2.fromOffset(172, 34), UDim2.fromOffset(0, 0), 99)
	clockPill.BackgroundTransparency = 0.12
	addStroke(clockPill, 2, hex("F1C97A"), 0.15)
	local skyDot = frame(
		clockPill,
		"IkonWaktu",
		colors.gold,
		UDim2.fromOffset(18, 18),
		UDim2.fromOffset(8, 8),
		99
	)
	addStroke(skyDot, 1.5, colors.sheet, 0.3)
	local clock = text(clockPill, "Jam", "L I O R A", 15, hex("FFE7A0"), true)
	clock.Size = UDim2.new(1, -36, 1, 0)
	clock.Position = UDim2.fromOffset(32, 0)
	clock.TextXAlignment = Enum.TextXAlignment.Left

	local coinPill =
		frame(hud, "PilKoin", colors.paper, UDim2.fromOffset(146, 36), UDim2.fromOffset(0, 42), 99)
	addGradient(coinPill, colors.sheet, colors.paper)
	addStroke(coinPill, 2, colors.ink)
	local coinScale = Instance.new("UIScale")
	coinScale.Scale = 1
	coinScale.Parent = coinPill
	local coinIcon = frame(
		coinPill,
		"IkonKoin",
		colors.gold,
		UDim2.fromOffset(22, 22),
		UDim2.fromOffset(7, 7),
		99
	)
	addGradient(coinIcon, hex("FFE48C"), hex("E79C2B"))
	addStroke(coinIcon, 1.5, hex("8A5416"))
	local coinShine = frame(
		coinIcon,
		"KilauKoin",
		colors.sheet,
		UDim2.fromOffset(6, 6),
		UDim2.fromOffset(4, 3),
		99
	)
	coinShine.BackgroundTransparency = 0.35
	local balance = text(coinPill, "Koin", "Memuat...", 16, colors.ink, true)
	balance.Size = UDim2.new(1, -40, 1, 0)
	balance.Position = UDim2.fromOffset(35, 0)
	balance.TextXAlignment = Enum.TextXAlignment.Left

	-- HUD Dock Bawah-Tengah (meta Roblox ramah jempol HP 320px maupun PC).
	local dock = frame(root, "DockBawah", nil, UDim2.fromOffset(272, 56), UDim2.new(0.5, 0, 1, -12))
	dock.AnchorPoint = Vector2.new(0.5, 1)

	local book, _, bookLabel = button(dock, "Jurnal", "Buku bunga", open, "gold", 16)
	book.AnchorPoint = Vector2.new(0.5, 0.5)
	book.Size = UDim2.fromOffset(164, 52)
	book.Position = UDim2.fromScale(0.5, 0.5)
	book.TextSize = 17
	if bookLabel then
		bookLabel.TextSize = 17
	end

	local giftBadge = frame(
		book,
		"LencanaHadiah",
		colors.rose,
		UDim2.fromOffset(24, 24),
		UDim2.new(1, -14, 0, -8),
		99
	)
	addStroke(giftBadge, 2, colors.sheet)
	giftBadge.Visible = false
	giftBadge.ZIndex = 4
	local badgeText = text(giftBadge, "Jumlah", "!", 13, colors.sheet, true)
	badgeText.ZIndex = 5

	local carryQuick: TextButton? = nil
	if quickStore then
		local q, _, qLabel = button(dock, "SimpanCepat", "Simpan", quickStore, "peach", 16)
		q.AnchorPoint = Vector2.new(0, 0.5)
		q.Size = UDim2.fromOffset(92, 48)
		q.Position = UDim2.new(0.5, 36, 0.5, 0)
		q.TextSize = 15
		if qLabel then
			qLabel.TextSize = 15
		end
		q.Visible = false
		carryQuick = q
	end

	-- Tirai & Jendela Modal Storybook Cozy.
	local shade = frame(root, "Tirai", hex("2E1C21"), UDim2.fromScale(1, 1), nil, 0)
	shade.BackgroundTransparency = 0.42
	shade.Active = true
	shade.Visible = false
	shade.ZIndex = 2

	local windowWrap =
		frame(shade, "BingkaiBuku", nil, UDim2.new(1, -24, 1, -36), UDim2.new(0.5, 0, 0.5, 8))
	windowWrap.AnchorPoint = Vector2.new(0.5, 0.5)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(840, 620)
	limit.Parent = windowWrap
	local modalScale = Instance.new("UIScale")
	modalScale.Scale = 1
	modalScale.Parent = windowWrap

	local dropShadow = frame(
		windowWrap,
		"Bayangan",
		colors.shadow,
		UDim2.new(1, 4, 1, 4),
		UDim2.fromOffset(-2, 6),
		20
	)
	dropShadow.BackgroundTransparency = 0.52
	dropShadow.ZIndex = 0

	local window = frame(windowWrap, "Buku", colors.paper, UDim2.fromScale(1, 1), nil, 18)
	window.Active = true
	window.ZIndex = 1
	addGradient(window, colors.paper, colors.paperLow)
	addStroke(window, 3, colors.ink)

	local innerTrim =
		frame(window, "BingkaiDalam", nil, UDim2.new(1, -12, 1, -12), UDim2.fromOffset(6, 6), 14)
	addStroke(innerTrim, 1.5, hex("FFF6DF"), 0.35)
	innerTrim.ZIndex = 1

	-- Pita Judul Kayu Menonjol di Atas.
	local header = frame(
		windowWrap,
		"Sampul",
		colors.wood,
		UDim2.new(0.68, 0, 0, 50),
		UDim2.new(0.5, 0, 0, -20),
		16
	)
	header.AnchorPoint = Vector2.new(0.5, 0)
	header.ZIndex = 3
	addGradient(header, hex("A4614B"), colors.woodDark)
	addStroke(header, 3, colors.ink)
	local headerLimit = Instance.new("UISizeConstraint")
	headerLimit.MinSize = Vector2.new(196, 48)
	headerLimit.MaxSize = Vector2.new(420, 52)
	headerLimit.Parent = header
	local headerGloss = frame(
		header,
		"KilauSampul",
		Color3.new(1, 1, 1),
		UDim2.new(1, -24, 0, 4),
		UDim2.fromOffset(12, 4),
		99
	)
	headerGloss.BackgroundTransparency = 0.78
	headerGloss.ZIndex = 4

	local title = text(header, "Judul", "", 21, colors.sheet, true)
	title.Size = UDim2.new(1, -24, 1, 0)
	title.Position = UDim2.fromOffset(12, 0)
	title.ZIndex = 5
	addTextStroke(title, 2, colors.ink, 0.15)

	-- Tombol Kembali (kiri atas) & Tombol Tutup Bulat Mawar (kanan atas menonjol).
	local prev, _, prevLabel = button(windowWrap, "Kembali", "<", back, "peach", 99)
	prev.Position = UDim2.fromOffset(-8, -14)
	prev.Size = UDim2.fromOffset(46, 46)
	prev.TextSize = 24
	if prevLabel then
		prevLabel.TextSize = 24
	end
	prev.ZIndex = 4

	local quit, _, quitLabel = button(windowWrap, "Tutup", "X", close, "rose", 99)
	quit.AnchorPoint = Vector2.new(1, 0)
	quit.Position = UDim2.new(1, 10, 0, -14)
	quit.Size = UDim2.fromOffset(48, 48)
	quit.TextSize = 22
	if quitLabel then
		quitLabel.TextSize = 22
	end
	quit.ZIndex = 4

	-- Area isi & kartu kanan/kiri.
	local body = frame(window, "Isi", nil, UDim2.new(1, -20, 1, -116), UDim2.fromOffset(10, 40))
	body.ZIndex = 2

	local leftCard = frame(body, "KartuKiri", colors.sheet, UDim2.fromScale(1, 1), nil, 14)
	addGradient(leftCard, colors.sheet, colors.sheetLow)
	addStroke(leftCard, 1.5, colors.creamBorder, 0.25)

	local left = column(leftCard, "Kiri")
	left.Size = UDim2.fromScale(1, 1)

	local right = column(body, "Kanan")

	local footer = frame(window, "Aksi", nil, UDim2.new(1, -20, 0, 52), UDim2.new(0, 10, 1, -62))
	footer.ZIndex = 3

	-- Toast pil mengambang halus di atas tengah.
	local banner =
		frame(root, "Pesan", colors.ink, UDim2.new(1, -32, 0, 52), UDim2.new(0.5, 0, 0, 12), 99)
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Visible = false
	banner.ZIndex = 6
	addGradient(banner, hex("5F3B34"), colors.ink)
	addStroke(banner, 2.5, colors.gold)
	local clamp = Instance.new("UISizeConstraint")
	clamp.MaxSize = Vector2.new(480, 54)
	clamp.Parent = banner
	local notice = text(banner, "Kabar", "", 16, colors.sheet, true)
	notice.Position = UDim2.fromOffset(18, 0)
	notice.Size = UDim2.new(1, -36, 1, 0)
	notice.ZIndex = 7

	gui.Parent = playerGui

	local lastMessage = 0
	local wasOpen = false
	local shell = {
		gui = gui,
		root = root,
		clock = clock,
		balance = balance,
		book = book,
		shade = shade,
	}

	function shell.setBookText(value: string)
		book.Text = value
		if bookLabel then
			bookLabel.Text = value
		end
	end

	function shell.setSkyNight(isNight: boolean)
		skyDot.BackgroundColor3 = if isNight then hex("A7B8FF") else colors.gold
	end

	function shell.setInboxCount(count: number)
		giftBadge.Visible = count > 0
		if count > 0 then
			badgeText.Text = if count > 9 then "9+" else tostring(count)
		end
	end

	function shell.setCarrying(carrying: boolean)
		if carryQuick then
			carryQuick.Visible = carrying
			book.Position = if carrying
				then UDim2.new(0.5, -50, 0.5, 0)
				else UDim2.fromScale(0.5, 0.5)
			book.Size = if carrying then UDim2.fromOffset(152, 52) else UDim2.fromOffset(164, 52)
		end
	end

	function shell.popCoins()
		coinScale.Scale = 1.12
		safeTween(
			coinScale,
			TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = 1 }
		)
	end

	function shell.toast(message: string)
		lastMessage += 1
		local stamp = lastMessage
		banner.Visible = true
		banner.Position = UDim2.new(0.5, 0, 0, -10)
		notice.Text = message
		safeTween(
			banner,
			TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Position = UDim2.new(0.5, 0, 0, 12) }
		)
		task.delay(3, function()
			if gui.Parent and stamp == lastMessage then
				banner.Visible = false
			end
		end)
	end

	function shell.close()
		wasOpen = false
		shade.Visible = false
		left:ClearAllChildren()
		right:ClearAllChildren()
		footer:ClearAllChildren()
	end

	function shell.page(name: string, canBack: boolean, top: boolean)
		if not wasOpen then
			wasOpen = true
			modalScale.Scale = 0.88
			safeTween(
				modalScale,
				TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ Scale = 1 }
			)
		end
		shade.Visible = true
		title.Text = name
		title.TextSize = if root.AbsoluteSize.X < 360 then 18 else 21
		prev.Visible = canBack
		local wide = root.AbsoluteSize.X >= 644
		leftCard.Size = UDim2.new(if wide then 0.43 else 1, if wide then -6 else 0, 1, 0)
		right.Visible = wide
		right.Position = UDim2.new(0.43, 6, 0, 0)
		right.Size = UDim2.new(0.57, -6, 1, 0)
		reset(left, top)
		reset(right, top)
		footer:ClearAllChildren()
		return left, if wide then right else left, footer
	end

	return shell
end

return Paper
