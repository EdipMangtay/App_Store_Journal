import SwiftUI
import AppKit
import ImageIO
import UniformTypeIdentifiers

@main struct RenderPreviews {
    /// Converts a captured bitmap to a fully opaque 24-bit sRGB PNG (zero alpha channel, PNG color type 2)
    /// as required by Apple Mac App Store Connect screenshot submission.
    static func encodeOpaqueRGBPNG(from source: NSBitmapImageRep) throws -> Data {
        guard let cgImage = source.cgImage else {
            throw JournalError(message: "Could not obtain CGImage from bitmap.")
        }
        let width = cgImage.width
        let height = cgImage.height
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

        // Composite onto a solid opaque dark canvas in 32-bit RGBX, then pack tightly to 24-bit RGB (3 bytes/pixel)
        var rgbaBytes = [UInt8](repeating: 0, count: width * height * 4)
        let rendered: Bool = rgbaBytes.withUnsafeMutableBytes { rawBuf in
            guard let ptr = rawBuf.baseAddress,
                  let ctx = CGContext(
                    data: ptr,
                    width: width,
                    height: height,
                    bitsPerComponent: 8,
                    bytesPerRow: width * 4,
                    space: colorSpace,
                    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
                  ) else { return false }
            ctx.setFillColor(red: 0.075, green: 0.082, blue: 0.094, alpha: 1.0)
            ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
            ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard rendered else {
            throw JournalError(message: "Could not render opaque RGB context.")
        }

        var rgbBytes = [UInt8](repeating: 0, count: width * height * 3)
        for i in 0..<(width * height) {
            let s = i * 4
            let d = i * 3
            rgbBytes[d] = rgbaBytes[s]
            rgbBytes[d + 1] = rgbaBytes[s + 1]
            rgbBytes[d + 2] = rgbaBytes[s + 2]
        }

        let rgbData = Data(rgbBytes)
        guard let provider = CGDataProvider(data: rgbData as CFData),
              let opaqueCG = CGImage(
                width: width,
                height: height,
                bitsPerComponent: 8,
                bitsPerPixel: 24,
                bytesPerRow: width * 3,
                space: colorSpace,
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
                provider: provider,
                decode: nil,
                shouldInterpolate: false,
                intent: .defaultIntent
              ) else {
            throw JournalError(message: "Could not construct 24-bit RGB CGImage.")
        }

        let out = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(out as CFMutableData, UTType.png.identifier as CFString, 1, nil) else {
            throw JournalError(message: "Could not initialize PNG destination.")
        }
        CGImageDestinationAddImage(dest, opaqueCG, nil)
        guard CGImageDestinationFinalize(dest) else {
            throw JournalError(message: "Could not finalize opaque RGB PNG.")
        }
        return out as Data
    }

    @MainActor static func main() throws {
        _ = NSApplication.shared
        NSApp.appearance = NSAppearance(named: .darkAqua)
        L10n.setLanguage(.turkish)
        let store = try JournalStore(demo: true)
        store.preferences.animations = false
        if let appIconImg = NSImage(contentsOfFile: FileManager.default.currentDirectoryPath + "/LiquidityEdge/Resources/Assets.xcassets/AppIcon.appiconset/icon_512x512@2x.png") {
            NSApp.applicationIconImage = appIconImg
        }
        let output = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

        func render<V: View>(
            _ name: String,
            _ view: V,
            width: CGFloat = 1440,
            height: CGFloat = 900,
            workspace: JournalStore? = nil,
            scheme: ColorScheme = .dark
        ) throws {
            NSApp.appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
            let activeStore = workspace ?? store
            let content = view
                .environment(activeStore)
                .environment(\.locale, L10n.activeLocale)
                .environment(\.edgeAnimationsEnabled, false)
                .environment(\.colorScheme, scheme)
                .environment(\.timeZone, activeStore.preferences.calendar.timeZone)
                .frame(width: width, height: height)
                .background(Palette.canvas)
            let host = NSHostingView(rootView: content)
            host.frame = NSRect(x: 0, y: 0, width: width, height: height)
            let window = NSWindow(
                contentRect: NSRect(x: -10000, y: -10000, width: width, height: height),
                styleMask: [.borderless],
                backing: .buffered,
                defer: false
            )
            window.appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
            window.contentView = host
            window.layoutIfNeeded()
            host.layoutSubtreeIfNeeded()
            // Allow AppKit-backed views (Table / TourWindowFrameProbe) to settle layout & exact NSWindow geometry
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.20))
            window.layoutIfNeeded()
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.08))
            window.layoutIfNeeded()
            host.layoutSubtreeIfNeeded()
            guard let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds) else {
                throw JournalError(message: "Could not allocate \(name)")
            }
            host.cacheDisplay(in: host.bounds, to: bitmap)
            window.orderOut(nil)
            let data = try encodeOpaqueRGBPNG(from: bitmap)
            try data.write(to: output.appendingPathComponent(name + ".png"))
            print("Rendered \(name) (opaque RGB)")
        }

        let testFolder = FileManager.default.temporaryDirectory.appendingPathComponent("liquidityedge-preview-" + UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: testFolder) }
        let empty = try JournalStore(demo: false, storageURL: testFolder.appendingPathComponent("Journal.store"))
        empty.preferences.animations = false
        empty.preferences.traderProfile.onboardingCompleted = true

        // 1. Flagship Dashboard (Dark, Light, 13" MacBook, 16" MacBook, Full Scroll, Settings About)
        try render("dashboard", RootView(startJournal: {}, openDemo: {}, initialPage: .dashboard), width: 1440, height: 900, scheme: .dark)
        try render("dashboard-light", RootView(startJournal: {}, openDemo: {}, initialPage: .dashboard), width: 1440, height: 900, scheme: .light)
        try render("dashboard-13in", RootView(startJournal: {}, openDemo: {}, initialPage: .dashboard), width: 1280, height: 800, scheme: .dark)
        try render("dashboard-16in", RootView(startJournal: {}, openDemo: {}, initialPage: .dashboard), width: 1728, height: 1040, scheme: .dark)
        try render("dashboard-full", DashboardView(openTrade: { _ in }, newTrade: {}, openDemo: {}), width: 1240, height: 1950, scheme: .dark)

        // 2. Trade Journal & Toggleable Inspector
        try render("trade-journal", TradesView(initialQuery: "", openTrade: { _ in }, newTrade: {}, initialInspectorOpen: false), width: 1440, height: 900)
        try render("trade-inspector", TradesView(initialQuery: "", openTrade: { _ in }, newTrade: {}, initialInspectorOpen: true), width: 1440, height: 900)

        // 3. Quick Trade Entry & Advanced Trade Entry
        try render("quick-trade-entry", TradeEditorView(record: nil, initialSection: 0, initialAdvancedMode: false), width: 740, height: 630)
        try render("advanced-trade-entry", TradeEditorView(record: store.trades.first, initialSection: 0, initialAdvancedMode: true), width: 1040, height: 860)
        try render("trade-detail", TradeDetailView(tradeID: store.trades[0].id, edit: { _ in }), width: 1040, height: 860)

        // 4. Core Analysis & Management Modules (100% Deterministic Historical Analytics — Zero AI)
        try render("calendar", CalendarView(openTrade: { _ in }), width: 1280, height: 900)
        try render("performance-explorer", PerformanceExplorerView(openTrade: { _ in }), width: 1280, height: 920)
        try render("equity-drawdown-lab", HistoricalEquityLabView(), width: 1280, height: 920)
        try render("journal-insights", JournalInsightsView(openTrade: { _ in }), width: 1280, height: 920)
        try render("strategy-studio", StrategyStudioView(), width: 1280, height: 920)
        try render("trade-review-studio", TradeReviewStudioView(openTrade: { _ in }), width: 1280, height: 920)
        try render("accounts-records", AccountRiskView(), width: 1280, height: 900)
        try render("playbook", PlaybookView(), width: 1280, height: 900)
        try render("planning", PlanningView(), width: 1280, height: 900)
        try render("reports-exports", ReportsExportsView(), width: 1280, height: 900)

        // 5. Minimalist 3-Step Onboarding & Native 8-Section Settings (Dark & Light)
        try render("onboarding", OnboardingView(isEditingExisting: false, onOpenDemo: {}, onComplete: {}), width: 1120, height: 780, workspace: empty, scheme: .dark)
        try render("settings", SettingsView(openDemo: {}), width: 1240, height: 860, scheme: .dark)
        try render("settings-light", SettingsView(openDemo: {}), width: 1240, height: 860, scheme: .light)
        try render("settings-about", SettingsView(openDemo: {}, initialSection: .about), width: 1240, height: 760, scheme: .dark)
        try render("settings-privacy", SettingsView(openDemo: {}, initialSection: .privacy), width: 1240, height: 760, scheme: .dark)

        // 6. Charts (Dark & Light)
        try render("chart-hero", EquityChart(points: AnalyticsEngine.curve(store.trades), height: 340, presentation: .dashboard).padding(20), width: 1080, height: 380)
        try render("scatter", TradeScatterChart(trades: store.trades).padding(20), width: 1080, height: 680)
        try render("scatter-light", TradeScatterChart(trades: store.trades).padding(20), width: 1080, height: 680, scheme: .light)

        // 7. Empty States & Error State
        try render("empty-dashboard", DashboardView(openTrade: { _ in }, newTrade: {}, openDemo: {}), width: 1280, height: 820, workspace: empty)
        try render("empty-trades", TradesView(initialQuery: "", openTrade: { _ in }, newTrade: {}), width: 1280, height: 820, workspace: empty)

        let errorStateView = VStack(spacing: 18) {
            Image(systemName: "externaldrive.badge.exclamationmark")
                .font(.system(size: 30, weight: .regular))
                .foregroundStyle(Palette.warning)
                .frame(width: 64, height: 64)
                .background(Palette.warning.opacity(0.10), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            VStack(spacing: 8) {
                Text(L10n.text("Unable to open your journal"))
                    .font(.system(size: 20, weight: .semibold))
                Text(L10n.tr("Yerel veritabanı dosyası okunamadı. Son doğrulanan JSON yedeğinden geri yükleyebilirsiniz.", en: "The local store could not be read. You can restore from your latest validated JSON backup."))
                    .font(EdgeType.body)
                    .foregroundStyle(Palette.muted)
                    .multilineTextAlignment(.center)
            }
            Button {} label: { Label(L10n.text("Retry"), systemImage: "arrow.clockwise") }
                .buttonStyle(EdgeButtonStyle())
        }
        .padding(32)
        .frame(maxWidth: 480)
        .background(Palette.panel, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Palette.line, lineWidth: 1))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        try render("error-state", errorStateView, width: 1024, height: 680)

        // 8. English App Store Showcase Screenshots (10 Real Demo Views · Pure English · Zero Personal Info · Zero AI)
        L10n.setLanguage(.english)
        let enStore = try JournalStore(demo: true)
        enStore.preferences.animations = false
        enStore.preferences.language = "en"
        try enStore.savePreferences()
        try render("appstore-en-01-overview-dashboard", RootView(startJournal: {}, openDemo: {}, initialPage: .dashboard), width: 1440, height: 900, workspace: enStore, scheme: .dark)
        try render("appstore-en-02-trading-journal", TradesView(initialQuery: "", openTrade: { _ in }, newTrade: {}, initialInspectorOpen: true), width: 1440, height: 900, workspace: enStore, scheme: .dark)
        try render("appstore-en-03-trade-review-studio", RootView(startJournal: {}, openDemo: {}, initialPage: .tradeReview), width: 1440, height: 900, workspace: enStore, scheme: .dark)
        try render("appstore-en-04-performance-explorer", RootView(startJournal: {}, openDemo: {}, initialPage: .analytics), width: 1440, height: 900, workspace: enStore, scheme: .dark)
        try render("appstore-en-05-journal-insights", RootView(startJournal: {}, openDemo: {}, initialPage: .insights), width: 1440, height: 900, workspace: enStore, scheme: .dark)
        try render("appstore-en-06-strategy-comparison-studio", RootView(startJournal: {}, openDemo: {}, initialPage: .strategyStudio), width: 1440, height: 900, workspace: enStore, scheme: .dark)
        try render("appstore-en-07-trading-calendar", RootView(startJournal: {}, openDemo: {}, initialPage: .calendar), width: 1440, height: 900, workspace: enStore, scheme: .dark)
        try render("appstore-en-08-daily-planner", RootView(startJournal: {}, openDemo: {}, initialPage: .planning), width: 1440, height: 900, workspace: enStore, scheme: .dark)
        try render("appstore-en-09-accounts-and-records", RootView(startJournal: {}, openDemo: {}, initialPage: .accounts), width: 1440, height: 900, workspace: enStore, scheme: .dark)
        try render("appstore-en-10-privacy-and-local-storage", SettingsView(openDemo: {}, initialSection: .privacy), width: 1440, height: 900, workspace: enStore, scheme: .dark)
        try render("appstore-en-settings-about", SettingsView(openDemo: {}, initialSection: .about), width: 1440, height: 900, workspace: enStore, scheme: .dark)

        // 8b. Turkish App Store Showcase Screenshots (10 Real Demo Views · Pure Turkish · Zero Personal Info · Zero AI)
        L10n.setLanguage(.turkish)
        let trStore = try JournalStore(demo: true)
        trStore.preferences.animations = false
        trStore.preferences.language = "tr"
        try trStore.savePreferences()
        try render("appstore-tr-01-genel-bakis", RootView(startJournal: {}, openDemo: {}, initialPage: .dashboard), width: 1440, height: 900, workspace: trStore, scheme: .dark)
        try render("appstore-tr-02-islem-gunlugu", TradesView(initialQuery: "", openTrade: { _ in }, newTrade: {}, initialInspectorOpen: true), width: 1440, height: 900, workspace: trStore, scheme: .dark)
        try render("appstore-tr-03-islem-inceleme", RootView(startJournal: {}, openDemo: {}, initialPage: .tradeReview), width: 1440, height: 900, workspace: trStore, scheme: .dark)
        try render("appstore-tr-04-performans-gezgini", RootView(startJournal: {}, openDemo: {}, initialPage: .analytics), width: 1440, height: 900, workspace: trStore, scheme: .dark)
        try render("appstore-tr-05-gunluk-icgoruleri", RootView(startJournal: {}, openDemo: {}, initialPage: .insights), width: 1440, height: 900, workspace: trStore, scheme: .dark)
        try render("appstore-tr-06-strateji-studyosu", RootView(startJournal: {}, openDemo: {}, initialPage: .strategyStudio), width: 1440, height: 900, workspace: trStore, scheme: .dark)
        try render("appstore-tr-07-islem-takvimi", RootView(startJournal: {}, openDemo: {}, initialPage: .calendar), width: 1440, height: 900, workspace: trStore, scheme: .dark)
        try render("appstore-tr-08-gunluk-planlayici", RootView(startJournal: {}, openDemo: {}, initialPage: .planning), width: 1440, height: 900, workspace: trStore, scheme: .dark)
        try render("appstore-tr-09-hesaplar-ve-kayitlar", RootView(startJournal: {}, openDemo: {}, initialPage: .accounts), width: 1440, height: 900, workspace: trStore, scheme: .dark)
        try render("appstore-tr-10-gizlilik-ve-yerel-depolama", SettingsView(openDemo: {}, initialSection: .privacy), width: 1440, height: 900, workspace: trStore, scheme: .dark)

        // 9. Premium Animated Welcome & Interactive 10-Step Product Tour Previews (Real NSWindow + Unified NSToolbar)
        L10n.setLanguage(.english)
        try render("tour-welcome-en-dark", WelcomeExperienceView(onGetStarted: {}, onExploreDemoTour: {}, onSkip: {}), width: 1280, height: 800, workspace: enStore, scheme: .dark)

        func renderTourStep(
            _ name: String,
            step: ProductTourStep,
            workspace: JournalStore,
            width: CGFloat = 1440,
            height: CGFloat = 900,
            scheme: ColorScheme = .dark
        ) throws {
            NSApp.appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
            let mgr = ProductTourManager()
            mgr.startTour(from: step)
            if step == .journalInsights {
                mgr.refreshDemoInsightSummary(store: workspace)
            }
            let content = RootView(startJournal: {}, openDemo: {}, initialPage: step.targetPage)
                .environment(workspace)
                .environment(mgr)
                .environment(\.locale, L10n.activeLocale)
                .environment(\.edgeAnimationsEnabled, false)
                .environment(\.colorScheme, scheme)
                .environment(\.timeZone, workspace.preferences.calendar.timeZone)
                .frame(width: width, height: height)
                .background(Palette.canvas)
            let host = NSHostingController(rootView: content)
            let toolbar = NSToolbar(identifier: "PreviewUnifiedToolbar-\(name)")
            toolbar.displayMode = .iconOnly
            let win = NSWindow(
                contentRect: NSRect(x: -10000, y: -10000, width: width, height: height),
                styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                backing: .buffered,
                defer: false
            )
            win.appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
            win.toolbarStyle = .unified
            win.toolbar = toolbar
            win.contentViewController = host
            win.setContentSize(NSSize(width: width, height: height))
            win.layoutIfNeeded()
            host.view.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.30))
            win.layoutIfNeeded()
            host.view.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.12))
            win.layoutIfNeeded()
            host.view.layoutSubtreeIfNeeded()
            guard let bitmap = host.view.bitmapImageRepForCachingDisplay(in: host.view.bounds) else {
                win.orderOut(nil)
                throw JournalError(message: "Could not allocate \(name)")
            }
            host.view.cacheDisplay(in: host.view.bounds, to: bitmap)
            let finalPng = try encodeOpaqueRGBPNG(from: bitmap)
            try finalPng.write(to: output.appendingPathComponent(name + ".png"))
            win.orderOut(nil)
            print("Rendered \(name) (opaque RGB)")
        }

        try renderTourStep("tour-step1-welcome-dark", step: .welcome, workspace: enStore)
        try renderTourStep("tour-step2-dashboard-dark", step: .dashboard, workspace: enStore)
        try renderTourStep("tour-step3-journal-dark", step: .tradingJournal, workspace: enStore)
        try renderTourStep("tour-step5-calendar-dark", step: .calendar, workspace: enStore)
        try renderTourStep("tour-step7-insights-en-dark", step: .journalInsights, workspace: enStore)
        try renderTourStep("tour-step10-completion-dark", step: .privacyCompletion, workspace: enStore)
        try renderTourStep("tour-small-1024-dark", step: .accountsAndPlaybook, workspace: enStore, width: 1024, height: 680)

        L10n.setLanguage(.turkish)
        try renderTourStep("tour-step9-unified-toolbar-tr", step: .accountsAndPlaybook, workspace: store)
        try render("tour-welcome-tr-light", WelcomeExperienceView(onGetStarted: {}, onExploreDemoTour: {}, onSkip: {}), width: 1280, height: 800, workspace: store, scheme: .light)
    }
}
