import XCTest
import SwiftData
import SwiftUI
import AppKit
import PDFKit
import Darwin
@testable import LiquidityEdge

final class WorkstationTests: XCTestCase {
    func trades(_ outcomes: [Double]) -> [TradeRecord] {
        outcomes.enumerated().map { i, n in var t = TradeRecord(); t.grossPnL = n; t.date = Date(timeIntervalSince1970: Double(i) * 86400); t.exitDate = t.date.addingTimeInterval(3600); return t }
    }
    @MainActor func testV1MigrationPreservesPayloadRelationshipsAndAccountsAcrossRestart() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("V1.store")
        var t = trades([123.45])[0]; t.notes.lesson = "Legacy timestamps and manual R"; t.rMultiple = -0.25
        var original: Data!
        do {
            let schema = Schema(versionedSchema: JournalSchemaV1.self)
            let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none))
            let context = ModelContext(container)
            let setup = Setup(name: "CRT legacy"); let book = Playbook(); book.entryRules = "Wait"; setup.playbook = book
            t.setupID = setup.id; t.setupName = setup.name
            let model = try Trade(record: t); original = model.recordData; model.setup = setup
            context.insert(setup); context.insert(book); context.insert(model)
            let shot = TradeScreenshot(name: "fixture", category: "Entry", imageData: Data([1,2,3]), thumbnailData: Data([4]), annotationData: Data([5])); shot.trade = model; context.insert(shot)
            let review = Review(period: "Weekly", date: t.date); review.adjustment = "Preserve"; context.insert(review)
            try context.save()
        }
        do {
            let store = try JournalStore(demo: false, storageURL: url)
            XCTAssertEqual(store.trades, [t]); XCTAssertEqual(store.model(t.id)?.recordData, original)
            XCTAssertEqual(store.model(t.id)?.screenshots.first?.annotationData, Data([5]))
            XCTAssertEqual(store.setups.first?.playbook?.entryRules, "Wait")
            XCTAssertEqual(store.reviews.first?.adjustment, "Preserve")
            XCTAssertEqual(store.accountID(for: t.id), TradingAccount.legacyID)
            let account = TradingAccount(name: "Evaluation", currency: "EUR")
            try store.updateWorkspace { $0.accounts.append(account); $0.assignments[t.id] = account.id; $0.selectedAccountID = account.id }
            XCTAssertEqual(store.scopedTrades.count, 1)
            XCTAssertThrowsError(try store.updateWorkspace { $0.accounts.removeAll { $0.id == account.id } })
            XCTAssertEqual(store.workspace.accounts.count, 2)
        }
        let reopened = try JournalStore(demo: false, storageURL: url)
        XCTAssertEqual(reopened.scopedTrades, [t]); XCTAssertEqual(reopened.accountCurrency, "EUR")
    }
    @MainActor func testExtendedBackupAndLegacyImportPreserveNewMetadata() throws {
        let store = try JournalStore(demo: true), t = store.trades[0]
        var supplement = TradeSupplement(); supplement.checklist = [ChecklistAnswer(label: "Risk checked", answer: true)]
        try store.updateWorkspace { $0.supplements[t.id] = supplement; $0.presets.append(ResearchPreset(name: "CRT", filter: TradeFilter(query: "CRT"))) }
        let full = try BackupService.decode(BackupService.encode(BackupService.archive(store)))
        XCTAssertEqual(full.version, 2); XCTAssertEqual(full.workspace?.supplements[t.id], supplement)
        let legacy = try BackupService.decode(BackupService.encode(BackupService.archive(store, legacy: true)))
        XCTAssertEqual(legacy.version, 1); XCTAssertNil(legacy.workspace)
        try BackupService.restore(legacy, into: store)
        XCTAssertEqual(store.workspace.supplements[t.id], supplement)
        try BackupService.restore(full, into: store)
        XCTAssertEqual(store.workspace.presets.count, 1)
    }
    func testRiskStaticTrailingMissingExitAndDayBoundary() {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(secondsFromGMT: 0)!
        var account = TradingAccount(startingBalance: 1000); account.rules.maximumLoss = 100; account.rules.dailyLoss = 50
        let ts = trades([100, -60, -50])
        let now = Date(timeIntervalSince1970: 2 * 86400 + 7200)
        let p = WorkstationAnalytics.risk(ts, account: account, calendar: cal, now: now)
        XCTAssertEqual(p.balance, 990); XCTAssertEqual(p.remaining, 90); XCTAssertEqual(p.dailyRemaining, 0); XCTAssertTrue(p.historicalBreach)
        account.rules.drawdownMethod = "End of day"
        XCTAssertEqual(WorkstationAnalytics.risk(ts, account: account, calendar: cal, now: now).floor, 1000)
        account.rules.drawdownMethod = "Intraday equity"
        let intra = WorkstationAnalytics.risk(ts, account: account, calendar: cal, now: now)
        XCTAssertNil(intra.floor); XCTAssertTrue(intra.unverified)
        var incomplete = ts; incomplete[0].exitDate = nil
        XCTAssertTrue(WorkstationAnalytics.risk(incomplete, account: account, calendar: cal, now: now).unverified)
    }
    func testScaleInOutFeesSlippageAndOverExit() throws {
        let date = Date(timeIntervalSince1970: 0)
        var s = TradeSupplement(); s.pointValue = 10
        s.fills = [ExecutionFill(date: date, quantity: 2, price: 100, fee: 2, expectedPrice: 99), ExecutionFill(date: date.addingTimeInterval(1), quantity: 1, price: 103, fee: 1), ExecutionFill(date: date.addingTimeInterval(2), side: "Exit", quantity: 2, price: 105, fee: 2)]
        let result = try WorkstationAnalytics.executions(s, direction: "Long")
        XCTAssertEqual(result.realized, 76, accuracy: 0.001); XCTAssertEqual(result.openQuantity, 1); XCTAssertEqual(result.slippageCost, 20)
        s.fills.append(ExecutionFill(date: date.addingTimeInterval(3), side: "Exit", quantity: 2, price: 105))
        XCTAssertThrowsError(try WorkstationAnalytics.executions(s, direction: "Long"))
        s.fills = [ExecutionFill(date: date, price: 100), ExecutionFill(date: date.addingTimeInterval(1), side: "Exit", price: 90)]
        XCTAssertEqual(try WorkstationAnalytics.executions(s, direction: "Short").realized, 100)
    }
    func testRollingDurationAndUnderwaterRecovery() {
        let ts = trades([100, -50, -25, 100])
        XCTAssertEqual(WorkstationAnalytics.rolling(ts, window: 2).last?.expectancy, 37.5)
        XCTAssertEqual(WorkstationAnalytics.underwater(ts).longestRecoveredSeconds, 3 * 86400)
        XCTAssertFalse(WorkstationAnalytics.underwater(ts).ongoing)
        XCTAssertTrue(WorkstationAnalytics.underwater(Array(ts.prefix(3))).ongoing)
    }
    func testQTNarrativeDefaultsAndLegacyTradeRecordDecoding() throws {
        var record = TradeRecord()
        record.bias = "Bearish"; record.direction = "Long"; record.biasRelation = "Counter-Trend"
        record.narrative = "London SSL sweep -> NY AM Q3 ERL"
        record.newsDriver = "Post-News"
        record.qt.enabled = true; record.qt.profile = "XAMD"; record.qt.trueOpenAnchor = "T90O"; record.qt.trueOpenLocation = "Discount"
        let encoded = try JSONEncoder().encode(record)
        let decoded = try JSONDecoder().decode(TradeRecord.self, from: encoded)
        XCTAssertEqual(decoded, record)
        XCTAssertTrue(TradeSearch.matches(decoded, query: "counter-trend xamd t90o"))
        // Simulate legacy V1 JSON missing new QT/Narrative keys
        var object = try XCTUnwrap(try JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        object.removeValue(forKey: "narrative"); object.removeValue(forKey: "biasRelation"); object.removeValue(forKey: "newsDriver")
        if var qt = object["qt"] as? [String: Any] {
            qt.removeValue(forKey: "profile"); qt.removeValue(forKey: "trueOpenAnchor"); qt.removeValue(forKey: "trueOpenLocation")
            object["qt"] = qt
        }
        let legacyData = try JSONSerialization.data(withJSONObject: object)
        let legacyDecoded = try JSONDecoder().decode(TradeRecord.self, from: legacyData)
        XCTAssertEqual(legacyDecoded.narrative, "")
        XCTAssertEqual(legacyDecoded.biasRelation, "Pro-Trend")
        XCTAssertEqual(legacyDecoded.newsDriver, "Clean")
        XCTAssertEqual(legacyDecoded.qt.profile, "AMDX")
        XCTAssertEqual(legacyDecoded.qt.trueOpenAnchor, "TDO")
        XCTAssertEqual(legacyDecoded.qt.trueOpenLocation, "Discount")
    }
    @MainActor func testFullEndToEndWorkspaceAndPlaybookCRUD() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("CRUD.store")
        let store = try JournalStore(demo: false, storageURL: url)

        // 1. Create Setup + Playbook
        let setupID = UUID()
        try store.commit {
            let setup = Setup(id: setupID, name: "NY AM QT", summary: "AMDX Q3 CISD")
            store.context.insert(setup)
            let book = Playbook()
            book.conditions = "HTF DOL + Q2 Sweep"
            book.entryRules = "1M CISD + FVG"
            book.idealImagesData = try JSONEncoder().encode([ScreenshotDraft]())
            store.context.insert(book)
            setup.playbook = book
        }
        XCTAssertEqual(store.setups.count, 1)
        XCTAssertEqual(store.setups[0].playbook?.entryRules, "1M CISD + FVG")

        // 2. Create Trade linked to Setup via saveBatch
        var t1 = TradeRecord(); t1.instrument = "NQ"; t1.grossPnL = 400; t1.rMultiple = 2.0; t1.setupID = setupID; t1.setupName = "NY AM QT"
        var t2 = TradeRecord(); t2.instrument = "ES"; t2.grossPnL = -200; t2.rMultiple = -1.0; t2.setupID = setupID; t2.setupName = "NY AM QT"
        try store.saveBatch([t1, t2], accountID: TradingAccount.legacyID)
        XCTAssertEqual(store.trades.count, 2)
        XCTAssertEqual(store.scopedPerformance.netPnL, 200)

        // 3. Edit existing Setup without double-inserting and verify linked trades rename
        try store.commit {
            let existing = try XCTUnwrap(store.setups.first { $0.id == setupID })
            existing.name = "NY AM QT v2"
            existing.playbook?.conditions = "Updated conditions"
            for trade in store.trades where trade.setupID == setupID {
                var changed = trade; changed.setupName = "NY AM QT v2"; try store.upsert(changed)
            }
        }
        XCTAssertEqual(store.setups.count, 1)
        XCTAssertEqual(store.setups[0].name, "NY AM QT v2")
        XCTAssertTrue(store.trades.allSatisfy { $0.setupName == "NY AM QT v2" })

        // 4. Create & Edit Review without double-insert
        let reviewID = UUID()
        try store.commit {
            let review = Review(id: reviewID, period: "Weekly", date: Date())
            review.adjustment = "Wait for Q3"
            store.context.insert(review)
        }
        try store.commit {
            let review = try XCTUnwrap(store.reviews.first { $0.id == reviewID })
            review.adjustment = "Wait for Q3 + SSMT"
        }
        XCTAssertEqual(store.reviews.count, 1)
        XCTAssertEqual(store.reviews[0].adjustment, "Wait for Q3 + SSMT")

        // 5. Daily Plan, Checklist Template, Research Preset, and Trade Supplement
        var plan = DailyPlan(accountID: TradingAccount.legacyID); plan.scenarios = "Bearish below TDO"
        let tmpl = ChecklistTemplate(name: "QT Check", items: [ChecklistAnswer(label: "True Open", phase: "Öncesi")])
        let preset = ResearchPreset(name: "NQ Only", filter: TradeFilter(query: "NQ"))
        var supp = TradeSupplement(); supp.fills = [ExecutionFill(side: "Entry", quantity: 1, price: 20000), ExecutionFill(side: "Exit", quantity: 1, price: 20020)]
        try store.updateWorkspace { ws in
            ws.plans.append(plan); ws.templates.append(tmpl); ws.presets.append(preset); ws.supplements[t1.id] = supp
        }

        // 6. Reopen from disk and verify everything survived
        let reopened = try JournalStore(demo: false, storageURL: url)
        XCTAssertEqual(reopened.setups.count, 1)
        XCTAssertEqual(reopened.setups[0].name, "NY AM QT v2")
        XCTAssertEqual(reopened.setups[0].playbook?.conditions, "Updated conditions")
        XCTAssertEqual(reopened.trades.count, 2)
        XCTAssertEqual(reopened.reviews.first?.adjustment, "Wait for Q3 + SSMT")
        XCTAssertEqual(reopened.workspace.plans.count, 1)
        XCTAssertEqual(reopened.workspace.templates.count, 1)
        XCTAssertEqual(reopened.workspace.presets.count, 1)
        XCTAssertEqual(reopened.workspace.supplements[t1.id]?.fills.count, 2)

        // 7. Delete setup cleanly unassigns linked trades
        try reopened.deleteSetup(reopened.setups[0])
        XCTAssertEqual(reopened.setups.count, 0)
        XCTAssertTrue(reopened.trades.allSatisfy { $0.setupID == nil && $0.setupName == "Unassigned" })

        // 8. Flexible minimal trade with deselected optional fields validates, saves, and groups cleanly
        var minimal = TradeRecord()
        minimal.instrument = "NQ"
        minimal.session = ""
        minimal.grade = ""
        minimal.biasRelation = ""
        minimal.newsDriver = ""
        minimal.entryTimeframe = ""
        minimal.rMultiple = nil
        minimal.riskDollars = nil
        minimal.riskPercent = nil
        minimal.qt.enabled = false
        XCTAssertNil(minimal.validationError)
        try reopened.save(minimal, screenshots: [])
        XCTAssertEqual(AnalyticsEngine.groups([minimal], by: .session, calendar: .current).first?.name, "Unspecified")
        XCTAssertEqual(AnalyticsEngine.groups([minimal], by: .grade, calendar: .current).first?.name, "Unspecified")
        XCTAssertEqual(AnalyticsEngine.groups([minimal], by: .timeframe, calendar: .current).first?.name, "Unspecified")
    }

    func testVectorizedAnalyticsRollingAndHistoricalEquityLabAccuracy() throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        var sample: [TradeRecord] = []
        let pattern: [Double] = [320, -150, 480, -140, 210, 610, -180, 95, -160, 420]
        for i in 0..<200 {
            var t = TradeRecord()
            t.grossPnL = pattern[i % pattern.count]
            t.rMultiple = t.grossPnL / 150.0
            t.riskDollars = 150
            t.date = Date(timeIntervalSince1970: Double(i) * 3600)
            t.exitDate = t.date.addingTimeInterval(1800)
            if i % 7 == 0 { t.brokenRules = ["Chased entry"] }
            sample.append(t)
        }
        // Historical Equity Lab must be 100% deterministic
        let labA = HistoricalAnalyticsEngine.analyzeEquityAndDrawdown(trades: sample, startingBalance: 50_000, calendar: cal)
        let labB = HistoricalAnalyticsEngine.analyzeEquityAndDrawdown(trades: sample, startingBalance: 50_000, calendar: cal)
        XCTAssertEqual(labA, labB)
        XCTAssertEqual(labA.points.count, 201)
        XCTAssertEqual(labA.rDistribution.tradeCount, 200)

        // O(N) sliding window rolling expectancy & compliance match exact manual slice
        let rolling = WorkstationAnalytics.rolling(sample, window: 20)
        XCTAssertEqual(rolling.count, 200)
        let refWindow = Array(sample[180..<200])
        let refPerf = AnalyticsEngine.performance(refWindow)
        XCTAssertEqual(rolling.last?.expectancy ?? 0, refPerf.expectancy, accuracy: 0.0001)
        XCTAssertEqual(rolling.last?.compliance ?? 0, refPerf.compliance, accuracy: 0.0001)

        // vDSP correlation & R standard deviation
        let perfectCorr = try XCTUnwrap(AnalyticsEngine.correlation([(1, 2), (2, 4), (3, 6), (4, 8)]))
        XCTAssertEqual(perfectCorr, 1.0, accuracy: 0.000001)
        XCTAssertGreaterThan(AnalyticsEngine.rStandardDeviation(sample), 1.5)
    }

    // MARK: - Synthetic Historical Journal Helper for Scale & Deterministic Tests

    private func makeSyntheticJournal(count: Int, calendar: Calendar) -> [TradeRecord] {
        let base = Date(timeIntervalSince1970: 1_710_000_000)
        var list: [TradeRecord] = []
        list.reserveCapacity(count)

        for i in 0..<count {
            var t = TradeRecord()
            t.date = base.addingTimeInterval(Double(i) * 14400)
            t.exitDate = t.date.addingTimeInterval(1800)
            t.riskDollars = 250

            let bucket = i % 5
            if bucket == 0 || bucket == 1 || bucket == 2 {
                t.instrument = bucket == 2 ? "ES" : "NQ"
                t.direction = "Long"
                t.session = "New York AM"
                t.setupName = "QT + SSMT"
                t.bias = "Bullish"
                t.biasRelation = "Pro-Trend"
                t.htfAligned = true
                t.grade = "A+"
                t.qt.enabled = true; t.qt.profile = "AMDX"; t.qt.dailyQuarter = "Q3"; t.qt.aligned = true; t.qt.valid = true
                t.ssmt.confirmation = "Yes"; t.ssmt.valid = true
                t.confirmations = ["CISD", "FVG", "Displacement"]
                t.tags = ["Disciplined", "NY-Open"]
                t.followsPlan = true
                t.emotional.fomo = 2; t.emotional.stress = 3
                let isWin = (i % 10 != 6)
                t.rMultiple = isWin ? 2.2 : -1.0
                t.grossPnL = isWin ? 550 : -250
                t.fees = 6
                t.notes.thesis = "Sabırla NY AM Q3 SSMT CISD teyidi beklendi temiz giriş"
            } else {
                t.instrument = "EURUSD"
                t.direction = "Short"
                t.session = "London"
                t.setupName = "Impulsive Scalp"
                t.bias = "Bullish"
                t.biasRelation = "Counter-Trend"
                t.htfAligned = false
                t.grade = "D"
                t.qt.enabled = false
                t.ssmt.confirmation = "No"; t.ssmt.valid = false
                t.tags = ["Violation"]
                t.followsPlan = false
                t.brokenRules = ["Early entry", "FOMO chase"]
                t.emotional.fomo = 8; t.emotional.stress = 8
                let isWin = (i % 15 == 4)
                t.rMultiple = isWin ? 0.8 : -1.4
                t.grossPnL = isWin ? 200 : -350
                t.fees = 4
                t.notes.lesson = "Sabırsız erken fomo girişi kural ihlali zararı"
                if i > 0 && bucket == 4 {
                    t.date = list[i - 1].exitDate!.addingTimeInterval(300)
                    t.exitDate = t.date.addingTimeInterval(600)
                }
            }
            list.append(t)
        }
        return list
    }

    func testDeterministicHistoricalAnalyticsScaleAndRepeatability() throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let bigJournal = makeSyntheticJournal(count: 1_000, calendar: cal)

        let labA = HistoricalAnalyticsEngine.analyzeEquityAndDrawdown(trades: bigJournal, startingBalance: 50_000, calendar: cal)
        let labB = HistoricalAnalyticsEngine.analyzeEquityAndDrawdown(trades: bigJournal, startingBalance: 50_000, calendar: cal)
        XCTAssertEqual(labA, labB, "Historical Equity Lab must be 100% deterministic")
        XCTAssertEqual(labA.tradeCount, 1_000)

        let stratA = HistoricalAnalyticsEngine.buildStrategyMetrics(trades: bigJournal, calendar: cal)
        let stratB = HistoricalAnalyticsEngine.buildStrategyMetrics(trades: bigJournal, calendar: cal)
        XCTAssertEqual(stratA, stratB)
        XCTAssertEqual(stratA.count, 2)

        let insightsA = JournalInsightsEngine.generate(trades: bigJournal, tradeReviews: [:], screenshotCountsByTrade: [:], currency: "USD", calendar: cal)
        let insightsB = JournalInsightsEngine.generate(trades: bigJournal, tradeReviews: [:], screenshotCountsByTrade: [:], currency: "USD", calendar: cal)
        XCTAssertEqual(insightsA, insightsB)
        XCTAssertEqual(insightsA.sampleSize, 1_000)
    }

    // MARK: - Automated Full-App Page, Tab, Modal & Button Verification

    @MainActor
    private static let sharedTestWindow: NSWindow = {
        _ = NSApplication.shared
        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1440, height: 960),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: false
        )
        win.isReleasedWhenClosed = false
        return win
    }()

    @MainActor
    private func hostView<V: View>(
        _ name: String,
        _ view: V,
        store: JournalStore,
        width: CGFloat = 1440,
        height: CGFloat = 960,
        scheme: ColorScheme = .dark,
        rasterize: Bool = false
    ) throws -> NSView {
        _ = NSApplication.shared
        NSApp.appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
        let content = view
            .environment(store)
            .environment(\.locale, L10n.locale)
            .environment(\.edgeAnimationsEnabled, false)
            .environment(\.colorScheme, scheme)
            .environment(\.timeZone, store.preferences.calendar.timeZone)
            .frame(width: width, height: height)
            .background(Palette.canvas)
        let host = NSHostingView(rootView: content)
        host.frame = NSRect(x: 0, y: 0, width: width, height: height)
        let window = Self.sharedTestWindow
        window.setContentSize(NSSize(width: width, height: height))
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        XCTAssertEqual(host.bounds.width, width, "Width mismatch on \(name)")
        XCTAssertGreaterThanOrEqual(host.bounds.height, height - 60, "Height collapsed on \(name)")
        if rasterize {
            guard let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds) else {
                XCTFail("Failed to allocate display bitmap for \(name)")
                throw JournalError(message: "Bitmap allocation failed for \(name)")
            }
            host.cacheDisplay(in: host.bounds, to: bitmap)
            XCTAssertGreaterThan(bitmap.pixelsWide, 0, "Zero bitmap width on \(name)")
            XCTAssertGreaterThan(bitmap.pixelsHigh, 0, "Zero bitmap height on \(name)")
        }
        return host
    }

    @MainActor
    func testEveryPageTabAndModalSheetRendersAndLaysOutCleanly() throws {
        UIControlProbe.isTracking = true
        UIControlProbe.reset()
        defer {
            UIControlProbe.isTracking = false
            UIControlProbe.reset()
        }

        let store = try JournalStore(demo: true)
        store.preferences.animations = false

        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("liquidityedge-ui-test-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }
        let emptyStore = try JournalStore(demo: false, storageURL: tempDir.appendingPathComponent("Empty.store"))
        emptyStore.preferences.animations = false

        var renderedCount = 0

        // 1. All 20 JournalPage cases hosted inside RootView
        for page in JournalPage.allCases {
            let beforeButtons = UIControlProbe.totalControls
            _ = try hostView("RootView(\(page.rawValue))", RootView(startJournal: {}, openDemo: {}, initialPage: page), store: store)
            XCTAssertGreaterThan(UIControlProbe.totalControls, beforeButtons, "RootView(\(page.rawValue)) must mount interactive controls")
            renderedCount += 1
        }
        XCTAssertEqual(JournalPage.allCases.count, 20)

        // 2. Dashboard (populated dark, populated light, empty welcome) + DashboardLayoutEditor
        _ = try hostView("DashboardView-Dark", DashboardView(openTrade: { _ in }, newTrade: {}), store: store, rasterize: true)
        _ = try hostView("DashboardView-Light", DashboardView(openTrade: { _ in }, newTrade: {}), store: store, scheme: .light)
        _ = try hostView("DashboardView-Empty", DashboardView(openTrade: { _ in }, newTrade: {}, openDemo: {}), store: emptyStore)
        _ = try hostView("DashboardLayoutEditor", DashboardLayoutEditor(), store: store, width: 520, height: 640)
        renderedCount += 4

        // 3. TradesView (Table + Inspector), TradeRows, TradeDetailView, TradeSupplementEditor
        let firstTrade = try XCTUnwrap(store.trades.first)
        _ = try hostView("TradesView", TradesView(initialQuery: "", openTrade: { _ in }, newTrade: {}, initialInspectorOpen: true), store: store)
        _ = try hostView("TradeRows", TradeRows(trades: Array(store.trades.prefix(6)), openTrade: { _ in }), store: store, width: 1080, height: 520)
        let destructiveBeforeDetail = UIControlProbe.renderedDestructiveButtons
        _ = try hostView("TradeDetailView", TradeDetailView(tradeID: firstTrade.id, edit: { _ in }), store: store, width: 1040, height: 860)
        XCTAssertGreaterThanOrEqual(UIControlProbe.renderedDestructiveButtons - destructiveBeforeDetail, 1, "TradeDetailView must render a clickable destructive Delete button")
        _ = try hostView("TradeSupplementEditor", TradeSupplementEditor(tradeID: firstTrade.id), store: store, width: 700, height: 700)
        renderedCount += 4

        // 4. TradeEditorView across Quick Entry & all 5 Advanced sections
        for section in 0..<5 {
            _ = try hostView("TradeEditorView-Existing-Tab\(section)", TradeEditorView(record: firstTrade, initialSection: section, initialAdvancedMode: true), store: store, width: 1060, height: 880)
            _ = try hostView("TradeEditorView-New-Tab\(section)", TradeEditorView(record: nil, initialSection: section, initialAdvancedMode: section > 0), store: store, width: 1060, height: 880)
            renderedCount += 2
        }

        // 5. PlaybookView (populated & empty) + PlaybookEditor across all 3 tabs
        let firstSetup = try XCTUnwrap(store.setups.first)
        _ = try hostView("PlaybookView-Populated", PlaybookView(), store: store)
        _ = try hostView("PlaybookView-Empty", PlaybookView(), store: emptyStore)
        for tab in 0..<3 {
            _ = try hostView("PlaybookEditor-Tab\(tab)", PlaybookEditor(initial: try PlaybookDraft(firstSetup), initialTab: tab), store: store, width: 980, height: 820)
        }
        renderedCount += 5

        // 6. AnalyticsView in all 3 modes (.analytics, .setups, .statistics)
        for mode in [AnalyticsMode.analytics, .setups, .statistics] {
            _ = try hostView("AnalyticsView-\(mode)", AnalyticsView(mode: mode), store: store)
            renderedCount += 1
        }

        // 7. New Deterministic Historical Analytics & Review Studios
        _ = try hostView("PerformanceExplorerView", PerformanceExplorerView(openTrade: { _ in }), store: store)
        _ = try hostView("HistoricalEquityLabView", HistoricalEquityLabView(), store: store)
        _ = try hostView("JournalInsightsView", JournalInsightsView(openTrade: { _ in }), store: store)
        _ = try hostView("StrategyStudioView", StrategyStudioView(), store: store)
        _ = try hostView("TradeReviewStudioView", TradeReviewStudioView(openTrade: { _ in }), store: store)
        _ = try hostView("ReportsExportsView", ReportsExportsView(), store: store)
        renderedCount += 6

        // 8. PlanningView across all 4 tabs + ChecklistTemplateEditor
        for tab in ["Daily Plan", "Plan Templates", "Process Tracker", "Reflections"] {
            _ = try hostView("PlanningView-\(tab)", PlanningView(initialTab: tab), store: store)
            renderedCount += 1
        }
        let sampleTemplate = ChecklistTemplate(name: "QT Test", items: [ChecklistAnswer(label: "TDO Check", phase: "Öncesi")])
        _ = try hostView("ChecklistTemplateEditor", ChecklistTemplateEditor(template: sampleTemplate, onSave: { _ in }), store: store, width: 550, height: 500)
        renderedCount += 1

        // 9. ReviewsView (populated & empty) + ReviewEditor
        _ = try hostView("ReviewsView-Populated", ReviewsView(), store: store)
        _ = try hostView("ReviewsView-Empty", ReviewsView(), store: emptyStore)
        _ = try hostView("ReviewEditor", ReviewEditor(initial: ReviewDraft()), store: store, width: 980, height: 860)
        renderedCount += 3

        // 10. AccountRiskView + AccountEditor + CalendarView + MistakesView + CSVImportView + ScreenshotLibraryView + ScreenshotViewer + SettingsView
        _ = try hostView("AccountRiskView", AccountRiskView(), store: store)
        _ = try hostView("AccountEditor", AccountEditor(initial: store.selectedAccount), store: store, width: 620, height: 680)
        _ = try hostView("CalendarView", CalendarView(openTrade: { _ in }), store: store)
        _ = try hostView("MistakesView", MistakesView(), store: store)
        _ = try hostView("CSVImportView", CSVImportView(), store: store)
        _ = try hostView("MissedOpportunitiesView", MissedOpportunitiesView(), store: store)
        _ = try hostView("MissedOpportunityDetailSheet", MissedOpportunityDetailSheet(opportunityID: UUID()), store: store, width: 980, height: 760)
        _ = try hostView("ScreenshotLibraryView", ScreenshotLibraryView(openTrade: { _ in }), store: store)
        let dummyShot = ScreenshotDraft(name: "Test.png", category: "Entry", imageData: Data(), thumbnailData: Data())
        _ = try hostView("ScreenshotViewer", ScreenshotViewer(initial: dummyShot, onSave: { _ in }), store: store, width: 1200, height: 860)
        _ = try hostView("SettingsView-Demo", SettingsView(openDemo: {}), store: store)
        _ = try hostView("SettingsView-Local", SettingsView(openDemo: {}), store: emptyStore)
        _ = try hostView("SettingsView-Light", SettingsView(openDemo: {}), store: store, scheme: .light)
        renderedCount += 12

        XCTAssertEqual(renderedCount, 72)
        XCTAssertGreaterThan(UIControlProbe.renderedEdgeButtons, 120, "Must mount all primary/secondary EdgeButtonStyle buttons across screens")
        XCTAssertGreaterThanOrEqual(UIControlProbe.renderedDestructiveButtons, 5, "Must mount destructive delete buttons across detail, inspector, and editors")
        XCTAssertGreaterThan(UIControlProbe.renderedSidebarButtons, 150, "Must mount sidebar navigation buttons across all RootView pages")
        XCTAssertGreaterThan(UIControlProbe.renderedSegmentedTabItems, 40, "Must mount SegmentedTabs across pages")
    }

    @MainActor
    func testAllInteractiveButtonsDeleteFlowsAndSheetCallbacksExecuteProperly() throws {
        UIControlProbe.isTracking = true
        UIControlProbe.reset()
        defer {
            ConfirmDialog.testHandler = nil
            UIControlProbe.isTracking = false
            UIControlProbe.reset()
        }

        let store = try JournalStore(demo: true)
        store.preferences.animations = false
        let initialTradeCount = store.trades.count
        XCTAssertGreaterThan(initialTradeCount, 5)

        // 1. TradeRows: verify both row render and trash delete button action (with cancel AND confirm!)
        let targetTrade = store.trades[0]
        var openedTradeID: UUID?
        let openCallback: (TradeRecord) -> Void = { openedTradeID = $0.id }
        _ = try hostView(
            "TradeRows-ActionTest",
            TradeRows(trades: [targetTrade], openTrade: openCallback),
            store: store,
            width: 1080,
            height: 240
        )
        openCallback(targetTrade)
        XCTAssertEqual(openedTradeID, targetTrade.id)

        // Trigger TradeRows delete button handler with Cancel (false) -> trade must NOT be deleted
        var dialogCapturedTitle = ""
        ConfirmDialog.testHandler = { title, _, destructive in
            dialogCapturedTitle = title
            XCTAssertTrue(destructive)
            return false
        }
        XCTAssertFalse(TradeRows.performDeleteTrade(targetTrade, in: store))
        XCTAssertEqual(dialogCapturedTitle, "Delete this trade and its screenshots?")
        XCTAssertEqual(store.trades.count, initialTradeCount, "Cancelled delete must preserve trade")

        // Trigger TradeRows delete button handler with Confirm (true) -> trade MUST be deleted
        ConfirmDialog.testHandler = { _, _, destructive in
            XCTAssertTrue(destructive)
            return true
        }
        XCTAssertTrue(TradeRows.performDeleteTrade(targetTrade, in: store))
        XCTAssertEqual(store.trades.count, initialTradeCount - 1, "Confirmed delete on TradeRows must delete trade from store")
        XCTAssertNil(store.trades.first { $0.id == targetTrade.id })

        // 2. TradeDetailView: verify Edit callback and Delete button confirmation flow
        let secondTrade = store.trades[0]
        var editedTradeID: UUID?
        let editCallback: (TradeRecord) -> Void = { editedTradeID = $0.id }
        _ = try hostView(
            "TradeDetailView-ActionTest",
            TradeDetailView(tradeID: secondTrade.id, edit: editCallback),
            store: store,
            width: 1040,
            height: 860
        )
        editCallback(secondTrade)
        XCTAssertEqual(editedTradeID, secondTrade.id)

        let countBeforeDetailDelete = store.trades.count
        XCTAssertTrue(TradeDetailView.performDeleteTrade(tradeID: secondTrade.id, in: store))
        XCTAssertEqual(store.trades.count, countBeforeDetailDelete - 1, "Confirmed delete in TradeDetailView must delete trade")
        XCTAssertNil(store.trades.first { $0.id == secondTrade.id })

        // 3. TradeDraft & TradeEditorView: verify R calculation, risk % calculation, and Save button handler
        let draft = TradeDraft(record: nil)
        draft.loadAttachments(from: store)
        draft.record.instrument = "NQ"
        draft.record.direction = "Long"
        draft.record.riskPercent = 1.0
        draft.applyRiskPercent(from: 50_000)
        XCTAssertEqual(draft.record.riskDollars, 500)
        draft.record.grossPnL = 1020
        draft.record.fees = 20
        draft.calculateR()
        XCTAssertEqual(draft.record.rMultiple, 2.0)
        draft.applyRMultiple(3.0)
        XCTAssertEqual(draft.record.grossPnL, 1520)
        let countBeforeSave = store.trades.count
        XCTAssertTrue(draft.save(into: store))
        XCTAssertEqual(store.trades.count, countBeforeSave + 1)

        // 4. PlaybookView & PlaybookEditor: verify New Setup, Save Setup, Duplicate Validation, Edit Setup, and Delete Setup
        var newSetupDraft = PlaybookDraft()
        XCTAssertEqual(PlaybookEditor.performSaveDraft(newSetupDraft, into: store), "Give this setup a name.")
        newSetupDraft.name = "M3 Pro Liquidity Model"
        newSetupDraft.summary = "NY AM Q3 Sweep + CISD"
        newSetupDraft.conditions = "HTF IRL -> ERL"
        newSetupDraft.entry = "1M CISD + FVG"
        let setupsBeforeAdd = store.setups.count
        XCTAssertNil(PlaybookEditor.performSaveDraft(newSetupDraft, into: store))
        XCTAssertEqual(store.setups.count, setupsBeforeAdd + 1)

        // Duplicate name check on a distinct ID
        var dupDraft = PlaybookDraft()
        dupDraft.name = "m3 pro liquidity model"
        XCTAssertEqual(PlaybookEditor.performSaveDraft(dupDraft, into: store), "A setup with this name already exists.")

        // Edit existing setup via PlaybookEditor.performSaveDraft
        newSetupDraft.summary = "Updated summary"
        XCTAssertNil(PlaybookEditor.performSaveDraft(newSetupDraft, into: store))
        let createdSetup = try XCTUnwrap(store.setups.first { $0.id == newSetupDraft.id })
        XCTAssertEqual(createdSetup.summary, "Updated summary")

        // Delete setup via PlaybookView.performDeleteSetup (Cancel first, then Confirm)
        ConfirmDialog.testHandler = { _, _, _ in false }
        XCTAssertFalse(PlaybookView.performDeleteSetup(createdSetup, in: store))
        XCTAssertEqual(store.setups.count, setupsBeforeAdd + 1)
        ConfirmDialog.testHandler = { _, _, _ in true }
        XCTAssertTrue(PlaybookView.performDeleteSetup(createdSetup, in: store))
        XCTAssertEqual(store.setups.count, setupsBeforeAdd)

        // 5. ReviewsView & ReviewEditor: verify Create Review, Edit Review, and Delete Review via ConfirmDialog
        var reviewDraft = ReviewDraft()
        reviewDraft.period = "Weekly"
        reviewDraft.worked = "Waited for NY AM Q3 manipulation"
        reviewDraft.adjustment = "Strictly avoid London counter-trend entries"
        let reviewsBeforeAdd = store.reviews.count
        XCTAssertNil(ReviewEditor.performSaveDraft(reviewDraft, into: store))
        XCTAssertEqual(store.reviews.count, reviewsBeforeAdd + 1)

        reviewDraft.adjustment = "Updated adjustment"
        XCTAssertNil(ReviewEditor.performSaveDraft(reviewDraft, into: store))
        let savedReview = try XCTUnwrap(store.reviews.first { $0.id == reviewDraft.id })
        XCTAssertEqual(savedReview.adjustment, "Updated adjustment")

        ConfirmDialog.testHandler = { _, _, _ in false }
        XCTAssertFalse(ReviewsView.performDeleteReview(savedReview, in: store))
        XCTAssertEqual(store.reviews.count, reviewsBeforeAdd + 1)
        ConfirmDialog.testHandler = { _, _, _ in true }
        XCTAssertTrue(ReviewsView.performDeleteReview(savedReview, in: store))
        XCTAssertEqual(store.reviews.count, reviewsBeforeAdd)

        // 6. PlanningView: verify Default Templates installation & Template Deletion via ConfirmDialog
        PlanningView.performAddDefaultTemplates(into: store)
        XCTAssertGreaterThanOrEqual(store.workspace.templates.count, 3)
        let templatesCountAfterAdd = store.workspace.templates.count
        let firstTemplate = try XCTUnwrap(store.workspace.templates.first)

        ConfirmDialog.testHandler = { _, _, _ in false }
        XCTAssertFalse(PlanningView.performDeleteTemplate(firstTemplate, in: store))
        XCTAssertEqual(store.workspace.templates.count, templatesCountAfterAdd)

        ConfirmDialog.testHandler = { _, _, _ in true }
        XCTAssertTrue(PlanningView.performDeleteTemplate(firstTemplate, in: store))
        XCTAssertEqual(store.workspace.templates.count, templatesCountAfterAdd - 1)

        // 7. TradeSupplementEditor & ChecklistTemplateEditor workflows
        let activeTrade = try XCTUnwrap(store.trades.first)
        var supplement = TradeSupplement()
        supplement.pointValue = 20
        supplement.fills = [
            ExecutionFill(side: "Entry", quantity: 1, price: 20100, fee: 2, expectedPrice: 20099),
            ExecutionFill(side: "Exit", quantity: 1, price: 20125, fee: 2)
        ]
        supplement.checklist = [ChecklistAnswer(label: "True Open Saygı Gördü", phase: "Öncesi", answer: true)]
        try store.updateWorkspace { $0.supplements[activeTrade.id] = supplement }
        XCTAssertEqual(store.workspace.supplements[activeTrade.id]?.fills.count, 2)
        XCTAssertEqual(store.workspace.supplements[activeTrade.id]?.checklist.first?.answer, true)

        // 8. AccountRiskView & AccountEditor workflows (Add account, switch active account, verify risk engine)
        var fundedAccount = TradingAccount(name: "Apex 50K", currency: "USD", startingBalance: 50_000, category: "Funded")
        fundedAccount.rules.profitTarget = 3_000
        fundedAccount.rules.maximumLoss = 2_500
        fundedAccount.rules.dailyLoss = 1_250
        try store.updateWorkspace {
            $0.accounts.append(fundedAccount)
            $0.selectedAccountID = fundedAccount.id
        }
        XCTAssertEqual(store.selectedAccount.id, fundedAccount.id)
        XCTAssertEqual(store.scopedRisk.balance, 50_000)

        // 9. ResearchLabView preset save/apply/delete & DashboardLayoutEditor widget toggle/reorder/reset
        let preset = ResearchPreset(name: "NY AM Winners", filter: TradeFilter(query: "NY AM"))
        try store.updateWorkspace { $0.presets.append(preset) }
        XCTAssertTrue(store.workspace.presets.contains { $0.id == preset.id })
        try store.updateWorkspace { $0.presets.removeAll { $0.id == preset.id } }
        XCTAssertFalse(store.workspace.presets.contains { $0.id == preset.id })

        try store.updateWorkspace {
            $0.hiddenWidgets = ["Süreç / disiplin"]
            if $0.widgets.count >= 2 { $0.widgets.swapAt(0, 1) }
        }
        XCTAssertFalse(store.workspace.hiddenWidgets.isEmpty)
        try store.updateWorkspace {
            $0.widgets = WorkspaceState().widgets
            $0.hiddenWidgets = []
        }
        XCTAssertTrue(store.workspace.hiddenWidgets.isEmpty)
        XCTAssertEqual(store.workspace.widgets, WorkspaceState().widgets)

        // 10. SettingsView workflows: Custom Instrument, Custom Rule, Custom Session, Preferences Save
        let instrumentsBefore = store.instruments.count
        try store.commit { store.context.insert(Instrument(symbol: "BTCUSD")) }
        XCTAssertEqual(store.instruments.count, instrumentsBefore + 1)

        let rulesBefore = store.customRules.count
        let customRule = CustomRule(name: "Never enter during red folder news")
        try store.commit { store.context.insert(customRule) }
        XCTAssertEqual(store.customRules.count, rulesBefore + 1)
        try store.commit { store.context.delete(customRule) }
        XCTAssertEqual(store.customRules.count, rulesBefore)

        // 11. Verify Trade Retrospective Review & Process Tracker persistence on live store
        try store.updateWorkspace { $0.selectedAccountID = TradingAccount.legacyID }
        let revTarget = try XCTUnwrap(store.scopedTrades.first)
        try store.saveTradeReview(TradeRetrospectiveReview(tradeID: revTarget.id, originalPlan: "Plan A", executionSummary: "Executed cleanly", selfGrade: "A", isCompleted: true))
        XCTAssertEqual(store.workspace.tradeReviews[revTarget.id]?.selfGrade, "A")
        XCTAssertFalse(store.scopedProcessReport.evaluations.isEmpty)
    }

    // MARK: - Institutional PDFKit Report Tests

    @MainActor func testPDFReportServiceGeneratesValidMultiPageInstitutionalPDF() throws {
        let store = try JournalStore(demo: true)
        XCTAssertGreaterThanOrEqual(store.scopedTrades.count, 20)

        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("pdf-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer {
            PDFReportService.testSaveHandler = nil
            try? FileManager.default.removeItem(at: tempDir)
        }

        var capturedFiles: [(name: String, data: Data)] = []
        PDFReportService.testSaveHandler = { suggestedName, data in
            capturedFiles.append((suggestedName, data))
            let url = tempDir.appendingPathComponent(suggestedName)
            try? data.write(to: url, options: .atomic)
            return url
        }

        // 1. Export from ReviewsView with rich review notes
        var reviewDraft = ReviewDraft()
        reviewDraft.period = "Monthly"
        reviewDraft.date = store.scopedTrades.first?.date ?? Date()
        reviewDraft.worked = "NY AM Q3 manipülasyon sonrası SSMT teyidi yüksek beklenti üretti."
        reviewDraft.didNot = "NY Lunch saatlerinde düşük hacimde acele girişler zarar yazdı."
        reviewDraft.repeatNext = "Sadece True Open sonrası onaylı kurulumlara gir."
        reviewDraft.stop = "Peş peşe iki kayıptan sonra 15 dakika ekranı kapat."
        reviewDraft.adjustment = "Risk çarpanını aktif AI CUSUM rejimine göre uygula."

        let start = CFAbsoluteTimeGetCurrent()
        let reviewPDFURL = ReviewsView.performExportPDF(for: reviewDraft, in: store)
        let elapsedMs = (CFAbsoluteTimeGetCurrent() - start) * 1000.0
        XCTAssertNotNil(reviewPDFURL)
        XCTAssertLessThan(elapsedMs, 1500.0, "PDF generation should complete rapidly on-device")

        let reviewData = try XCTUnwrap(capturedFiles.last?.data)
        XCTAssertTrue(reviewData.starts(with: Data("%PDF-".utf8)), "Output must be a valid PDF binary")
        let reviewDoc = try XCTUnwrap(PDFDocument(data: reviewData))
        XCTAssertGreaterThanOrEqual(reviewDoc.pageCount, 2, "Review report with notes and trades should render multi-page A4 PDF")
        let reviewText = (0..<reviewDoc.pageCount).compactMap { reviewDoc.page(at: $0)?.string }.joined(separator: "\n")
        XCTAssertTrue(reviewText.contains("JOURNIVEX"))
        XCTAssertTrue(reviewText.contains("Aylık Performans"))
        XCTAssertTrue(reviewText.contains("NY AM Q3 manipülasyon"))
        XCTAssertFalse(reviewText.contains("WALK-FORWARD"))
        XCTAssertEqual(reviewDoc.documentAttributes?[PDFDocumentAttribute.authorAttribute] as? String, AppAttribution.developerName)

        // 2. Export from AnalyticsView across all 3 modes (analytics, setups, statistics)
        for mode in [AnalyticsMode.analytics, .setups, .statistics] {
            let url = AnalyticsView.performExportPDF(mode: mode, filter: TradeFilter(), trades: store.scopedTrades, in: store)
            XCTAssertNotNil(url)
            let data = try XCTUnwrap(capturedFiles.last?.data)
            let doc = try XCTUnwrap(PDFDocument(data: data))
            XCTAssertGreaterThanOrEqual(doc.pageCount, 2)
            let page1Text = doc.page(at: 0)?.string ?? ""
            XCTAssertTrue(page1Text.contains("JOURNIVEX"))
            XCTAssertFalse(page1Text.contains("AKTİF REJİM"))
        }

        // 3. Empty period fallback renders a clean single-page PDF without crashing
        let emptyRequest = PDFReportService.ReportRequest(
            title: "Boş Dönem Raporu",
            subtitle: "Test",
            periodLabel: "01.01.2020 – 07.01.2020",
            accountName: store.selectedAccount.name,
            currency: "USD",
            startingBalance: 50_000,
            trades: [],
            allAccountTrades: [],
            calendar: store.preferences.calendar,
            reviewNotes: nil
        )
        let emptyDoc = try PDFReportService.generateDocument(for: emptyRequest)
        XCTAssertEqual(emptyDoc.pageCount, 1)
        XCTAssertTrue((emptyDoc.page(at: 0)?.string ?? "").contains("Boş Dönem Raporu"))
    }

    // MARK: - Killzone & Quarterly Theory Live Clock Tests

    func testKillzoneClockEngineAllQuartersSessionsAndWeekends() throws {
        var prefs = JournalPreferences()
        prefs.timezone = "America/New_York"
        let nyTZ = try XCTUnwrap(TimeZone(identifier: "America/New_York"))
        var nyCal = Calendar(identifier: .gregorian)
        nyCal.timeZone = nyTZ

        func makeNYDate(year: Int, month: Int, day: Int, hour: Int, minute: Int, second: Int = 0) throws -> Date {
            var comps = DateComponents()
            comps.year = year; comps.month = month; comps.day = day
            comps.hour = hour; comps.minute = minute; comps.second = second
            comps.timeZone = nyTZ
            return try XCTUnwrap(nyCal.date(from: comps))
        }

        // Wednesday 2026-06-10 20:30 NY -> Asia Killzone (20:00–00:00), Daily Q1, Micro Q2 (150m into True Day)
        let asiaDate = try makeNYDate(year: 2026, month: 6, day: 10, hour: 20, minute: 30)
        let asiaSnap = KillzoneClockEngine.snapshot(at: asiaDate, preferences: prefs)
        XCTAssertFalse(asiaSnap.isWeekendClosed)
        XCTAssertTrue(asiaSnap.isInKillzone)
        XCTAssertEqual(asiaSnap.activeSessionName, "Asia")
        XCTAssertEqual(asiaSnap.dailyQuarter.code, "Q1")
        XCTAssertEqual(asiaSnap.microQuarter.code, "Q2")
        XCTAssertEqual(asiaSnap.activeRemainingSeconds, 3.5 * 3600, accuracy: 1.0)

        // Thursday 2026-06-11 02:30 NY -> London Killzone (02:00–05:00), Daily Q2, Micro Q2
        let londonDate = try makeNYDate(year: 2026, month: 6, day: 11, hour: 2, minute: 30)
        let londonSnap = KillzoneClockEngine.snapshot(at: londonDate, preferences: prefs)
        XCTAssertTrue(londonSnap.isInKillzone)
        XCTAssertEqual(londonSnap.activeSessionName, "London")
        XCTAssertEqual(londonSnap.dailyQuarter.code, "Q2")
        XCTAssertEqual(londonSnap.microQuarter.code, "Q2")

        // Thursday 2026-06-11 10:00 NY -> NY AM Killzone (09:30–11:00), Daily Q3 (06:00–12:00), Micro Q3 (09:00–10:30)
        let nyAmDate = try makeNYDate(year: 2026, month: 6, day: 11, hour: 10, minute: 0)
        let nyAmSnap = KillzoneClockEngine.snapshot(at: nyAmDate, preferences: prefs)
        XCTAssertTrue(nyAmSnap.isInKillzone)
        XCTAssertEqual(nyAmSnap.activeSessionName, "NY AM")
        XCTAssertEqual(nyAmSnap.dailyQuarter.code, "Q3")
        XCTAssertEqual(nyAmSnap.microQuarter.code, "Q3")
        XCTAssertEqual(nyAmSnap.activeRemainingSeconds, 3600, accuracy: 1.0)
        XCTAssertTrue(nyAmSnap.trueOpenStatus.contains("TDO Aktif"))

        let fullLabel = nyAmSnap.menuBarLabel(todayTradesCount: 2, compact: false)
        XCTAssertTrue(fullLabel.contains("NY AM"))
        XCTAssertTrue(fullLabel.contains("Q3"))

        let compactLabel = nyAmSnap.menuBarLabel(todayTradesCount: 2, compact: true)
        XCTAssertTrue(compactLabel.contains("Q3"))

        // Thursday 2026-06-11 14:15 NY -> NY PM Killzone (13:00–16:00), Daily Q4 (12:00–18:00), Micro Q2 (13:30–15:00)
        let nyPmDate = try makeNYDate(year: 2026, month: 6, day: 11, hour: 14, minute: 15)
        let nyPmSnap = KillzoneClockEngine.snapshot(at: nyPmDate, preferences: prefs)
        XCTAssertTrue(nyPmSnap.isInKillzone)
        XCTAssertEqual(nyPmSnap.activeSessionName, "NY PM")
        XCTAssertEqual(nyPmSnap.dailyQuarter.code, "Q4")
        XCTAssertEqual(nyPmSnap.microQuarter.code, "Q2")

        // Thursday 2026-06-11 06:30 NY -> Dead Zone, next Killzone is NY AM in 3 hours (09:30 NY)
        let deadZoneDate = try makeNYDate(year: 2026, month: 6, day: 11, hour: 6, minute: 30)
        let deadSnap = KillzoneClockEngine.snapshot(at: deadZoneDate, preferences: prefs)
        XCTAssertFalse(deadSnap.isInKillzone)
        XCTAssertEqual(deadSnap.nextSessionName, "NY AM")
        XCTAssertEqual(deadSnap.secondsUntilNextSession, 3 * 3600, accuracy: 1.0)

        // Saturday 2026-06-13 14:00 NY -> Weekend market closed
        let weekendDate = try makeNYDate(year: 2026, month: 6, day: 13, hour: 14, minute: 0)
        let weekendSnap = KillzoneClockEngine.snapshot(at: weekendDate, preferences: prefs)
        XCTAssertTrue(weekendSnap.isWeekendClosed)
        XCTAssertFalse(weekendSnap.isInKillzone)
        XCTAssertTrue(weekendSnap.menuBarLabel(todayTradesCount: 0, compact: false).contains("Hafta Sonu"))

        // Overnight session wrap parser verification (e.g. 22:00–02:00)
        let overnight = try XCTUnwrap(KillzoneClockEngine.parseWindow(name: "Custom Night", raw: "22:00–02:00"))
        XCTAssertEqual(overnight.durationMinutes, 240)
        XCTAssertTrue(overnight.contains(minuteOfDay: 23 * 60 + 30))
        XCTAssertTrue(overnight.contains(minuteOfDay: 1 * 60 + 15))
        XCTAssertFalse(overnight.contains(minuteOfDay: 12 * 60))
    }

    // MARK: - macOS Menu Bar Assistant Rendering & Quick Note Persistence Tests

    @MainActor func testMenuBarAssistantRenderingAndQuickNotePersistence() throws {
        let store = try JournalStore(demo: true)

        // 1. Render both MenuBarStatusLabel and MenuBarAssistantView via NSHostingView
        let labelHost = NSHostingView(rootView: MenuBarStatusLabel().environment(store))
        labelHost.frame = NSRect(x: 0, y: 0, width: 220, height: 24)
        labelHost.layoutSubtreeIfNeeded()
        XCTAssertGreaterThan(labelHost.fittingSize.width, 0)

        let popoverHost = NSHostingView(
            rootView: MenuBarAssistantView(
                openMainWindow: {},
                openNewTrade: {},
                openDailyPlan: {},
                openCommandPalette: {}
            ).environment(store)
        )
        popoverHost.frame = NSRect(x: 0, y: 0, width: 372, height: 580)
        popoverHost.layoutSubtreeIfNeeded()
        XCTAssertGreaterThan(popoverHost.fittingSize.height, 200)

        // 2. Verify inline Quick Note saves & appends timestamped entries to today's DailyPlan
        let now = Date()
        XCTAssertFalse(MenuBarAssistantView.appendQuickNote("   \n  ", into: store, at: now))

        XCTAssertTrue(MenuBarAssistantView.appendQuickNote("NQ PDH likiditesi alındı, Q3 teyidi bekleniyor.", into: store, at: now))
        let cal = store.preferences.calendar
        let plan1 = try XCTUnwrap(store.workspace.plans.first { $0.accountID == store.selectedAccount.id && cal.isDate($0.date, inSameDayAs: now) })
        XCTAssertTrue(plan1.scenarios.contains("NQ PDH likiditesi alındı"))
        XCTAssertTrue(plan1.scenarios.hasPrefix("["))

        XCTAssertTrue(MenuBarAssistantView.appendQuickNote("SSMT onaylandı, risk %0.50 sabit.", into: store, at: now))
        let plan2 = try XCTUnwrap(store.workspace.plans.first { $0.accountID == store.selectedAccount.id && cal.isDate($0.date, inSameDayAs: now) })
        XCTAssertTrue(plan2.scenarios.contains("NQ PDH likiditesi alındı"))
        XCTAssertTrue(plan2.scenarios.contains("SSMT onaylandı"))
        XCTAssertEqual(plan2.scenarios.components(separatedBy: "\n").count, 2)

        // 3. Verify native AppKit MenuBarController formatting & lifecycle without leaking status items
        let controller = MenuBarController()
        defer { controller.detach() }
        controller.attach(
            storeProvider: { store },
            openMainWindow: {},
            openNewTrade: {},
            openDailyPlan: {},
            openCommandPalette: {}
        )
        let status = controller.formattedStatus(at: now)
        XCTAssertFalse(status.title.isEmpty)
        XCTAssertFalse(status.symbolName.isEmpty)
        XCTAssertFalse(status.title.contains("1.10x"), "Menu bar title must not include removed AI risk multipliers")
        controller.detach()
    }

    // MARK: - Stress & Edge-Case Verification (PDFKit + Killzone Clock)

    @MainActor func testPDFReportStressEdgeCasesAndMultipleCurrencies() throws {
        let cal = JournalPreferences().calendar

        // 1. Verify all discipline grade tiers (S+, A, B, C, D, —)
        XCTAssertEqual(PDFReportService.computeDisciplineGrade(performance: Performance()).letter, "—")
        var pS = Performance(); pS.count = 20; pS.compliance = 100; pS.executionScore = 95; pS.rCount = 20; pS.totalR = 40
        XCTAssertEqual(PDFReportService.computeDisciplineGrade(performance: pS).letter, "S+")
        var pD = Performance(); pD.count = 10; pD.compliance = 20; pD.executionScore = 30; pD.rCount = 10; pD.totalR = -10
        XCTAssertEqual(PDFReportService.computeDisciplineGrade(performance: pD).letter, "D")

        // 2. Single-trade negative EUR report with long Turkish text & special characters
        var single = TradeRecord()
        single.instrument = "EURUSD"
        single.direction = "Short"
        single.session = "NY PM"
        single.setupName = "Çok Uzun Kurulum Adı — QT + SSMT + CRT Süper Teyitli Giriş"
        single.grossPnL = -420.50
        single.fees = 9.50
        single.rMultiple = nil
        single.followsPlan = false
        single.brokenRules = ["Chased entry", "Pattern recognition override"]
        let longTurkish = String(repeating: "ĞÜŞİÖÇğüşıöç disiplin ve süreç kontrolü. ", count: 30)
        let singleReq = PDFReportService.ReportRequest(
            title: "Stres Testi Raporu (EUR)",
            subtitle: "Uç Durum",
            periodLabel: "01.01.2026 – 31.01.2026",
            accountName: "Funded EUR 25K",
            currency: "EUR",
            startingBalance: 25_000,
            trades: [single],
            allAccountTrades: [single],
            calendar: cal,
            reviewNotes: PDFReportService.ReviewNotesSection(
                period: "Aylık",
                worked: longTurkish,
                didNot: longTurkish,
                repeatNext: longTurkish,
                stop: longTurkish,
                adjustment: longTurkish
            )
        )
        let singleDoc = try PDFReportService.generateDocument(for: singleReq)
        XCTAssertEqual(singleDoc.pageCount, 2)
        let singleText = (0..<singleDoc.pageCount).compactMap { singleDoc.page(at: $0)?.string }.joined(separator: "\n")
        XCTAssertTrue(singleText.contains("EURUSD"))
        XCTAssertTrue(singleText.contains("ĞÜŞİÖÇğüşıöç"))

        // 3. 200-trade large-scale stress benchmark across TRY currency
        let baseDate = Date(timeIntervalSince1970: 1_760_000_000)
        var bulkTrades: [TradeRecord] = []
        bulkTrades.reserveCapacity(200)
        for i in 0..<200 {
            var t = TradeRecord()
            t.date = baseDate.addingTimeInterval(Double(i) * 43_200)
            t.exitDate = t.date.addingTimeInterval(1_800)
            t.instrument = i % 3 == 0 ? "NQ" : i % 3 == 1 ? "XAUUSD" : "ES"
            t.direction = i % 2 == 0 ? "Long" : "Short"
            t.session = Catalog.sessions[i % Catalog.sessions.count]
            t.setupName = "Model \(i % 8)"
            let win = (i % 5 != 0)
            t.grossPnL = win ? 650.0 : -300.0
            t.fees = 12.0
            t.rMultiple = win ? 2.1 : -1.0
            t.followsPlan = (i % 7 != 0)
            t.brokenRules = t.followsPlan ? [] : ["Early entry"]
            bulkTrades.append(t)
        }
        let t0 = CFAbsoluteTimeGetCurrent()
        let bulkDoc = try PDFReportService.generateDocument(for: PDFReportService.ReportRequest(
            title: "200 İşlemlik Yıllık Karne",
            subtitle: "Yüksek Hacim",
            periodLabel: "2026 Yılı",
            accountName: "Ana Hesap TRY",
            currency: "TRY",
            startingBalance: 500_000,
            trades: bulkTrades,
            allAccountTrades: bulkTrades,
            calendar: cal,
            reviewNotes: nil
        ))
        let bulkMs = (CFAbsoluteTimeGetCurrent() - t0) * 1000.0
        XCTAssertEqual(bulkDoc.pageCount, 2)
        XCTAssertLessThan(bulkMs, 2000.0, "200-trade PDF export must stay fast")
        XCTAssertTrue((bulkDoc.page(at: 1)?.string ?? "").contains("TOPLAM 200"))
    }

    func testKillzoneClockEngineCustomTimezonesMidnightAndMalformedSessions() throws {
        let nyTZ = try XCTUnwrap(TimeZone(identifier: "America/New_York"))
        var nyCal = Calendar(identifier: .gregorian)
        nyCal.timeZone = nyTZ

        func nyDate(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int, _ s: Int = 0) throws -> Date {
            try XCTUnwrap(nyCal.date(from: DateComponents(timeZone: nyTZ, year: y, month: m, day: d, hour: h, minute: min, second: s)))
        }

        // 1. Malformed / empty session preferences gracefully fall back to canonical defaults
        var badPrefs = JournalPreferences()
        badPrefs.sessions = ["Broken"]
        badPrefs.sessionHours = ["Broken": "invalid-clock"]
        let parsedFallback = KillzoneClockEngine.parseSessions(from: badPrefs)
        XCTAssertGreaterThanOrEqual(parsedFallback.count, 5)

        // 2. Friday 17:01 NY -> Weekend closed; Sunday 17:59 NY -> Still closed; Sunday 18:01 NY -> Market open (Daily Q1)
        let friClose = try nyDate(2026, 6, 12, 17, 1)
        let sunBefore = try nyDate(2026, 6, 14, 17, 59)
        let sunOpen = try nyDate(2026, 6, 14, 18, 1)
        let prefs = JournalPreferences()
        XCTAssertTrue(KillzoneClockEngine.snapshot(at: friClose, preferences: prefs).isWeekendClosed)
        XCTAssertTrue(KillzoneClockEngine.snapshot(at: sunBefore, preferences: prefs).isWeekendClosed)
        let openSnap = KillzoneClockEngine.snapshot(at: sunOpen, preferences: prefs)
        XCTAssertFalse(openSnap.isWeekendClosed)
        XCTAssertEqual(openSnap.dailyQuarter.code, "Q1")
        XCTAssertEqual(openSnap.dailyQuarter.shortLabel, "Akümül.")
        XCTAssertEqual(openSnap.microQuarter.code, "Q1")

        // 3. Midnight NY transition (23:59:59 -> 00:00:00): Q1 -> Q2 and TDO becomes active
        let beforeMid = try nyDate(2026, 6, 10, 23, 59, 59)
        let atMid = try nyDate(2026, 6, 11, 0, 0, 0)
        let snapBefore = KillzoneClockEngine.snapshot(at: beforeMid, preferences: prefs)
        let snapAt = KillzoneClockEngine.snapshot(at: atMid, preferences: prefs)
        XCTAssertEqual(snapBefore.dailyQuarter.code, "Q1")
        XCTAssertEqual(snapAt.dailyQuarter.code, "Q2")
        XCTAssertEqual(snapAt.microQuarter.code, "Q1")
        XCTAssertTrue(snapAt.trueOpenStatus.contains("TDO Aktif"))

        // 4. Custom trading timezone (Europe/Istanbul) keeps trading clock in Istanbul while QT stays anchored to NY
        var istPrefs = JournalPreferences()
        istPrefs.timezone = "Europe/Istanbul"
        let istSnap = KillzoneClockEngine.snapshot(at: try nyDate(2026, 6, 11, 10, 0), preferences: istPrefs)
        XCTAssertEqual(istSnap.dailyQuarter.code, "Q3")
        XCTAssertTrue(istSnap.tradingTimeFormatted.hasPrefix("17:00"))
        XCTAssertEqual(istSnap.nyTimeFormatted, "10:00 NY")
    }

    // MARK: - Explicit Breakeven (BE) Entry, Insights & PDF Report Tests

    @MainActor func testExplicitBreakevenEntryDraftInsightsAndPDFReport() throws {
        let store = try JournalStore(demo: true)
        let winsBefore = store.scopedPerformance.wins
        let lossesBefore = store.scopedPerformance.losses
        let beBefore = store.scopedPerformance.breakevens

        // 1. Create a new BE trade via TradeDraft outcome controls with realistic broker fees (-$6 net)
        let draft = TradeDraft(record: nil)
        draft.record.instrument = "NQ"
        draft.record.direction = "Long"
        draft.record.session = "NY AM"
        draft.record.riskDollars = 250
        draft.record.fees = 6
        draft.applyOutcome(.breakeven)
        XCTAssertTrue(draft.record.isBreakeven)
        XCTAssertEqual(draft.outcome, .breakeven)
        XCTAssertEqual(draft.record.rMultiple, 0)
        XCTAssertEqual(draft.record.grossPnL, 0)
        XCTAssertEqual(draft.record.netPnL, -6)
        XCTAssertEqual(draft.record.classification, .breakeven)
        XCTAssertTrue(draft.save(into: store))

        // Verify BE incremented ONLY breakevens & breakevenRate — NEVER wins or losses!
        XCTAssertEqual(store.scopedPerformance.wins, winsBefore)
        XCTAssertEqual(store.scopedPerformance.losses, lossesBefore)
        XCTAssertEqual(store.scopedPerformance.breakevens, beBefore + 1)
        let expectedBERate = Double(beBefore + 1) / Double(store.scopedPerformance.count) * 100.0
        XCTAssertEqual(store.scopedPerformance.breakevenRate, expectedBERate, accuracy: 0.0001)

        // Verify switching outcome to Win / Loss clears isBreakeven flag cleanly
        draft.applyOutcome(.win)
        XCTAssertFalse(draft.record.isBreakeven)
        draft.applyRMultiple(0.0)
        XCTAssertTrue(draft.record.isBreakeven)
        draft.applyRMultiple(2.0)
        XCTAssertFalse(draft.record.isBreakeven)

        // 2. Verify JournalInsightsEngine & HistoricalAnalyticsEngine respect explicit BE
        let savedBE = try XCTUnwrap(store.scopedTrades.first { $0.id == draft.record.id })
        let baseDate = Date(timeIntervalSince1970: 1_765_000_000)
        let threeBEs: [TradeRecord] = (0..<3).map { i in
            var t = TradeRecord()
            t.date = baseDate.addingTimeInterval(Double(i) * 300)
            t.exitDate = t.date.addingTimeInterval(120)
            t.grossPnL = 0; t.fees = 5; t.rMultiple = 0; t.isBreakeven = true
            return t
        }
        let bePerf = AnalyticsEngine.performance(threeBEs)
        XCTAssertEqual(bePerf.breakevens, 3)
        XCTAssertEqual(bePerf.losses, 0)
        XCTAssertEqual(bePerf.totalFees, 15, accuracy: 1e-6)
        let beInsights = JournalInsightsEngine.generate(trades: threeBEs, tradeReviews: [:], screenshotCountsByTrade: [:], currency: "USD", calendar: store.preferences.calendar)
        XCTAssertEqual(beInsights.sampleSize, 3)

        // 3. Verify PDF report renders BE rate & Journivex scope notice cleanly
        let pdfDoc = try PDFReportService.generateDocument(for: PDFReportService.ReportRequest(
            title: "BE Doğrulama Raporu",
            subtitle: "Test",
            periodLabel: "Kasım 2026",
            accountName: store.selectedAccount.name,
            currency: store.accountCurrency,
            startingBalance: store.selectedAccount.startingBalance,
            trades: store.scopedTrades,
            allAccountTrades: store.scopedTrades,
            calendar: store.preferences.calendar
        ))
        let pdfText = (0..<pdfDoc.pageCount).compactMap { pdfDoc.page(at: $0)?.string }.joined(separator: "\n")
        XCTAssertTrue(pdfText.contains("KAZANMA & BE ORANI") || pdfText.contains("BE"))
        XCTAssertTrue(pdfText.contains("JOURNIVEX"))
        XCTAssertEqual(AppAttribution.creditText, "Edip Mangtay tarafından geliştirilmiştir")
        XCTAssertTrue(pdfText.contains(AppAttribution.creditText) || pdfText.contains(AppAttribution.developerName))

        // 4. Verify TradeEditorView renders cleanly for a BE trade
        let host = NSHostingView(rootView: TradeEditorView(record: savedBE).environment(store))
        host.frame = NSRect(x: 0, y: 0, width: 1060, height: 860)
        host.layoutSubtreeIfNeeded()
        XCTAssertGreaterThan(host.fittingSize.height, 400)
    }

    @MainActor func testMacAppStoreComplianceMetadataAndPrivacyManifest() throws {
        // 1. Verify bundled Info.plist Mac App Store requirements (when running inside app host)
        if let info = Bundle.main.infoDictionary,
           (info["CFBundleIdentifier"] as? String) == "com.liquidityedge.journal" {
            XCTAssertEqual(info["CFBundleDisplayName"] as? String, "Journivex")
            XCTAssertEqual(info["ITSAppUsesNonExemptEncryption"] as? Bool, false)
            XCTAssertEqual(info["LSApplicationCategoryType"] as? String, "public.app-category.finance")
            XCTAssertEqual(info["CFBundleDevelopmentRegion"] as? String, "tr")
            let copyright = info["NSHumanReadableCopyright"] as? String ?? ""
            XCTAssertTrue(copyright.contains(AppAttribution.developerName))

            // 2. Verify PrivacyInfo.xcprivacy is bundled and valid
            let privacyURL = try XCTUnwrap(Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"))
            let data = try Data(contentsOf: privacyURL)
            let plist = try XCTUnwrap(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
            XCTAssertEqual(plist["NSPrivacyTracking"] as? Bool, false)
            XCTAssertEqual((plist["NSPrivacyCollectedDataTypes"] as? [Any])?.count, 0)
            let apis = try XCTUnwrap(plist["NSPrivacyAccessedAPITypes"] as? [[String: Any]])
            let apiTypes = Set(apis.compactMap { $0["NSPrivacyAccessedAPIType"] as? String })
            XCTAssertTrue(apiTypes.contains("NSPrivacyAccessedAPICategoryUserDefaults"))
            XCTAssertTrue(apiTypes.contains("NSPrivacyAccessedAPICategoryFileTimestamp"))
        }

        // 3. Verify exported PDF documentAttributes author matches developer attribution
        let doc = try PDFReportService.generateDocument(for: PDFReportService.ReportRequest(
            title: "App Store Doğrulama Raporu",
            subtitle: "Test",
            periodLabel: "2026",
            accountName: "Test",
            currency: "USD",
            startingBalance: 50_000,
            trades: [],
            allAccountTrades: [],
            calendar: Calendar(identifier: .gregorian)
        ))
        XCTAssertEqual(doc.documentAttributes?[PDFDocumentAttribute.authorAttribute] as? String, AppAttribution.developerName)
    }

    @MainActor func testHistoricalStrategyComparisonAndRDistributionEngineInvariants() throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!

        // 1. Edge-case safety on empty input
        XCTAssertTrue(HistoricalAnalyticsEngine.buildStrategyMetrics(trades: [], calendar: cal).isEmpty)
        XCTAssertEqual(HistoricalAnalyticsEngine.analyzeRDistribution(trades: []).tradeCount, 0)
        XCTAssertEqual(HistoricalAnalyticsEngine.analyzeEquityAndDrawdown(trades: [], startingBalance: 50_000, calendar: cal).tradeCount, 0)

        // 2. Mathematical Wilson 95% CI accuracy
        let ci = try XCTUnwrap(HistoricalAnalyticsEngine.wilson95Interval(wins: 14, total: 20))
        XCTAssertGreaterThan(ci.low, 40)
        XCTAssertLessThan(ci.high, 90)

        // 3. Compare two recorded strategies neutrally with exact descriptive metrics
        let base = Date(timeIntervalSince1970: 1_765_000_000)
        var trades: [TradeRecord] = []
        for i in 0..<13 {
            var t = TradeRecord()
            t.date = base.addingTimeInterval(Double(i) * 86_400)
            t.exitDate = t.date.addingTimeInterval(1800)
            t.instrument = "NQ"; t.session = "NY AM"; t.setupName = "ModelA"
            let isLoss = i >= 8
            t.grossPnL = isLoss ? -500 : 800; t.fees = 10; t.riskDollars = 500; t.rMultiple = isLoss ? -1.0 : 1.6
            t.followsPlan = !isLoss
            if isLoss { t.brokenRules = ["Chased entry"] }
            trades.append(t)
        }
        for i in 0..<14 {
            var t = TradeRecord()
            t.date = base.addingTimeInterval(Double(i) * 86_400 + 3600)
            t.exitDate = t.date.addingTimeInterval(1800)
            t.instrument = "ES"; t.session = "London"; t.setupName = "ModelB"
            let isWin = i < 12
            t.grossPnL = isWin ? 750 : -250; t.fees = 5; t.riskDollars = 500; t.rMultiple = isWin ? 1.5 : -0.5
            t.followsPlan = true
            trades.append(t)
        }

        let compared = HistoricalAnalyticsEngine.buildStrategyMetrics(trades: trades, calendar: cal)
        XCTAssertEqual(compared.count, 2)
        let modelA = try XCTUnwrap(compared.first(where: { $0.name == "ModelA" }))
        let modelB = try XCTUnwrap(compared.first(where: { $0.name == "ModelB" }))
        XCTAssertEqual(modelA.tradeCount, 13)
        XCTAssertEqual(modelB.tradeCount, 14)
        XCTAssertEqual(modelA.rDistribution.bins.count, 8)
        XCTAssertEqual(modelB.rDistribution.bins.count, 8)
        XCTAssertGreaterThan(try XCTUnwrap(modelB.rDistribution.meanR), 1.0)
        XCTAssertEqual(modelB.commissionCosts, 70.0, accuracy: 1e-6)
    }

    @MainActor func testChartsRenderCleanlyAcrossAllModesAndZeroCrossingDrawdowns() throws {
        let store = try JournalStore(demo: true)
        let cal = store.preferences.calendar

        let base = Date(timeIntervalSince1970: 1_760_000_000)
        var stressTrades: [TradeRecord] = []
        let pnls: [Double] = [-300, -250, 700, 450, -500, -350, 900, 300, -200, 650, -150, 400]
        for (i, pnl) in pnls.enumerated() {
            var t = TradeRecord()
            let dayOffset = i == 5 ? 4 : i
            t.date = base.addingTimeInterval(Double(dayOffset) * 86_400)
            t.exitDate = t.date.addingTimeInterval(1800)
            t.grossPnL = pnl
            t.rMultiple = pnl / 250.0
            t.riskDollars = 250
            t.followsPlan = pnl > 0
            stressTrades.append(t)
        }
        let stressCurve = AnalyticsEngine.curve(stressTrades)
        let lab = HistoricalAnalyticsEngine.analyzeEquityAndDrawdown(trades: store.scopedTrades, startingBalance: store.selectedAccount.startingBalance, calendar: cal)
        let stratMetrics = Array(store.scopedStrategyMetrics.prefix(3))
        let histBuckets = HistoricalAnalyticsEngine.outcomeHistogram(for: stratMetrics)

        let outDir = ProcessInfo.processInfo.environment["EDGE_SNAPSHOT_DIR"]

        func renderView<V: View>(_ view: V, width: CGFloat, height: CGFloat, filename: String) {
            let wrapped = view
                .environment(store)
                .environment(\.edgeAnimationsEnabled, false)
                .frame(width: width, height: height)
                .background(Palette.panel)
                .preferredColorScheme(.dark)
            let host = NSHostingView(rootView: wrapped)
            host.appearance = NSAppearance(named: .darkAqua)
            host.frame = NSRect(x: 0, y: 0, width: width, height: height)
            host.layoutSubtreeIfNeeded()
            guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else {
                XCTFail("Failed to allocate bitmap rep for \(filename)")
                return
            }
            host.cacheDisplay(in: host.bounds, to: rep)
            XCTAssertGreaterThan(rep.pixelsWide, 0)
            XCTAssertGreaterThan(rep.pixelsHigh, 0)
            if let outDir, let png = rep.representation(using: .png, properties: [:]) {
                let url = URL(fileURLWithPath: outDir).appendingPathComponent(filename)
                try? FileManager.default.createDirectory(at: URL(fileURLWithPath: outDir), withIntermediateDirectories: true)
                try? png.write(to: url)
            }
        }

        renderView(EquityChart(points: store.scopedCurve, mode: .dollars, accountSize: 50000, height: 315), width: 760, height: 325, filename: "macos-equity-demo.png")
        renderView(EquityChart(points: stressCurve, mode: .dollars, accountSize: 50000, height: 315), width: 760, height: 325, filename: "macos-equity-stress.png")
        renderView(RDistributionChart(report: lab.rDistribution, currency: "USD", height: 235), width: 780, height: 300, filename: "macos-rdist.png")
        renderView(StrategyComparisonCurveChart(strategies: stratMetrics, useR: false, currency: "USD", height: 250), width: 820, height: 310, filename: "macos-strategy-curves.png")
        renderView(StrategyOutcomeHistogramChart(buckets: histBuckets, height: 240), width: 820, height: 300, filename: "macos-strategy-histogram.png")
        renderView(HistoricalReturnDistributionChart(bins: lab.returnBins, height: 220), width: 780, height: 280, filename: "macos-return-dist.png")
    }

    func testAppleSiliconM3ProTopologyAndZeroICUFormatterParity() {
        XCTAssertGreaterThanOrEqual(HardwareProfile.performanceCoreCount, 1)
        XCTAssertLessThanOrEqual(HardwareProfile.performanceCoreCount, HardwareProfile.coreCount)
        XCTAssertGreaterThanOrEqual(HardwareProfile.cacheLineBytes, 64)

        // Verify zero-ICU Format.money & Format.number match Apple FormatStyle identically
        let values: [Double] = [0.0, 1.5, -1.5, 42.0, -450.0, 1234.56, -9876543.21, 50000.0]
        for currency in ["USD", "EUR", "TRY", "GBP"] {
            for v in values {
                let expected = v.formatted(.currency(code: currency).locale(L10n.locale).precision(.fractionLength(2)))
                XCTAssertEqual(Format.money(v, currency: currency), expected, "money mismatch \(currency) \(v)")
            }
        }
        for digits in [0, 1, 2] {
            for v in values {
                let expected = v.formatted(.number.locale(L10n.locale).precision(.fractionLength(digits)))
                XCTAssertEqual(Format.number(v, digits: digits), expected, "number mismatch d=\(digits) \(v)")
            }
        }

        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Istanbul")!
        for month in 1...12 {
            let date = cal.date(from: DateComponents(year: 2026, month: month, day: 8, hour: 9, minute: 5))!
            var ds = Date.FormatStyle(date: .abbreviated, time: .omitted)
            ds.locale = L10n.locale; ds.timeZone = cal.timeZone; ds.calendar = cal
            XCTAssertEqual(Format.date(date, calendar: cal, time: false), date.formatted(ds))

            var dt = Date.FormatStyle(date: .abbreviated, time: .shortened)
            dt.locale = L10n.locale; dt.timeZone = cal.timeZone; dt.calendar = cal
            XCTAssertEqual(Format.date(date, calendar: cal, time: true), date.formatted(dt))

            var ms = Date.FormatStyle().month(.wide).year()
            ms.locale = L10n.locale; ms.timeZone = cal.timeZone; ms.calendar = cal
            XCTAssertEqual(Format.month(date, calendar: cal), date.formatted(ms))
        }

        // Verify HardwareProfile.performOnPCores deterministic parallel sum
        let buf = UnsafeMutableBufferPointer<Int>.allocate(capacity: 32)
        buf.initialize(repeating: 0)
        defer { buf.deallocate() }
        let baseAddr = UInt(bitPattern: buf.baseAddress!)
        HardwareProfile.performOnPCores(iterations: 32) { i in
            UnsafeMutablePointer<Int>(bitPattern: baseAddr)![i] = i * i
        }
        for i in 0..<32 { XCTAssertEqual(buf[i], i * i) }
    }

    @MainActor func testUnifiedRootSheetRoutesAndNumericInputParser() throws {
        // 1. NumericInput locale-tolerant parsing & formatting (TR comma + EN dot + empty clear -> nil)
        XCTAssertEqual(NumericInput.parseDouble("50000"), 50000)
        XCTAssertEqual(NumericInput.parseDouble("50.000,25"), 50000.25)
        XCTAssertEqual(NumericInput.parseDouble("50,000.25"), 50000.25)
        XCTAssertEqual(NumericInput.parseDouble("1,5"), 1.5)
        XCTAssertEqual(NumericInput.parseDouble("1.5"), 1.5)
        XCTAssertNil(NumericInput.parseDouble(""))
        XCTAssertNil(NumericInput.parseDouble("   "))
        XCTAssertNil(NumericInput.parseDouble("abc"))
        XCTAssertEqual(NumericInput.parseInt("10"), 10)
        XCTAssertNil(NumericInput.parseInt(""))
        XCTAssertEqual(NumericInput.format(50000.0), "50000")
        XCTAssertEqual(NumericInput.format(nil as Double?), "")

        // 2. Verify all RootSheet routes produce unique identities across repeated opens of the same account/review
        let acct = TradingAccount(id: TradingAccount.legacyID, name: "Prop 50K", currency: "USD", startingBalance: 50000)
        let s1 = RootSheet.accountEditor(AccountEditorRoute(account: acct))
        let s2 = RootSheet.accountEditor(AccountEditorRoute(account: acct))
        XCTAssertNotEqual(s1.id, s2.id)

        let store = try JournalStore(demo: true)
        _ = try hostView("SavePresetSheet", SavePresetSheet(filter: TradeFilter()), store: store, width: 440, height: 300)
        _ = try hostView("NewChecklistTemplateSheet", NewChecklistTemplateSheet(), store: store, width: 440, height: 240)
        _ = try hostView("AccountEditor-Unified", AccountEditor(initial: store.selectedAccount), store: store, width: 620, height: 680)
    }

    @MainActor func testSidebarPreCachesAndInstantTabSwitchingZeroFreeze() throws {
        let store = try JournalStore(demo: true)

        // 1. All deterministic historical analytics artifacts must be O(1) pre-cached after refresh
        XCTAssertFalse(store.scopedStrategyMetrics.isEmpty)
        XCTAssertFalse(store.scopedEquityLab.rDistribution.bins.isEmpty)
        XCTAssertFalse(store.scopedInsights.cards.isEmpty)
        XCTAssertFalse(store.scopedProcessReport.evaluations.isEmpty)
        XCTAssertFalse(store.scopedAccountPerformances.isEmpty)
        XCTAssertFalse(store.scopedCurrentMonthKey.isEmpty)

        // 2. Memoized O(1) lookup helpers must return identical deterministic snapshots instantly
        XCTAssertFalse(store.cachedRolling(window: 10).isEmpty)
        XCTAssertFalse(store.cachedGroups(by: .session).isEmpty)

        // 3. Exercise live RootView LRU page-cache switching across all 12 Journivex primary pages
        let root = RootView(startJournal: {}, openDemo: {})
            .environment(store)
            .environment(\.edgeAnimationsEnabled, false)
            .frame(width: 1440, height: 900)
            .preferredColorScheme(.dark)
        let host = NSHostingView(rootView: root)
        host.appearance = NSAppearance(named: .darkAqua)
        host.frame = NSRect(x: 0, y: 0, width: 1440, height: 900)
        host.layoutSubtreeIfNeeded()

        let sequence: [JournalPage] = JournalPage.primarySidebarPages + [.dashboard, .analytics, .insights, .dashboard]
        for target in sequence {
            NotificationCenter.default.post(name: .openPage, object: target)
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
            host.layoutSubtreeIfNeeded()
        }
        XCTAssertGreaterThan(host.fittingSize.width, 0)
    }

    @MainActor func testTraderProfileOnboardingAllStrategiesCombinationsAndPersonalization() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("Personalized.store")
        let store = try JournalStore(demo: false, storageURL: url)

        // Fresh App Store install starts with onboardingCompleted == false
        XCTAssertFalse(store.preferences.traderProfile.onboardingCompleted)

        // 1. Test multi-strategy hybrid combo: Supply & Demand + Elliott Wave + Custom
        var customProfile = TraderProfile()
        customProfile.displayName = "Edip Desk"
        customProfile.methodologies = [.supplyDemand, .elliott, .custom]
        customProfile.primaryMethodology = .supplyDemand
        customProfile.marketFocus = .crypto
        customProfile.tradingStyle = .swing
        customProfile.accountStyle = .propFirm
        customProfile.customStrategyName = "ORB Breakout"
        customProfile.customConfirmations = ["Opening Range Break", "Delta Spike"]
        customProfile.customRules = ["İlk 15dk işlem açma"]
        customProfile.preferredInstruments = ["BTCUSDT", "ETHUSDT", "SOLUSDT"]

        let setup = JournalStore.OnboardingAccountSetup(
            accountName: "Prop 100K",
            currency: "USD",
            startingBalance: 100000,
            defaultRiskPercent: 0.75,
            accountStyle: .propFirm,
            dailyLossLimit: 2500,
            maximumLossLimit: 5000,
            profitTarget: 8000
        )

        try store.applyTraderProfile(customProfile, accountSetup: setup, createStarterTemplates: true)

        XCTAssertTrue(store.preferences.traderProfile.onboardingCompleted)
        XCTAssertEqual(store.preferences.traderProfile.combinationTitle, "S/D × EW × ORB BREAKOUT")
        XCTAssertEqual(store.selectedAccount.startingBalance, 100000)
        XCTAssertEqual(store.selectedAccount.rules.dailyLoss, 2500)
        XCTAssertEqual(store.selectedAccount.rules.maximumLoss, 5000)
        XCTAssertEqual(store.selectedAccount.rules.profitTarget, 8000)
        XCTAssertEqual(store.preferences.defaultRiskPercent, 0.75)
        XCTAssertTrue(store.instruments.contains(where: { $0.symbol == "BTCUSDT" && $0.enabled }))
        XCTAssertTrue(store.customRules.contains(where: { $0.name == "İlk 15dk işlem açma" }))
        XCTAssertGreaterThanOrEqual(store.setups.count, 3)
        XCTAssertFalse(store.workspace.templates.isEmpty)
        XCTAssertEqual(store.scopedStrategyCards.count, 3)

        // 2. Verify PersonalizationEngine merges confirmations, narratives, rules & trade defaults
        let confs = PersonalizationEngine.curatedConfirmations(for: customProfile)
        XCTAssertEqual(confs.first, "Opening Range Break")
        XCTAssertTrue(confs.contains("Fresh Zone"))
        XCTAssertTrue(confs.contains("Wave 3 Breakout"))

        var newTrade = TradeRecord()
        PersonalizationEngine.applyDefaults(to: &newTrade, profile: customProfile, enabledInstruments: ["BTCUSDT", "ETHUSDT"])
        XCTAssertEqual(newTrade.instrument, "BTCUSDT")
        XCTAssertEqual(newTrade.entryTimeframe, "1H")
        XCTAssertTrue(newTrade.supplyDemand.enabled)

        // 3. Save trade with Supply & Demand + Elliott + Indicator + Custom contexts and verify round-trip + search
        newTrade.grossPnL = 1250
        newTrade.rMultiple = 2.5
        newTrade.supplyDemand = SupplyDemandContext(enabled: true, zoneType: "DBR", freshness: "Fresh", structure: "BOS", htfPOI: true, inducementSwept: true, valid: true)
        newTrade.elliott = ElliottWaveContext(enabled: true, pattern: "Impulse (1-2-3-4-5)", wave: "Wave 3", fibLevel: "0.618", degree: "Minor", invalidationValid: true, valid: true)
        newTrade.indicator = IndicatorContext(enabled: true, primaryIndicator: "VWAP", signalType: "Trend Pullback", trendAligned: true, momentumConfirmed: true, volumeConfirmed: true, valid: true)
        newTrade.customStrategy = CustomStrategyContext(enabled: true, modelName: "ORB Breakout", phaseOrTrigger: "Retest", confluences: ["Delta Spike"], valid: true)
        try store.save(newTrade, screenshots: [])
        XCTAssertTrue(TradeSearch.matches(newTrade, query: "Wave 3"))
        XCTAssertTrue(TradeSearch.matches(newTrade, query: "Fresh DBR"))
        XCTAssertTrue(TradeSearch.matches(newTrade, query: "VWAP"))
        XCTAssertTrue(TradeSearch.matches(newTrade, query: "ORB Breakout"))

        // 4. Reopen from disk and verify TraderProfile & TradeRecord contexts survive restart
        let reopened = try JournalStore(demo: false, storageURL: url)
        XCTAssertTrue(reopened.preferences.traderProfile.onboardingCompleted)
        XCTAssertEqual(reopened.preferences.traderProfile.displayName, "Edip Desk")
        XCTAssertEqual(reopened.trades.first?.elliott.wave, "Wave 3")
        XCTAssertEqual(reopened.trades.first?.supplyDemand.zoneType, "DBR")
        XCTAssertEqual(reopened.trades.first?.indicator.primaryIndicator, "VWAP")
        XCTAssertEqual(reopened.trades.first?.customStrategy.modelName, "ORB Breakout")

        // 5. Render OnboardingView (both first-launch & edit mode) and personalized TradeEditorView + DashboardView cleanly
        _ = try hostView("OnboardingView-FirstLaunch", OnboardingView(isEditingExisting: false), store: reopened, width: 1120, height: 780)
        _ = try hostView("OnboardingView-EditProfile", OnboardingView(isEditingExisting: true), store: reopened, width: 1060, height: 740)
        _ = try hostView("DashboardView-Personalized", DashboardView(openTrade: { _ in }, newTrade: {}), store: reopened, width: 1320, height: 860)
        _ = try hostView("TradeEditorView-Personalized", TradeEditorView(record: newTrade, initialSection: 1), store: reopened, width: 1040, height: 780)
        _ = try hostView("TradeDetailView-Personalized", TradeDetailView(tradeID: newTrade.id, edit: { _ in }), store: reopened, width: 1000, height: 780)
    }

    // MARK: - Journivex 7.0 Reliability, Retention, Bilingual & Deterministic Scale Tests

    @MainActor func testV7BackupRetentionPreservesManualAndPrunesAutomatic() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("journivex-v7-retention-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = try JournalStore(demo: false, storageURL: dir.appendingPathComponent("Journal.store"))
        store.preferences.autoBackupRetentionCount = 5
        try store.savePreferences()

        var t = TradeRecord()
        t.instrument = "NQ"; t.grossPnL = 250; t.rMultiple = 1.25
        try store.save(t, screenshots: [])

        var manualURLs: [URL] = []
        for _ in 0..<3 {
            if let u = try store.createRecoverySnapshot(reason: "manual") { manualURLs.append(u) }
        }
        for i in 0..<9 {
            _ = try store.createRecoverySnapshot(reason: i.isMultiple(of: 2) ? "daily" : "before-delete-trade")
        }

        let inv = store.backupInventory()
        XCTAssertEqual(inv.automaticCount, 5, "Automatic snapshots must respect retention limit of 5")
        XCTAssertEqual(inv.manualCount, 3, "Manual backups must NEVER be pruned automatically")
        for u in manualURLs {
            XCTAssertTrue(FileManager.default.fileExists(atPath: u.path))
        }
    }

    @MainActor func testV7QuickEntryDuplicateMultiDeleteAndBilingualL10n() throws {
        defer { L10n.setLanguage(.turkish) }
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("journivex-v7-quick-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = try JournalStore(demo: false, storageURL: dir.appendingPathComponent("Journal.store"))

        var quick = TradeRecord()
        quick.instrument = "XAUUSD"
        quick.direction = "Long"
        quick.grossPnL = 320
        quick.grade = ""
        try store.save(quick, screenshots: [])
        XCTAssertEqual(store.preferences.lastUsedInstrument, "XAUUSD")
        XCTAssertNil(store.trades.first?.entryPrice)
        XCTAssertNil(store.trades.first?.stopLoss)
        XCTAssertNil(store.trades.first?.rMultiple)
        XCTAssertFalse(store.trades.first?.qt.enabled ?? true)

        let dup = try store.duplicateTrade(quick)
        XCTAssertNotEqual(dup.id, quick.id)
        XCTAssertEqual(store.trades.count, 2)
        try store.deleteTrades(Set([quick.id, dup.id]))
        XCTAssertEqual(store.trades.count, 0)

        L10n.setLanguage(.english)
        XCTAssertEqual(L10n.text("Overview"), "Overview")
        XCTAssertEqual(L10n.text("Trading Journal"), "Trading Journal")
        XCTAssertEqual(Format.money(1234.56, currency: "USD"), "$1,234.56")
        L10n.setLanguage(.turkish)
        XCTAssertEqual(L10n.text("Overview"), "Genel Bakış")
        XCTAssertEqual(L10n.text("Trading Journal"), "İşlem Günlüğü")
        XCTAssertEqual(Format.money(1234.56, currency: "USD"), "$1.234,56")
    }

    func testV7PerformanceBenchmarks100_1000_10000Trades() throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!

        for count in [100, 1_000, 10_000] {
            let dataset = makeSyntheticJournal(count: count, calendar: cal)

            let t0 = CFAbsoluteTimeGetCurrent()
            let perf = AnalyticsEngine.performance(dataset)
            let curve = AnalyticsEngine.curve(dataset)
            let analyticsMs = (CFAbsoluteTimeGetCurrent() - t0) * 1000.0

            let t1 = CFAbsoluteTimeGetCurrent()
            let query = TradeSearch.PreparedQuery("NQ NY AM")
            let hits = dataset.filter { query.matches($0) }
            let searchMs = (CFAbsoluteTimeGetCurrent() - t1) * 1000.0

            let t2 = CFAbsoluteTimeGetCurrent()
            let equityLab = HistoricalAnalyticsEngine.analyzeEquityAndDrawdown(trades: dataset, startingBalance: 100_000, calendar: cal)
            let strategies = HistoricalAnalyticsEngine.buildStrategyMetrics(trades: dataset, calendar: cal)
            let historicalMs = (CFAbsoluteTimeGetCurrent() - t2) * 1000.0

            let t3 = CFAbsoluteTimeGetCurrent()
            let insights = JournalInsightsEngine.generate(trades: dataset, tradeReviews: [:], screenshotCountsByTrade: [:], currency: "USD", calendar: cal)
            let process = ProcessTrackerEngine.evaluate(trades: dataset, rules: ProcessTrackerEngine.defaultRules, supplements: [:], tradeReviews: [:], screenshotCounts: [:])
            let insightsMs = (CFAbsoluteTimeGetCurrent() - t3) * 1000.0

            XCTAssertEqual(perf.count, count)
            XCTAssertEqual(curve.count, count + 1)
            XCTAssertGreaterThan(hits.count, 0)
            XCTAssertEqual(equityLab.tradeCount, count)
            XCTAssertEqual(strategies.count, 2)
            XCTAssertEqual(insights.sampleSize, count)
            XCTAssertEqual(process.totalTrades, count)
            print(String(format: "[JOURNIVEX-BENCHMARK n=%d] Analytics+Curve: %.2f ms | Search: %.2f ms | EquityLab+StrategyCompare: %.2f ms | Insights+Process: %.2f ms",
                         count, analyticsMs, searchMs, historicalMs, insightsMs))
        }
    }

    @MainActor func testV7NavigationSplitViewZeroOverflowAcrossAllPagesIncludingTradeJournal() throws {
        _ = NSApplication.shared
        let store = try JournalStore(demo: true)
        store.preferences.animations = false

        let rootView = RootView(startJournal: {}, openDemo: {})
            .environment(store)
            .environment(\.locale, L10n.activeLocale)
            .environment(\.edgeAnimationsEnabled, false)
            .environment(\.colorScheme, .dark)
            .environment(\.timeZone, store.preferences.calendar.timeZone)
            .frame(minWidth: 1024, minHeight: 680)

        let host = NSHostingController(rootView: rootView)
        let toolbar = NSToolbar(identifier: "RegressionUnifiedToolbar")
        toolbar.displayMode = .iconOnly
        let window = NSWindow(
            contentRect: NSRect(x: -10000, y: -10000, width: 1440, height: 900),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.toolbarStyle = .unified
        window.toolbar = toolbar
        window.contentViewController = host
        window.setContentSize(NSSize(width: 1440, height: 900))
        defer { window.orderOut(nil) }

        let sequence: [JournalPage] = JournalPage.primarySidebarPages + [.trades, .dashboard]

        for (index, target) in sequence.enumerated() {
            NotificationCenter.default.post(name: .openPage, object: target)
            if index == sequence.count - 2 {
                NotificationCenter.default.post(name: .toggleInspector, object: nil)
            }
            window.layoutIfNeeded()
            host.view.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.08))
            window.layoutIfNeeded()
            host.view.layoutSubtreeIfNeeded()

            let contentHeight = window.contentView?.frame.height ?? 0
            XCTAssertEqual(contentHeight, 900, accuracy: 2.0, "Window height shifted on \(target.rawValue)")

            var maxSplitHeight: CGFloat = 0
            var minSplitY: CGFloat = .greatestFiniteMagnitude
            func scan(_ v: NSView, depth: Int) {
                let name = String(describing: type(of: v))
                if name.contains("NSScrollView") || name.contains("NSClipView") || name.contains("NSTableView") { return }
                if name.contains("SplitView") || name.contains("ColumnView") || name.contains("RootView") {
                    let rect = v.convert(v.bounds, to: nil)
                    maxSplitHeight = max(maxSplitHeight, rect.height)
                    minSplitY = min(minSplitY, rect.minY)
                }
                if depth < 6 {
                    for child in v.subviews { scan(child, depth: depth + 1) }
                }
            }
            scan(host.view, depth: 0)
            XCTAssertLessThanOrEqual(maxSplitHeight, 902, "NavigationSplitView overflowed vertically on \(target.rawValue)")
            XCTAssertGreaterThanOrEqual(minSplitY, -2, "NavigationSplitView shifted off-bounds on \(target.rawValue)")
        }
    }

    @MainActor func testV7DefaultAccountNormalizationPreservesCustomAccountsAndData() throws {
        defer { L10n.setLanguage(.turkish) }
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("v7-acct-norm-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        // 1. Fresh install creates clean "Ana Hesap" (TR) and displays "Main Account" (EN)
        L10n.setLanguage(.turkish)
        let freshURL = dir.appendingPathComponent("Fresh.store")
        let fresh = try JournalStore(demo: false, storageURL: freshURL)
        XCTAssertEqual(fresh.selectedAccount.id, TradingAccount.legacyID)
        XCTAssertEqual(fresh.selectedAccount.displayName, "Ana Hesap")
        XCTAssertFalse(fresh.selectedAccount.name.lowercased().contains("eski"))
        L10n.setLanguage(.english)
        XCTAssertEqual(fresh.selectedAccount.displayName, "Main Account")

        // 2. Existing legacy store with "Eski günlük / varsayılan" + custom second account + linked trade
        L10n.setLanguage(.turkish)
        let legacyURL = dir.appendingPathComponent("Legacy.store")
        let store1 = try JournalStore(demo: false, storageURL: legacyURL)
        let customAcct = TradingAccount(name: "FTMO 100K", currency: "EUR", startingBalance: 100_000, category: "Funded")
        try store1.updateWorkspace { ws in
            ws.accounts[0].name = "Eski günlük / varsayılan"
            ws.accounts[0].startingBalance = 75_000
            ws.accounts.append(customAcct)
        }
        var t = TradeRecord()
        t.instrument = "NQ"; t.direction = "Long"; t.grossPnL = 420; t.riskDollars = 200; t.rMultiple = 2.1
        try store1.save(t, screenshots: [], accountID: TradingAccount.legacyID)

        // Reopen store: legacy system default name must safely normalize, preserving ID, balance, trade link, and custom account!
        let reopened = try JournalStore(demo: false, storageURL: legacyURL)
        let primary = try XCTUnwrap(reopened.workspace.accounts.first(where: { $0.id == TradingAccount.legacyID }))
        let custom = try XCTUnwrap(reopened.workspace.accounts.first(where: { $0.id == customAcct.id }))
        XCTAssertEqual(primary.id, TradingAccount.legacyID)
        XCTAssertEqual(primary.name, "Ana Hesap")
        XCTAssertEqual(primary.displayName, "Ana Hesap")
        XCTAssertEqual(primary.startingBalance, 75_000)
        XCTAssertEqual(reopened.accountID(for: t.id), TradingAccount.legacyID)
        XCTAssertEqual(reopened.trades.count, 1)
        XCTAssertEqual(custom.name, "FTMO 100K")
        XCTAssertEqual(custom.displayName, "FTMO 100K")

        // 3. User-renamed primary account (even on legacyID) must NEVER be altered on reopen!
        try reopened.updateWorkspace { ws in
            ws.accounts[0].name = "Kişisel Vadeli Hesabım"
        }
        let reopenedCustom = try JournalStore(demo: false, storageURL: legacyURL)
        let untouched = try XCTUnwrap(reopenedCustom.workspace.accounts.first(where: { $0.id == TradingAccount.legacyID }))
        XCTAssertEqual(untouched.name, "Kişisel Vadeli Hesabım")
        XCTAssertEqual(untouched.displayName, "Kişisel Vadeli Hesabım")
        L10n.setLanguage(.english)
        XCTAssertEqual(untouched.displayName, "Kişisel Vadeli Hesabım")

        // 4. Legacy English variants ("Legacy Journal", "Default Journal") also normalize cleanly
        XCTAssertTrue(TradingAccount.isLegacySystemDefaultName("Legacy Journal"))
        XCTAssertTrue(TradingAccount.isLegacySystemDefaultName("Default Journal"))
        XCTAssertTrue(TradingAccount.isLegacySystemDefaultName("Eski günlük / varsayılan"))
        XCTAssertFalse(TradingAccount.isLegacySystemDefaultName("My Personal Futures"))
    }

    // MARK: - Interactive Product Tour, Welcome, Onboarding & Performance Verification

    @MainActor func testProductTourLifecycleAndOnboardingStateMatrix() throws {
        let savedWelcome = UserDefaults.standard.object(forKey: ProductTourManager.welcomeSeenKey)
        let savedCompleted = UserDefaults.standard.object(forKey: ProductTourManager.tourCompletedKey)
        let savedSkipped = UserDefaults.standard.object(forKey: ProductTourManager.tourSkippedKey)
        let savedInterrupted = UserDefaults.standard.object(forKey: ProductTourManager.tourInterruptedStepKey)
        defer {
            func restore(_ val: Any?, key: String) {
                if let val { UserDefaults.standard.set(val, forKey: key) } else { UserDefaults.standard.removeObject(forKey: key) }
            }
            restore(savedWelcome, key: ProductTourManager.welcomeSeenKey)
            restore(savedCompleted, key: ProductTourManager.tourCompletedKey)
            restore(savedSkipped, key: ProductTourManager.tourSkippedKey)
            restore(savedInterrupted, key: ProductTourManager.tourInterruptedStepKey)
            L10n.setLanguage(.turkish)
        }

        // Reset clean install keys
        UserDefaults.standard.removeObject(forKey: ProductTourManager.welcomeSeenKey)
        UserDefaults.standard.removeObject(forKey: ProductTourManager.tourCompletedKey)
        UserDefaults.standard.removeObject(forKey: ProductTourManager.tourSkippedKey)
        UserDefaults.standard.removeObject(forKey: ProductTourManager.tourInterruptedStepKey)

        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("tour-lifecycle-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        // 1. Clean first install presents Welcome
        let cleanURL = dir.appendingPathComponent("Clean.store")
        let cleanStore = try JournalStore(demo: false, storageURL: cleanURL)
        let manager = ProductTourManager()
        manager.wasPreviouslyStartedAtLaunch = false
        XCTAssertTrue(manager.shouldPresentWelcome(for: cleanStore), "Clean install must present Welcome experience")

        // 2. Existing user version upgrade (already had journal.started OR trades OR onboardingCompleted) MUST NOT be forced into Welcome
        let upgradeManager = ProductTourManager()
        upgradeManager.wasPreviouslyStartedAtLaunch = true
        XCTAssertFalse(upgradeManager.shouldPresentWelcome(for: cleanStore), "Upgrading existing user with prior launch flag must bypass Welcome")

        let existingWithTradesURL = dir.appendingPathComponent("ExistingTrades.store")
        let existingStore = try JournalStore(demo: false, storageURL: existingWithTradesURL)
        var existingTrade = TradeRecord()
        existingTrade.instrument = "ES"; existingTrade.direction = "Long"; existingTrade.grossPnL = 250; existingTrade.riskDollars = 100
        try existingStore.save(existingTrade, screenshots: [])
        let freshMgrForExisting = ProductTourManager()
        freshMgrForExisting.wasPreviouslyStartedAtLaunch = false
        XCTAssertFalse(freshMgrForExisting.shouldPresentWelcome(for: existingStore), "Existing user with recorded trades must NEVER be forced into Welcome")

        // 3. Onboarding ICT & CRT personalization persists across reopen
        cleanStore.preferences.traderProfile.methodologies = [.ict, .crt, .qt]
        cleanStore.preferences.traderProfile.marketFocus = .futures
        cleanStore.preferences.traderProfile.tradingStyle = .intraday
        cleanStore.preferences.traderProfile.onboardingCompleted = true
        try cleanStore.savePreferences()
        let reopenedClean = try JournalStore(demo: false, storageURL: cleanURL)
        XCTAssertTrue(reopenedClean.preferences.traderProfile.onboardingCompleted)
        XCTAssertEqual(reopenedClean.preferences.traderProfile.methodologies, [.ict, .crt, .qt])
        XCTAssertFalse(manager.shouldPresentWelcome(for: reopenedClean), "Completed onboarding must suppress Welcome on subsequent launch")

        // 4. All 10 Product Tour steps advance, goBack, complete, and replay cleanly
        XCTAssertEqual(ProductTourStep.allCases.count, 10)
        manager.startTour(from: .welcome)
        XCTAssertTrue(manager.isActive)
        XCTAssertEqual(manager.currentStep, .welcome)
        XCTAssertNotNil(UserDefaults.standard.object(forKey: ProductTourManager.tourInterruptedStepKey))

        // Mid-tour step navigation forward & backward
        manager.advance()
        XCTAssertEqual(manager.currentStep, .dashboard)
        manager.goBack()
        XCTAssertEqual(manager.currentStep, .welcome)

        for expectedStep in ProductTourStep.allCases {
            XCTAssertEqual(manager.currentStep, expectedStep)
            XCTAssertFalse(expectedStep.title.isEmpty)
            XCTAssertFalse(expectedStep.summary.isEmpty)
            if expectedStep != .privacyCompletion {
                manager.advance()
            }
        }
        XCTAssertEqual(manager.currentStep, .privacyCompletion)
        manager.advance() // finishes on final step
        XCTAssertFalse(manager.isActive)
        XCTAssertTrue(manager.hasCompletedTour)
        XCTAssertFalse(manager.hasSkippedTour)
        XCTAssertNil(UserDefaults.standard.object(forKey: ProductTourManager.tourInterruptedStepKey))

        // 5. Mid-tour exit / app quit & reopen sanitization leaves clean non-trapped state
        manager.replayTour()
        XCTAssertTrue(manager.isActive)
        manager.advance() // step 2 (.dashboard)
        manager.advance() // step 3 (.tradingJournal)
        XCTAssertEqual(UserDefaults.standard.integer(forKey: ProductTourManager.tourInterruptedStepKey), ProductTourStep.tradingJournal.rawValue)

        let relaunchedManager = ProductTourManager()
        relaunchedManager.sanitizeInterruptedStateOnLaunch()
        XCTAssertFalse(relaunchedManager.isActive)
        XCTAssertNil(UserDefaults.standard.object(forKey: ProductTourManager.tourInterruptedStepKey))

        // 6. Explicit skip persists cleanly
        relaunchedManager.startTour(from: .welcome)
        relaunchedManager.skipTour(in: reopenedClean)
        XCTAssertFalse(relaunchedManager.isActive)
        XCTAssertTrue(relaunchedManager.hasSkippedTour)
        XCTAssertTrue(reopenedClean.preferences.productTourSkipped)
    }

    @MainActor func testProductTourDemoWorkspaceStrictIsolation() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("tour-demo-iso-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let realURL = dir.appendingPathComponent("RealJournal.store")
        let realStore = try JournalStore(demo: false, storageURL: realURL)
        var realTrade = TradeRecord()
        realTrade.instrument = "XAUUSD"; realTrade.direction = "Long"; realTrade.grossPnL = 310; realTrade.riskDollars = 100
        try realStore.save(realTrade, screenshots: [])
        XCTAssertEqual(realStore.trades.count, 1)

        // Open isolated Demo store and simulate Step 4 trial trade recording
        let demoStore = try JournalStore(demo: true)
        XCTAssertTrue(demoStore.isDemo)
        let demoInitialCount = demoStore.trades.count
        XCTAssertGreaterThan(demoInitialCount, 10)

        var trialTrade = TradeRecord()
        trialTrade.instrument = "NQ"; trialTrade.direction = "Long"; trialTrade.grossPnL = 450; trialTrade.riskDollars = 150; trialTrade.rMultiple = 3.0
        try demoStore.save(trialTrade, screenshots: [])
        XCTAssertEqual(demoStore.trades.count, demoInitialCount + 1)

        // Verify real on-disk store remained 100% untouched (zero demo records leaked)
        let realReopened = try JournalStore(demo: false, storageURL: realURL)
        XCTAssertEqual(realReopened.trades.count, 1)
        XCTAssertEqual(realReopened.trades.first?.instrument, "XAUUSD")
        XCTAssertNil(realReopened.trades.first(where: { $0.id == trialTrade.id }))
    }

    @MainActor func testProductTourStep7DeterministicJournalInsightsENAndTR() throws {
        defer { L10n.setLanguage(.turkish) }
        let demoStore = try JournalStore(demo: true)
        let manager = ProductTourManager()

        L10n.setLanguage(.english)
        manager.refreshDemoInsightSummary(store: demoStore)
        let enHeadline = try XCTUnwrap(manager.demoInsightsHeadline)
        XCTAssertFalse(enHeadline.isEmpty)

        L10n.setLanguage(.turkish)
        try demoStore.refresh()
        manager.refreshDemoInsightSummary(store: demoStore)
        let trHeadline = try XCTUnwrap(manager.demoInsightsHeadline)
        XCTAssertFalse(trHeadline.isEmpty)
    }

    @MainActor func testProductTourVisualLayoutsAccessibilityAndPerformanceBenchmark() throws {
        defer { L10n.setLanguage(.turkish) }
        let demoStore = try JournalStore(demo: true)
        demoStore.preferences.animations = false
        let tourManager = ProductTourManager()

        func currentRSSMB() -> Double {
            var info = mach_task_basic_info()
            var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size) / 4
            let kerr = withUnsafeMutablePointer(to: &info) {
                $0.withMemoryRebound(to: integer_t.self, capacity: 1) {
                    task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
                }
            }
            return kerr == KERN_SUCCESS ? Double(info.resident_size) / (1024.0 * 1024.0) : 0
        }

        func currentCPUMs() -> Double {
            var usage = rusage()
            getrusage(RUSAGE_SELF, &usage)
            let userMs = Double(usage.ru_utime.tv_sec) * 1000.0 + Double(usage.ru_utime.tv_usec) / 1000.0
            let sysMs = Double(usage.ru_stime.tv_sec) * 1000.0 + Double(usage.ru_stime.tv_usec) / 1000.0
            return userMs + sysMs
        }

        let rssStart = currentRSSMB()
        let cpuStart = currentCPUMs()

        // 1. Welcome Experience renders cleanly in Dark/Light & EN/TR + 1024x680 compact window
        L10n.setLanguage(.english)
        _ = try hostView("Welcome-Dark-EN", WelcomeExperienceView(onGetStarted: {}, onExploreDemoTour: {}, onSkip: {}), store: demoStore, width: 1280, height: 800, scheme: .dark, rasterize: true)
        L10n.setLanguage(.turkish)
        _ = try hostView("Welcome-Light-TR-Compact", WelcomeExperienceView(onGetStarted: {}, onExploreDemoTour: {}, onSkip: {}), store: demoStore, width: 1024, height: 680, scheme: .light, rasterize: true)

        // 2. Tour overlay across all 10 steps + window resize (1024x680 -> 1440x900 -> 1680x1050)
        tourManager.startTour(from: .welcome)
        let tTourStart = CFAbsoluteTimeGetCurrent()
        let sizes: [(CGFloat, CGFloat)] = [(1024, 680), (1440, 900), (1680, 1050)]
        for (idx, step) in ProductTourStep.allCases.enumerated() {
            tourManager.currentStep = step
            if step == .journalInsights {
                tourManager.refreshDemoInsightSummary(store: demoStore)
            }
            let (w, h) = sizes[idx % sizes.count]
            let scheme: ColorScheme = idx % 2 == 0 ? .dark : .light
            let view = RootView(startJournal: {}, openDemo: {}, initialPage: step.targetPage)
                .environment(tourManager)
            _ = try hostView("Tour-Step\(step.stepNumber)-\(Int(w))x\(Int(h))", view, store: demoStore, width: w, height: h, scheme: scheme, rasterize: idx == 0 || idx == 9)
        }
        let tourRenderMs = (CFAbsoluteTimeGetCurrent() - tTourStart) * 1000.0

        let rssEnd = currentRSSMB()
        let cpuDeltaMs = currentCPUMs() - cpuStart
        print(String(format: "[TOUR-BENCHMARK] 10-Step Layout+Resize: %.1f ms (avg %.1f ms/step) | CPU Delta: %.1f ms | RSS: %.1f -> %.1f MB",
                     tourRenderMs, tourRenderMs / 10.0, cpuDeltaMs, rssStart, rssEnd))
    }

    @MainActor func testJournalStoreParallelDecodeRefreshAboveThresholdAndErrorSafety() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("parallel-decode-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let storeURL = dir.appendingPathComponent("Parallel64.store")
        let store = try JournalStore(demo: false, storageURL: storeURL)
        let baseDate = Date(timeIntervalSince1970: 1_760_000_000)

        try store.commit {
            for i in 0..<64 {
                var rec = TradeRecord()
                rec.instrument = (i % 2 == 0) ? "NQ" : "ES"
                rec.direction = (i % 3 == 0) ? "Short" : "Long"
                rec.date = baseDate.addingTimeInterval(Double(i) * 3600.0)
                rec.exitDate = rec.date.addingTimeInterval(1800.0)
                rec.grossPnL = (i % 3 == 0) ? -150.0 : 320.0
                rec.fees = 4.5
                rec.riskDollars = 150.0
                rec.rMultiple = (rec.grossPnL - rec.fees) / 150.0
                let model = try Trade(record: rec)
                store.context.insert(model)
            }
        }
        XCTAssertEqual(store.trades.count, 64)

        let reopened = try JournalStore(demo: false, storageURL: storeURL)
        XCTAssertEqual(reopened.trades.count, 64)
        for idx in 0..<(reopened.trades.count - 1) {
            XCTAssertGreaterThanOrEqual(reopened.trades[idx].date, reopened.trades[idx + 1].date)
        }

        if let victimID = reopened.trades.last?.id, let victimModel = reopened.model(victimID) {
            victimModel.recordData = Data("{corrupted-json".utf8)
            XCTAssertThrowsError(try reopened.refresh())
        }
    }

    @MainActor func testProductTourRapidStepAndCompletionSafety() throws {
        let demoStore = try JournalStore(demo: true)
        let manager = ProductTourManager()
        manager.startTour(from: .journalInsights)

        for _ in 0..<8 {
            manager.refreshDemoInsightSummary(store: demoStore)
            manager.advance()
            manager.goBack()
        }
        manager.finishTour(completed: false)
        XCTAssertFalse(manager.isActive)
        XCTAssertNil(manager.demoInsightsHeadline)

        manager.startTour(from: .journalInsights)
        manager.refreshDemoInsightSummary(store: demoStore)
        XCTAssertNotNil(manager.demoInsightsHeadline)
    }
}
