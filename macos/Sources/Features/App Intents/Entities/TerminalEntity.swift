import AppKit
import AppIntents
import SwiftUI
import os

private let logger = Logger(
    subsystem: Bundle.main.bundleIdentifier!,
    category: "AppIntents.TerminalEntity"
)

struct TerminalEntity: AppEntity {
    let id: UUID

    @Property(title: "Title")
    var title: String

    @Property(title: "Working Directory")
    var workingDirectory: String?

    @Property(title: "PID")
    var pid: Int?

    @Property(title: "TTY")
    var tty: String?

    @Property(title: "Kind")
    var kind: Kind

    var screenshot: NSImage?

    static var typeDisplayRepresentation: TypeDisplayRepresentation {
        TypeDisplayRepresentation(name: "Terminal")
    }

    var displayRepresentation: DisplayRepresentation {
        var rep = DisplayRepresentation(title: "\(title)")
        if let screenshot,
           let data = screenshot.tiffRepresentation {
            rep.image = .init(data: data)
        }

        return rep
    }

    /// Returns the view associated with this entity. This may no longer exist.
    @MainActor
    var surfaceView: Termi.SurfaceView? {
        Self.defaultQuery.all.first { $0.id == self.id }
    }

    @MainActor
    var surfaceModel: Termi.Surface? {
        surfaceView?.surfaceModel
    }

    static let defaultQuery = TerminalQuery()

    @MainActor
    init(_ view: Termi.SurfaceView) {
        self.id = view.id
        self.title = view.title
        self.workingDirectory = view.pwd
        self.pid = view.surfaceModel?.foregroundPID
        self.tty = view.surfaceModel?.ttyName
        if let nsImage = ImageRenderer(content: view.screenshot()).nsImage {
            self.screenshot = nsImage
        }

        // Determine the kind based on the window controller type
        if view.window?.windowController is QuickTerminalController {
            self.kind = .quick
        } else {
            self.kind = .normal
        }
    }

    /// Wait for the surface to be updated then create an entity
    ///
    /// The PTY/Config sets the title and pwd asynchronously shortly after the
    /// surface is created, so concurrently wait for the next change of each
    /// before returning.
    ///
    /// If a change never arrives, the timeout ends the wait and we fall back
    /// to the current value.
    ///
    /// Waiting for the title and pwd also gives the SurfaceView time to lay
    /// out, so the screenshot we capture afterwards reflects the rendered view.
    @MainActor
    init(view: Termi.SurfaceView) async {
        self.id = view.id
        self.tty = view.surfaceModel?.ttyName

        // Wait for both values concurrently, each bounded by its own timeout.
        async let newTitle = Self.nextChange(of: { view.title }, label: "title")
        async let newPwd = Self.nextChange(of: { view.pwd }, label: "pwd")
        let title = await newTitle ?? view.title
        let pwd = await newPwd ?? view.pwd ?? ""
        self.title = title
        self.workingDirectory = pwd

        // Wait for the title and pwd then get latest pid and screenshots.
        // This should gave SurfaceView enough time to layout in the window and we can get the most recent process's PID
        // Determine the kind based on the window controller type
        if view.window?.windowController is QuickTerminalController {
            self.kind = .quick
        } else {
            self.kind = .normal
        }

        self.pid = view.surfaceModel?.foregroundPID
        if let nsImage = ImageRenderer(content: view.screenshot()).nsImage {
            self.screenshot = nsImage
        }
    }
}

extension TerminalEntity {
    enum Kind: String, AppEnum {
        case normal
        case quick

        static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Terminal Kind")

        static let caseDisplayRepresentations: [Self: DisplayRepresentation] = [
            .normal: .init(title: "Normal"),
            .quick: .init(title: "Quick")
        ]
    }
}

struct TerminalQuery: EntityStringQuery, EnumerableEntityQuery {
    @MainActor
    func entities(for identifiers: [TerminalEntity.ID]) async throws -> [TerminalEntity] {
        return all.filter {
            identifiers.contains($0.id)
        }.map {
            TerminalEntity($0)
        }
    }

    @MainActor
    func entities(matching string: String) async throws -> [TerminalEntity] {
        return all.filter {
            $0.title.localizedCaseInsensitiveContains(string)
        }.map {
            TerminalEntity($0)
        }
    }

    @MainActor
    func allEntities() async throws -> [TerminalEntity] {
        return all.map { TerminalEntity($0) }
    }

    @MainActor
    func suggestedEntities() async throws -> [TerminalEntity] {
        return try await allEntities()
    }

    @MainActor
    var all: [Termi.SurfaceView] {
        // Find all of our terminal windows. This will include the quick terminal
        // but only if it was previously opened.
        let controllers = NSApp.windows.compactMap {
            $0.windowController as? BaseTerminalController
        }

        // Get all our surfaces
        return controllers.flatMap {
            $0.surfaceTree.root?.leaves() ?? []
        }
    }
}

extension TerminalEntity {
    /// Returns the next value of `value` after its current one, or nil if none
    /// arrives within one second.
    @MainActor
    fileprivate static func nextChange<T: Sendable>(
        of value: @escaping @MainActor @Sendable () -> T,
        label: String
    ) async -> T? {
        let wait = Task { @MainActor in
            var values = Observations(value).makeAsyncIterator()
            _ = await values.next(isolation: MainActor.shared)  // the current value
            return await values.next(isolation: MainActor.shared)
        }
        // Cancelling the wait ends the iteration with nil.
        let timeout = Task {
            try? await Task.sleep(for: .seconds(1))
            wait.cancel()
        }
        let result = await wait.value
        timeout.cancel()
        if result == nil {
            logger.error("failed to get terminal's \(label, privacy: .public): timeout")
        }
        return result
    }
}
