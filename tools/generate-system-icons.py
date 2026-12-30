#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later
"""Generate the system icons of the Magi icon theme, from Kora and the Magi symbols.

Entries in MAP and PLACES take one of these forms:
  k:name       Kora's colored drawing, used as is.
  p:name@tone  Kora's monochrome silhouette, painted with the tone's gradient.
  P:name@tone  The same, with the inside of the shape filled as well.
Entries in SYMBOLS and PANEL_ONLY name a drawing of tools/symbols.
"""
import argparse
import re
import shutil
from pathlib import Path

parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
parser.add_argument('--output', type=Path, default=Path.home()/'.local/share/icons',
                    help='directory that receives the Magi icon theme (default: %(default)s)')
KORA_CANDIDATES = (Path.home()/'.local/share/icons/kora', Path('/usr/share/icons/kora'))
K = next((p for p in KORA_CANDIDATES if p.is_dir()), None)
if K is None: raise SystemExit('Kora icon theme not found in: ' + ', '.join(map(str, KORA_CANDIDATES)))
M = parser.parse_args().output.absolute()/'Magi'; OUT = M/'system/scalable'
TONE = dict(blue=('#4fd4ff', '#1479e0'), green=('#8be36a', '#22a35a'), red=('#ff7b72', '#d8273a'), amber=('#ffd23f', '#f58a0b'),
            violet=('#c79bff', '#7a43ee'), pink=('#ff8fd0', '#d6389a'), grey=('#e6e6ea', '#e6e6ea'), dim=('#a9a9b8', '#7b7b8c'))
CLASSES = {'Highlight': '#3b8cff', 'NeutralText': '#ff9d14', 'PositiveText': '#3fc46b', 'NegativeText': '#f0414f'}
def is_colored(t): return 'current-color-scheme' not in t and ('Gradient' in t or len(set(re.findall(r'#[0-9a-fA-F]{3,6}\b', t))) > 1)
CUSTOM_ICONS = Path(__file__).resolve().parent / 'custom-icons'   # drawings derived from Kora, made for Magi
def kora_icon(name):
    if (CUSTOM_ICONS/f'{name}.svg').exists(): return (CUSTOM_ICONS/f'{name}.svg').read_text()
    for d in ('places', 'devices', 'apps', 'status', 'categories', 'emblems', 'mimetypes', 'actions'):
        f = K/d/'scalable'/f'{name}.svg'
        if f.exists() and is_colored(f.read_text(errors='ignore')): return f.read_text(errors='ignore')
def silhouette(name):
    for d in ('panel/24', 'actions/symbolic', 'status/symbolic', 'devices/symbolic', 'places/symbolic', 'actions/16', 'panel/22', 'panel/16'):
        for s in ('', '-symbolic'):
            f = K/d/f'{name}{s}.svg'
            if f.exists(): return f.read_text(errors='ignore')

NARGS = dict(m=2, l=2, h=1, v=1, c=6, s=4, q=4, t=2, a=7, z=0)
def subpaths(d):
    """Split a path into independent absolute subpaths, each with its approximate bounding box."""
    i, x, y, sx, sy, out, cmd = 0, 0., 0., 0., 0., [], None
    sep, num = re.compile(r'[\s,]*'), re.compile(r'[+-]?(?:\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?')
    while True:
        i = sep.match(d, i).end()
        if i >= len(d): break
        if d[i].isalpha(): cmd = d[i]; i += 1
        c = cmd.lower(); a = []
        for j in range(NARGS[c]):
            i = sep.match(d, i).end()
            if c == 'a' and j in (3, 4): a.append(d[i]); i += 1; continue
            m = num.match(d, i); a.append(m[0]); i = m.end()
        rel = cmd.islower(); v = [float(q) for q in a]
        if c == 'm':
            x, y = (x + v[0], y + v[1]) if rel else (v[0], v[1]); sx, sy = x, y
            out.append([f'M{x:.4f} {y:.4f}', [x], [y]]); cmd = 'l' if rel else 'L'; continue
        if c == 'z': x, y = sx, sy; out[-1][0] += 'z'; continue
        if out[-1][0].endswith('z'): out.append([f'M{x:.4f} {y:.4f}', [x], [y]])
        out[-1][0] += cmd + ' '.join(a)
        if c == 'h': x = x + v[0] if rel else v[0]
        elif c == 'v': y = y + v[0] if rel else v[0]
        else: x, y = (x + v[-2], y + v[-1]) if rel else (v[-2], v[-1])
        out[-1][1].append(x); out[-1][2].append(y)
    return [(t, min(X), min(Y), max(X), max(Y)) for t, X, Y in out]
