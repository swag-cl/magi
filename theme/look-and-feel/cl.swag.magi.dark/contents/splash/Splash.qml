/*
    SPDX-FileCopyrightText: 2026 Sofía Amaro

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Magi splash screen: 3D wireframe geometry (solids, a geodesic sphere, rings of
// tick marks) that differs on every login, while a greeting "decodes" letter by
// letter above a thin progress line. The #101014 background matches the Plymouth
// boot theme.
import QtQuick

Rectangle {
    id: root
    color: "#101014"
    property int stage            // set by ksplash (1…6)

    readonly property string greeting: {
        const h = new Date().getHours()
        return h < 6 ? i18nd("cl.swag.magi", "Good evening") : h < 13 ? i18nd("cl.swag.magi", "Good morning") : h < 20 ? i18nd("cl.swag.magi", "Good afternoon") : i18nd("cl.swag.magi", "Good evening")
    }

    // ---------- Figure: 3D wireframe geometry ----------
    // Solids (from a triangle up to a geodesic sphere, or the Platonic solids) spin in 3D,
    // surrounded by rings of tick marks that rotate too. Every login randomizes the
    // family, the order, the ring style and the rotation axes and speeds.
    Canvas {
        id: canvas
        width: 360; height: 360
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.40 - height / 2
        antialiasing: true
        renderStrategy: Canvas.Threaded

        readonly property real dur: 1.05          // per solid (s)
        readonly property real crossfade: 0.38        // crossfade between solids (s)
        property real t0: Date.now()
        property var sequence: []                      // sequence of solids {v, e}
        property var plan: ({})

        function randomBetween(a, b) { return a + Math.random()*(b - a) }
        function pick(l) { return l[Math.floor(Math.random()*l.length)] }
        function shuffle(l) { for (let i = l.length - 1; i > 0; i--) { const j = Math.floor(Math.random()*(i+1)); [l[i], l[j]] = [l[j], l[i]] } return l }
        function norm(v) { const m = Math.hypot(v[0], v[1], v[2]); return [v[0]/m, v[1]/m, v[2]/m] }
        function edgesFromFaces(f) {
            const seen = {}, e = []
            for (const c of f) for (let i = 0; i < c.length; i++) {
                const a = c[i], b = c[(i+1) % c.length], k = a < b ? a + "_" + b : b + "_" + a
                if (!seen[k]) { seen[k] = 1; e.push([a, b]) }
            }
            return e
        }
        function icosa() {
            const g = (1 + Math.sqrt(5))/2
            const v = [[-1,g,0],[1,g,0],[-1,-g,0],[1,-g,0],[0,-1,g],[0,1,g],[0,-1,-g],[0,1,-g],[g,0,-1],[g,0,1],[-g,0,-1],[-g,0,1]].map(norm)
            const f = [[0,11,5],[0,5,1],[0,1,7],[0,7,10],[0,10,11],[1,5,9],[5,11,4],[11,10,2],[10,7,6],[7,1,8],
                       [3,9,4],[3,4,2],[3,2,6],[3,6,8],[3,8,9],[4,9,5],[2,4,11],[6,2,10],[8,6,7],[9,8,1]]
            return {v: v, f: f}
        }
        function geodesic(n) {
            let {v, f} = icosa()
            for (let k = 0; k < n; k++) {
                const midpoints = {}, nf = []
                function m(a, b) {
                    const key = a < b ? a + "_" + b : b + "_" + a
                    if (midpoints[key] === undefined) { v.push(norm([(v[a][0]+v[b][0])/2, (v[a][1]+v[b][1])/2, (v[a][2]+v[b][2])/2])); midpoints[key] = v.length - 1 }
                    return midpoints[key]
                }
                for (const [a, b, c] of f) { const ab = m(a, b), bc = m(b, c), ca = m(c, a); nf.push([a, ab, ca], [b, bc, ab], [c, ca, bc], [ab, bc, ca]) }
                f = nf
            }
            return {v: v, e: edgesFromFaces(f)}
        }
        function dodeca() {          // dual of the icosahedron: face centres joined where faces share ring edge
            const {v, f} = icosa(), c = f.map(t => norm([(v[t[0]][0]+v[t[1]][0]+v[t[2]][0]), (v[t[0]][1]+v[t[1]][1]+v[t[2]][1]), (v[t[0]][2]+v[t[1]][2]+v[t[2]][2])]))
            const e = []
            for (let i = 0; i < f.length; i++) for (let j = i+1; j < f.length; j++)
                if (f[i].filter(x => f[j].indexOf(x) >= 0).length === 2) e.push([i, j])
            return {v: c, e: e}
        }
        function solid(name) {
            const r3 = 1/Math.sqrt(3)
            if (name === "triangle") return {v: [[0,1,0],[0.866,-0.5,0],[-0.866,-0.5,0]], e: [[0,1],[1,2],[2,0]]}
            if (name === "tetrahedron") return {v: [[1,1,1],[1,-1,-1],[-1,1,-1],[-1,-1,1]].map(norm), e: [[0,1],[0,2],[0,3],[1,2],[1,3],[2,3]]}
            if (name === "octahedron") return {v: [[1,0,0],[-1,0,0],[0,1,0],[0,-1,0],[0,0,1],[0,0,-1]],
                                                e: [[0,2],[0,3],[0,4],[0,5],[1,2],[1,3],[1,4],[1,5],[2,4],[4,3],[3,5],[5,2]]}
            if (name === "cube") { const v = []; for (const x of [-1,1]) for (const y of [-1,1]) for (const z of [-1,1]) v.push([x*r3, y*r3, z*r3])
                const e = []; for (let i = 0; i < 8; i++) for (let j = i+1; j < 8; j++) { const d = (i^j); if (d === 1 || d === 2 || d === 4) e.push([i, j]) }
                return {v: v, e: e} }
            if (name === "icosahedron") { const {v, f} = icosa(); return {v: v, e: edgesFromFaces(f)} }
            if (name === "dodecahedron") return dodeca()
            if (name === "geo1") return geodesic(1)
            if (name === "geo2") return geodesic(2)
        }
        function randomize() {
            const family = pick(["geodesic", "platonic", "platonic"])
            const names = family === "geodesic"
                ? ["triangle", "tetrahedron", "octahedron", "icosahedron", "geo1", "geo2", "geo1", "icosahedron"]
                : ["triangle"].concat(shuffle(["tetrahedron", "cube", "octahedron", "dodecahedron", "icosahedron"]))
            sequence = names.map(solid)
            const rings = []
            for (let i = 0; i < pick([1, 1, 2]); i++)
                rings.push({style: pick(["ticks", "dashes", "dots"]), n: pick([48, 64, 72, 90]), radius: 1.42 + i*0.2,
                            axis: norm([randomBetween(-1, 1), randomBetween(-1, 1), randomBetween(-0.4, 0.4)]), speed: randomBetween(0.5, 1.1)*pick([-1, 1]), spin: randomBetween(0.6, 1.4)*pick([-1, 1])})
            plan = {rings: rings, circles: Math.random() < 0.45,
                    wy: randomBetween(0.45, 0.8)*pick([-1, 1]), wx: randomBetween(0.2, 0.45)*pick([-1, 1]), fy: randomBetween(0, 6.28), fx: randomBetween(0, 6.28)}
        }
        function rotate(p, ax, ay) {
            let [x, y, z] = p
            let c = Math.cos(ay), s = Math.sin(ay); [x, z] = [x*c + z*s, -x*s + z*c]
            c = Math.cos(ax); s = Math.sin(ax); [y, z] = [y*c - z*s, y*s + z*c]
            return [x, y, z]
        }
        function rotateAroundAxis(p, k, a) {            // Rodrigues
            const c = Math.cos(a), s = Math.sin(a), d = k[0]*p[0] + k[1]*p[1] + k[2]*p[2]
            return [p[0]*c + (k[1]*p[2] - k[2]*p[1])*s + k[0]*d*(1-c),
                    p[1]*c + (k[2]*p[0] - k[0]*p[2])*s + k[1]*d*(1-c),
                    p[2]*c + (k[0]*p[1] - k[1]*p[0])*s + k[2]*d*(1-c)]
        }
        function project(p, R) { const f = 4.2/(4.2 - p[2]); return [width/2 + p[0]*R*f, height/2 - p[1]*R*f, p[2]] }
        function line(ctx, a, b, alpha, thickness) {
            ctx.beginPath(); ctx.moveTo(a[0], a[1]); ctx.lineTo(b[0], b[1])
            ctx.strokeStyle = Qt.rgba(1, 1, 1, alpha); ctx.lineWidth = thickness; ctx.stroke()
        }
        function depth(z) { return 0.32 + 0.68*(z + 1.4)/2.8 }

        onPaint: {
            const ctx = getContext("2d"); ctx.reset(); ctx.lineCap = "round"
            if (!sequence.length) return
            const t = (Date.now() - t0)/1000, R = 92
            const birth = Math.min(1, t/0.9), growth = 1 - Math.pow(1 - birth, 3)
            const ax = plan.fx + t*plan.wx, ay = plan.fy + t*plan.wy
            // Solids: the current one and, during the crossfade, the next.
            const i = Math.floor(t/dur), u = t/dur - i, k = (i % sequence.length)
            const layers = [[sequence[k], 1]]
            const fadeStart = 1 - crossfade/dur
            if (u > fadeStart) { const w = (u - fadeStart)/(1 - fadeStart); layers[0][1] = 1 - w; layers.push([sequence[(k+1) % sequence.length], w]) }
            for (const [s, w] of layers) {
                const sizeFactor = growth*(0.82 + 0.18*w), pv = s.v.map(v => project(rotate(v, ax, ay).map(c => c*sizeFactor), R))
                for (const [a, b] of s.e) line(ctx, pv[a], pv[b], w*0.92*depth((pv[a][2] + pv[b][2])/2), 1.15)
            }
            // Rings of tick marks.
            for (const ring of plan.rings) {
                const angle = t*ring.speed
                for (let j = 0; j < ring.n; j++) {
                    const a = 2*Math.PI*j/ring.n + t*ring.spin*0.3
                    if (ring.style === "dashes" && (j % 6) > 3) continue
                    const r0 = ring.radius*growth, base = [Math.cos(a), Math.sin(a), 0]
                    const p0 = project(rotateAroundAxis(rotate(base.map(c => c*r0), 0.5, 0), ring.axis, angle), R)
                    const tickAlpha = 0.75*depth(p0[2])
                    if (ring.style === "dots") { ctx.beginPath(); ctx.arc(p0[0], p0[1], 1.1, 0, 2*Math.PI); ctx.fillStyle = Qt.rgba(1, 1, 1, tickAlpha); ctx.fill() }
                    else {
                        const tickLength = ring.style === "ticks" ? (j % 8 === 0 ? 0.11 : 0.06) : 0.0
                        const p1 = ring.style === "ticks"
                            ? project(rotateAroundAxis(rotate(base.map(c => c*(r0 + tickLength)), 0.5, 0), ring.axis, angle), R)
                            : project(rotateAroundAxis(rotate([Math.cos(a + 2*Math.PI/ring.n), Math.sin(a + 2*Math.PI/ring.n), 0].map(c => c*r0), 0.5, 0), ring.axis, angle), R)
                        line(ctx, p0, p1, tickAlpha, ring.style === "ticks" ? 1.1 : 1.6)
                    }
                }
            }
            // Pair of circles spinning around the vertical axis.
            if (plan.circles) for (const dy of [0.42, -0.42]) {
                ctx.beginPath()
                for (let j = 0; j <= 72; j++) {
                    const a = 2*Math.PI*j/72, q = project(rotate([0.62*growth*Math.cos(a), dy*growth + 0.62*growth*Math.sin(a), 0], 0, ay*0.7), R)
                    j ? ctx.lineTo(q[0], q[1]) : ctx.moveTo(q[0], q[1])
                }
                ctx.strokeStyle = Qt.rgba(1, 1, 1, 0.7); ctx.lineWidth = 1.6; ctx.stroke()
            }
            // Fixed tick marks at the top and bottom.
            line(ctx, [width/2, 6], [width/2, 20], 0.35*growth, 1); line(ctx, [width/2, height - 20], [width/2, height - 6], 0.35*growth, 1)
        }
        Timer { interval: 16; running: true; repeat: true; onTriggered: canvas.requestPaint() }
        Component.onCompleted: { randomize(); t0 = Date.now(); requestPaint() }
    }

    // ---------- Decoding greeting ----------
    Text {
        id: greetingText
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: canvas.bottom
        anchors.topMargin: 10
        color: "white"
        opacity: 0.94
        font.family: "Inter Display"
        font.pixelSize: 30
        font.weight: Font.Light
        font.letterSpacing: 1.5
        renderType: Text.QtRendering
        property real clock: 0
        readonly property string glyphs: "ABCDEFGHJKLMNPQRSTUVWXYZ0123456789#%&*+<>/"
        function compose() {
            let s = ""
            for (let i = 0; i < root.greeting.length; i++) {
                const c = root.greeting[i]
                s += (c === " " || clock > 0.12 + i*0.05) ? c : glyphs[Math.floor(Math.random()*glyphs.length)]
            }
            return s
        }
        Timer {
            interval: 45; running: true; repeat: true
            onTriggered: {
                greetingText.clock += 0.045
                const done = greetingText.clock > 0.15 + root.greeting.length*0.05
                if (!done) greetingText.text = greetingText.compose()
                else if (Math.random() < 0.012) {       // now and then a letter flickers
                    const i = Math.floor(Math.random()*root.greeting.length)
                    if (root.greeting[i] !== " ") { greetingText.text = root.greeting.slice(0, i) + greetingText.glyphs[Math.floor(Math.random()*greetingText.glyphs.length)] + root.greeting.slice(i+1); restoreTimer.restart() }
                }
            }
        }
        Timer { id: restoreTimer; interval: 90; onTriggered: greetingText.text = root.greeting }
    }

    // ---------- Progress ----------
    Rectangle {
        id: track
        width: 150; height: 2; radius: 1
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: greetingText.bottom
        anchors.topMargin: 26
        color: Qt.rgba(1, 1, 1, 0.14)
        Rectangle {
            height: parent.height; radius: 1
            color: Qt.rgba(1, 1, 1, 0.85)
            width: parent.width * Math.min(1, Math.max(0.04, root.stage / 5))
            Behavior on width { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
        }
    }

    opacity: 0
    NumberAnimation on opacity { from: 0; to: 1; duration: 400; running: true }
}
