//! A test stand-in for the config entry formatter, so lower-layer tests don't
//! import config. It writes `name = value` lines the same way for the
//! value types they format: strings and empty (void) entries.

const std = @import("std");

pub const EntryFormatter = struct {
    name: []const u8,
    writer: *std.Io.Writer,

    pub fn formatEntry(self: EntryFormatter, comptime T: type, value: T) !void {
        switch (T) {
            void => try self.writer.print("{s} = \n", .{self.name}),
            []const u8 => try self.writer.print("{s} = {s}\n", .{ self.name, value }),
            else => @compileError("unsupported type in test formatter: " ++ @typeName(T)),
        }
    }
};

pub fn entryFormatter(name: []const u8, writer: *std.Io.Writer) EntryFormatter {
    return .{ .name = name, .writer = writer };
}
