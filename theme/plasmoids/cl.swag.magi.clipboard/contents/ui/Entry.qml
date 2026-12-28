/*
    SPDX-FileCopyrightText: 2026 Sofía Amaro

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// One thing that was copied.
Item {
    id: e
    required property var modelData
    required property int index
    required property var host
    readonly property var info: modelData.info
    readonly property bool picture: info.kind === "picture"
    readonly property bool current: ListView.isCurrentItem
    readonly property bool active: current || over.hovered
    readonly property bool shown: host.revealed === modelData.uuid
    readonly property bool long: (info.kind === "text" || info.kind === "code") && (info.lines > 1 || info.chars > 60)
    readonly property bool open: host.opened === modelData.uuid
    width: ListView.view.width; height: card.y + card.height
    Accessible.role: Accessible.ListItem; Accessible.name: picture ? i18n("Picture") : info.title

    Label { visible: text.length > 0; x: 4; y: 4; text: e.modelData.heading; font { pixelSize: 12; weight: Font.DemiBold } opacity: 0.8 }
    Rectangle {
        id: card
        y: e.modelData.heading ? 26 : 0; width: parent.width; height: body.implicitHeight + 16; radius: 12
        color: Qt.alpha(Kirigami.Theme.textColor, e.current ? 0.14 : over.hovered ? 0.09 : 0.045)
        HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: e.host.app.copy(e.modelData.uuid) }

        ColumnLayout {
            id: body
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
            spacing: 8
            RowLayout {
                spacing: 11
                Rectangle {
                    Layout.preferredWidth: e.picture ? 104 : 38; Layout.preferredHeight: e.picture ? 64 : 38; radius: 9; clip: true
                    color: e.info.kind === "color" ? e.info.color : Qt.alpha(Kirigami.Theme.textColor, 0.09)
                    border { width: e.info.kind === "color" ? 1 : 0; color: Qt.alpha(Kirigami.Theme.textColor, 0.3) }
                    Symbol { anchors.centerIn: parent; visible: !e.picture && e.info.kind !== "color"; name: visible ? e.info.kind : "" }
                    Kirigami.ShadowedImage { anchors.fill: parent; visible: e.picture; radius: 9; color: "transparent"; source: e.picture ? e.modelData.image : ""; fillMode: Image.PreserveAspectCrop; sourceSize.height: 128 }
                }
                ColumnLayout {
                    spacing: 1
                    Label { Layout.fillWidth: true; text: e.picture ? i18n("Picture") : e.shown ? e.modelData.text.trim() : e.info.title; font { pixelSize: 14; weight: Font.Medium; family: e.info.kind === "code" ? "monospace" : Kirigami.Theme.defaultFont.family } maximumLineCount: e.shown ? 6 : 1; wrapMode: e.shown ? Text.WrapAnywhere : Text.NoWrap }
                    Label { Layout.fillWidth: true; visible: text.length > 0; font.pixelSize: 12; opacity: 0.75; elide: e.info.kind === "file" ? Text.ElideMiddle : Text.ElideRight; text: e.host.describe(e.modelData) }
                }
                RowLayout {
                    spacing: 0; Layout.fillWidth: false
                    Glyph { visible: e.info.kind === "key"; glyph: e.shown ? "eye-off" : "eye"; hint: e.shown ? i18n("Hide") : i18n("Show"); onClicked: e.host.revealed = e.shown ? "" : e.modelData.uuid }
                    Glyph { visible: e.long && e.active; glyph: e.open ? "up" : "down"; hint: e.open ? i18n("Show less") : i18n("Show all the text"); onClicked: e.host.opened = e.open ? "" : e.modelData.uuid }
                    Glyph { visible: e.active && !!e.host.target(e.modelData); glyph: "open"; hint: i18n("Open"); onClicked: e.host.launch(e.modelData) }
                    Glyph { visible: e.active && !e.picture && e.info.kind !== "key" && e.info.kind !== "file" && e.modelData.text.length < 1200; glyph: "qr"; hint: i18n("Show as a QR code"); onClicked: e.host.show("qr", e.modelData) }
                    Glyph { visible: e.active && e.modelData.type === 2 && e.info.kind !== "key"; glyph: "edit"; hint: i18n("Edit"); onClicked: e.host.show("edit", e.modelData) }
                    Glyph { visible: e.active || e.info.kind === "key"; glyph: "trash"; hint: i18n("Delete"); onClicked: e.host.app.history.remove(e.modelData.uuid) }
                    Glyph { visible: e.active || e.modelData.starred; glyph: e.modelData.starred ? "star" : "star-empty"; hint: e.modelData.starred ? i18n("Unpin") : i18n("Pin"); onClicked: e.host.app.star(e.modelData.uuid) }
                }
            }
            Label {
                visible: e.open; Layout.fillWidth: true; Layout.leftMargin: 49; Layout.rightMargin: 8; Layout.bottomMargin: 4
                text: e.open ? e.modelData.text.trim().slice(0, 4000) : ""; wrapMode: Text.Wrap; maximumLineCount: 16; font.family: e.info.kind === "code" ? "monospace" : Kirigami.Theme.defaultFont.family
            }
        }
    }
}
