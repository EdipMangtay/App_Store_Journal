<p align="center">
  <img src="macos/LiquidityEdge/Resources/Assets.xcassets/AppIcon.appiconset/icon_128x128@2x.png" alt="Journivex App Icon" width="96" height="96" />
</p>

# Journivex: Trading Journal

**A native, local-first trading journal and historical performance analytics workstation for macOS.**
*Understand your performance. Refine your process.*

[English](#english) · [Türkçe](#türkçe) · [Privacy Policy](PRIVACY.md) · [Support](SUPPORT.md) · [Security](SECURITY.md) · [Changelog](CHANGELOG.md) · [Third-Party Notices](THIRD-PARTY-NOTICES.md)

| | |
|---|---|
| **App Store Name** | Journivex: Trading Journal |
| **Subtitle** | Trading Journal & Analytics |
| **Version / Build** | `7.0.0` (`700`) |
| **Platform** | macOS 14.0 (Sonoma) or later · Universal (`arm64` Apple Silicon + `x86_64` Intel) |
| **Distribution** | Mac App Store exclusively · Free (no subscription, no ads, no IAP) |
| **Availability Status** | **In final preparation for Mac App Store submission — not yet available on the Mac App Store.** |
| **Languages** | English, Turkish |
| **Developer & Support** | Edip Mangtay · [tradingmangtay@gmail.com](mailto:tradingmangtay@gmail.com) |

![Journivex Overview Dashboard](macos/AppStoreAssets/en-US/01-Overview-Dashboard.png)

> **Informational Scope Notice (English):** Journivex is a personal trading journal and historical performance analytics application. It does not provide investment advice, trading signals, brokerage services or personalized financial recommendations. Historical results do not guarantee future performance.
>
> **Kapsam Bildirimi (Türkçe):** Journivex, kişisel işlem günlüğü ve geçmiş performans analizi uygulamasıdır. Yatırım tavsiyesi, işlem sinyali, aracılık hizmeti veya kişiselleştirilmiş finansal öneri sunmaz. Geçmiş sonuçlar gelecekteki performansı garanti etmez.

---

## English

### What Journivex Does

Journivex is built exclusively for **macOS** using Apple native frameworks (`SwiftUI`, `SwiftData`, `Swift Charts`, `AppKit`, `PDFKit`, `Accelerate`). It helps retail traders record trades, maintain a personal playbook, review execution discipline, and study their **recorded** historical performance completely offline on their Mac.

Every metric is calculated deterministically from recorded journal entries using transparent mathematical definitions:
- **No artificial intelligence** and **no machine learning**.
- **No predictive models**, **no trading signals**, **no recommended risk or position sizes**, and **no brokerage execution**.
- **No user account**, **no cloud backend**, **no telemetry**, and **no ads**.

### Core Capabilities

#### Workspace
- **Overview Dashboard:** Realized Net P&L, recorded balance (clearly separated from trading-only P&L when cash flows exist), win rate (including and excluding breakeven trades), profit factor, payoff ratio, average R, maximum realized drawdown, commissions and fees, cumulative realized P&L curve, monthly summary, recent trades, journal and review completion, daily notes, and customizable widgets.
- **Trading Journal:** Sortable native macOS table with toggleable right-side Trade Inspector, Quick Entry (`⌘N`) and Advanced Entry (`⇧⌘N`), Screenshot Gallery, Missed Trades log, saved filters, batch tagging, duplicate with confirmation, CSV import/export, and undo.
- **Trading Calendar:** Realized daily P&L and trade counts, weekly and monthly totals, journal/review completion badges, and daily notes and personal tags (including non-trading days).
- **Daily Planner, Process Tracker & Reflection Journal:** User-controlled daily objectives, personal rules, reusable templates, copy-previous-plan, transparent checklist completion formulas (`completed ÷ total × 100`), and personal reflection summaries.

#### Deterministic Historical Analysis
- **Historical Performance Explorer:** Filter recorded history across 14 dimensions (date, account, instrument, strategy, session, direction, weekday, outcome, tags, confirmations, duration, recorded risk, mistakes, rule adherence) with 16 reproducible metrics, multi-currency safety guard, and source-record drill-down.
- **Historical Equity & Drawdown Lab:** Realized exit-chronology equity curve, high-water mark, underwater drawdown curve, drawdown and recovery episode durations, quarterly distribution, R-multiple and return histograms, and historical period comparisons.
- **Journal Insights:** Grounded factual summary cards generated directly from selected historical records — click any card to inspect the exact underlying trades, plus record completeness auditing and tag/mistake breakdowns.
- **Strategy Comparison Studio:** Neutral side-by-side comparison of two or more recorded strategies with sample-size notes, Wilson 95% confidence intervals, normalized cumulative curves, and outcome histograms.
- **Trade Review Studio:** Structured 6-question retrospective review workflow, visual timeline built strictly from recorded timestamps and user-supplied screenshots, custom tags, and self-assigned review grades.

#### Management
- **Playbook Library:** Organize personal strategy rules, checklists, ideal screenshots, notes, and linked historical statistics.
- **Accounts & Records:** Personal, Evaluation, Funded, and custom account records with starting balance, realized trading P&L, manual deposits/withdrawals, fees, and user-defined rule comparisons (clearly flagging live-equity rules and missing exit timestamps as unverifiable from local history).
- **Reports & Exports:** 7 native local PDF report templates (Daily, Weekly, Monthly, Account History, Strategy Comparison, Trade Review, Annual Historical Summary), full JSON backup/restore, and CSV import/export. Legacy Liquidity Edge JSON/CSV backups remain compatible.
- **Interactive 10-Step Product Tour & Demo Workspace:** Runs strictly in isolated memory with synthetic demo trades without touching personal records.

### Screenshots (English — Retina `2880 × 1800`, Synthetic Demo Data)

| | |
|---|---|
| ![Trading Journal](macos/AppStoreAssets/en-US/02-Trading-Journal.png) | ![Trade Review Studio](macos/AppStoreAssets/en-US/03-Trade-Review-Studio.png) |
| ![Performance Explorer](macos/AppStoreAssets/en-US/04-Performance-Explorer.png) | ![Journal Insights](macos/AppStoreAssets/en-US/05-Journal-Insights.png) |
| ![Strategy Studio](macos/AppStoreAssets/en-US/06-Strategy-Comparison-Studio.png) | ![Trading Calendar](macos/AppStoreAssets/en-US/07-Trading-Calendar.png) |
| ![Daily Planner](macos/AppStoreAssets/en-US/08-Daily-Planner.png) | ![Accounts & Records](macos/AppStoreAssets/en-US/09-Accounts-And-Records.png) |
| ![Privacy & Local Storage](macos/AppStoreAssets/en-US/10-Privacy-And-Local-Storage.png) | |

Turkish screenshots (`2880 × 1800`) are stored in [`macos/AppStoreAssets/tr/`](macos/AppStoreAssets/tr/) and indexed in [`macos/Docs/APP-STORE-ASSET-MANIFEST.md`](macos/Docs/APP-STORE-ASSET-MANIFEST.md).

### Local-First Privacy Architecture

- All journal data is stored locally in SwiftData inside the macOS App Sandbox container.
- App Sandbox enabled with `com.apple.security.files.user-selected.read-write` only and **zero network entitlements**.
- Hardened Runtime enabled for Release and Mac App Store archives.
- `PrivacyInfo.xcprivacy` declares `NSPrivacyTracking = false`, zero collected data types, and accurate required-reason API declarations (`UserDefaults` and `FileTimestamp`).
- Automatic local backups respect your configured retention setting (`10`, `20`, `30`, `60`, or `Unlimited`); manual backups are never deleted automatically.
- See [PRIVACY.md](PRIVACY.md) for complete bilingual details.

### Building & Testing from Source (Developers)

**Requirements**
- macOS 14.0+ (development & runtime testing verified on Apple Silicon; Universal binary includes `arm64` and `x86_64`).
- Xcode 16+ (verified locally with Xcode 27.3 / Swift 6.4.4 and in GitHub Actions on `macos-15`).
- Zero third-party dependencies (no CocoaPods, Carthage, or external SwiftPM packages).

**Run from `macos/`:**
```bash
# Core SwiftPM tests (models, financial engines, search, CSV, localization)
swift test

# Clean Debug build (unsigned)
xcodebuild clean build -project LiquidityEdge.xcodeproj -scheme LiquidityEdge \
  -configuration Debug CODE_SIGNING_ALLOWED=NO

# Clean Universal Release build (arm64 + x86_64, unsigned)
xcodebuild clean build -project LiquidityEdge.xcodeproj -scheme LiquidityEdge \
  -configuration Release ARCHS='arm64 x86_64' ONLY_ACTIVE_ARCH=NO CODE_SIGNING_ALLOWED=NO

# Static Analyzer
xcodebuild analyze -project LiquidityEdge.xcodeproj -scheme LiquidityEdge \
  -configuration Debug CODE_SIGNING_ALLOWED=NO

# Full native XCTest suite
xcodebuild test -project LiquidityEdge.xcodeproj -scheme LiquidityEdge \
  -destination 'platform=macOS' CODE_SIGN_IDENTITY="-" CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM=""

# Local sandboxed Mac App Store archive + structural validation (ad-hoc unless DEVELOPMENT_TEAM is set)
bash Scripts/archive-appstore.sh 7.0.0
```

**Mac App Store Signing:** This public repository contains no signing certificates or private keys. For App Store distribution, open `macos/LiquidityEdge.xcodeproj` in Xcode, configure your Apple Developer Team locally under *Signing & Capabilities*, archive with `Apple Distribution` signing, and validate in Xcode Organizer.

### Known Limitations & Rights

- **Local-only:** No cloud sync between Macs (use JSON backups to migrate data).
- **Historical only:** No live market data or brokerage feed; intraday live-equity rules are explicitly flagged as unverifiable from local records.
- **Intel runtime caveat:** The `x86_64` slice is compiled and verified via `lipo`, while runtime testing was performed on Apple Silicon hardware.
- **Source Rights:** **Copyright © 2026 Edip Mangtay. All rights reserved.** This public repository is shared for transparency and review only — **no open-source license is granted**. See [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).

---

## Türkçe

### Journivex Nedir?

Journivex, yalnızca **macOS** için Apple'ın yerel framework'leriyle (`SwiftUI`, `SwiftData`, `Swift Charts`, `AppKit`, `PDFKit`, `Accelerate`) geliştirilmiş, tamamen yerel ve çevrimdışı çalışan bir işlem günlüğü ve geçmiş performans analizi uygulamasıdır.

Tüm metrikler kendi kayıtlı işlem geçmişinizden şeffaf ve deterministik formüllerle hesaplanır:
- **Yapay zekâ** ve **makine öğrenmesi** yoktur.
- **Tahmin modeli**, **işlem sinyali**, **risk/pozisyon boyutu önerisi** ve **aracı kurum emir iletimi** yoktur.
- **Kullanıcı hesabı**, **bulut sunucusu**, **telemetri** ve **reklam** yoktur.

### Temel Özellikler

- **Çalışma Alanı:** Genel Bakış (gerçekleşen Net K/Z, kayıtlı ve işlem bakiyesi ayrımı, kazanma oranı, kâr faktörü, ortalama R, maksimum gerçekleşen düşüş, komisyonlar, özelleştirilebilir kartlar), İşlem Günlüğü (sıralanabilir masaüstü tablosu, Denetçi paneli, Hızlı/Gelişmiş Giriş, Ekran Görüntüsü Galerisi, Alınmayan İşlemler, toplu etiketleme, geri alma), Takvim (gerçekleşen günlük/haftalık/aylık sonuçlar ve gün notları) ve Günlük Planlayıcı + Süreç Takibi + Yansıma Günlüğü.
- **Deterministik Geçmiş Analizi:** 14 boyutlu Tarihsel Performans Gezgini (çoklu para birimi korumalı), Tarihsel Sermaye ve Drawdown Laboratuvarı (gerçekleşen kapanış kronolojisi), kaynak işlemlere bağlı Günlük İçgörüleri, Wilson %95 güven aralıklı tarafsız Strateji Karşılaştırma Stüdyosu ve 6 soruluk geriye dönük İşlem İnceleme Stüdyosu.
- **Yönetim:** Playbook Kütüphanesi, Hesaplar ve Kayıtlar (nakit akışı ve kullanıcı tanımlı limit karşılaştırmaları), 7 yerel PDF rapor şablonu + JSON/CSV yedekleme (eski Liquidity Edge yedekleriyle uyumlu) ve ayrı bellekte çalışan 10 adımlı etkileşimli Ürün Turu.

### Gizlilik, Destek ve Telif Hakkı

- Tüm günlük kayıtları yalnızca Mac'inizde App Sandbox içinde saklanır; ağ yetkisi yoktur. Ayrıntılar için [PRIVACY.md](PRIVACY.md).
- Destek, gizlilik ve güvenlik iletişimi: **[tradingmangtay@gmail.com](mailto:tradingmangtay@gmail.com)** · [SUPPORT.md](SUPPORT.md) · [SECURITY.md](SECURITY.md) · [GitHub Issues](https://github.com/EdipMangtay/App_Store_Journal/issues).
- **Dağıtım Durumu:** Uygulama yalnızca Mac App Store dağıtımı için son hazırlık aşamasındadır ve henüz Mac App Store'da yayımlanmamıştır.
- **Telif Hakkı:** **© 2026 Edip Mangtay. Tüm hakları saklıdır.** Bu depo şeffaflık ve inceleme amacıyla herkese açıktır; **açık kaynak lisansı verilmemiştir**. Bkz. [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).
- **Yasal Bağlantılar:** [Gizlilik Politikası](PRIVACY.md) · [Apple Standart EULA](https://www.apple.com/legal/internet-services/itunes/dev/stdeula/)
