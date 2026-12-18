import Foundation

/// Pure deterministic historical performance analytics, multi-dimensional Performance Explorer,
/// Historical Equity & Drawdown Lab, R-Multiple distribution, and Strategy Comparison Studio.
/// Zero AI, zero ML, zero predictive forecasts, zero Kelly or risk sizing recommendations.
enum HistoricalAnalyticsEngine {

    // MARK: - Deterministic Statistical Helpers

    /// Empirical linear-interpolated percentile on an already-sorted array (`p` in `0...1`).
    static func percentile(_ sorted: [Double], _ p: Double) -> Double {
        guard !sorted.isEmpty else { return 0 }
        let clamped = min(1.0, max(0.0, p))
        let idx = clamped * Double(sorted.count - 1)
        let low = Int(idx)
        let high = min(sorted.count - 1, low + 1)
        return sorted[low] + (sorted[high] - sorted[low]) * (idx - Double(low))
    }

    /// Wilson score 95% confidence interval for a historical binomial win proportion (returns percentages 0...100).
    static func wilson95Interval(wins: Int, total: Int) -> (low: Double, high: Double)? {
        guard total > 0, wins >= 0, wins <= total else { return nil }
        let n = Double(total)
        let p = Double(wins) / n
        let z = 1.959963984540054
        let z2 = z * z
        let denom = 1.0 + z2 / n
        let center = (p + z2 / (2.0 * n)) / denom
        let margin = (z * sqrt((p * (1.0 - p) + z2 / (4.0 * n)) / n)) / denom
        return (max(0.0, (center - margin) * 100.0), min(100.0, (center + margin) * 100.0))
    }

    static func sampleSizeNote(for count: Int) -> String {
        if count == 0 {
            return L10n.tr("Kayıt yok (n = 0)", en: "No records (n = 0)")
        } else if count < 10 {
            return L10n.tr("Çok küçük örneklem (n = \(count)) — tarihsel varyans yüksektir", en: "Very small sample (n = \(count)) — historical variance is high")
        } else if count < 30 {
            return L10n.tr("Küçük örneklem (n = \(count)) — 30+ kayıt daha net tarihsel dağılım sunar", en: "Small sample (n = \(count)) — 30+ records provide clearer historical distribution")
        } else if count < 100 {
            return L10n.tr("Orta örneklem (n = \(count))", en: "Moderate sample (n = \(count))")
        } else {
            return L10n.tr("Geniş tarihsel örneklem (n = \(count))", en: "Large historical sample (n = \(count))")
        }
    }

    // MARK: - 1. Historical Performance Explorer (14 Filter Dimensions + 16 Metrics)

    enum OutcomeFilter: String, CaseIterable, Identifiable {
        case all = "All"
        case win = "Win"
        case loss = "Loss"
        case breakeven = "Breakeven"
        var id: String { rawValue }
        var displayName: String {
            switch self {
            case .all: return L10n.tr("Tüm Sonuçlar", en: "All Outcomes")
            case .win: return L10n.tr("Kazanç", en: "Win")
            case .loss: return L10n.tr("Zarar", en: "Loss")
            case .breakeven: return L10n.tr("Başabaş", en: "Breakeven")
            }
        }
    }

    enum AdherenceFilter: String, CaseIterable, Identifiable {
        case all = "All"
        case compliant = "Followed Plan"
        case violation = "Rule Violation"
        var id: String { rawValue }
        var displayName: String {
            switch self {
            case .all: return L10n.tr("Tüm Uyum Durumları", en: "All Adherence")
            case .compliant: return L10n.tr("Kurallara Uygun", en: "Followed Plan")
            case .violation: return L10n.tr("Kural İhlali", en: "Rule Violation")
            }
        }
    }

