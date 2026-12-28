/*
    SPDX-FileCopyrightText: 2026 Sofía Amaro

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami

T.AbstractButton {
    id: b
    property int amount
    property bool on
    property string glyph // instead of the text
    implicitWidth: row.implicitWidth + 22; implicitHeight: 30; hoverEnabled: true
    Accessible.name: text; Accessible.role: Accessible.RadioButton
    background: Rectangle { radius: 15; color: Qt.alpha(Kirigami.Theme.textColor, b.on ? 0.2 : b.hovered ? 0.12 : 0.06); border { width: b.visualFocus ? 2 : 0; color: Kirigami.Theme.highlightColor } }
    contentItem: Item {
        Row {
            id: row
            anchors.centerIn: parent; spacing: 6
            Symbol { visible: b.glyph.length > 0; name: b.glyph; size: 14; anchors.verticalCenter: parent.verticalCenter }
            Label { visible: !b.glyph; text: b.text; font.weight: b.on ? Font.DemiBold : Font.Normal }
            Label { text: b.amount; opacity: 0.7; font.features: ({ "tnum": 1 }) }
        }
    }
}
