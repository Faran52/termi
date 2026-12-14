//
//  TermiCustomConfigCase.swift
//  Termi
//
//  Created by luca on 16.10.2025.
//

import XCTest

class TermiCustomConfigCase: XCTestCase {
    /// These UI tests are slow, so they only run when asked for: from the
    /// Xcode IDE, or from the command line with `TERMI_UI_TESTS=1` in the
    /// test runner's environment
    /// (`TEST_RUNNER_TERMI_UI_TESTS=1 xcodebuild test -only-testing TermiUITests ...`).
    override class var defaultTestSuite: XCTestSuite {
        // https://lldb.llvm.org/cpp_reference/PlatformDarwin_8cpp_source.html#:~:text==%20%22-,IDE_DISABLED_OS_ACTIVITY_DT_MODE
        let env = ProcessInfo.processInfo.environment
        if env["IDE_DISABLED_OS_ACTIVITY_DT_MODE"] != nil || env["TERMI_UI_TESTS"] == "1" {
            return XCTestSuite(forTestCaseClass: Self.self)
        } else {
            return XCTestSuite(name: "Skipping \(className())")
        }
    }

    static let defaultsSuiteName: String = "TERMI_UI_TESTS"

    /// A key=value config (any path not ending in .json is read as key=value).
    private let configFile: URL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: configFile)
    }

    func updateConfig(_ newConfig: String) throws {
        try newConfig.write(to: configFile, atomically: true, encoding: .utf8)
    }

    @MainActor
    func termiApplication(defaultsSuite: String = TermiCustomConfigCase.defaultsSuiteName) throws -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments.append(contentsOf: ["-ApplePersistenceIgnoreState", "YES"])
        app.launchEnvironment["TERMI_CONFIG_PATH"] = configFile.path
        app.launchEnvironment["TERMI_USER_DEFAULTS_SUITE"] = defaultsSuite
        return app
    }
}
