#!/usr/bin/env bash
# The gcc component: GCC $GCC_VERSION for C and C++, the native compiler of the projects
# and of the components, in $SOFTWARE_DIR/gcc-$GCC_VERSION (docs/toolchain.md, "gcc").
#
# It is the GCC of the system's gcc-toolset-$GCC_TOOLSET, built from the same sources: the
# toolset's source package, which Oracle publishes and signs (lib/common.sh,
# gcc_sources). The toolset builds it, so there is no bootstrap. Unlike the toolset, it
# builds for the x86-64 baseline (--with-arch=x86-64 --with-tune=generic), not for
# x86-64-v2: everything it builds, its own static runtime (libstdc++.a, libgcc.a)
# included, runs on any x86-64 CPU. Code for x86-64-v2 asks for it with
# -march=x86-64-v2, as the qt-static kit does.
#
# Its assembler and linker are the toolset's binutils (--with-as, --with-ld), those of
# the projects' CI, where the toolset itself is the compiler. Its libstdc++ is newer
# than the system's: what it builds needs a run path to it, or -static-libstdc++.
#
# A prefix that is a symbolic link to a GCC of the same version counts as installed: the
# toolset's, in the CI of the projects.
#
# The installation ends checking the compiler: it builds a C++26 test program with
# reflection, threads, exceptions and iostreams, with the static runtime and with the
# shared one and a run path, runs both, and fails if the static one carries any
# instruction beyond the x86-64 baseline.
#
#   components/gcc.sh          install, then check
#   components/gcc.sh --check  only check the installed compiler
#
# System requirements: the system's gcc-toolset (its gcc-c++), make, m4, bzip2, xz,
# curl, gpg, rpm2cpio, cpio and patch, and about 6 GB of free disk for the build trees,
# removed at the end. It takes about twelve minutes with 12 cores; the compiler takes
# 0.3 GB.
set -euo pipefail
# shellcheck source=../lib/common.sh
source "$(dirname "$0")/../lib/common.sh"

NAME=gcc
VERSION="$GCC_VERSION"
PREFIXES=("$GCC_DIR")
is_installed() { gcc_installed; }
USAGE="[--status | --check]"

# The instructions of the x86-64-v2 level beyond the baseline (SSE3, SSSE3, SSE4.1,
# SSE4.2, POPCNT, CMPXCHG16B), as objdump names them. Their VEX forms belong to AVX, the
# x86-64-v3 level, and start with v
V2_INSTRUCTIONS='addsubp[sd]|haddp[sd]|hsubp[sd]|lddqu|movddup|movs[hl]dup|fisttp[sl]?l?'
V2_INSTRUCTIONS+='|pabs[bwd]|palignr|phadd(w|d|sw)|phsub(w|d|sw)|pmaddubsw|pmulhrsw|pshufb|psign[bwd]'
V2_INSTRUCTIONS+='|blendv?p[sd]|dpp[sd]|extractps|insertps|movntdqa|mpsadbw|packusdw|pblendvb|pblendw'
V2_INSTRUCTIONS+='|pcmpeqq|pextr[bdq]|phminposuw|pinsr[bdq]|pmax(sb|sd|ud|uw)|pmin(sb|sd|ud|uw)'
V2_INSTRUCTIONS+='|pmov[sz]x[bwd][wdq]|pmuldq|pmulld|ptest|round[ps][sd]'
V2_INSTRUCTIONS+='|crc32[bwlq]?|pcmp[ei]str[im]|pcmpgtq|popcnt[wlq]?|cmpxchg16b'

# check_baseline <executable>: fails, naming the functions, if <executable> carries an
# instruction of x86-64-v2 beyond the baseline (the toolset's objdump)
check_baseline() {
    local exe="$1" found
    found="$(LC_ALL=C "$TOOLSET_DIR/bin/objdump" -d --no-show-raw-insn "$exe" | awk -v re="^($V2_INSTRUCTIONS)\$" '
        /^[0-9a-f]+ <.*>:$/ { function_name = $2; next }
        NF >= 2 && $1 ~ /:$/ && $2 ~ re { print "  " $2 " in " function_name }' | sort -u)"
    if [[ -n "$found" ]]; then
        echo "error: $exe needs a CPU above the x86-64 baseline:" >&2
        echo "$found" >&2
        return 1
    fi
    say "$exe needs no instruction beyond the x86-64 baseline"
}

