#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later
"""Write the Magi Bauhaus wallpaper as SVG, for rendering at any size.

Usage:
  bauhaus.py light|dark X WIDTH PIXEL_WIDTH PIXEL_HEIGHT OUT.svg

The drawing is 1920 x 1080 units. X and WIDTH pick the part shown, so other
aspect ratios crop from the left: 16:9 is "0 1920", 16:10 is "192 1728".
Render the SVG with Inkscape: inkscape OUT.svg -o OUT.png
"""

import sys

VARIANTS = {
    "light": dict(bg="#F1E9E4", line="#10344A", sun="#EF8E3E", disc="#58819C", stroke=8),
    "dark": dict(bg="#0A2A3C", line="#6EA4C5", sun="#F18530", disc="#1E526C", stroke=8.5),
}
GRAIN = 0.09    # opacity of the paper grain


def svg(variant, x, width, pixel_width, pixel_height):
    c = VARIANTS[variant]
    cx, cy = 1332.25, 793.0     # centre of the arches
    arches = "".join(
        f'<path d="M{cx - r:.2f},1120 L{cx - r:.2f},{cy} A{r:.2f},{r:.2f} 0 0 1 {cx + r:.2f},{cy} L{cx + r:.2f},1120"/>'
        for r in [168.75 + 24 * i for i in range(9)])
    frequency = 0.45 * pixel_width / width
    return f'''<svg xmlns="http://www.w3.org/2000/svg" width="{pixel_width}" height="{pixel_height}" viewBox="{x} 0 {width} 1080">
<defs><filter id="grain" x="{x}" y="0" width="{width}" height="1080" filterUnits="userSpaceOnUse">
<feTurbulence type="fractalNoise" baseFrequency="{frequency:.3f}" numOctaves="2" seed="7"/>
<feColorMatrix values="0 0 0 0 1  0 0 0 0 1  0 0 0 0 1  0 0 0 {GRAIN} 0"/></filter></defs>
<rect x="-10" y="-10" width="1960" height="1100" fill="{c['bg']}"/>
<circle cx="1340.25" cy="276.5" r="125" fill="{c['sun']}"/>
<g fill="none" stroke="{c['line']}" stroke-width="{c['stroke']}">{arches}</g>
<circle cx="1956.5" cy="1297" r="494" fill="{c['disc']}"/>
<rect x="{x}" y="0" width="{width}" height="1080" filter="url(#grain)" style="mix-blend-mode:overlay"/>
</svg>
'''


if __name__ == "__main__":
    if len(sys.argv) != 7 or sys.argv[1] not in VARIANTS:
        sys.exit(__doc__)
    variant, x, width, pw, ph, out = sys.argv[1:]
    with open(out, "w") as f:
        f.write(svg(variant, float(x), float(width), int(pw), int(ph)))
