--!strict

-- Gambar 2D lokal agar graybox langsung bisa dimainkan tanpa aset terbit.
-- Sheet Android Liora dapat dipasang per fase lewat ReplicatedStorage/LioraArt.
local Art = {}
local rgb = Color3.fromHex

-- Urutan piksel dari bayangan ke sorot. y = serbuk sari, g = kelopak pelindung.
local shapes = {
	rose = {
		"...1111..",
		".1123321.",
		"123443221",
		"134211431",
		"123124231",
		"112332321",
		".1222331.",
		"..11221..",
		"....1....",
	},
	sun = {
		"..3.4.3..",
		".4343434.",
		"332111233",
		".4112114.",
		"332111233",
		".4111114.",
		"332212233",
		".3434343.",
		"..3.4.3..",
	},
	tulip = {
		".........",
		".2..3..3.",
		".3234342.",
		".4313422.",
		".4433422.",
		".2433321.",
		"..23321..",
		"...121...",
		"....g....",
	},
	cluster = {
		"...343...",
		"..342343.",
		".43234322",
		"234234343",
		"343432321",
		"222343434",
		".4342232.",
		"..12121..",
		"....g....",
	},
	daisy = {
		"...4.4...",
		".4.434.4.",
		"..44344..",
		"444yyy444",
		"332yyy233",
		"444yyy444",
		"..44344..",
		".4.434.4.",
		"...4.4...",
	},
	anemone = {
		"..2332...",
		".2443242.",
		"233213332",
		"432111243",
		"3321y1233",
		"242111243",
		".3331232.",
		".242332..",
		"...221...",
	},
	marigold = {
		"...343...",
		".3423343.",
		"342343232",
		"234234343",
		"43134y323",
		"243234342",
		"123243232",
		".2332321.",
		"...121...",
	},
	lily = {
		"...4....4",
		"44.44..43",
		".4434343.",
		"..4y4y4..",
		".334y3444",
		"443y443..",
		"4..43443.",
		"..43..443",
		"..3.....4",
	},
	peony = {
		"..34443..",
		".4323343.",
		"343434343",
		"432442344",
		"342343243",
		"243224332",
		".2333332.",
		"..12221..",
		"....g....",
	},
	iris = {
		"....3....",
		"..34443..",
		"..42324..",
		"323434323",
		"434yyy434",
		".2323232.",
		"..32423..",
		".2433342.",
		"...232...",
	},
	bud = {
		".........",
		"....2....",
		"...243...",
		"..24432..",
		"..34322..",
		"..g332g..",
		"...ggg...",
		"....g....",
		"....g....",
	},
	opening = {
		".........",
		"..3.3.3..",
		".3424342.",
		".4343432.",
		"..34332..",
		"..g332g..",
		"...2g2...",
		"....g....",
		"....g....",
	},
}
local species: { [string]: { any } } = {
	mawar_merah = { 0, shapes.rose, "761e3a", "b6334d", "ed5460", "ffab8b" },
	bunga_matahari = { 1, shapes.sun, "6d3c26", "a95a23", "f1a72c", "ffe578" },
	tulip_merah_muda = { 2, shapes.tulip, "8f354f", "cd557f", "f28ca4", "ffd7bd" },
	hortensia_merah_muda = { 3, shapes.cluster, "7b3c62", "b86388", "ef90b2", "ffdbd2" },
	daisy_putih = { 4, shapes.daisy, "936345", "dda339", "dfd8c4", "fffef0" },
	anemon_ungu = { 5, shapes.anemone, "382d52", "714a88", "a579c2", "dfb6ee" },
	hortensia_biru = { 6, shapes.cluster, "344572", "6475ab", "8facdf", "c4e5f6" },
	mawar_persik = { 7, shapes.rose, "994544", "d4745b", "f6a079", "ffdbab" },
	marigold_jingga = { 8, shapes.marigold, "a33d1c", "d65d1b", "f69929", "ffcb52" },
	lili_putih = { 9, shapes.lily, "734d5a", "bd9696", "e1d1b3", "fffbea" },
	peoni_merah_muda = { 10, shapes.peony, "933059", "cc5884", "ed8098", "ffcdc8" },
	iris_ungu = { 11, shapes.iris, "392d62", "594b94", "8271cb", "beabee" },
}

local wraps: { [string]: string } =
	{ kraft = "cf9059", linen = "f3dbaf", sage = "9caf79", dusty_rose = "df968d" }
