# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later

# The audio engine: a LADSPA plugin for PipeWire's filter-chain.
add_library(magi-dsp MODULE magi_dsp.cpp)
set_target_properties(magi-dsp PROPERTIES PREFIX "" LIBRARY_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/bin/ladspa
    CXX_VISIBILITY_PRESET default)
target_compile_options(magi-dsp PRIVATE -O3 -fno-math-errno -Wno-old-style-cast)
