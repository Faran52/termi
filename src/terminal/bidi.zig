//! Right-to-left text (Arabic, Hebrew and others). The grid always holds text
//! in the order it was written. This file works out which column each cell of
//! a row is drawn in, following the Unicode Bidirectional Algorithm (UAX #9).
//!
//! A row in a terminal is not a paragraph, so these rules come on top:
//!
//! - Box drawing characters, `|`, private use icons and gaps of two or more
//!   blanks split a row into segments, each ordered on its own. They never
//!   move, so boxes, tables and prompts keep their shape.
//! - The first strong character of a segment sets its direction. The text
//!   stays at its columns: it is never aligned to the right edge.
//! - Neutral characters before the first right-to-left letter (a prompt, a
//!   bullet, a diff marker) stay on the left.
//! - A path keeps its leading and trailing slash, an option its dashes.
//!
//! Explicit directional formatting characters are ignored.

const std = @import("std");
const Allocator = std.mem.Allocator;
const assert = @import("../quirks.zig").inlineAssert;
const unicode = @import("../unicode/main.zig");
const Cell = @import("page.zig").Cell;
const Column = @import("size.zig").CellCountInt;
const Class = unicode.bidi.Class;

/// This many blanks in a row separate two segments.
const min_gap = 2;

/// UAX #9 pairs brackets with a stack of this size (BD16).
const max_open_brackets = 63;

/// The order of one row. Reuse one value for many rows: it keeps its memory.
pub const Row = struct {
    /// If false, every row counts as one without right-to-left text.
    enabled: bool = true,

    /// The embedding level per column; odd levels read right to left.
    /// Empty if the row has no right-to-left text.
    levels: std.ArrayList(u8) = .empty,
    visual_columns: std.ArrayList(Column) = .empty,
    logical_columns: std.ArrayList(Column) = .empty,

    // Scratch memory for the segment being ordered.
    units: std.ArrayList(Unit) = .empty,
    order: std.ArrayList(Column) = .empty,

    pub fn deinit(self: *Row, alloc: Allocator) void {
        self.levels.deinit(alloc);
        self.visual_columns.deinit(alloc);
        self.logical_columns.deinit(alloc);
        self.units.deinit(alloc);
        self.order.deinit(alloc);
    }

    /// Work out the order of a row. On error, the row counts as one without
    /// right-to-left text.
    pub fn update(
        self: *Row,
        alloc: Allocator,
        cells: []const Cell,
    ) Allocator.Error!void {
        self.levels.clearRetainingCapacity();
        self.visual_columns.clearRetainingCapacity();
        self.logical_columns.clearRetainingCapacity();

        if (!self.enabled) return;
        for (cells) |*cell| {
            if (mayBeRtl(cell.codepoint())) break;
        } else return;

        try self.levels.ensureTotalCapacity(alloc, cells.len);
        try self.visual_columns.ensureTotalCapacity(alloc, cells.len);
        try self.logical_columns.ensureTotalCapacity(alloc, cells.len);
        try self.units.ensureTotalCapacity(alloc, cells.len);
        try self.order.ensureTotalCapacity(alloc, cells.len);

        for (0..cells.len) |x| {
            self.levels.appendAssumeCapacity(0);
            self.visual_columns.appendAssumeCapacity(@intCast(x));
            self.logical_columns.appendAssumeCapacity(@intCast(x));
        }

        var start: usize = 0;
        while (start < cells.len) {
            if (isBlank(&cells[start]) or isSeparator(&cells[start])) {
                start += 1;
                continue;
            }

            const end = segmentEnd(cells, start);
            self.orderSegment(cells, start, end);
            start = end;
        }
    }

    /// The column that the cell at logical column `x` is drawn in.
    pub fn visual(self: *const Row, x: usize) Column {
        if (x >= self.visual_columns.items.len) return @intCast(x);
        return self.visual_columns.items[x];
    }

    /// The logical column of the cell that is drawn in column `x`.
    pub fn logical(self: *const Row, x: usize) Column {
        if (x >= self.logical_columns.items.len) return @intCast(x);
        return self.logical_columns.items[x];
    }

    /// Order the cells from `start` up to but not including `end`.
    fn orderSegment(self: *Row, cells: []const Cell, start: usize, end: usize) void {
        self.units.clearRetainingCapacity();
        for (cells[start..end], start..) |*cell, x| {
            if (cell.wide == .spacer_tail and self.units.items.len > 0) {
                self.units.items[self.units.items.len - 1].width += 1;
                continue;
            }

            const cp = cell.codepoint();
            self.units.appendAssumeCapacity(.{
                .column = @intCast(x),
                .cp = cp,
                .class = if (cp == 0) .whitespace else simplify(unicode.bidi.class(cp)),
            });
        }

        const all = self.units.items;
        for (all) |unit| {
            if (isRtlLetter(unit.class)) break;
        } else return;

        const first_strong = for (all, 0..) |unit, i| {
            if (unit.class == .left_to_right or isRtlLetter(unit.class)) break i;
        } else unreachable;

        const base: u1 = @intFromBool(all[first_strong].class != .left_to_right);
        const prefix = if (base == 1) prefixLen(all) else 0;
        const text = all[prefix..];
        if (base == 1) keepPathsTogether(text);
        resolveWeak(text, base);
        resolveBrackets(text, base);
        resolveNeutrals(text, base);

        for (text) |unit| {
            const level = unit.level(base);
            for (0..unit.width) |i| self.levels.items[unit.column + i] = level;
        }

        // Rule L2. Levels are at most 2, so two rounds are enough.
        self.order.clearRetainingCapacity();
        for (0..text.len) |i| self.order.appendAssumeCapacity(@intCast(i));
        for ([_]u8{ 2, 1 }) |level| {
            var i: usize = 0;
            while (i < text.len) {
                const from = i;
                while (i < text.len and text[i].level(base) >= level) i += 1;
                std.mem.reverse(Column, self.order.items[from..i]);
                if (i == from) i += 1;
            }
        }

        var x: Column = text[0].column;
        for (self.order.items) |i| {
            const unit = text[i];
            for (0..unit.width) |offset| {
                const from: Column = @intCast(unit.column + offset);
                self.visual_columns.items[from] = x;
                self.logical_columns.items[x] = from;
                x += 1;
            }
        }
        assert(x == end);
    }
};

