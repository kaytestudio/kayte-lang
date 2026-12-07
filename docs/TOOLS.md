# Other tools in this repository


- `kayte --repl`: a REPL.
- `kayte --http`: a small HTTP server on port 9090. It isn't in default builds (build with `-dKAYTE_HTTP`), and scripts can't define routes yet.
- `jvm/`: a Java port of the VM with a JNI wrapper. Not reachable from scripts.
- `source/webgen.lpi`: static site generator ([docs/webgen.md](webgen.md)).
- `source/vb6interpreter.lpi`: experimental VB6 interpreter with LCL forms. Runs `program.bas` from the current directory. Doesn't currently link on macOS (Xcode's linker rejects `cocoawsextctrls.o`); on Linux use `scripts/build-kayte-debian-container.sh vb6`.
- `source/mathlibdylib.lpr`: the math library as a C-callable dylib (`scripts/build_mathlib_dylib.sh`).
- [KayteIDE](https://github.com/ringsce/kayteide) is the editor.
