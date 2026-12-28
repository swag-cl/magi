/*
    SPDX-FileCopyrightText: 2026 Sofía Amaro

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import "weather.js" as Weather

Item {
    id: p
    required property var app
    readonly property var d: app.forecast
    readonly property bool ready: !!d
    readonly property color ink: Kirigami.Theme.textColor
    readonly property bool dark: Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.backgroundColor) === Kirigami.ColorUtils.Dark
    // Same hue for the same measure everywhere; checked for contrast and colour blindness on both backgrounds.
    readonly property color heat: dark ? "#d9782b" : "#c2601a"
    readonly property color water: dark ? "#3f8fe8" : "#2a78d6"
    readonly property color air: dark ? "#1fa38a" : "#138a72"
    readonly property color ice: dark ? "#a478f0" : "#7d52d1"
    property int day: 0
    property int pointed: -1 // hour of the day under the pointer
    property bool choosing: false
    readonly property int now: ready ? app.now : 0
    readonly property int hour: !ready ? 0 : pointed >= 0 ? day * 24 + pointed : day === Math.floor(now / 24) ? now : day * 24 + 13
    readonly property var h: ready ? d.hours[Math.min(hour, d.hours.length - 1)] : null
    readonly property var span: ready ? d.hours.slice(day * 24, day * 24 + 25) : []
    readonly property var alerts: ready ? Weather.warnings(d, now, now + 72) : []

    function n(v, digits = 0) { return v === null || v === undefined || isNaN(v) ? "–" : Number(Math.abs(v) < 0.05 ? 0 : v).toLocaleString(Qt.locale(), "f", digits).replace("-", "\u2212") }
    function deg(v) { return i18nc("temperature", "%1°", n(Math.round(v))) }
    function weekday(date, long) { return new Date(date + "T12:00").toLocaleDateString(Qt.locale(), long ? "dddd" : "ddd").replace(".", "") }
    function moment(i) { const t = d.hours[i].time; return Math.floor(i / 24) === Math.floor(now / 24) ? i18nc("today at an hour", "today %1", t.slice(11)) : weekday(t.slice(0, 10)) + " " + t.slice(11) }
    function compass(a) { return [i18nc("compass", "N"), i18nc("compass", "NE"), i18nc("compass", "E"), i18nc("compass", "SE"), i18nc("compass", "S"), i18nc("compass", "SW"), i18nc("compass", "W"), i18nc("compass", "NW")][Math.round(a / 45) % 8] }
    function describe(c) {
        if (c === 0) return i18n("Clear"); if (c === 1) return i18n("Mostly clear"); if (c === 2) return i18n("Partly cloudy"); if (c === 3) return i18n("Overcast");
        if (c <= 48) return i18n("Fog"); if (c <= 57) return i18n("Drizzle"); if (c === 66 || c === 67) return i18n("Freezing rain"); if (c === 65 || c === 82) return i18n("Heavy rain");
        if (c <= 65 || c === 80 || c === 81) return i18n("Rain"); if (c === 75 || c === 86) return i18n("Heavy snow"); if (c <= 77 || c === 85) return i18n("Snow"); return i18n("Thunderstorm");
    }
    function warn(a) {
        if (a.kind === "storm") return i18n("Possible thunderstorm"); if (a.kind === "wind") return i18n("Gusts up to %1 km/h", n(a.value)); if (a.kind === "snow") return i18n("%1 cm of snow", n(a.value));
        if (a.kind === "rain") return i18n("%1 mm of rain", n(a.value)); if (a.kind === "cold") return i18n("Wind chill of %1", deg(a.value)); return i18n("Freezing level drops %1 m", n(a.value));
    }
    function open() { day = 0; pointed = -1; choosing = false }
    onDChanged: if (day > 6) day = 0

    component Stat: ColumnLayout {
        property string name
        property string value
        property string extra
        spacing: 1; Layout.fillWidth: true; Layout.preferredWidth: 1
        Label { text: parent.name; font.pixelSize: 12; opacity: 0.7; Layout.fillWidth: true }
        RowLayout { spacing: 5
            Label { text: parent.parent.value; font { pixelSize: 16; weight: Font.DemiBold; features: ({ "tnum": 1 }) } }
            Label { text: parent.parent.extra; font.pixelSize: 12; opacity: 0.75; Layout.fillWidth: true; Layout.alignment: Qt.AlignBaseline } }
    }

    ColumnLayout {
        anchors { fill: parent; margins: 16 }
        spacing: 14
        RowLayout {
            spacing: 8
            Rectangle {
                Layout.preferredHeight: 44; Layout.preferredWidth: who.implicitWidth + 24; Layout.maximumWidth: 520; Layout.leftMargin: -10; radius: 10
                color: overPlace.hovered || p.choosing ? Qt.alpha(p.ink, 0.08) : "transparent"
                HoverHandler { id: overPlace; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: p.choosing = !p.choosing }
                Accessible.role: Accessible.Button; Accessible.name: i18n("Choose a place"); Accessible.onPressAction: p.choosing = !p.choosing
                RowLayout {
                    id: who
                    anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                    spacing: 10
                    Symbol { name: p.app.place?.peak ? "summit" : "location"; size: 22 }
                    ColumnLayout { spacing: 0
                        Label { text: p.app.place ? p.app.place.name || i18n("My location") : i18n("Choose a place"); font { pixelSize: 17; weight: Font.DemiBold } Layout.maximumWidth: 420 }
                        Label { visible: text.length > 0; font.pixelSize: 12; opacity: 0.75; text: !p.ready ? "" : i18n("%1 m", p.n(p.d.elevation)) + " · " + (p.app.currentKey ? p.app.place?.detail ?? "" : p.app.place?.approx ? i18n("Approximate location, by internet") : i18n("Automatic location")); Layout.maximumWidth: 420 } }
                    Symbol { name: p.choosing ? "up" : "down"; size: 16 }
                }
            }
            PC.Button { visible: !p.choosing && !p.app.currentKey && !!p.app.place?.approx; text: i18n("Correct"); onClicked: { picker.correcting = true; p.choosing = true } }
            Item { Layout.fillWidth: true }
            Label { visible: p.app.failed && p.ready; text: i18n("No connection"); opacity: 0.8 }
            Glyph { glyph: "restart"; hint: i18n("Update"); enabled: !p.app.loading; onClicked: p.app.refresh(true) }
        }

        Places { id: picker; visible: p.choosing; app: p.app; Layout.fillWidth: true; Layout.fillHeight: true; onVisibleChanged: if (visible) focusSearch(); else correcting = false }
        ColumnLayout { // nothing to show yet
            visible: !p.choosing && !p.ready; Layout.fillWidth: true; Layout.fillHeight: true; spacing: 10
            Item { Layout.fillHeight: true }
            Label { Layout.alignment: Qt.AlignHCenter; font.pixelSize: 15; text: p.app.failed ? i18n("The forecast could not be downloaded") : p.app.place ? i18n("Downloading the forecast…") : p.app.locating ? i18n("Looking for your location…") : i18n("The computer could not find its location") }
            PC.Button { Layout.alignment: Qt.AlignHCenter; visible: p.app.failed || !p.app.place && !p.app.locating; text: p.app.failed ? i18n("Try again") : i18n("Choose a place"); onClicked: p.app.failed ? p.app.refresh(true) : p.choosing = true }
            Item { Layout.fillHeight: true }
        }

        RowLayout {
            visible: !p.choosing && p.ready; spacing: 14; Layout.fillWidth: true
            Kirigami.Icon { Layout.preferredWidth: 64; Layout.preferredHeight: 64; source: p.h ? Weather.icon(p.h.code, p.h.day) : "" }
            Label { text: p.h ? p.deg(p.h.temp) : ""; font { pixelSize: 50; weight: Font.Light; features: ({ "tnum": 1 }) } Layout.minimumWidth: 104; elide: Text.ElideNone }
            ColumnLayout {
                spacing: 1; Layout.preferredWidth: 142; Layout.fillWidth: false
                Label { text: !p.h ? "" : p.hour === p.now ? i18n("Now") : p.moment(p.hour); font { pixelSize: 12; capitalization: Font.Normal } opacity: 0.75 }
                Label { text: p.h ? p.describe(p.h.code) : ""; font { pixelSize: 15; weight: Font.DemiBold } Layout.fillWidth: true }
                Label { text: p.h ? i18n("Feels like %1", p.deg(p.h.feels)) : ""; Layout.fillWidth: true }
            }
            GridLayout {
                columns: 4; columnSpacing: 12; rowSpacing: 10; Layout.fillWidth: true
                Stat { name: i18n("Wind"); value: p.h ? p.n(p.h.wind) + " km/h" : ""; extra: p.h ? p.compass(p.h.dir) : "" }
                Stat { name: i18n("Gusts"); value: p.h ? p.n(p.h.gust) + " km/h" : "" }
                Stat { name: i18n("Freezing level"); value: p.h ? p.n(p.h.freezing) + " m" : "" }
                Stat { name: i18n("Precipitation"); value: p.h ? p.n(p.h.rain, 1) + " mm" : ""; extra: p.h ? p.n(p.h.chance) + " %" : "" }
                Stat { name: i18n("Pressure"); value: p.h ? p.n(p.h.pressure) + " hPa" : ""; extra: !p.h ? "" : p.h.trend > 1 ? "↑" : p.h.trend < -1 ? "↓" : "→" }
                Stat { name: i18n("Clouds"); value: p.h ? p.n(p.h.clouds) + " %" : "" }
                Stat { name: i18n("Visibility"); value: !p.h ? "" : p.h.visibility >= 10000 ? p.n(p.h.visibility / 1000) + " km" : p.n(p.h.visibility / 1000, 1) + " km" }
                Stat { name: i18n("UV index"); value: p.h ? p.n(p.h.uv) : ""; extra: !p.h ? "" : p.h.uv >= 10.5 ? i18nc("UV", "extreme") : p.h.uv >= 7.5 ? i18nc("UV", "very high") : p.h.uv >= 5.5 ? i18nc("UV", "high") : p.h.uv >= 2.5 ? i18nc("UV", "moderate") : i18nc("UV", "low") }
            }
        }
        Flow {
            visible: !p.choosing && p.alerts.length > 0; Layout.fillWidth: true; spacing: 8
            Repeater {
                model: p.alerts
                Rectangle {
                    id: chip
                    required property var modelData
                    width: line.implicitWidth + 22; height: 30; radius: 15; color: Qt.alpha(Kirigami.Theme.neutralTextColor, overChip.hovered ? 0.3 : 0.2)
                    HoverHandler { id: overChip; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: p.day = Math.min(6, Math.floor(chip.modelData.index / 24)) }
                    Row { id: line; anchors.centerIn: parent; spacing: 7
                        Symbol { name: "warning"; size: 16; anchors.verticalCenter: parent.verticalCenter }
                        Label { anchors.verticalCenter: parent.verticalCenter; text: p.warn(chip.modelData); font.weight: Font.DemiBold }
                        Label { anchors.verticalCenter: parent.verticalCenter; text: p.moment(chip.modelData.index); opacity: 0.8 } }
                }
            }
        }
        RowLayout {
            visible: !p.choosing && p.ready; Layout.fillWidth: true; spacing: 6; uniformCellSizes: true
            Repeater {
                model: p.ready ? p.d.days : []
                Rectangle {
                    id: card
                    required property var modelData
                    required property int index
                    readonly property bool chosen: p.day === index
                    Layout.fillWidth: true; Layout.preferredHeight: 112; radius: 12
                    color: Qt.alpha(p.ink, chosen ? 0.16 : overCard.hovered ? 0.09 : 0.045)
                    HoverHandler { id: overCard; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: { p.day = card.index; p.pointed = -1 } }
                    Accessible.role: Accessible.Button; Accessible.name: p.weekday(modelData.date, true); Accessible.onPressAction: p.day = index
                    ColumnLayout {
                        anchors { fill: parent; margins: 8 }
                        spacing: 2
                        Label { Layout.alignment: Qt.AlignHCenter; text: card.index === 0 ? i18n("Today") : p.weekday(card.modelData.date) + " " + Number(card.modelData.date.slice(8)); font.weight: card.chosen ? Font.DemiBold : Font.Normal }
                        Kirigami.Icon { Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: 32; Layout.preferredHeight: 32; source: Weather.icon(card.modelData.code, true) }
                        Row { Layout.alignment: Qt.AlignHCenter; spacing: 6
                            Label { text: p.deg(card.modelData.max); font.weight: Font.DemiBold }
                            Label { text: p.deg(card.modelData.min); opacity: 0.7 } }
                        Label { Layout.alignment: Qt.AlignHCenter; font.pixelSize: 12; opacity: 0.85; text: card.modelData.snow >= 0.5 ? i18n("%1 cm snow", p.n(card.modelData.snow)) : card.modelData.rain >= 0.2 ? i18n("%1 mm", p.n(card.modelData.rain, card.modelData.rain < 10 ? 1 : 0)) : i18n("%1 km/h", p.n(card.modelData.wind)) }
                    }
                }
            }
        }
        RowLayout {
            visible: !p.choosing && p.ready; Layout.fillWidth: true; Layout.fillHeight: true; spacing: 22
            Item {
                id: graph
                Layout.fillWidth: true; Layout.fillHeight: true
                readonly property int cursor: p.hour - p.day * 24
                readonly property real clock: p.day === Math.floor(p.now / 24) ? p.app.clock - p.day * 24 : -1
                readonly property real unit: (height - hours.height - 3 * 10) / 10
                component Strip: Lane { width: graph.width; cursor: graph.cursor; now: graph.clock }
                Column {
                    spacing: 10
                    Strip { height: graph.unit * 2.7; title: i18n("Temperature"); reading: p.h ? p.deg(p.h.temp) : ""; note: p.h ? i18n("feels like %1", p.deg(p.h.feels)) : ""; values: p.span.map(x => x.temp); second: p.span.map(x => x.feels); tint: p.heat; least: 6 }
                    Strip { height: graph.unit * 1.9; title: i18n("Precipitation"); reading: p.h ? p.n(p.h.rain, 1) + " mm" : ""; note: p.h && p.h.snow > 0 ? i18n("%1 cm of snow", p.n(p.h.snow, 1)) : p.h ? i18n("%1 % chance", p.n(p.h.chance)) : ""; values: p.span.slice(0, 24).map(x => x.rain); bars: true; floor: 0; least: 2; count: 2; tint: p.water }
                    Strip { height: graph.unit * 2.9; title: p.ready && p.d.freeAir ? i18n("Wind at %1 m", p.n(p.d.elevation)) : i18n("Wind"); reading: p.h ? p.n(p.h.wind) + " km/h" : ""; note: p.h ? i18n("gusts %1", p.n(p.h.gust)) : ""; values: p.span.map(x => x.wind); second: p.span.map(x => x.gust); directions: p.span.map(x => x.dir); floor: 0; least: 20; tint: p.air }
                    Strip { height: graph.unit * 2.5; title: i18n("Freezing level"); reading: p.h ? p.n(p.h.freezing) + " m" : ""; note: !p.h || !p.d.freeAir ? "" : p.h.freezing < p.d.elevation ? i18n("%1 m below you", p.n(p.d.elevation - p.h.freezing)) : i18n("%1 m above you", p.n(p.h.freezing - p.d.elevation)); values: p.span.map(x => x.freezing); mark: p.ready && p.d.freeAir ? p.d.elevation : NaN; markLabel: p.ready ? i18n("%1 m", p.n(p.d.elevation)) : ""; least: 1000; count: 2; tint: p.ice }
                }
                Item {
                    id: hours
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 46 }
                    height: 18
                    Repeater { model: 9; Label { required property int index; text: String(index * 3).padStart(2, "0"); font { pixelSize: 11; features: ({ "tnum": 1 }) } opacity: 0.7; x: index * hours.width / 8 - (index === 8 ? width : index ? width / 2 : 0) } }
                }
                MouseArea { anchors { fill: parent; leftMargin: 46 } hoverEnabled: true; acceptedButtons: Qt.NoButton; onPositionChanged: e => p.pointed = Math.max(0, Math.min(23, Math.round(e.x / width * 24))); onExited: p.pointed = -1 }
            }
            ColumnLayout {
                Layout.preferredWidth: 232; Layout.fillWidth: false; Layout.fillHeight: true; spacing: 0
                Label { text: i18n("By altitude"); font.weight: Font.DemiBold }
                Label { text: p.ready ? p.hour === p.now ? i18n("Now") : p.moment(p.hour) : ""; font.pixelSize: 12; opacity: 0.75; Layout.bottomMargin: 6 }
                Repeater {
                    model: {
                        if (!p.ready || !p.h) return [];
                        const rows = Weather.profile(p.d, p.hour), at = rows.findIndex(r => r.alt < p.h.freezing);
                        rows.splice(at < 0 ? rows.length : at, 0, { zero: true, alt: p.h.freezing }); return rows;
                    }
                    Rectangle {
                        id: row
                        required property var modelData
                        readonly property bool zero: !!modelData.zero
                        Layout.fillWidth: true; Layout.preferredHeight: zero ? 24 : 40; radius: 8
                        color: modelData.here ? Qt.alpha(p.ink, 0.14) : "transparent"
                        RowLayout {
                            visible: row.zero; anchors.fill: parent; spacing: 8
                            Rectangle { Layout.fillWidth: true; height: 2; radius: 1; color: p.ice }
                            Label { text: i18n("0 °C at %1 m", p.n(row.modelData.alt)); font { pixelSize: 12; weight: Font.DemiBold } }
                            Rectangle { Layout.fillWidth: true; height: 2; radius: 1; color: p.ice }
                        }
                        RowLayout {
                            visible: !row.zero; anchors { fill: parent; leftMargin: 8; rightMargin: 8 } spacing: 6
                            Label { text: i18n("%1 m", p.n(row.modelData.alt)); Layout.preferredWidth: 60; font { weight: row.modelData.here ? Font.DemiBold : Font.Normal; features: ({ "tnum": 1 }) } }
                            ColumnLayout { spacing: 0; Layout.preferredWidth: 62
                                Label { text: row.zero ? "" : p.deg(row.modelData.temp); font { pixelSize: 15; weight: Font.DemiBold; features: ({ "tnum": 1 }) } }
                                Label { visible: !row.zero && Math.round(row.modelData.feels) !== Math.round(row.modelData.temp); text: row.zero ? "" : i18nc("wind chill, short", "chill %1", p.deg(row.modelData.feels)); font.pixelSize: 11; opacity: 0.75 } }
                            Item { Layout.fillWidth: true }
                            Arrow { rotation: row.zero ? 0 : row.modelData.dir + 180 }
                            Label { text: row.zero ? "" : i18n("%1 km/h", p.n(row.modelData.wind)); Layout.preferredWidth: 60; horizontalAlignment: Text.AlignRight; font.features: ({ "tnum": 1 }) }
                        }
                    }
                }
                Item { Layout.fillHeight: true }
                Label { visible: p.ready; Layout.fillWidth: true; text: p.ready ? i18n("Sun %1 – %2", p.d.days[p.day].sunrise, p.d.days[p.day].sunset) : ""; font.pixelSize: 12 }
                Label { readonly property var m: p.ready ? Weather.moon(new Date(p.d.days[p.day].date + "T23:00").getTime()) : null; visible: p.ready; Layout.fillWidth: true; font.pixelSize: 12; text: m ? m.growing ? i18n("Moon at %1 %, waxing", p.n(m.lit * 100)) : i18n("Moon at %1 %, waning", p.n(m.lit * 100)) : "" }
            }
        }
        RowLayout {
            visible: !p.choosing && p.ready; spacing: 4
            Label { Layout.fillWidth: true; font.pixelSize: 11; opacity: 0.65; text: i18n("Model forecast from Open-Meteo, updated at %1. It does not include avalanche risk.", p.app.updated ? p.app.updated.toLocaleTimeString(Qt.locale(), "HH:mm") : "") }
        }
    }
}
