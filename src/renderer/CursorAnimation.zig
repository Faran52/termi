//! Animates the drawn cursor: it glides to a new cell instead of jumping
//! there, and fades when it blinks. Only the drawing is animated; the
//! terminal's cursor is always at its target already.
//!
//! The renderer calls `update` with the cursor's latest state whenever cells
//! are rebuilt, then `frame` for every frame it draws while `isActive`.
const CursorAnimation = @This();

const std = @import("std");
const testing = std.testing;
const Timestamp = std.Io.Timestamp;

/// How long the cursor takes to reach a new cell. Short, so that the cursor
/// keeps up with fast typing.
const move_ns = 90 * std.time.ns_per_ms;

/// How long a blinking cursor takes to fade in or out. Must be shorter than
/// the blink interval.
const fade_ns = 200 * std.time.ns_per_ms;

/// The cell the cursor is in, or null if no cursor is drawn.
target: ?[2]u16 = null,

/// Where the current move started, in cells relative to `target`.
move_from: [2]f32 = .{ 0, 0 },

/// When the current move started, or null if the cursor is at `target`.
move_start: ?Timestamp = null,

/// Whether the cursor is in the visible half of its blink.
shown: bool = true,

/// The opacity the current fade started at.
fade_from: f32 = 1,

/// When the current fade started, or null if no fade is running.
fade_start: ?Timestamp = null,

/// The cursor as the terminal wants it drawn now.
pub const Cursor = struct {
    pos: [2]u16,

    /// False in the hidden half of a blink.
    shown: bool,

    /// Glide to `pos` if it changed. If false, jump there.
    smooth_movement: bool,

    /// Fade if `shown` changed. If false, switch at once.
    smooth_blink: bool,
};

/// How to draw the cursor in a single frame.
pub const Frame = struct {
    /// Distance from the cursor's cell, in cells.
    offset: [2]f32,
    opacity: f32,
};

/// Set the cursor's latest state. Null means no cursor is drawn, so that it
/// reappears in place rather than gliding from where it was last seen.
pub fn update(self: *CursorAnimation, now: Timestamp, cursor_: ?Cursor) void {
    const cursor = cursor_ orelse {
        self.* = .{};
        return;
    };

    const old = self.target orelse cursor.pos;
    const moved = !std.meta.eql(old, cursor.pos);

    if (!cursor.smooth_movement) {
        self.move_start = null;
    } else if (moved) {
        // Start from where the cursor is drawn now, which may be partway
        // through an earlier move.
        const current = self.offsetAt(now);
        for (&self.move_from, current, old, cursor.pos) |*from, offset, a, b| {
            const a_f: f32 = @floatFromInt(a);
            const b_f: f32 = @floatFromInt(b);
            from.* = offset + a_f - b_f;
        }
        self.move_start = now;
    }
    self.target = cursor.pos;

    if (cursor.shown != self.shown) {
        self.fade_from = self.opacityAt(now);
        self.fade_start = if (cursor.smooth_blink) now else null;
        self.shown = cursor.shown;
    }

    // A cursor that moves, such as while typing, is fully visible at once.
    if (moved and cursor.shown) self.fade_start = null;
}

/// True if the next frame may differ from the last one drawn.
pub fn isActive(self: *const CursorAnimation) bool {
    return self.move_start != null or self.fade_start != null;
}

/// Returns how to draw the cursor now. Animations that have run their course
/// end here, so the frame at rest is always drawn before `isActive` is false.
pub fn frame(self: *CursorAnimation, now: Timestamp) Frame {
    const result: Frame = .{
        .offset = self.offsetAt(now),
        .opacity = self.opacityAt(now),
    };
    if (self.move_start) |start| {
        if (progress(start, now, move_ns) >= 1) self.move_start = null;
    }
    if (self.fade_start) |start| {
        if (progress(start, now, fade_ns) >= 1) self.fade_start = null;
    }
    return result;
}

fn offsetAt(self: *const CursorAnimation, now: Timestamp) [2]f32 {
    const start = self.move_start orelse return .{ 0, 0 };
    // Ease out: fast at first, then settling into place.
    const left = 1 - progress(start, now, move_ns);
    const scale = left * left * left;
    return .{ self.move_from[0] * scale, self.move_from[1] * scale };
}

fn opacityAt(self: *const CursorAnimation, now: Timestamp) f32 {
    const to: f32 = if (self.shown) 1 else 0;
    const start = self.fade_start orelse return to;
    const t = progress(start, now, fade_ns);
    const eased = t * t * (3 - 2 * t);
    return self.fade_from + (to - self.fade_from) * eased;
}

/// How far along an animation is, from 0 to 1.
fn progress(start: Timestamp, now: Timestamp, duration_ns: f32) f32 {
    const elapsed: f32 = @floatFromInt(start.durationTo(now).nanoseconds);
    return std.math.clamp(elapsed / duration_ns, 0, 1);
}

fn testTime(ms: i96) Timestamp {
    return .{ .nanoseconds = ms * std.time.ns_per_ms };
}

fn testCursor(x: u16, shown: bool) Cursor {
    return .{
        .pos = .{ x, 0 },
        .shown = shown,
        .smooth_movement = true,
        .smooth_blink = true,
    };
}

test "cursor animation: first appearance does not animate" {
    var anim: CursorAnimation = .{};
    anim.update(testTime(0), testCursor(5, true));
    try testing.expect(!anim.isActive());
    const f = anim.frame(testTime(0));
    try testing.expectEqual([2]f32{ 0, 0 }, f.offset);
    try testing.expectEqual(1, f.opacity);
}

test "cursor animation: glides and then rests" {
    var anim: CursorAnimation = .{};
    anim.update(testTime(0), testCursor(5, true));
    anim.update(testTime(10), testCursor(7, true));
    try testing.expectEqual(-2, anim.frame(testTime(10)).offset[0]);

    const mid = anim.frame(testTime(40)).offset[0];
    try testing.expect(mid > -2 and mid < 0);
    try testing.expect(anim.isActive());

    try testing.expectEqual(0, anim.frame(testTime(200)).offset[0]);
    try testing.expect(!anim.isActive());
}

test "cursor animation: a new move starts where the cursor is drawn" {
    var anim: CursorAnimation = .{};
    anim.update(testTime(0), testCursor(0, true));
    anim.update(testTime(0), testCursor(1, true));
    const before = 1 + anim.frame(testTime(30)).offset[0];
    anim.update(testTime(30), testCursor(2, true));
    const after = 2 + anim.frame(testTime(30)).offset[0];
    try testing.expectApproxEqAbs(before, after, 0.001);
}

test "cursor animation: jumps when not smooth or after being hidden" {
    var anim: CursorAnimation = .{};
    anim.update(testTime(0), testCursor(0, true));
    var cursor = testCursor(9, true);
    cursor.smooth_movement = false;
    anim.update(testTime(0), cursor);
    try testing.expect(!anim.isActive());

    anim.update(testTime(0), null);
    anim.update(testTime(0), testCursor(3, true));
    try testing.expect(!anim.isActive());
}

test "cursor animation: blink fades, and moving shows the cursor" {
    var anim: CursorAnimation = .{};
    anim.update(testTime(0), testCursor(0, true));
    anim.update(testTime(0), testCursor(0, false));
    const mid = anim.frame(testTime(100)).opacity;
    try testing.expect(mid > 0 and mid < 1);
    try testing.expectEqual(0, anim.frame(testTime(200)).opacity);
    try testing.expect(!anim.isActive());

    anim.update(testTime(600), testCursor(1, true));
    try testing.expectEqual(1, anim.frame(testTime(600)).opacity);
}
