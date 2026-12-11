import AppKit

/// Handler for the `send mouse scroll` AppleScript command defined in `Termi.sdef`.
///
/// Cocoa scripting instantiates this class because the command's `<cocoa>` element
/// specifies `class="TermiScriptMouseScrollCommand"`. The runtime calls
/// `performDefaultImplementation()` to execute the command.
@MainActor
@objc(TermiScriptMouseScrollCommand)
final class ScriptMouseScrollCommand: NSScriptCommand {
    override func performDefaultImplementation() -> Any? {
        // Cocoa scripting runs commands on the main thread.
        MainActor.assumeIsolatedNonSendable(self) { $0.runCommand() }
        return nil
    }

    private func runCommand() {
        guard NSApp.validateScript(command: self) else { return }

        guard let x = evaluatedArguments?["x"] as? Double else {
            scriptErrorNumber = errAEParamMissed
            scriptErrorString = "Missing x scroll delta."
            return
        }

        guard let y = evaluatedArguments?["y"] as? Double else {
            scriptErrorNumber = errAEParamMissed
            scriptErrorString = "Missing y scroll delta."
            return
        }

        guard let terminal = evaluatedArguments?["terminal"] as? ScriptTerminal else {
            scriptErrorNumber = errAEParamMissed
            scriptErrorString = "Missing terminal target."
            return
        }

        guard let surfaceView = terminal.surfaceView else {
            scriptErrorNumber = errAEEventFailed
            scriptErrorString = "Terminal surface is no longer available."
            return
        }

        guard let surface = surfaceView.surfaceModel else {
            scriptErrorNumber = errAEEventFailed
            scriptErrorString = "Terminal surface model is not available."
            return
        }

        let precision = evaluatedArguments?["precision"] as? Bool ?? false

        let momentum: Termi.Input.Momentum
        if let momentumCode = evaluatedArguments?["momentum"] as? UInt32 {
            switch momentumCode {
            case "SMno".fourCharCode: momentum = .none
            case "SMbg".fourCharCode: momentum = .began
            case "SMch".fourCharCode: momentum = .changed
            case "SMen".fourCharCode: momentum = .ended
            case "SMcn".fourCharCode: momentum = .cancelled
            case "SMmb".fourCharCode: momentum = .mayBegin
            case "SMst".fourCharCode: momentum = .stationary
            default: momentum = .none
            }
        } else {
            momentum = .none
        }

        let scrollEvent = Termi.Input.MouseScrollEvent(
            x: x,
            y: y,
            mods: .init(precision: precision, momentum: momentum)
        )
        surface.sendMouseScroll(scrollEvent)

    }
}
