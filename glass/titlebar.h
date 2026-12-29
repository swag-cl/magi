// SPDX-FileCopyrightText: 2026 Sofía Amaro
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QColor>
#include <QHash>
#include <QString>

class QWindow;
struct org_kde_kwin_server_decoration_palette;
struct org_kde_kwin_server_decoration_palette_manager;

// KWin draws the title bar, and cannot tell a glass window from a solid one. Each glass
// window asks for a copy of the current color scheme whose title bar has the same opacity;
// the rest keep the solid title bar of the system.
class TitleBars
{
public:
    void setOpacity(int percent); // for the windows shown already, too
    void renew(); // when the color scheme changes
    void add(QWindow *window); // once it has a surface
    void remove(QWindow *window); // before the surface goes away

private:
    void connectToKWin();
    QString scheme() const;

    int m_opacity = 100;
    bool m_tried = false;
    QByteArray m_path;
    org_kde_kwin_server_decoration_palette_manager *m_manager = nullptr;
    QHash<QWindow *, org_kde_kwin_server_decoration_palette *> m_palettes;
};
