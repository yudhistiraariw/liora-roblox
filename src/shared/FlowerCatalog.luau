--!strict

-- Katalog 12 bunga MVP dan makna 1-12 tangkai versi Roblox
-- (diadaptasi dari Liora v12 agar puitis, hangat, dan ramah lintas usia).

local Types = require("./Types")

type FlowerSpecies = Types.FlowerSpecies
type StemMeaning = Types.StemMeaning

local SpeciesList: { FlowerSpecies } = {
	{
		id = "mawar_merah",
		name = "Mawar Merah",
		meaning = "Penghargaan yang hangat",
		price = 10,
		days = 7,
		thirst = 1.0,
		preferredLight = 2,
		story = "Mawar merah membuka kelopaknya selapis demi selapis, menyimpan rasa terima kasih yang selalu terasa baru.",
	},
	{
		id = "bunga_matahari",
		name = "Bunga Matahari",
		meaning = "Kagum dan semangat",
		price = 12,
		days = 8,
		thirst = 1.15,
		preferredLight = 2,
		story = "Lingkaran emasnya menyimpan sepotong siang, membawa rasa kagum pada seseorang yang sinarnya menghangatkan sekitar.",
	},
	{
		id = "tulip_merah_muda",
		name = "Tulip Merah Muda",
		meaning = "Perhatian yang lembut",
		price = 10,
		days = 5,
		thirst = 1.1,
		preferredLight = 1,
		story = "Seperti dua telapak tangan yang menangkup, kelopak tulip menjaga perhatian kecil agar tiba dengan tenang.",
	},
	{
		id = "hortensia_merah_muda",
		name = "Hortensia Merah Muda",
		meaning = "Ketulusan hati",
		price = 15,
		days = 6,
		thirst = 1.5,
		preferredLight = 1,
		story = "Kuntum-kuntum kecilnya tumbuh berdekatan, membawa rasa terima kasih untuk orang yang mengingat hal-hal kecil.",
	},
	{
		id = "daisy_putih",
		name = "Daisy Putih",
		meaning = "Kesetiaan sahabat",
		price = 8,
		days = 9,
		thirst = 0.8,
		preferredLight = 2,
		story = "Di bawah langit yang berganti warna, kelopak putih daisy selalu mengelilingi satu matahari kecil.",
	},
	{
		id = "anemon_ungu",
		name = "Anemon Ungu",
		meaning = "Harapan agar selalu aman",
		price = 12,
		days = 5,
		thirst = 0.95,
		preferredLight = 1,
		story = "Menjelang malam, anemon merapatkan kelopak ungunya sebagai doa sederhana agar hari esok berjalan lancar.",
	},
	{
		id = "hortensia_biru",
		name = "Hortensia Biru",
		meaning = "Maaf dan saling mengerti",
		price = 15,
		days = 6,
		thirst = 1.5,
		preferredLight = 1,
		story = "Di antara biru laut dan biru langit, hortensia menyisakan ruang tenang untuk saling mendengar.",
	},
	{
		id = "mawar_persik",
		name = "Mawar Persik",
		meaning = "Rasa terima kasih",
		price = 10,
		days = 7,
		thirst = 1.0,
		preferredLight = 2,
		story = "Warnanya mengingatkan pada langit seusai hujan, mekar untuk siapa saja yang bersedia menemani.",
	},
	{
		id = "marigold_jingga",
		name = "Marigold Jingga",
		meaning = "Sukacita dan harapan",
		price = 8,
		days = 8,
		thirst = 0.8,
		preferredLight = 2,
		story = "Marigold melipat cahaya pagi menjadi ratusan kerut mungil, masing-masing menyimpan alasan menantikan esok.",
	},
	{
		id = "lili_putih",
		name = "Lili Putih",
		meaning = "Ketenangan dan ketulusan",
		price = 14,
		days = 10,
		thirst = 1.08,
		preferredLight = 1,
		story = "Enam helai putih terbuka seperti catatan kecil yang akhirnya sampai di meja pada waktu yang tepat.",
	},
	{
		id = "peoni_merah_muda",
		name = "Peoni Merah Muda",
		meaning = "Kebahagiaan hari biasa",
		price = 15,
		days = 6,
		thirst = 1.18,
		preferredLight = 2,
		story = "Di antara lipatan peoni tersimpan hangatnya hari biasa: secangkir teh sore dan percakapan yang tak terburu-buru.",
	},
	{
		id = "iris_ungu",
		name = "Iris Ungu",
		meaning = "Kepercayaan dan harapan",
		price = 12,
		days = 5,
		thirst = 1.1,
		preferredLight = 2,
		story = "Pada kelopak ungu iris ada garis keemasan kecil seperti lentera desa yang menjaga keyakinan tetap menyala.",
	},
}

local SpeciesById: { [string]: FlowerSpecies } = {}
for _, item in ipairs(SpeciesList) do
	SpeciesById[item.id] = item
end

