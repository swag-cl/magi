// SPDX-FileCopyrightText: 2026 Sofía Amaro
// SPDX-License-Identifier: GPL-2.0-or-later
//
// Glass for Kirigami: System Settings, Discover, the system monitor.
//
// The window gets the tint. The pages on top paint the same color again, opaque, and it is
// taken away from them before each frame is drawn, so that new pages never flash.

#include "quick.h"

#include <QGuiApplication>
#include <QHash>
#include <QJSValue>
#include <QPalette>
#include <QQuickItem>
#include <QQuickWidget>
#include <QQuickWindow>

static constexpr float Solid = 254 / 255.0f;
static constexpr char Hidden[] = "_magi_glass_hidden";

class QuickGlassPlugin : public QObject, public QuickGlass
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID "cl.swag.magi.QuickGlass")
    Q_INTERFACES(QuickGlass)

public:
    QuickGlassPlugin()
    {
        // The surface needs an alpha channel from the start.
        QQuickWindow::setDefaultAlphaBuffer(true);
    }

    void setOpacity(int percent) override
    {
        m_opacity = percent;
        for (auto it = m_windows.cbegin(); it != m_windows.cend(); ++it) {
            it.key()->update();
        }
    }

    bool addWindow(QWindow *window) override
    {
        auto quick = qobject_cast<QQuickWindow *>(window);
        if (!quick) {
            return false;
        }
        if (m_windows.contains(quick)) {
            return true;
        }
        // Not the menus and tooltips, nor windows that have a transparency of their own.
        if (!quick->inherits("QQuickApplicationWindow") || (quick->type() != Qt::Window && quick->type() != Qt::Dialog) || quick->color().alpha() < 255
            || !quick->format().hasAlpha()) {
            return false;
        }
        watch(quick, Window);
        return true;
    }

    void addWidget(QWidget *widget) override
    {
        auto view = qobject_cast<QQuickWidget *>(widget);
        if (view && !m_windows.contains(view->quickWindow())) {
            watch(view->quickWindow(), view->testAttribute(Qt::WA_AlwaysStackOnTop) ? OnTop : Embedded);
        }
    }

private:
    enum Kind {
        Window,
        Embedded, // makes a hole in the window that holds it, so it needs the tint again
        OnTop, // blends with that window: the modules of System Settings
    };
    struct State {
        QColor base;
        Kind kind;
    };

    void watch(QQuickWindow *window, Kind kind)
    {
        m_windows.insert(window, {window->color(), kind});
        connect(window, &QObject::destroyed, this, [this, window] {
            m_windows.remove(window);
        });
        // With an opaque color, even for a moment, Qt may declare the whole surface opaque, and
        // never takes it back: KWin would leave black behind the glass.
        connect(window, &QQuickWindow::colorChanged, this, [this, window] {
            tint(window);
        });
        connect(window, &QQuickWindow::afterAnimating, this, [this, window] {
            paint(window);
        });
        paint(window);
        window->update();
    }

    void paint(QQuickWindow *window)
    {
        if (m_windows.contains(window)) {
            tint(window);
            clear(window->contentItem(), m_windows[window].base.rgb());
        }
    }

    void tint(QQuickWindow *window)
    {
        const auto it = m_windows.find(window);
        if (it == m_windows.end()) {
            return;
        }
        if (it->kind != Window) {
            it->base = QGuiApplication::palette().color(QPalette::Window);
        } else if (window->color().alpha() == 255) {
            it->base = window->color(); // also after a change of color scheme
        }
        QColor tint = it->base;
        // Qt Quick clears the window with the color as it is, and wants it already multiplied.
        const float alpha = it->kind == OnTop ? 0.0f : window->visibility() == QWindow::FullScreen ? Solid : std::min(m_opacity / 100.0f, Solid);
        tint.setRgbF(tint.redF() * alpha, tint.greenF() * alpha, tint.blueF() * alpha, alpha);
        if (window->color() != tint) {
            window->setColor(tint);
        }
    }

    static void clear(QQuickItem *item, QRgb base)
    {
        const auto children = item->childItems();
        for (QQuickItem *child : children) {
            if (!child->isVisible() || floats(child, item)) {
                continue;
            }
            if (child->flags().testFlag(QQuickItem::ItemHasContents) && child->width() >= 40 && child->height() >= 20) {
                if (child->inherits("QQuickRectangle")) {
                    if (QColor color = child->property("color").value<QColor>(); color.alpha() == 255 && color.rgb() == base) {
                        color.setAlpha(0);
                        child->setProperty("color", color); // its binding stays, and gives the new color when it changes
                    }
                } else if (child->inherits("Union::Quick::StyledRectangle") && !item->inherits("QQuickAbstractButton")) {
                    // The background that the Union style gives to pages, tool bars and side bars.
                    const bool same = unionColor(child) == QColor(base);
                    if (same && child->opacity() == 1) {
                        child->setOpacity(0);
                        child->setProperty(Hidden, true);
                    } else if (!same && child->property(Hidden).toBool()) {
                        child->setOpacity(1);
                        child->setProperty(Hidden, QVariant());
                    }
                }
            }
            clear(child, base);
        }
    }

    static QColor unionColor(const QObject *item)
    {
        for (const char *name : {"style", "properties", "background"}) {
            item = item->property(name).value<QObject *>();
            if (!item) {
                return {};
            }
        }
        const QVariant color = item->property("color");
        return color.canConvert<QJSValue>() ? color.value<QJSValue>().toVariant().value<QColor>() : color.value<QColor>();
    }

    // What lies over other content needs its background: dialogs, menus, headers over a list.
    static bool floats(const QQuickItem *item, const QQuickItem *parent)
    {
        if (parent->inherits("QQuickOverlay")) {
            // Except a side bar, which has its own place.
            const QObject *popup = item->parent();
            return !(popup && popup->inherits("QQuickDrawer") && !popup->property("modal").toBool());
        }
        return item->z() > 0 && parent->parentItem() && parent->parentItem()->inherits("QQuickFlickable");
    }

    QHash<QQuickWindow *, State> m_windows;
    int m_opacity = 100;
};

#include "quick.moc"
