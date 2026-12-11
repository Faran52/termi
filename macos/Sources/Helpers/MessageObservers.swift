import Foundation
import SwiftUI

/// Owns `NotificationCenter` observations and removes them when it is released or when
/// `removeAll()` is called. Handlers that use the owner must capture it weakly.
///
/// Termi's own messages are typed (`MainActorMessage`). AppKit's typed messages need macOS 27, so
/// system notifications go through `observe(_ name:)` until the minimum is raised.
@MainActor
final class MessageObservers {
    private var tokens: [(NotificationCenter, NotificationCenter.ObservationToken)] = []
    private var nameTokens: [(NotificationCenter, any NSObjectProtocol)] = []

    /// Observe `type`, optionally only when posted with `subject`.
    func observe<M: NotificationCenter.MainActorMessage>(
        _ type: M.Type,
        of subject: M.Subject? = nil,
        center: NotificationCenter = .default,
        _ handler: @escaping @MainActor (M) -> Void
    ) where M.Subject: AnyObject {
        tokens.append((center, center.addObserver(of: subject, for: type, using: handler)))
    }

    /// Observe a system notification posted on the main thread, optionally only from `object`.
    /// The handler runs synchronously on the posting thread, like a selector observer, and traps
    /// if that is not the main thread.
    func observe(
        _ name: Notification.Name,
        object: AnyObject? = nil,
        center: NotificationCenter = .default,
        _ handler: @escaping @MainActor (Notification) -> Void
    ) {
        let token = center.addObserver(forName: name, object: object, queue: nil) { notification in
            MainActor.assumeIsolatedNonSendable(notification, handler)
        }
        nameTokens.append((center, token))
    }

    func removeAll() {
        for (center, token) in tokens {
            center.removeObserver(token)
        }
        tokens.removeAll()
        for (center, token) in nameTokens {
            center.removeObserver(token)
        }
        nameTokens.removeAll()
    }

    isolated deinit {
        removeAll()
    }
}

extension View {
    /// Run `action` on the main actor for each `type` message (posted with `subject`, when given)
    /// while the view is on screen. The typed replacement for `.onReceive(center.publisher(for:))`.
    func onMessage<M: NotificationCenter.MainActorMessage>(
        _ type: M.Type,
        of subject: M.Subject? = nil,
        perform action: @escaping @MainActor (M) -> Void
    ) -> some View where M.Subject: AnyObject {
        modifier(MessageObserverModifier(subject: subject, action: action))
    }
}

private struct MessageObserverModifier<M: NotificationCenter.MainActorMessage>: ViewModifier
where M.Subject: AnyObject {
    let subject: M.Subject?
    let action: @MainActor (M) -> Void

    /// Holds the latest action so the observation, registered once, always calls the current one.
    @MainActor
    private final class Handler {
        var action: (@MainActor (M) -> Void)?
        let observers = MessageObservers()
    }

    @State private var handler = Handler()

    private var subjectID: ObjectIdentifier? {
        subject.map { ObjectIdentifier($0) }
    }

    func body(content: Content) -> some View {
        handler.action = action
        return content
            .onAppear { start() }
            .onDisappear { handler.observers.removeAll() }
            .onChange(of: subjectID) { start() }
    }

    private func start() {
        let handler = self.handler
        handler.observers.removeAll()
        handler.observers.observe(M.self, of: subject) { [weak handler] message in
            handler?.action?(message)
        }
    }
}

extension View {
    /// Run `action` on the main actor for each `name` system notification posted on the main
    /// thread while the view is on screen. The replacement for `.onReceive(center.publisher(for:))`
    /// until AppKit's typed messages (macOS 27) can be used with `onMessage`.
    func onNotification(
        _ name: Notification.Name,
        perform action: @escaping @MainActor (Notification) -> Void
    ) -> some View {
        modifier(NotificationObserverModifier(name: name, action: action))
    }
}

private struct NotificationObserverModifier: ViewModifier {
    let name: Notification.Name
    let action: @MainActor (Notification) -> Void

    /// Holds the latest action so the observation, registered once, always calls the current one.
    @MainActor
    private final class Handler {
        var action: (@MainActor (Notification) -> Void)?
        let observers = MessageObservers()
    }

    @State private var handler = Handler()

    func body(content: Content) -> some View {
        handler.action = action
        return content
            .onAppear { start() }
            .onDisappear { handler.observers.removeAll() }
            .onChange(of: name) { start() }
    }

    private func start() {
        let handler = self.handler
        handler.observers.removeAll()
        handler.observers.observe(name) { [weak handler] notification in
            handler?.action?(notification)
        }
    }
}