def paint(t, tone, filled=False, faint=.72):
    a, b = TONE[tone]
    t = re.sub(r'<\?xml.*?\?>|<!--.*?-->|<!DOCTYPE.*?>', '', t, flags=re.S); t = re.sub(r'<style.*?</style>', '', t, flags=re.S)
    def elem(m):
        e = re.sub(r';\s*;+', ';', m[0]); c = re.search(r'ColorScheme-(\w+)', e); p = CLASSES.get(c[1]) if c else None; p = p or 'url(#magi)'
        e = re.sub(r'\sclass="[^"]*"', '', e); e = e.replace('currentColor', p); e = re.sub(r'#(?:dfdfdf|dedede|fff|ffffff)\b', p, e, flags=re.I)
        e = re.sub(r'((?:fill-)?opacity[:=]"?)0?\.\d+', lambda q: f'{q[1]}{faint}', e)
        if not re.search(r'fill\s*[:=]', e): e = re.sub(r'^<(\w+)', rf'<\1 fill="{p}"', e)
        d = re.search(r'\sd="([^"]+)"', e); base = ''
        if filled and d and 'opacity' not in e:
            s = subpaths(d[1])
            for q in s:
                if not any(o is not q and o[1] <= q[1] and o[2] <= q[2] and o[3] >= q[3] and o[4] >= q[4] for o in s):
                    tr = re.search(r'\stransform="[^"]+"', e); base += f'<path{tr[0] if tr else ""} fill="{p}" opacity=".6" d="{q[0]}"/>'
        return base + e
    t = re.sub(r'<(?:path|rect|circle|ellipse|polygon)\b[^>]*?/>', elem, t, flags=re.S)
    t = re.sub(r'#4285f4\b', b, t, flags=re.I)        # Kora's fixed blue stripe takes the icon's tone.
    t = t.replace('viewBox="-4 -4 24 24"', 'viewBox="-1.6 -1.6 19.2 19.2"')      # panel/24 icons have a wide margin
    if 'viewBox' not in t:
        an = re.search(r'<svg\b[^>]*?\bwidth="([\d.]+)', t, re.S); z = an[1] if an else '16'
        t = re.sub(r'<svg\b', f'<svg viewBox="0 0 {z} {z}"', t, count=1)
    vb = [float(v) for v in re.search(r'viewBox="([^"]+)"', t)[1].split()]
    g = f'<linearGradient id="magi" gradientUnits="userSpaceOnUse" x1="{vb[0]}" y1="{vb[1]}" x2="{vb[0]+vb[2]*.4}" y2="{vb[1]+vb[3]}"><stop offset="0" stop-color="{a}"/><stop offset="1" stop-color="{b}"/></linearGradient>'
    return re.sub(r'(<svg\b[^>]*>)', lambda m: m[1] + '<defs>' + g + '</defs>', t, count=1, flags=re.S)
def source(e):
    if e[:2] == 'k:' and '@' in e:
        # Kora's colored drawing with the symbol recolored: a disc in the action's tone and a
        # white symbol, which stays readable at small sizes.
        n_, tone = e[2:].split('@'); t = kora_icon(n_); b = TONE[tone][1]
        a = TONE[tone][0]
        t = t and t.replace('#404e5b', b).replace('#6c7884', a).replace('#00042a', '#e9e9ef').replace('#002087', '#ffffff')
    elif e[:2] == 'k:': t = kora_icon(e[2:])
    else:
        n_, tone = e[2:].split('@'); t = silhouette(n_); t = t and paint(t, tone, e[0] == 'P')
    if not t: print('  missing:', e)
    return t

