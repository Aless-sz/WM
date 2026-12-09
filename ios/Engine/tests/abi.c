#include "wm_ios_engine.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>

static int32_t query(uint32_t mode, const char *s, size_t limit, uint8_t *out, size_t cap) {
    return wm_ios_demo_query(mode, (const uint8_t *)s, strlen(s), limit, out, cap);
}

int main(void) {
    uint8_t out[128];
    memset(out, 0x7e, sizeof(out));
    const char *expected = "hola\nhogar\nhorario";
    int32_t bytes = query(WM_IOS_COMPLETE, "HO", 3, NULL, 0);
    assert(bytes == (int32_t)strlen(expected));
    assert(query(WM_IOS_COMPLETE, "HO", 3, out, (size_t)bytes-1) == WM_IOS_NO_SPACE);
    for (size_t i = 0; i < sizeof(out); ++i) assert(out[i] == 0x7e);
    assert(query(WM_IOS_COMPLETE, "HO", 3, out, sizeof(out)) == bytes);
    assert(memcmp(out, expected, (size_t)bytes) == 0);
    assert(out[bytes] == 0x7e);
    assert(query(WM_IOS_CORRECTIONS, "mndo", 1, out, sizeof(out)) == 5);
    assert(memcmp(out, "mundo", 5) == 0);
    assert(query(WM_IOS_CORRECTIONS, "mundo", 1, out, sizeof(out)) == 0);
    const uint8_t malformed[] = {0xff};
    assert(wm_ios_demo_query(0, malformed, sizeof(malformed), 1, out, sizeof(out)) == WM_IOS_INVALID);
    assert(wm_ios_demo_query(0, NULL, 1, 1, out, sizeof(out)) == WM_IOS_INVALID);
    assert(wm_ios_demo_query(0, out, sizeof(out), 1, NULL, 1) == WM_IOS_INVALID);
    assert(wm_ios_demo_query(0, NULL, 0, 1, out, sizeof(out)) == 0);
    const uint8_t large[129] = {0};
    assert(wm_ios_demo_query(1, large, sizeof(large), 1, out, sizeof(out)) == WM_IOS_INVALID);
    puts("PASS: C ABI size, capacity, UTF-8, limit, prefix, correction and pointer checks");
    return 0;
}
