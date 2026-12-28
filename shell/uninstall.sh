#!/bin/sh
# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Removes Magi Plasma and goes back to the stock Plasma components.

cd "$(dirname "$0")"
. scripts/components.sh

magi_remove_components
rm -rf "$MAGI_DATA_DIR"
for service in $MAGI_SERVICES; do
    rm -f "$HOME/.config/systemd/user/$service.service.d/magi-plasma.conf"
done
rm -rf "$HOME/.config/systemd/user/plasma-krunner.service.d/magi-plasma.conf"
kwriteconfig6 --file krunnerrc --group General --key FreeFloating --delete
rm -f "$HOME/.local/share/locale/"*/LC_MESSAGES/cl.swag.magi.mo "$HOME/.local/bin/magi-plasma-update"

kwriteconfig6 --file kwinrc --group TabBox --key LayoutName org.kde.breeze.desktop
rm -f "$HOME/.local/share/kwin/tabbox/magi"
qdbus-qt6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1

# The sample rate goes back to PipeWire's default at the next login; the bit depth
# rule is removed right away.
systemctl --user disable magi-audio.service >/dev/null 2>&1
rm -f "$HOME/.config/systemd/user/magi-audio.service" "$HOME/.local/bin/magi-audio" "$HOME/.config/magi-audio.json"
rm -f "$HOME/.config/wireplumber/wireplumber.conf.d/51-magi-audio-format.conf" \
      "$HOME/.config/wireplumber/wireplumber.conf.d/51-magi-formato.conf"

systemctl --user daemon-reload
systemctl --user restart plasma-powerdevil.service plasma-kded6.service plasma-plasmashell.service plasma-krunner.service
echo "Stock Plasma restored."
