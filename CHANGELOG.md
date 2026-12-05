# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Changed

- The native compiler is the system's GCC 16, `gcc-toolset-16` of Enterprise
  Linux 9 (GCC 16.2.1 on Oracle Linux 9.9), instead of a GCC built from the GNU
  sources: install it with `dnf install gcc-toolset-16-gcc-c++`. The components
  that build with it use it by its path, without enabling the toolset, and fail
  before downloading anything if it is missing, naming the package. A project's
  presets name `/opt/rh/gcc-toolset-16/root/usr/bin/g++`.
- A project's CI runs in an `oraclelinux:9` container with `gcc-toolset-16`
  installed with `dnf`, the same compiler as in local work, instead of the
  official GCC image with a link to its compiler. The README shows the steps.
- What the native compiler builds (`protoc`, the static Qt's tools, a project's
  executables) needs only the system's `libstdc++`, with no run path. It is built
  for x86-64-v2, the baseline of EL9. The toolset has no `libstdc++exp.a`, so
  `std::stacktrace` and C++26 contracts do not link.
- `gcc-mingw` is built with the system's GCC. It is still GCC 16.2.0, in the same
  prefix, and nothing in it depends on another prefix any more.
- Everything in an existing `software/` was built with the removed compiler: to
  move it to this version, remove its prefixes (`src/` can stay) and install the
  components again.

### Removed

- The `gcc` component and its prefix, `software/gcc-16.2.0`.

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

[Unreleased]: https://github.com/madialeva/toolchain-cpp/compare/v0.2.0...HEAD
[0.2.0]: https://github.com/madialeva/toolchain-cpp/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/madialeva/toolchain-cpp/releases/tag/v0.1.0
