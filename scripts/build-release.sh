#!/usr/bin/env bash
#
# Builds the kayte command for one platform and packs it as .tar.gz and
# .zip in dist/. This is what .github/workflows/build.yml runs; it works
# the same on your own machine.
#
#   scripts/build-release.sh <target> [version]
#
# Targets, and where each one has to be built:
#   macos-arm64      on macOS (Apple Silicon), with fpc on PATH
#   linux-amd64      on Linux x86_64, with fpc and gcc on PATH
#   linux-arm64      on Linux aarch64, with fpc and gcc on PATH
#   windows-x86_64   on Linux x86_64: cross compiled
#   windows-aarch64  on Linux x86_64: cross compiled
#
# FreePascal 3.2.2 can't build for Windows on ARM, so the Windows targets
# use a FreePascal development compiler built from source at FPC_COMMIT
# (by the release FreePascal on PATH), and llvm-mingw for the assembler,
# linker and the kaytearm64pe.dll that kayte.exe loads. Both are cached in
# TOOLS_DIR, so only the first build is slow.
#
# FPC is the compiler for the macOS and Linux targets (default: fpc), and
# FPC_OPTS extra options for it, e.g. when it has no config of its own:
#   FPC=/path/to/fpc FPC_OPTS="-n -Fu/path/to/units/aarch64-darwin/*"
#
# Version defaults to "git describe". An archive holds kayte, the files it
# needs next to it (kayte_native_rt.c for --native / --llvm, and the native
# backend's library on Linux and Windows on ARM), README.md and License.

set -euo pipefail

TARGET="${1:?usage: $0 <macos-arm64|linux-amd64|linux-arm64|windows-x86_64|windows-aarch64> [version]}"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="${2:-$(git -C "$REPO_ROOT" describe --tags --always --dirty 2>/dev/null || echo dev)}"

# The FreePascal and llvm-mingw used for Windows. Changing one of these
# changes what CI caches; update the checksums with the release.
# Programs built for Windows on ARM only work with FreePascal from
# 6 July 2026 (before that, leaving a try...finally with Exit crashes: FPC
# issue 40203) to early October 2026 (from about 24 October they crash at
# start-up). This is 4 October; tests/ci/fpc_probe.pas checks a new one.
# The environment can choose another.
FPC_COMMIT="${FPC_COMMIT:-14b2b0de312f6b1ce6f018e312790886b3c1f88f}"
FPC_REPO="https://gitlab.com/freepascal.org/fpc/source.git"
FPC_VERSION="3.3.1"
LLVM_MINGW_TAG="20261202"
LLVM_MINGW_SHA256="a6e2251b0e80035795726afe6b8f5be7c095826ff28434188ce18c4b82f0802b" # ubuntu x86_64 build
TOOLS_DIR="${TOOLS_DIR:-$REPO_ROOT/build/tools}"
FPC="${FPC:-fpc}"
read -r -a FPC_OPTS <<< "${FPC_OPTS:-}"

NAME="kayte-$VERSION-$TARGET"
STAGE="$REPO_ROOT/build/release/$NAME"
UNITS="$REPO_ROOT/build/release/units-$TARGET"
DIST="$REPO_ROOT/dist"

info() { echo "[build-release] $*"; }
die()  { echo "[build-release] error: $*" >&2; exit 1; }

sha256_of() {
    if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | cut -d' ' -f1
    else shasum -a 256 "$1" | cut -d' ' -f1; fi
}

# The compiler flags every target shares (the same as kayte.lpi's).
FPC_COMMON=(-Mobjfpc -Scghi -O2 -XX -CX -Fu. -Fu../jvm -FU"$UNITS" -FE"$STAGE")

host_cpu() {
    case "$(uname -m)" in
        x86_64|amd64) echo x86_64 ;;
        aarch64|arm64) echo aarch64 ;;
        *) die "unsupported build machine: $(uname -m)" ;;
    esac
}

# llvm-mingw, checked against its pinned SHA-256, in TOOLS_DIR/llvm-mingw.
fetch_llvm_mingw() {
    LLVM_MINGW="$TOOLS_DIR/llvm-mingw-$LLVM_MINGW_TAG"
    [ -x "$LLVM_MINGW/bin/aarch64-w64-mingw32-clang" ] && return
    local file="llvm-mingw-$LLVM_MINGW_TAG-ucrt-ubuntu-22.04-x86_64.tar.xz"
    mkdir -p "$TOOLS_DIR"
    info "downloading $file"
    curl -fsSL -o "$TOOLS_DIR/$file" \
        "https://github.com/mstorsjo/llvm-mingw/releases/download/$LLVM_MINGW_TAG/$file"
    [ "$(sha256_of "$TOOLS_DIR/$file")" = "$LLVM_MINGW_SHA256" ] || {
        rm -f "$TOOLS_DIR/$file"
        die "$file doesn't match its checksum"
    }
    rm -rf "$LLVM_MINGW"
    mkdir -p "$LLVM_MINGW"
    tar -xJf "$TOOLS_DIR/$file" -C "$LLVM_MINGW" --strip-components=1
    rm -f "$TOOLS_DIR/$file"
}

