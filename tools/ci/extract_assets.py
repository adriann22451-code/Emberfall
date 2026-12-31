#!/usr/bin/env python3
"""Extract ONLY assets from the public origin pack into the project tree.

The binary assets of Emberfall are not stored in this repository. They are
recovered on every CI build from the last public export pack
(index_emberfall28.pck, Emberfall v3.7) published in the monster-hunt repo.
Scripts/scenes in this repo are never touched: only assets/ is written.

Steps:
  1. Parse the PCK directory and extract entries under assets/.
  2. Recover images: each <name>.import stub points at a .ctex file whose
     payload is WebP; decode it back to the original image path.
  3. Audio is recovered by tools/ci/recover_audio.gd (Godot itself) plus
     tools/ci/decode_adpcm.py for the IMA-ADPCM wav files.
Executes nothing from the pack.
"""
import io
import shutil
import os
import re
import struct
import sys

from PIL import Image

PACK = sys.argv[1]
ROOT = sys.argv[2]  # project root (repo checkout)
EXTRACT = os.path.join(ROOT, ".ci-extract")


def extract_pack(pack_path, outdir):
    data = open(pack_path, "rb").read()
    assert data[:4] == b"GDPC", "not a Godot pack"
    ver, maj, minor, patch, flags = struct.unpack_from("<IIIII", data, 4)
    file_base, = struct.unpack_from("<Q", data, 24)
    off = 96
    count, = struct.unpack_from("<I", data, off)
    off += 4
    entries = []
    for _ in range(count):
        plen, = struct.unpack_from("<I", data, off)
        off += 4
        path = data[off:off + plen].rstrip(b"\x00").decode("utf-8", "replace")
        off += plen
        foff, fsize = struct.unpack_from("<QQ", data, off)
        off += 16
        off += 16  # md5
        off += 4  # flags
        entries.append((path, foff, fsize))
    print(f"pack godot {maj}.{minor}.{patch} pck v{ver} files={count}")
    kept = 0
    for path, foff, fsize in entries:
        rel = path.removeprefix("res://")
        # Assets only, plus the imported payloads (.ctex/.mp3str/.sample)
        # that live at the pack root and are referenced by asset .import stubs.
        if not (rel.startswith("assets/") or
                re.fullmatch(r"i\d+\.(ctex|mp3str|sample)", rel)):
            continue
        dest = os.path.normpath(os.path.join(outdir, rel))
        if not dest.startswith(os.path.normpath(outdir) + os.sep):
            print("SKIP unsafe", path)
            continue
        os.makedirs(os.path.dirname(dest), exist_ok=True)
        start = file_base + foff
        with open(dest, "wb") as f:
            f.write(data[start:start + fsize])
        kept += 1
    print(f"extracted {kept} asset entries to {outdir}")


def recover_images(root):
    ok = fail = skip = 0
    failures = []
    for dirpath, _dirs, files in os.walk(os.path.join(root, "assets")):
        for fn in files:
            if not fn.endswith(".import"):
                continue
            imp = os.path.join(dirpath, fn)
            orig = imp[:-len(".import")]
            ext = os.path.splitext(orig)[1].lower()
            if ext not in (".png", ".jpg", ".jpeg", ".webp"):
                skip += 1
                continue
            m = re.search(r'path="res://([^"]+)"',
                          open(imp, errors="replace").read())
            if not m:
                fail += 1
                failures.append(orig)
                continue
            ctex = os.path.join(root, m.group(1))
            try:
                d = open(ctex, "rb").read()
                i = d.find(b"RIFF")
                if i < 0:
                    raise ValueError("no RIFF/WebP payload")
                size = int.from_bytes(d[i + 4:i + 8], "little") + 8
                img = Image.open(io.BytesIO(d[i:i + size]))
                img.load()
                if ext in (".jpg", ".jpeg"):
                    img = img.convert("RGB")
                img.save(orig)
                os.remove(imp)
                os.remove(ctex)
                ok += 1
            except Exception as e:  # noqa: BLE001 - report and continue
                fail += 1
                failures.append(f"{orig}: {e}")
    print(f"images recovered={ok} failed={fail} skipped_non_image={skip}")
    for f in failures[:20]:
        print("FAIL", f)
    if fail:
        sys.exit(1)


# Story Cinema remake (2400x1080) overrides. The new binary images are
# not in the origin pack, so CI would restore the old 256x288 images.
# At release time put cinema_01.jpg .. cinema_06.jpg (q82) in
# assets_override/story/ in the repo checkout (one manual GitHub web
# upload, each <1 MB; the connector cannot push binaries). This step
# copies them over the extracted old images and writes the matching
# .import (lossy mode=1 quality 0.85, same uid/path as local project)
# so the exported ctex stays ~jpg size instead of lossless ~2.8 MB
# per image. Missing override = old image kept, with a warning.
CINEMA_IMPORTS = {1: '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://dk61f1umsfar8"\npath="res://.godot/imported/cinema_01.jpg-1fdd1b79c4479aff9322db6276ea8d52.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/story/cinema_01.jpg"\ndest_files=["res://.godot/imported/cinema_01.jpg-1fdd1b79c4479aff9322db6276ea8d52.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.85\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n', 2: '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://cfnncln306uif"\npath="res://.godot/imported/cinema_02.jpg-ccf3963cf7a1935f4a94e28fa5572195.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/story/cinema_02.jpg"\ndest_files=["res://.godot/imported/cinema_02.jpg-ccf3963cf7a1935f4a94e28fa5572195.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.85\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n', 3: '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://b4c2m2y6je3tv"\npath="res://.godot/imported/cinema_03.jpg-154882283a5ebe2056092440f9602826.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/story/cinema_03.jpg"\ndest_files=["res://.godot/imported/cinema_03.jpg-154882283a5ebe2056092440f9602826.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.85\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n', 4: '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://b8ttw1suhlctx"\npath="res://.godot/imported/cinema_04.jpg-28967e6b6822113fec1494479cbea078.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/story/cinema_04.jpg"\ndest_files=["res://.godot/imported/cinema_04.jpg-28967e6b6822113fec1494479cbea078.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.85\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n', 5: '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://cw4hdcv4rigr3"\npath="res://.godot/imported/cinema_05.jpg-e55e634a017618c56fb06f0ad73e4a24.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/story/cinema_05.jpg"\ndest_files=["res://.godot/imported/cinema_05.jpg-e55e634a017618c56fb06f0ad73e4a24.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.85\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n', 6: '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://0ihjnbron36e"\npath="res://.godot/imported/cinema_06.jpg-1835db70171cb628be5baf022d826707.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/story/cinema_06.jpg"\ndest_files=["res://.godot/imported/cinema_06.jpg-1835db70171cb628be5baf022d826707.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.85\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n'}


