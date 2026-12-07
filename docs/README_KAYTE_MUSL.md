# Static Linux builds with musl

These build `kayte` as a fully static binary for Linux ARM64 and x86_64, using FreePascal and the musl.cc cross toolchains. The result runs on any Linux distribution without needing a particular libc. There's no Qt support in these builds.

You need a Linux machine (the setup script uses `apt-get`, so Debian or Ubuntu), bash, and FreePascal 3.2.2 or newer. Everything is run from the repository root.

If you're on a Mac, `scripts/build-kayte-alpine-container.sh static` does the same job inside a container. See [BUILDING.md](BUILDING.md).

## First time

```bash
sudo scripts/setup_and_build_kayte.sh both      # or arm64, amd64
```

This downloads the toolchains into `/opt/aarch64-linux-musl-cross` and `/opt/x86_64-linux-musl-cross` and then builds. It needs root for `/opt`. The downloads are checked against SHA-256 sums kept in the script, and it stops if they don't match (musl.cc sometimes replaces the archives; check new ones against https://musl.cc/SHA512SUMS before updating the sums). The script skips the download when the directories already exist.

## After that

With the toolchains in place, use either of these:

```bash
scripts/build_kayte_musl.sh both      # or arm64, amd64
make -f Makefile.kayte all            # or arm64, amd64
```

`Makefile.kayte` also has `test` (runs `file`, `ldd` and `--version`, the ARM64 one through `qemu-aarch64-static` if it's installed), `install` (copies to `/usr/local/bin/kayte-arm64` and `kayte-amd64`), `dist` (tarballs in `dist/`), `debug` (an x86_64 build with range, overflow and I/O checks) and `clean`.

Careful with `scripts/build_kayte_musl.sh clean`: it deletes all of `bin/` and `lib/`, including a normal `bin/kayte`.

You can also call fpc yourself with the config files in `scripts/musl/`:

```bash
cd source && fpc @../scripts/musl/fpc-amd64-musl.cfg kayte.lpr
```

## Output

```
bin/aarch64-linux-musl/kayte
bin/x86_64-linux-musl/kayte
```

Compiled units go to `lib/<triple>/` (to `build/units/kayte/<triple>/` with the config files).

To check a build, `file` should say "statically linked" and `ldd` should say "not a dynamic executable".

## When it fails

- **Can't find unit System:** install the FPC sources (`sudo apt-get install fp-source`) or point `FPCDIR` at them.
- **Assembler or linker not found:** the toolchain's `bin/` directory isn't on `PATH`. Add `/opt/aarch64-linux-musl-cross/bin` or `/opt/x86_64-linux-musl-cross/bin`.
