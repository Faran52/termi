//! Termi's user configuration file is `settings.json`: JSON with comments
//! (`//` and `/* */`) and trailing commas allowed, like VS Code's settings.
//!
//! The JSON is turned into the same `--key=value` entries that the
//! command line and the old key=value config files produce, so all of
//! the existing field parsing in `Config.zig` and `args/args.zig` applies:
//!
//!   - `"key": "text"`, `"key": 14.5`, `"key": true` become `--key=text`,
//!     `--key=14.5` and `--key=true`.
//!   - `"key": null` becomes `--key=`, which resets the key to its default.
//!   - `"key": [a, b]` repeats the key once per element, in order. This is
//!     how repeatable keys such as `keybind` or `font-family` are written.
//!   - `"key": {"k": v}` becomes `--key=k=v` per member, in order. This
//!     suits keys whose values are `name=value` pairs, such as
//!     `palette` (`{"0": "#1d1f21"}`), `keybind` (`{"ctrl+a": "new_tab"}`)
//!     and `env`.
//!
//! `convertKeyValue` turns an old key=value config file into this format.

const std = @import("std");
const Allocator = std.mem.Allocator;
const Scanner = std.json.Scanner;
const diags = @import("../args/diagnostics.zig");
const schema_reference = @import("file_load.zig").schema_reference;

/// One `--key=value` entry and the line of its key in the file.
pub const Entry = struct {
    arg: []const u8,
    line: usize,
};

/// Where and why the file could not be read as JSON.
pub const ParseError = struct {
    line: usize = 0,
    message: []const u8 = "",
};

pub const Error = Allocator.Error || error{InvalidJson};

/// Parse settings.json `input` into entries. Every allocation, including
/// the returned slice, comes from `alloc` (meant to be an arena). On
/// `error.InvalidJson`, `err` says where and why.
pub fn parse(
    alloc: Allocator,
    input: []const u8,
    err: *ParseError,
) Error![]const Entry {
    const clean = try stripJsonc(alloc, skipBom(input));

    var scanner: Scanner = .initCompleteInput(alloc, clean);
    defer scanner.deinit();
    var diagnostics: Scanner.Diagnostics = .{};
    scanner.enableDiagnostics(&diagnostics);

    var entries: std.ArrayList(Entry) = .empty;
    var p: Parser = .{
        .alloc = alloc,
        .scanner = &scanner,
        .diagnostics = &diagnostics,
        .entries = &entries,
        .err = err,
    };
    try p.document();
    return entries.items;
}

const Parser = struct {
    alloc: Allocator,
    scanner: *Scanner,
    diagnostics: *const Scanner.Diagnostics,
    entries: *std.ArrayList(Entry),
    err: *ParseError,

    fn document(self: *Parser) Error!void {
        switch (try self.next()) {
            .object_begin => {},
            else => return self.fail("settings must be a JSON object: { \"key\": value }"),
        }

        while (true) {
            const key = switch (try self.next()) {
                .object_end => break,
                .allocated_string => |s| s,
                else => unreachable, // object keys are always strings
            };
            // The schema reference is for editors, not an option.
            if (std.mem.eql(u8, key, "$schema")) {
                self.scanner.skipValue() catch return self.fail("invalid JSON");
                continue;
            }
            const line = self.currentLine();
            try self.value(key, line);
        }

        switch (try self.next()) {
            .end_of_document => {},
            else => return self.fail("unexpected content after the settings object"),
        }
    }

    fn value(self: *Parser, key: []const u8, line: usize) Error!void {
        switch (try self.next()) {
            .array_begin => while (true) {
                const tok = try self.next();
                if (tok == .array_end) break;
                const text = try self.scalar(tok, key);
                try self.add(key, null, text, line);
            },

            .object_begin => while (true) {
                const name = switch (try self.next()) {
                    .object_end => break,
                    .allocated_string => |s| s,
                    else => unreachable,
                };
                const text = try self.scalar(try self.next(), key);
                try self.add(key, name, text, line);
            },

            else => |tok| try self.add(key, null, try self.scalar(tok, key), line),
        }
    }

    /// The text for a string, number, boolean or null token.
    fn scalar(self: *Parser, tok: std.json.Token, key: []const u8) Error![]const u8 {
        return switch (tok) {
            .allocated_string, .allocated_number => |s| s,
            .true => "true",
            .false => "false",
            .null => "",
            else => self.fail(try std.fmt.allocPrint(
                self.alloc,
                "{s}: values inside an array or object must be text, numbers, true, false or null",
                .{key},
            )),
        };
    }

    fn add(
        self: *Parser,
        key: []const u8,
        name: ?[]const u8,
        text: []const u8,
        line: usize,
    ) Allocator.Error!void {
        const arg = if (name) |n|
            try std.fmt.allocPrint(self.alloc, "--{s}={s}={s}", .{ key, n, text })
        else
            try std.fmt.allocPrint(self.alloc, "--{s}={s}", .{ key, text });
        try self.entries.append(self.alloc, .{ .arg = arg, .line = line });
    }

    fn next(self: *Parser) Error!std.json.Token {
        return self.scanner.nextAlloc(self.alloc, .alloc_always) catch |e| switch (e) {
            error.OutOfMemory => return error.OutOfMemory,
            error.SyntaxError => self.fail("invalid JSON"),
            error.UnexpectedEndOfInput => self.fail("unexpected end of file"),
            error.ValueTooLong => self.fail("value too long"),
        };
    }

    fn currentLine(self: *const Parser) usize {
        return @intCast(self.diagnostics.getLine());
    }

    fn fail(self: *Parser, message: []const u8) error{InvalidJson} {
        self.err.* = .{ .line = self.currentLine(), .message = message };
        return error.InvalidJson;
    }
};

