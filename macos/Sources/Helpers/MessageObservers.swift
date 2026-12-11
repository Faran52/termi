import Foundation
import SwiftUI

/// Owns typed `NotificationCenter` observations (`MainActorMessage`) and removes them when it is
/// released or when `removeAll()` is called. Handlers that use the owner must capture it weakly.
@MainActor
final class MessageObservers {
    private var tokens: [(NotificationCenter, NotificationCenter.ObservationToken)] = []

    /// Observe `type`, optionally only when posted with `subject`.
    func observe<M: NotificationCenter.MainActorMessage>(
        _ type: M.Type,
        of subject: M.Subject? = nil,
        center: NotificationCenter = .default,
        _ handler: @escaping @MainActor (M) -> Void
    ) where M.Subject: AnyObject {
        tokens.append((center, center.addObserver(of: subject, for: type, using: handler)))
    }

    func removeAll() {
        for (center, token) in tokens {
            center.removeObserver(token)
        }
        tokens.removeAll()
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
