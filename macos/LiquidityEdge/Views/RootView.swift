import SwiftUI

enum JournalPage: String, CaseIterable, Identifiable {
    // Primary 12-item Journivex 7.0 Navigation Architecture
    case dashboard = "Overview"
    case trades = "Trading Journal"
    case calendar = "Calendar"
    case planning = "Daily Planner"

    case analytics = "Performance Analytics"
    case insights = "Journal Insights"
    case strategyStudio = "Strategy Studio"
    case tradeReview = "Trade Review"

    case playbook = "Playbook"
    case accounts = "Accounts & Records"
    case reports = "Reports & Exports"
    case settings = "Settings"

    // Legacy / deep-link routes retained for backward compatibility (hosted inside primary modules)
    case missed = "Missed Trades"
    case newTrade = "New Trade"
    case setups = "Setup Analysis"
    case statistics = "Statistics"
    case mistakes = "Mistakes"
    case review = "Review"
    case screenshots = "Screenshots"
    case dataImport = "CSV Import"

    var id: String { rawValue }

    /// Primary sidebar destinations organized into Workspace, Analysis, and Management.
    static let workspacePages: [JournalPage] = [.dashboard, .trades, .calendar, .planning]
    static let analysisPages: [JournalPage] = [.analytics, .insights, .strategyStudio, .tradeReview]
    static let managementPages: [JournalPage] = [.playbook, .accounts, .reports, .settings]
    static let primarySidebarPages: [JournalPage] = workspacePages + analysisPages + managementPages

    /// Maps legacy raw values persisted in UserDefaults from Liquidity Edge v6/v7 into Journivex pages cleanly.
    static func fromPersistedRaw(_ raw: String?) -> JournalPage {
        guard let raw else { return .dashboard }
        if let direct = JournalPage(rawValue: raw) { return direct }
        switch raw {
        case "Dashboard": return .dashboard
        case "Trades", "Trade Journal": return .trades
        case "Daily Plan", "Günlük Plan": return .planning
        case "Analytics", "Simulations", "Senaryo Analizi": return .analytics
        case "Research & AI", "Araştırma Laboratuvarı": return .insights
        case "Strategy Playbook": return .playbook
        case "Accounts & Risk", "Hesaplar & Risk": return .accounts
        case "Alınmayan İşlemler": return .missed
        case "CSV Aktarım": return .dataImport
        default: return .dashboard
        }
    }

    var displayTitle: String { L10n.text(rawValue) }

    var icon: String {
        switch self {
        case .dashboard: return "square.grid.2x2"
        case .trades, .newTrade: return "tablecells"
        case .calendar: return "calendar"
        case .planning: return "checklist"
        case .analytics: return "chart.xyaxis.line"
        case .insights: return "chart.bar.doc.horizontal"
        case .strategyStudio: return "square.stack.3d.up"
        case .tradeReview, .review: return "doc.text.magnifyingglass"
        case .playbook: return "book.closed"
        case .accounts: return "building.columns"
        case .reports: return "doc.richtext"
        case .settings: return "gearshape"
        case .missed: return "photo.stack"
        case .setups: return "square.stack.3d.up"
        case .statistics: return "chart.bar.xaxis"
        case .mistakes: return "exclamationmark.shield"
        case .screenshots: return "photo.on.rectangle"
        case .dataImport: return "square.and.arrow.down"
        }
    }

    var shortcutLabel: String? {
        switch self {
        case .dashboard: return "⌘1"
        case .trades: return "⌘2"
        case .calendar: return "⌘3"
        case .planning: return "⌘4"
        case .analytics: return "⌘5"
        case .insights: return "⌘6"
        case .strategyStudio: return "⌘7"
        case .tradeReview: return "⌘8"
        case .playbook: return "⌘9"
        case .accounts: return "⌘0"
        default: return nil
        }
    }
}

struct EditorRoute: Identifiable {
    let id = UUID()
    var record: TradeRecord?
    var startInAdvanced: Bool = false
}
struct DetailRoute: Identifiable { let routeID = UUID(); var id: UUID }
struct AccountEditorRoute: Identifiable { let id = UUID(); var account: TradingAccount }
struct SavePresetRoute: Identifiable { let id = UUID(); var filter: TradeFilter }
struct ChecklistTemplateRoute: Identifiable { let id = UUID(); var template: ChecklistTemplate }
struct ReviewRoute: Identifiable { let id = UUID(); var draft: ReviewDraft }
struct ScreenshotViewerRoute: Identifiable {
    let id = UUID()
    var shot: ScreenshotDraft
    var onSave: (ScreenshotDraft) -> Void
}

enum RootSheet: Identifiable {
    case tradeEditor(EditorRoute)
    case tradeDetail(DetailRoute)
    case commandPalette(UUID)
    case playbookEditor(PlaybookDraft)
    case accountEditor(AccountEditorRoute)
    case dashboardLayout(UUID)
    case savePreset(SavePresetRoute)
    case newChecklistTemplate(UUID)
    case editChecklistTemplate(ChecklistTemplateRoute)
    case reviewEditor(ReviewRoute)
    case screenshotViewer(ScreenshotViewerRoute)
    case missedDetail(MissedDetailRoute)
    case traderProfile(UUID)
    case csvImport(UUID)

