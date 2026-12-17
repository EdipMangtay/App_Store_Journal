# Journivex 7.0.0 — Final Policy, Privacy, Security & App Review Audit

- **Product:** Journivex (`Journivex: Trading Journal`)
- **Version / Build:** `7.0.0` (`700`)
- **Bundle Identifier:** `com.liquidityedge.journal`
- **Minimum macOS:** `14.0` · **Architecture:** Universal (`arm64` + `x86_64`)
- **Distribution Target:** Mac App Store (Free — no subscription, no IAP, no ads)
- **Audit Date:** 2026-12-17

---

## 1. Financial & Product Scope Compliance

Journivex is strictly a personal local-first trading journal and historical performance analytics workstation. Its runtime behavior matches its stated informational scope:

- **No Investment Advice / No Signals / No Brokerage / No Execution:** Confirmed via static source scan across all 53 Swift files and manual visual verification of all 12 screens.
- **No AI / No Machine Learning / No Predictive Modeling:** Confirmed — `EdgeMLEngine.swift`, `StrategyIntelligenceEngine.swift`, `ResearchLabView.swift`, `QuantView.swift`, and `WorkstationAnalytics.simulate` are completely removed from source and binary.
- **No Kelly / Risk Sizing / Position Sizing Recommendations:** Confirmed — all Kelly/Quarter-Kelly, Risk Frontier, and AI risk multiplier recommendations are deleted. Ordinary user-entered trade record fields (`stopLoss`, `takeProfit`, `positionSize`, `riskDollars`, `direction`) remain factual journal entries only.
- **Consistent Bilingual Informational Notice (Section 23):**
  - **EN:** `"Journivex is a personal trading journal and historical performance analytics application. It does not provide investment advice, trading signals, brokerage services or personalized financial recommendations. Historical results do not guarantee future performance."`
  - **TR:** `"Journivex, kişisel işlem günlüğü ve geçmiş performans analizi uygulamasıdır. Yatırım tavsiyesi, işlem sinyali, aracılık hizmeti veya kişiselleştirilmiş finansal öneri sunmaz. Geçmiş sonuçlar gelecekteki performansı garanti etmez."`
  - Present in: Settings → About, Journal Insights, Performance Explorer, Strategy Comparison Studio, Historical Equity & Drawdown Lab, Accounts & Records, all 7 PDF report footers, App Store description draft, Public README draft, and Privacy/Support draft.
  - **Note:** Informational notices clarify product scope and do not replace legal compliance or remove legal responsibility; actual application behavior itself has been engineered to exclude advisory and predictive functionality.

---

## 2. Privacy & Security Verification

| Security / Privacy Requirement | Verification Method | Result |
|---|---|---|
| **App Sandbox** | `codesign -d --entitlements -` on `Journivex-7.0.0.xcarchive` | `com.apple.security.app-sandbox = true` (PASS) |
| **User-Selected File Access Only** | Entitlements plist inspection | `com.apple.security.files.user-selected.read-write = true` (PASS) |
| **Zero Network Entitlement** | Entitlements plist + `archive-appstore.sh` automated guard | No `com.apple.security.network.client` or `network.server` (PASS) |
| **Hardened Runtime** | `xcodebuild archive` build setting (`ENABLE_HARDENED_RUNTIME=YES`) | Enabled for Release signing (note: ad-hoc local signing disables hardened runtime flag until Apple Distribution signing is applied) |
| **Privacy Manifest (`PrivacyInfo.xcprivacy`)** | `plutil -lint` + XCTest inspection | Bundled & valid: `NSPrivacyTracking = false`, `NSPrivacyCollectedDataTypes = []`, declared Required Reason APIs `UserDefaults (CA92.1)` & `FileTimestamp (C617.1, DDA9.1)` (PASS) |
| **Export Compliance** | `Info.plist` inspection | `ITSAppUsesNonExemptEncryption = false` (PASS) |
| **Zero External APIs / Backend / Cloud / Telemetry / Ads / Accounts** | Codebase audit (`URLSession` absent from app logic; only user-clicked external `Link`/`NSWorkspace.shared.open` for Privacy Policy, Support, and Apple EULA) | PASS |
| **CSV Formula Injection Protection** | `AnalyticsTests.testCSVProtectsSpreadsheetCellsAndPreservesPreciseRecord` | Leading `=`, `+`, `-`, `@` neutralized on CSV export and cleanly restored on decode (PASS) |
| **Backup Archive Size & Integrity Limits** | `BackupService.maxArchiveBytes` (512 MB), duplicate ID rejection, atomic validation, pre-delete recovery snapshots | Verified in `PersistenceTests` & `ReleaseCertificationTests` (PASS) |
| **Memory & Thread Safety** | ASan (`73/73`), TSan (`73/73`), Main Thread Checker (`73/73`), Xcode Static Analyze | 0 memory errors, 0 data races, 0 main-thread UI violations, 0 analyzer errors (PASS) |

---

## 3. Apple App Review Guidelines Alignment Check

Checked against Apple App Store Review Guidelines (Safety 1.x, Performance 2.x, Business 3.x, Design 4.x, Legal 5.x):

- **2.1 App Completeness:** All 12 navigation modules, 7 PDF report templates, onboarding, 10-step isolated demo tour, backup/restore, and CSV import/export are complete and verified on a clean macOS 14+ target with zero placeholder screens.
- **2.3 Accurate Metadata:** Draft App Store metadata (EN & TR) accurately describes deterministic historical journaling & analytics, with zero AI/ML, zero trading signal, and zero guaranteed-profitability claims. All 10 Retina `2880×1800` screenshots are genuine captures from the final build using synthetic demo data.
- **2.4.5 Mac App Store Requirements:** Sandboxed, Universal `arm64 + x86_64`, `LSMinimumSystemVersion = 14.0`, `LSApplicationCategoryType = public.app-category.finance`, standard native macOS menus, `Settings` scene (`⌘,`), and `NavigationSplitView`.
- **4.0 Design & Minimum Functionality:** Native SwiftUI/AppKit/Swift Charts/PDFKit architecture with dark/light theme support, Reduce Motion compliance, and keyboard accessibility.
- **5.1.1 / 5.1.2 Data Collection & Privacy:** Data Not Collected (zero developer-side collection), matching `PrivacyInfo.xcprivacy` and Privacy Policy draft.
- **5.2 Intellectual Property:** Original procedural icon, Apple system fonts & SF Symbols, zero third-party SDKs, no unauthorized broker/educator logos. **Open legal item:** Formal trademark clearance for `Journivex` (especially vs `Journyx®`, `Journex`, `Journiv`, `JOURNAVX®`) remains a developer action prior to commercial trademark commitment.
- **Apple Approval Disclaimer:** Passing technical and policy pre-audits does **not** guarantee App Store Review approval; final review decisions remain solely with Apple.

---

## 4. Signing & Distribution Classification

- **Local Keychain Audit (`security find-identity -v -p codesigning`):**
  - Available locally: `Apple Development: Edip Mangtay (47KN2R64TF)`
  - Not installed locally: `Apple Distribution` certificate & Mac App Store provisioning/signing authority
- **Therefore:**
  - The archive created at `macos/build/appstore/Journivex-7.0.0.xcarchive` is **AD-HOC LOCAL ONLY** and validated for bundle structure, Universal binary (`x86_64 arm64`), `Info.plist`, `PrivacyInfo.xcprivacy`, and entitlements.
  - **Actual Apple Distribution signing, Xcode Organizer validation, TestFlight upload/install testing, and App Store Connect submission remain manual developer actions** once the Apple Distribution certificate is installed in Keychain.