shutil.rmtree(M/'system', ignore_errors=True); shutil.rmtree(M/'status', ignore_errors=True); OUT.mkdir(parents=True); n = 0
# A one-word name would also match others by fallback (user -> user-trash), so those only get -symbolic.
STANDALONE = set('configure search klipper bluetooth notifications speedometer plasmavault kdeconnect printer org.kde.xwaylandvideobridge'.split())
KEEP_KORA = set('dialog-error dialog-warning dialog-information dialog-question user-home folder-open'.split())   # alerts and folders stay as in Kora
def put(name, s):
    global n
    if name in KEEP_KORA: return
    for k in ([name] if '-' in name or name in STANDALONE else []) + [name + '-symbolic']: (OUT/f'{k}.svg').write_text(s); n += 1

# Families with levels, painted from Kora's panel icons.
for f in sorted((K/'panel/24').glob('*.svg')):
    b = f.stem.removesuffix('-symbolic')
    if f.stem != b: continue
    t = f.read_text(errors='ignore')
    if b.startswith('network-wireless') and 'hotspot' not in b and 'bluetooth' not in b:
        bad = re.search(r'(off|disabled|disconnected|offline|error|no-route)$', b); put(b, paint(t, 'dim' if bad else 'blue', faint=.36).replace('#3b8cff', '#ffae1a'))
    elif re.match(r'battery-(level-)?\d+(-charging|-charged)?$|battery-(empty|caution|low|medium|good|full)(-charging|-charged)?$', b):
        q = re.search(r'\d+', b); v = int(q[0]) if q else dict(empty=0, caution=10, low=20, medium=50, good=70, full=100)[b.split('-')[1]]
        charging = b.endswith(('charging', 'charged')); tone = 'green' if charging or v > 30 else 'amber' if v > 15 else 'red'
        s = paint(re.sub(r'ColorScheme-\w+(?=")', 'ColorScheme-Text', t), tone, faint=1)
        # The charge level is colored, the casing stays neutral.
        s = re.sub(r'<path\b(?:(?!/>).)*/>', lambda m: m[0] if 'opacity' in m[0] else m[0].replace('url(#magi)', '#e6e6ea'), s, flags=re.S)
        put(b, s)
        if re.fullmatch(r'battery-\d{3}(-charging)?', b):
            for p in ('balanced', 'performance', 'powersave'): put(f'{b}-profile-{p}', s)

