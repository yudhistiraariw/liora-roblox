# Liora — A Little Town of Flowers & Memories (Roblox)

Kota kecil yang hangat tempat pemain bekerja, berteman, merawat bunga, dan menyimpan kenangan bersama. Dibangun dengan **Roblox Studio**, **Rojo**, **Luau (`--!strict`)**, dan **ProfileStore**.

> Versi web & Android sebelumnya ([`yudhistiraariw/liora`](https://github.com/yudhistiraariw/liora)) kini berada dalam *maintenance mode* di v12 dan menjadi referensi desain serta aset pixel art orisinal.

## Dokumen Utama

- [SPEC.md](SPEC.md) — Spesifikasi desain, visual 3D Cozy R6, kontrak data, hadiah lintas server, tag Studio, dan peta jalan.
- [AGENTS.md](AGENTS.md) — Panduan teknis, kepemilikan direktori, invarian wajib, dan protokol branch/PR untuk Antigravity & GPT/Codex.
- [COLLAB.md](COLLAB.md) — Papan tugas aktif, daftar keputusan arsitektur, dan log handoff.

## Prasyarat Alat (Rokit)

Repositori ini memakai [Rokit](https://github.com/rojo-rbx/rokit) untuk mengunci versi alat (`rojo`, `lune`, `selene`, `stylua`) agar seragam di PC Game Director, agen AI, dan GitHub Actions.

```bash
rokit install
```

## Menjalankan Sinkronisasi ke Roblox Studio (Game Director)

1. Jalankan server Rojo dari root repositori:
   ```bash
   rojo serve default.project.json
   ```
2. Di **Roblox Studio**, buka plugin **Rojo** lalu klik **Connect**.
3. Rojo hanya menyinkronkan kode (`ReplicatedStorage/Shared`, `ServerScriptService/Server`, `StarterPlayerScripts/Client`). `Workspace`, `Lighting`, dan `Terrain` sepenuhnya aman di bawah kendali Studio.

## Memeriksa map M0 di Studio

1. Hubungkan Rojo dan hentikan Play. Aktifkan `Workspace.StreamingEnabled`.
2. Di `Workspace`, beri counter tag `LioraShop` dengan atribut string `ShopId = "florist"`. Beri satu part di rumah tag `LioraFlowerSlot` dengan string `SlotId = "jendela"` dan angka `LightLevel = 2`.
3. Di `Lighting`, buat folder `LioraPresets` dengan tujuh subfolder `Dawn`, `Morning`, `Midday`, `Afternoon`, `GoldenHour`, `Evening` dan `LateNight`.
4. Salin seluruh isi [tools/ValidateMap.luau](tools/ValidateMap.luau) ke **Command Bar** dan jalankan. **Output** menampilkan lokasi objek yang perlu diperbaiki. Ulangi hingga hasilnya `0 masalah`. Skrip hanya membaca map. Aturan tag lengkap ada di [SPEC §3](SPEC.md#kontrak-tag-collectionservice).
5. Saat Play, tekan `F6` untuk memantau jumlah interaksi di Studio atau lihat atribut `Bound_LioraShop` dan `Bound_LioraFlowerSlot` di `Players/<pemain>/PlayerScripts/Client` dari sisi client. Saat objek keluar dan masuk jangkauan streaming, pastikan hitungannya kembali tanpa bertambah ganda.

Pemeriksaan ini mencakup struktur map dan folder preset. Periksa tampilan cahaya, pengaturan avatar R6 serta akses rumah secara terpisah di Studio.

## Uji dua pemain M0

Gunakan pengalaman uji yang terpisah dari produksi. Aktifkan akses Studio ke API Services untuk data uji, pilih avatar R6, lalu jalankan **Server & Clients** dengan dua pemain. Jalankan Rojo pada branch yang ingin diuji.

1. Beri tag toko pada `BasePart` meja atau `Model` kecil dengan `PrimaryPart` di dekat pivot. Jika part utama belum tersedia, client memilih part pertama yang sudah dimuat. Kosongkan `OwnerUserId` pada slot rumah. Server mengisi pemilik saat bermain.
2. Pemain A mendekati toko dan mengetuk **Rangkai bunga** atau menekan **E**. Tambahkan mawar dan daisy, pilih **Susun**, ubah urutan tangkai, pilih pot dan pita, lalu periksa nama akun pemain B sebelum membayar. Pemain uji lokal bisa dipilih dari daftar **Di desa sekarang**. Pencarian akun memakai nama pengguna Roblox atau ID akun sungguhan.
3. Pemain B membuka **Hadiah** atau menekan **B**, membuka kiriman dan mengetuk tangkai untuk melihat maknanya. Periksa bahwa jam desa sama di kedua layar. Umur kuncup mengikuti waktu nyata sejak dibuka. Pemain A dapat melihat perkembangan status di **Kiriman**.
4. Pilih **Siram** lalu **Bawa**. Periksa lengan dan buket dari dua layar saat berjalan serta setelah respawn. Dekati slot rumah B, pilih **Pajang yang dibawa**, lalu periksa lagi bunganya. Pastikan slot milik B tidak menawarkan interaksi untuk A. Keringkan satu bunga uji, periksa album, lalu masuk ulang.
5. Ulangi dengan emulator HP tegak dan mendatar. Periksa gulir, tombol, input akun dan draf saat orientasi berubah. Coba lagi dengan dua akun di server berbeda dan saat penerima offline untuk memeriksa pengiriman nyata melalui ProfileStore.

### Preset waktu dan aset di Studio

- Satu hari desa berlangsung 36 menit. Di tiap folder fase `Lighting/LioraPresets`, isi atribut angka atau `Color3`, misalnya `Brightness`, `Ambient`, `OutdoorAmbient` dan `ExposureCompensation`. Bisa juga memakai `NumberValue` atau `Color3Value` bernama sama. Atribut didahulukan. Hanya nilai yang tersedia di kedua fase berurutan yang diinterpolasi. Contoh uji di jam desa 06.00, nilai `Brightness` 2 di `Dawn` dan 4 di `Morning` menghasilkan 3.
- Untuk efek, buat subfolder `Atmosphere`, `BloomEffect` atau `ColorCorrectionEffect` di tiap fase. Isi properti seperti `Density`, `Intensity` atau `TintColor` sesuai kelasnya. [Daylight](src/client/Daylight.luau) memakai efek pertama dari kelas tersebut yang sudah ada langsung di `Lighting`. Jam tetap berjalan meski folder preset kosong.
- Pose bawaan menggerakkan kedua bahu saat ada buket. Jika tersedia animasi lengan R6 terbitan pemilik pengalaman, pasang `Animation` dengan `AnimationId` yang valid di `ReplicatedStorage/LioraCarryR6`. Client pemilik memainkannya berulang dengan prioritas `Action`. Periksa izin aset dan replikasi dari sisi pemain kedua.
- Bunga pixel art bawaan bisa langsung dipakai. Untuk memasang ilustrasi asli, unggah [lembar sprite Liora v12](https://github.com/yudhistiraariw/liora/tree/aed95d8f7c989b8c68ae9b2228998c5b01f663b4/public/img) melalui Studio. Buat folder `ReplicatedStorage/LioraArt` dan isi atribut **string** berikut dengan `rbxassetid://<ID gambar>` sebelum Play. Pertahankan ukuran lembar dan transparansi. Masing-masing atribut boleh dikosongkan untuk memakai gambar bawaan.

| Tahap | 9 jenis pertama, 1254 × 1254, sel 418 px | Lili, peoni, iris, 800 × 480, sel 160 px |
| --- | --- | --- |
| Kuncup | `Buds` → `buds.png` | `V9Buds` → `v9-buds.png` |
| Mulai mekar | `Opening` → `opening.png` | `V9Opening` → `v9-opening.png` |
| Mekar | `Flowers` → `flowers.png` | `V9Flowers` → `v9-flowers.png` |

## Perintah Verifikasi (Lokal & CI)

```bash
stylua --check src tests tools
selene src tools
lune run tests/run
rojo build default.project.json -o /tmp/liora-check.rbxlx
```
