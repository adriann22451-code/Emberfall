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

## Deploy Pages: file terpecah
Pack (31,5 MB) + wasm (32 MB) melebihi limit upload web GitHub
25 MB/file, jadi di `docs/` keduanya di-host sebagai potongan
`.part1`/`.part2` (masing-masing <=16 MiB) dan shell `docs/index.html`
menggabungkannya lagi di browser (interceptor fetch
`emberfall-split-loader`) sebelum engine start. File utuh
`index_emberfall_v1_0.pck` / `godot/index.wasm` memang TIDAK ada di
repo. Dampak update APK: `apk-update.json` mencantumkan `pack_parts`;
bootstrap saat ini hanya membaca `pack_url` utuh dan label manifest
(=1) sama dengan label bawaan APK v1.0 sehingga tidak ada unduhan.
Sebelum label dinaikkan (>1), bootstrap harus diajari mengunduh
`pack_parts` berurutan lalu menggabungkannya (verifikasi sha256 file
utuh tetap sama), atau pack utuh di-host di tempat lain.


## v1.1 (27 Des 2026) — musik diperbaiki
BGM (town/hunting/battle) kini tertanam di pack (`assets/music/`), web tidak lagi fetch `bgm_*.mp3` eksternal yang 404 di alamat Pages baru. Pack `index_emberfall_v1_1.pck` 32122988 byte sha256 a0b52696b6e5feebc3759d851fae2ccfafde47e3aacb9acc6dd67454e0d0b7e7, label APK 2. Bootstrap APK mengunduh `pack_parts` berurutan lalu menggabungkannya.
