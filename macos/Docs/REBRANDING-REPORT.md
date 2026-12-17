# Journivex 7.0.0 — Brand Migration, Preliminary Availability & IP Review Report

- **New User-Facing Brand:** `Journivex`
- **App Store Name:** `Journivex: Trading Journal`
- **App Store Subtitle:** `Trading Journal & Analytics`
- **Tagline:** `Understand your performance. Refine your process.` (`Performansınızı anlayın. Sürecinizi geliştirin.`)
- **Developer:** Edip Mangtay
- **Version / Build:** `7.0.0` (`700`)
- **Preserved Internal Bundle Identifier:** `com.liquidityedge.journal`
- **Date:** 2026-12-17

---

## 1. Preliminary Brand & Trademark Availability Research

> [!WARNING]
> **Trademark clearance is a separate legal process.** The findings below are preliminary public web/registry research only and **do not** constitute legal advice or a trademark clearance opinion. Do not assume legal availability solely because no exact match appeared in public web search results.

### Public Sources Checked
- Apple App Store (`site:apps.apple.com`)
- GitHub repositories & public software listings
- Domain availability / general web search
- Public USPTO, EUIPO / TMview, WIPO Global Brand Database, and TÜRKPATENT public summaries (note: automated direct query access to interactive government CAPTCHA/session portals like TÜRKPATENT/TMview/WIPO is limited; manual attorney/official-portal search in Nice Classes 9, 36, and 42 is still required)

### Findings
1. **Exact spelling `"Journivex"`:**
   - No exact-match app found on the Apple App Store.
   - No exact-match repository/product found on GitHub or general web search.
2. **Notable Similar / Phonetically Close Marks & Names Discovered (Risk Review Required):**
   - **`JOURNAVX®`** (Vertex Pharmaceuticals Incorporated) — Registered pharmaceutical mark (FDA-approved non-opioid pain medication, Nice Classes 5 & 44). Different industry/classes, **however** phonetically very close (`Journivex` vs `Journavx`). Consult trademark counsel regarding famous-mark / dilution or phonetic objection risks in jurisdictions where Vertex holds registrations.
   - **`Journyx®`** (Journyx, Inc.) — Registered software trademark in **Nice Class 9 / 42** (enterprise time-tracking & project software; active on the Apple App Store as `Journyx Mobile` / `Journyx CX Mobile`). Shares software class (`Class 9`) and `Journ- / -x` prefix/suffix structure. Legal similarity review in Class 9 is recommended before commercial brand lock-in or trademark filing.
   - **`Journiv`** — Open-source self-hosted personal journaling software (`journiv.com` / GitHub). Overlapping journaling domain; prefix similarity (`Journiv-`).
   - **`Journex`** — Active journaling software / web app references (`journex.app` / GitHub). Prefix/suffix similarity (`Journ-` / `-ex`) in the journaling software space.

### Recommendation Before Public Launch
Before finalizing public trademark registration or committing long-term marketing spend to `Journivex`, perform an official manual search directly on **TÜRKPATENT**, **USPTO TESS/Trademark Search**, **EUIPO/TMview**, and **WIPO Global Brand Database** (especially Nice Classes **9** and **42**, plus phonetic/fuzzy search against `Journyx`, `Journex`, `Journiv`, and `JOURNAVX`), ideally reviewed by an IP attorney.

---

## 2. Safe Brand Migration Audit (Preserving Existing Data & App Store Record)

### What Was Renamed (User-Facing Surface & Packaging)
- **Xcode Target Product & Display Name (`generate_project.py`):**
  - `PRODUCT_NAME = "Journivex"` → builds `Journivex.app` (`Contents/MacOS/Journivex`)
  - `INFOPLIST_KEY_CFBundleDisplayName = "Journivex"`
  - `INFOPLIST_KEY_NSHumanReadableCopyright = "© 2026 Edip Mangtay"`
  - `TEST_HOST = "$(BUILT_PRODUCTS_DIR)/Journivex.app/Contents/MacOS/Journivex"`
  - `LiquidityEdge.xcscheme` updated to `BuildableName="Journivex.app"`
- **UI & App Identity:**
  - Main window title (`LiquidityEdgeApp.swift`), macOS About panel (`About Journivex`), Sidebar brand header (`RootView.swift`), Welcome screen (`WelcomeExperienceView.swift`), Onboarding header (`OnboardingView.swift`), Menu Bar popover header (`MenuBarAssistantView.swift`), CSV mapping subtitle (`CSVImportView.swift`), Settings → About (`SettingsView.swift`), 10-step Product Tour (`ProductTourEngine.swift`), and Localization (`Localization.swift`).
