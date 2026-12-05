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

# ---- The system's gcc-toolset, which builds the compilers -----------------------------

# The system's gcc-toolset of the major version GCC_TOOLSET builds the native compiler
# (gcc) and the cross compiler (gcc-mingw); at the release of versions.sh, it is also the
# compiler of the projects' CI. It is not a component: it is used by its path, without
# enabling the toolset, and its driver finds its own binutils (docs/toolchain.md, "The
# system's gcc-toolset")
TOOLSET_DIR="/opt/rh/gcc-toolset-$GCC_TOOLSET/root/usr"

# use_toolset: for the components built with the toolset, before anything is downloaded.
# Fails, naming the package to install, unless the toolset is there with a GCC of its
# major version
use_toolset() {
    local gcc_version=""
    if [[ -x "$TOOLSET_DIR/bin/gcc" && -x "$TOOLSET_DIR/bin/g++" ]]; then
        gcc_version="$("$TOOLSET_DIR/bin/g++" -dumpfullversion)" || gcc_version=""
    fi
    [[ "${gcc_version%%.*}" == "$GCC_TOOLSET" ]] ||
        die "GCC $GCC_TOOLSET of the system's gcc-toolset-$GCC_TOOLSET, which builds the compilers, is" \
            "not in $TOOLSET_DIR: install it as root with dnf install gcc-toolset-$GCC_TOOLSET-gcc-c++"
}

# ---- The GCC sources ----------------------------------------------------------------

# The sources of gcc and gcc-mingw are those of the toolset's GCC: the source package of
# gcc-toolset-$GCC_TOOLSET-gcc, which Oracle publishes signed with the key of Oracle
# Linux 9 (docs/toolchain.md, "The GCC sources")
GCC_SRPM="gcc-toolset-$GCC_TOOLSET-gcc-$GCC_VERSION-$GCC_SRPM_RELEASE.src.rpm"
GCC_SRPM_URL="https://oss.oracle.com/ol9/SRPMS-updates/$GCC_SRPM"
# Oracle Linux release key 1, which signs the packages of Oracle Linux 9
ORACLE_KEY=3E6D826D3FBAB389C2F38E34BC4D06A08D8B756F
ORACLE_KEY_URL=https://yum.oracle.com/RPM-GPG-KEY-oracle-ol9
# The patches of the package that are fixes of the compiler and of libstdc++, applied
# with their -p level as its spec applies them; the rest are Red Hat's packaging (the
# libstdc++ of its toolsets, its tests, Fortran, offloading)
GCC_SRPM_PATCHES=(gcc16-pr119006.patch:0 gcc16-pr126667.patch:0 gcc16-RHEL-150603.patch:1)

# oracle_rpmdb: an RPM database of its own in SRC, made once, with Oracle's key as its only
# key: the key is downloaded from Oracle, and only the one whose primary fingerprint is
# ORACLE_KEY goes in. rpmkeys needs no root with --dbpath; gpg runs in a temporary home
ORACLE_RPMDB="$SRC/oracle-rpmdb"
oracle_rpmdb() {
    local file="$SRC/RPM-GPG-KEY-oracle-ol9" home
    [[ -d "$ORACLE_RPMDB" ]] && return
    download "$ORACLE_KEY_URL" "$file"
    home="$(mktemp -d)"
    if ! GNUPGHOME="$home" gpg --batch --quiet --import "$file" 2>/dev/null ||
        ! GNUPGHOME="$home" gpg --batch --armor --export "$ORACLE_KEY" >"$home/key.asc" ||
        [[ ! -s "$home/key.asc" ]]; then
        rm -rf "$home"
        die "the key $ORACLE_KEY is not in $file: remove it and run this again"
    fi
    rm -rf "$ORACLE_RPMDB.part"
    mkdir -p "$ORACLE_RPMDB.part"
    rpmkeys --dbpath "$ORACLE_RPMDB.part" --import "$home/key.asc" || die "cannot import $ORACLE_KEY"
    rm -rf "$home"
    mv "$ORACLE_RPMDB.part" "$ORACLE_RPMDB"
}

# check_rpm_signature <package>: checks that <package> is signed by Oracle's key and
# that its digests match. An unsigned package passes rpmkeys with its digests alone, so
# the line of the signature is required
check_rpm_signature() {
    local package="$1" output
    oracle_rpmdb
    if output="$(LC_ALL=C rpmkeys --dbpath "$ORACLE_RPMDB" --checksig -v "$package")" &&
        grep -qi "Signature, key ID ${ORACLE_KEY: -8}: OK" <<<"$output"; then
        return
    fi
    die "bad signature for $package: remove it and run this again"
}

# gcc_sources <directory>: the GCC sources in <directory>/gcc-$GCC_VERSION, with the
# package's fixes applied and GMP, MPFR and MPC in the source tree (no -devel packages),
# after checking the package. The package stays in SRC
gcc_sources() {
    local dir="$1" package="$SRC/$GCC_SRPM" entry
    download "$GCC_SRPM_URL" "$package"
    check_rpm_signature "$package"
    mkdir -p "$dir/package"
    (cd "$dir/package" && rpm2cpio "$package" | cpio -idm --quiet) || die "cannot extract $package"
    tar -xf "$dir/package/gcc-$GCC_VERSION-"*.tar.xz -C "$dir"
    mv "$dir/gcc-$GCC_VERSION-"*/ "$dir/gcc-$GCC_VERSION"
    for entry in "${GCC_SRPM_PATCHES[@]}"; do
        patch -d "$dir/gcc-$GCC_VERSION" -s -f -p"${entry##*:}" <"$dir/package/${entry%:*}" ||
            die "${entry%:*} of $GCC_SRPM does not apply"
    done
    rm -rf "$dir/package"
    # Without ISL, as the toolset: it only serves the Graphite loop optimizations
    (cd "$dir/gcc-$GCC_VERSION" && ./contrib/download_prerequisites --no-graphite)
}

# ---- The native compiler -----------------------------------------------------------

# The native compiler is the gcc component, in GCC_DIR: the toolset's GCC built for the
# x86-64 baseline (docs/toolchain.md, "gcc")
GCC_DIR="$SOFTWARE_DIR/gcc-$GCC_VERSION"

# gcc_installed: the native compiler is installed, or its prefix is a link to a GCC of
# the same version (the toolset's, in the CI of the projects)
gcc_installed() {
    if [[ -L "$GCC_DIR" ]]; then
        [[ -x "$GCC_DIR/bin/g++" && "$("$GCC_DIR/bin/g++" -dumpfullversion)" == "$GCC_VERSION" ]]
    else
        installed "$GCC_DIR"
    fi
}

# libstdcxx_dir: the directory of the native compiler's libstdc++
libstdcxx_dir() {
    dirname "$(readlink -f "$("$GCC_DIR/bin/g++" -print-file-name=libstdc++.so)")"
}

# use_native_gcc: for the components built with the native compiler. Its libstdc++ is
# newer than the system's, so the executables they install get a run path to its
# directory (LIBSTDCXX_DIR)
use_native_gcc() {
    require gcc
    LIBSTDCXX_DIR="$(libstdcxx_dir)"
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
        -DCMAKE_C_COMPILER="$GCC_DIR/bin/gcc" -DCMAKE_CXX_COMPILER="$GCC_DIR/bin/g++" \
        -DCMAKE_CXX_STANDARD=26 -DCMAKE_EXE_LINKER_FLAGS="-Wl,-rpath,$LIBSTDCXX_DIR" "$@"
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
