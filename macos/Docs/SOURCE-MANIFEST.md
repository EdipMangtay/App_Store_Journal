# Journivex 7.0.0 — Final Source & Build Manifest

- **Repository:** https://github.com/EdipMangtay/App_Store_Journal
- **Branch:** `main`
- **Previous Public Snapshot Commit:** `ac689b2f044b3f3cf66ea4083b36d3af993824a8`
- **Pre-Transformation Legacy Base Revision (Reference Only):** `5395271`
- **Product / App Store Name:** `Journivex` / `Journivex: Trading Journal`
- **Bundle Identifier:** `com.liquidityedge.journal`
- **Swift Module Name:** `LiquidityEdge` (preserved for SwiftData compatibility)
- **Version / Build:** `7.0.0` (`700`)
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
| Application Swift Sources | `macos/LiquidityEdge/**/*.swift` | 53 |
| Automated Test Swift Sources | `macos/Tests/*.swift` | 5 |
| Build, Archive, Verify & Preview Scripts | `macos/Scripts/*` | 8 |
| App Resources (`Info.plist`, Entitlements, `PrivacyInfo.xcprivacy`, `AppIcon.appiconset`) | `macos/LiquidityEdge/Resources/` | 15 |
| Xcode Project & Shared Scheme | `macos/LiquidityEdge.xcodeproj/` | 2 |
| SwiftPM Core Package | `macos/Package.swift`, `macos/VERSION` | 2 |
| Mac App Store Screenshots (EN + TR `2880 × 1800`) | `macos/AppStoreAssets/{en-US,tr}/*.png` | 20 |
| Consolidated Engineering & Metadata Reports | `macos/Docs/*.md`, `macos/QA/README.md` | 10 |
| Root Documentation, CI & Issue Templates | `README.md`, `PRIVACY.md`, `SUPPORT.md`, `SECURITY.md`, `CHANGELOG.md`, `THIRD-PARTY-NOTICES.md`, `.gitignore`, `.github/` | 11 |
| **Total Tracked Files** | | **126** |

---

## 3. Verified Local Artifact Integrity (Stored Outside Git)

Generated artifacts are excluded by `.gitignore` and stored outside the public repository.

| Artifact | Signing Status | Architecture | Binary Size | Universal Executable SHA-256 |
|---|---|---|---|---|
| `Journivex-7.0.0.xcarchive` → `Products/Applications/Journivex.app/Contents/MacOS/Journivex` | **AD-HOC LOCAL ONLY** (NOT Apple Distribution signed; structural validation only) | `x86_64 arm64` | 14 MB (Universal) | `4baf24212ae43e6d2a3d9bece652160bd2358ab857ca6fea3b516d4ac28d5cba` |

---

## 4. Test & Sanitizer Summary on Exact Source Revision

- **Unique Automated Tests:** `78` (`AnalyticsTests`: 15, `LocalizationTests`: 2, `PersistenceTests`: 11, `ReleaseCertificationTests`: 15, `WorkstationTests`: 35)
- **SwiftPM (`swift test`):** `17 / 17 PASS` (`0.65 s`)
- **Native XCTest:** `78 / 78 PASS` (`19.82 s`, `0` failures)
- **Thread Sanitizer (TSan):** `78 / 78 PASS` (`40.79 s`, `0` data races)
- **Address Sanitizer (ASan):** `78 / 78 PASS` (`36.34 s`, `0` memory errors)
- **Main Thread Checker (MTC):** `78 / 78 PASS` (`18.43 s`, `0` UI-thread issues)
- **Compiler Warnings (Debug / Release / Analyze):** `0` Swift warnings
- **Sandboxed Bundle Launch (`verify-installed --demo`):** `PASS`
