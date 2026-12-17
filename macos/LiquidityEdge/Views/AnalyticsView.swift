import SwiftUI
import Charts
import AppKit

enum AnalyticsMode { case analytics, setups, statistics }

/// Clean, deterministic Historical Breakdowns, Timing Heatmaps, Cohort Statistics, and Mistakes Audit.
/// Zero AI, zero ML, zero Kelly sizing, zero counterfactual predictions.
struct AnalyticsView: View {
    @Environment(JournalStore.self) private var store
    @Environment(\.presentRootSheet) private var presentRootSheet
    var mode: AnalyticsMode
    var openPlaybook: ((PlaybookDraft) -> Void)? = nil

    @State private var filter = TradeFilter()
    @State private var dimension = AnalysisDimension.setup
    @State private var metric = GroupMetric.averageR
    @State private var curveMode = CurveMode.r
    @State private var exportedPDFURL: URL?

    var body: some View {
        let unfiltered = filter.isEmpty
        let cal = store.preferences.calendar
        let data = unfiltered ? store.scopedTrades : filter.apply(store.scopedTrades, calendar: cal)
        let p = unfiltered ? store.scopedPerformance : AnalyticsEngine.performance(data)
        let curve = unfiltered ? store.scopedCurve : AnalyticsEngine.curve(data)

        ScrollView {
            LazyVStack(alignment: .leading, spacing: 22) {
                headerSection(data: data)

                if let url = exportedPDFURL {
                    pdfSuccessBanner(url: url)
                }

                FilterBar(allTrades: store.scopedTrades, calendar: cal, filter: $filter)

                if data.isEmpty {
                    Panel {
                        EmptyJournal(
                            title: L10n.tr("Henüz gözlem yok", en: "No observations yet."),
                            subtitle: L10n.tr("Analiz için işlem ekleyin veya filtreleri genişletin.", en: "Add trades or adjust filters to inspect historical breakdowns.")
                        )
                    }
                } else {
                    switch mode {
                    case .analytics:
                        breakdownsAndHeatmapsBody(data: data, performance: p, curve: curve, unfiltered: unfiltered, calendar: cal)
                    case .setups:
                        setupsBreakdownBody(data: data, unfiltered: unfiltered, calendar: cal)
                    case .statistics:
                        statisticsBody(data: data, performance: p, curve: curve, unfiltered: unfiltered, calendar: cal)
                    }
                }

                Text(AppAttribution.scopeNotice)
                    .font(.caption)
                    .foregroundStyle(Palette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .pagePadding()
        }
        .background(Palette.canvas)
    }

    // MARK: - Header & PDF Banner

    private func headerSection(data: [TradeRecord]) -> some View {
        let title: String
        let subtitle: String
        switch mode {
        case .analytics:
            title = L10n.tr("Tarihsel Kırılımlar ve Isı Haritası", en: "Historical Breakdowns & Heatmaps")
            subtitle = L10n.tr("Boyut bazlı dağılımlar, seans zamanlama ısı haritası, aylık disiplin ve komisyon dökümü.", en: "Dimension breakdowns, half-hour timing heatmap, monthly rule adherence, and historical distributions.")
        case .setups:
            title = L10n.tr("Strateji Dağılım Özeti", en: "Strategy Breakdown Summary")
            subtitle = L10n.tr("Kayıtlı stratejilerinizin tarihsel istatistikleri ve model kombinasyonları.", en: "Descriptive historical statistics across recorded strategies and confirmation combinations.")
        case .statistics:
            title = L10n.text("Statistics")
            subtitle = L10n.tr("Kapsamlı tarihsel performans ölçütleri ve şeffaf formül tanımları.", en: "Comprehensive historical performance metrics and transparent calculation definitions.")
        }

        return HStack(alignment: .top, spacing: 20) {
            PageHeader(title: title, subtitle: subtitle)
            Spacer(minLength: 8)
            HStack(spacing: 10) {
                Button {
                    if let url = Self.performExportPDF(mode: mode, filter: filter, trades: data, in: store) {
                        exportedPDFURL = url
                    }
                } label: { Label(L10n.tr("PDF Raporu", en: "PDF Report"), systemImage: "doc.richtext") }
                    .buttonStyle(EdgeButtonStyle(prominent: false))
                    .disabled(data.isEmpty)
                if mode == .setups {
                    Button {
                        let draft = PlaybookDraft()
                        if let openPlaybook { openPlaybook(draft) } else { presentRootSheet?(.playbookEditor(draft)) }
                    } label: { Label(L10n.text("New setup"), systemImage: "plus") }
                        .buttonStyle(EdgeButtonStyle())
                }
            }
        }
    }

    private func pdfSuccessBanner(url: URL) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.mint)
            Text(L10n.tr("PDF raporu kaydedildi: \(url.lastPathComponent)", en: "PDF report saved: \(url.lastPathComponent)"))
                .font(.system(size: 12, weight: .medium)).foregroundStyle(Palette.ink)
            Spacer()
            Button { SandboxFileAccess.openInWorkspace(url) } label: { Label(L10n.tr("PDF'i Aç", en: "Open PDF"), systemImage: "doc.viewfinder") }
                .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
            Button { SandboxFileAccess.revealInFinder(url) } label: { Label("Finder", systemImage: "folder") }
                .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
            Button { exportedPDFURL = nil } label: { Image(systemName: "xmark").font(.caption) }
                .buttonStyle(.plain).foregroundStyle(Palette.muted)
        }
        .padding(12)
        .background(Palette.mint.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Palette.mint.opacity(0.28), lineWidth: 0.9))
    }

    // MARK: - Mode 1: Breakdowns & Heatmaps

    private func breakdownsAndHeatmapsBody(
        data: [TradeRecord],
        performance p: Performance,
        curve: [CurvePoint],
        unfiltered: Bool,
        calendar: Calendar
    ) -> some View {
        let groups = unfiltered ? store.cachedGroups(by: dimension) : AnalyticsEngine.groups(data, by: dimension, calendar: calendar)
        let heatmap = unfiltered ? store.scopedHeatmapBuckets : AnalyticsEngine.heatmapBuckets(data, calendar: calendar)
        let months = unfiltered ? store.scopedMonthlyProcess : AnalyticsEngine.monthlyProcess(data, calendar: calendar)
        let comparisons = unfiltered ? store.scopedComparisons : AnalyticsEngine.comparisons(data)

        return VStack(alignment: .leading, spacing: 20) {
            Panel(title: L10n.tr("Tarihsel Sermaye Eğrisi", en: "Historical Performance Curve")) {
                VStack(alignment: .leading, spacing: 12) {
                    SegmentedTabs(options: CurveMode.allCases, selection: $curveMode, title: { $0.rawValue })
                    EquityChart(points: curve, mode: curveMode, height: 240)
                }
            }

            Panel(title: L10n.tr("Boyut Bazlı Tarihsel Kırılım", en: "Dimension Historical Breakdown")) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 12) {
                        Picker(L10n.text("Group by"), selection: $dimension) {
                            ForEach(AnalysisDimension.allCases) { Text(L10n.text($0.rawValue)).tag($0) }
                        }.pickerStyle(.menu).frame(maxWidth: 230)
                        Picker(L10n.text("Metric"), selection: $metric) {
                            ForEach(GroupMetric.allCases, id: \.self) { Text(L10n.text($0.rawValue)).tag($0) }
                        }.pickerStyle(.menu).frame(maxWidth: 210)
                        Spacer()
                    }
                    GroupBarChart(groups: groups, metric: metric)
                    GroupMetricsTable(groups: groups, currency: store.accountCurrency)
                }
            }

            Panel(
                title: L10n.tr("Zamanlama Isı Haritası", en: "Entry Timing Heatmap"),
                subtitle: L10n.tr("Haftanın günü ve 30 dakikalık giriş aralıkları (seçili saat dilimi)", en: "Day of week × half-hour entry buckets in configured timezone")
            ) {
                PerformanceHeatmap(trades: data, calendar: calendar, precomputedBuckets: heatmap)
            }

            Panel(title: L10n.tr("Aylık Kural Uyumu", en: "Monthly Rule Compliance")) {
                VStack(alignment: .leading, spacing: 10) {
                    MonthlyComplianceChart(months: months, calendar: calendar, height: 210)
                    let correlation = AnalyticsEngine.correlation(months.compactMap { m in m.performance.averageR.map { (m.performance.compliance, $0) } })
                    Text(L10n.text(correlation.map { "Monthly compliance ↔ expectancy Pearson r = \(Format.number($0)). Association is not causation; \(months.count) monthly observations." } ?? "Correlation needs at least three months with recorded R and variation in both metrics."))
                        .font(.caption)
                        .foregroundStyle(Palette.muted)
                }
            }

            Panel(title: L10n.tr("Teyit Karşılaştırmaları", en: "Historical Factor Comparisons")) {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 340), spacing: 14)], spacing: 14) {
                    ForEach(comparisons) { cmp in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(L10n.text(cmp.title)).font(EdgeType.label)
                            comparisonRow(cmp.left)
                            Divider()
                            comparisonRow(cmp.right)
                        }
                        .padding(12)
                        .background(Palette.field.opacity(0.45), in: RoundedRectangle(cornerRadius: 8))
                    }
                }
            }
        }
    }

    // MARK: - Mode 2: Setups Breakdown

    private func setupsBreakdownBody(data: [TradeRecord], unfiltered: Bool, calendar: Calendar) -> some View {
        let groups = unfiltered ? store.cachedGroups(by: .setup) : AnalyticsEngine.groups(data, by: .setup, calendar: calendar)
        let edges = unfiltered ? store.scopedEdgeMatrix : AnalyticsEngine.edgeMatrix(data)
        return VStack(alignment: .leading, spacing: 20) {
            Panel(title: L10n.tr("Strateji Performans Tablosu", en: "Strategy Historical Table")) {
                GroupMetricsTable(groups: groups, currency: store.accountCurrency)
            }
            edgeMatrixPanel(edges)
        }
    }

    // MARK: - Mode 3: Statistics & Definitions

    private func statisticsBody(
        data: [TradeRecord],
        performance p: Performance,
        curve: [CurvePoint],
        unfiltered: Bool,
        calendar: Calendar
    ) -> some View {
        let cur = store.accountCurrency
        let rows: [(String, String)] = [
            (L10n.tr("Toplam İşlem", en: "Total Trades"), "\(p.count) (\(p.wins)W · \(p.losses)L · \(p.breakevens)BE)"),
            (L10n.tr("Net K/Z", en: "Net PnL"), Format.money(p.netPnL, currency: cur)),
            (L10n.tr("Brüt Kâr / Brüt Zarar", en: "Gross Profit / Gross Loss"), "\(Format.money(p.grossProfit, currency: cur)) / −\(Format.money(p.grossLoss, currency: cur))"),
            (L10n.tr("Toplam Komisyon ve Masraf", en: "Total Commissions & Fees"), Format.money(p.totalFees, currency: cur)),
            (L10n.tr("Kazanma Oranı (tümü / BE hariç)", en: "Win Rate (all / excl. BE)"), "\(Format.percent(p.winRate)) / \(Format.percent(p.decidedWinRate))"),
            (L10n.tr("Kâr Faktörü", en: "Profit Factor"), Format.factor(p)),
            (L10n.tr("Kazanç / Zarar Oranı", en: "Payoff Ratio"), p.payoffRatio.map { Format.number($0) } ?? "—"),
            (L10n.tr("Tarihsel Beklenti", en: "Historical Expectancy"), Format.money(p.expectancy, currency: cur)),
            (L10n.tr("Toplam R / Ortalama R", en: "Total R / Average R"), "\(Format.r(p.totalR)) / \(Format.r(p.averageR)) (n=\(p.rCount))"),
            (L10n.tr("Maksimum Gerçekleşen Drawdown", en: "Max Realized Drawdown"), Format.money(p.maxDrawdown, currency: cur)),
            (L10n.tr("En İyi / En Kötü İşlem", en: "Best / Worst Trade"), "\(Format.money(p.bestTrade, currency: cur)) / \(Format.money(p.worstTrade, currency: cur))"),
            (L10n.tr("En Uzun Kazanç / Zarar Serisi", en: "Longest Win / Loss Streak"), "\(p.longestWinStreak) / \(p.longestLossStreak)"),
            (L10n.tr("Kural Uyumu", en: "Rule Compliance"), Format.percent(p.compliance))
        ]

        return VStack(alignment: .leading, spacing: 20) {
            Panel(title: L10n.tr("Tarihsel İstatistik Tablosu", en: "Historical Statistics Table")) {
                VStack(spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { idx, item in
                        HStack {
                            Text(item.0).font(.system(size: 12)).foregroundStyle(Palette.muted)
                            Spacer()
                            Text(verbatim: item.1).font(.system(size: 12.5, weight: .semibold)).monospacedDigit()
                        }
                        .padding(.vertical, 8)
                        if idx < rows.count - 1 { Divider().overlay(Palette.lineSubtle) }
                    }
                }
            }

            Panel(title: L10n.tr("Dağılım Grafiği (Scatter)", en: "Historical Trade Scatter")) {
                TradeScatterChart(trades: data)
            }

            Panel(title: L10n.tr("Şeffaf Hesaplama Tanımları", en: "Transparent Calculation Definitions")) {
                Text(L10n.text("All PnL metrics use gross PnL minus fees. Win/loss rates include breakeven trades in the denominator. Expectancy is net PnL ÷ trades; expectancy in R and average R both equal total recorded R ÷ trades with R. Average winning R uses winners only. Profit factor is gross net winners ÷ absolute net losers; ∞ means wins with no losses, and — means undefined. Drawdown starts from zero cumulative PnL. Percentage equity uses the configured starting account size, without deposits or withdrawals. Streaks reset on breakeven. Session labels are recorded manually; time buckets use the configured trading time zone. Multi-label groups can overlap."))
                    .font(EdgeType.caption)
                    .foregroundStyle(Palette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func comparisonRow(_ group: MetricGroup) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(L10n.text(group.name)).font(.system(size: 12, weight: .medium))
                Text(L10n.text("n = \(group.performance.count) · \(Format.percent(group.performance.winRate)) WR")).font(.caption).foregroundStyle(Palette.muted)
            }
            Spacer()
            Text(Format.r(group.performance.averageR)).font(.system(size: 17, weight: .semibold, design: .rounded)).foregroundStyle(Palette.outcome(group.performance.averageR ?? 0))
        }
    }

    private func edgeMatrixPanel(_ edges: [EdgeCombination]) -> some View {
        Panel(title: L10n.tr("Teyit Kombinasyon Matrisi", en: "Confirmation Combination Matrix"), subtitle: L10n.tr("Geçmiş kayıtlarda birlikte görülen teyitler", en: "Recorded model confirmation combinations")) {
            if edges.isEmpty { Text(L10n.text("Record valid model confirmations to reveal combinations.")).foregroundStyle(Palette.muted) }
            ForEach(edges) { edge in
                HStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(edge.name).font(.system(size: 13, weight: .semibold))
                        Badge(text: edge.sampleLabel, color: edge.performance.count < 30 ? Palette.amber : Palette.info)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        HStack(spacing: 10) {
                            Text(Format.percent(edge.performance.winRate) + " WR").foregroundStyle(Palette.ink)
                            Text(Format.r(edge.performance.averageR)).fontWeight(.bold).foregroundStyle(Palette.outcome(edge.performance.averageR ?? 0))
                        }
                        Text(L10n.text("Avg winning R \(Format.r(edge.performance.averageWinningR)) · n = \(edge.performance.count)")).foregroundStyle(Palette.muted)
                    }.font(.caption.monospaced())
                }
                .padding(.horizontal, 12).padding(.vertical, 9)
                .background(Palette.field.opacity(0.45), in: RoundedRectangle(cornerRadius: 8))
            }
        }
    }

    @MainActor @discardableResult
    static func performExportPDF(
        mode: AnalyticsMode,
        filter: TradeFilter,
        trades: [TradeRecord],
        in store: JournalStore
    ) -> URL? {
        let cal = store.preferences.calendar
        let ordered = AnalyticsEngine.ordered(trades)
        let title: String
        let prefix: String
        let template: PDFReportService.ReportTemplate
        switch mode {
        case .setups:
            title = L10n.tr("Strateji Karşılaştırma Raporu", en: "Strategy Comparison Report")
            prefix = "Journivex-Strategies"
            template = .strategyComparison
        case .statistics:
            title = L10n.tr("Tarihsel İstatistik Raporu", en: "Historical Statistics Report")
            prefix = "Journivex-Statistics"
            template = .monthlyPerformance
        case .analytics:
            title = L10n.tr("Tarihsel Performans Analiz Raporu", en: "Historical Performance Analytics Report")
            prefix = "Journivex-Analytics"
            template = .monthlyPerformance
        }

        let periodLabel: String
        if let from = filter.from, let to = filter.to {
            periodLabel = "\(Format.date(from, calendar: cal)) – \(Format.date(to, calendar: cal))"
        } else if let first = ordered.first?.date, let last = ordered.last?.date {
            periodLabel = "\(Format.date(first, calendar: cal)) – \(Format.date(last, calendar: cal)) (n=\(ordered.count))"
        } else {
            periodLabel = L10n.tr("Tüm Kayıtlar", en: "All Records")
        }

        let request = PDFReportService.ReportRequest(
            template: template,
            title: title,
            subtitle: filter.isEmpty ? L10n.tr("Hesap Geneli Tarihsel Rapor", en: "Full Account Historical Report") : L10n.tr("Filtrelenmiş Tarihsel Rapor", en: "Filtered Historical Report"),
            periodLabel: periodLabel,
            accountName: store.selectedAccount.displayName,
            currency: store.accountCurrency,
            startingBalance: store.selectedAccount.startingBalance,
            trades: ordered,
            allAccountTrades: store.scopedTrades,
            calendar: cal,
            reviewNotes: nil
        )
        let fileName = PDFReportService.sanitizedFileName(prefix: prefix, period: filter.isEmpty ? "All" : "Filtered")
        switch PDFReportService.exportWithSavePanel(request: request, suggestedFileName: fileName) {
        case .success(let url): return url
        case .failure(let error): store.report(error); return nil
        case nil: return nil
        }
    }
}

