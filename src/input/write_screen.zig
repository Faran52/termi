const std = @import("std");
const Allocator = std.mem.Allocator;

/// What the write_*_file binding actions do with the file, and its format.
pub const WriteScreen = struct {
    action: WriteScreen.Action,
    emit: WriteScreen.Format,

    pub const copy: WriteScreen = .{ .action = .copy, .emit = .plain };
    pub const paste: WriteScreen = .{ .action = .paste, .emit = .plain };
    pub const open: WriteScreen = .{ .action = .open, .emit = .plain };

    pub const Action = enum {
        copy,
        paste,
        open,
    };

    pub const Format = enum {
        plain,
        vt,
        html,
    };

    pub fn parse(param: []const u8) !WriteScreen {
        // If we don't have a `,`, default to the plain format. This is
        // also very important for backwards compatibility before Termi
        // 1.3 which didn't support output formats.
        const idx = std.mem.indexOfScalar(u8, param, ',') orelse return .{
            .action = try parseEnum(WriteScreen.Action, param),
            .emit = .plain,
        };

        return .{
            .action = try parseEnum(WriteScreen.Action, param[0..idx]),
            .emit = try parseEnum(WriteScreen.Format, param[idx + 1 ..]),
        };
    }

    pub fn clone(
        self: WriteScreen,
        alloc: Allocator,
    ) Allocator.Error!WriteScreen {
        _ = alloc;
        return self;
    }

    pub fn format(self: WriteScreen, writer: *std.Io.Writer) std.Io.Writer.Error!void {
        try writer.print("{t},{t}", .{
            self.action,
            self.emit,
        });
    }
};

fn parseEnum(comptime T: type, value: []const u8) error{InvalidFormat}!T {
    return std.meta.stringToEnum(T, value) orelse error.InvalidFormat;
}

test "parse" {
    const testing = std.testing;
    try testing.expectEqual(WriteScreen.copy, try WriteScreen.parse("copy"));
    try testing.expectEqual(
        WriteScreen{ .action = .open, .emit = .html },
        try WriteScreen.parse("open,html"),
    );
    try testing.expectError(error.InvalidFormat, WriteScreen.parse("open,pdf"));
}
