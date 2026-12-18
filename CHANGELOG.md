# Changelog

All notable changes to **Logverna** (macOS) are documented here.

## [7.0.0] (Build 701) — Final Mac App Store Release Candidate (2026-12-18)

First public Mac App Store submission candidate under the final **Logverna** product identity (`Logverna`, EN subtitle `Trading Journal & Analytics`, TR subtitle `İşlem Günlüğü ve Analiz`, slogan *"Track. Review. Improve."*). *Build 700 passed Apple pre-submission validation under a prior working title and was never published or submitted for review; Build 701 applies final Logverna branding.*

### Brand, Project & Distribution Finalization
- Completed full product rebranding to **Logverna**: `Logverna.app`, `Logverna.xcodeproj`, `Logverna.xcscheme`, `macos/Logverna/`, `LogvernaApp.swift`, `Logverna.entitlements`, `LogvernaCore` SwiftPM package, PDF reports, export filenames, notifications, localization, documentation, and regenerated 20 opaque RGB `2880 × 1800` App Store screenshots (`10 en-US + 10 tr`).
- Preserved registered Bundle Identifier (`com.liquidityedge.journal`), Swift module name (`LiquidityEdge` for SwiftData entity compatibility), SwiftData schema (`JournalSchemaV1` → `JournalSchemaV2`), local storage container path, legacy `UserDefaults` keys, and JSON/CSV backup compatibility so existing local journals upgrade seamlessly without data loss.
- Standardized distribution exclusively for **Mac App Store** (`macOS 14.0+`, Universal `arm64 + x86_64`, App Sandbox, Hardened Runtime, zero network entitlement). Removed obsolete direct-download DMG/PKG packaging, automatic GitHub binary release jobs, Developer ID CI signing scripts, and legacy cross-platform documentation.
- Updated all in-app Privacy, Support, Repository, Issues, EULA, and email (`tradingmangtay@gmail.com`) links across Settings, About, and the Help menu, and strengthened Turkish KVKK voluntary-support disclosures in `PRIVACY.md`.

### Complete Removal of AI, Machine Learning & Financial Recommendations
- Architecturally removed all AI, ML, predictive modeling, Monte Carlo future equity simulation, Kelly/Quarter-Kelly risk sizing, AI Coach, AI Filter counterfactual replay, and personalized financial recommendation code and UI.
- Deleted obsolete source modules: `EdgeMLEngine.swift`, `StrategyIntelligenceEngine.swift`, `ResearchLabView.swift`, `QuantView.swift` (5,769 lines removed).
- Added consistent English and Turkish non-advisory informational scope notices across Settings → About, analytics views, account rules, and all PDF report footers.

### Deterministic Historical Analytics & Workstation Features
- **12-Section Native `NavigationSplitView`:** Overview, Trading Journal, Calendar, Daily Planner, Performance Analytics, Journal Insights, Strategy Studio, Trade Review, Playbook, Accounts & Records, Reports & Exports, and Settings.
- **Historical Performance Explorer:** 14 deterministic filter dimensions, 16 reproducible historical metrics, multi-currency safety guard, and source-record drill-down.
- **Journal Insights:** Grounded factual summary cards with exact sample sizes, period bounds, record quality completeness auditing, and click-to-inspect source trades.
- **Strategy Studio:** Neutral side-by-side comparison of strategies with sample-size notes, Wilson 95% confidence intervals, normalized cumulative curves, and outcome histograms.
- **Trade Review Studio:** 6-question retrospective review workflow, timestamp + user-screenshot timeline, tags, and self-assigned review grades.
- **Daily Planner, Process Tracker & Reflection Journal:** Fully user-controlled daily planning templates, copy-previous-plan, transparent completion formulas (`completed / total × 100`), and descriptive personal reflection summaries.
- **Historical Equity & Drawdown Lab:** Realized equity curve, high-water mark, underwater drawdown episodes, recovery durations, quarterly performance, return & R-multiple histograms, and period comparison.
- **Reports & Exports:** 7 native local PDF templates (Daily, Weekly, Monthly, Account History, Strategy Comparison, Trade Review, Annual Historical Summary), full JSON backup/restore, and CSV import/export.
- **Interactive 10-Step Product Tour:** Rewritten for Logverna on an isolated synthetic Demo Workspace with keyboard navigation, Reduce Motion, and VoiceOver support.

### Financial Calculation Corrections & Numerical Hardening
- **Realized Exit Chronology:** Realized equity curves, realized drawdown, recovery durations, high-water marks, rolling expectancy, and realized daily/monthly P&L now sort and timestamp by actual recorded `exitDate` (with deterministic `(realizedDate, entryDate, id)` tie-breaking), while keeping entry timestamps for entry timing, session, and weekday analysis. Missing exit timestamps are tracked explicitly without fabricating closing times.
- **Breakeven & Commission Accounting:** Separated outcome classification (`wins`, `losses`, `breakevens`) from monetary accounting (`grossProfit`, `grossLoss`, `profitFactor`). Manually classified breakeven trades with non-zero commissions or slippage contribute their actual monetary result to `grossLoss`/`grossProfit` and `profitFactor`, guaranteeing `grossProfit - grossLoss == netPnL` while keeping `averageWinner`/`averageLoser` denominators strictly aligned with classified wins/losses.
- **Weighted-Average Execution Allocation:** Audited and hardened partial-fill calculations (`WorkstationAnalytics.executions`), fixing full-close floating-point precision, validating direction and numeric overflow bounds, and accurately documenting the method as **Weighted-Average Cost Allocation** (not FIFO).
- **Cash-Flow & Account Rule Consistency:** Explicitly separated **Trading-Only Balance** (`startingBalance + realizedTradingNetPnL`) from **Cash-Flow-Adjusted Recorded Balance** (`+ deposits − withdrawals`) across Dashboard, Accounts & Records, and Equity Lab; drawdown rules evaluate strictly on trading-only balance and surface explicit factual reasons when rules cannot be verified from historical data.
- **Multi-Currency Protection & Numerical Safety:** Added multi-currency detection in Performance Explorer to prevent un-converted cross-currency monetary summation; hardened all engines against `NaN`, infinity, negative fees, division by zero, and invalid `exitDate < date`.

### Performance, Stability & Localization Polish
- Eliminated search cache thrashing on large journals (`NSCache` raised to 65,536 entries), added a fast UTF-8 ASCII/Turkish normalizer with literal byte search, cached filtered/sorted table rows and distinct filter option lists, and added search input debouncing on large datasets.
- Eliminated unsafe force unwraps across calendar, insights, review, chart, demo, and localization modules.
- Completed English and Turkish localization across all production views and generated fresh 10-screen English and 10-screen Turkish Retina (`2880 × 1800`) App Store screenshots.

### Known Limitations
- Local-only storage on a single Mac (no cloud sync; use JSON backups to transfer data between Macs).
- Historical closed-trade analytics only; live intraday brokerage equity rules cannot be verified without a broker feed.
- Intel (`x86_64`) architecture is compiled and verified via `lipo`, while runtime testing was performed on Apple Silicon (`arm64`) hardware.
- Formal worldwide legal trademark clearance for the name "Logverna" has not been completed; preliminary public searches (App Store, GitHub, and web) found no exact match (see `THIRD-PARTY-NOTICES.md` and `macos/Docs/FINAL-POLICY-AUDIT.md`).
