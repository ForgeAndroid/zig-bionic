const std = @import("std");
const bionic = @import("bionic");
pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{ .default_target = .{
        .cpu_arch = .aarch64,
        .os_tag = .linux,
        .abi = .android,
        .android_api_level = 30,
    } });
    const dep = b.dependency("bionic", .{});
    const mod = b.createModule(.{ .target = target, .optimize = .ReleaseSmall, .root_source_file = b.path("main.zig") });
    const exe = b.addExecutable(.{ .name = "hello-zig", .root_module = mod });
    bionic.link(dep, exe);
    b.installArtifact(exe);
    const c = b.createModule(.{ .target = target, .optimize = .ReleaseSmall });
    c.addCSourceFile(.{ .file = b.path("main.c") });
    const hello = b.addExecutable(.{ .name = "hello-c", .root_module = c });
    bionic.link(dep, hello);
    b.installArtifact(hello);
    const platform = b.createModule(.{ .target = target, .optimize = .ReleaseSmall, .root_source_file = b.path("platform.zig") });
    const demo = b.addExecutable(.{ .name = "platform", .root_module = platform });
    bionic.link(dep, demo);
    platform.linkSystemLibrary("android", .{ .use_pkg_config = .no });
    platform.linkSystemLibrary("log", .{ .use_pkg_config = .no });
    b.installArtifact(demo);
}
