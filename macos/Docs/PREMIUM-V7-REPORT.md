# Liquidity Edge 7.0 — Premium Native macOS Redesign & App Store Readiness Report

- **Product:** Liquidity Edge (`com.liquidityedge.journal`)
- **Version:** `7.0.0` (Build `700`)
- **Platform:** Native macOS 14.0+ (Universal Binary: `arm64` Apple Silicon + `x86_64` Intel)
- **Architecture:** 100% Local-First (Swift, SwiftUI, AppKit, SwiftData, Swift Charts, On-Device ML)
- **Attribution:** Edip Mangtay tarafından geliştirilmiştir
- **Local Store Preserved:** Real user SwiftData store (`~/Library/Application Support/LiquidityEdge/Journal.store`) was never touched, wiped, or mixed with synthetic or demo data.
- **Git & Release Safety:** No remote GitHub push and no App Store upload were performed. All changes remain local for review.

---

## 1. Executive Summary

Liquidity Edge 7.0 transforms the application from a feature-dense v6.x workstation into a restrained, native macOS financial application inspired by the typographic discipline of Linear, the native quietness of Things 3, the structured tabular clarity of Apple Numbers, and the chart precision of TradingView — while retaining **100% of existing features, SwiftData models, migrations, financial formulas, and local-first privacy guarantees**.

### Highlights of What Changed
1. **Zero AI-Generated UI Clichés:** Stripped neon glows, `RadialGradient` / `LinearGradient` card washes, decorative background dots, concentric chart halos, rainbow gradients, uppercase `01 /` technical eyebrows, and redundant nested metric cards.
2. **Centralized Semantic Color & Typography System:** Exact Dark Mode (`#151618` canvas, `#1C1D20` sidebar, `#202124` surface, `#27292D` elevated, `#303236` border) and Light Mode (`#FFFFFF`, `#F2F3F5`, `#F7F8FA`, `#FFFFFF`, `#DFE1E5`) tokens supporting Dark, Light, and System appearances seamlessly. Semantic green/red/amber are strictly reserved for positive/negative financial results and genuine risk alerts.
3. **True Native macOS Window Architecture:** Replaced the custom two-column shell with native `NavigationSplitView`, unified macOS `.toolbar` (`AccountPicker`, Command Palette search, primary `New Trade` CTA), native `Settings` scene (`⌘,`), macOS `Commands` shortcuts, and an 11-item, 3-group Sidebar (`Workspace`, `Intelligence`, `Management`) that consolidates every existing module without dropping a single capability.
4. **Flagship Redesigned Dashboard:** Unified 4-KPI primary strip (`Net P&L`, `Win Rate`, `Profit Factor`, `Maximum Drawdown`) with user-toggleable secondary KPIs, dominant crisp Equity Curve (`USD` / `R` / `%`) with extrema-preserving decimation for 10,000+ trades, clean Recent Trades table, and optional user-configurable widgets.
5. **Dual-Mode Trade Entry (`Quick Entry` + `Advanced Entry`):** Minimal-friction Quick Entry (`⌘N`) remembers last used instrument and setup, records essential fields in seconds without fabricating unfilled fields, and switches seamlessly to the 5-tab progressive Advanced Entry sharing the exact same `TradeRecord` model.
6. **Native Desktop Trade Journal + Toggleable Inspector:** Rebuilt with native macOS SwiftUI `Table` (sortable, resizable, user-toggleable columns, multi-selection, right-click context menu, Duplicate Trade, Export Selected Trades, Delete confirmation, CSV Import, Screenshot Gallery toggle) paired with a toggleable right-side `TradeInspectorView` (`⌥⌘I`).
7. **On-Device ML & Statistical Reliability Overhaul:** Eliminated chronological data leakage and post-trade feature leakage (`grade` and post-exit rules removed from predictive vectors), raised minimum prediction sample threshold to `n >= 15`, added 5-bin Expected Calibration Error (`ECE`) reporting, replaced counterfactual full-sample scoring with strictly causal expanding-window replay, and converted prescriptive financial advice wording into neutral historical/educational statistics.
8. **Data Safety & Retention Policy:** Added configurable automatic recovery-snapshot retention (`10` / `20` / `30` / `50` / `100` snapshots) that prunes **only** automatic `-daily-` / `-before-` recovery files while **never** touching manual user backups; unified the `512 MB` backup cap across both export and import; added live backup disk inventory and Sandbox migration guidance.
9. **Minimalist macOS App Icon:** Regenerated all 10 `AppIcon.appiconset` assets (`16×16@1x` through `512×512@2x`) as a restrained, sharp slate-graphite macOS squircle with a clean Liquidity Edge financial mark and zero neon glow.

---

## 2. Modified Files Inventory (`macos/`)

