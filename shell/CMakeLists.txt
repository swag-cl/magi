# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later

# Builds only the redesigned Plasma components, from the upstream sources of the
# installed packages with patches/<package>.patch applied (see update.sh).

cmake_minimum_required(VERSION 3.24)
project(magi-plasma LANGUAGES C CXX)
set(PW_SRC "" CACHE PATH "Patched plasma-workspace source tree")
set(LP_SRC "" CACHE PATH "Patched libplasma source tree")
set(PA_SRC "" CACHE PATH "Patched plasma-pa source tree")
set(PD_SRC "" CACHE PATH "Patched powerdevil source tree")
set(DK_SRC "" CACHE PATH "Patched plasma-desktop source tree")
find_package(ECM 6.0 REQUIRED NO_MODULE)
set(CMAKE_MODULE_PATH ${ECM_MODULE_PATH})
include(KDEInstallDirs)
include(KDECMakeSettings)
include(KDECompilerSettings NO_POLICY_SCOPE)
include(ECMQtDeclareLoggingCategory)
include(ECMQmlModule)
set(CMAKE_CXX_STANDARD 23)
find_package(Qt6 REQUIRED COMPONENTS Gui Quick DBus WaylandClient)
find_package(Qt6WaylandClientPrivate REQUIRED NO_MODULE)
find_package(Qt6WaylandClient COMPONENTS Private)
find_package(KF6 REQUIRED COMPONENTS I18n Config CoreAddons GlobalAccel KIO Notifications Service WindowSystem Declarative WidgetsAddons)
find_package(ICU REQUIRED COMPONENTS i18n uc)
find_package(Plasma REQUIRED)
find_package(PlasmaQuick REQUIRED)
find_package(LibNotificationManager REQUIRED)
find_package(Wayland REQUIRED COMPONENTS Client)
find_package(PlasmaWaylandProtocols REQUIRED)
add_subdirectory(${PW_SRC}/applets/notifications notifications)
add_subdirectory(${PW_SRC}/components/calendar calendar)
add_subdirectory(${PW_SRC}/applets/digital-clock digital-clock)
add_subdirectory(${PW_SRC}/applets/mediacontroller mediacontroller)
add_subdirectory(cmake/osd osd)
add_subdirectory(cmake/extras extras)
add_subdirectory(${PA_SRC}/applet volume)
add_subdirectory(${PD_SRC}/applets/batterymonitor battery)

# System tray, for its popup transitions.
find_package(KF6 REQUIRED COMPONENTS StatusNotifierItem IconThemes JobWidgets XmlGui ItemModels)
find_package(Qt6 REQUIRED COMPONENTS GuiPrivate)
set(plasma-workspace_SOURCE_DIR ${PW_SRC})
add_subdirectory(${PW_SRC}/libdbusmenuqt dbusmenuqt)
# config-X11.h normally comes from the top-level plasma-workspace build.
include_directories(${CMAKE_SOURCE_DIR}/cmake/gen)
add_subdirectory(${PW_SRC}/applets/systemtray systemtray)
add_subdirectory(${DK_SRC}/applets/kickoff kickoff)
