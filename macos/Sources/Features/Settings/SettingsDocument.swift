import Foundation

/// A JSON value the Settings page writes into settings.json.
enum SettingsValue: Equatable {
    case string(String)
    case number(Double)
    case bool(Bool)
    case strings([String])
    case null

    /// The value as JSON text.
    var literal: String {
        switch self {
        case .string(let s): return Self.quote(s)
        case .number(let n): return Self.format(n)
        case .bool(let b): return b ? "true" : "false"
        case .strings(let list): return "[" + list.map(Self.quote).joined(separator: ", ") + "]"
        case .null: return "null"
        }
    }

    private static func quote(_ s: String) -> String {
        var out = "\""
        for scalar in s.unicodeScalars {
            switch scalar {
            case "\"": out += "\\\""
            case "\\": out += "\\\\"
            case "\n": out += "\\n"
            case "\r": out += "\\r"
            case "\t": out += "\\t"
            case let c where c.value < 0x20: out += String(format: "\\u%04x", c.value)
            default: out.unicodeScalars.append(scalar)
            }
        }
        return out + "\""
    }

    /// Integral numbers without a fraction, others with at most two decimals.
    private static func format(_ n: Double) -> String {
        let rounded = (n * 100).rounded() / 100
        if rounded == rounded.rounded() { return String(Int(rounded)) }
        var s = String(format: "%.2f", rounded)
        while s.hasSuffix("0") { s.removeLast() }
        return s
    }
}

/// The text of settings.json (JSON with comments and trailing commas), edited
/// key by key so the user's comments, order and layout stay as they are.
struct SettingsDocument {
    enum ParseError: Error, Equatable {
        case notAnObject
        case unexpectedEnd
        case unexpected(Character, line: Int)
    }

    private(set) var text: String

    init(text: String) {
        self.text = text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "{}\n" : text
    }

    /// The top-level values, parsed with comments and trailing commas allowed.
    func values() throws -> [String: Any] {
        let object = try JSONSerialization.jsonObject(
            with: Data(text.utf8),
            options: [.json5Allowed, .fragmentsAllowed])
        guard let dict = object as? [String: Any] else { throw ParseError.notAnObject }
        return dict
    }

    /// Sets a top-level key. Every existing occurrence gets the new value; a
    /// missing key is appended as the last member.
    mutating func set(_ key: String, to value: SettingsValue) throws {
        var bytes = Array(text.utf8)
        let object = try Self.scan(bytes)
        let literal = Array(value.literal.utf8)
        let matches = object.members.filter { $0.key == key }

        if !matches.isEmpty {
            for member in matches.reversed() {
                bytes.replaceSubrange(member.value, with: literal)
            }
        } else {
            let indent = object.members.first.map { Self.indent(bytes, before: $0.keyStart) } ?? Array("  ".utf8)
            let entry = Array("\n".utf8) + indent + Array("\"\(key)\": ".utf8) + literal

            // Insert after the last thing before the closing brace (a value,
            // a trailing comma or a comment), then add a comma after the old
            // last member if it has none.
            var end = object.close
            while end > object.open + 1, Self.isSpace(bytes[end - 1]) { end -= 1 }
            bytes.replaceSubrange(end..<object.close, with: entry + Array("\n".utf8))
            if let last = object.members.last, !last.hasComma {
                bytes.insert(UInt8(ascii: ","), at: last.value.upperBound)
            }
        }

        text = String(bytes: bytes, encoding: .utf8) ?? text
    }

    // MARK: - Scanning

    private struct Member {
        let key: String
        let keyStart: Int
        let value: Range<Int>
        let hasComma: Bool
    }

    private struct Object {
        let open: Int
        let close: Int
        let members: [Member]
    }