# FreePascal FPC_COMMIT for x86_64 Linux plus its Windows x86_64 and
# aarch64 cross compilers, installed in TOOLS_DIR/fpc-<commit>.
build_fpc_trunk() {
    FPC_PREFIX="$TOOLS_DIR/fpc-${FPC_COMMIT:0:12}"
    local native=ppcx64
    FPC_LIB="$FPC_PREFIX/lib/fpc/$FPC_VERSION"
    PPC_X64="$FPC_LIB/ppcx64"     # x86_64 for every OS, Windows included
    PPC_A64="$FPC_LIB/ppcrossa64"
    if [ -x "$PPC_X64" ] && [ -x "$PPC_A64" ] &&
       [ -d "$FPC_LIB/units/x86_64-win64/rtl" ] && [ -d "$FPC_LIB/units/aarch64-win64/rtl" ]; then
        return
    fi
    command -v "$FPC" >/dev/null || die "fpc (3.2.2) is needed to build FreePascal $FPC_VERSION"
    local src="$TOOLS_DIR/fpcsrc"
    info "building FreePascal $FPC_VERSION (${FPC_COMMIT:0:12}); this takes a while"
    rm -rf "$src" "$FPC_PREFIX"
    git init -q "$src"
    git -C "$src" fetch -q --depth 1 "$FPC_REPO" "$FPC_COMMIT"
    git -C "$src" checkout -q FETCH_HEAD
    [ "$(git -C "$src" rev-parse HEAD)" = "$FPC_COMMIT" ] || die "fetched the wrong FreePascal commit"

    # One step at a time (FreePascal's top-level makefiles aren't safe to
    # run in parallel); its packages build in parallel through FPMAKEOPT.
    # The output goes to a log, shown in part when a step fails.
    local jobs log="$TOOLS_DIR/fpc-build.log"
    jobs="$(nproc 2>/dev/null || sysctl -n hw.ncpu)"
    : > "$log"
    fpc_make() {
        make -C "$src" FPMAKEOPT="-T $jobs" "$@" >> "$log" 2>&1 || {
            tail -n 40 "$log" >&2
            die "building FreePascal failed (make $*); the whole log is $log"
        }
    }
    fpc_make all PP="$(command -v "$FPC")"
    fpc_make install PP="$src/compiler/$native" INSTALL_PREFIX="$FPC_PREFIX"
    local pp="$FPC_LIB/$native"
    # x86_64 Windows needs no outside tools: FreePascal has its own
    # assembler and linker for it.
    fpc_make crossall OS_TARGET=win64 CPU_TARGET=x86_64 PP="$pp"
    fpc_make crossinstall OS_TARGET=win64 CPU_TARGET=x86_64 PP="$pp" INSTALL_PREFIX="$FPC_PREFIX"
    fpc_make clean
    fpc_make crossall OS_TARGET=win64 CPU_TARGET=aarch64 PP="$pp" \
        CROSSBINDIR="$LLVM_MINGW/bin" BINUTILSPREFIX=aarch64-w64-mingw32-
    fpc_make crossinstall OS_TARGET=win64 CPU_TARGET=aarch64 PP="$pp" INSTALL_PREFIX="$FPC_PREFIX" \
        CROSSBINDIR="$LLVM_MINGW/bin" BINUTILSPREFIX=aarch64-w64-mingw32-
    rm -rf "$src"
    [ -x "$PPC_X64" ] && [ -x "$PPC_A64" ] || die "FreePascal $FPC_VERSION built, but its compilers aren't where expected"
}

build_macos() {
    [ "$(uname -s)" = Darwin ] && [ "$(uname -m)" = arm64 ] || die "$TARGET is built on macOS (Apple Silicon)"
    # kaytearm64.pas links this object for the native Mach-O backend.
    clang -c -O2 -std=c11 "$REPO_ROOT/source/kayte_arm64_emit.c" -o "$REPO_ROOT/source/kayte_arm64_emit.o"
    (cd "$REPO_ROOT/source" && "$FPC" ${FPC_OPTS[@]+"${FPC_OPTS[@]}"} "${FPC_COMMON[@]}" -XR"$(xcrun --show-sdk-path)" -o"$STAGE/kayte" kayte.lpr)
}

