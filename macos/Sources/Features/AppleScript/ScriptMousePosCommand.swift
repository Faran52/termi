import AppKit

/// Handler for the `send mouse position` AppleScript command defined in `Termi.sdef`.
///
/// Cocoa scripting instantiates this class because the command's `<cocoa>` element
/// specifies `class="TermiScriptMousePosCommand"`. The runtime calls
/// `performDefaultImplementation()` to execute the command.
@MainActor
@objc(TermiScriptMousePosCommand)
final class ScriptMousePosCommand: NSScriptCommand {
    override func performDefaultImplementation() -> Any? {
        // Cocoa scripting runs commands on the main thread.
        MainActor.assumeIsolatedNonSendable(self) { $0.runCommand() }
        return nil
    }

    private func runCommand() {
        guard NSApp.validateScript(command: self) else { return }

        guard let x = evaluatedArguments?["x"] as? Double else {
            scriptErrorNumber = errAEParamMissed
            scriptErrorString = "Missing x position."
            return
        }

        guard let y = evaluatedArguments?["y"] as? Double else {
            scriptErrorNumber = errAEParamMissed
            scriptErrorString = "Missing y position."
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

        let mods: Termi.Input.Mods
        if let modsString = evaluatedArguments?["modifiers"] as? String {
            guard let parsed = Termi.Input.Mods(scriptModifiers: modsString) else {
                scriptErrorNumber = errAECoercionFail
                scriptErrorString = "Unknown modifier in: \(modsString)"
                return
            }
            mods = parsed
        } else {
            mods = []
        }

        let mousePosEvent = Termi.Input.MousePosEvent(
            x: x,
            y: y,
            mods: mods
        )
        surface.sendMousePos(mousePosEvent)

    }
}
