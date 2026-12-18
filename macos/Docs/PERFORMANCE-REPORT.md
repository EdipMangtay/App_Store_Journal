# Journivex 7.0.0 — Performance Optimization & Benchmark Report

- **Product:** Journivex 7.0.0 (`700`) · **Date:** 2026-12-18
- **Test Environment:** Apple Silicon (`arm64`, Apple M3 Pro), Release (`-O -whole-module-optimization`) isolated synthetic datasets, and sandboxed Universal Release `Journivex.app`.
- **Important Measurement Distinction:**
  - Engine computation timings below measure pure Swift calculation latency in Release (`-O`) mode, separate from SwiftUI frame rendering.
  - Full application launch timings measure end-to-end macOS launch of the sandboxed Release `Journivex.app` (`NSWorkspace.openApplication` until a normal-layer `layer=0` main window `>= 1024 × 680` appears).
  - Runtime measurements were performed on **Apple Silicon (`arm64`)**; Intel (`x86_64`) compilation was verified via `lipo -archs`, while physical Intel hardware runtime testing was **not** performed.

---

## 1. Key Performance Optimizations Applied

1. **`JournalInsightsEngine` Linear-Time Review Audit (`O(N²)` → `O(N)`):** Replaced nested `reviewedTrades.contains(where:)` with single-pass partitioning, cutting 50,000-trade Insights computation from **`1,613.62 ms` → `239.32 ms`** (**6.74× speedup**).
2. **Large-Journal Search Responsiveness (`TradeSearch`, `TradesView`, `PerformanceExplorerView`):**
   - Increased `TradeSearch.haystackCache.countLimit` from `8,192` to `65,536` to eliminate LRU cache thrashing on 10,000–50,000 trade journals.
   - Added a fast UTF-8 ASCII + Turkish normalizer (`ı/İ`, `ğ/Ğ`, `ş/Ş`, `ö/Ö`, `ü/Ü`, `ç/Ç`) bypassing slow ICU diacritic folding on common inputs, plus literal byte substring matching (`range(of:options: .literal)`).
   - Cached filtered/sorted rows in `TradesView` and distinct dropdown options in `PerformanceExplorerView`, with 80 ms text-query debouncing on datasets > 250 trades so row selection and typing stay responsive.
3. **Zero AI / ML Overhead:** Removing 5,769 lines of legacy ML training/inference reduced single-arch stripped native Release binary size to **7.1 MB** (`14 MB` Universal `arm64 + x86_64`).

---

## 2. Scaling Benchmarks (`0` to `50,000` Synthetic Trades, Release `-O`)

| Trades (`n`) | Perf + Curve (ms) | Search Cold (ms) | Search Warm (ms) | Explorer (ms) | Strategy Cmp (ms) | Journal Insights (ms) | Equity & DD Lab (ms) | CSV Export (ms) | CSV Import (ms) |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 0 | 0.07 | 0.22 | 0.00 | 0.07 | 0.09 | 0.04 | 0.00 | 1.61 | 0.39 |
| 10 | 0.04 | 0.23 | 0.04 | 0.01 | 0.22 | 2.44 | 0.15 | 2.69 | 2.30 |
| 100 | 0.06 | 0.63 | 0.31 | 0.02 | 0.19 | 2.10 | 0.49 | 12.38 | 12.80 |
| 1,000 | 0.39 | 3.97 | 2.11 | 0.15 | 0.98 | 5.30 | 2.35 | 78.83 | 94.23 |
| 5,000 | 1.49 | 16.56 | 8.87 | 0.47 | 4.19 | 19.99 | 10.09 | 389.82 | 468.25 |
| 10,000 | 3.52 | 33.48 | 17.44 | 1.06 | 8.86 | 42.18 | 20.90 | 781.89 | 936.33 |
| 50,000 | 20.92 | 172.27 | 92.82 | 7.09 | 47.84 | 239.32 | 110.92 | 3,887.15 | *(skipped at 50k)* |

---

## 3. Store Lifecycle, CRUD, Account Switching, Backup & PDF (`1,000`-Trade Synthetic Store)

| Operation | Measured Time | Notes |
|---|---:|---|
| Empty `JournalStore` initialization | 19.07 ms | Fresh isolated SwiftData store |
| 1,000-trade `JournalStore` initialization | 78.51 ms | Parallel decode + workspace analytics cache build |
| Trade creation (`save` on 1,000-trade DB) | 79.02 ms | Atomic SwiftData write + cache rebuild |
| Trade edit (`save` on 1,000-trade DB) | 77.90 ms | Atomic SwiftData update + cache rebuild |
| Trade deletion (`deleteTrade` on 1,000-trade DB) | 117.86 ms | Includes automatic pre-delete JSON recovery snapshot (`0600`) |
| 10× repeated account switching | 674.70 ms | **67.47 ms / switch** |
| JSON full backup export (1,000 trades) | 37.77 ms | Output size: `2,148 KB` |
| JSON full backup restore (1,000 trades) | 656.23 ms | Validation + transactional SwiftData restore |
| Native PDF report generation (1,000 trades) | 65.97 ms | Multi-page vector `PDFKit` + `CoreGraphics` |

---

## 4. Sandboxed Release Application Runtime Metrics (`Journivex.app`, Demo Mode)

Measured by launching the archived Universal Release `Journivex.app` (`JOURNAL_LAUNCH_DEMO=1`), recording time until `isFinishedLaunching && layer=0 main window >= 1024×680`, then sampling RSS and CPU after a 3-second idle settle window:

| Run | Window Ready Time | Idle Resident Memory (RSS) | Idle CPU |
|---|---:|---:|---:|
| Cold Launch | 496.8 ms | 125.8 MB | 0.0% |
| Warm Launch #1 | 444.7 ms | 126.6 MB | 0.1% |
| Warm Launch #2 | 441.5 ms | 122.9 MB | 0.1% |

---

## 5. Stability & Concurrency Verification

- **Thread Sanitizer (78/78 tests):** 0 data races (`40.79 s`).
- **Address Sanitizer (78/78 tests):** 0 memory errors / leaks (`36.34 s`).
- **Main Thread Checker (78/78 tests):** 0 main-thread UI violations (`18.43 s`).
- **Repeated Product Tour Stability:** 10 consecutive full-tour loops verified zero memory/state leaks and complete real-journal isolation (`testProductTourTenIterationsAndDemoIsolation`).
