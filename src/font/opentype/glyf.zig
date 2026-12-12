//! The glyf table as read from a font file. The outline type and its decoder
//! live in outline/glyf.zig, shared with the terminal's glyph protocol.

const std = @import("std");
const Allocator = std.mem.Allocator;
const sfnt = @import("sfnt.zig");

pub const Glyf = @import("../../outline/glyf.zig").Glyf;

/// TESTING ONLY
///
/// Retrieves the glyf at the provided index from the provided font.
///
/// Returns it in a tuple with the expected length based on the loca table, and the entry.
pub fn getGlyph(font: sfnt.SFNT, index: usize) !struct { usize, Glyf.Entry } {
    comptime if (!@import("builtin").is_test)
        @compileError("This function is for testing only! It doesn't check bounds or anything!");

    const glyf = Glyf.init(font.getTable("glyf").?);
    const head = try @import("head.zig").Head.init(font.getTable("head").?);
    const loca = font.getTable("loca").?;

    const start_offset = switch (head.indexToLocFormat) {
        0 => @as(usize, std.mem.bigToNative(
            u16,
            std.mem.bytesAsSlice(u16, loca)[index],
        )) * 2,
        1 => @as(usize, std.mem.bigToNative(
            u32,
            std.mem.bytesAsSlice(u32, loca)[index],
        )),
        else => unreachable,
    };

    const end_offset = switch (head.indexToLocFormat) {
        0 => @as(usize, std.mem.bigToNative(
            u16,
            std.mem.bytesAsSlice(u16, loca)[index + 1],
        )) * 2,
        1 => @as(usize, std.mem.bigToNative(
            u32,
            std.mem.bytesAsSlice(u32, loca)[index + 1],
        )),
        else => unreachable,
    };

    return .{ end_offset - start_offset, try glyf.entry(start_offset) };
}

test "glyf" {
    // lib-vt source archives intentionally exclude full Termi font fixtures.
    if (comptime @import("terminal_options").artifact == .lib) return error.SkipZigTest;

    const testing = std.testing;
    const alloc = testing.allocator;
    // Cozette because it doesn't have any hinting.
    const test_font = @import("../embedded.zig").cozette;

    const font = try sfnt.SFNT.init(test_font, alloc);
    defer font.deinit(alloc);

    // Cozette doesn't actually include a glyph for notdef,
    // but does include a glyph for `\0` (nul), at index 1.
    const len_nul, const glyph_nul = try getGlyph(font, 1);
    try testing.expect(glyph_nul.entryType() == .simple);
    // It is legal for there to be extra data between two entries, just
    // as long as the next entry starts after the previous one ends, so
    // it's okay for the parsed size of the entry to be less than the size
    // determined from the difference between subsequent loca offsets.
    try testing.expect(len_nul >= try glyph_nul.size());

    // Glyph "A" is at index 66.
    const len_A, const glyph_A = try getGlyph(font, 66);
    try testing.expect(glyph_A.entryType() == .simple);
    try testing.expect(len_A >= try glyph_A.size());

    var outline_A = try glyph_A.decode(alloc);
    defer outline_A.deinit(alloc);
    try testing.expectEqual(@as(usize, @intCast(glyph_A.header.numberOfContours)), outline_A.contours.len);
    try testing.expect(outline_A.points.len > 0);

    // Glyph "Ĩ" is at index 265.
    const len_Itilde, const glyph_Itilde = try getGlyph(font, 265);
    try testing.expect(glyph_Itilde.entryType() == .simple);
    try testing.expect(len_Itilde >= try glyph_Itilde.size());
}

test "glyf: reject glyphs with instructions and composite glyphs" {
    // lib-vt source archives intentionally exclude full Termi font fixtures.
    if (comptime @import("terminal_options").artifact == .lib) return error.SkipZigTest;

    const testing = std.testing;
    const alloc = testing.allocator;
    const test_font = @import("../embedded.zig").jetbrains_mono;

    const font = try sfnt.SFNT.init(test_font, alloc);
    defer font.deinit(alloc);

    const len_notdef, const glyph_notdef = try getGlyph(font, 0);
    try testing.expectEqual(100, len_notdef);
    try testing.expect(glyph_notdef.entryType() == .simple);
    try testing.expectError(
        Glyf.Entry.SizeError.InstructionsNotSupported,
        glyph_notdef.size(),
    );
    try testing.expectError(
        Glyf.Entry.DecodeError.InstructionsNotSupported,
        glyph_notdef.decode(alloc),
    );

    // Glyph "Á" is at index 2.
    const len_Aacute, const glyph_Aacute = try getGlyph(font, 2);
    try testing.expectEqual(24, len_Aacute);
    try testing.expect(glyph_Aacute.entryType() == .composite);
    try testing.expectError(
        Glyf.Entry.SizeError.CompositeNotSupported,
        glyph_Aacute.size(),
    );
    try testing.expectError(
        Glyf.Entry.DecodeError.CompositeNotSupported,
        glyph_Aacute.decode(alloc),
    );
}