def apply_cinema_overrides(root, extract):
    src_dir = os.path.join(root, "assets_override", "story")
    dst_dir = os.path.join(extract, "assets", "story")
    os.makedirs(dst_dir, exist_ok=True)
    for i in range(1, 7):
        name = f"cinema_0{i}.jpg"
        src = os.path.join(src_dir, name)
        if not os.path.exists(src):
            print(f"WARN cinema override missing: {name} (old image kept)")
            continue
        shutil.copy(src, os.path.join(dst_dir, name))
        with open(os.path.join(dst_dir, name + ".import"), "w") as f:
            f.write(CINEMA_IMPORTS[i])
        print(f"cinema override applied: {name} "
              f"{os.path.getsize(src)} bytes")


# Title Screen override: key art rev4 2400x1350, logo PNG
# transparan 1600x512, font Nunito Bold + Cinzel (death screen). Binary ini tidak ada di
# pack asal, jadi CI akan membangun title screen tanpa art/logo/
# font. Saat rilis taruh ketiga file di assets_override/title/ di
# repo (upload manual GitHub web; konektor tidak bisa push
# binary). Langkah ini menyalinnya ke aset hasil ekstrak dan
# menulis .import yang sama persis dengan project lokal. Override
# hilang = peringatan, title screen fallback navy/font bawaan.
TITLE_IMPORTS = {
    'title_keyart.jpg': '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://c713v7254ivpf"\npath="res://.godot/imported/title_keyart.jpg-c6ccaf43a6046c5db0860413e4cb8644.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/title/title_keyart.jpg"\ndest_files=["res://.godot/imported/title_keyart.jpg-c6ccaf43a6046c5db0860413e4cb8644.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.85\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n',
    'title_logo.png': '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://cjgoluk375736"\npath="res://.godot/imported/title_logo.png-ed20c80e275f937a7851392f15c78e06.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/title/title_logo.png"\ndest_files=["res://.godot/imported/title_logo.png-ed20c80e275f937a7851392f15c78e06.ctex"]\n\n[params]\n\ncompress/mode=0\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.7\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=true\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n',
    'Nunito-Bold.ttf': '[remap]\n\nimporter="font_data_dynamic"\ntype="FontFile"\nuid="uid://b58phu4ihqtg5"\npath="res://.godot/imported/Nunito-Bold.ttf-d74ddd1f7cb4729fc4973b8a9ecfaded.fontdata"\n\n[deps]\n\nsource_file="res://assets/title/Nunito-Bold.ttf"\ndest_files=["res://.godot/imported/Nunito-Bold.ttf-d74ddd1f7cb4729fc4973b8a9ecfaded.fontdata"]\n\n[params]\n\nRendering=null\nantialiasing=1\ngenerate_mipmaps=false\ndisable_embedded_bitmaps=true\nmultichannel_signed_distance_field=false\nmsdf_pixel_range=8\nmsdf_size=48\nallow_system_fallback=true\nforce_autohinter=false\nmodulate_color_glyphs=false\nhinting=3\nsubpixel_positioning=4\nkeep_rounding_remainders=true\noversampling=0.0\nFallbacks=null\nfallbacks=[]\nCompress=null\ncompress=true\npreload=[]\nlanguage_support={}\nscript_support={}\nopentype_features={}\n',
    'Cinzel.ttf': '[remap]\n\nimporter="font_data_dynamic"\ntype="FontFile"\nuid="uid://dierteoj0xd2s"\npath="res://.godot/imported/Cinzel.ttf-bb831bdaa9419d995c9c0ea978f37f5b.fontdata"\n\n[deps]\n\nsource_file="res://assets/title/Cinzel.ttf"\ndest_files=["res://.godot/imported/Cinzel.ttf-bb831bdaa9419d995c9c0ea978f37f5b.fontdata"]\n\n[params]\n\nRendering=null\nantialiasing=1\ngenerate_mipmaps=false\ndisable_embedded_bitmaps=true\nmultichannel_signed_distance_field=false\nmsdf_pixel_range=8\nmsdf_size=48\nallow_system_fallback=true\nforce_autohinter=false\nmodulate_color_glyphs=false\nhinting=3\nsubpixel_positioning=4\nkeep_rounding_remainders=true\noversampling=0.0\nFallbacks=null\nfallbacks=[]\nCompress=null\ncompress=true\npreload=[]\nlanguage_support={}\nscript_support={}\nopentype_features={}\n',
}


def apply_title_override(root, extract):
    dst_dir = os.path.join(extract, "assets", "title")
    for name, import_text in TITLE_IMPORTS.items():
        src = os.path.join(root, "assets_override", "title", name)
        if not os.path.exists(src):
            print(f"WARN title override missing: {name}")
            continue
        os.makedirs(dst_dir, exist_ok=True)
        shutil.copy(src, os.path.join(dst_dir, name))
        with open(os.path.join(dst_dir, name + ".import"), "w") as f:
            f.write(import_text)
        print(f"title override applied: {name} "
              f"{os.path.getsize(src)} bytes")


