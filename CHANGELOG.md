# Changelog

## 0.4.0

### Added

- **Arabic, Urdu, Persian and Hebrew read from right to left.** Words are drawn in the right order, and Arabic letters
  join. The text itself is unchanged, so copying and searching work as before. Turn it off under Text in Settings, or
  with `right-to-left-text`.

### Known limits

- Selecting or clicking right-to-left text with the mouse still follows the old left-to-right order, so the highlight
  can land on the wrong letters.
- While you type right-to-left text, the cursor sits at its right end and the next letter appears on the left.
- A colour or bold change inside a word breaks the join at that point.

## 0.3.1

### Added

- **Drop a Markdown file on a terminal to open it** in the viewer beside it. Hold Option while you drop to type its path
  instead, for example to give it to Claude Code. Several files at once still type their paths.
- **Open Markdown files from the Dock and Finder.** Drop one on Termi's Dock icon, or choose Termi under Open With, and
  it opens in the viewer of a new terminal.

### Fixed

- **Opening a Markdown file with Termi no longer offers to run it** as a script.

## 0.3.0

### Added

- **See when Claude Code finishes.** Its tab gets a green dot if you were in another tab, and a notification appears if
  its tab or window isn't visible. Turn the notification off under Notifications in Settings, or with
  `notify-on-agent-finish`.
- **See which command you are reading.** Scroll up in a long output and its command stays at the top of the pane. Click
  it to go to where it starts. It needs shell integration; turn it off in Settings or with `sticky-command-header`.
- **Click the branch in the bottom bar** to see the changed files and switch branches.
- **A failed command's popover can scroll to the command and copy its output.** Both are also actions you can bind:
  `scroll_to_last_command` and `copy_last_command_output`. They need shell integration.
- **Tab colours follow the project.** A colour you pick for a tab is used for new tabs in the same project. Set Tab
  colours by project to Automatic in Settings, or `macos-tab-color-by-project`, to colour every project.
- **Go on with Claude Code after a restart.** A restored tab that had it open offers to continue the session.
- **Cmd+click a path with a line number,** such as `src/cart.js:7`, to open your default editor at that line. Works with
  VS Code, Cursor, VSCodium, Zed, Xcode, JetBrains editors, Sublime Text, BBEdit and TextMate; others open the file.
- **The paste question is clearer.** It says how many lines you are pasting and marks risky parts, such as `rm -rf`,
  `sudo` and hidden characters.
- **Search the themes, and rest the pointer on one to try it** in your open terminals.
- **Settings shows more, and can undo.** There is a live preview, a button on each changed setting that puts the
  default back, and highlighted search results. New there: tabs, title bar, bottom bar, minimum contrast, pointer,
  secure input and updates.

### Changed

- **The bottom bar says what failed.** The red chip names the command (✗ make deploy · exit 2). Click it to read what
  the exit code means. A command you stop with Ctrl+C now says "stopped" instead of counting as a failure.
- **The Themes page shows only the themes that apply.** Light themes are hidden while your Mac is in Dark mode. With
  Match system appearance on, dark ones are hidden in Light mode.
- Sparkle 2.11.2, which fixes a root privilege exploit for ad-hoc signed apps like Termi; fzf 0.77.0; simdutf 9.6.0;
  SPIRV-Cross 1.4.370; wuffs 0.4.0-alpha.13; a newer libvaxis.

### Fixed

- **Cmd+click opens links in programs that use the mouse,** such as Claude Code. Hold Cmd over a link to highlight it.
  Cmd+click anywhere else still goes to the program.
- **The tab spinner stops while Claude Code waits for you.** It turns again when Claude Code starts working.
- **The spinner no longer turns for programs that stay open,** such as vim, less and ssh.

## 0.2.2

### Added

- **The cursor glides to its new position.** Only the drawing is animated, so typing isn't delayed. It still jumps when
  the screen scrolls or is replaced. Turn it off with Smooth movement under Appearance in Settings, or
  `cursor-smooth-movement`.
- **The cursor can fade as it blinks.** Off by default, because each fade uses a little more power. Turn it on with
  Smooth blinking, or `cursor-smooth-blink`. Both settings do nothing while Reduce Motion is on in System Settings.

## 0.2.1

### Added

