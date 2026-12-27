const std = @import("std");

pub fn build(_: *std.Build) void {}

/// Attach Bionic to a dynamically linked Android executable or library.
pub fn link(dep: *std.Build.Dependency, artifact: *std.Build.Step.Compile) void {
    const b = artifact.step.owner;
    const target = artifact.root_module.resolved_target.?.result;
    if (target.os.tag != .linux or target.abi != .android)
        @panic("zig-bionic requires a Linux Android target");
    const arch = switch (target.cpu.arch) {
        .aarch64 => "aarch64",
        .x86_64 => "x86_64",
        else => @panic("zig-bionic requires aarch64 or x86_64"),
    };
    const api = target.os.version_range.linux.android;
    if (api < 29 or api > 35) @panic("zig-bionic requires an explicit API 29-35");
    if (artifact.linkage == .static) @panic("zig-bionic supports dynamic linking only");
    const profile = b.addSystemCommand(&.{"sh"});
    profile.addFileArg(dep.path("profile.sh"));
    profile.addArgs(&.{ arch, b.fmt("{d}", .{api}) });
    const libs = profile.addOutputDirectoryArg2("stubs", .{});
    profile.addFileArg2(.zig_exe, .{ .make_absolute = true });
    profile.has_side_effects = true;
    artifact.linkage = .dynamic;
    artifact.root_module.addLibraryPath(libs);
    artifact.root_module.link_libc = true;
    artifact.setLibCFile(profile.captureStdOut(.{}));
}
