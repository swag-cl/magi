#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Stores klassyrc as the Klassy window decoration preset "Magi" and loads it.
# Loading through klassy-settings makes KWin pick the settings up right away,
# which copying klassyrc alone does not.

set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
presets=${XDG_CONFIG_HOME:-$HOME/.config}/klassy/windecopresetsrc
group="Windeco Preset Magi"

mkdir -p "$(dirname "$presets")"
current=""
while IFS= read -r line; do
    case $line in
        ''|'#'*) ;;
        '['*']') current=${line#[}; current=${current%]} ;;
        *=*)
            [ "$current" = Global ] && continue
            kwriteconfig6 --file "$presets" --group "$group" --key "${line%%=*}" -- "${line#*=}"
            ;;
    esac
done < "$here/klassyrc"

klassy-settings -w Magi
