#!/usr/bin/env python3
"""Generate Android launcher icons from the recovered Emberfall logo.

assets/android/emberfall_logo_512.jpg comes back with the extracted assets;
the three icon PNGs referenced by the Android export preset are derived
from it here (full-bleed), so they never need to be stored in the repo.
"""
import os
import sys

from PIL import Image

root = sys.argv[1]
logo = Image.open(os.path.join(root, "assets/android/emberfall_logo_512.jpg")).convert("RGB")
out = {
    "icon_192.png": 192,
    "icon_adaptive_foreground_432.png": 432,
    "icon_adaptive_background_432.png": 432,
}
for name, size in out.items():
    dest = os.path.join(root, "assets/android", name)
    logo.resize((size, size), Image.LANCZOS).save(dest)
    print("icon", dest, size)

# v1.3: loading wallpaper single source. The web shell embeds the hero
# wallpaper as a base64 jpeg; the APK splash / boot splash / account
# menu use the same image from assets/android/loading_wallpaper.png
# (PNG because Godot boot splash only accepts PNG),
# derived here so the binary never needs to be stored in the repo.
import base64
import re

shell = open(os.path.join(root, "web/shell.html")).read()
m = re.search(r"url\(data:image/jpeg;base64,([A-Za-z0-9+/=]+)\)", shell)
assert m, "loading wallpaper not found in web/shell.html"
dest = os.path.join(root, "assets/android/loading_wallpaper.png")
import io
Image.open(io.BytesIO(base64.b64decode(m.group(1)))).convert("RGB").save(dest)
print("wallpaper", dest, os.path.getsize(dest))
