#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Magi lock screen. Plasma 6.8 keeps the lock screen QML inside the
# org.kde.plasma.desktop shell package, so a patched copy of the shell is
# assembled in ~/.local/share, which KPackage prefers over the system one.
# If the QML fails to load, kscreenlocker falls back to its own greeter, so a
# broken patch can never lock the user out.
#
# Usage: install-lockscreen.sh               rebuild unconditionally
#        install-lockscreen.sh --if-changed  rebuild only after a Plasma update (autostart)
#        install-lockscreen.sh --remove      restore the stock lock screen
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
SYSTEM_SHELL=/usr/share/plasma/shells/org.kde.plasma.desktop
USER_SHELL=$HOME/.local/share/plasma/shells/org.kde.plasma.desktop
VERSION=$(rpm -q --qf '%{VERSION}-%{RELEASE}' plasma-workspace 2>/dev/null || plasmashell --version)
STAMP=$USER_SHELL/.magi-version

if [ "$1" = --remove ]; then rm -rf "$USER_SHELL"; echo "Stock lock screen restored."; exit 0; fi
if [ "$1" = --if-changed ] && [ -f "$STAMP" ] && [ "$(cat "$STAMP")" = "$VERSION" ]; then exit 0; fi

TMP=$(mktemp -d); cp -a "$SYSTEM_SHELL/." "$TMP/"
LOCKSCREEN=$TMP/contents/lockscreen
cp "$HERE/MagiClock.qml" "$HERE/MagiActionButton.qml" "$HERE/MagiFingerprint.qml" "$HERE/MagiKeys.qml" "$LOCKSCREEN/"
python3 - "$LOCKSCREEN/LockScreenUi.qml" <<'PY' || { echo "Plasma's lock screen QML has changed; keeping the stock lock screen."; rm -rf "$TMP" "$USER_SHELL"; exit 0; }
import sys

path = sys.argv[1]
s = open(path).read()


def replace(old, new, count=1):
    global s
    if s.count(old) < 1:
        raise SystemExit(f"not found: {old[:60]!r}")
    s = s.replace(old, new) if count == 0 else s.replace(old, new, count)


# White text on a dark background: the wallpaper is blurred and darkened, never lightened.
replace('Kirigami.Theme.colorSet: Kirigami.Theme.Complementary',
        'Kirigami.Theme.colorSet: Kirigami.Theme.Complementary\n    Kirigami.Theme.textColor: "#ffffff"\n    Kirigami.Theme.backgroundColor: "#1c1c22"\n    Kirigami.Theme.highlightColor: "#ffffff"')
# A wide, faint clock shadow instead of a black halo.
replace('radius: 7\n            verticalOffset: 0.8\n            samples: 15\n            spread: 0.2\n            color : Qt.rgba(0, 0, 0, 0.7)',
        'radius: 22\n            verticalOffset: 1.5\n            samples: 45\n            spread: 0\n            color : Qt.rgba(0, 0, 0, 0.28)')
replace('Clock {\n            id: clock', 'MagiClock {\n            id: clock')
replace('ActionButton {', 'MagiActionButton {', 0)
replace('id: virtualKeyboardButton', 'id: virtualKeyboardButton\n                visible: false')
open(path, 'w').write(s)
PY
# Stock Plasma only turns the fingerprint reader on after a key press or mouse
# move, so a touch right after opening the lid is ignored. Wake the prompt (and
# with it the reader) when the clock jumps, which means the machine was asleep.
# It must not start before suspending: an interrupted reader stays off until the
# next lock. If the QML has changed, the stock behaviour is kept.
python3 - "$LOCKSCREEN/LockScreenUi.qml" <<'PY' || echo "Plasma's lock screen QML has changed; the reader keeps waiting for a key press."
import sys

