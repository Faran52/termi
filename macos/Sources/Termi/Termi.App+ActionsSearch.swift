import AppKit
import TermiKit

/// Action handlers for search.
extension Termi.App {
    static func startSearch(
        _ app: termi_app_t,
        target: termi_target_s,
        v: termi_action_start_search_s) {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("start_search does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }

            let startSearch = Termi.Action.StartSearch(c: v)
            Task { @MainActor in
                if let searchState = surfaceView.searchState {
                    if let needle = startSearch.needle, !needle.isEmpty {
                        searchState.setNeedle(needle)
                    }
                } else {
                    surfaceView.searchState = Termi.SurfaceView.SearchState(from: startSearch)
                }

                NotificationCenter.default.post(Termi.Message.SearchFocus(surface: surfaceView), subject: surfaceView)
            }

        default:
            assertionFailure()
        }
    }

    static func endSearch(
        _ app: termi_app_t,
        target: termi_target_s) -> Bool {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("end_search does nothing with an app target")
            return false

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return false }
            guard let surfaceView = self.surfaceView(from: surface) else { return false }

            Task { @MainActor in
                surfaceView.endSearch()
            }
            return true
        default:
            assertionFailure()
            return false
        }
    }

    static func searchTotal(
        _ app: termi_app_t,
        target: termi_target_s,
        v: termi_action_search_total_s) {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("search_total does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }

            let total: UInt? = v.total >= 0 ? UInt(v.total) : nil
            Task { @MainActor in
                surfaceView.searchState?.total = total
            }

        default:
            assertionFailure()
        }
    }

    static func searchSelected(
        _ app: termi_app_t,
        target: termi_target_s,
        v: termi_action_search_selected_s) {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("search_selected does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }

            let selected: UInt? = v.selected >= 0 ? UInt(v.selected) : nil
            Task { @MainActor in
                surfaceView.searchState?.selected = selected
            }

        default:
            assertionFailure()
        }
    }
}
