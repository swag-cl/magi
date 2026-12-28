/*
    SPDX-FileCopyrightText: 2014 Vishesh Handa <me@vhanda.in>
    SPDX-FileCopyrightText: 2026 Sofía Amaro

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.milou as Milou
import org.kde.plasma.components as PlasmaComponents3

// One result, in two lines. Keeps the interface of
// Milou's own delegate, which is what the list calls for the keyboard.
Item {
    id: row
    required property int index
    required property var model
    property var actions: model.actions ?? []
    property int activeAction: -1
    property bool down: tap.pressed
    property string displayText: String(model.display ?? "")
    readonly property bool isCurrent: ListView.isCurrentItem
    readonly property bool lines: model.multiLine === true
    readonly property string subtext: String(model.subtext || "")

    width: ListView.view?.width ?? 0
    height: body.height
    Accessible.role: Accessible.ListItem
    Accessible.name: displayText
    Accessible.description: [subtext, ListView.section].filter(x => x).join(", ")
    onIsCurrentChanged: if (!isCurrent) activeAction = -1

    function activateNextAction() { if (activeAction >= buttons.count - 1) return false; ++activeAction; return true }
    function activatePreviousAction() { if (activeAction < 0) return false; --activeAction; return true }
    function activateLastAction() { activeAction = buttons.count - 1 }

    Rectangle {
        id: body
        width: parent.width; height: Math.max(row.subtext ? 50 : 42, texts.implicitHeight + 14); radius: 10
        color: Qt.alpha(Kirigami.Theme.textColor, row.down ? 0.2 : row.isCurrent ? 0.13 : 0)

        HoverHandler { id: hover; onHoveredChanged: if (hovered) row.ListView.view.currentIndex = row.index }
        TapHandler { id: tap; onTapped: { row.ListView.view.currentIndex = row.index; row.activeAction = -1; row.ListView.view.runCurrentIndex() } }
        DragHandler {
            target: null
            onActiveChanged: if (active) icon.grabToImage(result => {
                const data = row.ListView.view.model.getMimeData?.(row.ListView.view.model.index(row.index, 0));
                if (!data) return;
                drag.Drag.imageSource = result.url; drag.Drag.mimeData = Milou.MouseHelper.generateMimeDataMap(data); drag.Drag.active = active;
            }); else drag.Drag.active = false
        }
        Item { id: drag; Drag.dragType: Drag.Automatic; Drag.supportedActions: Qt.CopyAction | Qt.LinkAction; Drag.onDragFinished: { Drag.mimeData = {}; Drag.imageSource = "" } }

        RowLayout {
            anchors { fill: parent; leftMargin: 12; rightMargin: 8 }
            spacing: 12
            Kirigami.Icon { id: icon; Layout.preferredWidth: 30; Layout.preferredHeight: 30; source: row.model.decoration ?? "view-history"; animated: false }
            ColumnLayout {
                id: texts
                spacing: 0
                PlasmaComponents3.Label {
                    Layout.fillWidth: true
                    text: row.displayText; textFormat: row.lines ? Text.StyledText : Text.PlainText
                    wrapMode: row.lines ? Text.WordWrap : Text.NoWrap; maximumLineCount: row.lines ? 12 : 1; elide: row.lines ? Text.ElideNone : Text.ElideMiddle
                    font { pixelSize: 15; weight: Font.Medium; features: ({ "tnum": 1 }) }
                }
                PlasmaComponents3.Label {
                    Layout.fillWidth: true; visible: row.subtext.length > 0
                    text: row.subtext; textFormat: Text.PlainText; elide: Text.ElideMiddle; opacity: 0.75
                    font { pixelSize: 12; features: ({ "tnum": 1 }) }
                }
            }
            Row {
                visible: row.isCurrent && buttons.count > 0
                Repeater {
                    id: buttons
                    model: row.actions
                    Glyph {
                        required property var modelData
                        required property int index
                        glyph: String(modelData.iconSource || modelData.iconName || ""); plain: glyph.endsWith("-symbolic"); on: row.activeAction === index
                        text: index === 0 ? i18ndc("milou", "placeholder is action e.g. run in terminal, in parenthesis is shortcut", "%1 (Shift+Return)", modelData.text || "") : modelData.text || ""
                        onClicked: row.ListView.view.runAction(index)
                    }
                }
            }
        }
    }
}