/// A character with the columns it takes.
const Unit = struct {
    column: Column,
    width: Column = 1,
    cp: u21,
    class: Class,

    /// For an opening bracket, the index of the unit that closes it.
    /// Zero if there is none.
    closed_by: Column = 0,

    /// Rules I1 and I2, once the class is resolved.
    fn level(self: Unit, base: u1) u8 {
        return switch (self.class) {
            .right_to_left => 1,
            .european_number, .arabic_number => 2,
            else => if (base == 1) 2 else 0,
        };
    }
};

/// Quick check that covers every right-to-left letter, and some other
/// characters that `Row.update` then leaves alone.
fn mayBeRtl(cp: u21) bool {
    if (cp < 0x0590) return false;
    return switch (cp) {
        0x0590...0x08FF,
        0xFB1D...0xFDFF,
        0xFE70...0xFEFF,
        0x10800...0x10FFF,
        0x1E800...0x1EFFF,
        => true,
        else => false,
    };
}

fn isRtlLetter(class: Class) bool {
    return class == .right_to_left or class == .right_to_left_arabic;
}

fn isBlank(cell: *const Cell) bool {
    const cp = cell.codepoint();
    return cell.wide != .spacer_tail and (cp == 0 or cp == ' ');
}

/// Characters that lines and boxes are drawn with, and icons.
fn isSeparator(cell: *const Cell) bool {
    return switch (cell.codepoint()) {
        '|',
        0x2500...0x259F, // box drawing, block elements
        0x2800...0x28FF, // braille, used for graphs and spinners
        0xE000...0xF8FF, // private use
        0x1FB00...0x1FBFF, // symbols for legacy computing
        0xF0000...0x10FFFF, // private use
        => true,
        else => false,
    };
}

