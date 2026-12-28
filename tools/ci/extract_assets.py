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


if __name__ == "__main__":
    extract_pack(PACK, EXTRACT)
    recover_images(EXTRACT)
    apply_cinema_overrides(ROOT, EXTRACT)
    apply_title_override(ROOT, EXTRACT)
