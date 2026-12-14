const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const gpa = init.gpa;
    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len != 4) std.process.fatal("usage: strip_builtins <zig_exe> <input_lib> <output_lib>", .{});

    const zig_exe = args[1];
    const input_lib = args[2];
    const output_lib = args[3];

    try std.Io.Dir.cwd().copyFile(input_lib, std.Io.Dir.cwd(), output_lib, init.io, .{});

    const list_res = try std.process.run(gpa, init.io, .{
        .argv = &.{ zig_exe, "ar", "t", output_lib },
        .stdout_limit = .limited(64 * 1024 * 1024),
    });
    defer gpa.free(list_res.stdout);
    defer gpa.free(list_res.stderr);

    var matches: std.ArrayList([]const u8) = .empty;
    defer matches.deinit(gpa);

    var lines = std.mem.tokenizeAny(u8, list_res.stdout, "\r\n");
    while (lines.next()) |line| {
        const trimmed = std.mem.trim(u8, line, " \t\r\n");
        if (std.mem.indexOf(u8, trimmed, "compiler_builtins") != null) {
            try matches.append(gpa, trimmed);
        }
    }

    var i: usize = 0;
    while (i < matches.items.len) {
        const end = @min(i + 50, matches.items.len);
        var batch_argv: std.ArrayList([]const u8) = .empty;
        defer batch_argv.deinit(gpa);

        try batch_argv.appendSlice(gpa, &.{ zig_exe, "ar", "d", output_lib });
        try batch_argv.appendSlice(gpa, matches.items[i..end]);

        const del_res = try std.process.run(gpa, init.io, .{ .argv = batch_argv.items });
        defer gpa.free(del_res.stdout);
        defer gpa.free(del_res.stderr);

        if (del_res.term != .exited or del_res.term.exited != 0) {
            std.process.fatal("zig ar d failed: {s}", .{del_res.stderr});
        }
        i = end;
    }

    const ranlib_res = try std.process.run(gpa, init.io, .{
        .argv = &.{ zig_exe, "ar", "s", output_lib },
    });
    defer gpa.free(ranlib_res.stdout);
    defer gpa.free(ranlib_res.stderr);
}