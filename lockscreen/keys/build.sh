#!/bin/sh
# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Usage: build.sh DIRECTORY
#
# Leaves there the module with the Escape key. Requires a C++ compiler and the development
# files of Qt Declarative.

set -eu
cd "$(dirname "$0")"
out=$1
moc=$(pkg-config --variable=libexecdir Qt6Core)/moc
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
"$moc" $(pkg-config --cflags-only-I Qt6Qml Qt6Gui) keys.cpp -o "$work/keys.moc"
mkdir -p "$out"
g++ -std=c++20 -O2 -fPIC -shared -Wall -I"$work" keys.cpp -o "$work/libmagikeys.so" $(pkg-config --cflags --libs Qt6Qml Qt6Gui)
install -m644 "$work/libmagikeys.so" "$out/"
printf 'module cl.swag.magi.keys\nplugin magikeys\n' > "$out/qmldir"
