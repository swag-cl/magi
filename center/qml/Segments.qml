// SPDX-FileCopyrightText: 2026 Sofía Amaro
// SPDX-License-Identifier: GPL-2.0-or-later
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// A row of joined choices. options: [{ value, text }]
Rectangle {
    id: root

    property var options: []
    property var value
    signal chosen(var value)

    implicitHeight: Kirigami.Units.gridUnit * 1.7
    implicitWidth: row.implicitWidth + 6
    radius: Kirigami.Units.cornerRadius * 1.6
    color: Qt.alpha(Kirigami.Theme.textColor, 0.07)

    RowLayout {
        id: row
        anchors.fill: parent
        anchors.margins: 3
        spacing: 2

        Repeater {
            model: root.options.length

            QQC2.AbstractButton {
                id: segment

                required property int index
                readonly property var modelData: root.options[index] ?? ({ value: null, text: "" })
                readonly property bool current: modelData.value === root.value

                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                Layout.minimumWidth: label.implicitWidth + Kirigami.Units.largeSpacing * 2
                text: modelData.text
                Accessible.role: Accessible.RadioButton
                Accessible.checked: current
                onClicked: root.chosen(modelData.value)

                contentItem: QQC2.Label {
                    id: label
                    text: segment.text
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    font.weight: segment.current ? Font.DemiBold : Font.Normal
                    opacity: segment.current || segment.hovered ? 1 : 0.7
                }
                background: Rectangle {
                    radius: root.radius - 3
                    color: segment.current ? Kirigami.Theme.backgroundColor : "transparent"
                    border.width: segment.visualFocus ? 2 : segment.current ? 1 : 0
                    border.color: segment.visualFocus ? Kirigami.Theme.focusColor : Qt.alpha(Kirigami.Theme.textColor, 0.1)
                }
            }
        }
    }
}
