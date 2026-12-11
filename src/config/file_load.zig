const std = @import("std");
const builtin = @import("builtin");
const assert = @import("../quirks.zig").inlineAssert;
const Allocator = std.mem.Allocator;
const internal_os = @import("../os/main.zig");
const global = @import("../global.zig");

const log = std.log.scoped(.config);

/// The user configuration file name: JSON with comments (see `json.zig`).
pub const settings_name = "settings.json";

/// The JSON Schema written beside settings.json (see `schema.zig`), and
/// the `$schema` value settings.json uses to point at it.
pub const schema_name = "settings.schema.json";
pub const schema_reference = "./" ++ schema_name;

/// Old key=value configuration file names, in load order. On first
/// launch they are converted once into settings.json and deleted.
pub const legacy_names = [_][]const u8{ "config", "config.termi" };

fn xdgPath(alloc: Allocator, name: []const u8) ![]const u8 {
    var environ_map = try global.environMap();
    defer environ_map.deinit();
    const subdir = try std.fs.path.join(alloc, &.{ "termi", name });
    defer alloc.free(subdir);
    return try internal_os.xdg.config(
        global.io(),
        alloc,
        &environ_map,
        .{ .subdir = subdir },
    );
}

/// Default path for the XDG home configuration file
/// (`$XDG_CONFIG_HOME/termi/settings.json`). Returned value must be freed
/// by the caller.
pub fn defaultXdgPath(alloc: Allocator) ![]const u8 {
    return try xdgPath(alloc, settings_name);
}

/// Paths of the old key=value files in the XDG directory, in load order.
/// The caller frees each path and the slice.
pub fn legacyXdgPaths(alloc: Allocator) ![]const []const u8 {
    var paths: std.ArrayList([]const u8) = .empty;
    errdefer {
        for (paths.items) |p| alloc.free(p);
        paths.deinit(alloc);
    }
    for (legacy_names) |name| try paths.append(alloc, try xdgPath(alloc, name));
    return try paths.toOwnedSlice(alloc);
}

/// Default path for the macOS Application Support configuration file.
/// Returned value must be freed by the caller.
pub fn defaultAppSupportPath(alloc: Allocator) ![]const u8 {
    return try internal_os.macos.appSupportDir(alloc, settings_name);
}

/// Paths of the old key=value files in Application Support, in load
/// order. The caller frees each path and the slice.
pub fn legacyAppSupportPaths(alloc: Allocator) ![]const []const u8 {
    var paths: std.ArrayList([]const u8) = .empty;
    errdefer {
        for (paths.items) |p| alloc.free(p);
        paths.deinit(alloc);
    }
    for (legacy_names) |name| try paths.append(alloc, try internal_os.macos.appSupportDir(alloc, name));
    return try paths.toOwnedSlice(alloc);
}

/// Free a slice returned by `legacyXdgPaths` or `legacyAppSupportPaths`.
pub fn freePaths(alloc: Allocator, paths: []const []const u8) void {
    for (paths) |p| alloc.free(p);
    alloc.free(paths);
}

/// Returns the path to the preferred default configuration file.
/// This is the file where users should place their configuration.
///
/// This doesn't create or populate the file with any default
/// contents; downstream callers must handle this.
///
/// The returned value must be freed by the caller.
pub fn preferredDefaultFilePath(alloc: Allocator) ![]const u8 {
    switch (builtin.target.os.tag) {
        .macos => {
            // macOS prefers the Application Support directory, then XDG
            // if only that exists.
            const app_support_path = try defaultAppSupportPath(alloc);
            if (open(global.io(), app_support_path)) |f| {
                f.close(global.io());
                return app_support_path;
            } else |_| {}

            errdefer alloc.free(app_support_path);
            const xdg_path = try defaultXdgPath(alloc);
            if (open(global.io(), xdg_path)) |f| {
                f.close(global.io());
                alloc.free(app_support_path);
                return xdg_path;
            } else |_| {}

            alloc.free(xdg_path);
            return app_support_path;
        },

        // All other platforms use XDG only
        else => return try defaultXdgPath(alloc),
    }
}

const OpenFileError = error{
    FileNotFound,
    FileIsEmpty,
    FileOpenFailed,
    NotAFile,
};

/// Opens the file at the given path and returns the file handle
/// if it exists and is non-empty. This also constrains the possible
/// errors to a smaller set that we can explicitly handle.
pub fn open(io: std.Io, path: []const u8) OpenFileError!std.Io.File {
    assert(std.fs.path.isAbsolute(path));

    var file = std.Io.Dir.openFileAbsolute(
        io,
        path,
        .{},
    ) catch |err| switch (err) {
        error.FileNotFound => return OpenFileError.FileNotFound,
        else => {
            log.warn("unexpected file open error path={s} err={}", .{
                path,
                err,
            });
            return OpenFileError.FileOpenFailed;
        },
    };
    errdefer file.close(io);

    const stat = file.stat(io) catch |err| {
        log.warn("error getting file stat path={s} err={}", .{
            path,
            err,
        });
        return OpenFileError.FileOpenFailed;
    };
    switch (stat.kind) {
        .file => {},
        else => return OpenFileError.NotAFile,
    }

    if (stat.size == 0) return OpenFileError.FileIsEmpty;

    return file;
}
