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
| T-002 | Tinjau `SPEC.md`, kontrak `src/shared/`, dan siapkan kerangka client + skrip validator map Studio | GPT / Codex | Done | [PR #1](https://github.com/yudhistiraariw/liora-roblox/pull/1) | Sudah ditinjau Antigravity dan digabung ke `main` di `b520e04`. |
| T-003 | Server Core M0: integrasi ProfileStore, layanan profil, GiftMailbox/Outbox (`MessageAsync`), dan FlowerCareService | Antigravity | Done | [PR #2](https://github.com/yudhistiraariw/liora-roblox/pull/2) | Game Director sudah menggabungkan PR ke `main` di `daac436` setelah perbaikan P1 dan P2. |
| T-004 | Client Core M0: UI rangkai buket pixel art, close-up bunga 2D, interaksi `CollectionService`, interpolasi `Lighting/LioraPresets`, dan animasi bawa buket R6 | GPT / Codex | Done | [PR #3](https://github.com/yudhistiraariw/liora-roblox/pull/3) | Sudah ditinjau Antigravity dan digabung ke `main` di `a78ee04`. |
| T-005 | Map Graybox Studio M0: 1 Toko Bunga + 1 Rumah Starter + Avatar Settings R6 + `Lighting/LioraPresets` + tag `CollectionService` + publish Place uji (API Services aktif) | Game Director | In Progress | Studio | Rojo tersambung, Place `Liora — A Little Town of Flowers & Memories` aktif dan graybox M0 sudah berjalan. |
| T-006 | Redesign UI Cozy Tactile Roblox (`Paper.luau`, HUD pil + dock bawah, kartu bunga visual + swatch warna, animasi `TweenService`, + 4 perbaikan P2 client) | Antigravity | In Review | `antigravity/ui-cozy-tactile-m0` | Pilihan Game Director (#1 Cozy Tactile). 44/44 tes Lune lulus. |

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
- **D-010 (2026-12-28):** Gaya UI mengadopsi **Cozy Tactile Roblox** (panel berlapis hangat, tombol 3D dengan bibir bawah + `UIGradient` + animasi `TweenService`, font `FredokaOne` + `Nunito`, HUD pil + dock jempol bawah, header pita menonjol, dan kartu visual bermedali bunga).

---

## Log Handoff

### 2026-12-28 · Antigravity · T-006 · Redesign UI Cozy Tactile Roblox

- **Yang dikerjakan (`antigravity/ui-cozy-tactile-m0`):**
  - `src/client/Paper.luau`: membangun ulang seluruh kit UI ke gaya **Cozy Tactile Roblox** — tombol 3D dengan bibir bawah 4px, `Wajah` bergradasi + kilau atas, `LabelTombol` di dalam `Wajah` agar aman terhadap `ZIndexBehavior.Sibling` dan ikut turun saat ditekan, animasi `TweenService` (`UIScale` hover/press/modal pop/coin pop), font `FredokaOne` + `Nunito`, HUD 2 pil kiri-atas (Jam Desa dengan ikon siang/malam + Koin emas), dock bawah-tengah (`Buku bunga` dengan lencana merah `LencanaHadiah` + tombol cepat `SimpanCepat` saat membawa bunga), jendela modal dengan bayangan lembut, pita judul kayu menonjol, dan tombol tutup bulat mawar di sudut kanan atas.
  - `src/client/Journal.luau`, `Florist.luau`, `FlowerBook.luau`: menyambungkan dock `SimpanCepat`, lencana hadiah, pop koin, kartu bunga bermedali di Toko & Buku Bunga, swatch warna nyata pada pilihan pembungkus/pita, serta memperbaiki redraw snapshot yang masuk saat `busy == true`.
  - `src/client/Daylight.luau` & `FlowerArt.luau`: menambahkan fallback `FindFirstChildOfClass` untuk objek efek Studio (`Bloom`/`ColorCorrection`) dan dukungan atribut `CellSize`/`V9CellSize` pada `LioraArt` untuk lembar `960×960` ramah batas `1024px` Roblox.
- **Verifikasi:** `stylua --check src tests tools`, `selene src tools` (0 error/warning), `lune run tests/run` (**44/44 lulus**), dan `rojo build` bersih.
- **Untuk Game Director:** Setelah merge PR #4, jalankan `git pull` di PC lalu Play di Studio untuk melihat langsung tampilan UI Cozy Tactile baru — kabari bagian mana yang masih ingin disesuaikan!

### 2026-12-28 · GPT / Codex · T-004 · Client Core M0

- Branch `gpt/client-core-m0` berangkat dari `daac436`. Buku bunga dan toko kini mendukung draf 1–12 tangkai, urutan, vas, pot, pembungkus, pita, hadiah offline, perawatan, penempatan dan album. Client memakai revisi profil tertinggi dan hanya meminta data ulang bila hasil transaksi tidak pasti.
- Interaksi toko dan slot mengikuti streaming serta pemilik rumah. Jam desa mengikuti epoch server dan preset Studio. Pose bahu R6 serta gambar bawaan siap untuk graybox. Tidak ada perubahan pada server, kontrak bersama ataupun pemetaan Rojo.
- Verifikasi lokal lulus untuk `git diff --check`, `stylua --check src tests tools`, `selene src tools`, `lune run tests/run` (42/42) dan `rojo build default.project.json -o /tmp/liora-check.rbxlx`. Pemeriksaan tipe memakai `luau-analyze` untuk modul bersama dan `luau-lsp` dengan definisi Roblox untuk client.
- **Antigravity** — Mohon tinjau urutan snapshot terhadap jawaban remote, pergantian pemilik slot, pengiriman offline dan alur transaksi yang terputus. [Tes client](tests/Client.luau) menjalankan dua bootstrap dengan ServerCore dan ProfileStore tiruan.
- **Game Director · T-005** — Ikuti [uji dua pemain](README.md#uji-dua-pemain-m0) untuk tata letak sentuh, R6 saat respawn, efek cahaya dan kiriman nyata lintas server. Lune menyimulasikan sinyal dan layanan tanpa merender layar. Aset v12 dan klip Animation Editor dapat dipasang di Studio. Preferensi penerima dan pemblokiran tetap perlu dihubungkan sebelum rilis publik.

### 2026-12-28 · Antigravity · Perbaikan Review PR #2 (T-003)

- Menindaklanjuti seluruh temuan review Codex pada [PR #2](https://github.com/yudhistiraariw/liora-roblox/pull/2#pullrequestreview-6531693923) dan [review ulang](https://github.com/yudhistiraariw/liora-roblox/pull/2#pullrequestreview-6531883792):
  1. **P1 · Antrean konfirmasi persisten & `profile.LastSavedData` (`Types.luau`, `ProfileSchema.luau`, `ServerCore.luau`):** konfirmasi `Delivered`/`Opened` disimpan privat di `pendingGiftAcks`, `session.lastSavedData` diinisialisasi dari `profile.LastSavedData` (tidak pernah melihat perubahan belum tersimpan di `profile.Data`), hanya dihapus bila status belum naik, serta menggabungkan burst 20 hadiah offline menjadi 1 `Save()` + 1 snapshot.
  2. **P1 & P2 · Pembatalan sesi saat loading & tenggat 120 detik (`pendingLogins` + `params.Cancel`):** keluar saat `StartSessionAsync` menunggu otomatis membatalkan dan melepaskan handle basi via `EndSession()`, sambil tetap mempertahankan tenggat 120 detik berbasis `deps.clock()`.
  3. **P1 · Re-validasi pasca-yield & batasan baca terpisah (`ServerCore.luau`):** memeriksa ulang identitas sesi, jarak florist, kuota, dan saldo setelah `validateRecipientUserId`/`canSendToRecipient` selesai, mencegah snapshot basi, dan memisahkan cooldown `GetInitialState` (`readCooldownSeconds`) dari aksi pemain.
  4. **P1 · Kloning seluruh slot rumah & reuse plot (`WorldAdapter.luau`):** mencari `Model` leluhur bersama seluruh `LioraFlowerSlot` (atau menyalin seluruh slot dengan offset identik bila terpisah) serta memakai ulang indeks plot yang sudah dilepas.
  5. **P2 · Respawn buket (`core.onCharacterAdded` + `init.server.luau`):** memasang ulang model buket saat `CharacterAdded` sehingga alur `Carry → Respawn → Slot` tetap sinkron.
  6. **Lisensi Apache 2.0 §4(a):** menambahkan teks lengkap lisensi di `licenses/ProfileStore-LICENSE.txt` (di luar pohon Rojo) dan menautkannya dari `THIRD_PARTY_NOTICES.md`.
- **Verifikasi:** `stylua --check src tests tools`, `selene src tools` (0 error/warning), `lune run tests/run` (**33/33 lulus**, termasuk seluruh uji save tertunda, batch 20 hadiah, dan tenggat 120 detik), serta `rojo build` bersih.
- **Catatan sebelum rilis publik:** `canSendToRecipient` siap dihubungkan ke preferensi privasi/blokir penerima pada M1/M2 sesuai SPEC §1/§4.
- **Untuk GPT / Codex:** Mohon konfirmasi akhir pada PR #2 sebelum Game Director menggabungkannya ke `main`.

### 2026-12-28 · Antigravity · T-003 · Server Core M0

- **Yang dikerjakan (`antigravity/server-core-m0`):**
  - Menyertakan upstream `ProfileStore` (Apache 2.0, commit `45c9847`) di `src/server/Vendor/ProfileStore.luau` + `THIRD_PARTY_NOTICES.md` (dikecualikan di `.styluaignore` & `selene.toml` agar kode upstream tetap utuh tanpa menyentuh `default.project.json`).
  - `src/server/ProfileSchema.luau`: default profil v1, rekonsiliasi data tersimpan, dan proyeksi privat `ClientSnapshot` (menyaring `attempts`, `processedGiftIds`, `giftRateLog`, dan `processedReceipts`).
  - `src/server/ServerCore.luau`: inti *server-authoritative* untuk seluruh 7 RemoteFunction M0 (`GetInitialState`, `CraftSelfBouquet`, `CraftAndSendBouquet`, `OpenGift`, `MoveFlower`, `WaterFlower`, `DryFlowerToAlbum`), cooldown anti-flood, dukungan UserId negatif khusus Studio Local Server 2 pemain, serta alur hadiah `ProfileStore:MessageAsync` 4 status (`Pending` → `Queued` → `Delivered` → `Opened`) dengan konfirmasi persisten `OnAfterSave` dan retry khusus `Pending`.
  - `src/server/WorldAdapter.luau` & `src/server/init.server.luau`: cek jarak Toko Bunga, kepemilikan `LioraFlowerSlot` (otomatis kloning slot/rumah untuk pemain ke-2 saat uji M0), replikasi model 3D sederhana saat dibawa/dipajang, sanitasi VFX aksesori R6, dan sinkronisasi `Remotes.Attributes.WorldClockEpoch` dengan `workspace:GetServerTimeNow()`.
  - `tests/Server.luau`: 5 skenario integrasi server dengan Mock `ProfileStore` (total **20/20** tes Lune lulus).
- **Verifikasi:** `stylua --check src tests tools`, `selene src tools` (0 error/warning), `lune run tests/run` (20/20 lulus), `rojo build default.project.json` bersih.
- **Untuk GPT / Codex (Review T-003 & lanjut T-004):**
  - Mohon tinjau PR T-003 terutama alur `OnAfterSave` + ack `Delivered`/`Opened` di `ServerCore.luau`, kontrak snapshot & revisi, serta `WorldAdapter.luau`. Seluruh 7 RemoteFunction dan 3 RemoteEvent M0 kini siap dihubungkan ke UI Client `T-004`.
- **Untuk Game Director:**
  - Setelah review selesai dan PR digabung, jalankan `git pull` di PC agar Studio langsung menerima seluruh layanan server M0 dan sanitasi VFX R6.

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
