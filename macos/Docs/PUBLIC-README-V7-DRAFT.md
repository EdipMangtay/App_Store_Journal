# Journivex — Native macOS Trading Journal & Historical Performance Analytics

> **DRAFT FOR DEVELOPER APPROVAL** — Prepared for the public product repository (`https://github.com/EdipMangtay/Trading_journals`). Do not publish until reviewed and until the verified support email is filled in below.

**Understand your performance. Refine your process.**

Journivex is a free, private, native macOS trading journal and historical performance analytics workstation built exclusively with Apple native frameworks (`SwiftUI`, `SwiftData`, `Swift Charts`, `PDFKit`, `AppKit`).

- **100% Local-First:** Every trade, screenshot, strategy note, review, and report stays strictly on your Mac.
- **No Cloud, No Account, No Subscription, No Ads, No Telemetry:** Works completely offline with zero network entitlements.
- **Zero Artificial Intelligence, Zero Predictive Models, Zero Signals:** Every chart, card, and report is calculated deterministically from your own recorded historical journal entries.
- **macOS 14.0+ Universal (`arm64` Apple Silicon + `x86_64` Intel).**

---

## What's Inside Journivex 7.0.0

### Workspace
- **Overview Dashboard:** Realized Net P&L, Recorded Balance, Win Rate (including & excluding breakeven), Profit Factor, Payoff Ratio, Average R, Maximum Realized Drawdown, Commissions & Fees, Cumulative Realized P&L Curve, Monthly Performance, Journal & Review Completion, Daily Notes, Recent Trades, and customizable dashboard widgets.
- **Trading Journal:** Native sortable desktop table, toggleable right-side Trade Inspector, Quick Entry (`⌘N`) & Advanced Entry (`⇧⌘N`), Screenshot Gallery, Missed Trades log, Saved Filter Presets, Batch Tagging, explicit Duplicate Confirmation, CSV Import/Export, and Undo.
- **Trading Calendar:** Daily recorded P&L/R, trade counts, weekly & monthly totals, journal/review completion indicators, and custom notes/tags for both trading and non-trading days.
- **Daily Planner, Process Tracker & Reflection Journal:** Fully user-controlled daily objectives, rules, checklist templates, reusable planning templates, transparent process completion formulas (`completed / total × 100`), and a personal reflection workspace.

### Analysis (100% Deterministic Historical Analytics)
- **Historical Performance Explorer:** Filter recorded trades across 14 dimensions (date range, account, instrument, strategy, session, direction, day of week, outcome, tags, confirmations, duration, recorded risk, mistakes, rule adherence) with 16 reproducible metrics and direct source-record drill-down.
- **Historical Equity & Drawdown Lab:** Cumulative realized P&L, recorded balance, High-Water Mark, underwater curve, drawdown & recovery episode durations, quarterly distribution, return histogram, descriptive R-multiple distribution, and Historical Period A vs Period B comparison.
- **Journal Insights:** Automatically calculated factual summary cards directly from selected historical records — click any card to inspect the exact underlying trades. Includes record completeness indicators, missing-field drill-down, tag frequencies, and mistake summaries.
- **Strategy Comparison Studio:** Neutrally compare two or more recorded strategies side by side with sample size notes, Wilson 95% confidence intervals, normalized historical cumulative curves, outcome histograms, and session/instrument splits.
- **Trade Review Studio:** Structured 6-question retrospective review workflow, factual recorded summary, visual timeline built strictly from recorded timestamps and user-supplied screenshots, custom tags, and self-assigned review grades.

### Management
- **Playbook Library:** Organize personal strategy rules, checklists, ideal screenshots, notes, and linked historical statistics.
- **Accounts & Records:** Multi-account tracking (Personal, Evaluation, Funded, Custom) with recorded starting balances, realized P&L, manual deposit/withdrawal logs, fees, and user-configured account rule comparisons (explicitly distinguishing closed-trade historical records from unavailable live intraday equity).
- **Reports & Exports:** 7 native local PDF report templates (Daily, Weekly, Monthly, Account History, Strategy Comparison, Trade Review, Annual Historical Summary), full JSON backup/restore, and CSV export/import.