# VFX Swordmaster override: 3 spritesheet 4096x512 (Cross/
# Whirlwind/Focus). Binary tidak ada di pack asal; saat rilis
# taruh ketiga PNG di assets_override/vfx/ (upload manual).
# Tanpa override, game fallback efek garis lama.
VFX_IMPORTS = {'ember-cross-slash-8f-512.png': '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://c0n76a1hr0evi"\npath="res://.godot/imported/ember-cross-slash-8f-512.png-c3e5b7fb12fc3a6e26bc848cb3b903d0.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/vfx/swordmaster/ember-cross-slash-8f-512.png"\ndest_files=["res://.godot/imported/ember-cross-slash-8f-512.png-c3e5b7fb12fc3a6e26bc848cb3b903d0.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.7\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n', 'whirlwind-fang-8f-512.png': '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://dyduwcwght04t"\npath="res://.godot/imported/whirlwind-fang-8f-512.png-592bf2dcfd7dcaad292b9fa88f8c5bc2.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/vfx/swordmaster/whirlwind-fang-8f-512.png"\ndest_files=["res://.godot/imported/whirlwind-fang-8f-512.png-592bf2dcfd7dcaad292b9fa88f8c5bc2.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.7\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n', 'swordmasters-focus-8f-512.png': '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://brywd5nxto5fh"\npath="res://.godot/imported/swordmasters-focus-8f-512.png-bb5d13593910808bfffbedab7e3285bd.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/vfx/swordmaster/swordmasters-focus-8f-512.png"\ndest_files=["res://.godot/imported/swordmasters-focus-8f-512.png-bb5d13593910808bfffbedab7e3285bd.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.7\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n'}

# VFX Archer override: 3 spritesheet 4096x512 (Piercing/
# Frost Trap/Arrow Rain), upload manual ke assets_override/vfx/.
VFX_ARCHER_IMPORTS = {'radiant-piercing-arrow-8f-512.png': '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://cyclnclmclsek"\npath="res://.godot/imported/radiant-piercing-arrow-8f-512.png-9c46731ac6ac60b48b3e9b4896973a3f.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/vfx/archer/radiant-piercing-arrow-8f-512.png"\ndest_files=["res://.godot/imported/radiant-piercing-arrow-8f-512.png-9c46731ac6ac60b48b3e9b4896973a3f.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.7\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n', 'frost-trap-8f-512.png': '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://vwlt6hxmq8h"\npath="res://.godot/imported/frost-trap-8f-512.png-5ba35f7fa0d1db322c068b50ef4b39cd.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/vfx/archer/frost-trap-8f-512.png"\ndest_files=["res://.godot/imported/frost-trap-8f-512.png-5ba35f7fa0d1db322c068b50ef4b39cd.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.7\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n', 'arrow-rain-8f-512.png': '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://bnf6265d146fs"\npath="res://.godot/imported/arrow-rain-8f-512.png-3b66ab99ba111b5f6815187277aab1ba.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/vfx/archer/arrow-rain-8f-512.png"\ndest_files=["res://.godot/imported/arrow-rain-8f-512.png-3b66ab99ba111b5f6815187277aab1ba.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.7\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n'}

# VFX Barbarian override: 3 spritesheet 4096x512 (Earthshatter/
# War Cry/Seismic Leap), upload manual ke assets_override/vfx/.
VFX_BARBARIAN_IMPORTS = {'earthshatter-slam-8f-512.png': '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://umhwt813olbge"\npath="res://.godot/imported/earthshatter-slam-8f-512.png-a744c3ca52500341db7780230ebe8f64.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/vfx/barbarian/earthshatter-slam-8f-512.png"\ndest_files=["res://.godot/imported/earthshatter-slam-8f-512.png-a744c3ca52500341db7780230ebe8f64.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.7\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n', 'war-cry-8f-512.png': '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://w3fjgpzyhqsi8"\npath="res://.godot/imported/war-cry-8f-512.png-43b78de813eb8758d469b8344bfa34f4.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/vfx/barbarian/war-cry-8f-512.png"\ndest_files=["res://.godot/imported/war-cry-8f-512.png-43b78de813eb8758d469b8344bfa34f4.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.7\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n', 'seismic-leap-8f-512.png': '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://aacl0cylhm1yf"\npath="res://.godot/imported/seismic-leap-8f-512.png-d48a146e81bd36ff48728732318168ca.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/vfx/barbarian/seismic-leap-8f-512.png"\ndest_files=["res://.godot/imported/seismic-leap-8f-512.png-d48a146e81bd36ff48728732318168ca.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.7\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n', 'war-cry-back-8f-512.png': '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://w3fjgpzyhqsi8"\npath="res://.godot/imported/war-cry-back-8f-512.png-2e09aaa623c0d1d630366cf02f78501a.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/vfx/barbarian/war-cry-back-8f-512.png"\ndest_files=["res://.godot/imported/war-cry-back-8f-512.png-2e09aaa623c0d1d630366cf02f78501a.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.7\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n', 'war-cry-front-8f-512.png': '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://w3fjgpzyhqsi8"\npath="res://.godot/imported/war-cry-front-8f-512.png-894538ab84eac4986725ded499544a90.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/vfx/barbarian/war-cry-front-8f-512.png"\ndest_files=["res://.godot/imported/war-cry-front-8f-512.png-894538ab84eac4986725ded499544a90.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.7\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n'}

# Nama file sumber di repo hasil upload manual 29 Des 2026
# (byte identik sheet kanonis); tujuan di pack tetap kanonis.
VFX_SOURCE_NAMES = {
    'earthshatter-slam-8f-512.png': 'Earthshatter.png',
    'war-cry-8f-512.png': 'War Cry.png',
    'seismic-leap-8f-512.png': 'Seismic Leap.png',
    'burst-fire-8f-512.png': 'Fire.png',
    'burst-ice-8f-512.png': 'Ice.png',
    'burst-wind-8f-512.png': 'Wind.png',
    'burst-arcane-8f-512.png': 'Arcane.png',
    'frost-nova-8f-512.png': 'Frost Nova.png',
    'meteor-inferno-8f-512.png': 'Meteor.png',
    'shadow-cross-8f-512.png': 'Shadow Cross.png',
    'venom-blade-8f-512.png': 'Venom Blade.png',
    'phantom-barrage-8f-512.png': 'Phantom Barrage.png',
    'holy-smite-8f-512.png': 'Holy.png',
    'radiant-heal-back-8f-512.png': 'Radiant back.png',
    'radiant-heal-front-8f-512.png': 'Radiant front.png',
    'sanctuary-nova-8f-512.png': 'Sanctuary.png',
    'war-cry-back-8f-512.png': 'War back.png',
    'war-cry-front-8f-512.png': 'War front.png',
    'frost-nova-back-8f-512.png': 'Frost back.png',
    'frost-nova-front-8f-512.png': 'Frost front.png',
    'dragon-spear-thrust-8f-512.png': 'Thrust.png',
    'dragon-dive-8f-512.png': 'Dive.png',
    'flame-spear-cyclone-back-8f-512.png': 'Cyclone back.png',
    'flame-spear-cyclone-front-8f-512.png': 'Cyclone front.png',
}

