/*
    SPDX-FileCopyrightText: 2026 Sofía Amaro

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import org.kde.kirigami as Kirigami

Text {
    color: Kirigami.Theme.textColor
    font.family: Kirigami.Theme.defaultFont.family
    font.pixelSize: 13
    font.weight: Font.Normal
    textFormat: Text.PlainText
    elide: Text.ElideRight
}
