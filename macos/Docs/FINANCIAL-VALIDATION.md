# Journivex 7.0.0 — Financial Calculation Audit & Validation Report

- **Product:** Journivex 7.0.0 (`700`) · **Date:** 2026-12-18
- **Status:** **PASS** — All reference dataset assertions, chronological tests, breakeven commission tests, weighted-average execution tests, cash-flow separation tests, and numerical edge-case tests passed (`78/78` native XCTests, `17/17` SwiftPM core tests).

---

## 1. Financial Calculation Corrections Implemented in 7.0.0

### 1.1 Realized P&L & Drawdown Chronology
- **Problem Identified:** Earlier analytics sorted trades strictly by entry timestamp (`date`), causing overlapping trades whose exit sequence differed from their entry sequence to report inaccurate realized equity curves, realized drawdown depth, recovery durations, and realized daily/monthly P&L.
- **Correction:**
  - Added `TradeRecord.hasValidExitTimestamp` (`exitDate != nil && exitDate >= date`) and `TradeRecord.realizedDate` (`exitDate` when valid, falling back to `date` solely for aggregate sequence ordering without mutating or fabricating `exitDate`).
  - Split `AnalyticsEngine` ordering into `orderedByEntry(_:)` (deterministic `(date, id)`) for entry-based analytics (entry weekday, entry hour heatmap, session timing) and `orderedByRealizedDate(_:)` (deterministic `(realizedDate, date, id)`) for realized performance, equity curves, realized drawdown, underwater/recovery durations, rolling expectancy, monthly/quarterly summaries, calendar realized P&L, Dashboard periods, Historical Equity Lab, and PDF reports.
  - Added `Performance.missingExitTimestampCount`, `CurvePoint.hasExplicitExitDate`, `WorkstationAnalytics.Underwater.missingExitCount`, and `HistoricalEquityLabReport.missingExitTimestampCount` so missing exit timestamps are surfaced transparently in UI and PDFs without fabricating closing times.
- **Regression Test:** `AnalyticsTests.testRealizedExitChronologyForOverlappingTradesAndMissingExits` & `ReleaseCertificationTests.testAccountCashFlowSeparationAndDrawdownRulesConsistency`.

### 1.2 Separation of Outcome Classification & Monetary Accounting (Breakeven + Commissions)
- **Problem Identified:** Previously, manually classified breakeven trades (`isBreakeven == true`) carrying commissions or small slippage contributed to `netPnL` but were excluded from `grossProfit` and `grossLoss`, breaking the accounting identity `grossProfit - grossLoss == netPnL` and distorting `profitFactor`.
- **Correction:**
  - **Outcome Classification (mutually exclusive & exhaustive):**
    - `isBreakevenOutcome = isBreakeven || abs(netPnL) < 0.005`
    - `isWin = !isBreakevenOutcome && netPnL >= 0.005`
    - `isLoss = !isBreakevenOutcome && netPnL <= -0.005`
    - Partition invariant: `wins + losses + breakevens == count`.
    - `winRate = wins / count × 100`, `lossRate = losses / count × 100`, `breakevenRate = breakevens / count × 100`, `decidedWinRate = wins / (wins + losses) × 100` (nil via `decidedWinRateOptional` when `wins + losses == 0`).
  - **Monetary Accounting (strictly sign-based across ALL trades, including classified BE trades):**
    - `grossProfit = Σ netPnL` for all trades with `netPnL > 0`.
    - `grossLoss = Σ |netPnL|` for all trades with `netPnL < 0` (includes negative net commission results on breakeven trades).
    - **Exact Reconciliation:** `grossProfit - grossLoss == netPnL`.
    - `profitFactor = grossLoss > 0 ? grossProfit / grossLoss : nil`.
    - `expectancy = count > 0 ? netPnL / count : 0`.
  - **Classified Outcome Averages (matched numerators & denominators):**
    - `classifiedWinPnL = Σ netPnL` over `isWin`; `averageWinner = wins > 0 ? classifiedWinPnL / wins : 0`.
    - `classifiedLossPnL = Σ |netPnL|` over `isLoss`; `averageLoser = losses > 0 ? -classifiedLossPnL / losses : 0`.
    - `breakevenNetPnL = Σ netPnL` over `isBreakevenOutcome`.
    - **Exact Reconciliation:** `classifiedWinPnL - classifiedLossPnL + breakevenNetPnL == netPnL`.
    - `payoffRatio = (wins > 0 && losses > 0 && averageLoser < 0) ? averageWinner / |averageLoser| : nil`.
  - **Fee Refunds Note:** Trade-level `fees` are modeled strictly as non-negative costs (`validationError` rejects `fees < 0`; unvalidated negative/non-finite fees are sanitized to `0` so `netPnL` and `totalFees` stay reconciled). Account-level fee rebates/credits are recorded via `AccountCashFlow` (`Deposit`) so trading P&L remains cleanly separated from account cash flows.
- **Regression Tests:** `AnalyticsTests.testExplicitBreakevenExcludedFromWinsLossesAndTracksBERate` & `AnalyticsTests.testBreakevenCommissionAccountingAndNumericalRobustness`.

