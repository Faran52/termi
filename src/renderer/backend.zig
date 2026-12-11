const std = @import("std");

/// Possible implementations, used for build options.
pub const Backend = enum {
    metal,

    pub fn default(target: std.Target) Backend {
        _ = target;
        return .metal;
    }
};
