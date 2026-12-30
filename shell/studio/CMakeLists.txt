# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later

# The Studio: the sound settings in a window of their own, with the same parts as the volume popup.
find_package(Qt6 REQUIRED COMPONENTS Widgets Quick QuickControls2)
add_executable(magi-studio main.cpp)
set(shared Chip EqBand EqCurve MagiAudio PresetPanel Reveal Segments SignalPath SoundCard SoundModule SoundParam ToneControls)
set(files Main.qml)
foreach(name ${shared})
    set_source_files_properties(${PA_SRC}/applet/${name}.qml PROPERTIES QT_RESOURCE_ALIAS ${name}.qml)
    list(APPEND files ${PA_SRC}/applet/${name}.qml)
endforeach()
qt_policy(SET QTP0001 NEW)
qt_policy(SET QTP0004 NEW)
qt_add_qml_module(magi-studio URI cl.swag.magi.studio QML_FILES ${files} NO_LINT)
target_link_libraries(magi-studio PRIVATE Qt6::Widgets Qt6::Quick Qt6::QuickControls2 KF6::I18n KF6::I18nQml)