### 1.3 Execution Cost Allocation (Weighted Average — Not FIFO)
- **Audit Finding:** `WorkstationAnalytics.executions` implements **weighted-average cost allocation** with pro-rata entry fee allocation (NOT FIFO).
- **Correction & Hardening:**
  - Removed any inaccurate FIFO descriptions from documentation and labeled the UI panel in `TradeDetailView.swift` explicitly as **Execution Ledger (Weighted-Average Cost)**.
  - Added strict validation of `direction` (`"Long"` or `"Short"` only), exact full-close zeroing (`abs(quantity - f.quantity) <= 1e-9`) to prevent floating-point dust leakage on subsequent re-entries, numeric overflow checks, and `FillResult.costAllocationMethod = "Weighted Average"`.
- **Regression Tests:** `WorkstationTests.testScaleInOutFeesSlippageAndOverExit` & `ReleaseCertificationTests.testWeightedAverageExecutionAllocationComprehensive`.

### 1.4 Account Balance, Cash Flows & Drawdown Rule Consistency
- **Correction:**
  - `RiskSnapshot` now exposes both **`tradingBalance`** (`startingBalance + realizedTradingNetPnL`) and **`balance`** (`tradingBalance + totalDeposits - totalWithdrawals`), plus `verifiedClosedRealized`, `missingExitCount`, `maxLossBreached`, `dailyLossBreached`, and factual `unverifiedReason`.
  - Static and End-of-Day drawdown rules evaluate strictly on **trading-only balance** (manual deposits never mask a trading drawdown breach; withdrawals never trigger a false breach).
  - Rules requiring `Intraday equity` or histories with missing `exitDate` explicitly set `unverified = true` with a clear factual explanation.
  - Dashboard, Accounts & Records, and Historical Equity Lab display reconciled balances with explicit cash-flow vs. trading-only labels.
- **Regression Tests:** `ReleaseCertificationTests.testAccountRulesCashFlowsAcrossTimezonesAndDST` & `ReleaseCertificationTests.testAccountCashFlowSeparationAndDrawdownRulesConsistency`.

### 1.5 Multi-Currency Separation & Numerical Robustness
- Added `ExplorerResult.distinctCurrencies` and `isMultiCurrencyMixed` in `HistoricalAnalyticsEngine.explore` so Performance Explorer never sums un-converted multi-currency monetary totals across accounts with different currencies.
- Hardened `TradeRecord.netPnL`, `AnalyticsEngine.curve`, `correlation`, `rStandardDeviation`, `WorkstationAnalytics.rolling`, `underwater`, `executions`, and `HistoricalAnalyticsEngine.analyzeRDistribution` against `NaN`, infinity, negative fees, division by zero, `exitDate < date`, and extreme-value overflow.

---

## 2. Independent Reference Financial Certification

**Mandatory Reference Fixture:** Starting balance `\$50,000`, fixed recorded risk `\$500`, fees `\$0`, net outcomes `[+1250, -500, +1500, -500, 0, +1000, -500, +2000, -500, +750]`.

Verified identically across `AnalyticsEngine.performance`, `AnalyticsEngine.curve`, `HistoricalAnalyticsEngine.explore`, `HistoricalAnalyticsEngine.analyzeEquityAndDrawdown`, `HistoricalAnalyticsEngine.buildStrategyMetrics`, `WorkstationAnalytics.risk`, `JournalInsightsEngine.generate`, and generated PDF output (`ReleaseCertificationTests.testMandatoryFinancialReferenceDatasetAndBoundaries` & `testMultiCurrencyProtectionReferenceConsistencyAndFastSearch`):

| Metric | Expected | Verified Result | Status |
|---|---:|---:|---|
| Recorded trades | 10 | 10 | PASS |
| Wins / Losses / Breakeven | 5 / 4 / 1 | 5 / 4 / 1 | PASS |
| Gross profit | \$6,500.00 | \$6,500.00 | PASS |
| Gross loss | \$2,000.00 | \$2,000.00 | PASS |
| Net profit | \$4,500.00 | \$4,500.00 | PASS |
| Final balance | \$54,500.00 | \$54,500.00 | PASS |
| Win rate (incl. BE) | 50.0000% | 50.0000% | PASS |
| Win rate (excl. BE) | 55.5556% | 55.5556% | PASS |
| Profit factor | 3.25 | 3.25 | PASS |
| Average winner | \$1,300.00 | \$1,300.00 | PASS |
| Average loser magnitude | \$500.00 | \$500.00 | PASS |
| Payoff ratio | 2.60 | 2.60 | PASS |
| Historical expectancy | \$450.00 | \$450.00 | PASS |
| Total R / Average R | 9.00R / 0.90R | 9.00R / 0.90R | PASS |
| Maximum realized drawdown | \$500.00 | \$500.00 | PASS |
| Historical return | 9.00% | 9.00% | PASS |

All boundary cases (empty history, all wins, all losses, all breakeven, missing risk, missing exit timestamps, negative/invalid fees, non-finite `NaN`/`Inf`, extreme values, duplicate backup IDs, partial exits, multi-currency accounts, timezone/DST transitions) passed with explicit `nil`/undefined handling and zero fabricated defaults.
