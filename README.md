# toolchain-cpp

Scripts that build, without root, the toolchain of C++ projects on GCC 16.2: a
cross compiler for Windows, the Qt 6.12 kits and the libraries the projects
link, all built with the system's GCC 16 (`gcc-toolset-16` of Enterprise Linux
9). Each piece is a component, installed by name; everything goes to
`software/`, inside this repository.

It serves the maintainer's projects, such as
[guita](https://github.com/madialeva/guita) and
[gambasse](https://github.com/madialeva/gambasse), which clone it next to them and
keep only their own build scripts and presets. The technical reference is
[docs/toolchain.md](docs/toolchain.md).

## Components

The native compiler is not a component: it is the system's `gcc-toolset-16`,
which every component that builds for Linux, and `gcc-mingw`, uses.

| Component | What it installs | Prefix in `software/` | Needs |
|---|---|---|---|
| `gcc-mingw` | GCC 16.2.0 cross compiler for 64-bit Windows, with binutils 2.47 and mingw-w64 14.0.0 | `gcc-16.2.0-mingw` | — |
| `qt` | Qt 6.12.0 desktop kit, with qttasktree, qtwebsockets and qtshadertools | `Qt/6.12.0/gcc_64` | python3 with venv |
| `qt-wasm` | Qt 6.12.0 `wasm_singlethread` kit, emsdk 5.0.5 and Python 3.12 (uv) | `Qt/6.12.0/wasm_singlethread`, `emsdk` | `qt` |
| `qt-static` | Qt 6.12.0, static, for Linux | `Qt/6.12.0-static` | — |
| `qt-mingw` | Qt 6.12.0, static, for 64-bit Windows | `Qt/6.12.0-mingw` | `gcc-mingw`, `qt` |
| `libpq-static` | libpq of PostgreSQL 18.6, static | `libpq-18.6-static` | — |
| `openssl-mingw` | OpenSSL 3.5.9 (LTS), static, for 64-bit Windows | `openssl-3.5.9-mingw` | `gcc-mingw` |
| `libpq-mingw` | libpq of PostgreSQL 18.6 with OpenSSL, static, for 64-bit Windows | `libpq-18.6-mingw` | `openssl-mingw` |
| `libpqxx` | libpqxx 8.0.2 | `libpqxx-8.0.2` | — |
| `libpqxx-mingw` | libpqxx 8.0.2, for 64-bit Windows | `libpqxx-8.0.2-mingw` | `libpq-mingw` |
| `cpp-httplib` | cpp-httplib 0.61.0 | `cpp-httplib-0.61.0` | — |
| `cpp-httplib-mingw` | cpp-httplib 0.61.0, for 64-bit Windows | `cpp-httplib-0.61.0-mingw` | `gcc-mingw` |
| `protobuf` | protobuf 36.2 with abseil and `protoc` | `protobuf-36.2` | — |
| `protobuf-wasm` | protobuf 36.2 with abseil, for WebAssembly | `protobuf-36.2-wasm` | `qt-wasm` |
| `protobuf-mingw` | protobuf 36.2 with abseil, for 64-bit Windows | `protobuf-36.2-mingw` | `gcc-mingw` |
| `buf` | buf 1.74.0 | `buf-1.74.0` | — |

## Getting started

```sh
sudo dnf install gcc-toolset-16-gcc-c++  # the native compiler, GCC 16, as root
git clone https://github.com/madialeva/toolchain-cpp.git ~/src/toolchain-cpp
cd ~/src/toolchain-cpp
./install.sh --list                      # every component, its version and whether it is installed
./install.sh --dry-run qt-mingw          # what would be installed: gcc-mingw qt qt-mingw
./install.sh qt protobuf                 # install them, with the components they need
```

The other system packages each component needs (CMake, Ninja, development
packages, ...) are listed in [docs/toolchain.md](docs/toolchain.md).

A component already installed is not built again, and an installation that did
not finish starts again from scratch. `SOFTWARE_DIR` installs somewhere else
than `software/`.

What is built carries absolute paths: do not move the repository after building,
and do not run `git clean -xdf` in it, which would remove everything built.

## Using it from a project

Clone toolchain-cpp next to the project, at the version the project pins, and
install the components the project lists:

```sh
git clone --branch v0.1.0 https://github.com/madialeva/toolchain-cpp.git ~/src/toolchain-cpp
~/src/toolchain-cpp/install.sh gcc qt libpqxx cpp-httplib protobuf buf
```

The project's CMake presets name the components from the project's parent
directory, `${sourceParentDir}`, with no environment variables:

```json
{
  "name": "native",
  "cacheVariables": {
    "CMAKE_CXX_COMPILER": "${sourceParentDir}/toolchain-cpp/software/gcc-16.2.0/bin/g++",
    "CMAKE_PREFIX_PATH": "${sourceParentDir}/toolchain-cpp/software/Qt/6.12.0/gcc_64;${sourceParentDir}/toolchain-cpp/software/protobuf-36.2"
  }
}
```

Not `${sourceDir}/..`: Qt does not find the host's packages (such as its
Linguist tools) through a path with `..` in a cross build. With toolchain-cpp
somewhere else, a `CMakeUserPresets.json` in the project changes those paths. The project's scripts take the installation directory from
a variable with the same default:

```sh
SOFTWARE_DIR="${SOFTWARE_DIR:-$ROOT/../toolchain-cpp/software}"
```

In GitHub Actions, the project and toolchain-cpp are checked out side by side,
inside the official GCC image: the `gcc` component takes a link to the image's
GCC as installed, so the job does not build GCC, and `software/` is cached by the
pinned version and the components:

```yaml
container: gcc:16.2.0-trixie
steps:
  - uses: actions/checkout@v7
    with:
      path: project
  - uses: actions/checkout@v7
    with:
      repository: madialeva/toolchain-cpp
      ref: v0.1.0
      path: toolchain-cpp
  - run: mkdir -p toolchain-cpp/software && ln -sfn /usr/local toolchain-cpp/software/gcc-16.2.0
  - uses: actions/cache@v6
    with:
      path: |
        toolchain-cpp/software
        !toolchain-cpp/software/gcc-16.2.0
      key: toolchain-cpp-v0.1.0-qt-libpqxx-cpp-httplib-protobuf-buf
  - run: toolchain-cpp/install.sh qt libpqxx cpp-httplib protobuf buf
```

## Versions

`versions.sh` holds the version of every component. The repository has its own
version (`VERSION`, tags `vX.Y.Z`), which the projects pin: a MAJOR version means
that a project must change its presets or scripts to move to it, such as with a
new GCC or Qt release.

## License

Released under the **MIT License**. See [LICENSE.md](LICENSE.md).
