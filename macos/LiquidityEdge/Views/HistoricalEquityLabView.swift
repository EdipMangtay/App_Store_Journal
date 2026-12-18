import SwiftUI
import Charts

/// Deterministic Historical Equity and Drawdown Lab.
/// Displays actual recorded cumulative PnL, balance, high-water mark, realized underwater curve,
/// drawdown/recovery durations, quarterly performance, R-multiple & return histograms, and historical period comparisons.
/// Zero future equity forecasts, zero Monte Carlo projections, zero Kelly risk sizing recommendations.
struct HistoricalEquityLabView: View {
    @Environment(JournalStore.self) private var store

    @State private var rollingWindow: Double = 20
    @State private var periodAStart = Calendar.current.date(byAdding: .day, value: -60, to: Date()) ?? Date()
    @State private var periodAEnd = Calendar.current.date(byAdding: .day, value: -30, to: Date()) ?? Date()
    @State private var periodBStart = Calendar.current.date(byAdding: .day, value: -30, to: Date()) ?? Date()
    @State private var periodBEnd = Date()

    private var lab: HistoricalAnalyticsEngine.HistoricalEquityLabReport { store.scopedEquityLab }
    private var rollingPoints: [WorkstationAnalytics.RollingPoint] { store.cachedRolling(window: Int(rollingWindow)) }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) {
                PageHeader(
                    title: L10n.tr("Tarihsel Sermaye ve Drawdown Laboratuvarı", en: "Historical Equity & Drawdown Lab"),
                    subtitle: L10n.tr(
                        "Gerçekleşen bakiye eğrisi, zirve-dip düşüşleri, toparlanma süreleri, çeyreklik dağılım ve geçmiş dönem karşılaştırması.",
                        en: "Realized balance curve, peak-to-trough declines, recovery durations, quarterly distribution, and historical period comparison."
                    )
                )

                if lab.tradeCount == 0 {
                    Panel {
                        EmptyJournal(
                            title: L10n.tr("Tarihsel veri henüz yok", en: "No historical data yet"),
                            subtitle: L10n.tr("Sermaye ve drawdown analizlerini görmek için işlem kaydedin.", en: "Record closed trades to inspect historical equity and drawdown analytics.")
                        )
                    }
                } else {
                    summaryRibbon
                    equityAndUnderwaterSection
                    drawdownEpisodesSection
                    distributionsSection
                    quarterlyAndMonthlySection
                    rollingSection
                    periodComparisonSection
                }

                Text(L10n.tr(
                    "Tarihsel Veri Notu: Bu ekrandaki tüm sermaye, drawdown ve dağılım grafikleri yalnızca kaydedilmiş geçmiş işlemlerinizden hesaplanır. Gelecekteki sermaye tahmini, risk boyutu önerisi veya gelecekteki olası maksimum kayıp garantisi sunmaz. \(AppAttribution.scopeNoticeTR)",
                    en: "Historical Data Note: All equity, drawdown, and distribution charts on this screen are computed solely from your recorded historical trades. They do not generate future equity forecasts, recommended risk sizing, or imply that past drawdown represents the maximum possible future loss. \(AppAttribution.scopeNoticeEN)"
                ))
                .font(.caption)
                .foregroundStyle(Palette.muted)
                .fixedSize(horizontal: false, vertical: true)
            }
            .pagePadding()
        }
        .background(Palette.canvas)
    }

    private var summaryRibbon: some View {
        let cur = store.accountCurrency
        let hasCashFlows = (lab.totalDeposits > 0 || lab.totalWithdrawals > 0)
        return VStack(alignment: .leading, spacing: 10) {
            GlassRibbon {
                HStack(spacing: 0) {
                    TerminalMetric(
                        title: L10n.tr("İşlem Bakiyesi (Nakit Akışı Hariç)", en: "Trading Balance (Excl. Cash Flows)"),
                        value: Format.money(lab.endingBalance, currency: cur),
                        color: Palette.ink,
                        subtitle: hasCashFlows
                            ? "\(L10n.tr("Nakit akışlı bakiye", en: "Cash-flow adj.")): \(Format.money(lab.recordedAccountBalance, currency: cur))"
                            : "\(L10n.tr("Zirve (HWM)", en: "High-Water Mark")): \(Format.money(lab.highWaterMarkBalance, currency: cur))"
                    )
                    MetricStripDivider(height: 40)
                    TerminalMetric(
                        title: L10n.tr("Birikimli Net K/Z", en: "Cumulative Net PnL"),
                        value: Format.money(lab.cumulativeRealizedPnL, currency: cur),
                        color: Palette.outcome(lab.cumulativeRealizedPnL),
                        subtitle: "n = \(lab.tradeCount) · HWM \(Format.money(lab.highWaterMarkBalance, currency: cur))"
                    )
                    MetricStripDivider(height: 40)
                    TerminalMetric(
                        title: L10n.tr("Maks. Zirve-Dip Düşüş", en: "Max Peak-to-Trough"),
                        value: lab.maxPeakToTroughDecline > 0 ? "−" + Format.money(lab.maxPeakToTroughDecline, currency: cur) : Format.money(0, currency: cur),
                        color: lab.maxPeakToTroughDecline > 0 ? Palette.negative : Palette.ink,
                        subtitle: "\(Format.percent(lab.maxPeakToTroughPercent)) · \(lab.ongoingDrawdown ? L10n.tr("Devam ediyor", en: "Ongoing") : L10n.tr("Toparlandı", en: "Recovered"))"
                    )
                    MetricStripDivider(height: 40)
                    TerminalMetric(
                        title: L10n.tr("En Büyük Kayıp / Seri", en: "Largest Loss / Streak"),
                        value: lab.largestRecordedLoss.map { Format.money($0, currency: cur) } ?? "—",
                        color: lab.largestRecordedLoss != nil ? Palette.negative : Palette.muted,
                        subtitle: "\(L10n.tr("Kazanç / Kayıp serisi", en: "Win / Loss streak")): \(lab.longestWinStreak) / \(lab.longestLossStreak)"
                    )
                }
            }
            if lab.missingExitTimestampCount > 0 {
                Label(
                    L10n.tr(
                        "\(lab.missingExitTimestampCount) işlemde çıkış zamanı eksik; bu kayıtlar için kapanış saati uydurulmaz ve sıralama giriş tarihine göre yapılır.",
                        en: "\(lab.missingExitTimestampCount) trade(s) lack a closing timestamp; closing times are not fabricated and entry dates are used for sequence ordering."
                    ),
                    systemImage: "clock.badge.exclamationmark"
                )
                .font(.caption)
                .foregroundStyle(Palette.amber)
            }
        }
    }

    private var equityAndUnderwaterSection: some View {
        HStack(alignment: .top, spacing: 18) {
            Panel(
                title: L10n.tr("Birikimli Gerçekleşen K/Z & Bakiye", en: "Cumulative Realized PnL & Balance"),
                subtitle: L10n.tr("Kapanan tarihsel işlemlerden", en: "Computed from closed historical records")
            ) {
                EquityChart(points: store.scopedCurve, mode: .dollars, height: 220)
            }

            Panel(
                title: L10n.tr("Gerçekleşen Su Altı (Underwater) Eğrisi", en: "Realized Underwater Curve"),
                subtitle: L10n.tr(
                    "En uzun su altı süresi: \(formatDuration(lab.longestDrawdownSeconds))",
                    en: "Longest drawdown duration: \(formatDuration(lab.longestDrawdownSeconds))"
                )
            ) {
                EquityChart(points: store.scopedCurve, mode: .drawdown, height: 220)
            }
        }
    }

    private var drawdownEpisodesSection: some View {
        let cur = store.accountCurrency
        let cal = store.preferences.calendar
        return Panel(
            title: L10n.tr("Tarihsel Drawdown ve Toparlanma Dönemleri", en: "Historical Drawdown & Recovery Episodes"),
            subtitle: L10n.tr(
                "En uzun toparlanma süresi: \(lab.longestRecoverySeconds.map(formatDuration) ?? "—")",
                en: "Longest recovery duration: \(lab.longestRecoverySeconds.map(formatDuration) ?? "—")"
            )
        ) {
            if lab.episodes.isEmpty {
                Text(L10n.tr("Kayıtlı tarihte zirveden düşüş dönemi oluşmadı.", en: "No peak-to-trough drawdown episodes occurred in recorded history."))
                    .font(EdgeType.caption).foregroundStyle(Palette.muted)
            } else {
                VStack(spacing: 6) {
                    ForEach(lab.episodes.prefix(8)) { ep in
                        HStack(spacing: 12) {
                            Text("#\(ep.id)").font(.system(size: 11, design: .monospaced)).foregroundStyle(Palette.muted).frame(width: 28, alignment: .leading)
                            Text("\(Format.date(ep.peakDate, calendar: cal)) → \(ep.recoveryDate.map { Format.date($0, calendar: cal) } ?? L10n.tr("Devam ediyor", en: "Ongoing"))")
                                .font(.system(size: 12))
                            Spacer()
                            Text("−\(Format.money(ep.depthDollars, currency: cur)) (\(Format.percent(ep.depthPercentOfStarting)))")
                                .font(.system(size: 12, weight: .semibold)).monospacedDigit().foregroundStyle(Palette.negative)
                            Text("\(L10n.tr("Süre", en: "Duration")): \(formatDuration(ep.durationSeconds))")
                                .font(.system(size: 11, design: .monospaced)).foregroundStyle(Palette.muted).frame(width: 120, alignment: .trailing)
                            Text("\(L10n.tr("Toparlanma", en: "Recovery")): \(ep.recoverySeconds.map(formatDuration) ?? "—")")
                                .font(.system(size: 11, design: .monospaced)).foregroundStyle(Palette.muted).frame(width: 130, alignment: .trailing)
                        }
                        .padding(.horizontal, 10).padding(.vertical, 7)
                        .background(Palette.field.opacity(0.45), in: RoundedRectangle(cornerRadius: 7))
                    }
                }
            }
        }
    }

    private var distributionsSection: some View {
        HStack(alignment: .top, spacing: 18) {
            Panel(
                title: L10n.tr("Tarihsel R-Çarpanı Dağılımı", en: "Historical R-Multiple Distribution"),
                subtitle: L10n.tr("Kayıtlı R değerlerinin histogramı (n = \(lab.rDistribution.tradeCount))", en: "Histogram of recorded R-multiples (n = \(lab.rDistribution.tradeCount))")
            ) {
                if lab.rDistribution.tradeCount == 0 {
                    Text(L10n.tr("R-çarpanı kaydedilmiş işlem yok.", en: "No trades with recorded R-multiples.")).font(EdgeType.caption).foregroundStyle(Palette.muted)
                } else {
                    RDistributionChart(report: lab.rDistribution, currency: store.accountCurrency, height: 205)
                }
            }

            Panel(
                title: L10n.tr("Tarihsel Getiri Dağılımı (% Başlangıç Bakiyesi)", en: "Historical Return Distribution (% Starting Balance)"),
                subtitle: L10n.tr("İşlem başına gerçekleşen getiri yüzdesi kovaları", en: "Per-trade realized percentage return buckets")
            ) {
                HistoricalReturnDistributionChart(bins: lab.returnBins, height: 205)
            }
        }
    }

    private var quarterlyAndMonthlySection: some View {
        let cur = store.accountCurrency
        return HStack(alignment: .top, spacing: 18) {
            Panel(title: L10n.tr("Çeyreklik Tarihsel Performans", en: "Quarterly Historical Performance")) {
                if lab.quarterly.isEmpty {
                    Text(L10n.tr("Kayıt yok.", en: "No records.")).font(EdgeType.caption).foregroundStyle(Palette.muted)
                } else {
                    VStack(spacing: 6) {
                        ForEach(lab.quarterly.reversed()) { q in
                            HStack(spacing: 10) {
                                Text(q.label).font(.system(size: 12.5, weight: .semibold)).frame(width: 78, alignment: .leading)
                                Text("n=\(q.tradeCount)").font(.system(size: 11, design: .monospaced)).foregroundStyle(Palette.muted).frame(width: 48, alignment: .leading)
                                Text("WR \(Format.percent(q.winRate))").font(.system(size: 11, design: .monospaced)).foregroundStyle(Palette.muted)
                                Spacer()
                                Text(Format.r(q.averageR)).font(.system(size: 11, design: .monospaced)).foregroundStyle(Palette.outcome(q.averageR ?? 0)).frame(width: 60, alignment: .trailing)
                                Text(Format.money(q.netPnL, currency: cur)).font(.system(size: 12, weight: .semibold)).monospacedDigit().foregroundStyle(Palette.outcome(q.netPnL)).frame(width: 96, alignment: .trailing)
                            }
                            .padding(.horizontal, 10).padding(.vertical, 6)
                            .background(Palette.field.opacity(0.45), in: RoundedRectangle(cornerRadius: 7))
                        }
                    }
                }
            }

            Panel(title: L10n.tr("Aylık Dağılım", en: "Monthly Distribution")) {
                if store.scopedMonthlyProcess.isEmpty {
                    Text(L10n.tr("Kayıt yok.", en: "No records.")).font(EdgeType.caption).foregroundStyle(Palette.muted)
                } else {
                    VStack(spacing: 6) {
                        ForEach(store.scopedMonthlyProcess.reversed().prefix(12)) { m in
                            HStack(spacing: 10) {
                                Text(Format.month(m.date, calendar: store.preferences.calendar)).font(.system(size: 12)).frame(width: 110, alignment: .leading)
                                Text("n=\(m.performance.count)").font(.system(size: 11, design: .monospaced)).foregroundStyle(Palette.muted)
                                Spacer()
                                Text("WR \(Format.percent(m.performance.winRate))").font(.system(size: 11, design: .monospaced)).foregroundStyle(Palette.muted)
                                Text(Format.money(m.performance.netPnL, currency: cur)).font(.system(size: 12, weight: .semibold)).monospacedDigit().foregroundStyle(Palette.outcome(m.performance.netPnL)).frame(width: 96, alignment: .trailing)
                            }
                            .padding(.horizontal, 10).padding(.vertical, 6)
                            .background(Palette.field.opacity(0.45), in: RoundedRectangle(cornerRadius: 7))
                        }
                    }
                }
            }
        }
    }

    private var rollingSection: some View {
        Panel(
            title: L10n.tr("Hareketli Tarihsel Beklenti", en: "Rolling Historical Expectancy"),
            subtitle: L10n.tr("Son \(Int(rollingWindow)) işlem penceresi ortalaması", en: "Trailing \(Int(rollingWindow))-trade window average")
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("\(L10n.tr("Pencere", en: "Window")): \(Int(rollingWindow))").font(EdgeType.caption).foregroundStyle(Palette.muted)
                    Slider(value: $rollingWindow, in: 5...50, step: 5).frame(width: 180)
                    Spacer()
                }
                if rollingPoints.isEmpty {
                    Text(L10n.tr("Yeterli kayıt yok.", en: "Not enough records.")).font(EdgeType.caption).foregroundStyle(Palette.muted)
                } else {
                    RollingExpectancyChart(points: rollingPoints, currency: store.accountCurrency, height: 205)
                }
            }
        }
    }

    private var periodComparisonSection: some View {
        let cal = store.preferences.calendar
        let intA = DateInterval(start: min(periodAStart, periodAEnd), end: cal.date(byAdding: .day, value: 1, to: max(periodAStart, periodAEnd)) ?? max(periodAStart, periodAEnd))
        let intB = DateInterval(start: min(periodBStart, periodBEnd), end: cal.date(byAdding: .day, value: 1, to: max(periodBStart, periodBEnd)) ?? max(periodBStart, periodBEnd))
        let cmp = HistoricalAnalyticsEngine.comparePeriods(
            trades: store.scopedTrades,
            periodA: intA,
            labelA: L10n.tr("Dönem A", en: "Period A"),
            periodB: intB,
            labelB: L10n.tr("Dönem B", en: "Period B")
        )
        let cur = store.accountCurrency

        return Panel(
            title: L10n.tr("Tarihsel Dönem Karşılaştırması", en: "Historical Period Comparison"),
            subtitle: L10n.tr("İki geçmiş tarih aralığını yan yana karşılaştırın", en: "Compare two historical date ranges side by side")
        ) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 24) {
                    HStack(spacing: 8) {
                        Text(L10n.tr("Dönem A:", en: "Period A:")).font(EdgeType.label)
                        DatePicker("", selection: $periodAStart, displayedComponents: .date).labelsHidden()
                        Text("–").foregroundStyle(Palette.muted)
                        DatePicker("", selection: $periodAEnd, displayedComponents: .date).labelsHidden()
                    }
                    HStack(spacing: 8) {
                        Text(L10n.tr("Dönem B:", en: "Period B:")).font(EdgeType.label)
                        DatePicker("", selection: $periodBStart, displayedComponents: .date).labelsHidden()
                        Text("–").foregroundStyle(Palette.muted)
                        DatePicker("", selection: $periodBEnd, displayedComponents: .date).labelsHidden()
                    }
                    Spacer()
                }
                HStack(spacing: 16) {
                    periodSummaryBox(title: cmp.periodALabel, p: cmp.performanceA, currency: cur)
                    periodSummaryBox(title: cmp.periodBLabel, p: cmp.performanceB, currency: cur)
                }
            }
        }
    }

    private func periodSummaryBox(title: String, p: Performance, currency: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).font(EdgeType.label)
                Spacer()
                Text("n = \(p.count)").font(.system(size: 11, design: .monospaced)).foregroundStyle(Palette.muted)
            }
            HStack(spacing: 14) {
                Text(Format.money(p.netPnL, currency: currency)).font(.system(size: 16, weight: .semibold)).monospacedDigit().foregroundStyle(Palette.outcome(p.netPnL))
                Text("WR \(p.count > 0 ? Format.percent(p.winRate) : "—")").font(.system(size: 11.5, design: .monospaced)).foregroundStyle(Palette.muted)
                Text("PF \(Format.factor(p))").font(.system(size: 11.5, design: .monospaced)).foregroundStyle(Palette.muted)
                Text("DD \(Format.money(p.maxDrawdown, currency: currency))").font(.system(size: 11.5, design: .monospaced)).foregroundStyle(Palette.muted)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.field.opacity(0.45), in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Palette.line.opacity(0.6)))
    }

    private func formatDuration(_ sec: TimeInterval) -> String {
        let hours = Int(sec / 3600)
        if hours >= 24 { return L10n.tr("\(hours / 24) gün", en: "\(hours / 24)d \(hours % 24)h") }
        if hours >= 1 { return L10n.tr("\(hours) saat", en: "\(hours)h") }
        let mins = Int(sec / 60)
        return L10n.tr("\(mins) dk", en: "\(mins)m")
    }
}
