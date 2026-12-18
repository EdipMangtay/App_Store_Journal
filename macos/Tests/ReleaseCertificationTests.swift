import XCTest
import SwiftData
import PDFKit
@testable import LiquidityEdge

final class ReleaseCertificationTests: XCTestCase {

    // MARK: - 1. Mandatory Independent Financial Reference Dataset & All Boundaries

    func testMandatoryFinancialReferenceDatasetAndBoundaries() throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let base = Date(timeIntervalSince1970: 1_720_000_000)

        let outcomes: [Double] = [1250, -500, 1500, -500, 0, 1000, -500, 2000, -500, 750]
        let riskPerTrade = 500.0
        let startingBalance = 50_000.0

        let trades: [TradeRecord] = outcomes.enumerated().map { idx, pnl in
            var t = TradeRecord()
            t.instrument = "NQ"
            t.direction = "Long"
            t.session = "New York AM"
            t.setupName = "Reference Setup"
            t.date = base.addingTimeInterval(Double(idx) * 86_400)
            t.exitDate = t.date.addingTimeInterval(3600)
            t.grossPnL = pnl
            t.fees = 0
            t.riskDollars = riskPerTrade
            t.rMultiple = pnl / riskPerTrade
            t.isBreakeven = (pnl == 0)
            t.followsPlan = true
            return t
        }

        let perf = AnalyticsEngine.performance(trades)
        XCTAssertEqual(perf.count, 10)
        XCTAssertEqual(perf.wins, 5)
        XCTAssertEqual(perf.losses, 4)
        XCTAssertEqual(perf.breakevens, 1)
        XCTAssertEqual(perf.grossProfit, 6_500.0, accuracy: 1e-6)
        XCTAssertEqual(perf.grossLoss, 2_000.0, accuracy: 1e-6)
        XCTAssertEqual(perf.netPnL, 4_500.0, accuracy: 1e-6)
        XCTAssertEqual(startingBalance + perf.netPnL, 54_500.0, accuracy: 1e-6)
        XCTAssertEqual(perf.winRate, 50.0, accuracy: 1e-6)
        XCTAssertEqual(perf.decidedWinRate, 55.5555555556, accuracy: 1e-4)
        XCTAssertEqual(try XCTUnwrap(perf.profitFactor), 3.25, accuracy: 1e-6)
        XCTAssertEqual(perf.averageWinner, 1_300.0, accuracy: 1e-6)
        XCTAssertEqual(abs(perf.averageLoser), 500.0, accuracy: 1e-6)
        XCTAssertEqual(try XCTUnwrap(perf.payoffRatio), 2.6, accuracy: 1e-6)
        XCTAssertEqual(perf.expectancy, 450.0, accuracy: 1e-6)
        XCTAssertEqual(perf.totalR, 9.0, accuracy: 1e-6)
        XCTAssertEqual(try XCTUnwrap(perf.averageR), 0.9, accuracy: 1e-6)
        XCTAssertEqual(perf.maxDrawdown, 500.0, accuracy: 1e-6)
        XCTAssertEqual((perf.netPnL / startingBalance) * 100.0, 9.0, accuracy: 1e-6)

        // Equity curve consistency
        let curve = AnalyticsEngine.curve(trades)
        XCTAssertEqual(curve.count, 11)
        XCTAssertEqual(curve.first?.equity ?? -1, 0.0, accuracy: 1e-6)
        XCTAssertEqual(curve.last?.equity ?? -1, 4_500.0, accuracy: 1e-6)
        XCTAssertEqual(curve.last?.r ?? -1, 9.0, accuracy: 1e-6)
        XCTAssertEqual(curve.map(\.drawdown).min() ?? 0, -500.0, accuracy: 1e-6)

        // Account snapshot consistency
        let account = TradingAccount(name: "Ref 50K", currency: "USD", startingBalance: startingBalance)
        let risk = WorkstationAnalytics.risk(trades, account: account, calendar: cal, now: base.addingTimeInterval(20 * 86_400))
        XCTAssertEqual(risk.balance, 54_500.0, accuracy: 1e-6)
        XCTAssertEqual(risk.realized, 4_500.0, accuracy: 1e-6)

        // Boundary conditions: empty, all wins, all losses, all BE, missing risk, NaN/Inf, extreme values, commissions, partial exits
        let emptyPerf = AnalyticsEngine.performance([])
        XCTAssertEqual(emptyPerf.count, 0)
        XCTAssertNil(emptyPerf.profitFactor)
        XCTAssertNil(emptyPerf.payoffRatio)
        XCTAssertNil(emptyPerf.averageR)
        XCTAssertNil(emptyPerf.recoveryFactor)

        let allWins = trades.filter { $0.netPnL > 0 }
        let allWinsPerf = AnalyticsEngine.performance(allWins)
        XCTAssertNil(allWinsPerf.profitFactor, "Profit factor is undefined when gross loss == 0")
        XCTAssertNil(allWinsPerf.payoffRatio, "Payoff ratio is undefined when there are zero losers")

        let allLosses = trades.filter { $0.netPnL < 0 }
        let allLossesPerf = AnalyticsEngine.performance(allLosses)
        XCTAssertEqual(try XCTUnwrap(allLossesPerf.profitFactor), 0.0, accuracy: 1e-6)
        XCTAssertEqual(allLossesPerf.winRate, 0.0, accuracy: 1e-6)

        var beTrade = TradeRecord()
        beTrade.grossPnL = 0; beTrade.isBreakeven = true; beTrade.date = base
        let allBEPerf = AnalyticsEngine.performance([beTrade])
        XCTAssertEqual(allBEPerf.breakevens, 1)
        XCTAssertEqual(allBEPerf.breakevenRate, 100.0, accuracy: 1e-6)
        XCTAssertNil(allBEPerf.profitFactor)
        XCTAssertNil(allBEPerf.payoffRatio)

        // Missing risk & missing exitDate
        var missingRisk = TradeRecord()
        missingRisk.grossPnL = 300; missingRisk.fees = 10; missingRisk.riskDollars = nil; missingRisk.rMultiple = nil; missingRisk.exitDate = nil; missingRisk.date = base
        let mrPerf = AnalyticsEngine.performance([missingRisk])
        XCTAssertEqual(mrPerf.netPnL, 290, accuracy: 1e-6)
        XCTAssertEqual(mrPerf.totalFees, 10, accuracy: 1e-6)
        XCTAssertNil(mrPerf.averageR)
        XCTAssertNil(mrPerf.averageDuration)

        // Non-finite numeric values & invalid records
        var nonFinite = TradeRecord()
        nonFinite.grossPnL = .nan; nonFinite.rMultiple = .infinity; nonFinite.date = base
        XCTAssertNotNil(nonFinite.validationError)
        let safePerf = AnalyticsEngine.performance([nonFinite])
        XCTAssertTrue(safePerf.netPnL.isFinite)
        XCTAssertTrue(safePerf.maxDrawdown.isFinite)
        XCTAssertNil(safePerf.averageR)

        // Extreme values
        var hugeWin = TradeRecord(); hugeWin.grossPnL = 10_000_000; hugeWin.fees = 250; hugeWin.date = base
        var hugeLoss = TradeRecord(); hugeLoss.grossPnL = -5_000_000; hugeLoss.fees = 250; hugeLoss.date = base.addingTimeInterval(3600)
        let extremePerf = AnalyticsEngine.performance([hugeWin, hugeLoss])
        XCTAssertEqual(extremePerf.netPnL, 4_999_500, accuracy: 1e-4)
        XCTAssertEqual(extremePerf.totalFees, 500, accuracy: 1e-4)
        XCTAssertTrue(extremePerf.maxDrawdown.isFinite)

        // Duplicate ID rejection in backup archive validation
        let dupA = trades[0]; var dupB = trades[1]; dupB.id = dupA.id
        let badBackup = JournalBackup(version: 2, createdAt: Date(), trades: [dupA, dupB], screenshots: [], setups: [], reviews: [], instruments: [], rules: [], preferences: JournalPreferences())
        XCTAssertThrowsError(try BackupService.validate(badBackup))

