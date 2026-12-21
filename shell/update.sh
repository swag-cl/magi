#!/bin/sh
# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Rebuilds Magi Plasma for the installed package versions: downloads the upstream
# sources of each package from Fedora, applies patches/<package>.patch, builds and
# installs.

set -eu
cd "$(dirname "$(readlink -f "$0")")"
mkdir -p sources

prepare() {
    package=$1
    version=$(rpm -q --qf '%{VERSION}-%{RELEASE}' "$package")
    upstream=${version%%-*}
    (
        cd sources
        [ -f "$package-$version.src.rpm" ] || dnf download --source "$package-$version"
        rm -rf "srpm-$package" "$package-$upstream" "work-$package"
        mkdir "srpm-$package"
        (cd "srpm-$package" && rpm2cpio "../$package-$version.src.rpm" | cpio -idm --quiet)
        tar xf "srpm-$package/$package-$upstream.tar.xz"
        cp -a "$package-$upstream" "work-$package"
        echo "== $package $version"
        if ! patch -d "work-$package" -p1 --no-backup-if-mismatch < "../patches/$package.patch"; then
            echo "patches/$package.patch does not apply to $upstream; it needs to be ported." >&2
            exit 1
        fi
    )
}

for package in plasma-workspace libplasma plasma-pa powerdevil plasma-desktop; do
    prepare "$package"
done
scripts/versions.sh > sources/VERSION

cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=OFF \
    -DPW_SRC="$PWD/sources/work-plasma-workspace" \
    -DLP_SRC="$PWD/sources/work-libplasma" \
    -DPA_SRC="$PWD/sources/work-plasma-pa" \
    -DPD_SRC="$PWD/sources/work-powerdevil" \
    -DDK_SRC="$PWD/sources/work-plasma-desktop" > /dev/null
ninja -C build
# powerdevil's core library (adaptive brightness keys) is built with powerdevil's own
# build system, as it is the library the installed daemon and its plugins load.
cmake -S sources/work-powerdevil -B build-powerdevil -G Ninja -DCMAKE_BUILD_TYPE=Release \
    -DBUILD_TESTING=OFF > /dev/null
ninja -C build-powerdevil powerdevilcore
./install.sh
