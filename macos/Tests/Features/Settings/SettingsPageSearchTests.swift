import Testing

@testable import Termi

/// Tests for the Settings sidebar search, which finds a page by its title or what is on it.
struct SettingsPageSearchTests {
    private func pages(_ query: String) -> [SettingsPage] {
        SettingsPage.allCases.filter { $0.matches(query) }
    }

    @Test func emptyQueryShowsEveryPage() {
        #expect(pages("") == SettingsPage.allCases)
        #expect(pages("  ") == SettingsPage.allCases)
    }

    @Test func matchesTitleIgnoringCase() {
        #expect(pages("THEM") == [.themes])
    }

    @Test func matchesRowsOnAPage() {
        #expect(pages("clip") == [.input])
        #expect(pages("padding") == [.appearance])
        #expect(pages("quit") == [.window])
    }

    @Test func noMatchShowsNothing() {
        #expect(pages("zzz").isEmpty)
    }
}
