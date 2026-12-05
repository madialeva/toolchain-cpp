# The version of every component, in one place (docs/toolchain.md). Each one can be
# overridden from the environment, for example QT_VERSION=6.12.0 ./install.sh qt.
#
# A version names the prefix it is installed in (gcc-16.2.1, Qt/6.12.0, ...), and the
# projects' presets name those prefixes: changing one is a MAJOR version of this
# repository (VERSION).
#
# GCC_VERSION and GCC_SRPM_RELEASE name a release of the system's gcc-toolset-$GCC_TOOLSET:
# gcc and gcc-mingw are built here from its source package, and the projects' CI
# installs that same release of the toolset as its compiler. They change together, when
# a later release of the toolset is to be adopted; the toolset installed locally only
# builds the compilers, and may be a later release.
# shellcheck shell=bash

GCC_TOOLSET="${GCC_TOOLSET:-16}"                       # gcc-toolset-16: builds gcc and gcc-mingw
GCC_VERSION="${GCC_VERSION:-16.2.1}"                   # gcc, gcc-mingw: the toolset's GCC
GCC_SRPM_RELEASE="${GCC_SRPM_RELEASE:-1.2.el9_9}"      # gcc, gcc-mingw: the toolset's source package
BINUTILS_VERSION="${BINUTILS_VERSION:-2.47}"           # gcc-mingw
MINGW_VERSION="${MINGW_VERSION:-14.0.0}"               # gcc-mingw
QT_VERSION="${QT_VERSION:-6.12.0}"                     # qt, qt-wasm, qt-static, qt-static-x86-64, qt-mingw
EMSDK_VERSION="${EMSDK_VERSION:-5.0.5}"                # qt-wasm: the one its kit recommends
POSTGRESQL_VERSION="${POSTGRESQL_VERSION:-18.6}"       # libpq-static, libpq-mingw
OPENSSL_VERSION="${OPENSSL_VERSION:-3.5.9}"            # openssl-mingw: the LTS branch
LIBPQXX_VERSION="${LIBPQXX_VERSION:-8.0.2}"            # libpqxx, libpqxx-mingw
HTTPLIB_VERSION="${HTTPLIB_VERSION:-0.61.0}"           # cpp-httplib, cpp-httplib-mingw
PROTOBUF_VERSION="${PROTOBUF_VERSION:-36.2}"           # protobuf, protobuf-wasm, protobuf-mingw
BUF_VERSION="${BUF_VERSION:-1.74.0}"                   # buf