local ribbons: { [string]: string } =
	{ twine = "975232", cream = "fff4d4", terracotta = "b64c33", indigo = "555080" }
local vessels: { [string]: { string } } = {
	Bouquet = {
		"12...........21",
		"12223.....32221",
		".1222233322221.",
		"..13322222221..",
		"...132232221...",
		"....r2rrr2r....",
		".....rr3rr.....",
		"....r12221r....",
		"....1332221....",
		"...111111111...",
	},
	VaseBud = {
		"...144444441...",
		"....1342221....",
		"...rrwwwwwrr...",
		"...13rrr4221...",
		"..13422242221..",
		"..14322242221..",
		"..13322222221..",
		"...133222221...",
		"....1111111....",
		"...122222221...",
	},
	PotBud = {
		"..11111111111..",
		".1333333333331.",
		".1wwwwwwwwwww1.",
		"..11rrwrwrr11..",
		"..1322rrr2221..",
		"..13223y32221..",
		"...132232221...",
		"...132222221...",
		"....1111111....",
		"..12222222221..",
	},
}

local function block(
	parent: Instance,
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3
): Frame
	local box = Instance.new("Frame")
	box.BorderSizePixel = 0
	box.Position = UDim2.fromScale(x, y)
	box.Size = UDim2.fromScale(w, h)
	box.BackgroundColor3 = color
	box.Parent = parent
	return box
end

-- Gabungkan rentang warna yang sama dalam satu baris.
local function pixels(parent: Instance, rows: { string }, palette: { [string]: Color3 })
	for y, row in ipairs(rows) do
		local x = 1
		while x <= #row do
			local symbol = row:sub(x, x)
			local stop = x + 1
			while stop <= #row and row:sub(stop, stop) == symbol do
				stop += 1
			end
			if symbol ~= "." then
				block(
					parent,
					(x - 1) / #row,
					(y - 1) / #rows,
					(stop - x) / #row,
					1 / #rows,
					palette[symbol]
				)
			end
			x = stop
		end
	end
end

function Art.cell(id: string, stage: string, atlas: Instance?)
	local index = species[id][1]
	local extended = index >= 9
	local columns = if extended then 5 else 3
	local customSize = if atlas
		then atlas:GetAttribute(if extended then "V9CellSize" else "CellSize")
		else nil
	local size = if type(customSize) == "number" and customSize > 0
		then customSize
		elseif extended then 160
		else 418
	if extended then
		index -= 9
	end
	return (if extended then "V9" else "") .. stage,
		size,
		index % columns * size,
		math.floor(index / columns) * size
end

-- Hanya simpan pola untuk fase yang sedang dilihat. Saat memilih tangkai
-- duplikat kita bisa mengkloning pola tanpa mengecat tiap piksel kembali.
local cache: { [string]: Frame } = {}
local cachedStage = ""

function Art.icon(parent: Instance, id: string, stage: string, atlas: Instance?)
	local data = species[id]
	local dried = stage == "Dried"
	local key, size, x, y = Art.cell(id, if dried then "Flowers" else stage, atlas)
	local asset = if atlas then atlas:GetAttribute(key) else nil
	if type(asset) == "string" and asset:match("^rbxassetid://%d+$") then
		local image = Instance.new("ImageLabel")
		image.Name = "Kelopak"
		image.Size = UDim2.fromScale(1, 1)
		image.BackgroundTransparency = 1
		image.ResampleMode = Enum.ResamplerMode.Pixelated
		image.ImageRectSize = Vector2.new(size, size)
		image.ImageRectOffset = Vector2.new(x, y)
		image.Image = asset
		if dried then
			image.ImageColor3 = rgb("c49b74")
		end
		image.Parent = parent
		return
	end
	if stage ~= cachedStage then
		for _, template in pairs(cache) do
			template:Destroy()
		end
		table.clear(cache)
		cachedStage = stage
	end
	if cache[id] then
		cache[id]:Clone().Parent = parent
		return
	end
	local rows = if stage == "Buds"
		then shapes.bud
		elseif stage == "Opening" then shapes.opening
		else data[2]
	local palette: { [string]: Color3 } = { g = rgb("577954"), y = rgb("f2ae31") }
	for i = 1, 4 do
		local color = rgb(data[i + 2])
		palette[tostring(i)] = if dried then color:Lerp(rgb("966847"), 0.58) else color
	end
	local template = Instance.new("Frame")
	template.Size = UDim2.fromScale(1, 1)
	template.Name = "Kelopak"
	template.BackgroundTransparency = 1
	pixels(template, rows, palette)
	cache[id] = template
	template:Clone().Parent = parent
