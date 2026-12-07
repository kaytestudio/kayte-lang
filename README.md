# Kayte

Kayte is an experimental language with two syntaxes: a BASIC-like one (`.kayte`) and a JavaScript-like one (`.kjs`). Both compile to the same bytecode, which runs on the Kayte VM or gets turned into a native executable through C or LLVM. Native builds work on macOS, Linux, Windows, iOS/tvOS and WebAssembly, and programs can build Qt6 GUIs from code, QML or form files.

It's written in FreePascal. Version 0.9.10, still beta.

```bash
git clone https://github.com/ringsce/kayte-lang.git
cd kayte-lang
scripts/build-kayte-macos.sh        # elsewhere: lazbuild source/kayte.lpi

cat > hello.kayte <<'EOF'
name = "World"
PRINT "Hello, " & name & "!"
EOF

bin/kayte --compile hello.kayte -o hello.bytecode && bin/kayte --run hello.bytecode
bin/kayte --native hello.kayte -o hello && ./hello          # via C, needs cc
bin/kayte --llvm hello.kayte --target x86_64-w64-mingw32 -o hello.exe
```

`.kjs` files take the same commands (`bin/kayte --compile examples/hello.kjs`).

A bit more of the language:

```kayte
FUNCTION Fib(n)
    IF n < 2 THEN RETURN n
    RETURN Fib(n - 1) + Fib(n - 2)
END FUNCTION

FOR i = 1 TO 10
    PRINT Fib(i)
NEXT i
```

## Docs

- [docs/LANGUAGE.md](docs/LANGUAGE.md): the language, including the `.kjs` front end and QuickBASIC mode (`--qbs`)
- [docs/BUILDING.md](docs/BUILDING.md): building on macOS, Linux and Windows
- [docs/BACKENDS.md](docs/BACKENDS.md): VM, `--native`, `--llvm`, cross-compiling, CLI options
- [docs/GUI.md](docs/GUI.md): `QT`, `QML`, `.kfm` / `.ui` forms, iOS apps
- [docs/EMBEDDING.md](docs/EMBEDDING.md): libkayte, running Kayte scripts from C
- [examples/](examples/README.md): what each example program shows
- [picokayte/README.md](picokayte/README.md): Kayte on microcontrollers
- [docs/TOOLS.md](docs/TOOLS.md): REPL, HTTP server, JVM bridge, webgen, the VB6 interpreter, KayteIDE

## Repository layout

`source/` has the compiler and VM (`kayte.lpi`), the C runtime (`native/`) and the Qt bridge (`qt6/`). Programs build into `bin/`, everything else into `build/`.

## Not done yet

The compiler doesn't accept these yet:

- generic definitions (`STRUCT Box<T>`, `SUB Show<T>`), though type arguments after `AS` parse
- in `.kjs`: floats (`/` is integer division there), arrays, objects, built-ins, `try` / `catch`, classes, closures, template strings, `for … of`
- QuickBASIC `FIELD`, graphics, and local error handlers in SUBs

Later: static types, a JIT, a standard library, modules, a debugger, FFI.

## Contributing

Pull requests are welcome. The compiler is mostly `source/parser.pas`, the VM is `source/virtualmachine.pas`, and the native runtime lives in `source/native/`. Keep to the indentation already in the file (2 spaces for Pascal and C++, 4 in the C runtime), add a test or an example for new features, and update the docs.

Links: [website](https://ringscejs.gleentech.com) · [Discord](https://discord.gg/d6gV8W2W) · [YouTube](https://youtube.com/@ringsce)

## License

MIT.
