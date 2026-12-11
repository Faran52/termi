import Cocoa
import ApplicationServices
import CoreGraphics
import Carbon
import OSLog
import TermiKit

// Manages the event tap to monitor global events, currently only used for
// global keybindings.
@MainActor
class GlobalEventTap {
    static let shared = GlobalEventTap()

    fileprivate static let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier!,
        category: String(describing: GlobalEventTap.self)
    )

    // The event tap used for global event listening. This is non-nil if it is
    // created.
    fileprivate var eventTap: CFMachPort?

    // Polls Accessibility permission before enabling the global event tap.
    private var enableTimer: Timer?

    // Private init so it can't be constructed outside of our singleton
    private init() {}

    // Enable the global event tap. This is safe to call if it is already enabled or
    // waiting for Accessibility permission.
    func enable() {
        // If we already have a tap or we're already checking on a timer, do nothing.
        guard eventTap == nil, enableTimer == nil else { return }

        // Creating a CGEventTap without Accessibility permission leaks a Mach port
        // inside CoreGraphics on each failed attempt. Request permission once and
        // poll the non-leaking trust check instead of retrying tap creation.
        if AXIsProcessTrusted() {
            _ = tryEnable()
            return
        }

        // Ask macOS to prompt for Accessibility access. Approval happens
        // asynchronously, so ignore the current result and poll below.
        Self.logger.info("No accessibility permission detected, prompting...")
        let options = [
            // The value of kAXTrustedCheckOptionPrompt; that C global is imported as a mutable var.
            "AXTrustedCheckOptionPrompt": true,
        ] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)

        // Check in a timer
        // The timer is scheduled on the main run loop, so it fires on main.
        enableTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, AXIsProcessTrusted() else { return }

                // Stop polling before attempting creation. If creation fails for a
                // reason other than permissions, we must not retry it indefinitely.
                self.enableTimer?.invalidate()
                self.enableTimer = nil
                _ = self.tryEnable()
            }
        }
    }

    // Disable the global event tap. This is safe to call if it is already disabled.
    func disable() {
        // Stop our enable timer if it is on
        if let enableTimer {
            enableTimer.invalidate()
            self.enableTimer = nil
        }

        // Stop our event tap
        if let eventTap {
            Self.logger.debug("invalidating event tap mach port")
            CFMachPortInvalidate(eventTap)
            self.eventTap = nil
        }
    }

    // Try to enable the global event type, returns false if it fails.
    private func tryEnable() -> Bool {
        // The events we care about
        let eventMask = [
            CGEventType.keyDown
        ].reduce(CGEventMask(0), { $0 | (1 << $1.rawValue)})

        // Try to create it
        guard let eventTap = CGEvent.tapCreate(
                tap: .cgSessionEventTap,
                place: .headInsertEventTap,
                options: .defaultTap,
                eventsOfInterest: eventMask,
                callback: cgEventFlagsChangedHandler(proxy:type:cgEvent:userInfo:),
                userInfo: nil
        ) else {
            Self.logger.warning("creating global event tap failed despite Accessibility permission")
            return false
        }

        // Store our event tap
        self.eventTap = eventTap

        // If we have an enable timer we always want to disable it
        if let enableTimer {
            enableTimer.invalidate()
            self.enableTimer = nil
        }

        // Attach our event tap to the main run loop. Note if you don't do this then
        // the event tap will block every
        CFRunLoopAddSource(
            CFRunLoopGetMain(),
            CFMachPortCreateRunLoopSource(nil, eventTap, 0),
            .commonModes
        )

        Self.logger.info("global event tap enabled for global keybinds")
        return true
    }
}

private func cgEventFlagsChangedHandler(
    proxy: CGEventTapProxy,
    type: CGEventType,
    cgEvent: CGEvent,
    userInfo: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    // The tap's run loop source is added to the main run loop, so the callback runs on main.
    // CGEvent is not Sendable, but the event is only used synchronously on this thread.
    nonisolated(unsafe) let event = cgEvent
    let consumed = MainActor.assumeIsolated { handleTapEvent(type: type, cgEvent: event) }
    return consumed ? nil : Unmanaged.passUnretained(cgEvent)
}

/// Returns true if the event was handled and must not reach other apps.
@MainActor
private func handleTapEvent(type: CGEventType, cgEvent: CGEvent) -> Bool {

    // macOS disables the event tap if the callback is too slow or for other
    // internal reasons. When that happens it sends this event type. We need
    // to re-enable the tap or it stays dead forever.
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        GlobalEventTap.logger.warning("global event tap was disabled by the system, re-enabling")
        if let machPort = GlobalEventTap.shared.eventTap {
            CGEvent.tapEnable(tap: machPort, enable: true)
        }
        return false
    }

    // We only care about keydown events
    guard type == .keyDown else { return false }

    // If our app is currently active then we don't process the key event.
    // This is because we already have a local event handler in AppDelegate
    // that processes all local events.
    guard !NSApp.isActive else { return false }

    // We need an app delegate to get the Termi app instance
    guard let appDelegate = NSApplication.shared.delegate as? AppDelegate else { return false }
    guard let termi = appDelegate.termi.app else { return false }

    // We need an NSEvent for our logic below
    guard let event: NSEvent = .init(cgEvent: cgEvent) else { return false }

    // Build our event input and call termi
    let key_ev = event.termiKeyEvent(TERMI_ACTION_PRESS)
    if termi_app_key(termi, key_ev) {
        GlobalEventTap.logger.info("global key event handled event=\(event, privacy: .public)")
        return true
    }

    return false
}
