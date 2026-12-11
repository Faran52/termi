//
//  TermiTitleUITests.swift
//  TermiUITests
//
//  Created by luca on 13.10.2025.
//

import XCTest

final class TermiTitleUITests: TermiCustomConfigCase {
    override func setUp() async throws {
        try await super.setUp()
        try updateConfig(#"title = "TermiUITestsLaunchTests""#)
    }

    @MainActor
    func testTitle() throws {
        let app = try termiApplication()
        app.launch()

        XCTAssertEqual(app.windows.firstMatch.title, "TermiUITestsLaunchTests", "Oops, `title=` doesn't work!")
    }
}