# The test program and what it prints: reflection on a struct's members, threads that
# count in a thread_local variable and catch an exception, and a hash map, printed
# through iostreams, whose initialization the static runtime carries
EXPECTED="members=xy threads=4000 caught=4 words=2"
write_test_program() {
    cat <<'EOF'
#include <atomic>
#include <format>
#include <iostream>
#include <meta>
#include <stdexcept>
#include <string>
#include <thread>
#include <unordered_map>
#include <vector>

namespace {

struct Point {
    int x;
    int y;
};

// Reflection, new in C++26: the names of the members of T
template <typename T>
std::string members() {
    std::string names;
    template for (constexpr auto member : std::define_static_array(std::meta::nonstatic_data_members_of(
                      ^^T, std::meta::access_context::unchecked()))) {
        names += std::meta::identifier_of(member);
    }
    return names;
}

thread_local int counter = 0;

} // namespace

int main() {
    std::atomic<int> total = 0;
    std::atomic<int> caught = 0;
    {
        std::vector<std::jthread> threads;
        for (int i = 0; i < 4; ++i) {
            threads.emplace_back([&] {
                for (int j = 0; j < 1000; ++j) {
                    ++counter;
                }
                total += counter;
                try {
                    throw std::runtime_error("thread");
                } catch (const std::exception &) {
                    ++caught;
                }
            });
        }
    }
    std::unordered_map<std::string, int> words;
    for (const char *word : {"a", "b", "a"}) {
        ++words[word];
    }
    std::cout << std::format("members={} threads={} caught={} words={}", members<Point>(),
                             total.load(), caught.load(), words["a"])
              << '\n';
}
EOF
}

# check_compiler: builds the test program with the static runtime and with the shared
# one, runs both from an empty environment, and checks the CPU level of the static one
check_dir=""
check_compiler() {
    local exe output
    use_toolset
    check_dir="$(mktemp -d)"
    trap 'rm -rf "$check_dir"' EXIT
    write_test_program >"$check_dir/test.cpp"
    "$GCC_DIR/bin/g++" -std=c++26 -freflection -O2 -static-libstdc++ -static-libgcc \
        -o "$check_dir/test-static" "$check_dir/test.cpp"
    "$GCC_DIR/bin/g++" -std=c++26 -freflection -O2 -Wl,-rpath,"$(libstdcxx_dir)" \
        -o "$check_dir/test-shared" "$check_dir/test.cpp"
    for exe in test-static test-shared; do
        output="$(env -i "$check_dir/$exe")" || die "$exe failed with exit status $?"
        [[ "$output" == "$EXPECTED" ]] || die "$exe printed '$output' instead of '$EXPECTED'"
        say "$exe: $output"
    done
    check_baseline "$check_dir/test-static"
    say "the native compiler in $GCC_DIR works"
}

install() {
    local work
    use_toolset
    [[ -L "$GCC_DIR" ]] && die "$GCC_DIR is a link to a GCC that is not $GCC_VERSION: remove it"

    # The compilers and flags of the environment are not meant for this build
    unset CC CXX CPP CFLAGS CXXFLAGS CPPFLAGS LDFLAGS

    # The sources, checked, in a work directory of their own; only now does an install
    # that did not finish go away
    work="$SRC/gcc-$GCC_VERSION-build"
    rm -rf "$work"
    mkdir -p "$work"
    gcc_sources "$work"
    rm -rf "$GCC_DIR"

    mkdir "$work/build"
    (
        cd "$work/build"
        "$work/gcc-$GCC_VERSION/configure" --prefix="$GCC_DIR" --enable-languages=c,c++ \
            --disable-multilib --disable-bootstrap --enable-checking=release --without-isl \
            --with-arch=x86-64 --with-tune=generic \
            --with-as="$TOOLSET_DIR/bin/as" --with-ld="$TOOLSET_DIR/bin/ld" \
            CC="$TOOLSET_DIR/bin/gcc" CXX="$TOOLSET_DIR/bin/g++"
        make -j"$(nproc)"
        make install-strip
    )

    # The source package stays for a later rebuild; the trees take several GB
    cd "$SRC"
    rm -rf "$work"
}

after_install() { check_compiler; }

case "${1:-}" in
    --check)
        [[ $# -eq 1 ]] || component_usage
        [[ -L "$GCC_DIR" ]] && die "$GCC_DIR is a link to another GCC: only a GCC built here is checked"
        installed "$GCC_DIR" || die "the gcc component is not installed in $SOFTWARE_DIR: run ./install.sh gcc"
        check_compiler
        exit
        ;;
esac
component_main "$@"
