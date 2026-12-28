--!strict

-- Komponen jurnal. Kontrol sentuh setinggi minimal 44 px, isi panjang digulir.
local Paper = {}
local hex = Color3.fromHex
local colors = {
	ink = hex("482d36"),
	edge = hex("653b36"),
	wood = hex("8b4d40"),
	paper = hex("ffedcb"),
	sheet = hex("fff8e5"),
	peach = hex("f7dba7"),
	moss = hex("326154"),
	rose = hex("9e4352"),
	muted = hex("745448"),
	sage = hex("cee0ba"),
	gold = hex("ffd381"),
	sky = hex("53989d"),
}
Paper.colors = colors
local function panel(obj: GuiObject, color: Color3)
	obj.BackgroundColor3 = color
	obj.BorderSizePixel = 0
	local corners = Instance.new("UICorner")
	corners.CornerRadius = UDim.new(0, 6)
	corners.Parent = obj
end

local function outline(obj: GuiObject, width: number)
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = colors.edge
	stroke.Thickness = width
	stroke.Parent = obj
end

local function frame(
	parent: Instance,
	name: string,
	color: Color3?,
	size: UDim2,
	pos: UDim2?
): Frame
	local obj = Instance.new("Frame")
	obj.Name = name
	obj.Size = size
	obj.Position = pos or UDim2.new()
	if color then
		panel(obj, color)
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
	bold: boolean?
): TextLabel
	local obj = Instance.new("TextLabel")
	obj.Name = name
	obj.BackgroundTransparency = 1
	obj.Size = UDim2.fromScale(1, 1)
	obj.Font = if bold then Enum.Font.GothamBold else Enum.Font.GothamMedium
	obj.TextSize = size
	obj.TextColor3 = color
	obj.TextWrapped = true
	obj.Text = value
	obj.Parent = parent
	return obj
end

local function button(
	parent: Instance,
	name: string,
	value: string,
	fn: (() -> ())?,
	tone: string?
): TextButton
	local obj = Instance.new("TextButton")
	obj.Name = name
	obj.Size = UDim2.fromScale(1, 1)
	obj.Font = Enum.Font.GothamBold
	obj.TextSize = 15
	obj.TextWrapped = true
	obj.Text = value
	local dark = tone == "moss" or tone == "rose" or tone == "wood"
	local palette: { [string]: Color3 } = colors
	panel(obj, if fn then palette[tone or "peach"] else colors.paper)
	obj.TextColor3 = if not fn then colors.muted elseif dark then colors.sheet else colors.ink
	obj.AutoButtonColor = fn ~= nil
	obj.Selectable = fn ~= nil
	obj.Active = fn ~= nil
	if fn then
		outline(obj, 1)
		obj.Activated:Connect(function()
			fn()
		end)
	end
	obj.Parent = parent
	return obj
end

-- Angka urut ditetapkan per baris agar urutan tetap sama saat font dimuat ulang.
function Paper.row(parent: Instance, height: number, color: Color3?): Frame
	local obj = frame(parent, "Baris", color, UDim2.new(1, 0, 0, height))
	obj.LayoutOrder = #parent:GetChildren()
	return obj
end

function Paper.line(parent: Instance, value: string, title: boolean?, color: Color3?)
	local obj = text(parent, "Teks", value, if title then 18 else 15, color or colors.ink, title)
	obj.LayoutOrder = #parent:GetChildren()
	obj.Size = UDim2.new(1, 0, 0, 19)
	obj.AutomaticSize = Enum.AutomaticSize.Y
	obj.TextXAlignment = Enum.TextXAlignment.Left
	return obj
end

function Paper.buttons(parent: Instance, items: { any })
	local width = 1 / #items
	for i, item in ipairs(items) do
		local obj = button(parent, item[1], item[1], item[2], item[3])
		if #items == 4 then
			obj.TextSize = 13
		end
		if item[4] then
			-- Ikon tangkai di kiri, nama dan harga di kanan.
			obj.Text = ""
			local label = text(obj, "Jenis", item[1], 14, obj.TextColor3, true)
			label.Size = UDim2.new(1, -40, 1, -2)
			label.Position = UDim2.fromOffset(35, 1)
			local thumb =
				frame(obj, "Contoh", nil, UDim2.fromOffset(27, 27), UDim2.new(0, 6, 0.5, -14))
			item[4](thumb)
		end
		obj.Size = UDim2.new(width, -6, 1, 0)
		obj.Position = UDim2.new((i - 1) * width, 3, 0, 0)
	end
end

function Paper.actions(parent: Instance, items: { any }, height: number?)
	Paper.buttons(Paper.row(parent, height or 46), items)
end

function Paper.meter(parent: Instance, name: string, value: number, tone: Color3)
	local row = Paper.row(parent, 24)
	local caption =
		text(row, "Nilai", name .. "  " .. math.round(value) .. "%", 14, colors.ink, true)
	caption.Size = UDim2.fromOffset(135, 24)
	caption.TextXAlignment = Enum.TextXAlignment.Left
	local track =
		frame(row, "Skala", colors.peach, UDim2.new(1, -139, 0, 10), UDim2.fromOffset(139, 7))
	frame(track, "Isi", tone, UDim2.fromScale(math.clamp(value / 100, 0, 1), 1))
end

