/*
    SPDX-FileCopyrightText: 2026 Sofía Amaro

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Escape goes back to the clock, and does not turn the screen off. It is loaded apart: without
// the module, Escape does what it does in Plasma.
import QtQuick
import "keys"

Item {
    function hold(): void {
        rest.stop();
        key.held = true;
    }
    EscapeKey {
        id: key
        onReleased: rest.restart()
    }
    // One more by mistake, while the clock is on its way, does nothing.
    Timer {
        id: rest
        interval: 900
        onTriggered: key.held = false
    }
}