path = sys.argv[1]
s = open(path).read()
patches = (
    ('        Timer { // heart beat',
     '''        Timer { // Magi: wake up with the machine
            property double lastTick: Date.now()
            interval: 1000
            running: !authenticator.unlocked
            repeat: true
            onTriggered: {
                const now = Date.now();
                const slept = now - lastTick > 5000;
                lastTick = now;
                if (!slept) {
                    return;
                }
                if (lockScreenRoot.uiVisible) {
                    fadeoutTimer.restart();
                } else {
                    lockScreenRoot.uiVisible = true;
                }
            }
        }

        Timer { // heart beat'''),
    # The first pointer event only calibrates; it must not hide the prompt again.
    ('uiVisible = seenPositionChange;', 'if (seenPositionChange) {\n                uiVisible = true;\n            }'),
    # Plasma passes the wallpaper through its blur in every picture, also when nothing is
    # blurred. A moving wallpaper costs less than half without it.
    ('Component.onCompleted: source = wallpaper', 'source: factor > 0 ? wallpaper : null'),
    # Longer than stock (10 s), but below the 30 s after which pam_fprintd gives up.
    ('id: fadeoutTimer\n            interval: 10000', 'id: fadeoutTimer\n            interval: 25000'),
)
for old, new in patches:
    if s.count(old) != 1:
        raise SystemExit(f"not found: {old[:60]!r}")
    s = s.replace(old, new)
open(path, 'w').write(s)
PY
# A wallpaper that is a clock can stay as the clock of the prompt: it is told where, in
# "clockPlace", and answers how far it is on its way, in "clockAway". The prompt waits
# until there is room for it. If the QML has changed, both clocks are kept apart.
python3 - "$LOCKSCREEN/LockScreenUi.qml" <<'PY' || echo "Plasma's lock screen QML has changed; a clock wallpaper keeps fading away."
import sys

path = sys.argv[1]
s = open(path).read()
patches = (
    ('        property bool uiVisible: false\n',
     '''        property bool uiVisible: false
        // Side by side on a wide screen, as one group in the middle; one over the other on a tall one.
        readonly property bool wide: width > height * 1.3
        readonly property real clockSide: Math.round(wide ? Math.min(height * 0.62, width * 0.38) : Math.max(120, Math.min(280, mainBlock.userList.y * 0.66)))
        readonly property real clockLeft: Math.round((width - clockSide * 1.24 - 280) / 2)
        readonly property rect clockPlace: !clock.visible ? Qt.rect(0, 0, 0, 0) : wide ? Qt.rect(clockLeft, Math.round((height - clockSide) / 2), clockSide, clockSide)
                                           : Qt.rect(clock.x + (clock.width - clockSide) / 2, clock.y, clockSide, clockSide)
        readonly property bool clockStill: Kirigami.Units.longDuration < 10
        property real clockAway: -1     // nobody has answered
        readonly property bool clockStays: clockAway >= 0
        readonly property bool beside: clockStays && wide
        readonly property real promptOffset: beside ? Math.round(clockLeft + clockSide * 1.24 + 140 - width / 2) : 0
        readonly property real clockGone: clockStays ? Math.max(0, Math.min(1, (clockAway - 0.72) / 0.26)) : 1
'''),
    ('            source: factor > 0 ? wallpaper : null\n',
     '            source: factor > 0 && !lockScreenRoot.clockStays ? wallpaper : null\n            visible: !lockScreenRoot.clockStays\n'),
    ('            visible: !lockScreenUi.softwareRendering && config.alwaysShowClock\n',
     '            visible: !lockScreenUi.softwareRendering && config.alwaysShowClock && !lockScreenRoot.clockStays\n'),
    ('            property Item shadow: clockShadow\n',
     '''            property Item shadow: clockShadow
            side: lockScreenRoot.beside ? 0 : lockScreenRoot.clockSide
            replaced: lockScreenRoot.clockStays
            shown: lockScreenRoot.clockGone
'''),
    ('                lockScreenUiVisible: lockScreenRoot.uiVisible\n',
     '''                lockScreenUiVisible: lockScreenRoot.uiVisible
                opacity: lockScreenRoot.clockGone
                transform: Translate {
                    x: lockScreenRoot.beside ? 28 * (1 - lockScreenRoot.clockGone) : 0
                    y: lockScreenRoot.beside ? 0 : 14 * (1 - lockScreenRoot.clockGone)
                }
'''),
    ('            if (uiVisible) {\n                uiVisible = false;\n                if (Keyboards',
     '            if (uiVisible) {\n                if (clockStays) {\n                    magiKeys.item?.hold();\n                }\n                uiVisible = false;\n                if (Keyboards'),
    ('        Timer {\n            id: fadeoutTimer\n',
     '        Loader {\n            id: magiKeys\n            source: "MagiKeys.qml"\n        }\n        Timer {\n            id: fadeoutTimer\n'),
    ('            anchors.horizontalCenter: parent.horizontalCenter\n            y: (mainBlock.userList.y + mainStack.y)/2 - height/2\n',
     '''            anchors.horizontalCenter: parent.horizontalCenter
            anchors.horizontalCenterOffset: lockScreenRoot.promptOffset + (lockScreenRoot.beside ? 28 * (1 - lockScreenRoot.clockGone) : 0)
            y: lockScreenRoot.beside ? mainBlock.userList.y + mainStack.y - height - 30 : (mainBlock.userList.y + mainStack.y)/2 - height/2
'''),
    ('                left: parent.left\n                right: parent.right\n            }\n            height: lockScreenRoot.height',
     '                left: parent.left\n                leftMargin: 2 * lockScreenRoot.promptOffset\n                right: parent.right\n            }\n            height: lockScreenRoot.height'),
)
for old, new in patches:
    if s.count(old) != 1:
        raise SystemExit(f"not found: {old[:60]!r}")
    s = s.replace(old, new)
