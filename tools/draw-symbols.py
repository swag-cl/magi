#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later
"""Draw the Magi symbols: solid single-colour glyphs on a 22 px grid.

Every glyph shares one stroke width, one gap and one corner style, and takes its colour
from the active colour scheme. The result is kept in tools/symbols, so PySide6 is only
needed to redraw them; generate-system-icons.py gives each one its icon names.
"""
import argparse
import math
import re
import shutil
from pathlib import Path

from PySide6.QtCore import QPointF, QRectF, Qt
from PySide6.QtGui import QPainterPath, QPainterPathStroker, QTransform

parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
parser.add_argument('--output', type=Path, default=Path(__file__).resolve().parent/'symbols',
                    help='directory that receives the SVG files (default: %(default)s)')
P = QPainterPath
S = 200   # Drawn large, because path operations flatten small curves.
W = 1.7   # stroke width
GAP = 1.3   # space between pieces

def rect(x, y, w, h, r): p = P(); p.addRoundedRect(QRectF(x*S, y*S, w*S, h*S), r*S, r*S); return p
def disc(x, y, r): p = P(); p.addEllipse(QPointF(x*S, y*S), r*S, r*S); return p
def path(d):
    p = P(); t = re.findall(r'[MLCQZ]|-?[\d.]+', d); i = 0; c = ''
    while i < len(t):
        if t[i].isalpha(): c = t[i]; i += 1
        if c == 'Z': p.closeSubpath(); continue
        n = dict(M=1, L=1, Q=2, C=3)[c]; v = [QPointF(S*float(t[i+2*k]), S*float(t[i+2*k+1])) for k in range(n)]; i += 2*n
        {'M': p.moveTo, 'L': p.lineTo, 'Q': p.quadTo, 'C': p.cubicTo}[c](*v)
        if c == 'M': c = 'L'
    return p
def stroke(p, w=W, cap=Qt.RoundCap):
    s = QPainterPathStroker(); s.setWidth(w*S); s.setCurveThreshold(1); s.setCapStyle(cap); s.setJoinStyle(Qt.RoundJoin); return s.createStroke(p).simplified()
def line(d, w=W): return stroke(path(d), w)
def arc(x, y, r, a, b, w=W, cap=Qt.RoundCap):
    p = P(); q = QRectF((x-r)*S, (y-r)*S, 2*r*S, 2*r*S); p.arcMoveTo(q, a); p.arcTo(q, a, b-a); return stroke(p, w, cap)
def join(*l):
    r = P()
    for x in l: r = r.united(x)
    return r
def grow(p, a=GAP): return join(p, stroke(p, 2*a))
def turn(p, a, x=11, y=11): t = QTransform(); t.translate(x*S, y*S); t.rotate(a); t.translate(-x*S, -y*S); return t.map(p)
def move(p, x, y): return QTransform.fromTranslate(x*S, y*S).map(p)
def poly(d, r=1.2): p = path(d); return join(p, stroke(p, r))   # polygon with rounded corners
def clean(p, area):   # drops the slivers a cut leaves behind
    r = P(); i, n = 0, p.elementCount()
    while i < n:
        q = P(); e = p.elementAt(i); q.moveTo(e.x, e.y); i += 1
        while i < n and p.elementAt(i).type != P.MoveToElement:
            e = p.elementAt(i)
            if e.type == P.LineToElement: q.lineTo(e.x, e.y); i += 1
            else: a, b = p.elementAt(i+1), p.elementAt(i+2); q.cubicTo(e.x, e.y, a.x, a.y, b.x, b.y); i += 3
        b = q.boundingRect()
        if b.width()*b.height() >= area*S*S: r.addPath(q)
    r.setFillRule(p.fillRule()); return r
def off(p):   # the same diagonal bar for everything that is off
    b = path('M3.6 3.6 L18.4 18.4'); return join(p.subtracted(stroke(b, W + 2*GAP)), stroke(b))
def badge(p, x, y, r): return p.subtracted(disc(x, y, r + GAP))

G = {}
# Notifications and updates
BELL = join(path('M11 3 C7.6 3 5.6 5.5 5.6 8.6 L5.6 11.4 C5.6 12.6 5 13.3 4.2 14.1 C3.2 15.1 3.7 16 4.9 16 L17.1 16 C18.3 16 18.8 15.1 17.8 14.1 C17 13.3 16.4 12.6 16.4 11.4 L16.4 8.6 C16.4 5.5 14.4 3 11 3 Z'),
            path('M8.7 17.4 L13.3 17.4 C13.3 18.8 12.3 19.8 11 19.8 C9.7 19.8 8.7 18.8 8.7 17.4 Z'))
