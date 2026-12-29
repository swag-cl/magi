// SPDX-FileCopyrightText: 2026 Sofía Amaro
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QtPlugin>

class QWidget;
class QWindow;

// The part for Qt Quick lives in a module of its own, so that the applications without it do
// not have to load Qt Quick.
class QuickGlass
{
public:
    virtual ~QuickGlass() = default;
    virtual void setOpacity(int percent) = 0;
    virtual bool addWindow(QWindow *window) = 0; // true if it is glass
    virtual void addWidget(QWidget *widget) = 0; // a QQuickWidget in a glass window
};

Q_DECLARE_INTERFACE(QuickGlass, "cl.swag.magi.QuickGlass")
