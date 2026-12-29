// SPDX-FileCopyrightText: 2026 Sofía Amaro
// SPDX-License-Identifier: GPL-2.0-or-later
//
// Frosted glass windows for the Union widget style, which has no way to ask for them.
//
// The plugin answers to the name "Union" and is found first, through QT_PLUGIN_PATH. It
// loads the real style and lets it draw everything; it only makes the background of the
// windows translucent and asks KWin to blur what is behind. With Windows=100, or in an
// excluded application, it adds nothing.
//
// ~/.config/magiglassrc: [Glass] Windows=89, Exclude=app,app

#include "quick.h"
#include "titlebar.h"

#include <KConfigGroup>
#include <KConfigWatcher>
#include <KSharedConfig>
#include <KWindowEffects>
#include <QAbstractScrollArea>
#include <QApplication>
#include <QDialog>
#include <QDir>
#include <QEvent>
#include <QMainWindow>
#include <QPainter>
#include <QPluginLoader>
#include <QProxyStyle>
#include <QStyleFactory>
#include <QStyleOption>
#include <QStylePlugin>
#include <QPlatformSurfaceEvent>
#include <QWindow>

#include <dlfcn.h>

using namespace Qt::StringLiterals;

static constexpr char StatusBar[] = "_magi_glass_status_bar";
// Marks a widget that was made translucent when it was created, before its class was known.
static constexpr char Early[] = "_magi_glass_early";

static QStyle *realUnion()
{
    for (const QString &path : QCoreApplication::libraryPaths()) {
        const QString file = path + "/styles/UnionWidgetsStyle.so"_L1;
        if (!QFile::exists(file)) {
            continue;
        }
        if (auto plugin = qobject_cast<QStylePlugin *>(QPluginLoader(file).instance())) {
            if (QStyle *style = plugin->create(u"union"_s)) {
                return style;
            }
        }
    }
    QStyle *style = QStyleFactory::create(u"Breeze"_s);
    return style ? style : QStyleFactory::create(u"Fusion"_s);
}

class Glass : public QProxyStyle
{
    Q_OBJECT

public:
    explicit Glass(QStyle *base)
        : QProxyStyle(base)
        , m_config(KSharedConfig::openConfig(u"magiglassrc"_s, KConfig::NoGlobals))
        , m_watcher(KConfigWatcher::create(m_config))
    {
        load();
        // Shells draw their own glass; players and editors of video or images need a solid window.
        const QStringList never{u"plasmashell"_s, u"krunner"_s, u"magi-krunner"_s, u"kwin_wayland"_s, u"kscreenlocker_greet"_s, u"spectacle"_s,
                                u"vlc"_s, u"mpv"_s, u"obs"_s, u"krita"_s, u"kdenlive"_s, u"mixxx"_s,
                                u"dragon"_s, u"haruna"_s, u"kamoso"_s};
        const QString app = QFileInfo(QCoreApplication::applicationFilePath()).fileName();
        const QStringList more = KConfigGroup(m_config, u"Glass"_s).readEntry("Exclude", QStringList());
        if ((m_opacity >= 100 && !s_used) || !qApp || never.contains(app) || more.contains(app) || !QGuiApplication::platformName().startsWith("wayland"_L1)) {
            return;
        }
        // Once a window is translucent somebody has to paint it, even after going back to solid.
        m_active = s_used = true;
        m_titleBars.setOpacity(m_opacity);
        if (void *loaded = dlopen("libQt6Quick.so.6", RTLD_LAZY | RTLD_NOLOAD)) {
            dlclose(loaded);
            quick(); // before the first window
        }
        qApp->installEventFilter(this);
        connect(m_watcher.data(), &KConfigWatcher::configChanged, this, [this] {
            load();
            m_titleBars.setOpacity(m_opacity);
            if (m_quick) {
                m_quick->setOpacity(m_opacity);
            }
            const auto widgets = QApplication::topLevelWidgets();
            for (QWidget *widget : widgets) {
                if (isGlass(widget)) {
                    widget->update();
                }
            }
        });
    }

