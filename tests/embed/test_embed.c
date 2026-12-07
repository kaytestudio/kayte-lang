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

    kayte_free(NULL);
    printf(failures ? "%d failed\n" : "all passed\n", failures);
    return failures != 0;
}
