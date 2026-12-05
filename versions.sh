# The version of every component, in one place (docs/toolchain.md). Each one can be
# overridden from the environment, for example QT_VERSION=6.12.0 ./install.sh qt.
#
# A version names the prefix it is installed in (gcc-16.2.0-mingw, Qt/6.12.0, ...), and
# the projects' presets name those prefixes: changing one is a MAJOR version of this
# repository (VERSION). So is changing GCC_TOOLSET, which names the path of the native
# compiler in the presets.
# shellcheck shell=bash

GCC_TOOLSET="${GCC_TOOLSET:-16}"                       # the native compiler: gcc-toolset-16
GCC_VERSION="${GCC_VERSION:-16.2.0}"                   # gcc-mingw's GCC
BINUTILS_VERSION="${BINUTILS_VERSION:-2.47}"           # gcc-mingw
MINGW_VERSION="${MINGW_VERSION:-14.0.0}"               # gcc-mingw
QT_VERSION="${QT_VERSION:-6.12.0}"                     # qt, qt-wasm, qt-static, qt-mingw
EMSDK_VERSION="${EMSDK_VERSION:-5.0.5}"                # qt-wasm: the one its kit recommends
POSTGRESQL_VERSION="${POSTGRESQL_VERSION:-18.6}"       # libpq-static, libpq-mingw
OPENSSL_VERSION="${OPENSSL_VERSION:-3.5.9}"            # openssl-mingw: the LTS branch
LIBPQXX_VERSION="${LIBPQXX_VERSION:-8.0.2}"            # libpqxx, libpqxx-mingw
HTTPLIB_VERSION="${HTTPLIB_VERSION:-0.61.0}"           # cpp-httplib, cpp-httplib-mingw
PROTOBUF_VERSION="${PROTOBUF_VERSION:-36.2}"           # protobuf, protobuf-wasm, protobuf-mingw
BUF_VERSION="${BUF_VERSION:-1.74.0}"                   # buf
