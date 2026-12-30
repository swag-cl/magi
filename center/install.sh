#!/bin/sh
# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Installs the Magi control center for the current user, or removes it with --remove.

set -eu
cd "$(dirname "$(readlink -f "$0")")"
data=${XDG_DATA_HOME:-$HOME/.local/share}
center=$data/magi/center

rm -rf "${center:?}"
if [ "${1:-}" = --remove ]; then
    rm -f "$HOME/.local/bin/magi-center" "$HOME/.local/bin/magi-control" \
        "$data/applications/cl.swag.magi.center.desktop" "$data/icons/hicolor/scalable/apps/cl.swag.magi.center.svg"
    exit
fi
mkdir -p "$center" "$HOME/.local/bin" "$data/applications" "$data/icons/hicolor/scalable/apps"
cp -r magi-center magi-control qml "$center/"
ln -sf "$center/magi-center" "$HOME/.local/bin/magi-center"
ln -sf "$center/magi-control" "$HOME/.local/bin/magi-control"
# With its whole path: the session does not look in ~/.local/bin.
sed "s|^Exec=|Exec=$HOME/.local/bin/|" cl.swag.magi.center.desktop > "$data/applications/cl.swag.magi.center.desktop"
install -m644 cl.swag.magi.center.svg "$data/icons/hicolor/scalable/apps/"
# Where the repairs find the installers.
python3 -c 'import json, sys; json.dump({"path": sys.argv[1]}, open(sys.argv[2], "w"))' "$(dirname "$PWD")" "$data/magi/source.json"
