const ALooper = opaque {};
extern fn ALooper_forThread() ?*ALooper;
extern fn __android_log_write(priority: c_int, tag: [*:0]const u8, text: [*:0]const u8) c_int;

pub export fn main() c_int {
    const message = if (ALooper_forThread() == null) "No thread looper" else "Thread looper ready";
    _ = __android_log_write(4, "zig-bionic", message);
    return 0;
}
