#!/usr/bin/env python3
# SPDX-FileCopyrightText: Vince Liu <vinceliuice@hotmail.com>
# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-3.0-only
"""Generate the Magi and MagiLight Plasma desktop themes from Layan.

Every frame shares one corner radius, a thin light border and a soft shadow.
The themes are written to theme/desktoptheme/ in the repository; Layan is read
from the first location where it is installed.
"""
import gzip
import json
import re
import shutil
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
OUTPUT_DIR = REPO / "theme/desktoptheme"
LAYAN_CANDIDATES = (
    Path.home() / ".local/share/plasma/desktoptheme/Layan",
    Path("/usr/share/plasma/desktoptheme/Layan"),
)
SRC = next((p for p in LAYAN_CANDIDATES if p.is_dir()), None)
if SRC is None:
    raise SystemExit("Layan desktop theme not found in: " + ", ".join(map(str, LAYAN_CANDIDATES)))

CSS = """<style id="current-color-scheme" type="text/css">
.ColorScheme-Text{color:#eaeaea;}.ColorScheme-Background{color:#31313a;}.ColorScheme-Highlight{color:#5657f5;}.ColorScheme-ViewFocus{color:#5657f5;}</style>"""

TINT = "#31313a"  # Fixed background for the panel and popups; the accent still follows the system.

def frame(r, margin, opacity, shadow=0, strength=0.0, border=0.13):
    """Nine-piece KSvg frame: r is the radius, margin the inner padding, shadow its reach in px."""
    o, n = [], 40
    def piece(pid, x, y, w, h, d, ring, fill, extra=True):
        o.append(f'<g id="{pid}" transform="translate({x},{y})"><path d="{d}" {fill}/>'
                 + (f'<path d="{ring}" class="ColorScheme-Text" fill="currentColor" fill-opacity="{border}"/>' if ring and extra else '') + '</g>')
    q, i = r, r - 1
    corners = {  # corner path and its 1 px ring
      "topleft": (0, 0, f"M0 {q}A{q} {q} 0 0 1 {q} 0V{q}Z", f"M0 {q}A{q} {q} 0 0 1 {q} 0V1A{i} {i} 0 0 0 1 {q}Z"),
      "topright": (q+n, 0, f"M0 0A{q} {q} 0 0 1 {q} {q}H0Z", f"M0 0A{q} {q} 0 0 1 {q} {q}H{i}A{i} {i} 0 0 0 0 1Z"),
      "bottomleft": (0, q+n, f"M0 0A{q} {q} 0 0 0 {q} {q}V0Z", f"M0 0A{q} {q} 0 0 0 {q} {q}V{i}A{i} {i} 0 0 1 1 0Z"),
      "bottomright": (q+n, q+n, f"M{q} 0A{q} {q} 0 0 1 0 {q}V0Z", f"M{q} 0A{q} {q} 0 0 1 0 {q}V{i}A{i} {i} 0 0 0 {i} 0Z"),
    }
    sides = {
      "top": (q, 0, n, q, f"M0 0H{n}V1H0Z"), "bottom": (q, q+n, n, q, f"M0 {i}H{n}V{q}H0Z"),
      "left": (0, q, q, n, f"M0 0H1V{n}H0Z"), "right": (q+n, q, q, n, f"M{i} 0H{q}V{n}H{i}Z"),
    }
    for pre, dy in (("", 0), ("mask-", 200)):
        fill = (f'fill="{TINT}" fill-opacity="{opacity}"' if not pre else 'fill="#000"')
        for k, (x, y, d, a) in corners.items(): piece(pre+k, x, y+dy, q, q, d, a, fill, not pre)
        for k, (x, y, w, h, a) in sides.items(): piece(pre+k, x, y+dy, w, h, f"M0 0H{w}V{h}H0Z", a, fill, not pre)
        piece(pre+"center", q, q+dy, n, n, f"M0 0H{n}V{n}H0Z", None, fill)
    defs = ""
    if shadow:
        s, t = shadow, shadow + r
        stops = [(p/8, strength * (1 - p/8) ** 2.4) for p in range(9)]
        st = lambda f: "".join(f'<stop offset="{f(p):.4f}" stop-color="#000" stop-opacity="{a:.4f}"/>' for p, a in stops)
        for k, cx, cy in (("topleft", t, t), ("topright", 0, t), ("bottomleft", t, 0), ("bottomright", 0, 0)):
            defs += f'<radialGradient id="rg-{k}" gradientUnits="userSpaceOnUse" cx="{cx}" cy="{cy}" r="{t}">' + st(lambda p: (r + p*s)/t) + '</radialGradient>'
        for k, (x1, y1, x2, y2) in {"top": (0, s, 0, 0), "bottom": (0, r, 0, t), "left": (s, 0, 0, 0), "right": (r, 0, t, 0)}.items():
            defs += f'<linearGradient id="lg-{k}" gradientUnits="userSpaceOnUse" x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}">' + st(lambda p: p) + '</linearGradient>'
        empty = lambda w, h: f'<path d="M0 0H{w}V{h}H0Z" fill="#000" fill-opacity="0"/>'
        ds = {"topleft": f"M0 0H{t}V{s}A{r} {r} 0 0 0 {s} {t}H0Z", "topright": f"M{t} 0V{t}H{r}A{r} {r} 0 0 0 0 {s}V0Z",
              "bottomleft": f"M0 {t}V0H{s}A{r} {r} 0 0 0 {t} {r}V{t}Z", "bottomright": f"M{t} {t}H0V{r}A{r} {r} 0 0 0 {r} 0H{t}Z"}
        pos = {"topleft": (0, 0), "topright": (t+n, 0), "bottomleft": (0, t+n), "bottomright": (t+n, t+n)}
        g = lambda k, x, y, c: o.append(f'<g id="shadow-{k}" transform="translate({x+300},{y})">{c}</g>')
        for k, d in ds.items(): g(k, *pos[k], empty(t, t) + f'<path d="{d}" fill="url(#rg-{k})"/>')
        g("top", t, 0, empty(n, t) + f'<path d="M0 0H{n}V{s}H0Z" fill="url(#lg-top)"/>')
        g("bottom", t, t+n, empty(n, t) + f'<path d="M0 {r}H{n}V{t}H0Z" fill="url(#lg-bottom)"/>')
        g("left", 0, t, empty(t, n) + f'<path d="M0 0H{s}V{n}H0Z" fill="url(#lg-left)"/>')
        g("right", t+n, t, empty(t, n) + f'<path d="M{r} 0H{t}V{n}H{r}Z" fill="url(#lg-right)"/>')
        g("center", t, t, empty(n, n))
    h = lambda i, w, a, x: o.append(f'<rect id="{i}" x="{x}" y="500" width="{w}" height="{a}" fill="#f0f"/>')
    x = 0
    for pre, m in (("hint", margin), ("shadow-hint", shadow)):
        if not m: continue
        for side in ("top", "bottom", "left", "right"):
            h(f"{pre}-{side}-margin", m if side in ("left", "right") else 4, m if side in ("top", "bottom") else 4, x); x += 60
    h("hint-stretch-borders", 5, 5, x)
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="700" height="600" viewBox="0 0 700 600">{CSS}<defs>{defs}</defs>{"".join(o)}</svg>'

