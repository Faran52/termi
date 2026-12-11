const std = @import("std");

/// Runtime is the runtime to use for Ghostty. All runtimes do not provide
/// equivalent feature sets.
pub const Runtime = enum {
    /// Will not produce an executable at all when `zig build` is called.
    /// This is only useful if you're only interested in the lib only (macOS).
    none,

    pub fn default(target: std.Target) Runtime {
        // No executable: Xcode builds the macOS app that links the library.
        _ = target;
        return .none;
    }
};

test {
    _ = Runtime;
}