open(path, 'w').write(s)
PY
# Plasma turns the screen off with Escape, which here goes back to the clock.
"$HERE/keys/build.sh" "$LOCKSCREEN/keys" 2>/dev/null || echo "Without a compiler and the files of Qt Declarative, Escape also turns the screen off."
# The logout screen lives in the same shell. Force white text there, because the
# Union style ignores the Complementary palette and the text came out dark on the
# black background. If the QML has changed, the stock logout screen is kept.
python3 - "$TMP/contents/logout" <<'PY' || echo "Plasma's logout QML has changed; keeping the stock logout screen."
import pathlib
import sys

directory = pathlib.Path(sys.argv[1])
patched = 0
anchor = 'Kirigami.Theme.colorSet: Kirigami.Theme.Complementary'
for name in ('Logout.qml', 'LogoutControls.qml', 'LogoutButton.qml'):
    path = directory / name
    s = path.read_text()
    if anchor not in s:
        raise SystemExit(f'not found in {name}')
    s = s.replace(anchor, anchor + '\n    Kirigami.Theme.textColor: "#f5f5f8"\n    Kirigami.Theme.disabledTextColor: "#a5a5af"', 1)
    path.write_text(s)
    patched += 1
print('Magi logout screen:', patched, 'files patched')
PY
cp "$HERE/MainBlock.qml" "$LOCKSCREEN/MainBlock.qml"
printf "MagiClock 1.0 MagiClock.qml\nMagiActionButton 1.0 MagiActionButton.qml\nMagiFingerprint 1.0 MagiFingerprint.qml\n" >> "$LOCKSCREEN/qmldir"
echo "$VERSION" > "$TMP/.magi-version"
rm -rf "$USER_SHELL"; mkdir -p "$(dirname "$USER_SHELL")"; mv "$TMP" "$USER_SHELL"
kwriteconfig6 --file kscreenlockerrc --group Greeter --group LnF --group General --key showMediaControls false
echo "Magi lock screen installed (Plasma $VERSION)."
