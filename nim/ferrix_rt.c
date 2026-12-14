/* The few libc symbols Nim's runtime needs on a freestanding wasm32 target
 * (no libc is linked, and nothing here imports WASI).
 * Nim writes fatal errors to stderr before exiting: they are forwarded to
 * ferrixd's log at error level, and exit() traps, which ferrixd treats as
 * "allow the event" (fail-open). Memory comes from the allocator at the end
 * of this file (Nim is built with -d:useMalloc). */
#include <stddef.h>

typedef struct _IO_FILE FILE;

__attribute__((import_module("ferrix"), import_name("log_at")))
void ferrix_rt_log_at(int level, const char *ptr, int len);

FILE *const stderr = (FILE *)0;
FILE *const stdout = (FILE *)0;

size_t strlen(const char *s) {
    size_t n = 0;
    while (s[n]) n++;
    return n;
}

size_t fwrite(const void *ptr, size_t size, size_t count, FILE *stream) {
    (void)stream;
    ferrix_rt_log_at(3, (const char *)ptr, (int)(size * count));
    return count;
}

int fflush(FILE *stream) {
    (void)stream;
    return 0;
}

_Noreturn void exit(int code) {
    (void)code;
    __builtin_trap();
}

__attribute__((no_builtin)) void *memcpy(void *dst, const void *src, size_t n) {
    unsigned char *d = (unsigned char *)dst;
    const unsigned char *s = (const unsigned char *)src;
    while (n--) *d++ = *s++;
    return dst;
}

__attribute__((no_builtin)) void *memmove(void *dst, const void *src, size_t n) {
    unsigned char *d = (unsigned char *)dst;
    const unsigned char *s = (const unsigned char *)src;
    if (d < s) while (n--) *d++ = *s++;
    else while (n--) d[n] = s[n];
    return dst;
}

__attribute__((no_builtin)) void *memset(void *dst, int c, size_t n) {
    unsigned char *d = (unsigned char *)dst;
    while (n--) *d++ = (unsigned char)c;
    return dst;
}

__attribute__((no_builtin)) int memcmp(const void *a, const void *b, size_t n) {
    const unsigned char *x = (const unsigned char *)a, *y = (const unsigned char *)b;
    for (; n; n--, x++, y++) if (*x != *y) return *x - *y;
    return 0;
}

void *memchr(const void *s, int c, size_t n) {
    const unsigned char *p = (const unsigned char *)s;
    for (; n; n--, p++) if (*p == (unsigned char)c) return (void *)p;
    return NULL;
}

/* ------------------------------------------------------------ allocator
 * malloc/free for Nim's `-d:useMalloc`: power-of-two size classes with one
 * free list each, carved from pages obtained with memory.grow. Blocks are
 * reused, never returned to the host — a plugin's working set is small and
 * repetitive, and ferrixd caps linear memory anyway (16 MiB by default). */

#define FX_MIN_SHIFT 4  /* 16-byte blocks (8 header + 8 payload) */
#define FX_CLASSES 26   /* up to 2^29 */

typedef struct fx_block {
    size_t cls;              /* size class; the header of every block */
    struct fx_block *next;   /* free-list link (only while free) */
} fx_block;

static fx_block *fx_free[FX_CLASSES];
static unsigned char *fx_top, *fx_end;
extern unsigned char __heap_base;

static void *fx_carve(size_t bytes) {
    if (!fx_top) {
        fx_top = &__heap_base;
        fx_end = (unsigned char *)(__builtin_wasm_memory_size(0) * 65536);
    }
    if ((size_t)(fx_end - fx_top) < bytes) {
        size_t need = bytes - (size_t)(fx_end - fx_top);
        size_t pages = (need + 65535) / 65536;
        if (__builtin_wasm_memory_grow(0, pages) == (size_t)-1) return NULL;
        fx_end += pages * 65536;
    }
    void *p = fx_top;
    fx_top += bytes;
    return p;
}

void *malloc(size_t n) {
    size_t cls = FX_MIN_SHIFT;
    while (((size_t)1 << cls) < n + sizeof(size_t) * 2) {
        if (++cls >= FX_CLASSES) return NULL;
    }
    fx_block *b = fx_free[cls];
    if (b) {
        fx_free[cls] = b->next;
    } else {
        b = (fx_block *)fx_carve((size_t)1 << cls);
        if (!b) return NULL;
        b->cls = cls;
    }
    return (unsigned char *)b + sizeof(size_t) * 2;
}

void free(void *p) {
    if (!p) return;
    fx_block *b = (fx_block *)((unsigned char *)p - sizeof(size_t) * 2);
    b->next = fx_free[b->cls];
    fx_free[b->cls] = b;
}

void *calloc(size_t count, size_t size) {
    size_t n = count * size;
    if (size && n / size != count) return NULL;
    void *p = malloc(n);
    if (p) memset(p, 0, n);
    return p;
}

void *realloc(void *p, size_t n) {
    if (!p) return malloc(n);
    if (n == 0) { free(p); return NULL; }
    fx_block *b = (fx_block *)((unsigned char *)p - sizeof(size_t) * 2);
    size_t have = ((size_t)1 << b->cls) - sizeof(size_t) * 2;
    if (n <= have) return p;
    void *q = malloc(n);
    if (!q) return NULL;
    memcpy(q, p, have);
    free(p);
    return q;
}