def pager(r=8, px=13, py=7, n=20):
    """Virtual desktops: inactive ones show only the number, the current one a faint pill with room around it."""
    o, y0 = [], 0
    tx, ty = px + r, py + r
    for pre, cls, op in (("normal", "Text", 0), ("hover", "Text", .08), ("active", "Text", .16)):
        f = f'class="ColorScheme-{cls}" fill="currentColor" fill-opacity="{op}"'
        P = {"topleft": (0, 0, tx, ty, f"M{px} {ty}A{r} {r} 0 0 1 {tx} {py}V{ty}Z"),
             "topright": (tx+n, 0, tx, ty, f"M0 {py}A{r} {r} 0 0 1 {r} {ty}H0Z"),
             "bottomleft": (0, ty+n, tx, ty, f"M{px} 0A{r} {r} 0 0 0 {tx} {r}V0Z"),
             "bottomright": (tx+n, ty+n, tx, ty, f"M{r} 0A{r} {r} 0 0 1 0 {r}V0Z"),
             "top": (tx, 0, n, ty, f"M0 {py}H{n}V{ty}H0Z"), "bottom": (tx, ty+n, n, ty, f"M0 0H{n}V{r}H0Z"),
             "left": (0, ty, tx, n, f"M{px} 0H{tx}V{n}H{px}Z"), "right": (tx+n, ty, tx, n, f"M0 0H{r}V{n}H0Z"),
             "center": (tx, ty, n, n, f"M0 0H{n}V{n}H0Z")}
        for k, (x, y, w, h, d) in P.items():
            o.append(f'<g id="{pre}-{k}" transform="translate({x},{y+y0})"><path d="M0 0H{w}V{h}H0Z" fill="#000" fill-opacity="0"/><path d="{d}" {f}/></g>')
        for i, l in enumerate(("top", "bottom", "left", "right")):  # Small margins keep the number at text size.
            o.append(f'<rect id="{pre}-hint-{l}-margin" x="{110+i*10}" y="{y0}" width="2" height="2" fill="#f0f"/>')
        y0 += 100
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="160" height="300" viewBox="0 0 160 300">{CSS}{"".join(o)}</svg>'

