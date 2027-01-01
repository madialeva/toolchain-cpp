#!/usr/bin/env bash
# The sqlite component: SQLite $SQLITE_VERSION, its static library and the sqlite3
# command, in $SOFTWARE_DIR/sqlite-$SQLITE_VERSION (docs/toolchain.md, "Libraries"),
# built with the native GCC. The library is PIC, since it is also linked into Qt
# executables.
#
# Two direct compilations of the official tarball, as SQLite documents, instead of its
# configure, which links zlib and readline if they happen to be installed. The tarball
# is checked against the SHA3-256 that sqlite.org publishes, pinned in versions.sh.
#
# System requirements: curl and openssl (the command).
set -euo pipefail
# shellcheck source=../lib/common.sh
source "$(dirname "$0")/../lib/common.sh"

PREFIX="$SOFTWARE_DIR/sqlite-$SQLITE_VERSION"
NAME=sqlite
VERSION="$SQLITE_VERSION"
PREFIXES=("$PREFIX")

# The options of the library and of the command (docs/toolchain.md, "Libraries"): those of
# SQLite's configure, no string literals in double quotes, fdatasync and the thread-safe
# time functions
OPTIONS=(
    -O2 -DSQLITE_THREADSAFE=1 -DSQLITE_ENABLE_MATH_FUNCTIONS -DSQLITE_ENABLE_PERCENTILE
    -DSQLITE_DQS=0 -DHAVE_FDATASYNC=1 -DHAVE_GMTIME_R=1 -DHAVE_LOCALTIME_R=1
)
# What SQLite's configure adds to the command, but zlib: .recover and .dbinfo, for
# example, need dbpage
COMMAND_OPTIONS=(
    -DSQLITE_ENABLE_BYTECODE_VTAB -DSQLITE_ENABLE_DBPAGE_VTAB -DSQLITE_ENABLE_DBSTAT_VTAB
    -DSQLITE_ENABLE_EXPLAIN_COMMENTS -DSQLITE_ENABLE_FTS4 -DSQLITE_ENABLE_OFFSET_SQL_FUNC
    -DSQLITE_ENABLE_RTREE -DSQLITE_ENABLE_STMTVTAB -DSQLITE_ENABLE_UNKNOWN_SQL_FUNCTION
    -DSQLITE_STRICT_SUBTYPE=1
)

install() {
    local major minor patch name url tarball actual src build library command
    require gcc

    # The downloads name 3.55.0 as 3550000
    IFS=. read -r major minor patch <<<"$SQLITE_VERSION"
    name="sqlite-autoconf-$(printf '%d%02d%02d00' "$major" "$minor" "$patch")"
    url="https://sqlite.org/$SQLITE_YEAR/$name.tar.gz"
    tarball="$SRC/$name.tar.gz"
    download "$url" "$tarball"
    actual="$(openssl dgst -sha3-256 -r "$tarball" | cut -d' ' -f1)"
    [[ -n "$actual" && "$actual" == "$SQLITE_SHA3_256" ]] ||
        die "checksum mismatch for $tarball: remove it and run this again"
    src="$SRC/$name"
    [[ -d "$src" ]] || tar -xf "$tarball" -C "$SRC"

    build="$SRC/sqlite-$SQLITE_VERSION-build"
    rm -rf "$build" "$PREFIX"
    mkdir -p "$build"
    # Both at once: each one compiles the whole of SQLite
    "$GCC_DIR/bin/gcc" "${OPTIONS[@]}" -fPIC -c "$src/sqlite3.c" -o "$build/sqlite3.o" &
    library=$!
    "$GCC_DIR/bin/gcc" "${OPTIONS[@]}" "${COMMAND_OPTIONS[@]}" -I"$src" \
        "$src/shell.c" "$src/sqlite3.c" -o "$build/sqlite3" -lm &
    command=$!
    wait "$library" || die "the library of SQLite does not compile"
    wait "$command" || die "the sqlite3 command does not compile"

    mkdir -p "$PREFIX"/{bin,include,lib}
    "$GCC_DIR/bin/gcc-ar" rcs "$PREFIX/lib/libsqlite3.a" "$build/sqlite3.o"
    cp "$src/sqlite3.h" "$src/sqlite3ext.h" "$PREFIX/include"
    cp "$build/sqlite3" "$PREFIX/bin"
    rm -rf "$build"
}

component_main "$@"
