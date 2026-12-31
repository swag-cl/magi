<!--
    SPDX-FileCopyrightText: 2026 Sofía Amaro
    SPDX-License-Identifier: CC0-1.0
-->

# Magi

Magi is a complete theme for KDE Plasma 6 on GNU/Linux, in a light and a dark
variant.  Besides the usual theme packages (Plasma style, colors, window
decoration, icons, sounds), it includes a small set of patches to Plasma's own
applets: notifications, calendar, volume, battery, media player, system tray
and application launcher.  They are rebuilt from the upstream sources of the
installed Plasma and loaded in place of the stock ones, without touching any
system file.

Magi is free software, distributed under the terms of the GNU General Public
License.  See [Copying](#copying).

![Magi, a complete theme for KDE Plasma 6](screenshots/social-preview.png)

## Contents

- [Features](#features)
- [Requirements](#requirements)
- [Installation](#installation)
- [Usage](#usage)
- [Configuration](#configuration)
- [Uninstallation](#uninstallation)
- [Reporting bugs](#reporting-bugs)
- [Contributing](#contributing)
- [Authors and acknowledgments](#authors-and-acknowledgments)
- [Copying](#copying)

## Features

### Design

Magi takes the care and restraint of mid-2010s desktops as a reference without
copying their look:

- **Continuous surfaces.**  One tone per window, title bar included: no
  stripes, separators or dark outlines.
- **Same corners everywhere.**  Windows, menus and pills share one radius, top
  and bottom, also when a window is maximized or next to an edge.
- **Subtle translucency.**  The top panel lets the wallpaper through.  Windows
  are solid unless you ask for [glass](#glass).
- **The wallpaper sets the accent color.**
- **Black or white status, full-color applications.**  The status and
  notification area uses filled glyphs in a single color, white on dark and
  black on light.  The task manager, the launcher, folders and files are always
  in full color: that is what gives Magi its character.
- **Light is not white.**  The light variant is a very light gray (`#f2f2f4`),
  close to neutral: white is left for what has to stand out.
- **Short, organic sounds.**  Wood, water and reed timbres, each kind of event
  with its own sound.

| Light | Dark |
|---|---|
| ![The desktop in the light variant](screenshots/desktop-light.jpg) | ![The desktop in the dark variant](screenshots/desktop-dark.jpg) |

![Sound page of the volume applet, in Simple and Pro](screenshots/volume.png)

| Battery and power profiles | Media player |
|---|---|
| ![Battery and power profiles](screenshots/battery.png) | ![Media player](screenshots/music.png) |

### Theme

- **Plasma style** (`theme/desktoptheme`): translucent panel, dialogs and
  pill-shaped highlights.  Derived from Layan.
- **Global themes** (`theme/look-and-feel`): apply everything at once.  Include
  a splash screen of rotating wireframe solids.
- **Color schemes** (`theme/color-schemes`): single-tone palettes.
- **Widget style** (`theme/union/magi`): a
  [Union](https://invent.kde.org/plasma/union) CSS style on top of Breeze.
- **Window decoration** (`theme/klassy`): settings for
  [Klassy](https://github.com/paulmcauley/klassy).  Round traffic-light buttons
  with the glyph on hover, gray in inactive windows; 10 px radius and a soft
  shadow.  An Aurorae fallback is in `theme/aurorae`.
- **Window margins** (`theme/kwin/scripts/magi-margins`): a small margin around
  maximized and tiled windows.  They keep their round corners, and the floating
  panel keeps floating.
- **Glass** (`glass/`): translucent windows with the background blurred, in
  four levels.
- **Icons** (generated): a family of 154 solid symbols drawn for Magi
  (`tools/symbols`) for the panel and the system indicators, and Kora for
  everything else, plus a light variant.
- **Sounds** (`theme/sounds/Magi`): 49 sounds synthesized from scratch.
- **Wallpapers** (`theme/wallpapers`): Magi, a soft torus knot in misty lilac
  rendered with Blender, and Magi Bauhaus, Magi Dunes and Magi Y2K.  All have
  light and dark images, and Plasma switches with the color scheme.
- **Fonts** (`theme/fontconfig`): [Inter](https://rsms.me/inter) for the whole
  interface, also as the generic `sans-serif` and `system-ui` font.  The
  monospace font is left alone.
- **Lock and logout screens** (`lockscreen/`): blurred and dimmed wallpaper, pill
  password field, fingerprint indicator.  With
  [Magi Clock](https://github.com/swag-cl/magi-clock), an analogue clock fills
  the screen and becomes a watch beside the prompt.
- **Text editor** (`theme/syntax-highlighting`): syntax highlighting themes for
  Kate and KWrite.

| Lock screen with Magi Clock, by day | By night |
|---|---|
| ![Lock screen by day](screenshots/lock-day.jpg) | ![Lock screen by night](screenshots/lock-night.jpg) |

### Mini applications

Most of them are turned on and off in the Apps page of the
[control center](#control-center).

- **[Clock](https://github.com/swag-cl/magi-clock)**: an analogue clock for the
  lock screen.  It has its own repository: cloned next to this one, it is
  installed from Apps.
- **[Meters](theme/plasmoids/cl.swag.magi.meters)**: CPU, memory and
  temperature bars for the panel.
- **[Weather](theme/plasmoids/cl.swag.magi.weather)**: seven-day forecast made
  for the mountains, with hourly charts, freezing level, and wind and
  temperature by altitude.  Finds summits and huts by name.
- **[Clipboard](theme/plasmoids/cl.swag.magi.clipboard)**: a window for
  Plasma's clipboard history, with search, filters by kind and previews. 
  Passwords and API keys are kept hidden.
- **[Search](theme/plasmoids/cl.swag.magi.search)**: a magnifier for the panel
  that opens KRunner.
- **[Magi Runner](runner)**: more kinds of results for KRunner, and a way to
  add others.
- **[Do Not Disturb](focus)**: Plasma already turns it on when screens are
  mirrored, the screen is shared or an application is fullscreen. This also
  turns it on while DJ software, DAWs or OBS run, and the notifications applet
  shows which one did.

| Weather | Clipboard |
|---|---|
| ![Weather](screenshots/weather.png) | ![Clipboard](screenshots/clipboard.png) |

![Magi Runner in KRunner](screenshots/krunner.png)

### Rebuilt Plasma components

The `shell/` directory holds patches against the Plasma packages, and the
scripts to rebuild only the affected components.

From plasma-workspace:

- **Notifications**: cards with a large application icon, the content image on
  the right, action buttons on hover, and no timeout bar.
- **Calendar and clock**: larger month title, circular day highlight, event
  dots, and an agenda with tinted event cards.
- **Media player**: rounded cover art, centered text, accent-colored play
  button.
- **On-screen display**: thick rounded progress bar and monochrome icon.
- **System tray**: applet popups open without a second slide animation, and
  switching applets crossfades.
- **KRunner**: a larger field, results in two lines under their group, and
  examples to start from.

From plasma-pa:

- **Volume**: the devices in use and the applications in one list.  The line
  under the output shows the
  [sample rate and bit depth](#sample-rate-and-bit-depth) in use and opens its
  [Sound](#sound) page.  A click on the icon of an application mutes it, and
  unfolding the outputs lets each application be moved with one click.
- **Volume keys**: adaptive steps.  A single press changes the volume by 2 %
  (1 % below 10 %); quick presses, a held key or scrolling on the icon grow the
  step up to the configured one, landing on round values.  The volume glides to
  the new value.  Shift still gives 1 %.

From powerdevil:

- **Battery**: a wide panel icon as tall as the ones around it, cards, larger
  percentage, colored charge bar, and a segmented power profile control.
- **Brightness keys**: adaptive steps like those of the volume keys, of about
  8 % of the current level (1 % near the bottom, 5 % in the upper half).

From plasma-desktop and libplasma:

- **Application launcher**: pill-shaped tabs, no separator, shorter page
  transitions.
- **List items**: rounded cards for expandable items, such as devices and
  networks.

The task switcher, a row of rounded window thumbnails, is a KWin package in
`shell/kwin/tabbox/magi` and needs no building.

### Applications

- **Amarok** (`amarok/`): a "Current Track" applet, playback controls and a
  playlist layout.
- **Thunderbird** (`apps/thunderbird`): one bar on top, a plain list of
  messages in rounded panels, and the symbols of Magi.
- **ZapZap** (`apps/zapzap`): the surfaces of the light variant for this
  WhatsApp client, from Flathub.
- **Firefox**: translucent toolbars and round corners, along with
  [glass](#glass).

## Requirements

Magi is developed on Plasma 6.8.4, Fedora 45 and Wayland.  It needs:

- KDE Plasma 6 with the Union widget style.
- The [Kora](https://github.com/bikass/kora) icon theme, in
  `~/.local/share/icons/kora` or `/usr/share/icons/kora`.
- The [Inter](https://rsms.me/inter) font.
- Python 3 and `msgfmt`, from GNU gettext.
- For the Amarok controls, lxml and PyQt6 for Python.

Optional:

- The [Klassy](https://github.com/paulmcauley/klassy) window decoration.
  Without it, windows keep their current one.
- The Sweet cursors, which the global themes select.

On Fedora:

    sudo dnf install rsms-inter-fonts gettext python3-lxml python3-pyqt6
    sudo dnf copr enable errornointernet/klassy
    sudo dnf install klassy

Glass windows are built during the installation.  Without these packages the
windows stay solid, and everything else is installed:

    sudo dnf install cmake gcc-c++ gtk3-devel \
        qt6-qtbase-private-devel qt6-qtdeclarative-devel \
        kf6-kwindowsystem-devel kf6-kconfig-devel \
        wayland-devel wayland-protocols-devel plasma-wayland-protocols-devel

The rebuilt Plasma components need Fedora, since `shell/update.sh` downloads
the source RPMs of the installed packages; other distributions need an
equivalent of that step.  They also need the build dependencies of the patched
packages:

    sudo dnf install cmake ninja-build rpm-build
    sudo dnf builddep plasma-workspace libplasma plasma-pa powerdevil \
        plasma-desktop

## Installation

Everything is installed for the current user, in the home directory.  Do not
run these scripts as root.

1. Get the sources:

       git clone https://github.com/swag-cl/magi.git
       cd magi

2. Install the theme:

       ./install.sh

3. Optionally, build and install the rebuilt Plasma components:

       shell/update.sh

4. Optionally, apply Magi to the applications you use.  Close Thunderbird
   first:

       apps/thunderbird/install.sh
       apps/zapzap/install.sh

5. Log out and back in, so that every application picks up the theme.

### After a Plasma update

The rebuilt components are installed in `~/.local/lib64/qt6`, and are tied to
the exact Plasma version they were built for.  Before plasmashell starts, a
guard script compares the installed versions.  After a Plasma update it removes
the rebuilt components, so that Plasma keeps working with the stock ones, and
shows a notification.  To rebuild them, run:

    magi-plasma-update

If a patch no longer applies to a new Plasma release, it has to be ported
first.

The lock screen is a patched copy of Plasma's desktop shell package, in
`~/.local/share/plasma/shells`.  An autostart entry rebuilds it after Plasma
updates.  If it ever fails to load, the screen locker falls back to its own
greeter.

A wallpaper that is a clock, such as
[Magi Clock](https://github.com/swag-cl/magi-clock), is not blurred: it gets
smaller and stays beside the prompt instead of the time.  Escape makes it large
again, and once more turns the screen off.  Plasma would turn it off the first time: a
small module (`lockscreen/keys`) prevents it, compiled by the installer when
there is a C++ compiler and the development files of Qt Declarative.

## Usage

### Control center

`magi-center`, listed as Magi in the launcher, has the settings of the theme in
one window:

- **Appearance**: transparency, with a preview before it is applied, light or
  dark tone, and the margins around the windows.
- **Apps**: the widgets and small applications of Magi, each with a switch.  A
  widget taken out of the panel comes back to its place with its settings.
- **System**: checks that each part of the theme is in place, and repairs it.

`magi-control` does the same from the command line.  Another application appears
in Apps by installing `~/.local/share/magi/apps/ID/magi-app.json`; the format is
described in `center/README`.

| Appearance | Apps |
|---|---|
| ![Appearance page](screenshots/center-appearance.png) | ![Apps page, with the settings of the clock](screenshots/center-apps.png) |

### Light and dark

    magi light      use the light variant
    magi dark       use the dark variant
    magi auto       light by day and dark at night
    magi            toggle between them

`magi auto` uses Plasma's automatic switching, which follows the Night Light
schedule and waits until the computer is idle.

To listen to the sound theme, run `magi-sounds`.

### Glass

Windows, title bars and the panel can let some of what is behind show through,
blurred.  There are four levels, and they change at once:

| Command | Windows | Panel | Result |
|---|---|---|---|
| `magi glass solid` | 100 % | 100 % | No transparency. |
| `magi glass whisper` | 95 % | 86 % | Barely takes the tone of the wallpaper. |
| `magi glass frost` | 89 % | 78 % | Noticeable, and easy to read. |
| `magi glass glass` | 70 % | 50 % | Clearly translucent. |

`magi glass custom 85 70 12 4 110` sets the opacity of the windows and the
panel, the blur (1 to 15), the grain (0 to 14) and the color (100 is neutral).
The levels are also in KRunner, typing `transparency`.  Until one is chosen,
windows are solid and the panel keeps the translucency of the theme.

Glass works with Qt Widgets applications, such as Dolphin, Gwenview or Okular,
and with Kirigami ones, such as System Settings or Discover.  The document or
terminal inside stays solid.  In Firefox and Thunderbird, pages and messages
stay solid, and changes show when they are opened again.  Electron applications
and other GTK ones stay solid, title bar included.

### Sample rate and bit depth

This comes with the rebuilt Plasma components.  PipeWire resamples everything
to 48 kHz by default.  The volume applet shows what the default output is really
receiving, read from the ALSA hardware parameters, and lets you choose:

- **Auto**: the output follows the rate of whatever is playing, among the rates
  the device supports, so a 44.1 kHz or 96 kHz file reaches it unchanged.
- **A fixed rate**, for the whole system.
- **A bit depth** (16, 24 or 32 bits), for ALSA devices.  Over Bluetooth the
  codec decides, so the applet shows the codec instead.
- **The Bluetooth codec**, among those the headphones offer (LDAC, aptX, AAC,
  SBC-XQ, SBC…).

The automatic audio profile, on by default, picks the rates and the codec from
the power profile: any supported rate and the best codec when plugged in or in
performance mode; rates up to 96 kHz and AAC or SBC-XQ on battery; and only
44.1 and 48 kHz with SBC in power saver.  Choosing a fixed rate or a codec by
hand makes the profile manual until Auto is chosen again.  The bit depth is
never changed automatically, since applying it interrupts the audio for a
moment.

The same functions are available from the command line:

    magi-audio status
    magi-audio auto
    magi-audio set 96000
    magi-audio bits 24

### Sound

This comes with the rebuilt Plasma components.  The volume applet has a Sound
page with settings for each output, and `magi-studio` shows the same settings in
a window.  Everything is off by default; the engine runs only while the output
in use has its settings turned on.

- **Equalizer**: bass, treble and up to ten bands, with presets and the headphone
  corrections of [AutoEq](https://github.com/jaakkopasanen/AutoEq).  Files in
  AutoEq or Equalizer APO format can be imported.
- **Loudness**: raises the ends of the spectrum as the volume goes down.
- **Spatial audio**: speakers heard through headphones, with measured filters
  (HRTF) or crossfeed.
- **Compressor** and **limiter**; the limiter measures the peaks between samples.

Changing any control turns the settings on, and the switch at the top compares
with the untouched sound.  Pro shows the values of each module.  The engine
works in double precision and is a LADSPA plugin loaded by PipeWire;
`shell/audio/dsp/measure.py` measures it.

    magi-audio dsp set '{"enabled": true, "bass": 3}'
    magi-audio dsp preset Flat

## Configuration

All the files are in `~/.config`:

- `kwinrc`, group `[Script-magi-margins]`: `Gap` is the margin around the
  windows, in pixels (8 by default); with `Maximized=false`, maximized windows
  reach the edges.
- `magiglassrc`, group `[Glass]`: `Exclude=name,name` leaves Qt applications
  out of glass.
- `magi-focus.conf`: applications that turn on Do Not Disturb, one per line, as
  `process = desktop entry id`.
- `magi-dsp.json`: the sound settings of each output and the saved presets.
- `magi-runnerrc`: the defaults of Magi Runner.

More kinds of results can be added to Magi Runner as Python files in
`~/.local/share/magi-runner/providers`, each with a subclass of
`magi.Provider`.

### Network use and privacy

The weather comes from [Open-Meteo](https://open-meteo.com), and places from
OpenStreetMap (Photon and the OSM API).  They receive the name searched for and
coordinates: those of the place, and the last location of the weather applet,
to prefer what is near.

Searching for headphones in the Sound page downloads the public list of AutoEq
from GitHub, and then the correction chosen.  The text searched for is not sent.

## Uninstallation

If you applied Magi to Thunderbird or ZapZap, take it away first.  Thunderbird
goes back to what was there before:

    apps/thunderbird/install.sh --remove
    apps/zapzap/install.sh --remove

Then remove the rebuilt components and the theme, which goes back to Breeze:

    shell/uninstall.sh
    ./uninstall.sh

## Reporting bugs

Report bugs in the
[issue tracker](https://github.com/swag-cl/magi/issues).  Please include:

- what you did, what you expected and what happened instead, with a screenshot
  if it is something you can see;
- your distribution, and the output of `plasmashell --version`;
- whether you use the rebuilt Plasma components, and the level of glass;
- any related messages, from
  `journalctl --user -b -u plasma-plasmashell`.

Check that screenshots and messages have nothing private before sending them.

If the problem is in Plasma, run `shell/uninstall.sh` and try again with the
stock components before reporting it to KDE: its developers do not maintain
these patches.

## Contributing

Patches are welcome as
[pull requests](https://github.com/swag-cl/magi/pulls).  Every file states its
copyright and license, following the [REUSE](https://reuse.software)
specification; new files should too.

### Regenerating the artwork

Most of the SVG files, icons and sounds are generated.  To change them, edit
the generator and run it again, not its output:

- `tools/generate-desktoptheme.py`: `theme/desktoptheme`, from Layan installed
  in `~/.local/share/plasma/desktoptheme/Layan`.
- `tools/generate-aurorae.py`: `theme/aurorae/*/decoration.svg`.
- `tools/generate-sounds.py`: `theme/sounds/Magi`.  Needs NumPy, and FFmpeg
  with Vorbis.
- `tools/draw-symbols.py`: `tools/symbols`.  Needs PySide6.
- `tools/generate-system-icons.py` and then `tools/generate-light-icons.py`:
  the icon themes, from the Kora installed on the machine.
- `tools/generate-thunderbird-icons.py`: `apps/thunderbird/magi-icons.css`,
  from `tools/symbols`.
- `tools/generate-wallpapers.py`: `theme/wallpapers/Magi`, from the Blender
  scene in `tools/wallpaper/scene.py`.  Needs Blender 4.2 or later, NumPy and
  Pillow.
- `tools/wallpaper/bauhaus.py`: `theme/wallpapers/Magi-Bauhaus`.
- `tools/draw-social-preview.py`: `screenshots/social-preview.png`, from the
  wallpaper and `tools/watch.png`.  Needs Pillow and Inter.
- `amarok/generate-controls.py`: Amarok's playback controls.

### Changing the rebuilt components

The patches are made against the upstream release tarballs.  Edit the patched
tree under `shell/sources/work-<package>`, and regenerate the patch with
`diff -ruN` against the pristine tree.

### Translating

User-visible strings are in English.  Spanish translations are in `po/es`.  To
add a language, copy the catalogues to `po/<language>` and translate them.

## Authors and acknowledgments

Magi is written and maintained by Sofía Amaro.  It builds on the work of
others:

- The Plasma style and the Aurorae decoration derive from
  [Layan](https://github.com/vinceliuice/Layan-kde), by Vince Liu.
- The icons are built from [Kora](https://github.com/bikass/kora), by bikass,
  except the symbols in `tools/symbols`, which are original.
- The rebuilt components, the lock screen and the task switcher are modified
  from KDE Plasma and KWin, by the KDE contributors.
- The "Current Track" applet is modified from Amarok, by its developers.
- The window decoration is [Klassy](https://github.com/paulmcauley/klassy), by
  Paul McAuley.

Magi is not part of KDE or of the GNU Project.

## Copying

Copyright (C) 2026 Sofía Amaro

Magi is free software: you can redistribute it and/or modify it under the terms
of the GNU General Public License as published by the Free Software Foundation,
either version 2 of the License, or (at your option) any later version.

Magi is distributed in the hope that it will be useful, but WITHOUT ANY
WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS FOR A
PARTICULAR PURPOSE.  See the GNU General Public License for more details.

You should have received a copy of the GNU General Public License along with
Magi, in the file [LICENSE](LICENSE).  If not, see
<https://www.gnu.org/licenses/>.

Some parts have other licenses:

- The patches in `shell/patches` keep the licenses of the Plasma files they
  change.
- The artwork derived from Layan and Kora is under the GNU General Public
  License, version 3 only.
- The sounds, wallpapers and screenshots are under the Creative Commons
  Attribution-ShareAlike 4.0 International license.
- The head-related filters in `shell/audio/dsp/hrtf.h` derive from the
  [SADIE II database](https://doi.org/10.5281/zenodo.12092466) of the University
  of York, under the Apache License, version 2.0.

Each file states its own license, in its header or in `REUSE.toml`.  The texts
of all of them are in `LICENSES/`.