/// An iterator over parsed entries for `cli.args.parse`.
pub const Iterator = struct {
    entries: []const Entry,
    filepath: []const u8 = "",
    idx: usize = 0,

    pub fn next(self: *Iterator) ?[]const u8 {
        if (self.idx >= self.entries.len) return null;
        defer self.idx += 1;
        return self.entries[self.idx].arg;
    }

    /// The location of the entry last returned by `next`.
    pub fn location(self: *const Iterator, alloc: Allocator) Allocator.Error!?diags.Location {
        if (self.filepath.len == 0 or self.idx == 0) return null;
        return .{ .file = .{
            .path = try alloc.dupe(u8, self.filepath),
            .line = self.entries[self.idx - 1].line,
        } };
    }
};

fn skipBom(input: []const u8) []const u8 {
    const bom = "\xef\xbb\xbf";
    return if (std.mem.startsWith(u8, input, bom)) input[bom.len..] else input;
}

/// Copy `input` with comments and trailing commas replaced by spaces, so
/// the result is plain JSON with every byte (and so every line) in place.
/// An unterminated block comment is left alone for the JSON parser to
/// report.
fn stripJsonc(alloc: Allocator, input: []const u8) Allocator.Error![]u8 {
    const out = try alloc.dupe(u8, input);

    // Comments.
    var i: usize = 0;
    while (i < out.len) {
        switch (out[i]) {
            '"' => i = skipString(out, i),
            '/' => if (i + 1 < out.len and out[i + 1] == '/') {
                while (i < out.len and out[i] != '\n') : (i += 1) out[i] = ' ';
            } else if (i + 1 < out.len and out[i + 1] == '*') {
                const end = std.mem.indexOfPos(u8, out, i + 2, "*/") orelse return out;
                for (out[i .. end + 2]) |*ch| {
                    if (ch.* != '\n') ch.* = ' ';
                }
                i = end + 2;
            } else {
                i += 1;
            },
            else => i += 1,
        }
    }

    // Trailing commas.
    i = 0;
    while (i < out.len) {
        switch (out[i]) {
            '"' => i = skipString(out, i),
            ',' => {
                var j = i + 1;
                while (j < out.len and std.ascii.isWhitespace(out[j])) j += 1;
                if (j < out.len and (out[j] == '}' or out[j] == ']')) out[i] = ' ';
                i += 1;
            },
            else => i += 1,
        }
    }

    return out;
}

/// The index just past the string starting at the quote at `start`.
fn skipString(s: []const u8, start: usize) usize {
    var i = start + 1;
    while (i < s.len) : (i += 1) {
        switch (s[i]) {
            '\\' => i += 1,
            '"' => return i + 1,
            '\n' => return i, // invalid JSON; let the parser report it
            else => {},
        }
    }
    return i;
}