G['bell'] = BELL
G['bell-new'] = join(badge(BELL, 16.6, 5.4, 3.2), disc(16.6, 5.4, 3.2))
G['bell-off'] = off(BELL)
G['restart'] = join(arc(11, 11.3, 7, 75, 372, 2), poly('M12.3 1.7 L16.5 4.7 L12.3 7.7 Z', 1.1))
G['update'] = disc(11, 11, 8.6).subtracted(join(line('M11 6.6 L11 14.6', 1.9), line('M7.7 11.6 L11 14.9 L14.3 11.6', 1.9)))
G['clipboard'] = join(rect(4.2, 3.6, 13.6, 16, 2.8).subtracted(join(grow(rect(7.4, 2, 7.2, 3.8, 1.4), 1.1), line('M7.8 10.3 L14.2 10.3', 1.5), line('M7.8 14 L12 14', 1.5))), rect(7.4, 2, 7.2, 3.8, 1.4))
G['search'] = join(arc(9.4, 9.4, 6, 0, 360, 2.1), line('M14.2 14.2 L18.7 18.7', 2.6))
# Bluetooth and network
RUNE = line('M6.4 6.9 L15.4 14.9 L11 18.9 L11 3.1 L15.4 7.1 L6.4 15.1', 2)
G['bluetooth'] = RUNE
G['bluetooth-connected'] = join(RUNE, disc(3.3, 11, 1.3), disc(18.7, 11, 1.3))
G['bluetooth-off'] = off(RUNE)
def wifi(n):   # a wedge and two arcs, thick and well apart; the missing ones stay faint
    parts = [poly('M11 17.6 L7.75 14.35 Q11 11.7 14.25 14.35 Z', .6), arc(11, 17.6, 7.5, 45, 135, 2.5, Qt.FlatCap), arc(11, 17.6, 12, 45, 135, 2.5, Qt.FlatCap)]
    return join(*parts[:n]), join(*parts[n:])
for i in range(4): G[f'wifi-{i}'] = wifi(i)
G['wifi-off'] = off(wifi(3)[0])
def with_badge(pair, piece, hole): return tuple(p.subtracted(hole) for p in pair)[0].united(piece), pair[1].subtracted(hole)
WARN = join(rect(17, 11.6, 2.1, 5, 1), disc(18.05, 19, 1.2)); LOCK = join(rect(14.2, 14.6, 6.4, 5.2, 1.3), arc(17.4, 14.6, 1.7, 0, 180, 1.2))
for i in range(4):
    G[f'wifi-{i}-limited'] = with_badge(wifi(i), WARN, rect(15.7, 10.3, 4.7, 11, 1.5))
    G[f'wifi-{i}-locked'] = with_badge(wifi(i), LOCK, rect(12.9, 11, 9, 11, 1.8))