VFX_MAGE_IMPORTS = {'burst-ice-8f-512.png': '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://cb5tf44lh5r0w"\npath="res://.godot/imported/burst-ice-8f-512.png-fca1d84e474a7ff8a693a35d6b3fcda6.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/vfx/mage/burst-ice-8f-512.png"\ndest_files=["res://.godot/imported/burst-ice-8f-512.png-fca1d84e474a7ff8a693a35d6b3fcda6.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.7\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n', 'burst-fire-8f-512.png': '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://dmo7pwa3ms85q"\npath="res://.godot/imported/burst-fire-8f-512.png-8fcdbe9fe60cd23dccb97b73e1bd40fe.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/vfx/mage/burst-fire-8f-512.png"\ndest_files=["res://.godot/imported/burst-fire-8f-512.png-8fcdbe9fe60cd23dccb97b73e1bd40fe.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.7\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n', 'burst-wind-8f-512.png': '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://b85q5k5rlgt3q"\npath="res://.godot/imported/burst-wind-8f-512.png-7f82e2eb4c29d7b160fd2e8d6576e0dd.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/vfx/mage/burst-wind-8f-512.png"\ndest_files=["res://.godot/imported/burst-wind-8f-512.png-7f82e2eb4c29d7b160fd2e8d6576e0dd.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.7\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n', 'burst-arcane-8f-512.png': '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://xnggqtjip3fb"\npath="res://.godot/imported/burst-arcane-8f-512.png-48402039ac17c12424b1133f4c2231ed.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/vfx/mage/burst-arcane-8f-512.png"\ndest_files=["res://.godot/imported/burst-arcane-8f-512.png-48402039ac17c12424b1133f4c2231ed.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.7\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n', 'frost-nova-8f-512.png': '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://dqnk3r8n4eupk"\npath="res://.godot/imported/frost-nova-8f-512.png-1957a845c0ae8d9c1b1f29f629c1648c.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/vfx/mage/frost-nova-8f-512.png"\ndest_files=["res://.godot/imported/frost-nova-8f-512.png-1957a845c0ae8d9c1b1f29f629c1648c.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.7\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n', 'meteor-inferno-8f-512.png': '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://bt16c4srvwl66"\npath="res://.godot/imported/meteor-inferno-8f-512.png-ace60f0adc47753ffc5a60d36fff6637.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/vfx/mage/meteor-inferno-8f-512.png"\ndest_files=["res://.godot/imported/meteor-inferno-8f-512.png-ace60f0adc47753ffc5a60d36fff6637.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.7\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n', 'frost-nova-back-8f-512.png': '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://dqnk3r8n4eupk"\npath="res://.godot/imported/frost-nova-back-8f-512.png-d0165449c3e22232ac89830eb56b954f.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/vfx/mage/frost-nova-back-8f-512.png"\ndest_files=["res://.godot/imported/frost-nova-back-8f-512.png-d0165449c3e22232ac89830eb56b954f.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.7\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n', 'frost-nova-front-8f-512.png': '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://dqnk3r8n4eupk"\npath="res://.godot/imported/frost-nova-front-8f-512.png-09c71e304ad079f2c0706ad6c6e1ca67.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/vfx/mage/frost-nova-front-8f-512.png"\ndest_files=["res://.godot/imported/frost-nova-front-8f-512.png-09c71e304ad079f2c0706ad6c6e1ca67.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.7\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n'}

# VFX Assassin override: 3 spritesheet 4096x512 (Shadow Cross/
# Venom Blade/Phantom Barrage), upload manual ke assets_override/vfx/.
VFX_ASSASSIN_IMPORTS = {'shadow-cross-8f-512.png': '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://assassin0vfx36"\npath="res://.godot/imported/shadow-cross-8f-512.png-5c938def74e5d3df96fde0a3c6b91bd1.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/vfx/assassin/shadow-cross-8f-512.png"\ndest_files=["res://.godot/imported/shadow-cross-8f-512.png-5c938def74e5d3df96fde0a3c6b91bd1.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.7\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n', 'venom-blade-8f-512.png': '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://assassin1vfx36"\npath="res://.godot/imported/venom-blade-8f-512.png-936447fe3a5605a37e59d042be0e135e.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/vfx/assassin/venom-blade-8f-512.png"\ndest_files=["res://.godot/imported/venom-blade-8f-512.png-936447fe3a5605a37e59d042be0e135e.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.7\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n', 'phantom-barrage-8f-512.png': '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://assassin2vfx36"\npath="res://.godot/imported/phantom-barrage-8f-512.png-3e6d74067b9cc937b2ab38e8b1cfd98e.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/vfx/assassin/phantom-barrage-8f-512.png"\ndest_files=["res://.godot/imported/phantom-barrage-8f-512.png-3e6d74067b9cc937b2ab38e8b1cfd98e.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.7\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n'}

# VFX Saint override: 3 spritesheet 4096x512 (Holy Smite/
# Radiant Heal/Sanctuary Nova), upload manual ke assets_override/vfx/.
VFX_SAINT_IMPORTS = {'holy-smite-8f-512.png': '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://saint00vfx38"\npath="res://.godot/imported/holy-smite-8f-512.png-41f70ed4c5070ba47030ad66c451d4b9.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/vfx/saint/holy-smite-8f-512.png"\ndest_files=["res://.godot/imported/holy-smite-8f-512.png-41f70ed4c5070ba47030ad66c451d4b9.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.7\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n', 'radiant-heal-back-8f-512.png': '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://saint00vfx38"\npath="res://.godot/imported/radiant-heal-back-8f-512.png-7dc200e5d5e4086292e744a0afc8cd73.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/vfx/saint/radiant-heal-back-8f-512.png"\ndest_files=["res://.godot/imported/radiant-heal-back-8f-512.png-7dc200e5d5e4086292e744a0afc8cd73.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.7\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n', 'radiant-heal-front-8f-512.png': '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://saint00vfx38"\npath="res://.godot/imported/radiant-heal-front-8f-512.png-4486c7ccf1292e9dce15071e0eb0db72.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/vfx/saint/radiant-heal-front-8f-512.png"\ndest_files=["res://.godot/imported/radiant-heal-front-8f-512.png-4486c7ccf1292e9dce15071e0eb0db72.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.7\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n', 'sanctuary-nova-8f-512.png': '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://saint02vfx38"\npath="res://.godot/imported/sanctuary-nova-8f-512.png-c596f0bc49efc6ad5bee1651a4216607.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/vfx/saint/sanctuary-nova-8f-512.png"\ndest_files=["res://.godot/imported/sanctuary-nova-8f-512.png-c596f0bc49efc6ad5bee1651a4216607.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.7\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n'}

