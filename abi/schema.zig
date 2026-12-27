pub const libs = [_][]const u8{ "c", "m", "dl" };
pub const arches = [_][]const u8{ "aarch64", "x86_64" };
// ELF namespace IDs, independent of the chosen minSdk.
// 0 and 1 are reserved for the legacy and default namespaces.
pub const ids = [_]u8{ 0, 1, 24, 26, 27, 28, 29, 30, 31, 33, 34, 35 };
pub const labels = [_][]const u8{ "LIBC_DEPRECATED", "LIBC", "LIBC_N", "LIBC_O", "LIBC_OMR1", "LIBC_P", "LIBC_Q", "LIBC_R", "LIBC_S", "LIBC_T", "LIBC_U", "LIBC_V" };
