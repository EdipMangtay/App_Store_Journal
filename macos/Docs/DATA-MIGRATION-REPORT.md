# Journivex 7.0.0 — Data Preservation & Migration Report

- **Product:** Journivex 7.0.0 (`700`) · **Preserved Bundle ID:** `com.liquidityedge.journal`
- **Date:** 2026-12-18 · **Status:** **PASS** (Verified on isolated synthetic V1/V2 SwiftData stores and legacy JSON/CSV backups; real user journal untouched).

---

## 1. Preserved Identity & Storage Continuity

To guarantee zero data loss when existing Liquidity Edge users upgrade to Journivex 7.0.0 via the Mac App Store:

| Persistence Identifier | Value Preserved | Reason |
|---|---|---|
| macOS Bundle Identifier | `com.liquidityedge.journal` | Preserves the macOS App Sandbox container (`~/Library/Containers/com.liquidityedge.journal`) and App Store Connect app record. |
| Swift Module Name | `LiquidityEdge` | Preserves SwiftData `@Model` entity class mapping in `JournalSchemaV1` and `JournalSchemaV2`. |
| Local Store Path | `Application Support/LiquidityEdge/Journal.store` | Opens existing local journal databases directly without creating a second database. |
| Automatic Backup Folder | `Application Support/LiquidityEdge/Journal-Backups/` | Preserves existing daily and pre-delete recovery snapshots. |
| Onboarding `UserDefaults` Keys | `liquidityedge.onboarding.welcomeSeen`, `liquidityedge.tour.*`, `journal.started` | Prevents existing users from being forced back into first-launch onboarding solely due to the brand rename. |
| Legacy Navigation Mapping | `JournalPage.fromPersistedRaw(_:)` | Maps removed legacy tabs (`"Research & AI"` → `.insights`, `"Simulations"` → `.analytics`, `"Accounts & Risk"` → `.accounts`, `"Trade Journal"` → `.trades`) cleanly. |

---

## 2. Automated Migration & Compatibility Verification

All migration tests ran against isolated temporary SwiftData stores and synthetic fixtures (never against the developer's personal journal):

1. **SwiftData V1 → V2 Lightweight Migration (`WorkstationTests.testV1MigrationPreservesPayloadRelationshipsAndAccountsAcrossRestart`):**
   - Verified `JournalSchemaV1` store containing trades, binary screenshots + annotation data, setup/playbook relationships, and weekly reviews opens directly in `JournalStore` (`JournalSchemaV2`) with byte-identical `recordData`, intact relationships, intact annotations, multi-account assignment, and persistence across store restart.
2. **Legacy Liquidity Edge v1 & v2 JSON Backups (`WorkstationTests.testExtendedBackupAndLegacyImportPreserveNewMetadata`, `ReleaseCertificationTests.testAllSevenPDFReportTemplatesAndLegacyLiquidityEdgeBackupCompatibility`):**
   - Verified v1 JSON archives (without `workspace` payload) restore cleanly while preserving existing workspace metadata; v2 JSON archives restore all trades, screenshots, playbooks, accounts, reviews, cash flows, day notes, planning templates, process rules, reflections, and preferences.
   - Verified malformed/truncated JSON and duplicate trade IDs are rejected atomically before overwriting existing data.
3. **Legacy `TradeRecord` & `WorkspaceState` JSON Decoding (`WorkstationTests.testQTNarrativeDefaultsAndLegacyTradeRecordDecoding`):**
   - Verified older `TradeRecord` JSON missing newer keys (`narrative`, `biasRelation`, `newsDriver`, `qt.profile`, `supplyDemand`, `elliott`, `indicator`, `customStrategy`) and older `WorkspaceState` JSON missing Journivex 7.0 collections (`planTemplates`, `reflections`, `accountCashFlows`, `dayNotes`, `processRules`, `tradeReviews`, `playbookMeta`, `favoritePages`) decode losslessly via `decodeIfPresent ?? default`.
4. **CSV Round-Trip & Formula Safety (`AnalyticsTests.testCSVQuotedMultilineAndCompleteRoundTrip`, `testCSVProtectsSpreadsheetCellsAndPreservesPreciseRecord`):**
   - Verified quoted multiline notes, microsecond timestamps, explicit `isBreakeven` flags, and spreadsheet formula neutralization (`=`, `+`, `-`, `@`, `\t`, `\r`) round-trip losslessly.
5. **Backup Retention & Manual Backup Preservation (`ReleaseCertificationTests.testPersistenceBackupRestoreRetentionAndAccountIsolation`):**
   - Verified pruning enforces `autoBackupRetentionCount` (with minimum safety floor of 5) strictly on automatic snapshots (`-daily-`, `-before-`), while manual backups (`-manual-`) are never automatically deleted.
6. **Demo Workspace Isolation (`ReleaseCertificationTests.testProductTourTenIterationsAndDemoIsolation`):**
   - Verified 10 full Product Tour iterations in Demo mode use an in-memory SwiftData container (`isStoredInMemoryOnly: true`) and never read or alter the real local store.

---

## 3. Documented Migration Limitations

- **Removed AI Metadata:** Any legacy AI analysis views or cached AI predictions are no longer computed or shown; historical trade records themselves remain 100% intact.
- **Missing Exit Timestamps in Older Records:** Older trades saved without an `exitDate` remain valid and preserved. Realized analytics do not fabricate closing timestamps; they fall back to entry `date` for sequence ordering and explicitly flag `missingExitTimestampCount` (and mark settlement-day account rule verification incomplete until exit timestamps are provided).
- **Single-Mac Local Storage:** No iCloud or external cloud sync is performed; moving between Macs requires manual JSON backup export and import.
