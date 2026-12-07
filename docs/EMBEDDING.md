# Embedding Kayte (libkayte)

libkayte lets another program run Kayte scripts: compile once, set globals, run, then read variables and `PRINT` output back. macOS, Linux and Windows x64. The header is [include/kayte.h](../include/kayte.h).

```c
kayte_script *s = kayte_new("IF INSTR(LCASE(subject), \"prize\") THEN junk = 1\n");
kayte_set_text(s, "subject", "You won a prize");
kayte_set_list(s, "links", "https://a.example/\nhttps://b.example/");   /* an array */
if (kayte_run(s, 1000000)) printf("%s\n", kayte_get_text(s, "junk")); /* 1 */
else puts(kayte_error(s));
kayte_free(s);
```

Scripts are sandboxed. `PROCESS`, `QT` / `QML`, files, `INPUT`, `SLEEP` and `DELAY` stop the script with "… isn't allowed here". The step limit (the second argument to `kayte_run`) stops runaway loops, and a memory limit stops runaway strings and arrays: 128 MB by default, counting what the script holds at once, changed with `kayte_set_memory_limit(s, bytes)` (0 turns it off). `TRY` can't catch any of these. Code nested more than 100 levels deep is a compile error, and lists given with `kayte_set_list` start fresh on every run. Compile errors and output come back through the API rather than being printed. Separate scripts can run on separate threads.

```bash
scripts/build-libkayte.sh macos            # build/libkayte/macos/libkayte.dylib
scripts/build-libkayte.sh linux arm64      # build/libkayte/linux-arm64/libkayte.so (amd64 too), in a container
scripts/build-libkayte.sh windows          # build/libkayte/windows-x86_64/kayte.dll + libkayte.dll.a
```

Each build runs `tests/embed/test_embed.c` against the result (under Wine for Windows). Sources: `source/libkayte.lpr` and `source/kayte_embed.pas`.