- **History suggestions and fzf lists in zsh, with nothing to install.** As you type, a dimmed suggestion from your
  history appears; the right arrow accepts it (zsh-autosuggestions). Ctrl+R lists your history, Ctrl+T lists files and
  Alt+C lists folders, with Alt from the Option key set to act as Alt (fzf 0.76.0, inside Termi.app). Both are on by
  default, with a switch each under Input in Settings, or `no-autosuggestions` and `no-fzf` in
  `shell-integration-features`. If your own zsh setup already loads them, Termi's copies step aside.

### Fixed

- **Notifications from programs in the terminal now reach you.** Termi asks for notification permission when it starts.
  Before, macOS could skip the prompt and Termi dropped every notification without a word. If notifications are turned
  off for Termi, it now says so once and offers to open System Settings.

## 0.2.0

The first public release. Termi runs on macOS 26 or later, on Apple Silicon only. Builds are ad-hoc signed and not
notarized, so macOS blocks the first open of a download: open it once, then choose Open Anyway in System Settings >
Privacy & Security.

### Added

- **One settings file, `settings.json`.** Config is JSON with comments, in
  `~/Library/Application Support/com.faran52.termi/`. A JSON Schema is written beside it, so editors complete and
  check every key. Themes, command-line flags and `+show-config` keep the `key = value` form.
- **A Settings window in the System Settings style.** A searchable sidebar of pages edits `settings.json` in place
  key by key, keeping your comments and layout. Each row has a tooltip that explains the setting.
- **A Themes page.** 42 bundled themes show as preview cards, and a theme can follow the system's light and dark
  appearance. New settings files start on GitHub Light and GitHub Dark. Your own themes go in the `themes` folder
  beside `settings.json`.
- **A bottom bar under each terminal.** Attach opens a file picker and types the chosen paths into the prompt,
  shell-escaped and through paste protection, as a drop does. In debug builds it replaces the full-width banner.
  Hide it with `macos-attach-bar`.
- **Tabs that show what they're doing.** A tab's colour colours its title and a dot at the tab's right end, which
  stays bright when the tab isn't selected. Pick one of seven colours, or any colour from the colour wheel. Beside
  that dot, a blue spinner means a command is running, an amber dot that the bell rang while you were elsewhere, and a
  red ✗ that the last command failed. The tooltip names the folder or the command and how long it has run. The tab bar
  stays macOS's own.
- **Chips in the bottom bar.** Each pane's bar shows the git branch (an amber dot when there are uncommitted
  changes), how the last command ended (✓ 0.4s, or ✗ exit 2), and DEBUG in debug builds, each with a tooltip.
- **A Markdown viewer beside the terminal.** Cmd-click a Markdown file path to open it rendered in a pane next to
  that terminal, with a Rendered and Source switch and Open in Editor. It reloads when the file changes and keeps
  its scroll position. It runs no JavaScript and loads nothing remote.
- **Updates in the app.** Release builds check Termi's own feed on GitHub Releases, signed with EdDSA. When an
  update is ready, a pill at the end of the focused pane's bottom bar offers it.

### Changed

- **Closing the last window quits Termi.** Set `quit-after-last-window-closed` to `false` to keep it running.
- **A dragged-out pane keeps its size.** `window-width` and `window-height` size only new windows.
- **New windows open centred** with the transparent and tabs title bar styles too.
- **Symbols instead of emoji.** The interface uses SF Symbols. A ringing bell no longer marks the title; the amber
  tab dot shows it, and `bell-features` `title` turns that dot on or off.
- **The terminal reports itself as `xterm-termi`.**
- **Updated libraries.** Sparkle 2.10.1, HarfBuzz 15.2.0, FreeType 2.15.0, libpng 1.6.59, zlib 1.4, simdutf 9.5.1,
  Oniguruma 6.9.10, highway 1.4.0, Dear ImGui 1.93.1, Nerd Fonts 3.5.1 and gettext 1.0.

### Fixed

- **A window that left fullscreen reopens windowed.** Termi saved a window as fullscreen even after it left
  non-native fullscreen, so the next launch opened it fullscreen again.
- **The Quick Terminal stays open when another window closes.** Closing a window from a terminal elsewhere no
  longer hides it; only its own terminal closing does.
