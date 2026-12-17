# Journivex 7.0.0 — Deterministic Historical Analytics & Feature Architecture Report

- **Product:** Journivex (`Journivex: Trading Journal`)
- **Version / Build:** `7.0.0` (`700`)
- **Date:** 2026-12-17
- **Core Architectural Principle:** 100% deterministic, reproducible, retrospective calculations directly from user-recorded historical journal entries. Zero AI, zero ML, zero predictive forecasts, zero personalized financial recommendations.

---

## 1. New 12-Destination Native macOS Navigation (`NavigationSplitView`)

| Group | # | Destination | Shortcut | View / Module |
|---|---:|---|---|---|
| **Workspace** | 1 | Overview | `⌘1` | `DashboardView` (customizable historical KPIs, cumulative PnL curve, monthly summary, commissions, journal/review completion, daily notes, recent trades) |
| **Workspace** | 2 | Trading Journal | `⌘2` | `TradesView` (sortable native `Table`, toggleable right-side `TradeInspectorView`, Screenshot Gallery, Missed Trades tab, Saved Filters, Batch Tagging, explicit Duplicate Confirmation, Undo) |
| **Workspace** | 3 | Calendar | `⌘3` | `CalendarView` (daily PnL/R, trade counts, weekly/monthly totals, journal & review completion dots, custom notes & tags for trading and non-trading days, day drill-down) |
| **Workspace** | 4 | Daily Planner | `⌘4` | `PlanningView` (4 tabs: user-controlled Daily Planner + Copy Previous Plan + Reusable Plan Templates, Process Tracker, Behavior & Reflection Journal, Checklist Templates) |
| **Analysis** | 5 | Performance Analytics | `⌘5` | `AnalyticsHubView` (6 tabs: **Performance Explorer**, **Equity & Drawdown Lab**, **Breakdowns**, **Setup Analysis**, **Statistics & Definitions**, **Mistakes**) |
| **Analysis** | 6 | Journal Insights | `⌘6` | `JournalInsightsView` (deterministic factual insight cards with click-to-drill-down source records, monthly/instrument/strategy/session breakdowns, rule adherence, record quality completeness, missing-info drill-down, tag frequency) |
| **Analysis** | 7 | Strategy Studio | `⌘7` | `StrategyStudioView` (multi-select 2+ strategies, neutral side-by-side comparison table, Wilson 95% confidence intervals, normalized historical cumulative curve, outcome histogram, per-strategy R distribution & session/instrument splits) |
| **Analysis** | 8 | Trade Review | `⌘8` | `TradeReviewStudioView` (review queue All/Unreviewed/Reviewed, factual trade header, retrospective visual timeline from recorded timestamps & user screenshots, 6-question structured retrospective form, self-assigned grade, custom tags, plus Period Reviews tab) |
| **Management** | 9 | Playbook | `⌘9` | `PlaybookView` (personal strategy descriptions, rules, checklists, ideal screenshots, linked historical trades, neutral descriptive stats) |
| **Management** | 10 | Accounts & Records | `⌘0` | `AccountRiskView` (multi-account Personal/Evaluation/Funded/Custom, factual starting balance + realized PnL + deposits/withdrawals + fees, user-configured rule comparisons, explicit unverifiable intraday-equity labeling) |
| **Management** | 11 | Reports & Exports | — | `ReportsExportsView` (7 native PDFKit historical report templates with optional screenshots & transparent metric definitions, JSON backup/restore compatible with Liquidity Edge, CSV export/import) |
| **Management** | 12 | Settings | `⌘,` | `SettingsView` (General, Appearance, Trading Preferences, Accounts, Data & Backups, Keyboard Shortcuts, Privacy, About) |

Additionally, users can right-click any sidebar item to pin/unpin it in a **Favorites** group at the top of the sidebar (`workspace.favoritePages`).

---

## 2. New Deterministic Analytical Engines

### 2.1 `HistoricalAnalyticsEngine.swift`
1. **14-Dimension Historical Performance Explorer (`explore`):**
   - Filters: Date range (`fromDate`/`toDate`), Account, Instrument, Strategy, Session, Direction, Day of week, Outcome (`Win`/`Loss`/`Breakeven`), User tags, Confirmations, Holding duration min/max (minutes), Recorded risk min/max, Mistakes, Rule adherence (`Followed Plan` / `Rule Violation`), plus free-text search.
   - Outputs 16 exact reproducible metrics: Trade Count, Win Rate (+ Excl. BE), Loss Rate, Breakeven Rate, Net PnL, Gross Profit/Loss, Average Win, Average Loss, Profit Factor, Payoff Ratio, Historical Expectancy, Average R, Total R, Maximum Realized Drawdown, Total Commissions, Average Holding Time, and Historical Win/Loss Streaks — plus direct drill-down to matched `TradeRecord` items.
2. **Historical Equity & Drawdown Lab (`analyzeEquityAndDrawdown` & `comparePeriods`):**
   - Computes realized cumulative PnL, historical recorded balance, historical High-Water Mark (HWM), realized underwater curve, individual drawdown episodes with peak-to-trough depth, drawdown duration, recovery duration, ongoing drawdown status, largest recorded gain/loss, longest win/loss streaks, quarterly performance table, historical return histogram bins, and descriptive 8-bin R-multiple distribution (mean, median, std dev, skewness — **zero** future streak forecasts or Monte Carlo projections).
   - Includes user-selectable **Historical Period A vs Period B** comparison (`DateInterval` A vs `DateInterval` B).