    private static func scan(_ b: [UInt8]) throws -> Object {
        var i = 0
        try skipTrivia(b, &i)
        guard i < b.count, b[i] == UInt8(ascii: "{") else { throw ParseError.notAnObject }
        let open = i
        i += 1

        var members: [Member] = []
        while true {
            try skipTrivia(b, &i)
            guard i < b.count else { throw ParseError.unexpectedEnd }
            if b[i] == UInt8(ascii: "}") { return Object(open: open, close: i, members: members) }

            let keyStart = i
            guard b[i] == UInt8(ascii: "\"") else { throw unexpected(b, i) }
            try skipString(b, &i)
            let key = String(bytes: b[(keyStart + 1)..<(i - 1)], encoding: .utf8) ?? ""

            try skipTrivia(b, &i)
            guard i < b.count, b[i] == UInt8(ascii: ":") else { throw i < b.count ? unexpected(b, i) : .unexpectedEnd }
            i += 1
            try skipTrivia(b, &i)
            let valueStart = i
            try skipValue(b, &i)
            let value = valueStart..<i

            try skipTrivia(b, &i)
            guard i < b.count else { throw ParseError.unexpectedEnd }
            let hasComma = b[i] == UInt8(ascii: ",")
            if hasComma {
                i += 1
            } else if b[i] != UInt8(ascii: "}") {
                throw unexpected(b, i)
            }
            members.append(Member(key: key, keyStart: keyStart, value: value, hasComma: hasComma))
        }
    }

    private static func skipValue(_ b: [UInt8], _ i: inout Int) throws {
        guard i < b.count else { throw ParseError.unexpectedEnd }
        switch b[i] {
        case UInt8(ascii: "\""):
            try skipString(b, &i)
        case UInt8(ascii: "{"), UInt8(ascii: "["):
            var depth = 0
            while i < b.count {
                switch b[i] {
                case UInt8(ascii: "\""):
                    try skipString(b, &i)
                    continue
                case UInt8(ascii: "/"):
                    try skipTrivia(b, &i)
                    continue
                case UInt8(ascii: "{"), UInt8(ascii: "["):
                    depth += 1
                case UInt8(ascii: "}"), UInt8(ascii: "]"):
                    depth -= 1
                default:
                    break
                }
                i += 1
                if depth == 0 { return }
            }
            throw ParseError.unexpectedEnd
        default:
            let start = i
            while i < b.count, !isSpace(b[i]), ![UInt8(ascii: ","), UInt8(ascii: "}"), UInt8(ascii: "/")].contains(b[i]) {
                i += 1
            }
            if i == start { throw unexpected(b, i) }
        }
    }

    private static func skipString(_ b: [UInt8], _ i: inout Int) throws {
        i += 1
        while i < b.count {
            switch b[i] {
            case UInt8(ascii: "\\"): i += 2
            case UInt8(ascii: "\""): i += 1; return
            default: i += 1
            }
        }
        throw ParseError.unexpectedEnd
    }

    /// Skips whitespace, `// line` and `/* block */` comments.
    private static func skipTrivia(_ b: [UInt8], _ i: inout Int) throws {
        while i < b.count {
            if isSpace(b[i]) {
                i += 1
            } else if b[i] == UInt8(ascii: "/"), i + 1 < b.count, b[i + 1] == UInt8(ascii: "/") {
                while i < b.count, b[i] != UInt8(ascii: "\n") { i += 1 }
            } else if b[i] == UInt8(ascii: "/"), i + 1 < b.count, b[i + 1] == UInt8(ascii: "*") {
                i += 2
                while i + 1 < b.count, !(b[i] == UInt8(ascii: "*") && b[i + 1] == UInt8(ascii: "/")) { i += 1 }
                guard i + 1 < b.count else { throw ParseError.unexpectedEnd }
                i += 2
            } else {
                return
            }
        }
    }

    private static func isSpace(_ c: UInt8) -> Bool {
        c == UInt8(ascii: " ") || c == UInt8(ascii: "\t") || c == UInt8(ascii: "\n") || c == UInt8(ascii: "\r")
    }

    /// The whitespace between the start of the line and `index`.
    private static func indent(_ b: [UInt8], before index: Int) -> [UInt8] {
        var start = index
        while start > 0, b[start - 1] == UInt8(ascii: " ") || b[start - 1] == UInt8(ascii: "\t") { start -= 1 }
        return Array(b[start..<index])
    }

    private static func unexpected(_ b: [UInt8], _ i: Int) -> ParseError {
        let line = b[..<i].reduce(1) { $1 == UInt8(ascii: "\n") ? $0 + 1 : $0 }
        return .unexpected(Character(Unicode.Scalar(b[i])), line: line)
    }
}
