# Journivex 7.0.0 — Quality Assurance Index

Raw `.xcresult` bundles, sanitizer logs, and local Release `.xcarchive` artifacts are intentionally excluded from this public repository (see root `.gitignore`).

Consolidated, sanitized engineering verification reports for the finalized **Journivex 7.0.0 (`700`)** source revision are maintained in [`../Docs/`](../Docs/):

- [FINAL-RELEASE-REPORT.md](../Docs/FINAL-RELEASE-REPORT.md) — Release gates, full test/sanitizer matrix, and remaining manual App Store Connect steps
- [FINAL-POLICY-AUDIT.md](../Docs/FINAL-POLICY-AUDIT.md) — AI/ML & advisory removal audit, scope notices, and trademark review
- [FINANCIAL-VALIDATION.md](../Docs/FINANCIAL-VALIDATION.md) — Financial calculation corrections, reference dataset certification, and numerical robustness
- [DATA-MIGRATION-REPORT.md](../Docs/DATA-MIGRATION-REPORT.md) — Bundle ID preservation, SwiftData V1→V2 migration, and legacy JSON/CSV compatibility
- [PERFORMANCE-REPORT.md](../Docs/PERFORMANCE-REPORT.md) — `0` to `50,000` trade benchmarks, store CRUD latency, and sandboxed launch/RAM/CPU measurements
- [SECURITY-AND-PRIVACY-AUDIT.md](../Docs/SECURITY-AND-PRIVACY-AUDIT.md) — Sandbox entitlements, `PrivacyInfo.xcprivacy`, CSV/backup security, and public repo secret scan
- [APP-STORE-METADATA-AND-REVIEW-NOTES.md](../Docs/APP-STORE-METADATA-AND-REVIEW-NOTES.md) — EN/TR metadata, App Review notes, privacy, export compliance, and accessibility checklist
- [APP-STORE-ASSET-MANIFEST.md](../Docs/APP-STORE-ASSET-MANIFEST.md) — Dimensions, upload order, and SHA-256 checksums for all 20 EN & TR screenshots
- [SOURCE-MANIFEST.md](../Docs/SOURCE-MANIFEST.md) — Complete file inventory, toolchain versions, and verified binary SHA-256
