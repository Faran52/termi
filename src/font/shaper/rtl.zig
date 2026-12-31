//! Places the glyphs of a right-to-left run into cells.
//!
//! A shaper returns such a run in display order: the leftmost glyph, which is
//! the last letter, comes first. The renderer walks a row in logical order and
//! draws each cell in its display column. So this returns cells in logical
//! order, with offsets relative to the display column.
//!
//! Arabic letters join, but few fonts have letters exactly as wide as a cell.
//! Snapping each letter to its cell would tear words apart, so a word keeps
//! its natural shape and the space left over is spread between its letters.
//! The font's tatweel (U+0640, a plain piece of the joining line) fills the
//! joins. Some fonts have a tatweel that is too wide for that. There the
//! letters are about as wide as a cell, so they are snapped after all.

const std = @import("std");
const Allocator = std.mem.Allocator;
const unicode = @import("../../unicode/main.zig");
const Cell = @import("../shape.zig").Cell;

pub const tatweel_codepoint = 0x0640;

/// A shaped glyph. Positions are in pixels from the left end of the run.
pub const Glyph = struct {
    index: u32,
    x: f64,
    y: f64 = 0,
    advance: f64,

    /// The column in the run, in logical order.
    cluster: u32,
};

pub const Tatweel = struct {
    index: u32,
    advance: f64,
};

pub const Options = struct {
    /// The number of columns of the run.
    columns: u32,
    cell_width: f64,

    /// Null if the font has none. Joins may then show gaps.
    tatweel: ?Tatweel = null,
};

/// The part of a joining line that sticks out into the letters around it may
/// be up to this fraction of a cell, on both sides together.
const max_overlap = 1.0 / 3.0;

/// Fewer spare pixels per cell than this need no filling.
const min_spare = 0.5;

/// Replace `out` with the cells for `glyphs`, sorted by column. `codepoints`
/// is a slice of structs with a `codepoint` and a `cluster`; zero codepoints
/// are padding.
pub fn place(
    alloc: Allocator,
    out: *std.ArrayListUnmanaged(Cell),
    arena: Allocator,
    codepoints: anytype,
    glyphs: []const Glyph,
    opts: Options,
) Allocator.Error!void {
    out.clearRetainingCapacity();
    if (glyphs.len == 0 or opts.columns == 0) return;

    const columns = try arena.alloc(Column, opts.columns);
    @memset(columns, .{});
    for (codepoints) |entry| {
        if (entry.codepoint == 0) continue;
        const column = &columns[entry.cluster];
        if (column.cp == 0) column.cp = @intCast(entry.codepoint);
        if (entry.codepoint == 0x200C) column.non_joiner = true;
    }

    // The widest glyph of a column is its letter, the others are marks.
    for (glyphs) |glyph| {
        const column = &columns[glyph.cluster];
        if (glyph.advance <= column.advance) continue;
        column.advance = glyph.advance;
        column.left = glyph.x;
    }

    // A column without a letter of its own belongs to the one before: it is
    // a part of a ligature, or the second half of a wide character.
    var units: std.ArrayList(Unit) = try .initCapacity(arena, columns.len);
    const unit_of = try arena.alloc(usize, columns.len);
    for (columns, 0..) |*column, i| {
        if (i == 0 or column.advance > 0) {
            units.appendAssumeCapacity(.{
                .column = @intCast(i),
                .cp = column.cp,
                .left = column.left,
                .advance = column.advance,
            });
        } else {
            units.items[units.items.len - 1].span += 1;
        }
        unit_of[i] = units.items.len - 1;
    }
    for (units.items, 0..) |*unit, i| {
        if (i + 1 == units.items.len) break;
        unit.joins_next = joins(
            columns[unit.column..][0..unit.span],
            units.items[i + 1].cp,
        );
    }

    var placer: Placer = .{
        .arena = arena,
        .units = units.items,
        .opts = opts,
    };
    try placer.run();

    try out.ensureTotalCapacity(alloc, glyphs.len + placer.lines.items.len);
    for (glyphs) |glyph| {
        const unit = &units.items[unit_of[glyph.cluster]];
        out.appendAssumeCapacity(.{
            .x = unit.column,
            .x_offset = offset(columns, unit, glyph.x + unit.shift, opts),
            .y_offset = @intFromFloat(@round(glyph.y)),
            .glyph_index = glyph.index,
        });
    }
    for (placer.lines.items) |line| {
        const unit = &units.items[line.unit];
        out.appendAssumeCapacity(.{
            .x = unit.column,
            .x_offset = offset(columns, unit, line.x, opts),
            .glyph_index = opts.tatweel.?.index,
        });
    }

    // This keeps the order of the glyphs in a cell.
    std.mem.sort(Cell, out.items, {}, struct {
        fn lessThan(_: void, a: Cell, b: Cell) bool {
            return a.x < b.x;
        }
    }.lessThan);
}

