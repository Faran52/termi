import Foundation
import Testing
@testable import Termi

/// Tests for putting settings back to their default and for previewing themes.
@MainActor
struct SettingsModelTests {
    private func withFile(_ body: (URL) async throws -> Void) async throws {
        let file = FileManager.default.temporaryDirectory.appending(path: "termi-settings-\(UUID().uuidString).json")
        try #"{"font-size": 15, "theme": "A"}"#.write(to: file, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: file) }
        try await body(file)
    }

    @Test func aResetSettingCountsAsUnset() async throws {
        try await withFile { file in
            let model = SettingsModel(fileURL: file, onSave: {})
            #expect(model.isSet("font-size"))
            #expect(!model.isSet("cursor-style"))
            model.set("font-size", .null)
            #expect(!model.isSet("font-size"))
            model.saveNow()
            let saved = try String(contentsOf: file, encoding: .utf8)
            #expect(saved == #"{"font-size": null, "theme": "A"}"#)
        }
    }

    @Test func hoveringPreviewsOnlyTheThemeThePointerRestsOn() async throws {
        try await withFile { file in
            var shown: [String?] = []
            let model = SettingsModel(fileURL: file, onSave: {}, onPreviewTheme: { shown.append($0) })
            model.hoverTheme("B", inside: true)
            // Entering the next theme comes before leaving this one.
            model.hoverTheme("C", inside: true)
            model.hoverTheme("B", inside: false)
            try await Task.sleep(for: .milliseconds(500))
            #expect(shown == ["C"])

            model.hoverTheme("C", inside: false)
            try await Task.sleep(for: .milliseconds(500))
            #expect(shown == ["C", nil])
            model.endThemePreview()
            #expect(shown == ["C", nil])
        }
    }
}
