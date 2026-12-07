# Examples

Run these from the repository root; the `.qml` and `.kfm` paths are relative to it.

```bash
bin/kayte --compile examples/qt6_callbacks.kayte -o todo.bytecode
bin/kayte --run todo.bytecode
```

Language:

- `variables.kayte`: `DIM`, variables and types
- `control_flow.kayte`: block `IF` / `ELSEIF` / `ELSE`, `FOR … NEXT` with `STEP`
- `operators.kayte`: logic operators, `MOD` (FizzBuzz), `\`, `SELECT CASE`, `EXIT FOR` / `WHILE` / `SUB`
- `loops_goto.kayte`: the five `DO … LOOP` forms, `EXIT DO`, `CONTINUE`, `GOTO` / `GOSUB`, labels, `:`
- `gosub.kayte`: `GOSUB` / `RETURN` at top level and inside SUBs and FUNCTIONs
- `functions.kayte`: return values, locals, recursion (`Fib`, `Fact`, `IsEven` / `IsOdd`)
- `byref.kayte`: `ByRef` parameters
- `numbers.kayte`: floating point, rounding, `/` vs `\`
- `arrays.kayte`: `DIM`, `REDIM PRESERVE`, multiple dimensions, `FOR EACH`, sorting
- `classes.kayte`: fields, constructors, methods, properties, a linked list
- `inheritance.kayte`: `INHERITS`, overriding, `MYBASE`, `TypeOf … Is`
- `try_catch.kayte`: `TRY` / `CATCH` / `FINALLY` / `THROW`

JavaScript-like (`.kjs`):

- `hello.kjs`
- `calculator.kjs`: functions, locals and globals, `for … from … to`
- `recursion.kjs`: `fib`, `gcd`, `power`, mutual recursion
- `kfm_login.kjs`: the login form driven from `.kjs`

GUI:

- `qt6_hello.kayte`: pixel-positioned widgets, polling `wait` loop
- `qt6_widgets.kayte`: an order form using most widgets
- `qt6_layouts.kayte`: a resizable contact book
- `qt6_menus_tabs.kayte`: notes app with menus and tabs
- `qt6_callbacks.kayte`: to-do list with SUB handlers
- `qml_hello.kayte`: inline QML
- `qml_todo.kayte`: to-do list in `qml/todo.qml`
- `kfm_login.kayte`: login form from `form1.kfm`
- `ui.kayte`: window from `ui.kfm`

QuickBASIC (`kayte --qbs`), in `quickbasic/`:

- `report.bas`: `TYPE`, `DATA` / `READ`, line numbers, `ON … GOTO`, `PRINT ;`, `TAB`, `DIM SHARED`
- `inventory.bas`: `OPEN`, `WRITE #`, `INPUT #`, `EOF`, `PRINT USING`
- `records.bas`: RANDOM files of `TYPE` records (`GET` / `PUT`, `LOC`), BINARY with `INPUT$`, `CVI` / `CVD`
- `errors.bas`: `ON ERROR GOTO`, `RESUME`, `ERR` / `ERL`, `DEF FN`, `MID$ =`, `LSET` / `RSET`
- `guess.bas`: interactive, `INPUT`, `LINE INPUT`, `CLS`, `COLOR`, `RND`