/// Write `input`, an old key=value config file, as settings.json to
/// `writer`. Values that are `true`, `false` or a JSON number are written
/// as such, the rest as strings; this is lossless because the loader turns
/// every value back into its text. Comments are kept as `//` comments
/// above the key that follows them. A key that appears more than once
/// becomes an array, in file order.
pub fn convertKeyValue(
    alloc: Allocator,
    input: []const u8,
    writer: *std.Io.Writer,
) (Allocator.Error || std.Io.Writer.Error)!void {
    const Value = struct {
        text: ?[]const u8,
        comments: []const []const u8,
        blank_before: bool,
    };
    const Group = struct {
        key: []const u8,
        values: std.ArrayList(Value) = .empty,
    };

    var arena: std.heap.ArenaAllocator = .init(alloc);
    defer arena.deinit();
    const a = arena.allocator();

    var groups: std.ArrayList(Group) = .empty;
    var index: std.StringHashMapUnmanaged(usize) = .empty;
    var comments: std.ArrayList([]const u8) = .empty;
    var blank = false;

    var lines = std.mem.splitScalar(u8, skipBom(input), '\n');
    while (lines.next()) |raw| {
        const entry = std.mem.trim(u8, raw, " \t\r");
        if (entry.len == 0) {
            blank = true;
            continue;
        }
        if (entry[0] == '#') {
            try comments.append(a, std.mem.trimEnd(u8, entry[1..], " \t"));
            continue;
        }

        var key = entry;
        var text: ?[]const u8 = null;
        if (std.mem.indexOfScalar(u8, entry, '=')) |idx| {
            key = std.mem.trim(u8, entry[0..idx], " \t");
            var v = std.mem.trim(u8, entry[idx + 1 ..], " \t");
            if (v.len >= 2 and v[0] == '"' and v[v.len - 1] == '"') v = v[1 .. v.len - 1];
            text = v;
        }

        const gop = try index.getOrPut(a, key);
        if (!gop.found_existing) {
            gop.value_ptr.* = groups.items.len;
            try groups.append(a, .{ .key = key });
        }
        const group = &groups.items[gop.value_ptr.*];
        try group.values.append(a, .{
            .text = text,
            .comments = try comments.toOwnedSlice(a),
            .blank_before = blank,
        });
        blank = false;
    }

    try writer.writeAll("{\n  \"$schema\": \"" ++ schema_reference ++ "\"");
    try writer.writeAll(if (groups.items.len > 0 or comments.items.len > 0) ",\n" else "\n");
    for (groups.items, 0..) |group, gi| {
        const first = group.values.items[0];
        if (first.blank_before) try writer.writeAll("\n");
        try writeComments(writer, first.comments, "  ");

        try writer.writeAll("  ");
        try std.json.Stringify.encodeJsonString(group.key, .{}, writer);
        try writer.writeAll(": ");
        if (group.values.items.len == 1) {
            try writeValue(writer, first.text);
        } else {
            try writer.writeAll("[\n");
            for (group.values.items, 0..) |v, vi| {
                if (vi > 0) {
                    if (v.blank_before) try writer.writeAll("\n");
                    try writeComments(writer, v.comments, "    ");
                }
                try writer.writeAll("    ");
                try writeValue(writer, v.text);
                try writer.writeAll(if (vi + 1 < group.values.items.len) ",\n" else "\n");
            }
            try writer.writeAll("  ]");
        }
        try writer.writeAll(if (gi + 1 < groups.items.len) ",\n" else "\n");
    }
    if (comments.items.len > 0) {
        if (groups.items.len > 0) try writer.writeAll("\n");
        try writeComments(writer, comments.items, "  ");
    }
    try writer.writeAll("}\n");
}

pub const ConvertError = Allocator.Error || std.Io.Writer.Error ||
    std.Io.Dir.ReadFileAllocError || std.Io.File.OpenError ||
    std.Io.Dir.RenameError || std.Io.Dir.DeleteFileError ||
    error{ InvalidJson, WriteFailed };

/// Convert the old key=value files among `legacy_paths` (absolute, in
/// load order) into one settings.json at `settings_path`, then delete
/// them. The new file is written next to it first and renamed into place
/// only after it parses. Returns false, changing nothing, if none of the
/// old files exist.
pub fn convertFiles(
    alloc: Allocator,
    io: std.Io,
    legacy_paths: []const []const u8,
    settings_path: []const u8,
) ConvertError!bool {
    var arena: std.heap.ArenaAllocator = .init(alloc);
    defer arena.deinit();
    const a = arena.allocator();

    var input: std.ArrayList(u8) = .empty;
    var found: std.ArrayList([]const u8) = .empty;
    for (legacy_paths) |path| {
        const text = std.Io.Dir.cwd().readFileAlloc(io, path, a, .limited(16 * 1024 * 1024)) catch |err| switch (err) {
            error.FileNotFound => continue,
            else => return err,
        };
        try input.appendSlice(a, text);
        try input.append(a, '\n');
        try found.append(a, path);
    }
    if (found.items.len == 0) return false;

    var out: std.Io.Writer.Allocating = .init(a);
    try convertKeyValue(a, input.items, &out.writer);
    var parse_err: ParseError = .{};
    _ = try parse(a, out.written(), &parse_err);

    const tmp_path = try std.fmt.allocPrint(a, "{s}.tmp", .{settings_path});
    {
        const file = try std.Io.Dir.createFileAbsolute(io, tmp_path, .{ .truncate = true });
        defer file.close(io);
        var buf: [4096]u8 = undefined;
        var writer = file.writer(io, &buf);
        try writer.interface.writeAll(out.written());
        try writer.interface.flush();
    }
    try std.Io.Dir.renameAbsolute(tmp_path, settings_path, io);

    for (found.items) |path| try std.Io.Dir.deleteFileAbsolute(io, path);
    return true;
}

