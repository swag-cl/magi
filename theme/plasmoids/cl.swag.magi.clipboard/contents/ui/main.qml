/*
    SPDX-FileCopyrightText: 2026 Sofía Amaro

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.clipboard as Private
import "kinds.js" as Kinds

// Another window for the history that Plasma already keeps: same data, same shortcuts.
PlasmoidItem {
    id: root
    property var entries: []
    property var seen: ({}) // when each entry was copied, known only for those copied since login
    property bool settled: false
    readonly property alias history: history

    function gather() {
        const list = [], times = {};
        for (let i = 0; i < reader.count; i++) {
            const o = reader.objectAt(i); if (!o) continue;
            if (seen[o.uuid]) times[o.uuid] = seen[o.uuid]; else if (settled) times[o.uuid] = new Date();
            list.push({ uuid: o.uuid, type: o.type, text: o.display, starred: o.starred, image: o.type === 4 ? o.decoration : "", size: o.imageSize, info: o.info, time: times[o.uuid] || null });
        }
        seen = times; entries = list;
    }
    function find(uuid) { for (let i = 0; i < reader.count; i++) { const o = reader.objectAt(i); if (o && o.uuid === uuid) return o } return null }
    function copy(uuid) { history.moveToTop(uuid); root.expanded = false }
    function star(uuid) { const o = find(uuid); if (o) o.model.starred = !o.starred }
    function edit(uuid, text) { const o = find(uuid); if (o) { o.model.display = text; history.moveToTop(uuid) } }
    function clear() { for (const e of entries.filter(e => !e.starred)) history.remove(e.uuid) }

    Private.HistoryModel { id: history; onCountChanged: Qt.callLater(root.gather) }
    Instantiator {
        id: reader
        model: history
        delegate: QtObject {
            required property var model
            required property string uuid
            required property int type
            required property string display
            required property var decoration
            required property size imageSize
            required property bool starred
            readonly property var info: Kinds.read(display, type)
            onStarredChanged: Qt.callLater(root.gather)
            onDisplayChanged: Qt.callLater(root.gather)
        }
        onObjectAdded: Qt.callLater(root.gather)
        onObjectRemoved: Qt.callLater(root.gather)
    }
    Connections { target: history; function onRowsMoved() { Qt.callLater(root.gather) } function onCurrentTextChanged() { Qt.callLater(root.gather) } }
    Timer { running: true; interval: 3000; onTriggered: root.settled = true }
    Private.KlipperInterface { id: klipper }

    Plasmoid.icon: "klipper-symbolic"
    Plasmoid.title: i18n("Clipboard")
    Plasmoid.status: entries.length ? PlasmaCore.Types.ActiveStatus : PlasmaCore.Types.PassiveStatus
    Plasmoid.contextualActions: [
        PlasmaCore.Action { text: i18n("Clipboard settings…"); icon.name: "configure"; onTriggered: klipper.configure() }
    ]
    toolTipMainText: i18n("Clipboard")
    toolTipSubText: !entries.length ? i18n("Nothing copied yet") : entries[0].type === 4 ? i18n("Picture") : entries[0].info.title.slice(0, 80)
    onExpandedChanged: if (root.expanded) fullRepresentationItem?.open()

    compactRepresentation: MouseArea {
        id: compact
        property bool was
        Layout.minimumWidth: 30; Layout.maximumWidth: 30
        hoverEnabled: true; onPressed: was = root.expanded; onClicked: root.expanded = !was
        Accessible.role: Accessible.Button; Accessible.name: root.toolTipMainText; Accessible.onPressAction: root.expanded = !root.expanded
        Kirigami.Icon { width: 22; height: 22; anchors.centerIn: parent; source: Plasmoid.icon; active: compact.containsMouse }
    }
    fullRepresentation: History {
        app: root
        Layout.minimumWidth: 440; Layout.preferredWidth: 480; Layout.minimumHeight: 480; Layout.preferredHeight: 620; Layout.maximumWidth: 900; Layout.maximumHeight: 1000
    }
}
