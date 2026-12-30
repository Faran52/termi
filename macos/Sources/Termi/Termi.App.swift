import SwiftUI
import UniformTypeIdentifiers
import UserNotifications
import TermiKit
import AppKit

@MainActor
protocol TermiAppDelegate: AnyObject {
    /// Called when a callback needs access to a specific surface. This should return nil
    /// when the surface is no longer valid.
    func findSurface(forUUID uuid: UUID) -> Termi.SurfaceView?
}

extension Termi {
    @MainActor
    @Observable
    class App {
        enum Readiness: String {
            case loading, error, ready
        }

        /// Optional delegate
        weak var delegate: TermiAppDelegate?

        /// The readiness value of the state.
        var readiness: Readiness = .loading

        /// The global app configuration. This defines the app level configuration plus any behavior
        /// for new windows, tabs, etc. Note that when creating a new window, it may inherit some
        /// configuration (i.e. font size) from the previously focused window. This would override this.
        var config: Config

        /// Preferred config file than the default ones
        private var configPath: String?

        /// System notification observations, removed when the app is released.
        @ObservationIgnored private let observers = MessageObservers()
        /// The termi app instance. We only have one of these for the entire app, although I guess
        /// in theory you can have multiple... I don't know why you would...
        var app: termi_app_t? {
            didSet {
                guard let old = oldValue else { return }
                termi_app_free(old)
            }
        }

        /// True if we need to confirm before quitting.
        var needsConfirmQuit: Bool {
            guard let app = app else { return false }
            return termi_app_needs_confirm_quit(app)
        }

        init(configPath: String? = nil) {
            self.configPath = configPath
            // Initialize the global configuration.
            self.config = Config(at: configPath)
            if self.config.config == nil {
                readiness = .error
                return
            }

            // Create our "runtime" config. The "runtime" is the configuration that termi
            // uses to interface with the application runtime environment.
            // The engine calls every callback but wakeup on the main thread: the core app and
            // surfaces run there and the IO/renderer threads reach them only through mailboxes
            // drained by termi_app_tick (src/App.zig, src/Surface.zig). assumeIsolated checks it.
            var runtime_cfg = termi_runtime_config_s(
                userdata: Unmanaged.passUnretained(self).toOpaque(),
                supports_selection_clipboard: true,
                wakeup_cb: termiAppWakeup,
                action_cb: { app, target, action in
                    MainActor.assumeIsolated { App.action(app!, target: target, action: action) }
                },
                read_clipboard_cb: { userdata, loc, state, mimes, mimesLen, list in
                    MainActor.assumeIsolated {
                        App.readClipboard(
                            userdata,
                            location: loc,
                            state: state,
                            mimes: mimes,
                            mimesLen: mimesLen,
                            list: list)
                    }
                },
                confirm_read_clipboard_cb: { userdata, confirm, state, request in
                    MainActor.assumeIsolated {
                        App.confirmReadClipboard(
                            userdata,
                            confirm: confirm,
                            state: state,
                            request: request)
                    }
                },
                write_clipboard_cb: { userdata, loc, content, len, confirm in
                    MainActor.assumeIsolated {
                        App.writeClipboard(userdata, location: loc, content: content, len: len, confirm: confirm)
                    }
                },
                close_surface_cb: { userdata, processAlive in
                    MainActor.assumeIsolated { App.closeSurface(userdata, processAlive: processAlive) }
                }
            )

            // Create the termi app.
            guard let app = termi_app_new(&runtime_cfg, config.config) else {
                logger.critical("termi_app_new failed")
                readiness = .error
                return
            }
            self.app = app
            // Set our initial focus state
            termi_app_set_focus(app, NSApp.isActive)

            observers.observe(NSTextInputContext.keyboardSelectionDidChangeNotification) { [weak self] _ in
                self?.keyboardSelectionDidChange()
            }
            observers.observe(NSApplication.didBecomeActiveNotification) { [weak self] _ in
                self?.applicationDidChangeActive(true)
            }
            observers.observe(NSApplication.didResignActiveNotification) { [weak self] _ in
                self?.applicationDidChangeActive(false)
            }
            // The engine reads Reduce Motion when a config is applied.
            observers.observe(
                NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
                center: NSWorkspace.shared.notificationCenter
            ) { [weak self] _ in
                self?.reloadConfig(soft: true)
            }
            self.readiness = .ready
        }

