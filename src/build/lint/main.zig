//! `zig build lint`: architecture checks for the Zig engine.
//!
//! Rules, each read from a plain-text file next to this one:
//! - layers.txt: which top-level part of src/ may import which. A part is a
//!   directory under src/ plus the same-named file (renderer/ and renderer.zig).
//! - sizes.txt: files allowed above the non-test line limit, each with a cap.
//!   Generated files (first line "//! This is a generated file") are exempt.
//! - bans.txt: banned text patterns and the files still allowed to use them.
//!
//! Usage: lint <src dir> <rules dir> [--print-baseline]
//! --print-baseline prints the current layer edges, oversize files and ban
//! uses in the rule-file formats, for writing a first baseline.

const std = @import("std");
const Allocator = std.mem.Allocator;

/// Most non-test lines a file may have unless sizes.txt lists it.
const max_lines = 1500;

const Edge = struct { from: []const u8, to: []const u8 };

const Ban = struct {
    pattern: []const u8,
    allowed: std.StringHashMapUnmanaged(void) = .empty,
};

const State = struct {
    alloc: Allocator,
    io: std.Io,
    out: *std.Io.Writer,
    print_baseline: bool,
    allowed_edges: std.StringHashMapUnmanaged(void) = .empty,
    size_caps: std.StringHashMapUnmanaged(usize) = .empty,
    bans: std.ArrayList(Ban) = .empty,
    seen_edges: std.StringHashMapUnmanaged(void) = .empty,
    oversize: std.ArrayList([]const u8) = .empty,
    ban_uses: std.StringHashMapUnmanaged(void) = .empty,
    violations: usize = 0,

    fn violation(
        self: *State,
        comptime fmt: []const u8,
        args: anytype,
    ) !void {
        self.violations += 1;
        if (!self.print_baseline) try self.out.print(fmt ++ "\n", args);
    }
};

pub fn main(init: std.process.Init) !void {
    const alloc = init.arena.allocator();
    const io = init.io;
    const args = try init.minimal.args.toSlice(alloc);
    if (args.len < 3) {
        std.debug.print("usage: lint <src dir> <rules dir> [--print-baseline]\n", .{});
        std.process.exit(2);
    }

    var buf: [4096]u8 = undefined;
    var stdout = std.Io.File.stdout().writerStreaming(io, &buf);

    var state: State = .{
        .alloc = alloc,
        .io = io,
        .out = &stdout.interface,
        .print_baseline = args.len > 3 and std.mem.eql(u8, args[3], "--print-baseline"),
    };

    const cwd = std.Io.Dir.cwd();
    var rules = try cwd.openDir(io, args[2], .{});
    defer rules.close(io);
    try loadEdges(&state, rules);
    try loadSizes(&state, rules);
    try loadBans(&state, rules);

    var src = try cwd.openDir(io, args[1], .{ .iterate = true });
    defer src.close(io);
    var walker = try src.walk(alloc);
    defer walker.deinit();

    var paths: std.ArrayList([]const u8) = .empty;
    while (try walker.next(io)) |entry| {
        if (entry.kind != .file) continue;
        if (!std.mem.endsWith(u8, entry.path, ".zig")) continue;
        try paths.append(alloc, try alloc.dupe(u8, entry.path));
    }
    std.mem.sort([]const u8, paths.items, {}, lessThan);

    for (paths.items) |path| {
        const source = try src.readFileAllocOptions(
            io,
            path,
            alloc,
            .limited(16 * 1024 * 1024),
            .of(u8),
            0,
        );
        try checkFile(&state, path, source);
    }

    if (state.print_baseline) {
        try printBaseline(&state);
    } else if (state.violations > 0) {
        try state.out.print(
            "lint: {d} violation(s). Rules: src/build/lint/*.txt\n",
            .{state.violations},
        );
    }
    try stdout.end();
    if (!state.print_baseline and state.violations > 0) std.process.exit(1);
}

fn lessThan(_: void, a: []const u8, b: []const u8) bool {
    return std.mem.order(u8, a, b) == .lt;
}

/// The part of src/ a path belongs to: its first directory, or the file
/// name without ".zig" for files directly in src/.
fn partOf(path: []const u8) []const u8 {
    if (std.mem.indexOfScalar(u8, path, '/')) |i| return path[0..i];
    if (std.mem.endsWith(u8, path, ".zig")) return path[0 .. path.len - 4];
    return path;
}

fn checkFile(state: *State, path: []const u8, source: [:0]const u8) !void {
    try checkImports(state, path, source);
    try checkSize(state, path, source);
    try checkBans(state, path, source);
}

fn checkImports(state: *State, path: []const u8, source: [:0]const u8) !void {
    const from = partOf(path);
    const dir = std.fs.path.dirname(path) orelse "";
    var tokens = std.zig.Tokenizer.init(source);
    while (true) {
        const tok = tokens.next();
        if (tok.tag == .eof) break;
        if (tok.tag != .builtin) continue;
        if (!std.mem.eql(u8, source[tok.loc.start..tok.loc.end], "@import")) continue;
        if (tokens.next().tag != .l_paren) continue;
        const lit = tokens.next();
        if (lit.tag != .string_literal) continue;
        const target = source[lit.loc.start + 1 .. lit.loc.end - 1];
        // Named modules ("std", "termi.h", ...) are not paths inside src/.
        if (!std.mem.endsWith(u8, target, ".zig")) continue;

        const resolved = try std.fs.path.resolvePosix(state.alloc, &.{ dir, target });
        if (std.mem.startsWith(u8, resolved, "..")) continue;
        const to = partOf(resolved);
        if (std.mem.eql(u8, from, to)) continue;

        const key = try std.fmt.allocPrint(state.alloc, "{s} {s}", .{ from, to });
        try state.seen_edges.put(state.alloc, key, {});
        if (state.allowed_edges.contains(key)) continue;
        try state.violation(
            "src/{s}:{d}: layers: {s}/ may not import {s}/ (add \"{s}\" to layers.txt only if this direction is intended)",
            .{ path, lineOf(source, tok.loc.start), from, to, key },
        );
    }
}

