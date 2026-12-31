#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later
"""Draws screenshots/social-preview.png: the dark wallpaper, the name and the clock.

draw-social-preview.py [CLOCK]

CLOCK is a square picture of Magi Clock with its case, centered; without it, the
one in the repository (tools/watch.png) is used.
"""
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
WATCH = ROOT/"tools/watch.png"
W, H, K = 1280, 640, 2          # drawn at twice the size
CASE = 0.4880                   # radius of the case, over the side of the picture


def font(style, size):
    path = subprocess.run(["fc-match", "-f", "%{file}", f"Inter:style={style}"], capture_output=True, text=True, check=True).stdout
    f = ImageFont.truetype(path, size*K)
    try:
        f.set_variation_by_name(style)
    except OSError:
        pass
    return f


def cut(path):
    """The watch alone, without its background."""
    im = Image.open(path).convert("RGB")
    n = im.width
    r = CASE*n
    mask = Image.new("L", (n*2, n*2))
    ImageDraw.Draw(mask).ellipse([n - 2*r, n - 2*r, n + 2*r, n + 2*r], fill=255)
    im.putalpha(mask.resize((n, n), Image.LANCZOS))
    e = round(r) + 2
    return im.crop((n//2 - e, n//2 - e, n//2 + e, n//2 + e)).resize((1000, 1000), Image.LANCZOS)


def main():
    if len(sys.argv) > 1:
        cut(sys.argv[1]).save(WATCH, optimize=True)
    back = Image.open(ROOT/"theme/wallpapers/Magi/contents/images_dark/3840x2160.jpg").convert("RGB")
    h = back.width*H//W
    back = back.crop((0, (back.height - h)//2, back.width, (back.height - h)//2 + h)).resize((W*K, H*K), Image.LANCZOS)
    # Darker under the text.
    veil = Image.linear_gradient("L").rotate(-90).resize((W*K, H*K)).point(lambda v: int(190*max(0, min(1, (v/255 - 0.35)/0.50))))
    back = Image.composite(Image.new("RGB", back.size, (13, 8, 32)), back, veil)

    side = 500*K
    x, y = 716*K, (H*K - side)//2
    watch = Image.open(WATCH).convert("RGBA").resize((side, side), Image.LANCZOS)
    # The light comes from the upper left, as on the watch: a wide shadow and a short one.
    for dx, dy, blur, strength in ((26, 34, 30, 0.55), (8, 10, 8, 0.55)):
        s = Image.new("L", back.size)
        s.paste(watch.getchannel("A"), (x + dx*K, y + dy*K))
        s = s.filter(ImageFilter.GaussianBlur(blur*K)).point(lambda v, k=strength: int(v*k))
        back = Image.composite(Image.new("RGB", back.size, (4, 2, 14)), back, s)
    back.paste(watch, (x, y), watch)

    d = ImageDraw.Draw(back)
    d.text((92*K, 296*K), "Magi", font=font("Bold", 124), fill="#f1ecff", anchor="ls")
    d.text((98*K, 356*K), "A complete theme for KDE Plasma 6", font=font("Medium", 28), fill="#e2d9fb", anchor="ls")
    for i, line in enumerate(("Plasma style · global themes · icons · sounds", "control center · weather · clock · glass")):
        d.text((98*K, (408 + 30*i)*K), line, font=font("Regular", 20), fill="#b5a8dc", anchor="ls")
    d.text((98*K, 548*K), "github.com/swag-cl/magi", font=font("Medium", 18), fill="#9688c4", anchor="ls")
    back.resize((W, H), Image.LANCZOS).save(ROOT/"screenshots/social-preview.png", optimize=True)


main()
