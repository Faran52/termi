//! Build logic for Termi. A single "build.zig" file became far too complex
//! and spaghetti, so this package extracts the build logic into smaller,
//! more manageable pieces.

pub const Config = @import("Config.zig");
pub const GitVersion = @import("GitVersion.zig");

// Artifacts
pub const TermiBench = @import("TermiBench.zig");
pub const TermiDocs = @import("TermiDocs.zig");
pub const TermiFrameData = @import("TermiFrameData.zig");
pub const TermiLib = @import("TermiLib.zig");
pub const TermiResources = @import("TermiResources.zig");
pub const TermiI18n = @import("TermiI18n.zig");
pub const TermiXcodebuild = @import("TermiXcodebuild.zig");
pub const TermiXCFramework = @import("TermiXCFramework.zig");
pub const HelpStrings = @import("HelpStrings.zig");
pub const SharedDeps = @import("SharedDeps.zig");
pub const UnicodeTables = @import("UnicodeTables.zig");

// Steps
pub const LibtoolStep = @import("LibtoolStep.zig");
pub const LipoStep = @import("LipoStep.zig");
pub const MetallibStep = @import("MetallibStep.zig");
pub const XCFrameworkStep = @import("XCFrameworkStep.zig");

// Helpers
pub const requireZig = @import("zig.zig").requireZig;
