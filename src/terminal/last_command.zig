//! The last finished command on a screen: where its prompt is and what it
//! printed. Both need shell integration's semantic prompt marks.
const std = @import("std");
const Allocator = std.mem.Allocator;

const PageList = @import("PageList.zig");
const Screen = @import("Screen.zig");
const Selection = @import("Selection.zig");

/// The first row of the last finished command's prompt. The newest prompt is
/// the one waiting for input (or the running command's), so this is the one
/// before it. Null without shell integration or before the first command.
pub fn prompt(screen: *const Screen) ?PageList.Pin {
    // Without prompts the iterator would walk the whole scrollback.
    if (!screen.semantic_prompt.seen) return null;

    var it = screen.pages.promptIterator(
        .left_up,
        .{ .screen = .{} },
        null,
    );
    _ = it.next() orelse return null;
    const previous = it.next() orelse return null;

    // Pressing Return on an empty line leaves a prompt without a command. A
    // shell that doesn't mark its input looks the same, so give up after a
    // while and use the nearest prompt.
    var candidate: ?PageList.Pin = previous;
    for (0..max_empty_prompts) |_| {
        const pin = candidate orelse break;
        if (hasInput(screen, pin)) return pin;
        candidate = it.next();
    }
    return previous;
}

const max_empty_prompts = 32;

/// Whether something was typed at the prompt starting at `pin`.
fn hasInput(screen: *const Screen, pin: PageList.Pin) bool {
    const hl = screen.pages.highlightSemanticContent(
        pin,
        .input,
    ) orelse return false;
    var it = hl.start.cellIterator(.right_down, hl.end);
    while (it.next()) |p| {
        const cell = p.rowAndCell().cell;
        if (cell.semantic_content == .input and cell.hasText() and
            cell.content.codepoint.data != ' ') return true;
    }
    return false;
}

/// The text the last finished command printed, owned by the caller. Null when
/// there is no such command or it printed nothing.
pub fn outputString(
    alloc: Allocator,
    screen: *Screen,
) Allocator.Error!?[:0]const u8 {
    const pin = prompt(screen) orelse return null;
    const hl = screen.pages.highlightSemanticContent(
        pin,
        .output,
    ) orelse return null;
    return try screen.selectionString(alloc, .{
        .sel = .init(hl.start, hl.end, false),
    });
}

fn testCommand(s: *Screen, input: []const u8, output: []const u8) !void {
    s.cursorSetSemanticContent(.{ .prompt = .initial });
    try s.testWriteString("$ ");
    s.cursorSetSemanticContent(.{ .input = .clear_explicit });
    try s.testWriteString(input);
    try s.testWriteString("\n");
    s.cursorSetSemanticContent(.output);
    try s.testWriteString(output);
}

fn testPrompt(s: *Screen) !void {
    s.cursorSetSemanticContent(.{ .prompt = .initial });
    try s.testWriteString("$ ");
}

test "last command: the one before the waiting prompt" {
    const testing = std.testing;
    const alloc = testing.allocator;

    var s = try Screen.init(testing.io, alloc, .{
        .cols = 10,
        .rows = 10,
        .max_scrollback_bytes = 0,
    });
    defer s.deinit();

    try testCommand(&s, "one", "first\n");
    try testCommand(&s, "two", "second\nthird\n");
    try testPrompt(&s);

    const pin = prompt(&s).?;
    try testing.expectEqual(
        @as(usize, 2),
        s.pages.pointFromPin(.screen, pin).?.screen.y,
    );

    const text = (try outputString(alloc, &s)).?;
    defer alloc.free(text);
    try testing.expectEqualStrings("second\nthird", text);
}

test "last command: skips empty prompts" {
    const testing = std.testing;
    const alloc = testing.allocator;

    var s = try Screen.init(testing.io, alloc, .{
        .cols = 10,
        .rows = 10,
        .max_scrollback_bytes = 0,
    });
    defer s.deinit();

    try testCommand(&s, "one", "first\n");
    try testCommand(&s, "", "");
    try testPrompt(&s);

    const text = (try outputString(alloc, &s)).?;
    defer alloc.free(text);
    try testing.expectEqualStrings("first", text);
}

test "last command: null without output, commands or prompts" {
    const testing = std.testing;
    const alloc = testing.allocator;

    var s = try Screen.init(testing.io, alloc, .{
        .cols = 10,
        .rows = 10,
        .max_scrollback_bytes = 0,
    });
    defer s.deinit();

    try s.testWriteString("text\n");
    try testing.expect(prompt(&s) == null);

    try testCommand(&s, "true", "");
    try testing.expect(prompt(&s) == null);

    try testPrompt(&s);
    try testing.expect(prompt(&s) != null);
    try testing.expect(try outputString(alloc, &s) == null);
}
