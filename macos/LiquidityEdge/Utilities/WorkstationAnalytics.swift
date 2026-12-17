import Foundation

struct RiskSnapshot: Equatable {
    var balance: Double
    var realized: Double
    var totalDeposits: Double = 0
    var totalWithdrawals: Double = 0
    var totalFees: Double = 0
    var today: Double
    var days: Int
    var todayCount: Int
    var floor: Double?
    var remaining: Double?
    var dailyRemaining: Double?
    var consistency: Double?
    var unverified: Bool
    var historicalBreach: Bool
    var oversizedTrades: Int
    var dailyCountBreaches: Int
}

/// Pure deterministic historical account record, execution fill, rolling metric, and realized underwater engine.
/// Contains zero predictive simulations, zero Monte Carlo forecasts, and zero risk recommendations.
enum WorkstationAnalytics {
    /// Balance limits are based on realized closes; missing exits cannot be
    /// assigned to a settlement day and explicitly make verification incomplete.
    static func risk(
        _ trades: [TradeRecord],
        account: TradingAccount,
        calendar: Calendar,
        now: Date = Date(),
        cashFlows: [AccountCashFlow] = []
    ) -> RiskSnapshot {
        let closedPairs: [(trade: TradeRecord, exitDate: Date)] = trades.compactMap { trade in
            guard let exit = trade.exitDate, exit <= now else { return nil }
            return (trade, exit)
        }.sorted { lhs, rhs in
            lhs.exitDate == rhs.exitDate ? AnalyticsEngine.compareUUID(lhs.trade.id, rhs.trade.id) : lhs.exitDate < rhs.exitDate
        }
        let groups = Dictionary(grouping: closedPairs) { calendar.startOfDay(for: $0.exitDate) }
        let dayPnL = groups.mapValues { pairs in
            pairs.reduce(0.0) { $0 + ($1.trade.netPnL.isFinite ? $1.trade.netPnL : 0.0) }
        }
        let today = calendar.startOfDay(for: now), rules = account.rules
        let total = closedPairs.reduce(0.0) { $0 + ($1.trade.netPnL.isFinite ? $1.trade.netPnL : 0.0) }
        let totalFees = trades.reduce(0.0) { $0 + (($1.fees.isFinite && $1.fees >= 0) ? $1.fees : 0.0) }

        let accountFlows = cashFlows.filter { $0.accountID == account.id && $0.date <= now }
        let deposits = accountFlows.filter { $0.kind == "Deposit" }.reduce(0.0) { $0 + ($1.amount.isFinite ? max(0, $1.amount) : 0) }
        let withdrawals = accountFlows.filter { $0.kind == "Withdrawal" }.reduce(0.0) { $0 + ($1.amount.isFinite ? max(0, $1.amount) : 0) }

        var peak = account.startingBalance, balance = account.startingBalance, breach = false
        for day in groups.keys.sorted() {
            let floor = rules.maximumLoss.map { (rules.drawdownMethod == "End of day" ? peak : account.startingBalance) - $0 }
            var daily = 0.0
            for pair in groups[day] ?? [] {
                let pnl = pair.trade.netPnL.isFinite ? pair.trade.netPnL : 0.0
                balance += pnl; daily += pnl
                if let floor, balance < floor { breach = true }
                if let loss = rules.dailyLoss, daily < -loss { breach = true }
            }
            // Today's closing balance is not an end-of-day high watermark yet.
            if day < today { peak = max(peak, balance) }
        }
        let floor = rules.drawdownMethod == "Intraday equity" ? nil : rules.maximumLoss.map { (rules.drawdownMethod == "End of day" ? peak : account.startingBalance) - $0 }
        let todayTrades = trades.filter { calendar.isDate($0.date, inSameDayAs: now) }
        let entryGroups = Dictionary(grouping: trades) { calendar.startOfDay(for: $0.date) }
        let tradingBalance = account.startingBalance + total
        let recordedBalance = tradingBalance + deposits - withdrawals

        return RiskSnapshot(
            balance: recordedBalance,
            realized: total,
            totalDeposits: deposits,
            totalWithdrawals: withdrawals,
            totalFees: totalFees,
            today: dayPnL[today] ?? 0,
            days: groups.count,
            todayCount: todayTrades.count,
            floor: floor,
            remaining: floor.map { tradingBalance - $0 },
            dailyRemaining: rules.dailyLoss.map { $0 + (dayPnL[today] ?? 0) },
            consistency: total > 0 ? max(0, dayPnL.values.max() ?? 0) / total * 100 : nil,
            unverified: trades.contains { $0.exitDate == nil } || rules.drawdownMethod == "Intraday equity",
            historicalBreach: breach && rules.drawdownMethod != "Intraday equity",
            oversizedTrades: rules.riskPerTrade.map { cap in trades.filter { ($0.riskDollars ?? 0) > cap }.count } ?? 0,
            dailyCountBreaches: rules.dailyTradeCount.map { cap in entryGroups.values.filter { $0.count > cap }.count } ?? 0
        )
    }