    var id: String {
        switch self {
        case .tradeEditor(let r): return "editor-\(r.id.uuidString)"
        case .tradeDetail(let r): return "detail-\(r.routeID.uuidString)"
        case .commandPalette(let uid): return "palette-\(uid.uuidString)"
        case .playbookEditor(let d): return "playbook-\(d.id.uuidString)"
        case .accountEditor(let r): return "account-\(r.id.uuidString)"
        case .dashboardLayout(let uid): return "layout-\(uid.uuidString)"
        case .savePreset(let r): return "preset-\(r.id.uuidString)"
        case .newChecklistTemplate(let uid): return "new-template-\(uid.uuidString)"
        case .editChecklistTemplate(let r): return "edit-template-\(r.id.uuidString)"
        case .reviewEditor(let r): return "review-\(r.id.uuidString)"
        case .screenshotViewer(let r): return "shot-\(r.id.uuidString)"
        case .missedDetail(let r): return "missed-\(r.id.uuidString)"
        case .traderProfile(let uid): return "profile-\(uid.uuidString)"
        case .csvImport(let uid): return "csv-\(uid.uuidString)"
        }
    }
}

struct RootView: View {
    @Environment(JournalStore.self) private var store
    @Environment(ProductTourManager.self) private var tourManager: ProductTourManager?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var startJournal: () -> Void
    var openDemo: () -> Void
    var startTour: (() -> Void)? = nil
    var replayIntro: (() -> Void)? = nil
    var finishTourToJournal: ((Bool) -> Void)? = nil

    @State private var selectedPage: String = JournalPage.fromPersistedRaw(
        UserDefaults.standard.string(forKey: "journal.navigation.page")
    ).rawValue
    @State private var columnVisibility: NavigationSplitViewVisibility = .all
    @State private var visitedPages: [JournalPage] = []
    @State private var pageRecency: [JournalPage] = []
    @State private var activeSheet: RootSheet?
    @State private var pendingSheet: RootSheet?
    @State private var globalQuery = ""
    @State private var forceOnboardingAfterWelcome = false
    @State private var preTrialTradeCount: Int? = nil
    @State private var tourSyncTask: Task<Void, Never>? = nil
    @FocusState private var searchFocused: Bool
    var initialPage: JournalPage? = nil
    private let maxCachedPages = 6

    private func normalizedPage(_ raw: JournalPage) -> JournalPage {
        raw == .newTrade ? .trades : raw
    }

    private func touchVisitedPage(_ target: JournalPage) {
        let norm = normalizedPage(target)
        pageRecency.removeAll { $0 == norm }
        pageRecency.append(norm)
        if !visitedPages.contains(norm) {
            if visitedPages.count >= maxCachedPages,
               let victim = pageRecency.first(where: { $0 != norm && visitedPages.contains($0) }) {
                visitedPages.removeAll { $0 == victim }
                pageRecency.removeAll { $0 == victim }
            }
            visitedPages.append(norm)
        }
    }

    private func pruneHiddenPages() {
        let active = normalizedPage(page)
        if visitedPages != [active] {
            visitedPages = [active]
            pageRecency = [active]
        }
    }

    private var page: JournalPage {
        get { initialPage ?? JournalPage.fromPersistedRaw(selectedPage) }
        nonmutating set {
            guard selectedPage != newValue.rawValue else { return }
            selectedPage = newValue.rawValue
            let raw = newValue.rawValue
            DispatchQueue.global(qos: .utility).async {
                UserDefaults.standard.set(raw, forKey: "journal.navigation.page")
            }
        }
    }

    private func presentSheet(_ sheet: RootSheet) {
        if activeSheet != nil {
            pendingSheet = sheet
            activeSheet = nil
        } else {
            activeSheet = sheet
        }
    }

    private var showWelcome: Bool {
        initialPage == nil && (tourManager?.shouldPresentWelcome(for: store) == true)
    }

    private var needsOnboarding: Bool {
        initialPage == nil && !store.isDemo && (forceOnboardingAfterWelcome || !store.preferences.traderProfile.onboardingCompleted)
    }

    private func syncForTourStep(_ step: ProductTourStep) {
        tourSyncTask?.cancel()
        tourSyncTask = nil
        page = step.targetPage

        guard step == .tradingJournal || step == .performanceExplorer || step == .journalInsights else { return }
        tourSyncTask = Task { @MainActor in
            if step == .tradingJournal {
                try? await Task.sleep(for: .milliseconds(90))
                guard !Task.isCancelled, tourManager?.isActive == true, tourManager?.currentStep == .tradingJournal else { return }
                NotificationCenter.default.post(name: .tourForceInspectorOpen, object: nil)
            } else if step == .performanceExplorer {
                try? await Task.sleep(for: .milliseconds(90))
                guard !Task.isCancelled, tourManager?.isActive == true, tourManager?.currentStep == .performanceExplorer else { return }
                NotificationCenter.default.post(name: .tourOpenExplorerTab, object: nil)
            } else if step == .journalInsights {
                if store.isDemo {
                    tourManager?.refreshDemoInsightSummary(store: store)
                }
            }
        }
    }

