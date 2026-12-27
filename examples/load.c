#include <dlfcn.h>
#include <stdio.h>
int main(int argc, char **argv) {
    if (argc != 2) return 2;
    void *lib = dlopen(argv[1], RTLD_NOW);
    if (!lib) { puts(dlerror()); return 3; }
    int (*answer)(const char *) = (int (*)(const char *))dlsym(lib, "answer");
    if (!answer || answer("41") != 42 || answer("41") != 43) return 4;
    puts("dlopen + TLS OK");
    return dlclose(lib);
}