- **Reports, Exports & Notifications:**
  - Exported JSON/CSV default filenames: `Journivex-YYYY-MM-DD.json` / `.csv` and `Journivex-Selected-N.csv`.
  - PDF reports: `JOURNIVEX` header/footer branding, PDF `creatorAttribute = "Journivex — Edip Mangtay tarafından geliştirilmiştir"`, filename prefix `Journivex-`.
  - Notification identifiers updated to `Journivex.*`.
- **Scripts, Packaging & CI:**
  - Updated `Scripts/archive-appstore.sh` (`Journivex-7.0.0.xcarchive`), `Scripts/build-local.sh` (`build/local/Journivex.app`), `Scripts/package-release.sh` (`Journivex-macOS-Universal.pkg` & `.dmg`), `Scripts/install-local.py`, `Scripts/generate-icon.swift`, `Scripts/render-previews.swift`, and `.github/workflows/build.yml`.
- **App Icon:**
  - Procedurally generated 10-asset native graphite squircle icon (`AppIcon.appiconset`) via CoreGraphics (`Scripts/generate-icon.swift`) — 100% original vector artwork owned by the developer.

### What Was Strictly Preserved (Data Continuity & Identity Protection)
| Identifier / Path | Preserved Value | Why Preserved |
|---|---|---|
| `PRODUCT_BUNDLE_IDENTIFIER` | `com.liquidityedge.journal` | Preserves existing Mac App Store record, App Sandbox container, Keychain/UserDefaults domain, and seamless upgrade path. |
| `PRODUCT_MODULE_NAME` | `LiquidityEdge` | Protects SwiftData `@Model` entity class names (`LiquidityEdge.Trade`, `Setup`, `Playbook`, `Review`, `Instrument`, `CustomRule`) so existing `Journal.store` files migrate with zero data loss. |
| `JournalStore.defaultStoreURL()` | `Application Support/LiquidityEdge/Journal.store` | Preserves direct access to existing user SQLite/SwiftData database and automatic recovery backups. |
| `JournalSchemaV1` & `JournalSchemaV2` | Unchanged | Zero breaking schema migration; verified by `testV1MigrationPreservesPayloadRelationshipsAndAccountsAcrossRestart`. |
| Existing-user onboarding keys | `liquidityedge.onboarding.welcomeSeen`, `liquidityedge.tour.completed`, `liquidityedge.tour.skipped`, `journal.started` | Existing users upgrading from Liquidity Edge are not forced through first-launch onboarding or welcome tour. |
| Privacy / Support / EULA URLs | Existing GitHub URLs + Apple Standard EULA | Preserves live App Store Connect legal links until user authorizes any URL changes. |
| Installed legacy app instances | `/Applications/Liquidity Edge.app` & `~/Applications/Liquidity Edge.app` untouched | Per Section 24, previously installed apps were not deleted during development/validation. |

---

## 3. Intellectual Property Audit

| Asset Category | Audit Finding | Status |
|---|---|---|
| **Application Icon** | Procedurally rendered in Swift CoreGraphics (`Scripts/generate-icon.swift`), original graphite squircle & ascending chart geometry. | Clear (original work) |
| **Fonts** | Apple system San Francisco (`NSFont.systemFont`, SwiftUI `.system(...)`) used exclusively on macOS per Apple license terms. | Clear |
| **Icons / Symbols** | Apple SF Symbols used exclusively on macOS per Apple SF Symbols license terms. | Clear |
| **Third-Party Dependencies** | **Zero** external SwiftPM packages, SDKs, frameworks, or embedded libraries. 100% Apple native frameworks (`SwiftUI`, `SwiftData`, `Charts`, `PDFKit`, `AppKit`, `Accelerate`). | Clear |
| **Screenshots** | 10 fresh Retina (`2880×1800`) screenshots generated from isolated synthetic demo workspace; zero personal data, zero third-party logos, zero broker UI. | Clear |
| **Example Playbook / Strategy Names** | Generic technical methodology labels only (`Quarterly Theory`, `MMXM`, `CRT`, `Supply & Demand`, `Elliott Wave`, `Custom`) — no proprietary third-party course PDFs, videos, logos, or broker endorsements. | Clear |
| **Product Name (`Journivex`)** | No exact public match found, but phonetic/class neighbors (`JOURNAVX®`, `Journyx®`, `Journiv`, `Journex`) identified above. | **Manual formal trademark clearance recommended** |