JACK = join(rect(3.4, 3.4, 15.2, 15.2, 3).subtracted(path('M6.4 15.6 L6.4 9.6 L8.4 9.6 L8.4 7.6 L13.6 7.6 L13.6 9.6 L15.6 9.6 L15.6 15.6 Z')), *[rect(7.6 + 2.45*k, 12.2, 1.1, 3.4, .3) for k in range(3)])
G['wired'] = JACK; G['wired-off'] = off(JACK)
SHIELD = path('M11 2.2 C13.2 3.8 15.6 4.5 18.2 4.6 L18.2 10.4 C18.2 15 15.4 18.3 11 20 C6.6 18.3 3.8 15 3.8 10.4 L3.8 4.6 C6.4 4.5 8.8 3.8 11 2.2 Z')
G['vpn'] = SHIELD.subtracted(join(disc(11, 9.4, 1.9), poly('M10.6 10.6 L11.4 10.6 L11.9 14 L10.1 14 Z', .7))); G['vpn-off'] = off(SHIELD)
PLANE = turn(poly('M10.1 3.6 C10.1 1.6 11.9 1.6 11.9 3.6 L11.9 8.2 L19 12.6 L19 14.2 L11.9 12 L11.9 16.4 L13.9 18 L13.9 19.2 L11 18.4 L8.1 19.2 L8.1 18 L10.1 16.4 L10.1 12 L3 14.2 L3 12.6 L10.1 8.2 Z', .7), 45)
G['flight'] = PLANE; G['flight-off'] = off(PLANE)
G['hotspot'] = join(disc(11, 11, 2.2), *[arc(11, 11, r, a, b) for r in (5, 8.4) for a, b in ((-48, 48), (132, 228))])
# Sound
CONE = path('M2.5 8.6 Q2.5 8 3.1 8 L5.8 8 L9.6 4.6 Q11 3.5 11 5.2 L11 16.8 Q11 18.5 9.6 17.4 L5.8 14 L3.1 14 Q2.5 14 2.5 13.4 Z')
WAVES = arc(10.2, 11, 4.6, -42, 42, 2), arc(10.2, 11, 8.3, -46, 46, 2)
G['volume-high'] = join(CONE, *WAVES); G['volume-medium'] = join(CONE, WAVES[0]), WAVES[1]; G['volume-low'] = CONE, join(*WAVES)
G['volume-muted'] = join(CONE, line('M14.4 8.6 L19.2 13.4', 1.9), line('M19.2 8.6 L14.4 13.4', 1.9))
MIC = join(rect(7.8, 1.9, 6.4, 11, 3.2), arc(11, 10, 6.1, 180, 360), line('M11 16.5 L11 19.4'), line('M8 19.5 L14 19.5'))
G['microphone'] = MIC; G['microphone-off'] = off(MIC)
CANS = join(arc(11, 11.4, 7.6, 0, 180, 1.9), rect(2.4, 11.4, 4.6, 7.4, 1.9), rect(15, 11.4, 4.6, 7.4, 1.9))
G['headphones'] = CANS; G['headset'] = join(CANS, arc(13.2, 15.6, 5.4, 270, 330, 1.5), disc(12.4, 20.3, 1.3))
G['play'] = poly('M6 4.4 L17 11 L6 17.6 Z', 1.8); G['pause'] = join(rect(5.4, 4, 4, 14, 1.4), rect(12.6, 4, 4, 14, 1.4)); G['stop'] = rect(4.6, 4.6, 12.8, 12.8, 2.6)
NEXT = join(poly('M3.4 5.8 L12.2 11 L3.4 16.2 Z', 1.6), rect(15.6, 4.9, 2.6, 12.2, 1.2)); G['next'] = NEXT; G['previous'] = turn(NEXT, 180)
# Screen, power and light
SCREEN = rect(2.2, 3.6, 17.6, 12, 2.6); FOOT = rect(6.6, 17.2, 8.8, 1.8, .9)
G['display'] = join(SCREEN.subtracted(rect(4.2, 5.6, 13.6, 8, .9)), FOOT, rect(10.15, 15, 1.7, 3, .3))
G['screen-share'] = join(SCREEN.subtracted(poly('M9.3 6.9 L13.7 9.6 L9.3 12.3 Z', 1.1)), FOOT)
def sun(x, y, r, l, w=W, gap=1.9, ks=range(8)): return join(disc(x, y, r), *[turn(line(f'M{x} {y-r-gap} L{x} {y-r-gap-l}', w), k*45, x, y) for k in ks])
def moon(x, y, r): return disc(x, y, r).subtracted(disc(x + r*.55, y - r*.42, r*.86))
G['brightness'] = sun(11, 11, 3.9, 1.5); G['moon'] = moon(11, 11, 8)
HALF = disc(11, 14.2, 4.6).subtracted(rect(0, 14.2, 22, 8, 0))
SUNSET = join(HALF, line('M2.8 17.2 L19.2 17.2'), *[turn(line('M11 6.6 L11 4.8'), a, 11, 14.2) for a in (-78, -39, 0, 39, 78)])
G['night-light'] = SUNSET; G['night-light-off'] = off(SUNSET)
BOLT = poly('M9.7 7.2 L5.7 11.9 L8.9 11.9 L8.3 14.8 L12.3 10.1 L9.1 10.1 Z', .5)
def battery(level, charging=False):
    shell = join(rect(1.8, 6.3, 15.4, 9.4, 2.8).subtracted(rect(3.1, 7.6, 12.8, 6.8, 1.6)), rect(18.3, 9.2, 1.6, 3.6, .8))
    fill = rect(4, 8.5, max(11*level/100, 1.6), 5, .9) if level else P()
    if charging: hole = grow(BOLT, .9); return join(shell.subtracted(hole), fill.subtracted(hole), BOLT)
    return (shell, fill, 'NegativeText') if 0 < level <= 20 else join(shell, fill)