        isolated deinit {
            // This will force the didSet callbacks to run which free.
            self.app = nil
        }

        // MARK: App Operations

        func appTick() {
            guard let app = self.app else { return }
            termi_app_tick(app)
        }

        static func openConfig(_ app: termi_app_t) {
            guard let app_ud = termi_app_userdata(app) else { return }
            let app = Unmanaged<App>.fromOpaque(app_ud).takeUnretainedValue()
            app.openConfig()
        }

        /// open_config (Cmd+, and Termi > Settings…) shows the Settings window.
        func openConfig() {
            SettingsController.shared.show()
        }

        /// The settings file path; asking the library creates the file if it is missing.
        var configFilePath: String {
            configPath ?? Termi.AllocatedString(termi_config_open_path()).string
        }

        /// Opens settings.json in the user's editor.
        func openConfigFile() {
            let str = configFilePath
            guard !str.isEmpty else { return }
            let fileURL = URL(fileURLWithPath: str).absoluteString
            var action = termi_action_open_url_s()
            action.kind = TERMI_ACTION_OPEN_URL_KIND_TEXT
            fileURL.withCString { cStr in
                action.url = cStr
                action.len = UInt(fileURL.count)
                _ = App.openURL(action, target: termi_target_s(tag: TERMI_TARGET_APP, target: termi_target_u()))
            }
        }

        /// Reload the configuration.
        func reloadConfig(soft: Bool = false) {
            guard let app = self.app else { return }

            // Soft updates just call with our existing config
            if soft {
                termi_app_update_config(app, config.config!)
                return
            }

            // Hard or full updates have to reload the full configuration
            let newConfig = Config(at: configPath)
            guard newConfig.loaded else {
                Termi.logger.warning("failed to reload configuration")
                return
            }

            termi_app_update_config(app, newConfig.config!)
            /// applied config will be updated in ``Self.configChange(_:target:v:)``
        }

        /// Shows a theme in every terminal without saving it. `reloadConfig()` ends the preview.
        func previewTheme(_ name: String) {
            guard let app else { return }
            let file = FileManager.default.temporaryDirectory.appending(path: "termi-theme-preview.json")
            do {
                try JSONEncoder().encode(["theme": name]).write(to: file, options: .atomic)
            } catch {
                Termi.logger.warning("failed to write the theme preview: \(error, privacy: .public)")
                return
            }
            let preview = Config(config: Config.loadConfig(at: configPath, finalize: true, overrides: file.path))
            guard let config = preview.config else { return }
            termi_app_update_config(app, config)
        }

        func reloadConfig(surface: termi_surface_t, soft: Bool = false) {
            // Soft updates just call with our existing config
            if soft {
                termi_surface_update_config(surface, config.config!)
                return
            }

            // Hard or full updates have to reload the full configuration.
            // NOTE: We never set this on self.config because this is a surface-only
            // config. We free it after the call.
            let newConfig = Config(at: configPath)
            guard newConfig.loaded else {
                Termi.logger.warning("failed to reload configuration")
                return
            }

            termi_surface_update_config(surface, newConfig.config!)
        }

        /// Request that the given surface is closed. This will trigger the full normal surface close event
        /// cycle which will call our close surface callback.
        func requestClose(surface: termi_surface_t) {
            termi_surface_request_close(surface)
        }

