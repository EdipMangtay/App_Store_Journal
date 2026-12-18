import Foundation

struct RiskSnapshot: Equatable, Sendable {
    /// Cash-flow-adjusted recorded account balance: `startingBalance + totalRecordedNetPnL + totalDeposits - totalWithdrawals`.
    var balance: Double
    /// Trading-only account balance (excludes deposits and withdrawals): `startingBalance + totalRecordedNetPnL`.
    var tradingBalance: Double = 0
    /// Realized trading net PnL across recorded trades up to `now` (reconciles with trading performance views).
    var realized: Double
    /// Realized trading net PnL strictly from trades with an explicit valid closing timestamp (`exitDate <= now`).
    var verifiedClosedRealized: Double = 0
    var totalDeposits: Double = 0
    var totalWithdrawals: Double = 0
    var totalFees: Double = 0
    /// Today's realized closed net PnL (from trades with `exitDate` on today's calendar day).
    var today: Double
    var days: Int
    var todayCount: Int
    var floor: Double?
    var remaining: Double?
    var dailyRemaining: Double?
    var consistency: Double?
    var unverified: Bool
    var unverifiedReason: String? = nil
    var missingExitCount: Int = 0
    var historicalBreach: Bool
    var maxLossBreached: Bool = false
    var dailyLossBreached: Bool = false
    var oversizedTrades: Int
    var dailyCountBreaches: Int
}

/// Pure deterministic historical account record, weighted-average execution fill, rolling metric,
/// and realized underwater engine.
/// Contains zero predictive simulations, zero Monte Carlo forecasts, and zero risk recommendations.
enum WorkstationAnalytics {
    /// Evaluates user-defined account limits against closed historical records.
    /// - Clearly separates trading-only balance from cash-flow-adjusted recorded balance.
    /// - Uses actual `exitDate` for settlement-day grouping, EOD high-water marks, and daily loss checks.
    /// - Explicitly marks verification incomplete when exit timestamps are missing or when intraday live equity is required.
    static func risk(
        _ trades: [TradeRecord],
        account: TradingAccount,
        calendar: Calendar,
        now: Date = Date(),
        cashFlows: [AccountCashFlow] = []
    ) -> RiskSnapshot {
        let startBal = (account.startingBalance.isFinite && account.startingBalance >= 0) ? account.startingBalance : 0.0
        let rules = account.rules
        let today = calendar.startOfDay(for: now)

        var closedPairs: [(trade: TradeRecord, exitDate: Date)] = []
        closedPairs.reserveCapacity(trades.count)
        var missingExitCount = 0
        var recordedAsOfNowPnL = 0.0

        for trade in trades {
            if let exit = trade.exitDate, exit >= trade.date {
                if exit <= now {
                    closedPairs.append((trade, exit))
                    recordedAsOfNowPnL += trade.netPnL
                }
            } else {
                missingExitCount += 1
                if trade.date <= now {
                    recordedAsOfNowPnL += trade.netPnL
                }
            }
        }

        closedPairs.sort { lhs, rhs in
            if lhs.exitDate != rhs.exitDate { return lhs.exitDate < rhs.exitDate }
            if lhs.trade.date != rhs.trade.date { return lhs.trade.date < rhs.trade.date }
            return AnalyticsEngine.compareUUID(lhs.trade.id, rhs.trade.id)
        }

        let groups = Dictionary(grouping: closedPairs) { calendar.startOfDay(for: $0.exitDate) }
        let dayPnL = groups.mapValues { pairs in
            pairs.reduce(0.0) { $0 + $1.trade.netPnL }
        }
        let verifiedTotal = closedPairs.reduce(0.0) { $0 + $1.trade.netPnL }
        let totalFees = trades.reduce(0.0) { $0 + $1.sanitizedFees }

        let accountFlows = cashFlows.filter { $0.accountID == account.id && $0.date <= now }
        let deposits = accountFlows.filter { $0.kind == "Deposit" }.reduce(0.0) { $0 + ($1.amount.isFinite ? max(0, $1.amount) : 0) }
        let withdrawals = accountFlows.filter { $0.kind == "Withdrawal" }.reduce(0.0) { $0 + ($1.amount.isFinite ? max(0, $1.amount) : 0) }

        var peak = startBal
        var simBalance = startBal
        var maxLossBreached = false
        var dailyLossBreached = false
        for day in groups.keys.sorted() {
            let dayFloor = rules.maximumLoss.map { (rules.drawdownMethod == "End of day" ? peak : startBal) - $0 }
            var daily = 0.0
            for pair in groups[day] ?? [] {
                let pnl = pair.trade.netPnL
                simBalance += pnl
                daily += pnl
                if let dayFloor, simBalance < dayFloor { maxLossBreached = true }
                if let loss = rules.dailyLoss, daily < -loss { dailyLossBreached = true }
            }
            // Today's closing balance is not an end-of-day high watermark yet.
            if day < today { peak = max(peak, simBalance) }
        }

        let isIntraday = rules.drawdownMethod == "Intraday equity"
        let floor = isIntraday ? nil : rules.maximumLoss.map { (rules.drawdownMethod == "End of day" ? peak : startBal) - $0 }
        let todayTrades = trades.filter { calendar.isDate($0.date, inSameDayAs: now) }
        let entryGroups = Dictionary(grouping: trades) { calendar.startOfDay(for: $0.date) }

        // Trading-only balance strictly reflects trading PnL (never inflated by deposits or depressed by withdrawals).
        let tradingBalance = startBal + recordedAsOfNowPnL
        let verifiedTradingBalance = startBal + verifiedTotal
        // Cash-flow-adjusted recorded account balance includes recorded manual deposits and withdrawals.
        let recordedBalance = tradingBalance + deposits - withdrawals

        var reasons: [String] = []
        if isIntraday {
            reasons.append(L10n.tr(
                "Gün içi (Intraday) equity kuralı canlı aracı kurum verisi gerektirir ve geçmiş kayıtlarla doğrulanamaz.",
                en: "Intraday equity drawdown rules require live broker equity and cannot be verified from historical journal records."
            ))
        }
        if missingExitCount > 0 {
            reasons.append(L10n.tr(
                "\(missingExitCount) işlemde geçerli çıkış zamanı eksik olduğu için gün sonu mutabakatı tam doğrulanamaz.",
                en: "\(missingExitCount) trade(s) lack a valid exit timestamp, so settlement-day rules cannot be fully verified."
            ))
        }
        let unverified = isIntraday || missingExitCount > 0
        let breach = (maxLossBreached || dailyLossBreached) && !isIntraday

        return RiskSnapshot(
            balance: recordedBalance.isFinite ? recordedBalance : startBal,
            tradingBalance: tradingBalance.isFinite ? tradingBalance : startBal,
            realized: recordedAsOfNowPnL.isFinite ? recordedAsOfNowPnL : 0,
            verifiedClosedRealized: verifiedTotal.isFinite ? verifiedTotal : 0,
            totalDeposits: deposits,
            totalWithdrawals: withdrawals,
            totalFees: totalFees,
            today: dayPnL[today] ?? 0,
            days: groups.count,
            todayCount: todayTrades.count,
            floor: floor,
            remaining: floor.map { verifiedTradingBalance - $0 },
            dailyRemaining: rules.dailyLoss.map { $0 + (dayPnL[today] ?? 0) },
            consistency: verifiedTotal > 0 ? max(0, dayPnL.values.max() ?? 0) / verifiedTotal * 100 : nil,
            unverified: unverified,
            unverifiedReason: reasons.isEmpty ? nil : reasons.joined(separator: " "),
            missingExitCount: missingExitCount,
            historicalBreach: breach,
            maxLossBreached: maxLossBreached && !isIntraday,
            dailyLossBreached: dailyLossBreached && !isIntraday,
            oversizedTrades: rules.riskPerTrade.map { cap in trades.filter { ($0.riskDollars ?? 0) > cap }.count } ?? 0,
            dailyCountBreaches: rules.dailyTradeCount.map { cap in entryGroups.values.filter { $0.count > cap }.count } ?? 0
        )
    }

