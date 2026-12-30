// SPDX-FileCopyrightText: 2026 Sofía Amaro
// SPDX-License-Identifier: GPL-2.0-or-later
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

QQC2.ApplicationWindow {
    id: window

    property string page: "appearance"
    readonly property int wrong: (magi.state.checks ?? []).filter(check => !check.ok).length

    visible: true
    width: Kirigami.Units.gridUnit * 34
    height: Kirigami.Units.gridUnit * 35
    minimumWidth: Kirigami.Units.gridUnit * 27
    minimumHeight: Kirigami.Units.gridUnit * 20
    title: "Magi"
    color: Kirigami.Theme.backgroundColor

    // Something may have changed outside.
    onActiveChanged: {
        if (active && !magi.busy) {
            magi.refresh();
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: Kirigami.Units.largeSpacing
        spacing: Kirigami.Units.largeSpacing * 1.5

        Segments {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: Kirigami.Units.gridUnit * 20
            value: window.page
            options: [
                { value: "appearance", text: magi.tr("Appearance") },
                { value: "apps", text: magi.tr("Apps") },
                { value: "checks", text: window.wrong ? magi.tr("System") + " · " + window.wrong : magi.tr("System") },
            ]
            onChosen: value => window.page = value
        }

        QQC2.ScrollView {
            id: scroll
            Layout.fillWidth: true
            Layout.fillHeight: true
            QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

            contentItem: Flickable {
                contentHeight: loader.height + Kirigami.Units.gridUnit
                clip: true

                Loader {
                    id: loader
                    x: Kirigami.Units.gridUnit * 1.5
                    width: parent.width - x * 2
                    active: magi.state.appearance !== undefined
                    source: ({ appearance: "Appearance.qml", apps: "Apps.qml", checks: "Checks.qml" })[window.page]
                    onLoaded: appear.restart()
                    NumberAnimation on opacity {
                        id: appear
                        from: 0
                        to: 1
                        duration: Kirigami.Units.longDuration
                    }
                }
            }
        }
    }
}