const Column = struct {
    /// Zero for the second half of a wide character.
    cp: u21 = 0,
    non_joiner: bool = false,
    left: f64 = 0,
    advance: f64 = 0,
};

/// A letter or a ligature.
const Unit = struct {
    column: u16,
    span: u16 = 1,
    cp: u21,
    left: f64,
    advance: f64,
    joins_next: bool = false,

    /// How far the glyphs move from where the shaper put them.
    shift: f64 = 0,
};

/// One tatweel, drawn as part of a unit.
const Line = struct {
    unit: usize,
    x: f64,
};

const Placer = struct {
    arena: Allocator,
    units: []Unit,
    opts: Options,
    lines: std.ArrayListUnmanaged(Line) = .empty,

    fn run(self: *Placer) Allocator.Error!void {
        var i: usize = 0;
        while (i < self.units.len) {
            if (!isJoiningLetter(self.units[i].cp)) {
                self.snap(&self.units[i]);
                i += 1;
                continue;
            }

            const start = i;
            while (i < self.units.len and isJoiningLetter(self.units[i].cp)) i += 1;
            try self.placeWord(start, i);
        }
    }

    /// Place the Arabic letters from `start` up to but not including `end`.
    fn placeWord(self: *Placer, start: usize, end: usize) Allocator.Error!void {
        const word = self.units[start..end];

        var span: f64 = 0;
        var left = word[0].left;
        var right = word[0].left + word[0].advance;
        for (word) |unit| {
            span += @floatFromInt(unit.span);
            left = @min(left, unit.left);
            right = @max(right, unit.left + unit.advance);
        }

        // Negative if the letters are too wide for their cells.
        const spare = (span * self.opts.cell_width - (right - left)) / span;

        const filled = if (self.opts.tatweel) |tatweel| self.fits(tatweel, spare) else false;
        if (self.opts.tatweel != null and !filled and spare > min_spare) {
            for (word, start..) |*unit, i| {
                self.snap(unit);
                if (i == start or !self.units[i - 1].joins_next) continue;

                // The line up to the letter on the right.
                const edge = unit.left + unit.shift + unit.advance;
                const gap = self.rightEdge(unit) - edge;
                if (unit.span > 1 and self.fits(self.opts.tatweel.?, gap)) {
                    try self.fill(i, edge, gap);
                }
            }
            return;
        }

        var shift = self.rightEdge(&word[0]) - right;
        for (word, start..) |*unit, i| {
            const half = spare * @as(f64, @floatFromInt(unit.span)) / 2;
            shift -= half;
            unit.shift = shift;
            shift -= half;

            if (!filled or !unit.joins_next or i + 1 == end) continue;
            const next_span: f64 = @floatFromInt(self.units[i + 1].span);
            const gap = half + spare * next_span / 2;
            try self.fill(i, unit.left + unit.shift - gap, gap);
        }
    }

    /// Put a unit into its own cells: a letter in the middle, a ligature and
    /// everything else at the left.
    fn snap(self: *const Placer, unit: *Unit) void {
        const width = @as(f64, @floatFromInt(unit.span)) * self.opts.cell_width;
        var x = self.rightEdge(unit) - width;
        if (unit.span == 1 and unit.advance > 0 and isLetter(unit.cp)) {
            x += (width - unit.advance) / 2;
        }
        unit.shift = x - unit.left;
    }

    /// Where the right end of the unit's cells is.
    fn rightEdge(self: *const Placer, unit: *const Unit) f64 {
        const columns: f64 = @floatFromInt(self.opts.columns - unit.column);
        return columns * self.opts.cell_width;
    }

    /// Whether a tatweel can fill a gap without covering the letters.
    fn fits(self: *const Placer, tatweel: Tatweel, gap: f64) bool {
        return gap > 0 and
            tatweel.advance - gap <= self.opts.cell_width * max_overlap;
    }

    /// Draw a joining line of the width `gap` from `x`.
    fn fill(self: *Placer, unit: usize, x: f64, gap: f64) Allocator.Error!void {
        const width = self.opts.tatweel.?.advance;

        // Allow for a tiny gap at the ends rather than add one more piece.
        const count: usize = @intFromFloat(@max(1, @ceil(gap / width - 0.05)));
        if (count == 1) {
            try self.lines.append(self.arena, .{
                .unit = unit,
                .x = x + (gap - width) / 2,
            });
            return;
        }

        const step = (gap - width) / @as(f64, @floatFromInt(count - 1));
        for (0..count) |i| try self.lines.append(self.arena, .{
            .unit = unit,
            .x = x + step * @as(f64, @floatFromInt(i)),
        });
    }
};