---

## Informational Scope Notice

**English:**
Journivex is a personal trading journal and historical performance analytics application. It does not provide investment advice, trading signals, brokerage services or personalized financial recommendations. Historical results do not guarantee future performance.

**Türkçe:**
Journivex, kişisel işlem günlüğü ve geçmiş performans analizi uygulamasıdır. Yatırım tavsiyesi, işlem sinyali, aracılık hizmeti veya kişiselleştirilmiş finansal öneri sunmaz. Geçmiş sonuçlar gelecekteki performansı garanti etmez.

---

## Release Lineage & Upgrade Compatibility

- **Journivex 7.0.0 (Current Generation):** Complete architectural transformation into a deterministic historical trading journal and analytics workstation. All artificial intelligence, machine learning, predictive forecasting, and risk-sizing recommendation modules from earlier builds have been completely removed.
- **Legacy Liquidity Edge Releases (v1–v6 / prior Liquidity Edge builds):** Earlier releases published under the **Liquidity Edge** name were prior versions and did not contain the Journivex 7.0.0 architecture, Journal Insights, Performance Explorer, Strategy Studio, Trade Review Studio, or Process Tracker.
- **Seamless Existing-User Data Migration:** Journivex 7.0.0 preserves the existing macOS Bundle Identifier (`com.liquidityedge.journal`), SwiftData schema compatibility, local store path, and full JSON/CSV backup compatibility so existing Liquidity Edge users retain all recorded trades, screenshots, playbooks, accounts, reviews, and preferences without data loss.

---

## Gizlilik Politikası & Destek (Privacy Policy & Support)

> Anchor preserved: `#gizlilik-politikas%C4%B1--destek-privacy-policy--support`

### Gizlilik Politikası / Privacy Policy (Summary)
- **Yerel İşleme ve Depolama / Local Processing & Storage:** Journivex tüm işlem kayıtlarınızı, ekran görüntülerinizi, notlarınızı, stratejilerinizi ve raporlarınızı yalnızca kendi Mac'inizde yerel olarak işler ve saklar. Geliştirici tarafında hiçbir veri toplanmaz, saklanmaz veya işlenmez.
- **Yapay Zekâ, Bulut veya Ağ Erişimi Yok / Zero AI, Cloud, or Network Access:** Uygulama yapay zekâ, makine öğrenimi, harici API, bulut veritabanı, reklam, telemetri, analitik SDK veya ağ istemci izni (`com.apple.security.network.client`) içermez.
- **Yedekler ve Dışa Aktarım / Backups & Exports:** Otomatik kurtarma kopyaları ve manuel JSON/CSV/PDF dışa aktarımları yalnızca kullanıcının seçtiği yerel konumlara yazılır ve hiçbir harici servise otomatik gönderilmez.
- **Veri Silme / Data Deletion:** Tüm kayıtlarınızı uygulama içinden veya yerel Mac depolama klasöründen dilediğiniz zaman kalıcı olarak silebilirsiniz.
- **Harici Bağlantılar / External Links:** Ayarlar → Hakkında bölümündeki Gizlilik Politikası, Destek ve Apple Standart EULA bağlantıları yalnızca kullanıcı tıkladığında varsayılan tarayıcıda açılır.

### Destek / Support
- **GitHub Issues (Public Bug Reports & Feedback):** https://github.com/EdipMangtay/Trading_journals/issues
- **Developer Support Email:** `[TO BE ADDED BY DEVELOPER: Verified support email address before publication]`
- **License Agreement (Apple Standard EULA):** https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
- **Developer:** Edip Mangtay · © 2026 Edip Mangtay
