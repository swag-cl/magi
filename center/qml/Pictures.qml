// SPDX-FileCopyrightText: 2026 Sofía Amaro
// SPDX-License-Identifier: GPL-2.0-or-later
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami

// Choices that are seen instead of read. options: [{ value, text, image or color, round }]
Flow {
    id: root

    property var options: []
    property var value
    // The choice under the pointer, or else the current one.
    readonly property string caption: (options.find(option => option.value === pointed) ?? options.find(option => option.value === current))?.text ?? ""
    property var pointed: null
    property var asked: null
    readonly property var current: asked ?? value
    onValueChanged: {
        if (value === asked) {
            asked = null;
        }
    }
    signal chosen(var value)

    spacing: 2

    Repeater {
        model: root.options.length          // counted: the pictures stay when the list is new

        QQC2.AbstractButton {
            id: choice

            required property int index
            readonly property var modelData: root.options[index] ?? ({ value: null, text: "" })
            readonly property bool current: modelData.value === root.current
            readonly property real side: modelData.image ? Kirigami.Units.gridUnit * 2.9 : Kirigami.Units.gridUnit * 1.5

            padding: 4
            implicitHeight: side
            implicitWidth: picture.implicitWidth > 0 ? Math.round((side - 8) * picture.implicitWidth / picture.implicitHeight) + 8 : side
            text: modelData.text
            Accessible.role: Accessible.RadioButton
            Accessible.checked: current
            onClicked: {
                root.asked = modelData.value;       // at once; the answer of the application comes later
                root.chosen(modelData.value);
            }
            onHoveredChanged: {
                if (hovered) {
                    root.pointed = modelData.value;
                } else if (root.pointed === modelData.value) {
                    root.pointed = null;
                }
            }

            contentItem: Item {
                scale: choice.pressed ? 0.94 : 1
                Behavior on scale {
                    NumberAnimation { duration: Kirigami.Units.shortDuration }
                }
                Image {
                    id: picture
                    anchors.fill: parent
                    source: choice.modelData.image ?? ""
                    fillMode: Image.PreserveAspectFit
                    mipmap: true
                }
                Rectangle {
                    anchors.fill: parent
                    visible: !choice.modelData.image
                    radius: width / 2
                    color: choice.modelData.color || "transparent"
                    border.width: 1
                    border.color: Qt.alpha(Kirigami.Theme.textColor, choice.modelData.color ? 0.12 : 0.45)
                    // The one that goes with the rest has no color of its own.
                    QQC2.Label {
                        anchors.centerIn: parent
                        visible: !choice.modelData.color
                        text: "A"
                        font.pixelSize: parent.height * 0.6
                        font.weight: Font.DemiBold
                        opacity: 0.7
                    }
                }
            }
            background: Rectangle {
                radius: choice.modelData.image && !choice.modelData.round ? 11 : height / 2
                color: "transparent"
                border.width: 2
                border.color: choice.current ? Kirigami.Theme.focusColor : Qt.alpha(Kirigami.Theme.textColor, choice.hovered || choice.visualFocus ? 0.25 : 0)
                Behavior on border.color {
                    ColorAnimation { duration: Kirigami.Units.shortDuration }
                }
            }
        }
    }
}
