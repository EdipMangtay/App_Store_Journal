import AppKit
import CoreGraphics
import Darwin

@main struct VerifyInstalledApplication {
    /// Minimum main-window dimensions matching `LiquidityEdgeApp.swift` (`.frame(minWidth: 1024, minHeight: 680)`).
    /// GitHub Actions macOS virtual displays are commonly 1024×768 (`visibleFrame` width = 1024 px), so checking
    /// for >1024 px falsely rejects a healthy main window clamped to the virtual display.
    static let minimumMainWindowWidth: Double = 1024
    static let minimumMainWindowHeight: Double = 680

    @MainActor static func main() async throws {
        setbuf(stdout, nil)
        setbuf(stderr, nil)
        guard CommandLine.arguments.count == 2 else {
            throw NSError(domain: "InstallerTest", code: 1, userInfo: [NSLocalizedDescriptionKey: "Pass the installed application path."])
        }
        let url = URL(fileURLWithPath: CommandLine.arguments[1]).standardizedFileURL
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        configuration.activates = true
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("journal-install-test-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        configuration.environment = ProcessInfo.processInfo.environment.merging(["JOURNAL_TEST_DATA_DIR": directory.path]) { _, new in new }

        let screenInfo = NSScreen.screens.enumerated().map { idx, scr in
            "screen[\(idx)] frame=\(Int(scr.frame.width))x\(Int(scr.frame.height)) visible=\(Int(scr.visibleFrame.width))x\(Int(scr.visibleFrame.height))"
        }.joined(separator: ", ")
        print("Display environment: \(screenInfo.isEmpty ? "no screens reported" : screenInfo)")

        let application: NSRunningApplication = try await withCheckedThrowingContinuation { continuation in
            NSWorkspace.shared.openApplication(at: url, configuration: configuration) { application, error in
                if let error { continuation.resume(throwing: error) }
                else if let application { continuation.resume(returning: application) }
                else { continuation.resume(throwing: NSError(domain: "InstallerTest", code: 2)) }
            }
        }
        guard application.bundleURL?.standardizedFileURL == url else {
            throw NSError(domain: "InstallerTest", code: 3, userInfo: [NSLocalizedDescriptionKey: "LaunchServices opened a different application: \(application.bundleURL?.path ?? "nil")"])
        }
        defer { application.terminate() }
        let pid = application.processIdentifier
        print("Checking launched app PID \(pid)")

        let storePath = directory.appendingPathComponent("Journal.store").path
        var lastObservedWindows: [String] = []
        for _ in 0..<60 {
            if application.isTerminated {
                throw NSError(domain: "InstallerTest", code: 4, userInfo: [NSLocalizedDescriptionKey: "The installed app exited during launch (PID \(pid))."])
            }
            let allWindows = CGWindowListCopyWindowInfo([.optionAll, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
            let appWindows = allWindows.filter { ($0[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value == pid }
            lastObservedWindows = appWindows.compactMap { window in
                let layer = (window[kCGWindowLayer as String] as? NSNumber)?.intValue ?? -1
                guard let bounds = window[kCGWindowBounds as String] as? [String: Any],
                      let w = (bounds["Width"] as? NSNumber)?.doubleValue,
                      let h = (bounds["Height"] as? NSNumber)?.doubleValue else { return nil }
                return "layer=\(layer) \(Int(w))x\(Int(h))"
            }
            let visibleMainWindow = appWindows.contains { window in
                let layer = (window[kCGWindowLayer as String] as? NSNumber)?.intValue ?? -1
                guard layer == 0,
                      let bounds = window[kCGWindowBounds as String] as? [String: Any],
                      let width = (bounds["Width"] as? NSNumber)?.doubleValue,
                      let height = (bounds["Height"] as? NSNumber)?.doubleValue else { return false }
                return width >= minimumMainWindowWidth && height >= minimumMainWindowHeight
            }
            if application.isFinishedLaunching && visibleMainWindow {
                try await Task.sleep(nanoseconds: 2_000_000_000)
                guard !application.isTerminated else {
                    throw NSError(domain: "InstallerTest", code: 5, userInfo: [NSLocalizedDescriptionKey: "The installed app terminated within 2 seconds after window creation."])
                }
                guard FileManager.default.fileExists(atPath: storePath) else {
                    throw NSError(domain: "InstallerTest", code: 7, userInfo: [NSLocalizedDescriptionKey: "The fresh local journal was not created at \(storePath)."])
                }
                print("PASS: installed app launched cleanly (windows: \(lastObservedWindows.joined(separator: ", "))) and created fresh Journal.store: \(url.path)")
                return
            }
            try await Task.sleep(nanoseconds: 500_000_000)
        }

        let storeExists = FileManager.default.fileExists(atPath: storePath)
        let diag = "finishedLaunching=\(application.isFinishedLaunching), terminated=\(application.isTerminated), storeCreated=\(storeExists), observedWindows=[\(lastObservedWindows.joined(separator: ", "))], screens=[\(screenInfo)]"
        throw NSError(domain: "InstallerTest", code: 6, userInfo: [NSLocalizedDescriptionKey: "The installed app did not create a normal-layer main window (>=\(Int(minimumMainWindowWidth))x\(Int(minimumMainWindowHeight))) within 30 seconds. Diagnostics: \(diag)"])
    }
}
