extern fn puts([*:0]const u8) c_int;
pub export fn main() c_int {
    _ = puts("Zig + Bionic");
    return 0;
}
