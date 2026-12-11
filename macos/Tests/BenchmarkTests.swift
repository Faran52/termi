import Foundation
import Testing
import TermiKit

extension Tag {
    @Tag static var benchmark: Self
}

/// The whole idea behind these benchmarks is that they're run by right-clicking
/// in Xcode and using "Profile" to open them in instruments. They aren't meant to
/// be run in general.
///
/// When running them, set the `if:` to `true`. There's probably a better
/// programmatic way to do this but I don't know it yet! Point `TERMI_BENCH_DATA`
/// at the input file.
@Suite(
    "Benchmarks",
    .enabled(if: false),
    .tags(.benchmark)
)
struct BenchmarkTests {
    @Test func example() async throws {
        termi_benchmark_cli(
            "terminal-stream",
            "--data=\(ProcessInfo.processInfo.environment["TERMI_BENCH_DATA"] ?? "bug.osc.txt")")
    }
}
