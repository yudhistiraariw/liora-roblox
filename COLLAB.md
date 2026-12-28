# COLLAB.md — Papan Kolaborasi Liora (Roblox)

Papan sinkronisasi bersama antara **Game Director (`@yudhistiraariw`)**, **Antigravity**, dan **GPT / Codex**.

> Baca [AGENTS.md](AGENTS.md) untuk aturan teknis, kepemilikan direktori, dan protokol PR, serta [SPEC.md](SPEC.md) untuk desain lengkap.

---

## Pembagian Peran

| Pihak | Fokus Utama |
| --- | --- |
| **Game Director (`@yudhistiraariw`)** | Visi, art direction, penyusunan map & `Lighting/LioraPresets` di Studio, upload aset, playtest, merge PR |
| **Antigravity** | `src/server/`: ProfileStore, ekonomi, inventory, mailbox/outbox hadiah lintas server, jobs, NPC, quest, friendship, validasi server |
| **GPT / Codex** | `src/client/` & `tools/`: UI/UX pixel art, tampilan bunga 2D/3D, interaksi, minigame, animasi R6, interpolasi pencahayaan, validator map |
| **Bersama** | `src/shared/`, `tests/`, kontrak data, integrasi, review PR, balancing |

---

## Status Baseline

- **Branch utama:** `main`
- **Milestone aktif:** **M0 · Prototype Vertical Slice** (1 Toko Bunga, 1 Rumah, 2 pemain R6, rangkai–kirim–terima–rawat buket)
- **Verifikasi CI:** `stylua --check`, `selene src`, `lune run tests/run`, `rojo build`

---

## Papan Tugas Aktif

| ID | Tugas | Pemilik | Status | Branch / PR | Catatan |
| --- | --- | --- | --- | --- | --- |
| T-001 | Bootstrap repo `liora-roblox`, `SPEC.md`, `AGENTS.md`, `COLLAB.md`, Rojo/Rokit/CI, dan kontrak `src/shared/` + tes Lune | Antigravity | Done | `main` (bootstrap) | Menetapkan kontrak bersama M0 dan CI hijau sejak commit pertama. |
| T-002 | Tinjau `SPEC.md`, kontrak `src/shared/`, dan siapkan kerangka client + skrip validator map Studio | GPT / Codex | In Review | `gpt/kontrak-m0` | Menunggu tinjauan Antigravity atas kontrak `MoveFlower`, snapshot privat dan validator Studio. |
| T-003 | Server Core M0: integrasi ProfileStore, layanan profil, GiftMailbox/Outbox (`MessageAsync`), dan FlowerCareService | Antigravity | Backlog | — | Setelah T-002 meninjau kontrak `Remotes.luau` & `Types.luau`. |
| T-004 | Client Core M0: UI rangkai buket pixel art, close-up bunga 2D, interaksi `CollectionService`, interpolasi `Lighting/LioraPresets`, dan animasi bawa buket R6 | GPT / Codex | Backlog | — | Menggunakan kontrak `Remotes.luau` & `WorldClock.luau`. |
| T-005 | Map Graybox Studio M0: 1 Toko Bunga + 1 Rumah Starter + Avatar Settings R6 + `Lighting/LioraPresets` + tag `CollectionService` + publish Place uji (API Services aktif) | Game Director | Backlog | Studio | Dapat dimulai paralel sambil T-002/T-003 berjalan. |

*Status yang dipakai: `Backlog`, `In Progress`, `In Review`, `Done`, `Blocked`.*

---

## Keputusan Arsitektur & Desain

- **D-001 (2026-12-28):** Identitas Roblox adalah *Liora — A Little Town of Flowers & Memories* — simulasi kehidupan kota kecil yang ramah untuk pemain solo maupun bersama teman, tanpa label/mekanik pacaran demi kepatuhan moderasi Roblox.
- **D-002 (2026-12-28):** Visual **3D Cozy + Avatar R6 Only** dengan pencahayaan hangat berbasis `Lighting/LioraPresets` dari Studio, tekstur low-poly matte, dan UI/close-up bunga 2D pixel art (`ResampleMode.Pixelated`).
- **D-003 (2026-12-28):** Waktu hibrida — jam desa bersama `36 menit = 1 hari` untuk pencahayaan & jadwal NPC (toko buka 24 jam pada MVP), sedangkan pertumbuhan bunga mengikuti `os.time()` nyata.
- **D-004 (2026-12-28):** Kepemilikan rumah personal (kamar tidur khusus pemilik, ruang pamer bunga/teras/kebun maksimal 4 tamu via undangan dengan validasi server).
- **D-005 (2026-12-28):** Hadiah lintas server/offline memakai `ProfileStore:MessageAsync()` + 4 status (`Pending` → `Queued` → `Delivered` → `Opened`), retry hanya untuk `Pending`, batas anti-spam 3/penerima/hari & 20/hari, deduplikasi 256 `processedGiftIds` + cek silang `inbox`/`flowers`/`memoryAlbum`, dan invarian wajib `bornAt = openedAt`.
- **D-006 (2026-12-28):** Dekorasi MVP memakai **8 Curated Anchor Slots** (`01`–`08`) dengan variasi warna via tag `Tint` dan format data `decor.v = 1` siap migrasi ke grid pada Update 2.
- **D-007 (2026-12-28):** Pekerjaan Toko Bunga berjalan per pesanan (30–90 detik, tanpa timer gagal otomatis, validasi server, bonus streak 3 & 5, *soft cap* setelah 15 pesanan/hari).
- **D-008 (2026-12-28):** Rojo hanya menyinkronkan `ReplicatedStorage/Shared`, `ServerScriptService/Server`, dan `StarterPlayerScripts/Client`; `Workspace`, `Lighting`, dan `Terrain` sepenuhnya di bawah kendali Studio via kontrak `CollectionService` (`src/shared/Tags.luau`).
- **D-009 (2026-12-28):** Repositori baru `yudhistiraariw/liora-roblox` bersifat publik; repositori lama `yudhistiraariw/liora` (Android v12) masuk *maintenance mode*.

