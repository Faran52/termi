# Agent Development Guide

A file for [guiding coding agents](https://agents.md/).

## Commands

- **Build:** `zig build`
  - Use `-Demit-macos-app=false` when you don't need the app bundle; it
    compiles faster.
- **Test (Zig):** `zig build test` (also runs `zig build lint`)
  - Prefer targeted tests: `zig build test -Dtest-filter=<test name>`.
- **Lint (Zig):** `zig build lint`
- **Formatting (Zig):** `zig fmt .`
- **Lint and format (Swift):** `macos/scripts/swiftlint.sh --fix`, then
  `macos/scripts/swiftlint.sh` (strict)
- **Formatting (other):** `prettier -w .`

## Directory Structure

- Zig engine: `src/`
- macOS app (Swift): `macos/`
- The C header `include/termi.h` is the only interface between them.

## Architecture

Both sides follow the same principles, each in its own language's idiom:

1. **Layers point one way.** Lower layers never import higher ones.
2. **One owner per piece of state.** Others change it by sending a message
   to its owner (Zig: thread mailboxes; Swift: actors and `@MainActor`).
3. **Grouped by feature, small files.** Split a file by responsibility
   before it outgrows the size limit.

A rule is enforced by a tool, not by review. Don't silence a check: fix the
code. Only widen an exception list when the new direction or use is
intended, and say why in the commit message.

### Zig engine (`src/`)

Enforced by `zig build lint` (rules in `src/build/lint/`) and the compiler.

- **Layer order, lowest first:** `terminal` < `font`, `input` < `config` <
  `renderer`, `termio` < `inspector` < `apprt`, `Surface`, `App`, `cli`.
  A part is a directory under `src/` plus the same-named file
  (`renderer/` and `renderer.zig`).
- **`layers.txt`** lists every allowed import between parts. Anything else
  fails. The "UPWARD" section lists imports inherited from Ghostty that
  break the order; remove a line once its import is gone, never add to it.
- **`sizes.txt`**: at most 1500 non-test lines per file. Listed files are
  capped at their current size; a cap may only go down. Generated files
  (first line `//! This is a generated file`) are exempt.
- **`bans.txt`**: global allocators (`std.heap.page_allocator`,
  `c_allocator`, `raw_c_allocator`) are banned. Pass an allocator in.
- Formatting: `zig fmt --check` runs as part of the lint step.
- Idioms: a file is a type (`Terminal.zig` is the `Terminal` struct);
  allocators are explicit parameters; errors are values, never ignored;
  tests sit in the same file as the code.

### macOS app (`macos/`)

See `macos/AGENTS.md`.

## Issues, PRs and pushing

- Never push, open an issue or open a PR unless the user asks.
