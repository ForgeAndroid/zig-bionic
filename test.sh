#!/bin/sh
set -eu
cd "$(dirname "$0")"
out=${1:-"$PWD/test-out"}
mkdir -p "$out"
out=$(cd "$out" && pwd)
zig version
if ./profile.sh aarch64 28 >/dev/null 2>&1 || ./profile.sh arm 30 >/dev/null 2>&1; then exit 1; fi
for arch in aarch64 x86_64; do
    for api in 29 30 31 32 33 34 35; do
        dir="$out/$arch-$api"
        mkdir -p "$dir"
        ./profile.sh "$arch" "$api" "$dir/stubs" > "$dir/libc.txt"
        ./bionic-cc "$arch" "$api" -Os examples/main.c -o "$dir/main"
        ./bionic-cc "$arch" "$api" -Os -fPIC -shared examples/shared.c -o "$dir/libanswer.so"
        ./bionic-cc "$arch" "$api" -Os examples/load.c -ldl -o "$dir/load"
        ./bionic-cc "$arch" "$api" -Os -fno-builtin examples/lifecycle.c -lm -o "$dir/lifecycle"
        readelf -d "$dir/lifecycle" | grep -q libm.so
        readelf -l "$dir/main" | grep -q /system/bin/linker64
        readelf -d "$dir/main" | grep -q 'Shared library: \[libc.so\]'
        readelf -l "$dir/libanswer.so" | grep -q TLS
        (cd examples && zig build -j3 -Dtarget="$arch-linux-android.$api" --prefix "$dir")
        for f in hello-c hello-zig; do
            readelf -l "$dir/bin/$f" | grep -q /system/bin/linker64
        done
        for lib in libandroid liblog; do
            readelf -d "$dir/bin/platform" | grep -Fq "Shared library: [$lib.so]"
        done
        ./bionic-cc "$arch" "$api" -Os -fPIC -shared -Wno-deprecated-declarations -Wl,--no-undefined \
            examples/media.c -lEGL -lGLESv2 -lOpenSLES -o "$dir/libmedia.so"
        for lib in libEGL libGLESv2 libOpenSLES; do
            readelf -d "$dir/libmedia.so" | grep -Fq "Shared library: [$lib.so]"
        done
        readelf -Ws "$dir/stubs/libOpenSLES.so" | grep -Eq 'OBJECT .* SL_IID_ENGINE$'
        echo "$arch API $api OK"
    done
done
