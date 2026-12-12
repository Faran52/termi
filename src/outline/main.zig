//! Glyph outlines and layout data shared by the font package and the
//! terminal's glyph protocol. It sits below both and imports neither.

pub const design = @import("design.zig");
pub const glyf = @import("glyf.zig");

test {
    @import("std").testing.refAllDecls(@This());
}
