// Manual Linux-only benchmark. Synthetic input; no provider or device access.
#define _POSIX_C_SOURCE 200809L
#include "wm_ios_engine.h"
#include <inttypes.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

enum { warm_count = 63, output_size = WM_IOS_GLIDE_OUTPUT_CAPACITY };
static const char *const rows[] = {"qwertyuiop", "asdfghjkl", "zxcvbnm"};
static wm_ios_glide_point points[128];
static wm_ios_glide_key keys[27];
static size_t point_count, key_count;

static void make_glide(void) {
    wm_ios_glide_key path[4] = {{0}};
    const char word[] = "hola";
    for (size_t row = 0; row < sizeof rows / sizeof *rows; row++) {
        for (size_t col = 0; rows[row][col] != '\0'; col++) {
            const char ch = rows[row][col];
            wm_ios_glide_key key = {20.0f + (col + 0.45f * row) * 40.0f,
                                 20.0f + row * 46.0f, (uint32_t)ch};
            keys[key_count++] = key;
            for (size_t i = 0; i < sizeof word - 1; i++) {
                if (word[i] == ch) path[i] = key;
            }
        }
    }
    for (size_t i = 0; i < sizeof path / sizeof *path - 1; i++) {
        for (size_t j = 0; j < 6; j++) {
            const float f = (float)j / 6.0f;
            points[point_count] = (wm_ios_glide_point){
                path[i].x + (path[i + 1].x - path[i].x) * f,
                path[i].y + (path[i + 1].y - path[i].y) * f, (uint32_t)(point_count * 20)
            };
            point_count++;
        }
    }
    points[point_count] = (wm_ios_glide_point){path[3].x, path[3].y, (uint32_t)(point_count * 20)};
    point_count++;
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
    if (scenario == 4) {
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
    if (argc != 2 || strlen(argv[1]) != 1 || argv[1][0] < '0' || argv[1][0] > '5') return 2;
    const unsigned scenario = (unsigned)(argv[1][0] - '0');
    if (scenario == 5) {
        printf("0,0,%ld,0,\n", peak_kib()); // Process baseline, no engine call.
        return 0;
    }
    if (scenario == 4) make_glide();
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
