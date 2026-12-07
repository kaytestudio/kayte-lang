#!/usr/bin/env bash
#
# build-libkayte.sh: libkayte, Kayte as a scripting engine for other
# applications (C API in include/kayte.h), and its tests.
#
# Usage:
#   scripts/build-libkayte.sh macos                 build/libkayte/macos/libkayte.dylib (this Mac's CPU)
#   scripts/build-libkayte.sh linux [arm64|amd64]   build/libkayte/linux-<arch>/libkayte.so
#   scripts/build-libkayte.sh windows               build/libkayte/windows-x86_64/kayte.dll (+ libkayte.dll.a, kayte.def)
#   scripts/build-libkayte.sh all
#
# macOS uses fpc on this Mac (fpcupdeluxe's, else the one on PATH). Linux
# builds in an Ubuntu 24.04 container (Apple's `container` tool, else
# Docker) with Ubuntu's FreePascal 3.2.2. Windows uses fpcupdeluxe's
# x86_64 cross-compiler and builds FPC's Windows units from fpcupdeluxe's
# sources into build/fpc-win64 first. Each build runs tests/embed/
# test_embed.c against the library (Windows: in Wine, in a container).

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="$REPO_ROOT/build/libkayte"
UBUNTU=docker.io/library/ubuntu:24.04
FPC_FLAGS="-Mobjfpc -Sh -O2 -Fusource -Fujvm"

runtime() {
    if [ -n "${LINUX_RUNTIME:-}" ]; then echo "$LINUX_RUNTIME"
    elif command -v container >/dev/null 2>&1; then echo container
    elif command -v docker >/dev/null 2>&1; then echo docker
    else echo "Neither Apple's container tool nor Docker is installed." >&2; exit 1
    fi
}

# run_linux ARCH SCRIPT: runs SCRIPT (bash) in Ubuntu with the repository at /src (read-only) and /out.
run_linux() {
    local arch="$1" script="$2" rt
    rt="$(runtime)"
    mkdir -p "$OUT"
    if [ "$rt" = container ]; then
        container system start >/dev/null 2>&1 || true
        container run --rm --arch "$arch" --memory 6g --cpus 6 \
            --volume "$REPO_ROOT:/src:ro" --volume "$OUT:/out" "$UBUNTU" bash -euc "$script"
    else
        docker run --rm --platform "linux/$arch" -v "$REPO_ROOT:/src:ro" -v "$OUT:/out" "$UBUNTU" bash -euc "$script"
    fi
}

build_macos() {
    local fpc=fpc
    [ -x "$HOME/fpcupdeluxe/fpc/bin/aarch64-darwin/fpc.sh" ] && fpc="$HOME/fpcupdeluxe/fpc/bin/aarch64-darwin/fpc.sh"
    local dir="$OUT/macos" units="$REPO_ROOT/build/units/libkayte-macos"
    mkdir -p "$dir" "$units"
    cd "$REPO_ROOT"
    # The install name lets apps bundle it next to their executable or in Frameworks.
    $fpc $FPC_FLAGS -Cg -FU"$units" -FE"$dir" -olibkayte.dylib -k-install_name -k@rpath/libkayte.dylib source/libkayte.lpr
    cc -Wall -Iinclude tests/embed/test_embed.c -L"$dir" -lkayte -Wl,-rpath,"$dir" -o "$dir/test_embed"
    cc -Wall -Iinclude tests/embed/test_threads.c -L"$dir" -lkayte -Wl,-rpath,"$dir" -o "$dir/test_threads"
    "$dir/test_embed"
    "$dir/test_threads"
    rm -f "$dir/test_embed" "$dir/test_threads"
    echo "== $dir/libkayte.dylib"
}

build_linux() {
    local arch="$1"
    run_linux "$arch" "
        export DEBIAN_FRONTEND=noninteractive
        apt-get update -qq >/dev/null && apt-get install -y -qq --no-install-recommends fpc gcc libc6-dev >/dev/null 2>&1
        rm -rf /tmp/k && cp -r /src /tmp/k && cd /tmp/k
        dir=/out/linux-$arch && mkdir -p \$dir build/units/libkayte
        fpc $FPC_FLAGS -Cg -FUbuild/units/libkayte -FE\$dir -olibkayte.so source/libkayte.lpr | grep -E 'Error|Fatal|Linking' || true
        test -f \$dir/libkayte.so
        cc -Wall -Iinclude tests/embed/test_embed.c -L\$dir -lkayte -Wl,-rpath,\$dir -o /tmp/test_embed
        cc -Wall -Iinclude tests/embed/test_threads.c -L\$dir -lkayte -lpthread -Wl,-rpath,\$dir -o /tmp/test_threads
        /tmp/test_embed && /tmp/test_threads
        echo \"== build/libkayte/linux-$arch/libkayte.so\"
    "
}

