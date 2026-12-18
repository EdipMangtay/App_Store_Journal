import AppKit
import CoreGraphics
import Darwin

/// Direct macOS `.app` bundle launch verifier for Mac App Store builds and local verification.
/// - `--demo <AppPath>`: launches the sandboxed `Journivex.app` directly with isolated in-memory synthetic
///   demo data (`JOURNAL_LAUNCH_DEMO=1`), verifying normal-layer main window (`>= 1024x680`) and launch
///   stability without touching any real user journal container.
/// - `<AppPath>`: launches a local non-sandboxed build with an isolated temporary `JOURNAL_TEST_DATA_DIR`
///   and verifies both normal-layer window creation and fresh `Journal.store` persistence.
@main struct VerifyApplicationBundle {
    /// Minimum main-window dimensions matching `LiquidityEdgeApp.swift` (`.frame(minWidth: 1024, minHeight: 680)`).
    static let minimumMainWindowWidth: Double = 1024
    static let minimumMainWindowHeight: Double = 680

    @MainActor static func main() async throws {
        setbuf(stdout, nil)
        setbuf(stderr, nil)

        var demoMode = false
        var appPath: String?
        for arg in CommandLine.arguments.dropFirst() {
            if arg == "--demo" {
                demoMode = true
            } else if appPath == nil {
                appPath = arg
            } else {
                throw NSError(domain: "LaunchVerification", code: 1, userInfo: [NSLocalizedDescriptionKey: "Usage: verify-installed [--demo] /path/to/Journivex.app"])
            }
        }
        guard let appPath else {
            throw NSError(domain: "LaunchVerification", code: 1, userInfo: [NSLocalizedDescriptionKey: "Usage: verify-installed [--demo] /path/to/Journivex.app"])
        }

        let url = URL(fileURLWithPath: appPath).standardizedFileURL
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw NSError(domain: "LaunchVerification", code: 8, userInfo: [NSLocalizedDescriptionKey: "Application bundle not found at \(url.path)"])
        }

        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        configuration.activates = true

        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("journivex-launch-test-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        var env = ProcessInfo.processInfo.environment
        if demoMode {
            env["JOURNAL_LAUNCH_DEMO"] = "1"
        } else {
            env["JOURNAL_TEST_DATA_DIR"] = directory.path
        }
        configuration.environment = env

        let screenInfo = NSScreen.screens.enumerated().map { idx, scr in
            "screen[\(idx)] frame=\(Int(scr.frame.width))x\(Int(scr.frame.height)) visible=\(Int(scr.visibleFrame.width))x\(Int(scr.visibleFrame.height))"
        }.joined(separator: ", ")
        print("Display environment: \(screenInfo.isEmpty ? "no screens reported" : screenInfo)")
        print("Verification mode: \(demoMode ? "sandboxed isolated demo launch (JOURNAL_LAUNCH_DEMO=1)" : "isolated temporary store launch")")

        let application: NSRunningApplication = try await withCheckedThrowingContinuation { continuation in
            NSWorkspace.shared.openApplication(at: url, configuration: configuration) { application, error in
                if let error { continuation.resume(throwing: error) }
                else if let application { continuation.resume(returning: application) }
                else { continuation.resume(throwing: NSError(domain: "LaunchVerification", code: 2)) }
            }
        }
        guard application.bundleURL?.standardizedFileURL == url else {
            throw NSError(domain: "LaunchVerification", code: 3, userInfo: [NSLocalizedDescriptionKey: "LaunchServices opened a different application: \(application.bundleURL?.path ?? "nil")"])
        }
        defer { application.terminate() }
        let pid = application.processIdentifier
        print("Checking launched app PID \(pid) (bundleID: \(application.bundleIdentifier ?? "unknown"))")

        let storePath = directory.appendingPathComponent("Journal.store").path
        var lastObservedWindows: [String] = []
        for _ in 0..<60 {
            if application.isTerminated {
                throw NSError(domain: "LaunchVerification", code: 4, userInfo: [NSLocalizedDescriptionKey: "The app exited during launch (PID \(pid))."])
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
                    throw NSError(domain: "LaunchVerification", code: 5, userInfo: [NSLocalizedDescriptionKey: "The app terminated within 2 seconds after window creation."])
                }
                if !demoMode {
                    guard FileManager.default.fileExists(atPath: storePath) else {
                        throw NSError(domain: "LaunchVerification", code: 7, userInfo: [NSLocalizedDescriptionKey: "The fresh local journal was not created at \(storePath)."])
                    }
                    print("PASS: app launched cleanly (windows: \(lastObservedWindows.joined(separator: ", "))) and created fresh Journal.store: \(url.path)")
                } else {
                    print("PASS: sandboxed app launched cleanly with isolated synthetic demo data (windows: \(lastObservedWindows.joined(separator: ", "))): \(url.path)")
                }
                return
            }
            try await Task.sleep(nanoseconds: 500_000_000)
        }

        let storeExists = FileManager.default.fileExists(atPath: storePath)
        let diag = "finishedLaunching=\(application.isFinishedLaunching), terminated=\(application.isTerminated), storeCreated=\(storeExists), observedWindows=[\(lastObservedWindows.joined(separator: ", "))], screens=[\(screenInfo)]"
        throw NSError(domain: "LaunchVerification", code: 6, userInfo: [NSLocalizedDescriptionKey: "The app did not create a normal-layer main window (>=\(Int(minimumMainWindowWidth))x\(Int(minimumMainWindowHeight))) within 30 seconds. Diagnostics: \(diag)"])
    }
}
