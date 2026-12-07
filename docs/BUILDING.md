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

## Output

Programs go to `bin/`, compiled units to `build/units/`, platform builds to `build/`. Both directories are git-ignored.
