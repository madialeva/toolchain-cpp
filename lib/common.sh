# Common functions of the components (components/*.sh) and install.sh, sourced by each
# of them (docs/toolchain.md, "Conventions").
# shellcheck shell=bash

TOOLCHAIN_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=../versions.sh
source "$TOOLCHAIN_ROOT/versions.sh"

# Everything goes to SOFTWARE_DIR, by default software/ in this repository (ignored by
# git): the downloads and sources in src/, and each component in prefixes of its own
SOFTWARE_DIR="${SOFTWARE_DIR:-$TOOLCHAIN_ROOT/software}"
SRC="$SOFTWARE_DIR/src"

# The stamp a component writes in each of its prefixes as the last step of installing
STAMP=.toolchain-cpp-installed

say() { echo ">> $*"; }
die() {
    echo "error: $*" >&2
    exit 1
}

# installed <prefix>...: whether every <prefix> holds a finished installation
installed() {
    local prefix
    for prefix; do
        [[ -f "$prefix/$STAMP" ]] || return 1
    done
}

# mark_installed <prefix>...: the last step of an installation
mark_installed() {
    local prefix
    for prefix; do
        date -u +%Y-%m-%dT%H:%M:%SZ >"$prefix/$STAMP"
    done
}

# require <component>: fails unless <component> is installed, saying how to install it
require() {
    "$TOOLCHAIN_ROOT/components/$1.sh" --status ||
        die "the $1 component is not installed in $SOFTWARE_DIR: run ./install.sh $1"
}

# component_main "$@": the command line of a component script, which defines NAME,
# VERSION, PREFIXES and install, and may redefine is_installed, define after_install
# (run once the prefixes are stamped) and set USAGE (its own options). With --status
# it only answers, with its exit status, whether the component is installed; without
# arguments it installs the component unless it is installed
is_installed() { installed "${PREFIXES[@]}"; }
component_main() {
    case "${1:-}" in
        --status)
            [[ $# -eq 1 ]] || component_usage
            is_installed
            exit
            ;;
        "") ;;
        *) component_usage ;;
    esac
    if is_installed; then
        say "$NAME $VERSION already installed in ${PREFIXES[*]}"
        exit 0
    fi
    install
    mark_installed "${PREFIXES[@]}"
    say "$NAME $VERSION installed in ${PREFIXES[*]}"
    if declare -F after_install >/dev/null; then
        after_install
    fi
}
component_usage() {
    echo "usage: $0 ${USAGE:-[--status]}" >&2
    exit 2
}

# ---- The native compiler -----------------------------------------------------------

# The native compiler is the system's gcc-toolset of the major version GCC_TOOLSET, which
# is not a component: it is used by its path, without enabling the toolset, and its
# driver finds its own binutils. Its libstdc++ is the system's plus a static part with
# what is newer, so what it builds needs no run path (docs/toolchain.md, "The native
# compiler")
NATIVE_GCC_DIR="/opt/rh/gcc-toolset-$GCC_TOOLSET/root/usr"

# use_native_gcc: for the components built with the native compiler, before anything is
# downloaded. Fails, naming the package to install, unless the toolset is there with a
# GCC of its major version
use_native_gcc() {
    local gcc_version=""
    if [[ -x "$NATIVE_GCC_DIR/bin/gcc" && -x "$NATIVE_GCC_DIR/bin/g++" ]]; then
        gcc_version="$("$NATIVE_GCC_DIR/bin/g++" -dumpfullversion)" || gcc_version=""
    fi
    [[ "${gcc_version%%.*}" == "$GCC_TOOLSET" ]] ||
        die "the native compiler, GCC $GCC_TOOLSET of the system's gcc-toolset-$GCC_TOOLSET, is not" \
            "in $NATIVE_GCC_DIR: install it as root with dnf install gcc-toolset-$GCC_TOOLSET-gcc-c++"
}

# cmake_native <source> <build> <prefix> [cmake options...]: configures, builds and
# installs a CMake project with the native compiler, in C++26, from an empty build
# directory, so that one configured with another compiler is not reused
cmake_native() {
    local source="$1" build="$2" prefix="$3"
    shift 3
    rm -rf "$build"
    cmake -S "$source" -B "$build" -G Ninja \
        -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$prefix" \
        -DCMAKE_C_COMPILER="$NATIVE_GCC_DIR/bin/gcc" -DCMAKE_CXX_COMPILER="$NATIVE_GCC_DIR/bin/g++" \
        -DCMAKE_CXX_STANDARD=26 "$@"
    cmake --build "$build" -j"$(nproc)"
    cmake --install "$build"
    rm -rf "$build"
}

# ---- The cross compiler -------------------------------------------------------------

