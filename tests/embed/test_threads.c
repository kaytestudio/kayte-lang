/* libkayte from threads it didn't create, several at once (one script each). */
#include "kayte.h"
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* "x = (((...1...)))" nested n deep. */
static char *parens(int n) {
    char *b = malloc((size_t)n * 2 + 16), *p = b + 4;
    memcpy(b, "x = ", 4);
    for (int i = 0; i < n; i++) *p++ = '(';
    *p++ = '1';
    for (int i = 0; i < n; i++) *p++ = ')';
    strcpy(p, "\n");
    return b;
}

static void *work(void *arg) {
    long id = (long)arg;
    /* Deep nesting is a compile error, not a crash, even on a thread with
     * a small stack (512 KB by default on macOS); 90 levels still compile. */
    int depths[] = {90, 5000};
    for (int d = 0; d < 2; d++) {
        char *src = parens(depths[d]);
        kayte_script *s = kayte_new(src);
        free(src);
        int ok = d == 0 ? kayte_compiled(s) : !kayte_compiled(s) && strstr(kayte_error(s), "nested too deeply");
        kayte_free(s);
        if (!ok) {
            printf("thread %ld: wrong result for nesting %d\n", id, depths[d]);
            return (void *)1;
        }
    }
    /* A chain of arrays 20000 deep is freed without recursing per level. */
    kayte_script *c = kayte_new("a = 0\nFOR i = 1 TO 20000\n DIM t(0)\n t(0) = a\n a = t\nNEXT\n");
    if (!kayte_run(c, 1000000)) {
        printf("thread %ld: chain: %s\n", id, kayte_error(c));
        return (void *)1;
    }
    kayte_free(c);
    for (int i = 0; i < 200; i++) {
        kayte_script *s = kayte_new("total = 0\nFOR i = 1 TO n\n total = total + i\nNEXT\nmsg = who & \":\" & total\n");
        kayte_set_number(s, "n", 100);
        char who[16];
        snprintf(who, sizeof who, "t%ld", id);
        kayte_set_text(s, "who", who);
        char want[32];
        snprintf(want, sizeof want, "t%ld:5050", id);
        if (!kayte_run(s, 100000) || strcmp(kayte_get_text(s, "msg"), want) != 0) {
            printf("thread %ld: wrong result (%s)\n", id, kayte_error(s));
            return (void *)1;
        }
        kayte_free(s);
    }
    return NULL;
}

int main(void) {
    pthread_t t[8];
    for (long i = 0; i < 8; i++) pthread_create(&t[i], NULL, work, (void *)i);
    int bad = 0;
    for (int i = 0; i < 8; i++) { void *r; pthread_join(t[i], &r); bad += r != NULL; }
    printf(bad ? "threads: %d failed\n" : "threads: all passed\n", bad);
    return bad;
}
