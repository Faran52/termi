const std = @import("std");

pub const Backend = enum {
    /// CoreText for font discovery, rendering, and shaping.
    coretext,

    /// CoreText for font discovery, FreeType for rendering, and
    /// HarfBuzz for shaping.
    coretext_freetype,

    /// CoreText for font discovery and rendering, HarfBuzz for shaping
    coretext_harfbuzz,

    /// CoreText for font discovery and rendering, no shaping.
    coretext_noshape,

    /// Returns the default backend. Meant to be called at comptime by the
    /// build script. To get the backend look at build_options.
    pub fn default(target: std.Target) Backend {
        _ = target;
        return .coretext;
    }

    // All the functions below can be called at comptime or runtime to
    // determine if we have a certain dependency.

    pub fn hasFreetype(self: Backend) bool {
        return self == .coretext_freetype;
    }

    pub fn hasCoretext(self: Backend) bool {
        _ = self;
        return true;
    }

    pub fn hasHarfbuzz(self: Backend) bool {
        return switch (self) {
            .coretext_freetype,
            .coretext_harfbuzz,
            => true,

            .coretext,
            .coretext_noshape,
            => false,
        };
    }
};
