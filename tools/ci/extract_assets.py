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


if __name__ == "__main__":
    extract_pack(PACK, EXTRACT)
    recover_images(EXTRACT)