3. **Historical Strategy Comparison (`buildStrategyMetrics` & `outcomeHistogram`):**
   - Compares any 2+ user strategies neutrally using sample size (`n`), net PnL, Win Rate + **Wilson 95% Confidence Interval**, Average R / Total R, Profit Factor, Payoff Ratio, Expectancy, Max Realized Drawdown, Average Holding Duration, Commission Costs, Rule Adherence %, normalized progress curve (`0–100%`), outcome histogram, session/instrument distributions, and neutral sample-size notes (`n < 15`, `15–29`, `30+`). Never labels a strategy as recommended or outputs capital allocation percentages.

### 2.2 `JournalInsightsEngine.swift`
- Deterministic aggregation only (no chatbot, no LLM, no NLP simulation).
- Generates grounded factual insight cards (total recorded trades, top session share, rule-violation combined net PnL, average recorded holding duration, unreviewed trade count, most frequently used strategy, recorded commission totals, and journal record completeness).
- Every insight card carries its exact `sampleSize`, `periodLabel`, and `matchingTradeIDs: [UUID]` so clicking any card immediately inspects the exact source records.
- Includes transparent **Record Quality** formula (`checksPassed / (totalTrades × 5) × 100`) across 5 factual fields (reviewed, rationale/notes, risk/R, exit timestamp, screenshot) plus missing-information drill-down and deterministic tie-broken breakdowns.

### 2.3 `ProcessTrackerEngine.swift`
- Tracks 6 built-in factual journaling habits (`completed_entry`, `attached_screenshot`, `recorded_rationale`, `completed_review`, `followed_checklist`, `recorded_emotion`) plus unlimited user-defined custom process rules.
- Every rule shows its exact transparent formula: `passedCount / totalCount × 100 = XX.X%` and never interprets completion rates as trade quality prediction, profit probability, market edge, or psychological diagnosis.
- Includes non-diagnostic, non-causal **Behavior & Reflection Journal** descriptive summaries (`summarizeReflections`): averages of user-entered focus/stress/confidence/sleep ratings, top recorded emotional states, self-identified mistake frequencies, and historical emotion groupings with explicit sample sizes and non-causal wording.

---

## 3. Financial Calculation Reference Verification (Section 28)

Verified in `ReleaseCertificationTests.testMandatoryFinancialReferenceDatasetAndBoundaries` (executed and passed across Native XCTest, TSan, ASan, and MTC):

- **Reference Inputs:** Starting balance `$50,000`, fixed recorded risk `$500`, 10 recorded outcomes `[1250, -500, 1500, -500, 0, 1000, -500, 2000, -500, 750]`, fees `$0`.

| Metric | Expected | Verified Result | Status |
|---|---:|---:|---|
| Recorded Trades | 10 | 10 | PASS |
| Wins / Losses / Breakevens | 5 / 4 / 1 | 5 / 4 / 1 | PASS |
| Gross Profit / Gross Loss | $6,500 / $2,000 | $6,500.00 / $2,000.00 | PASS |
| Net Profit / Final Balance | $4,500 / $54,500 | $4,500.00 / $54,500.00 | PASS |
| Win Rate / Win Rate Excl. BE | 50.0% / 55.5556% | 50.0% / 55.5556% | PASS |
| Profit Factor | 3.25 | 3.25 | PASS |
| Average Win / Average Loss | $1,300 / $500 | $1,300.00 / $500.00 | PASS |
| Payoff Ratio | 2.6 | 2.6 | PASS |
| Historical Expectancy | $450 | $450.00 | PASS |
| Total R / Average R | 9.0R / 0.9R | 9.0R / 0.9R | PASS |
| Max Realized Drawdown | $500 | $500.00 | PASS |
| Historical Return | 9.0% | 9.0% | PASS |

**Additional Boundary Scenarios Tested & Verified (All PASS):**
- Empty history (`profitFactor == nil`, `payoffRatio == nil`, `averageR == nil`, `recoveryFactor == nil`)
- All wins (`profitFactor == nil`, `payoffRatio == nil` — explicitly undefined, never fabricated)
- All losses (`profitFactor == 0`, `winRate == 0`)
- All breakeven (`breakevenRate == 100%`, explicit `isBreakeven` excluded from wins/losses even with fees)
- Missing risk & missing exit timestamp (`averageR == nil`, `averageDuration == nil`, `unverified == true` for rule limits)
- Partial exits & commissions (`WorkstationAnalytics.executions` FIFO realized PnL = `$592.00`, `openQuantity == 0`)
- Account cash flows (`AccountCashFlow` deposits/withdrawals update recorded balance separately from realized trading PnL)
- Multi-account isolation (`scopedTrades` & `scopedPerformance` strictly scoped per selected account)
- Duplicate IDs (rejected cleanly by `BackupService.validate`)
- Non-finite values (`NaN`/`Infinity` rejected by `validationError`, safely ignored in `AnalyticsEngine`)
- Extreme values (`+$10,000,000` / `-$5,000,000` remain finite without overflow)
- Timezone & Spring-Forward DST transitions (`America/New_York`, `Europe/Istanbul`, `UTC`)
