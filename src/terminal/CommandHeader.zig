//! The command whose output is at the top of the viewport while scrolled up,
//! for a header that keeps it in view. Needs shell integration's semantic
//! prompt marks.
//!
//! This is asked for on every scroll and while output arrives, so it remembers
//! which rows it already searched and only looks at new ones.
const CommandHeader = @This();

const std = @import("std");
const Allocator = std.mem.Allocator;

const size = @import("size.zig");
const PageList = @import("PageList.zig");
const Pin = PageList.Pin;
const Screen = @import("Screen.zig");
const Terminal = @import("Terminal.zig");

/// The most pages to search each time the lock is taken. A page that is
/// compressed has to be decoded first, which is the slow part.
const pages_per_step = 4;

/// The most steps per update. A search that needs more goes on in the next
/// update, so a very long output can't stall the caller.
const steps_per_update = 8;

/// The most rows of a prompt to look through for its command.
const max_prompt_rows = 64;

/// The rows searched last.
span: ?Span = null,

/// The prompt of the command that is showing, null while hidden.
shown: ?RowRef = null,

pub const Update = union(enum) {
    /// Keep showing what is there, or keep it hidden.
    unchanged,

    hide,

    /// Show this command. The caller owns the text.
    show: [:0]const u8,
};

/// A row that can be kept without tracking it. The serial tells whether it
/// still is the same row.
const RowRef = struct {
    node: *PageList.List.Node,
    serial: u64,
    y: size.CellCountInt,

    fn init(at: Pin) RowRef {
        return .{ .node = at.node, .serial = at.node.serial, .y = at.y };
    }

    fn pin(self: RowRef) Pin {
        return .{ .node = self.node, .y = self.y };
    }

    fn valid(self: RowRef, pages: *const PageList) bool {
        return pages.nodeIsValid(self.node, self.serial);
    }

    fn eql(self: RowRef, other: RowRef) bool {
        return self.node == other.node and
            self.serial == other.serial and
            self.y == other.y;
    }
};

/// Rows without a prompt between them: everything from `high` down to `low` is
/// output of one command.
const Span = struct {
    /// With `.prompt` this is the first row of the prompt, otherwise the
    /// highest row searched.
    high: RowRef,
    low: RowRef,
    end: End,

    const End = enum { searching, prompt, no_prompt };
};

/// Find out what the header should show now. Takes the lock itself, and lets
/// go of it between steps so a long search doesn't hold up output.
pub fn update(
    self: *CommandHeader,
    alloc: Allocator,
    io: std.Io,
    mutex: *std.Io.Mutex,
    terminal: *const Terminal,
    enabled: bool,
) Allocator.Error!Update {
    if (!enabled) return self.hide();
    for (0..steps_per_update) |_| {
        mutex.lockUncancelable(io);
        defer mutex.unlock(io);
        if (try self.step(alloc, terminal.screens.active)) |result| return result;
    }
    return self.hide();
}

fn hide(self: *CommandHeader) Update {
    if (self.shown == null) return .unchanged;
    self.shown = null;
    return .hide;
}

/// One step of an update. Null if the search isn't done yet.
fn step(
    self: *CommandHeader,
    alloc: Allocator,
    screen: *Screen,
) Allocator.Error!?Update {
    const top = outputTop(screen) orelse return self.hide();
    const span = try self.search(alloc, &screen.pages, top);
    switch (span.end) {
        .searching => return null,
        .no_prompt => return self.hide(),
        .prompt => {},
    }

    if (self.shown) |shown| {
        if (shown.eql(span.high)) return .unchanged;
    }
    const text = try commandString(
        alloc,
        screen,
        span.high.pin(),
    ) orelse return self.hide();
    self.shown = span.high;
    return .{ .show = text };
}

/// The first visible row if a header belongs above it. Null at the bottom,
/// which includes the alternate screen because it has no scrollback, and while
/// a prompt is in the rows that the header would cover.
fn outputTop(screen: *const Screen) ?Pin {
    if (!screen.semantic_prompt.seen) return null;
    if (screen.pages.viewport == .active) return null;

    const top = screen.pages.getTopLeft(.viewport);
    if (isPrompt(top)) return null;
    if (top.down(1)) |next| {
        if (isPrompt(next)) return null;
    }
    return top;
}

fn isPrompt(pin: Pin) bool {
    return pin.rowAndCell().row.semantic_prompt != .none;
}