    private var errorPresentedBinding: Binding<Bool> {
        Binding(
            get: { store.errorMessage != nil },
            set: { if !$0 { store.errorMessage = nil } }
        )
    }

    var body: some View {
        rootStageContent
            .background(Palette.canvas)
            .foregroundStyle(Palette.ink)
            .tint(Palette.info)
            .modifier(RootTourLifecycleModifier(
                tourManager: tourManager,
                onSyncStep: syncForTourStep,
                onCancelSync: cancelTourSync
            ))
            .modifier(RootSheetAndAlertModifier(
                activeSheet: $activeSheet,
                errorPresented: errorPresentedBinding,
                errorMessage: store.errorMessage ?? "",
                onDismissSheet: handleSheetDismiss,
                onClearError: { store.errorMessage = nil },
                sheetContent: sheetView
            ))
            .modifier(RootNotificationModifier(
                onNewTrade: {
                    if activeSheet == nil {
                        openNewTrade(advanced: store.preferences.defaultEntryMode == "advanced")
                    }
                },
                onNewAdvancedTrade: {
                    if activeSheet == nil {
                        openNewTrade(advanced: true)
                    }
                },
                onCommandPalette: {
                    if activeSheet == nil { showSearch() }
                },
                onOpenSettings: {
                    if activeSheet == nil { page = .settings }
                },
                onOpenPage: { target in
                    pendingSheet = nil
                    activeSheet = nil
                    page = target
                }
            ))
            .environment(\.timeZone, TimeZone(identifier: store.preferences.timezone) ?? .current)
            .environment(\.edgeAnimationsEnabled, store.preferences.animations)
            .environment(\.presentRootSheet, presentSheet)
    }

    // MARK: - Modular Root Stage Views (Fast Swift Type-Checking)

    @ViewBuilder
    private var rootStageContent: some View {
        if showWelcome {
            welcomeFlow
        } else if needsOnboarding {
            onboardingFlow
        } else {
            mainWorkspace
        }
    }

    private var welcomeFlow: some View {
        WelcomeExperienceView(
            onGetStarted: handleWelcomeGetStarted,
            onExploreDemoTour: handleWelcomeExploreDemoTour,
            onSkip: handleWelcomeSkip
        )
    }

    private var onboardingFlow: some View {
        OnboardingView(
            isEditingExisting: store.preferences.traderProfile.onboardingCompleted,
            onOpenDemo: openDemo,
            onStartDemoTour: handleOnboardingStartDemoTour,
            onComplete: handleOnboardingComplete
        )
    }

