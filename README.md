# zig-bionic

Cross-compile Zig and C programs for Android with stock Zig 0.17.1 on Linux.
The package includes headers and generates the linker inputs locally, so you
can build without installing the Android NDK. On the device, your program uses
Android's system Bionic libraries.

- **Targets** — ARM64 (`aarch64`) and `x86_64`, with a minimum API level
  selected from 29 (Android 10) through 35 (Android 15).
- **Output** — dynamically linked PIE executables and shared libraries.
- **Host tools** — Zig 0.17.1 on `PATH`, POSIX `sh`, GNU coreutils, `sed` and
  `flock`. The test suite also uses `readelf`.

The package supports dynamic linking against `libc`, `libm`, `libdl`,
`libandroid`, `liblog`, `libEGL`, `libGLESv2` and `libOpenSLES`. It does not
supply libc++, static linking, the
Android SDK or APK packaging tools.

## Quick start

From the repository root, build the [Zig and C examples](examples/build.zig).

```sh
(cd examples && zig build -Dtarget=aarch64-linux-android.30)
```

This produces `hello-c` and `hello-zig` in `examples/zig-out/bin/`.
With an ARM64 device running Android 11 or later and adb configured, try:

```sh
adb push examples/zig-out/bin/hello-zig /data/local/tmp/hello-zig
adb shell 'chmod 755 /data/local/tmp/hello-zig && /data/local/tmp/hello-zig'
```

Expected output: `Zig + Bionic`.

For a standalone C build, pass the architecture and minimum API level
before the usual compiler flags.

```sh
./bionic-cc aarch64 30 -Os examples/main.c -o hello
./bionic-cc x86_64 35 -Os -fPIC -shared examples/shared.c -o libanswer.so
```

For x86_64 builds targeting devices with 16 KiB pages, add
`-Wl,-z,max-page-size=16384` to the wrapper command and verify the ELF
load segment alignment with `readelf -lW`.

## Use in a Zig project

Clone the package under your project root.

```sh
git clone --branch main https://github.com/ForgeAndroid/zig-bionic.git vendor/zig-bionic
```

Add this entry to `.dependencies` in your `build.zig.zon`.

```zig
.bionic = .{ .path = "vendor/zig-bionic" },
```

Import the build helper at the top of `build.zig`.

```zig
const bionic = @import("bionic");
```

Use `b.standardTargetOptions` for the target. After creating the executable
or shared library, call the helper before installing the artifact.

```zig
bionic.link(b.dependency("bionic", .{}), exe);
b.installArtifact(exe);
```

Build with an explicit API level, for example
`zig build -Dtarget=aarch64-linux-android.29`. The helper enables dynamic
linking and libc, sets the library search path and supplies Zig's libc profile.

### Android platform libraries

Request the libraries your code uses after calling `bionic.link`. For example,
[platform.zig](examples/platform.zig) calls `ALooper_forThread` and sends a
message to logcat with `__android_log_write`.

```zig
exe.root_module.linkSystemLibrary("android", .{ .use_pkg_config = .no });
exe.root_module.linkSystemLibrary("log", .{ .use_pkg_config = .no });
```

With `bionic-cc`, append `-landroid -llog` to the compile command. The Android
loader resolves these libraries on the device. Choose a minimum API level
that provides all required functions.

For an OpenGL ES 2 application, link `EGL` and `GLESv2` the same way.
The names are case-sensitive. Use `OpenSLES` for legacy audio code that
links directly to OpenSL ES (deprecated since API 30). The
[media link probe](examples/media.c) exercises all three libraries.

```sh
./bionic-cc aarch64 29 -Os -fPIC -shared -Wl,--no-undefined \
    examples/media.c -lEGL -lGLESv2 -lOpenSLES -o libmedia.so
```

## Use the compiler directly

```sh
./profile.sh aarch64 30 > libc.txt
ZIG_LIBC="$PWD/libc.txt" zig cc -target aarch64-linux-android.30 -dynamic -Os examples/main.c -o hello-c
zig build-exe examples/main.zig -target aarch64-linux-android.30 -lc -dynamic --libc libc.txt -O ReleaseSmall -femit-bin=hello-zig
```

The profile contains absolute paths. Regenerate it if you move the package.
For explicit system libraries, use `bionic-cc` or pass `-L` with the profile's
`crt_dir` value.

## How it works

1. For each architecture and API level, [gen.zig](abi/gen.zig) selects symbols
   from `abi/abilists` and writes assembly and ELF version scripts. For the
   unversioned platform symbols, `abi/platform.txt` lists
   the first supported API level in the 29–35 range for both architectures.
   A trailing `O<size>` denotes an object and its stub size in bytes.
2. `zig cc -nostdlib` builds linker stubs for `libc.so`, `libm.so`, `libdl.so`,
   `libandroid.so`, `liblog.so`, `libEGL.so`, `libGLESv2.so` and `libOpenSLES.so`
   with the expected SONAMEs, symbol types and versions.
3. Zig compiles the CRT startup and termination objects from C and assembly.
4. [profile.sh](profile.sh) emits a libc profile pointing to the headers and
   generated files. It uses `flock` and an atomic rename for concurrent builds.

**Never ship the generated stubs in an APK or copy them to a device.**
Their functions deliberately trap. Deploy only your program and its own libraries.

The cache lives under `$XDG_CACHE_HOME/zig-bionic` or `~/.cache/zig-bionic`.
Set `ZIG_BIONIC_CACHE` to override it. If you edit bundled headers, use a
fresh cache directory.

## Tests

Run `./test.sh` to build and inspect all 14 target combinations. The host
checks ELF properties. To test execution, copy the matching target's
`main`, `bin/hello-c`, `bin/hello-zig`, `lifecycle`, `load` and `libanswer.so`
from `test-out/` to a device. Run `./lifecycle 49` and look for `atexit` and
`fini`. Pass the absolute path of `libanswer.so` to `./load` to exercise
dynamic loading, symbol lookup, `stderr` and a thread-local counter.

Maintainers can compare the generated exports with NDK r27c using Python 3
and GNU readelf. Set `NDK` to the unpacked NDK directory.

```sh
python3 tools/abi.py test-out --generated > generated.txt
python3 tools/abi.py "$NDK/toolchains/llvm/prebuilt/linux-x86_64/sysroot/usr/lib" > reference.txt
cmp generated.txt reference.txt
python3 tools/abi.py "$NDK/toolchains/llvm/prebuilt/linux-x86_64/sysroot/usr/lib" --platform > platform.txt
cmp platform.txt abi/platform.txt
```

## Long-term goal

Ideally, Android Bionic support would become part of Zig's native
cross-compilation infrastructure, with ABI metadata maintained through
`libc-abi-tools`, similar to glibc. The goal is for a command like this to
work out of the box:

```sh
zig build-exe main.zig -target aarch64-linux-android.29 -lc
```

This is a goal of zig-bionic. The current package works independently with
an unmodified Zig compiler. Its ABI table was generated with a Bionic
extension to `libc-abi-tools`. The table encodes architecture and minimum API
level separately from the ELF version labels in [schema.zig](abi/schema.zig).

## Sources and license

The [MIT License](LICENSE) covers original project contributions.
The headers and ABI metadata come from Android NDK r27c (27.2.12479018).
The CRT sources are adapted from [AOSP Bionic](https://android.googlesource.com/platform/bionic/+/731631f300090436d7f5df80d50b6275c8c60a93/libc/arch-common/bionic/).
See [NOTICE](NOTICE), [NDK notices](sysroot/NOTICE), [toolchain notices](sysroot/NOTICE.toolchain)
and the individual source files for third-party terms and modifications.
