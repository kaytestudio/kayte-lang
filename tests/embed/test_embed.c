/* Tests libkayte through its C API: cc test_embed.c -I../../include -L<dir> -lkayte */
#include "kayte.h"
#include <stdio.h>
#include <string.h>

static int failures = 0;
#define CHECK(cond) do { if (!(cond)) { printf("FAIL line %d: %s\n", __LINE__, #cond); failures++; } } while (0)

static int has(const char *text, const char *part) { return text && strstr(text, part) != NULL; }

int main(void) {
    setvbuf(stdout, NULL, _IONBF, 0); /* every line out, even if the process dies at exit */
    printf("libkayte %s\n", kayte_version());

    /* Values in, values and PRINT out; names are case-insensitive. */
    kayte_script *s = kayte_new(
        "score = 0\n"
        "IF INSTR(LCASE(Subject), \"prize\") > 0 THEN score = score + 50\n"
        "FOR EACH l IN links\n"
        "  IF INSTR(l, \".top/\") > 0 THEN score = score + 40\n"
        "NEXT\n"
        "junk = score >= 60\n"
        "reason = \"score \" & score & \" from \" & sender\n"
        "PRINT \"checked\", LEN(links)\n");
    CHECK(kayte_compiled(s));
    kayte_set_text(s, "SUBJECT", "You won a PRIZE");
    kayte_set_text(s, "sender", "lottery@example.top");
    kayte_set_list(s, "links", "https://a.top/x\nhttps://bank.pt/");
    kayte_set_text(s, "unused_name", "ignored");
    CHECK(kayte_run(s, 100000));
    CHECK(strcmp(kayte_get_text(s, "junk"), "1") == 0);
    CHECK(strcmp(kayte_get_text(s, "reason"), "score 90 from lottery@example.top") == 0);
    CHECK(strcmp(kayte_output(s), "checked 2\n") == 0);
    CHECK(kayte_get_text(s, "nothing_like_this") == NULL);
    CHECK(strcmp(kayte_error(s), "") == 0);
    /* Run again with other values: starts fresh. */
    kayte_clear_values(s);
    kayte_set_text(s, "subject", "Lunch");
    kayte_set_list(s, "links", "");
    CHECK(kayte_run(s, 100000));
    CHECK(strcmp(kayte_get_text(s, "junk"), "0") == 0);
    CHECK(strcmp(kayte_output(s), "checked 0\n") == 0);
    kayte_free(s);

    /* Numbers. */
    s = kayte_new("half = n / 2\n");
    kayte_set_number(s, "n", 7);
    CHECK(kayte_run(s, 1000) && strcmp(kayte_get_text(s, "half"), "3.5") == 0);
    kayte_free(s);

    /* Compile errors are returned, not printed. */
    s = kayte_new("IF x THEN\nPRINT 1\n");
    CHECK(!kayte_compiled(s));
    CHECK(has(kayte_error(s), "END IF"));
    CHECK(!kayte_run(s, 1000));
    kayte_free(s);

    /* The sandbox. */
    const char *denied[] = {
        "PROCESS \"echo\", \"hi\"\n",
        "PROCESS \"whoami\" TO me\n",
        "INPUT x\n",
    };
    for (unsigned i = 0; i < sizeof denied / sizeof *denied; i++) {
        s = kayte_new(denied[i]);
        CHECK(kayte_compiled(s));
        CHECK(!kayte_run(s, 1000));
        CHECK(has(kayte_error(s), "isn't allowed"));
        kayte_free(s);
    }
    /* Even inside TRY. */
    s = kayte_new("TRY\n PROCESS \"echo\", \"hi\"\nCATCH e\n caught = 1\nEND TRY\n");
    CHECK(!kayte_run(s, 1000) && has(kayte_error(s), "PROCESS isn't allowed"));
    kayte_free(s);

    /* Endless loops stop, and TRY can't keep them going. */
    s = kayte_new("DO\n n = n + 1\nLOOP\n");
    CHECK(!kayte_run(s, 50000) && has(kayte_error(s), "ran too long"));
    kayte_free(s);
    s = kayte_new("TRY\n DO\n LOOP\nCATCH e\nEND TRY\nescaped = 1\n");
    CHECK(!kayte_run(s, 50000) && has(kayte_error(s), "ran too long"));
    kayte_free(s);

    /* A script's own errors stay catchable. */
    s = kayte_new("TRY\n x = 1 / 0\nCATCH e\n msg = e\nEND TRY\n");
    CHECK(kayte_run(s, 1000) && has(kayte_get_text(s, "msg"), "zero"));
    kayte_free(s);
    s = kayte_new("x = 1 / 0\n");
    CHECK(!kayte_run(s, 1000) && has(kayte_error(s), "zero"));
    kayte_free(s);

    /* SUB locals can't be reached from outside. */
    s = kayte_new("SUB F\n DIM secret\n secret = 5\nEND SUB\nF\n");
    CHECK(kayte_run(s, 1000) && kayte_get_text(s, "secret") == NULL && kayte_get_text(s, "F:SECRET") == NULL);
    kayte_free(s);

    /* Deep nesting is a compile error instead of a stack overflow. */
    {
        static char src[80000];
        strcpy(src, "x = ");
        for (int i = 0; i < 5000; i++) strcat(src, "(");
        strcat(src, "1");
        for (int i = 0; i < 5000; i++) strcat(src, ")");
        s = kayte_new(src);
        CHECK(!kayte_compiled(s) && has(kayte_error(s), "nested too deeply"));
        kayte_free(s);
        src[0] = 0;
        for (int i = 0; i < 5000; i++) strcat(src, "IF 1 THEN\n");
        s = kayte_new(src);
        CHECK(!kayte_compiled(s) && has(kayte_error(s), "nested too deeply"));
        kayte_free(s);
    }

    /* Memory: runaway strings and arrays stop the run. */
    s = kayte_new("s = \"x\"\nFOR i = 1 TO 40\n s = s & s\nNEXT\n");
    CHECK(!kayte_run(s, 100000) && has(kayte_error(s), "too much memory"));
    kayte_free(s);
    s = kayte_new("TRY\n x = SPACE(2000000000)\nCATCH e\nEND TRY\nescaped = 1\n");
    CHECK(!kayte_run(s, 1000) && has(kayte_error(s), "too much memory"));
    kayte_free(s);
    s = kayte_new("DIM a(100000000)\n");
    CHECK(!kayte_run(s, 1000) && has(kayte_error(s), "too much memory"));
    kayte_free(s);
    s = kayte_new("x = REPLACE(SPACE(100000), \" \", SPACE(10000))\n");
    CHECK(!kayte_run(s, 1000) && has(kayte_error(s), "too much memory"));
    kayte_free(s);
    /* Only what is held counts: building a long string a line at a time is
     * fine, though it makes far more than 128 MB of strings along the way. */
    s = kayte_new("s = \"\"\nFOR i = 1 TO 4000\n s = s & \"line number \" & i & \" of the report\" & CHR(10)\nNEXT\nn = LEN(s)\n");
    CHECK(kayte_run(s, 1000000) && strcmp(kayte_get_text(s, "n"), "122893") == 0);
    kayte_free(s);
    /* The limit can be changed. */
    s = kayte_new("x = SPACE(2000000)\n");
    CHECK(kayte_run(s, 1000));
    kayte_set_memory_limit(s, 1000000);
    CHECK(!kayte_run(s, 1000) && has(kayte_error(s), "too much memory"));
    kayte_free(s);
    /* A size past what an array can hold is refused, not wrapped around. */
    s = kayte_new("DIM a(10)\nREDIM PRESERVE a(4294967300)\n");
    kayte_set_memory_limit(s, 0);
    CHECK(!kayte_run(s, 1000) && has(kayte_error(s), "can't have"));
    kayte_free(s);

    /* At most 60 dimensions (each one is a level of recursion). */
    {
        static char src[1000];
        strcpy(src, "DIM a(0");
        for (int i = 0; i < 100; i++) strcat(src, ",0");
        strcat(src, ")\n");
        s = kayte_new(src);
        CHECK(!kayte_run(s, 1000) && has(kayte_error(s), "60 dimensions"));
        kayte_free(s);
    }

    /* SPLIT of a long string is quick (it was quadratic, in a single step). */
    s = kayte_new("x = SPLIT(SPACE(1000000), \" \")\nn = UBOUND(x)\ny = SPLIT(\"a,,b,\", \",\")\nm = UBOUND(y) & y(2)\n");
    CHECK(kayte_run(s, 1000) && strcmp(kayte_get_text(s, "n"), "1000000") == 0);
    CHECK(strcmp(kayte_get_text(s, "m"), "3b") == 0);
    kayte_free(s);

    /* Big programs compile in linear time (40000 distinct names and strings). */
    {
        static char src[2000000];
        src[0] = 0;
        char *p = src;
        for (int i = 0; i < 20000; i++) p += sprintf(p, "v%d = \"s%d\"\n", i, i);
        s = kayte_new(src);
        CHECK(kayte_compiled(s) && kayte_run(s, 1000000) && strcmp(kayte_get_text(s, "v19999"), "s19999") == 0);
        kayte_free(s);
    }

    /* A list the host gave is fresh on every run. */
    s = kayte_new("FOR EACH l IN lst\n IF n = 0 THEN first = l\n n = n + 1\nNEXT\nlst(0) = \"changed\"\n");
    kayte_set_list(s, "lst", "a\nb");
    CHECK(kayte_run(s, 1000) && strcmp(kayte_get_text(s, "first"), "a") == 0);
    CHECK(kayte_run(s, 1000) && strcmp(kayte_get_text(s, "first"), "a") == 0);
    kayte_free(s);

    kayte_free(NULL);
    printf(failures ? "%d failed\n" : "all passed\n", failures);
    return failures != 0;
}
