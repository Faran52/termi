const argspkg = @import("args/main.zig");

pub const args = argspkg.args;
pub const action = @import("cli/action.zig");
pub const termi = @import("cli/termi.zig");
pub const CompatibilityHandler = argspkg.CompatibilityHandler;
pub const compatibilityRenamed = argspkg.compatibilityRenamed;
pub const DiagnosticList = argspkg.DiagnosticList;
pub const Diagnostic = argspkg.Diagnostic;
pub const Location = argspkg.Location;

test {
    @import("std").testing.refAllDecls(@This());
}
