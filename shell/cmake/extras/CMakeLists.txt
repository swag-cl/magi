# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later

# org.kde.plasma.extras from libplasma's src/declarativeimports/plasmaextracomponents,
# without the documentation targets.
set(S ${LP_SRC}/src/declarativeimports/plasmaextracomponents)
ecm_add_qml_module(plasmaextracomponentsplugin VERSION 2.0 URI "org.kde.plasma.extras" GENERATE_PLUGIN_SOURCE DEPENDENCIES org.kde.plasma.core)
target_sources(plasmaextracomponentsplugin PRIVATE ${S}/qmenu.cpp ${S}/qmenuitem.cpp ${S}/qmenu.h ${S}/qmenuitem.h)
target_include_directories(plasmaextracomponentsplugin PRIVATE ${S} /usr/include/Plasma/plasma)
file(GLOB _qml RELATIVE ${S} ${S}/qml/*.qml)
set(_abs "")
foreach(f ${_qml})
    list(APPEND _abs ${S}/${f})
endforeach()
ecm_target_qml_sources(plasmaextracomponentsplugin SOURCES ${_abs})
file(GLOB _anim ${S}/qml/animations/*.qml)
ecm_target_qml_sources(plasmaextracomponentsplugin PATH animations SOURCES ${_anim})
ecm_target_qml_sources(plasmaextracomponentsplugin PRIVATE PATH private SOURCES ${S}/qml/private/BackgroundMetrics.qml)
target_link_libraries(plasmaextracomponentsplugin PRIVATE Qt6::Quick Qt6::Qml Qt6::Widgets KF6::WidgetsAddons Plasma::Plasma)
ecm_finalize_qml_module(plasmaextracomponentsplugin)