function Paper.input(parent: Instance, value: string): TextBox
	local row = Paper.row(parent, 48, colors.sheet)
	outline(row, 1)
	local field = Instance.new("TextBox")
	field.Name = "Akun"
	field.ClearTextOnFocus = false
	field.Position = UDim2.fromOffset(8, 0)
	field.Size = UDim2.new(1, -16, 1, 0)
	field.BackgroundTransparency = 1
	field.Font = Enum.Font.GothamMedium
	field.TextSize = 16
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
	list.ScrollBarThickness = 4
	list.ScrollBarImageColor3 = colors.wood
	list.Parent = parent
	return list
end

local function reset(list: ScrollingFrame, top: boolean)
	list:ClearAllChildren()
	if top then
		list.CanvasPosition = Vector2.zero
	end
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 8)
	padding.PaddingBottom = UDim.new(0, 12)
	padding.PaddingLeft = UDim.new(0, 9)
	padding.PaddingRight = UDim.new(0, 11)
	padding.Parent = list
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 9)
	layout.Parent = list
end

function Paper.new(playerGui: PlayerGui, open: () -> (), back: () -> (), close: () -> ())
	local gui = Instance.new("ScreenGui")
	gui.Name = "Liora"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.DisplayOrder = 20
	local root = frame(gui, "Layar", nil, UDim2.fromScale(1, 1))
	local hud = frame(root, "Desa", colors.edge, UDim2.fromOffset(142, 52), UDim2.fromOffset(9, 7))
	local clock = text(hud, "Jam", "L I O R A", 14, colors.gold, true)
	clock.Size = UDim2.new(1, 0, 0, 24)
	local balance = text(hud, "Koin", "Memuat...", 15, colors.paper, true)
	balance.Size = UDim2.new(1, 0, 0, 24)
	balance.Position = UDim2.fromOffset(0, 24)
	local book = button(root, "Jurnal", "Buku bunga", open, "gold")
	book.AnchorPoint = Vector2.new(1, 0)
	book.Size = UDim2.fromOffset(136, 48)
	book.Position = UDim2.new(1, -10, 0, 9)

	local shade = frame(root, "Tirai", colors.ink, UDim2.fromScale(1, 1))
	shade.BackgroundTransparency = 0.36
	shade.Active = true
	shade.Visible = false
	shade.ZIndex = 2
	local window =
		frame(shade, "Buku", colors.paper, UDim2.new(1, -18, 1, -16), UDim2.fromScale(0.5, 0.5))
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Active = true
	outline(window, 3)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(820, 630)
	limit.Parent = window
	local header =
		frame(window, "Sampul", colors.wood, UDim2.new(1, -6, 0, 54), UDim2.fromOffset(3, 3))
	for _, y in ipairs({ 5, 48 }) do
		local trim =
			frame(header, "Sulam", colors.gold, UDim2.new(1, -120, 0, 2), UDim2.fromOffset(60, y))
		trim.BackgroundTransparency = 0.48
	end
	local title = text(header, "Judul", "", 18, colors.sheet, true)
	title.Size = UDim2.new(1, -110, 1, 0)
	title.Position = UDim2.fromOffset(55, 0)
	local prev = button(header, "Kembali", "<", back)
	prev.Position = UDim2.fromOffset(5, 5)
	prev.Size = UDim2.fromOffset(44, 44)
	prev.TextSize = 24
	local quit = button(header, "Tutup", "X", close, "gold")
	quit.Position = UDim2.new(1, -49, 0, 5)
	quit.Size = UDim2.fromOffset(44, 44)
	local body = frame(window, "Isi", nil, UDim2.new(1, -10, 1, -125), UDim2.fromOffset(5, 61))
	local left, right = column(body, "Kiri"), column(body, "Kanan")
	local footer = frame(window, "Aksi", nil, UDim2.new(1, -14, 0, 47), UDim2.new(0, 7, 1, -56))
	local banner =
		frame(root, "Pesan", colors.edge, UDim2.new(1, -28, 0, 58), UDim2.new(0.5, 0, 0, 9))
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Visible = false
	banner.ZIndex = 5
	local clamp = Instance.new("UISizeConstraint")
	clamp.MaxSize = Vector2.new(510, 58)
	clamp.Parent = banner
	local notice = text(banner, "Kabar", "", 15, colors.sheet, true)
	notice.Position = UDim2.fromOffset(7, 0)
	notice.Size = UDim2.new(1, -14, 1, 0)
	gui.Parent = playerGui

	local lastMessage = 0
	local shell =
		{ gui = gui, root = root, clock = clock, balance = balance, book = book, shade = shade }
	function shell.toast(message: string)
		lastMessage += 1
		local stamp = lastMessage
		banner.Visible = true
		notice.Text = message
		task.delay(3, function()
			if gui.Parent and stamp == lastMessage then
				banner.Visible = false
			end
		end)
	end

	function shell.close()
		shade.Visible = false
		left:ClearAllChildren()
		right:ClearAllChildren()
		footer:ClearAllChildren()
	end

	function shell.page(name: string, canBack: boolean, top: boolean)
		shade.Visible = true
		title.Text = name
		title.TextSize = if root.AbsoluteSize.X < 360 then 16 else 18
		prev.Visible = canBack
		local wide = root.AbsoluteSize.X >= 644
		left.Size = UDim2.fromScale(if wide then 0.43 else 1, 1)
		right.Visible = wide
		right.Position = UDim2.fromScale(0.43, 0)
		right.Size = UDim2.fromScale(0.57, 1)
		reset(left, top)
		reset(right, top)
		footer:ClearAllChildren()
		return left, if wide then right else left, footer
	end

	return shell
end

return Paper
