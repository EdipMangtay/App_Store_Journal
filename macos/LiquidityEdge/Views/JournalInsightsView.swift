import SwiftUI

/// Pure deterministic Journal Insights dashboard — zero AI, zero chatbot, zero recommendations.
/// Every numerical card is computed directly from the selected historical records and drills down to source trades.
struct JournalInsightsView: View {
    @Environment(JournalStore.self) private var store
    var openTrade: (TradeRecord) -> Void

    enum PeriodPreset: String, CaseIterable, Identifiable {
        case all = "All Time"
        case last30 = "Last 30 Days"
        case last90 = "Last 90 Days"
        case thisMonth = "This Month"
        var id: String { rawValue }
        var label: String {
            switch self {
            case .all: return L10n.tr("Tüm Zamanlar", en: "All Time")
            case .last30: return L10n.tr("Son 30 Gün", en: "Last 30 Days")
            case .last90: return L10n.tr("Son 90 Gün", en: "Last 90 Days")
            case .thisMonth: return L10n.tr("Bu Ay", en: "This Month")
            }
        }
    }

    enum SubTab: String, CaseIterable, Identifiable {
        case cards = "Summary Cards"
        case breakdowns = "Breakdowns"
        case quality = "Quality & Tags"
        var id: String { rawValue }
        var label: String {
            switch self {
            case .cards: return L10n.tr("Özet Kartları", en: "Summary Cards")
            case .breakdowns: return L10n.tr("Kırılımlar", en: "Breakdowns")
            case .quality: return L10n.tr("Kayıt Kalitesi ve Etiketler", en: "Quality & Tags")
            }
        }
    }

    @State private var preset: PeriodPreset = .all
    @State private var subTab: SubTab = .cards
    @State private var selectedCardID: String? = nil
    @State private var drilldownTitle: String? = nil
    @State private var drilldownIDs: [UUID] = []

    private var periodTrades: [TradeRecord] {
        let cal = store.preferences.calendar
        let now = Date()
        switch preset {
        case .all:
            return store.scopedTrades
        case .last30:
            let start = cal.date(byAdding: .day, value: -30, to: now) ?? now
            return store.scopedTrades.filter { $0.date >= start }
        case .last90:
            let start = cal.date(byAdding: .day, value: -90, to: now) ?? now
            return store.scopedTrades.filter { $0.date >= start }
        case .thisMonth:
            guard let interval = cal.dateInterval(of: .month, for: now) else { return store.scopedTrades }
            return store.scopedTrades.filter { $0.date >= interval.start && $0.date < interval.end }
        }
    }

    private var report: JournalInsightsEngine.InsightsReport {
        if preset == .all { return store.scopedInsights }
        return JournalInsightsEngine.generate(
            trades: periodTrades,
            tradeReviews: store.workspace.tradeReviews,
            screenshotCountsByTrade: store.scopedScreenshotCounts,
            currency: store.accountCurrency,
            calendar: store.preferences.calendar
        )
    }

    private var drilldownTrades: [TradeRecord] {
        let idSet = Set(drilldownIDs)
        return periodTrades.filter { idSet.contains($0.id) }.sorted { $0.date > $1.date }
    }

    var body: some View {
        let current = report
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) {
                headerBar(current)

                if current.sampleSize == 0 {
                    Panel {
                        EmptyJournal(
                            title: L10n.tr("Seçili aralıkta günlük kaydı yok", en: "No journal records in this period"),
                            subtitle: L10n.tr("Kayıt eklendikçe deterministik istatistik özetleri otomatik oluşur.", en: "Deterministic factual summaries appear automatically once trades are recorded.")
                        )
                    }
                } else {
                    SegmentedTabs(options: SubTab.allCases, selection: $subTab, title: { $0.label })

                    switch subTab {
                    case .cards:
                        insightCardsSection(current)
                    case .breakdowns:
                        breakdownsSection(current)
                    case .quality:
                        qualityAndTagsSection(current)
                    }

                    if let title = drilldownTitle, !drilldownTrades.isEmpty {
                        drilldownPanel(title: title, trades: drilldownTrades)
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

    private func headerBar(_ current: JournalInsightsEngine.InsightsReport) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .bottom, spacing: 16) {
                PageHeader(
                    title: L10n.tr("Günlük İçgörüleri", en: "Journal Insights"),
                    subtitle: "\(current.periodLabel) · n = \(current.sampleSize) · \(L10n.tr("Yalnızca deterministik tarihsel özetler", en: "Deterministic factual summaries only"))"
                )
                Spacer(minLength: 8)
                SegmentedTabs(options: PeriodPreset.allCases, selection: $preset, title: { $0.label })
            }
            VStack(alignment: .leading, spacing: 10) {
                PageHeader(
                    title: L10n.tr("Günlük İçgörüleri", en: "Journal Insights"),
                    subtitle: "\(current.periodLabel) · n = \(current.sampleSize)"
                )
                SegmentedTabs(options: PeriodPreset.allCases, selection: $preset, title: { $0.label })
            }
        }
    }