fn checkSize(state: *State, path: []const u8, source: [:0]const u8) !void {
    if (std.mem.startsWith(u8, source, "//! This is a generated file")) return;

    var tree = try std.zig.Ast.parse(state.alloc, source, .{ .mode = .zig });
    defer tree.deinit(state.alloc);

    var test_lines: usize = 0;
    for (tree.rootDecls()) |node| {
        if (tree.nodeTag(node) != .test_decl) continue;
        const first = tree.tokenLocation(0, tree.firstToken(node)).line;
        const last = tree.tokenLocation(0, tree.lastToken(node)).line;
        test_lines += last - first + 1;
    }
    const total = std.mem.countScalar(u8, source, '\n') + 1;
    const lines = total - test_lines;

    const cap = state.size_caps.get(path) orelse max_lines;
    if (lines > max_lines) {
        try state.oversize.append(
            state.alloc,
            try std.fmt.allocPrint(state.alloc, "{s} {d}", .{ path, lines }),
        );
    }
    if (lines <= cap) return;
    try state.violation(
        "src/{s}: size: {d} non-test lines, limit {d}. Split the file by responsibility.",
        .{ path, lines, cap },
    );
}

fn checkBans(state: *State, path: []const u8, source: [:0]const u8) !void {
    for (state.bans.items) |ban| {
        var start: usize = 0;
        while (std.mem.indexOfPos(u8, source, start, ban.pattern)) |at| {
            start = at + ban.pattern.len;
            const key = try std.fmt.allocPrint(state.alloc, "{s} {s}", .{ ban.pattern, path });
            try state.ban_uses.put(state.alloc, key, {});
            if (ban.allowed.contains(path)) continue;
            try state.violation(
                "src/{s}:{d}: bans: \"{s}\" is banned (see bans.txt)",
                .{ path, lineOf(source, at), ban.pattern },
            );
        }
    }
}

fn lineOf(source: []const u8, offset: usize) usize {
    return std.mem.countScalar(u8, source[0..offset], '\n') + 1;
}

/// Yields the non-empty, non-comment lines of a rule file, trimmed.
fn ruleLines(state: *State, dir: std.Io.Dir, name: []const u8) !std.mem.SplitIterator(u8, .scalar) {
    const text = try dir.readFileAlloc(state.io, name, state.alloc, .limited(1024 * 1024));
    return std.mem.splitScalar(u8, text, '\n');
}

fn nextRule(it: *std.mem.SplitIterator(u8, .scalar)) ?[]const u8 {
    while (it.next()) |raw| {
        const line = std.mem.trim(u8, raw, " \t\r");
        if (line.len == 0 or line[0] == '#') continue;
        return line;
    }
    return null;
}

fn fields(line: []const u8) std.mem.TokenIterator(u8, .any) {
    return std.mem.tokenizeAny(u8, line, " \t");
}

fn loadEdges(state: *State, dir: std.Io.Dir) !void {
    var it = try ruleLines(state, dir, "layers.txt");
    while (nextRule(&it)) |line| {
        var f = fields(line);
        const from = f.next() orelse continue;
        const to = f.next() orelse continue;
        const key = try std.fmt.allocPrint(state.alloc, "{s} {s}", .{ from, to });
        try state.allowed_edges.put(state.alloc, key, {});
    }
}

fn loadSizes(state: *State, dir: std.Io.Dir) !void {
    var it = try ruleLines(state, dir, "sizes.txt");
    while (nextRule(&it)) |line| {
        var f = fields(line);
        const path = f.next() orelse continue;
        const cap = try std.fmt.parseInt(usize, f.next() orelse continue, 10);
        try state.size_caps.put(state.alloc, path, cap);
    }
}

fn loadBans(state: *State, dir: std.Io.Dir) !void {
    var it = try ruleLines(state, dir, "bans.txt");
    while (nextRule(&it)) |line| {
        if (std.mem.startsWith(u8, line, "ban ")) {
            try state.bans.append(state.alloc, .{
                .pattern = std.mem.trim(u8, line[4..], " \t"),
            });
            continue;
        }
        // "allow <file>" lines belong to the most recent "ban".
        if (std.mem.startsWith(u8, line, "allow ") and state.bans.items.len > 0) {
            const ban = &state.bans.items[state.bans.items.len - 1];
            try ban.allowed.put(state.alloc, std.mem.trim(u8, line[6..], " \t"), {});
        }
    }
}

fn printBaseline(state: *State) !void {
    const out = state.out;
    try out.writeAll("# layers.txt\n");
    var edges: std.ArrayList([]const u8) = .empty;
    var eit = state.seen_edges.keyIterator();
    while (eit.next()) |k| try edges.append(state.alloc, k.*);
    std.mem.sort([]const u8, edges.items, {}, lessThan);
    for (edges.items) |e| try out.print("{s}\n", .{e});

    try out.writeAll("\n# sizes.txt\n");
    for (state.oversize.items) |s| try out.print("{s}\n", .{s});

    try out.writeAll("\n# bans.txt uses\n");
    var uses: std.ArrayList([]const u8) = .empty;
    var uit = state.ban_uses.keyIterator();
    while (uit.next()) |k| try uses.append(state.alloc, k.*);
    std.mem.sort([]const u8, uses.items, {}, lessThan);
    for (uses.items) |u| try out.print("{s}\n", .{u});
}
