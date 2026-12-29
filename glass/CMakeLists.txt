# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later
cmake_minimum_required(VERSION 3.20)
project(magi-glass C CXX)
set(CMAKE_CXX_STANDARD 20)
set(CMAKE_AUTOMOC ON)
if(NOT CMAKE_BUILD_TYPE)
    set(CMAKE_BUILD_TYPE Release)
endif()
find_package(Qt6 REQUIRED COMPONENTS Widgets GuiPrivate WaylandClient QuickWidgets)
find_package(PlasmaWaylandProtocols REQUIRED)
find_library(WAYLAND_CLIENT wayland-client REQUIRED)
find_package(KF6WindowSystem REQUIRED)
find_package(KF6Config REQUIRED)
add_library(magiglass MODULE glass.cpp titlebar.cpp)
qt6_generate_wayland_protocol_client_sources(magiglass PRIVATE_CODE FILES
    ${PLASMA_WAYLAND_PROTOCOLS_DIR}/server-decoration-palette.xml)
target_compile_definitions(magiglass PRIVATE QT_NO_CAST_FROM_ASCII QT_NO_KEYWORDS)
target_link_libraries(magiglass PRIVATE Qt6::Widgets Qt6::GuiPrivate ${WAYLAND_CLIENT} KF6::WindowSystem KF6::ConfigGui)

# Kirigami applications.
add_library(magiglassquick MODULE quick.cpp)
target_compile_definitions(magiglassquick PRIVATE QT_NO_CAST_FROM_ASCII QT_NO_KEYWORDS)
target_link_libraries(magiglassquick PRIVATE Qt6::QuickWidgets)

# Firefox and Thunderbird use GTK 3.
find_package(PkgConfig REQUIRED)
pkg_check_modules(GTK3 REQUIRED IMPORTED_TARGET gtk+-3.0 wayland-client)
pkg_get_variable(WAYLAND_PROTOCOLS_DIR wayland-protocols pkgdatadir)
find_program(WAYLAND_SCANNER wayland-scanner REQUIRED)
set(protocols)
foreach(protocol
        "background-effect|${WAYLAND_PROTOCOLS_DIR}/staging/ext-background-effect/ext-background-effect-v1.xml"
        "palette|${PLASMA_WAYLAND_PROTOCOLS_DIR}/server-decoration-palette.xml")
    string(REPLACE "|" ";" protocol "${protocol}")
    list(GET protocol 0 name)
    list(GET protocol 1 xml)
    set(output "${CMAKE_CURRENT_BINARY_DIR}/gtk/${name}")
    add_custom_command(OUTPUT "${output}-client-protocol.h" "${output}-protocol.c"
        COMMAND ${CMAKE_COMMAND} -E make_directory "${CMAKE_CURRENT_BINARY_DIR}/gtk"
        COMMAND ${WAYLAND_SCANNER} client-header "${xml}" "${output}-client-protocol.h"
        COMMAND ${WAYLAND_SCANNER} private-code "${xml}" "${output}-protocol.c"
        DEPENDS "${xml}")
    list(APPEND protocols "${output}-client-protocol.h" "${output}-protocol.c")
endforeach()
add_library(magiblur MODULE gtkblur.c ${protocols})
set_target_properties(magiblur PROPERTIES AUTOMOC OFF C_VISIBILITY_PRESET hidden)
target_include_directories(magiblur PRIVATE "${CMAKE_CURRENT_BINARY_DIR}/gtk")
target_link_libraries(magiblur PRIVATE PkgConfig::GTK3 m)
