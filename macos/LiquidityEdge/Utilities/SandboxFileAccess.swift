import AppKit
import Foundation

/// App Sandbox security-scoped resource helpers for NSOpenPanel, NSSavePanel, and NSWorkspace calls.
enum SandboxFileAccess {
    static func withScopedAccess<T>(to url: URL, _ body: () throws -> T) rethrows -> T {
        let accessed = url.startAccessingSecurityScopedResource()
        defer {
            if accessed {
                url.stopAccessingSecurityScopedResource()
            }
        }
        return try body()
    }

    @MainActor @discardableResult
    static func openInWorkspace(_ url: URL) -> Bool {
        withScopedAccess(to: url) {
            NSWorkspace.shared.open(url)
        }
    }

    @MainActor
    static func revealInFinder(_ url: URL) {
        withScopedAccess(to: url) {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        }
    }
}
