#!/usr/bin/env bash
# The gcc-mingw component: a GCC cross compiler that runs on Linux and builds 64-bit
# Windows executables (x86_64-w64-mingw32), in $SOFTWARE_DIR/gcc-$GCC_VERSION-mingw
# (docs/toolchain.md, "gcc-mingw"):
#   - binutils $BINUTILS_VERSION   assembler, linker and the other binary tools
#   - mingw-w64 $MINGW_VERSION     Windows and C runtime headers, the C runtime (CRT)
#                                  and winpthreads
#   - GCC $GCC_VERSION, C and C++  the native compiler's release, from the same sources
#                                  (lib/common.sh, gcc_sources), built with the
#                                  system's gcc-toolset
#
# The target is fixed: Windows 10 or later (the minimum of Qt 6.12) with the Universal
# C Runtime (UCRT), SEH exceptions, POSIX threads on winpthreads and GCC's native
# Windows TLS for thread_local. Only the static runtime is built (libgcc, libstdc++,
# winpthreads): whatever the compiler builds carries it inside, with no extra flags,
# and needs only DLLs of the system (KERNEL32.dll and the UCRT's).
#
# The prefix is also the sysroot: mingw-w64 goes to x86_64-w64-mingw32/{include,lib},
# next to libstdc++, and a relative link `mingw` points there, where GCC looks for the
# system headers and libraries. The compilers find everything relative to themselves,
# so the directory can be moved.
#
# Every download is checked against its signature before anything is built or removed:
# GCC's source package with Oracle's key (lib/common.sh), binutils with the GNU keyring,
# and mingw-w64 with the key of its release manager, fetched once from
# keyserver.ubuntu.com by the fingerprint fixed below.
#
# The installation ends checking the compiler: it builds a C++26 test program with
# threads, thread_local, exceptions, copies of standard exceptions and shared_ptr,
# optimized and not, fails if the program imports any DLL but the Windows kernel's and
# the UCRT's or uses the emulated TLS, and runs it with Wine if there is one, in a Wine
# prefix of its own (~/.wine is not touched) and without a display. The check of a given
# executable is laxer: it only fails on a DLL of GCC's runtime or of another C runtime,
# or on the emulated TLS; the other DLLs it imports are the executable's own.
#
# It also installs toolchain.cmake, the CMake toolchain file of the compiler, with
# every path relative to itself, and applies to the installed libstdc++ headers the
# patches of patches/gcc-$GCC_VERSION-mingw-*.patch (GCC bugs that only show on
# Windows); an installed compiler that lacks either gets them without building
# anything, and is checked again.
#
#   components/gcc-mingw.sh                       install, then check
#   components/gcc-mingw.sh --check               only check the installed compiler
#   components/gcc-mingw.sh --check <executable>  only check that <executable> links
#                                                 GCC's runtime in, with the UCRT and
#                                                 the native TLS
#
# System requirements: the system's gcc-toolset (its gcc-c++), make, m4, bzip2, xz, curl,
# gpg, gpgv, rpm2cpio, cpio and patch, and about 7 GB of free disk for the build trees,
# removed at the end. It takes about a quarter of an hour with 12 cores; the compiler
# takes 0.5 GB.
set -euo pipefail
# shellcheck source=../lib/common.sh
source "$(dirname "$0")/../lib/common.sh"

TARGET=x86_64-w64-mingw32
PREFIX="$SOFTWARE_DIR/gcc-$GCC_VERSION-mingw"
# The key that signs the mingw-w64 releases (Jonathan Yong)
MINGW_KEY=CAF5641F74F7DFBA88AE205693BDB53CD4EBC740
# The installed libstdc++ headers, and the patches for them of this GCC release
HEADERS="$PREFIX/$TARGET/include/c++/$GCC_VERSION"
shopt -s nullglob
HEADER_PATCHES=("$TOOLCHAIN_ROOT/patches/gcc-$GCC_VERSION-mingw-"*.patch)
shopt -u nullglob