    private func insightCardsSection(_ current: JournalInsightsEngine.InsightsReport) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L10n.tr(
                "Her kart seçili geçmiş kayıtlardan doğrudan hesaplanır. Kaynak işlemleri incelemek için bir karta tıklayın.",
                en: "Every card is calculated directly from the selected historical records. Click any card to inspect its source records."
            ))
            .font(EdgeType.caption)
            .foregroundStyle(Palette.muted)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 320), spacing: 14)], spacing: 14) {
                ForEach(current.cards) { card in
                    let isSelected = selectedCardID == card.id
                    Button {
                        selectedCardID = card.id
                        drilldownTitle = card.headline
                        drilldownIDs = card.matchingTradeIDs
                    } label: {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 8) {
                                Badge(text: card.category.displayName, color: Palette.info)
                                Spacer()
                                Text(verbatim: card.metricBadge)
                                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                                    .monospacedDigit()
                                    .foregroundStyle(Palette.ink)
                            }
                            Text(card.headline)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(Palette.ink)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(card.detail)
                                .font(EdgeType.caption)
                                .foregroundStyle(Palette.muted)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                            HStack {
                                Text("\(L10n.tr("Örneklem", en: "Sample")): n = \(card.sampleSize) · \(card.periodLabel)")
                                    .font(.system(size: 10.5, design: .monospaced))
                                    .foregroundStyle(Palette.tertiary)
                                    .lineLimit(1)
                                Spacer()
                                Image(systemName: "arrow.down.circle")
                                    .font(.system(size: 11))
                                    .foregroundStyle(isSelected ? Palette.info : Palette.muted)
                            }
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(isSelected ? Palette.selectedFill : Palette.panel, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(isSelected ? Palette.info.opacity(0.6) : Palette.line, lineWidth: isSelected ? 1.2 : 1))
                        .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .tourAnchor(.journalInsights)
        }
    }

    private func breakdownsSection(_ current: JournalInsightsEngine.InsightsReport) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            Panel(
                title: L10n.tr("Aylık Günlük Özetleri", en: "Monthly Journal Summaries"),
                subtitle: L10n.tr("Tarihsel aylık işlem hacmi, kazanma oranı, kural uyumu ve net sonuç", en: "Historical monthly trade count, win rate, rule adherence, and net PnL")
            ) {
                if current.monthlySummaries.isEmpty {
                    Text(L10n.tr("Aylık veri yok.", en: "No monthly data.")).font(EdgeType.caption).foregroundStyle(Palette.muted)
                } else {
                    VStack(spacing: 6) {
                        ForEach(current.monthlySummaries.reversed()) { m in
                            HStack(spacing: 12) {
                                Text(Format.month(m.date, calendar: store.preferences.calendar))
                                    .font(.system(size: 12.5, weight: .medium))
                                    .frame(width: 130, alignment: .leading)
                                Text("n = \(m.performance.count)")
                                    .font(.system(size: 11.5, design: .monospaced))
                                    .foregroundStyle(Palette.muted)
                                    .frame(width: 60, alignment: .leading)
                                Text("WR \(Format.percent(m.performance.winRate))")
                                    .font(.system(size: 11.5, design: .monospaced))
                                    .foregroundStyle(Palette.ink)
                                    .frame(width: 85, alignment: .leading)
                                Text("\(L10n.tr("Uyum", en: "Plan")) \(Format.percent(m.performance.compliance))")
                                    .font(.system(size: 11.5, design: .monospaced))
                                    .foregroundStyle(Palette.muted)
                                Spacer()
                                Text(Format.r(m.performance.totalR))
                                    .font(.system(size: 11.5, design: .monospaced))
                                    .foregroundStyle(Palette.outcome(m.performance.totalR))
                                    .frame(width: 72, alignment: .trailing)
                                Text(Format.money(m.performance.netPnL, currency: store.accountCurrency))
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(Palette.outcome(m.performance.netPnL))
                                    .frame(width: 110, alignment: .trailing)
                            }
                            .padding(.horizontal, 10).padding(.vertical, 7)
                            .background(Palette.field.opacity(0.45), in: RoundedRectangle(cornerRadius: 7))
                        }
                    }
                }
            }

            HStack(alignment: .top, spacing: 18) {
                groupBreakdownPanel(
                    title: L10n.tr("Enstrüman Kırılımı", en: "Historical Instrument Breakdown"),
                    groups: current.instrumentBreakdown,
                    onSelect: { grp in
                        let ids = periodTrades.filter { $0.instrument == grp.name }.map(\.id)
                        drilldownTitle = "\(L10n.tr("Enstrüman", en: "Instrument")): \(grp.name)"
                        drilldownIDs = ids
                    }
                )
                groupBreakdownPanel(
                    title: L10n.tr("Strateji Kırılımı", en: "Historical Strategy Breakdown"),
                    groups: current.strategyBreakdown,
                    onSelect: { grp in
                        let ids = periodTrades.filter { $0.setupName == grp.name }.map(\.id)
                        drilldownTitle = "\(L10n.tr("Strateji", en: "Strategy")): \(grp.name)"
                        drilldownIDs = ids
                    }
                )
            }

            groupBreakdownPanel(
                title: L10n.tr("Seans Kırılımı", en: "Historical Session Breakdown"),
                groups: current.sessionBreakdown,
                onSelect: { grp in
                    let ids = periodTrades.filter { ($0.session.isEmpty ? "Unspecified" : $0.session) == grp.name }.map(\.id)
                    drilldownTitle = "\(L10n.tr("Seans", en: "Session")): \(grp.name)"
                    drilldownIDs = ids
                }
            )
        }
    }

    private func groupBreakdownPanel(title: String, groups: [MetricGroup], onSelect: @escaping (MetricGroup) -> Void) -> some View {
        Panel(title: title) {
            if groups.isEmpty {
                Text(L10n.tr("Kayıt yok.", en: "No records.")).font(EdgeType.caption).foregroundStyle(Palette.muted)
            } else {
                VStack(spacing: 6) {
                    ForEach(groups.prefix(12)) { grp in
                        Button { onSelect(grp) } label: {
                            HStack(spacing: 10) {
                                Text(grp.name).font(.system(size: 12.5, weight: .medium)).foregroundStyle(Palette.ink).lineLimit(1)
                                Spacer()
                                Text("n=\(grp.performance.count)").font(.system(size: 11, design: .monospaced)).foregroundStyle(Palette.muted)
                                Text(Format.percent(grp.performance.winRate)).font(.system(size: 11, design: .monospaced)).foregroundStyle(Palette.muted).frame(width: 56, alignment: .trailing)
                                Text(Format.money(grp.performance.netPnL, currency: store.accountCurrency))
                                    .font(.system(size: 12, weight: .semibold)).monospacedDigit()
                                    .foregroundStyle(Palette.outcome(grp.performance.netPnL))
                                    .frame(width: 96, alignment: .trailing)
                            }
                            .padding(.horizontal, 10).padding(.vertical, 7)
                            .background(Palette.field.opacity(0.45), in: RoundedRectangle(cornerRadius: 7))
                            .contentShape(RoundedRectangle(cornerRadius: 7))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func qualityAndTagsSection(_ current: JournalInsightsEngine.InsightsReport) -> some View {
        let q = current.recordQuality
        return VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 18) {
                Panel(
                    title: L10n.tr("Kural Uyumu Raporu", en: "Rule Adherence Report"),
                    subtitle: L10n.tr("Kurallara uygun kayıtlar ile ihlal kayıtlarının tarihsel karşılaştırması", en: "Historical comparison of plan-compliant vs rule-violation records")
                ) {
                    VStack(spacing: 10) {
                        adherenceRow(
                            title: L10n.tr("Plana Uygun İşlemler", en: "Followed Plan"),
                            perf: current.ruleAdherenceCompliant,
                            tint: Palette.positive
                        )
                        adherenceRow(
                            title: L10n.tr("Kural İhlali Olan İşlemler", en: "Rule Violations"),
                            perf: current.ruleAdherenceViolated,
                            tint: Palette.negative
                        )
                    }
                }

                Panel(
                    title: L10n.tr("Kayıt Kalitesi ve Eksik Bilgiler", en: "Record Quality & Missing Information"),
                    subtitle: "\(L10n.tr("Formül", en: "Formula")): \(q.formulaDescription)"
                ) {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(q.missingItems) { item in
                            Button {
                                if !item.tradeIDs.isEmpty {
                                    drilldownTitle = item.label
                                    drilldownIDs = item.tradeIDs
                                }
                            } label: {
                                HStack {
                                    Text(item.label).font(.system(size: 12)).foregroundStyle(Palette.ink)
                                    Spacer()
                                    Text("\(item.count) (\(Format.number(item.sharePct, digits: 0))%)")
                                        .font(.system(size: 11.5, design: .monospaced))
                                        .foregroundStyle(item.count > 0 ? Palette.warning : Palette.positive)
                                }
                                .padding(.horizontal, 10).padding(.vertical, 6)
                                .background(Palette.field.opacity(0.45), in: RoundedRectangle(cornerRadius: 7))
                                .contentShape(RoundedRectangle(cornerRadius: 7))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            HStack(alignment: .top, spacing: 18) {
                Panel(title: L10n.tr("En Sık Kaydedilen Hatalar", en: "Most Frequently Recorded Mistakes")) {
                    if current.topMistakes.isEmpty {
                        Text(L10n.tr("Seçili dönemde kaydedilmiş kural ihlali yok.", en: "No recorded rule violations in this period."))
                            .font(EdgeType.caption).foregroundStyle(Palette.muted)
                    } else {
                        VStack(spacing: 6) {
                            ForEach(current.topMistakes.prefix(10)) { m in
                                Button {
                                    let ids = periodTrades.filter { $0.brokenRules.contains(m.name) }.map(\.id)
                                    drilldownTitle = "\(L10n.tr("Hata", en: "Mistake")): \(L10n.text(m.name))"
                                    drilldownIDs = ids
                                } label: {
                                    HStack {
                                        Text(L10n.text(m.name)).font(.system(size: 12)).foregroundStyle(Palette.ink)
                                        Spacer()
                                        Text("n=\(m.performance.count)").font(.system(size: 11, design: .monospaced)).foregroundStyle(Palette.muted)
                                        Text(Format.money(m.performance.netPnL, currency: store.accountCurrency))
                                            .font(.system(size: 12, weight: .semibold)).monospacedDigit()
                                            .foregroundStyle(Palette.outcome(m.performance.netPnL))
                                            .frame(width: 96, alignment: .trailing)
                                    }
                                    .padding(.horizontal, 10).padding(.vertical, 6)
                                    .background(Palette.field.opacity(0.45), in: RoundedRectangle(cornerRadius: 7))
                                    .contentShape(RoundedRectangle(cornerRadius: 7))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                Panel(title: L10n.tr("Etiket Sıklığı", en: "Tag Frequency")) {
                    if current.tagFrequencies.isEmpty {
                        Text(L10n.tr("Henüz etiket kaydedilmedi.", en: "No custom tags recorded yet."))
                            .font(EdgeType.caption).foregroundStyle(Palette.muted)
                    } else {
                        VStack(spacing: 6) {
                            ForEach(current.tagFrequencies.prefix(12)) { item in
                                Button {
                                    drilldownTitle = "#\(item.tag)"
                                    drilldownIDs = item.tradeIDs
                                } label: {
                                    HStack {
                                        Text("#\(item.tag)").font(.system(size: 12, weight: .medium)).foregroundStyle(Palette.info)
                                        Spacer()
                                        Text("n=\(item.count)").font(.system(size: 11, design: .monospaced)).foregroundStyle(Palette.muted)
                                        Text(Format.percent(item.winRate)).font(.system(size: 11, design: .monospaced)).foregroundStyle(Palette.muted).frame(width: 54, alignment: .trailing)
                                        Text(Format.money(item.netPnL, currency: store.accountCurrency))
                                            .font(.system(size: 12, weight: .semibold)).monospacedDigit()
                                            .foregroundStyle(Palette.outcome(item.netPnL))
                                            .frame(width: 96, alignment: .trailing)
                                    }
                                    .padding(.horizontal, 10).padding(.vertical, 6)
                                    .background(Palette.field.opacity(0.45), in: RoundedRectangle(cornerRadius: 7))
                                    .contentShape(RoundedRectangle(cornerRadius: 7))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
        }
    }

    private func adherenceRow(title: String, perf: Performance, tint: Color) -> some View {
        HStack(spacing: 12) {
            Circle().fill(tint).frame(width: 7, height: 7)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 12.5, weight: .semibold))
                Text("n = \(perf.count) · WR \(Format.percent(perf.winRate)) · \(L10n.tr("Ort. R", en: "Avg R")) \(Format.r(perf.averageR))")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(Palette.muted)
            }
            Spacer()
            Text(Format.money(perf.netPnL, currency: store.accountCurrency))
                .font(.system(size: 13.5, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(Palette.outcome(perf.netPnL))
        }
        .padding(12)
        .background(Palette.field.opacity(0.45), in: RoundedRectangle(cornerRadius: 8))
    }

    private func drilldownPanel(title: String, trades: [TradeRecord]) -> some View {
        Panel(
            title: "\(L10n.tr("Kaynak Kayıtlar", en: "Source Records")) · \(title)",
            subtitle: "n = \(trades.count)"
        ) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Spacer()
                    Button(L10n.tr("Kapat", en: "Close")) {
                        drilldownTitle = nil
                        selectedCardID = nil
                        drilldownIDs = []
                    }
                    .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                }
                TradeRows(trades: Array(trades.prefix(40)), openTrade: openTrade)
            }
        }
    }
}