local StemMeanings: { StemMeaning } = {
	{
		count = 1,
		meaning = "Terima kasih sudah hadir",
		line = "Satu tangkai sederhana untuk mengingat kehadiranmu hari ini.",
	},
	{
		count = 2,
		meaning = "Senang berjalan bersama",
		line = "Dua tangkai untuk langkah kecil yang terasa lebih ringan bersama.",
	},
	{
		count = 3,
		meaning = "Aku bangga padamu",
		line = "Tiga tangkai untuk setiap keberanian yang baru saja kamu lewati.",
	},
	{
		count = 4,
		meaning = "Semoga harimu tenang",
		line = "Empat tangkai agar sore ini memberi ruang bernapas yang lega.",
	},
	{
		count = 5,
		meaning = "Aku menghargai usahamu",
		line = "Lima tangkai karena hal-hal kecil yang kamu perjuangkan selalu berarti.",
	},
	{
		count = 6,
		meaning = "Semoga lekas membaik",
		line = "Enam tangkai hangat untuk menemani saat hari terasa sedikit berat.",
	},
	{
		count = 7,
		meaning = "Terima kasih sudah mendengarkan",
		line = "Tujuh tangkai untuk percakapan jujur yang selalu menyejukkan.",
	},
	{
		count = 8,
		meaning = "Aku mendukungmu",
		line = "Delapan tangkai sebagai tanda ada yang ikut menyemangatimu dari jauh.",
	},
	{
		count = 9,
		meaning = "Persahabatan yang bertahan",
		line = "Sembilan tangkai untuk cerita panjang yang masih ingin kita lanjutkan.",
	},
	{
		count = 10,
		meaning = "Kamu sudah melakukan yang terbaik",
		line = "Sepuluh tangkai untuk mengingatkan bahwa kamu cukup dan berharga.",
	},
	{
		count = 11,
		meaning = "Selalu ada tempat pulang",
		line = "Sebelas tangkai hangat seperti lampu teras yang menyala saat senja.",
	},
	{
		count = 12,
		meaning = "Kenangan yang berharga",
		line = "Selusin bunga untuk menyimpan hari baik ini agar tidak mudah pudar.",
	},
}

type Accessory = { id: string, name: string, price: number }

local Wraps: { [string]: Accessory } = {
	kraft = { id = "kraft", name = "Kertas Kraft Hangat", price = 0 },
	linen = { id = "linen", name = "Linen Gading", price = 5 },
	sage = { id = "sage", name = "Hijau Sage", price = 5 },
	dusty_rose = { id = "dusty_rose", name = "Mawar Pucat", price = 8 },
}

local Ribbons: { [string]: Accessory } = {
	twine = { id = "twine", name = "Tali Rami", price = 0 },
	cream = { id = "cream", name = "Pita Krem", price = 3 },
	terracotta = { id = "terracotta", name = "Pita Terakota", price = 5 },
	indigo = { id = "indigo", name = "Pita Biru Senja", price = 5 },
}

local FlowerCatalog = {}

FlowerCatalog.MAX_STEMS = #StemMeanings
FlowerCatalog.SpeciesList = SpeciesList
FlowerCatalog.Wraps = Wraps
FlowerCatalog.Ribbons = Ribbons

function FlowerCatalog.getSpecies(id: string): FlowerSpecies?
	return SpeciesById[id]
end

function FlowerCatalog.getStemMeaning(count: number): StemMeaning?
	if count < 1 or count > #StemMeanings or count ~= math.floor(count) then
		return nil
	end
	return StemMeanings[count]
end

function FlowerCatalog.calculateBouquetCost(
	speciesIds: { string },
	wrapId: string,
	ribbonId: string
): (boolean, number, string?)
	if type(speciesIds) ~= "table" or type(wrapId) ~= "string" or type(ribbonId) ~= "string" then
		return false, 0, "Pilihan rangkaian tidak valid."
	end
	local count = #speciesIds
	if count < 1 or count > FlowerCatalog.MAX_STEMS then
		return false, 0, "Jumlah tangkai harus antara 1 sampai 12."
	end

	local wrap = Wraps[wrapId]
	if wrap == nil then
		return false, 0, "Kertas pembungkus tidak dikenal."
	end

	local ribbon = Ribbons[ribbonId]
	if ribbon == nil then
		return false, 0, "Pita tidak dikenal."
	end

	local total = wrap.price + ribbon.price
	-- Panjang tabel dan ipairs saja tidak menjamin semua posisi terisi.
	for key in pairs(speciesIds) do
		if type(key) ~= "number" or key % 1 ~= 0 or key < 1 or key > count then
			return false, 0, "Posisi tangkai tidak valid."
		end
	end
	for index = 1, count do
		local speciesId = speciesIds[index]
		if type(speciesId) ~= "string" then
			return false, 0, "Setiap posisi perlu diisi dengan bunga."
		end
		local species = SpeciesById[speciesId]
		if species == nil then
			return false, 0, "Jenis bunga tidak dikenal."
		end
		total += species.price
	end

	return true, total, nil
end

-- Dipakai di batas remote T-003. Salin hanya data katalog yang sah ke profil.
function FlowerCatalog.quoteBouquet(input: unknown): (Types.BouquetSpec?, number, string?)
	if type(input) ~= "table" then
		return nil, 0, "Rangkaian tidak valid."
	end
	local choice = input :: { [string]: any }
	local format = choice.format
	if format ~= "Bouquet" and format ~= "VaseBud" and format ~= "PotBud" then
		return nil, 0, "Bentuk rangkaian tidak dikenal."
	end
	local ok, price, message =
		FlowerCatalog.calculateBouquetCost(choice.speciesIds, choice.wrapId, choice.ribbonId)
	if not ok then
		return nil, 0, message
	end
	local spec: Types.BouquetSpec = {
		format = format,
		speciesIds = table.clone(choice.speciesIds),
		wrapId = choice.wrapId,
		ribbonId = choice.ribbonId,
	}
	return spec, price, nil
end

return FlowerCatalog