/// The end of the segment that starts at `start`, without trailing blanks.
fn segmentEnd(cells: []const Cell, start: usize) usize {
    var end = start + 1;
    for (cells[end..], end..) |*cell, x| {
        if (isSeparator(cell)) break;
        if (isBlank(cell)) {
            if (x + 1 - end >= min_gap) break;
            continue;
        }
        end = x + 1;
    }
    return end;
}

/// Reduce the classes to those that the rules below handle.
fn simplify(class: Class) Class {
    return switch (class) {
        .left_to_right,
        .right_to_left,
        .right_to_left_arabic,
        .european_number,
        .european_number_separator,
        .european_number_terminator,
        .arabic_number,
        .common_number_separator,
        .nonspacing_mark,
        .whitespace,
        => class,

        .paragraph_separator, .segment_separator => .whitespace,
        else => .other_neutrals,
    };
}

/// The number of units at the start of right-to-left text that stay on the
/// left. A bracket or quote that is still open belongs to the text, and so
/// does a sign or separator attached to a number.
fn prefixLen(units: []const Unit) usize {
    var bracket: ?usize = null;
    var depth: usize = 0;
    var quote: ?usize = null;

    var len: usize = 0;
    while (len < units.len) : (len += 1) {
        const unit = units[len];
        switch (unit.class) {
            .european_number, .arabic_number => {
                while (len > 0 and units[len - 1].class != .whitespace) len -= 1;
                break;
            },
            .left_to_right,
            .right_to_left,
            .right_to_left_arabic,
            .nonspacing_mark,
            => break,
            else => {},
        }

        switch (unit.cp) {
            '(', '[', '{', '<', 0xAB, 0x2018, 0x201C => {
                // A lone `<` or `>` is a marker, not a bracket.
                if (unit.cp == '<' and !touchesText(units, len)) continue;
                if (depth == 0) bracket = len;
                depth += 1;
            },
            ')', ']', '}', '>', 0xBB, 0x2019, 0x201D => if (depth > 0) {
                depth -= 1;
                if (depth == 0) bracket = null;
            },
            '"', '\'', '`' => quote = if (quote == null) len else null,
            else => {},
        }
    }

    return @min(len, bracket orelse len, quote orelse len);
}

fn touchesText(units: []const Unit, i: usize) bool {
    return i + 1 < units.len and units[i + 1].class != .whitespace;
}

/// In right-to-left text, a leading `/`, `~/`, `./` or `--` and a trailing
/// `/` would move to the other side of the left-to-right word they belong to.
fn keepPathsTogether(units: []Unit) void {
    var i: usize = 0;
    while (i < units.len) : (i += 1) {
        if (i > 0 and units[i].cp == '/' and units[i - 1].class == .left_to_right) {
            units[i].class = .left_to_right;
            continue;
        }

        const starts_word = i == 0 or
            units[i - 1].class == .whitespace or
            closingBracket(units[i - 1].cp) != null;
        if (!starts_word) continue;

        var end = i;
        while (end < units.len) : (end += 1) switch (units[end].cp) {
            '/', '~', '.', '-', '$', '@', '#' => {},
            else => break,
        };
        if (end == units.len or units[end].class != .left_to_right) continue;
        for (units[i..end]) |*unit| unit.class = .left_to_right;
    }
}