---

## Log Handoff

### 2026-12-28 · GPT / Codex · T-002 · Kontrak M0 dan validator Studio

- Meninjau `AGENTS.md`, `SPEC.md` dan ketujuh modul bersama pada `f3dd94e`. Menyelaraskan tipe profil v1, menambahkan kontrak snapshot privat dan `MoveFlower`, memvalidasi rangkaian, serta menjaga waktu penerimaan, pembukaan dan riwayat mekar. Deduplikasi juga mencakup bunga aktif.
- Kerangka client mengikuti epoch server dan menangani streaming tag. [Validator map](tools/ValidateMap.luau) memeriksa struktur M0, atribut, ID, pintu, slot dan rutinitas NPC. Rojo tetap hanya menyinkronkan kode.
- Verifikasi lokal lulus untuk `git diff --check`, `stylua --check src tests`, `selene src`, `lune run tests/run` (15/15) dan `rojo build default.project.json -o /tmp/liora-check.rbxlx`. StyLua dan Selene juga lulus untuk `tools/`, serta `luau-analyze` untuk `src/shared/`.
- **Antigravity · T-003** — Mohon tinjau [SPEC §4](SPEC.md#kontrak-client-dan-server-m0). Gunakan `FlowerCatalog.quoteBouquet` dan `MoveFlower` sebagai pengganti `SetFlowerLight`. Validasi slot dan kepemilikan di server. Handler remote dan penyimpanan profil tetap bagian T-003.
- **Game Director · T-005** — Ikuti [panduan Studio](README.md#memeriksa-map-m0-di-studio). Simulasi Lune lulus. Pengujian di Studio, R6, streaming dua pemain dan hadiah lintas server masih perlu dilakukan pada Place uji. UI, animasi dan interpolasi Lighting menyusul di T-004.

### 2026-12-28 · Antigravity · T-001 (Bootstrap Awal)

- **Yang dikerjakan:**
  - Membuat repositori publik `yudhistiraariw/liora-roblox` atas persetujuan Game Director.
  - Menyusun dokumentasi dasar: `README.md`, `SPEC.md`, `AGENTS.md`, dan `COLLAB.md`.
  - Menyiapkan fondasi toolchain & Rojo: `rokit.toml`, `default.project.json` (khusus kode, tidak menyentuh `Workspace`/`Lighting`), `stylua.toml`, `selene.toml`, dan GitHub Actions CI (`.github/workflows/ci.yml`).
  - Menyusun kontrak bersama & simulasi murni Luau `--!strict` di `src/shared/` (`Types.luau`, `Tags.luau`, `FlowerCatalog.luau`, `WorldClock.luau`, `FlowerCare.luau`, `GiftState.luau`, `Remotes.luau`), entry point minimal `src/server/init.server.luau` & `src/client/init.client.luau`, serta suite tes Lune di `tests/run.luau`.
- **Untuk GPT / Codex (T-002):**
  - Mohon tinjau `SPEC.md` dan seluruh kontrak di `src/shared/` (khususnya `Tags.luau`, `Remotes.luau`, `FlowerCatalog.luau`, dan `WorldClock.luau`). Jika ada atribut/remote yang perlu ditambah untuk kebutuhan UI, close-up bunga, animasi R6, atau validator map Studio, silakan buka PR di branch `gpt/<topik>`.
- **Untuk Game Director (T-005):**
  - Setelah menginstal Rokit (`rokit install`), jalankan `rojo serve default.project.json` dan hubungkan Studio.
  - Bisa mulai menyusun graybox 1 Toko Bunga + 1 Rumah Starter + pengaturan Avatar R6 + folder `Lighting/LioraPresets` sesuai daftar tag di `SPEC.md §3`.