def tasks(r=9, px=3, py=2, tw=28, th=20, n=10, margin=7):
    """Task manager: only the active task gets a pill; a short dash marks open ones."""
    amber, text, indigo = 'fill="#f5a623"', 'class="ColorScheme-Text" fill="currentColor"', 'class="ColorScheme-ViewFocus" fill="currentColor"'
    # state: (fill, pill opacity, dash color, dash opacity)
    E = {"normal": (text, 0, text, .55), "minimized": (text, 0, text, .25), "hover": (text, .08, None, 0),
         "focus": (text, .16, indigo, 1), "attention": (amber, .26, amber, 1), "progress": (indigo, .40, None, 0)}
    o, y0 = [], 0
    for state, (f, op, g, gop) in E.items():
        for pre in ("", "north-", "south-", "west-", "east-"):
            a, b = tw - px - r, th - py - r   # straight run inside each corner piece
            P = {"topleft": (0, 0, tw, th, f"M{px} {th}V{py+r}A{r} {r} 0 0 1 {px+r} {py}H{tw}V{th}Z"),
                 "topright": (tw+n, 0, tw, th, f"M0 {py}H{a}A{r} {r} 0 0 1 {a+r} {py+r}V{th}H0Z"),
                 "bottomleft": (0, th+n, tw, th, f"M{px} 0V{b}A{r} {r} 0 0 0 {px+r} {b+r}H{tw}V0Z"),
                 "bottomright": (tw+n, th+n, tw, th, f"M{a+r} 0V{b}A{r} {r} 0 0 1 {a} {b+r}H0V0Z"),
                 "top": (tw, 0, n, th, f"M0 {py}H{n}V{th}H0Z"), "bottom": (tw, th+n, n, th, f"M0 0H{n}V{b+r}H0Z"),
                 "left": (0, th, tw, n, f"M{px} 0H{tw}V{n}H{px}Z"), "right": (tw+n, th, tw, n, f"M0 0H{a+r}V{n}H0Z"),
                 "center": (tw, th, n, n, f"M0 0H{n}V{n}H0Z")}
            y1 = b + r - 4          # 3 px dash, 1 px above the pill edge
            G = {"bottom": f"M0 {y1}H{n}V{y1+3}H0Z", "bottomleft": f"M{tw} {y1}V{y1+3}A1.5 1.5 0 0 1 {tw} {y1}Z",
                 "bottomright": f"M0 {y1}A1.5 1.5 0 0 1 0 {y1+3}Z"} if g and pre in ("", "north-", "south-") else {}
            for k, (x, y, w, h, d) in P.items():
                o.append(f'<g id="{pre}{state}-{k}" transform="translate({x},{y+y0})"><path d="M0 0H{w}V{h}H0Z" fill="#000" fill-opacity="0"/><path d="{d}" {f} fill-opacity="{op}"/>'
                         + (f'<path d="{G[k]}" {g} fill-opacity="{gop}"/>' if k in G else "") + "</g>")
            for i, l in enumerate(("top", "bottom", "left", "right")):
                o.append(f'<rect id="{pre}{state}-hint-{l}-margin" x="{100+i*20}" y="{y0}" width="{margin}" height="{margin}" fill="#f0f"/>')
            y0 += 60
    for i, l in enumerate(("top", "bottom", "left", "right")):   # Grouped windows: two dots.
        o.append(f'<g id="group-expander-{l}" transform="translate({200+i*20},0)"><path d="M0 0H12V8H0Z" fill="#000" fill-opacity="0"/><circle cx="3.5" cy="4" r="1.5" {text} fill-opacity=".8"/><circle cx="8.5" cy="4" r="1.5" {text} fill-opacity=".8"/></g>')
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="300" height="{y0}" viewBox="0 0 300 {y0}">{CSS}{"".join(o)}</svg>'

