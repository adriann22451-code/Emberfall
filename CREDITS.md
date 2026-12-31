# CREDITS — VFX Saint, War Cry, Frost Nova, Dragoon, Ranger, Berserker

Sheet Saint, War Cry, dan Frost Nova dibuat sendiri untuk
Emberfall dengan skrip Python (PIL + noise Perlin/fbm +
domain warping), bukan aset luar/paket aset/gambar AI dan
tanpa lisensi pihak ketiga/CC0. Sheet Dragoon memakai
sprite AI terlampir Zico seperti dicatat di bagian Dragoon
di bawah. Hak pakai mengikuti proyek Emberfall milik Zico.

## Saint (4 PNG)
- `holy-smite-8f-512.png`
- `radiant-heal-back-8f-512.png`
- `radiant-heal-front-8f-512.png`
- `sanctuary-nova-8f-512.png`

Sumber: generator lokal `make_vfx_saint.py`.

## War Cry (2 PNG)
- `war-cry-back-8f-512.png`
- `war-cry-front-8f-512.png`

Sumber: generator lokal `make_vfx_v2.py` / `make_vfx_v3.py`
(api, batu, debu, percikan dilukis dengan noise sendiri).

## Frost Nova (2 PNG)
- `frost-nova-back-8f-512.png`
- `frost-nova-front-8f-512.png`

Sumber: generator lokal `make_vfx_v3.py`; 4 sprite kristal
es dilukis sendiri (noise/faset/urat/rim light), bukan
aset luar/AI.

Sprite hero pada GIF pratinjau adalah aset Emberfall sendiri.

## Dragoon (4 PNG, v3.9)
- `dragon-spear-thrust-8f-512.png`
- `dragon-dive-8f-512.png`
- `flame-spear-cyclone-back-8f-512.png`
- `flame-spear-cyclone-front-8f-512.png`

Api/asap/batu/retakan: generator lokal
`make_vfx_dragoon_attached.py` (noise Perlin/fbm +
domain warping).

Sprite `dragoon_wing`, `dragoon_head`, dan
`dragoon_lance` adalah gambar buatan AI yang dilampirkan
Zico pada 29 Des 2026. Nama generator AI belum disebutkan
oleh Zico, jadi tidak dicatat/dikarang di sini. Sprite
tidak digambar ulang; hanya latar putih dibuang jadi
transparan, lalu diskala/diputar/dicerminkan. Izin
komersial generator tersebut belum terkonfirmasi.

## Ranger (revisi total lokal, tanpa sheet)
Sheet Ranger frame 256 dan sprite crossbow/wolf tambahan
DIHAPUS dari jalur skill. VFX kini bow di tangan hero,
trap kecil gambar kode, dan anjing pendamping asli game.
Tidak ada aset AI Ranger yang dipakai di revisi ini.

## Berserker (revisi lokal v3.12, tanpa sheet)
VFX Bloodrage, Cross Axe Rend, dan Twin Axe Maelstrom
digambar kode (tebasan melengkung, aura api, debu) di
atas sprite hero Berserker aset Emberfall sendiri.
Tidak ada aset luar/AI/CC0 baru dan tidak perlu upload PNG.

## Necromancer (revisi lokal v3.13, tanpa sheet)
VFX Soul Bolt, Dark Legion, dan Soul Nova digambar kode
(orb tengkorak jiwa, retakan tanah, gelombang cincin)
di atas sprite tentara/hero aset Emberfall sendiri.
Tidak ada aset luar/AI/CC0 baru dan tidak perlu upload PNG.

- Paladin animation sprite fix v3 (12 frames, 30 Dec 2026): generated with Muse Image from the existing Paladin sprites as identity reference, approved by Zico; commercial-use permission not yet confirmed.

## Ikon 3 potion HP (v3.20 lokal, belum tayang)

`item_potion_small`, `item_potion_hp`, dan `item_potion_large`
dipotong dari satu gambar buatan AI (Muse Image) yang dibuat
atas permintaan Zico pada 30 Des 2026, lalu diskalakan ke kanvas
96x96. Izin penggunaan komersial Muse Image belum terkonfirmasi;
jangan klaim ikon ini bebas hak komersial.

## Ikon material elite/boss (v3.20 lokal, belum tayang)

`mat_boss_core`, `mat_boss_core_0` s.d. `mat_boss_core_19`,
`item_ember_ore`, dan `item_aegis_ore` dipotong dari empat gambar
buatan AI (Muse Image) yang dibuat atas permintaan Zico pada
30 Des 2026, lalu diskalakan ke kanvas 96x96. Izin penggunaan
komersial Muse Image belum terkonfirmasi; jangan klaim ikon ini
bebas hak komersial.

- Ikon 8 sword Swordmaster (gear_sword_*, 30 Des 2026): dibuat dengan Muse Image dari referensi ikon dagger lama; izin penggunaan komersial belum terkonfirmasi.

- Ikon 8 kusarigama Shadowblade (gear_kusarigama_*, 30 Des 2026): dibuat dengan Muse Image dari referensi ikon sword; izin penggunaan komersial belum terkonfirmasi.

- Ikon 8 crossbow Ranger, 8 spear Dragoon, 8 twin axes Berserker (30 Des 2026): dibuat dengan Muse Image; izin penggunaan komersial belum terkonfirmasi.

## Sprite Shadowblade (v3.21 lokal, belum tayang)

40 frame idle/walk/attack Shadowblade dibuat dengan Muse Image
atas permintaan Zico pada 30 Des 2026 dari referensi sprite
Shadowblade lama, lalu dipotong dan dibersihkan lokal. Izin
penggunaan komersial Muse Image belum terkonfirmasi; jangan
klaim sprite ini bebas hak komersial.

## Sprite Dark Legion wraith Necromancer (tahap 1 lokal, 30 Des 2026)

25 frame `darkwraith_{arah}_{frame}.png` dilampirkan Zico sebagai
ZIP dan dipakai apa adanya untuk ketiga summon Dark Legion.
Nama generator dan izin penggunaan komersial belum dikonfirmasi;
jangan klaim sprite ini bebas hak komersial.

## Aset Verdant Forest tahap 1 (v3.24, 30 Des 2026)

Kolam hutan `verdant_forest_pond.png` dan 4 batu pijakan
`verdant_stepping_stone_0..3.png` dibuat dengan Muse Image
atas permintaan Zico, lalu dibersihkan lokal. Izin penggunaan
komersial Muse Image belum terkonfirmasi; jangan klaim aset
ini bebas hak komersial.

## Aset Verdant v3.25 (31 Des 2026)

Daun kering `verdant_dry_leaf_0..3.png` dibuat dengan Muse Image
atas permintaan Zico, dibersihkan lokal. Kolam `verdant_forest_pond.png`
diedit lokal (saluran ditutup tepi berlumput). Tekstur sungai
`river_water_seamless.png` dibuat lokal dari aset sungai asli
`river_water_lumi77.png` (blend wrap seamless). Izin penggunaan
komersial Muse Image belum terkonfirmasi; jangan klaim bebas hak komersial.

## Aset desa v3.26 (31 Des 2026 - 1 Jan 2027)

Gereja besar `city_chapel_big.png` dan rumah hewan `city_petstable.png`
dibuat dengan Muse Image atas prompt Zico, di-key dan dibersihkan
lokal. Tekstur jalan/tepi sungai Verdant dibuat lokal dari aset asli.
`city_blacksmith.png` diedit lokal (asap bawaan dihapus). Izin
penggunaan komersial Muse Image belum terkonfirmasi.