/// Rules W1 to W7.
fn resolveWeak(units: []Unit, base: u1) void {
    const start: Class = directionClass(base);

    // W1
    var previous = start;
    for (units) |*unit| {
        if (unit.class == .nonspacing_mark) unit.class = previous;
        previous = unit.class;
    }

    // W2, W3
    var strong = start;
    for (units) |*unit| switch (unit.class) {
        .left_to_right, .right_to_left => strong = unit.class,
        .right_to_left_arabic => {
            strong = .right_to_left_arabic;
            unit.class = .right_to_left;
        },
        .european_number => if (strong == .right_to_left_arabic) {
            unit.class = .arabic_number;
        },
        else => {},
    };

    // W4
    for (units, 0..) |*unit, i| {
        if (i == 0 or i + 1 == units.len) continue;
        const before = units[i - 1].class;
        if (before != units[i + 1].class) continue;
        switch (unit.class) {
            .european_number_separator => if (before == .european_number) {
                unit.class = before;
            },
            .common_number_separator => if (before == .european_number or
                before == .arabic_number)
            {
                unit.class = before;
            },
            else => {},
        }
    }

    // W5, W6
    var i: usize = 0;
    while (i < units.len) {
        const from = i;
        while (i < units.len and units[i].class == .european_number_terminator) i += 1;
        if (i == from) {
            i += 1;
            continue;
        }

        const in_number = (from > 0 and units[from - 1].class == .european_number) or
            (i < units.len and units[i].class == .european_number);
        for (units[from..i]) |*unit| {
            unit.class = if (in_number) .european_number else .other_neutrals;
        }
    }

    // W6, W7
    strong = start;
    for (units) |*unit| switch (unit.class) {
        .european_number_separator, .common_number_separator => unit.class = .other_neutrals,
        .left_to_right, .right_to_left => strong = unit.class,
        .european_number => if (strong == .left_to_right) {
            unit.class = .left_to_right;
        },
        else => {},
    };
}

/// Rule N0, for ASCII brackets. Others are ordinary neutrals.
fn resolveBrackets(units: []Unit, base: u1) void {
    var open: [max_open_brackets]usize = undefined;
    var depth: usize = 0;
    for (units, 0..) |unit, i| {
        if (unit.class != .other_neutrals) continue;
        if (closingBracket(unit.cp) != null) {
            if (depth == open.len) return;
            open[depth] = i;
            depth += 1;
            continue;
        }

        var match = depth;
        while (match > 0) {
            match -= 1;
            if (closingBracket(units[open[match]].cp) != unit.cp) continue;
            units[open[match]].closed_by = @intCast(i);
            depth = match;
            break;
        }
    }

    for (units, 0..) |unit, i| {
        const close = unit.closed_by;
        if (close == 0) continue;

        var opposite = false;
        const inside: ?u1 = for (units[i + 1 .. close]) |inner| {
            const inner_direction = direction(inner.class) orelse continue;
            if (inner_direction == base) break base;
            opposite = true;
        } else null;

        const resolved = inside orelse resolved: {
            if (!opposite) continue;
            var before = i;
            while (before > 0) {
                before -= 1;
                break :resolved direction(units[before].class) orelse continue;
            }
            break :resolved base;
        };
        units[i].class = directionClass(resolved);
        units[close].class = directionClass(resolved);
    }
}

/// Rules N1 and N2.
fn resolveNeutrals(units: []Unit, base: u1) void {
    var before = base;
    var i: usize = 0;
    while (i < units.len) {
        if (direction(units[i].class)) |found| {
            before = found;
            i += 1;
            continue;
        }

        const from = i;
        const after = while (i < units.len) : (i += 1) {
            if (direction(units[i].class)) |found| break found;
        } else base;
        const resolved = if (before == after) before else base;
        for (units[from..i]) |*unit| unit.class = directionClass(resolved);
    }
}

/// The direction a resolved class has for the neutrals next to it: 1 for
/// right to left, which includes numbers.
fn direction(class: Class) ?u1 {
    return switch (class) {
        .left_to_right => 0,
        .right_to_left, .european_number, .arabic_number => 1,
        else => null,
    };
}

fn directionClass(value: u1) Class {
    return if (value == 1) .right_to_left else .left_to_right;
}

