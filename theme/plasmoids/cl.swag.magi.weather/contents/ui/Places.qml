/*
    SPDX-FileCopyrightText: 2026 Sofía Amaro

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC

// Choose the place: the current location, a saved one or a search for summits and towns.
ColumnLayout {
    id: page
    required property var app
    property var found: []
    property bool searching: false
    property string failure
    property int ticket: 0
    property bool correcting: false // the next choice tells where this network is
    spacing: 10
    function focusSearch() { field.forceActiveFocus() }

    function search() {
        const q = field.text.trim(), mine = ++ticket; failure = "";
        if (q.length < 3) { found = []; searching = false; return }
        searching = true; let left = 2, peaks = [], towns = [], errors = 0;
        const near = app.location ? "&lat=" + app.location.lat + "&lon=" + app.location.lon : "";
        const done = () => {
            if (mine !== ticket || --left) return;
            searching = false; if (errors === 2) failure = i18n("The search is not available right now.");
            // A summit from OpenStreetMap wins over the same one from GeoNames, but takes its altitude.
            for (const p of peaks) { const t = towns.find(t => t.elevation > 0 && app.distance(t, p) < 6 && t.peak); if (t) { p.elevation = t.elevation; t.used = true } }
            // Those within reach go first: there is a Plomo in Alaska too.
            if (app.location) { const far = p => app.distance(app.location, p) > 1200; peaks = peaks.filter(p => !far(p)).concat(peaks.filter(far)) }
            found = peaks.concat(towns.filter(t => !t.used)).slice(0, 8);
            const bare = found.filter(p => p.osm && !(p.elevation > 0) && p.osm.startsWith("node/"));
            if (bare.length) app.request("https://api.openstreetmap.org/api/0.6/nodes.json?nodes=" + bare.map(p => p.osm.slice(5)).join(","), o => {
                if (!o || mine !== ticket) return;
                for (const e of o.elements) { const p = found.find(p => p.osm === "node/" + e.id), h = parseFloat(e.tags?.ele); if (p && h > 0) p.elevation = h }
                found = found.slice();
            });
        };
        app.request("https://photon.komoot.io/api/?q=" + encodeURIComponent(q) + "&lang=default&limit=6&osm_tag=natural:peak&osm_tag=natural:volcano&osm_tag=tourism:alpine_hut" + near, o => {
            if (!o) ++errors; else for (const f of o.features) { const r = f.properties, c = f.geometry.coordinates;
                if (r.name && !peaks.some(p => app.distance(p, { lat: c[1], lon: c[0] }) < 1)) peaks.push({ name: r.name, detail: [r.state, r.country].filter(x => x).join(", "), lat: c[1], lon: c[0], elevation: 0, peak: true, osm: ({ N: "node", W: "way", R: "relation" })[r.osm_type] + "/" + r.osm_id }) }
            done() });
        app.request("https://geocoding-api.open-meteo.com/v1/search?count=6&language=" + Qt.locale().name.slice(0, 2) + "&name=" + encodeURIComponent(q), o => {
            if (!o) ++errors; else for (const r of o.results || []) towns.push({ name: r.name, detail: [r.admin1, r.country].filter(x => x).join(", "), lat: r.latitude, lon: r.longitude, elevation: r.elevation > 0 ? r.elevation : 0, peak: /^(MT|PK|VLC|MTS|HLL)/.test(r.feature_code || "") });
            done() });
    }
    Timer { id: wait; interval: 450; onTriggered: page.search() }

    Label {
        visible: page.correcting; Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: 15
        text: page.app.network ? i18n("Where are you now? It will be remembered for the network “%1”.", page.app.network) : i18n("Where are you now?")
    }
    PC.TextField {
        id: field
        Layout.fillWidth: true
        placeholderText: page.correcting ? i18n("Your city or town") : i18n("Search for a summit, a hut or a town")
        onTextChanged: { page.searching = text.trim().length > 2; wait.restart() }
        onAccepted: { wait.stop(); page.search() }
    }
    component Entry: Rectangle {
        id: e
        property string title
        property string detail
        property string glyph
        property bool chosen: false
        default property alias extra: slot.data
        signal picked
        Layout.fillWidth: true; implicitHeight: 52; radius: 10
        color: chosen ? Qt.alpha(Kirigami.Theme.textColor, 0.14) : over.hovered ? Qt.alpha(Kirigami.Theme.textColor, 0.07) : "transparent"
        HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: e.picked() }
        Accessible.role: Accessible.Button; Accessible.name: title; Accessible.onPressAction: picked()
        RowLayout {
            anchors { fill: parent; leftMargin: 12; rightMargin: 6 }
            spacing: 12
            Symbol { name: e.glyph }
            ColumnLayout { spacing: 0; Layout.fillWidth: true
                Label { Layout.fillWidth: true; text: e.title; font.pixelSize: 14 }
                Label { Layout.fillWidth: true; visible: text.length > 0; text: e.detail; font.pixelSize: 12; opacity: 0.7 } }
            RowLayout { id: slot; spacing: 2 }
        }
    }
    PC.ScrollView { PC.ScrollBar.horizontal.policy: PC.ScrollBar.AlwaysOff;
        Layout.fillWidth: true; Layout.fillHeight: true
        contentWidth: availableWidth
        ColumnLayout {
            width: parent.width; spacing: 2
            Entry {
                visible: !field.text && !page.correcting; title: i18n("My location"); glyph: "location"; chosen: !page.app.currentKey; onPicked: page.app.choose("")
                detail: page.app.location ? (page.app.location.name || "") + (page.app.location.approx ? " · " + i18n("approximate") : "") : page.app.locating ? i18n("Looking for your location…") : i18n("The computer could not find its location")
                Glyph { glyph: "edit"; hint: i18n("Correct my location"); onClicked: { page.correcting = true; page.focusSearch() } }
            }
            Label { visible: !field.text && !page.correcting && page.app.places.length > 0; Layout.leftMargin: 12; Layout.topMargin: 12; Layout.bottomMargin: 4; text: i18n("Saved"); font { pixelSize: 12; weight: Font.DemiBold } opacity: 0.8 }
            Repeater {
                model: field.text || page.correcting ? [] : page.app.places
                Entry {
                    required property var modelData
                    required property int index
                    title: modelData.name; detail: modelData.detail; glyph: modelData.peak ? "summit" : "location"
                    chosen: page.app.currentKey === page.app.key(modelData); onPicked: page.app.choose(page.app.key(modelData))
                    PC.SpinBox { from: 0; to: 8900; stepSize: 100; editable: true; value: modelData.elevation; onValueModified: page.app.raise(index, value); textFromValue: v => i18n("%1 m", Number(v).toLocaleString(Qt.locale(), "f", 0)); valueFromText: t => parseInt(t.replace(/[^0-9]/g, "")) || 0; Accessible.name: i18n("Altitude") }
                    Glyph { glyph: "trash"; hint: i18n("Remove from saved"); onClicked: page.app.forget(index) }
                }
            }
            Repeater {
                model: field.text ? page.found : []
                Entry { required property var modelData; title: modelData.name + (modelData.elevation ? " · " + i18n("%1 m", Number(modelData.elevation).toLocaleString(Qt.locale(), "f", 0)) : ""); detail: modelData.detail; glyph: modelData.peak ? "summit" : "location"; onPicked: { if (page.correcting) page.app.correct(modelData); else page.app.save(modelData); field.clear() } }
            }
            Label { Layout.fillWidth: true; Layout.margins: 12; visible: text.length > 0; wrapMode: Text.Wrap; opacity: 0.75
                text: page.failure || (field.text.trim().length >= 3 ? (page.searching ? i18n("Searching…") : page.found.length ? "" : i18n("No places with that name.")) : page.app.places.length || page.correcting ? "" : i18n("Search for a summit and it stays saved here. You can adjust its altitude to see the forecast at base camp.")) }
        }
    }
}
