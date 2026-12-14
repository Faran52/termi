#if DEBUG
import Foundation

extension UpdateSimulator {
    /// Debug builds only: when TERMI_SIMULATE_UPDATE names a scenario (for
    /// example `happyPath` or `error`), run it at launch. Lets the update pill
    /// be checked in debug builds, where the real updater is off.
    @MainActor
    static func debugSimulateAtLaunch(with viewModel: UpdateViewModel) {
        guard let name = ProcessInfo.processInfo.environment["TERMI_SIMULATE_UPDATE"],
              let scenario = UpdateSimulator(rawValue: name)
        else { return }
        scenario.simulate(with: viewModel)
    }
}
#endif
