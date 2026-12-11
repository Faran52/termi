# macOS Termi Application

- Use `scripts/swiftlint.sh` (SwiftLint, pinned in `Tooling/Package.swift`) for formatting and linting Swift code.
- If code outside of `macos/` directory is modified, use
  `zig build -Demit-macos-app=false` before building the macOS app to update
  the underlying Termi library.
- Use `macos/build.nu` to build the macOS app, do not use `zig build`
  (except to build the underlying library as mentioned above).
  - Build: `macos/build.nu [--scheme Termi] [--configuration Debug] [--action build]`
  - Output: `macos/build/<configuration>/Termi.app` (e.g. `macos/build/Debug/Termi.app`)
- Run unit tests directly with `macos/build.nu --action test`

## Architecture

Termi requires macOS 26 on Apple Silicon. Use the current APIs directly;
don't add `#available` checks for macOS 26 or older.

- **Model + view, not MVVM.** State and logic live in an `@Observable`
  model; a SwiftUI view reads it directly. No separate view-model layer.
- **AppKit controllers are coordinators.** They own windows, tabs and
  splits and hand work to models. Split a controller by responsibility
  (tabs, fullscreen, restoration, ...) rather than growing it.
- **Concurrency is Swift 6 strict.** UI types are `@MainActor`; work off the
  main thread goes in actors. Hop with `Task { @MainActor in }` or
  `await MainActor.run`, not `DispatchQueue`. Shared mutable state uses
  `Mutex` or an actor, not locks with `@unchecked Sendable`. Every
  `nonisolated(unsafe)`, `@preconcurrency` or `assumeIsolated` carries a
  one-line comment saying why it is safe.
- **Grouped by feature.** Code lives in `Sources/Features/<Feature>/`; a
  feature doesn't reach into another feature's internals.
- **Modern patterns only.** Use Observation instead of
  `ObservableObject`/`@Published`, async sequences instead of Combine,
  typed notifications or direct calls instead of string-named
  notifications, async functions instead of completion handlers, and
  Swift Testing instead of XCTest for new tests.
- **Liquid Glass** for controls floating above the terminal (bars,
  palettes, overlays). The terminal surface itself stays opaque.

Enforcement: the compiler (Swift 6 language mode) and
`scripts/swiftlint.sh` (strict, also run by the Xcode build). Custom rules
in `.swiftlint.yml` already ban `ObservableObject`, `@Published`,
`import Combine` and GCD (`DispatchQueue`, `DispatchWorkItem`, ...), and
NotificationCenter `addObserver`/`removeObserver`, `publisher(for:)`,
`.onReceive` and `Notification.Name(...)`. App messages are
`NotificationCenter.MainActorMessage` structs in `Termi.Message.swift`;
observe them with `MessageObservers.observe` or `View.onMessage`. AppKit's
typed messages need macOS 27, so system notifications use
`MessageObservers.observe(_ name:)` or `View.onNotification` until then.
The only exceptions (inline disables) are the cross-process
DistributedNotificationCenter icon notification and AppKit's unnamed
`NSMenuWillOpenNotification`.
Planned, turned on as the code gets there: size limits (file 600/1000
lines, type 600/800, function 120/200, cyclomatic complexity 15/20;
warning/error) and bans on `@unchecked Sendable`, `print` and empty
`catch`. Don't silence a rule: fix the code.

## AppleScript

- The AppleScript scripting definition is in `macos/Termi.sdef`.
- Guard AppleScript entry points and object accessors with the
  `macos-applescript` configuration (use `NSApp.isAppleScriptEnabled`
  and `NSApp.validateScript(command:)` where applicable).
- In `macos/Termi.sdef`, keep top-level definitions in this order:
  1. Classes
  2. Records
  3. Enums
  4. Commands
- Test AppleScript support:
  (1) Build with `macos/build.nu`
  (2) Launch and activate the app via osascript using the absolute path
      to the built app bundle:
      `osascript -e 'tell application "<absolute path to build/Debug/Termi.app>" to activate'`
  (3) Wait a few seconds for the app to fully launch and open a terminal.
  (4) Run test scripts with `osascript`, always targeting the app by
      its absolute path (not by name) to avoid calling the wrong
      application.
  (5) When done, quit via:
      `osascript -e 'tell application "<absolute path to build/Debug/Termi.app>" to quit'`
