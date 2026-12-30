// SPDX-FileCopyrightText: 2026 Sofía Amaro
// SPDX-License-Identifier: GPL-2.0-or-later
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// What is wrong, with its repair; what is right, in one line.
ColumnLayout {
    id: root

    readonly property var checks: magi.state.checks ?? []
    readonly property var wrong: checks.filter(check => !check.ok)
    property bool open: false

    spacing: Kirigami.Units.largeSpacing

    Repeater {
        model: root.wrong

        RowLayout {
            id: problem

            required property var modelData

            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing * 1.5

            Rectangle {
                implicitWidth: 8
                implicitHeight: 8
                radius: 4
                color: Kirigami.Theme.neutralTextColor
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                QQC2.Label {
                    text: problem.modelData.name
                    font.weight: Font.Medium
                }
                QQC2.Label {
                    Layout.fillWidth: true
                    text: problem.modelData.problem
                    font: Kirigami.Theme.smallFont
                    opacity: 0.7
                    wrapMode: Text.Wrap
                }
            }
            QQC2.Button {
                visible: problem.modelData.fix !== ""
                text: magi.tr("Repair")
                onClicked: magi.repair(problem.modelData.fix)
                QQC2.ToolTip.text: problem.modelData.fix
                QQC2.ToolTip.visible: hovered
                QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
            }
        }
    }

    QQC2.AbstractButton {
        id: summary
        Layout.fillWidth: true
        visible: root.checks.length > root.wrong.length
        text: root.wrong.length === 0 ? magi.tr("Everything is in place") : magi.tr("The rest is in place")
        onClicked: root.open = !root.open
        contentItem: RowLayout {
            spacing: Kirigami.Units.largeSpacing * 1.5
            Rectangle {
                implicitWidth: 8
                implicitHeight: 8
                radius: 4
                color: Kirigami.Theme.positiveTextColor
            }
            QQC2.Label {
                text: summary.text
                font.weight: Font.Medium
            }
            Kirigami.Icon {
                source: "arrow-down"
                implicitWidth: Math.round(Kirigami.Units.iconSizes.small * 0.75)
                implicitHeight: implicitWidth
                opacity: summary.hovered || root.open ? 1 : 0.6
                rotation: root.open ? 180 : 0
                Behavior on rotation {
                    NumberAnimation { duration: Kirigami.Units.longDuration }
                }
            }
            Item {
                Layout.fillWidth: true
            }
        }
    }
    Reveal {
        Layout.fillWidth: true
        open: root.open

        Flow {
            x: 8 + Kirigami.Units.largeSpacing * 1.5
            width: parent.width - x
            spacing: Kirigami.Units.smallSpacing

            Repeater {
                model: root.checks.filter(check => check.ok)

                Rectangle {
                    required property var modelData
                    width: name.implicitWidth + Kirigami.Units.largeSpacing * 2
                    height: name.implicitHeight + Kirigami.Units.largeSpacing
                    radius: height / 2
                    color: Qt.alpha(Kirigami.Theme.textColor, 0.07)
                    QQC2.Label {
                        id: name
                        anchors.centerIn: parent
                        text: parent.modelData.name
                    }
                }
            }
        }
    }
}