MAP = '''
p:audio-volume-high@blue = audio-volume-high audio-volume-overamplified audio-volume-high-warning audio-volume-high-danger player-volume audio-on
p:audio-volume-medium@blue = audio-volume-medium
p:audio-volume-low@blue = audio-volume-low audio-volume-low-zero
p:audio-volume-muted@red = audio-volume-muted audio-volume-off player-volume-muted audio-off
k:audio-input-microphone = microphone-sensitivity-high microphone-sensitivity-medium microphone-sensitivity-low microphone audio-input-microphone audio-input-microphone-high audio-input-microphone-medium audio-input-microphone-low
p:microphone-sensitivity-muted@red = microphone-sensitivity-muted microphone-disabled audio-input-microphone-muted
P:audio-volume-headphones@violet = audio-volume-headphones audio-headphones
P:audio-headset@violet = audio-headset
k:bluetooth-48 = bluetooth bluetooth-active network-bluetooth network-bluetooth-online network-bluetooth-activated bluetooth-paired bluetooth-online preferences-system-bluetooth
k:bluetooth-inactive = network-bluetooth-inactive bluetooth-disabled bluetooth-offline network-bluetooth-disabled network-bluetooth-offline preferences-system-bluetooth-inactive
k:network-wireless-hotspot = network-wireless-hotspot
k:network-wired = network-wired network-wired-activated network-wired-available network-wired-secure
k:notification-network-ethernet-disconnected = network-wired-disconnected network-wired-unavailable network-wired-offline
k:network-vpn = network-vpn
p:network-wireless-off@dim = network-offline network-disconnected network-unavailable
p:security-high@green = security-high
p:security-medium@amber = security-medium
p:security-low@red = security-low network-vpn-disconnected
p:network-flightmode-on@blue = network-flightmode-on
p:network-flightmode-off@dim = network-flightmode-off
k:battery-ac-adapter = network-connect connected
p:network-disconnect@dim = network-disconnect disconnected
P:notifications@amber = notifications notification notification-inactive notifications-applet bell notification-progress-inactive
P:notification-active@amber = notification-active notification-new notification-progress-active
P:notifications-disabled@dim = notifications-disabled notification-disabled
k:brightnesssettings = display-brightness display-brightness-high brightness-high brightness redshift-status-day display-brightness-medium brightness-medium display-brightness-low brightness-low display-brightness-off
k:cs-nightlight = redshift-status-on night-light
P:redshift-status-off@dim = redshift-status-off night-light-disabled
k:input-keyboard = input-keyboard keyboard-layout
k:input-keyboard-virtual-on = input-keyboard-virtual-on input-keyboard-virtual-show
k:input-keyboard-virtual-off = input-keyboard-virtual-off input-keyboard-virtual-hide
P:input-caps-on@blue = input-caps-on caps-lock-on capslock-on
k:input-mouse = input-mouse
k:input-touchpad-on = input-touchpad-on touchpad-enabled
k:input-touchpad-off = input-touchpad-off touchpad-disabled
k:caffeine = system-suspend-inhibited
k:klipper = klipper
P:edit-paste@blue = edit-paste clipboard
p:battery-profile-performance@amber = battery-profile-performance
k:blackmagicraw-speedtest = speedometer battery-profile-balanced
p:battery-profile-powersave@green = battery-profile-powersave
k:battery-missing = battery-missing
k:device-notifier = device-notifier media-removable
k:camera-on = camera-on camera-ready
k:camera-off = camera-off camera-disabled
k:camera-photo = camera-photo
k:camera-video = camera-video
P:location-services-active@red = location-services-active mark-location location
k:plasmavault = plasmavault
k:kdeconnect = kdeconnect kdeconnect-tray
k:printer = printer
k:notification-display-brightness-full = preferences-desktop-display-randr
k:weather-clouds = weather-none-available weather-clouds
k:locked = object-locked lock locked document-encrypt
P:object-unlocked@amber = object-unlocked unlock document-decrypt
k:system-lock-screen@blue = system-lock-screen
k:system-shutdown@red = system-shutdown gtk-quit system-shutdown-update
k:system-reboot@green = system-reboot system-restart system-reboot-update
k:computer-log-out@amber = system-log-out
k:system-suspend@violet = system-suspend
k:system-hibernate@violet = system-suspend-hibernate system-hibernate
k:system-switch-user@pink = system-switch-user system-user-list
k:preferences-desktop-user = user
P:application-exit@red = application-exit exit
p:edit-reset@amber = edit-reset document-revert
k:gconf-editor = configure settings settings-configure configuration overflow-settings
k:preferences-desktop-keyboard-shortcuts = configure-shortcuts
P:configure-toolbars@blue = configure-toolbars preferences-other adjustlevels
p:view-list-text@grey = open-menu application-menu show-menu
p:overflow-menu@grey = overflow-menu view-more view-more-horizontal view-more-vertical overflow-menu-left overflow-menu-right
p:arrow-down@grey = arrow-down collapse
p:arrow-up@grey = arrow-up expand
p:arrow-left@grey = arrow-left
p:arrow-right@grey = arrow-right
k:kfind = search edit-find system-search find
P:edit-find-replace@blue = edit-find-replace
P:edit-copy@blue = edit-copy edit-copy-path
p:edit-duplicate@blue = edit-duplicate document-multiple window-duplicate tab-duplicate
P:edit-cut@pink = edit-cut
p:edit-delete@red = edit-delete entry-delete delete edit-delete-remove
P:edit-clear@dim = edit-clear edit-clear-locationbar-rtl edit-clear-locationbar-ltr
k:mx-cleanup = edit-clear-all edit-clear-history
p:edit-undo@blue = edit-undo undo
p:edit-redo@blue = edit-redo
p:edit-rename@amber = edit-rename document-edit edit entry-edit edit-entry open-for-editing
p:edit-select@blue = edit-select select
p:edit-select-all@blue = edit-select-all
p:edit-select-none@dim = edit-select-none
P:edit-link@blue = edit-link insert-link link
P:edit-comment@amber = edit-comment message
P:document-new@blue = document-new document-new-from-template
k:folder-open = document-open document-open-folder folder-open
k:luckybackup = document-open-recent view-history history document-recent
k:kfloppy = document-save
k:system-save-session = document-save-as
k:kbackup = document-save-all
p:document-close@red = document-close
k:printer-printing = document-print
k:document-print-preview = document-preview document-print-preview
k:accessories-text-editor = document-properties documentinfo dialog-object-properties
P:document-import@green = document-import
P:document-export@blue = document-export upload-media open-link
k:downloader-arrow = download
k:preferences-system-sharing = document-share
P:document-send@blue = document-send mail-send
k:scanner = document-scan
P:folder-new@blue = folder-new folder-add
p:go-previous@blue = go-previous back go-previous-view previous
p:go-next@blue = go-next forward go-next-view next
p:go-up@blue = go-up
p:go-down@blue = go-down go-jump
p:go-top@blue = go-top go-first
p:go-bottom@blue = go-bottom go-last
p:go-first-view@blue = go-first-view go-first-view-page
p:go-last-view@blue = go-last-view go-last-view-page
P:go-home@amber = go-home
k:calendar = go-jump-today
P:view-calendar-day@blue = view-calendar-day
P:view-calendar-workweek@blue = view-calendar-workweek
P:view-calendar-week@violet = view-calendar-week
P:view-calendar-month@pink = view-calendar-month
P:view-calendar-agenda@blue = view-calendar-agenda
P:view-calendar-list@violet = view-calendar-list
P:view-calendar-timeline@amber = view-calendar-timeline
P:view-calendar-upcoming-days@green = view-calendar-upcoming-days view-calendar-upcoming-events
P:view-calendar-whatsnext@amber = view-calendar-whatsnext
P:view-calendar-tasks@green = view-calendar-tasks
P:view-calendar-journal@amber = view-calendar-journal
P:view-calendar-year@pink = view-calendar-year
P:appointment-new@blue = appointment-new
P:task-new@green = task-new
P:journal-new@amber = journal-new
p:list-add@green = list-add add value-increase tab-new window-new
p:list-remove@red = list-remove remove value-decrease
p:window-close@grey = window-close tab-close edit-none view-left-close view-right-close
P:edit-clear-all@red = dialog-cancel dialog-close cancel process-stop
P:update-none@green = update-none
P:update-low@blue = update-low
P:update-medium@amber = update-medium
P:update-high@red = update-high
P:update-low@blue = update-busy
k:dialog-error = data-error
k:checkbox = dialog-ok dialog-ok-apply checkmark data-success
p:window-maximize@grey = window-maximize
p:window-minimize@grey = window-minimize
p:window-restore@grey = window-restore
p:view-restore@blue = view-restore
p:view-fullscreen@blue = view-fullscreen
p:window-pin@red = window-pin window-keep-above
p:window-unpin@dim = window-unpin
p:view-list-icons@blue = view-list-icons view-grid
k:chromium-app-list = applications-all
p:view-list-details@blue = view-list-details
p:view-list-tree@blue = view-list-tree view-sidetree
p:view-list-text@blue = view-list-text format-list-unordered
p:view-split-left-right@blue = view-split-left-right view-file-columns split view-right-new view-left-new
p:view-split-top-bottom@blue = view-split-top-bottom
k:preferences-desktop-filter = view-filter filter
p:view-sort@violet = view-sort sort-name
p:view-sort-ascending@violet = view-sort-ascending
p:view-sort-descending@violet = view-sort-descending
p:view-refresh@green = view-refresh reload process-working
P:view-visible@blue = view-visible view-preview visibility password-show-on preview view-readermode
P:view-hidden@dim = view-hidden password-show-off view-private
P:sidebar-show@blue = sidebar-show sidebar-expand-left sidebar-collapse-left
P:sidebar-expand-right@blue = sidebar-expand-right sidebar-collapse-right
p:view-barcode-qr@blue = view-barcode-qr
p:zoom-in@blue = zoom-in
p:zoom-out@blue = zoom-out
P:zoom@blue = zoom zoom-original zoom-fit-page zoom-fit-best
p:zoom-fit-width@blue = zoom-fit-width panel-fit-width
p:zoom-fit-height@blue = zoom-fit-height panel-fit-height
k:mixxx = media-default-album media-album-cover
p:view-media-artist@grey = amarok_artist
p:view-media-playlist@grey = amarok_playlist amarok_track
p:view-refresh@grey = amarok_playlist_refresh collection-rescan-amarok
p:list-remove@grey = remove-amarok media-track-remove-amarok
p:document-edit@grey = media-track-edit-amarok
p:go-jump-locationbar@grey = media-show-active-track-amarok
p:media-playlist-repeat@grey = media-repeat-playlist-amarok media-playlist-repeat-amarok media-album-repeat-amarok media-repeat-album-amarok
p:media-repeat-single@grey = media-repeat-track-amarok
p:media-playlist-shuffle@grey = media-random-tracks-amarok media-random-albums-amarok
p:go-next@grey = media-standard-track-progression-amarok
p:help-about@grey = info-amarok
p:tag@grey = label-amarok
p:media-playback-start@grey = media-playback-start media-playback-playing start
p:media-playback-pause@grey = media-playback-pause media-playback-paused
p:media-playback-stop@grey = media-playback-stop media-playback-stopped
p:media-record@red = media-record
p:media-skip-forward@grey = media-skip-forward
p:media-skip-backward@grey = media-skip-backward
p:media-seek-forward@grey = media-seek-forward
p:media-seek-backward@grey = media-seek-backward
p:media-playlist-repeat@grey = media-playlist-repeat repeat
p:media-playlist-repeat-song@grey = media-playlist-repeat-song
p:media-playlist-shuffle@grey = media-playlist-shuffle shuffle randomize
k:usermount = media-eject
k:emblem-favorite = rating favorite bookmark-new starred favorites
k:non-starred = rating-unrated non-starred
P:bookmark@pink = bookmark bookmarks
k:audio-tag-tool = tag tag-new
k:help = help-contents help-contextual help-hint help
k:info = help-about data-information
k:bug-buddy = tools-report-bug
p:tools-check-spelling@blue = tools-check-spelling
p:tools-wizard@violet = tools-wizard quickwizard
k:color-picker = color-picker
P:color-fill@pink = color-fill format-fill-color
p:color-management@blue = color-management color-profile
P:transform-crop@blue = transform-crop transform-crop-and-resize
p:transform-move@blue = transform-move edit-move
p:transform-scale@blue = transform-scale
p:object-rotate-left@blue = object-rotate-left
p:object-rotate-right@blue = object-rotate-right
p:object-flip-horizontal@blue = object-flip-horizontal
p:object-flip-vertical@blue = object-flip-vertical
p:format-text-bold@blue = format-text-bold
p:format-text-italic@blue = format-text-italic
p:format-text-underline@blue = format-text-underline
p:format-text-strikethrough@blue = format-text-strikethrough
p:format-justify-left@blue = format-justify-left
p:format-justify-center@blue = format-justify-center
p:format-justify-right@blue = format-justify-right
p:format-justify-fill@blue = format-justify-fill
p:format-font-size-more@blue = format-font-size-more
p:format-font-size-less@blue = format-font-size-less
p:format-indent-more@blue = format-indent-more
p:format-indent-less@blue = format-indent-less
p:text-wrap@blue = text-wrap
k:accessories-image-viewer = insert-image viewimage
p:insert-text@violet = insert-text draw-text font
p:draw-arrow@red = draw-arrow
p:draw-highlight@amber = draw-highlight
p:draw-freehand@pink = draw-freehand draw-brush
k:utilities-file-archiver = archive-extract archive-insert archive-remove
k:ktimetracker = chronometer player-time
k:blueclock = clock
p:help-donate@green = help-donate donate
P:get-hot-new-stuff@violet = get-hot-new-stuff
k:web-browser = globe internet-services internet-web-browser
k:preferences-desktop-locale = languages region
p:mail-reply-sender@violet = mail-reply-sender reply
'''
# Symbolic names only (sidebar): at 22 px Kora's folders all look alike, so each place gets its own Kora drawing.
PLACES = '''
P:go-home@amber = user-home
k:github-desktop = folder-git folder-github
k:computer = user-desktop computer
k:accessories-text-editor = folder-documents
k:magi-download-arrow = folder-download folder-downloads
k:mixxx = folder-music
k:accessories-image-viewer = folder-pictures folder-images
k:multimedia-video-player = folder-videos
k:server-database = folder-network folder-remote network-workgroup
k:luckybackup = document-open-recent
k:blueclock = folder-recent folder-open-recent
'''
for k in '''user-trash user-trash-full folder folder-sync folder-cloud network-server drive-harddisk drive-harddisk-root drive-removable-media drive-removable-media-usb
 media-optical phone computer-laptop video-display audio-card start-here-kde dialog-error dialog-warning dialog-information dialog-question folder-open'''.split():
    PLACES += f'k:{k} = {k}\n'