    private var mainWorkspace: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            sidebarContent
                .navigationSplitViewColumnWidth(min: 205, ideal: 232, max: 276)
        } detail: {
            detailContainer
        }
        .navigationSplitViewStyle(.balanced)
        .overlayPreferenceValue(TourAnchorPreferenceKey.self) { anchors in
            tourOverlayView(anchors: anchors)
        }
        .animation(.easeInOut(duration: 0.26), value: tourManager?.isActive ?? false)
    }

    private var detailContainer: some View {
        VStack(spacing: 0) {
            if store.isDemo { demoBanner }
            Color.clear
                .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
                .overlay(alignment: .topLeading) {
                    detailWorkspace
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
                .clipped()
        }
        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
        .background(Palette.canvas)
        .navigationTitle(page.displayTitle)
        .toolbar { mainToolbarContent }
    }

    @ToolbarContentBuilder
    private var mainToolbarContent: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            AccountPicker()
            Button(action: showSearch) {
                Label(L10n.text("Search"), systemImage: "magnifyingglass")
            }
            .help("\(L10n.text("Search & Commands")) (⌘K)")

            Button {
                openNewTrade(advanced: store.preferences.defaultEntryMode == "advanced")
            } label: {
                Label(L10n.text("New Trade"), systemImage: "plus")
            }
            .buttonStyle(EdgeButtonStyle(prominent: true, compact: true))
            .help("\(L10n.text("New Trade")) (⌘N)")
            .tourAnchor(.newTradeAction)
        }
    }

    @ViewBuilder
    private func tourOverlayView(anchors: [TourAnchorID: Anchor<CGRect>]) -> some View {
        if let tour = tourManager, tour.isActive {
            ProductTourOverlay(
                anchors: anchors,
                manager: tour,
                isDemoStore: store.isDemo,
                isSheetPresented: activeSheet != nil,
                onInspectSampleTrade: { handleInspectSampleTrade(tour) },
                onOpenTrialTradeEntry: handleOpenTrialTradeEntry,
                onStartMyJournal: { handleCompleteTourToJournal(tour) },
                onContinueDemo: { tour.finishTour(completed: true) },
                onReplayTour: { handleReplayTour(tour) },
                onSkip: { handleSkipTour(tour) }
            )
            .transition(.opacity)
        }
    }

    // MARK: - Root Action & Lifecycle Helpers

    private func cancelTourSync() {
        tourSyncTask?.cancel()
        tourSyncTask = nil
    }

    private func handleWelcomeGetStarted() {
        let alreadyCompleted = store.preferences.traderProfile.onboardingCompleted
        tourManager?.markWelcomeSeen(in: store)
        if alreadyCompleted {
            forceOnboardingAfterWelcome = true
        }
    }

    private func handleWelcomeExploreDemoTour() {
        tourManager?.markWelcomeSeen(in: store)
        forceOnboardingAfterWelcome = false
        launchDemoTour()
    }

    private func handleWelcomeSkip() {
        tourManager?.markWelcomeSeen(in: store)
        forceOnboardingAfterWelcome = false
        if !store.isDemo && !store.preferences.traderProfile.onboardingCompleted {
            store.preferences.traderProfile.onboardingCompleted = true
            try? store.savePreferences()
        }
        selectedPage = JournalPage.dashboard.rawValue
        pruneHiddenPages()
    }

    private func handleOnboardingStartDemoTour() {
        forceOnboardingAfterWelcome = false
        launchDemoTour()
    }

    private func handleOnboardingComplete() {
        forceOnboardingAfterWelcome = false
        selectedPage = JournalPage.dashboard.rawValue
        pruneHiddenPages()
    }

    private func launchDemoTour() {
        if let startTour {
            startTour()
        } else {
            openDemo()
            tourManager?.startTour(from: .dashboard)
        }
    }

    private func handleInspectSampleTrade(_ tour: ProductTourManager) {
        if let sample = store.scopedTrades.first {
            tour.sampleTradeInspected = true
            openTrade(sample)
        }
    }

    private func handleOpenTrialTradeEntry() {
        guard store.isDemo else { return }
        preTrialTradeCount = store.trades.count
        openNewTrade(advanced: false)
    }

    private func handleCompleteTourToJournal(_ tour: ProductTourManager) {
        if let finishTourToJournal {
            finishTourToJournal(true)
        } else {
            tour.finishTour(completed: true)
            startJournal()
        }
    }

    private func handleReplayTour(_ tour: ProductTourManager) {
        tour.replayTour()
        syncForTourStep(.welcome)
    }

    private func handleSkipTour(_ tour: ProductTourManager) {
        if let finishTourToJournal {
            finishTourToJournal(false)
        } else {
            tour.skipTour(in: store)
            startJournal()
        }
    }

    private func handleSheetDismiss() {
        if let baseline = preTrialTradeCount {
            if store.isDemo && store.trades.count > baseline {
                tourManager?.trialTradeRecorded = true
            }
            preTrialTradeCount = nil
        }
        if let next = pendingSheet {
            pendingSheet = nil
            activeSheet = next
        }
    }

    // MARK: - Sheet Router

    @ViewBuilder
    private func sheetView(for sheet: RootSheet) -> some View {
        switch sheet {
        case .tradeEditor(let route):
            TradeEditorView(record: route.record, initialAdvancedMode: route.startInAdvanced)
                .environment(store)
        case .tradeDetail(let route):
            TradeDetailView(tradeID: route.id, edit: { record in
                presentSheet(.tradeEditor(EditorRoute(record: record, startInAdvanced: true)))
            })
            .environment(store)
        case .commandPalette:
            commandPalette
        case .playbookEditor(let draft):
            PlaybookEditor(initial: draft).environment(store)
        case .accountEditor(let route):
            AccountEditor(initial: route.account).environment(store)
        case .dashboardLayout:
            DashboardLayoutEditor().environment(store)
        case .savePreset(let route):
            SavePresetSheet(filter: route.filter).environment(store)
        case .newChecklistTemplate:
            NewChecklistTemplateSheet().environment(store)
        case .editChecklistTemplate(let route):
            ChecklistTemplateEditor(template: route.template) { updated in
                do {
                    try store.updateWorkspace { ws in
                        if let idx = ws.templates.firstIndex(where: { $0.id == updated.id }) {
                            ws.templates[idx] = updated
                        } else {
                            ws.templates.append(updated)
                        }
                    }
                } catch {
                    store.report(error)
                }
            }.environment(store)
        case .reviewEditor(let route):
            ReviewEditor(initial: route.draft).environment(store)
        case .screenshotViewer(let route):
            ScreenshotViewer(initial: route.shot, onSave: route.onSave)
        case .missedDetail(let route):
            MissedOpportunityDetailSheet(opportunityID: route.opportunityID).environment(store)
        case .traderProfile:
            OnboardingView(isEditingExisting: true).environment(store)
        case .csvImport:
            VStack(spacing: 0) {
                HStack {
                    Text(L10n.text("Import CSV"))
                        .font(EdgeType.sectionTitle)
                    Spacer()
                    Button(L10n.text("Close")) { activeSheet = nil }
                        .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                        .keyboardShortcut(.cancelAction)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
                .overlay(alignment: .bottom) { Rectangle().fill(Palette.line).frame(height: 1) }
                CSVImportView().environment(store)
            }
            .frame(minWidth: 820, minHeight: 600)
            .background(Palette.canvas)
            .foregroundStyle(Palette.ink)
        }
    }

    // MARK: - Native Sidebar (3 Clean Groups · Neutral Selection · Zero Clutter)

    private var sidebarContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Subtle Brand Identity Header
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(Palette.raised)
                        .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(Palette.line, lineWidth: 1))
                    Image(systemName: "chart.line.uptrend.xyaxis")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Palette.ink)
                }
                .frame(width: 28, height: 28)
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: AppAttribution.brandName)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(Palette.ink)
                    Text(verbatim: store.selectedAccount.displayName)
                        .font(.system(size: 11))
                        .foregroundStyle(Palette.muted)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 14)

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    let favorites = store.workspace.favoritePages.compactMap { JournalPage(rawValue: $0) }
                    if !favorites.isEmpty {
                        sidebarGroup(L10n.text("Favorites"), pages: favorites)
                    }
                    sidebarGroup(L10n.text("Workspace"), pages: JournalPage.workspacePages)
                    sidebarGroup(L10n.text("Analysis"), pages: JournalPage.analysisPages)
                    sidebarGroup(L10n.text("Management"), pages: JournalPage.managementPages)
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 16)
            }
            .scrollIndicators(.hidden)

            // Subtle Local-First Status Footer (developer attribution lives in Settings → About & macOS About panel)
            VStack(alignment: .leading, spacing: 0) {
                Rectangle().fill(Palette.lineSubtle).frame(height: 1)
                HStack(spacing: 6) {
                    Image(systemName: store.isDemo ? "tray.full" : "lock.shield")
                        .font(.system(size: 11))
                        .foregroundStyle(store.isDemo ? Palette.warning : Palette.muted)
                    Text(store.isDemo ? L10n.tr("Demo Modu · Ayrı Alan", en: "Demo Mode · Isolated") : L10n.tr("Yerel · Bu Mac'te", en: "Local · On this Mac"))
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(Palette.muted)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }
            .tourAnchor(.sidebarLocalStatus)
        }
        .frame(minHeight: 0, maxHeight: .infinity)
        .background(Palette.sidebar)
    }

    private func sidebarGroup(_ title: String, pages: [JournalPage]) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Palette.tertiary)
                .padding(.horizontal, 10)
                .padding(.bottom, 4)
                .accessibilityAddTraits(.isHeader)
            ForEach(pages) { item in
                sidebarRow(item)
            }
        }
    }

    private func isSidebarSelected(_ item: JournalPage) -> Bool {
        if page == item { return true }
        if item == .analytics && [.setups, .statistics, .mistakes].contains(page) { return true }
        if item == .tradeReview && page == .review { return true }
        if item == .trades && [.screenshots, .dataImport, .newTrade, .missed].contains(page) { return true }
        return false
    }

    private func toggleFavoritePage(_ item: JournalPage) {
        do {
            try store.updateWorkspace { ws in
                if let idx = ws.favoritePages.firstIndex(of: item.rawValue) {
                    ws.favoritePages.remove(at: idx)
                } else {
                    ws.favoritePages.append(item.rawValue)
                }
            }
        } catch { store.report(error) }
    }

    private func sidebarRow(_ item: JournalPage) -> some View {
        let isSelected = isSidebarSelected(item)
        let isFav = store.workspace.favoritePages.contains(item.rawValue)
        let badgeCount: Int? = {
            switch item {
            case .trades: return store.scopedTrades.isEmpty ? nil : store.scopedTrades.count
            case .tradeReview:
                let unreviewed = store.scopedTrades.filter { store.workspace.tradeReviews[$0.id] == nil && $0.notes.lesson.isEmpty }.count
                return unreviewed > 0 ? unreviewed : nil
            case .playbook: return store.setups.isEmpty ? nil : store.setups.count
            default: return nil
            }
        }()

        return Button {
            if page != item {
                page = item
                if store.preferences.animations && !reduceMotion { EdgeHaptics.tick() }
            }
        } label: {
            HStack(spacing: 9) {
                Image(systemName: item.icon)
                    .font(.system(size: 13.5, weight: isSelected ? .medium : .regular))
                    .foregroundStyle(isSelected ? Palette.ink : Palette.muted)
                    .frame(width: 18)
                Text(item.displayTitle)
                    .font(.system(size: 13, weight: isSelected ? .medium : .regular))
                    .foregroundStyle(isSelected ? Palette.ink : Palette.muted)
                    .lineLimit(1)
                Spacer(minLength: 4)
                if let count = badgeCount {
                    Text(count.description)
                        .font(.system(size: 11))
                        .monospacedDigit()
                        .foregroundStyle(Palette.tertiary)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 30, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 2)
        }
        .buttonStyle(SidebarRowHoverStyle(selected: isSelected))
        .contextMenu {
            Button {
                toggleFavoritePage(item)
            } label: {
                Label(
                    isFav ? L10n.tr("Favorilerden Çıkar", en: "Unpin Favorite") : L10n.tr("Favorilere Sabitle", en: "Pin to Favorites"),
                    systemImage: isFav ? "pin.slash" : "pin"
                )
            }
        }
        .help(item.shortcutLabel.map { "\(item.displayTitle) (\($0))" } ?? item.displayTitle)
        .accessibilityLabel(item.displayTitle)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    // MARK: - Demo Workspace Banner (Restrained & Clear)

    private var demoBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "info.circle")
                .font(.system(size: 13))
                .foregroundStyle(Palette.warning)
            Text(L10n.tr("Demo verileri görüntüleniyor. Gerçek günlüğünüz ayrı tutulur.", en: "Viewing sample data. Your personal journal stays separate."))
                .font(.system(size: 12))
                .foregroundStyle(Palette.ink)
            Spacer(minLength: 8)
            if tourManager?.isActive != true {
                Button {
                    if let startTour {
                        startTour()
                    } else {
                        tourManager?.startTour(from: .welcome)
                    }
                } label: {
                    Label(L10n.tr("Ürün Turu", en: "Product Tour"), systemImage: "play.circle")
                }
                .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
            }
            Button(L10n.tr("Gerçek Günlüğe Dön", en: "Return to Journal"), action: startJournal)
                .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
        .background(Palette.panel)
        .overlay(alignment: .bottom) { Rectangle().fill(Palette.line).frame(height: 1) }
    }

    // MARK: - Zero-Freeze LRU Detail Workspace

    @ViewBuilder
    private var detailWorkspace: some View {
        if initialPage != nil {
            EquatablePageSlot(
                page: normalizedPage(page),
                tradesQuery: normalizedPage(page) == .trades ? globalQuery : "",
                openTrade: openTrade,
                newTrade: { openNewTrade(advanced: false) },
                openDemo: openDemo,
                openPlaybook: openPlaybook
            )
        } else {
            let activePage = normalizedPage(page)
            // Never keep AppKit-backed Table (.trades) mounted invisibly at opacity(0) behind sibling pages,
            // because hidden NSTableView/NSScrollView subtrees can interfere with macOS unified toolbar scroll pockets.
            let cachedSafePages = visitedPages.filter { $0 != .trades || activePage == .trades }
            let pagesToMount = cachedSafePages.contains(activePage) ? cachedSafePages : (cachedSafePages + [activePage])
            ZStack(alignment: .topLeading) {
                ForEach(pagesToMount) { item in
                    let isActive = item == activePage
                    EquatablePageSlot(
                        page: item,
                        tradesQuery: item == .trades ? globalQuery : "",
                        openTrade: openTrade,
                        newTrade: { openNewTrade(advanced: false) },
                        openDemo: openDemo,
                        openPlaybook: openPlaybook
                    )
                    .equatable()
                    .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .topLeading)
                    .background(Palette.canvas)
                    .environment(\.tourPageIsVisible, isActive)
                    .opacity(isActive ? 1 : 0)
                    .animation(reduceMotion || !store.preferences.animations ? nil : .easeInOut(duration: 0.22), value: activePage)
                    .allowsHitTesting(isActive)
                    .accessibilityHidden(!isActive)
                    .zIndex(isActive ? 1 : 0)
                }
            }
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .topLeading)
            .clipped()
            .onAppear { touchVisitedPage(activePage) }
            .onChange(of: selectedPage) { _, _ in touchVisitedPage(normalizedPage(page)) }
            .onChange(of: store.revision) { _, _ in pruneHiddenPages() }
            .onChange(of: store.preferences.theme) { _, _ in pruneHiddenPages() }
            .onChange(of: store.preferences.language) { _, _ in pruneHiddenPages() }
        }
    }

    private func openNewTrade(advanced: Bool = false) {
        presentSheet(.tradeEditor(EditorRoute(record: nil, startInAdvanced: advanced)))
    }
    private func openTrade(_ record: TradeRecord) {
        presentSheet(.tradeDetail(DetailRoute(id: record.id)))
    }
    private func openPlaybook(_ draft: PlaybookDraft) {
        presentSheet(.playbookEditor(draft))
    }
    private func showSearch() {
        globalQuery = ""
        presentSheet(.commandPalette(UUID()))
    }

    private var matchingPages: [JournalPage] {
        JournalPage.primarySidebarPages.filter {
            globalQuery.isEmpty
                || $0.rawValue.localizedCaseInsensitiveContains(globalQuery)
                || $0.displayTitle.localizedCaseInsensitiveContains(globalQuery)
        }
    }

    private var matchingTrades: [TradeRecord] {
        let prepared = TradeSearch.PreparedQuery(globalQuery)
        return store.scopedTrades.filter { prepared.matches($0) }
    }

    private func submitSearch() {
        if let item = matchingPages.first {
            activeSheet = nil
            page = item
        } else if let trade = matchingTrades.first {
            openTrade(trade)
        }
    }

    // MARK: - Command Palette (⌘K)

    private var commandPalette: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 15))
                    .foregroundStyle(Palette.muted)
                TextField(L10n.text("Search trades or jump to a page…"), text: $globalQuery)
                    .textFieldStyle(.plain)
                    .font(.system(size: 15))
                    .focused($searchFocused)
                    .onSubmit(submitSearch)
                Button { activeSheet = nil } label: {
                    Text("Esc")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(Palette.muted)
                }
                .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                .keyboardShortcut(.cancelAction)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)

            Rectangle().fill(Palette.line).frame(height: 1)

            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    if !matchingPages.isEmpty {
                        Text(L10n.tr("Sayfalar ve Komutlar", en: "Pages & Commands"))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Palette.tertiary)
                            .padding(.horizontal, 10)
                            .padding(.top, 6)
                            .padding(.bottom, 4)

                        Button {
                            openNewTrade(advanced: false)
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "plus.circle").frame(width: 18).foregroundStyle(Palette.muted)
                                Text(L10n.text("Quick Entry"))
                                Spacer()
                                Text("⌘N").font(.system(size: 11, design: .monospaced)).foregroundStyle(Palette.tertiary)
                            }
                            .font(.system(size: 13))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                        }
                        .buttonStyle(NavigationButtonStyle())

                        ForEach(matchingPages) { item in
                            Button {
                                activeSheet = nil
                                page = item
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: item.icon).frame(width: 18).foregroundStyle(Palette.muted)
                                    Text(item.displayTitle)
                                    Spacer()
                                    if let sc = item.shortcutLabel {
                                        Text(sc).font(.system(size: 11, design: .monospaced)).foregroundStyle(Palette.tertiary)
                                    }
                                }
                                .font(.system(size: 13))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                            }
                            .buttonStyle(NavigationButtonStyle())
                        }
                    }

                    if !matchingTrades.isEmpty {
                        Text(globalQuery.isEmpty ? L10n.text("Recent Trades") : L10n.tr("Eşleşen İşlemler", en: "Matching Trades"))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Palette.tertiary)
                            .padding(.horizontal, 10)
                            .padding(.top, 12)
                            .padding(.bottom, 4)

                        ForEach(Array(matchingTrades.prefix(globalQuery.isEmpty ? 6 : 25))) { trade in
                            Button { openTrade(trade) } label: {
                                HStack(spacing: 10) {
                                    Text(verbatim: trade.instrument)
                                        .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                                        .foregroundStyle(Palette.ink)
                                    Text(L10n.text(trade.direction))
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(trade.direction == "Long" ? Palette.positive : Palette.negative)
                                    Text(trade.setupID == nil ? L10n.text(trade.setupName) : trade.setupName)
                                        .font(.system(size: 12))
                                        .foregroundStyle(Palette.muted)
                                        .lineLimit(1)
                                    Spacer()
                                    Text(Format.r(trade.rMultiple))
                                        .font(.system(size: 12, design: .monospaced))
                                        .monospacedDigit()
                                        .foregroundStyle(Palette.outcome(trade.rMultiple ?? 0))
                                    Text(verbatim: Format.money(trade.netPnL, currency: store.currency(for: trade.id)))
                                        .font(.system(size: 12.5, weight: .medium))
                                        .monospacedDigit()
                                        .foregroundStyle(Palette.outcome(trade.netPnL))
                                        .frame(width: 90, alignment: .trailing)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                            }
                            .buttonStyle(NavigationButtonStyle())
                        }
                    }

                    if matchingPages.isEmpty && matchingTrades.isEmpty {
                        EmptyJournal(
                            title: L10n.tr("Sonuç bulunamadı", en: "No results found"),
                            subtitle: L10n.tr("Enstrüman, strateji, not veya sayfa adıyla tekrar arayın.", en: "Try another instrument, strategy, note, or page name.")
                        )
                    }
                }
                .padding(12)
            }

            Rectangle().fill(Palette.line).frame(height: 1)
            HStack {
                Text(L10n.tr("↵ Aç · Esc Kapat", en: "↵ Open · Esc Close"))
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(Palette.muted)
                Spacer()
                Button(L10n.text("Show all matching trades")) {
                    page = .trades
                    activeSheet = nil
                }
                .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Palette.panel)
        }
        .frame(width: 640, height: 520)
        .background(Palette.canvas)
        .foregroundStyle(Palette.ink)
        .onAppear { searchFocused = true }
    }
}