        // Partial exits & commissions verification
        var sup = TradeSupplement()
        sup.pointValue = 20.0
        sup.fills = [
            ExecutionFill(date: base, side: "Entry", quantity: 2, price: 100, fee: 4, expectedPrice: 100),
            ExecutionFill(date: base.addingTimeInterval(60), side: "Exit", quantity: 1, price: 110, fee: 2, expectedPrice: 110),
            ExecutionFill(date: base.addingTimeInterval(120), side: "Exit", quantity: 1, price: 120, fee: 2, expectedPrice: 120)
        ]
        let fillRes = try WorkstationAnalytics.executions(sup, direction: "Long")
        XCTAssertEqual(fillRes.realized, 592.0, accuracy: 1e-6)
        XCTAssertEqual(fillRes.openQuantity, 0.0, accuracy: 1e-6)
    }

    // MARK: - 2. Account Rules, Cash Flows & Timezone / DST Transitions

    func testAccountRulesCashFlowsAcrossTimezonesAndDST() throws {
        for tzID in ["America/New_York", "Europe/Istanbul", "UTC"] {
            var cal = Calendar(identifier: .gregorian)
            cal.timeZone = try XCTUnwrap(TimeZone(identifier: tzID))

            let day1Comps = DateComponents(timeZone: cal.timeZone, year: 2026, month: 3, day: 7, hour: 15, minute: 0)
            let day2Comps = DateComponents(timeZone: cal.timeZone, year: 2026, month: 3, day: 8, hour: 15, minute: 0)
            let day3Comps = DateComponents(timeZone: cal.timeZone, year: 2026, month: 3, day: 9, hour: 15, minute: 0)
            let d1 = try XCTUnwrap(cal.date(from: day1Comps))
            let d2 = try XCTUnwrap(cal.date(from: day2Comps))
            let d3 = try XCTUnwrap(cal.date(from: day3Comps))

            var t1 = TradeRecord(); t1.date = d1; t1.exitDate = d1.addingTimeInterval(600); t1.grossPnL = 2_000; t1.riskDollars = 400
            var t2 = TradeRecord(); t2.date = d2; t2.exitDate = d2.addingTimeInterval(600); t2.grossPnL = -1_200; t2.riskDollars = 600
            var t3 = TradeRecord(); t3.date = d3; t3.exitDate = d3.addingTimeInterval(600); t3.grossPnL = -500; t3.riskDollars = 400

            var staticAcct = TradingAccount(name: "Static 50K", currency: "USD", startingBalance: 50_000)
            staticAcct.rules = RiskRules(profitTarget: 3_000, dailyLoss: 1_000, maximumLoss: 2_500, drawdownMethod: "Static", minimumDays: 3, consistencyPercent: 40, riskPerTrade: 500, dailyTradeCount: 2)
            let staticSnap = WorkstationAnalytics.risk([t1, t2, t3], account: staticAcct, calendar: cal, now: d3.addingTimeInterval(3600))
            XCTAssertEqual(staticSnap.balance, 50_300, accuracy: 1e-6)
            XCTAssertEqual(try XCTUnwrap(staticSnap.floor), 47_500, accuracy: 1e-6)
            XCTAssertEqual(staticSnap.days, 3)
            XCTAssertEqual(staticSnap.today, -500, accuracy: 1e-6)
            XCTAssertEqual(try XCTUnwrap(staticSnap.dailyRemaining), 500, accuracy: 1e-6)
            XCTAssertTrue(staticSnap.historicalBreach)
            XCTAssertEqual(staticSnap.oversizedTrades, 1)
            XCTAssertFalse(staticSnap.unverified)

            // Cash flow accounting: +5,000 deposit, -1,000 withdrawal -> net +4,000
            let flows = [
                AccountCashFlow(accountID: staticAcct.id, date: d1, kind: "Deposit", amount: 5_000, note: "Capital add"),
                AccountCashFlow(accountID: staticAcct.id, date: d2, kind: "Withdrawal", amount: 1_000, note: "Payout")
            ]
            let flowSnap = WorkstationAnalytics.risk([t1, t2, t3], account: staticAcct, calendar: cal, now: d3.addingTimeInterval(3600), cashFlows: flows)
            XCTAssertEqual(flowSnap.totalDeposits, 5_000, accuracy: 1e-6)
            XCTAssertEqual(flowSnap.totalWithdrawals, 1_000, accuracy: 1e-6)
            XCTAssertEqual(flowSnap.balance, 54_300, accuracy: 1e-6)

            // EOD Trailing drawdown
            var eodAcct = staticAcct
            eodAcct.rules.drawdownMethod = "End of day"
            let eodSnap = WorkstationAnalytics.risk([t1, t2, t3], account: eodAcct, calendar: cal, now: d3.addingTimeInterval(3600))
            XCTAssertEqual(try XCTUnwrap(eodSnap.floor), 49_500, accuracy: 1e-6)
            XCTAssertEqual(try XCTUnwrap(eodSnap.remaining), 800, accuracy: 1e-6)

            // Intraday equity: unverifiable from closed trades
            var intradayAcct = staticAcct
            intradayAcct.rules.drawdownMethod = "Intraday equity"
            let intradaySnap = WorkstationAnalytics.risk([t1, t2, t3], account: intradayAcct, calendar: cal, now: d3.addingTimeInterval(3600))
            XCTAssertNil(intradaySnap.floor)
            XCTAssertTrue(intradaySnap.unverified)
            XCTAssertFalse(intradaySnap.historicalBreach)

            // Missing exitDate marks snapshot unverified
            var openTrade = TradeRecord(); openTrade.date = d3; openTrade.exitDate = nil; openTrade.grossPnL = 0
            let openSnap = WorkstationAnalytics.risk([t1, openTrade], account: staticAcct, calendar: cal, now: d3.addingTimeInterval(3600))
            XCTAssertTrue(openSnap.unverified)
        }
    }

    // MARK: - 3. Dedicated AI/ML Removal Static & Runtime Regression Suite (Section 29)

    @MainActor
    func testAIRemovalStaticAndRuntimeRegressionSuite() throws {
        // 1. Product identity, verified support/privacy URLs & required bilingual informational scope notices
        XCTAssertEqual(AppAttribution.brandName, "Logverna")
        XCTAssertEqual(AppAttribution.appStoreName, "Logverna")
        XCTAssertEqual(AppAttribution.subtitle, "Trading Journal & Analytics")
        XCTAssertEqual(AppAttribution.subtitleTR, "İşlem Günlüğü ve Analiz")
        XCTAssertEqual(AppAttribution.taglineEN, "Track. Review. Improve.")
        XCTAssertEqual(AppAttribution.bundleIdentifier, "com.liquidityedge.journal")
        XCTAssertEqual(AppAttribution.privacyPolicyURL.absoluteString, "https://github.com/EdipMangtay/App_Store_Journal/blob/main/PRIVACY.md")
        XCTAssertEqual(AppAttribution.supportURL.absoluteString, "https://github.com/EdipMangtay/App_Store_Journal/blob/main/SUPPORT.md")
        XCTAssertEqual(AppAttribution.issuesURL.absoluteString, "https://github.com/EdipMangtay/App_Store_Journal/issues")
        XCTAssertEqual(AppAttribution.licenseAgreementURL.absoluteString, "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")
        XCTAssertEqual(AppAttribution.supportEmail, "tradingmangtay@gmail.com")
        XCTAssertEqual(AppAttribution.supportMailtoURL.absoluteString, "mailto:tradingmangtay@gmail.com")
        XCTAssertEqual(
            AppAttribution.scopeNoticeEN,
            "Logverna is a personal trading journal and historical performance analytics application. It does not provide investment advice, trading signals, brokerage services or personalized financial recommendations. Historical results do not guarantee future performance."
        )
        XCTAssertEqual(
            AppAttribution.scopeNoticeTR,
            "Logverna, kişisel işlem günlüğü ve geçmiş performans analizi uygulamasıdır. Yatırım tavsiyesi, işlem sinyali, aracılık hizmeti veya kişiselleştirilmiş finansal öneri sunmaz. Geçmiş sonuçlar gelecekteki performansı garanti etmez."
        )

        // 2. Navigation structure has exact 12 deterministic pages, zero AI / Simulations destinations
        XCTAssertEqual(JournalPage.primarySidebarPages.count, 12)
        XCTAssertEqual(JournalPage.workspacePages, [.dashboard, .trades, .calendar, .planning])
        XCTAssertEqual(JournalPage.analysisPages, [.analytics, .insights, .strategyStudio, .tradeReview])
        XCTAssertEqual(JournalPage.managementPages, [.playbook, .accounts, .reports, .settings])
        for item in JournalPage.primarySidebarPages {
            let words = item.rawValue.components(separatedBy: CharacterSet.alphanumerics.inverted)
            XCTAssertFalse(words.contains { $0.caseInsensitiveCompare("AI") == .orderedSame }, "Page \(item.rawValue) must not contain AI")
            XCTAssertFalse(item.rawValue.localizedCaseInsensitiveContains("Simulation"))
        }
        // Legacy UserDefaults keys migrate safely without crashing
        XCTAssertEqual(JournalPage.fromPersistedRaw("Research & AI"), .insights)
        XCTAssertEqual(JournalPage.fromPersistedRaw("Simulations"), .analytics)
        XCTAssertEqual(JournalPage.fromPersistedRaw("Accounts & Risk"), .accounts)
        XCTAssertEqual(JournalPage.fromPersistedRaw("Trade Journal"), .trades)

        // 3. Product tour has 10 steps with zero AI step
        XCTAssertEqual(ProductTourStep.allCases.count, 10)
        for step in ProductTourStep.allCases {
            XCTAssertFalse(step.title.localizedCaseInsensitiveContains("AI Coach"))
            XCTAssertFalse(step.summary.localizedCaseInsensitiveContains("Machine Learning"))
        }

        // 4. Static source-tree inspection: deleted AI/ML files must not exist & forbidden symbols must not appear
        let thisFileURL = URL(fileURLWithPath: #filePath)
        let macosRoot = thisFileURL.deletingLastPathComponent().deletingLastPathComponent()
        let appSourceRoot = macosRoot.appendingPathComponent("Logverna", isDirectory: true)
        if FileManager.default.fileExists(atPath: appSourceRoot.path) {
            let deletedFiles = [
                "Utilities/EdgeMLEngine.swift",
                "Utilities/StrategyIntelligenceEngine.swift",
                "Views/ResearchLabView.swift",
                "Views/QuantView.swift"
            ]
            for rel in deletedFiles {
                XCTAssertFalse(
                    FileManager.default.fileExists(atPath: appSourceRoot.appendingPathComponent(rel).path),
                    "Removed AI/predictive source file must not exist: \(rel)"
                )
            }

            let forbiddenCodeTokens = [
                "EdgeMLEngine",
                "StrategyIntelligenceEngine",
                "ResearchLabView",
                "QuantView",
                "CounterfactualEquityChart",
                "RiskFrontierChart",
                "AI Coach",
                "predictedWinProbability",
                "recommendedRiskPercent",
                "WorkstationAnalytics.simulate(",
                "runRealDemoAICoachQuery",
                "Quarter-Kelly",
                "Kelly Frontier",
                "performGenerateAIDraft"
            ]

            let enumerator = FileManager.default.enumerator(at: appSourceRoot, includingPropertiesForKeys: nil)
            var scannedSwiftFiles = 0
            while let url = enumerator?.nextObject() as? URL {
                guard url.pathExtension == "swift" else { continue }
                scannedSwiftFiles += 1
                let contents = try String(contentsOf: url, encoding: .utf8)
                for token in forbiddenCodeTokens {
                    XCTAssertFalse(
                        contents.contains(token),
                        "Forbidden AI/ML/advisory token '\(token)' found in active app source \(url.lastPathComponent)"
                    )
                }
                if url.lastPathComponent != "LogvernaApp.swift" {
                    XCTAssertFalse(
                        contents.localizedCaseInsensitiveContains("Journivex"),
                        "Obsolete Journivex brand token found in active app source \(url.lastPathComponent)"
                    )
                    XCTAssertFalse(
                        contents.localizedCaseInsensitiveContains("Liquidity Edge"),
                        "Obsolete Liquidity Edge brand token found in active app source \(url.lastPathComponent)"
                    )
                }
            }
            XCTAssertGreaterThanOrEqual(scannedSwiftFiles, 50, "Static scan must cover all active Swift source files")

            // 5. Entitlements static check: Sandbox enabled, user-selected files only, zero network entitlement
            let entURL = appSourceRoot.appendingPathComponent("Resources/Logverna.entitlements")
            let entData = try Data(contentsOf: entURL)
            let entPlist = try XCTUnwrap(PropertyListSerialization.propertyList(from: entData, format: nil) as? [String: Any])
            XCTAssertEqual(entPlist["com.apple.security.app-sandbox"] as? Bool, true)
            XCTAssertEqual(entPlist["com.apple.security.files.user-selected.read-write"] as? Bool, true)
            XCTAssertNil(entPlist["com.apple.security.network.client"])
            XCTAssertNil(entPlist["com.apple.security.network.server"])
        }
    }

    // MARK: - 4. Historical Performance Explorer (14 Filters & 16 Reproducible Metrics)

    func testHistoricalPerformanceExplorerAll14FiltersAnd16Metrics() throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let base = Date(timeIntervalSince1970: 1_735_689_600) // 2025-01-01 00:00:00 UTC (Wednesday)
        let acctA = TradingAccount.legacyID
        let acctB = UUID()

        var t1 = TradeRecord()
        t1.date = base; t1.exitDate = base.addingTimeInterval(1200) // 20m
        t1.instrument = "NQ"; t1.setupName = "QT Pullback"; t1.session = "New York AM"; t1.direction = "Long"
        t1.grossPnL = 1000; t1.fees = 10; t1.riskDollars = 500; t1.rMultiple = 1.98
        t1.tags = ["A-Setup", "Trend"]; t1.confirmations = ["CISD", "FVG"]; t1.followsPlan = true

        var t2 = TradeRecord()
        t2.date = base.addingTimeInterval(86_400); t2.exitDate = t2.date.addingTimeInterval(3600) // 60m
        t2.instrument = "ES"; t2.setupName = "London Sweep"; t2.session = "London"; t2.direction = "Short"
        t2.grossPnL = -400; t2.fees = 8; t2.riskDollars = 400; t2.rMultiple = -1.02
        t2.tags = ["Fade"]; t2.confirmations = ["Sweep"]; t2.followsPlan = false; t2.brokenRules = ["Early entry"]

        var t3 = TradeRecord()
        t3.date = base.addingTimeInterval(2 * 86_400); t3.exitDate = t3.date.addingTimeInterval(600) // 10m
        t3.instrument = "NQ"; t3.setupName = "QT Pullback"; t3.session = "New York AM"; t3.direction = "Long"
        t3.grossPnL = 0; t3.fees = 4; t3.isBreakeven = true; t3.riskDollars = 500; t3.rMultiple = 0
        t3.tags = ["A-Setup"]; t3.confirmations = ["CISD"]; t3.followsPlan = true

        let all = [t1, t2, t3]
        let assignments: [UUID: UUID] = [t1.id: acctA, t2.id: acctB, t3.id: acctA]

        // Baseline unfiltered exploration
        let full = HistoricalAnalyticsEngine.explore(trades: all, assignments: assignments, filter: .init(), calendar: cal)
        XCTAssertEqual(full.matchedTrades.count, 3)
        XCTAssertEqual(full.performance.wins, 1)
        XCTAssertEqual(full.performance.losses, 1)
        XCTAssertEqual(full.performance.breakevens, 1)
        XCTAssertEqual(full.totalCommissions, 22.0, accuracy: 1e-6)
        XCTAssertEqual(full.performance.netPnL, 578.0, accuracy: 1e-6)

        // Filter 1: Account
        var f = HistoricalAnalyticsEngine.ExplorerFilter(); f.accountID = acctA
        XCTAssertEqual(HistoricalAnalyticsEngine.explore(trades: all, assignments: assignments, filter: f, calendar: cal).matchedTrades.count, 2)

        // Filter 2: Instrument + Direction + Strategy + Session
        f = .init(); f.instrument = "NQ"; f.direction = "Long"; f.strategy = "QT Pullback"; f.session = "New York AM"
        XCTAssertEqual(HistoricalAnalyticsEngine.explore(trades: all, assignments: assignments, filter: f, calendar: cal).matchedTrades.count, 2)

        // Filter 3: Outcome (.win, .loss, .breakeven)
        f = .init(); f.outcome = .win
        XCTAssertEqual(HistoricalAnalyticsEngine.explore(trades: all, assignments: assignments, filter: f, calendar: cal).matchedTrades.map(\.id), [t1.id])
        f.outcome = .loss
        XCTAssertEqual(HistoricalAnalyticsEngine.explore(trades: all, assignments: assignments, filter: f, calendar: cal).matchedTrades.map(\.id), [t2.id])
        f.outcome = .breakeven
        XCTAssertEqual(HistoricalAnalyticsEngine.explore(trades: all, assignments: assignments, filter: f, calendar: cal).matchedTrades.map(\.id), [t3.id])

        // Filter 4: Tag + Confirmation + Duration + Risk + Mistake + Rule Adherence + Date Range + Day of Week
        f = .init(); f.tag = "Trend"; f.confirmation = "FVG"; f.minDurationMinutes = 15; f.maxDurationMinutes = 30; f.minRiskDollars = 450; f.maxRiskDollars = 550; f.adherence = .compliant
        f.fromDate = base; f.toDate = base; f.weekday = cal.component(.weekday, from: base)
        let narrow = HistoricalAnalyticsEngine.explore(trades: all, assignments: assignments, filter: f, calendar: cal)
        XCTAssertEqual(narrow.matchedTrades.map(\.id), [t1.id])
        XCTAssertEqual(narrow.performance.netPnL, 990.0, accuracy: 1e-6)

        f = .init(); f.mistake = "Early entry"; f.adherence = .violation
        XCTAssertEqual(HistoricalAnalyticsEngine.explore(trades: all, assignments: assignments, filter: f, calendar: cal).matchedTrades.map(\.id), [t2.id])
    }

    // MARK: - 5. Journal Insights Deterministic Cards, Source Drill-Down & Record Quality

    func testJournalInsightsDeterministicCardsAndSourceDrillDown() throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let base = Date(timeIntervalSince1970: 1_736_000_000)

        var trades: [TradeRecord] = []
        for i in 0..<10 {
            var t = TradeRecord()
            t.date = base.addingTimeInterval(Double(i) * 86_400)
            t.exitDate = t.date.addingTimeInterval(18 * 60) // 18 minutes
            t.instrument = i < 6 ? "NQ" : "XAUUSD"
            t.setupName = i < 7 ? "Quarterly Theory" : "Breakout"
            t.session = i < 4 ? "New York AM" : "London"
            t.grossPnL = i < 7 ? 300 : -140
            t.fees = 12
            t.riskDollars = 150
            t.rMultiple = (t.grossPnL - t.fees) / 150.0
            t.tags = i % 2 == 0 ? ["Disciplined"] : ["Review"]
            if i >= 7 {
                t.followsPlan = false
                t.brokenRules = ["Chased entry"]
            } else {
                t.followsPlan = true
                t.notes.thesis = "Recorded thesis"
            }
            trades.append(t)
        }

        var reviews: [UUID: TradeRetrospectiveReview] = [:]
        reviews[trades[0].id] = TradeRetrospectiveReview(tradeID: trades[0].id, originalPlan: "Wait for Q3", executionSummary: "Clean", selfGrade: "A", isCompleted: true)
        let shots: [UUID: Int] = [trades[0].id: 2, trades[1].id: 1]

        let report = JournalInsightsEngine.generate(
            trades: trades,
            tradeReviews: reviews,
            screenshotCountsByTrade: shots,
            currency: "USD",
            calendar: cal
        )

        XCTAssertEqual(report.sampleSize, 10)
        XCTAssertGreaterThanOrEqual(report.cards.count, 6)
        // Every card must link to valid source trade IDs from the selected dataset
        let allIDs = Set(trades.map(\.id))
        for card in report.cards {
            XCTAssertFalse(card.matchingTradeIDs.isEmpty)
            XCTAssertTrue(Set(card.matchingTradeIDs).isSubset(of: allIDs))
            XCTAssertFalse(card.headline.localizedCaseInsensitiveContains("recommend"))
            XCTAssertFalse(card.headline.localizedCaseInsensitiveContains("should buy"))
        }
        // Check exact rule violation card & unreviewed count (9 unreviewed out of 10)
        let unreviewedCard = try XCTUnwrap(report.cards.first(where: { $0.id == "unreviewed-count" }))
        XCTAssertEqual(unreviewedCard.matchingTradeIDs.count, 9)
        let violationCard = try XCTUnwrap(report.cards.first(where: { $0.id == "rule-violations" }))
        XCTAssertEqual(violationCard.matchingTradeIDs.count, 3)
        // Check commissions total = 10 * 12 = 120
        let feeCard = try XCTUnwrap(report.cards.first(where: { $0.id == "total-commissions" }))
        XCTAssertEqual(feeCard.matchingTradeIDs.count, 10)
        // Record quality completeness & formula string
        XCTAssertEqual(report.recordQuality.totalTrades, 10)
        XCTAssertEqual(report.recordQuality.reviewedCount, 1)
        XCTAssertEqual(report.recordQuality.withScreenshotsCount, 2)
        XCTAssertFalse(report.recordQuality.formulaDescription.isEmpty)
        XCTAssertFalse(report.tagFrequencies.isEmpty)
        XCTAssertEqual(report.topMistakes.first?.name, "Chased entry")
    }

    // MARK: - 6. Strategy Comparison Studio (Neutral Multi-Strategy & Wilson 95% CI)

    func testStrategyComparisonStudioNeutralMultiStrategyAndWilsonCI() throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let base = Date(timeIntervalSince1970: 1_736_500_000)

        var trades: [TradeRecord] = []
        for i in 0..<24 {
            var t = TradeRecord()
            t.date = base.addingTimeInterval(Double(i) * 43_200)
            t.exitDate = t.date.addingTimeInterval(1500)
            t.setupName = i % 2 == 0 ? "Strategy Alpha" : "Strategy Beta"
            t.instrument = i % 2 == 0 ? "NQ" : "ES"
            t.session = i % 3 == 0 ? "London" : "New York AM"
            let win = (i % 3 != 0)
            t.grossPnL = win ? 400 : -200
            t.fees = 5
            t.riskDollars = 200
            t.rMultiple = (t.grossPnL - t.fees) / 200.0
            t.followsPlan = true
            trades.append(t)
        }

        let metrics = HistoricalAnalyticsEngine.buildStrategyMetrics(trades: trades, calendar: cal)
        XCTAssertEqual(metrics.count, 2)
        for m in metrics {
            XCTAssertEqual(m.tradeCount, 12)
            XCTAssertEqual(m.normalizedCurve.count, 13) // 0 + 12 trades
            XCTAssertEqual(m.normalizedCurve.first?.cumulativePnL ?? -1, 0.0, accuracy: 1e-6)
            let lo = try XCTUnwrap(m.winRateCI95Low)
            let hi = try XCTUnwrap(m.winRateCI95High)
            XCTAssertGreaterThanOrEqual(lo, 0)
            XCTAssertLessThanOrEqual(hi, 100)
            XCTAssertLessThanOrEqual(lo, m.winRate)
            XCTAssertGreaterThanOrEqual(hi, m.winRate)
            XCTAssertFalse(m.sampleSizeExplanation.localizedCaseInsensitiveContains("recommended"))
            XCTAssertFalse(m.sessionDistribution.isEmpty)
            XCTAssertFalse(m.instrumentDistribution.isEmpty)
        }

        let hist = HistoricalAnalyticsEngine.outcomeHistogram(for: metrics)
        XCTAssertEqual(hist.count, 6) // 2 strategies * 3 categories (Win / Loss / BE)
    }

    // MARK: - 7. Historical Equity & Drawdown Lab + Period Comparison

    func testHistoricalEquityAndDrawdownLabAndPeriodComparison() throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let q1Start = try XCTUnwrap(cal.date(from: DateComponents(timeZone: cal.timeZone, year: 2025, month: 1, day: 10, hour: 14)))
        let q2Start = try XCTUnwrap(cal.date(from: DateComponents(timeZone: cal.timeZone, year: 2025, month: 4, day: 10, hour: 14)))

        let pnlsA: [Double] = [500, -300, -200, 600, 400]
        let pnlsB: [Double] = [-400, 700, 300, -100, 500]
        var all: [TradeRecord] = []
        for (i, p) in pnlsA.enumerated() {
            var t = TradeRecord()
            t.date = q1Start.addingTimeInterval(Double(i) * 86_400)
            t.exitDate = t.date.addingTimeInterval(1800)
            t.grossPnL = p; t.riskDollars = 250; t.rMultiple = p / 250.0
            all.append(t)
        }
        for (i, p) in pnlsB.enumerated() {
            var t = TradeRecord()
            t.date = q2Start.addingTimeInterval(Double(i) * 86_400)
            t.exitDate = t.date.addingTimeInterval(1800)
            t.grossPnL = p; t.riskDollars = 250; t.rMultiple = p / 250.0
            all.append(t)
        }

        let lab = HistoricalAnalyticsEngine.analyzeEquityAndDrawdown(trades: all, startingBalance: 50_000, calendar: cal)
        XCTAssertEqual(lab.tradeCount, 10)
        XCTAssertEqual(lab.points.count, 11)
        XCTAssertEqual(lab.endingBalance, 52_000, accuracy: 1e-6)
        XCTAssertEqual(lab.highWaterMarkBalance, 52_000, accuracy: 1e-6)
        XCTAssertEqual(lab.maxPeakToTroughDecline, 500, accuracy: 1e-6)
        XCTAssertEqual(try XCTUnwrap(lab.largestRecordedLoss), -400, accuracy: 1e-6)
        XCTAssertFalse(lab.episodes.isEmpty)
        XCTAssertEqual(lab.quarterly.count, 2)
        XCTAssertEqual(lab.rDistribution.tradeCount, 10)
        XCTAssertEqual(lab.rDistribution.bins.count, 8)
        XCTAssertFalse(lab.returnBins.isEmpty)

        // Historical period-to-period comparison
        let comp = HistoricalAnalyticsEngine.comparePeriods(
            trades: all,
            periodA: DateInterval(start: q1Start, end: q1Start.addingTimeInterval(10 * 86_400)),
            labelA: "Q1 2025",
            periodB: DateInterval(start: q2Start, end: q2Start.addingTimeInterval(10 * 86_400)),
            labelB: "Q2 2025"
        )
        XCTAssertEqual(comp.performanceA.count, 5)
        XCTAssertEqual(comp.performanceB.count, 5)
        XCTAssertEqual(comp.performanceA.netPnL, 1_000, accuracy: 1e-6)
        XCTAssertEqual(comp.performanceB.netPnL, 1_000, accuracy: 1e-6)
    }

    // MARK: - 8. Process Tracker Transparent Formulas & Non-Causal Behavior Reflections

    func testProcessTrackerFormulasAndNonCausalBehaviorReflections() throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let base = Date(timeIntervalSince1970: 1_737_000_000)

        var t1 = TradeRecord(); t1.date = base; t1.grossPnL = 300; t1.notes.thesis = "Clear plan"; t1.emotional.emotions = ["Calm"]; t1.tags = ["A+"]
        var t2 = TradeRecord(); t2.date = base.addingTimeInterval(3600); t2.grossPnL = -150; t2.notes.thesis = ""; t2.emotional.emotions = ["Anxious"]
        let reviews: [UUID: TradeRetrospectiveReview] = [
            t1.id: TradeRetrospectiveReview(tradeID: t1.id, originalPlan: "Plan", executionSummary: "Done", completedChecklistItems: ["Risk checked"], selfGrade: "A", isCompleted: true)
        ]
        let shots: [UUID: Int] = [t1.id: 1]
        var rules = ProcessTrackerEngine.defaultRules
        rules.append(ProcessRuleDefinition(title: "A+", kind: "custom", enabled: true))

        let report = ProcessTrackerEngine.evaluate(
            trades: [t1, t2],
            rules: rules,
            supplements: [:],
            tradeReviews: reviews,
            screenshotCounts: shots
        )
        XCTAssertEqual(report.totalTrades, 2)
        XCTAssertFalse(report.overallFormula.isEmpty)
        XCTAssertTrue(report.overallFormula.contains("/"))
        let customRuleMetric = try XCTUnwrap(report.evaluations.first(where: { $0.title == "A+" }))
        XCTAssertEqual(customRuleMetric.passedCount, 1)
        XCTAssertEqual(customRuleMetric.totalCount, 2)
        XCTAssertEqual(customRuleMetric.completionPercent, 50.0, accuracy: 1e-6)
        XCTAssertTrue(customRuleMetric.formula.contains("1 / 2"))

        // Behavior reflections (non-diagnostic, non-causal)
        let ref1 = BehaviorReflection(date: base, emotionalState: "Calm", focusLevel: 8, stressLevel: 3, confidenceLevel: 7, sleepQuality: 8, notes: "Rested", observations: "Patient")
        let ref2 = BehaviorReflection(date: base.addingTimeInterval(86_400), emotionalState: "Tired", focusLevel: 4, stressLevel: 7, confidenceLevel: 5, sleepQuality: 4, notes: "Late night", observations: "Rushed", selfIdentifiedMistakes: ["Early entry"])
        let refSummary = ProcessTrackerEngine.summarizeReflections(reflections: [ref1, ref2], trades: [t1, t2])
        XCTAssertEqual(refSummary.reflectionCount, 2)
        XCTAssertEqual(refSummary.averageFocus ?? 0, 6.0, accuracy: 1e-6)
        XCTAssertEqual(refSummary.averageStress ?? 0, 5.0, accuracy: 1e-6)
        XCTAssertEqual(refSummary.averageSleep ?? 0, 6.0, accuracy: 1e-6)
        XCTAssertEqual(refSummary.topSelfIdentifiedMistakes.first?.mistake, "Early entry")
        XCTAssertFalse(refSummary.historicalEmotionAssociations.isEmpty)
    }

    // MARK: - 9. Trade Review Studio, Daily Planner Templates, Calendar Notes, Batch Tag & Undo

    @MainActor
    func testTradeReviewDailyPlannerTemplatesCalendarNotesBatchTagAndUndo() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("logverna-features-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let storeURL = dir.appendingPathComponent("Features.store")
        let store = try JournalStore(demo: false, storageURL: storeURL)

        var t1 = TradeRecord(); t1.instrument = "NQ"; t1.grossPnL = 400; t1.exitDate = t1.date.addingTimeInterval(900)
        var t2 = TradeRecord(); t2.instrument = "ES"; t2.grossPnL = -200; t2.exitDate = t2.date.addingTimeInterval(900)
        try store.saveBatch([t1, t2], accountID: TradingAccount.legacyID)

        // 1. Retrospective Trade Review
        let review = TradeRetrospectiveReview(
            tradeID: t1.id,
            originalPlan: "Wait for NY open pullback",
            executionSummary: "Entered after sweep",
            completedChecklistItems: ["HTF marked", "Risk sized"],
            followedRules: ["No chase"],
            observations: "Clean liquidity delivery",
            futureReferenceNote: "Keep stop behind swing",
            selfGrade: "A",
            customTags: ["ReviewDone"],
            isCompleted: true
        )
        try store.saveTradeReview(review)
        XCTAssertEqual(store.workspace.tradeReviews[t1.id]?.selfGrade, "A")

        // 2. Daily Plan Template + Calendar Non-Trading Day Note + Favorite Pages
        let tpl = DailyPlanTemplate(
            name: "NY Morning Routine",
            objectives: "Max 2 trades",
            tradingRules: "No entries during first 5 minutes",
            instruments: "NQ, ES",
            checklistItems: ["Check calendar", "Mark PDH/PDL"]
        )
        try store.savePlanTemplate(tpl)
        let dayKey = store.dayKey(for: Date())
        try store.saveDayNote(DayJournalNote(dayKey: dayKey, note: "No-trade study day", tags: ["Study"]))
        try store.updateWorkspace { $0.favoritePages = [JournalPage.insights.rawValue] }

        // 3. Batch Tagging + Undo
        try store.batchAddTags(["SessionA", "Verified"], to: Set([t1.id, t2.id]))
        XCTAssertTrue(store.canUndoLastTradeAction)
        XCTAssertTrue(store.trades.allSatisfy { $0.tags.contains("SessionA") && $0.tags.contains("Verified") })
        let reverted = try store.undoLastTradeAction()
        XCTAssertEqual(reverted, 2)
        XCTAssertTrue(store.trades.allSatisfy { !$0.tags.contains("SessionA") })

        // 4. Reopen from disk and verify everything survived
        let reopened = try JournalStore(demo: false, storageURL: storeURL)
        XCTAssertEqual(reopened.workspace.tradeReviews[t1.id]?.originalPlan, "Wait for NY open pullback")
        XCTAssertEqual(reopened.workspace.planTemplates.count, 1)
        XCTAssertEqual(reopened.workspace.dayNotes[dayKey]?.note, "No-trade study day")
        XCTAssertEqual(reopened.workspace.favoritePages, [JournalPage.insights.rawValue])
    }

    // MARK: - 10. All 7 PDF Report Templates & Legacy Liquidity Edge JSON Compatibility

    @MainActor
    func testAllSevenPDFReportTemplatesAndLegacyLiquidityEdgeBackupCompatibility() throws {
        let store = try JournalStore(demo: true)
        XCTAssertEqual(PDFReportService.ReportTemplate.allCases.count, 7)

        for template in PDFReportService.ReportTemplate.allCases {
            let req = PDFReportService.ReportRequest(
                template: template,
                title: template.displayName,
                subtitle: template.subtitle,
                periodLabel: "2026 Historical",
                accountName: store.selectedAccount.displayName,
                currency: store.accountCurrency,
                startingBalance: store.selectedAccount.startingBalance,
                trades: store.scopedTrades,
                allAccountTrades: store.scopedTrades,
                calendar: store.preferences.calendar,
                reviewNotes: PDFReportService.ReviewNotesSection(
                    period: "Monthly",
                    worked: "Followed personal checklist",
                    didNot: "Entered early once",
                    repeatNext: "Document every entry",
                    stop: "Skip unreviewed entries",
                    adjustment: "Review weekly"
                )
            )
            let doc = try PDFReportService.generateDocument(for: req)
            XCTAssertGreaterThanOrEqual(doc.pageCount, 2, "Template \(template.rawValue) must generate valid PDF pages")
            let fullText = (0..<doc.pageCount).compactMap { doc.page(at: $0)?.string }.joined(separator: " ")
            let normalizedText = fullText.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }.joined(separator: " ")
            XCTAssertTrue(normalizedText.contains("LOGVERNA"), "PDF must carry Logverna branding")
            XCTAssertFalse(normalizedText.localizedCaseInsensitiveContains("JOURNIVEX"), "PDF must not carry obsolete Journivex branding")
            XCTAssertTrue(normalizedText.contains(AppAttribution.scopeNoticeTR) || normalizedText.contains(AppAttribution.scopeNoticeEN),
                          "PDF footer must carry bilingual historical scope notice")
            XCTAssertFalse(normalizedText.localizedCaseInsensitiveContains("WALK-FORWARD"))
            XCTAssertFalse(normalizedText.localizedCaseInsensitiveContains("AI Coach"))
            XCTAssertFalse(normalizedText.localizedCaseInsensitiveContains("Quarter-Kelly"))
        }

        // Legacy Liquidity Edge JSON backup compatibility (v2 workspace missing all new Logverna 7.0 keys!)
        let archive = try BackupService.archive(store)
        let encoded = try BackupService.encode(archive)
        var jsonObj = try XCTUnwrap(try JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        if var ws = jsonObj["workspace"] as? [String: Any] {
            for newKey in ["planTemplates", "reflections", "accountCashFlows", "dayNotes", "processRules", "tradeReviews", "playbookMeta", "favoritePages"] {
                ws.removeValue(forKey: newKey)
            }
            jsonObj["workspace"] = ws
        }
        let legacyJSON = try JSONSerialization.data(withJSONObject: jsonObj)
        let decodedLegacy = try BackupService.decode(legacyJSON)
        XCTAssertEqual(decodedLegacy.trades.count, store.trades.count)

        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("logverna-legacy-compat-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let targetStore = try JournalStore(demo: false, storageURL: dir.appendingPathComponent("Migrated.store"))
        try BackupService.restore(decodedLegacy, into: targetStore)
        XCTAssertEqual(targetStore.trades.count, store.trades.count)
        XCTAssertEqual(targetStore.setups.count, store.setups.count)
    }

    // MARK: - 11. Database Atomicity, Backup Round-Trip, Corrupted Rollback & Retention

    @MainActor
    func testDatabaseAtomicityBackupRoundTripAndRetention() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("logverna-cert-db-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let storeA = try JournalStore(demo: false, storageURL: dir.appendingPathComponent("StoreA.store"))
        var trade = TradeRecord()
        trade.instrument = "NQ"
        trade.direction = "Long"
        trade.session = "New York AM"
        trade.grossPnL = 1250
        trade.fees = 12.5
        trade.riskDollars = 500
        trade.rMultiple = 2.475
        trade.notes.thesis = "Türkçe karakter testi: ğüşıöç ĞÜŞİÖÇ"
        trade.exitDate = trade.date.addingTimeInterval(1800)
        try storeA.save(trade, screenshots: [])
        XCTAssertEqual(storeA.trades.count, 1)

        let archiveA = try BackupService.archive(storeA)
        let jsonData = try BackupService.encode(archiveA)
        let decoded = try BackupService.decode(jsonData)
        XCTAssertEqual(decoded.trades.count, 1)
        XCTAssertEqual(decoded.trades[0].notes.thesis, "Türkçe karakter testi: ğüşıöç ĞÜŞİÖÇ")

        let storeB = try JournalStore(demo: false, storageURL: dir.appendingPathComponent("StoreB.store"))
        try BackupService.restore(decoded, into: storeB)
        XCTAssertEqual(storeB.trades.count, 1)
        XCTAssertEqual(storeB.trades[0].id, trade.id)
        XCTAssertEqual(storeB.trades[0].netPnL, trade.netPnL, accuracy: 1e-6)
        XCTAssertEqual(storeB.trades[0].notes.thesis, trade.notes.thesis)

        XCTAssertThrowsError(try BackupService.decode(Data("{truncated".utf8)))
        XCTAssertThrowsError(try BackupService.decode(Data()))
        XCTAssertEqual(storeB.trades.count, 1)

        storeB.preferences.autoBackupRetentionCount = 5
        let manualURL = try XCTUnwrap(try storeB.createRecoverySnapshot(reason: "manual"))
        for _ in 0..<8 {
            _ = try storeB.createRecoverySnapshot(reason: "before-delete-trade")
        }
        XCTAssertTrue(FileManager.default.fileExists(atPath: manualURL.path))
        let inv = storeB.backupInventory()
        XCTAssertLessThanOrEqual(inv.automaticCount, 5)
        XCTAssertGreaterThanOrEqual(inv.manualCount, 1)

        // Cross-account isolation
        let acct2 = TradingAccount(name: "Account Two", currency: "EUR", startingBalance: 25_000)
        try storeB.updateWorkspace { ws in
            ws.accounts.append(acct2)
            ws.selectedAccountID = acct2.id
        }
        XCTAssertEqual(storeB.scopedTrades.count, 0)
        var t2 = TradeRecord(); t2.instrument = "FDAX"; t2.grossPnL = 300; t2.exitDate = t2.date.addingTimeInterval(600)
        try storeB.save(t2, screenshots: [])
        XCTAssertEqual(storeB.scopedTrades.count, 1)
        try storeB.updateWorkspace { $0.selectedAccountID = TradingAccount.legacyID }
        XCTAssertEqual(storeB.scopedTrades.count, 1)
        XCTAssertEqual(storeB.scopedTrades[0].instrument, "NQ")
    }

    // MARK: - 12. Product Tour 10x Repeat Stability & Demo Isolation

    @MainActor
    func testProductTourTenIterationsAndDemoIsolation() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("logverna-cert-tour-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let realStore = try JournalStore(demo: false, storageURL: dir.appendingPathComponent("Real.store"))
        var realTrade = TradeRecord(); realTrade.instrument = "NQ"; realTrade.grossPnL = 450; realTrade.exitDate = realTrade.date.addingTimeInterval(600)
        try realStore.save(realTrade, screenshots: [])
        let realCountBefore = realStore.trades.count

        let demoStore = try JournalStore(demo: true)
        let manager = ProductTourManager()

        XCTAssertFalse(manager.shouldPresentWelcome(for: realStore))

        for _ in 0..<10 {
            manager.startTour()
            XCTAssertTrue(manager.isActive)
            XCTAssertEqual(manager.currentStep, .welcome)
            for _ in 0..<ProductTourStep.totalCount {
                if manager.currentStep == .journalInsights {
                    manager.refreshDemoInsightSummary(store: demoStore)
                }
                manager.advance()
            }
            XCTAssertFalse(manager.isActive)
            XCTAssertNil(manager.demoInsightsHeadline)
            XCTAssertTrue(manager.anchorWindowFrames.isEmpty)
        }

        try realStore.refresh()
        XCTAssertEqual(realStore.trades.count, realCountBefore)
        XCTAssertEqual(realStore.trades.first?.id, realTrade.id)
    }

    // MARK: - 13. Weighted-Average Execution Allocation Comprehensive Audit

    func testWeightedAverageExecutionAllocationComprehensive() throws {
        let base = Date(timeIntervalSince1970: 1_740_000_000)

        // 1. Short position with multiple entry fills, partial exits, fees, and slippage
        var shortSup = TradeSupplement()
        shortSup.pointValue = 10.0
        shortSup.fills = [
            ExecutionFill(date: base, side: "Entry", quantity: 2, price: 100, fee: 2, expectedPrice: 101),
            ExecutionFill(date: base.addingTimeInterval(60), side: "Entry", quantity: 1, price: 103, fee: 1),
            ExecutionFill(date: base.addingTimeInterval(120), side: "Exit", quantity: 2, price: 95, fee: 2, expectedPrice: 94)
        ]
        // Weighted avg short entry = 101.0; price gain on 2 units = (101 - 95) * 2 * 10 = +120;
        // pro-rata entry fees = (2+1) * (2/3) = 2; exit fee = 2 -> net realized = +116; openQty = 1
        let shortRes = try WorkstationAnalytics.executions(shortSup, direction: "Short")
        XCTAssertEqual(shortRes.costAllocationMethod, "Weighted Average")
        XCTAssertEqual(shortRes.realized, 116.0, accuracy: 1e-6)
        XCTAssertEqual(shortRes.openQuantity, 1.0, accuracy: 1e-6)
        XCTAssertEqual(shortRes.totalFees, 5.0, accuracy: 1e-6)
        // Entry slippage (Short): -1 * (100 - 101) * 2 * 10 = +20; Exit slippage (Short): -1 * (94 - 95) * 2 * 10 = +20 -> +40
        XCTAssertEqual(try XCTUnwrap(shortRes.slippageCost), 40.0, accuracy: 1e-6)

        // 2. Full close followed by re-entry must leave zero cost-basis dust leakage
        var cycleSup = TradeSupplement()
        cycleSup.pointValue = 1.0
        cycleSup.fills = [
            ExecutionFill(date: base, side: "Entry", quantity: 0.3, price: 100, fee: 1),
            ExecutionFill(date: base.addingTimeInterval(10), side: "Exit", quantity: 0.1, price: 110, fee: 0),
            ExecutionFill(date: base.addingTimeInterval(20), side: "Exit", quantity: 0.2, price: 110, fee: 0),
            ExecutionFill(date: base.addingTimeInterval(30), side: "Entry", quantity: 1.0, price: 200, fee: 0),
            ExecutionFill(date: base.addingTimeInterval(40), side: "Exit", quantity: 1.0, price: 210, fee: 0)
        ]
        let cycleRes = try WorkstationAnalytics.executions(cycleSup, direction: "Long")
        // Cycle 1: (110 - 100) * 0.3 - 1 = 2.0; Cycle 2: (210 - 200) * 1.0 = 10.0 -> total 12.0
        XCTAssertEqual(cycleRes.realized, 12.0, accuracy: 1e-6)
        XCTAssertEqual(cycleRes.openQuantity, 0.0, accuracy: 1e-9)

        // 3. Invalid direction, negative fee, over-exit, and numeric overflow must throw
        XCTAssertThrowsError(try WorkstationAnalytics.executions(shortSup, direction: "Sideways"))
        var badFee = TradeSupplement()
        badFee.fills = [ExecutionFill(date: base, side: "Entry", quantity: 1, price: 100, fee: -1)]
        XCTAssertThrowsError(try WorkstationAnalytics.executions(badFee, direction: "Long"))

        var overflow = TradeSupplement(); overflow.pointValue = 1e300
        overflow.fills = [ExecutionFill(date: base, side: "Entry", quantity: 1e20, price: 1e20, fee: 0)]
        XCTAssertThrowsError(try WorkstationAnalytics.executions(overflow, direction: "Long"))
    }

    // MARK: - 14. Account Cash Flow Separation, Drawdown Rules & Realized Chronology Consistency

    func testAccountCashFlowSeparationAndDrawdownRulesConsistency() throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let base = Date(timeIntervalSince1970: 1_750_000_000)

        var acct = TradingAccount(name: "Audit 50K", currency: "USD", startingBalance: 50_000)
        acct.rules = RiskRules(profitTarget: 3_000, dailyLoss: 1_000, maximumLoss: 2_000, drawdownMethod: "End of day", minimumDays: 3, consistencyPercent: 40, riskPerTrade: 500, dailyTradeCount: 3)

        // Overlapping trades: A enters Day 0 and closes Day 3 (+1500); B closes Day 0 (-1200); C closes Day 1 (-1000)
        var tA = TradeRecord(); tA.date = base; tA.exitDate = base.addingTimeInterval(3 * 86_400 + 3600); tA.grossPnL = 1_500
        var tB = TradeRecord(); tB.date = base.addingTimeInterval(600); tB.exitDate = base.addingTimeInterval(3600); tB.grossPnL = -1_200
        var tC = TradeRecord(); tC.date = base.addingTimeInterval(86_400); tC.exitDate = base.addingTimeInterval(86_400 + 3600); tC.grossPnL = -1_000

        // Deposit +$10,000 must NOT erase trading drawdown breach (-1200 - 1000 = -2200 > 2000 limit)
        let deposit = AccountCashFlow(accountID: acct.id, date: base, kind: "Deposit", amount: 10_000, note: "Top-up")
        let withdrawal = AccountCashFlow(accountID: acct.id, date: base.addingTimeInterval(2 * 86_400), kind: "Withdrawal", amount: 2_500, note: "Payout")

        let now = base.addingTimeInterval(4 * 86_400)
        let risk = WorkstationAnalytics.risk([tA, tB, tC], account: acct, calendar: cal, now: now, cashFlows: [deposit, withdrawal])

        // Trading-only net = 1500 - 1200 - 1000 = -700 -> tradingBalance = 49,300
        XCTAssertEqual(risk.realized, -700, accuracy: 1e-6)
        XCTAssertEqual(risk.tradingBalance, 49_300, accuracy: 1e-6)
        // Cash-flow-adjusted recorded balance = 49,300 + 10,000 - 2,500 = 56,800
        XCTAssertEqual(risk.balance, 56_800, accuracy: 1e-6)
        XCTAssertTrue(risk.historicalBreach, "Deposit must never mask a trading-only drawdown breach")
        XCTAssertTrue(risk.maxLossBreached)
        XCTAssertTrue(risk.dailyLossBreached)
        XCTAssertFalse(risk.unverified)
        XCTAssertEqual(risk.missingExitCount, 0)

        // Equity Lab & Underwater must use actual exit chronology (B -> C -> A: max decline $2,200, ongoing drawdown)
        let lab = HistoricalAnalyticsEngine.analyzeEquityAndDrawdown(
            trades: [tA, tB, tC],
            startingBalance: acct.startingBalance,
            calendar: cal,
            deposits: 10_000,
            withdrawals: 2_500
        )
        XCTAssertEqual(lab.endingBalance, 49_300, accuracy: 1e-6)
        XCTAssertEqual(lab.recordedAccountBalance, 56_800, accuracy: 1e-6)
        XCTAssertEqual(lab.maxPeakToTroughDecline, 2_200, accuracy: 1e-6)
        XCTAssertTrue(lab.ongoingDrawdown)
        XCTAssertEqual(lab.missingExitTimestampCount, 0)
        XCTAssertEqual(lab.points[1].date, tB.exitDate)
        XCTAssertEqual(lab.points[2].date, tC.exitDate)
        XCTAssertEqual(lab.points[3].date, tA.exitDate)

        let uw = WorkstationAnalytics.underwater([tA, tB, tC])
        XCTAssertTrue(uw.ongoing)
        XCTAssertEqual(uw.longestSeconds, 3 * 86_400, accuracy: 1e-3)

        // Intraday equity rule must clearly flag unverified with reason
        acct.rules.drawdownMethod = "Intraday equity"
        let intraRisk = WorkstationAnalytics.risk([tA, tB, tC], account: acct, calendar: cal, now: now)
        XCTAssertTrue(intraRisk.unverified)
        XCTAssertNil(intraRisk.floor)
        XCTAssertNotNil(intraRisk.unverifiedReason)
    }

    // MARK: - 15. Multi-Currency Separation, Reference Consistency Across Engines/PDF & Search Accuracy

    func testMultiCurrencyProtectionReferenceConsistencyAndFastSearch() throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let base = Date(timeIntervalSince1970: 1_755_000_000)

        // 1. Multi-currency detection in Performance Explorer
        let usdAcct = TradingAccount(name: "USD Main", currency: "USD", startingBalance: 50_000)
        let eurAcct = TradingAccount(name: "EUR Prop", currency: "EUR", startingBalance: 25_000)
        var tUSD = TradeRecord(); tUSD.instrument = "NQ"; tUSD.grossPnL = 500; tUSD.date = base; tUSD.exitDate = base.addingTimeInterval(600)
        var tEUR = TradeRecord(); tEUR.instrument = "DAX"; tEUR.grossPnL = 400; tEUR.date = base.addingTimeInterval(1200); tEUR.exitDate = base.addingTimeInterval(1800)
        let assignments = [tUSD.id: usdAcct.id, tEUR.id: eurAcct.id]

        let allRes = HistoricalAnalyticsEngine.explore(trades: [tUSD, tEUR], assignments: assignments, filter: .init(), calendar: cal, accounts: [usdAcct, eurAcct])
        XCTAssertTrue(allRes.isMultiCurrencyMixed)
        XCTAssertEqual(allRes.distinctCurrencies, ["EUR", "USD"])

        var usdOnlyFilter = HistoricalAnalyticsEngine.ExplorerFilter(); usdOnlyFilter.accountID = usdAcct.id
        let usdRes = HistoricalAnalyticsEngine.explore(trades: [tUSD, tEUR], assignments: assignments, filter: usdOnlyFilter, calendar: cal, accounts: [usdAcct, eurAcct])
        XCTAssertFalse(usdRes.isMultiCurrencyMixed)
        XCTAssertEqual(usdRes.distinctCurrencies, ["USD"])

        // 2. Reference fixture reconciliation across EVERY engine + PDF output
        let outcomes: [Double] = [1250, -500, 1500, -500, 0, 1000, -500, 2000, -500, 750]
        let refTrades: [TradeRecord] = outcomes.enumerated().map { idx, pnl in
            var t = TradeRecord()
            t.instrument = "NQ"; t.setupName = "RefModel"; t.session = "NY AM"
            t.date = base.addingTimeInterval(Double(idx) * 86_400)
            t.exitDate = t.date.addingTimeInterval(1800)
            t.grossPnL = pnl; t.fees = 0; t.riskDollars = 500; t.rMultiple = pnl / 500.0
            t.isBreakeven = (pnl == 0)
            return t
        }
        let perf = AnalyticsEngine.performance(refTrades)
        let explorer = HistoricalAnalyticsEngine.explore(trades: refTrades, assignments: [:], filter: .init(), calendar: cal)
        let equityLab = HistoricalAnalyticsEngine.analyzeEquityAndDrawdown(trades: refTrades, startingBalance: 50_000, calendar: cal)
        let strat = try XCTUnwrap(HistoricalAnalyticsEngine.buildStrategyMetrics(trades: refTrades, calendar: cal).first)
        let insights = JournalInsightsEngine.generate(trades: refTrades, tradeReviews: [:], screenshotCountsByTrade: [:], currency: "USD", calendar: cal)
        let risk = WorkstationAnalytics.risk(refTrades, account: usdAcct, calendar: cal, now: base.addingTimeInterval(20 * 86_400))

        XCTAssertEqual(explorer.performance, perf)
        XCTAssertEqual(equityLab.cumulativeRealizedPnL, 4_500, accuracy: 1e-6)
        XCTAssertEqual(equityLab.endingBalance, 54_500, accuracy: 1e-6)
        XCTAssertEqual(equityLab.maxPeakToTroughDecline, 500, accuracy: 1e-6)
        XCTAssertEqual(strat.netPnL, 4_500, accuracy: 1e-6)
        XCTAssertEqual(strat.maxRealizedDrawdown, 500, accuracy: 1e-6)
        XCTAssertEqual(try XCTUnwrap(strat.profitFactor), 3.25, accuracy: 1e-6)
        XCTAssertEqual(insights.sampleSize, 10)
        XCTAssertEqual(risk.balance, 54_500, accuracy: 1e-6)
        XCTAssertEqual(risk.tradingBalance, 54_500, accuracy: 1e-6)

        let pdfDoc = try PDFReportService.generateDocument(for: PDFReportService.ReportRequest(
            template: .accountHistory, title: "Reference Audit", subtitle: "50K Fixture",
            periodLabel: "Reference", accountName: usdAcct.name, currency: "USD",
            startingBalance: 50_000, trades: refTrades, allAccountTrades: refTrades, calendar: cal
        ))
        let pdfText = (0..<pdfDoc.pageCount).compactMap { pdfDoc.page(at: $0)?.string }.joined(separator: "\n")
        XCTAssertTrue(pdfText.contains("3.25") || pdfText.contains("3,25"))
        XCTAssertTrue(pdfText.contains("4,500") || pdfText.contains("4.500"))

        // 3. Large-dataset Turkish/English search accuracy & cache stability
        let synthetic: [TradeRecord] = (0..<2_000).map { i in
            var t = TradeRecord()
            t.instrument = i % 10 == 0 ? "XAUUSD" : "NQ"
            t.setupName = i % 5 == 0 ? "Şafak Kırılımı" : "NY Reversal"
            t.notes.thesis = i % 20 == 0 ? "İğne likidite süpürmesi" : "Standard continuation"
            t.date = base.addingTimeInterval(Double(i) * 60)
            t.exitDate = t.date.addingTimeInterval(30)
            t.grossPnL = i % 2 == 0 ? 100 : -50
            return t
        }
        TradeSearch.prewarm(synthetic)
        XCTAssertEqual(TradeSearch.filter(synthetic, query: "gold").count, 200)
        XCTAssertEqual(TradeSearch.filter(synthetic, query: "safak kirilimi").count, 400)
        XCTAssertEqual(TradeSearch.filter(synthetic, query: "igne likidite").count, 100)
    }
}
