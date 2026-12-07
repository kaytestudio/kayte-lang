#!/usr/bin/env bash
#
# Compiles and runs each program here with the given kayte and compares
# what it prints with <name>.expected. .bas files are QuickBASIC (--qbs).
# run.ps1 does the same on Windows.
#
#   tests/ci/smoke/run.sh path/to/kayte

set -uo pipefail

KAYTE="${1:?usage: $0 path/to/kayte}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
failed=0

for src in "$HERE"/*.kayte "$HERE"/*.bas; do
    name="$(basename "${src%.*}")"
    flags=()
    [ "${src##*.}" = bas ] && flags=(--qbs)
    if ! "$KAYTE" ${flags[@]+"${flags[@]}"} --compile "$src" -o "$TMP/$name.bc" > "$TMP/$name.log" 2>&1; then
        echo "FAIL $name: didn't compile (exit $?)"; cat "$TMP/$name.log"; failed=1; continue
    fi
    "$KAYTE" --run "$TMP/$name.bc" > "$TMP/$name.log" 2>&1
    code=$?
    # What the program printed: between kayte's own lines around the run.
    sed -n '/^Total instructions/,/^Execution finished successfully/p' "$TMP/$name.log" | sed '1d;$d' > "$TMP/$name.out"
    if [ $code -ne 0 ] || ! diff -u "$HERE/$name.expected" "$TMP/$name.out"; then
        echo "FAIL $name (exit $code)"; cat "$TMP/$name.log"; failed=1
    else
        echo "ok   $name"
    fi
done
exit $failed