/// Equatable wrapper preventing SwiftUI from re-evaluating cached sibling pages when switching sidebar tabs.
private struct EquatablePageSlot: View, Equatable {
    let page: JournalPage
    let tradesQuery: String
    let openTrade: (TradeRecord) -> Void
    let newTrade: () -> Void
    let openDemo: () -> Void
    let openPlaybook: (PlaybookDraft) -> Void

    static func == (lhs: EquatablePageSlot, rhs: EquatablePageSlot) -> Bool {
        lhs.page == rhs.page && lhs.tradesQuery == rhs.tradesQuery
    }

    var body: some View {
        switch page {
        case .dashboard:
            DashboardView(openTrade: openTrade, newTrade: newTrade, openDemo: openDemo)
        case .trades, .newTrade:
            TradesView(initialQuery: tradesQuery, openTrade: openTrade, newTrade: newTrade)
        case .calendar:
            CalendarView(openTrade: openTrade)
        case .planning:
            PlanningView()
        case .missed:
            MissedOpportunitiesView()
        case .analytics:
            AnalyticsHubView(initialTab: .explorer, openTrade: openTrade, openPlaybook: openPlaybook)
        case .insights:
            JournalInsightsView(openTrade: openTrade)
        case .strategyStudio:
            StrategyStudioView()
        case .tradeReview, .review:
            TradeReviewStudioView(openTrade: openTrade)
        case .setups:
            AnalyticsHubView(initialTab: .setups, openTrade: openTrade, openPlaybook: openPlaybook)
        case .statistics:
            AnalyticsHubView(initialTab: .statistics, openTrade: openTrade, openPlaybook: openPlaybook)
        case .mistakes:
            AnalyticsHubView(initialTab: .mistakes, openTrade: openTrade, openPlaybook: openPlaybook)
        case .playbook:
            PlaybookView(openPlaybook: openPlaybook)
        case .accounts:
            AccountRiskView()
        case .reports:
            ReportsExportsView()
        case .screenshots:
            ScreenshotLibraryView(openTrade: openTrade)
        case .dataImport:
            CSVImportView()
        case .settings:
            SettingsView(openDemo: openDemo)
        }
    }
}

