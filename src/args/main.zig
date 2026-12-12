//! Generic argument and config-line parsing, shared by config and cli.
const diags = @import("diagnostics.zig");

pub const args = @import("args.zig");
pub const CompatibilityHandler = args.CompatibilityHandler;
pub const compatibilityRenamed = args.compatibilityRenamed;
pub const DiagnosticList = diags.DiagnosticList;
pub const Diagnostic = diags.Diagnostic;
pub const Location = diags.Location;

test {
    @import("std").testing.refAllDecls(@This());
    _ = @import("CommaSplitter.zig");
}
