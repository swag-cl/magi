#!/bin/sh
# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Builds the style plugin for glass windows, with its part for Qt Quick, and the module that
# does the same for Firefox and Thunderbird, and installs them for the current user, or removes them with --remove. Without it, `magi glass` still changes the panel and title bars.

set -eu
cd "$(dirname "$(readlink -f "$0")")"
plugins="$HOME/.local/lib64/magi-glass/plugins"
module="$HOME/.local/lib64/magi-glass/libmagiblur.so"
# Plasma, when rebuilt by shell/, starts applications with this path instead.
shell="$HOME/.local/lib64/qt6/plugins"
environment="${XDG_CONFIG_HOME:-$HOME/.config}/environment.d/60-magi-glass.conf"

if [ "${1:-}" = "--remove" ]; then
    rm -f "$plugins/styles/magiglass.so" "$shell/styles/magiglass.so" "$module" "$environment" \
        "$plugins/magiglass/quick.so" "$shell/magiglass/quick.so"
    rmdir "$plugins/magiglass" "$shell/magiglass" 2>/dev/null || true
    systemctl --user unset-environment QT_PLUGIN_PATH GTK3_MODULES 2>/dev/null || true
    exit
fi
build=$(mktemp -d)
trap 'rm -rf "${build:?}"' EXIT
if ! { cmake -S . -B "$build" && cmake --build "$build"; } > "$build/log" 2>&1; then
    tail -5 "$build/log" >&2
    echo "Glass windows need: sudo dnf install cmake gcc-c++ qt6-qtbase-private-devel qt6-qtdeclarative-devel kf6-kwindowsystem-devel kf6-kconfig-devel gtk3-devel wayland-devel wayland-protocols-devel plasma-wayland-protocols-devel" >&2
    exit 1
fi
mkdir -p "$plugins/styles" "$plugins/magiglass" "$shell/styles" "$shell/magiglass" "$(dirname "$environment")"
# Through a new file: running applications keep the one they have loaded.
install -m755 "$build/libmagiglassquick.so" "$plugins/magiglass/quick.so.new"
mv "$plugins/magiglass/quick.so.new" "$plugins/magiglass/quick.so"
install -m755 "$build/libmagiglass.so" "$plugins/styles/magiglass.so.new"
mv "$plugins/styles/magiglass.so.new" "$plugins/styles/magiglass.so"
install -m755 "$build/libmagiblur.so" "$module.new"
mv "$module.new" "$module"
ln -sfn "$plugins/styles/magiglass.so" "$shell/styles/magiglass.so"
ln -sfn "$plugins/magiglass/quick.so" "$shell/magiglass/quick.so"
echo 'QT_PLUGIN_PATH=${HOME}/.local/lib64/magi-glass/plugins${QT_PLUGIN_PATH:+:${QT_PLUGIN_PATH}}' > "$environment"
echo 'GTK3_MODULES=${HOME}/.local/lib64/magi-glass/libmagiblur.so${GTK3_MODULES:+:${GTK3_MODULES}}' >> "$environment"
# Also for this session, for what is opened from now on.
systemctl --user set-environment "QT_PLUGIN_PATH=$plugins" "GTK3_MODULES=$module" 2>/dev/null || true
