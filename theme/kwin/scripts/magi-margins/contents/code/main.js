// SPDX-FileCopyrightText: 2026 Sofía Amaro
// SPDX-License-Identifier: GPL-2.0-or-later
//
// Decorations square the corners of a window that touches the edges of the screen, and a floating
// panel lands when a window comes near. A margin around tiled and maximized windows avoids both.

const gap = readConfig("Gap", 8);
const maximized = readConfig("Maximized", true);
const VERTICAL = 1, HORIZONTAL = 2;

// A floating panel reserves its own thickness but hangs one gap lower, and lands when a window
// is within one more gap and a pixel of it. That is what an edge with a panel needs on top.
function extra(area, screen) {
    const more = gap + 1;
    return {
        left: area.x > screen.x ? more : 0,
        top: area.y > screen.y ? more : 0,
        right: area.x + area.width < screen.x + screen.width ? more : 0,
        bottom: area.y + area.height < screen.y + screen.height ? more : 0
    };
}

function spread(window) {
    const tile = window.tile;
    // Only the halves and quarters of KWin: the tiles drawn by the user have a margin of their own.
    if (!tile || !tile.parent || tile.parent.layoutDirection !== undefined) return;
    const area = workspace.clientArea(KWin.MaximizeArea, window), more = extra(area, window.output.geometry);
    // Next to an edge KWin applies the whole padding, and half of it once the tile is moved away.
    const start = (px, size) => px ? (px + gap / 2) / size : 0;
    const left = start(more.left, area.width), right = 1 - start(more.right, area.width);
    const top = start(more.top, area.height), bottom = 1 - start(more.bottom, area.height);
    for (const t of tile.parent.tiles) {
        if (t.padding !== gap) t.padding = gap;
        const r = t.relativeGeometry;
        const x1 = r.x < 0.1 ? left : r.x, x2 = r.x + r.width > 0.9 ? right : r.x + r.width;
        const y1 = r.y < 0.1 ? top : r.y, y2 = r.y + r.height > 0.9 ? bottom : r.y + r.height;
        if (Math.abs(x1 - r.x) + Math.abs(y1 - r.y) + Math.abs(x2 - r.x - r.width) + Math.abs(y2 - r.y - r.height) > 1e-6)
            t.relativeGeometry = { x: x1, y: y1, width: x2 - x1, height: y2 - y1 };
    }
}

function inset(window, mode) {
    if (!mode || window.fullScreen || window.move || window.resize) return;
    const area = workspace.clientArea(KWin.MaximizeArea, window), more = extra(area, window.output.geometry);
    const now = window.frameGeometry;
    let { x, y, width, height } = now;
    if (mode & HORIZONTAL) { x = area.x + gap + more.left; width = area.width - 2 * gap - more.left - more.right; }
    if (mode & VERTICAL) { y = area.y + gap + more.top; height = area.height - 2 * gap - more.top - more.bottom; }
    window.frameGeometry = { x, y, width, height };
}

function watch(window) {
    if (!window.normalWindow && !window.dialog) return;
    window.tileChanged.connect(() => spread(window));
    spread(window);
    if (!maximized) return;
    // Right after KWin sets the size and before the application hears of it: one resize, not two.
    const soon = new QTimer();
    let wanted = window.maximizeMode; // what was asked for: the window takes a moment to comply
    soon.singleShot = true;
    soon.interval = 0;
    soon.timeout.connect(() => inset(window, wanted));
    window.maximizedAboutToChange.connect(mode => { wanted = mode; soon.start(); });
    // KWin goes back to the whole area when a panel or a screen changes.
    const check = () => {
        const mode = wanted, now = window.frameGeometry;
        if (!mode) return;
        const area = workspace.clientArea(KWin.MaximizeArea, window);
        if ((mode & HORIZONTAL && Math.abs(now.x - area.x) < 1) || (mode & VERTICAL && Math.abs(now.y - area.y) < 1)) inset(window, mode);
    };
    // Not at once: a window that goes full screen takes the size first, and says so a moment later.
    const settled = new QTimer();
    settled.singleShot = true;
    settled.interval = 50;
    settled.timeout.connect(check);
    window.frameGeometryChanged.connect(() => settled.start());
    window.fullScreenChanged.connect(check);
    check();
}

workspace.windowAdded.connect(watch);
workspace.windowList().forEach(watch);