for v in range(0, 101, 10): G[f'battery-{v:03d}'] = battery(v); G[f'battery-{v:03d}-charging'] = battery(v, True)
G['performance'] = poly('M12.6 2.6 L5 12.2 L10.4 12.2 L9.4 19.4 L17 9.8 L11.6 9.8 Z', 1)
G['powersave'] = join(path('M18.6 3.4 C9 3 3.6 6.6 3.6 12.4 C3.6 14 4.1 15.3 4.8 16.3 C7 11.8 10 9.4 14 8.2 C10.4 10.4 7.4 13.4 5.7 18.1 L5.7 18.1 C13.6 19.6 19.6 15 18.6 3.4 Z'), line('M5.4 15.8 L4.3 19', 1.5))
G['balanced'] = join(arc(11, 13, 8, -20, 200, 2), line('M11 13 L14.6 8.6', 2), disc(11, 13, 2))
G['coffee'] = join(path('M3.8 8 L15.4 8 L15.4 13 C15.4 16 13.4 18 10.6 18 L8.6 18 C5.8 18 3.8 16 3.8 13 Z'), arc(15.4, 11.6, 2.7, -90, 90, 1.6), line('M7.4 3 L7.4 5.4', 1.6), line('M11.8 3 L11.8 5.4', 1.6))
# Devices
KEYS = rect(1.8, 5, 18.4, 12, 2.8).subtracted(join(*[rect(4.3 + 3*k, y, 1.6, 1.6, .5) for k in range(5) for y in (7.6, 10.4)], rect(6.8, 13.2, 8.4, 1.5, .7)))
G['keyboard'] = KEYS; G['keyboard-off'] = off(KEYS)
G['caps-lock'] = join(poly('M11 3 L18 10.4 L14.4 10.4 L14.4 14 L7.6 14 L7.6 10.4 L4 10.4 Z', 1.2), rect(7, 16.6, 8, 2.3, 1.1))
G['drive'] = join(rect(3, 11.6, 16, 7, 2.4).subtracted(join(disc(15.4, 15.1, 1.15), line('M6.2 15.1 L10.4 15.1', 1.4))), path('M6.4 3.6 L15.6 3.6 C16.5 3.6 17.1 4.1 17.4 4.9 L19 10.4 C18.4 10.2 17.5 10.2 16.6 10.2 L5.4 10.2 C4.5 10.2 3.6 10.2 3 10.4 L4.6 4.9 C4.9 4.1 5.5 3.6 6.4 3.6 Z'))
G['memory-card'] = poly('M8.8 3 L16.6 3 L16.6 19 L5.4 19 L5.4 6.6 Z', 2).subtracted(join(*[line(f'M{x} 5.6 L{x} 8.2', 1.4) for x in (9.6, 12.1, 14.6)]))
G['usb-stick'] = join(rect(5.8, 8.2, 10.4, 12, 2.6), rect(7.4, 1.8, 7.2, 5.1, 1).subtracted(join(rect(9, 3.5, 1.3, 1.6, .3), rect(11.7, 3.5, 1.3, 1.6, .3))))
G['disc'] = disc(11, 11, 8.8).subtracted(join(disc(11, 11, 2.5), arc(11, 11, 5.7, 25, 75, 1.4), arc(11, 11, 5.7, 205, 255, 1.4)))
G['photo-camera'] = join(rect(2, 5.8, 18, 12.4, 2.8), poly('M8.4 4 L13.6 4 L14.8 6.4 L7.2 6.4 Z', 1)).subtracted(disc(11, 12, 4.1)).united(disc(11, 12, 2.6))
G['phone'] = rect(5.6, 1.8, 10.8, 18.4, 2.8).subtracted(join(rect(7.2, 4.4, 7.6, 11.6, .8), line('M10 18.1 L12 18.1', 1.1)))
SHEET = rect(6, 12.4, 10, 7.2, 1.2)
G['printer'] = join(rect(6, 2.4, 10, 3.6, 1.1), rect(2.2, 7.2, 17.6, 8.6, 2.4).subtracted(join(grow(SHEET, 1.2), disc(16.7, 9.7, .95))), SHEET)
CAMERA = join(rect(1.8, 5.2, 12.6, 11.6, 3), poly('M16.2 9.7 L19.4 7.3 L19.4 14.7 L16.2 12.3 Z', 1.2)); G['camera'] = CAMERA; G['camera-off'] = off(CAMERA)
SAFE = join(rect(2.8, 3, 16.4, 14.6, 3).subtracted(disc(11, 10.3, 4.6)), disc(11, 10.3, 1.7), *[turn(line('M11 10.3 L11 7.2', 1.5), k*120, 11, 10.3) for k in range(3)], rect(4.8, 18.4, 3, 1.6, .8), rect(14.2, 18.4, 3, 1.6, .8))
G['safe'] = SAFE
G['location'] = path('M11 2 C7 2 4.2 4.9 4.2 8.6 C4.2 13 8 16.6 11 20.2 C14 16.6 17.8 13 17.8 8.6 C17.8 4.9 15 2 11 2 Z').subtracted(disc(11, 8.6, 2.6))
G['summit'] = poly('M8.6 5 L15.6 17.6 L1.8 17.6 Z', 1.6).subtracted(line('M12.9 8.4 L18.6 18.4', 0.1)).united(poly('M14.6 9.4 L19.8 17.6 L17.6 17.6 L13.4 10.4 Z', 1.4)).subtracted(poly('M8.6 8.3 L10.6 11.9 L9.3 11.2 L8.4 12.3 L7.5 11.3 L6.5 11.9 Z', .3))
G['warning'] = poly('M11 3.6 L19.6 18 L2.4 18 Z', 2.2).subtracted(join(line('M11 8.2 L11 12.6', 1.9), disc(11, 15.7, 1.15)))
# Content
G['trash'] = join(rect(3.4, 4.4, 15.2, 2.2, 1.1), rect(8, 2, 6, 3.4, 1.3).subtracted(rect(9.6, 3.6, 2.8, 2, .2)), poly('M5.6 8.6 L16.4 8.6 L15.5 19 L6.5 19 Z', 1.4).subtracted(join(line('M9.1 11 L9.4 16.6', 1.4), line('M12.9 11 L12.6 16.6', 1.4))))
STAR = path('M11 2.4 ' + ' '.join(f'L{11 + (8.8 if k % 2 == 0 else 4.2)*math.sin(k*math.pi/5):.2f} {11.4 - (8.8 if k % 2 == 0 else 4.2)*math.cos(k*math.pi/5):.2f}' for k in range(10)) + ' Z')
G['star'] = join(STAR, stroke(STAR, 1.4)); G['star-empty'] = G['star'].subtracted(STAR.subtracted(stroke(STAR, 1.6)))
G['link'] = turn(join(rect(1.6, 7.2, 10.4, 7.6, 3.8).subtracted(rect(3.5, 9.1, 6.6, 3.8, 1.9)).subtracted(rect(10.6, 6, 3, 10, 0)), rect(10, 7.2, 10.4, 7.6, 3.8).subtracted(rect(11.9, 9.1, 6.6, 3.8, 1.9)).subtracted(rect(8.4, 6, 3, 10, 0)), line('M7.8 11 L14.2 11', 1.9)), -45)
G['text'] = join(rect(3.4, 4, 15.2, 2.2, 1.1), rect(3.4, 9.9, 15.2, 2.2, 1.1), rect(3.4, 15.8, 9.4, 2.2, 1.1))
G['picture'] = rect(2.2, 3.6, 17.6, 14.8, 2.8).subtracted(join(disc(7.2, 8.2, 1.7), poly('M4.8 15.8 L8.6 11.8 L10.8 13.8 L14 9.8 L17.4 13.6 L17.4 15.8 Z', .8)))
G['code'] = join(line('M7 6 L2.6 11 L7 16', 2.1), line('M15 6 L19.4 11 L15 16', 2.1), line('M12.4 4.6 L9.6 17.4', 1.8))
G['key'] = turn(join(disc(6.6, 11, 4.9).subtracted(disc(5.6, 11, 1.6)), rect(10, 9.7, 10.4, 2.6, .9), rect(14.4, 11, 2.2, 4, .7), rect(18.2, 11, 2.2, 3.2, .7)), -45)
EYE = path('M1.6 11 C4 6.6 7.3 4.6 11 4.6 C14.7 4.6 18 6.6 20.4 11 C18 15.4 14.7 17.4 11 17.4 C7.3 17.4 4 15.4 1.6 11 Z').subtracted(disc(11, 11, 4.2)).united(disc(11, 11, 2.5))
G['eye'] = EYE; G['eye-off'] = off(EYE)
G['open'] = join(rect(3, 4, 15, 15, 3).subtracted(rect(5.1, 6.1, 10.8, 10.8, 1.2)).subtracted(rect(9.6, 2, 10, 10.6, 0)), line('M10.4 11.6 L17.4 4.6', 2.1), line('M12.6 3.9 L18.1 3.9 L18.1 9.4', 2.1))
G['file'] = join(poly('M5.4 3 L11.4 3 L11.4 8.6 L16.6 8.6 L16.6 19 L5.4 19 Z', 1.8), poly('M14 3.4 L16.9 6.3 L14 6.3 Z', .9))
G['at'] = join(arc(11, 11, 8, -50, 270, 1.9), arc(11, 11, 3.4, 0, 360, 1.9), path('M13.5 7.4 L15.3 7.4 L15.3 11.6 C15.3 13.4 17.2 13.4 17.3 11 L19 11 C19 16 13.5 16 13.5 11.6 Z'))
G['qr'] = join(*[rect(x, y, 7, 7, 1.4).subtracted(rect(x + 1.7, y + 1.7, 3.6, 3.6, .4)) for x, y in ((3, 3), (12, 3), (3, 12))], *[rect(x, y, 2.5, 2.5, .5) for x, y in ((12, 12), (16.5, 12), (14.250, 14.250), (12, 16.5), (16.5, 16.5))])
G['edit'] = turn(join(rect(9, 1.4, 4, 3, 1), rect(9, 5.4, 4, 10, .2), poly('M9.4 16.7 L12.6 16.7 L11 20 Z', .8)), 45)
G['history'] = join(arc(11.2, 11.2, 7.4, -188, 146, 2.1), poly('M3.2 3.6 L3.2 8.4 L8 8.4 Z', 1), line('M11 7.2 L11 11.4 L13.8 13', 2))
G['jingle'] = join(disc(11, 12.2, 7.3).subtracted(line('M7.7 12.7 L10 14.9 L14.4 10', 2)), arc(11, 4.4, 2.1, 0, 180, 1.9))
# Mail and organizer
def scaled(p, k, x, y): t = QTransform(); t.translate(x*S, y*S); t.scale(k, k); t.translate(-11*S, -11*S); return t.map(p)   # centred on x, y
def mirror(p): t = QTransform(); t.translate(22*S, 0); t.scale(-1, 1); return t.map(p)
MAIL = rect(2, 4, 18, 14, 3).subtracted(line('M3.4 7.2 L11 12.6 L18.6 7.2', 1.6)); G['mail'] = MAIL
G['mail-unread'] = join(badge(MAIL, 18, 5, 3), disc(18, 5, 3))
G['compose'] = join(rect(2.6, 4.2, 14.8, 14.8, 3.4).subtracted(grow(move(G['edit'], 2, -1.8), 1.3)), move(G['edit'], 2, -1.8))
TRAY = path('M2.8 12.6 L6.6 12.6 C7.4 12.6 7.7 13 8 13.8 C8.5 15 9.5 15.7 11 15.7 C12.5 15.7 13.5 15 14 13.8 C14.3 13 14.6 12.6 15.4 12.6 L19.2 12.6 L19.2 16 C19.2 18 18.2 19 16.2 19 L5.8 19 C3.8 19 2.8 18 2.8 16 Z')
ARROW = join(line('M11 3.4 L11 10.6', 2), line('M7.6 7.6 L11 11 L14.4 7.6', 2))
G['receive'] = join(TRAY, ARROW); G['outbox'] = join(TRAY, turn(move(ARROW, 0, 3.8), 180))
G['inbox'] = join(TRAY, path('M3.4 11.2 L5.6 5.2 C6 4 6.8 3.4 8 3.4 L14 3.4 C15.2 3.4 16 4 16.4 5.2 L18.6 11.2 L16.5 11.2 L14.5 5.8 C14.4 5.4 14.1 5.3 13.8 5.3 L8.2 5.3 C7.9 5.3 7.6 5.4 7.5 5.8 L5.5 11.2 Z'))
G['send'] = poly('M3 9.8 L19 3 L13.2 19 L10 12.4 Z', 1.6).subtracted(line('M9.6 12.6 L15 7.2', 1.4))
G['archive'] = join(rect(2, 3.4, 18, 4.8, 1.6), rect(3.4, 9.6, 15.2, 9.2, 2.4).subtracted(line('M9 12.6 L13 12.6', 1.7)))
G['junk'] = poly('M7.7 3 L14.3 3 L19 7.7 L19 14.3 L14.3 19 L7.7 19 L3 14.3 L3 7.7 Z', 1.4).subtracted(join(line('M11 6.8 L11 11.6', 2), disc(11, 15, 1.25)))
FOLDER = join(rect(2, 6.2, 18, 12.4, 2.8), rect(2, 3.6, 8.6, 8, 2.4), poly('M8 4.4 L9.4 4.4 L11.4 7 L8 7 Z', 1.4)); G['folder'] = FOLDER
G['folder-search'] = FOLDER.subtracted(scaled(G['search'], .5, 11, 12.4))
REPLY = join(poly('M8.6 4.4 L8.6 14 L2.8 9.2 Z', 1.4), path('M8 7 L10.6 7 C16 7 19.4 10.8 19.4 17.4 C17.6 13.8 15 11.4 10.6 11.4 L8 11.4 Z')); G['reply'] = REPLY; G['forward'] = mirror(REPLY)
G['reply-all'] = join(move(scaled(REPLY, .86, 11, 11), 2.4, 0), line('M6.6 4.8 L2 9.4 L6.6 14', 1.8))
G['attachment'] = line('M17.8 10.4 L11 17.2 C9 19.2 6 19.2 4.3 17.5 C2.6 15.8 2.7 12.9 4.6 11 L11.5 4.1 C12.8 2.8 14.9 2.8 16.2 4.1 C17.5 5.4 17.5 7.4 16.2 8.7 L9.7 15.2 C9 15.9 8 15.9 7.3 15.2 C6.7 14.5 6.7 13.6 7.3 12.9 L13.2 7', 1.8)
BUST = join(disc(11, 7.4, 3.8), path('M3.8 18.6 C3.8 14.8 6.6 12.6 11 12.6 C15.4 12.6 18.2 14.8 18.2 18.6 C18.2 19.2 17.8 19.6 17.2 19.6 L4.8 19.6 C4.2 19.6 3.8 19.2 3.8 18.6 Z')); G['person'] = BUST
G['contacts'] = join(rect(4.2, 2, 14.6, 18, 3).subtracted(scaled(BUST, .56, 11.8, 11)), *[rect(2, y, 3.4, 1.9, .9) for y in (5.6, 10.05, 14.5)])
G['calendar'] = join(rect(2.6, 4, 16.8, 15.2, 3).subtracted(join(rect(2, 8.3, 18, 1.4, 0), *[rect(x, y, 2.2, 2.2, .6) for x in (5.9, 9.9, 13.9) for y in (11.4, 14.9)][:5])), rect(6, 2, 2, 4, 1), rect(14, 2, 2, 4, 1))
G['tasks'] = rect(2.8, 2.8, 16.4, 16.4, 4.2).subtracted(line('M7 11.4 L10 14.2 L15.2 8', 2))
G['chat'] = join(rect(2, 3.2, 18, 13, 4), poly('M6 14 L11 14 L6.4 19 Z', 1.2)).subtracted(join(*[disc(x, 9.7, 1.3) for x in (6.9, 11, 15.1)]))
G['filter'] = join(line('M3.6 6 L18.4 6', 2), line('M6.4 11 L15.6 11', 2), line('M9.2 16 L12.8 16', 2))
G['sliders'] = join(line('M3.4 7 L18.6 7', 1.8).subtracted(disc(14, 7, 3.6)), disc(14, 7, 2.5), line('M3.4 15 L18.6 15', 1.8).subtracted(disc(8, 15, 3.6)), disc(8, 15, 2.5))
G['more'] = join(*[disc(x, 11, 1.8) for x in (4.6, 11, 17.4)]); G['more-vertical'] = turn(G['more'], 90)
G['menu'] = join(*[line(f'M3.6 {y} L18.4 {y}', 2) for y in (5.4, 11, 16.6)])
G['tag'] = poly('M4 4 L11 4 L18.8 11.8 L11.8 18.8 L4 11 Z', 2).subtracted(disc(7.8, 7.8, 1.6))
G['plus'] = join(line('M11 4 L11 18', 2.2), line('M4 11 L18 11', 2.2)); G['close'] = turn(scaled(G['plus'], .92, 11, 11), 45); G['check'] = line('M4 11.8 L8.8 16.4 L18 6.2', 2.3)
G['collapse'] = join(line('M4 4.4 L4 17.6', 2), line('M8.4 11 L18.4 11', 2), line('M12 7 L8 11 L12 15', 2)); G['clock'] = disc(11, 11, 8.6).subtracted(line('M11 6.2 L11 11.4 L14.4 13.4', 1.8))
G['lock'] = join(rect(4, 9.6, 14, 10, 2.8).subtracted(line('M11 13.4 L11 15.8', 1.8)), arc(11, 8.4, 4.2, 0, 180, 2), rect(5.8, 8, 2, 3, 0), rect(14.2, 8, 2, 3, 0))
G['sheet'] = G['file'].subtracted(join(line('M8.2 12 L13.8 12', 1.5), line('M8.2 15.4 L11.8 15.4', 1.5)))
# Weather
CLOUD = join(disc(6.3, 14.7, 3.5), disc(11, 12.3, 4.5), disc(15.4, 15, 3.2), rect(6.3, 13.5, 9.1, 4.7, .8)); HIGH = move(CLOUD, 0, -4.6)
G['clouds'] = move(CLOUD, 0, -1.8)
G['few-clouds'] = join(sun(14.9, 7.4, 3.3, .8, 1.5, 1.4, range(-1, 4)).subtracted(grow(CLOUD, 1.2)), CLOUD)
G['few-clouds-night'] = join(clean(moon(14.4, 6.6, 5).subtracted(grow(CLOUD, 1.2)), 14), CLOUD)
G['rain'] = join(HIGH, *[line(f'M{x} 16.2 L{x-1.3} 19.4', 1.6) for x in (7.2, 11.4, 15.6)])
G['snow'] = join(HIGH, *[disc(x, y, 1.15) for x, y in ((6.4, 16.8), (11, 16.8), (15.6, 16.8), (8.7, 19.7), (13.3, 19.7))])
G['storm'] = join(HIGH.subtracted(grow(poly('M12 11.6 L8.6 16.2 L11 16.2 L10.2 20 L13.8 15.2 L11.3 15.2 Z', .6), 1)), poly('M12 11.6 L8.6 16.2 L11 16.2 L10.2 20 L13.8 15.2 L11.3 15.2 Z', .6))
G['fog'] = join(HIGH, line('M4.4 16.7 L17.6 16.7', 1.6), line('M6.8 19.6 L15.2 19.6', 1.6))
# Controls
CHEVRON = line('M5.5 13.4 L11 8 L16.5 13.4', 2.1); G['up'] = CHEVRON; G['right'] = turn(CHEVRON, 90); G['down'] = turn(CHEVRON, 180); G['left'] = turn(CHEVRON, 270)
PIN = turn(join(rect(7, 2.4, 8, 2.6, 1.1), path('M8.4 4 L13.6 4 L13.9 9 C15.6 9.9 16.6 11.2 16.6 13.2 L5.4 13.2 C5.4 11.2 6.4 9.9 8.1 9 Z'), line('M11 13 L11 19.2', 1.6)), 35)
G['pin'] = PIN
G['gear'] = join(disc(11, 11, 6.4), *[turn(rect(9.3, 2, 3.4, 5, 1.1), k*45) for k in range(8)]).subtracted(disc(11, 11, 2.8))

