# Third-Party Notices & Intellectual Property Summary

## 1. Source Ownership & License Status

All source code, Xcode project configuration, Swift test suites, scripts, documentation, the procedurally generated application icon, and the synthetic App Store screenshots in this repository are:

**Copyright © 2026 Edip Mangtay. All rights reserved.**

This repository is published publicly for transparency, reproducibility, and review. **No open-source license (such as MIT, Apache-2.0, or GPL) has been granted.** Viewing or cloning this repository on GitHub does not authorize copying, modifying, redistributing, sublicensing, or republishing the software or its assets without explicit written permission from the copyright holder ([tradingmangtay@gmail.com](mailto:tradingmangtay@gmail.com)).

## 2. Verified Component Inventory

| Component | Owner / Source | Redistributed in Repo | Redistribution & License Basis |
|---|---|---|---|
| Application Swift / SwiftUI / AppKit source (`macos/Logverna/`) | Edip Mangtay | Yes | Developer-owned; All Rights Reserved |
| Automated tests (`macos/Tests/`) | Edip Mangtay | Yes | Developer-owned; All Rights Reserved |
| Build, archive, verification & preview scripts (`macos/Scripts/`) | Edip Mangtay | Yes | Developer-owned; All Rights Reserved |
| Application icon (`AppIcon.appiconset`) | Edip Mangtay (generated procedurally via `macos/Scripts/generate-icon.swift` using Core Graphics) | Yes | Original developer-created artwork; zero third-party graphics |
| App Store screenshots (`macos/AppStoreAssets/`) | Edip Mangtay (rendered from the app using isolated synthetic demo records) | Yes | Original captures; zero personal or real financial data |
| Apple SDK frameworks (`SwiftUI`, `SwiftData`, `Swift Charts`, `AppKit`, `PDFKit`, `Accelerate`, `Foundation`, `CoreGraphics`, `XCTest`) | Apple Inc. | **No** (dynamically linked from macOS / Xcode SDK) | Used under the Apple Developer Program License Agreement and Xcode SLA |
| San Francisco system font | Apple Inc. | **No** (rendered by macOS at runtime) | No font files are bundled or redistributed |
| SF Symbols | Apple Inc. | **No** (referenced strictly by system symbol name at runtime) | Used in accordance with Apple SF Symbols guidelines; not modified or exported as standalone artwork |
| `actions/checkout` (v4.2.2, commit-pinned in `.github/workflows/build.yml`) | GitHub, Inc. (MIT License) | **No** (executed on GitHub Actions CI runners only) | CI tooling only; not linked into or distributed with the application |

## 3. Third-Party Dependencies

Logverna has **zero third-party runtime or compile-time code dependencies** — no external SwiftPM packages, CocoaPods, Carthage frameworks, vendored libraries, custom font files, or third-party stock images. `macos/Package.swift` declares zero external dependencies, so no `Package.resolved` lock file is required.

## 4. Trademarks & Brand Review Caveat

- Apple, Mac, macOS, Mac App Store, Xcode, SF Symbols, and San Francisco are trademarks of Apple Inc. Logverna is not endorsed by or affiliated with Apple Inc.
- GitHub is a trademark of GitHub, Inc.
- Logverna is not affiliated with, endorsed by, or sponsored by any brokerage, exchange, proprietary trading firm, or financial educator. Sample instrument/strategy labels in the isolated Demo Workspace represent generic trading terminology.
- **Preliminary Trademark Search Notice (Not Legal Clearance):** Preliminary public searches on 2026-12-18 covering the Apple App Store (iTunes Search API), GitHub repository index, and general web search found **zero exact matches** for `"Logverna"` in software, finance, or trading applications. Similar non-exact spellings exist outside trading journals (e.g., several small personal/logging GitHub repositories named `Logvera` and unrelated audio track titles `Loverna` / `Loevera`). A preliminary public search does **not** constitute worldwide or national legal trademark clearance (official USPTO, EUIPO/TMview, WIPO, and TÜRKPATENT registers and Nice Classes 9/36/42 require formal legal search by trademark counsel).

## 5. Components Requiring Additional Permission

None identified in the redistributed codebase or assets. Any future third-party library or visual asset must be audited and documented in this file before inclusion.
