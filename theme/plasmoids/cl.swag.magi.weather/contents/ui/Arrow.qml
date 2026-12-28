/*
    SPDX-FileCopyrightText: 2026 Sofía Amaro

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Shapes
import org.kde.kirigami as Kirigami

// Wind arrow: points up, to be rotated.
Shape {
    implicitWidth: 14; implicitHeight: 14; width: 14; height: 14; opacity: 0.85
    preferredRendererType: Shape.CurveRenderer
    ShapePath { strokeWidth: 0; strokeColor: "transparent"; fillColor: Kirigami.Theme.textColor; startX: 7; startY: 0.5; PathLine { x: 11.5; y: 13 } PathLine { x: 7; y: 10 } PathLine { x: 2.5; y: 13 } PathLine { x: 7; y: 0.5 } }
}
