import Foundation

/// Matches the Settings search text against names; pure so it can be tested.
enum SettingsSearch {
    /// Whether every word of `query` is in one of `texts`. An empty query matches nothing.
    static func matches(_ query: String, in texts: [String]) -> Bool {
        let words = query.split(whereSeparator: \.isWhitespace)
        guard !words.isEmpty else { return false }
        return words.allSatisfy { word in texts.contains { $0.localizedCaseInsensitiveContains(word) } }
    }
}
