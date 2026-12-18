# Logverna 7.0.0 — Final Policy, AI Removal & Trademark Audit

- **Product:** Logverna · Version `7.0.0` (`701`) · Bundle ID `com.liquidityedge.journal`
- **Audit Date:** 2026-12-18

---

## 1. Exhaustive AI, ML & Financial Recommendation Removal Audit

A fresh static source scan, dependency inspection, UI review, PDF output audit, and automated regression test (`ReleaseCertificationTests.testAIRemovalStaticAndRuntimeRegressionSuite`) confirmed **zero active AI, ML, predictive modeling, or investment advisory functionality** in the application or distributed binary.

### 1.1 Deleted Source Modules (Removed From Disk, Target & Binary)
| Deleted File | Lines Removed | Former Responsibility | Replacement |
|---|---:|---|---|
| `Utilities/EdgeMLEngine.swift` | 3,106 | Logistic/Ridge Regression, Empirical Bayes ensemble, walk-forward AUC/Brier, CUSUM regime, AI Coach chatbot, AI Autopsy, AI Daily Plan, k-NN prediction | `HistoricalAnalyticsEngine.swift`, `JournalInsightsEngine.swift`, `ProcessTrackerEngine.swift` (100% deterministic) |
| `Utilities/StrategyIntelligenceEngine.swift` | 1,303 | AI Health/Decay scoring, Counterfactual AI Filter replay, Quarter-Kelly / Full-Kelly Risk Frontier, loss-streak forecasting | Non-predictive descriptive statistics (Wilson 95% CI, descriptive R histogram) ported into `HistoricalAnalyticsEngine.swift` |
| `Views/ResearchLabView.swift` | 1,027 | "Research & AI" workspace, AI Coach chatbot UI, ML Discovery, Counterfactual simulator | `PerformanceExplorerView.swift` & `JournalInsightsView.swift` |
| `Views/QuantView.swift` | 333 | Predictive Monte Carlo equity fan charts, Risk-of-Ruin & Kelly Frontier UI | `HistoricalEquityLabView.swift` |
| **Total Removed** | **5,769** | | |

### 1.2 Cleaned Retained Modules
- `WorkstationAnalytics.swift`: Removed Monte Carlo resampling (`simulate`, `Simulation`, `PercentilePoint`, RNG). Retained only deterministic closed-trade account rule comparison, weighted-average fill accounting, rolling historical expectancy, and realized underwater duration.
- `JournalStore.swift`, `KillzoneClockEngine.swift`, `PDFReportService.swift`, `PerformanceCharts.swift`, `AnalyticsView.swift`, `PlanningView.swift`, `ReviewsView.swift`, `PlaybookView.swift`, `TradeEditorView.swift`, `TradeDetailView.swift`, `TradesView.swift`, `AccountRiskView.swift`, `MenuBarAssistantView.swift`, `DashboardView.swift`, `RootView.swift`, `ProductTourEngine.swift`, `SettingsView.swift`, `WelcomeExperienceView.swift`, `Localization.swift`: All AI/ML caches, regime risk multipliers, Kelly risk recommendations, AI review draft buttons, live keystroke predictions, and AI Coach tour steps were removed.
- **Linked Frameworks Check:** Zero links to `CoreML`, `CreateML`, `NaturalLanguage`, or third-party AI SDKs. Zero `URLSession` or `NWConnection` network calls.

### 1.3 Permitted Historical & Descriptive Functionality (Scope Distinction)
- Ordinary user-entered journal fields (`stopLoss`, `takeProfit`, `positionSize`, `riskDollars`, `direction`) remain factual user records; the app never calculates or suggests values for upcoming trades.
- Historical descriptive statistics (win rate, Wilson 95% confidence interval for historical binomial proportion, profit factor, payoff ratio, realized drawdown, historical R-multiple distribution, user-defined account limit comparisons) describe recorded past data only and carry consistent bilingual non-advisory scope notices.

