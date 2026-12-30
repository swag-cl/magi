// SPDX-FileCopyrightText: 2026 Sofía Amaro
// SPDX-License-Identifier: GPL-2.0-or-later
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// The small applications of Magi: a switch each and, for the ones that are on, their settings.
ColumnLayout {
    id: root

    spacing: 0

    Repeater {
        model: magi.state.apps ?? []

        ColumnLayout {
            id: entry

            required property var modelData
            required property int index

            Layout.fillWidth: true
            spacing: 0

            Kirigami.Separator {
                Layout.fillWidth: true
                visible: entry.index > 0
                opacity: 0.5
            }
            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: Kirigami.Units.largeSpacing
                Layout.bottomMargin: Kirigami.Units.largeSpacing
                spacing: Kirigami.Units.largeSpacing * 1.5

                HoverHandler {
                    id: hover
                }
                Kirigami.Icon {
                    source: entry.modelData.icon
                    fallback: "application-x-executable"
                    implicitWidth: Kirigami.Units.iconSizes.medium
                    implicitHeight: implicitWidth
                    opacity: entry.modelData.enabled === false ? 0.5 : 1
                    Behavior on opacity {
                        NumberAnimation { duration: Kirigami.Units.longDuration }
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    QQC2.Label {
                        Layout.fillWidth: true
                        text: entry.modelData.name
                        textFormat: Text.PlainText
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }
                    QQC2.Label {
                        Layout.fillWidth: true
                        text: entry.modelData.comment
                        textFormat: Text.PlainText
                        font: Kirigami.Theme.smallFont
                        opacity: 0.7
                        elide: Text.ElideRight
                    }
                }
                QQC2.ToolButton {
                    visible: entry.modelData.preview
                    opacity: hover.hovered || visualFocus ? 1 : 0
                    text: magi.tr("Preview")
                    onClicked: magi.run(["app", entry.modelData.id, "preview"])
                    Behavior on opacity {
                        NumberAnimation { duration: Kirigami.Units.shortDuration }
                    }
                }
                QQC2.ToolButton {
                    visible: entry.modelData.removable
                    opacity: hover.hovered || visualFocus ? 1 : 0
                    enabled: !magi.busy
                    text: magi.tr("Uninstall")
                    onClicked: magi.run(["app", entry.modelData.id, "uninstall"])
                    Behavior on opacity {
                        NumberAnimation { duration: Kirigami.Units.shortDuration }
                    }
                }
                QQC2.Button {
                    visible: entry.modelData.kind === "available"
                    enabled: !magi.busy
                    text: magi.tr("Install")
                    onClicked: magi.run(["app", entry.modelData.id, "install"])
                }
                QQC2.ToolButton {
                    visible: entry.modelData.kind === "open"
                    text: magi.tr("Open")
                    onClicked: magi.run(["app", entry.modelData.id, "open"])
                }
                QQC2.Switch {
                    visible: entry.modelData.enabled !== null && entry.modelData.enabled !== undefined
                    checked: entry.modelData.enabled ?? false
                    enabled: !magi.busy
                    Accessible.name: entry.modelData.name
                    onToggled: magi.run(["app", entry.modelData.id, checked ? "on" : "off"])
                }
            }
            Reveal {
                Layout.fillWidth: true
                open: entry.modelData.enabled === true && entry.modelData.settings.length > 0

                ColumnLayout {
                    x: Kirigami.Units.iconSizes.medium + Kirigami.Units.largeSpacing * 1.5
                    width: parent.width - x
                    spacing: Kirigami.Units.smallSpacing

                    Repeater {
                        model: entry.modelData.settings

                        ColumnLayout {
                            id: setting

                            required property var modelData
                            readonly property bool many: modelData.options.length > 4

                            function change(value: var): void {
                                magi.run(["app", entry.modelData.id, "set", modelData.key, value]);
                            }

                            Layout.fillWidth: true
                            Layout.topMargin: modelData.pictures ? Kirigami.Units.smallSpacing : 0
                            spacing: 2

                            RowLayout {
                                Layout.fillWidth: true
                                QQC2.Label {
                                    Layout.fillWidth: true
                                    text: setting.modelData.name
                                    textFormat: Text.PlainText
                                    opacity: 0.75
                                }
                                QQC2.Label {
                                    visible: setting.modelData.pictures
                                    text: pictures.caption
                                    textFormat: Text.PlainText
                                    font.weight: Font.Medium
                                }
                                Segments {
                                    visible: setting.modelData.type === "choice" && !setting.many && !setting.modelData.pictures
                                    options: visible ? setting.modelData.options : []
                                    value: setting.modelData.value
                                    onChosen: value => setting.change(value)
                                }
                                QQC2.ComboBox {
                                    visible: setting.modelData.type === "choice" && setting.many && !setting.modelData.pictures
                                    model: setting.modelData.options
                                    textRole: "text"
                                    valueRole: "value"
                                    // Once the options are in: filling them selects the first one.
                                    Component.onCompleted: currentIndex = setting.modelData.options.findIndex(option => option.value === setting.modelData.value)
                                    Accessible.name: setting.modelData.name
                                    onActivated: setting.change(currentValue)
                                }
                                QQC2.Switch {
                                    visible: setting.modelData.type === "switch"
                                    checked: setting.modelData.value === true || setting.modelData.value === "true"
                                    Accessible.name: setting.modelData.name
                                    onToggled: setting.change(checked ? "true" : "false")
                                }
                            }
                            Pictures {
                                id: pictures
                                Layout.fillWidth: true
                                visible: setting.modelData.pictures
                                options: visible ? setting.modelData.options : []
                                value: setting.modelData.value
                                onChosen: value => setting.change(value)
                            }
                        }
                    }
                    Item {
                        implicitHeight: Kirigami.Units.largeSpacing
                    }
                }
            }
        }
    }
}