        func newTab(surface: termi_surface_t) {
            let action = "new_tab"
            if !termi_surface_binding_action(surface, action, UInt(action.lengthOfBytes(using: .utf8))) {
                logger.warning("action failed action=\(action, privacy: .public)")
            }
        }

        func newWindow(surface: termi_surface_t) {
            let action = "new_window"
            if !termi_surface_binding_action(surface, action, UInt(action.lengthOfBytes(using: .utf8))) {
                logger.warning("action failed action=\(action, privacy: .public)")
            }
        }

        func split(surface: termi_surface_t, direction: termi_action_split_direction_e) {
            termi_surface_split(surface, direction)
        }

        func splitMoveFocus(surface: termi_surface_t, direction: SplitFocusDirection) {
            termi_surface_split_focus(surface, direction.toNative())
        }

        func splitResize(surface: termi_surface_t, direction: SplitResizeDirection, amount: UInt16) {
            termi_surface_split_resize(surface, direction.toNative(), amount)
        }

        func splitEqualize(surface: termi_surface_t) {
            termi_surface_split_equalize(surface)
        }

        func splitToggleZoom(surface: termi_surface_t) {
            let action = "toggle_split_zoom"
            if !termi_surface_binding_action(surface, action, UInt(action.lengthOfBytes(using: .utf8))) {
                logger.warning("action failed action=\(action, privacy: .public)")
            }
        }

        func toggleFullscreen(surface: termi_surface_t) {
            let action = "toggle_fullscreen"
            if !termi_surface_binding_action(surface, action, UInt(action.lengthOfBytes(using: .utf8))) {
                logger.warning("action failed action=\(action, privacy: .public)")
            }
        }

        enum FontSizeModification {
            case increase(Int)
            case decrease(Int)
            case reset
        }

        func changeFontSize(surface: termi_surface_t, _ change: FontSizeModification) {
            let action: String
            switch change {
            case .increase(let amount):
                action = "increase_font_size:\(amount)"
            case .decrease(let amount):
                action = "decrease_font_size:\(amount)"
            case .reset:
                action = "reset_font_size"
            }
            if !termi_surface_binding_action(surface, action, UInt(action.lengthOfBytes(using: .utf8))) {
                logger.warning("action failed action=\(action, privacy: .public)")
            }
        }

        func toggleTerminalInspector(surface: termi_surface_t) {
            let action = "inspector:toggle"
            if !termi_surface_binding_action(surface, action, UInt(action.lengthOfBytes(using: .utf8))) {
                logger.warning("action failed action=\(action, privacy: .public)")
            }
        }

        func resetTerminal(surface: termi_surface_t) {
            let action = "reset"
            if !termi_surface_binding_action(surface, action, UInt(action.lengthOfBytes(using: .utf8))) {
                logger.warning("action failed action=\(action, privacy: .public)")
            }
        }

        // MARK: Notifications

        // Called when the selected keyboard changes. We have to notify Termi so that
        // it can reload the keyboard mapping for input.
        private func keyboardSelectionDidChange() {
            guard let app = self.app else { return }
            termi_app_keyboard_changed(app)
        }

        // Called when the app becomes active or inactive.
        private func applicationDidChangeActive(_ active: Bool) {
            guard let app = self.app else { return }
            termi_app_set_focus(app, active)
        }

        // MARK: Termi Callbacks (macOS)

        static func closeSurface(_ userdata: UnsafeMutableRawPointer?, processAlive: Bool) {
            let surface = self.surfaceUserdata(from: userdata)
            NotificationCenter.default.post(
                Termi.Message.CloseSurface(surface: surface, processAlive: processAlive),
                subject: surface)
        }

