#!/bin/sh
# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Runs before plasmashell starts. If Plasma was updated and no longer matches the
# version Magi Plasma was built for, remove the rebuilt components so the stock ones
# are used, instead of loading plugins built against a different Plasma.

. "$HOME/.local/share/magi-plasma/components.sh"

[ -f "$MAGI_DATA_DIR/version" ] || exit 0
installed=$("$MAGI_DATA_DIR/versions.sh" 2>/dev/null)
[ "$installed" = "$(cat "$MAGI_DATA_DIR/version")" ] && exit 0

magi_remove_components
rm -f "$MAGI_DATA_DIR/version"
echo "Plasma changed to $installed; Magi Plasma disabled until it is rebuilt" | systemd-cat -t magi-plasma

export TEXTDOMAIN=cl.swag.magi TEXTDOMAINDIR="$HOME/.local/share/locale"
title=$(gettext "Plasma was updated")
body=$(gettext "The Magi Plasma components are back to the stock design. Run magi-plasma-update to rebuild them.")
# Wait for the notification server to come up.
(sleep 25; notify-send -a Magi -i plasma "$title" "$body") >/dev/null 2>&1 &
exit 0
