#!/bin/sh
# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Magi for Thunderbird: the style sheet, and the options of Thunderbird it is drawn for
# (toolbar in the title bar, two-line list, names without the address, icons over the message).
# One of them, svg.context-properties.content.enabled, lets the Magi symbols take the colour of the text.
# Close Thunderbird first. What was there is kept next to it, in magi-before/.
#
# Usage: install.sh [profile folder]     install.sh --remove [profile folder]
set -e
here=$(cd "$(dirname "$0")" && pwd); remove=
[ "$1" = --remove ] && { remove=1; shift; }
exec python3 -I - "$here" "$remove" "$@" <<'P'
import configparser, json, os, re, shutil, sys

here, remove, *rest = sys.argv[1:]
if rest:
    profile = rest[0]
else:
    for base in ("~/.config/thunderbird", "~/.thunderbird"):
        base = os.path.expanduser(base)
        if os.path.exists(base + "/profiles.ini"): break
    else: sys.exit("No Thunderbird profile found.")
    ini = configparser.RawConfigParser(); ini.read(base + "/profiles.ini")
    path = next((ini[s]["Default"] for s in ini.sections() if s.startswith("Install") and "Default" in ini[s]), None) \
        or next(ini[s]["Path"] for s in ini.sections() if s.startswith("Profile") and ini[s].get("Default") == "1")
    profile = os.path.join(base, path)
# Thunderbird writes its options when it closes, over whatever is changed meanwhile. Its lock names the process.
try: os.kill(int(os.readlink(profile + "/lock").rsplit("+", 1)[1]), 0)
except (OSError, ValueError, IndexError): pass
else: sys.exit("Close Thunderbird first.")
before = profile + "/magi-before"
FILES = ("chrome/userChrome.css", "prefs.js", "xulstore.json")
if remove:
    if not os.path.isdir(before): sys.exit("Nothing to restore.")
    # Only the style and the arrangement: accounts may have changed since in prefs.js.
    for f in (FILES[0], FILES[2]):
        if os.path.exists(f"{before}/{os.path.basename(f)}"): shutil.copy2(f"{before}/{os.path.basename(f)}", f"{profile}/{f}")
        elif os.path.exists(f"{profile}/{f}"): os.remove(f"{profile}/{f}")
    kept = {m[1]: m[0] for m in re.finditer(r'^user_pref\("([^"]+)".*$', open(before + "/prefs.js").read(), re.M)}
else:
    os.makedirs(profile + "/chrome", exist_ok=True)
    if not os.path.isdir(before):
        os.mkdir(before, 0o700)
        for f in FILES:
            if os.path.exists(f"{profile}/{f}"): shutil.copy2(f"{profile}/{f}", before)
    kept = {}
PREFS = {"toolkit.legacyUserProfileCustomizations.stylesheets": "true", "mail.tabs.drawInTitlebar": "true",
         "mail.addressDisplayFormat": "2", "mail.threadpane.cardsview.rowcount": "2",
         "svg.context-properties.content.enabled": "true", "font.name.sans-serif.x-unicode": '"Inter"'}
path = profile + "/prefs.js"; lines = open(path).read().splitlines() if os.path.exists(path) else []
lines = [l for l in lines if not any(l.startswith(f'user_pref("{k}",') for k in PREFS)]
lines += [kept[k] for k in PREFS if k in kept] if remove else [f'user_pref("{k}", {v});' for k, v in PREFS.items()]
# Thunderbird keeps the names of the list as they were first shown; a new version number renews them.
n = max([int(m[1]) for l in lines if (m := re.match(r'user_pref\("mail\.displayname\.version", (\d+)\)', l))], default=0)
lines = [l for l in lines if not l.startswith('user_pref("mail.displayname.version"')] + [f'user_pref("mail.displayname.version", {n + 1});']
def write(path, text):
    with open(path + ".new", "w") as f: f.write(text)
    if os.path.exists(path): shutil.copymode(path, path + ".new")
    os.replace(path + ".new", path)
write(path, "\n".join(lines) + "\n")
pages = profile + "/chrome/userContent.css"; ICONS = '@import url("magi-icons.css");'
text = open(pages).read() if os.path.exists(pages) else ""
if remove:
    if ICONS in text: write(pages, text.replace(ICONS + "\n", ""))
    if os.path.exists(profile + "/chrome/magi-icons.css"): os.remove(profile + "/chrome/magi-icons.css")
elif ICONS not in text: write(pages, ICONS + "\n" + text)
if remove: print("Previous Thunderbird style restored."); sys.exit()
for f in ("userChrome.css", "magi-icons.css"): shutil.copy(f"{here}/{f}", profile + "/chrome/")
if not os.path.exists(profile + "/chrome/magi-glass.css"): open(profile + "/chrome/magi-glass.css", "w").close()
path = profile + "/xulstore.json"; store = json.load(open(path)) if os.path.exists(path) else {}
window = store.setdefault("chrome://messenger/content/messenger.xhtml", {})
state = json.loads(window.get("unifiedToolbar", {}).get("state", "{}"))
state["mail"] = ["write-message", "get-messages", "spacer"]
window.setdefault("unifiedToolbar", {})["state"] = json.dumps(state)
window["messageHeader"] = {"layout": json.dumps({"showAvatar": True, "showBigAvatar": True, "showFullAddress": True, "hideLabels": True, "subjectLarge": True, "buttonStyle": "only-icons"})}
write(path, json.dumps(store))
print("Installed in", profile)
P
