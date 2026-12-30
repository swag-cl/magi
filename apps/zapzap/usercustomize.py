# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later
#
# ZapZap has its own light palette, fixed, for its tabs, menus and settings. Python runs
# this file before the application (sitecustomize is taken: the runtime finds the application with it): when the palette is loaded, it takes the colors of
# MagiLight. If ZapZap changes inside, nothing happens and it keeps its own.
import importlib.abc
import importlib.util
import sys

MODULE = "zapzap.core.theme.theme_manager"
COLORS = {
    "window": "#f2f2f4", "button": "#f2f2f4", "base": "#fafafb", "alternate_base": "#eaeaed",
    "mid": "#d4d4da", "text": "#1d1d22", "button_text": "#1d1d22", "placeholder_text": "#46464e",
}


class MagiPalette(importlib.abc.MetaPathFinder):
    def find_spec(self, name, path=None, target=None):
        if name != MODULE:
            return None
        sys.meta_path.remove(self)
        spec = importlib.util.find_spec(name)
        if spec and spec.loader:
            load = spec.loader.exec_module

            def exec_module(module):
                load(module)
                try:
                    palette = module.ThemeManager._LIGHT_PALETTE_COLORS
                    palette.update({key: value for key, value in COLORS.items() if key in palette})
                except Exception:
                    pass

            spec.loader.exec_module = exec_module
        return spec


sys.meta_path.insert(0, MagiPalette())
