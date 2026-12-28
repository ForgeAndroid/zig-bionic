const std = @import("std");
const same = std.mem.eql;
const schema = @import("schema.zig");
const data = @embedFile("abilists");

pub fn main(init: std.process.Init) !void {
    const alloc = init.arena.allocator();
    const args = try init.minimal.args.toSlice(alloc);
    if (args.len != 3) return error.ExpectedArchAndApi;
    const arm = same(u8, args[1], "aarch64");
    if (!arm and !same(u8, args[1], "x86_64")) return error.BadArch;
    const api = try std.fmt.parseInt(u8, args[2], 10);
    if (api < 29 or api > 35) return error.BadApi;

    const target = try std.fmt.allocPrint(alloc, "{s}-linux-android.{d}", .{ args[1], api });
    for (schema.libs, 0..) |short, libidx| {
        const lib = try std.fmt.allocPrint(alloc, "lib{s}", .{short});
        var reader = std.Io.Reader.fixed(data);
        const r = &reader;
        if (try r.takeByte() != schema.libs.len) return error.BadHeader;
        for (schema.libs) |l| if (!same(u8, l, try r.takeSentinel(0))) return error.BadLibrary;
        if (try r.takeByte() != schema.ids.len) return error.BadVersions;
        for (schema.ids) |id| if (!same(u8, &.{ id, 0, 0 }, try r.take(3))) return error.BadVersion;
        var bit: u128 = 0;
        for (0..try r.takeByte()) |i| {
            if (same(u8, target, try r.takeSentinel(0))) bit = @as(u128, 1) << @intCast(i);
        }
        if (bit == 0) return error.MissingTarget;
        var code = std.Io.Writer.Allocating.init(alloc);
        var map = std.Io.Writer.Allocating.init(alloc);
        const out = &code.writer;
        var groups: [schema.ids.len]std.Io.Writer.Allocating = undefined;
        for (&groups) |*g| g.* = std.Io.Writer.Allocating.init(alloc);
        for ("FOT") |kind| {
            var last = true;
            var name: []const u8 = "";
            for (0..try r.takeInt(u16, .little)) |_| {
                if (last) name = try r.takeSentinel(0);
                const mask = try r.takeLeb128(u128);
                const size = if (kind == 'F') 0 else try r.takeLeb128(u16);
                const flags = try r.takeByte();
                last = flags & 128 != 0;
                const v = try r.takeByte();
                if (v & 128 == 0 or flags & 32 != 0 or (v & 127) >= groups.len) return error.BadNamespace;
                if (flags & 31 != libidx or mask & bit == 0) continue;
                try groups[v & 127].writer.print("  {s};\n", .{name});
                try out.print("{s} {s}\n", .{ if (flags & 64 == 0) ".globl" else ".weak", name });
                switch (kind) {
                    'F' => {
                        try emitFunction(out, name, arm);
                    },
                    'O', 'T' => {
                        try out.writeAll(if (kind == 'T') ".section .tbss,\"awT\",%nobits\n" else ".bss\n");
                        try out.print(".balign 8\n.type {s},%object\n{s}:\n.zero {d}\n", .{ name, name, size });
                    },
                    else => unreachable,
                }
                try out.print(".size {s},.-{s}\n", .{ name, name });
            }
            if (!last) return error.Truncated;
        }
        if (r.bufferedLen() != 0 or code.written().len == 0) return error.BadTable;
        for (&groups, schema.labels) |*group, label| {
            if (group.written().len != 0) try map.writer.print("{s} {{ global:\n{s}}};\n", .{ label, group.written() });
        }
        const cwd = std.Io.Dir.cwd();
        try cwd.writeFile(init.io, .{ .sub_path = try std.fmt.allocPrint(alloc, "{s}.s", .{lib}), .data = code.written() });
        try cwd.writeFile(init.io, .{ .sub_path = try std.fmt.allocPrint(alloc, "{s}.map", .{lib}), .data = map.written() });
    }

    // The NDK exports these symbols without ELF symbol versions.
    for ([_][]const u8{ "libandroid", "liblog", "libEGL", "libGLESv2", "libOpenSLES" }) |lib| {
        var code = std.Io.Writer.Allocating.init(alloc);
        var lines = std.mem.tokenizeAny(u8, @embedFile("platform.txt"), "\r\n");
        while (lines.next()) |line| {
            var fields = std.mem.tokenizeScalar(u8, line, ' ');
            if (!same(u8, fields.next() orelse return error.BadLibrary, lib)) continue;
            const first = try std.fmt.parseInt(u8, fields.next() orelse return error.BadApi, 10);
            if (api < first) continue;
            const name = fields.next() orelse return error.BadTable;
            try code.writer.print(".globl {s}\n", .{name});
            // Optional O<size> describes a data symbol in the linker stub,
            // including the SL_IID_* interface identifiers in OpenSL ES.
            if (fields.next()) |kind| {
                if (kind.len < 2 or kind[0] != 'O' or fields.next() != null) return error.BadTable;
                const bytes = try std.fmt.parseInt(u16, kind[1..], 10);
                if (bytes == 0) return error.BadTable;
                try code.writer.print(".data\n.balign 8\n.type {s},%object\n{s}:\n.zero {d}\n", .{ name, name, bytes });
            } else {
                try emitFunction(&code.writer, name, arm);
            }
            try code.writer.print(".size {s},.-{s}\n", .{ name, name });
        }
        if (code.written().len == 0) return error.BadTable;
        try std.Io.Dir.cwd().writeFile(init.io, .{ .sub_path = try std.fmt.allocPrint(alloc, "{s}.s", .{lib}), .data = code.written() });
    }
}

fn emitFunction(out: *std.Io.Writer, name: []const u8, arm: bool) !void {
    try out.print(".text\n.type {s},%function\n{s}:\n", .{ name, name });
    try out.writeAll(if (arm) "brk #0\nnop\n" else "int3\n");
}
