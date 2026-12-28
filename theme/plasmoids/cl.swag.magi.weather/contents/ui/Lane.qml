/*
    SPDX-FileCopyrightText: 2026 Sofía Amaro

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import org.kde.kirigami as Kirigami
import "weather.js" as Weather

// One measure across the hours of a day. The lanes share the time axis and the cursor.
Item {
    id: lane
    property string title
    property string reading           // value at the cursor
    property string note              // second value at the cursor, fainter
    property var values: []           // main series
    property var second: []           // fainter companion on the same scale
    property bool bars: false
    property color tint: Kirigami.Theme.textColor
    property real floor: NaN          // fixed lower end of the axis
    property real least: 5            // smallest range worth showing
    property int count: 3
    property real mark: NaN           // reference line
    property string markLabel
    property int cursor: -1
    property real now: -1             // position of the current time, in hours
    property var directions: []       // wind direction arrows
    readonly property color ink: Kirigami.Theme.textColor
    readonly property int gutter: 46
    readonly property int head: 24
    readonly property var all: values.concat(second).concat(isNaN(mark) ? [] : [mark]).filter(x => x !== null && !isNaN(x))
    readonly property var ticks: all.length ? Weather.axis(isNaN(floor) ? Math.min(...all) : floor, Math.max(...all), count, least) : [0, 1]
    readonly property real slot: (width - gutter) / Math.max(1, values.length - (bars ? 0 : 1))
    readonly property real plot: height - head - (directions.length ? 20 : 4)

    function px(i) { return gutter + (bars ? (i + 0.5) : i) * slot }
    function py(v) { return head + plot * (1 - (v - ticks[0]) / (ticks[ticks.length - 1] - ticks[0])) }

    Row {
        x: lane.gutter; spacing: 8
        Label { text: lane.title; font.weight: Font.DemiBold }
        Label { text: lane.reading; font.features: ({ "tnum": 1 }) }
        Label { text: lane.note; opacity: 0.7; font.features: ({ "tnum": 1 }) }
    }
    Repeater {
        model: lane.ticks
        Item {
            id: tick
            required property var modelData
            y: lane.py(modelData); width: lane.width
            Label { width: lane.gutter - 8; horizontalAlignment: Text.AlignRight; anchors.verticalCenter: parent.top; font.pixelSize: 11; opacity: 0.65; text: Number(tick.modelData).toLocaleString(Qt.locale(), "f", tick.modelData % 1 ? 1 : 0); font.features: ({ "tnum": 1 }) }
            Rectangle { x: lane.gutter; width: parent.width - x; height: 1; color: Qt.alpha(lane.ink, 0.1) }
        }
    }
    Canvas {
        id: canvas
        anchors.fill: parent
        renderStrategy: Canvas.Cooperative
        readonly property var watch: [lane.values, lane.second, lane.ticks, lane.tint, lane.mark, lane.ink, width, height]
        onWatchChanged: requestPaint()
        function trace(c, v) {
            let open = false; c.beginPath();
            v.forEach((y, i) => { if (y === null || isNaN(y)) { open = false; return } if (open) c.lineTo(lane.px(i), lane.py(y)); else c.moveTo(lane.px(i), lane.py(y)); open = true });
        }
        onPaint: {
            const c = getContext("2d"); c.reset(); c.lineJoin = "round"; c.lineCap = "round";
            const base = lane.head + lane.plot;
            if (!isNaN(lane.mark)) { // reference line
                c.strokeStyle = Qt.alpha(lane.ink, 0.6); c.lineWidth = 1.5; c.beginPath();
                for (let x = lane.gutter; x < width; x += 10) { c.moveTo(x, lane.py(lane.mark)); c.lineTo(Math.min(width, x + 6), lane.py(lane.mark)) }
                c.stroke();
            }
            if (lane.bars) {
                c.fillStyle = lane.tint; const w = Math.min(18, lane.slot - 3);
                lane.values.forEach((v, i) => { if (!(v > 0)) return; const y = lane.py(v), x = lane.px(i) - w / 2, r = Math.min(4, base - y, w / 2);
                    c.beginPath(); c.moveTo(x, base); c.lineTo(x, y + r); c.quadraticCurveTo(x, y, x + r, y); c.lineTo(x + w - r, y); c.quadraticCurveTo(x + w, y, x + w, y + r); c.lineTo(x + w, base); c.closePath(); c.fill() });
                return;
            }
            if (lane.second.length) { c.strokeStyle = Qt.alpha(lane.tint, 0.5); c.lineWidth = 1.5; trace(c, lane.second); c.stroke() }
            c.strokeStyle = lane.tint; c.lineWidth = 2; trace(c, lane.values); c.stroke();
        }
    }
    Label { visible: !isNaN(lane.mark) && text.length > 0; text: lane.markLabel; font.pixelSize: 11; opacity: 0.8; anchors.right: parent.right; y: { const p = lane.py(lane.mark); return p - height - 2 > lane.head - 4 ? p - height - 2 : p + 3 } }
    Repeater { // wind arrows point where the wind blows to
        model: lane.directions.length ? Math.floor((lane.directions.length - 1) / 2) : 0
        Arrow { required property int index; readonly property int at: index * 2 + 1; x: lane.px(at) - 7; y: lane.height - 16; rotation: lane.directions[at] + 180 }
    }
    Rectangle { visible: lane.now >= 0; x: Math.round(lane.gutter + lane.now * lane.slot); y: lane.head; width: 1; height: lane.plot; color: Qt.alpha(lane.ink, 0.35) }
    Rectangle { visible: lane.cursor >= 0; x: Math.round(lane.px(lane.cursor)); y: lane.head; width: 1; height: lane.plot; color: Qt.alpha(lane.ink, 0.8) }
    Rectangle {
        readonly property var v: lane.cursor >= 0 ? lane.values[lane.cursor] : null
        visible: !lane.bars && v !== null && v !== undefined && !isNaN(v); width: 10; height: 10; radius: 5; color: lane.tint
        border { width: 2; color: Kirigami.Theme.backgroundColor }
        x: lane.px(lane.cursor) - 5; y: visible ? lane.py(v) - 5 : 0
    }
}