for block, symbolic_only in ((MAP, False), (PLACES, True)):
    for l in block.strip().splitlines():
        e, names = l.split(' = '); s = source(e)
        if s:
            for k in names.split():
                if symbolic_only: (OUT/f'{k}-symbolic.svg').write_text(s); n += 1
                else: put(k, s)
for a, b in (('go-previous', 'go-next'), ('go-next', 'go-previous')): shutil.copy(OUT/f'{b}.svg', OUT/f'{a}-symbolic-rtl.svg')
# The Magi symbols (draw-symbols.py): the panel, its popups and the system indicators use one
# single-colour family that follows the colour scheme. These take precedence over the map above.
SYMBOLS = '''
bell = notifications notification notification-inactive notifications-applet bell notification-progress-inactive preferences-desktop-notification
bell-new = notification-active notification-new notification-progress-active
bell-off = notifications-disabled notification-disabled
restart = system-reboot-update
update = update-none update-low update-medium update-high update-busy
clipboard = klipper edit-paste clipboard
search = search edit-find system-search find
bluetooth = bluetooth network-bluetooth bluetooth-online network-bluetooth-online network-wireless-bluetooth preferences-system-bluetooth
bluetooth-connected = network-bluetooth-activated bluetooth-active bluetooth-paired
bluetooth-off = network-bluetooth-inactive bluetooth-disabled bluetooth-offline network-bluetooth-disabled network-bluetooth-offline preferences-system-bluetooth-inactive
wifi-off = network-wireless-off network-wireless-offline network-wireless-disabled network-wireless-no-route network-offline network-unavailable
wifi-0 = network-wireless-disconnected network-wireless-acquiring network-disconnected
wired = network-wired network-wired-activated network-wired-available network-wired-secure
wired-off = network-wired-disconnected network-wired-unavailable network-wired-offline
vpn = network-vpn
vpn-off = network-vpn-disconnected
hotspot = network-wireless-hotspot
flight = network-flightmode-on
flight-off = network-flightmode-off
volume-high = audio-volume-high audio-volume-overamplified audio-volume-high-warning audio-volume-high-danger player-volume audio-on
volume-medium = audio-volume-medium
volume-low = audio-volume-low audio-volume-low-zero
volume-muted = audio-volume-muted audio-volume-off player-volume-muted audio-off
microphone = microphone-sensitivity-high microphone-sensitivity-medium microphone-sensitivity-low microphone audio-input-microphone audio-input-microphone-high audio-input-microphone-medium audio-input-microphone-low
microphone-off = microphone-sensitivity-muted microphone-disabled audio-input-microphone-muted
headphones = audio-volume-headphones audio-headphones
headset = audio-headset
play = media-playback-start media-playback-playing start
pause = media-playback-pause media-playback-paused
stop = media-playback-stop media-playback-stopped
next = media-skip-forward
previous = media-skip-backward
display = preferences-desktop-display-randr preferences-desktop-display video-display
screen-share = org.kde.xwaylandvideobridge
brightness = display-brightness display-brightness-high brightness-high brightness video-display-brightness redshift-status-day display-brightness-medium brightness-medium display-brightness-low brightness-low display-brightness-off
night-light = redshift-status-on night-light
night-light-off = redshift-status-off night-light-disabled
keyboard = input-keyboard input-keyboard-brightness keyboard-brightness keyboard-layout input-keyboard-virtual-on input-keyboard-virtual-show
keyboard-off = input-keyboard-virtual-off input-keyboard-virtual-hide
caps-lock = input-caps-on caps-lock-on capslock-on
coffee = system-suspend-inhibited
performance = battery-profile-performance
powersave = battery-profile-powersave
balanced = speedometer battery-profile-balanced
drive = device-notifier media-removable
camera = camera-on camera-ready camera-video
camera-off = camera-off camera-disabled
location = location-services-active mark-location location
safe = plasmavault
phone = kdeconnect kdeconnect-tray
printer = printer
up = arrow-up expand
down = arrow-down collapse
left = arrow-left
right = arrow-right
pin = window-pin window-keep-above
gear = configure settings settings-configure configuration overflow-settings
'''
# Only the -symbolic name, which the panel asks for: the forecast and the file manager keep Kora's colour.
PANEL_ONLY = '''
drive = drive-removable-media drive-harddisk drive-harddisk-root drive-harddisk-usb
memory-card = media-flash media-flash-sd-mmc media-flash-memory-stick media-flash-smart-media media-floppy
usb-stick = drive-removable-media-usb drive-removable-media-usb-pendrive
disc = drive-optical media-optical media-optical-audio media-optical-blu-ray media-optical-data media-optical-dvd media-optical-dvd-video media-optical-mixed-cd media-optical-recordable media-optical-video
photo-camera = camera-photo
phone = multimedia-player phone smartphone
brightness = weather-clear weather-clear-wind
moon = weather-clear-night weather-clear-wind-night
few-clouds = weather-few-clouds weather-few-clouds-wind weather-none-available
few-clouds-night = weather-few-clouds-night weather-few-clouds-wind-night
clouds = weather-clouds weather-clouds-night weather-many-clouds weather-overcast weather-clouds-wind weather-clouds-wind-night weather-many-clouds-wind
rain = weather-showers weather-showers-day weather-showers-night weather-showers-scattered weather-showers-scattered-day weather-showers-scattered-night weather-hail weather-freezing-rain
snow = weather-snow weather-snow-scattered weather-snow-scattered-day weather-snow-scattered-night weather-snow-rain
storm = weather-storm weather-storm-day weather-storm-night
fog = weather-fog weather-mist
left = go-previous
right = go-next
open = window-new
'''
DRAWN = Path(__file__).resolve().parent/'symbols'
def symbol(name): return (DRAWN/f'{name}.svg').read_text()
for l in SYMBOLS.strip().splitlines():
    e, names = l.split(' = ')
    for k in names.split(): put(k, symbol(e))
