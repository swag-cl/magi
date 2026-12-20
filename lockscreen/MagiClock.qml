/*
    SPDX-FileCopyrightText: 2026 Sofía Amaro

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Magi lock screen clock: large light time with a discreet date below.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.clock as PlasmaClock

ColumnLayout {
    id: root
    spacing: 0
    Text {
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
        opacity: 0.88
        font.family: "Inter"
        font.pixelSize: 19
        font.weight: Font.Medium
        font.letterSpacing: 0.3
        renderType: Text.QtRendering
        Layout.alignment: Qt.AlignHCenter
        Layout.topMargin: -6
    }
    PlasmaClock.Clock { id: timeSource; trackSeconds: false }
}
