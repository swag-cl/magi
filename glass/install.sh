#!/bin/sh
# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Builds the style plugin for glass windows and installs it for the current user, or
# removes it with --remove. Without it, `magi glass` still changes the panel and title bars.

set -eu
cd "$(dirname "$(readlink -f "$0")")"
plugins="$HOME/.local/lib64/magi-glass/plugins"
# Plasma, when rebuilt by shell/, starts applications with this path instead.
shell="$HOME/.local/lib64/qt6/plugins"
environment="${XDG_CONFIG_HOME:-$HOME/.config}/environment.d/60-magi-glass.conf"

if [ "${1:-}" = "--remove" ]; then
    rm -f "$plugins/styles/magiglass.so" "$shell/styles/magiglass.so" "$environment"
    systemctl --user unset-environment QT_PLUGIN_PATH 2>/dev/null || true
    exit
fi
build=$(mktemp -d)
trap 'rm -rf "${build:?}"' EXIT
if ! { cmake -S . -B "$build" && cmake --build "$build"; } > "$build/log" 2>&1; then
    tail -5 "$build/log" >&2
    echo "Glass windows need: sudo dnf install cmake gcc-c++ qt6-qtbase-devel kf6-kwindowsystem-devel kf6-kconfig-devel" >&2
    exit 1
fi
mkdir -p "$plugins/styles" "$shell/styles" "$(dirname "$environment")"
# Through a new file: running applications keep the one they have loaded.
install -m755 "$build/libmagiglass.so" "$plugins/styles/magiglass.so.new"
mv "$plugins/styles/magiglass.so.new" "$plugins/styles/magiglass.so"
ln -sfn "$plugins/styles/magiglass.so" "$shell/styles/magiglass.so"
echo 'QT_PLUGIN_PATH=${HOME}/.local/lib64/magi-glass/plugins${QT_PLUGIN_PATH:+:${QT_PLUGIN_PATH}}' > "$environment"
# Also for this session, for what is opened from now on.
systemctl --user set-environment "QT_PLUGIN_PATH=$plugins" 2>/dev/null || true