/// Search upwards from `top`, which is not a prompt itself, for the nearest
/// prompt. Stops early at rows that an earlier search covered.
fn search(
    self: *CommandHeader,
    alloc: Allocator,
    pages: *const PageList,
    top: Pin,
) Allocator.Error!Span {
    var span: Span = .{
        .high = .init(top),
        .low = .init(top),
        .end = .searching,
    };

    // Known rows further up, to join when the search gets there.
    var join: ?Span = null;
    if (self.known(pages)) |prior| {
        if (prior.low.pin().before(span.low.pin())) {
            join = prior;
        } else if (!span.low.pin().before(prior.high.pin())) {
            span = prior;
        }
    }

    for (0..pages_per_step) |_| {
        if (span.end != .searching) break;
        const from = span.high.pin().up(1) orelse {
            span.end = .no_prompt;
            break;
        };

        // Reading a compressed page this way leaves it compressed.
        var preserved = try from.node.pagePreservingState(alloc);
        defer preserved.deinit();
        const page = preserved.page();

        var y = from.y;
        while (true) : (y -= 1) {
            if (join) |prior| {
                if (prior.low.node == from.node and prior.low.y == y) {
                    span.high = prior.high;
                    span.end = prior.end;
                    join = null;
                    break;
                }
            }

            const row: Pin = .{ .node = from.node, .y = y };
            if (page.getRow(y).semantic_prompt != .none) {
                span.high = .init(promptStart(row));
                span.end = .prompt;
                break;
            }

            if (y == 0) {
                span.high = .init(row);
                break;
            }
        }
    }

    self.span = span;
    return span;
}

/// The rows searched last, as far as they still are what they were.
fn known(self: *const CommandHeader, pages: *const PageList) ?Span {
    var span = self.span orelse return null;
    if (!span.low.valid(pages)) return null;
    if (span.high.valid(pages)) return span;

    // The scrollback limit removed or moved the oldest rows, which only
    // affects the first page. Search that one again.
    const first = pages.getTopLeft(.screen);
    span.high = .init(if (span.low.node == first.node)
        first
    else
        .{ .node = first.node.next orelse return null });
    span.end = .searching;
    return span;
}

/// The first row of the prompt that `row` is part of.
fn promptStart(row: Pin) Pin {
    var it = row.promptIterator(.left_up, row.up(max_prompt_rows));
    return it.next() orelse row;
}

/// What was typed at the prompt starting at `start`, owned by the caller. Only
/// the first line of a command with several. Null if nothing was typed, or if
/// the shell doesn't mark its input.
fn commandString(
    alloc: Allocator,
    screen: *Screen,
    start: Pin,
) Allocator.Error!?[:0]const u8 {
    var first: ?Pin = null;
    var last: Pin = start;
    var next: ?Pin = start;
    rows: for (0..max_prompt_rows) |i| {
        const pin = next orelse break;
        const row = pin.rowAndCell().row;
        if (i > 0 and row.semantic_prompt != .prompt_continuation) break;
        if (first != null and !row.wrap_continuation) break;

        for (pin.cells(.all), 0..) |cell, x| {
            if (cell.semantic_content != .input) {
                // A right-hand prompt can follow the command.
                if (first != null) break :rows;
                continue;
            }
            const blank = !cell.hasText() or cell.content.codepoint.data == ' ';
            if (first == null and blank) continue;

            last = .{ .node = pin.node, .y = pin.y, .x = @intCast(x) };
            if (first == null) first = last;
        }
        next = pin.down(1);
    }

    return try screen.selectionString(alloc, .{
        .sel = .init(first orelse return null, last, false),
    });
}

fn testScreen(rows: size.CellCountInt) !Screen {
    return try Screen.init(std.testing.io, std.testing.allocator, .{
        .cols = 10,
        .rows = rows,
        .max_scrollback_bytes = null,
    });
}

fn testCommand(s: *Screen, input: []const u8, lines: usize) !void {
    s.cursorSetSemanticContent(.{ .prompt = .initial });
    try s.testWriteString("$ ");
    s.cursorSetSemanticContent(.{ .input = .clear_eol });
    try s.testWriteString(input);
    try s.testWriteString("\n");
    s.cursorSetSemanticContent(.output);
    for (0..lines) |_| try s.testWriteString("out\n");
}

/// Scroll to a row and run a whole update without the lock.
fn testUpdate(self: *CommandHeader, s: *Screen, row: usize) !Update {
    s.pages.scroll(.{ .row = row });
    while (true) {
        if (try self.step(std.testing.allocator, s)) |result| return result;
    }
}

fn testUpdates(
    self: *CommandHeader,
    s: *Screen,
    row: usize,
    expected: std.meta.Tag(Update),
) !void {
    const result = try self.testUpdate(s, row);
    try std.testing.expectEqual(expected, std.meta.activeTag(result));
}