def thin(q, tol=.012*S):   # Douglas-Peucker: path operations return many more points than needed
    keep, todo = {0, len(q)-1}, [(0, len(q)-1)]
    while todo:
        a, b = todo.pop(); (x, y), (u, v) = q[a], q[b]; n = ((u-x)**2 + (v-y)**2)**.5; far, at = tol, None
        for i in range(a+1, b):
            h, k = q[i]; e = abs((u-x)*(y-k) - (x-h)*(v-y))/n if n > 1 else ((h-x)**2 + (k-y)**2)**.5
            if e > far: far, at = e, i
        if at: keep.add(at); todo += [(a, at), (at, b)]
    return [q[i] for i in sorted(keep)]
def data(p):
    num = lambda v: f'{v/S:.2f}'.rstrip('0').rstrip('.')
    return ''.join('M' + 'L'.join(f'{num(x)} {num(y)}' for x, y in thin([(q.x(), q.y()) for q in g])) + 'Z' for g in p.toSubpathPolygons())
def svg(shape):
    main, extra, role = (shape if isinstance(shape, tuple) else (shape,)) + ((P(), '') if not isinstance(shape, tuple) else ('',) if len(shape) == 2 else ())
    def tag(p, cls='Text', more=''): p = p.simplified(); return f'<path class="ColorScheme-{cls}" fill="currentColor"{more} fill-rule="{"evenodd" if p.fillRule() == Qt.OddEvenFill else "nonzero"}" d="{data(p)}"/>' if p.elementCount() else ''
    css = '.ColorScheme-Text{color:#e6e6ea;}' + ('.ColorScheme-NegativeText{color:#f0414f;}' if role else '')
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="22" height="22" viewBox="0 0 22 22"><style id="current-color-scheme" type="text/css">{css}</style>'
            + tag(main) + (tag(extra, role) if role else tag(extra, more=' opacity=".32"')) + '</svg>\n')

if __name__ == '__main__':
    out = parser.parse_args().output; out.mkdir(parents=True, exist_ok=True)
    for f in out.glob('*.svg'): f.unlink()
    for name, shape in G.items(): (out/f'{name}.svg').write_text(svg(shape))
    # The widgets carry their own copy, so they look the same under any icon theme.
    widgets = Path(__file__).resolve().parent.parent/'theme/plasmoids'
    for widget, names in {'weather': 'summit warning location up down restart trash edit',
                          'clipboard': 'text link picture code key file at star star-empty trash eye eye-off qr search down up left open edit'}.items():
        d = widgets/f'cl.swag.magi.{widget}/contents/ui/icons'; d.mkdir(parents=True, exist_ok=True)
        for f in d.glob('*.svg'): f.unlink()
        for name in names.split(): shutil.copy(out/f'{name}.svg', d/f'magi-{name}.svg')   # a plain name would be looked up in the theme
    print(len(G), 'symbols')
