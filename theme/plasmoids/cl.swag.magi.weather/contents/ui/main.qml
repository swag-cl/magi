/*
    SPDX-FileCopyrightText: 2026 Sofía Amaro

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import QtPositioning
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5
import org.kde.kirigami as Kirigami
import "weather.js" as Weather

PlasmoidItem {
    id: root
    property var places: read(Plasmoid.configuration.places, [])
    property var location: read(Plasmoid.configuration.lastLocation, null)
    readonly property string currentKey: places.some(p => key(p) === Plasmoid.configuration.current) ? Plasmoid.configuration.current : ""
    readonly property var place: currentKey ? places.find(p => key(p) === currentKey) : location
    property bool locating: true
    property var forecast: null
    property var updated: null
    property bool loading: false
    property bool failed: false
    property int ticket: 0
    property real clock: 0 // hours since the start of the forecast
    readonly property int now: Math.floor(clock)

    function read(text, other) { try { return JSON.parse(text) || other } catch (e) { return other } }
    function key(p) { return Weather.key(p) }
    function distance(a, b) { return Weather.distance(a, b) }
    function request(url, done) {
        const x = new XMLHttpRequest(); x.timeout = 15000;
        x.onreadystatechange = () => { if (x.readyState !== XMLHttpRequest.DONE) return; let o = null; if (x.status === 200) try { o = JSON.parse(x.responseText) } catch (e) {} done(o) };
        x.open("GET", url); x.send();
    }
    function tick() { if (forecast) clock = Weather.nowIndex(forecast, Date.now()) + new Date().getMinutes() / 60 }
    function refresh(force) {
        if (!place || loading && !force || !force && updated && Date.now() - updated.getTime() < 900000) return;
        const mine = ++ticket; loading = true;
        request(Weather.url(place), o => {
            if (mine !== ticket) return;
            loading = false; failed = !o || !o.hourly;
            if (failed) { retry.restart(); return }
            forecast = Weather.prepare(o, place.peak); updated = new Date(); tick();
        });
    }
    onPlaceChanged: { const k = place ? key(place) : ""; if (k === shown) return; shown = k; forecast = null; updated = null; failed = false; refresh(true) }
    property string shown
    function store(list) { Plasmoid.configuration.places = JSON.stringify(list) }
    function choose(k) { Plasmoid.configuration.current = k; if (!k) gps.update(); if (fullRepresentationItem) fullRepresentationItem.choosing = false }
    function save(p) {
        const add = p => { const list = places.filter(o => key(o) !== key(p)).concat([{ name: p.name, detail: p.detail, lat: p.lat, lon: p.lon, elevation: Math.round(p.elevation), peak: !!p.peak }]); store(list); choose(key(p)) };
        if (p.elevation > 0) return add(p);
        // The altitude written on the map; without it, the terrain model (which rounds summits down).
        const terrain = () => request("https://api.open-meteo.com/v1/elevation?latitude=" + p.lat + "&longitude=" + p.lon, o => { p.elevation = o && o.elevation ? Math.max(0, o.elevation[0]) : 0; add(p) });
        if (!p.osm) return terrain();
        request("https://api.openstreetmap.org/api/0.6/" + p.osm + ".json", o => { const e = o && o.elements && o.elements[0].tags ? parseFloat(o.elements[0].tags.ele) : NaN; if (e > 0) { p.elevation = e; add(p) } else terrain() });
    }
    function raise(i, elevation) { const list = places.slice(), on = key(list[i]) === currentKey; list[i] = Object.assign({}, list[i], { elevation: elevation }); if (on) Plasmoid.configuration.current = key(list[i]); store(list) }
    function forget(i) { store(places.filter((p, k) => k !== i)) }

    // Where the computer is. A precise fix wins. Without one (most laptops have no GPS, and the
    // open Wi-Fi database misses many networks) the place given for this network is used, and
    // only then the guess by internet address, which can be hundreds of kilometres off.
    property var networks: read(Plasmoid.configuration.networks, {})
    property string network
    property var fix: null
    function settle(p) { if (location && key(location) === key(p) && !!location.approx === !!p.approx && location.name === p.name) return; location = p; Plasmoid.configuration.lastLocation = JSON.stringify(p) }
    function locate() {
        if (fix) locating = false;
        const known = network ? networks[network] : null, precise = fix && fix.accuracy <= 5000;
        if (!precise && known) { locating = false; return settle(known) }
        if (!fix || location && location.name && (precise ? !location.approx && distance(location, fix) < 2 : location.approx && location.network === network)) return;
        const p = { lat: fix.lat, lon: fix.lon, elevation: 0, name: "", detail: "", approx: !precise, network: network };
        request("https://photon.komoot.io/reverse?lang=default&lat=" + p.lat + "&lon=" + p.lon, o => {
            const r = o && o.features && o.features.length ? o.features[0].properties : {};
            p.name = r.city || r.town || r.village || r.district || r.county || r.state || ""; p.detail = [r.state, r.country].filter(x => x).join(", "); settle(p);
        });
    }
    function correct(p) {
        const q = { lat: p.lat, lon: p.lon, elevation: Math.round(p.elevation || 0), name: p.name, detail: p.detail };
        if (network) Plasmoid.configuration.networks = JSON.stringify(Object.assign({}, networks, { [network]: q }));
        settle(q); choose("");
    }
    P5.DataSource {
        id: wifi
        readonly property string ask: "LC_ALL=C nmcli -t -f ACTIVE,SSID dev wifi list --rescan no | sed -n 's/^yes://p' | head -n 1"
        engine: "executable"
        onNewData: (source, data) => { disconnectSource(source); const n = (data.stdout || "").trim(); if (n !== root.network) { root.network = n; root.locate() } }
        Component.onCompleted: connectSource(ask)
    }
    PositionSource {
        id: gps
        updateInterval: 900000; active: !root.currentKey || root.expanded
        PluginParameter { name: "desktopId"; value: "org.kde.plasmashell" }
        onPositionChanged: {
            const c = position.coordinate; if (!position.latitudeValid || !c.isValid) return;
            // Two decimals, about 1 km: enough for a forecast without sending the exact address.
            root.fix = { lat: Math.round(c.latitude * 100) / 100, lon: Math.round(c.longitude * 100) / 100, accuracy: position.horizontalAccuracyValid ? position.horizontalAccuracy : 1e6 };
            settling.restart();
        }
        onSourceErrorChanged: if (sourceError !== PositionSource.NoError) root.locating = false
    }
    Timer { id: settling; interval: 1500; onTriggered: root.locate() } // the first fixes come in a burst
    Timer { running: true; interval: 30000; onTriggered: root.locating = false }
    Timer { running: true; repeat: true; interval: 60000; onTriggered: { root.tick(); root.refresh(false); wifi.connectSource(wifi.ask) } }
    Timer { id: retry; interval: 90000; onTriggered: root.refresh(true) }
    Connections { target: Plasmoid.configuration; function onOpenRequestChanged() { root.places = root.read(Plasmoid.configuration.places, []); root.expanded = true } }
    onExpandedChanged: if (root.expanded) { tick(); refresh(false); fullRepresentationItem?.open() }

    readonly property var current: forecast ? forecast.hours[now] : null
    // For the clock on the lock screen, which has no network: no place, only the sky.
    onCurrentChanged: if (current) Plasmoid.configuration.sky = JSON.stringify({ clouds: current.clouds, sunrise: forecast.days[0].sunrise, sunset: forecast.days[0].sunset, at: Math.round(Date.now() / 1000) })
    Plasmoid.icon: (current ? Weather.icon(current.code, current.day) : "weather-few-clouds") + "-symbolic"
    toolTipMainText: place ? place.name || i18n("My location") : i18n("Weather")
    toolTipSubText: current ? i18n("%1 °C, wind %2 km/h, freezing level %3 m", Math.round(current.temp), Math.round(current.wind), Math.round(current.freezing)) : ""

    compactRepresentation: MouseArea {
        id: compact
        property bool was
        Layout.minimumWidth: line.implicitWidth + 8; Layout.maximumWidth: Layout.minimumWidth
        hoverEnabled: true; onPressed: was = root.expanded; onClicked: root.expanded = !was
        Accessible.role: Accessible.Button; Accessible.name: root.toolTipMainText; Accessible.onPressAction: root.expanded = !root.expanded
        Row {
            id: line
            anchors.centerIn: parent; spacing: 5
            Kirigami.Icon { width: 22; height: 22; anchors.verticalCenter: parent.verticalCenter; source: Plasmoid.icon; active: compact.containsMouse }
            Label { visible: !!root.current; anchors.verticalCenter: parent.verticalCenter; font { pixelSize: 14; features: ({ "tnum": 1 }) } text: root.current ? i18nc("temperature", "%1°", Math.round(root.current.temp)) : "" }
        }
    }
    fullRepresentation: Panel {
        app: root
        Layout.minimumWidth: 860; Layout.preferredWidth: 900; Layout.minimumHeight: 760; Layout.preferredHeight: 800; Layout.maximumWidth: 1200; Layout.maximumHeight: 1000
    }
}