| Category | Files Modified |
| --- | --- |
| **Version & Project** | `VERSION` (`7.0.0`), `LiquidityEdge/Resources/Info.plist`, `LiquidityEdge/Utilities/AppAttribution.swift`, `Scripts/generate_project.py`, `LiquidityEdge.xcodeproj/project.pbxproj` |
| **Design System & Icon** | `LiquidityEdge/Components/DesignSystem.swift`, `Scripts/generate-icon.swift`, `LiquidityEdge/Resources/Assets.xcassets/AppIcon.appiconset/icon_*.png` (all 10 sizes) |
| **App Shell & Navigation** | `LiquidityEdge/LiquidityEdgeApp.swift`, `LiquidityEdge/Extensions/JournalNotifications.swift`, `LiquidityEdge/Views/RootView.swift`, `LiquidityEdge/Views/MenuBarAssistantView.swift` |
| **Core Views** | `LiquidityEdge/Views/DashboardView.swift`, `LiquidityEdge/Views/TradesView.swift`, `LiquidityEdge/Views/TradeEditorView.swift`, `LiquidityEdge/Views/TradeDetailView.swift`, `LiquidityEdge/Views/SettingsView.swift`, `LiquidityEdge/Views/OnboardingView.swift` |
| **Intelligence & Management Views** | `LiquidityEdge/Views/AnalyticsView.swift`, `LiquidityEdge/Views/ResearchLabView.swift`, `LiquidityEdge/Views/QuantView.swift`, `LiquidityEdge/Views/AccountRiskView.swift`, `LiquidityEdge/Views/PlaybookView.swift`, `LiquidityEdge/Views/PlanningView.swift` |
| **Charts** | `LiquidityEdge/Charts/PerformanceCharts.swift`, `LiquidityEdge/Charts/TradeScatterChart.swift` |
| **Models, Services & Localization** | `LiquidityEdge/Models/TradeRecord.swift`, `LiquidityEdge/Models/TraderProfile.swift`, `LiquidityEdge/Services/JournalStore.swift`, `LiquidityEdge/Services/BackupService.swift`, `LiquidityEdge/Utilities/Localization.swift` |
| **AI & Quantitative Engines** | `LiquidityEdge/Utilities/EdgeMLEngine.swift`, `LiquidityEdge/Utilities/StrategyIntelligenceEngine.swift` |
| **Tests & Preview Tooling** | `Tests/WorkstationTests.swift`, `Scripts/render-previews.swift` |

---

## 3. Design System & Visual Architecture

### Color Tokens (`DesignSystem.swift`)

| Semantic Token | Dark Mode | Light Mode | Usage Rule |
| --- | --- | --- | --- |
| `Palette.canvas` | `#151618` | `#FFFFFF` | Main window background |
| `Palette.sidebar` | `#1C1D20` | `#F2F3F5` | Native sidebar surface |
| `Palette.panel` | `#202124` | `#F7F8FA` | Secondary cards & panels |
| `Palette.raised` | `#27292D` | `#FFFFFF` | Elevated controls & inputs |
| `Palette.line` | `#303236` | `#DFE1E5` | 1pt hairline borders & dividers |
| `Palette.ink` | `#E6E7EA` | `#191B1F` | Primary text |
| `Palette.muted` | `#96989F` | `#646871` | Secondary labels & metadata |
| `Palette.positive` | `#49B68A` | `#21865F` | Positive financial results only |
| `Palette.negative` | `#D9757A` | `#BD4852` | Negative financial results & losses only |
| `Palette.warning` | `#D4AA69` | `#976B27` | Genuine risk alerts & low-sample cautions |
| `Palette.info` | `#779BD2` | `#426BA8` | Informative links & focus accents |

### Typography Scale (`EdgeType`)
- Page title: `28 pt` `.semibold` (native SF Pro)
- Section title: `16 pt` `.semibold`
- Primary KPI figures: `26 pt` `.semibold` with `.monospacedDigit()`
- Body copy: `13.5 pt` regular
- Form labels & table rows: `12.5 pt` (`.monospacedDigit()` on financial columns)
- Chart axes & secondary captions: `11–11.5 pt` (eliminated illegible 8–9pt micro-labels)
- Strict Title Case headings (removed uppercase letter-spaced technical headers).

### Sidebar & Consolidated Navigation (11 Items, 3 Groups)
- **Workspace:** `Overview` (`⌘1`), `Trade Journal` (`⌘2` — includes Screenshot Gallery toggle & CSV Import), `Calendar` (`⌘3`), `Daily Plan` (`⌘4`), `Missed Trades` (`⌘5`)
- **Intelligence:** `Analytics` (`⌘6` — tabbed hub hosting Performance Overview, Statistics, Setup Analysis, Mistakes, Reviews), `Strategy Playbook` (`⌘7`), `Research & AI` (`⌘8`), `Simulations` (`⌘9`)
- **Management:** `Accounts & Risk` (`⌘0`), `Settings` (`⌘,` — also available as a native macOS `Settings` scene)
- **Toolbar Actions:** Always-accessible `AccountPicker`, Command Palette Search (`⌘K`), and primary `New Trade` (`⌘N` Quick Entry / `⇧⌘N` Advanced Entry).