fn writeComments(writer: *std.Io.Writer, comments: []const []const u8, indent: []const u8) std.Io.Writer.Error!void {
    for (comments) |comment| {
        try writer.writeAll(indent);
        try writer.writeAll("//");
        try writer.writeAll(comment);
        try writer.writeAll("\n");
    }
}

fn writeValue(writer: *std.Io.Writer, text: ?[]const u8) std.Io.Writer.Error!void {
    // `key` without `=` sets a boolean key to true.
    const t = text orelse return writer.writeAll("true");
    if (t.len == 0) return writer.writeAll("null");
    if (std.mem.eql(u8, t, "true") or std.mem.eql(u8, t, "false") or isJsonNumber(t)) {
        return writer.writeAll(t);
    }
    try std.json.Stringify.encodeJsonString(t, .{}, writer);
}

/// Whether `t` is a number in JSON's grammar: -?(0|[1-9][0-9]*)(.[0-9]+)?([eE][+-]?[0-9]+)?
fn isJsonNumber(t: []const u8) bool {
    var i: usize = 0;
    if (i < t.len and t[i] == '-') i += 1;
    if (i >= t.len or !std.ascii.isDigit(t[i])) return false;
    if (t[i] == '0') i += 1 else while (i < t.len and std.ascii.isDigit(t[i])) i += 1;
    if (i < t.len and t[i] == '.') {
        i += 1;
        if (i >= t.len or !std.ascii.isDigit(t[i])) return false;
        while (i < t.len and std.ascii.isDigit(t[i])) i += 1;
    }
    if (i < t.len and (t[i] == 'e' or t[i] == 'E')) {
        i += 1;
        if (i < t.len and (t[i] == '+' or t[i] == '-')) i += 1;
        if (i >= t.len or !std.ascii.isDigit(t[i])) return false;
        while (i < t.len and std.ascii.isDigit(t[i])) i += 1;
    }
    return i == t.len;
}

const testing = std.testing;

test "parse: scalars, arrays, objects, comments, trailing commas" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const alloc = arena.allocator();

    const input =
        \\// Termi settings
        \\{
        \\  "font-family": "MesloLGS NF", // trailing comment
        \\  /* block
        \\     comment */
        \\  "font-size": 14.5,
        \\  "window-padding-balance": true,
        \\  "background": null,
        \\  "keybind": ["ctrl+a=new_tab", "clear",],
        \\  "palette": { "0": "#1d1f21", "1": "#cc6666" },
        \\  "title": "a // not a comment, /* nor this */",
        \\  "$schema": "./settings.schema.json",
        \\}
    ;
    var err: ParseError = .{};
    const entries = try parse(alloc, input, &err);

    const expected = [_]struct { []const u8, usize }{
        .{ "--font-family=MesloLGS NF", 3 },
        .{ "--font-size=14.5", 6 },
        .{ "--window-padding-balance=true", 7 },
        .{ "--background=", 8 },
        .{ "--keybind=ctrl+a=new_tab", 9 },
        .{ "--keybind=clear", 9 },
        .{ "--palette=0=#1d1f21", 10 },
        .{ "--palette=1=#cc6666", 10 },
        .{ "--title=a // not a comment, /* nor this */", 11 },
    };
    try testing.expectEqual(expected.len, entries.len);
    for (expected, entries) |e, got| {
        try testing.expectEqualStrings(e[0], got.arg);
        try testing.expectEqual(e[1], got.line);
    }
}

test "parse: BOM and escapes" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    var err: ParseError = .{};
    const entries = try parse(arena.allocator(), "\xef\xbb\xbf{\"title\": \"say \\\"hi\\\"\"}", &err);
    try testing.expectEqual(1, entries.len);
    try testing.expectEqualStrings("--title=say \"hi\"", entries[0].arg);
}