struct GroupMetricsTable: View {
    var groups: [MetricGroup]
    var currency: String
    private let widths: [CGFloat] = [180, 42, 72, 68, 84, 114, 110, 56]
    var body: some View {
        ScrollView(.horizontal) {
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    ForEach(Array(["COHORT", "N", "WR", "BE %", "AVG R", "NET PNL", "EXPECTANCY", "PF"].enumerated()), id: \.offset) { index, label in
                        Text(L10n.text(label)).font(.system(size: 9, weight: .medium, design: .monospaced)).foregroundStyle(Palette.muted)
                            .frame(width: widths[index], alignment: index == 0 ? .leading : .trailing)
                    }
                }.padding(.horizontal, 12).padding(.vertical, 12).background(Palette.raised.opacity(0.7))
                ForEach(Array(groups.enumerated()), id: \.element.id) { index, group in
                    let performance = group.performance
                    HStack(spacing: 12) {
                        Text(group.name).fontWeight(.medium).frame(width: widths[0], alignment: .leading).lineLimit(2)
                        Text(performance.count.description).foregroundStyle(Palette.muted).frame(width: widths[1], alignment: .trailing)
                        Text(Format.percent(performance.winRate)).frame(width: widths[2], alignment: .trailing)
                        Text(Format.percent(performance.breakevenRate)).foregroundStyle(performance.breakevens > 0 ? Palette.cyan : Palette.muted).frame(width: widths[3], alignment: .trailing)
                        Text(Format.r(performance.averageR)).foregroundStyle(Palette.outcome(performance.averageR ?? 0)).frame(width: widths[4], alignment: .trailing)
                        Text(Format.money(performance.netPnL, currency: currency)).foregroundStyle(Palette.outcome(performance.netPnL)).frame(width: widths[5], alignment: .trailing)
                        Text(Format.money(performance.expectancy, currency: currency)).frame(width: widths[6], alignment: .trailing)
                        Text(Format.factor(performance)).frame(width: widths[7], alignment: .trailing)
                    }
                    .font(.system(size: 11)).monospacedDigit().textSelection(.enabled)
                    .padding(.horizontal, 12).padding(.vertical, 13)
                    .background(index.isMultiple(of: 2) ? Palette.raised.opacity(0.18) : Color.clear)
                    if index < groups.count - 1 { Rectangle().fill(Palette.muted.opacity(0.08)).frame(height: 1) }
                }
            }.clipShape(RoundedRectangle(cornerRadius: 9)).overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(Palette.muted.opacity(0.1)))
                .padding(.bottom, 5)
        }
        .accessibilityLabel(L10n.tr("Performans grupları tablosu", en: "Performance groups table"))
    }
}

