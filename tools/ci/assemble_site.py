#!/usr/bin/env python3
"""Assemble the GitHub Pages site from a Godot web export.

Layout (same as the hand-deployed v1.0/v1.1 site):
  index.html            custom shell (web/shell.html, placeholders filled)
  manifest.webmanifest  from web/
  apk-update.json       generated from version.json + built pack hash/size
  bgm_town.mp3          loading music, copied from assets/music
  index.png / index.icon.png / index.apple-touch-icon.png   from export
  godot/index.js + audio worklets                           from export
  godot/index.wasm.part1/.part2   wasm split < 25 MB (shell rejoins)
  <pack>.part1/.part2             pack split < 25 MB (shell rejoins)

Usage: assemble_site.py <repo-root> <export-dir> <site-dir>
"""
import hashlib
import json
import os
import shutil
import subprocess
import sys

ROOT, EXPORT, SITE = sys.argv[1], sys.argv[2], sys.argv[3]
SPLIT = 16_777_216  # 16 MiB, safely under the 25 MB web-upload limit
BASE = "https://adriann22451-code.github.io/Emberfall"

version = json.load(open(os.path.join(ROOT, "version.json")))
pack_name = version["pack"]

# The workflow pasted into the repo lost its separate export step, so
# export here when the export output is missing. Harmless when the
# workflow does export first: existing output is reused as-is.
if not (os.path.exists(os.path.join(EXPORT, "index.wasm"))
        and os.path.exists(os.path.join(EXPORT, "index.pck"))):
    godot = (os.environ.get("GODOT_BIN")
             or os.path.expanduser("~/godot-ci/godot"))
    if not os.path.exists(godot):
        godot = shutil.which("godot") or godot
    os.makedirs(EXPORT, exist_ok=True)
    print(f"export output missing; running {godot} --export-release Web")
    subprocess.run(
        [godot, "--headless", "--path", ROOT,
         "--export-release", "Web",
         os.path.abspath(os.path.join(EXPORT, "index.html"))],
        check=True)

os.makedirs(os.path.join(SITE, "godot"), exist_ok=True)


def split_file(src, dest_base):
    size = os.path.getsize(src)
    parts = []
    with open(src, "rb") as f:
        i = 1
        while True:
            chunk = f.read(SPLIT)
            if not chunk:
                break
            part = f"{dest_base}.part{i}"
            with open(part, "wb") as out:
                out.write(chunk)
            parts.append(part)
            i += 1
    print(f"split {src} ({size}) -> {[os.path.basename(p) for p in parts]}")
    return size, parts


wasm_size, wasm_parts = split_file(
    os.path.join(EXPORT, "index.wasm"),
    os.path.join(SITE, "godot", "index.wasm"))
pack_src = os.path.join(EXPORT, "index.pck")
pack_size, pack_parts = split_file(pack_src, os.path.join(SITE, pack_name))
# Part lists are dynamic: a pack over 32 MiB needs a .part3, and the
# shell/manifest must name every part or the game loads truncated.
wasm_part_names = ["godot/" + os.path.basename(p) for p in wasm_parts]
pack_part_names = [os.path.basename(p) for p in pack_parts]
pack_sha = hashlib.sha256(open(pack_src, "rb").read()).hexdigest()

for name in ("index.js", "index.audio.worklet.js",
             "index.audio.position.worklet.js"):
    shutil.copy(os.path.join(EXPORT, name), os.path.join(SITE, "godot", name))
for name in ("index.png", "index.icon.png", "index.apple-touch-icon.png"):
    src = os.path.join(EXPORT, name)
    if os.path.exists(src):
        shutil.copy(src, os.path.join(SITE, name))
shutil.copy(os.path.join(ROOT, "assets/music/bgm_town.mp3"),
            os.path.join(SITE, "bgm_town.mp3"))
shutil.copy(os.path.join(ROOT, "web/manifest.webmanifest"),
            os.path.join(SITE, "manifest.webmanifest"))

shell = open(os.path.join(ROOT, "web/shell.html")).read()
shell = (shell.replace("__PACK_PARTS__", json.dumps(pack_part_names))
              .replace("__WASM_PARTS__", json.dumps(wasm_part_names))
              .replace("__PACK_NAME__", pack_name)
              .replace("__PACK_SIZE__", str(pack_size))
              .replace("__WASM_SIZE__", str(wasm_size))
              .replace("__VERSION__", version["version"]))
assert "__" not in shell.split("GODOT_CONFIG")[1].split(";")[0], "unfilled placeholder"
open(os.path.join(SITE, "index.html"), "w").write(shell)

manifest = {
    "label": version["label"],
    "version": version["version"],
    "pack_url": f"{BASE}/{pack_name}",
    "sha256": pack_sha,
    "size": pack_size,
    "pack_parts": [f"{BASE}/{name}" for name in pack_part_names],
}
with open(os.path.join(SITE, "apk-update.json"), "w") as f:
    json.dump(manifest, f, indent=2)
    f.write("\n")
print("apk-update.json", manifest)
print("site assembled at", SITE)
