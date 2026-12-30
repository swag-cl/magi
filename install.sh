#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Installs the Magi theme for the current user.
#
# Usage: install.sh
#
# Requires Plasma 6 with the Union widget style, the Kora icon theme, the Inter font
# and the Klassy window decoration. The rebuilt Plasma components are installed separately with
# shell/update.sh.

set -euo pipefail
repo=$(cd "$(dirname "$0")" && pwd)
data=${XDG_DATA_HOME:-$HOME/.local/share}
config=${XDG_CONFIG_HOME:-$HOME/.config}

if [ ! -d "$data/icons/kora" ] && [ ! -d /usr/share/icons/kora ]; then
    echo "The Kora icon theme is missing: https://github.com/bikass/kora" >&2
    exit 1
fi
if ! fc-list -q Inter; then
    echo "The Inter font is missing: install rsms-inter-fonts or get it from https://rsms.me/inter" >&2
    exit 1
fi
if ! rpm -q klassy >/dev/null 2>&1; then
    echo "Note: the Klassy window decoration is not installed; windows will keep their current decoration." >&2
fi

copy() { # source destination-directory
    mkdir -p "$2"
    cp -a "$1" "$2/"
}

for theme in "$repo"/theme/desktoptheme/*; do copy "$theme" "$data/plasma/desktoptheme"; done
for package in "$repo"/theme/look-and-feel/*; do copy "$package" "$data/plasma/look-and-feel"; done
for plasmoid in "$repo"/theme/plasmoids/*; do copy "$plasmoid" "$data/plasma/plasmoids"; done
for scheme in "$repo"/theme/color-schemes/*.colors; do copy "$scheme" "$data/color-schemes"; done
for theme in "$repo"/theme/aurorae/*; do copy "$theme" "$data/aurorae/themes"; done
copy "$repo/theme/union/magi" "$data/union/styles"
copy "$repo/theme/sounds/Magi" "$data/sounds"
for theme in "$repo"/theme/syntax-highlighting/*.theme; do copy "$theme" "$data/org.kde.syntax-highlighting/themes"; done
for desktop in "$repo"/theme/applications/*.desktop; do copy "$desktop" "$data/applications"; done

# The icon themes are built from the Kora installed on this machine.
python3 "$repo/tools/generate-system-icons.py" --output "$data/icons"
python3 "$repo/tools/generate-light-icons.py" --output "$data/icons"
rm -f "$HOME/.cache/icon-cache.kcache"

for po in "$repo"/po/*/*.po; do
    lang=$(basename "$(dirname "$po")")
    mkdir -p "$data/locale/$lang/LC_MESSAGES"
    msgfmt -o "$data/locale/$lang/LC_MESSAGES/$(basename "$po" .po).mo" "$po"
done

# Projects, sums, weather and clipboard in KRunner.
"$repo/runner/install.sh"

# The control center.
"$repo/center/install.sh"

mkdir -p "$HOME/.local/bin"
install -m755 "$repo/bin/magi" "$repo/bin/magi-sounds" "$repo/bin/magi-glass" "$HOME/.local/bin/"
# Do Not Disturb while live audio and video apps run.
install -m755 "$repo/focus/magi-focus" "$HOME/.local/bin/"
mkdir -p "$HOME/.config/systemd/user"
install -m644 "$repo/focus/magi-focus.service" "$HOME/.config/systemd/user/"
systemctl --user daemon-reload
systemctl --user enable magi-focus.service >/dev/null 2>&1 || true
systemctl --user restart magi-focus.service || true

if [ -f "$config/klassy/klassyrc" ] && ! cmp -s "$config/klassy/klassyrc" "$repo/theme/klassy/klassyrc"; then
    cp -a "$config/klassy/klassyrc" "$config/klassy/klassyrc.bak"
    echo "Saved the previous Klassy settings as $config/klassy/klassyrc.bak"
fi
copy "$repo/theme/klassy/klassyrc" "$config/klassy"
if command -v klassy-settings >/dev/null; then
    "$repo/theme/klassy/load-preset.sh" >/dev/null
fi