/// The distance of `x` from the display column that the renderer draws the
/// unit in.
fn offset(columns: []const Column, unit: *const Unit, x: f64, opts: Options) i16 {
    // A wide character is drawn from the left one of its two columns.
    const next = unit.column + 1;
    const is_wide = next < columns.len and columns[next].cp == 0;
    const width: usize = if (is_wide) 2 else 1;
    const display: f64 = @floatFromInt(columns.len - unit.column - width);
    return @intFromFloat(@round(x - display * opts.cell_width));
}

/// Whether the letters in `columns`, one unit, connect to the letter `next`.
fn joins(columns: []const Column, next: u21) bool {
    var i = columns.len;
    while (i > 0) {
        i -= 1;
        const column = columns[i];
        if (column.cp == 0) continue;
        if (column.non_joiner) return false;
        switch (unicode.bidi.joiningType(column.cp)) {
            .transparent => continue,
            .dual_joining, .left_joining, .join_causing => break,
            else => return false,
        }
    } else return false;

    return switch (unicode.bidi.joiningType(next)) {
        .dual_joining, .right_joining, .join_causing => true,
        else => false,
    };
}

fn isJoiningLetter(cp: u21) bool {
    return switch (unicode.bidi.joiningType(cp)) {
        .dual_joining, .right_joining, .left_joining, .join_causing => true,
        else => false,
    };
}

fn isLetter(cp: u21) bool {
    return switch (unicode.bidi.class(cp)) {
        .right_to_left, .right_to_left_arabic => true,
        else => false,
    };
}

const TestCodepoint = struct { codepoint: u32, cluster: u32 };

/// Place `cps`, one per column, with cells of 10 pixels. The advances are in
/// logical order; a zero makes the letter a part of the one before.
fn testPlace(
    arena: Allocator,
    cps: []const u21,
    advances: []const f64,
    tatweel: ?f64,
) ![]const Cell {
    var codepoints: std.ArrayList(TestCodepoint) = .empty;
    for (cps, 0..) |cp, i| try codepoints.append(arena, .{
        .codepoint = cp,
        .cluster = @intCast(i),
    });

    var glyphs: std.ArrayList(Glyph) = .empty;
    var x: f64 = 0;
    var i = advances.len;
    while (i > 0) {
        i -= 1;
        if (advances[i] == 0) continue;
        try glyphs.append(arena, .{
            .index = @intCast(i + 1),
            .x = x,
            .advance = advances[i],
            .cluster = @intCast(i),
        });
        x += advances[i];
    }

    var out: std.ArrayListUnmanaged(Cell) = .empty;
    try place(arena, &out, arena, codepoints.items, glyphs.items, .{
        .columns = @intCast(cps.len),
        .cell_width = 10,
        .tatweel = if (tatweel) |advance| .{ .index = 99, .advance = advance } else null,
    });
    return out.items;
}

