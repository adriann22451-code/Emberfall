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