    struct ExplorerFilter: Equatable {
        var query = ""
        var fromDate: Date? = nil
        var toDate: Date? = nil
        var accountID: UUID? = nil
        var instrument = ""
        var strategy = ""
        var session = ""
        var direction = ""
        /// Calendar weekday (1 = Sun ... 7 = Sat), nil = all
        var weekday: Int? = nil
        var outcome: OutcomeFilter = .all
        var tag = ""
        var confirmation = ""
        var minDurationMinutes: Double? = nil
        var maxDurationMinutes: Double? = nil
        var minRiskDollars: Double? = nil
        var maxRiskDollars: Double? = nil
        var mistake = ""
        var adherence: AdherenceFilter = .all

        var isEmpty: Bool {
            query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                && fromDate == nil && toDate == nil && accountID == nil
                && instrument.isEmpty && strategy.isEmpty && session.isEmpty
                && direction.isEmpty && weekday == nil && outcome == .all
                && tag.isEmpty && confirmation.isEmpty
                && minDurationMinutes == nil && maxDurationMinutes == nil
                && minRiskDollars == nil && maxRiskDollars == nil
                && mistake.isEmpty && adherence == .all
        }

        var activeFilterCount: Int {
            var count = 0
            if !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { count += 1 }
            if fromDate != nil || toDate != nil { count += 1 }
            if accountID != nil { count += 1 }
            if !instrument.isEmpty { count += 1 }
            if !strategy.isEmpty { count += 1 }
            if !session.isEmpty { count += 1 }
            if !direction.isEmpty { count += 1 }
            if weekday != nil { count += 1 }
            if outcome != .all { count += 1 }
            if !tag.isEmpty { count += 1 }
            if !confirmation.isEmpty { count += 1 }
            if minDurationMinutes != nil || maxDurationMinutes != nil { count += 1 }
            if minRiskDollars != nil || maxRiskDollars != nil { count += 1 }
            if !mistake.isEmpty { count += 1 }
            if adherence != .all { count += 1 }
            return count
        }
    }

    struct ExplorerResult: Equatable {
        var matchedTrades: [TradeRecord]
        var performance: Performance
        var curve: [CurvePoint]
        var totalCommissions: Double
        var sampleNote: String
        var distinctCurrencies: [String] = []
        var isMultiCurrencyMixed: Bool { distinctCurrencies.count > 1 }
    }