VFX_DRAGOON_IMPORTS = {'dragon-spear-thrust-8f-512.png': '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://dragoon0vfx39"\npath="res://.godot/imported/dragon-spear-thrust-8f-512.png-5a016db6b6bce4498d376360fb22cd1e.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/vfx/dragoon/dragon-spear-thrust-8f-512.png"\ndest_files=["res://.godot/imported/dragon-spear-thrust-8f-512.png-5a016db6b6bce4498d376360fb22cd1e.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.7\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n', 'dragon-dive-8f-512.png': '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://dragoon1vfx39"\npath="res://.godot/imported/dragon-dive-8f-512.png-1cbd732b4ea17b740f6b556f0ad9db94.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/vfx/dragoon/dragon-dive-8f-512.png"\ndest_files=["res://.godot/imported/dragon-dive-8f-512.png-1cbd732b4ea17b740f6b556f0ad9db94.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.7\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n', 'flame-spear-cyclone-back-8f-512.png': '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://dragoon2vfx39"\npath="res://.godot/imported/flame-spear-cyclone-back-8f-512.png-63ac6aacc1377a19a634f4437e1c1e2a.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/vfx/dragoon/flame-spear-cyclone-back-8f-512.png"\ndest_files=["res://.godot/imported/flame-spear-cyclone-back-8f-512.png-63ac6aacc1377a19a634f4437e1c1e2a.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.7\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n', 'flame-spear-cyclone-front-8f-512.png': '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://dragoon3vfx39"\npath="res://.godot/imported/flame-spear-cyclone-front-8f-512.png-54bacddd271200d4f8d03abc83fcba39.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/vfx/dragoon/flame-spear-cyclone-front-8f-512.png"\ndest_files=["res://.godot/imported/flame-spear-cyclone-front-8f-512.png-54bacddd271200d4f8d03abc83fcba39.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.7\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n'}


# v3.10: Dive dipisah CI dari Dive.png yang sudah ada.
# Back = piksel hangus gelap di elips tanah (alpha diturunkan
# lagi di kode 0,55, z=-1 bawah monster); front = sisanya.
def _derive_dive_layers(root, extract):
    src = os.path.join(root, "assets_override", "vfx", "Dive.png")
    dst_dir = os.path.join(extract, "assets", "vfx", "dragoon")
    if not os.path.exists(src):
        print("WARN vfx override missing: dragon-dive layers")
        return
    os.makedirs(dst_dir, exist_ok=True)
    img = Image.open(src).convert("RGBA")
    w, h = img.size
    px = img.load()
    back = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    front = img.copy()
    bp, fp = back.load(), front.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            fx = x % 512
            # Elips tanah pusat (256,408); hangus = gelap coklat.
            dx = (fx - 256) / 230.0
            dy = (y - 408) / 68.0
            if y >= 355 and dx*dx + dy*dy <= 1.15 and max(r, g, b) < 90:
                bp[x, y] = (r, g, b, a)
                fp[x, y] = (0, 0, 0, 0)
    for name, layer in (("dragon-dive-back-8f-512.png", back),
                        ("dragon-dive-front-8f-512.png", front)):
        layer.save(os.path.join(dst_dir, name))
        tmpl = VFX_DRAGOON_IMPORTS["dragon-dive-8f-512.png"]
        tmpl = tmpl.replace("dragon-dive-8f-512.png", name)
        tmpl = tmpl.replace("uid://dragoon1vfx39",
                            "uid://dragoon1back310" if "back" in name
                            else "uid://dragoon1front310")
        with open(os.path.join(dst_dir, name + ".import"), "w") as f:
            f.write(tmpl)
        print(f"vfx derived applied: {name}")

def apply_vfx_override(root, extract):
  for subdir, table in (("swordmaster", VFX_IMPORTS),
                        ("archer", VFX_ARCHER_IMPORTS),
                        ("barbarian", VFX_BARBARIAN_IMPORTS),
                        ("mage", VFX_MAGE_IMPORTS),
                        ("assassin", VFX_ASSASSIN_IMPORTS),
                        ("saint", VFX_SAINT_IMPORTS),
                        ("dragoon", VFX_DRAGOON_IMPORTS)):
    dst_dir = os.path.join(extract, "assets", "vfx", subdir)
    for name, import_text in table.items():
        src = os.path.join(root, "assets_override", "vfx",
                           VFX_SOURCE_NAMES.get(name, name))
        if not os.path.exists(src):
            print(f"WARN vfx override missing: {name}")
            continue
        os.makedirs(dst_dir, exist_ok=True)
        shutil.copy(src, os.path.join(dst_dir, name))
        with open(os.path.join(dst_dir, name + ".import"), "w") as f:
            f.write(import_text)
        print(f"vfx override applied: {name} "
              f"{os.path.getsize(src)} bytes")


# Paladin anim sprite fix v3 (30 Des 2026): 12 frame karakter
# diganti. Upload manual ke assets_override/characters/paladin/
# dengan nama persis char_paladin_*.png. Menimpa PNG hasil
# recover dari pack asal di assets/characters/paladin/;
# .import lama sudah dihapus recover_images, Godot import ulang.
PALADIN_FRAME_OVERRIDES = ['char_paladin_down_walk0.png', 'char_paladin_down_walk3.png', 'char_paladin_side_atk1.png', 'char_paladin_up_walk0.png', 'char_paladin_up_walk1.png', 'char_paladin_up_walk2.png', 'char_paladin_up_walk3.png', 'char_paladin_upright_idle.png', 'char_paladin_upright_walk0.png', 'char_paladin_upright_walk1.png', 'char_paladin_upright_walk2.png', 'char_paladin_upright_walk3.png']