end

function Art.backdrop(parent: Frame)
	local shine = rgb("fff9cd")
	for _, spot in ipairs({ { 0.105, 0.27 }, { 0.85, 0.71 }, { 0.905, 0.19 }, { 0.19, 0.79 } }) do
		local x, y = spot[1], spot[2]
		local upright = block(parent, x, y, 0, 0, shine)
		upright.Size = UDim2.fromOffset(3, 13)
		upright.AnchorPoint = Vector2.new(0.5, 0.5)
		local cross = block(parent, x, y, 0, 0, shine)
		cross.Size = UDim2.fromOffset(11, 3)
		cross.AnchorPoint = upright.AnchorPoint
	end
end

function Art.draw(
	parent: Frame,
	bouquet: any,
	stage: string,
	selected: number,
	choose: (number) -> (),
	atlas: Instance?
)
	Art.backdrop(parent)
	local canvas = block(parent, 0.5, 0.5, 1, 1, rgb("fffcde"))
	canvas.AnchorPoint = Vector2.new(0.5, 0.5)
	canvas.BackgroundTransparency = 1
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = 1.25
	ratio.Parent = canvas
	block(canvas, 0.275, 0.93, 0.45, 0.048, rgb("765541")).BackgroundTransparency = 0.71
	local count = #bouquet.speciesIds
	local leaf = if stage == "Dried" then rgb("99764a") else rgb("467052")
	local spots: { { x: number, y: number } } = {}
	local cols = math.min(count, if count <= 6 then 3 else 4)
	local rows = math.ceil(count / cols)
	local diameter = if count == 1
		then 0.39
		elseif count <= 3 then 0.293
		elseif count <= 6 then 0.23
		else 0.178
	for i = 1, count do
		local row = math.floor((i - 1) / cols)
		local width = math.min(cols, count - row * cols)
		local x = 0.5
			+ ((i - 1) % cols - (width - 1) * 0.5)
				* (if count > 6 then 0.186 else diameter * 0.98)
		local y = 0.295 + (row - (rows - 1) * 0.5) * 0.183 + math.abs(x - 0.5) * 0.19
		local dx, dy = (x - 0.5) * 1.25, y - 0.76
		local stem =
			block(canvas, (x + 0.5) / 2, (y + 0.76) / 2, 0.013, math.sqrt(dx * dx + dy * dy), leaf)
		stem.AnchorPoint = Vector2.new(0.5, 0.5)
		stem.Rotation = math.deg(math.atan2(-dx, dy))
		table.insert(spots, { x = x, y = y })
	end
	for side = -1, 1, 2 do
		local sprig = block(canvas, 0.5 + side * 0.109, 0.598, 0.15, 0.054, leaf)
		sprig.AnchorPoint = Vector2.new(0.5, 0.5)
		sprig.Rotation = -side * 32
	end
	local base = block(canvas, 0.29, 0.625, 0.42, 0.345, rgb("925331"))
	base.BackgroundTransparency = 1
	local fill = if bouquet.format == "PotBud"
		then rgb("c36c48")
		elseif bouquet.format == "VaseBud" then rgb("72b7bb")
		else rgb(wraps[bouquet.wrapId])
	pixels(base, vessels[bouquet.format], {
		["1"] = fill:Lerp(rgb("553139"), 0.55),
		["2"] = fill,
		["3"] = fill:Lerp(rgb("fff6d1"), 0.55),
		["4"] = rgb("eafffd"),
		r = rgb(ribbons[bouquet.ribbonId]),
		w = rgb(wraps[bouquet.wrapId]),
		y = rgb("fff2af"),
	})
	for i, spot in ipairs(spots) do
		local petal = Instance.new("TextButton")
		petal.Name = "Tangkai" .. i
		petal.Text = ""
		petal.BorderSizePixel = 0
		petal.BackgroundColor3 = rgb("ffda77")
		petal.BackgroundTransparency = if i == selected and count > 1 then 0.48 else 1
		petal.AnchorPoint = Vector2.new(0.5, 0.5)
		petal.Size = UDim2.fromScale(diameter, diameter * 1.25)
		petal.Position = UDim2.fromScale(spot.x, spot.y)
		petal.Activated:Connect(function()
			choose(i)
		end)
		petal.Parent = canvas
		Art.icon(petal, bouquet.speciesIds[i], stage, atlas)
	end
end

return Art
