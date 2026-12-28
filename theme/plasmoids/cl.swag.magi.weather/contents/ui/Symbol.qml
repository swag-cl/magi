/*
    SPDX-FileCopyrightText: 2026 Sofía Amaro

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import org.kde.kirigami as Kirigami

Kirigami.Icon {
    property string name
    property int size: 20
    implicitWidth: size; implicitHeight: size; width: size; height: size
    source: name ? Qt.resolvedUrl("icons/magi-" + name + ".svg") : ""
    isMask: true; color: Kirigami.Theme.textColor
}