    struct FillResult {
        var realized: Double
        var openQuantity: Double
        var slippageCost: Double?
        var comparedFills: Int
    }

    static func executions(_ supplement: TradeSupplement, direction: String) throws -> FillResult {
        var quantity = 0.0, cost = 0.0, realized = 0.0, slippage = 0.0, compared = 0
        let sign = direction == "Long" ? 1.0 : -1.0
        guard supplement.pointValue > 0, supplement.pointValue.isFinite else { throw JournalError(message: "Puan değeri pozitif olmalı.") }
        // Stable input order for fills sharing a timestamp; a user can explicitly
        // enter entry before exit without random UUID ordering changing inventory.
        let ordered = supplement.fills.enumerated().sorted { $0.element.date == $1.element.date ? $0.offset < $1.offset : $0.element.date < $1.element.date }
        for (_, f) in ordered {
            guard f.quantity > 0, f.quantity.isFinite, f.price.isFinite, f.fee >= 0, f.fee.isFinite else { throw JournalError(message: "Geçersiz gerçekleşme.") }
            if f.side == "Entry" { cost += sign * f.price * f.quantity * supplement.pointValue + f.fee; quantity += f.quantity }
            else {
                guard f.side == "Exit", f.quantity <= quantity + 1e-9, quantity > 0 else { throw JournalError(message: "Çıkış miktarı açık pozisyonu aşıyor.") }
                let allocated = cost / quantity * f.quantity
                realized += sign * f.price * f.quantity * supplement.pointValue - allocated - f.fee
                cost -= allocated; quantity = max(0, quantity - f.quantity)
            }
            if let expected = f.expectedPrice {
                guard expected.isFinite else { throw JournalError(message: "Beklenen fiyat geçersiz.") }
                slippage += sign * (f.side == "Entry" ? f.price - expected : expected - f.price) * f.quantity * supplement.pointValue; compared += 1
            }
        }
        return FillResult(realized: realized, openQuantity: quantity, slippageCost: compared > 0 ? slippage : nil, comparedFills: compared)
    }

    struct RollingPoint: Identifiable, Equatable {
        var id: Int; var date: Date; var expectancy: Double; var compliance: Double; var count: Int
    }

    static func rolling(_ trades: [TradeRecord], window: Int = 20) -> [RollingPoint] {
        guard window > 0, !trades.isEmpty else { return [] }
        let data = AnalyticsEngine.ordered(trades)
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
                date: entering.date,
                expectancy: sumPnL / Double(currentCount),
                compliance: Double(validCount) / Double(currentCount) * 100,
                count: currentCount
            ))
        }
        return result
    }

    struct Underwater: Equatable {
        var longestSeconds = 0.0
        var longestRecoveredSeconds: Double?
        var ongoing = false
    }

    static func underwater(_ trades: [TradeRecord]) -> Underwater {
        let data = AnalyticsEngine.ordered(trades)
        guard let first = data.first else { return Underwater() }
        var value = Underwater(), equity = 0.0, peak = 0.0, peakDate = first.date, start: Date?
        for t in data {
            equity += t.netPnL
            if equity >= peak {
                if let start { let elapsed = t.date.timeIntervalSince(start); value.longestSeconds = max(value.longestSeconds, elapsed); value.longestRecoveredSeconds = max(value.longestRecoveredSeconds ?? 0, elapsed) }
                peak = equity; peakDate = t.date; start = nil
            } else if start == nil { start = peakDate }
        }
        if let start, let lastDate = data.last?.date { value.ongoing = true; value.longestSeconds = max(value.longestSeconds, lastDate.timeIntervalSince(start)) }
        return value
    }
}
