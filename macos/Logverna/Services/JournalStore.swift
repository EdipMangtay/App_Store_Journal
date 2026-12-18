import Foundation
import SwiftData
import Observation
import os

struct JournalError: LocalizedError {
    var message: String
    var errorDescription: String? { message }
}

private struct WorkspaceCacheOutputs: Sendable {
    var performance = Performance()
    var rStability = 0.0
    var curve: [CurvePoint] = []
    var comparisons: [Comparison] = []
    var edgeMatrix: [EdgeCombination] = []
    var sessionGroups: [MetricGroup] = []
    var monthlyProcess: [MonthlyProcess] = []
    var mistakes: [MetricGroup] = []
    var setupPerformances: [UUID?: Performance] = [:]
    var risk: RiskSnapshot
    var underwater = WorkstationAnalytics.Underwater()
    var heatmapBuckets: [Int: Performance] = [:]
    var equityLab = HistoricalAnalyticsEngine.HistoricalEquityLabReport()
    var strategyMetrics: [HistoricalAnalyticsEngine.HistoricalStrategyMetrics] = []
    var monthPerf = Performance()
    var monthBuckets: [Date: [TradeRecord]] = [:]
    var monthDayStats: [Date: Performance] = [:]
    var todayPnL = 0.0
    var classifications: [Classification: Int] = [:]
    var accountPerformances: [UUID: Performance] = [:]
}
@MainActor @Observable final class JournalStore {
    let container: ModelContainer
    let context: ModelContext
    let isDemo: Bool
    private(set) var trades: [TradeRecord] = []
    private(set) var setups: [Setup] = []
    private(set) var instruments: [Instrument] = []
    private(set) var customRules: [CustomRule] = []
    private(set) var reviews: [Review] = []
    private(set) var revision = 0
    var preferences: JournalPreferences
    var errorMessage: String?
    private var models: [UUID: Trade] = [:]
    /// Stable Application Support location, independent from the application bundle.
    let storageURL: URL?
    let backupDirectoryURL: URL?
    let missedMediaDirectoryURL: URL?
    private let preferencesURL: URL?
    @ObservationIgnored private var missedMediaMemoryCache: [UUID: Data] = [:]
    private let usesLegacyPreferences: Bool
    private(set) var lastBackupDate: Date?
    private(set) var backupErrorMessage: String?
    private var dailyBackupDay: String?
    private(set) var workspace = WorkspaceState()
    private(set) var selectedAccount: TradingAccount = TradingAccount(id: TradingAccount.legacyID, name: TradingAccount.defaultAccountName, currency: "USD", startingBalance: 50000)
    private(set) var scopedTrades: [TradeRecord] = []
    private(set) var scopedPerformance = Performance()
    private(set) var scopedCurve: [CurvePoint] = []
    private(set) var scopedTodayPnL = 0.0
    private(set) var scopedClassifications: [Classification: Int] = [:]
    private(set) var scopedComparisons: [Comparison] = []
    private(set) var scopedEdgeMatrix: [EdgeCombination] = []
    private(set) var scopedSessionGroups: [MetricGroup] = []
    private(set) var scopedMonthlyProcess: [MonthlyProcess] = []
    private(set) var scopedMistakes: [MetricGroup] = []
    private(set) var scopedHeatmapBuckets: [Int: Performance] = [:]
    private(set) var scopedSetupPerformances: [UUID?: Performance] = [:]
    private(set) var scopedRisk = RiskSnapshot(balance: 50000, realized: 0, today: 0, days: 0, todayCount: 0, floor: nil, remaining: nil, dailyRemaining: nil, consistency: nil, unverified: false, historicalBreach: false, oversizedTrades: 0, dailyCountBreaches: 0)
    private(set) var scopedUnderwater = WorkstationAnalytics.Underwater()
    private(set) var scopedRStability = 0.0
    private(set) var scopedEquityLab = HistoricalAnalyticsEngine.HistoricalEquityLabReport()
    private(set) var scopedStrategyMetrics: [HistoricalAnalyticsEngine.HistoricalStrategyMetrics] = []
    private(set) var scopedInsights = JournalInsightsEngine.InsightsReport()
    private(set) var scopedProcessReport = ProcessTrackerEngine.ProcessReport()
    private(set) var scopedReflectionSummary = ProcessTrackerEngine.ReflectionSummaryReport()
    private(set) var scopedScreenshotCounts: [UUID: Int] = [:]
    private(set) var scopedPlaybookIdealImages: [UUID: [ScreenshotDraft]] = [:]
    private(set) var scopedAccountPerformances: [UUID: Performance] = [:]
    private(set) var scopedCurrentMonthKey = ""
    private(set) var scopedCurrentMonthPerf = Performance()
    private(set) var scopedCurrentMonthBuckets: [Date: [TradeRecord]] = [:]
    private(set) var scopedCurrentMonthDayStats: [Date: Performance] = [:]
    private(set) var scopedMissedOpportunities: [MissedOpportunity] = []
    private(set) var scopedStrategyCards: [StrategyDashboardCard] = []
    @ObservationIgnored private var accountsByID: [UUID: TradingAccount] = [:]
    @ObservationIgnored private var rollingCache: [Int: [WorkstationAnalytics.RollingPoint]] = [:]
    @ObservationIgnored private var groupCache: [AnalysisDimension: [MetricGroup]] = [:]
    @ObservationIgnored private var undoStack: [[TradeRecord]] = []
    var canUndoLastTradeAction: Bool { !undoStack.isEmpty }
    var accountCurrency: String { selectedAccount.currency }
    func accountID(for tradeID: UUID) -> UUID { workspace.assignments[tradeID] ?? TradingAccount.legacyID }
    func currency(for tradeID: UUID) -> String { accountsByID[accountID(for: tradeID)]?.currency ?? preferences.currency }

    func cachedRolling(window: Int) -> [WorkstationAnalytics.RollingPoint] {
        let w = max(3, min(window, max(3, scopedTrades.count)))
        if let hit = rollingCache[w] { return hit }
        let computed = WorkstationAnalytics.rolling(scopedTrades, window: w)
        rollingCache[w] = computed
        return computed
    }

    func cachedGroups(by dimension: AnalysisDimension) -> [MetricGroup] {
        if let hit = groupCache[dimension] { return hit }
        let computed = AnalyticsEngine.groups(scopedTrades, by: dimension, calendar: preferences.calendar)
        groupCache[dimension] = computed
        return computed
    }

