#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later
"""Generate the MagiLight icon theme for light backgrounds.

Kora's monochrome icons ship with a fixed light grey, so they are copied here in a dark
tone; everything else is linked or inherited. Run it after generate-system-icons.py.
"""
import argparse
import os
import re
import shutil
from pathlib import Path

parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
parser.add_argument('--output', type=Path, default=Path.home()/'.local/share/icons',
                    help='directory that holds the Magi icon theme and receives MagiLight (default: %(default)s)')
I = parser.parse_args().output.absolute()
KORA_CANDIDATES = (Path.home()/'.local/share/icons/kora', Path('/usr/share/icons/kora'))
K = next((p for p in KORA_CANDIDATES if p.is_dir()), None)
if K is None: raise SystemExit('Kora icon theme not found in: ' + ', '.join(map(str, KORA_CANDIDATES)))
M, C = I/'Magi', I/'MagiLight'
DARK = '#3a3a42'
LIGHT_GREYS = re.compile(r'#(?:dfdfdf|dedede|e0e0e0|eaeaea|f2f2f2|d3dae3|dcdcdc|fcfcfc|eff0f1|e6e6ea)\b', re.I)
shutil.rmtree(C, ignore_errors=True); C.mkdir()
n = 0
def copy_monochrome(base, sub):
    global n
    for d, _, fs in os.walk(base/sub):
        for f in fs:
            p = Path(d)/f
            if p.suffix != '.svg': continue
            try: s = p.read_text()
            except Exception: continue
            # Monochrome means every visible color is a light grey or comes from the color scheme.
            body = re.sub(r'<style.*?</style>', '', s, flags=re.S)
            cols = set(x.lower() for x in re.findall(r'#[0-9a-fA-F]{6}\b|#[0-9a-fA-F]{3}\b', re.sub(r'(?:xlink:)?href="#[^"]*"|url\(#[^)]*\)', '', body)))
            scheme = 'ColorScheme-Text' in s
            if not (scheme or (cols and all(LIGHT_GREYS.fullmatch(c) for c in cols))): continue
            o = C/p.relative_to(base); o.parent.mkdir(parents=True, exist_ok=True)
            o.write_text(LIGHT_GREYS.sub(DARK, s)); n += 1
for d in sorted(os.listdir(K)):
    if (K/d).is_dir() and d not in ('mimetypes', 'places', 'apps'): copy_monochrome(K, d)
for d in ('places', 'apps'): copy_monochrome(K, d)
copy_monochrome(M, 'system')
for f in (M/'system/scalable').glob('*.svg'):   # Drawn colored icons are used as they are.
    o = C/'system/scalable'/f.name
    if not o.exists(): o.parent.mkdir(parents=True, exist_ok=True); t = f.read_text(); o.write_text(t.replace('#e6e6ea', DARK)) if '#e6e6ea' in t else o.symlink_to(f)
# The rest of Kora is linked so that icon lookup picks the same files as in the dark theme.
for d, _, fs in os.walk(K):
    for f in fs:
        o = C/Path(d).relative_to(K)/f
        if f.endswith(".svg") and not o.exists():
            o.parent.mkdir(parents=True, exist_ok=True); o.symlink_to(Path(d)/f)
def sections(p):
    t = p.read_text(); return re.findall(r'(?ms)^\[([^\]]+)\]\n(.*?)(?=^\[|\Z)', t)
sec = {}
for p in (M/'index.theme', K/'index.theme'):
    for k, v in sections(p):
        if k == 'Icon Theme' or not (C/k).is_dir(): continue
        # Kora repeats some sections; like KConfig, the last value of each key wins.
        keys = dict(l.split('=', 1) for l in v.splitlines() if '=' in l)
        sec.setdefault(k, {}).update(keys)
(C/'index.theme').write_text('[Icon Theme]\nName=MagiLight\nComment=Magi for light backgrounds\nComment[es]=Magi para fondos claros\nInherits=kora,breeze,hicolor\nFollowsColorScheme=true\nDirectories=' + ','.join(sec) + '\n\n' + '\n\n'.join(f'[{k}]\n' + '\n'.join(f'{a}={b}' for a, b in v.items()) for k, v in sec.items()) + '\n')
print(n, 'icons in', len(sec), 'directories')