    struct FillResult: Equatable, Sendable {
        /// Net realized P&L computed using weighted-average cost allocation with pro-rata entry fee allocation.
        var realized: Double
        /// Remaining open contract/share quantity after processing all recorded fills.
        var openQuantity: Double
        /// Total recorded slippage cost across fills that specify `expectedPrice` (positive = adverse slippage).
        var slippageCost: Double?
        var comparedFills: Int
        /// Sum of all recorded fill fees (entries and exits).
        var totalFees: Double = 0
        /// Documented cost allocation method implemented by this engine.
        var costAllocationMethod: String = "Weighted Average"
    }

    /// Computes realized execution P&L from partial entries and exits using **weighted-average cost allocation**
    /// (average entry price plus pro-rata entry fee allocation; NOT FIFO).
    static func executions(_ supplement: TradeSupplement, direction: String) throws -> FillResult {
        guard direction == "Long" || direction == "Short" else {
            throw JournalError(message: L10n.tr("İşlem yönü Long veya Short olmalıdır.", en: "Trade direction must be Long or Short."))
        }
        guard supplement.pointValue > 0, supplement.pointValue.isFinite else {
            throw JournalError(message: L10n.tr("Puan değeri pozitif olmalıdır.", en: "Point value must be positive."))
        }
        var quantity = 0.0, cost = 0.0, realized = 0.0, slippage = 0.0, totalFees = 0.0
        var compared = 0
        let sign = direction == "Long" ? 1.0 : -1.0
        // Deterministic stable sort: preserves user input order when fills share the exact same timestamp.
        let ordered = supplement.fills.enumerated().sorted {
            $0.element.date == $1.element.date ? $0.offset < $1.offset : $0.element.date < $1.element.date
        }
        for (_, f) in ordered {
            guard f.quantity > 0, f.quantity.isFinite, f.price.isFinite, f.fee >= 0, f.fee.isFinite else {
                throw JournalError(message: L10n.tr("Geçersiz gerçekleşme kaydı.", en: "Invalid execution fill."))
            }
            let notional = sign * f.price * f.quantity * supplement.pointValue
            guard notional.isFinite else {
                throw JournalError(message: L10n.tr("Gerçekleşme tutarı sayısal sınırı aşıyor.", en: "Execution notional exceeds numeric bounds."))
            }
            totalFees += f.fee
            if f.side == "Entry" {
                cost += notional + f.fee
                quantity += f.quantity
            } else {
                guard f.side == "Exit", quantity > 0, f.quantity <= quantity + 1e-9 else {
                    throw JournalError(message: L10n.tr("Çıkış miktarı açık pozisyonu aşıyor.", en: "Exit quantity exceeds open position."))
                }
                let isFullClose = abs(quantity - f.quantity) <= 1e-9
                let exitQty = isFullClose ? quantity : f.quantity
                let exitNotional = sign * f.price * exitQty * supplement.pointValue
                let allocated = isFullClose ? cost : (cost / quantity * exitQty)
                realized += exitNotional - allocated - f.fee
                if isFullClose {
                    cost = 0
                    quantity = 0
                } else {
                    cost -= allocated
                    quantity = max(0, quantity - exitQty)
                }
            }
            if let expected = f.expectedPrice {
                guard expected.isFinite else {
                    throw JournalError(message: L10n.tr("Beklenen fiyat geçersiz.", en: "Invalid expected price."))
                }
                let fillSlip = sign * (f.side == "Entry" ? f.price - expected : expected - f.price) * f.quantity * supplement.pointValue
                guard fillSlip.isFinite else {
                    throw JournalError(message: L10n.tr("Slippage hesabı sayısal sınırı aşıyor.", en: "Slippage calculation exceeds numeric bounds."))
                }
                slippage += fillSlip
                compared += 1
            }
            guard realized.isFinite && cost.isFinite && quantity.isFinite else {
                throw JournalError(message: L10n.tr("Gerçekleşme hesaplaması sayısal taşmaya ulaştı.", en: "Execution calculation overflowed numeric bounds."))
            }
        }
        return FillResult(
            realized: realized,
            openQuantity: quantity,
            slippageCost: compared > 0 ? slippage : nil,
            comparedFills: compared,
            totalFees: totalFees,
            costAllocationMethod: "Weighted Average"
        )
    }

