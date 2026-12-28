/*
    SPDX-FileCopyrightText: 2026 Sofía Amaro

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

// A small button with a one-colour icon.
T.AbstractButton {
    id: b
    property string glyph
    property bool on: checked
    property bool plain: true // an icon of this window, drawn in one colour
    implicitWidth: 34; implicitHeight: 34; hoverEnabled: true
    Accessible.name: text
    background: Rectangle { radius: 9; color: Qt.alpha(Kirigami.Theme.textColor, b.down || b.on ? 0.2 : b.hovered ? 0.12 : 0); border { width: b.visualFocus ? 2 : 0; color: Kirigami.Theme.highlightColor } }
    contentItem: Item { Kirigami.Icon { anchors.centerIn: parent; width: 18; height: 18; source: b.glyph; isMask: b.plain; color: b.plain ? Kirigami.Theme.textColor : "transparent"; opacity: b.hovered || b.on ? 1 : 0.8 } }
    PlasmaComponents3.ToolTip { text: b.text; visible: b.hovered && b.text.length > 0; delay: Kirigami.Units.toolTipDelay }
}