    using QProxyStyle::polish;
    void polish(QWidget *widget) override
    {
        QProxyStyle::polish(widget);
        if (!m_active) {
            return;
        }
        // Without an alpha channel in the surface, what is translucent would be black.
        const bool late = widget->testAttribute(Qt::WA_WState_Created) && !(widget->windowHandle() && widget->windowHandle()->format().hasAlpha());
        if (wants(widget) && !late) {
            widget->setAttribute(Qt::WA_TranslucentBackground);
        } else if (widget->property(Early).toBool()) {
            widget->setAttribute(Qt::WA_TranslucentBackground, false);
            widget->setAttribute(Qt::WA_NoSystemBackground, false);
        }
        widget->setProperty(Early, QVariant());
        if (widget->inherits("QStatusBar") || widget->inherits("DolphinStatusBar")) {
            widget->setProperty(StatusBar, true);
            clearStatusBar(widget);
        }
        if (isGlass(widget->window())) {
            clear(widget);
        }
    }

    void drawPrimitive(PrimitiveElement element, const QStyleOption *option, QPainter *painter, const QWidget *widget) const override
    {
        // Striped lists: a trace of the text color, since an opaque band would cover the glass.
        if (m_active && element == PE_PanelItemViewRow && widget && isGlass(widget->window())) {
            if (auto item = qstyleoption_cast<const QStyleOptionViewItem *>(option); item && item->features.testFlag(QStyleOptionViewItem::Alternate)) {
                QColor stripe = item->palette.color(QPalette::Text);
                stripe.setAlphaF(0.04);
                painter->fillRect(item->rect, stripe);
                QStyleOptionViewItem plain(*item);
                plain.features.setFlag(QStyleOptionViewItem::Alternate, false);
                QProxyStyle::drawPrimitive(element, &plain, painter, widget);
                return;
            }
        }
        QProxyStyle::drawPrimitive(element, option, painter, widget);
    }