NAME=gcc-mingw
VERSION="$GCC_VERSION"
PREFIXES=("$PREFIX")
# Installed: stamped, with its CMake toolchain file and its header patches applied
is_installed() { installed "$PREFIX" && [[ -f "$PREFIX/toolchain.cmake" ]] && headers_patched; }
USAGE="[--status | --check [<executable>]]"

# check_executable <executable> [--system-only]: fails, naming them, if <executable>
# imports a DLL of GCC's runtime (libstdc++, libgcc, winpthreads, ...: this compiler
# links them in, and builds no DLL of them) or of another C runtime than the UCRT
# (objdump -p), or carries symbols of the emulated TLS (nm: an executable without
# symbols shows none). Any other DLL, such as those of Windows that a Qt application
# imports, is the executable's own: a project checks its list itself. With
# --system-only, for the compiler's test program, it also fails on any DLL that is not
# the Windows kernel's or the UCRT's
check_executable() {
    local exe="$1" system_only="${2:-}" problems=() dlls dll symbol
    [[ -f "$exe" ]] || die "$exe does not exist"
    dlls="$(LC_ALL=C "$PREFIX/bin/$TARGET-objdump" -p "$exe" | sed -n 's/^[[:space:]]*DLL Name: //p')"
    while read -r dll; do
        case "${dll,,}" in
            "" | kernel32.dll | ucrtbase.dll | api-ms-win-crt-*.dll) ;;
            libstdc++-*.dll | libgcc_s_*.dll | libwinpthread-*.dll | libatomic-*.dll | libgomp-*.dll | \
                libssp-*.dll | libquadmath-*.dll)
                problems+=("imports $dll, of GCC's runtime, which is linked in instead")
                ;;
            msvcrt.dll | msvcr[0-9]*.dll)
                problems+=("imports $dll, a C runtime other than the UCRT")
                ;;
            *)
                if [[ "$system_only" == --system-only ]]; then
                    problems+=("imports $dll, which is not the Windows kernel's nor the UCRT's")
                fi
                ;;
        esac
    done <<<"$dlls"
    while read -r symbol; do
        problems+=("uses the emulated TLS: $symbol")
    done < <(LC_ALL=C "$PREFIX/bin/$TARGET-nm" "$exe" 2>/dev/null | awk '$NF ~ /^__emutls/ {print $NF}')

    if ((${#problems[@]})); then
        echo "error: $exe does not pass the check:" >&2
        printf '  %s\n' "${problems[@]}" >&2
        return 1
    fi
    if [[ "$system_only" == --system-only ]]; then
        say "$exe imports only these DLLs of the system:"
    else
        say "$exe links GCC's runtime in, with the UCRT and the native TLS; it imports these DLLs:"
    fi
    # shellcheck disable=SC2001 # indents every line of a multi-line text
    sed 's/^/     /' <<<"$dlls"
}

# The test program and what it prints: threads that count in a thread_local variable
# and catch an exception, copies and moves of standard exceptions, a shared_ptr copied
# into each thread, and a C++26 feature
EXPECTED="threads=4 thread_local=4000 exceptions=4 copies=3 shared_ptr=1 c++26=26"
write_test_program() {
    cat <<'EOF'
#include <atomic>
#include <cstdio>
#include <format>
#include <memory>
#include <stdexcept>
#include <thread>
#include <utility>
#include <vector>

namespace {

thread_local int counter = 0;

// Pack indexing, new in C++26
template <typename... Ts>
constexpr auto first(Ts... values) {
    return values...[0];
}

}  // namespace

int main() {
    constexpr int threads = 4, rounds = 1000;
    std::atomic<int> total = 0, caught = 0;
    auto shared = std::make_shared<int>(26);
    {
        std::vector<std::jthread> workers;
        for (int i = 0; i < threads; ++i) {
            workers.emplace_back([&total, &caught, shared] {
                for (int round = 0; round < rounds; ++round) {
                    ++counter;
                }
                total += counter;
                try {
                    throw std::runtime_error("thrown in a thread");
                } catch (const std::runtime_error &) {
                    ++caught;
                }
            });
        }
    }
    // Copies and moves of the exceptions whose members C++26 defines in the headers and
    // libstdc++.a out of line (patches/gcc-16.2.1-mingw-stdexcept.patch)
    std::logic_error logic("logic");
    std::runtime_error runtime("runtime");
    std::range_error range("range");
    auto logic_copy = logic;
    auto runtime_copy = std::move(runtime);
    auto range_copy = range;
    logic = std::move(logic_copy);
    runtime = runtime_copy;
    range = std::move(range_copy);
    const int copies = (logic.what()[0] == 'l') + (runtime.what()[1] == 'u') + (range.what()[1] == 'a');
    // Not std::println: on Windows it needs libstdc++exp.a (-lstdc++exp)
    std::fputs(std::format("threads={} thread_local={} exceptions={} copies={} shared_ptr={} "
                           "c++26={}\n",
                           threads, total.load(), caught.load(), copies, shared.use_count(),
                           first(*shared, 0))
                   .c_str(),
               stdout);
    return total == threads * rounds && caught == threads && copies == 3 &&
                   shared.use_count() == 1
               ? 0
               : 1;
}
EOF
}

# The check's directory: the test program, and the Wine prefix and its log
check_dir=""
cleanup_check() {
    if [[ -d "$check_dir/wine" ]]; then
        WINEPREFIX="$check_dir/wine" wineserver -k 2>/dev/null || true
        WINEPREFIX="$check_dir/wine" wineserver -w 2>/dev/null || true
    fi
    rm -rf "$check_dir"
}

# check_compiler: builds the test program with no extra flags, optimized and not (the
# copies of the exceptions are inlined only when optimized), checks both, and runs them
# with Wine if it is in the PATH
check_compiler() {
    local output status exe
    check_dir="$(mktemp -d)"
    trap cleanup_check EXIT
    cd "$check_dir"
    write_test_program >test.cpp
    "$PREFIX/bin/$TARGET-g++" -std=c++26 -O2 -o test.exe test.cpp
    "$PREFIX/bin/$TARGET-g++" -std=c++26 -O0 -o test-O0.exe test.cpp
    check_executable test.exe --system-only
    check_executable test-O0.exe --system-only

    if ! command -v wine >/dev/null; then
        echo ">> warning: no wine in the PATH: test.exe and test-O0.exe were not run" >&2
        return
    fi
    for exe in test.exe test-O0.exe; do
        # A prefix of its own, no display so that no window opens, no offer to install
        # Mono or Gecko, and a time limit should the program hang
        status=0
        output="$(env -u DISPLAY -u WAYLAND_DISPLAY -u WINEARCH WINEPREFIX="$check_dir/wine" \
            WINEDEBUG=-all WINEDLLOVERRIDES="mscoree,mshtml=" timeout 120 wine "$exe" \
            2>wine.log)" || status=$?
        output="${output//$'\r'/}"
        if ((status != 0)) || [[ "$output" != "$EXPECTED" ]]; then
            echo "error: $exe failed under $(wine --version) (exit status $status), printing:" >&2
            # shellcheck disable=SC2001 # indents every line of a multi-line text
            sed 's/^/  /' <<<"$output" >&2
            echo "instead of:" >&2
            echo "  $EXPECTED" >&2
            tail -n 20 wine.log >&2
            exit 1
        fi
        say "$exe under $(wine --version): $output"
    done
    say "the cross compiler in $PREFIX works"
}

install() {
    local binutils_tarball mingw_tarball mingw_keyring work mingw_src build_cc tarball
    use_toolset

    # The sources of binutils and mingw-w64, checked before anything is built or removed
    binutils_tarball="$SRC/binutils-$BINUTILS_VERSION.tar.xz"
    mingw_tarball="$SRC/mingw-w64-v$MINGW_VERSION.tar.bz2"
    mingw_keyring="$SRC/mingw-w64-keyring.gpg"
    download_signed "https://ftpmirror.gnu.org/binutils/binutils-$BINUTILS_VERSION.tar.xz" "$binutils_tarball"
    download_signed "https://downloads.sourceforge.net/project/mingw-w64/mingw-w64/mingw-w64-release/mingw-w64-v$MINGW_VERSION.tar.bz2" \
        "$mingw_tarball"
    gnu_keyring
    fetch_key "$MINGW_KEY" "$mingw_keyring"
    check_signature "$GNU_KEYRING" "$binutils_tarball"
    check_signature "$mingw_keyring" "$mingw_tarball" "$MINGW_KEY"

    # The compilers and flags of the environment are not meant for Windows, and the
    # configure scripts of mingw-w64 would take them
    unset CC CXX CPP CFLAGS CXXFLAGS CPPFLAGS LDFLAGS

    # The source and build trees, in a work directory of their own: the GCC sources,
    # checked, with GMP, MPFR and MPC in their tree (no -devel packages needed)
    work="$SRC/gcc-$GCC_VERSION-mingw-build"
    rm -rf "$work"
    mkdir -p "$work"
    gcc_sources "$work"
    cd "$work"
    for tarball in "$binutils_tarball" "$mingw_tarball"; do
        tar -xf "$tarball"
    done
    mingw_src="$work/mingw-w64-v$MINGW_VERSION"

    # Every download is checked: only now does an install that did not finish go away
    rm -rf "$PREFIX"
    # The cross tools are found by name (x86_64-w64-mingw32-gcc, ...), and the system may
    # have others of an older release
    export PATH="$PREFIX/bin:$PATH"
    build_cc=(CC="$TOOLSET_DIR/bin/gcc" CXX="$TOOLSET_DIR/bin/g++")

    # 1. binutils
    mkdir build-binutils
    (
        cd build-binutils
        "../binutils-$BINUTILS_VERSION/configure" --prefix="$PREFIX" --target="$TARGET" \
            --with-sysroot="$PREFIX" "${build_cc[@]}"
        make -j"$(nproc)"
        make install-strip
    )

    # 2. The mingw-w64 headers, with the UCRT and Windows 10 as defaults, and the link to
    # them where GCC looks for the system headers and libraries (<sysroot>/mingw)
    mkdir build-headers
    (
        cd build-headers
        "$mingw_src/mingw-w64-headers/configure" --prefix="$PREFIX/$TARGET" --host="$TARGET" \
            --with-default-msvcrt=ucrt --with-default-win32-winnt=0x0A00
        make install
    )
    ln -s "$TARGET" "$PREFIX/mingw"

    # 3. The compiler alone (all-gcc), to build the C runtime with it. POSIX threads,
    # native TLS and the static runtime only; libstdc++'s steady_clock and sleeps on the
    # clock_gettime and nanosleep of winpthreads, instead of the wall clock
    mkdir build-gcc
    (
        cd build-gcc
        "../gcc-$GCC_VERSION/configure" --prefix="$PREFIX" --target="$TARGET" \
            --with-sysroot="$PREFIX" --enable-languages=c,c++ --disable-multilib \
            --enable-threads=posix --enable-tls --disable-shared --enable-libstdcxx-time=yes \
            --without-isl "${build_cc[@]}"
        make -j"$(nproc)" all-gcc
        make install-gcc
    )

    # 4. The C runtime, 64-bit only, with the UCRT as libmsvcrt.a
    mkdir build-crt
    (
        cd build-crt
        "$mingw_src/mingw-w64-crt/configure" --prefix="$PREFIX/$TARGET" --host="$TARGET" \
            --enable-lib64 --disable-lib32 --with-default-msvcrt=ucrt
        make -j"$(nproc)"
        make install
    )

    # 5. winpthreads, static only: its configure links no program, so it does not need
    # libgcc yet
    mkdir build-winpthreads
    (
        cd build-winpthreads
        "$mingw_src/mingw-w64-libraries/winpthreads/configure" --prefix="$PREFIX/$TARGET" \
            --host="$TARGET" --disable-shared --enable-static
        make -j"$(nproc)"
        make install
    )

    # 6. The rest of GCC: libgcc, libstdc++ and the other runtime libraries
    (
        cd build-gcc
        make -j"$(nproc)"
        make install-strip
    )

    # The tarballs stay for a later rebuild; the source and build trees take several GB
    cd "$SRC"
    rm -rf "$work"
}

# write_toolchain_file: the CMake toolchain file, next to the compiler. A cross-built Qt
# kit chain-loads it by its absolute path, and the projects' presets name it. Its paths
# are relative to the file; the roots of a build's dependencies go to
# CMAKE_FIND_ROOT_PATH, and nothing of the Linux system is found
write_toolchain_file() {
    cat >"$PREFIX/toolchain.cmake" <<'EOF'
# The CMake toolchain of toolchain-cpp's gcc-mingw component: builds for 64-bit Windows
# with the GCC of this prefix, found relative to this file (docs/toolchain.md).
# The roots of the dependencies (the prefixes of the -mingw components) go to
# CMAKE_FIND_ROOT_PATH; libraries, headers and packages are only searched for there
# and in the compiler's sysroot, never in the Linux system.
set(CMAKE_SYSTEM_NAME Windows)
set(CMAKE_SYSTEM_PROCESSOR x86_64)

set(_toolchain_cpp_mingw "${CMAKE_CURRENT_LIST_DIR}/bin/x86_64-w64-mingw32")
set(CMAKE_C_COMPILER "${_toolchain_cpp_mingw}-gcc")
set(CMAKE_CXX_COMPILER "${_toolchain_cpp_mingw}-g++")
set(CMAKE_RC_COMPILER "${_toolchain_cpp_mingw}-windres")
set(CMAKE_AR "${_toolchain_cpp_mingw}-ar")
set(CMAKE_RANLIB "${_toolchain_cpp_mingw}-ranlib")

list(APPEND CMAKE_FIND_ROOT_PATH "${CMAKE_CURRENT_LIST_DIR}/x86_64-w64-mingw32")
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)
EOF
    say "the CMake toolchain file is $PREFIX/toolchain.cmake"
}

# headers_patched: every patch of HEADER_PATCHES is applied to the installed headers
headers_patched() {
    local patch_file
    for patch_file in "${HEADER_PATCHES[@]}"; do
        patch -p1 -R -s -f --dry-run -d "$HEADERS" <"$patch_file" >/dev/null || return 1
    done
}

# patch_headers: applies to the installed headers the patches of HEADER_PATCHES that are
# not applied yet; one that does not apply cleanly stops the installation
patch_headers() {
    local patch_file
    for patch_file in "${HEADER_PATCHES[@]}"; do
        if ! patch -p1 -R -s -f --dry-run -d "$HEADERS" <"$patch_file" >/dev/null; then
            patch -p1 -s -f --dry-run -d "$HEADERS" <"$patch_file" >/dev/null ||
                die "$patch_file does not apply to $HEADERS"
            patch -p1 -s -f -d "$HEADERS" <"$patch_file"
            say "applied ${patch_file#"$TOOLCHAIN_ROOT/"} to $HEADERS"
        fi
    done
}

after_install() {
    write_toolchain_file
    patch_headers
    check_compiler
}

# An installed compiler that lacks the toolchain file or a header patch gets them,
# building nothing, and is checked again
if [[ $# -eq 0 ]] && installed "$PREFIX" && ! is_installed; then
    [[ -f "$PREFIX/toolchain.cmake" ]] || write_toolchain_file
    patch_headers
    check_compiler
fi

case "${1:-}" in
    --check)
        is_installed || die "the gcc-mingw component is not installed in $SOFTWARE_DIR: run ./install.sh gcc-mingw"
        case $# in
            1) check_compiler ;;
            2) check_executable "$2" ;;
            *) component_usage ;;
        esac
        exit
        ;;
esac
component_main "$@"
