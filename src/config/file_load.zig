const std = @import("std");
const builtin = @import("builtin");
const assert = @import("../quirks.zig").inlineAssert;
const Allocator = std.mem.Allocator;
const internal_os = @import("../os/main.zig");
const global = @import("../global.zig");

const log = std.log.scoped(.config);

/// Default path for the XDG home configuration file. Returned value
/// must be freed by the caller.
pub fn defaultXdgPath(alloc: Allocator) ![]const u8 {
    var environ_map = try global.environMap();
    defer environ_map.deinit();
    return try internal_os.xdg.config(
        global.io(),
        alloc,
        &environ_map,
        .{ .subdir = "termi/config.termi" },
    );
}

/// Default path for the XDG home configuration file without an extension.
/// Returned value must be freed by the caller.
pub fn legacyDefaultXdgPath(alloc: Allocator) ![]const u8 {
    var environ_map = try global.environMap();
    defer environ_map.deinit();
    return try internal_os.xdg.config(
        global.io(),
        alloc,
        &environ_map,
        .{ .subdir = "termi/config" },
    );
}

/// Preferred default path for the XDG home configuration file.
/// Returned value must be freed by the caller.
pub fn preferredXdgPath(alloc: Allocator) ![]const u8 {
    // If the XDG path exists, use that.
    const xdg_path = try defaultXdgPath(alloc);
    if (open(global.io(), xdg_path)) |f| {
        f.close(global.io());
        return xdg_path;
    } else |_| {}

    // Try the legacy path
    errdefer alloc.free(xdg_path);
    const legacy_xdg_path = try legacyDefaultXdgPath(alloc);
    if (open(global.io(), legacy_xdg_path)) |f| {
        f.close(global.io());
        alloc.free(xdg_path);
        return legacy_xdg_path;
    } else |_| {}

    // Legacy path and XDG path both don't exist. Return the
    // new one.
    alloc.free(legacy_xdg_path);
    return xdg_path;
}

/// Default path for the macOS Application Support configuration file.
/// Returned value must be freed by the caller.
pub fn defaultAppSupportPath(alloc: Allocator) ![]const u8 {
    return try internal_os.macos.appSupportDir(alloc, "config.termi");
}

/// Default path for the macOS Application Support configuration file
/// without an extension. Returned value must be freed by the caller.
pub fn legacyDefaultAppSupportPath(alloc: Allocator) ![]const u8 {
    return try internal_os.macos.appSupportDir(alloc, "config");
}

/// Preferred default path for the macOS Application Support configuration file.
/// Returned value must be freed by the caller.
pub fn preferredAppSupportPath(alloc: Allocator) ![]const u8 {
    // If the app support path exists, use that.
    const app_support_path = try defaultAppSupportPath(alloc);
    if (open(global.io(), app_support_path)) |f| {
        f.close(global.io());
        return app_support_path;
    } else |_| {}

    // Try the legacy path
    errdefer alloc.free(app_support_path);
    const legacy_app_support_path = try legacyDefaultAppSupportPath(alloc);
    if (open(global.io(), legacy_app_support_path)) |f| {
        f.close(global.io());
        alloc.free(app_support_path);
        return legacy_app_support_path;
    } else |_| {}

    // Legacy path and app support path both don't exist. Return the
    // new one.
    alloc.free(legacy_app_support_path);
    return app_support_path;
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
            // macOS prefers the Application Support directory
            // if it exists.
            const app_support_path = try preferredAppSupportPath(alloc);
            const app_support_file = open(global.io(), app_support_path) catch {
                // Try the XDG path if it exists
                const xdg_path = try preferredXdgPath(alloc);
                const xdg_file = open(global.io(), xdg_path) catch {
                    // If neither file exists, use app support
                    alloc.free(xdg_path);
                    return app_support_path;
                };
                xdg_file.close(global.io());
                alloc.free(app_support_path);
                return xdg_path;
            };
            app_support_file.close(global.io());
            return app_support_path;
        },

        // All other platforms use XDG only
        else => return try preferredXdgPath(alloc),
    }
}

// termi-keep-begin: one-time copy of an existing Ghostty config (needs Ghostty paths)
/// Ghostty's bundle id. Used only to find a Ghostty config to copy.
const ghostty_bundle_id = "com.mitchellh.ghostty";

/// Name of the marker file written once the one-time copy has been tried.
const ghostty_copy_marker = ".ghostty-config-copied";

/// On the first launch where Termi has no config file at all, copy an
/// existing Ghostty config into Termi's Application Support directory.
/// This runs at most once: a marker file records that it was tried.
pub fn importOldConfigOnce(alloc: Allocator) void {
    importOldConfigOnceImpl(alloc) catch |err| {
        log.warn("could not copy the Ghostty config err={}", .{err});
    };
}

fn importOldConfigOnceImpl(alloc: Allocator) !void {
    const io = global.io();

    const marker = try internal_os.macos.appSupportDir(alloc, ghostty_copy_marker);
    defer alloc.free(marker);
    if (std.Io.Dir.cwd().access(io, marker, .{})) {
        return;
    } else |_| {}

    // Any Termi config at all means there is nothing to copy.
    const termi_paths = [_][]const u8{
        try defaultAppSupportPath(alloc),
        try legacyDefaultAppSupportPath(alloc),
        try defaultXdgPath(alloc),
        try legacyDefaultXdgPath(alloc),
    };
    defer for (termi_paths) |p| alloc.free(p);
    const dest = termi_paths[0];
    const has_termi_config = for (termi_paths) |p| {
        if (std.Io.Dir.cwd().access(io, p, .{})) break true else |_| {}
    } else false;

    if (!has_termi_config) copy: {
        var environ_map = try global.environMap();
        defer environ_map.deinit();
        const sources = [_][]const u8{
            try internal_os.macos.appSupportDirFor(alloc, ghostty_bundle_id, "config.ghostty"),
            try internal_os.macos.appSupportDirFor(alloc, ghostty_bundle_id, "config"),
            try internal_os.xdg.config(io, alloc, &environ_map, .{ .subdir = "ghostty/config.ghostty" }),
            try internal_os.xdg.config(io, alloc, &environ_map, .{ .subdir = "ghostty/config" }),
        };
        defer for (sources) |p| alloc.free(p);

        for (sources) |src| {
            const data = std.Io.Dir.cwd().readFileAlloc(
                io,
                src,
                alloc,
                .limited(4 << 20),
            ) catch continue;
            defer alloc.free(data);
            if (data.len == 0) continue;

            if (std.fs.path.dirname(dest)) |dir| try std.Io.Dir.cwd().createDirPath(io, dir);
            try std.Io.Dir.cwd().writeFile(io, .{ .sub_path = dest, .data = data });
            log.info("copied Ghostty config from {s} to {s}", .{ src, dest });
            break :copy;
        }
    }

    if (std.fs.path.dirname(marker)) |dir| try std.Io.Dir.cwd().createDirPath(io, dir);
    try std.Io.Dir.cwd().writeFile(io, .{ .sub_path = marker, .data = "" });
}
// termi-keep-end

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
