/*
    SPDX-FileCopyrightText: 2026 Sofía Amaro

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import org.kde.prison as Prison
import "kinds.js" as Kinds

Item {
    id: page
    required property var app
    property string group
    property string over // what covers the list: "", "qr", "edit" or "clear"
    property var subject: null
    property string revealed
    property string opened
    readonly property string sought: field.text.trim().toLowerCase()
    readonly property var matching: app.entries.filter(e => !sought || (e.info.kind === "key" ? i18n("Hidden key") : e.type === 4 ? i18n("Picture") : e.text).toLowerCase().includes(sought))
    readonly property var visibleEntries: {
        const list = matching.filter(e => group === "starred" ? e.starred : Kinds.inGroup(e.info.kind, group));
        const top = list.filter(e => e.starred), rest = list.filter(e => !e.starred), named = group !== "starred" && top.length > 0;
        return top.concat(rest).map((e, i) => Object.assign({ heading: !named ? "" : i === 0 ? i18n("Pinned") : i === top.length ? i18n("Recent") : "" }, e));
    }
    readonly property int pinned: app.entries.filter(e => e.starred).length

    function amount(g) { return g === "starred" ? matching.filter(e => e.starred).length : matching.filter(e => Kinds.inGroup(e.info.kind, g)).length }
    function open() { over = ""; group = ""; revealed = ""; opened = ""; field.clear(); list.currentIndex = 0; list.positionViewAtBeginning(); field.forceActiveFocus() }
    function show(what, entry) { subject = entry; over = what; if (what === "edit") { editor.text = entry.text; editor.forceActiveFocus(); editor.cursorPosition = editor.length } }
    function back() { over = ""; field.forceActiveFocus() }
    function describe(e) {
        const i = e.info, when = e.time ? " · " + e.time.toLocaleTimeString(Qt.locale(), "HH:mm") : "";
        switch (i.kind) {
            case "picture": return e.size.width + " × " + e.size.height + when;
            case "link": return (i.detail || i18n("Link")) + when;
            case "key": return i18n("Hidden key") + when;
            case "at": return i18n("Email address") + when;
            case "color": return i18n("Color") + when;
            case "file": return (i.count > 1 ? i18np("%1 file", "%1 files", i.count) + " · " : "") + i.detail + when;
        }
        const what = i.kind === "code" ? i18n("Code") : i18n("Text");
        return what + (i.lines > 1 ? " · " + i18np("%1 line", "%1 lines", i.lines) : i.chars > 60 ? " · " + i18np("%1 character", "%1 characters", i.chars) : "") + when;
    }
    function target(e) { const i = e.info; return i.kind === "link" || i.kind === "at" ? i.url : i.kind === "file" ? i.url || (i.path.startsWith("/") ? "file://" + encodeURI(i.path) : "") : i.kind === "picture" ? e.image : "" }
    function launch(e) { Qt.openUrlExternally(target(e)); app.expanded = false }
    onVisibleEntriesChanged: if (list.currentIndex >= visibleEntries.length || list.currentIndex < 0) list.currentIndex = visibleEntries.length ? 0 : -1

    Keys.onPressed: e => {
        e.accepted = true;
        const at = visibleEntries[list.currentIndex];
        if (e.key === Qt.Key_Escape && over) back();
        else if (e.key === Qt.Key_Escape && field.text) field.clear();
        else if (over) e.accepted = false;
        else if (e.key === Qt.Key_Down) list.incrementCurrentIndex();
        else if (e.key === Qt.Key_Up) list.decrementCurrentIndex();
        else if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && at) app.copy(at.uuid);
        else if (e.key === Qt.Key_Delete && at && (!field.text || e.modifiers & Qt.ShiftModifier)) app.history.remove(at.uuid);
        else if (e.modifiers & Qt.ControlModifier && e.key >= Qt.Key_1 && e.key <= Qt.Key_9) { const n = visibleEntries[e.key - Qt.Key_1]; if (n) app.copy(n.uuid) }
        else e.accepted = false;
    }

    ColumnLayout {
        anchors { fill: parent; margins: 10 }
        visible: !page.over; spacing: 10
        RowLayout {
            spacing: 6
            PC.TextField {
                id: field
                Layout.fillWidth: true; Layout.preferredHeight: 36; leftPadding: 36; focus: true
                placeholderText: i18n("Search what you copied"); Accessible.name: placeholderText
                Keys.priority: Keys.BeforeItem; Keys.forwardTo: [page]
                onTextChanged: list.currentIndex = page.visibleEntries.length ? 0 : -1
                Symbol { name: "search"; size: 17; opacity: 0.8; anchors { left: parent.left; leftMargin: 11; verticalCenter: parent.verticalCenter } }
            }
            Glyph { glyph: "trash"; hint: i18n("Clear the history"); enabled: page.app.entries.length > page.pinned; onClicked: page.over = "clear" }
        }
        Flow {
            Layout.fillWidth: true; spacing: 6
            Repeater {
                model: [["", i18n("All")], ["text", i18n("Text")], ["link", i18n("Links")], ["picture", i18n("Pictures")], ["code", i18n("Code")], ["file", i18n("Files")], ["starred", i18n("Pinned")]]
                Chip { required property var modelData; text: modelData[1]; glyph: modelData[0] === "starred" ? "star" : ""; amount: page.amount(modelData[0]); on: page.group === modelData[0]; visible: !modelData[0] || amount > 0 || on; onClicked: { page.group = modelData[0]; list.currentIndex = 0; list.positionViewAtBeginning(); field.forceActiveFocus() } }
            }
        }
        Item {
            Layout.fillWidth: true; Layout.fillHeight: true
            PC.ScrollView {
                anchors.fill: parent; visible: page.group !== "picture" && page.visibleEntries.length > 0
                PC.ScrollBar.horizontal.policy: PC.ScrollBar.AlwaysOff
                ListView {
                    id: list
                    clip: true; spacing: 6; model: page.visibleEntries; reuseItems: false; highlightMoveDuration: 0; keyNavigationEnabled: false
                    delegate: Entry { host: page }
                }
            }
            PC.ScrollView {
                anchors.fill: parent; visible: page.group === "picture" && page.visibleEntries.length > 0
                PC.ScrollBar.horizontal.policy: PC.ScrollBar.AlwaysOff
                GridView {
                    id: grid
                    clip: true; model: page.group === "picture" ? page.visibleEntries : []
                    cellWidth: Math.floor(width / Math.max(2, Math.floor(width / 220))); cellHeight: Math.round(cellWidth * 0.68)
                    delegate: Item {
                        id: cell
                        required property var modelData
                        required property int index
                        width: grid.cellWidth; height: grid.cellHeight
                        Rectangle {
                            anchors { fill: parent; margins: 3 }
                            radius: 12; color: Qt.alpha(Kirigami.Theme.textColor, 0.06); border { width: overCell.hovered || list.currentIndex === cell.index ? 2 : 0; color: Kirigami.Theme.textColor }
                            HoverHandler { id: overCell; cursorShape: Qt.PointingHandCursor }
                            TapHandler { onTapped: page.app.copy(cell.modelData.uuid) }
                            Kirigami.ShadowedImage { anchors { fill: parent; margins: 3 } radius: 10; color: "transparent"; source: cell.modelData.image; fillMode: Image.PreserveAspectCrop; sourceSize.width: 480 }
                            Rectangle {
                                visible: overCell.hovered || cell.modelData.starred; anchors { right: parent.right; top: parent.top; margins: 7 }
                                width: tools.width; height: 34; radius: 9; color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.92)
                                Row { id: tools
                                    Glyph { visible: overCell.hovered; glyph: "open"; hint: i18n("Open"); onClicked: page.launch(cell.modelData) }
                                    Glyph { visible: overCell.hovered; glyph: "trash"; hint: i18n("Delete"); onClicked: page.app.history.remove(cell.modelData.uuid) }
                                    Glyph { glyph: cell.modelData.starred ? "star" : "star-empty"; hint: cell.modelData.starred ? i18n("Unpin") : i18n("Pin"); onClicked: page.app.star(cell.modelData.uuid) } }
                            }
                            Rectangle { anchors { left: parent.left; bottom: parent.bottom; margins: 7 } width: caption.implicitWidth + 14; height: 22; radius: 7; color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.92)
                                Label { id: caption; anchors.centerIn: parent; font.pixelSize: 12; text: page.describe(cell.modelData) } }
                        }
                    }
                }
            }
            ColumnLayout {
                anchors.centerIn: parent; visible: page.visibleEntries.length === 0; spacing: 8; width: parent.width - 40
                Symbol { Layout.alignment: Qt.AlignHCenter; name: "search"; size: 32; opacity: 0.6; visible: page.sought.length > 0 }
                Label { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; font.pixelSize: 14; text: page.sought ? i18n("Nothing copied matches “%1”", field.text.trim()) : i18n("What you copy will appear here") }
            }
        }
        Label { Layout.fillWidth: true; visible: page.visibleEntries.length > 0; font.pixelSize: 11; opacity: 0.7; text: i18n("Enter copies · Ctrl+1 to 9 copies by position · Del deletes") }
    }

    ColumnLayout { // a page over the list
        anchors { fill: parent; margins: 14 }
        visible: page.over.length > 0; spacing: 14
        RowLayout {
            visible: page.over !== "clear"; spacing: 8
            Glyph { glyph: "left"; hint: i18n("Back"); onClicked: page.back() }
            Label { Layout.fillWidth: true; font { pixelSize: 16; weight: Font.DemiBold } text: page.over === "qr" ? i18n("QR code") : i18n("Edit") }
        }
        Rectangle {
            visible: page.over === "qr"; Layout.fillWidth: true; Layout.fillHeight: true; radius: 14; color: "white"
            Prison.Barcode { id: code; anchors { fill: parent; margins: 24 } barcodeType: Prison.Barcode.QRCode; content: page.over === "qr" ? page.subject.text.trim() : ""; foregroundColor: "black"; backgroundColor: "white" }
        }
        Label { visible: page.over === "qr"; Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: page.subject ? page.subject.info.title : "" }
        PC.ScrollView { visible: page.over === "edit"; Layout.fillWidth: true; Layout.fillHeight: true; PC.TextArea { id: editor; wrapMode: TextEdit.Wrap; textFormat: TextEdit.PlainText; Accessible.name: i18n("Edit") } }
        RowLayout {
            visible: page.over === "edit"; Layout.alignment: Qt.AlignRight; spacing: 8
            PC.Button { text: i18n("Cancel"); onClicked: page.back() }
            PC.Button { text: i18n("Save and copy"); enabled: editor.length > 0; onClicked: { page.app.edit(page.subject.uuid, editor.text); page.back() } }
        }
        Item { visible: page.over === "clear"; Layout.fillHeight: true }
        Label { visible: page.over === "clear"; Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; font { pixelSize: 16; weight: Font.DemiBold } text: i18np("Delete %1 entry?", "Delete %1 entries?", page.app.entries.length - page.pinned) }
        Label { visible: page.over === "clear"; Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; text: page.pinned ? i18n("The pinned ones are kept. This cannot be undone.") : i18n("This cannot be undone.") }
        RowLayout {
            visible: page.over === "clear"; Layout.alignment: Qt.AlignHCenter; spacing: 8
            PC.Button { text: i18n("Cancel"); onClicked: page.back() }
            PC.Button { text: i18n("Delete"); onClicked: { page.app.clear(); page.back() } }
        }
        Item { visible: page.over === "clear"; Layout.fillHeight: true }
    }
}
