import Foundation
import Testing
@testable import Termi

@Suite
struct ProjectTabColorsTests {
    private let project = ProjectTabColors.Project(folder: "/work/app", isRepository: true)

    private func withColors(_ body: (ProjectTabColors) throws -> Void) throws {
        let suite = "ProjectTabColorsTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        try body(ProjectTabColors(defaults: defaults))
    }

    @Test func remembersAPickedColour() throws {
        try withColors { colors in
            #expect(colors.color(for: project, mode: .remember) == .none)
            colors.remember(.green, for: project)
            #expect(colors.color(for: project, mode: .remember) == .green)
            #expect(colors.color(for: project, mode: .off) == .none)
            #expect(colors.color(for: nil, mode: .remember) == .none)
        }
    }

    @Test func automaticColourIsStableAndNoneOverridesIt() throws {
        try withColors { colors in
            let color = colors.color(for: project, mode: .automatic)
            #expect(color != .none)
            #expect(color == ProjectTabColors.automaticColor(for: project.folder))
            colors.remember(.none, for: project)
            #expect(colors.color(for: project, mode: .automatic) == .none)
            // A folder outside git gets no colour of its own.
            #expect(colors.color(for: .init(folder: "/tmp/x", isRepository: false), mode: .automatic) == .none)
        }
    }

    @Test func homeAndRootAreNoProjects() {
        let home = "/nonexistent-home"
        #expect(ProjectTabColors.project(of: home, home: home) == nil)
        #expect(ProjectTabColors.project(of: "/", home: home) == nil)
        #expect(ProjectTabColors.project(of: home + "/a", home: home)?.folder == home + "/a")
    }
}
