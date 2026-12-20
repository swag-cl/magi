/*
    SPDX-FileCopyrightText: 2026 Sofía Amaro

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Translucent round button (Sleep, Switch User…) for the Magi lock screen.
import QtQuick
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

PlasmaComponents3.AbstractButton {
    id: root
    readonly property string plainText: text.replace(/&(?!&)/, "")
    hoverEnabled: true
    padding: 0
    implicitWidth: Math.max(84, labelText.implicitWidth + 8)
    implicitHeight: circle.height + 7 + labelText.implicitHeight
    Accessible.name: plainText
    contentItem: Item {}
    background: Item {
        Rectangle {
            id: circle
            width: 42; height: 42; radius: 21
            anchors.horizontalCenter: parent.horizontalCenter
            color: Qt.rgba(1, 1, 1, root.down ? 0.34 : (root.hovered || root.activeFocus) ? 0.26 : 0.15)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.22)
            Behavior on color { ColorAnimation { duration: 140 } }
            Image {
                anchors.centerIn: parent
                width: 20; height: 20
                sourceSize: Qt.size(20*2, 20*2)
                source: "file:///usr/share/icons/breeze-dark/actions/22/" + root.icon.name + ".svg"
            }
        }
        Text {
            id: labelText
            anchors.top: circle.bottom
            anchors.topMargin: 7
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.plainText
            color: "white"
            opacity: root.hovered || root.activeFocus ? 1 : 0.82
            font.family: "Inter"
            font.pixelSize: 12
        }
    }
    Keys.onEnterPressed: clicked()
    Keys.onReturnPressed: clicked()
}
