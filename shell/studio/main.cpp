// SPDX-FileCopyrightText: 2026 Sofía Amaro
// SPDX-License-Identifier: GPL-2.0-or-later

#include <KLocalizedQmlContext>
#include <KLocalizedString>
#include <QApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>

using namespace Qt::StringLiterals;

int main(int argc, char **argv)
{
    QApplication app(argc, argv);
    KLocalizedString::setApplicationDomain("cl.swag.magi");
    app.setDesktopFileName(u"cl.swag.magi.studio"_s);
    app.setApplicationDisplayName(i18nc("@title:window", "Sound Studio"));
    app.setWindowIcon(QIcon::fromTheme(u"cl.swag.magi.studio"_s));
    if (qEnvironmentVariableIsEmpty("QT_QUICK_CONTROLS_STYLE")) {
        QQuickStyle::setStyle(u"org.kde.desktop"_s);
    }
    QQmlApplicationEngine engine;
    KLocalization::setupLocalizedContext(&engine);
    engine.loadFromModule("cl.swag.magi.studio", "Main");
    return engine.rootObjects().isEmpty() ? 1 : app.exec();
}
