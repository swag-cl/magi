/*
    SPDX-FileCopyrightText: 2026 Sofía Amaro

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Magi lock screen clock: large light time with a discreet date below. When the wallpaper
// is a clock, that one comes to the place of the time and only the date is written.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.clock as PlasmaClock

ColumnLayout {
    id: root
    spacing: 0
    property real side: 0           // of the square for the other clock
    property bool replaced: false
    property real shown: 1

    Item {
        visible: root.replaced && root.side > 0
        implicitWidth: root.side
        implicitHeight: root.side
        Layout.alignment: Qt.AlignHCenter
    }
    Text {
        visible: !root.replaced
        text: Qt.formatTime(timeSource.dateTime, "H:mm")
        color: "white"
        font.family: "Inter Display"
        font.pixelSize: 118
        font.weight: Font.Light
        font.letterSpacing: -1.5
        font.features: { "tnum": 1 }
        renderType: Text.QtRendering
        Layout.alignment: Qt.AlignHCenter
    }
    Text {
        // The date pattern is translatable because word order and connectors differ per language.
        readonly property string formatted: Qt.locale().toString(timeSource.dateTime, i18ndc("cl.swag.magi", "Lock screen date, QLocale::toString() pattern", "dddd, MMMM d"))
        text: formatted.charAt(0).toUpperCase() + formatted.slice(1)
        color: "white"
        opacity: 0.88 * root.shown
        font.family: "Inter"
        font.pixelSize: 19
        font.weight: Font.Medium
        font.letterSpacing: 0.3
        renderType: Text.QtRendering
        Layout.alignment: Qt.AlignHCenter
        Layout.topMargin: !root.replaced ? -6 : root.side > 0 ? 16 : 0
    }
    PlasmaClock.Clock { id: timeSource; trackSeconds: false }
}
