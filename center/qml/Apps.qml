// SPDX-FileCopyrightText: 2026 Sofía Amaro
// SPDX-License-Identifier: GPL-2.0-or-later
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// The small applications of Magi: a switch each and, for the ones that are on, their
// settings, folded until they are asked for.
//
// The lists are counted, not handed over: with a new list at every answer they would be
// made again from nothing, and the page would jump.
ColumnLayout {
    id: root

    readonly property var apps: magi.state.apps ?? []
    property var unfolded: ({})         // by application

    spacing: 0

    Repeater {
        model: root.apps.length

        ColumnLayout {
            id: entry

            required property int index
            readonly property var modelData: root.apps[index] ?? ({ id: "", name: "", comment: "", icon: "", settings: [] })
            readonly property bool adjustable: modelData.enabled === true && modelData.settings.length > 0
            readonly property bool open: adjustable && root.unfolded[modelData.id] === true

            function fold(): void {
                root.unfolded = Object.assign({}, root.unfolded, { [modelData.id]: !open });
            }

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
                    cursorShape: entry.adjustable ? Qt.PointingHandCursor : Qt.ArrowCursor
                }
                TapHandler {
                    enabled: entry.adjustable
                    onTapped: entry.fold()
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
                    visible: entry.modelData.preview === true
                    opacity: hover.hovered || visualFocus ? 1 : 0
                    text: magi.tr("Preview")
                    onClicked: magi.run(["app", entry.modelData.id, "preview"])
                    Behavior on opacity {
                        NumberAnimation { duration: Kirigami.Units.shortDuration }
                    }
                }
                QQC2.ToolButton {
                    visible: entry.modelData.removable === true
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
                QQC2.AbstractButton {
                    id: arrow
                    visible: entry.adjustable
                    implicitWidth: Kirigami.Units.iconSizes.small + Kirigami.Units.smallSpacing * 2
                    implicitHeight: implicitWidth
                    Accessible.name: magi.tr("Settings") + ": " + entry.modelData.name
                    Accessible.checkable: true
                    Accessible.checked: entry.open
                    onClicked: entry.fold()
                    contentItem: Item {
                        Kirigami.Icon {
                            anchors.centerIn: parent
                            source: "arrow-down"
                            width: Math.round(Kirigami.Units.iconSizes.small * 0.75)
                            height: width
                            opacity: hover.hovered || arrow.visualFocus || entry.open ? 1 : 0.5
                            rotation: entry.open ? 180 : 0
                            Behavior on rotation {
                                NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
                            }
                        }
                    }
                    background: Rectangle {
                        radius: width / 2
                        color: "transparent"
                        border.width: arrow.visualFocus ? 2 : 0
                        border.color: Kirigami.Theme.focusColor
                    }
                }
                QQC2.Switch {
                    visible: entry.modelData.enabled !== null && entry.modelData.enabled !== undefined
                    checked: entry.modelData.enabled ?? false
                    Accessible.name: entry.modelData.name
                    onToggled: magi.run(["app", entry.modelData.id, checked ? "on" : "off"])
                }
            }
            Reveal {
                Layout.fillWidth: true
                open: entry.open

                ColumnLayout {
                    x: Kirigami.Units.iconSizes.medium + Kirigami.Units.largeSpacing * 1.5
                    width: parent.width - x
                    spacing: Kirigami.Units.smallSpacing

                    Repeater {
                        model: entry.modelData.settings.length

                        ColumnLayout {
                            id: setting

                            required property int index
                            readonly property var modelData: entry.modelData.settings[index] ?? ({ key: "", name: "", type: "", value: "", options: [], pictures: false })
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
                                    // After the options: filling them selects the first one.
                                    readonly property var now: setting.modelData.value
                                    function follow(): void {
                                        currentIndex = setting.modelData.options.findIndex(option => option.value === now);
                                    }
                                    Component.onCompleted: follow()
                                    onNowChanged: follow()
                                    onModelChanged: Qt.callLater(follow)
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
