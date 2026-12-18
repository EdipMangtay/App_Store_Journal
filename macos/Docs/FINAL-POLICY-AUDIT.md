# Journivex 7.0.0 — Final Policy, AI Removal & Trademark Audit

- **Product:** Journivex (`Journivex: Trading Journal`) · Version `7.0.0` (`700`) · Bundle ID `com.liquidityedge.journal`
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

### 1.4 Passive Legacy Migration Identifiers Retained
- Bundle ID `com.liquidityedge.journal`, Swift module `LiquidityEdge`, local subfolder `Application Support/LiquidityEdge/Journal.store`, legacy `UserDefaults` onboarding flags (`liquidityedge.onboarding.welcomeSeen`, `liquidityedge.tour.*`, `journal.started`), and `JournalPage.fromPersistedRaw(_:)` page-name fallback mapping are retained exclusively for seamless existing-user migration and have zero influence on analytics or recommendations.

---

## 2. Informational Scope Notice Consistency

Verified identical bilingual scope notices across Settings → About, Historical Equity & Drawdown Lab, Performance Explorer, Journal Insights, Strategy Studio, Accounts & Records, all 7 PDF report footers, README, PRIVACY, SUPPORT, and App Store metadata:

- **English:** *"Journivex is a personal trading journal and historical performance analytics application. It does not provide investment advice, trading signals, brokerage services or personalized financial recommendations. Historical results do not guarantee future performance."*
- **Turkish:** *"Journivex, kişisel işlem günlüğü ve geçmiş performans analizi uygulamasıdır. Yatırım tavsiyesi, işlem sinyali, aracılık hizmeti veya kişiselleştirilmiş finansal öneri sunmaz. Geçmiş sonuçlar gelecekteki performansı garanti etmez."*

---

## 3. Preliminary Brand & Trademark Review (`Journivex`)

> [!IMPORTANT]
> A preliminary public web/registry search is **not** a legal trademark clearance opinion. Formal clearance requires qualified trademark counsel. The product was **not** renamed without developer authorization.

- **Sources Searched (2026-12-18):** Publicly indexed records via web search covering Apple App Store, Google Play, GitHub, USPTO, EUIPO / TMview, WIPO, and TÜRKPATENT references.
- **Exact Name Matches (`"Journivex"`):** No exact published app or trademark registration was surfaced in publicly indexed results.
- **Potentially Confusingly Similar Existing Names Identified (UNRESOLVED RISK):**
  1. **`Journnex` (`journnex.com`) — HIGH RELEVANCE:** An existing **trading journal and analytics software platform** operating in the exact same product niche (tracking trades, psychology notes, and execution performance). Visually and phonetically close to `Journivex`.
  2. **`Journyx®` (`Journyx, Inc.`) — HIGH RELEVANCE:** Actively registered software trademark with multiple Apple App Store apps (`Journyx Mobile`, `Journyx CX Mobile`, `Journyx - CAS`) in software Class 9 / Class 42.
  3. **`Journiv`:** Existing privacy-first journaling software (self-hosted/mobile journaling).
  4. **`Journex`:** Existing apps on Apple App Store and Google Play (tracking/productivity utilities).
  5. **`JOURNAVX®` (Vertex Pharmaceuticals):** Registered pharmaceutical trademark (FDA-approved suzetrigine); distinct goods class (Class 5), but phonetically very close.
- **Search Limitations:** Web indexing does not replace direct official database clearance searches (pending applications, Madrid Protocol designations, common-law unregistered marks, phonetic/figurative similarity scoring across Nice Classes 9, 36, and 42).
- **Required Developer Action:** Review the **`Journnex`** and **`Journyx®`** overlap with trademark counsel before final public brand commitment or App Store launch.

---

## 4. Source Ownership & Licensing Policy

- **Copyright © 2026 Edip Mangtay. All rights reserved.**
- No open-source license has been added. See root [THIRD-PARTY-NOTICES.md](../../THIRD-PARTY-NOTICES.md).
- Zero unauthorized third-party code, fonts, icons, or course materials are redistributed.
