# Termi

A clean, minimal terminal for macOS: a fast terminal engine written in Zig, behind a native Swift interface.

Requires macOS 26 or later on Apple Silicon.

## Planned

- A settings window that edits the config file for you.
- A Markdown and file viewer that opens in a split beside the terminal (Cmd+click a path).
- An attach-file button that drops a file's quoted path into the prompt.

## Build

Needs Xcode (with the Metal Toolchain component), Zig 0.17 and gettext.

```sh
zig build            # debug build: macos/build/Debug/Termi.app
zig build test       # Zig and Xcode unit tests
```

## Configuration

`~/Library/Application Support/com.faran52.termi/settings.json`: JSON with comments
(`//`, `/* */`) and trailing commas allowed. An old `config.termi` there is converted into it
once, on first launch, and then deleted.

## Licence

MIT. See [LICENSE](LICENSE).

Third-party code and its licences: [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
