# Building Kayte

You need FreePascal 3.2.2+ and Lazarus's `lazbuild`. For the extras:

- `--native` needs a C compiler (`cc`); `--llvm` needs `clang`
- GUI programs (`QT` / `QML`) need Qt 6 and CMake
- iOS apps need Xcode and Qt for iOS
- static Linux builds need the musl cross toolchains (the setup script installs them)

```bash
scripts/build-kayte-macos.sh     # macOS: finds fpc + lazbuild, builds source/kayte.lpi
lazbuild source/kayte.lpi        # any platform, builds bin/kayte
scripts/build-kayte-qt6.sh       # the libkayte_qt6 bridge, copied next to kayte
```

Linux ARM64 in a container (Apple's `container` tool, on Apple silicon):

```bash
scripts/build-kayte-debian-container.sh          # glibc: build/debian/kayte
scripts/build-kayte-alpine-container.sh          # musl: build/alpine/kayte
scripts/build-kayte-alpine-container.sh static   # static musl, any Linux ARM64 (no QT / QML)
ARCH=amd64 scripts/build-kayte-alpine-container.sh build    # x86_64 via Rosetta: build/alpine-amd64/
ARCH=amd64 scripts/build-kayte-alpine-container.sh static   # static x86_64
```

Windows, cross-compiled with fpcupdeluxe's FPC and llvm-mingw. Output goes to `build/windows-arm64/` (`kayte.exe`, `kaytearm64pe.dll`, `kayte_native_rt.c`). x86_64 needs that target's units rebuilt for the current FPC first.

```bash
scripts/build-kayte-windows.sh arm64
```

## musl

Static binaries with no runtime dependencies, for ARM64 and AMD64:

```bash
sudo scripts/setup_and_build_kayte.sh both   # install toolchains and build
scripts/build_kayte_musl.sh both             # toolchains already installed
make -f Makefile.kayte all
```

Details in [README_KAYTE_MUSL.md](README_KAYTE_MUSL.md).

## Release archives

`scripts/build-release.sh` builds the `kayte` command for one platform and packs it as `.tar.gz` and `.zip` in `dist/`, with the files it needs beside it (`kayte_native_rt.c`, and the native backend's library on Linux and Windows on ARM):

```bash
scripts/build-release.sh macos-arm64       # on a Mac with Apple Silicon
scripts/build-release.sh linux-amd64       # on Linux x86_64
scripts/build-release.sh linux-arm64       # on Linux aarch64
scripts/build-release.sh windows-x86_64    # on Linux x86_64
scripts/build-release.sh windows-aarch64   # on Linux x86_64
```

macOS and Linux use the FreePascal on `PATH` (3.2.2 is enough). FreePascal 3.2.2 can't build for Windows on ARM, so for both Windows targets the script builds a pinned FreePascal development version from source, and downloads llvm-mingw (checked against a pinned SHA-256). It keeps them in `build/tools/`. The first Windows build takes about ten minutes; later ones reuse the tools.

CI (`.github/workflows/build.yml`) runs the script for all five targets. It builds macOS on macOS 26. It runs the macOS and Linux builds on their own runners, and the Windows builds on Windows x86_64 and Windows on ARM. A tag starting with `v` puts the archives and a `SHA256SUMS` file on that tag's GitHub release.

## Output

Programs go to `bin/`, compiled units to `build/units/`, platform builds to `build/`. Both directories are git-ignored.
