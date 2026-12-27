#include <stdlib.h>
#include <string.h>
#include <stdio.h>
static _Thread_local int calls;
int answer(const char *s) {
    ++calls;
    if (!s || !stderr) return -1;
    return atoi(s) + calls;
}
