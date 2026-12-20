#!/bin/sh
# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Prints the versions of the packages Magi Plasma rebuilds components from.

rpm -q --qf '%{NAME}=%{VERSION}-%{RELEASE} ' plasma-workspace libplasma plasma-pa powerdevil plasma-desktop
