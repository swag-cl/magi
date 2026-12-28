/*
    SPDX-FileCopyrightText: 2026 Sofía Amaro

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC

// A small button with one of the symbols of this widget.
T.AbstractButton {
    id: b
    property string glyph
    property string hint
    implicitWidth: 34; implicitHeight: 34; hoverEnabled: true
    Accessible.name: hint
    opacity: enabled ? 1 : 0.4
    background: Rectangle { radius: 8; color: Qt.alpha(Kirigami.Theme.textColor, b.down ? 0.2 : b.hovered ? 0.12 : 0); border { width: b.visualFocus ? 2 : 0; color: Kirigami.Theme.highlightColor } }
    contentItem: Item { Symbol { anchors.centerIn: parent; name: b.glyph; size: 18 } }
    PC.ToolTip.visible: hovered && hint.length > 0
    PC.ToolTip.text: hint
    PC.ToolTip.delay: Kirigami.Units.toolTipDelay
}