def nine_piece(pre, r, cls, op, x0=0, y0=0, n=20, margins=None):
    """Nine pieces of a plain pill; margins = (top, bottom, left, right)."""
    f = f'class="ColorScheme-{cls}" fill="currentColor" fill-opacity="{op}"'
    P = {"topleft": (0, 0, f"M0 {r}A{r} {r} 0 0 1 {r} 0V{r}Z"), "topright": (r+n, 0, f"M0 0A{r} {r} 0 0 1 {r} {r}H0Z"),
         "bottomleft": (0, r+n, f"M0 0A{r} {r} 0 0 0 {r} {r}V0Z"), "bottomright": (r+n, r+n, f"M{r} 0A{r} {r} 0 0 1 0 {r}V0Z"),
         "top": (r, 0, f"M0 0H{n}V{r}H0Z"), "bottom": (r, r+n, f"M0 0H{n}V{r}H0Z"),
         "left": (0, r, f"M0 0H{r}V{n}H0Z"), "right": (r+n, r, f"M0 0H{r}V{n}H0Z"), "center": (r, r, f"M0 0H{n}V{n}H0Z")}
    o = [f'<path id="{pre}-{k}" transform="translate({x+x0},{y+y0})" d="{d}" {f}/>' for k, (x, y, d) in P.items()]
    for i, (l, m) in enumerate(zip(("top", "bottom", "left", "right"), margins or ())):
        o.append(f'<rect id="{pre}-hint-{l}-margin" x="{x0+60+i*14}" y="{y0}" width="{m}" height="{m}" fill="#f0f"/>')
    return "".join(o)

def circle(pid, d, r, x, y, fill):
    """Circle of radius r centered in a transparent box of d px."""
    return (f'<g id="{pid}" transform="translate({x},{y})"><path d="M0 0H{d}V{d}H0Z" fill="#000" fill-opacity="0"/>'
            f'<circle cx="{d/2}" cy="{d/2}" r="{r}" {fill}/></g>')

def sheet(body, w=300, h=600):
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">{CSS}{body}</svg>'

KNOB = 'fill="#fcfcfc"'  # White knobs in both variants.
TXT, IND = 'class="ColorScheme-Text" fill="currentColor"', 'class="ColorScheme-ViewFocus" fill="currentColor"'
def slider():
    o = nine_piece("groove", 3, "Text", .14) + nine_piece("groove-highlight", 3, "ViewFocus", 1, 0, 50)  # thicker groove
    for i, e in enumerate(("horizontal", "vertical")):
        y = 100 + i*50
        o += circle(f"{e}-slider-shadow", 20, 9, 0, y, 'fill="#000" fill-opacity=".14"')
        o += circle(f"{e}-slider-handle", 16, 8, 30, y, KNOB)
        o += circle(f"{e}-slider-hover", 16, 8, 60, y, KNOB)
        o += circle(f"{e}-slider-focus", 24, 12, 90, y, IND + ' fill-opacity=".35"')
    return sheet(o + '<rect id="hint-handle-size" x="150" y="100" width="16" height="16" fill="#f0f"/>')

def switch():
    o = nine_piece("inactive", 9, "Text", .20) + nine_piece("active", 9, "ViewFocus", 1, 0, 60)
    for i, e in enumerate(("handle", "handle-hover", "handle-pressed", "handle-active")): o += circle(e, 18, 7, i*30, 120, KNOB)
    o += circle("handle-shadow", 18, 7.6, 130, 120, 'fill="#000" fill-opacity=".16"') + circle("handle-focus", 24, 9, 160, 120, IND + ' fill-opacity=".35"')
    return sheet(o + '<rect id="hint-bar-size" x="200" y="120" width="32" height="18" fill="#f0f"/>')

def tabbar():
    return sheet("".join(nine_piece(f"{d}-active-tab", 8, "ViewFocus", .32, 0, i*60, margins=(6, 6, 10, 10)) for i, d in enumerate(("north", "south", "east", "west"))))

def bar_meter():
    return sheet(nine_piece("bar-inactive", 2, "Text", .16) + nine_piece("bar-active", 2, "ViewFocus", 1, 0, 50)
                 + '<rect id="hint-bar-size" x="100" y="0" width="4" height="4" fill="#f0f"/>')

def line():
    return sheet(f'<path id="horizontal-line" d="M0 0H40V1H0Z" {TXT} fill-opacity=".10"/><path id="vertical-line" d="M0 10H1V50H0Z" {TXT} fill-opacity=".10"/>', 60, 60)

def write(rel, svg):
    for e in (".svg", ".svgz"): (DST / rel).with_suffix(e).unlink(missing_ok=True)
    (DST / rel).with_suffix(".svg").write_text(svg)

