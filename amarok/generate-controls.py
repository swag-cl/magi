#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later
"""Restyle Amarok's player controls for Magi.

Copies default-theme-clean.svg to ~/.local/share/amarok/images and replaces the play/pause
and volume buttons and the progress bar; Amarok loads the user's copy first. The colors
are fixed and work in both light and dark mode.
"""
import sys
from pathlib import Path
from lxml import etree
from PyQt6.QtGui import QGuiApplication
from PyQt6.QtSvg import QSvgRenderer
ORIG = '/usr/share/amarok/images/default-theme-clean.svg'
DEST = Path.home()/'.local/share/amarok/images/default-theme-clean.svg'
SVG = '{http://www.w3.org/2000/svg}'
app = QGuiApplication.instance() or QGuiApplication(sys.argv)
qr = QSvgRenderer(ORIG)
def element_box(i):
    r = qr.transformForElement(i).mapRect(qr.boundsOnElement(i)); return r.x(), r.y(), r.width(), r.height()

BLUE = ('#5aa6ff', '#2a78ec'); BLUE_ACTIVE = ('#78b8ff', '#3b8cff'); GREY = '#8a8a94'
def gradient(id_, c):
    return f'<linearGradient id="{id_}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{c[0]}"/><stop offset="1" stop-color="{c[1]}"/></linearGradient>'
PLAY = '<path d="M52 40 L92 64 L52 88 Z" fill="#ffffff" stroke="#ffffff" stroke-width="6" stroke-linejoin="round"/>'
PAUSE = '<rect x="46" y="40" width="12" height="48" rx="3" fill="#ffffff"/><rect x="70" y="40" width="12" height="48" rx="3" fill="#ffffff"/>'
def disc(grad, glyph):
    return (f'<circle cx="64" cy="66" r="56" fill="#000000" opacity="0.10"/>'
            f'<circle cx="64" cy="64" r="56" fill="url(#{grad})"/>'
            f'<circle cx="64" cy="64" r="55.25" fill="none" stroke="#ffffff" stroke-opacity="0.22" stroke-width="1.5"/>' + glyph)
SPEAKER = f'<path d="M34 54 h12 l16 -14 v48 l-16 -14 h-12 z" fill="{GREY}" stroke="{GREY}" stroke-width="4" stroke-linejoin="round"/>'
def waves(n): return ''.join(f'<path d="M{72+k*10} {64-10-k*8} a{12+k*9} {12+k*9} 0 0 1 0 {20+k*16}" fill="none" stroke="{GREY}" stroke-width="5.5" stroke-linecap="round"/>' for k in range(n))
def volume(glyph): return f'<circle cx="64" cy="64" r="56" fill="{GREY}" fill-opacity="0.14"/>' + glyph
MUTED = f'<path d="M76 54 l20 20 M96 54 l-20 20" stroke="{GREY}" stroke-width="5.5" stroke-linecap="round"/>'

def button(content): return lambda w, h: f'<g transform="scale({w/128} {h/128})">{content}</g>'
def track(color, op, side, height):     # progress bar segment: a centered 4 px band with rounded ends
    def f(w, h):
        bh = 4*h/height; y = (h - bh)/2
        if side == 'mid': return f'<rect x="0" y="{y}" width="{w}" height="{bh}" fill="{color}" fill-opacity="{op}"/>'
        r = bh/2; x0 = w*0.45
        d = (f'M{w} {y} H{x0+r} A{r} {r} 0 0 0 {x0+r} {y+bh} H{w} Z' if side == 'left' else f'M0 {y} H{w-x0-r} A{r} {r} 0 0 1 {w-x0-r} {y+bh} H0 Z')
        return f'<path d="{d}" fill="{color}" fill-opacity="{op}"/>'
    return f
def knob(ring):
    return lambda w, h: (f'<g transform="scale({w/16} {h/16})"><circle cx="8" cy="8.6" r="6.4" fill="#000000" opacity="0.14"/>'
                         f'<circle cx="8" cy="8" r="6.2" fill="#ffffff" stroke="{ring}" stroke-width="0.8"/></g>')
REPLACEMENTS = {
    'PLAYpause': button(disc('mgBlue', PLAY)), 'playPAUSE': button(disc('mgBlue', PAUSE)),
    'PLAYpause_active': button(disc('mgBlueActive', PLAY)), 'playPAUSE_active': button(disc('mgBlueActive', PAUSE)),
    'Volume': button(volume(SPEAKER + waves(3))), 'Volume_mid': button(volume(SPEAKER + waves(2))),
    'Volume_low': button(volume(SPEAKER + waves(1))), 'Muted': button(volume(SPEAKER + MUTED)),
    'progress_slider_left': track(GREY, 0.35, 'left', 15), 'progress_slider_mid': track(GREY, 0.35, 'mid', 15),
    'progress_slider_right': track(GREY, 0.35, 'right', 15),
    'progress_slider_played_left': track('#3b8cff', 1, 'left', 10), 'progress_slider_played_mid': track('#3b8cff', 1, 'mid', 10),
    'progress_slider_played_right': track('#3b8cff', 1, 'right', 10),
    'slider_knob_200911': knob('#00000030'), 'slider_knob_200911_active': knob('#3b8cff'),
}
tree = etree.parse(ORIG); root = tree.getroot()
defs = etree.fromstring(f'<defs xmlns="http://www.w3.org/2000/svg">{gradient("mgBlue", BLUE)}{gradient("mgBlueActive", BLUE_ACTIVE)}</defs>')
root.append(defs)
for i, f in REPLACEMENTS.items():
    x, y, w, h = element_box(i)
    for e in root.iter():
        if e.get('id') == i: e.getparent().remove(e); break
    g = etree.fromstring(f'<g xmlns="http://www.w3.org/2000/svg" id="{i}" transform="translate({x} {y})">{f(w, h)}<rect width="{w}" height="{h}" fill="none"/></g>')
    root.append(g)
DEST.parent.mkdir(parents=True, exist_ok=True); tree.write(str(DEST), xml_declaration=True, encoding='utf-8')
print('Written:', DEST)
