import Foundation

extension UserDefaults {
    static var termiSuite: String? {
        #if DEBUG
        ProcessInfo.processInfo.environment["GHOSTTY_USER_DEFAULTS_SUITE"]
        #else
        nil
        #endif
    }

    static var termi: UserDefaults {
        termiSuite.flatMap(UserDefaults.init(suiteName:)) ?? .standard
    }
}
