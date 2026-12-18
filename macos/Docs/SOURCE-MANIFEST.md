# Logverna 7.0.0 — Final Source & Build Manifest

- **Repository:** https://github.com/EdipMangtay/App_Store_Journal
- **Branch:** `main`
- **Previous Public Snapshot Commit:** `c54e13987e4df7409594348b56f615a55e851145`
- **Pre-Transformation Legacy Base Revision (Reference Only):** `5395271`
- **Product / App Store Name:** `Logverna`
- **Subtitles (EN / TR):** `Trading Journal & Analytics` / `İşlem Günlüğü ve Analiz`
- **Slogan:** `Track. Review. Improve.`
- **Bundle Identifier (Preserved):** `com.liquidityedge.journal`
- **Swift Module Name (Preserved):** `LiquidityEdge` (required for SwiftData entity compatibility)
- **Version / Build:** `7.0.0` (`701`)
- **Minimum Deployment Target:** `macOS 14.0`
- **Compiled Architectures:** Universal (`arm64` + `x86_64`)
- **External Dependencies:** `0` (Apple native frameworks only; no `Package.resolved` needed)

---

## 1. Local Verification Toolchain

- **Xcode:** `27.3` (`Build 27C47`)
- **Swift:** `6.4.4` (`swiftlang-6.4.4.3.6 clang-2100.5.3.3`)
- **Host Architecture:** Apple Silicon (`arm64`, Apple M3 Pro)

---

## 2. Source Tree Inventory

| Category | Path | Count |
|---|---|---:|
| Application Swift Sources | `macos/Logverna/**/*.swift` | 53 |
| Automated Test Swift Sources | `macos/Tests/*.swift` | 5 |
| Build, Archive, Verify & Preview Scripts | `macos/Scripts/*` | 8 |
| App Resources (`Info.plist`, `Logverna.entitlements`, `PrivacyInfo.xcprivacy`, `AppIcon.appiconset`) | `macos/Logverna/Resources/` | 15 |
| Xcode Project & Shared Scheme | `macos/Logverna.xcodeproj/` | 2 |
| SwiftPM Core Package (`LogvernaCore`) | `macos/Package.swift`, `macos/VERSION` | 2 |
| Mac App Store Screenshots (EN + TR `2880 × 1800` Opaque RGB) | `macos/AppStoreAssets/{en-US,tr}/*.png` | 20 |
| Consolidated Engineering & Metadata Reports | `macos/Docs/*.md`, `macos/QA/README.md` | 10 |
| Root Documentation, CI & Issue Templates | `README.md`, `PRIVACY.md`, `SUPPORT.md`, `SECURITY.md`, `CHANGELOG.md`, `THIRD-PARTY-NOTICES.md`, `.gitignore`, `.github/` | 11 |
| **Total Tracked Files** | | **126** |

---

## 3. Verified Local Artifact Integrity (Stored Outside Git)

Generated artifacts are excluded by `.gitignore` and stored outside the public repository.

| Artifact | Signing Status | Architecture | Binary Size | Universal Executable SHA-256 |
|---|---|---|---|---|
| `Logverna-7.0.0.xcarchive` (Build `701`) → `Products/Applications/Logverna.app/Contents/MacOS/Logverna` | **AD-HOC LOCAL ONLY** (NOT Apple Distribution signed; structural validation only) | `x86_64 arm64` | 14 MB (Universal) | `f3925aef76af61aa9905e5cc4b60f1f252ebf2612ec05ef048cd9e4f40f1f053` |

---

## 4. Test & Verification Summary on Exact Source Revision

- **Unique Automated Tests:** `78` (`AnalyticsTests`: 15, `LocalizationTests`: 2, `PersistenceTests`: 11, `ReleaseCertificationTests`: 15, `WorkstationTests`: 35)
- **SwiftPM (`swift test`, `LogvernaCoreTests`):** `17 / 17 PASS` (`0.64 s`)
- **Native XCTest (`LogvernaTests`):** `78 / 78 PASS` (`20.11 s`, `0` failures)
- **Compiler & Static Analyzer Warnings (Debug / Universal Release / Analyze):** `0` Swift warnings
- **Sandboxed Bundle Launch (`verify-installed --demo`):** `PASS`