for l in PANEL_ONLY.strip().splitlines():
    e, names = l.split(' = ')
    for k in names.split(): (OUT/f'{k}-symbolic.svg').write_text(symbol(e)); n += 1
for a, b in (('go-previous', 'right'), ('go-next', 'left')): (OUT/f'{a}-symbolic-rtl.svg').write_text(symbol(b))
def wifi(level, extra=''): return symbol(f'wifi-{0 if level < 15 else 1 if level < 45 else 2 if level < 75 else 3}{extra}')
for v in (0, 20, 25, 40, 50, 60, 75, 80, 100):
    put(f'network-wireless-{v}', wifi(v)); put(f'network-wireless-connected-{v:02d}', wifi(v))
    put(f'network-wireless-{v}-locked', wifi(v, '-locked')); put(f'network-wireless-{v}-limited', wifi(v, '-limited'))
for word, v in dict(none=0, weak=20, low=25, ok=50, good=60, excellent=100).items():
    put(f'network-wireless-signal-{word}', wifi(v)); put(f'network-wireless-secure-signal-{word}', wifi(v, '-locked'))
for k in ('', '-on', '-available', '-connected'): put(f'network-wireless{k}', wifi(100))
put('network-wireless-encrypted', wifi(100, '-locked'))
for v in range(0, 101, 10):
    for charging in ('', '-charging'):
        for k in ('', '-profile-balanced', '-profile-performance', '-profile-powersave'): put(f'battery-{v:03d}{charging}{k}', symbol(f'battery-{v:03d}{charging}'))
put('battery-100-charged', symbol('battery-100-charging')); put('battery-full-charged', symbol('battery-100-charging'))
for word, v in dict(empty=0, caution=10, low=20, medium=50, good=70, full=100).items():
    put(f'battery-{word}', symbol(f'battery-{v:03d}')); put(f'battery-{word}-charging', symbol(f'battery-{v:03d}-charging'))

(M/'index.theme').write_text('''[Icon Theme]
Name=Magi
Comment=Kora, with single-colour symbols for the panel and the system indicators
Comment[es]=Kora, con símbolos de un solo color para la barra y los indicadores del sistema
Inherits=kora,breeze-dark,hicolor
FollowsColorScheme=true
Directories=system/scalable

[system/scalable]
Size=22
MinSize=8
MaxSize=512
Type=Scalable
Context=Actions
''')
print(n, 'system icons')