/// Unified Analysis → Performance Analytics hub consolidating Historical Performance Explorer,
/// Historical Equity & Drawdown Lab, Breakdowns, Setup Analysis, Statistics, and Mistakes.
struct AnalyticsHubView: View {
    enum Tab: String, CaseIterable, Identifiable {
        case explorer = "Performance Explorer"
        case equityLab = "Equity & Drawdown"
        case breakdowns = "Breakdowns"
        case setups = "Setup Analysis"
        case statistics = "Statistics"
        case mistakes = "Mistakes"
        var id: String { rawValue }
    }

    @State private var activeTab: Tab
    var openTrade: (TradeRecord) -> Void
    var openPlaybook: ((PlaybookDraft) -> Void)? = nil

    init(initialTab: Tab = .explorer, openTrade: @escaping (TradeRecord) -> Void, openPlaybook: ((PlaybookDraft) -> Void)? = nil) {
        _activeTab = State(initialValue: initialTab)
        self.openTrade = openTrade
        self.openPlaybook = openPlaybook
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                SegmentedTabs(options: Tab.allCases, selection: $activeTab, title: { $0.rawValue })
                Spacer()
            }
            .padding(.horizontal, 28)
            .padding(.top, 16)
            .padding(.bottom, 6)

            Group {
                switch activeTab {
                case .explorer:
                    PerformanceExplorerView(openTrade: openTrade)
                case .equityLab:
                    HistoricalEquityLabView()
                case .breakdowns:
                    AnalyticsView(mode: .analytics, openPlaybook: openPlaybook)
                case .setups:
                    AnalyticsView(mode: .setups, openPlaybook: openPlaybook)
                case .statistics:
                    AnalyticsView(mode: .statistics, openPlaybook: openPlaybook)
                case .mistakes:
                    MistakesView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onReceive(NotificationCenter.default.publisher(for: .tourOpenExplorerTab)) { _ in
            activeTab = .explorer
        }
    }
}

// MARK: - Scoped Root Modifiers (Prevent Monolithic Type-Check Complexity)

private struct RootTourLifecycleModifier: ViewModifier {
    let tourManager: ProductTourManager?
    let onSyncStep: (ProductTourStep) -> Void
    let onCancelSync: () -> Void

