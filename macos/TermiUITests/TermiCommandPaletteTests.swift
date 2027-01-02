//
//  TermiCommandPaletteTests.swift
//  Termi
//
//  Created by Lukas on 19.03.2026.
//

import XCTest

final class TermiCommandPaletteTests: TermiCustomConfigCase {
    @MainActor func testDismissingCommandPalette() async throws {
        // A small, fixed window: the palette then fills the window up to its
        // padding, the tightest case for clicking outside it. Without this the
        // window reuses whatever frame an earlier test saved.
        try updateConfig(
            """
            window-width = 40
            window-height = 20
            """
        )
        let app = try termiApplication()
        app.launch()

        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 5), "New window should appear")

        app.menuItems["Command Palette"].firstMatch.click()

        let clearScreenButton = app.buttons
            .containing(NSPredicate(format: "label CONTAINS[c] 'Clear Screen'"))
            .firstMatch

        XCTAssertTrue(clearScreenButton.waitForExistence(timeout: 5), "Command Palette should appear")

        // Click inside the window, in the margin left of the palette. (An
        // offset from the row can land outside a small window.)
        let window = app.windows.firstMatch
        window.coordinate(withNormalizedOffset: .zero)
            .withOffset(.init(dx: 8, dy: clearScreenButton.frame.midY - window.frame.minY))
            .click()

        XCTAssertTrue(clearScreenButton.waitForNonExistence(timeout: 5), "Command Palette should disappear after clicking outside")

        app.typeKey("p", modifierFlags: [.command, .shift])

        XCTAssertTrue(clearScreenButton.waitForExistence(timeout: 5), "Command Palette should appear")

        app.typeKey(.escape, modifierFlags: [])

        XCTAssertTrue(clearScreenButton.waitForNonExistence(timeout: 5), "Command Palette should disappear after typing escape")

        app.typeKey("p", modifierFlags: [.command, .shift])

        XCTAssertTrue(clearScreenButton.waitForExistence(timeout: 5), "Command Palette should appear")

        app.typeKey(.enter, modifierFlags: [])

        XCTAssertTrue(clearScreenButton.waitForNonExistence(timeout: 5), "Command Palette should disappear after submitting query")

        app.typeKey("p", modifierFlags: [.command, .shift])

        XCTAssertTrue(clearScreenButton.waitForExistence(timeout: 5), "Command Palette should appear")

        app.typeText("Clear Screen")
        app.typeKey(.enter, modifierFlags: [])

        XCTAssertTrue(clearScreenButton.waitForNonExistence(timeout: 5), "Command Palette should disappear after selecting a command by keyboard")

        app.typeKey("p", modifierFlags: [.command, .shift])
        app.typeKey(.delete, modifierFlags: [])

        XCTAssertTrue(clearScreenButton.waitForExistence(timeout: 5), "Command Palette should appear")
        clearScreenButton.click()

        XCTAssertTrue(clearScreenButton.waitForNonExistence(timeout: 5), "Command Palette should disappear after selecting a command by mouse")
    }

    @MainActor func testSelectCommandWithMouse() async throws {
        try updateConfig("confirm-close-surface = false")
        let app = try termiApplication()
        app.launch()

        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 5), "New window should appear")

        app.menuItems["Command Palette"].firstMatch.click()

        app.buttons
            .containing(NSPredicate(format: "label CONTAINS[c] 'Close All Windows'"))
            .firstMatch.click()

        XCTAssertTrue(app.windows.firstMatch.waitForNonExistence(timeout: 2), "All windows should be closed")
    }
}