    struct RollingPoint: Identifiable, Equatable, Sendable {
        var id: Int; var date: Date; var expectancy: Double; var compliance: Double; var count: Int
    }

    static func rolling(_ trades: [TradeRecord], window: Int = 20) -> [RollingPoint] {
        guard window > 0, !trades.isEmpty else { return [] }
        let data = AnalyticsEngine.orderedByRealizedDate(trades)
        var result: [RollingPoint] = []
        result.reserveCapacity(data.count)
        var sumPnL = 0.0
        var validCount = 0
        for i in 0..<data.count {
            let entering = data[i]
            sumPnL += entering.netPnL
            if entering.compliant { validCount += 1 }
            if i >= window {
                let leaving = data[i - window]
                sumPnL -= leaving.netPnL
                if leaving.compliant { validCount -= 1 }
            }
            let currentCount = min(i + 1, window)
            result.append(RollingPoint(
                id: i,
                date: entering.realizedDate,
                expectancy: sumPnL / Double(currentCount),
                compliance: Double(validCount) / Double(currentCount) * 100,
                count: currentCount
            ))
        }
        return result
    }

    struct Underwater: Equatable, Sendable {
        var longestSeconds = 0.0
        var longestRecoveredSeconds: Double?
        var ongoing = false
        var missingExitCount = 0
    }

    static func underwater(_ trades: [TradeRecord]) -> Underwater {
        let data = AnalyticsEngine.orderedByRealizedDate(trades)
        guard let first = data.first else { return Underwater() }
        var value = Underwater()
        var equity = 0.0, peak = 0.0
        var peakDate = first.realizedDate
        var start: Date?
        for t in data {
            if !t.hasValidExitTimestamp { value.missingExitCount += 1 }
            let ts = t.realizedDate
            equity += t.netPnL
            if equity >= peak {
                if let start {
                    let elapsed = max(0, ts.timeIntervalSince(start))
                    value.longestSeconds = max(value.longestSeconds, elapsed)
                    value.longestRecoveredSeconds = max(value.longestRecoveredSeconds ?? 0, elapsed)
                }
                peak = equity
                peakDate = ts
                start = nil
            } else if start == nil {
                start = peakDate
            }
        }
        if let start, let lastDate = data.last?.realizedDate {
            value.ongoing = true
            value.longestSeconds = max(value.longestSeconds, max(0, lastDate.timeIntervalSince(start)))
        }
        return value
    }
}
