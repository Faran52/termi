/// Target for xcframework builds. This is a separate file so that
/// our runtime code doesn't need to import build code.
/// Apple Silicon only: `native` builds arm64.
pub const Target = enum { native };