        static func readClipboard(
            _ userdata: UnsafeMutableRawPointer?,
            location: termi_clipboard_e,
            state: UnsafeMutableRawPointer?,
            mimes: UnsafePointer<UnsafePointer<CChar>?>?,
            mimesLen: Int,
            list: Bool
        ) -> termi_clipboard_read_result_e {
            let surfaceView = self.surfaceUserdata(from: userdata)
            guard let surface = surfaceView.surface else {
                return TERMI_CLIPBOARD_READ_UNSUPPORTED
            }

            // Get our pasteboard
            guard let pasteboard = NSPasteboard.termi(location) else {
                return TERMI_CLIPBOARD_READ_UNSUPPORTED
            }

            // Gather the representation for each requested MIME type that
            // the pasteboard can serve. We only ever read the requested
            // representations so unrelated (potentially large) clipboard
            // contents are never loaded.
            var contents: [Termi.ClipboardContent] = []
            var seen = Set<String>()
            if let mimes {
                for i in 0..<mimesLen {
                    guard let ptr = mimes[i] else { continue }
                    let mime = String(cString: ptr)
                    guard !seen.contains(mime) else { continue }
                    seen.insert(mime)
                    guard let data = pasteboard.termiData(forMime: mime) else { continue }
                    contents.append(.init(mime: mime, data: data))
                }
            }

            // The listing of available types, only gathered when requested.
            let available: [String] = list ? pasteboard.termiAvailableMimes() : []

            // With nothing to serve and no listing requested there is
            // nothing to complete the read with.
            if contents.isEmpty && !list {
                return TERMI_CLIPBOARD_READ_UNAVAILABLE
            }

            completeClipboardRequest(
                surface,
                contents: contents,
                available: available,
                state: state)
            return TERMI_CLIPBOARD_READ_STARTED
        }

        static func confirmReadClipboard(
            _ userdata: UnsafeMutableRawPointer?,
            confirm: UnsafePointer<termi_clipboard_confirm_s>?,
            state: UnsafeMutableRawPointer?,
            request: termi_clipboard_request_e
        ) {
            let surfaceView = self.surfaceUserdata(from: userdata)
            guard let surface = surfaceView.surface else { return }
            guard let confirm,
                  let kind = Termi.ClipboardRequest.from(request: request) else {
                termi_surface_deny_clipboard_request(surface, state)
                return
            }
            let c = confirm.pointee

            // Copy the borrowed C representations: the confirmation is
            // asynchronous and completes with exactly what the user
            // approved, so the clipboard is never re-read.
            var reps: [Termi.ClipboardContent] = []
            if let contents = c.contents {
                for i in 0..<c.contents_len {
                    let content = contents[i]
                    let data: Data = if content.len > 0 {
                        Data(bytes: content.data, count: content.len)
                    } else {
                        Data()
                    }
                    reps.append(.init(mime: String(cString: content.mime), data: data))
                }
            }
            var avail: [String] = []
            if let available = c.available {
                for i in 0..<c.available_len {
                    guard let ptr = available[i] else { continue }
                    avail.append(String(cString: ptr))
                }
            }

            // The dialog can only display text: show the text
            // representation when there is one and summarize the rest.
            let display = reps.first(where: { $0.mime == "text/plain" })
                .flatMap { String(data: $0.data, encoding: .utf8) }
                ?? reps.map { "\($0.mime) (\($0.data.count) bytes)" }.joined(separator: "\n")

            // Decode an image representation so the dialog can preview
            // exactly what would be disclosed rather than a byte count.
            let previewImage: NSImage? = reps.lazy
                .filter { $0.mime.hasPrefix("image/") }
                .compactMap { NSImage(data: $0.data) }
                .first

            // libtermi reaches this callback only when the request attempted
            // by readClipboard requires confirmation. Reads allowed by policy
            // complete immediately and never become pending Swift state.
            let request = Termi.ClipboardConfirmationRequest(
                surface: surfaceView,
                contents: display,
                kind: kind,
                canRemember: c.can_remember,
                previewImage: previewImage
            ) { surfaceView, confirmed, remember in
                guard let surface = surfaceView.surface else { return }
                if confirmed {
                    completeClipboardRequest(
                        surface,
                        contents: reps,
                        available: avail,
                        state: state,
                        confirmed: true,
                        remember: remember)
                } else {
                    termi_surface_deny_clipboard_request(surface, state)
                }
            }
            surfaceView.pendingClipboardConfirmation = request
        }