# Margins around maximized and tiled windows, for their corners and the floating panel.
rm -rf "$data/kwin/scripts/magi-margins"
copy "$repo/theme/kwin/scripts/magi-margins" "$data/kwin/scripts"
kwriteconfig6 --file kwinrc --group Plugins --key magi-marginsEnabled true
qdbus-qt6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || true

# Lock screen and logout screen; re-applied by an autostart entry after Plasma updates.
rm -rf "$data/magi/lockscreen"
copy "$repo/lockscreen" "$data/magi"
"$data/magi/lockscreen/install-lockscreen.sh"
copy "$repo/lockscreen/magi-lockscreen.desktop" "$config/autostart"

# Amarok: "Current Track" applet, playback controls and playlist layout.
rm -rf "$data/kpackage/amarok/org.kde.amarok.currenttrack"
copy "$repo/amarok/org.kde.amarok.currenttrack" "$data/kpackage/amarok"
copy "$repo/amarok/Magi.xml" "$data/amarok/playlist_layouts"
python3 "$repo/amarok/generate-controls.py"
kwriteconfig6 --file amarokrc --group "Playlist Layout" --key CurrentLayout Magi
kwriteconfig6 --file elisarc --group PlayerSettings --key ShowNowPlayingBackground false

# Fonts: Inter everywhere except the monospace font, which is left alone.
copy "$repo/theme/fontconfig/60-magi-fonts.conf" "$config/fontconfig/conf.d"
for key in font menuFont toolBarFont; do
    kwriteconfig6 --file kdeglobals --group General --key "$key" "Inter,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
done
kwriteconfig6 --file kdeglobals --group General --key smallestReadableFont "Inter,8,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
kwriteconfig6 --file kdeglobals --group WM --key activeFont "Inter,10,-1,5,600,0,0,0,0,0,0,0,0,0,0,1"
for gtk in gtk-3.0 gtk-4.0; do
    kwriteconfig6 --file "$config/$gtk/settings.ini" --group Settings --key gtk-font-name "Inter,  10"
done
if command -v gsettings >/dev/null; then
    gsettings set org.gnome.desktop.interface font-name "Inter 10"
    gsettings set org.gnome.desktop.interface document-font-name "Inter 10"
fi
fc-cache >/dev/null

# Wallpaper, on the desktop and the lock screen; Plasma picks the light or dark
# image to match the color scheme.
# Extra wallpapers (Magi Bauhaus, Magi Dunes, Magi Y2K) appear in the wallpaper picker.
for pack in "$repo"/theme/wallpapers/Magi "$repo"/theme/wallpapers/Magi-*; do
    rm -rf "$data/wallpapers/${pack##*/}"
    copy "$pack" "$data/wallpapers"
done
wallpaper="$data/wallpapers/Magi"
for key in Image PreviewImage; do
    kwriteconfig6 --file kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image \
        --group General --key "$key" "file://$wallpaper"
done

kwriteconfig6 --file kdeglobals --group KDE --key DefaultDarkLookAndFeel cl.swag.magi.dark
kwriteconfig6 --file kdeglobals --group KDE --key DefaultLightLookAndFeel cl.swag.magi.light
kwriteconfig6 --file kdeglobals --group General --key accentColorFromWallpaper true
# Keep the light variant if a light global theme is in use; otherwise use the dark one.
case $(kreadconfig6 --file kdeglobals --group KDE --key LookAndFeelPackage) in
    *light*|*claro*) mode=light ;;
    *) mode=dark ;;
esac
if [ -z "${MAGI_MODE:-}" ] && [ "$(kreadconfig6 --file kdeglobals --group KDE --key AutomaticLookAndFeel)" = true ]; then
    # Keep switching with the time of day.
    plasma-apply-lookandfeel -a "cl.swag.magi.$mode"
else
    "$HOME/.local/bin/magi" "${MAGI_MODE:-$mode}"
fi

# Glass windows, and the level of transparency chosen before (none at first).
"$repo/glass/install.sh" || echo "The windows stay solid; everything else is installed." >&2
if [ -n "$(kreadconfig6 --file magiglassrc --group Glass --key Level)" ]; then
    "$HOME/.local/bin/magi-glass" reapply
fi

plasma-apply-wallpaperimage "$wallpaper" >/dev/null || true

echo "Done. Log out and back in so every application picks up the theme."
