//
//  TermiThemeTests.swift
//  Termi
//
//  Created by luca on 27.10.2025.
//

import AppKit
import XCTest

final class TermiThemeTests: TermiCustomConfigCase {
    let windowTitle = "TermiThemeTests"

    /// The Mac's appearance before the test; these tests change it, so
    /// tearDown puts it back. (No runsForEachTargetApplicationUIConfiguration:
    /// it changes the appearance before setUp, so the original could not be
    /// saved. Every test sets the appearance it needs instead.)
    private var savedAppearance: XCUIDevice.Appearance?

    override func setUpWithError() throws {
        try super.setUpWithError()
        savedAppearance = MainActor.assumeIsolated { XCUIDevice.shared.appearance }
    }

    override func tearDown() {
        if let savedAppearance {
            MainActor.assumeIsolated { XCUIDevice.shared.appearance = savedAppearance }
        }
        super.tearDown()
    }

    /// Checks the titlebar colour of every window, retrying for a few seconds:
    /// right after a launch, reload or appearance change the window may not
    /// have applied its appearance yet. Fails with the last colour seen.
    @MainActor
    private func assertTitlebarAppearance(
        _ appearance: XCUIDevice.Appearance,
        for app: XCUIApplication,
        title: String? = nil,
        colorLocation: CGPoint? = nil,
        timeout: Duration = .seconds(3),
        file: StaticString = #filePath,
        line: UInt = #line
    ) async throws {
        let expectDark = appearance == .dark
        let deadline = ContinuousClock.now + timeout
        while true {
            var mismatch: Double?
            for i in 0 ..< app.windows.count {
                let titleView = app.windows.element(boundBy: i).staticTexts.element(matching: NSPredicate(format: "value == '\(title ?? windowTitle)'"))
                guard let imageColor = color(of: titleView, at: colorLocation ?? CGPoint(x: 1, y: 1)) else {
                    throw XCTSkip("failed to get pixel color", file: file, line: line)
                }
                if (imageColor.luminance <= 0.5) != expectDark {
                    mismatch = imageColor.luminance
                    break
                }
            }
            guard let mismatch else { return }
            if ContinuousClock.now >= deadline {
                XCTFail(
                    "Expected \(expectDark ? "dark" : "light") appearance for this test, titlebar luminance \(mismatch)",
                    file: file, line: line)
                return
            }
            try await Task.sleep(for: .milliseconds(200))
        }
    }

    /// The colour at `location` (in the element's pixels) of an element,
    /// read from a screenshot of the display that holds it. Element
    /// screenshots fail ("Failed to create screenshot") on some external
    /// displays, full-display ones do not. XCUIScreen has no display id, so
    /// the display is matched by its size in pixels.
    @MainActor
    private func color(of element: XCUIElement, at location: CGPoint) -> NSColor? {
        let frame = element.frame // global, top-left origin of the primary display
        guard let primary = NSScreen.screens.first else { return nil }
        let point = CGPoint(x: frame.minX, y: frame.minY)
        let screens = NSScreen.screens.map { screen in
            let f = screen.frame
            return (screen, CGRect(x: f.minX, y: primary.frame.maxY - f.maxY, width: f.width, height: f.height))
        }
        guard let (nsScreen, topLeftFrame) = screens.first(where: { $0.1.contains(point) }) else { return nil }
        let scale = nsScreen.backingScaleFactor
        let pixelSize = CGSize(width: topLeftFrame.width * scale, height: topLeftFrame.height * scale)
        let candidates = [XCUIScreen.main] + XCUIScreen.screens
        for screen in candidates {
            guard let cgImage = screen.screenshot().image.cgImage(forProposedRect: nil, context: nil, hints: nil),
                  CGFloat(cgImage.width) == pixelSize.width, CGFloat(cgImage.height) == pixelSize.height
            else { continue }
            let x = Int((frame.minX - topLeftFrame.minX) * scale + location.x)
            let y = Int((frame.minY - topLeftFrame.minY) * scale + location.y)
            let color = NSBitmapImageRep(cgImage: cgImage).colorAt(x: x, y: y)
            XCTContext.runActivity(
                named: "Titlebar colour from display \"\(nsScreen.localizedName)\": luminance \(color?.luminance ?? -1)"
            ) { _ in }
            return color
        }
        return nil
    }

    /// upstream #8282
    @MainActor
    func testIssue8282() async throws {
        try updateConfig("title=\(windowTitle) \n theme=light:GitHub Light,dark:GitHub Dark")
        XCUIDevice.shared.appearance = .dark

        let app = try termiApplication()
        app.launch()
        try await assertTitlebarAppearance(.dark, for: app)
        // create a split
        app.groups["Terminal pane"].typeKey("d", modifierFlags: .command)
        // reload config
        app.typeKey(",", modifierFlags: [.command, .shift])
        try await Task.sleep(for: .seconds(0.5))
        // create a new window
        app.typeKey("n", modifierFlags: [.command])
        try await assertTitlebarAppearance(.dark, for: app)
    }