build_windows() {
    # FPC's x86_64 cross-compiler from fpcupdeluxe, with FPC's Windows units built here
    # from fpcupdeluxe's sources (into build/fpc-win64, so the toolchain isn't changed).
    local fpcup="${FPCUP:-$HOME/fpcupdeluxe}" lm="${LLVM_MINGW:-$HOME/llvm-mingw}"
    local fpc="$fpcup/fpc/bin/aarch64-darwin/fpc.sh" ppc="$fpcup/fpc/bin/aarch64-darwin/ppcx64"
    local pk="$fpcup/fpcsrc/packages" rtl="$REPO_ROOT/build/fpc-win64/rtl"
    local dir="$OUT/windows-x86_64" units="$REPO_ROOT/build/units/libkayte-win64"
    [ -x "$ppc" ] || { echo "Needs fpcupdeluxe's x86_64 cross-compiler: $ppc" >&2; exit 1; }
    if [ ! -f "$rtl/units/x86_64-win64/system.ppu" ]; then
        rm -rf "$rtl" && mkdir -p "$(dirname "$rtl")" && cp -R "$fpcup/fpcsrc/rtl" "$rtl"
        make -s -C "$rtl" all OS_TARGET=win64 CPU_TARGET=x86_64 FPC="$ppc" OPT=-n >/dev/null
    fi
    mkdir -p "$dir" "$units"
    cd "$REPO_ROOT"
    # Process, Generics.Collections and the Rtti it needs compile from their sources.
    "$fpc" -n -Twin64 -Px86_64 $FPC_FLAGS -Fu"$rtl/units/x86_64-win64" \
        -Fu"$pk/fcl-process/src" -Fi"$pk/fcl-process/src/win" -Fi"$pk/fcl-process/src/winall" \
        -Fu"$pk/rtl-generics/src" -Fi"$pk/rtl-generics/src/inc" \
        -Fu"$pk/rtl-objpas/src/inc" -Fi"$pk/rtl-objpas/src/inc" -Fi"$pk/rtl-objpas/src/x86_64" -Fi"$pk/rtl-objpas/src/win" \
        -FU"$units" -FE"$dir" -okayte.dll source/libkayte.lpr | grep -E 'Error|Fatal|Linking' || true
    test -f "$dir/kayte.dll"
    # The import library, for linking with MinGW / llvm-mingw.
    { echo "LIBRARY kayte.dll"; echo EXPORTS
      for f in version new free compiled set_text set_number set_list clear_values run output error get_text; do echo "  kayte_$f"; done
    } > "$dir/kayte.def"
    if [ -x "$lm/bin/x86_64-w64-mingw32-dlltool" ]; then
        "$lm/bin/x86_64-w64-mingw32-dlltool" -d "$dir/kayte.def" -l "$dir/libkayte.dll.a" -m i386:x86-64
        # The tests, in Wine. Under Rosetta, Wine stops FPC programs at exit with
        # "invalid gdt selector": that's after the results are printed.
        local t; t="$(mktemp -d)"
        "$lm/bin/x86_64-w64-mingw32-clang" -Wall -Iinclude tests/embed/test_embed.c "$dir/libkayte.dll.a" -o "$t/test_embed.exe"
        cp "$dir/kayte.dll" "$t/"
        local rt; rt="$(runtime)"
        [ "$rt" = container ] && container system start >/dev/null 2>&1 || true
        $rt run --rm $([ "$rt" = container ] && echo "--arch amd64" || echo "--platform linux/amd64") -v "$t:/t:ro" "$UBUNTU" bash -c \
            'export DEBIAN_FRONTEND=noninteractive; apt-get update -qq >/dev/null; apt-get install -y -qq --no-install-recommends wine64 >/dev/null 2>&1
             cd /t && WINEDEBUG=-all /usr/lib/wine/wine64 test_embed.exe 2>&1 | grep -v -e "^wine:" -e "rosetta error"' | tee "$t/out"
        grep -q "all passed" "$t/out"
        rm -rf "$t"
    fi
    echo "== $dir/kayte.dll"
}

case "${1:-}" in
    macos) build_macos ;;
    linux)
        shift
        for a in "${@:-arm64}"; do build_linux "$a"; done ;;
    windows) build_windows ;;
    all) build_macos; build_linux arm64; build_linux amd64; build_windows ;;
    *) sed -n '3,20p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
