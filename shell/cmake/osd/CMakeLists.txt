# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later

# On-screen display (volume, brightness…): the org.kde.plasma.workspace.osd QML module,
# as defined in plasma-workspace's shell/CMakeLists.txt.
set(S ${PW_SRC}/shell)
ecm_add_qml_module(plasmashell_osd URI "org.kde.plasma.workspace.osd" GENERATE_PLUGIN_SOURCE DEPENDENCIES QtQuick)
ecm_target_qml_sources(plasmashell_osd SOURCES ${S}/qml/Osd.qml ${S}/qml/OsdItem.qml)
ecm_finalize_qml_module(plasmashell_osd)
target_sources(plasmashell_osd PRIVATE ${S}/osdwindow.cpp ${S}/osdwindow.h)
target_link_libraries(plasmashell_osd PRIVATE Plasma::PlasmaQuick Wayland::Client)
qt6_generate_wayland_protocol_client_sources(plasmashell_osd PRIVATE_CODE FILES ${PLASMA_WAYLAND_PROTOCOLS_DIR}/plasma-shell.xml)
target_include_directories(plasmashell_osd PRIVATE ${S})
