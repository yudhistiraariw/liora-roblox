# SPEC.md — Liora (Roblox Edition)

> **Judul Visi:** *Liora — A Little Town of Flowers & Memories*
> **Status:** Disetujui bersama oleh Game Director (`@yudhistiraariw`), GPT / Codex, dan Antigravity (28 Desember 2026).

---

## 1. Visi, Identitas & Kepatuhan Roblox

Liora adalah game simulasi kehidupan kota kecil yang hangat tentang **bunga, persahabatan, dan kenangan**. Pemain dapat menikmatinya sendiri (bekerja, merawat bunga, berteman dengan NPC, merawat Miso, mendekorasi rumah) maupun bersama teman (saling mengirim buket, berkunjung ke ruang bunga, dan mengikuti festival desa).

### Batas Moderasi & Kepatuhan Roblox
Agar aman lintas usia dan tidak terkunci di kategori *social hangout* 16+/18+:
- **Aktivitas utama** adalah simulasi kehidupan, pekerjaan, merawat bunga, memancing, dan koleksi — bukan *dating* atau *hangout* privat.
- **Tanpa sistem pacaran / pasangan eksklusif.** Gunakan *Friendship Link* opsional tanpa kewajiban memilih satu orang.
- **Privasi ruang rumah:** kamar tidur hanya untuk pemilik; area kunjungan tamu dibatasi pada ruang pamer bunga, teras, dan kebun (maksimal 4 tamu via undangan sesuai D-004).
- **Komunikasi:** gunakan `TextChatService` bawaan Roblox. Tidak ada sistem DM buatan sendiri atau surat teks bebas pada MVP.
- **Makna bunga & tangkai universal:** seluruh makna bunga dan jumlah tangkai (1–12) diadaptasi agar puitis, hangat, dan ramah untuk persahabatan, keluarga, maupun orang terdekat tanpa nuansa romantis eksplisit.
- **Kontrol pemain:** pemain dapat menolak hadiah, membatasi undangan rumah, dan memblokir interaksi pemain lain.

---

## 2. Arah Visual — 3D Cozy + Avatar R6 + Pixel Art UI

### Pilar Visual
| Elemen | Keputusan |
| --- | --- |
| Karakter | **R6 Only**, mempertahankan identitas avatar pemain |
| Bangunan | Low-poly kayu, batu, dan atap genteng berwarna hangat |
| Tekstur | Pixel art bergaya Liora dengan material matte (bukan plastik/neon) |
| Pencahayaan | Hangat, lembut, bayangan natural; tetap enak dipandang di grafis level 1 |
| Lingkungan | Rumput, pepohonan, air yang bergerak lembut; lentera & kunang-kunang malam |
| UI & Close-up | Pixel art 2D orisinal Liora (`ResampleMode = Pixelated`) |
| Kamera | Third-person dengan sudut pandang sedikit tinggi khas RPG cozy |
| Bunga | Model 3D sederhana saat dibawa/dipajang + tampilan detail 2D pixel art saat diperiksa |

### Pengaturan Avatar R6 (Studio + Validasi Server)
Aktifkan pengaturan bawaan **Roblox Avatar Settings** terlebih dahulu:
- `R6 Only` dan `Standard R6 Animations`
- Pembatasan ukuran aksesori
- `Accessory Behaviors` untuk mematikan VFX berlebihan, suara, dan material emissive
- `Enable Spawn Effects = false`
- Tambahkan sanitasi ringan di server untuk membersihkan `ParticleEmitter`, `Sparkles`, `Fire`, atau `Smoke` yang lolos dari aksesori pemain.

### Animasi Cozy R6
Animasi dibuat di Animation Editor dan ditumpuk (*layered*, prioritas `Action`) di atas animasi jalan standar R6 bila relevan:
- Membawa buket dengan kedua tangan (lengan ditumpuk di atas animasi jalan standar)
- Membungkuk menyiram bunga
- Berjongkok mengelus Miso
- Duduk di dermaga sambil memancing
- Membawa keranjang pesanan / belanja
- Mengangkat ikan hasil tangkapan

---

## 3. Arsitektur Dunia, Waktu & Batas Studio ↔ Rojo

### Struktur Dunia (Single Place Hybrid — MVP)
| Lokasi | Akses | Kapasitas |
| --- | --- | --- |
| Desa Liora | Publik | 12 pemain awal (target naik ke 16 setelah profil performa Android) |
| Pantai Seruni | Publik (server sama) | 12 pemain |
| Toko Bunga & Pondok Pancing | Publik | Bersama |
| Rumah Pemain | Interior personal (dibuat on-demand, dilepas saat kosong) | Pemilik |
| Ruang Bunga / Teras / Kebun | Undangan pemilik (validasi server) | Pemilik dan maks. 4 tamu |

