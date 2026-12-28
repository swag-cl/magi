#!/bin/sh
# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Installs Magi Runner for the current user, or removes it with --remove.

set -eu
cd "$(dirname "$(readlink -f "$0")")"
data=${XDG_DATA_HOME:-$HOME/.local/share}
service="$data/dbus-1/services/cl.swag.magi.runner.service"

if [ "${1:-}" = "--remove" ]; then
    rm -f "$data/magi-runner/magi-runner" "$data/krunner/dbusplugins/magi-runner.desktop" "$data/krunner/dbusplugins/magi-runner-more.desktop" "$service"
    kwriteconfig6 --file krunnerrc --group Plugins --group Favorites --key plugins --delete
else
    mkdir -p "$data/magi-runner/providers" "$data/krunner/dbusplugins" "$data/dbus-1/services"
    install -m755 magi-runner "$data/magi-runner/magi-runner"
    install -m644 magi-runner.desktop magi-runner-more.desktop "$data/krunner/dbusplugins/"
    # The order of the groups. Files, which are not named here, go last.
    order=$(kreadconfig6 --file krunnerrc --group Plugins --group Favorites --key plugins)
    case "$order" in
        *magi-runner*) ;;
        *) kwriteconfig6 --file krunnerrc --group Plugins --group Favorites --key plugins "magi-runner,${order:-krunner_services,krunner_systemsettings},magi-runner-more" ;;
    esac
    printf '[D-BUS Service]\nName=cl.swag.magi.runner\nExec=%s\n' "$data/magi-runner/magi-runner" > "$service"
fi
pkill -u "$(id -u)" -f "$data/magi-runner/magi-runner" 2>/dev/null || true
gdbus call --session -d org.freedesktop.DBus -o /org/freedesktop/DBus -m org.freedesktop.DBus.ReloadConfig >/dev/null 2>&1 || true
