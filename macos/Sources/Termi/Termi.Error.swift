extension Termi {
    /// Possible errors from internal Termi calls.
    enum Error: Swift.Error, CustomLocalizedStringResourceConvertible {
        case apiFailed

        var localizedStringResource: LocalizedStringResource {
            switch self {
            case .apiFailed: return "libtermi API call failed"
            }
        }
    }
}
