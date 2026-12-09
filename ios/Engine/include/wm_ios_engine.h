#ifndef WM_IOS_ENGINE_H
#define WM_IOS_ENGINE_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

enum {
    WM_IOS_NORMALIZE = 0,
    WM_IOS_COMPLETE = 1,
    WM_IOS_CORRECTIONS = 2,
    WM_IOS_INVALID = -1,
    WM_IOS_NO_SPACE = -2,
    WM_IOS_INTERNAL = -3,
    WM_IOS_NO_CORPUS = -4
};

/*
 * Prototype with an internal Spanish test dictionary. Pass one text token,
 * UTF-8, no more than 128 bytes and 32 letters after normalization. limit
 * must be in 1..3. Empty input returns no suggestions. Output is UTF-8,
 * newline-separated for candidate lists, without a terminator.
 *
 * Returns bytes written (0 means no candidates) or a negative error above.
 * Call with output=NULL and capacity=0 to obtain needed bytes. A short
 * buffer leaves output untouched. Input and output must not overlap. Each
 * nonempty pointer region must be valid for its stated size. Both buffers
 * belong to the caller and are never retained. No learning or application
 * of corrections is performed.
 */
int32_t wm_ios_demo_query(uint32_t mode, const uint8_t *input, size_t input_len,
                          size_t limit, uint8_t *output, size_t capacity);

/* Original Spanish AOSP corpus, no fallback to the demo fixture. */
int32_t wm_ios_es_has_dictionary(void);
int32_t wm_ios_es_query(uint32_t mode, const uint8_t *input, size_t input_len,
                        size_t limit, uint8_t *output, size_t capacity);

/* Each query uses only its selected embedded corpus, never a different language. */
enum { WM_IOS_LANG_ES = 0, WM_IOS_LANG_EN = 1, WM_IOS_LANG_FR = 2 };
int32_t wm_ios_has_dictionary(uint32_t language);
int32_t wm_ios_query(uint32_t language, uint32_t mode, const uint8_t *input,
                     size_t input_len, size_t limit, uint8_t *output, size_t capacity);

enum { WM_IOS_GLIDE_MAX_POINTS = 128, WM_IOS_GLIDE_MAX_KEYS = 40,
       WM_IOS_GLIDE_OUTPUT_CAPACITY = 386 };

typedef struct { float x; float y; uint32_t t_ms; } wm_ios_glide_point;
typedef struct { float x; float y; uint32_t code_point; } wm_ios_glide_key;

/*
 * 3–128 points and 3–40 key entries, 1–3 results. Raw points and centers
 * share coordinates; typical key width is 8–200. Elapsed time begins at 0,
 * is nondecreasing, and ends no later than 8000 ms. Key entries are lowercase
 * Spanish code points; accents may share a center, not a code point.
 * Caller owns valid input and non-overlapping output. No pointers retained.
 * Output is newline-separated UTF-8, without a terminator. Returns byte
 * count, zero or a negative error above. NULL/0 queries size; prefer the
 * constant output buffer to decode only once. No network, context or learning.
 */
int32_t wm_ios_es_glide(const wm_ios_glide_point *points, size_t point_count,
                       const wm_ios_glide_key *keys, size_t key_count,
                       float key_width, size_t limit,
                       uint8_t *output, size_t capacity);

#ifdef __cplusplus
}
#endif
#endif
