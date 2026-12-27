#include <stdio.h>
#include <android/api-level.h>
int main(void) {
    printf("Hello from Bionic, API %d\n", __ANDROID_API__);
    return 0;
}
