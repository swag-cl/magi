#!/bin/sh
# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Lists of what Magi Plasma installs, shared by the install, uninstall and guard scripts.

MAGI_APPLETS="org.kde.plasma.battery org.kde.plasma.digitalclock org.kde.plasma.kickoff
org.kde.plasma.mediacontroller org.kde.plasma.notifications org.kde.plasma.systemtray
org.kde.plasma.volume"
MAGI_QML_MODULES="org/kde/plasma/workspace/calendar org/kde/plasma/workspace/osd org/kde/plasma/extras"
MAGI_KDED_MODULES="audioshortcutsservice"
# Libraries that replace the installed ones (same ABI), built in build-powerdevil/.
MAGI_LIBS="libpowerdevilcore.so.2"
MAGI_LIB_DIR="$HOME/.local/lib64/magi-plasma"
MAGI_PLUGIN_DIR="$HOME/.local/lib64/qt6/plugins/plasma/applets"
MAGI_KDED_DIR="$HOME/.local/lib64/qt6/plugins/kf6/kded"
# KRunner with the Magi window, used by plasma-krunner.service while it is there.
MAGI_KRUNNER="$MAGI_LIB_DIR/magi-krunner"
# Services that load the rebuilt components through a systemd drop-in.
MAGI_SERVICES="plasma-plasmashell plasma-kded6 plasma-powerdevil"
MAGI_QML_DIR="$HOME/.local/lib64/qt6/qml"
MAGI_DATA_DIR="$HOME/.local/share/magi-plasma"

magi_remove_components() {
    for applet in $MAGI_APPLETS; do
        rm -f "$MAGI_PLUGIN_DIR/$applet.so"
    done
    for module in $MAGI_KDED_MODULES; do
        rm -f "$MAGI_KDED_DIR/$module.so"
    done
    for lib in $MAGI_LIBS; do
        rm -f "$MAGI_LIB_DIR/$lib"
    done
    rm -f "$MAGI_KRUNNER"
    for module in $MAGI_QML_MODULES; do
        rm -rf "${MAGI_QML_DIR:?}/$module"
    done
}