    bool eventFilter(QObject *object, QEvent *event) override
    {
        switch (event->type()) {
        case QEvent::Create:
            // Some windows get their surface in their constructor, too early for polish().
            if (object->isWidgetType()) {
                auto widget = static_cast<QWidget *>(object);
                if (!widget->parentWidget() && widget->windowType() == Qt::Window) {
                    widget->setAttribute(Qt::WA_TranslucentBackground);
                    widget->setProperty(Early, true);
                }
            }
            break;
        case QEvent::Paint:
            if (object->isWidgetType() && isGlass(static_cast<QWidget *>(object))) {
                auto widget = static_cast<QWidget *>(object);
                QPainter painter(widget);
                painter.setCompositionMode(QPainter::CompositionMode_Source);
                painter.fillRect(widget->rect(), tint(widget->palette().color(QPalette::Window), widget->isFullScreen()));
            }
            break;
        case QEvent::Resize:
            if (object->isWidgetType() && object->property(StatusBar).toBool()) {
                clearStatusBar(static_cast<QWidget *>(object));
            }
            break;
        case QEvent::PaletteChange:
            // Dolphin gives its color to a view when it becomes the active one.
            if (object->isWidgetType() && isGlass(static_cast<QWidget *>(object)->window())) {
                clear(static_cast<QWidget *>(object));
            }
            break;
        case QEvent::Show:
            // Also what is added to a window already open, such as a tab or a split view.
            if (object->isWidgetType() && !static_cast<QWidget *>(object)->isWindow() && isGlass(static_cast<QWidget *>(object)->window())) {
                clear(static_cast<QWidget *>(object));
                addQuick(static_cast<QWidget *>(object));
            }
            if (object->isWidgetType() && isGlass(static_cast<QWidget *>(object))) {
                auto widget = static_cast<QWidget *>(object);
                const auto children = widget->findChildren<QWidget *>();
                for (QWidget *child : children) {
                    clear(child);
                    addQuick(child);
                }
                if (widget->windowHandle()) {
                    KWindowEffects::enableBlurBehind(widget->windowHandle(), true);
                }
            }
            break;
        case QEvent::Expose:
            if (object->isWindowType()) {
                auto window = static_cast<QWindow *>(object);
                if (window->isExposed() && !window->parent()) {
                    if (window->inherits("QQuickWindow") && quick() && m_quick->addWindow(window)) {
                        KWindowEffects::enableBlurBehind(window, true);
                        m_titleBars.add(window);
                        break;
                    }
                    const auto widgets = QApplication::topLevelWidgets();
                    for (QWidget *widget : widgets) {
                        if (widget->windowHandle() == window && isGlass(widget)) {
                            m_titleBars.add(window);
                            break;
                        }
                    }
                }
            }
            break;
        case QEvent::Hide:
        case QEvent::PlatformSurface:
            // The surface is new the next time it is shown.
            if (object->isWindowType()
                && (event->type() == QEvent::Hide
                    || static_cast<QPlatformSurfaceEvent *>(event)->surfaceEventType() == QPlatformSurfaceEvent::SurfaceAboutToBeDestroyed)) {
                m_titleBars.remove(static_cast<QWindow *>(object));
            }
            break;
        case QEvent::ApplicationPaletteChange:
            // Light and dark: once, with the new colors already in place.
            if (object == qApp && !std::exchange(m_recolor, true)) {
                QMetaObject::invokeMethod(this, [this] {
                    m_recolor = false;
                    m_titleBars.renew();
                }, Qt::QueuedConnection);
            }
            break;
        default:
            break;
        }
        return false;
    }

private:
    void load()
    {
        m_config->reparseConfiguration();
        m_opacity = std::clamp(KConfigGroup(m_config, u"Glass"_s).readEntry("Windows", 100), 30, 100);
    }
    QColor tint(QColor color, bool solid = false) const
    {
        color.setAlphaF(solid ? 1.0 : m_opacity / 100.0);
        return color;
    }
    static bool wants(const QWidget *widget)
    {
        return widget->isWindow() && (qobject_cast<const QMainWindow *>(widget) || qobject_cast<const QDialog *>(widget));
    }
    static bool isGlass(const QWidget *widget)
    {
        return wants(widget) && widget->testAttribute(Qt::WA_TranslucentBackground);
    }
    // Panes with the same color as the window would hide the glass, or tint it twice.
    static void clear(QWidget *widget)
    {
        if (auto area = qobject_cast<QAbstractScrollArea *>(widget)) {
            widget = area->viewport();
        }
        if (widget && !widget->isWindow() && widget->autoFillBackground()
            && widget->palette().color(widget->backgroundRole()).rgb() == widget->window()->palette().color(QPalette::Window).rgb()) {
            widget->setAutoFillBackground(false);
        }
    }
    // Dolphin fills it with the window color. It is needed when the bar is a small box over the files.
    static void clearStatusBar(QWidget *bar)
    {
        const bool box = bar->inherits("DolphinStatusBar") && bar->parentWidget() && bar->width() < bar->parentWidget()->width() - 40;
        QPalette palette; // the rest follows the application, light or dark
        if (!box) {
            palette.setColor(QPalette::Window, Qt::transparent);
        }
        if (box == bar->testAttribute(Qt::WA_SetPalette)) {
            bar->setPalette(palette);
        }
    }
    QuickGlass *quick()
    {
        if (!std::exchange(m_quickTried, true)) {
            for (const QString &path : QCoreApplication::libraryPaths()) {
                if (const QString file = path + "/magiglass/quick.so"_L1; QFile::exists(file)) {
                    m_quick = qobject_cast<QuickGlass *>(QPluginLoader(file).instance());
                    break;
                }
            }
            if (m_quick) {
                m_quick->setOpacity(m_opacity);
            }
        }
        return m_quick;
    }
    void addQuick(QWidget *widget)
    {
        if (widget->inherits("QQuickWidget") && quick()) {
            m_quick->addWidget(widget);
        }
    }
    KSharedConfig::Ptr m_config;
    KConfigWatcher::Ptr m_watcher;
    TitleBars m_titleBars;
    QuickGlass *m_quick = nullptr;
    bool m_quickTried = false;
    int m_opacity = 100;
    bool m_recolor = false;
    bool m_active = false;
    static inline bool s_used = false;
};

class GlassPlugin : public QStylePlugin
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QStyleFactoryInterface_iid FILE "glass.json")

public:
    QStyle *create(const QString &) override
    {
        return new Glass(realUnion());
    }
};

#include "glass.moc"
