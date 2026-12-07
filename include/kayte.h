/* libkayte: Kayte as a scripting engine for other applications.
 *
 *   kayte_script *s = kayte_new("IF INSTR(subject, \"prize\") THEN junk = 1\n");
 *   if (!kayte_compiled(s)) puts(kayte_error(s));
 *   kayte_set_text(s, "subject", "You won a prize");
 *   if (kayte_run(s, 1000000)) printf("junk = %s\n", kayte_get_text(s, "junk"));
 *   kayte_free(s);
 *
 * Programs are the BASIC-style language (.kayte). They run sandboxed: no
 * PROCESS, QT / QML, files, INPUT or SLEEP, max_steps (when > 0) stops
 * endless loops, and a memory limit (kayte_set_memory_limit) stops runaway
 * strings and arrays. Nothing is printed: PRINT output is in kayte_output.
 *
 * Strings are UTF-8. A string a function returns belongs to the script and
 * stays valid until the next call on that script. Calls on one script must
 * not overlap; separate scripts may run on separate threads.
 */
#ifndef KAYTE_H
#define KAYTE_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct kayte_script kayte_script;

const char *kayte_version(void);

/* Compiles a program. Never NULL unless out of memory; check kayte_compiled. */
kayte_script *kayte_new(const char *source);
void kayte_free(kayte_script *s);
/* 1 if it compiled; otherwise kayte_error has the compiler's messages. */
int kayte_compiled(kayte_script *s);

/* Values for the program's global variables, set before kayte_run. Names
 * are case-insensitive; a name the program doesn't use is ignored. */
void kayte_set_text(kayte_script *s, const char *name, const char *value);
void kayte_set_number(kayte_script *s, const char *name, double value);
/* An array of strings, from items separated by "\n". */
void kayte_set_list(kayte_script *s, const char *name, const char *items);
void kayte_clear_values(kayte_script *s);

/* How many bytes of strings and array items a run may hold at once (what it
 * has let go of doesn't count; it is checked now and then, so the run may
 * briefly go up to an eighth over); past it the run stops with an error.
 * Default 128 MB; 0 means no limit. */
void kayte_set_memory_limit(kayte_script *s, int64_t bytes);
/* Runs the program from the start: 1 if it finished, 0 on an error (kayte_error). */
int kayte_run(kayte_script *s, int64_t max_steps);
/* What the last run PRINTed. */
const char *kayte_output(kayte_script *s);
/* The last compile or runtime error, "" if none. */
const char *kayte_error(kayte_script *s);
/* A global's value after a run, as PRINT shows it; NULL if the program has no such variable. */
const char *kayte_get_text(kayte_script *s, const char *name);

#ifdef __cplusplus
}
#endif

#endif