    func dayKey(for date: Date) -> String {
        let cal = preferences.calendar
        let comps = cal.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", comps.year ?? 2026, comps.month ?? 1, comps.day ?? 1)
    }
    private func rebuildWorkspaceCaches() {
        accountsByID = Dictionary(workspace.accounts.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let active = accountsByID[workspace.selectedAccountID] ?? TradingAccount(id: TradingAccount.legacyID, name: TradingAccount.defaultAccountName, currency: preferences.currency, startingBalance: preferences.accountSize)
        selectedAccount = active
        let targetID = active.id
        let filtered: [TradeRecord]
        if workspace.accounts.count <= 1 && targetID == TradingAccount.legacyID && workspace.assignments.values.allSatisfy({ $0 == targetID }) {
            filtered = trades
        } else {
            filtered = trades.filter { (workspace.assignments[$0.id] ?? TradingAccount.legacyID) == targetID }
        }
        scopedTrades = filtered
        let cal = preferences.calendar
        let now = Date()
        let ordered = AnalyticsEngine.orderedByRealizedDate(filtered)

        // Fan out independent O(N) analytics across Apple Silicon performance cores using lock-protected
        // Sendable outputs (zero @unchecked Sendable boxes, zero unsafe pointers, zero shared writes during compute).
        let initialRisk = RiskSnapshot(
            balance: active.startingBalance, realized: 0, today: 0, days: 0, todayCount: 0,
            floor: nil, remaining: nil, dailyRemaining: nil, consistency: nil,
            unverified: false, historicalBreach: false, oversizedTrades: 0, dailyCountBreaches: 0
        )
        let outputsLock = OSAllocatedUnfairLock(initialState: WorkspaceCacheOutputs(risk: initialRisk))
        let monthInterval = cal.dateInterval(of: .month, for: now)
        let allTradesSnapshot = trades
        let assignmentsSnapshot = workspace.assignments
        let accountsSnapshot = workspace.accounts
        let cashFlowsSnapshot = workspace.accountCashFlows

        let runTask: @Sendable (Int) -> Void = { task in
            switch task {
            case 0:
                let p = AnalyticsEngine.performance(ordered)
                let rStab = AnalyticsEngine.rStandardDeviation(ordered)
                outputsLock.withLock {
                    $0.performance = p
                    $0.rStability = rStab
                }
            case 1:
                let c = AnalyticsEngine.curve(ordered)
                outputsLock.withLock { $0.curve = c }
            case 2:
                let cmp = AnalyticsEngine.comparisons(ordered)
                outputsLock.withLock { $0.comparisons = cmp }
            case 3:
                let edges = AnalyticsEngine.edgeMatrix(ordered)
                outputsLock.withLock { $0.edgeMatrix = edges }
            case 4:
                let sess = AnalyticsEngine.groups(ordered, by: .session, calendar: cal)
                let monthly = AnalyticsEngine.monthlyProcess(ordered, calendar: cal)
                outputsLock.withLock {
                    $0.sessionGroups = sess
                    $0.monthlyProcess = monthly
                }
            case 5:
                let m = AnalyticsEngine.mistakes(ordered)
                let sp = AnalyticsEngine.setupPerformances(ordered)
                outputsLock.withLock {
                    $0.mistakes = m
                    $0.setupPerformances = sp
                }
            case 6:
                let hb = AnalyticsEngine.heatmapBuckets(ordered, calendar: cal)
                outputsLock.withLock { $0.heatmapBuckets = hb }
            case 7:
                let r = WorkstationAnalytics.risk(ordered, account: active, calendar: cal, now: now, cashFlows: cashFlowsSnapshot)
                let uw = WorkstationAnalytics.underwater(ordered)
                outputsLock.withLock {
                    $0.risk = r
                    $0.underwater = uw
                }
            case 8:
                let acctFlows = cashFlowsSnapshot.filter { $0.accountID == active.id && $0.date <= now }
                let dep = acctFlows.filter { $0.kind == "Deposit" }.reduce(0.0) { $0 + ($1.amount.isFinite ? max(0, $1.amount) : 0) }
                let wdr = acctFlows.filter { $0.kind == "Withdrawal" }.reduce(0.0) { $0 + ($1.amount.isFinite ? max(0, $1.amount) : 0) }
                let lab = HistoricalAnalyticsEngine.analyzeEquityAndDrawdown(
                    trades: ordered,
                    startingBalance: active.startingBalance,
                    calendar: cal,
                    deposits: dep,
                    withdrawals: wdr
                )
                outputsLock.withLock { $0.equityLab = lab }
            case 9:
                let sm = HistoricalAnalyticsEngine.buildStrategyMetrics(trades: ordered, calendar: cal)
                outputsLock.withLock { $0.strategyMetrics = sm }
            case 10:
                if let interval = monthInterval {
                    let monthTrades = ordered.filter { $0.realizedDate >= interval.start && $0.realizedDate < interval.end }
                    let mp = AnalyticsEngine.performance(monthTrades)
                    let buckets = Dictionary(grouping: monthTrades) { cal.startOfDay(for: $0.realizedDate) }
                    let dayStats = buckets.mapValues { AnalyticsEngine.performance($0) }
                    outputsLock.withLock {
                        $0.monthPerf = mp
                        $0.monthBuckets = buckets
                        $0.monthDayStats = dayStats
                    }
                }
            default:
                var localToday = 0.0
                var localCounts: [Classification: Int] = [:]
                for t in ordered {
                    localCounts[t.classification, default: 0] += 1
                    if cal.isDate(t.realizedDate, inSameDayAs: now) { localToday += t.netPnL }
                }
                var grouped: [UUID: [TradeRecord]] = [:]
                for t in allTradesSnapshot {
                    let aid = assignmentsSnapshot[t.id] ?? TradingAccount.legacyID
                    grouped[aid, default: []].append(t)
                }
                var perfs: [UUID: Performance] = [:]
                perfs.reserveCapacity(accountsSnapshot.count)
                for a in accountsSnapshot {
                    perfs[a.id] = AnalyticsEngine.performance(grouped[a.id] ?? [])
                }
                let finalToday = localToday
                let finalCounts = localCounts
                let finalPerfs = perfs
                outputsLock.withLock {
                    $0.todayPnL = finalToday
                    $0.classifications = finalCounts
                    $0.accountPerformances = finalPerfs
                }
            }
        }

        if ordered.count >= 24 && HardwareProfile.performanceCoreCount >= 2 {
            HardwareProfile.performOnPCores(iterations: 12, runTask)
        } else {
            for i in 0..<12 { runTask(i) }
        }

        let out = outputsLock.withLock { $0 }
        scopedPerformance = out.performance
        scopedCurve = out.curve
        scopedTodayPnL = out.todayPnL
        scopedClassifications = out.classifications
        scopedComparisons = out.comparisons
        scopedEdgeMatrix = out.edgeMatrix
        scopedSessionGroups = out.sessionGroups
        scopedMonthlyProcess = out.monthlyProcess
        scopedMistakes = out.mistakes
        scopedHeatmapBuckets = out.heatmapBuckets
        scopedSetupPerformances = out.setupPerformances
        scopedRisk = out.risk
        scopedUnderwater = out.underwater
        scopedRStability = out.rStability
        scopedEquityLab = out.equityLab
        scopedStrategyMetrics = out.strategyMetrics
        scopedAccountPerformances = out.accountPerformances
        scopedCurrentMonthKey = monthInterval.map { "\(active.id.uuidString)-\($0.start.timeIntervalSince1970)-\(cal.timeZone.identifier)" } ?? ""
        scopedCurrentMonthPerf = out.monthPerf
        scopedCurrentMonthBuckets = out.monthBuckets
        scopedCurrentMonthDayStats = out.monthDayStats
        scopedMissedOpportunities = workspace.missedOpportunities.sorted { $0.date > $1.date }
        scopedStrategyCards = PersonalizationEngine.dashboardStrategyCards(trades: ordered, profile: preferences.traderProfile)

        // Build lightweight screenshot count map on @MainActor (no image decoding)
        var shotCounts: [UUID: Int] = [:]
        shotCounts.reserveCapacity(ordered.count)
        for t in ordered {
            shotCounts[t.id] = models[t.id]?.screenshots.count ?? 0
        }
        scopedScreenshotCounts = shotCounts

        // Pure deterministic Journal Insights, Process Tracker, and Reflection summaries
        scopedInsights = JournalInsightsEngine.generate(
            trades: ordered,
            tradeReviews: workspace.tradeReviews,
            screenshotCountsByTrade: shotCounts,
            currency: active.currency,
            calendar: cal
        )
        scopedProcessReport = ProcessTrackerEngine.evaluate(
            trades: ordered,
            rules: workspace.processRules,
            supplements: workspace.supplements,
            tradeReviews: workspace.tradeReviews,
            screenshotCounts: shotCounts
        )
        scopedReflectionSummary = ProcessTrackerEngine.summarizeReflections(
            reflections: workspace.reflections,
            trades: ordered
        )

        var imgMap: [UUID: [ScreenshotDraft]] = [:]
        var prewarmThumbs: [(data: Data, key: String)] = []
        for s in setups {
            if let data = s.playbook?.idealImagesData, !data.isEmpty,
               let decoded = try? BackupService.decodeImages(data) {
                imgMap[s.id] = decoded
                for shot in decoded.prefix(4) where !shot.thumbnailData.isEmpty {
                    prewarmThumbs.append((data: shot.thumbnailData, key: "playbook-\(shot.id.uuidString)"))
                }
            }
        }
        for item in scopedMissedOpportunities.prefix(36) {
            if let cover = item.images.first, !cover.thumbnailData.isEmpty {
                prewarmThumbs.append((data: cover.thumbnailData, key: "missed-thumb-\(cover.id.uuidString)"))
            }
        }
        if !prewarmThumbs.isEmpty {
            ImageCache.shared.prewarm(prewarmThumbs)
        }
        scopedPlaybookIdealImages = imgMap

        rollingCache.removeAll(keepingCapacity: true)
        groupCache.removeAll(keepingCapacity: true)
        groupCache[.session] = out.sessionGroups

        // Asynchronously warm search index in the background on Apple Silicon efficiency/performance cores
        let snapshot = ordered
        DispatchQueue.global(qos: .utility).async {
            TradeSearch.prewarm(snapshot)
        }
    }
    func updateWorkspace(_ change: (inout WorkspaceState) throws -> Void) throws {
        var next = workspace; try change(&next); try next.validate(tradeIDs: Set(trades.map(\.id)))
        try commit { try persistWorkspace(next) }
    }
    func persistWorkspace(_ value: WorkspaceState) throws {
        let data = try JSONEncoder().encode(value)
        if let model = try context.fetch(FetchDescriptor<WorkspaceDocument>()).first { model.payload = data }
        else { context.insert(WorkspaceDocument(payload: data)) }
    }
    static let schema = Schema(versionedSchema: JournalSchemaV2.self)
    init(demo: Bool, storageURL: URL? = nil) throws {
        isDemo = demo
        usesLegacyPreferences = !demo && storageURL == nil
        let resolvedURL: URL?
        if demo { resolvedURL = nil }
        else { resolvedURL = try storageURL ?? Self.defaultStoreURL() }
        self.storageURL = resolvedURL
        backupDirectoryURL = resolvedURL.map { $0.deletingLastPathComponent().appendingPathComponent($0.deletingPathExtension().lastPathComponent + "-Backups", isDirectory: true) }
        missedMediaDirectoryURL = resolvedURL.map { $0.deletingLastPathComponent().appendingPathComponent($0.deletingPathExtension().lastPathComponent + "-MissedMedia", isDirectory: true) }
        preferencesURL = resolvedURL?.deletingPathExtension().appendingPathExtension("preferences.json")
        let loadedPreferences: JournalPreferences
        if let preferencesURL, FileManager.default.fileExists(atPath: preferencesURL.path) {
            // Never replace an unreadable preferences file with defaults.
            loadedPreferences = try JSONDecoder().decode(JournalPreferences.self, from: Data(contentsOf: preferencesURL))
        } else if usesLegacyPreferences, let data = UserDefaults.standard.data(forKey: "journal.preferences"), let saved = try? JSONDecoder().decode(JournalPreferences.self, from: data) {
            loadedPreferences = saved
        } else { loadedPreferences = JournalPreferences() }
        preferences = loadedPreferences
        L10n.setLanguage(loadedPreferences.language)
        let configuration: ModelConfiguration
        if demo { configuration = ModelConfiguration(schema: Self.schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none) }
        else {
            guard let resolvedURL else { throw JournalError(message: "Yerel günlük konumu belirlenemedi.") }
            try FileManager.default.createDirectory(at: resolvedURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            configuration = ModelConfiguration(schema: Self.schema, url: resolvedURL, cloudKitDatabase: .none)
        }
        // A failed open is reported to the user. There is intentionally no empty-store fallback.
        container = try ModelContainer(for: Self.schema, migrationPlan: JournalMigrationPlan.self, configurations: configuration)
        context = ModelContext(container); context.autosaveEnabled = false
        try refresh()
        if instruments.isEmpty {
            for symbol in Catalog.instruments { context.insert(Instrument(symbol: symbol)) }
            try context.save(); try refresh()
        }
        if workspace.accounts.isEmpty {
            var initial = WorkspaceState()
            initial.accounts = [TradingAccount(id: TradingAccount.legacyID, name: TradingAccount.defaultAccountName, currency: preferences.currency, startingBalance: preferences.accountSize)]
            try persistWorkspace(initial); try context.save(); try refresh()
        } else {
            try normalizeLegacyDefaultAccountNameIfNeeded()
        }
        if demo { try DemoData.populate(self) }
        else {
            reloadBackupMetadata()
            ensureDailyRecoverySnapshot()
        }
    }
    static func defaultStoreURL() throws -> URL {
        let folder = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true).appendingPathComponent("LiquidityEdge", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent("Journal.store")
    }
    func refresh() throws {
        // Stage all fetches and decodes into local variables BEFORE mutating published store state
        // so any SwiftData/JSON error preserves previously valid user data atomically.
        var nextWorkspace = workspace
        if let document = try context.fetch(FetchDescriptor<WorkspaceDocument>()).first {
            nextWorkspace = try JSONDecoder().decode(WorkspaceState.self, from: document.payload)
        }
        // Fetch SwiftData @Model instances strictly on @MainActor and sort in-memory,
        // avoiding non-Sendable KeyPath<@Model, Value> SortDescriptor warnings in Swift 6 mode
        // while keeping full ModelContext actor isolation.
        let fetched = try context.fetch(FetchDescriptor<Trade>())
            .sorted { $0.date > $1.date }
        let decoded: [TradeRecord]
        if fetched.count >= 48 && HardwareProfile.performanceCoreCount >= 2 {
            // Snapshot immutable Sendable Data blobs on @MainActor so zero @Model instances cross threads.
            // Each worker decodes into its own local array (zero shared buffer / zero false sharing)
            // and commits once into an OSAllocatedUnfairLock-protected chunk table (zero unsafe pointers, zero force unwraps).
            let payloads = fetched.map(\.recordData)
            let total = payloads.count
            let workers = min(HardwareProfile.performanceCoreCount, max(1, total / 16))
            let chunk = (total + workers - 1) / workers
            let chunkLock = OSAllocatedUnfairLock(initialState: [[Result<TradeRecord, Error>]?](repeating: nil, count: workers))
            HardwareProfile.performOnPCores(iterations: workers) { w in
                let start = w * chunk
                let end = min(total, start + chunk)
                var local: [Result<TradeRecord, Error>] = []
                if start < end {
                    local.reserveCapacity(end - start)
                    let decoder = JSONDecoder()
                    for i in start..<end {
                        local.append(Result { try decoder.decode(TradeRecord.self, from: payloads[i]) })
                    }
                }
                let finalLocal = local
                chunkLock.withLock { $0[w] = finalLocal }
            }
            let completedChunks = chunkLock.withLock { $0 }
            var parsed: [TradeRecord] = []
            parsed.reserveCapacity(total)
            for w in 0..<workers {
                guard let chunkResults = completedChunks[w] else {
                    throw JournalError(message: "Paralel işlem çözme sırasında eksik veri bloğu algılandı.")
                }
                for result in chunkResults {
                    parsed.append(try result.get())
                }
            }
            guard parsed.count == total else {
                throw JournalError(message: "İşlem kayıt sayısı doğrulaması başarısız oldu.")
            }
            decoded = parsed
        } else {
            decoded = try fetched.map { try $0.record() }
        }
        let nextSetups = try context.fetch(FetchDescriptor<Setup>())
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        let nextInstruments = try context.fetch(FetchDescriptor<Instrument>())
            .sorted { $0.symbol.localizedStandardCompare($1.symbol) == .orderedAscending }
        let nextCustomRules = try context.fetch(FetchDescriptor<CustomRule>())
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        let nextReviews = try context.fetch(FetchDescriptor<Review>())
            .sorted { $0.date > $1.date }

        // Guard against duplicate IDs in migrated/corrupted stores (never fatal-crash).
        let nextModels = Dictionary(fetched.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

        // Commit atomically only after every fetch and decode succeeded.
        workspace = nextWorkspace
        models = nextModels
        trades = decoded
        setups = nextSetups
        instruments = nextInstruments
        customRules = nextCustomRules
        reviews = nextReviews
        rebuildWorkspaceCaches()
        revision += 1
    }

    /// Safely replaces only historical system-generated default account names (e.g. "Eski günlük / varsayılan",
    /// "Legacy Journal", "Default Journal") on the default account ID with the clean localized name
    /// ("Ana Hesap" / "Main Account"). Never alters user-customized account names, IDs, balances, or trade links.
    func normalizeLegacyDefaultAccountNameIfNeeded() throws {
        var next = workspace
        var changed = false
        for idx in next.accounts.indices {
            if next.accounts[idx].id == TradingAccount.legacyID,
               TradingAccount.isLegacySystemDefaultName(next.accounts[idx].name) {
                next.accounts[idx].name = TradingAccount.defaultAccountName
                changed = true
            }
        }
        guard changed else { return }
        try persistWorkspace(next)
        try context.save()
        try refresh()
    }
    func model(_ id: UUID) -> Trade? { models[id] }
    func commit(_ operation: () throws -> Void) throws {
        do {
            try operation()
            // Decode the view snapshot before committing, so a malformed
            // record cannot be persisted and then reported as an unsuccessful save.
            try refresh()
            try context.save()
        } catch { context.rollback(); try? refresh(); throw error }
        ensureDailyRecoverySnapshot()
    }
    func save(_ record: TradeRecord, screenshots: [ScreenshotDraft], accountID: UUID? = nil) throws {
        if let error = record.validationError { throw JournalError(message: error) }
        let assigned = accountID ?? (models[record.id] == nil ? selectedAccount.id : self.accountID(for: record.id))
        guard workspace.accounts.contains(where: { $0.id == assigned }) else { throw JournalError(message: "Hesap bulunamadı.") }
        try commit {
            let model = try upsert(record)
            var next = workspace; next.assignments[record.id] = assigned; try persistWorkspace(next)
            let retained = Set(screenshots.map(\.id))
            for shot in model.screenshots where !retained.contains(shot.id) { context.delete(shot) }
            for shot in screenshots {
                if let existing = model.screenshots.first(where: { $0.id == shot.id }) {
                    existing.category = shot.category; existing.annotationData = try JSONEncoder().encode(shot.annotations)
                } else {
                    let image = TradeScreenshot(id: shot.id, name: shot.name, category: shot.category, imageData: shot.imageData, thumbnailData: shot.thumbnailData, annotationData: try JSONEncoder().encode(shot.annotations))
                    context.insert(image); image.trade = model
                }
            }
        }
        let cleanSym = record.instrument.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        var prefsDirty = false
        if !cleanSym.isEmpty && preferences.lastUsedInstrument != cleanSym {
            preferences.lastUsedInstrument = cleanSym
            prefsDirty = true
        }
        if !record.setupName.isEmpty && record.setupName != "Unassigned" && preferences.lastUsedSetupName != record.setupName {
            preferences.lastUsedSetupName = record.setupName
            prefsDirty = true
        }
        if prefsDirty, let preferencesURL, let encodedPrefs = try? JSONEncoder().encode(preferences) {
            try? encodedPrefs.write(to: preferencesURL, options: .atomic)
        }
    }

    @discardableResult func duplicateTrade(_ original: TradeRecord) throws -> TradeRecord {
        var copy = original
        copy.id = UUID()
        copy.date = original.date.addingTimeInterval(60)
        if let dur = original.duration, dur >= 0 {
            copy.exitDate = copy.date.addingTimeInterval(dur)
        }
        let targetAccount = accountID(for: original.id)
        try save(copy, screenshots: [], accountID: targetAccount)
        if let supp = workspace.supplements[original.id] {
            try? updateWorkspace { ws in
                ws.supplements[copy.id] = supp
            }
        }
        return copy
    }

    func deleteTrades(_ ids: Set<UUID>) throws {
        let targets = ids.compactMap { models[$0] }
        guard !targets.isEmpty else { return }
        try createRecoverySnapshot(reason: "before-delete-trades")
        try commit {
            var next = workspace
            for id in ids {
                next.assignments[id] = nil
                next.supplements[id] = nil
            }
            try persistWorkspace(next)
            for model in targets { context.delete(model) }
        }
    }
    func saveBatch(_ records: [TradeRecord], accountID: UUID? = nil) throws {
        guard !records.isEmpty else { return }
        for record in records { if let error = record.validationError { throw JournalError(message: error) } }
        let assigned = accountID ?? selectedAccount.id
        guard workspace.accounts.contains(where: { $0.id == assigned }) else { throw JournalError(message: "Hesap bulunamadı.") }
        try commit {
            var next = workspace
            let existingTags = try context.fetch(FetchDescriptor<TradeTag>())
            var tagIndex = Dictionary(existingTags.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
            let setupIndex = Dictionary(setups.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            for record in records {
                _ = try upsert(record, tagIndex: &tagIndex, setupIndex: setupIndex)
                next.assignments[record.id] = assigned
            }
            try persistWorkspace(next)
        }
    }
    @discardableResult func upsert(_ record: TradeRecord) throws -> Trade {
        var tagIndex: [String: TradeTag] = [:]
        if !record.tags.isEmpty {
            let existingTags = try context.fetch(FetchDescriptor<TradeTag>())
            tagIndex = Dictionary(existingTags.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
        }
        let setupIndex = Dictionary(setups.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return try upsert(record, tagIndex: &tagIndex, setupIndex: setupIndex)
    }
    @discardableResult private func upsert(_ record: TradeRecord, tagIndex: inout [String: TradeTag], setupIndex: [UUID: Setup]) throws -> Trade {
        if let message = record.validationError { throw JournalError(message: message) }
        let model: Trade
        if let existing = models[record.id] { model = existing; try model.update(record) }
        else { model = try Trade(record: record); context.insert(model); models[record.id] = model }
        model.setup = record.setupID.flatMap { setupIndex[$0] }
        for violation in model.violations { context.delete(violation) }
        for name in Set(record.brokenRules) { let violation = RuleViolation(name: name); context.insert(violation); violation.trade = model }
        if record.tags.isEmpty {
            model.tags = []
        } else {
            model.tags = Array(Set(record.tags)).sorted().map { name in
                if let existing = tagIndex[name] { return existing }
                let tag = TradeTag(name: name); context.insert(tag); tagIndex[name] = tag; return tag
            }
        }
        return model
    }
    func deleteTrade(_ id: UUID) throws {
        guard let trade = models[id] else { return }
        try createRecoverySnapshot(reason: "before-delete-trade")
        try commit {
            var next = workspace; next.assignments[id] = nil; next.supplements[id] = nil
            try persistWorkspace(next); context.delete(trade)
        }
    }
    func deleteSetup(_ setup: Setup) throws {
        try createRecoverySnapshot(reason: "before-delete-setup")
        try commit {
            for trade in trades where trade.setupID == setup.id { var changed = trade; changed.setupID = nil; changed.setupName = "Unassigned"; try upsert(changed) }
            context.delete(setup)
        }
    }
    func savePreferences() throws {
        guard preferences.accountSize > 0, preferences.accountSize.isFinite, preferences.defaultRiskPercent >= 0, preferences.defaultRiskPercent <= 100, TimeZone(identifier: preferences.timezone) != nil, preferences.currency.count == 3 else { throw JournalError(message: "Check account size, risk percentage, three-letter currency and time zone.") }
        L10n.setLanguage(preferences.language)
        let encoded = try JSONEncoder().encode(preferences)
        if let preferencesURL { try encoded.write(to: preferencesURL, options: .atomic) }
        if usesLegacyPreferences { UserDefaults.standard.set(encoded, forKey: "journal.preferences") }
        _ = pruneAutomaticRecoverySnapshots()
        rebuildWorkspaceCaches()
        revision += 1
    }

    struct OnboardingAccountSetup {
        var accountName: String
        var currency: String
        var startingBalance: Double
        var defaultRiskPercent: Double
        var accountStyle: AccountStyle
        var dailyLossLimit: Double?
        var maximumLossLimit: Double?
        var profitTarget: Double?
    }

    /// Applies the personalized TraderProfile from first-launch onboarding or Settings re-configuration.
    /// Safe for both fresh App Store installs and existing journals (never deletes user trades or existing playbooks).
    func applyTraderProfile(
        _ incoming: TraderProfile,
        accountSetup: OnboardingAccountSetup? = nil,
        createStarterTemplates: Bool = true
    ) throws {
        var profile = incoming
        profile.onboardingCompleted = true
        if profile.methodologies.isEmpty { profile.methodologies = [.qt] }
        if !profile.methodologies.contains(profile.primaryMethodology) {
            profile.primaryMethodology = profile.methodologies[0]
        }

        preferences.traderProfile = profile
        preferences.sessions = profile.marketFocus.defaultSessions
        preferences.sessionHours = profile.marketFocus.defaultSessionHours

        if let acct = accountSetup {
            let cleanCurrency = acct.currency.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            if cleanCurrency.count == 3 && cleanCurrency.allSatisfy({ $0.isASCII && $0.isUppercase }) {
                preferences.currency = cleanCurrency
            }
            if acct.startingBalance.isFinite && acct.startingBalance > 0 {
                preferences.accountSize = acct.startingBalance
            }
            if acct.defaultRiskPercent.isFinite && acct.defaultRiskPercent >= 0 && acct.defaultRiskPercent <= 100 {
                preferences.defaultRiskPercent = acct.defaultRiskPercent
            }
        }

        let targetSymbols = profile.preferredInstruments.isEmpty
            ? profile.marketFocus.defaultInstruments
            : profile.preferredInstruments

        try commit {
            // 1. Enable chosen market symbols and insert any new ones without deleting user history
            let existingBySymbol = Dictionary(instruments.map { ($0.symbol.uppercased(), $0) }, uniquingKeysWith: { first, _ in first })
            let targetSet = Set(targetSymbols.map { $0.uppercased() })
            for inst in instruments {
                if targetSet.contains(inst.symbol.uppercased()) {
                    inst.enabled = true
                } else if trades.isEmpty {
                    inst.enabled = false
                }
            }
            for symbol in targetSymbols {
                let clean = symbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
                guard !clean.isEmpty, existingBySymbol[clean] == nil else { continue }
                let created = Instrument(symbol: clean, enabled: true)
                context.insert(created)
            }

            // 2. Add custom rules if defined in Custom strategy
            if profile.uses(.custom), !profile.customRules.isEmpty {
                let existingRules = Set(customRules.map { $0.name.lowercased() })
                for rule in profile.customRules {
                    let clean = rule.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !clean.isEmpty, !existingRules.contains(clean.lowercased()) else { continue }
                    context.insert(CustomRule(name: clean))
                }
            }

            // 3. Configure workspace widgets, starter checklists, and primary account (safely)
            var nextWorkspace = workspace
            nextWorkspace.widgets = profile.tradingStyle.recommendedWidgets

            if let acct = accountSetup,
               let idx = nextWorkspace.accounts.firstIndex(where: { $0.id == nextWorkspace.selectedAccountID }) ?? nextWorkspace.accounts.indices.first {
                let cleanName = acct.accountName.trimmingCharacters(in: .whitespacesAndNewlines)
                if !cleanName.isEmpty && (trades.isEmpty || TradingAccount.isSystemDefaultName(nextWorkspace.accounts[idx].name)) {
                    nextWorkspace.accounts[idx].name = cleanName
                }
                let cleanCurrency = acct.currency.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
                if cleanCurrency.count == 3 && cleanCurrency.allSatisfy({ $0.isASCII && $0.isUppercase }) {
                    nextWorkspace.accounts[idx].currency = cleanCurrency
                }
                if acct.startingBalance.isFinite && acct.startingBalance > 0 {
                    nextWorkspace.accounts[idx].startingBalance = acct.startingBalance
                }
                nextWorkspace.accounts[idx].category = acct.accountStyle.accountCategory
                if let dl = acct.dailyLossLimit, dl > 0 { nextWorkspace.accounts[idx].rules.dailyLoss = dl }
                if let ml = acct.maximumLossLimit, ml > 0 { nextWorkspace.accounts[idx].rules.maximumLoss = ml }
                if let pt = acct.profitTarget, pt > 0 { nextWorkspace.accounts[idx].rules.profitTarget = pt }
            }

            if createStarterTemplates {
                let existingSetups = Set(setups.map { $0.name.lowercased() })
                for spec in PersonalizationEngine.starterPlaybooks(for: profile) {
                    guard !existingSetups.contains(spec.name.lowercased()) else { continue }
                    let setup = Setup(name: spec.name, summary: spec.summary)
                    context.insert(setup)
                    let book = Playbook()
                    book.conditions = spec.conditions
                    book.entryRules = spec.entryRules
                    book.invalidationRules = spec.invalidation
                    book.targetRules = spec.management
                    book.riskRules = "Teyitler: \(spec.confirmations.joined(separator: ", ")) · Sabit risk disiplini"
                    context.insert(book)
                    setup.playbook = book
                }

                let checklist = PersonalizationEngine.starterChecklist(for: profile)
                if !nextWorkspace.templates.contains(where: { $0.name.lowercased() == checklist.name.lowercased() }) {
                    nextWorkspace.templates.append(checklist)
                }
            }

            try nextWorkspace.validate(tradeIDs: Set(trades.map(\.id)))
            try persistWorkspace(nextWorkspace)
        }

        try savePreferences()
    }
    /// Classifies automatic recovery snapshots (`daily`, `before-*`). Manual user backups are NEVER pruned.
    static func isAutomaticRecoveryFilename(_ name: String) -> Bool {
        guard name.hasPrefix("journal-") && name.hasSuffix(".json") else { return false }
        return name.contains("-daily-") || name.contains("-before-")
    }

    /// Creates a portable atomic JSON snapshot alongside the database.
    /// Automatic snapshots (`daily`, `before-*`) respect the user's retention policy; manual snapshots are never deleted automatically.
    @discardableResult func createRecoverySnapshot(reason: String = "manual") throws -> URL? {
        guard let backupDirectoryURL else { return nil }
        try FileManager.default.createDirectory(at: backupDirectoryURL, withIntermediateDirectories: true)
        let archive = try BackupService.archive(self)
        let data = try BackupService.encode(archive)
        let stamp = ISO8601DateFormatter().string(from: archive.createdAt).replacingOccurrences(of: ":", with: "-")
        let safeReason = reason.filter { $0.isLetter || $0.isNumber || $0 == "-" }
        let file = backupDirectoryURL.appendingPathComponent("journal-\(Self.backupDay(archive.createdAt))-\(safeReason)-\(stamp)-\(UUID().uuidString).json")
        try data.write(to: file, options: .atomic)
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
        lastBackupDate = archive.createdAt
        backupErrorMessage = nil
        if Self.isAutomaticRecoveryFilename(file.lastPathComponent) {
            _ = pruneAutomaticRecoverySnapshots()
        }
        return file
    }

    /// Prunes ONLY automatic recovery snapshots (`daily`, `before-*`) beyond `preferences.autoBackupRetentionCount`.
    /// Manual backups (`-manual-` or custom names) are strictly preserved.
    @discardableResult func pruneAutomaticRecoverySnapshots() -> Int {
        guard let backupDirectoryURL else { return 0 }
        let retention = preferences.autoBackupRetentionCount
        guard retention > 0 else { return 0 }
        let keepCount = max(5, retention)
        let keys: Set<URLResourceKey> = [.contentModificationDateKey, .creationDateKey]
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: backupDirectoryURL,
            includingPropertiesForKeys: Array(keys),
            options: [.skipsHiddenFiles]
        ) else { return 0 }

        let autoFiles: [(url: URL, date: Date)] = urls.compactMap { url in
            guard Self.isAutomaticRecoveryFilename(url.lastPathComponent) else { return nil }
            let vals = try? url.resourceValues(forKeys: keys)
            let dt = vals?.contentModificationDate ?? vals?.creationDate ?? .distantPast
            return (url, dt)
        }.sorted { lhs, rhs in
            if lhs.date != rhs.date { return lhs.date > rhs.date }
            return lhs.url.lastPathComponent > rhs.url.lastPathComponent
        }

        guard autoFiles.count > keepCount else { return 0 }
        var removed = 0
        for item in autoFiles.dropFirst(keepCount) {
            if (try? FileManager.default.removeItem(at: item.url)) != nil {
                removed += 1
            }
        }
        return removed
    }

    struct BackupInventory: Equatable {
        var automaticCount: Int = 0
        var manualCount: Int = 0
        var totalBytes: Int64 = 0
    }

    func backupInventory() -> BackupInventory {
        guard let backupDirectoryURL else { return BackupInventory() }
        let keys: Set<URLResourceKey> = [.fileSizeKey]
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: backupDirectoryURL,
            includingPropertiesForKeys: Array(keys),
            options: [.skipsHiddenFiles]
        ) else { return BackupInventory() }
        var inv = BackupInventory()
        for url in urls where url.pathExtension == "json" {
            let size = Int64((try? url.resourceValues(forKeys: keys).fileSize) ?? 0)
            inv.totalBytes += size
            if Self.isAutomaticRecoveryFilename(url.lastPathComponent) {
                inv.automaticCount += 1
            } else {
                inv.manualCount += 1
            }
        }
        return inv
    }
    private static let dayFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withFullDate]
        return formatter
    }()
    private static func backupDay(_ date: Date) -> String {
        dayFormatter.string(from: date)
    }
    private func reloadBackupMetadata() {
        guard let backupDirectoryURL else { return }
        let files = (try? FileManager.default.contentsOfDirectory(at: backupDirectoryURL, includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles])) ?? []
        lastBackupDate = files.filter { $0.pathExtension == "json" }.compactMap { try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate }.max()
    }
    private func ensureDailyRecoverySnapshot() {
        guard let backupDirectoryURL, !trades.isEmpty || !setups.isEmpty || !reviews.isEmpty || !customRules.isEmpty else { return }
        let today = Self.backupDay(Date())
        guard dailyBackupDay != today else { return }
        let prefix = "journal-\(today)-daily-"
        let names = (try? FileManager.default.contentsOfDirectory(atPath: backupDirectoryURL.path)) ?? []
        if names.contains(where: { $0.hasPrefix(prefix) && $0.hasSuffix(".json") }) { dailyBackupDay = today; return }
        do { try createRecoverySnapshot(reason: "daily"); dailyBackupDay = today }
        catch { backupErrorMessage = "Günlük kaydedildi, ancak yerel kurtarma kopyası oluşturulamadı: " + error.localizedDescription }
    }
    func saveMissedOpportunity(_ item: MissedOpportunity, fullImages: [UUID: Data]) throws {
        if let dir = missedMediaDirectoryURL, !fullImages.isEmpty {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            for (imgID, data) in fullImages {
                let target = dir.appendingPathComponent("\(imgID.uuidString).img")
                try data.write(to: target, options: .atomic)
                try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: target.path)
            }
        }
        for (imgID, data) in fullImages {
            missedMediaMemoryCache[imgID] = data
        }
        let existingImages = workspace.missedOpportunities.first(where: { $0.id == item.id })?.images ?? []
        let keptIDs = Set(item.images.map(\.id))
        try updateWorkspace { ws in
            if let idx = ws.missedOpportunities.firstIndex(where: { $0.id == item.id }) {
                ws.missedOpportunities[idx] = item
            } else {
                ws.missedOpportunities.insert(item, at: 0)
            }
            ws.missedOpportunities.sort { $0.date > $1.date }
        }
        for removed in existingImages where !keptIDs.contains(removed.id) {
            removeMissedMediaFile(removed.id)
        }
    }

    func deleteMissedOpportunity(_ id: UUID) throws {
        let imagesToRemove = workspace.missedOpportunities.first(where: { $0.id == id })?.images ?? []
        try updateWorkspace { ws in
            ws.missedOpportunities.removeAll { $0.id == id }
        }
        for img in imagesToRemove {
            removeMissedMediaFile(img.id)
        }
    }

    func toggleMissedFavorite(_ id: UUID) throws {
        try updateWorkspace { ws in
            if let idx = ws.missedOpportunities.firstIndex(where: { $0.id == id }) {
                ws.missedOpportunities[idx].favorite.toggle()
            }
        }
    }

    func updateMissedImage(_ opportunityID: UUID, updatedShot: ScreenshotDraft) throws {
        try updateWorkspace { ws in
            if let oIdx = ws.missedOpportunities.firstIndex(where: { $0.id == opportunityID }),
               let iIdx = ws.missedOpportunities[oIdx].images.firstIndex(where: { $0.id == updatedShot.id }) {
                ws.missedOpportunities[oIdx].images[iIdx].category = updatedShot.category
                ws.missedOpportunities[oIdx].images[iIdx].annotations = updatedShot.annotations
            }
        }
    }

    func missedImageData(for imageID: UUID, fallbackThumbnail: Data) -> Data {
        if let cached = missedMediaMemoryCache[imageID] { return cached }
        if let dir = missedMediaDirectoryURL {
            let file = dir.appendingPathComponent("\(imageID.uuidString).img")
            if let data = try? Data(contentsOf: file), !data.isEmpty {
                missedMediaMemoryCache[imageID] = data
                return data
            }
        }
        return fallbackThumbnail
    }

    func storeMissedMediaBlob(id: UUID, data: Data) throws {
        missedMediaMemoryCache[id] = data
        if let dir = missedMediaDirectoryURL {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let file = dir.appendingPathComponent("\(id.uuidString).img")
            try data.write(to: file, options: .atomic)
            try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
        }
    }

    private func removeMissedMediaFile(_ imageID: UUID) {
        missedMediaMemoryCache[imageID] = nil
        if let dir = missedMediaDirectoryURL {
            try? FileManager.default.removeItem(at: dir.appendingPathComponent("\(imageID.uuidString).img"))
        }
    }

    func report(_ error: Error) { errorMessage = error.localizedDescription }

    // MARK: - Productivity Helpers (Batch Tagging, Undo, Reviews, Reflections, Cash Flows, Day Notes)

    func batchAddTags(_ rawTags: [String], to ids: Set<UUID>) throws {
        let cleanTags = rawTags.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        guard !cleanTags.isEmpty, !ids.isEmpty else { return }
        let originals = trades.filter { ids.contains($0.id) }
        guard !originals.isEmpty else { return }
        pushUndoSnapshot(originals)
        try commit {
            let existingTags = try context.fetch(FetchDescriptor<TradeTag>())
            var tagIndex = Dictionary(existingTags.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
            let setupIndex = Dictionary(setups.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            for orig in originals {
                var updated = orig
                var merged = Set(updated.tags)
                for tag in cleanTags { merged.insert(tag) }
                updated.tags = Array(merged).sorted()
                _ = try upsert(updated, tagIndex: &tagIndex, setupIndex: setupIndex)
            }
        }
    }

    func pushUndoSnapshot(_ records: [TradeRecord]) {
        guard !records.isEmpty else { return }
        undoStack.append(records)
        if undoStack.count > 12 { undoStack.removeFirst() }
    }

    @discardableResult func undoLastTradeAction() throws -> Int {
        guard let previous = undoStack.popLast(), !previous.isEmpty else { return 0 }
        try commit {
            let existingTags = try context.fetch(FetchDescriptor<TradeTag>())
            var tagIndex = Dictionary(existingTags.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
            let setupIndex = Dictionary(setups.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            for rec in previous {
                _ = try upsert(rec, tagIndex: &tagIndex, setupIndex: setupIndex)
            }
        }
        return previous.count
    }

    func saveTradeReview(_ review: TradeRetrospectiveReview, updateTradeGrade: String? = nil, updateTradeTags: [String]? = nil) throws {
        try updateWorkspace { ws in
            ws.tradeReviews[review.tradeID] = review
        }
        if let existing = trades.first(where: { $0.id == review.tradeID }),
           (updateTradeGrade != nil || updateTradeTags != nil) {
            var updated = existing
            if let g = updateTradeGrade, ["", "A+", "A", "B", "C", "D", "F"].contains(g) {
                updated.grade = g
            }
            if let t = updateTradeTags {
                updated.tags = Array(Set(t.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty })).sorted()
            }
            if updated != existing {
                pushUndoSnapshot([existing])
                try commit { _ = try upsert(updated) }
            }
        }
    }

    func saveReflection(_ reflection: BehaviorReflection) throws {
        try updateWorkspace { ws in
            if let idx = ws.reflections.firstIndex(where: { $0.id == reflection.id }) {
                ws.reflections[idx] = reflection
            } else {
                ws.reflections.insert(reflection, at: 0)
            }
            ws.reflections.sort { $0.date > $1.date }
        }
    }

    func deleteReflection(_ id: UUID) throws {
        try updateWorkspace { ws in
            ws.reflections.removeAll { $0.id == id }
        }
    }

    func saveCashFlow(_ flow: AccountCashFlow) throws {
        try updateWorkspace { ws in
            if let idx = ws.accountCashFlows.firstIndex(where: { $0.id == flow.id }) {
                ws.accountCashFlows[idx] = flow
            } else {
                ws.accountCashFlows.insert(flow, at: 0)
            }
            ws.accountCashFlows.sort { $0.date > $1.date }
        }
    }

    func deleteCashFlow(_ id: UUID) throws {
        try updateWorkspace { ws in
            ws.accountCashFlows.removeAll { $0.id == id }
        }
    }

    func saveDayNote(_ note: DayJournalNote) throws {
        try updateWorkspace { ws in
            let cleanNote = note.note.trimmingCharacters(in: .whitespacesAndNewlines)
            let cleanTags = note.tags.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
            if cleanNote.isEmpty && cleanTags.isEmpty {
                ws.dayNotes[note.dayKey] = nil
            } else {
                ws.dayNotes[note.dayKey] = DayJournalNote(dayKey: note.dayKey, note: cleanNote, tags: cleanTags)
            }
        }
    }

    func savePlanTemplate(_ template: DailyPlanTemplate) throws {
        try updateWorkspace { ws in
            if let idx = ws.planTemplates.firstIndex(where: { $0.id == template.id }) {
                ws.planTemplates[idx] = template
            } else {
                ws.planTemplates.append(template)
            }
        }
    }

    func deletePlanTemplate(_ id: UUID) throws {
        try updateWorkspace { ws in
            ws.planTemplates.removeAll { $0.id == id }
        }
    }

    func saveProcessRules(_ rules: [ProcessRuleDefinition]) throws {
        try updateWorkspace { ws in
            ws.processRules = rules
        }
    }
}
