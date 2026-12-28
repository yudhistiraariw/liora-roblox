# AGENTS.md — Panduan Kerja Bersama (Liora Roblox)

Repositori ini adalah **Liora — A Little Town of Flowers & Memories** versi Roblox.
File ini dibaca bersama oleh **Antigravity**, **GPT / Codex**, dan **Game Director (`@yudhistiraariw`)** agar arsitektur, kontrak kode, dan alur PR tetap konsisten.

---

## 1. Wajib Dibaca Sebelum Mulai

1. Baca [COLLAB.md](COLLAB.md) dan jalankan `gh pr list --state open` sebelum mengklaim tugas atau mengedit file agar tidak bentrok dengan branch agen lain.
2. Baca [SPEC.md](SPEC.md) untuk memahami batas desain, kontrak data, tag `CollectionService`, dan aturan kepatuhan Roblox.

---

## 2. Pembagian Kepemilikan & Peta Direktori

| Direktori / Area | Pemilik Utama | Keterangan |
| --- | --- | --- |
| `Workspace`, `Lighting`, `Terrain`, aset Studio | **Game Director** | Diatur di Roblox Studio; **Rojo dilarang menimpa area ini** |
| `src/shared/` (`ReplicatedStorage/Shared`) | **Bersama** | Kontrak tipe, katalog bunga, tag, remote, logika simulasi murni (wajib lintas review) |
| `src/server/` (`ServerScriptService/Server`) | **Antigravity** | ProfileStore, ekonomi, inventory, mailbox/outbox hadiah, pekerjaan, NPC, quest, friendship, validasi server |
| `src/client/` (`StarterPlayerScripts/Client`) | **GPT / Codex** | UI/UX pixel art, sistem interaksi & close-up bunga, minigame, animasi R6, interpolasi Lighting preset, optimasi mobile |
| `tools/` | **GPT / Codex** | Skrip/plugin validasi map Studio & alat bantu dekorasi |
| `tests/` | **Bersama** | Pengujian otomatis berbasis Lune (`lune run tests/run`) |

---

## 3. Aturan Teknis & Invarian Wajib

1. **Luau Strict (`--!strict`):** Setiap file `.luau` di `src/` dan `tests/` wajib diawali `--!strict`.
2. **Simulasi murni terpisah dari Roblox Engine:** Logika aturan bisnis (`FlowerCatalog`, `WorldClock`, `FlowerCare`, `GiftState`, penilaian pesanan Florist, dsb.) diletakkan di `src/shared/` tanpa bergantung pada `game:GetService(...)` agar bisa diuji penuh di **Lune** dan **GitHub Actions**.
3. **Server-Authoritative:** Client hanya mengirim niat/pilihan pemain; seluruh validasi saldo, hasil tangkapan, penilaian pesanan, status hadiah, pertumbuhan bunga, akses rumah, dan `ProcessReceipt` diputuskan di server.
4. **Invarian Liora:**
   - **Umur bunga dimulai saat hadiah dibuka (`bornAt = openedAt`).** Hadiah belum dibuka tidak pernah menua atau layu.
   - **Retry hadiah hanya untuk `Pending`**, tidak pernah untuk `Queued` (melindungi batas 1.000 pesan `ProfileStore:MessageAsync`).
   - **Batas Rojo:** `default.project.json` hanya memetakan `ReplicatedStorage/Shared`, `ServerScriptService/Server`, dan `StarterPlayerScripts/Client`.
   - **Tahan `StreamingEnabled`:** Semua binding client ke instance ber-tag `CollectionService` wajib mendengarkan `GetInstanceAddedSignal` dan `GetInstanceRemovedSignal`.
   - **Ramah moderasi & mobile:** Tanpa sistem pacaran, tanpa teks bebas antar-pemain, dan UI/tekstur harus ringan untuk Android kelas menengah (Redmi Note 14 4G).
5. **Bahasa:** Teks UI, narasi bunga, dokumentasi, dan pesan commit menggunakan **Bahasa Indonesia** yang hangat dan konsisten dengan identitas Liora.

---

## 4. Perintah Verifikasi Wajib

Sebelum membuat commit atau Pull Request, jalankan seluruh perintah berikut dan pastikan semuanya lulus:

```bash
git diff --check
stylua --check src tests
selene src
lune run tests/run
rojo build default.project.json -o /tmp/liora-check.rbxlx
```

Tambahkan unit test baru di `tests/` untuk setiap fitur atau perbaikan bug pada logika simulasi maupun kontrak data.

---

## 5. Protokol Kolaborasi Antigravity ↔ GPT / Codex

1. **Jangan push langsung ke `main`** setelah bootstrap awal, kecuali diminta langsung oleh Game Director.
2. **Penamaan branch:**
   - Antigravity: `antigravity/<topik-singkat>`
   - GPT / Codex: `gpt/<topik-singkat>`
   - Rilis / integrasi: `feat/<topik>` atau `release/<milestone>`
3. **Perbarui [COLLAB.md](COLLAB.md) di setiap PR:**
   - Ubah status tugas pada **Papan Tugas Aktif**.
   - Tulis ringkasan singkat di **Log Handoff**: perubahan utama, hasil seluruh perintah verifikasi, dan hal yang perlu ditinjau/dilanjutkan.
4. **Cross-Review wajib lewat PR:** Agen penulis membuka PR; agen lain memeriksa bug, keamanan server, kontrak `src/shared`, dan performa mobile sebelum di-merge.
5. **Keputusan & merge selalu di Game Director (`@yudhistiraariw`).** Agen tidak pernah melakukan merge PR sendiri.
