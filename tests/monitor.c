#include <stdint.h>
#include <stdio.h>
#include <assert.h>

typedef struct {
    uint64_t last, since;
    uint32_t candidate;
} State;

extern uint32_t dwell(State *, uint64_t, uint32_t, uint32_t);

int main(void) {
    State s = {0};
    const uint64_t base = UINT64_C(4294967000);
    for (unsigned t = 0; t < 2000; t += 25)
        assert(dwell(&s, base+t, 3, 1) == 0);
    assert(dwell(&s, base+1999, 3, 1) == 0);
    assert(dwell(&s, base+2000, 3, 1) == 3);
    assert(dwell(&s, base+2100, 3, 3) == 0);

    /* Rientro breve, cambio di destinazione e sospensione del desktop. */
    for (unsigned t = 2200; t < 4100; t += 50)
        assert(dwell(&s, base+t, 2, 3) == 0);
    assert(dwell(&s, base+4100, 3, 3) == 0);
    for (unsigned t = 4200; t < 6100; t += 100)
        assert(dwell(&s, base+t, 2, 3) == 0);
    for (unsigned t = 6100; t < 8000; t += 100)
        assert(dwell(&s, base+t, 1, 3) == 0);
    for (unsigned t = 10000; t < 12000; t += 100)
        assert(dwell(&s, base+t, 1, 3) == 0);
    assert(dwell(&s, base+12000, 1, 3) == 1);
    assert(dwell(&s, base+12100, 0, 3) == 0);
    puts("OK: 1999/2000 ms, reversal, third monitor, suspend, 64-bit time");
    return 0;
}
