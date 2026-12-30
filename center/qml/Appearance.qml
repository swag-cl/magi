// SPDX-FileCopyrightText: 2026 Sofía Amaro
// SPDX-License-Identifier: GPL-2.0-or-later
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// Tone, transparency and margins. The preview follows at once; the desktop, with Apply.
ColumnLayout {
    id: root

    readonly property var saved: magi.state.appearance ?? null
    property string level: "solid"
    property var values: [100, 100, 10, 2, 100]
    readonly property bool edited: saved !== null && String(values) !== String(saved.values)

    function reset(): void {
        if (saved) {
            level = saved.level;
            values = saved.values;
        }
    }
    function change(index: int, value: int): void {
        const next = values.slice();
        next[index] = value;
        values = next;
        level = "custom";
    }
    onSavedChanged: reset()

    spacing: Kirigami.Units.largeSpacing * 1.5

    Preview {
        Layout.fillWidth: true
        light: root.saved?.light ?? true
        wallpaper: root.saved?.wallpaper ?? ""
        values: root.values

        QQC2.Button {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: Kirigami.Units.largeSpacing
            visible: opacity > 0
            opacity: root.edited ? 1 : 0
            text: magi.tr("Apply")
            contentItem: QQC2.Label {
                text: magi.tr("Apply")
                color: "white"
                font.weight: Font.DemiBold
                verticalAlignment: Text.AlignVCenter
                leftPadding: Kirigami.Units.largeSpacing
                rightPadding: Kirigami.Units.largeSpacing
            }
            background: Rectangle {
                implicitHeight: Kirigami.Units.gridUnit * 1.7
                radius: height / 2
                color: Kirigami.Theme.focusColor
            }
            enabled: !magi.busy
            onClicked: magi.run(root.level === "custom" ? ["glass", "custom", ...root.values] : ["glass", root.level])
            QQC2.ToolTip.text: magi.tr("The panel restarts for a moment")
            QQC2.ToolTip.visible: hovered
            QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
            Behavior on opacity {
                NumberAnimation { duration: Kirigami.Units.shortDuration }
            }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 0

        Segments {
            Layout.fillWidth: true
            value: root.level
            options: [
                { value: "solid", text: magi.tr("Solid") },
                { value: "whisper", text: magi.tr("Whisper") },
                { value: "frost", text: magi.tr("Frost") },
                { value: "glass", text: magi.tr("Glass") },
                { value: "custom", text: magi.tr("Custom") },
            ]
            onChosen: value => {
                root.level = value;
                if (value !== "custom") {
                    root.values = root.saved.levels[value];
                }
            }
        }
        Reveal {
            Layout.fillWidth: true
            open: root.level === "custom"

            ColumnLayout {
                width: parent.width
                spacing: Kirigami.Units.smallSpacing
                Item {
                    implicitHeight: Kirigami.Units.smallSpacing
                }
                Repeater {
                    model: [
                        { text: magi.tr("Windows"), from: 30, to: 100, unit: " %" },
                        { text: magi.tr("Panel"), from: 30, to: 100, unit: " %" },
                        { text: magi.tr("Blur"), from: 1, to: 15, unit: "" },
                        { text: magi.tr("Grain"), from: 0, to: 14, unit: "" },
                        { text: magi.tr("Color"), from: 50, to: 200, unit: " %" },
                    ]
                    Value {
                        required property var modelData
                        required property int index
                        Layout.fillWidth: true
                        text: modelData.text
                        from: modelData.from
                        to: modelData.to
                        unit: modelData.unit
                        value: root.values[index]
                        onMoved: value => root.change(index, value)
                    }
                }
            }
        }
    }

    Kirigami.Separator {
        Layout.fillWidth: true
        opacity: 0.5
    }

    RowLayout {
        Layout.fillWidth: true
        QQC2.Label {
            Layout.fillWidth: true
            text: magi.tr("Tone")
        }
        Segments {
            value: root.saved?.tone
            enabled: !magi.busy
            options: [
                { value: "light", text: magi.tr("Light") },
                { value: "dark", text: magi.tr("Dark") },
                { value: "auto", text: magi.tr("By time of day") },
            ]
            onChosen: value => magi.run(["tone", value])
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        visible: root.saved?.margins ?? false
        spacing: Kirigami.Units.smallSpacing

        RowLayout {
            Layout.fillWidth: true
            QQC2.Label {
                Layout.fillWidth: true
                text: magi.tr("Space around maximized windows")
            }
            QQC2.Switch {
                checked: root.saved?.maximized ?? true
                Accessible.name: magi.tr("Space around maximized windows")
                onToggled: magi.run(["margins", root.saved.gap, checked ? "yes" : "no"])
            }
        }
        Value {
            Layout.fillWidth: true
            text: magi.tr("Margin")
            from: 0
            to: 32
            unit: " px"
            value: root.saved?.gap ?? 8
            onReleased: value => {
                if (value !== root.saved.gap) {
                    magi.run(["margins", value, root.saved.maximized ? "yes" : "no"]);
                }
            }
        }
    }
}
