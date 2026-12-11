//! JSON Schema for settings.json, generated from the Config fields and
//! their doc comments. Termi writes it beside settings.json as
//! `settings.schema.json`, and settings.json points at it with
//! `"$schema": "./settings.schema.json"`, so editors can complete and
//! check option names and values.

const std = @import("std");
const Allocator = std.mem.Allocator;
const Config = @import("Config.zig");
const help_strings = @import("help_strings");
const global = @import("../global.zig");
const file_name = @import("file_load.zig").schema_name;

const log = std.log.scoped(.config);

/// Write the schema for `Config` to `writer`.
pub fn write(writer: *std.Io.Writer) std.Io.Writer.Error!void {
    @setEvalBranchQuota(100_000);
    try writer.writeAll(
        \\{
        \\  "$schema": "http://json-schema.org/draft-07/schema#",
        \\  "title": "Termi settings",
        \\  "type": "object",
        \\  "additionalProperties": false,
        \\  "properties": {
        \\    "$schema": { "type": "string" }
    );

    const info = @typeInfo(Config).@"struct";
    inline for (info.field_names, info.field_types) |name, T| {
        if (name[0] == '_') continue;
        try writer.writeAll(",\n    ");
        try std.json.Stringify.encodeJsonString(name, .{}, writer);
        try writer.writeAll(": {");
        try writeType(writer, T);
        if (@hasDecl(help_strings.Config, name)) {
            const doc = std.mem.trim(u8, @field(help_strings.Config, name), " \n");
            try writer.writeAll(", \"description\": ");
            try std.json.Stringify.encodeJsonString(firstParagraph(doc), .{}, writer);
            try writer.writeAll(", \"markdownDescription\": ");
            try std.json.Stringify.encodeJsonString(doc, .{}, writer);
        }
        try writer.writeAll("}");
    }

    try writer.writeAll("\n  }\n}\n");
}

fn firstParagraph(doc: []const u8) []const u8 {
    const end = std.mem.indexOf(u8, doc, "\n\n") orelse doc.len;
    return doc[0..end];
}

/// Any value the loader can turn into an entry's text.
const scalar = "[\"string\", \"number\", \"boolean\", \"null\"]";

fn writeType(writer: *std.Io.Writer, comptime Field: type) std.Io.Writer.Error!void {
    const T = switch (@typeInfo(Field)) {
        .optional => |o| o.child,
        else => Field,
    };
    switch (@typeInfo(T)) {
        .bool => try writer.writeAll("\"type\": [\"boolean\", \"null\"]"),
        .int, .float => try writer.writeAll("\"type\": [\"number\", \"null\"]"),
        .@"enum" => |e| if (@hasDecl(T, "parseCLI")) {
            try writeAny(writer);
        } else {
            // The converter and users may write the true/false members as
            // JSON booleans.
            try writer.writeAll("\"enum\": [null");
            inline for (e.field_names) |member| {
                try writer.writeAll(", ");
                try std.json.Stringify.encodeJsonString(member, .{}, writer);
                if (comptime std.mem.eql(u8, member, "true") or std.mem.eql(u8, member, "false")) {
                    try writer.writeAll(", " ++ member);
                }
            }
            try writer.writeAll("]");
        },
        else => try writeAny(writer),
    }
}

/// Options with their own value syntax, which may also be repeated (an
/// array) or given as name=value pairs (an object).
fn writeAny(writer: *std.Io.Writer) std.Io.Writer.Error!void {
    try writer.writeAll("\"anyOf\": [" ++
        "{ \"type\": " ++ scalar ++ " }, " ++
        "{ \"type\": \"array\", \"items\": { \"type\": " ++ scalar ++ " } }, " ++
        "{ \"type\": \"object\", \"additionalProperties\": { \"type\": " ++ scalar ++ " } }]");
}

/// Write the schema to `dir/settings.schema.json` unless it already has
/// exactly this content. Errors are logged, not returned: the schema only
/// helps editors.
pub fn writeBeside(alloc: Allocator, settings_path: []const u8) void {
    writeBesideOrError(alloc, settings_path) catch |err| {
        log.warn("could not write the settings schema err={}", .{err});
    };
}

fn writeBesideOrError(alloc: Allocator, settings_path: []const u8) !void {
    const io = global.io();
    const dir = std.fs.path.dirname(settings_path) orelse return;
    const path = try std.fs.path.join(alloc, &.{ dir, file_name });
    defer alloc.free(path);

    var out: std.Io.Writer.Allocating = .init(alloc);
    defer out.deinit();
    try write(&out.writer);

    if (std.Io.Dir.cwd().readFileAlloc(io, path, alloc, .limited(16 * 1024 * 1024))) |old| {
        defer alloc.free(old);
        if (std.mem.eql(u8, old, out.written())) return;
    } else |_| {}

    try std.Io.Dir.cwd().writeFile(io, .{ .sub_path = path, .data = out.written() });
}

test "schema is valid JSON with Config's options" {
    const testing = std.testing;
    var out: std.Io.Writer.Allocating = .init(testing.allocator);
    defer out.deinit();
    try write(&out.writer);

    const parsed = try std.json.parseFromSlice(std.json.Value, testing.allocator, out.written(), .{});
    defer parsed.deinit();
    const props = parsed.value.object.get("properties").?.object;

    try testing.expect(props.get("$schema") != null);
    try testing.expect(props.get("_diagnostics") == null);

    const font_size = props.get("font-size").?.object;
    try testing.expect(font_size.get("markdownDescription") != null);
    try testing.expectEqualStrings("number", font_size.get("type").?.array.items[0].string);

    // Enum members, with true/false also as booleans.
    const confirm = props.get("confirm-close-surface").?.object.get("enum").?.array.items;
    var has_bool = false;
    var has_always = false;
    for (confirm) |v| switch (v) {
        .bool => has_bool = true,
        .string => |s| has_always = has_always or std.mem.eql(u8, s, "always"),
        else => {},
    };
    try testing.expect(has_bool and has_always);

    try testing.expect(props.get("keybind").?.object.get("anyOf") != null);
}