    func body(content: Content) -> some View {
        content
            .onAppear {
                if let tour = tourManager, tour.isActive {
                    onSyncStep(tour.currentStep)
                }
            }
            .onDisappear {
                onCancelSync()
            }
            .onChange(of: tourManager?.currentStep) { _, newStep in
                if let tour = tourManager, tour.isActive, let newStep {
                    onSyncStep(newStep)
                }
            }
            .onChange(of: tourManager?.isActive ?? false) { _, active in
                if active, let tour = tourManager {
                    onSyncStep(tour.currentStep)
                } else {
                    onCancelSync()
                }
            }
    }
}

private struct RootSheetAndAlertModifier<SheetContent: View>: ViewModifier {
    @Binding var activeSheet: RootSheet?
    let errorPresented: Binding<Bool>
    let errorMessage: String
    let onDismissSheet: () -> Void
    let onClearError: () -> Void
    let sheetContent: (RootSheet) -> SheetContent

    func body(content: Content) -> some View {
        content
            .sheet(item: $activeSheet, onDismiss: onDismissSheet, content: sheetContent)
            .alert(L10n.text("Journal error"), isPresented: errorPresented) {
                Button(L10n.text("OK"), action: onClearError)
            } message: {
                Text(L10n.text(errorMessage))
            }
    }
}

private struct RootNotificationModifier: ViewModifier {
    let onNewTrade: () -> Void
    let onNewAdvancedTrade: () -> Void
    let onCommandPalette: () -> Void
    let onOpenSettings: () -> Void
    let onOpenPage: (JournalPage) -> Void

    func body(content: Content) -> some View {
        content
            .onReceive(NotificationCenter.default.publisher(for: .newTrade)) { _ in
                onNewTrade()
            }
            .onReceive(NotificationCenter.default.publisher(for: .newAdvancedTrade)) { _ in
                onNewAdvancedTrade()
            }
            .onReceive(NotificationCenter.default.publisher(for: .commandPalette)) { _ in
                onCommandPalette()
            }
            .onReceive(NotificationCenter.default.publisher(for: .openSettings)) { _ in
                onOpenSettings()
            }
            .onReceive(NotificationCenter.default.publisher(for: .openPage)) { note in
                if let target = note.object as? JournalPage {
                    onOpenPage(target)
                }
            }
    }
}
