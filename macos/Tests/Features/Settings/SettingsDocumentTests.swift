import Foundation
import Testing

@testable import Termi

/// Tests for `SettingsDocument`, which edits settings.json key by key and
/// keeps comments, order and layout.
struct SettingsDocumentTests {
    private func set(_ text: String, _ key: String, _ value: SettingsValue) throws -> String {
        var doc = SettingsDocument(text: text)
        try doc.set(key, to: value)
        // The result must still parse.
        _ = try doc.values()
        return doc.text
    }

    @Test func replacesValueAndKeepsComments() throws {
        let text = """
        {
          // Font
          "font-size": 14.5, // trailing note
          "theme": "Nord"
        }
        """
        #expect(try set(text, "font-size", .number(16)) == """
        {
          // Font
          "font-size": 16, // trailing note
          "theme": "Nord"
        }
        """)
    }

    @Test func replacesNestedValue() throws {
        let text = "{\n  \"font-family\": [\"A\", \"B /* x */\"], // c\n  \"x\": 1\n}\n"
        #expect(try set(text, "font-family", .string("C")) == "{\n  \"font-family\": \"C\", // c\n  \"x\": 1\n}\n")
    }

    @Test func appendsAfterLastMemberWithoutComma() throws {
        let text = "{\n    \"a\": true // note\n}\n"
        #expect(try set(text, "b", .string("x")) == "{\n    \"a\": true, // note\n    \"b\": \"x\"\n}\n")
    }

    @Test func appendsAfterTrailingComma() throws {
        let text = "{\n  \"a\": 1,\n}"
        #expect(try set(text, "b", .bool(false)) == "{\n  \"a\": 1,\n  \"b\": false\n}")
    }

    @Test func appendsAfterBlockComment() throws {
        let text = "{\n  \"a\": 1\n  /* end */\n}"
        #expect(try set(text, "b", .null) == "{\n  \"a\": 1,\n  /* end */\n  \"b\": null\n}")
    }

    @Test func fillsEmptyAndBlankFiles() throws {
        #expect(try set("{}", "a", .number(0.5)) == "{\n  \"a\": 0.5\n}")
        #expect(try set("", "a", .number(1)) == "{\n  \"a\": 1\n}\n")
    }

    @Test func replacesEveryDuplicate() throws {
        let text = "{ \"a\": 1, \"a\": 2 }"
        #expect(try set(text, "a", .string("z")) == "{ \"a\": \"z\", \"a\": \"z\" }")
    }

    @Test func ignoresKeysInsideStringsAndComments() throws {
        let text = "{\n  // \"a\": 1\n  \"b\": \"\\\"a\\\": 2\"\n}"
        let result = try set(text, "a", .number(3))
        #expect(result.hasSuffix("\"b\": \"\\\"a\\\": 2\",\n  \"a\": 3\n}"))
        #expect(result.contains("// \"a\": 1"))
    }

    @Test func literals() {
        #expect(SettingsValue.number(0.7000001).literal == "0.7")
        #expect(SettingsValue.number(13).literal == "13")
        #expect(SettingsValue.number(14.5).literal == "14.5")
        #expect(SettingsValue.string("a \"b\"\\").literal == "\"a \\\"b\\\"\\\\\"")
        #expect(SettingsValue.strings(["A", "B"]).literal == "[\"A\", \"B\"]")
    }

    @Test func rejectsNonObjects() {
        var doc = SettingsDocument(text: "[1]")
        #expect(throws: SettingsDocument.ParseError.notAnObject) { try doc.set("a", to: .null) }
        doc = SettingsDocument(text: "{ \"a\": 1 \"b\": 2 }")
        #expect(throws: SettingsDocument.ParseError.unexpected("\"", line: 1)) { try doc.set("a", to: .null) }
    }

    @Test func valuesAllowCommentsAndTrailingCommas() throws {
        let doc = SettingsDocument(text: "{\n  // c\n  \"a\": 1, /* d */\n  \"b\": [\"x\",],\n}")
        let values = try doc.values()
        #expect(values["a"] as? Int == 1)
        #expect(values["b"] as? [String] == ["x"])
    }
}
