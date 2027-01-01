# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.4.0] - 2027-01-01

SQLite as a component: its static library and the `sqlite3` command.

### Added

- `sqlite`: SQLite 3.55.0, its static library and the `sqlite3` command, in
  `software/sqlite-3.55.0`. CMake's `find_package(SQLite3)` finds it before the
  system's with that prefix in `CMAKE_PREFIX_PATH`. It is built without zlib or
  readline, whatever the system has, and with string literals in double quotes
  disabled (`SQLITE_DQS=0`).

## [0.3.0] - 2026-12-06

GCC 16.2.1 built from the sources of the system's `gcc-toolset-16` for the x86-64
baseline, a static Qt kit for each CPU level, and the projects' CI on Oracle Linux 9.

### Added

- `qt-static-x86-64`: Qt 6.12.0, static, for Linux on any x86-64 CPU, in
  `software/Qt/6.12.0-static-x86-64`. It is the `qt-static` kit built for the
  x86-64 baseline, for self-contained executables that must also start on CPUs
  older than x86-64-v2. Such an executable also removes after linking the note,
  inherited from EL9's glibc, that it needs x86-64-v2 (`docs/toolchain.md`).
- `components/gcc.sh --check` checks the installed native compiler: a C++26 test
  program, with the static and the shared runtime, and no instruction beyond the
  x86-64 baseline in the static one. The installation ends with the same check.

### Changed

- `gcc` is GCC 16.2.1, in `software/gcc-16.2.1`: Red Hat's GCC of the system's
  `gcc-toolset-16`, built from the toolset's source package, which Oracle
  publishes signed for Oracle Linux 9, instead of GCC 16.2.0 from the GNU
  sources. The toolset builds it, so install it first as root with
  `dnf install gcc-toolset-16-gcc-c++`; `gcc` fails before downloading anything
  without it. A project's presets name `software/gcc-16.2.1/bin/g++`, and its
  executables still need a run path to its `libstdc++`, or `-static-libstdc++`.
  Like GCC 16.2.0, it builds for the x86-64 baseline, its static runtime
  included. It is built without bootstrap, in minutes instead of an hour.
- `qt-static` is built for x86-64-v2 (`-march=x86-64-v2`): its executables refuse
  to start on CPUs without SSE4.2 and POPCNT. Use `qt-static-x86-64` for those.
- `gcc-mingw` is GCC 16.2.1 from the same sources as `gcc`, in
  `software/gcc-16.2.1-mingw`, built with the system's toolset, and so is its
  toolchain file, `software/gcc-16.2.1-mingw/toolchain.cmake`.
- A project's CI runs in an `oraclelinux:9` container instead of the official GCC
  image: it installs the release of `gcc-toolset-16` that `gcc` is built from,
  `gcc-toolset-16-gcc-c++-16.2.1-1.2.el9_9`, and links `software/gcc-16.2.1` to it,
  so it builds no GCC and has the same release of GCC as local work. The README
  shows the steps. The toolset lacks `libstdc++exp.a`: `std::stacktrace` and C++26
  contracts link in local work but not in the CI.
- Everything in an existing `software/` was built with GCC 16.2.0: to move it to
  this version, remove its prefixes (`src/` can stay) and install the components
  again. No component installs `gcc-16.2.0` or `gcc-16.2.0-mingw` any more: remove
  them by hand once no project uses them.

### Fixed

- `components/gcc-mingw.sh --check <executable>` accepts the DLLs of Windows that a
  Qt application imports. It checked a project's executable as strictly as the
  compiler's test program, so it failed on any DLL but the kernel's and the UCRT's.
  It now fails only on a DLL of GCC's runtime (`libstdc++-6.dll`,
  `libgcc_s_seh-1.dll`, `libwinpthread-1.dll`, ...), on a C runtime other than the
  UCRT (`msvcrt.dll`), and on the emulated TLS. It lists the DLLs the executable
  imports, which a project checks against its own list.

## [0.2.0] - 2026-11-02

Components to build a project for 64-bit Windows from Linux.

### Added

- Components to build a project for 64-bit Windows from Linux, all static and
  cross-built with `gcc-mingw`:
  - `qt-mingw`: Qt 6.12.0 for Windows, one kit for every project, with the desktop
    kit as its host;
  - `openssl-mingw`: OpenSSL 3.5.9, of the 3.5 LTS branch;
  - `libpq-mingw`: libpq of PostgreSQL 18.6 with TLS, as a real static library;
  - `libpqxx-mingw`, `cpp-httplib-mingw` and `protobuf-mingw` (without `protoc`).
- `gcc-mingw` installs `toolchain.cmake`, the CMake toolchain file of the cross
  compiler, with paths relative to itself. An installed compiler gets it without
  being built again.
- The `qt` and `qt-wasm` kits include qtshadertools, which the Windows kit needs on
  the host.
- How a project builds for Windows, and which libraries a static libpq needs after
  it, in `docs/toolchain.md`.

### Fixed

- C++26 programs built with `gcc-mingw` failed to link with multiple definitions of
  members of `std::range_error`, `std::logic_error` and `std::runtime_error` (GCC
  bug 125151). `gcc-mingw` now patches the installed libstdc++ headers, without
  being built again, and its check also builds the test program unoptimized.

## [0.1.0] - 2026-11-01

First version: the toolchain scripts of guita, as components.

### Added

- `install.sh` installs the components of the toolchain by name, with the
  components they need, without root, into `software/` in the repository (or
  `SOFTWARE_DIR`). `--list` shows every component with its version and whether it
  is installed, and `--dry-run` what would be installed.
- Eleven components, each also runnable alone from `components/`:
  - `gcc`: GCC 16.2.0 from the GNU sources, as the official `gcc:16.2.0-trixie`
    image builds it;
  - `gcc-mingw`: a GCC 16.2.0 cross compiler for 64-bit Windows, with binutils
    2.47 and mingw-w64 14.0.0, whose executables need only system DLLs, and its
    check with Wine;
  - `qt` and `qt-wasm`: the official Qt 6.12.0 desktop and WebAssembly kits, with
    emsdk 5.0.5;
  - `qt-static`: a static Qt 6.12.0 for Linux, one kit for every project;
  - `libpq-static`, `libpqxx`, `cpp-httplib`, `protobuf`, `protobuf-wasm` and
    `buf`.
- Every download is checked before anything is built: signatures (with pinned
  keys where the origin publishes no keyring), published checksums or git tags.
- A component already installed is never built again, and an installation that
  did not finish starts again from scratch.
- `versions.sh` holds the version of every component.
- How a project cloned next to the repository uses it from its presets, scripts
  and CI, in the README and `docs/toolchain.md`.
- Continuous integration on GitHub Actions: the version against the branch, the
  syntax of the scripts, and a test installation in the official GCC image.

[Unreleased]: https://github.com/madialeva/toolchain-cpp/compare/v0.4.0...HEAD
[0.4.0]: https://github.com/madialeva/toolchain-cpp/compare/v0.3.0...v0.4.0
[0.3.0]: https://github.com/madialeva/toolchain-cpp/compare/v0.2.0...v0.3.0
[0.2.0]: https://github.com/madialeva/toolchain-cpp/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/madialeva/toolchain-cpp/releases/tag/v0.1.0
