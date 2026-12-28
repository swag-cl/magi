/*
    SPDX-FileCopyrightText: 2026 Sofía Amaro

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import org.kde.plasma.workspace.dbus as DBus

PlasmoidItem {
    id: root
    function search() { DBus.SessionBus.asyncCall({ service: "org.kde.krunner", path: "/App", iface: "org.kde.krunner.App", member: "toggleDisplay", arguments: [], signature: "" }) }
    Plasmoid.icon: "search-symbolic"
    Plasmoid.onActivated: search()
    toolTipMainText: Plasmoid.metaData.name
    preferredRepresentation: fullRepresentation
    fullRepresentation: MouseArea {
        id: button
        Layout.minimumWidth: 34; Layout.maximumWidth: 34
        hoverEnabled: true; onClicked: root.search()
        Accessible.role: Accessible.Button; Accessible.name: Plasmoid.metaData.name; Accessible.onPressAction: root.search()
        Kirigami.Icon { width: 22; height: 22; anchors.centerIn: parent; source: Plasmoid.icon; active: button.containsMouse }
    }
}
