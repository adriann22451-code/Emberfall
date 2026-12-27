# Emberfall

Godot web MMORPG (pixel 2D). Proyek ini hasil pemulihan dari pack ekspor
v3.7 (`index_emberfall28.pck`, Godot 4.3) di repo `monster-hunt`, karena
proyek sumber aslinya hilang. Pemulihan 27 Des 2026 dengan GDRE Tools
v2.7.4: 13/13 skrip ter-decompile, 2 scene, 5.730 gambar dipulihkan dari
payload WebP di dalam `.ctex` ke path aslinya (kualitas = hasil import
lossy 0.7, bukan PNG asli).

## Status
- `scripts/main.gd` ±79 ribu baris hasil decompile — bisa dibaca/diedit,
  tapi komentar dan sebagian nama lokal asli hilang.
- Audio terpulihkan semua: 27 mp3 diekstrak dari `.mp3str`, 7 wav
  didekode dari IMA-ADPCM `.sample` jadi WAV PCM.
- Satu `.ctex` yatim (`i1105.ctex`) tidak dirujuk aset mana pun.
- Perbaikan save web terpasang: autoload `SavePersistence`
  (`scripts/save_persistence.gd`) — mirror save ke localStorage +
  restore saat boot, mengatasi flush IndexedDB asinkron yang bisa
  menghilangkan progres saat reload cepat.
- v1.0 (27 Des 2026): mulai baru sebagai Emberfall di repo ini +
  GitHub Pages folder `docs/` (alamat
  https://adriann22451-code.github.io/Emberfall/), beda dari penomoran
  lama v3.7 di repo `monster-hunt` yang tetap tayang di alamat lama.
  Skema versi baru: label tampilan v1.0, label numerik update APK
  mulai dari 1 (naik 1 tiap rilis: v1.1 = label 2, dst.), pack
  `index_emberfall_v1_0.pck`. Aman karena APK lama membaca manifest
  repo lama, bukan manifest repo ini. Autoload SavePersistence ikut
  ter-ekspor.

## Catatan repo
Snapshot push lewat konektor GitHub terbatas file teks (maks 2.000 file /
16 MiB, tanpa biner), jadi repo ini berisi source teks (skrip, scene,
project.godot). Aset biner hasil pulihan ada di salinan lokal proyek;
sumber aset yang tayang tetap pack v3.7 di repo `monster-hunt`.

## Akun lokal (v1.2) + rencana migrasi server
Keputusan Zico 27 Des 2026: akun offline dulu, pindah ke server nanti
kalau server sudah ready. Belum ada server game — Emberfall masih
offline simulation, jadi menu awal (Create Account / Login / Play as
Guest) membuat akun LOKAL di perangkat/origin browser ini saja, dan
UI-nya menyatakan itu jujur ("Local account — saved on this device
only. Online accounts coming later.").

Formatnya sengaja dibuat gampang dimigrasi:
- Identitas = username (kunci lowercase, nama tampil dipertahankan).
  PIN tidak pernah disimpan mentah: salt acak 16 byte + SHA-256
  beriterasi 4096× di `user://emberfall_accounts.cfg`, satu section
  `account:<username>` per akun berisi display, salt, pin_hash,
  account_version, origin="local", created_unix, save_file.
  `AccountSystem.export_account_record()` mengeluarkan record datar
  siap JSON untuk diimpor server kelak.
- Save per akun terstruktur: `user://emberfall_save_<username>.cfg`,
  format ConfigFile yang sama dengan save lama, plus section
  `[account]` (username, guest, origin) di dalam save-nya.
- Save lama pra-akun (`user://monster_hunt_online.cfg`) tetap jadi
  save Guest, tidak dihapus/dipindah. Akun baru bisa mengklaim
  (menyalin) progres guest itu sekali; sesudah diklaim, akun lain
  mulai dari karakter baru.
- Di web, SavePersistence memirror file akun + save tiap akun ke
  localStorage (satu key per file) selain save guest lama.

Rencana migrasi saat server ready:
1. Server menerima registrasi username + password; username lokal
   yang sama bisa didaftarkan pemain sebagai akun online-nya
   (cek ketersediaan di server — username lokal tidak menjamin
   nama itu bebas secara global).
2. Impor progres: klien mengunggah `emberfall_save_<username>.cfg`
   + record akun lokal sesudah login online pertama; server
   menyimpan save itu sebagai save akun online. PIN lokal TIDAK
   dipercaya server — pemain menetapkan password online sendiri,
   hash lokal hanya bukti kepemilikan di perangkat.
3. Sesudah terimpor, klien beralih membaca/menulis save dari server;
   file lokal tetap jadi cache/backup offline.

## Build + deploy otomatis (GitHub Actions)
Sejak 27 Des 2026 rilis web tidak lagi upload manual. Workflow
`.github/workflows/deploy-pages.yml` jalan tiap push ke `main`:
runner mengunduh pack asal publik `index_emberfall28.pck` dari repo
`monster-hunt` (verifikasi sha256), memulihkan ASET saja ke `assets/`
(skrip/scene repo tidak ditimpa; `tools/ci/extract_assets.py` +
`recover_audio.gd` + `decode_adpcm.py`), mengambil 3 BGM dari repo
lama, membuat ikon dari logo, mengunduh Godot 4.8 + template web
(di-cache), impor + ekspor headless, memecah pack/wasm <25 MB, lalu
deploy ke Pages sebagai artifact (`upload-pages-artifact` +
`deploy-pages`). Shell kustom ada di `web/shell.html` (placeholder
versi/ukuran/pack diisi `tools/ci/assemble_site.py`), versi rilis di
`version.json` (label numerik APK + versi tampilan + nama pack);
`apk-update.json` dibuat workflow dari pack hasil build.
Syarat sekali saja: Settings -> Pages -> Source: **GitHub Actions**.
Rilis berikutnya cukup: naikkan `version.json`, push source teks.
Catatan: aset biner BARU tidak ikut pipeline kecuali bisa diturunkan
dari sumber publik / dibuat skrip; folder `docs/` lama tidak lagi
dilayani sesudah Source diganti ke GitHub Actions.
