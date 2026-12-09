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

#ifdef __cplusplus
}
#endif
#endif
