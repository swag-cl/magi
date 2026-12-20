#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later
"""Generate the system tray battery icons of the Magi icon theme.

Monochrome, with a stroke that matches Kora and no badges drawn on top.
Run it after generate-system-icons.py, which clears the status directory.
"""
import argparse
from pathlib import Path

parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
parser.add_argument("--output", type=Path, default=Path.home() / ".local/share/icons",
                    help="directory that holds the Magi icon theme (default: %(default)s)")
I = parser.parse_args().output.absolute() / "Magi/status"
CSS = '<defs><style id="current-color-scheme" type="text/css">.ColorScheme-Text{color:#dfdfdf;}.ColorScheme-NegativeText{color:#f44336;}</style></defs>'
def svg(level, charging, z):
    c = "ColorScheme-NegativeText" if level <= 20 and not charging else "ColorScheme-Text"
    x = 1 if charging else 3          # While charging the bolt replaces the terminal, so nothing overlaps.
    w = 10 * level / 100
    o = [f'<path d="M{x+2.5} 6h9a2.5 2.5 0 0 1 2.5 2.5v5a2.5 2.5 0 0 1-2.5 2.5h-9a2.5 2.5 0 0 1-2.5-2.5v-5a2.5 2.5 0 0 1 2.5-2.5zm0 1a1.5 1.5 0 0 0-1.5 1.5v5a1.5 1.5 0 0 0 1.5 1.5h9a1.5 1.5 0 0 0 1.5-1.5v-5a1.5 1.5 0 0 0-1.5-1.5z" fill="currentColor" class="ColorScheme-Text"/>']
    if w: o.append(f'<rect x="{x+2}" y="8" width="{max(w,2):.2f}" height="6" rx=".8" fill="currentColor" class="{c}"/>')
    if charging: o.append('<path d="M19.2 5.5 16 11.6h2.2l-.7 4.9 3.5-6.3h-2.3z" fill="currentColor" class="ColorScheme-Text"/>')
    else: o.append('<path d="M18 9h.5a1 1 0 0 1 1 1v2a1 1 0 0 1-1 1H18z" fill="currentColor" class="ColorScheme-Text"/>')
    vb = {16: "1 2 20 18", 22: "0 0 22 22", 24: "-1 -1 24 24"}[z]
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{z}" height="{z}" viewBox="{vb}">{CSS}{"".join(o)}</svg>'
n = 0
for z in (16, 22, 24):
    d = I / str(z); d.mkdir(parents=True, exist_ok=True)
    for f in d.glob("battery-*"): f.unlink()
    for level in range(0, 101, 10):
        for charging in (False, True):
            for profile in ("", "-profile-balanced", "-profile-performance", "-profile-powersave"):
                for s in ("", "-symbolic"):
                    (d / f"battery-{level:03d}{'-charging' if charging else ''}{profile}{s}.svg").write_text(svg(level, charging, z)); n += 1
    for profile in ("balanced", "performance", "powersave"):
        for s in ("", "-symbolic"): (d / f"battery-profile-{profile}{s}.svg").write_text(svg(100, True, z))
print(n, "icons")
