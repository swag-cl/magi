#!/bin/sh
# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Gives ZapZap (WhatsApp, from Flathub) the light surfaces of Magi, or takes them away with
# --remove. It takes effect when ZapZap is opened again. Dark mode does not change.
set -eu
app=com.rtosta.zapzap
data="$HOME/.var/app/$app/data"
conf="$HOME/.var/app/$app/config/ZapZap/ZapZap.conf"
css="$data/ZapZap/customizations/global/css"
[ -d "$HOME/.var/app/$app" ] || { echo "ZapZap is not installed from Flathub." >&2; exit 0; }
cd "$(dirname "$(readlink -f "$0")")"
if [ "${1:-}" = --remove ]; then
    rm -f "$css/magi-light.css" "$data/magi/usercustomize.py"
    rm -rf "$data/magi/__pycache__"
    rmdir "$data/magi" 2>/dev/null || true
    flatpak override --user --unset-env=PYTHONPATH "$app"
    exit
fi
mkdir -p "$css" "$data/magi"
install -m644 magi-light.css "$css/"
rm -f "$data/magi/sitecustomize.py" # its first name, which kept ZapZap from opening
install -m644 usercustomize.py "$data/magi/"
flatpak override --user --env=PYTHONPATH="$data/magi" "$app"
# By hand: KConfig would rewrite the binary values that Qt keeps in the same file.
if ! grep -q '^global\\css\\enabled=true' "$conf" 2>/dev/null; then
    mkdir -p "$(dirname "$conf")"; touch "$conf"
    { grep -v '^global\\css\\enabled=' "$conf" | awk '{ print } /^\[custom\]$/ { print "global\\css\\enabled=true"; done = 1 }
        END { if (!done) print "\n[custom]\nglobal\\css\\enabled=true" }'; } > "$conf.new"
    cat "$conf.new" > "$conf"; rm -f "$conf.new"
fi