    @MainActor
    func testLightTransparentWindowThemeWithDarkTerminal() async throws {
        for systemAppearance in [XCUIDevice.Appearance.light, .dark] {
            XCUIDevice.shared.appearance = systemAppearance
            try updateConfig("title=\(windowTitle) \n window-theme=light")
            let app = try termiApplication()
            app.launch()
            try await Task.sleep(for: .seconds(0.5))
            try await assertTitlebarAppearance(.dark, for: app)
        }
    }

    @MainActor
    func testLightNativeWindowThemeWithDarkTerminal() async throws {
        for systemAppearance in [XCUIDevice.Appearance.light, .dark] {
            XCUIDevice.shared.appearance = systemAppearance
            try updateConfig("title=\(windowTitle) \n window-theme = light \n macos-titlebar-style = native")
            let app = try termiApplication()
            app.launch()
            try await assertTitlebarAppearance(.light, for: app)
        }
    }

    @MainActor
    func testReloadingLightTransparentWindowTheme() async throws {
        for systemAppearance in [XCUIDevice.Appearance.light, .dark] {
            XCUIDevice.shared.appearance = systemAppearance
            try updateConfig("title=\(windowTitle) \n ")
            let app = try termiApplication()
            app.launch()
            // default dark theme
            try await assertTitlebarAppearance(.dark, for: app)
            try updateConfig("title=\(windowTitle) \n theme=light:GitHub Light,dark:GitHub Dark \n window-theme = light")
            // reload config
            app.typeKey(",", modifierFlags: [.command, .shift])
            try await Task.sleep(for: .seconds(0.5))
            try await assertTitlebarAppearance(.light, for: app)
        }
    }

    @MainActor
    func testSwitchingSystemTheme() async throws {
        try updateConfig("title=\(windowTitle) \n theme=light:GitHub Light,dark:GitHub Dark")
        XCUIDevice.shared.appearance = .dark
        let app = try termiApplication()
        app.launch()
        try await assertTitlebarAppearance(.dark, for: app)
        XCUIDevice.shared.appearance = .light
        try await Task.sleep(for: .seconds(0.5))
        try await assertTitlebarAppearance(.light, for: app)
    }

    @MainActor
    func testReloadFromLightWindowThemeToDefaultTheme() async throws {
        try updateConfig("title=\(windowTitle) \n theme=light:GitHub Light,dark:GitHub Dark")
        XCUIDevice.shared.appearance = .light
        let app = try termiApplication()
        app.launch()
        try await assertTitlebarAppearance(.light, for: app)
        try updateConfig("title=\(windowTitle) \n ")
        // reload config
        app.typeKey(",", modifierFlags: [.command, .shift])
        try await Task.sleep(for: .seconds(0.5))
        try await assertTitlebarAppearance(.dark, for: app)
    }

    @MainActor
    func testReloadFromDefaultThemeToDarkWindowTheme() async throws {
        try updateConfig("title=\(windowTitle) \n ")
        XCUIDevice.shared.appearance = .light
        let app = try termiApplication()
        app.launch()
        try await assertTitlebarAppearance(.dark, for: app)
        try updateConfig("title=\(windowTitle) \n theme=light:GitHub Light,dark:GitHub Dark \n window-theme=dark")
        // reload config
        app.typeKey(",", modifierFlags: [.command, .shift])
        try await Task.sleep(for: .seconds(0.5))
        try await assertTitlebarAppearance(.dark, for: app)
    }

    @MainActor
    func testReloadingFromDarkThemeToSystemLightTheme() async throws {
        try updateConfig("title=\(windowTitle) \n theme=light:GitHub Light,dark:GitHub Dark \n window-theme=dark")
        XCUIDevice.shared.appearance = .light
        let app = try termiApplication()
        app.launch()
        try await assertTitlebarAppearance(.dark, for: app)
        try updateConfig("title=\(windowTitle) \n theme=light:GitHub Light,dark:GitHub Dark")
        // reload config
        app.typeKey(",", modifierFlags: [.command, .shift])
        try await Task.sleep(for: .seconds(0.5))
        try await assertTitlebarAppearance(.light, for: app)
    }

    @MainActor
    func testQuickTerminalThemeChange() async throws {
        try updateConfig("title=\(windowTitle) \n theme=light:GitHub Light,dark:GitHub Dark \n confirm-close-surface=false \n quit-after-last-window-closed=false \n macos-attach-bar=false")
        XCUIDevice.shared.appearance = .light
        let app = try termiApplication()
        app.launch()
        // close default window
        app.typeKey("w", modifierFlags: [.command])
        // open quick terminal
        app.menuBarItems["View"].firstMatch.click()
        app.menuItems["Quick Terminal"].firstMatch.click()
        let title = "Debug builds of Termi are very slow and you may experience performance problems. Debug builds are only recommended during development."
        try await assertTitlebarAppearance(.light, for: app, title: title, colorLocation: CGPoint(x: 5, y: 5)) // to avoid dark edge
        XCUIDevice.shared.appearance = .dark
        try await Task.sleep(for: .seconds(0.5))
        try await assertTitlebarAppearance(.dark, for: app, title: title, colorLocation: CGPoint(x: 5, y: 5))
    }
}