# name, fixed background, popup and panel opacity (the light panel is more opaque so dark text
# stays readable over dark windows), and the shadow under the panel (almost none in the light
# variant: a black shadow over light windows looks dirty)
for NAME, TINT, OD, OP, SB in (("Magi", "#31313a", .80, .48, (20, .22)), ("MagiLight", "#dedee4", .92, .58, (10, .06))):
    DST = OUTPUT_DIR / NAME
    if DST.exists(): shutil.rmtree(DST)
    shutil.copytree(SRC, DST)
    for m in ("metadata.desktop", "metadata.json"):
        p = DST / m
        if not p.exists(): continue
        if m.endswith("json"):
            d = json.loads(p.read_text()); k = d["KPlugin"]
            k.update(Id=NAME, Name=NAME, License="GPL-3.0-only",
                     Description="Refined derivative of Layan (GPL 3.0, based on Vinceliuice's work)")
            k["Description[es]"] = "Derivado pulido de Layan (GPL 3.0, base de Vinceliuice)"
            p.write_text(json.dumps(d, indent=4, ensure_ascii=False))
        else:
            t = re.sub(r"(?m)^(Name|X-KDE-PluginInfo-Name)=.*", rf"\1={NAME}", p.read_text())
            p.write_text(re.sub(r"(?m)^X-KDE-PluginInfo-License=.*", "X-KDE-PluginInfo-License=GPL-3.0-only", t))

    R = 16
    for base, op in (("", OD), ("translucent/", OD), ("solid/", 1)):
        write(base + "dialogs/background", frame(R, 14, op, 32, .34))
        write(base + "widgets/tooltip", frame(10, 8, max(op, .9), 16, .25))
        write(base + "widgets/panel-background", frame(14, 4, 1 if op == 1 else OP, *SB))
    write("widgets/tasks", tasks())
    write("widgets/pager", pager())
    write("widgets/slider", slider())
    write("widgets/switch", switch())
    write("widgets/tabbar", tabbar())
    write("widgets/bar_meter_horizontal", bar_meter())
    write("widgets/bar_meter_vertical", bar_meter())
    write("widgets/line", line())
    sb = gzip.decompress((SRC / "widgets/scrollbar.svgz").read_bytes()).decode()
    # Renaming the hint element disables it, so the scrollbar has no separator.
    write("widgets/scrollbar", sb.replace("private-hint-show-separator", "no-separator"))
    # Applet headers and footers are fully transparent, so no panel shows a grey band or a
    # divider line; spacing separates them instead.
    h = gzip.decompress((SRC / "widgets/plasmoidheading.svgz").read_bytes()).decode()
    h = re.sub(r"(fill-)?opacity:[0-9.]+", lambda m: (m.group(1) or "") + "opacity:0", h)
    h = re.sub(r'(fill-)?opacity="[0-9.]+"', lambda m: (m.group(1) or "") + 'opacity="0"', h)
    write("widgets/plasmoidheading", h)
    # List highlights: soft rounded pills, grey on hover and accent-tinted when selected.
    write("widgets/viewitem", sheet(
        nine_piece("normal", 8, "Text", 0, 0, 0, margins=(4, 4, 8, 8)) +
        nine_piece("hover", 8, "Text", .07, 0, 60, margins=(4, 4, 8, 8)) +
        nine_piece("selected", 8, "ViewFocus", .20, 0, 120, margins=(4, 4, 8, 8)) +
        nine_piece("selected+hover", 8, "ViewFocus", .28, 0, 180, margins=(4, 4, 8, 8))))
    # Without its own palette Plasma uses the system colors, including the accent from the wallpaper.
    (DST / "colors").unlink(missing_ok=True)
    print("Generated theme", NAME)
    # Checked buttons use the translucent system accent instead of Layan's fixed indigo gradient.
    b = next(p for p in (SRC / "widgets/button.svgz", SRC / "widgets/button.svg") if p.exists()).read_bytes()
    b = (gzip.decompress(b) if b[:2] == b"\x1f\x8b" else b).decode()
    b = re.sub(r'style="fill:url\(#linearGradient\d+\)"', 'class="ColorScheme-ViewFocus" fill="currentColor" fill-opacity="0.38"', b)
    if ".ColorScheme-ViewFocus" not in b: b = b.replace(".ColorScheme-Text", ".ColorScheme-ViewFocus { color:#5657f5; } .ColorScheme-Text", 1)
    write("widgets/button", b)