fn expectCells(expected: []const [3]i32, actual: []const Cell) !void {
    const testing = std.testing;
    try testing.expectEqual(expected.len, actual.len);
    for (expected, actual) |e, cell| {
        try testing.expectEqual(e, [3]i32{
            cell.x,
            cell.x_offset,
            @intCast(cell.glyph_index),
        });
    }
}

test "rtl: letters as wide as a cell stay in their cells" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();

    // meem, hah, beh
    try expectCells(&.{
        .{ 0, 0, 1 },
        .{ 1, 0, 2 },
        .{ 2, 0, 3 },
    }, try testPlace(arena.allocator(), &.{ 0x645, 0x62D, 0x628 }, &.{ 10, 10, 10 }, 10));
}

test "rtl: joins of narrow letters are filled" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();

    // Each letter is in the middle of its cell, with a line of 4 pixels
    // between them. It belongs to the letter on its right.
    try expectCells(&.{
        .{ 0, 2, 1 },
        .{ 0, -2, 99 },
        .{ 1, 2, 2 },
        .{ 1, -2, 99 },
        .{ 2, 2, 3 },
    }, try testPlace(arena.allocator(), &.{ 0x645, 0x62D, 0x628 }, &.{ 6, 6, 6 }, 4));

    // Two pieces if one is too short.
    try expectCells(&.{
        .{ 0, 3, 1 },
        .{ 0, -3, 99 },
        .{ 0, 0, 99 },
        .{ 1, 3, 2 },
    }, try testPlace(arena.allocator(), &.{ 0x645, 0x62D }, &.{ 4, 4 }, 3));
}

test "rtl: only letters that join are connected" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();

    // Alef does not join the letter after it.
    try expectCells(&.{
        .{ 0, 2, 1 },
        .{ 1, 2, 2 },
    }, try testPlace(arena.allocator(), &.{ 0x627, 0x628 }, &.{ 6, 6 }, 4));

    // Hebrew letters never join. They are in the middle of their cells.
    try expectCells(&.{
        .{ 0, 2, 1 },
        .{ 1, 1, 2 },
    }, try testPlace(arena.allocator(), &.{ 0x5E9, 0x5DC }, &.{ 6, 8 }, 4));
}

test "rtl: ligature of two cells" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();

    // seen, lam and alef, meem. The tatweel is as wide as a cell, so the
    // letters stay in their cells and it fills the right one of lam-alef.
    try expectCells(&.{
        .{ 0, 0, 1 },
        .{ 1, -10, 2 },
        .{ 1, 0, 99 },
        .{ 3, 0, 4 },
    }, try testPlace(
        arena.allocator(),
        &.{ 0x633, 0x644, 0x627, 0x645 },
        &.{ 10, 10, 0, 10 },
        10,
    ));
}

test "rtl: letters wider than their cells move closer together" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();

    try expectCells(&.{
        .{ 0, -1, 1 },
        .{ 1, -1, 2 },
    }, try testPlace(arena.allocator(), &.{ 0x645, 0x62D }, &.{ 12, 12 }, 4));
}

test "rtl: non-joiner and missing tatweel" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const alloc = arena.allocator();

    try expectCells(&.{
        .{ 0, 2, 1 },
        .{ 1, 2, 2 },
    }, try testPlace(alloc, &.{ 0x645, 0x62D }, &.{ 6, 6 }, null));

    try std.testing.expect(joins(&.{.{ .cp = 0x645 }}, 0x62D));
    try std.testing.expect(!joins(&.{.{ .cp = 0x645, .non_joiner = true }}, 0x62D));
}

test "rtl: wide character is drawn from its left column" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const alloc = arena.allocator();

    var out: std.ArrayListUnmanaged(Cell) = .empty;
    try place(alloc, &out, alloc, @as([]const TestCodepoint, &.{
        .{ .codepoint = 0x1F600, .cluster = 0 },
        .{ .codepoint = 0, .cluster = 0 },
        .{ .codepoint = '!', .cluster = 2 },
    }), &.{
        .{ .index = 2, .x = 0, .advance = 10, .cluster = 2 },
        .{ .index = 1, .x = 10, .advance = 20, .cluster = 0 },
    }, .{ .columns = 3, .cell_width = 10 });
    try expectCells(&.{ .{ 0, 0, 1 }, .{ 2, 0, 2 } }, out.items);
}
