//! The overlay features the inspector has turned on. The inspector owns
//! and edits this; the renderer reads it through `State.overlay` while the
//! inspector is active.
const OverlaySettings = @This();

const std = @import("std");
const Allocator = std.mem.Allocator;
const Overlay = @import("Overlay.zig");

features: std.AutoArrayHashMapUnmanaged(
    std.meta.Tag(Overlay.Feature),
    Overlay.Feature,
),

pub const empty: OverlaySettings = .{
    .features = .empty,
};

pub fn deinit(self: *OverlaySettings, alloc: Allocator) void {
    self.features.deinit(alloc);
}

/// Grab the features into a new allocated slice.
pub fn overlayFeatures(
    self: *const OverlaySettings,
    alloc: Allocator,
) Allocator.Error![]Overlay.Feature {
    // For now we do a dumb copy since the features have no managed
    // memory.
    return try alloc.dupe(Overlay.Feature, self.features.values());
}