/// The bracket that closes `cp`, or null if `cp` opens nothing.
fn closingBracket(cp: u21) ?u21 {
    return switch (cp) {
        '(' => ')',
        '[' => ']',
        '{' => '}',
        else => null,
    };
}

/// Check the order in which a row is drawn, trailing blanks left out.
/// Brackets are not mirrored here: the shaper does that.
fn testOrder(input: []const u8, expected: []const u8) !void {
    const testing = std.testing;
    const alloc = testing.allocator;

    var cells: std.ArrayList(Cell) = .empty;
    defer cells.deinit(alloc);
    var it = (try std.unicode.Utf8View.init(input)).iterator();
    while (it.nextCodepoint()) |cp| {
        const wide = unicode.codepointWidth(cp) == 2;
        var cell: Cell = .init(cp);
        if (wide) cell.wide = .wide;
        try cells.append(alloc, cell);
        if (!wide) continue;
        var tail: Cell = .init(0);
        tail.wide = .spacer_tail;
        try cells.append(alloc, tail);
    }

    var row: Row = .{};
    defer row.deinit(alloc);
    try row.update(alloc, cells.items);

    var actual: std.ArrayList(u8) = .empty;
    defer actual.deinit(alloc);
    for (0..cells.items.len) |x| {
        const from = row.logical(x);
        try testing.expectEqual(x, row.visual(from));

        const cell = cells.items[from];
        if (cell.wide == .spacer_tail) {
            try testing.expectEqual(from - 1, row.logical(x - 1));
            continue;
        }
        var buf: [4]u8 = undefined;
        const len = try std.unicode.utf8Encode(cell.codepoint(), &buf);
        try actual.appendSlice(alloc, buf[0..len]);
    }
    try testing.expectEqualStrings(expected, actual.items);
}

test "bidi: no right-to-left text" {
    const testing = std.testing;
    const alloc = testing.allocator;
    var row: Row = .{};
    defer row.deinit(alloc);
    try row.update(alloc, &.{ .init('a'), .init(' '), .init(0x6C34), .init(0x2500) });
    try testing.expectEqual(0, row.levels.items.len);
    try testing.expectEqual(0, row.levels.capacity);
    try testing.expectEqual(3, row.visual(3));
    try testing.expectEqual(3, row.logical(3));
}

test "bidi: turned off" {
    const testing = std.testing;
    const alloc = testing.allocator;
    const cells: []const Cell = &.{ .init(0x5D0), .init(0x5D1), .init(0x5D2) };
    var row: Row = .{};
    defer row.deinit(alloc);
    try row.update(alloc, cells);
    try testing.expectEqual(2, row.visual(0));

    // The order worked out before must not stay behind.
    row.enabled = false;
    try row.update(alloc, cells);
    try testing.expectEqual(0, row.levels.items.len);
    for (0..cells.len) |x| {
        try testing.expectEqual(x, row.visual(x));
        try testing.expectEqual(x, row.logical(x));
    }
}

// The Hebrew letters alef to vav (U+05D0 to U+05D5) and Arabic letters are
// written as escapes, because editors reorder them too.
test "bidi: right-to-left words" {
    try testOrder("\u{5D0}\u{5D1}\u{5D2}", "\u{5D2}\u{5D1}\u{5D0}");
    try testOrder(
        "\u{5D0}\u{5D1} \u{5D2}\u{5D3}.",
        ".\u{5D3}\u{5D2} \u{5D1}\u{5D0}",
    );
    try testOrder("\u{645}\u{631}\u{62D}", "\u{62D}\u{631}\u{645}");
}

test "bidi: right-to-left word in left-to-right text" {
    try testOrder("ab \u{5D0}\u{5D1} cd", "ab \u{5D1}\u{5D0} cd");
    try testOrder(
        "error: \u{5D0} \u{5D1}.",
        "error: \u{5D1} \u{5D0}.",
    );
}

