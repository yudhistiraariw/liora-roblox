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
5. Saat Play, lihat atribut `Bound_LioraShop` dan `Bound_LioraFlowerSlot` di `Players/<pemain>/PlayerScripts/Client` dari sisi client. Saat objek keluar dan masuk jangkauan streaming, pastikan hitungannya kembali tanpa bertambah ganda.

Pemeriksaan ini mencakup struktur map dan folder preset. Periksa tampilan cahaya, pengaturan avatar R6 serta akses rumah secara terpisah di Studio.

## Perintah Verifikasi (Lokal & CI)

```bash
stylua --check src tests tools
selene src tools
lune run tests/run
rojo build default.project.json -o /tmp/liora-check.rbxlx
```
