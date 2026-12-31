// SPDX-FileCopyrightText: 2026 Sofía Amaro
// SPDX-License-Identifier: GPL-2.0-or-later
//
// The screen locker turns the screen off when Escape is released, before the lock screen
// can know of it. While "held" is set, that key goes no further. No other one is looked at.
#include <QCoreApplication>
#include <QKeyEvent>
#include <QQmlExtensionPlugin>
#include <qqml.h>

class EscapeKey : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool held MEMBER m_held NOTIFY heldChanged)

public:
    explicit EscapeKey(QObject *parent = nullptr)
        : QObject(parent)
    {
        qApp->installEventFilter(this);     // the last one that comes is the first that looks
    }

    bool eventFilter(QObject *, QEvent *event) override
    {
        if (!m_held || event->type() != QEvent::KeyRelease) {
            return false;
        }
        auto key = static_cast<QKeyEvent *>(event);
        if (key->key() != Qt::Key_Escape) {
            return false;
        }
        if (!key->isAutoRepeat()) {
            Q_EMIT released();
        }
        return true;
    }

Q_SIGNALS:
    void heldChanged();
    void released();

private:
    bool m_held = false;
};

class KeysPlugin : public QQmlExtensionPlugin
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QQmlExtensionInterface_iid)

public:
    void registerTypes(const char *uri) override
    {
        qmlRegisterType<EscapeKey>(uri, 1, 0, "EscapeKey");
    }
};

#include "keys.moc"
