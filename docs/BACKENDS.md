# Backends and command line

Every backend uses the same value model, so a program should behave the same whichever way you run it.

## Bytecode VM

```bash
kayte --compile myapp.kayte -o myapp.bytecode   # or just: kayte myapp.kayte
kayte --run myapp.bytecode
```

`--run` refuses anything that isn't a bytecode file.

## Native, via C

`--native` turns the bytecode into C and builds it with `cc` (or `$KAYTE_CC`) along with the runtime in `source/native/kayte_native_rt.c`, which implements the same statements as the VM.

```bash
kayte --native myapp.kayte -o myapp
kayte --native myapp.kayte -o myapp --keep-c    # also keep myapp.c
kayte --native myapp.kayte -o myapp.c           # C only
```

The result needs no interpreter. A typical program is around 40 KB and only links libc. Qt programs load `libkayte_qt6` at run time from `$KAYTE_QT6_LIB`, next to the executable, or wherever kayte found it at compile time.

On an integer-loop benchmark (3M iterations) it runs in 0.08–0.28 s, against 1.3 s on the VM.

The runtime source is looked up in `$KAYTE_NATIVE_RT`, next to the kayte binary, then in `source/native`.

## LLVM

`--llvm` goes through LLVM IR instead of C, with the same runtime. `--target` cross-compiles.

```bash
kayte --llvm myapp.kayte -o myapp
kayte --llvm myapp.kayte --target x86_64-w64-mingw32 -o myapp.exe   # also aarch64-, i686-
kayte --llvm myapp.kayte --target x86_64-apple-macos12 -o myapp
kayte --llvm myapp.kayte --target arm64-apple-ios17.0-simulator -o myapp
kayte --llvm myapp.kayte --target wasm32-wasi -o myapp.wasm         # wasmtime myapp.wasm
kayte --llvm myapp.kayte --target aarch64-linux-gnu -o myapp        # needs a sysroot
kayte --llvm myapp.kayte -o myapp.ll                                # IR only
```

Where the toolchain comes from:

- host: `clang` or `$KAYTE_CLANG`
- Apple platforms: Xcode's SDKs via `xcrun`
- Windows: a `<triple>-clang` on `PATH`, e.g. from [llvm-mingw](https://github.com/mstorsjo/llvm-mingw)
- WebAssembly: `brew install wasi-libc wasi-runtimes`, or `$KAYTE_WASI_SYSROOT`
- Linux from another OS: `lld` and a sysroot, `KAYTE_LLVM_FLAGS="--sysroot=/path"`

Extra clang flags go in `$KAYTE_LLVM_FLAGS`. `--keep-c` keeps the `.ll`.

Platform quirks: on Windows `PROCESS` uses `CreateProcess` and `QT` loads `kayte_qt6.dll`. WebAssembly has no `QT`, and programs using `TRY` need a runtime with exception handling (`wasmtime -W exceptions=y`). Programs that use `PROCESS` are refused at compile time for iOS, tvOS, watchOS, visionOS and WebAssembly, since none of them can start other programs. GUI apps for iOS are built with `scripts/build-kayte-ios.sh` (see [GUI.md](GUI.md)).

## ESP32 and Arduino (PicoKayte)

`picokayte/picokayte` wraps a program as an Arduino sketch or an ESP-IDF 5.x project and builds the `--native` C with the board's toolchain. `PRINT` / `INPUT` go over serial, and there are Arduino-style built-ins (`PINMODE`, `DIGITALWRITE`, `DIGITALREAD`, `ANALOGREAD`, `ANALOGWRITE`, `DELAY`, `MILLIS`, `MICROS`, plus `HIGH`, `LOW`, `OUTPUT`, `INPUT_PULLUP`, `INPUT_PULLDOWN`).

```bash
picokayte/picokayte arduino picokayte/examples/blink.kayte --fqbn esp32:esp32:esp32 --port /dev/cu.usbserial-0001
picokayte/picokayte esp-idf picokayte/examples/blink.kayte --target esp32 --port /dev/cu.usbserial-0001
```

On a desktop the pins are simulated; `KAYTE_GPIO_TRACE=1` logs them. More in [picokayte/README.md](../picokayte/README.md).

## Direct ARM64 (old, experimental)

`--native-arm64` writes Mach-O directly (`source/KayteArm64.pas`, `source/kayte_arm64_emit.c`). It handles a handful of integer opcodes and current macOS won't launch what it produces. It's only kept around for work on that backend.

## Command line

```
kayte --compile <file> [-o out.bytecode]
kayte <file.kayte>                          same, output next to the source
kayte --run <file.bytecode>
kayte --native <file> [-o out] [--keep-c]
kayte --llvm <file> [--target <triple>] [-o out] [--keep-c]
kayte --qbs ...                             input is QuickBASIC
kayte --native-arm64 <file>
kayte --repl
kayte --http                                only in builds with -dKAYTE_HTTP
kayte --verbose ...                         print the compiler commands
kayte --version | --help
```

`<file>` is `.kayte`, `.kjs` or `.js`.

| Variable | |
|---|---|
| `KAYTE_CC` | C compiler for `--native` (default `cc`) |
| `KAYTE_CLANG` | compiler for `--llvm` (default `clang`) |
| `KAYTE_LLVM_FLAGS` | extra clang flags for `--llvm` |
| `KAYTE_WASI_SYSROOT` | WASI sysroot |
| `KAYTE_NATIVE_RT` | directory with `kayte_native_rt.c` |
| `KAYTE_QT6_LIB` | path to `libkayte_qt6` |