def apply_paladin_frame_overrides(root, extract):
    dst_dir = os.path.join(extract, "assets", "characters", "paladin")
    for name in PALADIN_FRAME_OVERRIDES:
        src = os.path.join(root, "assets_override", "characters",
                           "paladin", name)
        if not os.path.exists(src):
            print(f"WARN paladin frame override missing: {name} (old frame kept)")
            continue
        os.makedirs(dst_dir, exist_ok=True)
        shutil.copy(src, os.path.join(dst_dir, name))
        print(f"paladin frame override applied: {name} "
              f"{os.path.getsize(src)} bytes")



# Ikon 3 potion HP (30 Des 2026): item_potion_small/hp/large
# 96x96. Upload manual ke assets_override/items/consumables/
# dengan nama persis. Menimpa ikon lama di
# assets/items/consumables/; .import lama dihapus recover_images,
# Godot import ulang. Tanpa upload, ikon Kecil/Besar kosong dan
# Sedang memakai gambar lama (jangan rilis sebelum terverifikasi).
POTION_ICON_OVERRIDES = ['item_potion_small.png',
                         'item_potion_hp.png',
                         'item_potion_large.png']

POTION_ICON_IMPORTS = {
    'item_potion_small.png': '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://dusvfa5v2oreh"\npath="res://.godot/imported/item_potion_small.png-7ce02c0eb988eb5583b04ad95892b956.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/items/consumables/item_potion_small.png"\ndest_files=["res://.godot/imported/item_potion_small.png-7ce02c0eb988eb5583b04ad95892b956.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.7\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n',
    'item_potion_hp.png': '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://dnrebcq3kag7o"\npath="res://.godot/imported/item_potion_hp.png-177550e904c69f9079d8fb6ce32cbd1f.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/items/consumables/item_potion_hp.png"\ndest_files=["res://.godot/imported/item_potion_hp.png-177550e904c69f9079d8fb6ce32cbd1f.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.7\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n',
    'item_potion_large.png': '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\nuid="uid://b1umein1kvt6q"\npath="res://.godot/imported/item_potion_large.png-4d185324beb094493248af61f09c5991.ctex"\nmetadata={\n"vram_texture": false\n}\n\n[deps]\n\nsource_file="res://assets/items/consumables/item_potion_large.png"\ndest_files=["res://.godot/imported/item_potion_large.png-4d185324beb094493248af61f09c5991.ctex"]\n\n[params]\n\ncompress/mode=1\ncompress/high_quality=false\ncompress/high_quality_mode=0\ncompress/lossy_quality=0.7\ncompress/uastc_level=0\ncompress/rdo_quality_loss=0.0\ncompress/hdr_compression=1\ncompress/normal_map=0\ncompress/channel_pack=0\nmipmaps/generate=false\nmipmaps/limit=-1\nmipmaps/preserve_alpha_test_coverage=false\nmipmaps/alpha_test_threshold=0.5\nroughness/mode=0\nroughness/src_normal=""\nprocess/channel_remap/red=0\nprocess/channel_remap/green=1\nprocess/channel_remap/blue=2\nprocess/channel_remap/alpha=3\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=1\n',
}

def apply_potion_icon_overrides(root, extract):
    dst_dir = os.path.join(extract, "assets", "items", "consumables")
    for name in POTION_ICON_OVERRIDES:
        src = os.path.join(root, "assets_override", "items",
                           "consumables", name)
        if not os.path.exists(src):
            print(f"WARN potion icon override missing: {name}")
            continue
        os.makedirs(dst_dir, exist_ok=True)
        shutil.copy(src, os.path.join(dst_dir, name))
        with open(os.path.join(dst_dir, name + ".import"), "w") as f:
            f.write(POTION_ICON_IMPORTS[name])
        print(f"potion icon override applied: {name} "
              f"{os.path.getsize(src)} bytes")

# Ikon material elite/boss (30 Des 2026): 20 Boss Core per region
# + Ember/Aegis Ore, siluet beda tiap jenis (sebelumnya recolor
# bentuk hati/kepala naga yang sama). Upload manual nama persis ke
# assets_override/items/boss_cores/ dan .../items/materials/.
# Menimpa PNG pack asal; .import lama dihapus recover_images,
# Godot import ulang. Tanpa upload, ikon lama tetap tampil.
BOSS_MATERIAL_ICON_OVERRIDES = {
    "boss_cores": ["mat_boss_core.png"] + [
        "mat_boss_core_%d.png" % i for i in range(20)],
    "materials": ["item_ember_ore.png", "item_aegis_ore.png"],
}

def apply_boss_material_icon_overrides(root, extract):
    for sub, names in BOSS_MATERIAL_ICON_OVERRIDES.items():
        dst_dir = os.path.join(extract, "assets", "items", sub)
        for name in names:
            src = os.path.join(root, "assets_override", "items",
                               sub, name)
            if not os.path.exists(src):
                print(f"WARN boss material icon missing: {sub}/{name}")
                continue
            os.makedirs(dst_dir, exist_ok=True)
            shutil.copy(src, os.path.join(dst_dir, name))
            print(f"boss material icon override: {sub}/{name} "
                  f"{os.path.getsize(src)} bytes")


# Ikon sword Swordmaster (30 Des 2026): 8 PNG 80x80 tipe
# senjata baru "sword" (sebelumnya Swordmaster berbagi dagger
# Assassin). Upload manual nama persis ke
# assets_override/items/gear/sword/. Masuk pack ke
# assets/items/gear/sword/ (folder baru, tidak ada di pack asal);
# .import dibuat CI. Tanpa upload, ikon sword kosong - jangan
# rilis sebelum terverifikasi byte-per-byte.
SWORD_ICON_OVERRIDES = [
    'gear_sword_bronze.png', 'gear_sword_ember.png',
    'gear_sword_frost.png', 'gear_sword_solis.png',
    'gear_sword_set_bloodlord.png', 'gear_sword_set_frostbound.png',
    'gear_sword_set_stormcaller.png', 'gear_sword_set_radiant.png']

