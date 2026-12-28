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

## Perintah Verifikasi (Lokal & CI)

```bash
stylua --check src tests
selene src
lune run tests/run
rojo build default.project.json -o /tmp/liora-check.rbxlx
```
