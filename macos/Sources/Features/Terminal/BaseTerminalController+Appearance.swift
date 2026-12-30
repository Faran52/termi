import AppKit
import TermiKit

/// Keeps the surfaces' light/dark scheme and the window's bell state up to date.
extension BaseTerminalController {
    // MARK: - Surface Color Scheme

    /// Update the surface tree's color scheme only when it actually changes.
    ///
    /// Calling ``termi_surface_set_color_scheme`` triggers
    /// ``syncAppearance(_:)`` via notification,
    /// so we avoid redundant calls.
    func updateColorSchemeForSurfaceTree() {
        /// Derive the target scheme from `window-theme` or system appearance.
        /// We set the scheme on surfaces so they pick the correct theme
        /// and let ``syncAppearance(_:)`` update the window accordingly.
        ///
        /// Using App's effectiveAppearance here to prevent incorrect updates.
        let themeAppearance = NSApplication.shared.effectiveAppearance
        let scheme: termi_color_scheme_e
        if themeAppearance.isDark {
            scheme = TERMI_COLOR_SCHEME_DARK
        } else {
            scheme = TERMI_COLOR_SCHEME_LIGHT
        }
        guard scheme != appliedColorScheme else {
            return
        }
        for surfaceView in surfaceTree {
            if let surface = surfaceView.surface {
                termi_surface_set_color_scheme(surface, scheme)
            }
        }
        appliedColorScheme = scheme
    }

    // MARK: Bell Observation

    /// Posts an app-wide message whenever this terminal window's aggregate
    /// bell state changes.
    func setupBellObservation() {
        bellStateTask = Task { @MainActor [weak self] in
            var last: Bool?
            let hasBells = Observations { [weak self] in
                self?.surfaceTree.contains { $0.bell } ?? false
            }
            for await hasBell in hasBells {
                guard let self else { return }
                guard hasBell != last else { continue }
                last = hasBell
                bell = hasBell
                NotificationCenter.default.post(
                    Termi.Message.WindowBellDidChange(controller: self, hasBell: hasBell),
                    subject: self)
            }
        }
    }
}
