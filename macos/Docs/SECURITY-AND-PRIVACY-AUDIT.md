# Logverna 7.0.0 — Security & Privacy Audit Report

- **Product:** Logverna 7.0.0 (`701`) · **Bundle ID:** `com.liquidityedge.journal`
- **Audit Date:** 2026-12-18 · **Result:** **PASS** (Zero secrets, zero network entitlements, zero tracking/telemetry, verified sandbox & privacy manifest).

---

## 1. Local-First & Offline Architecture Verification

| Control | Expected | Verified State |
|---|---|---|
| Mandatory account / sign-in | None | Verified — opens directly into local SwiftData store or isolated demo workspace |
| External backend / cloud database | None | Verified — `cloudKitDatabase: .none`; zero external endpoints |
| Analytics / telemetry / crash SDK | None | Verified — zero third-party frameworks |
| Advertising / tracking SDK | None | Verified — `NSPrivacyTracking = false`, `NSPrivacyTrackingDomains = []` |
| External AI / ML services | None | Verified — zero AI/ML imports or endpoints |
| Broker / trade execution connectivity | None | Verified — zero brokerage APIs or order-routing code |
| Network client / server entitlement | Absent | Verified via `plutil` and `codesign -d --entitlements - --xml` on archived `Logverna.app` |
| App Sandbox (`com.apple.security.app-sandbox`) | `true` | Verified in `Logverna.entitlements` and archived `Logverna.app` |
| User-selected file access (`com.apple.security.files.user-selected.read-write`) | `true` | Verified — used strictly for user-initiated `NSOpenPanel` / `NSSavePanel` JSON, CSV, PDF, and screenshot access |
| Hardened Runtime | Enabled | Verified (`ENABLE_HARDENED_RUNTIME = YES`) in Release & Archive configs |
| Export Compliance (`ITSAppUsesNonExemptEncryption`) | `false` | Verified in `Info.plist` (uses standard Apple OS APIs only; no custom encryption) |

---

## 2. Apple Privacy Manifest (`PrivacyInfo.xcprivacy`) Verification

Validated with `plutil -lint` and automated test (`ReleaseCertificationTests.testAIRemovalStaticAndRuntimeRegressionSuite`):
- `NSPrivacyTracking`: `false`
- `NSPrivacyTrackingDomains`: `[]`
- `NSPrivacyCollectedDataTypes`: `[]`
- `NSPrivacyAccessedAPITypes`:
  - `NSPrivacyAccessedAPICategoryUserDefaults` — Reason `CA92.1` (application preferences, onboarding/tour completion flags)
  - `NSPrivacyAccessedAPICategoryFileTimestamp` — Reasons `C617.1`, `DDA9.1` (local automatic recovery snapshot ordering and user-selected file access)

---

## 3. Application Security Controls

1. **Backup Validation & Atomic Restores:** `BackupService.validate` rejects duplicate IDs, malformed JSON, empty inputs, and invalid records before mutating SwiftData state.
2. **Owner-Only Backup Permissions:** Automatic local recovery snapshots (`Journal-Backups/`) are written atomically with `0600` POSIX permissions.
3. **CSV Formula Injection Neutralization:** `CSVCodec.export` prefixes text fields beginning with `=`, `+`, `-`, `@`, `\t`, or `\r` with an apostrophe (`'`), verified by `AnalyticsTests.testCSVProtectsSpreadsheetCellsAndPreservesPreciseRecord`.
4. **External Link Safety:** Privacy, Support, Repository, Issues, Apple EULA, and `mailto:tradingmangtay@gmail.com` links hand off via standard macOS `NSWorkspace` / SwiftUI `Link` without adding any network entitlement.
5. **Clear Scope Separation & KVKK Disclosure:** `PRIVACY.md`, `SUPPORT.md`, and `Settings → Privacy / About` explicitly distinguish on-device local journal processing (zero developer collection) from voluntary support communications sent by email or public GitHub Issues, include a structured Turkish KVKK Article 10/11 notice for voluntary support correspondence, and transparently flag Gmail/GitHub cross-border transfer verification (KVKK Article 9) for independent legal confirmation.

---

## 4. Public Repository Security & Secret Scan

- **Existing Public Commit Inspection (`bc0a918`):** Scanned all 133 files in initial commit `bc0a918`. **Result:** **0** private keys, **0** GitHub tokens, **0** AWS/API secrets, **0** real financial databases or user backups. Identified 5 non-secret local filesystem paths in legacy v6/v7 docs, 1 placeholder email in an obsolete draft file, and legacy Windows/direct-distribution scripts — all removed cleanly in the finalized commit (without rewriting public Git history).
- **Final Staged Snapshot Scan:** Automated scanner checks every staged Git blob for PEM/private keys, GitHub/API tokens, credentials, `.p12`/`.p8`/`.store`/`.sqlite`/`.xcarchive`/`.dmg`/`.pkg` binaries, private local paths, placeholder emails, and prohibited AI symbols before pushing.
- **CI Workflow Hardening (`.github/workflows/build.yml`):** Read-only `permissions: contents: read`, commit-pinned `actions/checkout`, zero signing secrets, zero binary release jobs, zero raw test artifact uploads.
