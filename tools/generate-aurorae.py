#!/usr/bin/env python3
# SPDX-FileCopyrightText: Vince Liu <vinceliuice@hotmail.com>
# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-3.0-only
"""Generate decoration.svg for the Magi and MagiLight Aurorae window decorations.

The body has rounded corners, an almost invisible 1 px border and a properly blurred
shadow (Gaussian blur, weighted downwards) embedded as a PNG in every piece. It replaces
the decoration.svg inherited from Layan, whose border was 75 % black and whose pieces
were misaligned. The file is drawn from scratch, so the only output is
theme/aurorae/<Name>/decoration.svg in the repository.
"""
import base64
import io
import re
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter
OUTPUT_DIR = Path(__file__).resolve().parent.parent/'theme/aurorae'
R_TOP, R_BOT = 10, 8          # radii (bottom = BorderBottom)
PL, PT, PB = 76, 36, 94       # Padding from the rc file
C = 80                        # how much of the body each corner piece holds (>= blur reach)
L, T, B = PL + C, PT + C, PB + C
S = 4                         # supersampling for smooth edges

def shadow(ambient_alpha, contact_alpha):
    W, H = 2*PL + 300, PT + PB + 300
    def layer(dy, sigma, a, grow=0):
        m = Image.new('L', (W*S, H*S), 0); d = ImageDraw.Draw(m)
        d.rounded_rectangle([(PL-grow)*S, (PT+dy-grow)*S, (W-PL+grow)*S, (H-PB+dy+grow)*S], R_TOP*S, fill=int(255*a))
        m = m.resize((W, H), Image.LANCZOS)
        return m.filter(ImageFilter.GaussianBlur(sigma))
    amb = layer(18, 24, ambient_alpha)      # ambient shadow: wide and shifted down
    con = layer(1, 2.2, contact_alpha, 0)   # contact shadow: thin and close
    a = Image.eval(Image.merge('LA', (amb, amb)).split()[0], lambda v: v)
    total = Image.new('L', (W, H)); px = total.load(); pa, pc = amb.load(), con.load()
    for y in range(H):
        for x in range(W):
            va, vc = pa[x, y]/255, pc[x, y]/255
            px[x, y] = int(255*(1-(1-va)*(1-vc)))
    img = Image.new('RGBA', (W, H), (0, 0, 0, 0)); img.putalpha(total)
    return img, W, H

def png(im):
    b = io.BytesIO(); im.save(b, 'PNG', optimize=True)
    return 'data:image/png;base64,' + base64.b64encode(b.getvalue()).decode()

