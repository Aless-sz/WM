// Manual Linux-only benchmark. Synthetic input; no provider or device access.
#define _POSIX_C_SOURCE 200809L
#include "wm_ios_engine.h"
#include <inttypes.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <uchar.h>

enum { warm_count = 63, output_size = WM_IOS_GLIDE_OUTPUT_CAPACITY };
static const char32_t *const rows[] = {U"qwertyuiop", U"asdfghjklñ", U"zxcvbnm"};
static const char32_t *const strokes[] = {U"hola", U"mañana", U"año", U"café", U"pingüino"};
static wm_ios_glide_point points[128];
static wm_ios_glide_key keys[33];
static size_t point_count, key_count;

static void make_glide(unsigned fixture) {
    const char32_t *word = strokes[fixture % 5];
    wm_ios_glide_key path[10] = {{0}};
    size_t length = 0;
    while (word[length] && length < 9) length++;
    for (size_t row = 0; row < sizeof rows / sizeof *rows; row++) {
        for (size_t col = 0; rows[row][col] != 0; col++) {
            keys[key_count++] = (wm_ios_glide_key){
                20.0f + (col + 0.45f * row) * 40.0f, 20.0f + row * 46.0f, rows[row][col]};
        }
    }
    const char32_t *base = U"aeiouu", *accent = U"áéíóúü";
    for (size_t i = 0; accent[i]; i++) {
        for (size_t k = 0; k < 27; k++) {
            if (keys[k].code_point == base[i]) {
                keys[key_count] = keys[k];
                keys[key_count++].code_point = accent[i];
                break;
            }
        }
    }
    if (key_count != 33) exit(2);
    for (size_t i = 0; i < length; i++) {
        for (size_t k = 0; k < key_count; k++) {
            if (keys[k].code_point == word[i]) { path[i] = keys[k]; break; }
        }
        if (path[i].code_point == 0) exit(2);
    }
    const size_t steps = 6, last = (length - 1) * steps;
    for (size_t i = 0; i <= last; i++) {
        if (fixture >= 5 && i % 4 == 2 && i != last) continue;
        const size_t segment = i == last ? length - 2 : i / steps;
        const float f = i == last ? 1.0f : (float)(i % steps) / (float)steps;
        const float dx = fixture < 5 ? 0 : ((int)(i % 5) - 2) * 1.3f;
        const float dy = fixture < 5 ? 0 : ((int)(i % 7) - 3) * 0.8f;
        points[point_count++] = (wm_ios_glide_point){
            path[segment].x + (path[segment + 1].x - path[segment].x) * f + dx,
            path[segment].y + (path[segment + 1].y - path[segment].y) * f + dy,
            (uint32_t)(i * 20 + (fixture < 5 ? 0 : (i % 5) * 2))
        };
    }
    points[0].t_ms = 0;
}

static uint64_t monotonic_ns(void) {
    struct timespec t;
    if (clock_gettime(CLOCK_MONOTONIC, &t) != 0) exit(1);
    return (uint64_t)t.tv_sec * UINT64_C(1000000000) + (uint64_t)t.tv_nsec;
}

static long peak_kib(void) {
    FILE *status = fopen("/proc/self/status", "r");
    if (!status) exit(2);
    char line[256];
    long peak = -1;
    while (fgets(line, sizeof line, status)) {
        if (sscanf(line, "VmHWM: %ld kB", &peak) == 1) break;
    }
    fclose(status);
    if (peak < 0) exit(2);
    return peak;
}

static int run(unsigned scenario, uint8_t *out) {
    // Canonical fixtures already independently exercised in the Rust production suite.
    static const char *const sample[] = {"mañan", "helicopt", "écol", "gracais"};
    if (scenario >= 4 && scenario != 5) {
        return wm_ios_es_glide(points, point_count, keys, key_count, 40.0f, 3, out, output_size);
    }
    const char *s = sample[scenario];
    return wm_ios_query(scenario < 3 ? scenario : 0, scenario == 3 ? 2 : 1,
                        (const uint8_t *)s, strlen(s), 3, out, output_size);
}

static int compare_u64(const void *lhs, const void *rhs) {
    const uint64_t a = *(const uint64_t *)lhs, b = *(const uint64_t *)rhs;
    return (a > b) - (a < b);
}

int main(int argc, char **argv) {
    if (argc != 2 || argv[1][0] < '0' || argv[1][0] > '9') return 2;
    char *end;
    const unsigned long parsed = strtoul(argv[1], &end, 10);
    if (*end || parsed > 10) return 2;
    const unsigned scenario = (unsigned)parsed;
    if (scenario == 5) {
        printf("0,0,%ld,0,\n", peak_kib()); // Process baseline, no engine call.
        return 0;
    }
    if (scenario >= 4) make_glide(scenario == 4 ? 0 : (scenario == 10 ? 6 : scenario - 5));
    uint8_t first[output_size], out[output_size];
    uint64_t start = monotonic_ns();
    const int count = run(scenario, first);
    const uint64_t first_ns = monotonic_ns() - start;
    if (count <= 0 || count > output_size) {
        fprintf(stderr, "Expected a nonempty fixture result (scenario %u, status %d); check all corpora.\n", scenario, count);
        return 1;
    }
    const long first_peak = peak_kib();
    uint64_t warm[warm_count];
    for (size_t i = 0; i < warm_count; i++) {
        start = monotonic_ns();
        const int size = run(scenario, out);
        warm[i] = monotonic_ns() - start;
        if (size != count || memcmp(first, out, (size_t)count) != 0) return 1;
    }
    qsort(warm, warm_count, sizeof *warm, compare_u64);
    printf("%" PRIu64 ",%" PRIu64 ",%ld,%ld,", first_ns, warm[warm_count / 2], first_peak, peak_kib());
    for (int i = 0; i < count; i++) printf("%02x", (unsigned)first[i]);
    putchar('\n');
    return 0;
}
