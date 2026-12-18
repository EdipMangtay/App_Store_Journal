import SwiftUI
import AppKit

@MainActor @Observable final class AppRuntime {
    var store: JournalStore?
    var launchError: String?
    let tourManager = ProductTourManager()

    init() {
        let env = ProcessInfo.processInfo.environment
        let hasTestDir = env["JOURNAL_TEST_DATA_DIR"] != nil
        let launchDemo = env["JOURNAL_LAUNCH_DEMO"] == "1"
        tourManager.wasPreviouslyStartedAtLaunch = !hasTestDir && !launchDemo && UserDefaults.standard.bool(forKey: "journal.started")
        tourManager.sanitizeInterruptedStateOnLaunch()
        load(demo: launchDemo)
    }

    func load(demo: Bool) {
        do {
            var storageURL: URL?
            if !demo, let directory = ProcessInfo.processInfo.environment["JOURNAL_TEST_DATA_DIR"] {
                let folder = URL(fileURLWithPath: directory, isDirectory: true)
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                storageURL = folder.appendingPathComponent("Journal.store")
            }
            let newStore = try JournalStore(demo: demo, storageURL: storageURL)
            store = newStore
            launchError = nil
            if !demo && storageURL == nil {
                UserDefaults.standard.set(true, forKey: "journal.started")
            }
        } catch {
            launchError = error.localizedDescription
            store?.report(error)
        }
    }

    /// Launches the 10-step Interactive Product Tour strictly inside the isolated Demo Workspace.
    func startInteractiveTour() {
        if let realStore = store, !realStore.isDemo {
            tourManager.markWelcomeSeen(in: realStore)
        } else {
            tourManager.markWelcomeSeen()
        }
        if store?.isDemo != true {
            load(demo: true)
        }
        tourManager.startTour(from: .welcome)
    }

    /// Replays the animated Welcome & Onboarding experience without altering existing user data.
    func replayIntroduction() {
        tourManager.isActive = false
        if store?.isDemo == true {
            load(demo: false)
        }
        tourManager.showWelcomeOverride = true
    }

    /// Opens the isolated Demo Workspace freely without forcing the guided tour.
    func openDemoWorkspace() {
        tourManager.isActive = false
        tourManager.showWelcomeOverride = false
        if store?.isDemo != true {
            load(demo: true)
        }
    }

    /// Cleanly exits the tour and returns to the user's real local journal.
    func returnToRealJournal(markTourCompleted: Bool, completeOnboardingIfNeeded: Bool = true) {
        tourManager.finishTour(completed: markTourCompleted)
        tourManager.showWelcomeOverride = false
        if store?.isDemo == true {
            load(demo: false)
        }
        if let realStore = store, !realStore.isDemo {
            realStore.preferences.hasSeenWelcome = true
            if markTourCompleted {
                realStore.preferences.productTourCompleted = true
            } else {
                realStore.preferences.productTourSkipped = true
            }
            if completeOnboardingIfNeeded && !realStore.preferences.traderProfile.onboardingCompleted {
                realStore.preferences.traderProfile.onboardingCompleted = true
            }
            try? realStore.savePreferences()
        }
    }
}

