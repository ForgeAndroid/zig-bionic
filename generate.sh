#!/bin/sh
# Run in an empty directory. No sysroot libraries are used during bootstrap.
set -eu
root=$1
target=$2-linux-android.$3
inc=$root/sysroot/include
crt=$root/crt
unset ZIG_LIBC
"$ZIG" run -O ReleaseSmall -fno-llvm "$root/abi/gen.zig" -- "$2" "$3"
for lib in libc libm libdl; do
    "$ZIG" cc -target "$target" -nostdlib -shared -Wl,-soname,"$lib.so" \
        -Wl,--version-script="$lib.map" "$lib.s" -o "$lib.so"
done
for lib in libandroid liblog libEGL libGLESv2 libOpenSLES; do
    "$ZIG" cc -target "$target" -nostdlib -shared -Wl,-soname,"$lib.so" "$lib.s" -o "$lib.so"
done
for kind in dynamic so; do
    src=crtbegin
    [ "$kind" = dynamic ] || src=crtbegin_so
    "$ZIG" cc -target "$target" -Os -ffreestanding -fPIC -fno-stack-protector \
        -isystem "$inc/$2-linux-android" -isystem "$inc" \
        -include "$crt/ident.h" -DBIONIC_API="$3" -c "$crt/$src.c" -o "crtbegin_$kind.o"
done
"$ZIG" cc -target "$target" -c "$crt/crtend.S" -o crtend_android.o
"$ZIG" cc -target "$target" -c "$crt/crtend_so.S" -o crtend_so.o
rm ./*.map ./*.s