        private static func completeClipboardRequest(
            _ surface: termi_surface_t,
            contents: [Termi.ClipboardContent],
            available: [String],
            state: UnsafeMutableRawPointer?,
            confirmed: Bool = false,
            remember: Bool = false
        ) {
            // Copy everything into C memory for the duration of the call.
            var cStrings: [UnsafeMutablePointer<CChar>] = []
            var cDatas: [UnsafeMutableRawPointer] = []
            defer {
                cStrings.forEach { free($0) }
                cDatas.forEach { $0.deallocate() }
            }

            var cContents: [termi_clipboard_content_s] = []
            for entry in contents {
                guard let mime = strdup(entry.mime) else { continue }
                cStrings.append(mime)
                let buf = UnsafeMutableRawPointer.allocate(
                    byteCount: max(entry.data.count, 1),
                    alignment: 1)
                cDatas.append(buf)
                entry.data.withUnsafeBytes { src in
                    if let base = src.baseAddress {
                        buf.copyMemory(from: base, byteCount: src.count)
                    }
                }
                cContents.append(termi_clipboard_content_s(
                    mime: mime,
                    data: buf.assumingMemoryBound(to: CChar.self),
                    len: entry.data.count))
            }

            var cAvailable: [UnsafePointer<CChar>?] = []
            for mime in available {
                guard let str = strdup(mime) else { continue }
                cStrings.append(str)
                cAvailable.append(UnsafePointer(str))
            }

            cContents.withUnsafeBufferPointer { contentsBuf in
                cAvailable.withUnsafeBufferPointer { availableBuf in
                    var complete = termi_clipboard_complete_s(
                        contents: contentsBuf.baseAddress,
                        contents_len: contentsBuf.count,
                        available: availableBuf.baseAddress,
                        available_len: availableBuf.count,
                        confirmed: confirmed,
                        remember: remember)
                    termi_surface_complete_clipboard_request(surface, &complete, state)
                }
            }
        }

        static func writeClipboard(
            _ userdata: UnsafeMutableRawPointer?,
            location: termi_clipboard_e,
            content: UnsafePointer<termi_clipboard_content_s>?,
            len: Int,
            confirm: Bool
        ) {
            let surfaceView = self.surfaceUserdata(from: userdata)
            guard let pasteboard = NSPasteboard.termi(location) else { return }
            guard let content = content, len > 0 else { return }

            // Convert the C array to Swift array
            let contentArray = (0..<len).compactMap { i in
                Termi.ClipboardContent.from(content: content[i])
            }
            guard !contentArray.isEmpty else { return }

            // Assert there is only one text/plain entry. For security reasons we need
            // to guarantee this for now since our confirmation dialog only shows one.
            assert(contentArray.filter({ $0.mime == "text/plain" }).count <= 1,
                   "clipboard contents should have at most one text/plain entry")

            if !confirm {
                // Apply writes allowed by policy immediately. Only writes that
                // require confirmation continue to the pending request below.
                let types = contentArray.compactMap { item in
                    NSPasteboard.PasteboardType(mimeType: item.mime)
                }
                pasteboard.declareTypes(types, owner: nil)

                // Set data for each type
                for item in contentArray {
                    guard let type = NSPasteboard.PasteboardType(mimeType: item.mime) else { continue }
                    pasteboard.setData(item.data, forType: type)
                }
                return
            }

            // For confirmation, use the text/plain content if it exists
            guard let textPlainContent = contentArray.first(where: { $0.mime == "text/plain" }),
                  let textPlainString = textPlainContent.string else {
                return
            }

            let request = Termi.ClipboardConfirmationRequest(
                surface: surfaceView,
                contents: textPlainString,
                kind: .osc_52_write
            ) { _, confirmed, _ in
                guard confirmed else { return }
                pasteboard.declareTypes([.string], owner: nil)
                pasteboard.setString(textPlainString, forType: .string)
            }
            surfaceView.pendingClipboardConfirmation = request
        }