# MINGW_TOOLCHAIN: the CMake toolchain file of the gcc-mingw component
MINGW_DIR="$SOFTWARE_DIR/gcc-$GCC_VERSION-mingw"
MINGW_TOOLCHAIN="$MINGW_DIR/toolchain.cmake"

# cmake_mingw <source> <build> <prefix> [cmake options...]: configures, builds and
# installs a CMake project for Windows with the cross compiler's toolchain file, in
# C++26, from an empty build directory. The roots of other -mingw components it needs
# go in -DCMAKE_FIND_ROOT_PATH among the options
cmake_mingw() {
    local source="$1" build="$2" prefix="$3"
    shift 3
    rm -rf "$build"
    cmake -S "$source" -B "$build" -G Ninja \
        -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$prefix" \
        -DCMAKE_TOOLCHAIN_FILE="$MINGW_TOOLCHAIN" -DCMAKE_CXX_STANDARD=26 "$@"
    cmake --build "$build" -j"$(nproc)"
    cmake --install "$build"
    rm -rf "$build"
}

# ---- Downloads, checked before anything is built or removed --------------------------

# download <url> <file>: downloads <url> into <file> unless it is there
download() {
    local url="$1" file="$2"
    [[ -f "$file" ]] && return
    mkdir -p "$(dirname "$file")"
    curl -fsSL -o "$file.part" "$url" || die "cannot download $url"
    mv "$file.part" "$file"
}

# check_sha256 <url> <file>: checks <file> against the SHA-256 published at <url>.sha256
# (its first field), as download.qt.io and ftp.postgresql.org publish them
check_sha256() {
    local url="$1" file="$2" expected actual
    expected="$(curl -fsSL "$url.sha256" | awk 'NR == 1 {print $1}')" ||
        die "cannot download $url.sha256"
    actual="$(sha256sum "$file" | cut -d' ' -f1)"
    [[ -n "$expected" && "$expected" == "$actual" ]] ||
        die "checksum mismatch for $file: remove it and run this again"
}

# download_signed <url> <file> [<extension>]: downloads <url> into <file> unless it is
# there, and its signature (<url>.sig, or the extension given, such as .asc) into
# <file> with that extension, every time
download_signed() {
    local url="$1" file="$2" ext="${3:-.sig}"
    download "$url" "$file"
    curl -fsSL -o "$file$ext" "$url$ext" || die "cannot download $url$ext"
}

# check_signature <keyring> <file> [<fingerprint> [<extension>]]: checks the signature of
# <file> (<file>.sig, or the extension given) with the keys of <keyring> and, given a
# fingerprint, that the primary key of the key that signed is that one (the last field
# of gpgv's VALIDSIG): a good signature of another key fails
check_signature() {
    local keyring="$1" file="$2" key="${3:-}" ext="${4:-.sig}" status
    if status="$(gpgv --status-fd 1 --keyring "$keyring" "$file$ext" "$file")"; then
        [[ -z "$key" ]] && return
        awk -v key="$key" '$2 == "VALIDSIG" && $NF == key {found = 1} END {exit !found}' \
            <<<"$status" && return
    fi
    die "bad signature for $file: remove it and run this again"
}

# gnu_keyring: the keyring of the GNU maintainers, downloaded once into SRC
GNU_KEYRING="$SRC/gnu-keyring.gpg"
gnu_keyring() {
    download https://ftp.gnu.org/gnu/gnu-keyring.gpg "$GNU_KEYRING"
}

# fetch_key <fingerprint> <keyring>: the key of <fingerprint>, downloaded once from
# keyserver.ubuntu.com into <keyring>. The key comes armored and gpgv reads binary
# keyrings: the base64 lines between the armor's headers and its checksum
fetch_key() {
    local key="$1" keyring="$2"
    [[ -f "$keyring" ]] && return
    mkdir -p "$(dirname "$keyring")"
    if ! curl -fsSL "https://keyserver.ubuntu.com/pks/lookup?op=get&search=0x$key" |
        sed -e '1,/^$/d' -e '/^[=-]/,$d' | base64 -d >"$keyring.part"; then
        die "cannot fetch the key $key from keyserver.ubuntu.com"
    fi
    mv "$keyring.part" "$keyring"
}

# git_tag <url> <tag> <directory> [git clone options...]: a shallow clone of <tag> of the
# official repository into SRC/<directory>, unless it is there
git_tag() {
    local url="$1" tag="$2" dir="$SRC/$3"
    shift 3
    [[ -d "$dir" ]] && return
    rm -rf "$dir.part"
    git clone -q --depth 1 --branch "$tag" "$@" "$url" "$dir.part" || die "cannot clone $tag of $url"
    mv "$dir.part" "$dir"
}
