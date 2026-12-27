#!/bin/sh
set -eu
case "${1-}" in aarch64|x86_64) ;; *) echo 'usage: sh profile.sh aarch64|x86_64 API (29-35)' >&2; exit 2;; esac
case "${2-}" in 29|30|31|32|33|34|35) ;; *) echo 'expected API 29-35' >&2; exit 2;; esac
root=$(CDPATH= cd -P "$(dirname "$0")" && pwd)
triple=$1-linux-android
ZIG=${4:-$(command -v zig)}
export ZIG
cache=${ZIG_BIONIC_CACHE:-${XDG_CACHE_HOME:-$HOME/.cache}/zig-bionic}
mkdir -p "$cache"
cache=$(cd "$cache" && pwd)
version=$("$ZIG" version)
key=$(cd "$root" && sha256sum abi/*.zig abi/abilists abi/platform.txt crt/* generate.sh sysroot/source.properties)
digest=$(printf '%s\n' "$key" "$version" | sha256sum | cut -d' ' -f1)
crt=$cache/$digest/$triple/$2
mkdir -p "$(dirname "$crt")"
(
    flock 9
    if [ ! -f "$crt/.ready" ]; then
        tmp=$(mktemp -d "$crt.XXXXXXXX")
        trap 'rm -rf "$tmp"' EXIT
        (cd "$tmp" && sh "$root/generate.sh" "$root" "$1" "$2")
        touch "$tmp/.ready"
        mv -T "$tmp" "$crt"
    fi
) 9>"$crt.lock"
if [ -n "${3-}" ]; then
    mkdir -p "$3"
    cp "$crt"/*.so "$3/"
fi
cat <<END
include_dir=$root/sysroot/include/$triple
sys_include_dir=$root/sysroot/include
crt_dir=$crt
cc_dir=$crt
msvc_lib_dir=
kernel32_lib_dir=
darwin_sdk_dir=
END
