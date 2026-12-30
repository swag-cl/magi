#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Removes the Magi theme and switches back to Breeze. The rebuilt Plasma components
# are removed separately with shell/uninstall.sh.

set -uo pipefail
data=${XDG_DATA_HOME:-$HOME/.local/share}
config=${XDG_CONFIG_HOME:-$HOME/.config}

plasma-apply-lookandfeel -a org.kde.breeze.desktop
kwriteconfig6 --file kdeglobals --group KDE --key DefaultDarkLookAndFeel org.kde.breezedark.desktop
kwriteconfig6 --file kdeglobals --group KDE --key DefaultLightLookAndFeel org.kde.breeze.desktop

"$data/magi/lockscreen/install-lockscreen.sh" --remove 2>/dev/null
"$(dirname "$(readlink -f "$0")")/runner/install.sh" --remove
"$(dirname "$(readlink -f "$0")")/center/install.sh" --remove
[ ! -x "$HOME/.local/bin/magi-glass" ] || MAGI_NO_RESTART=1 "$HOME/.local/bin/magi-glass" solid >/dev/null || true
"$(dirname "$(readlink -f "$0")")/glass/install.sh" --remove
rm -rf "${XDG_DATA_HOME:-$HOME/.local/share}/magi-glass"
rm -f "${XDG_CONFIG_HOME:-$HOME/.config}/magiglassrc"
for key in BlurStrength NoiseStrength Saturation; do
    kwriteconfig6 --file kwinrc --group Effect-blur --key "$key" --delete
done
kwriteconfig6 --file kwinrc --group Plugins --key magi-marginsEnabled --delete
rm -rf "$data/kwin/scripts/magi-margins"
rm -rf "$data/magi" "$config/autostart/magi-lockscreen.desktop"
rm -rf "$data/plasma/desktoptheme/Magi" "$data/plasma/desktoptheme/MagiLight" \
       "$data/plasma/look-and-feel/cl.swag.magi.dark" "$data/plasma/look-and-feel/cl.swag.magi.light" \
       "$data/plasma/plasmoids/cl.swag.magi.meters" "$data/plasma/plasmoids/cl.swag.magi.weather" \
       "$data/plasma/plasmoids/cl.swag.magi.clipboard" "$data/plasma/plasmoids/cl.swag.magi.search" \
       "$data/color-schemes/MagiDark.colors" "$data/color-schemes/MagiLight.colors" \
       "$data/aurorae/themes/Magi" "$data/aurorae/themes/MagiLight" \
       "$data/union/styles/magi" "$data/wallpapers/Magi" "$data"/wallpapers/Magi-* "$data/sounds/Magi" "$data/icons/Magi" "$data/icons/MagiLight" \
       "$data/org.kde.syntax-highlighting/themes/magi-dark.theme" \
       "$data/org.kde.syntax-highlighting/themes/magi-light.theme" \
       "$data/kpackage/amarok/org.kde.amarok.currenttrack" "$data/amarok/playlist_layouts/Magi.xml" \
       "$data/amarok/images/default-theme-clean.svg" \
       "$data/applications/org.kde.elisa.desktop" "$data/applications/org.kde.merkuro.calendar.desktop" \
       "$data/locale/"*/LC_MESSAGES/plasma_applet_cl.swag.magi.{meters,weather,clipboard}.mo \
       "$data/locale/"*/LC_MESSAGES/cl.swag.magi.mo \
       "$HOME/.local/bin/magi" "$HOME/.local/bin/magi-sounds" "$HOME/.local/bin/magi-glass" "$HOME/.local/bin/magi-focus"
if [ -f "$config/klassy/klassyrc.bak" ]; then
    mv "$config/klassy/klassyrc.bak" "$config/klassy/klassyrc"
fi
kwriteconfig6 --file kscreenlockerrc --group Greeter --group Wallpaper --delete
plasma-apply-wallpaperimage /usr/share/wallpapers/Next >/dev/null 2>&1 || true

# Back to the Plasma default fonts.
systemctl --user disable --now magi-focus.service >/dev/null 2>&1 || true
rm -f "$HOME/.config/systemd/user/magi-focus.service"
rm -f "$config/fontconfig/conf.d/60-magi-fonts.conf"
for key in font menuFont toolBarFont smallestReadableFont; do
    kwriteconfig6 --file kdeglobals --group General --key "$key" --delete
done
kwriteconfig6 --file kdeglobals --group WM --key activeFont --delete
for gtk in gtk-3.0 gtk-4.0; do
    kwriteconfig6 --file "$config/$gtk/settings.ini" --group Settings --key gtk-font-name --delete
done
if command -v gsettings >/dev/null; then
    gsettings reset org.gnome.desktop.interface font-name
    gsettings reset org.gnome.desktop.interface document-font-name
fi
rm -f "$HOME/.cache/icon-cache.kcache" "$HOME/.cache/magi-runner/places.json"
echo "Magi removed. Log out and back in to finish."
