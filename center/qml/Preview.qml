// SPDX-FileCopyrightText: 2026 Sofía Amaro
// SPDX-License-Identifier: GPL-2.0-or-later
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import org.kde.kirigami as Kirigami

// A small desktop with the transparency being chosen, before it is applied.
Item {
    id: root

    property bool light: true
    property string wallpaper
    property var values: [100, 100, 10, 2, 100]      // windows, panel, blur, grain, color
    readonly property color surface: light ? "#f2f2f4" : "#31313a"
    readonly property color ink: light ? "#26262c" : "#eaeaea"

    implicitHeight: Kirigami.Units.gridUnit * 13

    component Glass: Item {
        id: glass

        property real solid: 1
        property real radius: 10

        ShaderEffectSource {
            id: behind
            anchors.fill: parent
            visible: false
            sourceItem: scenery
            sourceRect: Qt.rect(glass.x, glass.y, glass.width, glass.height)
        }
        MultiEffect {
            anchors.fill: parent
            source: behind
            autoPaddingEnabled: false
            blurEnabled: true
            blurMax: 48
            blur: Math.min(1, root.values[2] / 15)
            saturation: root.values[4] / 100 - 1
            maskEnabled: true
            maskSource: shape
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1
        }
        Rectangle {
            id: shape
            anchors.fill: parent
            radius: glass.radius
            visible: false
            layer.enabled: true
        }
        Image {
            // The grain, over the blur and under the color of the surface.
            anchors.fill: parent
            anchors.margins: 1
            source: noise.url
            fillMode: Image.Tile
            opacity: root.values[3] / 14 * 0.5
        }
        Rectangle {
            anchors.fill: parent
            radius: glass.radius
            color: Qt.alpha(root.surface, glass.solid)
            border.width: 1
            border.color: Qt.alpha(root.ink, 0.12)
            Behavior on color {
                ColorAnimation { duration: Kirigami.Units.shortDuration }
            }
        }
    }

    Canvas {
        id: noise
        property string url
        width: 96
        height: 96
        visible: false
        onAvailableChanged: requestPaint()
        onPaint: {
            const c = getContext("2d"), data = c.createImageData(96, 96);
            for (let i = 0; i < data.data.length; i += 4) {
                const v = Math.random() * 255;
                data.data[i] = data.data[i + 1] = data.data[i + 2] = v;
                data.data[i + 3] = 110;
            }
            c.putImageData(data, 0, 0);
            url = toDataURL();
        }
    }

    Item {
        id: screen
        anchors.fill: parent
        layer.enabled: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: screenShape
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1
        }

        Image {
            id: scenery
            anchors.fill: parent
            source: root.wallpaper || magi.wallpapers + (root.light ? "/images" : "/images_dark") + "/1920x1080.jpg"
            sourceSize.width: 960
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
        Glass {
            x: 8
            y: 8
            width: parent.width - 16
            height: 20
            radius: 7
            solid: root.values[1] / 100

            Row {
                anchors.verticalCenter: parent.verticalCenter
                x: 7
                spacing: 5
                Repeater {
                    model: ["#3478f6", "#ff9f0a", "#7b61ff", "#34c759"]
                    Rectangle {
                        required property string modelData
                        width: 10
                        height: 10
                        radius: 3
                        color: modelData
                    }
                }
            }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                x: parent.width - width - 8
                width: 34
                height: 4
                radius: 2
                color: Qt.alpha(root.ink, 0.7)
            }
        }
        Glass {
            id: pane
            x: Math.round((parent.width - width) / 2)
            y: 44
            width: Math.round(parent.width * 0.62)
            height: parent.height - y - 18
            solid: root.values[0] / 100

            Row {
                x: parent.width - width - 10
                y: 9
                spacing: 5
                Repeater {
                    model: ["#f5b324", "#5ac84a", "#ee5a55"]
                    Rectangle {
                        required property string modelData
                        width: 9
                        height: 9
                        radius: 5
                        color: modelData
                    }
                }
            }
            Column {
                x: 14
                y: 32
                spacing: 9
                Repeater {
                    model: [0.42, 0.62, 0.55, 0.3]
                    Rectangle {
                        required property real modelData
                        required property int index
                        width: pane.width * modelData
                        height: index ? 5 : 8
                        radius: height / 2
                        color: Qt.alpha(root.ink, index ? 0.4 : 0.8)
                    }
                }
            }
        }
    }
    Rectangle {
        id: screenShape
        anchors.fill: parent
        radius: 12
        visible: false
        layer.enabled: true
    }
}
