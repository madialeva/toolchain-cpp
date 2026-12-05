#!/usr/bin/env bash
# The qt-static-x86-64 component: Qt $QT_VERSION, static, for Linux, for any x86-64 CPU,
# in $SOFTWARE_DIR/Qt/$QT_VERSION-static-x86-64, built with the native GCC from Qt's
# sources (docs/toolchain.md, "qt-static and qt-static-x86-64"). It is the kit of the
# self-contained executables that must also start on CPUs older than x86-64-v2, such
# as gambasse's; qt-static is the same kit for x86-64-v2.
#
# The modules, the options and the checks are those of lib/qt-static.sh. Its code is
# for the x86-64 baseline (-march=x86-64), which is also the native GCC's own: an
# executable built with that GCC and its static runtime (-static-libstdc++
# -static-libgcc) needs no instruction beyond the baseline but in the code Qt only
# runs after checking the CPU (its _ssse3 and _sse4 routines, QHash's AES hashing).
# The executable must still have the CPU level note of EL9's glibc removed after
# linking (docs/toolchain.md, "The native compiler").
#
# System requirements: those of qt-static. It takes about half an hour with 12 cores,
# and close to 40 GB of free disk at its peak for the build trees, removed after each
# module.
set -euo pipefail
# shellcheck source=../lib/common.sh
source "$(dirname "$0")/../lib/common.sh"
# shellcheck source=../lib/qt-static.sh
source "$TOOLCHAIN_ROOT/lib/qt-static.sh"

QT_PREFIX="$SOFTWARE_DIR/Qt/$QT_VERSION-static-x86-64"
NAME=qt-static-x86-64
VERSION="$QT_VERSION"
PREFIXES=("$QT_PREFIX")
is_installed() { qt_static_installed "$QT_PREFIX"; }
install() { build_qt_static "$QT_PREFIX" x86-64; }

component_main "$@"
