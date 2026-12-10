#include "llama.h"
#include "ggml-backend.h"
#include <stddef.h>

/* Linkable in both Apple slices; only the opt-in pilot simulator invokes it. */
int wm_ios_llama_compile_probe(void) {
    llama_backend_init();
    ggml_backend_dev_t device = ggml_backend_dev_by_type(GGML_BACKEND_DEVICE_TYPE_CPU);
    ggml_backend_t cpu = device != NULL ? ggml_backend_dev_init(device, NULL) : NULL;
    const int ok = cpu != NULL;
    if (cpu != NULL) {
        ggml_backend_free(cpu);
    }
    llama_backend_free();
    return ok;
}

#ifdef WM_LLAMA_SIMULATOR_BOOT_PROBE
#include <TargetConditionals.h>
#include <os/log.h>
#include <stdlib.h>
#include <string.h>

#if !TARGET_OS_SIMULATOR
#error The runtime check is simulator-only.
#endif

__attribute__((constructor))
static void wm_ios_llama_boot_probe(void) {
    const char * token = getenv("WM_LLAMA_PILOT_TOKEN");
    if (token == NULL || strlen(token) != 32 || strspn(token, "0123456789abcdef") != 32) {
        return;
    }
    const int ok = wm_ios_llama_compile_probe();
    os_log_t log = os_log_create("com.aless.wm.ios.llama-pilot", "backend");
    if (ok) {
        os_log_with_type(log, OS_LOG_TYPE_DEFAULT, "WM_LLAMA_PILOT_INIT_FREE_OK token=%{public}s", token);
    } else {
        os_log_with_type(log, OS_LOG_TYPE_ERROR, "WM_LLAMA_PILOT_CPU_UNAVAILABLE token=%{public}s", token);
    }
}
#endif