build_linux() {
    local want="$1"
    [ "$(uname -s)" = Linux ] && [ "$(host_cpu)" = "$want" ] || die "$TARGET is built on Linux $want"
    # The native ELF backend, which kayte loads from its own directory.
    gcc -O2 -Wall -fPIC -shared -o "$STAGE/libkaytearm64elf.so" "$REPO_ROOT/source/kayte_arm64_elf.c"
    (cd "$REPO_ROOT/source" && "$FPC" ${FPC_OPTS[@]+"${FPC_OPTS[@]}"} "${FPC_COMMON[@]}" -Fl"$STAGE" -k-rpath='$ORIGIN' -o"$STAGE/kayte" kayte.lpr)
}

build_windows() {
    local cpu="$1" triple="$1-w64-mingw32" ppc units
    [ "$(uname -s)" = Linux ] && [ "$(host_cpu)" = x86_64 ] || die "$TARGET is cross compiled on Linux x86_64"
    fetch_llvm_mingw
    build_fpc_trunk
    if [ "$cpu" = x86_64 ]; then ppc="$PPC_X64"; else ppc="$PPC_A64"; fi
    units="$FPC_LIB/units/$cpu-win64"
    # The native ARM64 PE backend; kayte.exe for aarch64 imports it, so it
    # ships alongside (the x86_64 one doesn't use it).
    if [ "$cpu" = aarch64 ]; then
        "$LLVM_MINGW/bin/$triple-clang" -O2 -Wall -shared -o "$STAGE/kaytearm64pe.dll" \
            "$REPO_ROOT/source/kayte_arm64_pe.c"
    fi
    local tools=()
    [ "$cpu" = aarch64 ] && tools=(-FD"$LLVM_MINGW/bin" -XP"$triple-" -Fl"$LLVM_MINGW/$triple/lib")
    local win=(-n -Twin64 -P"$cpu" -Fu"$units/*" -Fu"$units/rtl" ${tools[@]+"${tools[@]}"})
    (cd "$REPO_ROOT/source" && "$ppc" "${win[@]}" "${FPC_COMMON[@]}" -o"$STAGE/kayte.exe" kayte.lpr)
    # A check on the compiler itself, not shipped: CI runs it on Windows
    # before kayte (tests/ci/fpc_probe.pas).
    local probe="$REPO_ROOT/build/release/probe-$TARGET"
    rm -rf "$probe"
    mkdir -p "$probe/units"
    "$ppc" "${win[@]}" -O2 -FU"$probe/units" -FE"$probe" -o"$probe/fpc_probe.exe" \
        "$REPO_ROOT/tests/ci/fpc_probe.pas"
    rm -rf "$probe/units"
}

rm -rf "$STAGE" "$UNITS"
mkdir -p "$STAGE" "$UNITS" "$DIST"

# kayte.lpr has {$R *.res}: Lazarus writes source/kayte.res (the icon and
# version info) and it isn't in git. Without Lazarus, an empty resource
# file does: it holds just the 32-byte header every .res file starts with.
if [ ! -f "$REPO_ROOT/source/kayte.res" ]; then
    printf '\000\000\000\000\040\000\000\000\377\377\000\000\377\377\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000' \
        > "$REPO_ROOT/source/kayte.res"
fi
case "$TARGET" in
    macos-arm64)     build_macos ;;
    linux-amd64)     build_linux x86_64 ;;
    linux-arm64)     build_linux aarch64 ;;
    windows-x86_64)  build_windows x86_64 ;;
    windows-aarch64) build_windows aarch64 ;;
    *) die "unknown target: $TARGET" ;;
esac

cp "$REPO_ROOT/source/native/kayte_native_rt.c" "$REPO_ROOT/README.md" "$STAGE/"
cp "$REPO_ROOT/License" "$STAGE/LICENSE"
# fpc leaves the program's own object files next to it.
rm -f "$STAGE"/*.o "$STAGE"/*.or "$STAGE"/*.ppu

rm -f "$DIST/$NAME.tar.gz" "$DIST/$NAME.zip"
(cd "$STAGE/.." && tar -czf "$DIST/$NAME.tar.gz" "$NAME")
(cd "$STAGE/.." && zip -qr "$DIST/$NAME.zip" "$NAME")
info "dist/$NAME.tar.gz and dist/$NAME.zip:"
ls -1 "$STAGE"
