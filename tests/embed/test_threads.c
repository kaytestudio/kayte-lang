/* libkayte from threads it didn't create, several at once (one script each). */
#include "kayte.h"
#include <pthread.h>
#include <stdio.h>
#include <string.h>

static void *work(void *arg) {
    long id = (long)arg;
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
