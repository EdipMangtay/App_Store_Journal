import SwiftUI

/// Neutral Historical Strategy Comparison Studio.
/// Users select 2+ recorded strategies to compare side-by-side metrics, normalized cumulative PnL/R,
/// outcome histograms, R-multiple distributions, session/instrument splits, and Wilson 95% CIs.
/// Never labels any strategy as recommended and never computes capital allocation percentages.
struct StrategyStudioView: View {
    @Environment(JournalStore.self) private var store

    @State private var selectedNames: Set<String> = []
    @State private var useRCurve = false

    private var allStrategies: [HistoricalAnalyticsEngine.HistoricalStrategyMetrics] {
        store.scopedStrategyMetrics
    }

    private var comparedStrategies: [HistoricalAnalyticsEngine.HistoricalStrategyMetrics] {
        let effective = selectedNames.isEmpty
            ? Set(allStrategies.prefix(3).map(\.name))
            : selectedNames
        return allStrategies.filter { effective.contains($0.name) }
    }

    var body: some View {
        let selected = comparedStrategies
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) {
                headerBar

                if allStrategies.isEmpty {
                    Panel {
                        EmptyJournal(
                            title: L10n.tr("Karşılaştırılacak strateji kaydı yok", en: "No strategies recorded yet"),
                            subtitle: L10n.tr("İşlemlerinize strateji atadıktan sonra burada yan yana tarihsel karşılaştırma yapabilirsiniz.", en: "Assign strategies to recorded trades to compare their historical metrics side by side.")
                        )
                    }
                } else {
                    strategySelectorPanel

                    if selected.count < 2 && allStrategies.count >= 2 {
                        Panel {
                            Text(L10n.tr("Yan yana karşılaştırma için en az iki strateji seçin.", en: "Select at least two strategies for side-by-side comparison."))
                                .font(EdgeType.body)
                                .foregroundStyle(Palette.muted)
                        }
                    }

                    if !selected.isEmpty {
                        comparisonTablePanel(selected)
                        chartsSection(selected)
                        distributionsSection(selected)
                    }
                }

                Text(L10n.tr(
                    "Tarafsız Karşılaştırma Notu: Strateji Stüdyosu yalnızca geçmiş kayıtların betimleyici istatistiklerini karşılaştırır. Hiçbir stratejiyi önerilen olarak işaretlemez ve sermaye dağılımı önerisi üretmez. \(AppAttribution.scopeNoticeTR)",
                    en: "Neutral Comparison Note: Strategy Studio compares descriptive statistics from your historical records only. It does not label any strategy as recommended or calculate capital allocation percentages. \(AppAttribution.scopeNoticeEN)"
                ))
                .font(.caption)
                .foregroundStyle(Palette.muted)
                .fixedSize(horizontal: false, vertical: true)
            }
            .pagePadding()
        }
        .background(Palette.canvas)
        .onAppear {
            if selectedNames.isEmpty {
                selectedNames = Set(allStrategies.prefix(3).map(\.name))
            }
        }
    }

    private var headerBar: some View {
        HStack(alignment: .bottom, spacing: 16) {
            PageHeader(
                title: L10n.tr("Strateji Karşılaştırma Stüdyosu", en: "Strategy Comparison Studio"),
                subtitle: L10n.tr(
                    "Kayıtlı stratejilerinizi örneklem boyutu, kural uyumu, drawdown ve dağılım bazında tarafsız biçimde karşılaştırın.",
                    en: "Neutrally compare your recorded strategies by sample size, rule adherence, realized drawdown, and return distributions."
                )
            )
            Spacer()
            Toggle(isOn: $useRCurve) {
                Text(L10n.tr("Grafikte R Göster", en: "Show R on Curve")).font(EdgeType.label)
            }
            .toggleStyle(.switch)
            .fixedSize()
        }
    }

    private var strategySelectorPanel: some View {
        Panel(
            title: L10n.tr("Karşılaştırılacak Stratejileri Seçin", en: "Select Strategies to Compare"),
            subtitle: L10n.tr("İki veya daha fazla strateji seçebilirsiniz", en: "Select two or more strategies")
        ) {
            FlowChips(items: allStrategies) { s in
                let isOn = selectedNames.contains(s.name)
                Button {
                    if isOn {
                        if selectedNames.count > 1 { selectedNames.remove(s.name) }
                    } else {
                        selectedNames.insert(s.name)
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: isOn ? "checkmark.square.fill" : "square")
                            .font(.system(size: 11.5))
                            .foregroundStyle(isOn ? Palette.info : Palette.muted)
                        Text(s.name)
                            .font(.system(size: 12, weight: isOn ? .semibold : .regular))
                            .foregroundStyle(Palette.ink)
                        Text("n=\(s.tradeCount)")
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundStyle(Palette.muted)
                    }
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(isOn ? Palette.selectedFill : Palette.field.opacity(0.45), in: RoundedRectangle(cornerRadius: 7))
                    .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(isOn ? Palette.info.opacity(0.6) : Palette.line, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
        .tourAnchor(.strategyStudio)
    }

    private func comparisonTablePanel(_ selected: [HistoricalAnalyticsEngine.HistoricalStrategyMetrics]) -> some View {
        let cur = store.accountCurrency
        return Panel(
            title: L10n.tr("Yan Yana Tarihsel Karşılaştırma Tablosu", en: "Side-by-Side Historical Comparison Table"),
            subtitle: L10n.tr("Tüm oranlar ve Wilson %95 güven aralıkları yalnızca seçili geçmiş kayıtlardan hesaplanır.", en: "All ratios and Wilson 95% confidence intervals are computed strictly from historical records.")
        ) {
            ScrollView(.horizontal) {
                VStack(alignment: .leading, spacing: 6) {
                    // Header row
                    HStack(spacing: 12) {
                        Text(L10n.tr("Metrik", en: "Metric"))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Palette.muted)
                            .frame(width: 195, alignment: .leading)
                        ForEach(selected) { s in
                            Text(s.name)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(Palette.ink)
                                .frame(width: 165, alignment: .trailing)
                                .lineLimit(1)
                        }
                    }
                    .padding(.horizontal, 10).padding(.vertical, 8)
                    .background(Palette.raised.opacity(0.55), in: RoundedRectangle(cornerRadius: 7))

                    metricRow(L10n.tr("Örneklem Sayısı (n)", en: "Sample Size (n)"), selected) { "\($0.tradeCount) (\($0.wins)W/\($0.losses)L/\($0.breakevens)BE)" }
                    metricRow(L10n.tr("Tarihsel Net K/Z", en: "Historical Net PnL"), selected) { Format.money($0.netPnL, currency: cur) }
                    metricRow(L10n.tr("Kazanma Oranı", en: "Win Rate"), selected) { Format.percent($0.winRate) }
                    metricRow(L10n.tr("Kazanma Oranı %95 GA (Wilson)", en: "Win Rate 95% CI (Wilson)"), selected) { s in
                        if let lo = s.winRateCI95Low, let hi = s.winRateCI95High {
                            return "\(Format.number(lo, digits: 1))% – \(Format.number(hi, digits: 1))%"
                        }
                        return "—"
                    }
                    metricRow(L10n.tr("Ortalama R / Toplam R", en: "Avg R / Total R"), selected) { "\(Format.r($0.averageR)) / \(Format.r($0.totalR))" }
                    metricRow(L10n.tr("Kâr Faktörü", en: "Profit Factor"), selected) { s in
                        s.profitFactor.map { Format.number($0) } ?? "—"
                    }
                    metricRow(L10n.tr("Gerçekleşen Maks. DD", en: "Realized Max Drawdown"), selected) { Format.money($0.maxRealizedDrawdown, currency: cur) }
                    metricRow(L10n.tr("Ortalama Tutma Süresi", en: "Avg Holding Duration"), selected) { s in
                        guard let sec = s.averageDurationSeconds else { return "—" }
                        let m = Int((sec / 60.0).rounded())
                        return m >= 60 ? "\(m / 60)h \(m % 60)m" : "\(m)m"
                    }
                    metricRow(L10n.tr("Komisyon Maliyeti", en: "Commission Costs"), selected) { Format.money($0.commissionCosts, currency: cur) }
                    metricRow(L10n.tr("Kural Uyumu", en: "Rule Adherence"), selected) { Format.percent($0.ruleAdherence) }
                    metricRow(L10n.tr("Örneklem Notu", en: "Sample Size Note"), selected) { $0.sampleSizeExplanation }
                }
            }
        }
    }

    private func metricRow(
        _ label: String,
        _ strategies: [HistoricalAnalyticsEngine.HistoricalStrategyMetrics],
        value: @escaping (HistoricalAnalyticsEngine.HistoricalStrategyMetrics) -> String
    ) -> some View {
        HStack(spacing: 12) {
            Text(label)
                .font(.system(size: 11.5))
                .foregroundStyle(Palette.muted)
                .frame(width: 195, alignment: .leading)
            ForEach(strategies) { s in
                Text(value(s))
                    .font(.system(size: 11.5, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(Palette.ink)
                    .frame(width: 165, alignment: .trailing)
                    .lineLimit(2)
                    .multilineTextAlignment(.trailing)
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(Palette.field.opacity(0.35), in: RoundedRectangle(cornerRadius: 6))
    }

    private func chartsSection(_ selected: [HistoricalAnalyticsEngine.HistoricalStrategyMetrics]) -> some View {
        HStack(alignment: .top, spacing: 18) {
            Panel(
                title: L10n.tr("Normalize Tarihsel Birikimli Eğri", en: "Normalized Historical Cumulative Curve"),
                subtitle: L10n.tr("X ekseni her stratejinin kendi işlem ilerlemesini (%0–%100) gösterir", en: "X-axis shows each strategy's own recorded progress (0–100%)")
            ) {
                StrategyComparisonCurveChart(strategies: selected, useR: useRCurve, currency: store.accountCurrency, height: 235)
            }

            Panel(
                title: L10n.tr("Tarihsel Sonuç Histogramı", en: "Historical Outcome Histogram"),
                subtitle: L10n.tr("Kazanç, başabaş ve zarar yüzdeleri", en: "Win, breakeven, and loss percentages")
            ) {
                StrategyOutcomeHistogramChart(buckets: HistoricalAnalyticsEngine.outcomeHistogram(for: selected), height: 235)
            }
        }
    }

    private func distributionsSection(_ selected: [HistoricalAnalyticsEngine.HistoricalStrategyMetrics]) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 420), spacing: 16)], spacing: 16) {
            ForEach(selected) { s in
                Panel(title: s.name, subtitle: s.sampleSizeExplanation) {
                    VStack(alignment: .leading, spacing: 12) {
                        if s.rDistribution.tradeCount > 0 {
                            RDistributionChart(report: s.rDistribution, currency: store.accountCurrency, height: 155)
                        }
                        HStack(alignment: .top, spacing: 16) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(L10n.tr("Seans Dağılımı", en: "Session Distribution"))
                                    .font(.system(size: 10.5, weight: .semibold)).foregroundStyle(Palette.muted)
                                ForEach(s.sessionDistribution.prefix(4)) { grp in
                                    HStack {
                                        Text(grp.name).font(.system(size: 11))
                                        Spacer()
                                        Text("n=\(grp.performance.count)").font(.system(size: 10.5, design: .monospaced)).foregroundStyle(Palette.muted)
                                    }
                                }
                            }.frame(maxWidth: .infinity, alignment: .leading)

                            VStack(alignment: .leading, spacing: 4) {
                                Text(L10n.tr("Enstrüman Dağılımı", en: "Instrument Distribution"))
                                    .font(.system(size: 10.5, weight: .semibold)).foregroundStyle(Palette.muted)
                                ForEach(s.instrumentDistribution.prefix(4)) { grp in
                                    HStack {
                                        Text(grp.name).font(.system(size: 11))
                                        Spacer()
                                        Text("n=\(grp.performance.count)").font(.system(size: 10.5, design: .monospaced)).foregroundStyle(Palette.muted)
                                    }
                                }
                            }.frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
            }
        }
    }
}

private struct FlowChips<Data: RandomAccessCollection, Content: View>: View where Data.Element: Identifiable {
    let items: Data
    @ViewBuilder let content: (Data.Element) -> Content

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 8)], alignment: .leading, spacing: 8) {
            ForEach(items) { item in
                content(item)
            }
        }
    }
}