test "glyf: reject truncated" {
    // lib-vt source archives intentionally exclude full Termi font fixtures.
    if (comptime @import("terminal_options").artifact == .lib) return error.SkipZigTest;

    const testing = std.testing;
    const alloc = testing.allocator;
    // Cozette because it doesn't have any hinting.
    const test_font = @import("../embedded.zig").cozette;

    const font = try sfnt.SFNT.init(test_font, alloc);
    defer font.deinit(alloc);

    _, var glyph_nul = try getGlyph(font, 1);
    try testing.expect(glyph_nul.entryType() == .simple);
    // Mess with the entry's data slice, truncating
    // it before the full length (which is 228 bytes).
    glyph_nul.data = glyph_nul.data[0 .. 227 - @sizeOf(Glyf.Entry.Header)];
    try testing.expectError(Glyf.Entry.SizeError.EndOfStream, glyph_nul.size());
    try testing.expectError(Glyf.Entry.DecodeError.EndOfStream, glyph_nul.decode(alloc));
}

test "glyf: reject endpoints out of order" {
    // lib-vt source archives intentionally exclude full Termi font fixtures.
    if (comptime @import("terminal_options").artifact == .lib) return error.SkipZigTest;

    const testing = std.testing;
    const alloc = testing.allocator;
    // Cozette because it doesn't have any hinting.
    //
    // Also we copy it with the allocator so we can mess with it.
    const test_font = try alloc.dupe(u8, @import("../embedded.zig").cozette[0..]);
    defer alloc.free(test_font);

    const font = try sfnt.SFNT.init(test_font, alloc);
    defer font.deinit(alloc);

    _, var glyph_nul = try getGlyph(font, 1);
    try testing.expect(glyph_nul.entryType() == .simple);
    // Mess with the entry's data, insert a 0 in the middle of the endpoints.
    //
    // Because we know the underlying data is something we
    // copied, we can just const cast it back to mutable lol.
    std.mem.bytesAsSlice(u16, @as([]u8, @constCast(glyph_nul.data)))[3] = 0;
    try testing.expectError(Glyf.Entry.SizeError.EndPointsOutOfOrder, glyph_nul.size());
    try testing.expectError(
        Glyf.Entry.DecodeError.EndPointsOutOfOrder,
        glyph_nul.decode(alloc),
    );
}

test "glyf: reject too many points" {
    // lib-vt source archives intentionally exclude full Termi font fixtures.
    if (comptime @import("terminal_options").artifact == .lib) return error.SkipZigTest;

    const testing = std.testing;
    const alloc = testing.allocator;
    // Cozette because it doesn't have any hinting.
    //
    // Also we copy it with the allocator so we can mess with it.
    const test_font = try alloc.dupe(u8, @import("../embedded.zig").cozette[0..]);
    defer alloc.free(test_font);

    const font = try sfnt.SFNT.init(test_font, alloc);
    defer font.deinit(alloc);

    _, var glyph_nul = try getGlyph(font, 1);
    try testing.expect(glyph_nul.entryType() == .simple);
    // Mess with the entry's data, make the final two bytes of the flags
    // array be a large number repeat to exceed the correct points count.
    //
    // Because we know the underlying data is something we
    // copied, we can just const cast it back to mutable lol.
    @as([]u8, @constCast(glyph_nul.data))[107] |= 0x08;
    @as([]u8, @constCast(glyph_nul.data))[108] = 0xFF;
    try testing.expectError(Glyf.Entry.SizeError.TooManyPoints, glyph_nul.size());
    try testing.expectError(Glyf.Entry.DecodeError.TooManyPoints, glyph_nul.decode(alloc));
}
