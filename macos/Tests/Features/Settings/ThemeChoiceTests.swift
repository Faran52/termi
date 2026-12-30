import Testing
@testable import Termi

struct ThemeChoiceTests {
    @Test func darkModeHidesLightThemes() {
        for choice in [ThemeChoice.none, .single("Nord"), .pair(light: "A", dark: "B")] {
            #expect(choice.offers(dark: true, systemIsDark: true))
            #expect(!choice.offers(dark: false, systemIsDark: true))
        }
    }

    @Test func lightModeHidesDarkThemesOnlyWhenFollowingTheSystem() {
        #expect(ThemeChoice.single("Nord").offers(dark: true, systemIsDark: false))
        #expect(ThemeChoice.single("Nord").offers(dark: false, systemIsDark: false))
        let pair = ThemeChoice.pair(light: "A", dark: "B")
        #expect(!pair.offers(dark: true, systemIsDark: false))
        #expect(pair.offers(dark: false, systemIsDark: false))
    }
}
