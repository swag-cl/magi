#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later
"""Write apps/thunderbird/magi-icons.css: the Magi symbols in place of the icons of Thunderbird.

Thunderbird names every icon in one custom property, so replacing the properties is enough.
The drawings take the colour each place gives to its strokes; for images that are not its own
that needs svg.context-properties.content.enabled, which install.sh turns on.
"""
import re
from pathlib import Path

root = Path(__file__).resolve().parent.parent
NAMES = '''
mail = mail mail-lg mail-sm
mail-unread = unread unread-sm
compose = new-mail
receive = cloud-download cloud-download-md get-mail download download-md import import-lg folder-save
outbox = outbox export export-lg
inbox = inbox
send = sent
archive = archive
junk = spam spam-sm error-circle
folder = folder folder-compact-sm
folder-search = folder-filter
reply = reply reply-list reply-col
reply-all = reply-all reply-forward-col reply-redirect-col reply-forward-redirect-col
forward = forward redirect forward-col redirect-col forward-redirect-col
attachment = attachment attachment-sm
person = contact user new-contact id
contacts = address-book address-book-lg address-book-new-lg address-book-remote-lg new-address-book
calendar = calendar calendar-lg calendar-today calendar-empty calendar-invite calendar-imip new-event nav-today
tasks = tasks new-task
chat = chat chat-lg conversation new-chat
filter = filter
sliders = display-options column-menu
more = more more-md overflow
more-vertical = kebab
menu = app-menu mail-list
tag = tag tag-sm
plus = add add-md
close = close close-xs close-lg remove
check = check success
collapse = collapse
clock = clock date-time-sm
lock = lock mail-lock-lg mail-secure
sheet = draft file-draft template
file = file
trash = trash trash-sm
star-empty = star star-sm
gear = settings account-settings tools
edit = pencil
printer = print
search = search
pin = pin
restart = sync sync-lg restore
hotspot = online
warning = warning warning-sm
eye = eye
eye-off = hidden
link = link
key = key
bell = bell bell-ring notify
bell-off = bell-disabled
moon = moon-xs
brightness = sun-xs
up = nav-up nav-up-sm nav-up-xs nav-up-unread
down = nav-down nav-down-sm nav-down-xs nav-down-unread
left = nav-left nav-left-sm nav-back
right = nav-right nav-right-sm nav-forward
'''
def paths(name): return re.findall(r'<path[^>]*? fill-rule="(\w+)" d="([^"]+)"', (root/f'tools/symbols/{name}.svg').read_text())
def image(name):
    body = ''.join(f"<path fill='context-stroke' fill-rule='{rule}' d='{d}'/>" for rule, d in paths(name))
    return f'''url("data:image/svg+xml,<svg xmlns='http://www.w3.org/2000/svg' width='22' height='22' viewBox='0 0 22 22'>{body}</svg>")'''

# The compose window and the account page load no image from outside Thunderbird, so there the
# symbols are clip paths: shapes filled with the colour of the text, with nothing to load.
SHAPES = '''
send = #button-send
contacts = #button-contacts
attachment = #button-attach
lock = #button-encryption
receive = #button-save
printer = #button-print
trash = #button-delete
'''
PAGE = '''
mail = #accountLogo #setupEmail
folder = #readButton
compose = #composeButton
search = #searchButton
sliders = #filterButton
lock = #e2eButton
contacts = #setupAddressBook
calendar = #setupCalendar
chat = #setupChat
link = #setupFilelink
receive = #importButton
'''
def clip(name, size):
    d = ' '.join(d for _, d in paths(name))
    return "clip-path: path(evenodd, '" + re.sub(r'[\d.]+', lambda m: f'{float(m[0])*size/22:.2f}'.rstrip('0').rstrip('.'), d) + "') !important;"

out = ['/* SPDX-FileCopyrightText: 2026 Sofía Amaro', '   SPDX-License-Identifier: GPL-2.0-or-later',
       '   Written by tools/generate-thunderbird-icons.py. */',
       '@-moz-document url("chrome://messenger/content/messenger.xhtml"), url-prefix("about:3pane"), url-prefix("about:message"), url-prefix("about:addressbook") {', ':root {']
for line in NAMES.strip().splitlines():
    symbol, names = line.split(' = '); first, *rest = names.split()
    out.append(f'  --icon-{first}: {image(symbol)} !important;')
    out += [f'  --icon-{n}: var(--icon-{first}) !important;' for n in rest]
out += [f'  --spaces-icon-{n}: var(--icon-{n}) !important;' for n in ('mail', 'address-book', 'calendar', 'tasks', 'chat', 'settings', 'collapse')]
out += [f'  --spaces-icon-spaces-menu: var(--icon-app-menu) !important;', f'  --magi-star: {image("star")};', '}', '}']
out.append('@-moz-document url-prefix("chrome://messenger/content/messengercompose/messengercompose.xhtml") {')
for line in SHAPES.strip().splitlines():
    symbol, ids = line.split(' = ')
    sel = ', '.join(f'{i} > .toolbarbutton-icon' for i in ids.split())
    out.append(f'  :is({sel}) {{ list-style-image: none !important; width: 18px !important; height: 18px !important; padding: 0 !important; background: currentColor !important; {clip(symbol, 18)} }}')
out.append('}\n@-moz-document url-prefix("chrome://messenger/content/msgAccountCentral.xhtml") {')
for line in PAGE.strip().splitlines():
    symbol, ids = line.split(' = ')
    out.append(f'  :is({", ".join(ids.split())}) {{ background-image: none !important; &::before {{ content: ""; flex: none; display: inline-block; width: 18px; height: 18px; background: currentColor; {clip(symbol, 18)} }} }}')
out += ['}', '']
(root/'apps/thunderbird/magi-icons.css').write_text('\n'.join(out))