---

## 4. AI & Machine Learning Reliability Audit & Fixes

During deep inspection of `EdgeMLEngine.swift` and `StrategyIntelligenceEngine.swift`, five genuine methodological defects were identified, fixed, and covered by dedicated automated regression tests:

1. **Chronological Data Leakage Fixed (`EdgeMLEngine.swift`):**
   - *Previous behavior:* `predict()`, `similarTrades()`, and `autopsy()` trained on all trades in `history` (including trades occurring *after* the evaluated trade's timestamp).
   - *Fix:* Introduced `chronologicalPriorTrades(before:in:)` enforcing strict causal exclusion (`t.date < candidate.date` and `t.id != candidate.id`). Model cache keys now hash the filtered prior slice rather than the full journal. Verified by unit tests proving that appending future trades produces bit-identical predictions for an earlier trade.
2. **Post-Trade Feature Leakage Fixed (`EdgeMLEngine.swift`):**
   - *Previous behavior:* `extractFeatures()` fed `trade.grade` (assigned post-exit) and post-exit `brokenRules` (`Moved stop`, `Closed early`, `Ignored target`, `Pattern recognition override`) into predictive Naive Bayes & Ridge models.
   - *Fix:* Removed `grade` and post-exit rule violations from predictive feature vectors via `postTradeBrokenRules` filtering and `isPreTradeCompliant(_:)`. Changing post-trade grade or post-exit broken rules produces bit-identical pre-trade predictions.
3. **Low-Sample Overconfidence Fixed (`EdgeMLEngine.swift`):**
   - *Previous behavior:* Generated confident probability estimates from as few as 3 trades, and marked compliant winners with insufficient sample size as `.leak` in `autopsy()`.
   - *Fix:* Raised `minimumPredictionSamples = 15`, updated confidence tiers (`< 15` `.insufficient`, `15..<30` `.low`, `30..<60` `.moderate`, `>= 60` `.high`), raised Walk-Forward `isReady` to `>= 10` out-of-sample evaluations, and fixed `autopsy()` so compliant winners with insufficient history map to `.optimal` / `.neutral`, never `.leak`.
4. **Model Calibration Reporting Added (`EdgeMLEngine.swift`):**
   - Added 5-bin **Expected Calibration Error (ECE)** (`CalibrationBin`, `calibrationError`, `calibrationBins`, `calibrationLabel`) alongside Walk-Forward `ROC-AUC` and `Brier Skill Score`.
5. **Causal Expanding-Window Counterfactual Replay & Non-Advisory Framing (`StrategyIntelligenceEngine.swift` & `EdgeMLEngine.swift`):**
   - *Previous behavior:* `replayCounterfactual(mode: .aiFiltered)` scored trades using models fit on the full dataset, and several AI strings prescribed concrete risk scaling (`"0.5x risk"`, `"AI Optimal Riski Uygula"`).
   - *Fix:* Rewrote `.aiFiltered` counterfactual replay to score each trade `i` strictly from `0..<i` prior trades (with cold-start warm-up for `< 15` trades). Neutralized all advisory language across `EdgeMLEngine`, `StrategyIntelligenceEngine`, `TradeEditorView`, and `AnalyticsView` into historical/educational scenario analysis.

---

## 5. Data Security, Local-First Privacy & Backup Consistency

- **100% Local-First Architecture:** Zero external backends, zero Firebase/Supabase, zero cloud sync, zero telemetry/analytics SDKs, zero ads, zero external AI APIs, zero Sparkle/external updaters, zero required network access. Privacy statement clearly presented in Onboarding, Settings, and About: *"Your trades. Your data. Stored on your Mac."*
- **Automatic Recovery Retention Policy (`JournalStore.swift` & `SettingsView.swift`):**
  - Automatic recovery files are identified strictly by filename markers (`-daily-`, `-before-`, `LiquidityEdge-auto-`).
  - `pruneAutomaticRecoverySnapshots()` retains the newest `autoBackupRetentionCount` automatic snapshots (default `30`, configurable in Settings: `10`, `20`, `30`, `50`, `100`) and **never** deletes manual user-created backups. Verified by `testV7BackupRetentionPreservesManualAndPrunesAutomatic`.
- **Unified Export/Import Limit (`BackupService.swift`):**
  - Enforced `maxArchiveBytes = 512_000_000` consistently on both `encode` and `decode` (removed pretty-print whitespace to reduce archive size by ~25%), with atomic writes and schema validation on restore.
- **Sandbox Compatibility & Local-to-App-Store Migration:**
  - Verified `com.apple.security.app-sandbox` and `com.apple.security.files.user-selected.read-write` entitlements via `SandboxFileAccess.withScopedAccess`.
  - Documented one-step JSON Backup/Restore migration in Settings → Data & Backups for moving data from a non-sandboxed local build into the Mac App Store sandboxed container.

---

## 6. Genuine Measured Performance Benchmarks (Apple M3 Pro)

Measured via `testV7PerformanceBenchmarks100_1000_10000Trades` in `Tests/WorkstationTests.swift` using deterministic synthetic datasets of `100`, `1,000`, and `10,000` trades (real user database untouched):

| Synthetic Dataset | Analytics + Equity Curve | Full-Text & Facet Search | R-Distribution + Causal Replay | Causal ML Predict | Full ML Analyze (Walk-Forward + CUSUM) |
| --- | ---: | ---: | ---: | ---: | ---: |
| **n = 100 trades** | `0.23 ms` | `2.64 ms` | `0.77 ms` | `3.78 ms` | `8.39 ms` |
| **n = 1,000 trades** | `2.36 ms` | `27.56 ms` | `7.42 ms` | `26.55 ms` | `46.41 ms` |
| **n = 10,000 trades** | `23.70 ms` | `276.94 ms` | `71.72 ms` | `266.54 ms` | Background async |

- **Chart Rendering Optimization:** `EquityChart` applies extrema-preserving bucket decimation whenever points exceed `800`, capping plotted marks at `600` while preserving exact first/last values and exact local min/max peaks & drawdowns per bucket.
- **Sidebar Switching Optimization:** Preserved existing 4-page LRU view-cache in `RootView` to prevent cold view-tree rebuild stalls while switching pages.

---

## 7. Automated Testing, Build & Visual Verification Results

### Automated Test & Build Matrix

| Verification Command | Result | Details |
| --- | --- | --- |
| `python3 Scripts/generate_project.py` | **PASS** | Generated `LiquidityEdge.xcodeproj` (`46` app sources, `4` test sources) |
| `swift test` | **PASS** | **15 / 15 tests passed**, `0` failures (`0.621s`) |
| `bash Scripts/test-local.sh` | **PASS** | **61 / 61 tests passed**, `0` failures (`12.11s`, includes SwiftData migrations, UI probes, ML anti-leakage, retention, bilingual EN/TR, 10K benchmarks, and `NavigationSplitView` zero-overflow regression across all 11 pages) |
| `bash Scripts/build-local.sh` | **PASS** | Release native build at `macos/build/local/Liquidity Edge.app`, ad-hoc signed, `0` custom compiler warnings |
| `xcodebuild ... -configuration Debug build` | **PASS** | Clean Xcode Debug build verified |
| `bash Scripts/archive-appstore.sh 7.0.0` | **PASS** | Universal `x86_64 arm64` Release `.xcarchive` at `macos/build/appstore/LiquidityEdge-7.0.0.xcarchive`; `Info.plist` & `PrivacyInfo.xcprivacy` linted OK; `ITSAppUsesNonExemptEncryption=false`; `LSMinimumSystemVersion=14.0`; `com.apple.security.app-sandbox` + `user-selected.read-write` verified; `codesign --verify --deep --strict` passed |
| `bash Scripts/render-previews.sh` | **PASS** | Rendered all **29** clean V7 screenshots into `macos/build/previews/` |
| `python3 Scripts/install-local.py` | **PASS** | Installed & verified `/Users/mangtay/Applications/Liquidity Edge.app` and Dock entry |

### Visual Audit & Defects Caught and Fixed
- Baseline v6.7.1 "before" screenshots were preserved in `macos/build/previews-before/` (32 PNGs) before redesign.
- All 29 rendered v7.0.0 screenshots in `macos/build/previews/` were generated and visually inspected across Dark Mode, Light Mode, `13"` (`1280×800`), `14"` (`1440×900`), `16"` (`1728×1040`), Empty States, Error State, and English App Store Demo renders:
  1. **SwiftUI `Table` offscreen snapshot rendering:** Initially painted empty table bodies without an `NSWindow`; fixed in `render-previews.swift` by attaching an offscreen `NSWindow` and spinning the main RunLoop, confirming all 28 rows render crisply with alternating stripes and sort indicators.
  2. **Stretched `Menu` controls & wrapping Inspector buttons:** Fixed stretched `Columns` menu in `TradesView.swift` (`.fixedSize()`), stretched Quick Entry instrument picker chevron in `TradeEditorView.swift` (`.menuIndicator(.hidden)` + `.fixedSize()`), and wrapping `Tam İnceleme` button in `TradeInspectorView` (`Detay` / `Details`).
  3. **English locale propagation:** Fixed initialization order in `render-previews.swift` and updated `EquityChart` X/Y axes (`PerformanceCharts.swift`) from hardcoded `L10n.locale` to `L10n.activeLocale`, verifying clean English dates (`Dec 4–16`), compact numbers (`2K`, `4K`, `6K`), and `min` units across all 4 `appstore-en-*` screenshots.
  4. **Residual v6 styling:** Removed remaining `01 /` `02 /` `02 ·` `03 ·` prefixes, uppercase panel titles, `RadialGradient` hero card wash in `TradeDetailView`, and green-selected row highlight in `AccountRiskView`.

### Rendered V7 Visual Verification Assets (`macos/build/previews/`)
- Core layouts: `dashboard.png`, `dashboard-light.png`, `dashboard-13in.png`, `dashboard-16in.png`
- Journal & Entry: `trade-journal.png`, `trade-inspector.png`, `quick-trade-entry.png`, `advanced-trade-entry.png`, `trade-detail.png`
- Modules & Charts: `calendar.png`, `analytics.png`, `research-lab.png`, `quant-lab.png`, `accounts-risk.png`, `playbook.png`, `planning.png`, `chart-hero.png`, `scatter.png`, `scatter-light.png`
- Onboarding, Settings & States: `onboarding.png`, `settings.png`, `settings-light.png`, `empty-dashboard.png`, `empty-trades.png`, `error-state.png`
- Clean English App Store Showcase (Zero Personal Data): `appstore-en-1-dashboard.png`, `appstore-en-2-dashboard-light.png`, `appstore-en-3-journal-inspector.png`, `appstore-en-4-quick-entry.png`

---

## 8. English Release Notes — Liquidity Edge 7.0.0

### Liquidity Edge 7.0.0 — Native macOS Redesign & Reliability Release

**A Ground-Up Native macOS Experience**
- **Redesigned Interface:** Built with a calm, high-contrast native macOS design language across Dark, Light, and System appearances, featuring clean SF Pro typography, tabular financial alignment, and a minimalist new App Icon.
- **Native macOS Windowing:** True `NavigationSplitView` sidebar with 3 organized groups (`Workspace`, `Intelligence`, `Management`), unified macOS toolbar (`Account Switcher`, `Search`, `New Trade`), and a native macOS `Settings` window (`⌘,`).
- **Flagship Performance Overview:** Focused 4-KPI summary strip (`Net P&L`, `Win Rate`, `Profit Factor`, `Maximum Drawdown`) with optional customizable metrics, dominant linear Equity Curve (`USD` / `R` / `%`), and desktop Recent Trades table.

**Faster Trade Logging & Deeper Inspection**
- **Quick Entry (`⌘N`) & Advanced Entry (`⇧⌘N`):** Log trades in seconds with Quick Entry while keeping unfilled optional fields blank, or expand into full progressive Advanced Entry supporting Quarterly Theory, SSMT, TSMO, MMXM, PO3, CRT, Supply & Demand, Elliott Wave, Indicators, and Custom strategies.
- **Native Trade Journal Table & Inspector (`⌥⌘I`):** Sortable, resizable, customizable columns, multi-selection, right-click actions (`Duplicate Trade`, `Export Selected Trades`, `Delete`), inline CSV Import, Screenshot Gallery toggle, and a right-side Trade Inspector.

**Reliable On-Device Analytics & Local-First Privacy**
- **Leakage-Free Chronological Analysis:** On-device historical evaluations strictly exclude future trades and post-exit fields, require at least 15 prior trades before displaying statistical estimates, report 5-bin calibration error (`ECE`) alongside Walk-Forward `ROC-AUC`, and run counterfactual replays causally.
- **Configurable Backup Retention:** Automatic recovery snapshots now support configurable retention counts while preserving all manual user backups permanently.
- **Full Bilingual Support:** Switch between English, Turkish, and macOS System language seamlessly.
- **100% Local-First:** Your trades, screenshots, notes, and statistical analyses stay strictly on your Mac.

---

## 9. Mac App Store Submission Kit (English & Turkish)

### 9.1 App Store Description

#### English
> **Liquidity Edge** is a native macOS trading journal, process analytics workbench, and multi-account risk tracker engineered for disciplined discretionary and systematic traders.
>
> **Your trades. Your data. Stored on your Mac.**
> Liquidity Edge runs 100% locally on Apple Silicon and Intel Macs. There are no cloud accounts, no subscriptions required to log trades, no telemetry, and no external servers receiving your trading history or screenshots.
>
> **Designed for macOS**
> - **Performance Overview:** Monitor Net P&L, Win Rate, Profit Factor, Maximum Drawdown, customizable secondary metrics, and a precision linear Equity Curve (`USD`, `R`, `%`).
> - **Quick Entry & Advanced Entry:** Record trades in seconds via Quick Entry (`⌘N`), or document deep execution context across Quarterly Theory (QT), SSMT, TSMO, MMXM, PO3, CRT, Supply & Demand, Elliott Wave, Indicator-based, or Custom strategies.
> - **Desktop Trade Journal & Inspector:** Sort, resize, and customize columns in a native macOS table, multi-select trades for CSV export, manage chart screenshots, and inspect full trade details in a toggleable side Inspector (`⌥⌘I`).
> - **Calendar, Playbook & Missed Opportunities:** Track daily and weekly rhythm on the P&L Calendar, maintain living Strategy Playbooks linked to real execution stats, and catalog missed setups with drag-and-drop screenshots.
> - **Multi-Account & Prop Firm Risk Tracking:** Track personal, evaluation, and funded accounts separately with static or end-of-day drawdown rules, daily loss limits, and consistency metrics.
> - **On-Device Historical Analytics:** Run chronological walk-forward validation, calibration diagnostics, cohort A/B breakdowns, and deterministic counterfactual equity replays locally on your Mac — framed strictly as historical statistical analysis, never financial advice.
> - **Safe Local Backups & Portability:** Atomic SwiftData storage, configurable automatic recovery retention, JSON backup/restore, CSV import/export, and PDF reporting.
>
> *Disclaimer: Liquidity Edge is an analytical journaling and record-keeping tool. It is not a broker, investment adviser, or trade signal provider.*

#### Türkçe
> **Liquidity Edge**, disiplinli trader'lar için sıfırdan native macOS olarak tasarlanmış işlem günlüğü, süreç analitiği ve çoklu hesap risk takip uygulamasıdır.
>
> **İşlemleriniz. Verileriniz. Yalnızca Mac'inizde.**
> Liquidity Edge, Apple Silicon ve Intel Mac bilgisayarlarda tamamen yerel olarak çalışır. Kullanıcı hesabı zorunluluğu, bulut veritabanı, izleme (telemetry) veya harici sunuculara veri aktarımı yoktur.
>
> **macOS İçin Tasarlandı**
> - **Performans Özeti:** Net K/Z, Kazanma Oranı, Kâr Faktörü, Maksimum Düşüş, özelleştirilebilir ek metrikler ve hassas doğrusal Bakiye Eğrisi (`USD`, `R`, `%`).
> - **Hızlı Kayıt ve Gelişmiş Kayıt:** `⌘N` ile saniyeler içinde işlem kaydedin ya da Quarterly Theory (QT), SSMT, TSMO, MMXM, PO3, CRT, Supply & Demand, Elliott Wave, İndikatör ve Özel stratejiler için kapsamlı analiz alanlarını doldurun.
> - **Masaüstü İşlem Günlüğü ve Denetçi:** Sıralanabilir, genişliği değiştirilebilir ve seçilebilir sütunlara sahip native macOS tablosu, çoklu seçimle CSV dışa aktarma, ekran görüntüsü galerisi ve açılıp kapanabilen Denetçi paneli (`⌥⌘I`).
> - **Takvim, Strateji Defteri ve Kaçırılan İşlemler:** Günlük ve haftalık ritmi K/Z Takvimi üzerinde takip edin, gerçek verilerle güncellenen Strateji Defteri oluşturun ve kaçırılan fırsatları sürükle-bırak görsellerle arşivleyin.
> - **Çoklu Hesap ve Prop Firm Risk Takibi:** Kişisel, değerlendirme ve fonlu hesapları statik veya gün sonu drawdown, günlük kayıp limiti ve tutarlılık kurallarıyla ayrı ayrı izleyin.
> - **Cihaz İçi Tarihsel Analitik:** Kronolojik walk-forward doğrulama, kalibrasyon ölçümü, A/B teyit karşılaştırmaları ve deterministik karşı-olgusal sermaye simülasyonlarını tamamen cihazınızda çalıştırın.
> - **Güvenli Yerel Yedekleme:** Atomik SwiftData kaydı, yapılandırılabilir otomatik kurtarma yedeği saklama politikası, JSON yedekleme/geri yükleme, CSV içe/dışa aktarma ve PDF raporlama.
>
> *Yasal Uyarı: Liquidity Edge kişisel kayıt tutma ve tarihsel analiz aracıdır; aracı kurum, yatırım danışmanı veya işlem sinyali sağlayıcısı değildir.*

---

### 9.2 App Store Keywords (Max 100 Characters)

- **English (`97 chars`):** `trading journal,trade log,analytics,futures,forex,risk management,prop firm,equity curve,playbook`
- **Türkçe (`98 chars`):** `işlem günlüğü,trading journal,borsa,forex,vadeli,risk yönetimi,prop firm,analiz,performans,takvim`

---

### 9.3 What's New (App Store Connect)

- **English:** `Liquidity Edge 7.0 introduces a refined native macOS design across Dark and Light modes, a unified NavigationSplitView and toolbar, a streamlined 4-KPI Performance Overview, instant Quick Trade Entry (⌘N), a native sortable Trade Table with a toggleable Inspector (⌥⌘I), leakage-free chronological on-device analytics, configurable automatic backup retention, and full English & Turkish language support.`
- **Türkçe:** `Liquidity Edge 7.0; Koyu ve Açık modlarda yenilenen native macOS tasarımı, birleşik NavigationSplitView ve araç çubuğu, sadeleştirilmiş 4-KPI Performans Özeti, saniyeler içinde Hızlı İşlem Kaydı (⌘N), sıralanabilir İşlem Tablosu ve açılıp kapanabilen Denetçi paneli (⌥⌘I), veri sızıntısız kronolojik cihaz içi analiz, yapılandırılabilir otomatik yedek saklama politikası ve tam Türkçe/İngilizce dil desteği sunar.`

---

### 9.4 Privacy Policy Draft (Consistent with `PrivacyInfo.xcprivacy` — "Data Not Collected")

#### English
> **Liquidity Edge Privacy Policy**
> *Last Updated: [Insert Publication Date]*
>
> **1. Data Collection**
> Liquidity Edge does **not** collect, transmit, sell, or share any personal data, trading records, notes, screenshots, financial figures, analytics, or crash telemetry.
>
> **2. Local-Only Storage**
> All data you enter into Liquidity Edge — including trades, accounts, strategies, notes, and screenshots — is stored exclusively on your Mac inside your local macOS application container (SwiftData database and local files). You retain full control to export (JSON, CSV, PDF) or permanently delete your data at any time.
>
> **3. On-Device Processing**
> All statistical calculations, chart rendering, and historical model evaluations run 100% locally on your Mac. Liquidity Edge does not connect to external APIs, cloud databases, or third-party AI services.
>
> **4. File Access**
> When you import CSV/JSON files, attach screenshots, or export backups/reports, macOS grants scoped sandbox access strictly to the files or folders you explicitly select.
>
> **5. Contact**
> If you have questions about this privacy policy, contact us at: **[Insert Verified Support Email / Support URL before publication]**.

#### Türkçe
> **Liquidity Edge Gizlilik Politikası**
> *Son Güncelleme: [Yayın Tarihini Ekleyin]*
>
> **1. Veri Toplama**
> Liquidity Edge hiçbir kişisel veriyi, işlem kaydını, notu, ekran görüntüsünü, finansal tutarı, kullanım analitiğini veya telemetri bilgisini toplamaz, harici sunuculara aktarmaz, satmaz veya üçüncü taraflarla paylaşmaz.
>
> **2. Yalnızca Yerel Depolama**
> Uygulamaya girdiğiniz tüm veriler — işlemler, hesaplar, stratejiler, notlar ve ekran görüntüleri — yalnızca Mac bilgisayarınızdaki yerel macOS uygulama alanında (SwiftData veritabanı ve yerel dosyalar) saklanır. Verilerinizi dilediğiniz zaman JSON, CSV veya PDF olarak dışa aktarabilir veya kalıcı olarak silebilirsiniz.
>
> **3. Cihaz İçi İşleme**
> Tüm finansal hesaplamalar, grafik çizimleri ve tarihsel istatistiksel değerlendirmeler %100 cihazınızda çalışır. Uygulama harici API, bulut veritabanı veya üçüncü taraf yapay zeka servislerine bağlanmaz.
>
> **4. Dosya Erişimi**
> CSV/JSON içe aktarma, ekran görüntüsü ekleme veya yedek/rapor dışa aktarma işlemlerinde macOS yalnızca sizin açıkça seçtiğiniz dosya ve klasörlere geçici sandbox erişimi verir.
>
> **5. İletişim**
> Gizlilik politikasıyla ilgili sorularınız için: **[Yayın öncesi doğrulanmış Destek E-postası / Destek URL'si ekleyin]**.

---

### 9.5 Support Page Draft

#### English
> **Liquidity Edge Support**
> - **Getting Started:** Choose your trading strategy during the 3-step onboarding or click *Explore Sample Journal (Demo)* to inspect 28 realistic sample trades without affecting your real journal.
> - **Logging Trades:** Press `⌘N` for Quick Entry or `⇧⌘N` for full Advanced Entry. Press `⌘S` to save.
> - **Backups & Migration:** Open **Settings (`⌘,`) → Data & Backups** to export a validated JSON backup, configure automatic recovery retention, or restore data when migrating to the Mac App Store edition.
> - **Contact Support:** **[Insert Verified Support Email & Website URL before publication]**

#### Türkçe
> **Liquidity Edge Destek**
> - **Başlangıç:** 3 adımlı kurulumda stratejinizi seçin veya gerçek günlüğünüze dokunmadan 28 örnek işlemi incelemek için *Örnek Günlüğü Keşfet (Demo)* seçeneğini kullanın.
> - **İşlem Kaydı:** Hızlı Kayıt için `⌘N`, Gelişmiş Kayıt için `⇧⌘N` ve kaydetmek için `⌘S` kısayollarını kullanabilirsiniz.
> - **Yedekleme ve Taşıma:** Doğrulanmış JSON yedeği almak, otomatik kurtarma yedeği sayısını ayarlamak veya verilerinizi Mac App Store sürümüne taşımak için **Ayarlar (`⌘,`) → Veri ve Yedekler** bölümünü açın.
> - **İletişim:** **[Yayın öncesi doğrulanmış Destek E-postası ve Web Sitesi URL'si ekleyin]**

---

### 9.6 App Review Notes (For Apple App Review)

#### English
> **Notes for App Review:**
> 1. **No Login / Account Required:** Liquidity Edge is a 100% local-first macOS application with no sign-in, no cloud backend, and no external network requests.
> 2. **Testing with Sample Data:** On first launch, click **"Explore Sample Journal (Demo)"** (bottom-left of Onboarding) or open **Settings → Data & Backups** to switch into the isolated Demo Workspace containing 28 realistic sample trades. Demo data is stored in memory and never mixes with user records.
> 3. **Key Flows to Test:**
>    - Press `⌘N` to test Quick Entry and toggle to Advanced Entry.
>    - Open **Trade Journal** (`⌘2`), sort/toggle columns, and click **Inspector** (`⌥⌘I`) to view the right-side detail pane.
>    - Open **Settings (`⌘,`) → General** to switch between English, Turkish, and System language, and **Appearance** to switch between Dark, Light, and System themes.
> 4. **Non-Advisory Nature:** All on-device analytics and scenario simulations analyze the user's own historical journal records for educational/self-review purposes only; the app does not connect to brokers, execute orders, or provide investment advice.

#### Türkçe
> **App Review Notları:**
> 1. **Hesap / Giriş Gerekmez:** Liquidity Edge tamamen yerel çalışan, oturum açma veya harici ağ bağlantısı gerektirmeyen bir macOS uygulamasıdır.
> 2. **Örnek Veri ile İnceleme:** İlk açılışta Onboarding sol altındaki **"Örnek Günlüğü Keşfet (Demo)"** butonuna tıklayarak 28 örnek işlem içeren izole Demo çalışma alanını inceleyebilirsiniz. Demo verileri gerçek kullanıcı veritabanıyla karışmaz.
> 3. **Önerilen Test Akışları:** `⌘N` ile Hızlı/Gelişmiş Kayıt, `⌘2` ve `⌥⌘I` ile İşlem Tablosu + Denetçi paneli, `⌘,` ile Dil (Türkçe/İngilizce) ve Tema (Koyu/Açık/Sistem) geçişleri.
> 4. **Yatırım Tavsiyesi Değildir:** Cihaz içi istatistik ve senaryo simülasyonları yalnızca kullanıcının kendi geçmiş kayıtlarını analiz eder; aracı kurum bağlantısı veya yatırım tavsiyesi içermez.

---

## 10. Honest Open Items & User-Required Pre-Submission Steps

All technical, architectural, visual, ML reliability, local-first privacy, and automated verification goals have been completed and verified locally. The following items strictly require the developer's own Apple Developer account, web hosting, or final manual sign-off and **cannot** be automated or fabricated:

1. **Apple Developer Signing & Team ID:**
   - Open `macos/LiquidityEdge.xcodeproj` in Xcode → Signing & Capabilities → select your Apple Developer **Team ID** and `Apple Distribution` certificate (do not commit credentials).
   - Run `DEVELOPMENT_TEAM=<YOUR_TEAM_ID> bash macos/Scripts/archive-appstore.sh 7.0.0` to generate the signed Mac App Store `.xcarchive`.
2. **Hosted Privacy Policy & Support URLs:**
   - Publish the Privacy Policy and Support pages from Section 9 on a public HTTPS domain you own.
   - Enter those verified URLs in App Store Connect and optionally set default links in `Settings → About` (currently left intentionally configurable/blank rather than inventing fake live URLs).
3. **App Store Connect Upload & Metadata Entry:**
   - Upload the signed archive via **Xcode Organizer** (`Distribute App → App Store Connect`) or `xcrun altool` / `notarytool`.
   - Upload the clean English showcase screenshots (`macos/build/previews/appstore-en-1-dashboard.png` through `appstore-en-4-quick-entry.png`) or capture additional live Retina screenshots if desired.
   - Declare **Data Not Collected** in App Store Connect Privacy Nutrition Labels (matches bundled `PrivacyInfo.xcprivacy`).
   - *Note:* Apple App Review independently evaluates every submission; passing technical validation and sandbox checks does not guarantee automatic approval.
4. **Manual Interactive Spot-Checks Recommended Before Submission:**
   - Launch `/Users/mangtay/Applications/Liquidity Edge.app` and perform a quick hands-on pass for live VoiceOver narration, multi-monitor window restoration, and live macOS Menu Bar popover positioning.
5. **Version Control / GitHub Push:**
   - Per your instructions, no changes were pushed to GitHub. Review `git status` / `git diff` locally and authorize when ready to commit and push.
