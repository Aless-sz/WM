#include "llama.h"

/* The CI-only app link retains this symbol with -u. No app code calls it,
 * and it has no constructor, input, model handle, or FFI to the keyboard. */
void wm_ios_llama_compile_probe(void) {
    llama_backend_init();
    llama_backend_free();
}