fn testShows(self: *CommandHeader, s: *Screen, row: usize, expected: []const u8) !void {
    switch (try self.testUpdate(s, row)) {
        .show => |text| {
            defer std.testing.allocator.free(text);
            try std.testing.expectEqualStrings(expected, text);
        },
        else => return error.TestUnexpectedResult,
    }
}

test "command header: follows the output at the top" {
    const testing = std.testing;
    var s = try testScreen(5);
    defer s.deinit();

    // Prompts are on rows 0, 11 and 22.
    try testCommand(&s, "one", 10);
    try testCommand(&s, "two", 10);
    try testCommand(&s, "three", 10);

    var header: CommandHeader = .{};
    try header.testShows(&s, 15, "two");
    try header.testUpdates(&s, 18, .unchanged);
    try header.testUpdates(&s, 13, .unchanged);
    try header.testShows(&s, 25, "three");
    try header.testShows(&s, 5, "one");

    // The prompt is visible, or would be under the header.
    try header.testUpdates(&s, 0, .hide);
    try header.testUpdates(&s, 10, .unchanged);
    try header.testUpdates(&s, 11, .unchanged);
    try header.testShows(&s, 12, "two");

    // At the bottom.
    try header.testUpdates(&s, 33, .hide);
    try testing.expect(s.pages.viewport == .active);
}

test "command header: hidden without marks" {
    const testing = std.testing;
    var s = try testScreen(5);
    defer s.deinit();
    for (0..20) |_| try s.testWriteString("out\n");

    var header: CommandHeader = .{};
    try header.testUpdates(&s, 5, .unchanged);

    // Output from before the first prompt has no command either.
    try testCommand(&s, "one", 10);
    try header.testUpdates(&s, 5, .unchanged);
    try testing.expect(header.span.?.end == .no_prompt);
}

test "command header: a prompt without a command" {
    const testing = std.testing;
    var s = try testScreen(5);
    defer s.deinit();
    try testCommand(&s, "  ", 20);

    var header: CommandHeader = .{};
    try header.testUpdates(&s, 5, .unchanged);
}

test "command header: wrapped command" {
    var s = try testScreen(5);
    defer s.deinit();
    try testCommand(&s, "echo 1234567890", 20);

    var header: CommandHeader = .{};
    try header.testShows(&s, 8, "echo 1234567890");
}

test "command header: first line of a longer command" {
    var s = try testScreen(5);
    defer s.deinit();
    s.cursorSetSemanticContent(.{ .prompt = .initial });
    try s.testWriteString("dir\n$ ");
    s.cursorSetSemanticContent(.{ .input = .clear_explicit });
    try s.testWriteString("for x\ndo y");
    s.cursorSetSemanticContent(.output);
    for (0..20) |_| try s.testWriteString("\nout");

    var header: CommandHeader = .{};
    try header.testShows(&s, 8, "for x");
}

test "command header: searches a long output once" {
    const testing = std.testing;
    var s = try testScreen(5);
    defer s.deinit();
    try testCommand(&s, "one", 1);
    const first = s.pages.pages.first.?;
    var lines: usize = 0;
    while (s.pages.pages.last.? == first or
        s.pages.pages.last.?.prev.? == first or lines % 100 != 0) : (lines += 1)
    {
        try s.testWriteString("out\n");
    }

    var header: CommandHeader = .{};
    try header.testShows(&s, lines - 10, "one");
    const span = header.span.?;
    try testing.expectEqual(first, span.high.node);

    // Scrolling down joins the rows it knows, scrolling up stays inside them.
    try header.testUpdates(&s, lines - 5, .unchanged);
    try testing.expect(header.span.?.high.eql(span.high));
    const low = header.span.?.low;
    try header.testUpdates(&s, 20, .unchanged);
    try testing.expect(header.span.?.low.eql(low));
}

test "command header: the prompt was removed from the scrollback" {
    const testing = std.testing;
    var s = try testScreen(5);
    defer s.deinit();
    try testCommand(&s, "one", 1);
    const first = s.pages.pages.first.?;
    while (s.pages.pages.last.? == first) try s.testWriteString("out\n");
    for (0..20) |_| try s.testWriteString("out\n");

    var header: CommandHeader = .{};
    const row = first.rows() + 5;
    try header.testShows(&s, row, "one");

    s.pages.eraseHistory(.{ .history = .{ .y = 9 } });
    try header.testUpdates(&s, row - 10, .hide);
    try testing.expect(header.span.?.end == .no_prompt);
}
