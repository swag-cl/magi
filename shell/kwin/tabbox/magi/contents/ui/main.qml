/*
    SPDX-FileCopyrightText: 2020 Chris Holland <zrenfire@gmail.com>
    SPDX-FileCopyrightText: 2023 Nate Graham <nate@kde.org>
    SPDX-FileCopyrightText: 2026 Sofía Amaro

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// A row of rounded window thumbnails with the application icon on each one and the
// caption of the selected window below. Based on KWin's Thumbnail Grid switcher.
import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kwin as KWin
import org.kde.kirigami as Kirigami

KWin.TabBoxSwitcher {
    id: tabBox

    Instantiator {
        active: tabBox.visible
        delegate: PlasmaCore.Dialog {
            location: PlasmaCore.Types.Floating
            visible: true
            flags: Qt.ToolTip | Qt.X11BypassWindowManagerHint
            x: tabBox.screenGeometry.x + tabBox.screenGeometry.width * 0.5 - mainCol.width * 0.5
            y: tabBox.screenGeometry.y + tabBox.screenGeometry.height * 0.5 - mainCol.height * 0.5

            mainItem: FocusScope {
                id: mainCol
                focus: true

                readonly property real screenFactor: tabBox.screenGeometry.width / tabBox.screenGeometry.height
                readonly property int thumbWidth: Math.round(Math.min(Kirigami.Units.gridUnit * 11,
                    (tabBox.screenGeometry.width * 0.86) / Math.max(1, list.count) - list.spacing))
                readonly property int thumbHeight: Math.round(thumbWidth / screenFactor)
                readonly property int cell: thumbWidth + Kirigami.Units.largeSpacing * 2

                width: Math.max(Kirigami.Units.gridUnit * 12, Math.min(list.count * (cell + list.spacing) - list.spacing, tabBox.screenGeometry.width * 0.9))
                height: list.height + caption.height + Kirigami.Units.largeSpacing * 2

                ListView {
                    id: list
                    anchors { top: parent.top; horizontalCenter: parent.horizontalCenter }
                    width: Math.min(contentWidth, parent.width)
                    height: mainCol.thumbHeight + Kirigami.Units.largeSpacing * 2 + Kirigami.Units.iconSizes.large / 2
                    orientation: ListView.Horizontal
                    spacing: Kirigami.Units.smallSpacing
                    focus: true
                    model: tabBox.model
                    currentIndex: tabBox.currentIndex
                    keyNavigationWraps: true
                    highlightMoveDuration: Kirigami.Units.shortDuration
                    highlightFollowsCurrentItem: true
                    clip: true

                    highlight: Rectangle {
                        radius: Kirigami.Units.cornerRadius * 3
                        color: Kirigami.Theme.textColor
                        opacity: 0.1
                    }

                    delegate: MouseArea {
                        id: item
                        readonly property string cap: model.caption
                        width: mainCol.cell
                        height: list.height
                        hoverEnabled: true
                        Accessible.name: model.caption
                        Accessible.role: Accessible.ListItem
                        onClicked: tabBox.model.activate(index)

                        Item {
                            id: thumbBox
                            anchors { top: parent.top; topMargin: Kirigami.Units.largeSpacing; horizontalCenter: parent.horizontalCenter }
                            width: mainCol.thumbWidth
                            height: mainCol.thumbHeight

                            KWin.WindowThumbnail {
                                id: thumb
                                anchors.fill: parent
                                wId: windowId
                                layer.enabled: true
                                layer.effect: OpacityMask {
                                    maskSource: Rectangle {
                                        width: thumb.width
                                        height: thumb.height
                                        radius: Kirigami.Units.cornerRadius * 2
                                    }
                                }
                            }
                        }

                        Kirigami.Icon {
                            anchors { horizontalCenter: parent.horizontalCenter; verticalCenter: thumbBox.bottom }
                            width: Kirigami.Units.iconSizes.large
                            height: width
                            source: model.icon
                        }

                        PlasmaComponents3.ToolButton {
                            anchors { right: thumbBox.right; top: thumbBox.top; margins: -Kirigami.Units.smallSpacing }
                            visible: model.closeable && typeof tabBox.model.close !== 'undefined'
                                     && (item.containsMouse || hovered || Kirigami.Settings.tabletMode)
                            icon.name: "window-close-symbolic"
                            display: PlasmaComponents3.AbstractButton.IconOnly
                            text: i18ndc("kwin", "@action:button", "Close")
                            background: Rectangle { radius: height / 2; color: Kirigami.Theme.backgroundColor; opacity: 0.9 }
                            onClicked: tabBox.model.close(index)
                        }
                    }

                    onCurrentIndexChanged: tabBox.currentIndex = list.currentIndex
                }

                PlasmaComponents3.Label {
                    id: caption
                    anchors { top: list.bottom; topMargin: Kirigami.Units.largeSpacing; left: parent.left; right: parent.right }
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideMiddle
                    textFormat: Text.PlainText
                    font.weight: Font.DemiBold
                    text: list.currentItem ? list.currentItem.cap : ""
                }

                Kirigami.PlaceholderMessage {
                    anchors.centerIn: parent
                    width: parent.width - Kirigami.Units.largeSpacing * 2
                    icon.source: "edit-none"
                    text: i18ndc("kwin", "@info:placeholder no entries in the task switcher", "No open windows")
                    visible: list.count === 0
                }

                Keys.onPressed: event => {
                    if (event.key == Qt.Key_Left) list.decrementCurrentIndex();
                    else if (event.key == Qt.Key_Right) list.incrementCurrentIndex();
                    else return;
                    list.currentIndexChanged();
                }
            }

            onSceneGraphError: () => {}
        }
    }
}