### 1.4 Passive Legacy Technical Identifiers Retained (Data & Container Continuity)
| Retained Identifier | Exact Value | Technical Justification |
|---|---|---|
| Registered Bundle ID | `com.liquidityedge.journal` (tests: `.tests`) | Registered App Store Connect app record and macOS App Sandbox container (`~/Library/Containers/com.liquidityedge.journal`). Must not change. |
| App Swift Module Name | `PRODUCT_MODULE_NAME = LiquidityEdge` | Preserves SwiftData `@Model` entity class prefixes (`LiquidityEdge.Trade`, `Setup`, `Instrument`, `CustomRule`, `Review`, `TradeScreenshot`, `WorkspaceDocument`) so existing SQLite stores decode without migration failure. |
| Local Store & Backup Subfolder | `Application Support/LiquidityEdge/Journal.store` & `Journal-Backups/` | Opens existing local journal databases and snapshots without creating a second database. |
| Onboarding & Tour `UserDefaults` Keys | `journal.started`, `liquidityedge.onboarding.welcomeSeen`, `liquidityedge.tour.*` | Preserves onboarding/tour completion state so existing users are not forced back into first-launch onboarding after rebranding. |
| Passive Migration Aliases | `JournalPage.fromPersistedRaw(_:)`, `JournalApplicationDelegate.isMainAppWindow(_:)`, `WorkspaceState` `decodeIfPresent` | Safely migrates persisted route names, macOS window-restoration state, and older JSON backups without affecting analytics or user-facing branding. |

---

## 2. Informational Scope Notice Consistency

Verified identical bilingual scope notices across Settings → About, Historical Equity & Drawdown Lab, Performance Explorer, Journal Insights, Strategy Studio, Accounts & Records, all 7 PDF report footers, README, PRIVACY, SUPPORT, and App Store metadata:

- **English:** *"Logverna is a personal trading journal and historical performance analytics application. It does not provide investment advice, trading signals, brokerage services or personalized financial recommendations. Historical results do not guarantee future performance."*
- **Turkish:** *"Logverna, kişisel işlem günlüğü ve geçmiş performans analizi uygulamasıdır. Yatırım tavsiyesi, işlem sinyali, aracılık hizmeti veya kişiselleştirilmiş finansal öneri sunmaz. Geçmiş sonuçlar gelecekteki performansı garanti etmez."*

---

## 3. Preliminary Brand & Trademark Review (`Logverna`)

> [!IMPORTANT]
> A preliminary public search is **not** worldwide or national legal trademark clearance. Formal legal clearance across official trademark registers requires qualified trademark counsel.

- **Search Date:** 2026-12-18
- **Sources Searched:**
  1. **Apple App Store (live iTunes Search API across macOS & iOS software):** Queries `"Logverna"` and `"Logvera"`.
  2. **GitHub Public Repository Index (`gh search repos`):** Queries `Logverna` and `Logvera`.
  3. **General Public Web Search (covering indexed web, software, and public USPTO/EUIPO/WIPO/TÜRKPATENT references):** Queries `"Logverna"`, `"Logverna" app OR software OR trademark OR trading`, and `"Logvera" OR "Logvern" OR "Logverna" software OR finance OR trading OR journal`.
- **Exact Name Matches (`"Logverna"`):**
  - Apple App Store: **0** software/app matches (only unrelated audio tracks: `Loverna`, `Lover N.A`).
  - GitHub Repositories: **0** repositories.
  - General Web / Publicly Indexed Trademark References: **0** exact matches found.
- **Similar / Phonetically Close Names Noted (Transparent Disclosure):**
  - **`Logvera` (missing the `n`):** 7 small personal/hobby GitHub repositories (e.g., ICT/logging/sentiment tools; none are trading journals or App Store apps).
  - **`Loverna` / `Loevera`:** Unrelated music tracks on iTunes.
- **Search Limitations:** Public API and web indexing do **not** replace direct official database clearance searches in live USPTO TSDR, EUIPO/TMview, WIPO Global Brand Database, and TÜRKPATENT registers (including pending applications, Nice Classes 9, 36, and 42, phonetic/figurative similarity scoring, and unregistered common-law marks). Formal trademark clearance remains a separate legal step for the developer.

---

## 4. Source Ownership & Licensing Policy

- **Copyright © 2026 Edip Mangtay. All rights reserved.**
- No open-source license has been added. See root [THIRD-PARTY-NOTICES.md](../../THIRD-PARTY-NOTICES.md).
- Zero unauthorized third-party code, fonts, icons, or course materials are redistributed.
