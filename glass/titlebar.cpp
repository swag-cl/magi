// SPDX-FileCopyrightText: 2026 Sofía Amaro
// SPDX-License-Identifier: GPL-2.0-or-later

#include "titlebar.h"

#include <KConfig>
#include <KConfigGroup>
#include <QCryptographicHash>
#include <QDir>
#include <QFile>
#include <QGuiApplication>
#include <QStandardPaths>
#include <QTemporaryFile>
#include <QWindow>
#include <cstring>
#include <qpa/qplatformwindow_p.h>
#include <wayland-client.h>

#include "wayland-server-decoration-palette-client-protocol.h"

using namespace Qt::StringLiterals;

void TitleBars::connectToKWin()
{
    if (std::exchange(m_tried, true)) {
        return;
    }
    auto app = qGuiApp->nativeInterface<QNativeInterface::QWaylandApplication>();
    if (!app || !app->display()) {
        return;
    }
    // A queue of its own, not to handle the events of the application out of turn.
    wl_event_queue *queue = wl_display_create_queue(app->display());
    auto display = static_cast<wl_display *>(wl_proxy_create_wrapper(app->display()));
    wl_proxy_set_queue(reinterpret_cast<wl_proxy *>(display), queue);
    wl_registry *registry = wl_display_get_registry(display);
    wl_proxy_wrapper_destroy(display);
    static const wl_registry_listener listener{
        [](void *data, wl_registry *registry, uint32_t name, const char *interface, uint32_t) {
            if (std::strcmp(interface, org_kde_kwin_server_decoration_palette_manager_interface.name) == 0) {
                *static_cast<org_kde_kwin_server_decoration_palette_manager **>(data) = static_cast<org_kde_kwin_server_decoration_palette_manager *>(
                    wl_registry_bind(registry, name, &org_kde_kwin_server_decoration_palette_manager_interface, 1));
            }
        },
        [](void *, wl_registry *, uint32_t) {},
    };
    wl_registry_add_listener(registry, &listener, &m_manager);
    wl_display_roundtrip_queue(app->display(), queue);
    wl_registry_destroy(registry);
    // The manager has no events, and lives as long as the application: so does its queue.
}

// The colors in use, which may be tinted by the wallpaper, with a translucent title bar.
// Named after its contents: KWin reads each file once, and applications share it.
QString TitleBars::scheme() const
{
    if (m_opacity >= 100) {
        return QString();
    }
    const KConfig current(u"kdeglobals"_s);
    const QString folder = QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation) + "/magi-glass"_L1;
    QDir().mkpath(folder);
    QTemporaryFile draft(folder + "/XXXXXX"_L1);
    if (!draft.open()) {
        return QString();
    }
    draft.close();
    {
        KConfig copy(draft.fileName(), KConfig::SimpleConfig);
        const auto groups = current.groupList();
        for (const QString &name : groups) {
            if (name.startsWith("Colors:"_L1) || name.startsWith("ColorEffects:"_L1) || name == "WM"_L1 || name == "General"_L1 || name == "KDE"_L1) {
                const KConfigGroup from(&current, name);
                KConfigGroup to(&copy, name);
                const auto entries = from.entryMap();
                for (auto it = entries.begin(); it != entries.end(); ++it) {
                    to.writeEntry(it.key(), it.value());
                }
                const auto children = from.groupList();
                for (const QString &child : children) {
                    const auto more = from.group(child).entryMap();
                    for (auto it = more.begin(); it != more.end(); ++it) {
                        to.group(child).writeEntry(it.key(), it.value());
                    }
                }
            }
        }
        const auto translucent = [this](KConfigGroup group, const char *key) {
            if (QColor color = group.readEntry(key, QColor()); color.isValid()) {
                color.setAlphaF(m_opacity / 100.0);
                group.writeEntry(key, color);
            }
        };
        translucent(copy.group(u"Colors:Header"_s), "BackgroundNormal");
        translucent(copy.group(u"Colors:Header"_s).group(u"Inactive"_s), "BackgroundNormal");
        translucent(copy.group(u"WM"_s), "activeBackground");
        translucent(copy.group(u"WM"_s), "inactiveBackground");
        // Klassy draws the title bar again only if the palette changes, and the colors of the
        // title bar are not part of it: mark one that the decoration does not use.
        copy.group(u"Colors:View"_s).writeEntry("ForegroundVisited", QColor(m_opacity, 0, 0));
        copy.syncNow();
    }
    QFile written(draft.fileName());
    if (!written.open(QIODevice::ReadOnly)) {
        return QString();
    }
    const QString path = folder + u'/' + QString::fromLatin1(QCryptographicHash::hash(written.readAll(), QCryptographicHash::Sha1).toHex().left(16)) + ".colors"_L1;
    if (!QFile::exists(path)) {
        QFile::rename(draft.fileName(), path);
    }
    return path;
}

void TitleBars::setOpacity(int percent)
{
    m_opacity = percent;
    m_path = QFile::encodeName(scheme());
    for (auto palette : std::as_const(m_palettes)) {
        org_kde_kwin_server_decoration_palette_set_palette(palette, m_path.constData());
    }
}

void TitleBars::renew()
{
    // Plasma asks for a title bar in the new scheme, too, and KWin follows the last to come.
    const auto before = std::exchange(m_palettes, {});
    setOpacity(m_opacity);
    for (auto it = before.begin(); it != before.end(); ++it) {
        add(it.key());
        org_kde_kwin_server_decoration_palette_release(it.value());
    }
}

void TitleBars::add(QWindow *window)
{
    connectToKWin();
    if (!m_manager || m_palettes.contains(window)) {
        return;
    }
    auto native = window->nativeInterface<QNativeInterface::Private::QWaylandWindow>();
    if (!native || !native->surface()) {
        return;
    }
    auto palette = org_kde_kwin_server_decoration_palette_manager_create(m_manager, native->surface());
    org_kde_kwin_server_decoration_palette_set_palette(palette, m_path.constData());
    m_palettes.insert(window, palette);
}

void TitleBars::remove(QWindow *window)
{
    if (auto palette = m_palettes.take(window)) {
        org_kde_kwin_server_decoration_palette_release(palette);
    }
}