@MainActor final class JournalApplicationDelegate: NSObject, NSApplicationDelegate {
    var openMainWindow: (() -> Void)?
    let menuBarController = MenuBarController()
    private var menuBarAttached = false

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showMainWindow()
        return false
    }

    func attachMenuBar(runtime: AppRuntime) {
        guard !menuBarAttached else {
            menuBarController.updateStatusButton()
            return
        }
        menuBarAttached = true
        menuBarController.attach(
            storeProvider: { runtime.store },
            openMainWindow: { [weak self] in self?.showMainWindow() },
            openNewTrade: { [weak self] in
                self?.showMainWindow {
                    NotificationCenter.default.post(name: .newTrade, object: nil)
                }
            },
            openDailyPlan: { [weak self] in
                self?.showMainWindow {
                    NotificationCenter.default.post(name: .openPage, object: JournalPage.planning)
                }
            },
            openCommandPalette: { [weak self] in
                self?.showMainWindow {
                    NotificationCenter.default.post(name: .commandPalette, object: nil)
                }
            }
        )
    }

    static func isMainAppWindow(_ window: NSWindow) -> Bool {
        guard window.canBecomeKey, !(window is NSPanel) else { return false }
        let className = NSStringFromClass(type(of: window))
        guard !className.contains("Glass"), !className.contains("Popover") else { return false }
        return window.identifier?.rawValue == "main"
            || window.title == "Logverna"
            || window.title == "LOGVERNA"
            // Passive macOS window-state restoration aliases for pre-rebrand windows
            || window.title == "Journivex"
            || window.title == "JOURNIVEX"
            || window.title == "Liquidity Edge"
            || window.title == "LIQUIDITY EDGE"
    }

    func showMainWindow(then action: (() -> Void)? = nil) {
        let existing = NSApp.windows.first(where: Self.isMainAppWindow)
        if let window = existing {
            if window.isMiniaturized { window.deminiaturize(nil) }
            if window.canBecomeKey {
                window.makeKeyAndOrderFront(nil)
            } else {
                window.orderFront(nil)
            }
            NSApp.activate(ignoringOtherApps: true)
            if let action {
                DispatchQueue.main.async { action() }
            }
        } else {
            openMainWindow?()
            NSApp.activate(ignoringOtherApps: true)
            if let action {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) { action() }
            }
        }
    }
}

private struct MainWindowReopenBridge: View {
    let delegate: JournalApplicationDelegate
    let runtime: AppRuntime
    @Environment(\.openWindow) private var openWindow
    var body: some View {
        Color.clear.frame(width: 0, height: 0).onAppear {
            let action = openWindow
            delegate.openMainWindow = { action(id: "main") }
            delegate.attachMenuBar(runtime: runtime)
            let flatCanvas = NSColor(name: nil) { appearance in
                let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                return isDark
                    ? NSColor(srgbRed: 0x15 / 255.0, green: 0x16 / 255.0, blue: 0x18 / 255.0, alpha: 1.0)
                    : NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 1.0)
            }
            for win in NSApp.windows where JournalApplicationDelegate.isMainAppWindow(win) {
                win.backgroundColor = flatCanvas
                win.isOpaque = true
            }
        }
    }
}

@main struct LogvernaApp: App {
    @NSApplicationDelegateAdaptor(JournalApplicationDelegate.self) private var applicationDelegate
    @State private var runtime = AppRuntime()

    private func preferredScheme(for store: JournalStore) -> ColorScheme? {
        switch store.preferences.theme {
        case "System": return nil
        case "Light": return .light
        default: return .dark
        }
    }