def theme(body, border, alphas):
    bc, bo = border
    out = []
    empty = lambda w, h: f'<rect width="{w}" height="{h}" fill="#000" fill-opacity="0"/>'
    def piece(i, x, y, w, h, im, body_svg):
        out.append(f'<g id="{i}" transform="translate({x} {y})">{empty(w, h)}'
                   f'<image width="{w}" height="{h}" preserveAspectRatio="none" href="{png(im)}"/>{body_svg}</g>')
    def cb(outer, inner): return f'<path d="{outer}" fill="{bc}" fill-opacity="{bo}"/><path d="{inner}" fill="{body}"/>'
    for n, (pre, k) in enumerate((('decoration', 1.0), ('decoration-inactive', .55))):
        im, W, H = shadow(alphas[0]*k, alphas[1]*k)
        ox = n*1000; r, q = R_TOP, R_BOT
        mx, my = W//2, H//2
        crops = {  # (x0, y0, w, h) in the shadow image
            'topleft': (0, 0, L, T), 'top': (mx, 0, 10, T), 'topright': (W-L, 0, L, T),
            'left': (0, my, L, 10), 'center': (mx, my, 10, 10), 'right': (W-L, my, L, 10),
            'bottomleft': (0, H-B, L, B), 'bottom': (mx, H-B, 10, B), 'bottomright': (W-L, H-B, L, B)}
        # The body starts at PL/PT, where KWin places the client. The thin line sits 1 px outside
        # it, so it looks the same right next to the content.
        bodies = {
            'topleft': cb(f'M{PL-1} {T}V{PT+r}A{r+1} {r+1} 0 0 1 {PL+r} {PT-1}H{L}V{T}Z', f'M{PL} {T}V{PT+r}A{r} {r} 0 0 1 {PL+r} {PT}H{L}V{T}Z'),
            'top': cb(f'M0 {PT-1}H10V{T}H0Z', f'M0 {PT}H10V{T}H0Z'),
            'topright': cb(f'M0 {T}V{PT-1}H{C-r}A{r+1} {r+1} 0 0 1 {C+1} {PT+r}V{T}Z', f'M0 {T}V{PT}H{C-r}A{r} {r} 0 0 1 {C} {PT+r}V{T}Z'),
            'left': cb(f'M{PL-1} 0H{L}V10H{PL-1}Z', f'M{PL} 0H{L}V10H{PL}Z'),
            'center': f'<rect width="10" height="10" fill="{body}"/>',
            'right': cb(f'M0 0H{C+1}V10H0Z', f'M0 0H{C}V10H0Z'),
            'bottomleft': cb(f'M{PL-1} 0V{C-q}A{q+1} {q+1} 0 0 0 {PL+q} {C+1}H{L}V0Z', f'M{PL} 0V{C-q}A{q} {q} 0 0 0 {PL+q} {C}H{L}V0Z'),
            'bottom': cb(f'M0 0H10V{C+1}H0Z', f'M0 0H10V{C}H0Z'),
            'bottomright': cb(f'M0 0V{C+1}H{C-q}A{q+1} {q+1} 0 0 0 {C+1} {C-q}V0Z', f'M0 0V{C}H{C-q}A{q} {q} 0 0 0 {C} {C-q}V0Z')}
        pos = {'topleft': (0, 0), 'top': (200, 0), 'topright': (300, 0), 'left': (0, 400), 'center': (200, 400), 'right': (300, 400),
               'bottomleft': (0, 500), 'bottom': (200, 500), 'bottomright': (300, 500)}
        for k2, (x0, y0, w, h) in crops.items():
            piece(f'{pre}-{k2}', ox + pos[k2][0], pos[k2][1], w, h, im.crop((x0, y0, x0+w, y0+h)), bodies[k2])
            if n == 0:   # Mask: the body shape without shadow; Aurorae v2 uses it for clipping and for the shadow.
                shape = re.sub(r'fill="[^"]*"( fill-opacity="[^"]*")?', 'fill="#000"', bodies[k2].split('/>')[0] + '/>')
                out.append(f'<g id="mask-{k2}" transform="translate({1700 + pos[k2][0] // 2} {pos[k2][1]})">{empty(w, h)}{shape}</g>')
    h = lambda i, w, hh, x: out.append(f'<rect id="{i}" x="{x}" y="660" width="{w}" height="{hh}" fill="#f0f" fill-opacity="0"/>')
    h('shadow-hint-left-margin', PL, 4, 0); h('shadow-hint-right-margin', PL, 4, 100)
    h('shadow-hint-top-margin', 4, PT, 200); h('shadow-hint-bottom-margin', 4, PB, 220)
    # Aurorae v2 computes borders as (hint - shadow-hint): 0 on the sides, a 32 px title bar on top,
    # and 8 px at the bottom for the rounded corners.
    h('hint-left-margin', PL, 4, 300); h('hint-right-margin', PL, 4, 500)
    h('hint-top-margin', 4, PT + 32, 700); h('hint-bottom-margin', 4, PB + 8, 720)
    return f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="2400" height="900" viewBox="0 0 2400 900">{"".join(out)}</svg>'.replace(' href=', ' xlink:href=')

THEMES = {'Magi': ('#363636', ('#ffffff', .10), (.50, .30)),
          'MagiLight': ('#f2f2f4', ('#000000', .12), (.24, .16))}
for name, args in THEMES.items():
    d = OUTPUT_DIR/name/'decoration.svg'
    d.parent.mkdir(parents=True, exist_ok=True)
    d.write_text(theme(*args))
    print('Generated decoration', name, d.stat().st_size // 1024, 'KiB')
