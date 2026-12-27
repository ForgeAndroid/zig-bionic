#include <math.h>
#include <stdio.h>
#include <stdlib.h>
static int ready;
__attribute__((constructor)) static void init(void) { ready = 1; }
__attribute__((destructor)) static void fini(void) { puts("fini"); }
static void bye(void) { puts("atexit"); }
int main(int argc, char **argv) {
    if (!ready || argc != 2 || sqrt(strtod(argv[1], NULL)) != 7.0) return 1;
    return atexit(bye);
}
