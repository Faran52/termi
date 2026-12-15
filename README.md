# Termi

**English** · [اردو](README.ur.md) · [简体中文](README.zh-CN.md) · [Español](README.es.md) · [日本語](README.ja.md)

A clean, minimal terminal for macOS: a fast terminal engine written in Zig, behind a native Swift interface.

Requires macOS 26 or later on Apple Silicon.

## Features

- **Tabs that show what they're doing.** Colour a tab from its right-click menu, and its title and a dot at its right
  end take that colour. A spinner means a command is running, an amber dot that the bell rang, and a red mark that the
  last command failed.
- **A bottom bar under each terminal.** Attach a file (its path is typed into the prompt), see the git branch with a
  dot for uncommitted changes, and how the last command ended and how long it took.
- **A Settings window.** Pages in the System Settings style, with search, that edit `settings.json` in place and keep
  your comments.
- **42 themes.** Preview cards on the Themes page, and a theme can follow the system's light and dark appearance.
- **A Markdown viewer.** Cmd-click a Markdown file path to open it rendered beside the terminal. It reloads when the
  file changes.
- **Updates in the app.** Release builds check for new versions and offer them in the bottom bar.
- **History suggestions and fzf in zsh.** A dimmed suggestion from your history as you type, and fzf lists on
  Ctrl+R, Ctrl+T and Alt+C. Both come with Termi, each with a switch in Settings, and step aside if your setup loads them.

![Coloured tabs with activity marks](docs/screenshots/tabs.png)

![The Settings window](docs/screenshots/settings.png)

![The Themes page](docs/screenshots/themes.png)

## Install

Download `Termi-<version>.dmg` from the [latest release](https://github.com/Faran52/termi/releases/latest), open it
and drag Termi onto Applications.

Builds are not notarized yet, so macOS blocks the first open. Open Termi once, then go to System Settings > Privacy &
Security and choose Open Anyway. Later updates install from inside the app.

## Configuration

Settings live in `~/Library/Application Support/com.faran52.termi/settings.json`. It is JSON with comments (`//`,
`/* */`) and trailing commas. A JSON Schema is written beside it, so editors such as VS Code complete and check every
key. The Settings window (Termi > Settings…, or Cmd-,) edits the same file.

Your own themes go in the `themes` folder beside `settings.json`.

## Build

Needs Xcode (with the Metal Toolchain component), Zig 0.17 and gettext.

```sh
zig build                                  # debug build: zig-out/Termi.app
zig build -Doptimize=ReleaseFast           # release build
zig build test                             # Zig and Xcode unit tests, lint and format checks
```

## Licence

MIT. See [LICENSE](LICENSE).

Third-party code and its licences: [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
