# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later

# The audio shortcuts service of plasma-pa (a kded module that handles the volume
# keys), as defined in plasma-pa's src/CMakeLists.txt and src/kded/CMakeLists.txt.
# The plasma-volume library it uses is built as a private static library, so the
# installed one is left untouched.
set(S ${PA_SRC}/src)
# plasma-pa builds without these.
remove_definitions(-DQT_NO_CAST_FROM_ASCII -DQT_NO_CAST_TO_ASCII -DQT_NO_CAST_FROM_BYTEARRAY)
find_package(Qt6 REQUIRED COMPONENTS Widgets)
find_package(KF6 REQUIRED COMPONENTS DBusAddons StatusNotifierItem)
find_package(KF6PulseAudioQt 1.6.0 REQUIRED)
find_package(Canberra REQUIRED)
find_package(PkgConfig REQUIRED)
pkg_check_modules(LIBPULSE libpulse REQUIRED IMPORTED_TARGET)
pkg_check_modules(LIBPULSE_MAINLOOP libpulse-mainloop-glib REQUIRED IMPORTED_TARGET)
pkg_check_modules(GIO gio-2.0 REQUIRED IMPORTED_TARGET)

set(volume_SRCS
    ${S}/modulemanager.cpp ${S}/volumemonitor.cpp ${S}/canberracontext.cpp ${S}/speakertest.cpp
    ${S}/gsettingsitem.cpp ${S}/soundthemeconfig.cpp ${S}/volumefeedback.cpp ${S}/audioicon.cpp
    ${S}/preferreddevice.cpp ${S}/devicerenamemodel.cpp ${S}/devicerenamesaver.cpp
    ${S}/percentvalidator.cpp ${S}/microphonetest.cpp)
ecm_qt_declare_logging_category(volume_SRCS HEADER debug.h IDENTIFIER PLASMAPA
    CATEGORY_NAME log_plasmapa DESCRIPTION "Plasma pa")
qt_add_dbus_interface(volume_SRCS ${S}/qml/org.freedesktop.DBus.Properties.xml org.freedesktop.DBus.Properties)
set_property(SOURCE ${S}/dbus/osdService.xml APPEND PROPERTY CLASSNAME OsdServiceInterface)
qt_add_dbus_interface(volume_SRCS ${S}/dbus/osdService.xml osdservice)
add_library(magi-plasma-volume STATIC ${volume_SRCS})
kconfig_add_kcfg_files(magi-plasma-volume GENERATE_MOC ${S}/globalconfig.kcfgc)
set_target_properties(magi-plasma-volume PROPERTIES POSITION_INDEPENDENT_CODE ON)
target_compile_definitions(magi-plasma-volume PUBLIC TRANSLATION_DOMAIN="kcm_pulseaudio")
target_include_directories(magi-plasma-volume PUBLIC ${S} ${CMAKE_CURRENT_BINARY_DIR})
target_link_libraries(magi-plasma-volume PUBLIC
    Qt::Core Qt::Gui Qt::DBus Qt::Quick Qt::Widgets
    KF6::GlobalAccel KF6::I18n KF6::StatusNotifierItem KF6::ConfigCore KF6::ConfigGui KF6::CoreAddons
    KF6::PulseAudioQt Canberra::Canberra PkgConfig::LIBPULSE PkgConfig::LIBPULSE_MAINLOOP PkgConfig::GIO)

kcoreaddons_add_plugin(audioshortcutsservice
    SOURCES
        ${S}/kded/audioshortcutsservice.cpp
        ${S}/kded/mutedmicrophonereminder.cpp
        ${S}/kded/KDBusPropertiesChangedAdaptor.cpp
    INSTALL_NAMESPACE "kf6/kded")
target_link_libraries(audioshortcutsservice magi-plasma-volume Qt::Qml KF6::DBusAddons)
