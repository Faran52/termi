const std = @import("std");
const Allocator = std.mem.Allocator;
const configpkg = @import("../config.zig");
const terminal = @import("../terminal/main.zig");

const log = std.log.scoped(.renderer_cursor);

/// Available cursor styles for drawing that renderers must support.
/// This is a superset of terminal cursor styles since the renderer supports
/// some additional cursor states such as the hollow block.
pub const Style = enum {
    // Typical cursor input styles
    block,
    block_hollow,
    bar,
    underline,

    // Special cursor styles
    lock,

    /// Create a cursor style from the terminal style request.
    pub fn fromTerminal(term: terminal.CursorStyle) Style {
        return switch (term) {
            .bar => .bar,
            .block => .block,
            .block_hollow => .block_hollow,
            .underline => .underline,
        };
    }
};

pub const StyleOptions = struct {
    preedit: bool = false,
    focused: bool = false,
    blink_visible: bool = false,
};

/// Returns the cursor style to use for the current render state or null
/// if a cursor should not be rendered at all.
pub fn style(
    state: *const terminal.RenderState,
    opts: StyleOptions,
) ?Style {
    // Note the order of conditionals below is important. It represents
    // a priority system of how we determine what state overrides cursor
    // visibility and style.

    // The cursor must be visible in the viewport to be rendered.
    if (state.cursor.viewport == null) return null;

    // If we are in preedit, then we always show the block cursor. We do
    // this even if the cursor is explicitly not visible because it shows
    // an important editing state to the user.
    if (opts.preedit) return .block;

    // If we're at a password input its always a lock.
    if (state.cursor.password_input) return .lock;

    // If the cursor is explicitly not visible by terminal mode, we don't render.
    if (!state.cursor.visible) return null;

    // If we're not focused, our cursor is always visible so that
    // we can show the hollow box.
    if (!opts.focused) return .block_hollow;

    // If the cursor is blinking and our blink state is not visible,
    // then we don't show the cursor.
    if (state.cursor.blinking and !opts.blink_visible) return null;

    // Otherwise, we use whatever style the terminal wants.
    return .fromTerminal(state.cursor.visual_style);
}

/// Resolve a cursor color setting for the cell under the cursor, which has
/// the given style.
pub fn color(
    setting: configpkg.Config.TerminalColor,
    state: *const terminal.RenderState,
    cell_style: terminal.Style,
    bold: ?terminal.Style.BoldColor,
) terminal.color.RGB {
    const fg = cell_style.fg(.{
        .default = state.colors.foreground,
        .palette = &state.colors.palette,
        .bold = bold,
    });
    const bg = cell_style.bg(
        &state.cursor.cell,
        &state.colors.palette,
    ) orelse state.colors.background;

    // If the cell is reversed, use the opposite cell color instead.
    return switch (setting) {
        .color => |v| v.toTerminalRGB(),
        .@"cell-foreground" => if (cell_style.flags.inverse) bg else fg,
        .@"cell-background" => if (cell_style.flags.inverse) fg else bg,
    };
}

/// The cell to draw the cursor over, in display columns.
pub const Cell = struct {
    x: terminal.size.CellCountInt,
    y: terminal.size.CellCountInt,

    /// The cell takes two columns, and `x` is the first one.
    wide: bool,
};

/// Find the cell to draw the cursor over. `bidi` is memory to reuse: it holds
/// the order of the cursor's row afterwards. `columns` is how many columns
/// are drawn. Null if the cursor isn't in the viewport.
pub fn cell(
    state: *const terminal.RenderState,
    bidi: *terminal.bidi.Row,
    alloc: Allocator,
    columns: usize,
) ?Cell {
    const viewport = state.cursor.viewport orelse return null;

    // If we're on the tail of a wide character, we move the cursor back
    // to the actual character.
    const x = if (viewport.wide_tail) viewport.x - 1 else viewport.x;

    const row = state.row_data.items(.cells)[viewport.y].items(.raw);
    bidi.update(alloc, row[0..@min(row.len, columns)]) catch |err| {
        // The row then counts as one without right-to-left text.
        log.warn("error ordering the cursor row err={}", .{err});
    };

    return .{
        .x = bidi.visual(x),
        .y = @intCast(viewport.y),
        .wide = viewport.wide_tail or state.cursor.cell.wide == .wide,
    };
}