struct MistakesView: View {
    @Environment(JournalStore.self) private var store
    var body: some View {
        let mistakes = store.scopedMistakes
        let ruleBreakTrades = store.scopedTrades.filter { !$0.compliant }
        let breakPerf = AnalyticsEngine.performance(ruleBreakTrades)
        ScrollView { LazyVStack(alignment: .leading, spacing: 24) {
            PageHeader(eyebrow: "Process audit", title: "The cost of breaking your rules.", subtitle: "Profitable mistakes are still mistakes. Learn from the process.")
            if !mistakes.isEmpty {
                GlassRibbon(accent: Palette.amber) {
                    HStack(spacing: 0) {
                        TerminalMetric(title: L10n.tr("KURAL İHLALLİ İŞLEM", en: "RULE VIOLATION TRADES"), value: "\(ruleBreakTrades.count)", color: Palette.amber, subtitle: L10n.tr("Toplam \(store.scopedTrades.count) işlem içinde", en: "Of \(store.scopedTrades.count) total trades"))
                        Rectangle().fill(Palette.line.opacity(0.7)).frame(width: 1, height: 40).padding(.horizontal, 16)
                        TerminalMetric(title: L10n.tr("İHLAL NET SONUÇ", en: "VIOLATION NET PNL"), value: Format.money(breakPerf.netPnL, currency: store.accountCurrency), color: Palette.outcome(breakPerf.netPnL), subtitle: "Total R " + Format.r(breakPerf.totalR))
                        Rectangle().fill(Palette.line.opacity(0.7)).frame(width: 1, height: 40).padding(.horizontal, 16)
                        TerminalMetric(title: L10n.tr("EN SIK HATA", en: "MOST FREQUENT MISTAKE"), value: mistakes.first.map { L10n.text($0.name) } ?? "—", color: Palette.ink, subtitle: mistakes.first.map { "n = \($0.performance.count)" } ?? "")
                    }
                }
            }
            if mistakes.isEmpty { EmptyJournal(title: "No rule violations recorded.", subtitle: "Honest process reviews are the foundation of a useful journal.") }
            ForEach(mistakes) { mistake in
                Panel(accent: Palette.amber) {
                    HStack(alignment: .center, spacing: 20) {
                        Image(systemName: "exclamationmark.shield").font(.system(size: 22, weight: .light)).foregroundStyle(Palette.amber)
                            .frame(width: 48, height: 48)
                            .background(Palette.amber.opacity(0.09), in: RoundedRectangle(cornerRadius: 13))
                            .overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(Palette.amber.opacity(0.24), lineWidth: 1))
                        VStack(alignment: .leading, spacing: 8) {
                            Text(verbatim: L10n.text(mistake.name)).font(.system(size: 16, weight: .bold)).tracking(-0.3).fixedSize(horizontal: false, vertical: true)
                            Text(L10n.text("\(mistake.performance.count) trades · \(Format.percent(mistake.performance.winRate)) win rate")).foregroundStyle(Palette.muted).font(.system(size: 11))
                        }
                        Spacer(minLength: 12)
                        VStack(alignment: .trailing, spacing: 6) { Text("TOTAL R").font(.system(size: 9, weight: .semibold, design: .monospaced)).foregroundStyle(Palette.muted); Text(Format.r(mistake.performance.totalR)).font(.system(size: 23, weight: .bold, design: .rounded)).foregroundStyle(Palette.amber).monospacedDigit() }
                        VStack(alignment: .trailing, spacing: 6) { Text(L10n.text("NET PNL")).font(.system(size: 9, weight: .semibold, design: .monospaced)).foregroundStyle(Palette.muted); Text(Format.money(mistake.performance.netPnL, currency: store.accountCurrency)).font(.system(size: 20, weight: .semibold, design: .rounded)).foregroundStyle(Palette.outcome(mistake.performance.netPnL)).monospacedDigit() }
                    }
                    if mistake.performance.netPnL > 0 { Label(L10n.text("Positive outcome, poor process"), systemImage: "exclamationmark.triangle").foregroundStyle(Palette.amber).font(.caption) }
                }
            }
            if !mistakes.isEmpty { Text(L10n.text("A trade can break multiple rules; counts and PnL overlap between mistakes.")).font(.caption).foregroundStyle(Palette.muted) }
        }.pagePadding() }
    }
}
