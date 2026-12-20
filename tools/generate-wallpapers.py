#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later
"""Generate the Magi wallpaper package from the Blender scene in tools/wallpaper.

Renders the knot with Blender for every size and variant, lays it over a soft
backdrop with a glow, adds fine film grain and writes a Plasma wallpaper package
(light and dark images) to theme/wallpapers/Magi, or to --output.
"""

import argparse
import json
import shutil
import subprocess
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image

REPO = Path(__file__).resolve().parent.parent
SCENE = REPO / "tools/wallpaper/scene.py"
SIZES = [(3840, 2160), (2560, 1600), (1920, 1080)]

# Backdrop gradient (top, bottom), glow (color, center, strength) and grain.
BACKDROPS = {
    "light": {"top": (214, 206, 250), "bottom": (172, 152, 234),
              "glow": ((255, 240, 255), (0.35, 0.3), 0.5), "grain": 0.018},
    "dark": {"top": (42, 32, 124), "bottom": (8, 4, 20),
             "glow": ((140, 80, 230), (0.35, 0.3), 0.45), "grain": 0.025},
}


def turbulence(width, height, base_frequency=0.54, octaves=4, seed=7):
    """Fractal noise in the style of SVG feTurbulence (type="fractalNoise")."""
    rng = np.random.default_rng(seed)
    total = np.zeros((height, width), np.float32)
    amplitude, frequency = 1.0, base_frequency
    ys, xs = np.mgrid[0:height, 0:width].astype(np.float32)
    for _ in range(octaves):
        # Gradient noise on a lattice, as in Perlin's reference implementation.
        cells_x = int(width * frequency) + 2
        cells_y = int(height * frequency) + 2
        angles = rng.uniform(0, 2 * np.pi, (cells_y + 1, cells_x + 1)).astype(np.float32)
        gx, gy = np.cos(angles), np.sin(angles)
        fx, fy = xs * frequency, ys * frequency
        x0, y0 = np.floor(fx).astype(int), np.floor(fy).astype(int)
        tx, ty = fx - x0, fy - y0

        def dot(ix, iy, dx, dy):
            return gx[iy, ix] * dx + gy[iy, ix] * dy

        n00 = dot(x0, y0, tx, ty)
        n10 = dot(x0 + 1, y0, tx - 1, ty)
        n01 = dot(x0, y0 + 1, tx, ty - 1)
        n11 = dot(x0 + 1, y0 + 1, tx - 1, ty - 1)
        sx = tx * tx * (3 - 2 * tx)
        sy = ty * ty * (3 - 2 * ty)
        total += amplitude * ((n00 * (1 - sx) + n10 * sx) * (1 - sy) + (n01 * (1 - sx) + n11 * sx) * sy)
        amplitude *= 0.5
        frequency *= 2
    return total / 1.875  # roughly -0.5…0.5
    return total / 1.875  # roughly -0.5…0.5


def backdrop(width, height, spec):
    v = np.linspace(0, 1, height, dtype=np.float32)[:, None, None]
    top, bottom = (np.array(spec[k], np.float32) for k in ("top", "bottom"))
    image = np.broadcast_to(top + (bottom - top) * v, (height, width, 3)).copy()
    color, (gx, gy), strength = spec["glow"]
    ys, xs = np.mgrid[0:height, 0:width].astype(np.float32)
    distance = np.hypot((xs / width - gx) * width / height, ys / height - gy)
    glow = np.exp(-(distance / 0.45) ** 2)[..., None] * strength
    # Screen blend, so the glow lightens without washing out the color.
    return 255 - (255 - image) * (255 - np.array(color, np.float32) * glow) / 255


def render(variant, width, height, workdir, blender, samples):
    knot = workdir / f"knot-{variant}-{width}x{height}.png"
    subprocess.run([blender, "-b", "-P", str(SCENE), "--", "--variant", variant,
                    "--size", f"{width}x{height}", "--samples", str(samples), "--output", str(knot)],
                   check=True, stdout=subprocess.DEVNULL)
    spec = BACKDROPS[variant]
    base = Image.fromarray(np.clip(backdrop(width, height, spec), 0, 255).astype(np.uint8)).convert("RGBA")
    image = np.asarray(Image.alpha_composite(base, Image.open(knot).convert("RGBA")).convert("RGB"), np.float32)
    image += (turbulence(width, height) * 255 * spec["grain"] * 2)[..., None]
    return Image.fromarray(np.clip(image, 0, 255).astype(np.uint8))


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--output", type=Path, default=REPO / "theme/wallpapers/Magi",
                        help="wallpaper package directory to write")
    parser.add_argument("--blender", default=shutil.which("blender") or "blender")
    parser.add_argument("--samples", type=int, default=128)
    parser.add_argument("--preview", type=int, metavar="WIDTH",
                        help="only write preview-light.jpg and preview-dark.jpg at this width")
    args = parser.parse_args()

    with tempfile.TemporaryDirectory() as tmp:
        workdir = Path(tmp)
        if args.preview:
            args.output.mkdir(parents=True, exist_ok=True)
            for variant in BACKDROPS:
                render(variant, args.preview, args.preview * 9 // 16, workdir, args.blender, 32) \
                    .save(args.output / f"preview-{variant}.jpg", quality=92)
            return
        for variant, folder in (("light", "images"), ("dark", "images_dark")):
            out = args.output / "contents" / folder
            out.mkdir(parents=True, exist_ok=True)
            for width, height in SIZES:
                image = render(variant, width, height, workdir, args.blender, args.samples)
                image.save(out / f"{width}x{height}.jpg", quality=92, subsampling=0)
                print("written", out / f"{width}x{height}.jpg")
        Image.open(args.output / "contents/images/1920x1080.jpg").resize((640, 360), Image.LANCZOS) \
            .save(args.output / "contents/screenshot.jpg", quality=90)

    metadata = {
        "KPlugin": {
            "Authors": [{"Name": "Sofía Amaro"}],
            "Id": "Magi",
            "License": "CC-BY-SA-4.0",
            "Name": "Magi",
        }
    }
    (args.output / "metadata.json").write_text(json.dumps(metadata, indent=4, ensure_ascii=False) + "\n")


if __name__ == "__main__":
    main()
