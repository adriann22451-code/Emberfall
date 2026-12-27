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
