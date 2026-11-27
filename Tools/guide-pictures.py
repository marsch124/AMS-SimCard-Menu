#!/usr/bin/env python3
"""Makes the pictures of Settings > How it works.

The app draws every screen with invented values (its picture mode, --snapshots);
this script cuts the parts the guide shows out of those pictures, by day and by night,
and puts them in App/Resources/Guide. Run it after a change to a screen:

    python3 Tools/guide-pictures.py ["path/to/AMS SimCard Menu.app"]

No real data: the picture mode only knows invented values.
"""
import os, subprocess, sys, tempfile
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "App", "Resources", "Guide")
APP = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
    HERE, "..", "build", "Build", "Products", "Release", "AMS SimCard Menu.app")

# 0.4.1: 3 pixels a point, so the bigger view (1.5 times) stays sharp. GuidePicture.pixelsPerPoint must match.
SCALE = 3

# name in the guide: (picture of the picture mode, cut-out in points: left, top, right, bottom or None for all)
PARTS = {
    "panel":    ("panel-fine", None),
    "datacard": ("panel-fine", (12, 44, 308, 167)),
    "needsyou": ("panel-nearly-used", (8, 40, 312, 226)),
    "newsim":   ("panel-new-sim", (8, 42, 312, 126)),
    "newcard":  ("window-new-card", (26, 64, 634, 318)),
    "messages": ("window-messages", (26, 49, 634, 386)),
    "graphs":   ("window-graphs", (26, 63, 634, 520)),
    "map":      ("window-map", (26, 64, 634, 430)),
    "bestspot": ("window-best-spot", (26, 64, 634, 415)),
    "devices":  ("window-devices", (26, 64, 634, 452)),
}

def main():
    with tempfile.TemporaryDirectory() as folder:
        subprocess.run([os.path.join(APP, "Contents", "MacOS", "AMS SimCard Menu"), "--snapshots", folder, "--scale", str(SCALE)],
                       check=True, timeout=180)
        os.makedirs(OUT, exist_ok=True)
        for name, (source, box) in PARTS.items():
            for tag in ("day", "night"):
                image = Image.open(os.path.join(folder, f"{source}-{tag}.png")).convert("RGB")
                if box:
                    image = image.crop(tuple(SCALE * v for v in box))
                path = os.path.join(OUT, f"guide-{name}-{tag}.png")
                image.save(path, optimize=True)
                print(f"{os.path.basename(path)}  {image.width // SCALE} x {image.height // SCALE} points")

if __name__ == "__main__":
    main()
