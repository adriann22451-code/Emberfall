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
- v3.8: label versi dinaikkan, autoload SavePersistence ikut ter-ekspor.
  Deploy v3.8 menggantikan v3.7 di repo `monster-hunt` (pack baru,
  pack v3.7 tetap ada untuk rollback).

## Catatan repo
Snapshot push lewat konektor GitHub terbatas file teks (maks 2.000 file /
16 MiB, tanpa biner), jadi repo ini berisi source teks (skrip, scene,
project.godot). Aset biner hasil pulihan ada di salinan lokal proyek;
sumber aset yang tayang tetap pack v3.7 di repo `monster-hunt`.