def apply_sword_icon_overrides(root, extract):
    dst_dir = os.path.join(extract, "assets", "items", "gear", "sword")
    for name in SWORD_ICON_OVERRIDES:
        src = os.path.join(root, "assets_override", "items",
                           "gear", "sword", name)
        if not os.path.exists(src):
            print(f"WARN sword icon missing: {name}")
            continue
        os.makedirs(dst_dir, exist_ok=True)
        shutil.copy(src, os.path.join(dst_dir, name))
        print(f"sword icon override: {name} "
              f"{os.path.getsize(src)} bytes")


# Ikon kusarigama Shadowblade (30 Des 2026): 8 PNG 80x80 tipe
# senjata baru "kusarigama" (sebelumnya Shadowblade berbagi dagger
# Assassin). Upload manual nama persis ke
# assets_override/items/gear/kusarigama/. Masuk pack ke
# assets/items/gear/kusarigama/; .import dibuat CI. Tanpa upload,
# ikon kusarigama kosong - jangan rilis sebelum terverifikasi.
KUSARIGAMA_ICON_OVERRIDES = [
    'gear_kusarigama_bronze.png', 'gear_kusarigama_ember.png',
    'gear_kusarigama_frost.png', 'gear_kusarigama_solis.png',
    'gear_kusarigama_set_bloodlord.png',
    'gear_kusarigama_set_frostbound.png',
    'gear_kusarigama_set_stormcaller.png',
    'gear_kusarigama_set_radiant.png']

def apply_kusarigama_icon_overrides(root, extract):
    dst_dir = os.path.join(extract, "assets", "items", "gear",
                           "kusarigama")
    for name in KUSARIGAMA_ICON_OVERRIDES:
        src = os.path.join(root, "assets_override", "items",
                           "gear", "kusarigama", name)
        if not os.path.exists(src):
            print(f"WARN kusarigama icon missing: {name}")
            continue
        os.makedirs(dst_dir, exist_ok=True)
        shutil.copy(src, os.path.join(dst_dir, name))
        print(f"kusarigama icon override: {name} "
              f"{os.path.getsize(src)} bytes")


# Ikon crossbow/spear/twin_axe (30 Des 2026): 24 PNG 80x80.
# Upload manual ke assets_override/items/gear/<type>/ nama persis.
RDB_ICON_OVERRIDES = {
 'crossbow': ['gear_crossbow_wood.png','gear_crossbow_ember.png','gear_crossbow_frost.png','gear_crossbow_zephyr.png','gear_crossbow_set_bloodlord.png','gear_crossbow_set_frostbound.png','gear_crossbow_set_stormcaller.png','gear_crossbow_set_radiant.png'],
 'spear': ['gear_spear_bronze.png','gear_spear_ember.png','gear_spear_frost.png','gear_spear_solis.png','gear_spear_set_bloodlord.png','gear_spear_set_frostbound.png','gear_spear_set_stormcaller.png','gear_spear_set_radiant.png'],
 'twin_axe': ['gear_twin_axe_stone.png','gear_twin_axe_ember.png','gear_twin_axe_frost.png','gear_twin_axe_magma.png','gear_twin_axe_set_bloodlord.png','gear_twin_axe_set_frostbound.png','gear_twin_axe_set_stormcaller.png','gear_twin_axe_set_radiant.png']}

def apply_rdb_icon_overrides(root, extract):
    for typ, names in RDB_ICON_OVERRIDES.items():
        dst_dir = os.path.join(extract, "assets", "items", "gear", typ)
        for name in names:
            src = os.path.join(root, "assets_override", "items", "gear", typ, name)
            if not os.path.exists(src):
                print(f"WARN rdb icon missing: {name}")
                continue
            os.makedirs(dst_dir, exist_ok=True)
            shutil.copy(src, os.path.join(dst_dir, name))
            print(f"rdb icon override: {name} {os.path.getsize(src)} bytes")

# Shadowblade sprite baru + rantai kusarigama (v3.21, 30 Des 2026):
# 40 frame karakter upload manual ke
# assets_override/characters/shadowblade/ nama persis
# char_shadowblade_*.png (daftar eksplisit 40; file *_nosickle
# lama di repo TIDAK disalin) menimpa assets/characters/shadowblade/.
# 2 PNG rantai sb_chain_tile/tip upload manual ke
# assets_override/vfx/ masuk assets/vfx/. .import lama dihapus
# recover_images, Godot import ulang.
SHADOWBLADE_FRAME_OVERRIDES = ['char_shadowblade_down_atk0.png', 'char_shadowblade_down_atk1.png', 'char_shadowblade_down_atk2.png', 'char_shadowblade_down_idle.png', 'char_shadowblade_down_walk0.png', 'char_shadowblade_down_walk1.png', 'char_shadowblade_down_walk2.png', 'char_shadowblade_down_walk3.png', 'char_shadowblade_downright_atk0.png', 'char_shadowblade_downright_atk1.png', 'char_shadowblade_downright_atk2.png', 'char_shadowblade_downright_idle.png', 'char_shadowblade_downright_walk0.png', 'char_shadowblade_downright_walk1.png', 'char_shadowblade_downright_walk2.png', 'char_shadowblade_downright_walk3.png', 'char_shadowblade_side_atk0.png', 'char_shadowblade_side_atk1.png', 'char_shadowblade_side_atk2.png', 'char_shadowblade_side_idle.png', 'char_shadowblade_side_walk0.png', 'char_shadowblade_side_walk1.png', 'char_shadowblade_side_walk2.png', 'char_shadowblade_side_walk3.png', 'char_shadowblade_up_atk0.png', 'char_shadowblade_up_atk1.png', 'char_shadowblade_up_atk2.png', 'char_shadowblade_up_idle.png', 'char_shadowblade_up_walk0.png', 'char_shadowblade_up_walk1.png', 'char_shadowblade_up_walk2.png', 'char_shadowblade_up_walk3.png', 'char_shadowblade_upright_atk0.png', 'char_shadowblade_upright_atk1.png', 'char_shadowblade_upright_atk2.png', 'char_shadowblade_upright_idle.png', 'char_shadowblade_upright_walk0.png', 'char_shadowblade_upright_walk1.png', 'char_shadowblade_upright_walk2.png', 'char_shadowblade_upright_walk3.png']

SB_CHAIN_OVERRIDES = ['sb_chain_tile.png', 'sb_chain_tip.png']