- `StreamingEnabled = true` wajib aktif; semua skrip client wajib tahan terhadap streaming masuk/keluar objek.

### Sistem Waktu Hibrida & Siklus Pencahayaan
- **Jam desa bersama (dipercepat):** `1 hari desa = 36 menit dunia nyata` (`2.160 detik`, atau `1 jam desa = 90 detik nyata`). Server menyiarkan epoch jam desa agar semua pemain melihat suasana & jadwal NPC yang sama.
- **Jam pertumbuhan bunga (waktu nyata):** selalu memakai `os.time()` UTC nyata.
- **Toko buka 24 jam pada MVP:** agar pemain yang login di fase malam (~15 menit nyata) tetap bisa bekerja dan merangkai bunga. Jadwal NPC tetap berubah sesuai fase waktu, namun layanan inti tidak terkunci.
- **7 Fase Pencahayaan:**
  1. `05.00–07.00` — `Dawn` (kabut tipis, keemasan, embun)
  2. `07.00–11.00` — `Morning` (cahaya pagi lembut)
  3. `11.00–15.00` — `Midday` (cerah natural)
  4. `15.00–17.00` — `Afternoon` (bayangan memanjang)
  5. `17.00–19.00` — `GoldenHour` (jingga & merah muda hangat)
  6. `19.00–23.00` — `Evening` (biru ungu, lentera & jendela menyala)
  7. `23.00–05.00` — `LateNight` (cahaya bulan, bintang, kunang-kunang)
- **Aturan Preset Lighting:** Game Director menyusun nilai artistik setiap fase di Studio dalam folder `Lighting/LioraPresets/<PhaseName>` (plus variasi mendung saat hujan). Kode client hanya melakukan interpolasi halus antar-preset tersebut dan tidak menimpa konfigurasi Studio.

### Batas Kepemilikan Rojo vs Roblox Studio
| Area | Pengelola |
| --- | --- |
| `Workspace`, `Lighting`, `Terrain`, Model 3D & Furnitur | **Game Director di Roblox Studio** (tidak disentuh Rojo) |
| `ReplicatedStorage/Shared` (`src/shared`) | **Rojo / GitHub** |
| `ServerScriptService/Server` (`src/server`) | **Rojo / GitHub** |
| `StarterPlayerScripts/Client` (`src/client`) | **Rojo / GitHub** |
| Logika simulasi murni & pengujian Lune (`tests/`) | **GitHub** |

### Kontrak Tag `CollectionService`
Seluruh objek interaktif di map dihubungkan lewat tag dan atribut berikut (didefinisikan terpusat di `src/shared/Tags.luau`):

| Tag | Atribut Wajib | Atribut Opsional | Fungsi |
| --- | --- | --- | --- |
| `LioraNPC` | `NpcId` (string) | `HomeZone` (string) | Karakter NPC & titik interaksi |
| `LioraRoutinePoint` | `NpcId`, `PointId` (string) | — | Tujuan rutinitas milik satu NPC |
| `LioraShop` | `ShopId` (string) | `DisplayName` (string) | Counter toko (bunga, furnitur, peti ikan) |
| `LioraJob` | `JobId` (string) | `StationId` (string) | Stasiun pekerjaan (mis. meja rangkai florist) |
| `LioraFishingSpot` | `SpotId` (string) | `DockName` (string) | Titik melempar kail di dermaga |
| `LioraFlowerSlot` | `SlotId` (string) | `LightLevel` (0, 1 atau 2) | `BasePart` untuk memajang vas/pot bunga |
| `LioraDecorationSlot` | `SlotId` (string), `SlotCategory` (string) | `DefaultItemId` (string) | `BasePart` seukuran ruang yang disediakan untuk dekorasi |
| `Tint` | — | — | `BasePart` yang menerima warna varian dekorasi |
| `LioraDoor` | `DoorId` (string), `TargetDoorId` (string) | `ZoneName` (string), `AccessRule` (string) | Pintu & transisi area |
| `LioraLamp` | `LampId` (string) | `Warmth` (number) | Lampu jalan/jendela otomatis malam |
| `LioraSeat` | `SeatId` (string) | `Pose` (string) | Bangku & tempat duduk dermaga |

**Aturan map M0**

