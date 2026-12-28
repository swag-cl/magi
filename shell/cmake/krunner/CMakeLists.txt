# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later
#
# KRunner with the Magi window: upstream's main.cpp and view.cpp, untouched, with other QML.
find_package(KF6 REQUIRED COMPONENTS DBusAddons Crash Runner KCMUtils)
find_package(PlasmaActivities REQUIRED)
find_package(LayerShellQt REQUIRED)
find_package(Qt6 REQUIRED COMPONENTS Widgets)
find_package(LibKWorkspace REQUIRED)
set(src ${PW_SRC}/krunner)
set(krunner_SRCS ${src}/main.cpp ${src}/view.cpp ${src}/view.h)
qt_add_dbus_adaptor(krunner_SRCS ${src}/dbus/org.kde.krunner.App.xml ${src}/view.h View)
add_executable(magi-krunner ${krunner_SRCS})
ecm_add_qml_module(magi-krunner URI "org.kde.krunner.private.view" QML_FILES RunCommand.qml ResultRow.qml Heading.qml Glyph.qml DEPENDENCIES org.kde.plasma.core)
target_include_directories(magi-krunner PRIVATE ${src})
target_link_libraries(magi-krunner PRIVATE Qt6::Quick Qt6::Widgets KF6::KIOGui KF6::I18n Plasma::PlasmaQuick Plasma::Activities KF6::DBusAddons KF6::Crash KF6::Runner PW::KWorkspace LayerShellQt::Interface)
target_compile_definitions(magi-krunner PRIVATE -DPROJECT_VERSION="${Plasma_VERSION}" -DTRANSLATION_DOMAIN="krunner")