def apply_shadowblade_overrides(root, extract):
    dst_dir = os.path.join(extract, "assets", "characters",
                           "shadowblade")
    for name in SHADOWBLADE_FRAME_OVERRIDES:
        src = os.path.join(root, "assets_override", "characters",
                           "shadowblade", name)
        if not os.path.exists(src):
            print(f"WARN shadowblade frame override missing: {name}")
            continue
        os.makedirs(dst_dir, exist_ok=True)
        shutil.copy(src, os.path.join(dst_dir, name))
        print(f"shadowblade frame override applied: {name} "
              f"{os.path.getsize(src)} bytes")
    vfx_dir = os.path.join(extract, "assets", "vfx")
    for name in SB_CHAIN_OVERRIDES:
        src = os.path.join(root, "assets_override", "vfx", name)
        if not os.path.exists(src):
            print(f"WARN sb chain override missing: {name}")
            continue
        os.makedirs(vfx_dir, exist_ok=True)
        shutil.copy(src, os.path.join(vfx_dir, name))
        print(f"sb chain override applied: {name} "
              f"{os.path.getsize(src)} bytes")


# Dark Legion wraith Necromancer (tahap 1 lokal, 30 Des 2026):
# 25 PNG upload manual ke assets_override/characters/necromancer/
# nama persis darkwraith_*.png (daftar eksplisit) masuk ke
# assets/characters/necromancer/. Sprite tentara lama tidak disalin
# ulang oleh handler ini; Godot mengimpor PNG baru dari pack hasil.
DARKWRAITH_OVERRIDES = ['darkwraith_down_walk0.png', 'darkwraith_down_walk1.png', 'darkwraith_down_atk0.png', 'darkwraith_down_atk1.png', 'darkwraith_down_atk2.png', 'darkwraith_downright_walk0.png', 'darkwraith_downright_walk1.png', 'darkwraith_downright_atk0.png', 'darkwraith_downright_atk1.png', 'darkwraith_downright_atk2.png', 'darkwraith_side_walk0.png', 'darkwraith_side_walk1.png', 'darkwraith_side_atk0.png', 'darkwraith_side_atk1.png', 'darkwraith_side_atk2.png', 'darkwraith_up_walk0.png', 'darkwraith_up_walk1.png', 'darkwraith_up_atk0.png', 'darkwraith_up_atk1.png', 'darkwraith_up_atk2.png', 'darkwraith_upright_walk0.png', 'darkwraith_upright_walk1.png', 'darkwraith_upright_atk0.png', 'darkwraith_upright_atk1.png', 'darkwraith_upright_atk2.png']

def apply_darkwraith_overrides(root, extract):
    dst_dir = os.path.join(extract, "assets", "characters",
                           "necromancer")
    for name in DARKWRAITH_OVERRIDES:
        src = os.path.join(root, "assets_override", "characters",
                           "necromancer", name)
        if not os.path.exists(src):
            print(f"WARN darkwraith override missing: {name}")
            continue
        os.makedirs(dst_dir, exist_ok=True)
        shutil.copy(src, os.path.join(dst_dir, name))
        print(f"darkwraith override applied: {name} "
              f"{os.path.getsize(src)} bytes")

# Verdant (v3.24 kolam+batu; v3.25 kolam tertutup edit, 4 daun kering, sungai seamless):
# pijakan upload manual ke assets_override/world/scenery/ nama
# persis (daftar eksplisit 5) masuk ke assets/world/scenery/.
VERDANT_SCENERY_OVERRIDES = ['verdant_forest_pond.png', 'verdant_stepping_stone_0.png', 'verdant_stepping_stone_1.png', 'verdant_stepping_stone_2.png', 'verdant_stepping_stone_3.png', 'verdant_dry_leaf_0.png', 'verdant_dry_leaf_1.png', 'verdant_dry_leaf_2.png', 'verdant_dry_leaf_3.png', 'river_water_seamless.png', 'verdant_dirt_path_seamless.png', 'verdant_river_bank.png']

def apply_verdant_scenery_overrides(root, extract):
    dst_dir = os.path.join(extract, "assets", "world", "scenery")
    for name in VERDANT_SCENERY_OVERRIDES:
        src = os.path.join(root, "assets_override", "world",
                           "scenery", name)
        if not os.path.exists(src):
            print(f"WARN verdant scenery override missing: {name}")
            continue
        os.makedirs(dst_dir, exist_ok=True)
        shutil.copy(src, os.path.join(dst_dir, name))
        print(f"verdant scenery override applied: {name} "
              f"{os.path.getsize(src)} bytes")

# Desa v3.26: gereja besar, rumah hewan Nara, blacksmith edit
# (asap bawaan dihapus) upload manual ke assets_override/city/
# nama persis masuk ke assets/city/.
CITY_OVERRIDES = ['city_chapel_big.png', 'city_petstable.png', 'city_blacksmith.png']

def apply_city_overrides(root, extract):
    dst_dir = os.path.join(extract, "assets", "city")
    for name in CITY_OVERRIDES:
        src = os.path.join(root, "assets_override", "city", name)
        if not os.path.exists(src):
            print(f"WARN city override missing: {name}")
            continue
        os.makedirs(dst_dir, exist_ok=True)
        shutil.copy(src, os.path.join(dst_dir, name))
        print(f"city override applied: {name} "
              f"{os.path.getsize(src)} bytes")


if __name__ == "__main__":
    extract_pack(PACK, EXTRACT)
    recover_images(EXTRACT)
    apply_cinema_overrides(ROOT, EXTRACT)
    apply_title_override(ROOT, EXTRACT)
    apply_vfx_override(ROOT, EXTRACT)
    apply_paladin_frame_overrides(ROOT, EXTRACT)
    apply_potion_icon_overrides(ROOT, EXTRACT)
    apply_boss_material_icon_overrides(ROOT, EXTRACT)
    apply_sword_icon_overrides(ROOT, EXTRACT)
    apply_kusarigama_icon_overrides(ROOT, EXTRACT)
    apply_rdb_icon_overrides(ROOT, EXTRACT)
    apply_shadowblade_overrides(ROOT, EXTRACT)
    apply_darkwraith_overrides(ROOT, EXTRACT)
    apply_verdant_scenery_overrides(ROOT, EXTRACT)
    apply_city_overrides(ROOT, EXTRACT)
    _derive_dive_layers(ROOT, EXTRACT)