test "cursor: cell in right-to-left text" {
    const testing = std.testing;
    const alloc = testing.allocator;
    var term: terminal.Terminal = try .init(testing.io, alloc, .{ .cols = 12, .rows = 3 });
    defer term.deinit(alloc);
    var stream = term.vtStream();
    defer stream.deinit();
    var state: terminal.RenderState = .empty;
    defer state.deinit(alloc);
    var bidi: terminal.bidi.Row = .{};
    defer bidi.deinit(alloc);

    // Three Hebrew letters in columns 3 to 5: the first is drawn last.
    // The cursor is on each column of the row in turn.
    stream.nextSlice("ab \u{5D0}\u{5D1}\u{5D2} c");
    const expected = [_]u16{ 0, 1, 2, 5, 4, 3, 6, 7, 8 };
    for (expected, 1..) |x, column| {
        var buf: [16]u8 = undefined;
        stream.nextSlice(try std.fmt.bufPrint(&buf, "\x1b[1;{d}H", .{column}));
        try state.update(alloc, &term);
        try testing.expectEqual(
            Cell{ .x = x, .y = 0, .wide = false },
            cell(&state, &bidi, alloc, 12).?,
        );
    }

    // On the second half of a wide character, the cursor covers both.
    stream.nextSlice("\x1b[2;1H\u{4F60}\x1b[2;2H");
    try state.update(alloc, &term);
    try testing.expectEqual(
        Cell{ .x = 0, .y = 1, .wide = true },
        cell(&state, &bidi, alloc, 12).?,
    );
}

test "cursor: default uses configured style" {
    const testing = std.testing;
    const alloc = testing.allocator;
    const io = testing.io;
    var term: terminal.Terminal = try .init(io, alloc, .{ .cols = 10, .rows = 10 });
    defer term.deinit(alloc);

    term.screens.active.cursor.cursor_style = .bar;
    term.modes.set(.cursor_blinking, true);

    var state: terminal.RenderState = .empty;
    defer state.deinit(alloc);
    try state.update(alloc, &term);

    try testing.expect(style(&state, .{ .preedit = false, .focused = true, .blink_visible = true }) == .bar);
    try testing.expect(style(&state, .{ .preedit = false, .focused = false, .blink_visible = true }) == .block_hollow);
    try testing.expect(style(&state, .{ .preedit = false, .focused = false, .blink_visible = false }) == .block_hollow);
    try testing.expect(style(&state, .{ .preedit = false, .focused = true, .blink_visible = false }) == null);
}

test "cursor: blinking disabled" {
    const testing = std.testing;
    const alloc = testing.allocator;
    const io = testing.io;
    var term = try terminal.Terminal.init(io, alloc, .{ .cols = 10, .rows = 10 });
    defer term.deinit(alloc);

    term.screens.active.cursor.cursor_style = .bar;
    term.modes.set(.cursor_blinking, false);

    var state: terminal.RenderState = .empty;
    defer state.deinit(alloc);
    try state.update(alloc, &term);

    try testing.expect(style(&state, .{ .focused = true, .blink_visible = true }) == .bar);
    try testing.expect(style(&state, .{ .focused = true, .blink_visible = false }) == .bar);
    try testing.expect(style(&state, .{ .focused = false, .blink_visible = true }) == .block_hollow);
    try testing.expect(style(&state, .{ .focused = false, .blink_visible = false }) == .block_hollow);
}

test "cursor: explicitly not visible" {
    const testing = std.testing;
    const alloc = testing.allocator;
    const io = testing.io;
    var term = try terminal.Terminal.init(io, alloc, .{ .cols = 10, .rows = 10 });
    defer term.deinit(alloc);

    term.screens.active.cursor.cursor_style = .bar;
    term.modes.set(.cursor_visible, false);
    term.modes.set(.cursor_blinking, false);

    var state: terminal.RenderState = .empty;
    defer state.deinit(alloc);
    try state.update(alloc, &term);

    try testing.expect(style(&state, .{ .focused = true, .blink_visible = true }) == null);
    try testing.expect(style(&state, .{ .focused = true, .blink_visible = false }) == null);
    try testing.expect(style(&state, .{ .focused = false, .blink_visible = true }) == null);
    try testing.expect(style(&state, .{ .focused = false, .blink_visible = false }) == null);
}

test "cursor: always block with preedit" {
    const testing = std.testing;
    const alloc = testing.allocator;
    const io = testing.io;
    var term = try terminal.Terminal.init(io, alloc, .{ .cols = 10, .rows = 10 });
    defer term.deinit(alloc);

    var state: terminal.RenderState = .empty;
    defer state.deinit(alloc);
    try state.update(alloc, &term);

    // In any bool state
    try testing.expect(style(&state, .{ .preedit = true, .focused = false, .blink_visible = false }) == .block);
    try testing.expect(style(&state, .{ .preedit = true, .focused = true, .blink_visible = false }) == .block);
    try testing.expect(style(&state, .{ .preedit = true, .focused = true, .blink_visible = true }) == .block);
    try testing.expect(style(&state, .{ .preedit = true, .focused = false, .blink_visible = true }) == .block);

    // If we're scrolled though, then we don't show the cursor.
    for (0..100) |_| try term.index();
    term.scrollViewport(.{ .top = {} });
    try state.update(alloc, &term);

    // In any bool state
    try testing.expect(style(&state, .{ .preedit = true, .focused = false, .blink_visible = false }) == null);
    try testing.expect(style(&state, .{ .preedit = true, .focused = true, .blink_visible = false }) == null);
    try testing.expect(style(&state, .{ .preedit = true, .focused = true, .blink_visible = true }) == null);
    try testing.expect(style(&state, .{ .preedit = true, .focused = false, .blink_visible = true }) == null);
}
