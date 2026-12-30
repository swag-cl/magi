#!/bin/sh
# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Installs the components built in build/ and makes plasmashell load them.
#
# Usage: install.sh [--no-restart]

set -eu
cd "$(dirname "$0")"
. scripts/components.sh

built_for=$(cat sources/VERSION)
if [ "$built_for" != "$(scripts/versions.sh)" ]; then
    echo "Built for \"$built_for\", but other versions are installed. Run ./update.sh first." >&2
    exit 1
fi

mkdir -p "$MAGI_PLUGIN_DIR" "$MAGI_DATA_DIR"
for applet in $MAGI_APPLETS; do
    install -m755 "build/bin/plasma/applets/$applet.so" "$MAGI_PLUGIN_DIR/"
done
mkdir -p "$MAGI_KDED_DIR"
for module in $MAGI_KDED_MODULES; do
    install -m755 "build/bin/kf6/kded/$module.so" "$MAGI_KDED_DIR/"
done
mkdir -p "$MAGI_LIB_DIR"
for lib in $MAGI_LIBS; do
    install -m755 "build-powerdevil/bin/$lib" "$MAGI_LIB_DIR/"
done
install -m755 build/bin/magi-krunner "$MAGI_KRUNNER"
for module in $MAGI_QML_MODULES; do
    rm -rf "${MAGI_QML_DIR:?}/$module"
    mkdir -p "$MAGI_QML_DIR/$module"
    cp -a "build/bin/$module/." "$MAGI_QML_DIR/$module/"
done

install -m755 scripts/guard.sh scripts/versions.sh scripts/components.sh "$MAGI_DATA_DIR/"
echo "$built_for" > "$MAGI_DATA_DIR/version"
for service in $MAGI_SERVICES; do
    mkdir -p "$HOME/.config/systemd/user/$service.service.d"
    install -m644 scripts/magi-plasma.conf "$HOME/.config/systemd/user/$service.service.d/magi-plasma.conf"
done
mkdir -p "$HOME/.config/systemd/user/plasma-krunner.service.d"
install -m644 scripts/magi-krunner.conf "$HOME/.config/systemd/user/plasma-krunner.service.d/magi-plasma.conf"
kwriteconfig6 --file krunnerrc --group General --key FreeFloating true

# Translations of the strings added by the patches.
for po in ../po/*/cl.swag.magi.po; do
    [ -f "$po" ] || continue
    lang=$(basename "$(dirname "$po")")
    mkdir -p "$HOME/.local/share/locale/$lang/LC_MESSAGES"
    msgfmt -o "$HOME/.local/share/locale/$lang/LC_MESSAGES/cl.swag.magi.mo" "$po"
done

# Sample rate and bit depth helper used by the volume applet.
mkdir -p "$HOME/.local/bin"
ln -sf "$PWD/audio/magi-audio" "$HOME/.local/bin/magi-audio"
ln -sf "$PWD/update.sh" "$HOME/.local/bin/magi-plasma-update"
install -m644 audio/magi-audio.service "$HOME/.config/systemd/user/magi-audio.service"

# The audio engine and its window. magi-audio starts the engine when an output needs it.
mkdir -p "$HOME/.local/lib64/magi/ladspa" "$HOME/.config/pipewire" "$HOME/.local/share/applications" \
    "$HOME/.local/share/icons/hicolor/scalable/apps"
# A new file, not the same one rewritten: the engine may be running with the old one.
install -m755 build/bin/ladspa/magi-dsp.so "$HOME/.local/lib64/magi/ladspa/magi-dsp.so.new"
mv -f "$HOME/.local/lib64/magi/ladspa/magi-dsp.so.new" "$HOME/.local/lib64/magi/ladspa/magi-dsp.so"
install -m644 audio/magi-dsp.conf "$HOME/.config/pipewire/magi-dsp.conf"
install -m644 audio/magi-dsp.service "$HOME/.config/systemd/user/magi-dsp.service"
install -m755 build/bin/magi-studio "$HOME/.local/bin/magi-studio"
# With its whole path: the session does not look in ~/.local/bin.
sed "s|^Exec=|Exec=$HOME/.local/bin/|" studio/cl.swag.magi.studio.desktop > "$HOME/.local/share/applications/cl.swag.magi.studio.desktop"
install -m644 studio/cl.swag.magi.studio.svg "$HOME/.local/share/icons/hicolor/scalable/apps/"

systemctl --user daemon-reload
systemctl --user enable magi-audio.service >/dev/null 2>&1 || true

# Task switcher (a KWin QML package, nothing to build).
mkdir -p "$HOME/.local/share/kwin/tabbox"
ln -sfn "$PWD/kwin/tabbox/magi" "$HOME/.local/share/kwin/tabbox/magi"
kwriteconfig6 --file kwinrc --group TabBox --key LayoutName magi
qdbus-qt6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || true

if [ "${1:-}" != "--no-restart" ]; then
    systemctl --user daemon-reload
    systemctl --user try-restart magi-dsp.service
    systemctl --user restart magi-audio.service plasma-powerdevil.service plasma-kded6.service plasma-plasmashell.service plasma-krunner.service
fi
echo "Magi Plasma installed for: $built_for"
