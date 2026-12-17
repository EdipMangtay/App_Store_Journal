# Journivex 7.0.0 — Security, Privacy & AI-Removal Technical Audit

- **Date:** 2026-12-17
- **Target Bundle:** `macos/build/appstore/Journivex-7.0.0.xcarchive/Products/Applications/Journivex.app`
- **Bundle Identifier:** `com.liquidityedge.journal` · **Version / Build:** `7.0.0` (`700`)

## 1. Sandbox, Entitlements & Privacy Manifest Verification
- `com.apple.security.app-sandbox`: **`true`**
- `com.apple.security.files.user-selected.read-write`: **`true`**
- `com.apple.security.network.client`: **absent** (verified programmatically in `archive-appstore.sh` and `testAIRemovalStaticAndRuntimeRegressionSuite`)
- `com.apple.security.network.server`: **absent**
- `ITSAppUsesNonExemptEncryption`: **`false`**
- `PrivacyInfo.xcprivacy`: valid plist (`plutil -lint OK`), `NSPrivacyTracking = false`, `NSPrivacyCollectedDataTypes = []`, Required Reason APIs declared (`UserDefaults: CA92.1`, `FileTimestamp: C617.1, DDA9.1`).
- Universal architecture (`lipo -archs`): `x86_64 arm64`.
- Signing status of local archive: **AD-HOC LOCAL ONLY** (`Apple Distribution` certificate not installed in local Keychain).

## 2. AI & Financial Advice Elimination Proof
- Deleted source files verified absent: `EdgeMLEngine.swift`, `StrategyIntelligenceEngine.swift`, `ResearchLabView.swift`, `QuantView.swift`.
- Static scan of all `53` active Swift files in `macos/LiquidityEdge/` confirmed **0 matches** for removed AI/ML/Kelly/Monte Carlo/Counterfactual symbols.
- All 7 generated PDF report templates verified free of AI/ML/Kelly text and carrying the exact bilingual historical scope notice.

## 3. Memory, Concurrency & Input Safety
- **Address Sanitizer (ASan):** `73/73` tests PASSED, 0 memory safety issues (`QA/TestResults/ASanResults.xcresult`).
- **Thread Sanitizer (TSan):** `73/73` tests PASSED, 0 data races (`QA/TestResults/TSanResults.xcresult`).
- **Main Thread Checker (MTC):** `73/73` tests PASSED, 0 UI main-thread violations (`QA/TestResults/mtc-test.log`).
- **Xcode Static Analyze:** `ANALYZE SUCCEEDED` (`QA/TestResults/xcode-static-analyze.log`).
- **CSV Formula Injection Protection:** Leading `=`, `+`, `-`, `@` neutralized on export and restored on import (`AnalyticsTests`).
- **Backup Security:** 512 MB max import limit, atomic decode validation, duplicate ID rejection, pre-delete additive local recovery snapshots.
