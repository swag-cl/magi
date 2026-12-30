// SPDX-FileCopyrightText: 2026 Sofía Amaro
// SPDX-License-Identifier: GPL-2.0-or-later
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// One value: its name, a slider and the number.
RowLayout {
    id: root

    property string text
    property int value
    property int from: 0
    property int to: 100
    property string unit
    signal moved(int value)
    signal released(int value)

    spacing: Kirigami.Units.largeSpacing

    QQC2.Label {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 6
        text: root.text
        elide: Text.ElideRight
        opacity: 0.75
    }
    QQC2.Slider {
        id: slider
        Layout.fillWidth: true
        from: root.from
        to: root.to
        value: root.value
        Accessible.name: root.text
        onMoved: {
            root.moved(Math.round(value));
            if (!pressed) {
                root.released(Math.round(value));    // keyboard or wheel
            }
        }
        onPressedChanged: {
            if (!pressed) {
                root.released(Math.round(value));
                value = Qt.binding(() => root.value);
            }
        }
    }
    QQC2.Label {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 2.6
        horizontalAlignment: Text.AlignRight
        text: Math.round(slider.value) + root.unit
        font.features: ({ "tnum": 1 })
        opacity: 0.75
    }
}
