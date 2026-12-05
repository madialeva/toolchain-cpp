#!/usr/bin/env bash
# The qt-static component: Qt $QT_VERSION, static, for Linux, for x86-64-v2 CPUs, in
# $SOFTWARE_DIR/Qt/$QT_VERSION-static, built with the native GCC from Qt's sources
# (docs/toolchain.md, "qt-static and qt-static-x86-64"). It is the kit of the projects'
# self-contained executables for x86-64-v2 CPUs (Intel's since 2008, AMD's since 2011);
# qt-static-x86-64 is the same kit for any x86-64 CPU.
#
# The modules, the options and the checks are those of lib/qt-static.sh. Its code is
# for x86-64-v2 (-march=x86-64-v2), and so Qt refuses to start on a CPU without
# SSE4.2 or POPCNT.
#
# System requirements: CMake 3.25+, Ninja, curl, xz, and the development packages of
# OpenSSL, libxcb and xcb-util (-wm, -image, -keysyms, -renderutil, -cursor),
# libxkbcommon and libxkbcommon-x11, fontconfig, freetype, Mesa (GL and EGL), X11 and
# zlib. It takes about half an hour with 12 cores, and close to 40 GB of free disk at
# its peak for the build trees, removed after each module.
set -euo pipefail
# shellcheck source=../lib/common.sh
source "$(dirname "$0")/../lib/common.sh"
# shellcheck source=../lib/qt-static.sh
source "$TOOLCHAIN_ROOT/lib/qt-static.sh"

QT_PREFIX="$SOFTWARE_DIR/Qt/$QT_VERSION-static"
NAME=qt-static
VERSION="$QT_VERSION"
PREFIXES=("$QT_PREFIX")
is_installed() { qt_static_installed "$QT_PREFIX"; }
install() { build_qt_static "$QT_PREFIX" x86-64-v2; }

component_main "$@"