        nonisolated static func wakeup(_ userdata: UnsafeMutableRawPointer?) {
            let state = Unmanaged<App>.fromOpaque(userdata!).takeUnretainedValue()

            // Wakeup can be called from any thread so we schedule the app tick
            // from the main thread. There is probably some improvements we can make
            // to coalesce multiple ticks but I don't think it matters from a performance
            // standpoint since we don't do this much.
            Task { @MainActor in state.appTick() }
        }

        /// Determine if a given notification should be presented to the user when Termi is running in the foreground.
        func shouldPresentNotification(_ info: UserNotificationInfo) -> Bool {

            // We always require the notification to be attached to a surface.
            guard let uuid = info.surfaceID,
                  let surface = delegate?.findSurface(forUUID: uuid),
                  let window = surface.window else { return false }

            // If we don't require focus then we're good!
            if !info.requireFocus { return true }

            return !window.isKeyWindow || !surface.focused
        }

        /// Returns the TermiState from the given userdata value.
        static func appState(fromView view: SurfaceView) -> App? {
            guard let surface = view.surface else { return nil }
            guard let app = termi_surface_app(surface) else { return nil }
            guard let app_ud = termi_app_userdata(app) else { return nil }
            return Unmanaged<App>.fromOpaque(app_ud).takeUnretainedValue()
        }

        /// Returns the surface view from the userdata.
        static private func surfaceUserdata(from userdata: UnsafeMutableRawPointer?) -> SurfaceView {
            return Unmanaged<SurfaceView>.fromOpaque(userdata!).takeUnretainedValue()
        }

        static func surfaceView(from surface: termi_surface_t) -> SurfaceView? {
            guard let surface_ud = termi_surface_userdata(surface) else { return nil }
            return Unmanaged<SurfaceView>.fromOpaque(surface_ud).takeUnretainedValue()
        }

        // MARK: User Notifications

        /// Handle a received user notification. This is called when a user notification is clicked or dismissed by the user
        /// The parts of a user notification the app acts on. The notification center calls its
        /// delegate off the main thread, so these are read there and passed to the main actor.
        struct UserNotificationInfo: Sendable {
            let identifier: String
            let surfaceID: UUID?
            let requireFocus: Bool

            init(_ notification: UNNotification) {
                let userInfo = notification.request.content.userInfo
                identifier = notification.request.identifier
                surfaceID = (userInfo["surface"] as? String).flatMap(UUID.init(uuidString:))
                requireFocus = userInfo["requireFocus"] as? Bool ?? true
            }
        }

        func handleUserNotification(_ info: UserNotificationInfo, actionIdentifier: String) {
            guard let uuid = info.surfaceID,
                  let surface = delegate?.findSurface(forUUID: uuid) else { return }

            switch actionIdentifier {
            case UNNotificationDefaultActionIdentifier, Termi.userNotificationActionShow:
                // The user clicked on a notification
                surface.handleUserNotification(identifier: info.identifier, focus: true)
            case UNNotificationDismissActionIdentifier:
                // The user dismissed the notification
                surface.handleUserNotification(identifier: info.identifier, focus: false)
            default:
                break
            }
        }
    }
}

/// The engine's wakeup callback. It runs on the IO and renderer threads, so it
/// must be a global function: a closure written inside the main-actor `App.init`
/// is inferred as main-actor isolated and traps when called off the main thread.
private func termiAppWakeup(_ userdata: UnsafeMutableRawPointer?) {
    Termi.App.wakeup(userdata)
}
