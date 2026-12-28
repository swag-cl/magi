/*
    SPDX-FileCopyrightText: 2026 Sofía Amaro

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import org.kde.plasma.components as PlasmaComponents3

// The name of a group. The list places it: a row that grew to hold its own heading would
// change height while the list is being filled, and leave rows of the previous search behind.
Item {
    id: heading
    required property string section
    width: ListView.view?.width ?? 0
    height: 28
    PlasmaComponents3.Label {
        x: 12; anchors { bottom: parent.bottom; bottomMargin: 4 }
        text: heading.section; textFormat: Text.PlainText; opacity: 0.75
        font { pixelSize: 12; weight: Font.DemiBold }
    }
}
