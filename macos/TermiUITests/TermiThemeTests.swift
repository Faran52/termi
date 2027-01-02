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
        file: StaticString = #filePath,
        line: UInt = #line
    ) async throws {
        let title = NSPredicate(format: "value == '\(windowTitle)'")
        try await assertAppearance(appearance, at: CGPoint(x: 1, y: 1), file: file, line: line) {
            (0 ..< app.windows.count).map { app.windows.element(boundBy: $0).staticTexts.element(matching: title) }
        }
    }

    /// Checks the colour at `location` of every element, retrying as above.
    @MainActor
    private func assertAppearance(
        _ appearance: XCUIDevice.Appearance,
        at location: CGPoint,
        timeout: Duration = .seconds(3),
        file: StaticString = #filePath,
        line: UInt = #line,
        of elements: () -> [XCUIElement]
    ) async throws {
        let expectDark = appearance == .dark
        let deadline = ContinuousClock.now + timeout
        while true {
            var mismatch: Double?
            for element in elements() {
                guard let imageColor = color(of: element, at: location) else {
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
                    "Expected \(expectDark ? "dark" : "light") appearance for this test, luminance \(mismatch)",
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
        try updateConfig("title=\(windowTitle) \n theme=light:GitHub Light,dark:GitHub Dark \n confirm-close-surface=false \n quit-after-last-window-closed=false")
        XCUIDevice.shared.appearance = .light
        let app = try termiApplication()
        app.launch()
        // close default window
        app.typeKey("w", modifierFlags: [.command])
        // open quick terminal
        app.menuBarItems["View"].firstMatch.click()
        app.menuItems["Quick Terminal"].firstMatch.click()
        let quickTerminal = app.windows["com.faran52.termi.quickTerminal"]
        XCTAssertTrue(quickTerminal.waitForExistence(timeout: 5), "Quick terminal should appear")
        // The middle is plain background: the shell's text is at the top.
        let middle = CGPoint(x: quickTerminal.frame.width / 2, y: quickTerminal.frame.height / 2)
        try await assertAppearance(.light, at: middle) { [quickTerminal] }
        XCUIDevice.shared.appearance = .dark
        try await assertAppearance(.dark, at: middle) { [quickTerminal] }
    }
}