test "bidi: path in right-to-left text" {
    try testOrder(
        "\u{5D0}\u{5D1} src/pay.ts \u{5D2}\u{5D3}",
        "\u{5D3}\u{5D2} src/pay.ts \u{5D1}\u{5D0}",
    );
    try testOrder("\u{5D0} /usr/bin/ \u{5D1}", "\u{5D1} /usr/bin/ \u{5D0}");
    try testOrder("\u{5D0} ~/a --b", "~/a --b \u{5D0}");
}

test "bidi: digits" {
    // After Hebrew, and after Arabic where W2 turns them into Arabic numbers.
    try testOrder("\u{5D0} 123 \u{5D1}", "\u{5D1} 123 \u{5D0}");
    try testOrder("\u{645} 12:30 \u{631}", "\u{631} 12:30 \u{645}");
    try testOrder("\u{645} \u{661}\u{662}", "\u{661}\u{662} \u{645}");
    try testOrder("25 \u{5D0}", "\u{5D0} 25");
    try testOrder("a \u{5D0} 12", "a 12 \u{5D0}");
    try testOrder("a \u{5D0} b 12", "a \u{5D0} b 12");
}

test "bidi: brackets" {
    try testOrder("\u{5D0} (\u{5D1}) \u{5D2}", "\u{5D2} )\u{5D1}( \u{5D0}");
    try testOrder("(\u{5D0}\u{5D1})", ")\u{5D1}\u{5D0}(");
    try testOrder("\u{5D0} (ab)", ")ab( \u{5D0}");
    try testOrder("ab (\u{5D0}) cd", "ab (\u{5D0}) cd");
    try testOrder("ab \u{5D0} (cd)", "ab \u{5D0} (cd)");
}

test "bidi: prefix stays on the left" {
    try testOrder("$ \u{5D0}\u{5D1}", "$ \u{5D1}\u{5D0}");
    try testOrder("> \u{5D0} \u{5D1}", "> \u{5D1} \u{5D0}");
    try testOrder("\u{276F} \u{5D0}\u{5D1}", "\u{276F} \u{5D1}\u{5D0}");
    try testOrder("+\u{5D0}\u{5D1}", "+\u{5D1}\u{5D0}");
    try testOrder("- \"\u{5D0}\u{5D1}\"", "- \"\u{5D1}\u{5D0}\"");
    try testOrder("- -5 \u{5D0}", "- \u{5D0} 5-");
}

test "bidi: boxes and tables" {
    try testOrder(
        "\u{2502} \u{5D0}\u{5D1} \u{2502} \u{5D2}\u{5D3} \u{2502}",
        "\u{2502} \u{5D1}\u{5D0} \u{2502} \u{5D3}\u{5D2} \u{2502}",
    );
    try testOrder("| \u{5D0}\u{5D1} | ab |", "| \u{5D1}\u{5D0} | ab |");
    try testOrder(
        "\u{5D0}\u{5D1}  \u{5D2}\u{5D3}   ab",
        "\u{5D1}\u{5D0}  \u{5D3}\u{5D2}   ab",
    );
}

test "bidi: wide cells keep their spacer" {
    try testOrder("\u{5D0}\u{6C34}\u{706B}\u{5D1}", "\u{5D1}\u{6C34}\u{706B}\u{5D0}");
    try testOrder("\u{5D0} \u{1F600} \u{5D1}", "\u{5D1} \u{1F600} \u{5D0}");
}

test "bidi: levels" {
    const testing = std.testing;
    const alloc = testing.allocator;
    var row: Row = .{};
    defer row.deinit(alloc);
    try row.update(alloc, &.{
        .init('$'),
        .init(' '),
        .init(0x5D0),
        .init(' '),
        .init('a'),
        .init(0),
    });
    try testing.expectEqualSlices(u8, &.{ 0, 0, 1, 1, 2, 0 }, row.levels.items);
}