test "parse: errors carry a line" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const alloc = arena.allocator();

    {
        var err: ParseError = .{};
        try testing.expectError(error.InvalidJson, parse(alloc, "{\n  \"a\": 1\n  \"b\": 2\n}", &err));
        try testing.expectEqual(3, err.line);
    }
    {
        var err: ParseError = .{};
        try testing.expectError(error.InvalidJson, parse(alloc, "[1, 2]", &err));
    }
    {
        var err: ParseError = .{};
        try testing.expectError(error.InvalidJson, parse(alloc, "{\"a\": [[1]]}", &err));
    }
    {
        var err: ParseError = .{};
        try testing.expectError(error.InvalidJson, parse(alloc, "{\"a\": 1 /* open", &err));
    }
}

test "convertKeyValue" {
    const input =
        \\# Font
        \\font-family = MesloLGS NF
        \\font-size = 14.5
        \\
        \\# Look
        \\window-padding-x = 10
        \\window-padding-balance
        \\confirm-close-surface = false
        \\keybind = ctrl+a=new_tab
        \\# second binding
        \\keybind = "ctrl+b=close_surface"
        \\background =
        \\unknown-key = 7
        \\
        \\# the end
    ;

    var out: std.Io.Writer.Allocating = .init(testing.allocator);
    defer out.deinit();
    try convertKeyValue(testing.allocator, input, &out.writer);

    try testing.expectEqualStrings(
        \\{
        \\  "$schema": "./settings.schema.json",
        \\  // Font
        \\  "font-family": "MesloLGS NF",
        \\  "font-size": 14.5,
        \\
        \\  // Look
        \\  "window-padding-x": 10,
        \\  "window-padding-balance": true,
        \\  "confirm-close-surface": false,
        \\  "keybind": [
        \\    "ctrl+a=new_tab",
        \\    // second binding
        \\    "ctrl+b=close_surface"
        \\  ],
        \\  "background": null,
        \\  "unknown-key": 7
        \\
        \\  // the end
        \\}
        \\
    , out.written());

    // The result parses back to the original entries.
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    var err: ParseError = .{};
    const entries = try parse(arena.allocator(), out.written(), &err);
    const args = [_][]const u8{
        "--font-family=MesloLGS NF",
        "--font-size=14.5",
        "--window-padding-x=10",
        "--window-padding-balance=true",
        "--confirm-close-surface=false",
        "--keybind=ctrl+a=new_tab",
        "--keybind=ctrl+b=close_surface",
        "--background=",
        "--unknown-key=7",
    };
    try testing.expectEqual(args.len, entries.len);
    for (args, entries) |e, got| try testing.expectEqualStrings(e, got.arg);
}

test "convertFiles" {
    const io = testing.io;

    var tmp = testing.tmpDir(.{});
    defer tmp.cleanup();
    const dir = try tmp.dir.realPathFileAlloc(io, ".", testing.allocator);
    defer testing.allocator.free(dir);

    const legacy = try std.fs.path.join(testing.allocator, &.{ dir, "config.termi" });
    defer testing.allocator.free(legacy);
    const missing = try std.fs.path.join(testing.allocator, &.{ dir, "config" });
    defer testing.allocator.free(missing);
    const settings = try std.fs.path.join(testing.allocator, &.{ dir, "settings.json" });
    defer testing.allocator.free(settings);

    // Nothing to convert.
    try testing.expect(!try convertFiles(testing.allocator, io, &.{missing}, settings));

    try tmp.dir.writeFile(io, .{ .sub_path = "config.termi", .data = "# size\nfont-size = 14.5\n" });
    try testing.expect(try convertFiles(testing.allocator, io, &.{ missing, legacy }, settings));

    const got = try tmp.dir.readFileAlloc(io, "settings.json", testing.allocator, .limited(4096));
    defer testing.allocator.free(got);
    try testing.expectEqualStrings("{\n  \"$schema\": \"./settings.schema.json\",\n  // size\n  \"font-size\": 14.5\n}\n", got);
    try testing.expectError(error.FileNotFound, tmp.dir.access(io, "config.termi", .{}));
    try testing.expectError(error.FileNotFound, tmp.dir.access(io, "settings.json.tmp", .{}));
}

test "the settings template parses and sets nothing" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const alloc = arena.allocator();

    const text = try std.fmt.allocPrint(alloc, @embedFile("config-template"), .{ .path = "/x/settings.json" });
    var err: ParseError = .{};
    const entries = try parse(alloc, text, &err);
    try testing.expectEqual(0, entries.len);
}