- Di `Workspace`, pasang `LioraShop` dengan `ShopId = "florist"` dan minimal satu `LioraFlowerSlot` di rumah starter. Gunakan ID slot stabil seperti `"jendela"`. Nilai `LightLevel` mengikuti posisi fisik (0 teduh, 1 lembut, 2 dekat kaca) dan bernilai 1 jika kosong.
- Pada salinan rumah saat bermain, server mengisi atribut angka `OwnerUserId` di setiap `LioraFlowerSlot` untuk tampilan interaksi. Kosongkan di Studio. Server mengenali pemilik dari sesi dan data rumah yang dikelolanya sendiri.
- ID unik per tag pada map awal sebelum kloning. ID slot bunga dan dekorasi boleh sama. Dekorasi memakai `"01"`–`"08"`. Ukur ruang dengan kotak sesuai ukuran dan rotasi part. Tepi boleh bersentuhan. NPC dan dekorasi lengkap baru diperlukan di M2.
- Setiap NPC yang sudah dipasang perlu setidaknya satu `LioraRoutinePoint` dengan `NpcId` yang cocok. `PointId` unik per NPC dan `StationId` unik per pekerjaan. Pintu harus menuju pintu lain.

**Validasi Map:**
- [Validator Studio](tools/ValidateMap.luau) dalam mode Edit ([panduan](README.md#memeriksa-map-m0-di-studio)) memeriksa: atribut wajib yang hilang, ID duplikat, pintu tanpa tujuan valid, slot dekorasi bertabrakan, dan NPC tanpa titik rutinitas.
- *Debug Overlay (runtime)* direncanakan untuk memantau objek yang belum terikat ulang saat masuk/keluar area `StreamingEnabled`.

---

## 4. Kontrak Data, Persistensi & Hadiah Lintas Server

Seluruh state ekonomi, kepemilikan, hadiah, pertumbuhan bunga, friendship, dan transaksi Robux bersifat **100% server-authoritative** menggunakan **ProfileStore** (`DataStoreService` + session locking).

### Kontrak client dan server M0

Nama di [Remotes.luau](src/shared/Remotes.luau), bentuk data di [Types.luau](src/shared/Types.luau). Setiap fungsi menerima satu tabel kecuali `GetInitialState` yang dipanggil tanpa argumen. Fungsi perubahan mengembalikan `ActionResult`. Server selalu memeriksa bentuk masukan, batas frekuensi, hak akses dan kondisi terkini sebelum mengubah data.

| Fungsi | Masukan | Tanggung jawab server T-003 |
| --- | --- | --- |
| `GetInitialState` | — | Kembalikan `InitialStateResult` hanya untuk pemanggil. |
| `CraftSelfBouquet` | `CraftSelfRequest` | Cek jarak ke florist dan saldo. Mulai umur pada saat pembelian berhasil. |
| `CraftAndSendBouquet` | `CraftGiftRequest` | Cek jarak, saldo, identitas penerima, izin dan kuota. Buat ID hadiah di server. |
| `OpenGift` | `OpenGiftRequest` | Buka hadiah di inbox sendiri. Simpan waktu penerimaan dan pembukaan secara terpisah. |
| `MoveFlower` | `MoveFlowerRequest` | Pindahkan bunga aktif milik sendiri ke tangan (`Carry`), simpan (`Store`), atau pajang (`Slot` + `slotId`). |
| `WaterFlower`, `DryFlowerToAlbum` | `FlowerRequest` | Validasi status dan kepemilikan. Lepaskan slot atau tangan saat masuk album. |

- Untuk kedua fungsi rangkai, gunakan hasil `FlowerCatalog.quoteBouquet(request.bouquet)` berupa salinan pilihan dan harga katalog. Tolak jika hasil pertama `nil`. Urutan `speciesIds` menentukan posisi 1–12 tangkai. `Bouquet` sudah mekar saat dibuka. `VaseBud` dan `PotBud` berawal dari kuncup.
- `MoveFlower` menggantikan rancangan `SetFlowerLight`. Server mengecek rumah sendiri, kedekatan dengan slot serta ketersediaannya sebelum melepas posisi lama. Satu slot dan satu tangan masing-masing menampung maksimal satu rangkaian. Saat disimpan atau dibawa, `slotId = nil` dan cahaya kembali ke 1. Server mereplikasi model yang terlihat bersama. Status membawa hanya berlaku selama sesi.
- Client memasang pendengar `ProfileSnapshot` sebelum meminta data awal dan memakai `ClientSnapshot` dengan `revision` tertinggi dalam sesi. Kirim ulang snapshot kepada pemilik setelah perubahan. `GiftReceived` (`GiftNotification`) dan `GiftStatusUpdated` (`GiftStatusUpdate`) hanya untuk notifikasi. Profil lengkap, data transaksi dan log pembatasan tetap di server.
- Atribut `WorldClockEpoch` pada `LioraRemotes` menjadi acuan jam desa bersama `Workspace:GetServerTimeNow()`. Bootstrap menunggu nilai tersebut dan mengikuti perubahan atribut. Event `WorldClockSync` dicadangkan. T-004 menggunakan `WorldClock.getSnapshot` untuk interpolasi preset.

### Skema Profil Pemain (`schemaVersion = 1`)
```lua
{
	schemaVersion = 1,
	coins = 100,
	inventory = {
		flowers = {}, -- [flowerId] = count
		fish = {},    -- [fishId] = count
		furniture = {}, -- [itemId] = { owned = true, unlockedVariants = { "oak" } }
	},
	flowers = {},      -- daftar FlowerInstance yang sedang dirawat di rumah
	inbox = {},        -- daftar GiftRecord berstatus Delivered (belum dibuka)
	outbox = {},       -- daftar OutboxEntry kiriman keluar (Pending/Queued/Delivered/Opened)
	processedGiftIds = {}, -- ring buffer maks. 256 entri { id, at }
	giftRateLog = {},  -- catatan harian anti-spam { dayKey, totalSent, byRecipient = { [userId] = n } }
	memoryAlbum = {},  -- daftar bunga kering & riwayat hidup bunga
	decor = {
		v = 1,
		slots = {},    -- [slotId] = { itemId = string, variantId = string }
	},
	jobs = {
		florist = { reputation = 0, dailyDayKey = "", dailyCompleted = 0 },
	},
	npcs = {},         -- [npcId] = { hearts = 0, points = 0, seenEvents = {} }
	miso = { lastFedAt = 0, lastPetAt = 0, mood = 100 },
	processedReceipts = {}, -- ring buffer PurchaseId Developer Products
}
```

### Protokol Hadiah Offline & Lintas Server (`ProfileStore:MessageAsync`)
Berdasarkan verifikasi source `ProfileStore.luau`:
- Antrean `GlobalUpdates` dibatasi `MAX_MESSAGE_QUEUE = 1000` (pesan terlama dibuang bila penuh).
- `ProfileStore` sudah memakai `MessagingService` internal (`PS_<sessionId>`) untuk membangunkan server aktif penerima.
- Pembersihan pesan yang dipanggil `processed()` terjadi dalam **satu `UpdateAsync` atomik** bersama penulisan `profile.Data`.

**Alur Transaksi 4 Status:**
1. **`Pending`**: Server memvalidasi saldo & komposisi buket pengirim → memotong saldo → menyimpan entri `Pending` di `outbox` pengirim → menunggu save pengirim berhasil (`OnAfterSave`).
2. **`Queued`**: Server memanggil `ProfileStore:MessageAsync(recipientKey, giftPayload)`. Jika sukses, status `outbox` naik ke `Queued`.
   - **Aturan retry:** Hanya status `Pending` yang boleh dicoba ulang otomatis pada sesi berikutnya. Status `Queued` **tidak** dikirim ulang otomatis agar tidak membanjiri antrean 1.000 pesan ketika penerima lama tidak login.
3. **`Delivered`**: Saat penerima online/login, `Profile:MessageHandler` memverifikasi `giftId` belum ada di `processedGiftIds`, `inbox`, `flowers`, maupun `memoryAlbum` → memasukkan hadiah ke `inbox` (belum dibuka) + mencatat `giftId` ke `processedGiftIds` (maks. 256 entri terbaru) → memanggil `processed()`. Setelah `profile.OnAfterSave` memastikan `giftId` tersimpan permanen di `last_saved_data`, server penerima mengirim balik konfirmasi `Delivered` ke pengirim via `MessageAsync`.
4. **`Opened`**: Penerima membuka hadiah secara manual → hadiah berpindah dari `inbox` ke daftar bunga aktif dengan **`bornAt = openedAt`**, dan konfirmasi `Opened` dikirim ke pengirim.

**Invarian Wajib:**
- **Umur bunga baru dimulai saat hadiah dibuka (`bornAt = openedAt`).** Hadiah yang dikirim Senin dan dibuka Kamis selalu mulai dari hari ke-1 pada hari Kamis.
- **Batas anti-spam hadiah:** maksimal **3 hadiah per pengirim ke penerima yang sama per hari UTC**, dan maksimal **20 hadiah keluar total per hari UTC**.
- **Deduplikasi tahan lama:** server memeriksa empat tempat untuk menemukan `giftId`, yaitu `processedGiftIds` (256 terbaru), `inbox`, `flowers` dan `memoryAlbum`.

### Transaksi Developer Products (`ProcessReceipt`)
- Validasi dan pemberian item dilakukan di dalam `MarketplaceService.ProcessReceipt`.
- `PurchaseId` dicatat di `profile.Data.processedReceipts` sebelum mengembalikan `Enum.ProductPurchaseDecision.PurchaseGranted`, dan hanya dikembalikan setelah penyimpanan profil terkonfirmasi.

---

## 5. Cakupan MVP & Enam Pilar

### MVP Beta
- **Desa Liora** (1 kawasan ringkas padat & hidup) + **Pantai Seruni** (dermaga & Pondok Pancing) + **1 Rumah Starter**.
- **12 jenis bunga MVP** (diadaptasi dari Liora v12), buket **1–12 tangkai**, perawatan air/cahaya/kesegaran berbasis waktu nyata, dan **Memory Album** (riwayat bunga + bunga kering yang dirender ulang dari data).
- **Pekerjaan Toko Bunga (per pesanan, 30–90 detik, tanpa timer gagal otomatis):**
  - 4 tingkat tantangan (Pemula → Junior → Florist → Expert).
  - Server menilai komposisi buket; salah rangkai bisa diperbaiki tanpa memutus streak.
  - Bonus streak pada 3 dan 5 pesanan beruntun (putus hanya saat pemain meninggalkan meja kerja).
  - Pengurangan bayaran bertahap (*soft cap*) setelah 15 pesanan per hari agar ekonomi stabil.
  - Reputasi Florist membuka gelar, celemek, dan variasi buket.
- **Dekorasi 8 Curated Anchor Slots (`01`–`08`):** Meja dekat jendela, Meja samping, Dinding utama, Rak kecil, Sudut ruangan, Lantai tengah, Tirai jendela, Sudut Miso. Mendukung variasi warna via pewarnaan bagian model bertag `Tint` (`oak`, `walnut`, `ivory`, `cherry`). Skema `decor.v = 1` siap migrasi ke sistem grid pada Update 2.
- **NPC & Friendship awal:** Pak Darmo (Pantai/Pondok) & Mbak Sari (Penjaga Toko Bunga), masing-masing 3 tingkat Heart + 1 Heart Event, dialog kondisional berbasis aturan (tanpa LLM runtime).
- **Miso:** memberi makan, mengelus, dan tidur di sudut rumah.
- **Memancing:** 6 ikan, 5 rarity, responsif di client dengan hasil tangkapan divalidasi server.
- **Monetisasi kosmetik murni + Regional Pricing:** 2 Game Pass awal pada MVP; tidak ada pay-to-win, tidak ada Paid Random Items, dan tidak ada mekanik layu paksa.

---

## 6. Target Prototipe Pertama (Vertical Slice) & Peta Jalan

### Target Prototipe Pertama (Milestone M0)
Satu pengalaman lengkap yang benar-benar bisa dimainkan:
> **1 Toko Bunga + 1 Rumah Starter + 2 Pemain R6 + 1 Buket yang bisa dirangkai, dikirim lintas server/offline, diterima, dibuka (`bornAt = openedAt`), dan dirawat.**

*Catatan uji:* Pengiriman lintas server/offline memerlukan Place uji yang di-publish di Roblox dengan *Enable Studio Access to API Services* aktif. Logika inti tetap diuji secara otomatis di Lune dengan ProfileStore mock sebelum masuk Studio.

### Peta Jalan
| Tahap | Fokus |
| --- | --- |
| **M0 · Prototype** | Vertical slice Toko Bunga, 1 rumah, R6, rangkai–kirim–terima–rawat buket, preset cahaya |
| **M1 · Alpha** | Desa Liora ringkas, pekerjaan Florist per pesanan, ProfileStore penuh, Memory Album |
| **M2 · Beta / MVP** | Pantai Seruni, mancing 6 ikan, Miso, 8 slot dekorasi, Pak Darmo & Mbak Sari (Heart 1–3), 2 Game Pass kosmetik |
| **Update 1** | Toko Roti, 4 NPC tambahan, quest & Heart Events |
| **Update 2** | Dekorasi sistem grid + rotasi 90° (migrasi `decor.v = 1 → 2`), perluasan rumah & Miso |
| **Update 3** | Kebun kecil, dapur ikan & resep |
| **Update 4** | Toserba & perluasan kawasan pemukiman |
| **Update 5** | Festival Lentera Seruni (kolaboratif satu server) |
