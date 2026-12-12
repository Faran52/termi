import Cocoa
import SwiftUI
import TermiKit

// MARK: Clipboard Confirmation

extension BaseTerminalController {
    /// Presents clipboard confirmations requested by surfaces in this controller.
    func setupClipboardConfirmationObservation() {
        clipboardConfirmationTask = Task { @MainActor [weak self] in
            // Key requests by the stable value-type ID so the loop does not
            // extend any SurfaceView's lifetime. Observations delivers changes
            // after the libtermi callback that set them has returned, so
            // completing a request cannot invalidate that callback's state.
            var previous: [Termi.SurfaceView.ID: Termi.ClipboardConfirmationRequest?] = [:]
            let requests = Observations { [weak self] in
                Dictionary(
                    (self?.surfaceTree ?? .init()).map { ($0.id, $0.pendingClipboardConfirmation) },
                    uniquingKeysWith: { first, _ in first })
            }
            for await current in requests {
                guard let self else { return }
                for (id, request) in current {
                    // Only surfaces that are new to the tree or whose request changed.
                    if let old = previous[id], old === request { continue }
                    guard let surface = surfaceTree.first(where: { $0.id == id }) else { continue }
                    onConfirmClipboardRequest(request, for: surface)
                }
                previous = current
            }
        }
    }

    private func onConfirmClipboardRequest(
        _ request: Termi.ClipboardConfirmationRequest?,
        for target: Termi.SurfaceView
    ) {
        guard let request else {
            guard target.pendingClipboardConfirmation == nil,
                  let confirmation = clipboardConfirmation,
                  confirmation.confirmation.surface === target else { return }
            dismissClipboardConfirmation(confirmation)
            return
        }

        // Ignore values queued before a newer request replaced them.
        guard target.pendingClipboardConfirmation === request else { return }

        // SurfaceView.didSet has already cancelled the request that this one
        // replaced. If that request owns the visible sheet, update the sheet
        // in place. Dismissing it would briefly return focus to the terminal,
        // which can produce another request and repeat the cycle. Requests
        // from other surfaces cannot replace a window-modal sheet.
        if let confirmation = clipboardConfirmation {
            if confirmation.confirmation === request { return }
            guard confirmation.confirmation.surface === target else {
                target.pendingClipboardConfirmation = nil
                return
            }
            confirmation.replaceConfirmation(with: request)
            return
        }

        // A clipboard confirmation can originate from a surface that isn't
        // focused. Presenting its sheet immediately would bring that surface's
        // window or tab forward and steal focus. Signal that it needs attention,
        // retain the request on the surface, and present it only after the
        // surface gains focus.
        if !target.focused {
            if !target.bell {
                NotificationCenter.default.post(Termi.Message.BellDidRing(surface: target), subject: target)
            }
            return
        }

        // Preserve the prior behavior for confirmation types other than an
        // OSC 52 read: only the controller's selected surface may present it.
        guard target == focusedSurface else {
            target.pendingClipboardConfirmation = nil
            return
        }
        _ = presentClipboardConfirmation(request)
    }

    private func presentClipboardConfirmation(
        _ request: Termi.ClipboardConfirmationRequest
    ) -> Bool {
        guard clipboardConfirmation == nil, let window else { return false }

        clipboardConfirmation = ClipboardConfirmationController(
            confirmation: request,
            delegate: self
        )
        window.beginSheet(clipboardConfirmation!.window!)
        return true
    }

    private func dismissClipboardConfirmation(
        _ confirmation: ClipboardConfirmationController
    ) {
        guard clipboardConfirmation === confirmation else { return }
        clipboardConfirmation = nil
        if let confirmationWindow = confirmation.window {
            window?.endSheet(confirmationWindow)
        }
    }

    func presentPendingClipboardConfirmation(for target: Termi.SurfaceView) {
        guard target.focused,
              target == focusedSurface,
              let request = target.pendingClipboardConfirmation else { return }
        onConfirmClipboardRequest(request, for: target)
    }

    func cancelPendingClipboardConfirmation(for target: Termi.SurfaceView) {
        if let confirmation = clipboardConfirmation,
           confirmation.confirmation.surface === target {
            dismissClipboardConfirmation(confirmation)
        }
        target.pendingClipboardConfirmation = nil
    }

    func clipboardConfirmationComplete(_ action: ClipboardConfirmationView.Action, remember: Bool) {
        // End our clipboard confirmation no matter what
        guard let cc = self.clipboardConfirmation else { return }
        dismissClipboardConfirmation(cc)

        switch action {
        case .cancel:
            cc.confirmation.cancel()
        case .confirm:
            cc.confirmation.complete(remember: remember)
        }

        // Clear only if this is still the surface's current request. Completing
        // the request may synchronously cause a newer request to replace it.
        if let target = cc.confirmation.surface,
           target.pendingClipboardConfirmation === cc.confirmation {
            target.pendingClipboardConfirmation = nil
        }
    }
}
