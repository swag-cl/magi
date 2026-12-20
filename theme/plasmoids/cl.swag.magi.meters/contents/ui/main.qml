/*
    SPDX-FileCopyrightText: 2026 Sofía Amaro

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5
import org.kde.kirigami as Kirigami
import org.kde.ksysguard.sensors as Sensors

PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground

    component Reading: Sensors.Sensor { updateRateLimit: 2000 }
    Reading { id: cpu; sensorId: "cpu/all/usage" }
    Reading { id: ram; sensorId: "memory/physical/usedPercent" }
    Reading { id: ramUsed; sensorId: "memory/physical/used" }
    Reading { id: ramTotal; sensorId: "memory/physical/total" }

    Reading { id: temp; sensorId: "cpu/all/averageTemperature" }
    // 35 °C reads as empty and 95 °C as full, so amber peaks near 82 °C and red near 93 °C.
    readonly property real tempScaled: temp.value > 0 ? (temp.value - 35) / 60 * 100 : 0

    P5.DataSource {
        id: launcher
        engine: "executable"
        onNewData: source => disconnectSource(source)
    }

    component Meter: RowLayout {
        id: meter
        required property string label
        required property real value
        // Both the length and the colour derive from this animated value, so they change together without jumps.
        property real fraction: Math.max(0, Math.min(1, (value || 0) / 100))
        Behavior on fraction { NumberAnimation { duration: 900; easing.type: Easing.InOutCubic } }

        function mix(a: color, b: color, t: real): color {
            return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1)
        }
        function smoothStep(x: real, lower: real, upper: real): real {
            const t = Math.max(0, Math.min(1, (x - lower) / (upper - lower)))
            return t * t * (3 - 2 * t)
        }
        // Plain text colour up to 50 %, full amber at 78 %, full red at 96 %.
        readonly property color tint: mix(mix(Kirigami.Theme.textColor, "#f5a623", smoothStep(fraction, 0.50, 0.78)),
                                              "#f44336", smoothStep(fraction, 0.78, 0.96))
        spacing: 6

        Text {
            Layout.preferredWidth: 32
            Layout.preferredHeight: 11
            verticalAlignment: Text.AlignVCenter
            text: meter.label
            color: Kirigami.Theme.textColor
            opacity: 0.78
            font.family: Kirigami.Theme.defaultFont.family
            font.pixelSize: 10
            font.weight: Font.DemiBold
            font.letterSpacing: 0.2
        }
        Rectangle {
            Layout.preferredWidth: 40
            Layout.preferredHeight: 4
            radius: 2
            color: Qt.alpha(Kirigami.Theme.textColor, 0.16)
            Rectangle {
                height: parent.height
                radius: parent.radius
                width: Math.max(height, parent.width * meter.fraction)
                color: meter.tint
                opacity: 0.9
            }
        }
    }

    fullRepresentation: PlasmaCore.ToolTipArea {
        id: area
        Layout.minimumWidth: column.implicitWidth + 20
        Layout.preferredWidth: Layout.minimumWidth
        Layout.maximumWidth: Layout.minimumWidth
        mainText: i18n("CPU %1 %  ·  RAM %2 %  ·  %3 °C", Math.round(cpu.value || 0), Math.round(ram.value || 0), Math.round(temp.value || 0))
        subText: i18n("%1 of %2 in use", ramUsed.formattedValue, ramTotal.formattedValue)

        Rectangle {   // same pill as the virtual desktop pager, shown only on hover
            anchors.fill: parent
            anchors.topMargin: 1; anchors.bottomMargin: 1
            radius: 8
            color: Qt.alpha(Kirigami.Theme.textColor, 0.08)
            opacity: mouseArea.containsMouse ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 150 } }
        }
        ColumnLayout {
            id: column
            anchors.centerIn: parent
            spacing: 1
            Meter { label: i18nc("@label short meter name", "CPU"); value: cpu.value || 0 }
            Meter { label: i18nc("@label short meter name", "RAM"); value: ram.value || 0 }
            Meter { label: i18nc("@label short meter name for temperature", "TEMP"); value: root.tempScaled }
        }
        MouseArea {
            id: mouseArea
            anchors.fill: parent
            hoverEnabled: true
            onClicked: launcher.connectSource("plasma-systemmonitor")
        }
    }
}
