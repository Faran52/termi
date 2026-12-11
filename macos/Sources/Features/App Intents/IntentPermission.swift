import AppKit

/// Requests permission for Shortcuts app to interact with Termi
///
/// This function displays a permission dialog asking the user to allow Shortcuts
/// to interact with Termi. The permission is automatically cached for 10 minutes
/// if the user selects "Allow", meaning subsequent intent calls won't show the dialog
/// again during that time period.
/// 
/// The permission uses a shared UserDefaults key across all intents, so granting
/// permission for one intent allows all Termi intents to execute without additional
/// prompts for the duration of the cache period.
/// 
/// - Returns: `true` if permission is granted, `false` if denied
/// 
/// ## Usage
/// Add this check at the beginning of any App Intent's `perform()` method:
/// ```swift
/// @MainActor
/// func perform() async throws -> some IntentResult {
///     guard await requestIntentPermission() else {
///         throw TermiIntentError.permissionDenied
///     }
///     // ... continue with intent implementation
/// }
/// ```
@MainActor
func requestIntentPermission() async -> Bool {
    if let delegate = NSApp.delegate as? AppDelegate {
        switch delegate.termi.config.macosShortcuts {
        case .allow: return true
        case .deny: return false
        case .ask: break // Continue with the permission dialog
        }
    }

    return await PermissionRequest.show(
        "com.faran52.termi.shortcutsPermission",
        message: "Allow Shortcuts to interact with Termi?",
        allowDuration: .forever,
        rememberDuration: nil,
    )
}