    static func explore(
        trades: [TradeRecord],
        assignments: [UUID: UUID],
        filter: ExplorerFilter,
        calendar: Calendar,
        accounts: [TradingAccount] = []
    ) -> ExplorerResult {
        let prepared = TradeSearch.PreparedQuery(filter.query)
        let startBound = filter.fromDate.map { calendar.startOfDay(for: $0) }
        let endBound = filter.toDate.flatMap { calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: $0)) }

        let matched = trades.filter { t in
            if let startBound, t.date < startBound { return false }
            if let endBound, t.date >= endBound { return false }
            if let accID = filter.accountID {
                let assigned = assignments[t.id] ?? TradingAccount.legacyID
                if assigned != accID { return false }
            }
            if !filter.instrument.isEmpty && t.instrument != filter.instrument { return false }
            if !filter.strategy.isEmpty && t.setupName != filter.strategy { return false }
            if !filter.session.isEmpty && t.session != filter.session { return false }
            if !filter.direction.isEmpty && t.direction != filter.direction { return false }
            if let wd = filter.weekday, calendar.component(.weekday, from: t.date) != wd { return false }
            switch filter.outcome {
            case .all: break
            case .win: if !t.isWin { return false }
            case .loss: if !t.isLoss { return false }
            case .breakeven: if !t.isBreakevenOutcome { return false }
            }
            if !filter.tag.isEmpty && !t.tags.contains(filter.tag) { return false }
            if !filter.confirmation.isEmpty && !t.confirmations.contains(filter.confirmation) { return false }
            if let minMin = filter.minDurationMinutes {
                guard let dur = t.duration, dur.isFinite, dur / 60.0 >= minMin else { return false }
            }
            if let maxMin = filter.maxDurationMinutes {
                guard let dur = t.duration, dur.isFinite, dur / 60.0 <= maxMin else { return false }
            }
            if let minRisk = filter.minRiskDollars {
                guard let risk = t.riskDollars, risk.isFinite, risk >= minRisk else { return false }
            }
            if let maxRisk = filter.maxRiskDollars {
                guard let risk = t.riskDollars, risk.isFinite, risk <= maxRisk else { return false }
            }
            if !filter.mistake.isEmpty && !t.brokenRules.contains(filter.mistake) { return false }
            switch filter.adherence {
            case .all: break
            case .compliant: if !t.compliant { return false }
            case .violation: if t.compliant { return false }
            }
            if !prepared.isEmpty && !prepared.matches(t) { return false }
            return true
        }

        let ordered = AnalyticsEngine.orderedByRealizedDate(matched)
        let perf = AnalyticsEngine.performance(ordered)
        let curve = AnalyticsEngine.curve(ordered)
        let acctCurrencies = Dictionary(accounts.map { ($0.id, $0.currency) }, uniquingKeysWith: { first, _ in first })
        let distinctCurrencies: [String]
        if acctCurrencies.isEmpty {
            distinctCurrencies = []
        } else {
            var set = Set<String>()
            for t in ordered {
                let aid = assignments[t.id] ?? TradingAccount.legacyID
                if let cur = acctCurrencies[aid], !cur.isEmpty { set.insert(cur) }
            }
            distinctCurrencies = set.sorted()
        }
        return ExplorerResult(
            matchedTrades: ordered,
            performance: perf,
            curve: curve,
            totalCommissions: perf.totalFees,
            sampleNote: sampleSizeNote(for: ordered.count),
            distinctCurrencies: distinctCurrencies
        )
    }

    // MARK: - 2. Descriptive Historical R-Multiple Distribution

    struct RDistributionBin: Identifiable, Equatable, Sendable {
        let id: Int
        let label: String
        let count: Int
        let percentage: Double
        let avgR: Double
        let totalPnL: Double
        let isPositive: Bool
        let isBreakeven: Bool
    }

    struct HistoricalRDistribution: Equatable, Sendable {
        var bins: [RDistributionBin] = []
        var tradeCount: Int = 0
        var meanR: Double? = nil
        var medianR: Double? = nil
        var stdDevR: Double? = nil
        var skewness: Double? = nil
        var skewLabel: String = "—"
        var empiricalP05R: Double? = nil
        var empiricalP95R: Double? = nil
        var bestR: Double? = nil
        var worstR: Double? = nil
    }

    static func analyzeRDistribution(trades: [TradeRecord]) -> HistoricalRDistribution {
        var pairs: [(r: Double, pnl: Double, isBE: Bool)] = []
        pairs.reserveCapacity(trades.count)
        for t in trades {
            if let r = t.sanitizedRMultiple {
                pairs.append((r, t.netPnL, t.isBreakevenOutcome))
            } else if let risk = t.riskDollars, risk.isFinite, risk > 0 {
                let derived = t.netPnL / risk
                if derived.isFinite {
                    pairs.append((derived, t.netPnL, t.isBreakevenOutcome))
                }
            }
        }
        guard !pairs.isEmpty else { return HistoricalRDistribution() }

        let rs = pairs.map(\.r)
        let sortedR = rs.sorted()
        let n = Double(rs.count)
        let mean = rs.reduce(0, +) / n
        let median = percentile(sortedR, 0.5)
        let stdDev: Double? = rs.count >= 2
            ? sqrt(max(0, rs.reduce(0.0) { $0 + ($1 - mean) * ($1 - mean) } / (n - 1.0)))
            : nil

        var skew: Double?
        let skewLabel: String
        if let sd = stdDev, sd.isFinite, sd > 1e-9, rs.count >= 3 {
            let m3 = rs.reduce(0.0) { acc, val in
                let z = (val - mean) / sd
                let cube = z * z * z
                return acc + (cube.isFinite ? cube : 0)
            }
            let val = (n / ((n - 1.0) * (n - 2.0))) * m3
            skew = (m3.isFinite && val.isFinite) ? val : nil
            if let v = skew {
                if v >= 0.5 { skewLabel = L10n.tr("Pozitif çarpık (sağ kuyruk)", en: "Positively skewed (right tail)") }
                else if v <= -0.5 { skewLabel = L10n.tr("Negatif çarpık (sol kuyruk)", en: "Negatively skewed (left tail)") }
                else { skewLabel = L10n.tr("Dengeli tarihsel dağılım", en: "Roughly symmetric history") }
            } else {
                skewLabel = "—"
            }
        } else {
            skew = nil
            skewLabel = L10n.tr("Yetersiz R kaydı (n < 3)", en: "Insufficient R records (n < 3)")
        }

        let specs: [(label: String, isPos: Bool, isBE: Bool, match: (Double, Bool) -> Bool)] = [
            ("≤ -2R", false, false, { r, be in !be && r <= -2.0 }),
            ("-2..-1R", false, false, { r, be in !be && r > -2.0 && r <= -1.0 }),
            ("-1..0R", false, false, { r, be in !be && r > -1.0 && r < -0.05 }),
            ("0R (BE)", false, true, { r, be in be || abs(r) <= 0.05 }),
            ("0..+1R", true, false, { r, be in !be && r > 0.05 && r <= 1.0 }),
            ("+1..+2R", true, false, { r, be in !be && r > 1.0 && r <= 2.0 }),
            ("+2..+3R", true, false, { r, be in !be && r > 2.0 && r <= 3.0 }),
            ("+3R+", true, false, { r, be in !be && r > 3.0 })
        ]

        var bins: [RDistributionBin] = []
        for (idx, spec) in specs.enumerated() {
            let bucket = pairs.filter { spec.match($0.r, $0.isBE) }
            let count = bucket.count
            let avgR = count > 0 ? bucket.map(\.r).reduce(0, +) / Double(count) : 0
            let totalPnL = bucket.map(\.pnl).reduce(0, +)
            bins.append(RDistributionBin(
                id: idx,
                label: spec.label,
                count: count,
                percentage: Double(count) / n * 100.0,
                avgR: avgR,
                totalPnL: totalPnL,
                isPositive: spec.isPos,
                isBreakeven: spec.isBE
            ))
        }

        return HistoricalRDistribution(
            bins: bins,
            tradeCount: rs.count,
            meanR: mean,
            medianR: median,
            stdDevR: stdDev,
            skewness: skew,
            skewLabel: skewLabel,
            empiricalP05R: percentile(sortedR, 0.05),
            empiricalP95R: percentile(sortedR, 0.95),
            bestR: sortedR.last,
            worstR: sortedR.first
        )
    }

    // MARK: - 3. Historical Equity & Drawdown Lab

    struct DrawdownEpisode: Identifiable, Equatable, Sendable {
        let id: Int
        let peakDate: Date
        let troughDate: Date
        let recoveryDate: Date?
        let depthDollars: Double
        let depthPercentOfStarting: Double
        let durationSeconds: TimeInterval
        let recoverySeconds: TimeInterval?
        let isOngoing: Bool
    }

    struct QuarterlyPerformance: Identifiable, Equatable, Sendable {
        let id: String
        let label: String
        let tradeCount: Int
        let netPnL: Double
        let winRate: Double
        let averageR: Double?
        let maxDrawdown: Double
        let totalFees: Double
    }

    struct ReturnBin: Identifiable, Equatable, Sendable {
        let id: Int
        let label: String
        let count: Int
        let percentage: Double
        let isPositive: Bool
    }

    struct HistoricalEquityPoint: Identifiable, Equatable, Sendable {
        let id: Int
        let date: Date
        let cumulativePnL: Double
        let recordedBalance: Double
        let highWaterMark: Double
        let underwaterDollars: Double
        let underwaterPercent: Double
    }

    struct HistoricalEquityLabReport: Equatable, Sendable {
        var points: [HistoricalEquityPoint] = []
        var startingBalance: Double = 0
        /// Trading-only ending balance (`startingBalance + cumulativeRealizedPnL`; excludes manual deposits/withdrawals).
        var endingBalance: Double = 0
        /// Cash-flow-adjusted recorded account balance (`endingBalance + totalDeposits - totalWithdrawals`).
        var recordedAccountBalance: Double = 0
        var totalDeposits: Double = 0
        var totalWithdrawals: Double = 0
        var cumulativeRealizedPnL: Double = 0
        var highWaterMarkBalance: Double = 0
        var maxPeakToTroughDecline: Double = 0
        var maxPeakToTroughPercent: Double = 0
        var largestRecordedLoss: Double? = nil
        var largestRecordedGain: Double? = nil
        var longestLossStreak: Int = 0
        var longestWinStreak: Int = 0
        var longestDrawdownSeconds: TimeInterval = 0
        var longestRecoverySeconds: TimeInterval? = nil
        var ongoingDrawdown: Bool = false
        var missingExitTimestampCount: Int = 0
        var episodes: [DrawdownEpisode] = []
        var quarterly: [QuarterlyPerformance] = []
        var returnBins: [ReturnBin] = []
        var rDistribution: HistoricalRDistribution = HistoricalRDistribution()
        var tradeCount: Int = 0
    }

    static func analyzeEquityAndDrawdown(
        trades: [TradeRecord],
        startingBalance: Double,
        calendar: Calendar,
        deposits: Double = 0,
        withdrawals: Double = 0
    ) -> HistoricalEquityLabReport {
        let ordered = AnalyticsEngine.orderedByRealizedDate(trades)
        let safeStart = (startingBalance.isFinite && startingBalance > 0) ? startingBalance : 50_000.0
        let safeDeposits = (deposits.isFinite && deposits >= 0) ? deposits : 0.0
        let safeWithdrawals = (withdrawals.isFinite && withdrawals >= 0) ? withdrawals : 0.0
        guard let first = ordered.first else {
            return HistoricalEquityLabReport(
                startingBalance: safeStart,
                endingBalance: safeStart,
                recordedAccountBalance: safeStart + safeDeposits - safeWithdrawals,
                totalDeposits: safeDeposits,
                totalWithdrawals: safeWithdrawals,
                highWaterMarkBalance: safeStart
            )
        }

        var points: [HistoricalEquityPoint] = []
        points.reserveCapacity(ordered.count + 1)
        points.append(HistoricalEquityPoint(
            id: 0,
            date: first.realizedDate.addingTimeInterval(-1),
            cumulativePnL: 0,
            recordedBalance: safeStart,
            highWaterMark: safeStart,
            underwaterDollars: 0,
            underwaterPercent: 0
        ))

        var cumPnL = 0.0
        var hwmPnL = 0.0
        var maxDecline = 0.0
        var maxDeclinePct = 0.0
        var largestLoss: Double? = nil
        var largestGain: Double? = nil
        var missingExitCount = 0

        var episodes: [DrawdownEpisode] = []
        var activePeakDate = first.realizedDate
        var activePeakPnL = 0.0
        var activeTroughDate = first.realizedDate
        var activeTroughDepth = 0.0
        var inDrawdown = false

        for (index, t) in ordered.enumerated() {
            if !t.hasValidExitTimestamp { missingExitCount += 1 }
            let ts = t.realizedDate
            let pnl = t.netPnL
            if pnl < 0 { largestLoss = min(largestLoss ?? pnl, pnl) }
            if pnl > 0 { largestGain = max(largestGain ?? pnl, pnl) }

            cumPnL += pnl
            let bal = safeStart + cumPnL
            if cumPnL >= hwmPnL {
                if inDrawdown && activeTroughDepth > 0.005 {
                    let dur = max(0, ts.timeIntervalSince(activePeakDate))
                    let rec = max(0, ts.timeIntervalSince(activeTroughDate))
                    episodes.append(DrawdownEpisode(
                        id: episodes.count + 1,
                        peakDate: activePeakDate,
                        troughDate: activeTroughDate,
                        recoveryDate: ts,
                        depthDollars: activeTroughDepth,
                        depthPercentOfStarting: (activeTroughDepth / safeStart) * 100.0,
                        durationSeconds: dur,
                        recoverySeconds: rec,
                        isOngoing: false
                    ))
                }
                hwmPnL = cumPnL
                activePeakDate = ts
                activePeakPnL = cumPnL
                activeTroughDate = ts
                activeTroughDepth = 0
                inDrawdown = false
            } else {
                let depth = activePeakPnL - cumPnL
                if !inDrawdown {
                    inDrawdown = true
                    activeTroughDate = ts
                    activeTroughDepth = depth
                } else if depth > activeTroughDepth {
                    activeTroughDepth = depth
                    activeTroughDate = ts
                }
            }

            let hwmBal = safeStart + hwmPnL
            let uwDollars = cumPnL - hwmPnL // <= 0
            let absDepth = -uwDollars
            let uwPct = hwmBal > 0 ? (uwDollars / hwmBal) * 100.0 : 0.0
            if absDepth > maxDecline { maxDecline = absDepth }
            if abs(uwPct) > maxDeclinePct { maxDeclinePct = abs(uwPct) }

            points.append(HistoricalEquityPoint(
                id: index + 1,
                date: ts,
                cumulativePnL: cumPnL,
                recordedBalance: bal,
                highWaterMark: hwmBal,
                underwaterDollars: uwDollars,
                underwaterPercent: uwPct.isFinite ? uwPct : 0
            ))
        }

        if inDrawdown && activeTroughDepth > 0.005, let lastDate = ordered.last?.realizedDate {
            let dur = max(0, lastDate.timeIntervalSince(activePeakDate))
            episodes.append(DrawdownEpisode(
                id: episodes.count + 1,
                peakDate: activePeakDate,
                troughDate: activeTroughDate,
                recoveryDate: nil,
                depthDollars: activeTroughDepth,
                depthPercentOfStarting: (activeTroughDepth / safeStart) * 100.0,
                durationSeconds: dur,
                recoverySeconds: nil,
                isOngoing: true
            ))
        }

        let perf = AnalyticsEngine.performance(ordered)
        let uw = WorkstationAnalytics.underwater(ordered)

        // Quarterly realized performance breakdown (grouped by actual realizedDate)
        let quarterBuckets = Dictionary(grouping: ordered) { t -> String in
            let comps = calendar.dateComponents([.year, .month], from: t.realizedDate)
            let y = comps.year ?? 2026
            let m = comps.month ?? 1
            let q = ((m - 1) / 3) + 1
            return String(format: "%04d-Q%d", y, q)
        }
        let quarterly: [QuarterlyPerformance] = quarterBuckets.keys.sorted().map { key in
            let bucket = quarterBuckets[key] ?? []
            let qp = AnalyticsEngine.performance(bucket)
            let parts = key.split(separator: "-")
            let label = parts.count == 2 ? "\(parts[1]) \(parts[0])" : key
            return QuarterlyPerformance(
                id: key,
                label: label,
                tradeCount: qp.count,
                netPnL: qp.netPnL,
                winRate: qp.winRate,
                averageR: qp.averageR,
                maxDrawdown: qp.maxDrawdown,
                totalFees: qp.totalFees
            )
        }

        // Historical trade return (% of starting balance) histogram
        let pctReturns: [Double] = ordered.map { t in
            (t.netPnL / safeStart) * 100.0
        }
        let retSpecs: [(label: String, isPos: Bool, match: (Double) -> Bool)] = [
            ("≤ -2%", false, { $0 <= -2.0 }),
            ("-2..-1%", false, { $0 > -2.0 && $0 <= -1.0 }),
            ("-1..0%", false, { $0 > -1.0 && $0 < -0.01 }),
            ("0%", false, { abs($0) <= 0.01 }),
            ("0..+1%", true, { $0 > 0.01 && $0 <= 1.0 }),
            ("+1..+2%", true, { $0 > 1.0 && $0 <= 2.0 }),
            ("+2%+", true, { $0 > 2.0 })
        ]
        let totalN = Double(max(1, pctReturns.count))
        let returnBins: [ReturnBin] = retSpecs.enumerated().map { idx, spec in
            let cnt = pctReturns.filter(spec.match).count
            return ReturnBin(id: idx, label: spec.label, count: cnt, percentage: Double(cnt) / totalN * 100.0, isPositive: spec.isPos)
        }

        let tradingEnding = safeStart + cumPnL
        return HistoricalEquityLabReport(
            points: points,
            startingBalance: safeStart,
            endingBalance: tradingEnding,
            recordedAccountBalance: tradingEnding + safeDeposits - safeWithdrawals,
            totalDeposits: safeDeposits,
            totalWithdrawals: safeWithdrawals,
            cumulativeRealizedPnL: cumPnL,
            highWaterMarkBalance: safeStart + hwmPnL,
            maxPeakToTroughDecline: maxDecline,
            maxPeakToTroughPercent: maxDeclinePct,
            largestRecordedLoss: largestLoss,
            largestRecordedGain: largestGain,
            longestLossStreak: perf.longestLossStreak,
            longestWinStreak: perf.longestWinStreak,
            longestDrawdownSeconds: uw.longestSeconds,
            longestRecoverySeconds: uw.longestRecoveredSeconds,
            ongoingDrawdown: uw.ongoing,
            missingExitTimestampCount: missingExitCount,
            episodes: episodes.sorted { $0.depthDollars == $1.depthDollars ? $0.peakDate < $1.peakDate : $0.depthDollars > $1.depthDollars },
            quarterly: quarterly,
            returnBins: returnBins,
            rDistribution: analyzeRDistribution(trades: ordered),
            tradeCount: ordered.count
        )
    }

    struct PeriodComparison: Equatable {
        var periodALabel: String
        var periodBLabel: String
        var performanceA: Performance
        var performanceB: Performance
    }

    static func comparePeriods(
        trades: [TradeRecord],
        periodA: DateInterval,
        labelA: String,
        periodB: DateInterval,
        labelB: String
    ) -> PeriodComparison {
        let aTrades = trades.filter { $0.realizedDate >= periodA.start && $0.realizedDate < periodA.end }
        let bTrades = trades.filter { $0.realizedDate >= periodB.start && $0.realizedDate < periodB.end }
        return PeriodComparison(
            periodALabel: labelA,
            periodBLabel: labelB,
            performanceA: AnalyticsEngine.performance(aTrades),
            performanceB: AnalyticsEngine.performance(bTrades)
        )
    }

    // MARK: - 4. Historical Strategy Comparison Studio (Neutral, Zero Recommendations)

    struct NormalizedCurvePoint: Identifiable, Equatable, Sendable {
        let id: String
        let strategyName: String
        let tradeIndex: Int
        let progressPct: Double
        let cumulativePnL: Double
        let cumulativeR: Double
    }

    struct OutcomeHistogramBucket: Identifiable, Equatable, Sendable {
        let id: String
        let strategyName: String
        let category: String
        let count: Int
        let percentage: Double
    }

    struct HistoricalStrategyMetrics: Identifiable, Equatable, Sendable {
        let id: String
        let name: String
        let setupID: UUID?
        let tradeCount: Int
        let wins: Int
        let losses: Int
        let breakevens: Int
        let netPnL: Double
        let winRate: Double
        let decidedWinRate: Double
        let lossRate: Double
        let breakevenRate: Double
        let averageR: Double?
        let totalR: Double
        let profitFactor: Double?
        let payoffRatio: Double?
        let expectancy: Double
        let maxRealizedDrawdown: Double
        let averageDurationSeconds: Double?
        let commissionCosts: Double
        let ruleAdherence: Double
        let rStdDev: Double
        let winRateCI95Low: Double?
        let winRateCI95High: Double?
        let sampleSizeExplanation: String
        let sessionDistribution: [MetricGroup]
        let instrumentDistribution: [MetricGroup]
        let rDistribution: HistoricalRDistribution
        let normalizedCurve: [NormalizedCurvePoint]
    }

    static func buildStrategyMetrics(
        trades: [TradeRecord],
        calendar: Calendar
    ) -> [HistoricalStrategyMetrics] {
        let ordered = AnalyticsEngine.ordered(trades)
        let grouped = Dictionary(grouping: ordered) { t -> String in
            let trimmed = t.setupName.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? "Unassigned" : trimmed
        }
        return grouped.map { name, groupTrades in
            let sorted = AnalyticsEngine.ordered(groupTrades)
            let p = AnalyticsEngine.performance(sorted)
            let ci = wilson95Interval(wins: p.wins, total: p.count)
            let rStd = AnalyticsEngine.rStandardDeviation(sorted)
            let sessions = AnalyticsEngine.groups(sorted, by: .session, calendar: calendar)
                .sorted { $0.performance.count == $1.performance.count ? $0.name < $1.name : $0.performance.count > $1.performance.count }
            let instruments = AnalyticsEngine.groups(sorted, by: .instrument, calendar: calendar)
                .sorted { $0.performance.count == $1.performance.count ? $0.name < $1.name : $0.performance.count > $1.performance.count }
            let rDist = analyzeRDistribution(trades: sorted)

            var normCurve: [NormalizedCurvePoint] = [
                NormalizedCurvePoint(id: "\(name)-0", strategyName: name, tradeIndex: 0, progressPct: 0, cumulativePnL: 0, cumulativeR: 0)
            ]
            var cumPnL = 0.0, cumR = 0.0
            let denom = Double(max(1, sorted.count))
            for (idx, t) in sorted.enumerated() {
                cumPnL += t.netPnL.isFinite ? t.netPnL : 0
                if let r = t.rMultiple, r.isFinite { cumR += r }
                normCurve.append(NormalizedCurvePoint(
                    id: "\(name)-\(idx + 1)",
                    strategyName: name,
                    tradeIndex: idx + 1,
                    progressPct: Double(idx + 1) / denom * 100.0,
                    cumulativePnL: cumPnL,
                    cumulativeR: cumR
                ))
            }

            return HistoricalStrategyMetrics(
                id: name,
                name: name,
                setupID: sorted.compactMap(\.setupID).first,
                tradeCount: p.count,
                wins: p.wins,
                losses: p.losses,
                breakevens: p.breakevens,
                netPnL: p.netPnL,
                winRate: p.winRate,
                decidedWinRate: p.decidedWinRate,
                lossRate: p.lossRate,
                breakevenRate: p.breakevenRate,
                averageR: p.averageR,
                totalR: p.totalR,
                profitFactor: p.profitFactor,
                payoffRatio: p.payoffRatio,
                expectancy: p.expectancy,
                maxRealizedDrawdown: p.maxDrawdown,
                averageDurationSeconds: p.averageDuration,
                commissionCosts: p.totalFees,
                ruleAdherence: p.compliance,
                rStdDev: rStd,
                winRateCI95Low: ci?.low,
                winRateCI95High: ci?.high,
                sampleSizeExplanation: sampleSizeNote(for: p.count),
                sessionDistribution: sessions,
                instrumentDistribution: instruments,
                rDistribution: rDist,
                normalizedCurve: normCurve
            )
        }.sorted { lhs, rhs in
            if lhs.tradeCount != rhs.tradeCount { return lhs.tradeCount > rhs.tradeCount }
            return lhs.name < rhs.name
        }
    }

    static func outcomeHistogram(for strategies: [HistoricalStrategyMetrics]) -> [OutcomeHistogramBucket] {
        var rows: [OutcomeHistogramBucket] = []
        for s in strategies {
            let n = Double(max(1, s.tradeCount))
            rows.append(OutcomeHistogramBucket(id: "\(s.name)-win", strategyName: s.name, category: L10n.tr("Kazanç", en: "Win"), count: s.wins, percentage: Double(s.wins) / n * 100.0))
            rows.append(OutcomeHistogramBucket(id: "\(s.name)-be", strategyName: s.name, category: L10n.tr("Başabaş", en: "Breakeven"), count: s.breakevens, percentage: Double(s.breakevens) / n * 100.0))
            rows.append(OutcomeHistogramBucket(id: "\(s.name)-loss", strategyName: s.name, category: L10n.tr("Zarar", en: "Loss"), count: s.losses, percentage: Double(s.losses) / n * 100.0))
        }
        return rows
    }
}