    var body: some Scene {
        Window("Logverna", id: "main") {
            Group {
                if let store = runtime.store {
                    RootView(
                        startJournal: { runtime.returnToRealJournal(markTourCompleted: runtime.tourManager.hasCompletedTour, completeOnboardingIfNeeded: true) },
                        openDemo: { runtime.openDemoWorkspace() },
                        startTour: { runtime.startInteractiveTour() },
                        replayIntro: { runtime.replayIntroduction() },
                        finishTourToJournal: { completed in
                            runtime.returnToRealJournal(markTourCompleted: completed, completeOnboardingIfNeeded: true)
                        }
                    )
                        .environment(store)
                        .environment(runtime.tourManager)
                        .id("\(ObjectIdentifier(store))-\(store.preferences.language)")
                        .preferredColorScheme(preferredScheme(for: store))
                        .onChange(of: store.revision) { _, _ in
                            applicationDelegate.menuBarController.updateStatusButton()
                        }
                } else {
                    VStack(spacing: 18) {
                        Image(systemName: "externaldrive.badge.exclamationmark")
                            .font(.system(size: 30, weight: .regular))
                            .foregroundStyle(Palette.warning)
                            .frame(width: 64, height: 64)
                            .background(Palette.warning.opacity(0.10), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        VStack(spacing: 8) {
                            Text(L10n.text("Unable to open your journal"))
                                .font(.system(size: 20, weight: .semibold))
                            Text(L10n.text(runtime.launchError ?? "Unknown storage error"))
                                .font(EdgeType.body)
                                .foregroundStyle(Palette.muted)
                                .multilineTextAlignment(.center)
                                .textSelection(.enabled)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Button { runtime.load(demo: false) } label: {
                            Label(L10n.text("Retry"), systemImage: "arrow.clockwise")
                        }
                        .buttonStyle(EdgeButtonStyle())
                    }
                    .padding(32)
                    .frame(maxWidth: 480)
                    .background(Palette.panel, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Palette.line, lineWidth: 1))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Palette.canvas)
                    .foregroundStyle(Palette.ink)
                }
            }
            .background(MainWindowReopenBridge(delegate: applicationDelegate, runtime: runtime))
            .onReceive(NotificationCenter.default.publisher(for: .startProductTour)) { _ in
                applicationDelegate.showMainWindow {
                    runtime.startInteractiveTour()
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .replayIntroduction)) { _ in
                applicationDelegate.showMainWindow {
                    runtime.replayIntroduction()
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .openDemoWorkspace)) { _ in
                applicationDelegate.showMainWindow {
                    runtime.openDemoWorkspace()
                }
            }
            .environment(\.locale, L10n.activeLocale)
            .frame(minWidth: 1024, minHeight: 680)
        }
        .defaultSize(width: 1440, height: 920)
        .windowToolbarStyle(.unified(showsTitle: true))
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button(L10n.tr("Logverna Hakkında", en: "About Logverna")) {
                    let style = NSMutableParagraphStyle()
                    style.alignment = .center
                    style.lineSpacing = 3
                    let credits = NSAttributedString(
                        string: "\(AppAttribution.tagline)\n\(AppAttribution.creditText)\n\(L10n.text(AppAttribution.localFirstPromise))",
                        attributes: [
                            .font: NSFont.systemFont(ofSize: 11.5, weight: .medium),
                            .foregroundColor: NSColor.labelColor,
                            .paragraphStyle: style
                        ]
                    )
                    NSApp.orderFrontStandardAboutPanel(options: [
                        .credits: credits,
                        NSApplication.AboutPanelOptionKey(rawValue: "Copyright"): AppAttribution.copyrightText
                    ])
                }
            }
            CommandGroup(replacing: .newItem) {
                Button(L10n.text("Quick Entry")) {
                    NotificationCenter.default.post(name: .newTrade, object: nil)
                }
                .keyboardShortcut("n", modifiers: .command)

                Button(L10n.text("Advanced Entry")) {
                    NotificationCenter.default.post(name: .newAdvancedTrade, object: nil)
                }
                .keyboardShortcut("n", modifiers: [.command, .shift])
            }
            CommandGroup(after: .newItem) {
                Divider()
                Button(L10n.text("Search & Commands")) {
                    NotificationCenter.default.post(name: .commandPalette, object: nil)
                }
                .keyboardShortcut("k", modifiers: .command)
            }
            CommandMenu(L10n.tr("Gezinme", en: "Navigate")) {
                Button(L10n.text("Overview")) { NotificationCenter.default.post(name: .openPage, object: JournalPage.dashboard) }
                    .keyboardShortcut("1", modifiers: .command)
                Button(L10n.text("Trading Journal")) { NotificationCenter.default.post(name: .openPage, object: JournalPage.trades) }
                    .keyboardShortcut("2", modifiers: .command)
                Button(L10n.text("Calendar")) { NotificationCenter.default.post(name: .openPage, object: JournalPage.calendar) }
                    .keyboardShortcut("3", modifiers: .command)
                Button(L10n.text("Daily Planner")) { NotificationCenter.default.post(name: .openPage, object: JournalPage.planning) }
                    .keyboardShortcut("4", modifiers: .command)
                Divider()
                Button(L10n.text("Performance Analytics")) { NotificationCenter.default.post(name: .openPage, object: JournalPage.analytics) }
                    .keyboardShortcut("5", modifiers: .command)
                Button(L10n.text("Journal Insights")) { NotificationCenter.default.post(name: .openPage, object: JournalPage.insights) }
                    .keyboardShortcut("6", modifiers: .command)
                Button(L10n.text("Strategy Studio")) { NotificationCenter.default.post(name: .openPage, object: JournalPage.strategyStudio) }
                    .keyboardShortcut("7", modifiers: .command)
                Button(L10n.text("Trade Review")) { NotificationCenter.default.post(name: .openPage, object: JournalPage.tradeReview) }
                    .keyboardShortcut("8", modifiers: .command)
                Divider()
                Button(L10n.text("Playbook")) { NotificationCenter.default.post(name: .openPage, object: JournalPage.playbook) }
                    .keyboardShortcut("9", modifiers: .command)
                Button(L10n.text("Accounts & Records")) { NotificationCenter.default.post(name: .openPage, object: JournalPage.accounts) }
                    .keyboardShortcut("0", modifiers: .command)
                Button(L10n.text("Reports & Exports")) { NotificationCenter.default.post(name: .openPage, object: JournalPage.reports) }
                Divider()
                Button(L10n.tr("Denetçi Panelini Aç/Kapat", en: "Toggle Trade Inspector")) {
                    NotificationCenter.default.post(name: .toggleInspector, object: nil)
                }
                .keyboardShortcut("i", modifiers: [.command, .option])
            }
            CommandGroup(replacing: .help) {
                Button(L10n.tr("Ürün Turunu Göster", en: "Show Product Tour")) {
                    applicationDelegate.showMainWindow {
                        runtime.startInteractiveTour()
                    }
                }
                Button(L10n.tr("Tanıtımı Tekrar Oynat", en: "Replay Introduction")) {
                    applicationDelegate.showMainWindow {
                        runtime.replayIntroduction()
                    }
                }
                Button(L10n.tr("Demo Alanını Aç", en: "Open Demo Workspace")) {
                    applicationDelegate.showMainWindow {
                        runtime.openDemoWorkspace()
                    }
                }
                Divider()
                Button(L10n.tr("Gizlilik Politikası", en: "Privacy Policy")) {
                    NSWorkspace.shared.open(AppAttribution.privacyPolicyURL)
                }
                Button(L10n.tr("Destek ve Dokümantasyon", en: "Support & Documentation")) {
                    NSWorkspace.shared.open(AppAttribution.supportURL)
                }
                Button(L10n.tr("Ürün Deposu (GitHub)", en: "Product Repository (GitHub)")) {
                    NSWorkspace.shared.open(AppAttribution.repositoryURL)
                }
                Button(L10n.tr("Hata Bildirimi (GitHub Issues)", en: "Report an Issue (GitHub)")) {
                    NSWorkspace.shared.open(AppAttribution.issuesURL)
                }
                Button(L10n.tr("Lisans Sözleşmesi (Apple EULA)", en: "License Agreement (Apple EULA)")) {
                    NSWorkspace.shared.open(AppAttribution.licenseAgreementURL)
                }
                Button(L10n.tr("E-posta ile Destek (\(AppAttribution.supportEmail))", en: "Email Support (\(AppAttribution.supportEmail))")) {
                    NSWorkspace.shared.open(AppAttribution.supportMailtoURL)
                }
            }
        }

        // Native macOS Settings Scene (⌘,)
        Settings {
            if let store = runtime.store {
                SettingsView(openDemo: { runtime.openDemoWorkspace() }, isStandaloneScene: true)
                    .environment(store)
                    .environment(runtime.tourManager)
                    .preferredColorScheme(preferredScheme(for: store))
                    .environment(\.locale, L10n.activeLocale)
                    .frame(minWidth: 780, minHeight: 580)
            } else {
                Text(L10n.text("Unable to open your journal"))
                    .padding(32)
            }
        }
    }
}
