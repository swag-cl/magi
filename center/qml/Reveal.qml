// SPDX-FileCopyrightText: 2026 Sofía Amaro
// SPDX-License-Identifier: GPL-2.0-or-later
pragma ComponentBehavior: Bound

import QtQuick
import org.kde.kirigami as Kirigami

// Content that slides open when it is needed and takes no room when it is not.
Item {
    id: root

    property bool open: false
    default property alias content: holder.data

    implicitHeight: open ? holder.childrenRect.height : 0
    opacity: open ? 1 : 0
    visible: height > 0
    clip: true
    Behavior on implicitHeight {
        NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
    }
    Behavior on opacity {
        NumberAnimation { duration: Kirigami.Units.longDuration }
    }
    Item {
        id: holder
        width: root.width
        height: childrenRect.height
    }
}
