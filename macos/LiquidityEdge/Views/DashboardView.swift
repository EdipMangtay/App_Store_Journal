import SwiftUI

struct DashboardView: View {
    @Environment(JournalStore.self) private var store
    @Environment(ProductTourManager.self) private var tourManager: ProductTourManager?
    @Environment(\.edgeAnimationsEnabled) private var animationsEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.presentRootSheet) private var presentRootSheet
    var openTrade: (TradeRecord) -> Void
    var newTrade: () -> Void
    var openDemo: (() -> Void)? = nil

    @State private var period = "ALL TIME"
    @State private var mode = CurveMode.dollars
    @State private var cachedPeriodKey = ""
    @State private var cachedPeriodTrades: [TradeRecord] = []
    @State private var cachedPeriodPerf = Performance()
    @State private var cachedPeriodCurve: [CurvePoint] = []
    @State private var cachedPeriodCounts: [Classification: Int] = [:]
    @State private var tourKPIProgress: Double = 1.0
    @State private var tourCurveProgress: Double = 1.0
    @State private var tourAnimTask: Task<Void, Never>? = nil

    private var isAllTime: Bool { period == "ALL TIME" }

    private func computePeriodSlice() -> ([TradeRecord], Performance, [CurvePoint], [Classification: Int]) {
        guard !isAllTime else {
            return (store.scopedTrades, store.scopedPerformance, store.scopedCurve, store.scopedClassifications)
        }
        let c = store.preferences.calendar
        let component: Calendar.Component? = period == "TODAY" ? .day : period == "THIS WEEK" ? .weekOfYear : period == "THIS MONTH" ? .month : nil
        let filtered: [TradeRecord]
        if let component, let interval = c.dateInterval(of: component, for: Date()) {
            filtered = store.scopedTrades.filter { $0.realizedDate >= interval.start && $0.realizedDate < interval.end }
        } else {
            filtered = store.scopedTrades
        }
        let p = AnalyticsEngine.performance(filtered)
        let curve = AnalyticsEngine.curve(filtered)
        var counts: [Classification: Int] = [:]
        for t in filtered { counts[t.classification, default: 0] += 1 }
        return (filtered, p, curve, counts)
    }

    var body: some View {
        let periodKey = "\(store.revision)-\(store.selectedAccount.id.uuidString)-\(period)-\(store.preferences.timezone)"
        let slice: ([TradeRecord], Performance, [CurvePoint], [Classification: Int]) = {
            if isAllTime {
                return (store.scopedTrades, store.scopedPerformance, store.scopedCurve, store.scopedClassifications)
            }
            if cachedPeriodKey == periodKey {
                return (cachedPeriodTrades, cachedPeriodPerf, cachedPeriodCurve, cachedPeriodCounts)
            }
            return computePeriodSlice()
        }()
        let trades = slice.0
        let p = slice.1
        let curve = slice.2
        let counts = slice.3

        ScrollViewReader { scrollProxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 20) {
                    // 1. Top Executive Header & Controls
                    headerSection(p)
                        .id("tour-dashboard-top")

                    // 2. Unified 4-KPI Primary Financial Strip (+ Optional Secondary Metrics)
                    primaryKPIStrip(p, isEmpty: trades.isEmpty)
                        .tourAnchor(.dashboardKPIs)

                    if trades.isEmpty {
                        emptyDashboardState
                    } else {
                        // 3. Dominant Hero Equity Curve
                        equityCurveHero(p, curve: curve)
                            .tourAnchor(.dashboardEquityCurve)

                        // 4. Journal & Process Health Strip (Monthly Performance, Fees, Completion, Daily Notes)
                        journalSummaryStrip(p)

                        // 5. Clean Recent Trades Desktop Table
                        recentTradesPanel(trades)

                        // 6. Optional Modular Secondary Widgets (User-Configurable)
                        ForEach(store.workspace.widgets.filter { !store.workspace.hiddenWidgets.contains($0) && $0 != "Recent" }, id: \.self) { widget in
                            optionalWidget(widget, trades: trades, performance: p, curve: curve, counts: counts)
                        }
                    }
                }
                .pagePadding()
            }
            .onChange(of: tourManager?.stepAnimationToken ?? 0) { _, _ in
                triggerDashboardTourAnimation(scrollProxy: scrollProxy)
            }
            .onAppear {
                triggerDashboardTourAnimation(scrollProxy: scrollProxy)
            }
            .onDisappear {
                tourAnimTask?.cancel()
                tourAnimTask = nil
            }
        }
        .scrollContentBackground(.hidden)
        .background(Palette.canvas)
        .task(id: periodKey) {
            guard !isAllTime, cachedPeriodKey != periodKey else { return }
            let computed = computePeriodSlice()
            cachedPeriodTrades = computed.0
            cachedPeriodPerf = computed.1
            cachedPeriodCurve = computed.2
            cachedPeriodCounts = computed.3
            cachedPeriodKey = periodKey
        }
    }

    // MARK: - Header

    private func headerSection(_ p: Performance) -> some View {
        let prof = store.preferences.traderProfile
        let recordedBal = store.scopedRisk.balance
        let hasCashFlows = (store.scopedRisk.totalDeposits > 0 || store.scopedRisk.totalWithdrawals > 0)
        let balanceLabel = hasCashFlows
            ? "\(L10n.tr("Kayıtlı Bakiye", en: "Recorded Balance")) \(Format.money(recordedBal, currency: store.accountCurrency)) (\(L10n.tr("İşlem", en: "Trading")) \(Format.money(store.scopedRisk.tradingBalance, currency: store.accountCurrency)))"
            : Format.money(recordedBal, currency: store.accountCurrency)
        let subtitleText = "\(store.selectedAccount.displayName) · \(balanceLabel) · \(prof.combinationTitle)"

        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .bottom, spacing: 16) {
                PageHeader(title: L10n.text("Performance Overview"), subtitle: subtitleText)
                Spacer(minLength: 12)
                periodPicker
                Button { presentRootSheet?(.dashboardLayout(UUID())) } label: {
                    Label(L10n.tr("Özelleştir", en: "Customize"), systemImage: "slider.horizontal.3")
                }
                .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
            }
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top) {
                    PageHeader(title: L10n.text("Performance Overview"), subtitle: subtitleText)
                    Spacer()
                    Button { presentRootSheet?(.dashboardLayout(UUID())) } label: {
                        Label(L10n.tr("Özelleştir", en: "Customize"), systemImage: "slider.horizontal.3")
                    }
                    .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                }
                periodPicker
            }
        }
    }

    private var periodPicker: some View {
        SegmentedTabs(options: ["TODAY", "THIS WEEK", "THIS MONTH", "ALL TIME"], selection: $period) { key in
            switch key {
            case "TODAY": return L10n.tr("Bugün", en: "Today")
            case "THIS WEEK": return L10n.tr("Bu Hafta", en: "This Week")
            case "THIS MONTH": return L10n.tr("Bu Ay", en: "This Month")
            case "ALL TIME": return L10n.tr("Tümü", en: "All Time")
            default: return key
            }
        }
    }

    private var unitPicker: some View {
        SegmentedTabs(options: [CurveMode.dollars, .r, .percent], selection: $mode, title: { $0 == .dollars ? store.accountCurrency : $0.rawValue })
    }

    private func triggerDashboardTourAnimation(scrollProxy: ScrollViewProxy) {
        tourAnimTask?.cancel()
        tourAnimTask = nil
        guard let tour = tourManager, tour.isActive, tour.currentStep == .dashboard, store.isDemo else {
            tourKPIProgress = 1.0
            tourCurveProgress = 1.0
            return
        }
        if reduceMotion || !animationsEnabled {
            scrollProxy.scrollTo("tour-dashboard-top", anchor: .top)
            tourKPIProgress = 1.0
            tourCurveProgress = 1.0
            return
        }
        withAnimation(.easeInOut(duration: 0.28)) {
            scrollProxy.scrollTo("tour-dashboard-top", anchor: .top)
        }
        tourKPIProgress = 0.0
        tourCurveProgress = 0.02
        tourAnimTask = Task { @MainActor in
            let steps = 16
            for i in 1...steps {
                try? await Task.sleep(for: .milliseconds(28))
                guard !Task.isCancelled else { return }
                let t = Double(i) / Double(steps)
                let eased = 1.0 - pow(1.0 - t, 3.0)
                withAnimation(.easeOut(duration: 0.09)) {
                    tourKPIProgress = eased
                }
            }
            guard !Task.isCancelled else { return }
            tourKPIProgress = 1.0
        }
        withAnimation(.easeOut(duration: 0.80).delay(0.08)) {
            tourCurveProgress = 1.0
        }
    }

    // MARK: - Unified 4-KPI Primary Strip (Flat, Aligned, Restrained)

    private func primaryKPIStrip(_ p: Performance, isEmpty: Bool) -> some View {
        let startBal = max(1.0, store.selectedAccount.startingBalance)
        let factor = (store.isDemo && tourManager?.isActive == true && tourManager?.currentStep == .dashboard) ? tourKPIProgress : 1.0
        let displayNetPnL = p.netPnL * factor
        let displayWinRate = p.winRate * factor
        let displayMaxDD = p.maxDrawdown * factor
        let displayPF: String = {
            if isEmpty { return "—" }
            if factor < 0.99, let pf = p.profitFactor {
                return Format.number(pf * factor)
            }
            return Format.factor(p)
        }()
        let roiPct = (displayNetPnL / startBal) * 100.0
        let ddPct = (displayMaxDD / startBal) * 100.0
        let extraKeys = store.preferences.dashboardExtraMetrics

        return VStack(spacing: 0) {
            // Core 4 KPIs
            HStack(spacing: 0) {
                kpiCell(
                    label: L10n.text("Net P&L"),
                    value: isEmpty ? "—" : Format.money(displayNetPnL, currency: store.accountCurrency),
                    valueColor: isEmpty ? Palette.muted : Palette.outcome(p.netPnL),
                    footnote: isEmpty ? L10n.tr("Kayıt yok", en: "No trades") : "\(roiPct >= 0 ? "+" : "")\(Format.percent(roiPct)) · \(p.count) \(L10n.tr("işlem", en: "trades"))"
                )
                MetricStripDivider(height: 44)
                kpiCell(
                    label: L10n.text("Win Rate"),
                    value: isEmpty ? "—" : Format.percent(displayWinRate),
                    valueColor: Palette.ink,
                    footnote: isEmpty ? "—" : "\(p.wins)W · \(p.losses)L · \(p.breakevens)BE"
                )
                MetricStripDivider(height: 44)
                kpiCell(
                    label: L10n.text("Profit Factor"),
                    value: displayPF,
                    valueColor: Palette.ink,
                    footnote: p.payoffRatio.map { "\(L10n.tr("Kazanç/Zarar", en: "Payoff")) \(Format.number($0))" } ?? "—"
                )
                MetricStripDivider(height: 44)
                kpiCell(
                    label: L10n.text("Maximum Drawdown"),
                    value: isEmpty ? "—" : (displayMaxDD > 0 ? "−" + Format.money(displayMaxDD, currency: store.accountCurrency) : Format.money(0, currency: store.accountCurrency)),
                    valueColor: p.maxDrawdown > 0 ? Palette.negative : Palette.ink,
                    footnote: isEmpty ? "—" : "\(Format.percent(ddPct)) \(L10n.tr("hesap zirvesinden", en: "of starting balance"))"
                )
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 18)

            // User-Enabled Extra KPIs Row (Average R, Expectancy, Payoff Ratio, Breakeven Rate)
            if !extraKeys.isEmpty && !isEmpty {
                Rectangle().fill(Palette.lineSubtle).frame(height: 1)
                HStack(spacing: 24) {
                    ForEach(extraKeys, id: \.self) { key in
                        secondaryKPICell(key: key, p: p)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 11)
            }
        }
        .background(Palette.panel, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Palette.line, lineWidth: 1))
    }

    private func kpiCell(label: String, value: String, valueColor: Color, footnote: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label)
                .font(EdgeType.label)
                .foregroundStyle(Palette.muted)
                .lineLimit(1)
            Text(verbatim: value)
                .font(.system(size: 27, weight: .semibold))
                .monospacedDigit()
                .contentTransition(.numericText())
                .foregroundStyle(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
            Text(footnote)
                .font(EdgeType.caption)
                .monospacedDigit()
                .foregroundStyle(Palette.muted)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func secondaryKPICell(key: String, p: Performance) -> some View {
        let info: (title: String, value: String, color: Color) = {
            switch key {
            case "averageR": return (L10n.text("Average R"), Format.r(p.averageR), Palette.outcome(p.averageR ?? 0))
            case "expectancy": return (L10n.text("Expectancy"), Format.money(p.expectancy, currency: store.accountCurrency), Palette.outcome(p.expectancy))
            case "payoffRatio": return (L10n.text("Realized payoff ratio"), p.payoffRatio.map { Format.number($0) } ?? "—", Palette.ink)
            case "breakevenRate": return (L10n.text("BE rate"), Format.percent(p.breakevenRate), Palette.muted)
            case "compliance": return (L10n.text("Rule compliance"), Format.percent(p.compliance), p.compliance >= 80 ? Palette.positive : Palette.warning)
            case "commissions": return (L10n.tr("Komisyonlar", en: "Commissions"), Format.money(p.totalFees, currency: store.accountCurrency), Palette.muted)
            case "balance": return (L10n.tr("Kayıtlı Bakiye", en: "Recorded Balance"), Format.money(store.scopedRisk.balance, currency: store.accountCurrency), Palette.ink)
            default: return (key, "—", Palette.muted)
            }
        }()
        HStack(spacing: 7) {
            Text(info.title)
                .font(EdgeType.caption)
                .foregroundStyle(Palette.muted)
            Text(verbatim: info.value)
                .font(.system(size: 13, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(info.color)
        }
    }

    // MARK: - Dominant Flagship Equity Curve

    private func equityCurveHero(_ p: Performance, curve: [CurvePoint]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.tr("Bakiye Eğrisi", en: "Equity Curve"))
                        .font(EdgeType.sectionTitle)
                        .foregroundStyle(Palette.ink)
                        .accessibilityAddTraits(.isHeader)
                    Text("\(L10n.text(period)) · \(p.count) \(L10n.tr("kapanan işlem · masraflar sonrası", en: "closed trades · net of fees"))")
                        .font(EdgeType.caption)
                        .foregroundStyle(Palette.muted)
                }
                Spacer(minLength: 8)
                unitPicker
            }

            EquityChart(
                points: curve,
                mode: mode,
                accountSize: store.selectedAccount.startingBalance,
                height: 350,
                presentation: .dashboard
            )
            .mask(
                Rectangle()
                    .scaleEffect(x: (store.isDemo && tourManager?.isActive == true && tourManager?.currentStep == .dashboard) ? tourCurveProgress : 1.0, y: 1.0, anchor: .leading)
            )

            HStack {
                Text(p.missingExitTimestampCount > 0
                     ? L10n.tr(
                        "Kapanış sırası · \(p.missingExitTimestampCount) kayıt çıkış zamanı olmadan giriş tarihine göre sıralandı",
                        en: "Exit-date sequence · \(p.missingExitTimestampCount) record(s) without exit time ordered by entry date"
                     )
                     : L10n.tr("Gerçekleşen kapanış sırası · Değerler yumuşatılmaz", en: "Realized exit chronology · Actual unsmoothed values"))
                    .font(EdgeType.caption)
                    .foregroundStyle(Palette.tertiary)
                Spacer()
                Text("\(p.rCount) / \(p.count) \(L10n.tr("R kaydı", en: "with R")) · \(L10n.text("Rule compliance")) \(Format.percent(p.compliance))")
                    .font(EdgeType.caption)
                    .monospacedDigit()
                    .foregroundStyle(Palette.muted)
            }
        }
        .padding(20)
        .background(Palette.panel, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Palette.line, lineWidth: 1))
    }

    // MARK: - Journal Completion, Monthly Summary, Commissions & Daily Notes Strip

    private func journalSummaryStrip(_ p: Performance) -> some View {
        let cur = store.accountCurrency
        let monthP = store.scopedCurrentMonthPerf
        let proc = store.scopedProcessReport
        let quality = store.scopedInsights.recordQuality
        let todayKey = store.dayKey(for: Date())
        let todayNote = store.workspace.dayNotes[todayKey]?.note
            ?? store.workspace.plans.first(where: { $0.accountID == store.selectedAccount.id && store.preferences.calendar.isDateInToday($0.date) })?.objectives
            ?? ""

        return LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 14)], spacing: 14) {
            summaryMiniCard(
                title: L10n.tr("Bu Ay Performans", en: "Monthly Performance"),
                value: Format.money(monthP.netPnL, currency: cur),
                valueColor: Palette.outcome(monthP.netPnL),
                detail: "\(monthP.count) \(L10n.tr("işlem", en: "trades")) · \(L10n.tr("Ort. R", en: "Avg R")) \(Format.r(p.averageR))"
            )
            summaryMiniCard(
                title: L10n.tr("Komisyon ve Masraflar", en: "Commissions & Fees"),
                value: Format.money(p.totalFees, currency: cur),
                valueColor: Palette.ink,
                detail: "\(L10n.tr("Kayıtlı Bakiye", en: "Balance")): \(Format.money(store.scopedRisk.balance, currency: cur))"
            )
            summaryMiniCard(
                title: L10n.tr("Günlük ve İnceleme Tamamlama", en: "Journal & Review Completion"),
                value: "\(Format.number(proc.overallCompletionPercent, digits: 0))%",
                valueColor: Palette.info,
                detail: "\(L10n.tr("İncelenen", en: "Reviewed")): \(quality.reviewedCount)/\(quality.totalTrades)"
            )
            summaryMiniCard(
                title: L10n.tr("Günlük Notlar", en: "Daily Notes"),
                value: todayNote.isEmpty ? L10n.tr("Bugün not yok", en: "No note today") : String(todayNote.prefix(34)),
                valueColor: todayNote.isEmpty ? Palette.muted : Palette.ink,
                detail: L10n.tr("Günlük Planlayıcı veya Takvim'den düzenleyin", en: "Edit in Daily Planner or Calendar")
            )
        }
    }

    private func summaryMiniCard(title: String, value: String, valueColor: Color, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(EdgeType.caption).foregroundStyle(Palette.muted).lineLimit(1)
            Text(verbatim: value)
                .font(.system(size: 16, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(detail).font(.system(size: 10.5)).foregroundStyle(Palette.tertiary).lineLimit(1)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.panel, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Palette.line, lineWidth: 1))
    }

    // MARK: - Recent Trades Desktop Table

    private func recentTradesPanel(_ trades: [TradeRecord]) -> some View {
        let recent = Array(trades.prefix(8))
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(L10n.text("Recent Trades"))
                    .font(EdgeType.sectionTitle)
                    .foregroundStyle(Palette.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button {
                    NotificationCenter.default.post(name: .openPage, object: JournalPage.trades)
                } label: {
                    HStack(spacing: 4) {
                        Text(L10n.tr("Tüm İşlemler", en: "View All"))
                        Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold))
                    }
                    .font(EdgeType.label)
                    .foregroundStyle(Palette.muted)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)

            Rectangle().fill(Palette.lineSubtle).frame(height: 1)

            // Crisp Table Header
            HStack(spacing: 12) {
                Text(L10n.text("Instrument")).frame(width: 96, alignment: .leading)
                Text(L10n.text("Direction")).frame(width: 72, alignment: .leading)
                Text(L10n.text("Setup")).frame(maxWidth: .infinity, alignment: .leading)
                Text(L10n.tr("Tarih", en: "Date")).frame(width: 130, alignment: .leading)
                Text(L10n.text("R multiple")).frame(width: 82, alignment: .trailing)
                Text(L10n.text("Net P&L")).frame(width: 112, alignment: .trailing)
            }
            .font(.system(size: 11.5, weight: .medium))
            .foregroundStyle(Palette.tertiary)
            .padding(.horizontal, 18)
            .padding(.vertical, 9)
            .background(Palette.field)

            Rectangle().fill(Palette.lineSubtle).frame(height: 1)

            ForEach(Array(recent.enumerated()), id: \.element.id) { idx, trade in
                RecentTradeTableRow(
                    trade: trade,
                    currency: store.currency(for: trade.id),
                    calendar: store.preferences.calendar,
                    onSelect: { openTrade(trade) }
                )
                if idx < recent.count - 1 {
                    Rectangle().fill(Palette.lineSubtle).frame(height: 1).padding(.horizontal, 18)
                }
            }
        }
        .background(Palette.panel, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Palette.line, lineWidth: 1))
    }

    // MARK: - Optional Modular Widgets

    @ViewBuilder
    private func optionalWidget(
        _ widget: String,
        trades: [TradeRecord],
        performance p: Performance,
        curve: [CurvePoint],
        counts: [Classification: Int]
    ) -> some View {
        switch widget {
        case "Process":
            processSummaryPanel(p, counts: counts, total: trades.count)
        case "Strategy":
            strategyCockpitWidget
        case "Risk & R":
            HStack(alignment: .top, spacing: 18) {
                Panel(title: L10n.tr("Birikimli R", en: "Cumulative R"), subtitle: "\(p.rCount) \(L10n.tr("kayıtlı R", en: "recorded R")) · \(Format.r(p.totalR))") {
                    if p.rCount > 0 { EquityChart(points: curve, mode: .r, height: 195) }
                    else { Text(L10n.tr("R değeri kaydedilmemiş.", en: "No R multiples recorded.")).font(EdgeType.body).foregroundStyle(Palette.muted) }
                }
                Panel(title: L10n.tr("Düşüş Profili (Drawdown)", en: "Drawdown Profile"), subtitle: "\(L10n.text("Maximum Drawdown")): \(Format.money(p.maxDrawdown, currency: store.accountCurrency))") {
                    EquityChart(points: curve, mode: .drawdown, height: 195)
                }
            }
        case "Rolling":
            Panel(title: L10n.tr("Hareketli Kazanma Oranı", en: "Rolling Win Rate"), subtitle: L10n.tr("Son 20 işlem penceresi", en: "Rolling 20-trade window")) {
                EquityChart(points: Array(curve.dropFirst()), mode: .rolling, height: 185)
            }
        case "Timing":
            Panel(title: L10n.tr("Giriş Saati Performansı", en: "Entry Time Heatmap"), subtitle: store.preferences.timezone) {
                PerformanceHeatmap(trades: trades, calendar: store.preferences.calendar, precomputedBuckets: isAllTime ? store.scopedHeatmapBuckets : nil)
            }
        case "Metrics":
            DisclosureGroup(L10n.tr("Tüm Performans Ölçütleri", en: "All Performance Metrics")) {
                MetricsGrid(performance: p, currency: store.accountCurrency).padding(.top, 12)
            }
            .font(EdgeType.section)
            .padding(16)
            .background(Palette.panel, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Palette.line, lineWidth: 1))
        default:
            EmptyView()
        }
    }

    private func processSummaryPanel(_ p: Performance, counts: [Classification: Int], total: Int) -> some View {
        Panel(
            title: L10n.tr("Süreç ve Disiplin Özeti", en: "Process & Execution Discipline"),
            subtitle: "\(L10n.text("Rule compliance")) \(Format.percent(p.compliance))"
        ) {
            HStack(spacing: 24) {
                ExecutionScoreRing(score: p.executionScore, size: 96, lineWidth: 6)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(Classification.allCases, id: \.self) { c in
                        let n = counts[c, default: 0]
                        let share = total > 0 ? Double(n) / Double(total) * 100 : 0
                        HStack {
                            Circle().fill(Palette.classification(c)).frame(width: 6, height: 6)
                            Text(L10n.text(c.rawValue))
                                .font(EdgeType.table)
                                .foregroundStyle(Palette.ink)
                            Spacer()
                            Text("\(n) (\(Format.number(share, digits: 0))%)")
                                .font(EdgeType.caption)
                                .monospacedDigit()
                                .foregroundStyle(Palette.muted)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Palette.field, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(Palette.lineSubtle, lineWidth: 1))
                    }
                }
            }
        }
    }

    private var strategyCockpitWidget: some View {
        let prof = store.preferences.traderProfile
        let cards = store.scopedStrategyCards
        return Panel(
            title: "\(L10n.tr("Strateji Özeti", en: "Strategy Breakdown")) · \(prof.combinationTitle)",
            subtitle: "\(prof.marketFocus.rawValue) · \(prof.tradingStyle.rawValue)"
        ) {
            HStack(spacing: 0) {
                ForEach(Array(cards.enumerated()), id: \.element.id) { idx, card in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(card.title)
                            .font(EdgeType.label)
                            .foregroundStyle(Palette.muted)
                            .lineLimit(1)
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(verbatim: card.value)
                                .font(.system(size: 20, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(Palette.ink)
                            if card.sampleCount > 0 {
                                Text("n=\(card.sampleCount)")
                                    .font(EdgeType.caption)
                                    .monospacedDigit()
                                    .foregroundStyle(Palette.tertiary)
                            }
                        }
                        Text(card.subtitle)
                            .font(EdgeType.caption)
                            .foregroundStyle(Palette.muted)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if idx < cards.count - 1 {
                        MetricStripDivider(height: 40)
                    }
                }
            }
        }
    }

    private var emptyDashboardState: some View {
        let prof = store.preferences.traderProfile
        return Panel {
            EmptyJournal(
                title: store.scopedTrades.isEmpty
                    ? L10n.tr("\(prof.combinationTitle) çalışma alanınız hazır.", en: "Your \(prof.combinationTitle) journal is ready.")
                    : L10n.tr("Bu dönemde kayıtlı işlem yok.", en: "No trades in this period."),
                subtitle: store.scopedTrades.isEmpty
                    ? L10n.tr("İlk işleminizi hızlı kayıt (⌘N) ile ekleyin veya demo verileriyle inceleyin.", en: "Log your first trade with Quick Entry (⌘N) or explore with sample data.")
                    : L10n.tr("Farklı bir tarih aralığı seçin veya yeni işlem ekleyin.", en: "Select another period or log a new trade."),
                actionTitle: "New Trade",
                action: newTrade
            )
            if store.scopedTrades.isEmpty, let openDemo {
                HStack {
                    Spacer()
                    Button(L10n.tr("Demo ile İncele", en: "Explore Demo"), action: openDemo)
                        .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                    Spacer()
                }
                .padding(.bottom, 16)
            }
        }
    }
}

private struct RecentTradeTableRow: View {
    let trade: TradeRecord
    let currency: String
    let calendar: Calendar
    let onSelect: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 12) {
                Text(verbatim: trade.instrument)
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Palette.ink)
                    .frame(width: 96, alignment: .leading)

                Text(L10n.text(trade.direction))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(trade.direction == "Long" ? Palette.positive : Palette.negative)
                    .frame(width: 72, alignment: .leading)

                Text(trade.setupID == nil ? L10n.text(trade.setupName) : trade.setupName)
                    .font(EdgeType.table)
                    .foregroundStyle(Palette.ink)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Text(Format.date(trade.date, calendar: calendar, time: false))
                    .font(EdgeType.table)
                    .monospacedDigit()
                    .foregroundStyle(Palette.muted)
                    .frame(width: 130, alignment: .leading)

                Text(Format.r(trade.rMultiple))
                    .font(.system(size: 12.5, weight: .medium, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(trade.rMultiple.map(Palette.outcome) ?? Palette.muted)
                    .frame(width: 82, alignment: .trailing)

                Text(verbatim: Format.money(trade.netPnL, currency: currency))
                    .font(.system(size: 13, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(Palette.outcome(trade.netPnL))
                    .frame(width: 112, alignment: .trailing)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(hovered ? Palette.hoverFill : Color.clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
    }
}

struct DashboardLayoutEditor: View {
    @Environment(JournalStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private let extraMetricOptions: [(key: String, title: String)] = [
        ("averageR", "Average R"),
        ("expectancy", "Expectancy"),
        ("payoffRatio", "Realized payoff ratio"),
        ("breakevenRate", "BE rate"),
        ("compliance", "Rule compliance"),
        ("commissions", "Commissions & Fees"),
        ("balance", "Recorded Balance")
    ]

    private var availableWidgets: [(key: String, title: String)] {
        [
            ("Process", L10n.tr("Süreç ve Disiplin", en: "Process & Discipline")),
            ("Strategy", L10n.tr("Strateji Özeti", en: "Strategy Breakdown")),
            ("Risk & R", L10n.tr("Birikimli R ve Düşüş", en: "Cumulative R & Drawdown")),
            ("Rolling", L10n.tr("Hareketli Kazanma Oranı", en: "Rolling Win Rate")),
            ("Timing", L10n.tr("Giriş Saati Isı Haritası", en: "Entry Timing Heatmap")),
            ("Metrics", L10n.tr("Tüm Performans Ölçütleri", en: "All Performance Metrics"))
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text(L10n.tr("Genel Bakış Düzeni", en: "Customize Overview"))
                    .font(.system(size: 18, weight: .semibold))
                Spacer()
                Button(L10n.text("Done")) { dismiss() }
                    .buttonStyle(EdgeButtonStyle(compact: true))
                    .keyboardShortcut(.cancelAction)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text(L10n.tr("Ek KPI Ölçümleri (İsteğe Bağlı)", en: "Optional Secondary KPIs"))
                    .font(EdgeType.label)
                    .foregroundStyle(Palette.muted)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 8) {
                    ForEach(extraMetricOptions, id: \.key) { item in
                        Toggle(
                            L10n.text(item.title),
                            isOn: Binding(
                                get: { store.preferences.dashboardExtraMetrics.contains(item.key) },
                                set: { enabled in
                                    var list = store.preferences.dashboardExtraMetrics
                                    list.removeAll { $0 == item.key }
                                    if enabled { list.append(item.key) }
                                    store.preferences.dashboardExtraMetrics = list
                                    try? store.savePreferences()
                                }
                            )
                        )
                        .toggleStyle(.checkbox)
                        .font(EdgeType.table)
                    }
                }
            }

            Divider().overlay(Palette.line)

            VStack(alignment: .leading, spacing: 8) {
                Text(L10n.tr("İkincil Modüller", en: "Secondary Modules"))
                    .font(EdgeType.label)
                    .foregroundStyle(Palette.muted)
                ForEach(availableWidgets, id: \.key) { item in
                    let visible = store.workspace.widgets.contains(item.key) && !store.workspace.hiddenWidgets.contains(item.key)
                    HStack {
                        Toggle(
                            item.title,
                            isOn: Binding(
                                get: { visible },
                                set: { show in
                                    change { state in
                                        if show {
                                            if !state.widgets.contains(item.key) { state.widgets.append(item.key) }
                                            state.hiddenWidgets.removeAll { $0 == item.key }
                                        } else {
                                            if !state.hiddenWidgets.contains(item.key) { state.hiddenWidgets.append(item.key) }
                                        }
                                    }
                                }
                            )
                        )
                        .toggleStyle(.checkbox)
                        .font(EdgeType.table)
                        Spacer()
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Palette.panel, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
            }

            HStack {
                Button(L10n.tr("Varsayılana Sıfırla", en: "Reset to Default")) {
                    store.preferences.dashboardExtraMetrics = []
                    try? store.savePreferences()
                    change {
                        $0.widgets = WorkspaceState().widgets
                        $0.hiddenWidgets = []
                    }
                }
                .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                Spacer()
            }
        }
        .padding(24)
        .frame(width: 480)
        .background(Palette.canvas)
        .foregroundStyle(Palette.ink)
    }

    private func change(_ body: (inout WorkspaceState) -> Void) {
        do { try store.updateWorkspace(body) } catch { store.report(error) }
    }
}

struct MetricsGrid: View {
    var performance: Performance
    var currency: String
    var body: some View {
        let p = performance
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 12) {
            MetricCard(title: "Profit factor", value: Format.factor(p))
            MetricCard(title: "Expectancy / trade", value: Format.money(p.expectancy, currency: currency))
            MetricCard(title: "Average winner", value: Format.money(p.averageWinner, currency: currency), color: Palette.outcome(p.averageWinner))
            MetricCard(title: "Average loser", value: Format.money(p.averageLoser, currency: currency), color: Palette.outcome(p.averageLoser))
            MetricCard(title: "Average R", value: Format.r(p.averageR))
            MetricCard(title: "Best trade", value: Format.money(p.bestTrade, currency: currency))
            MetricCard(title: "Worst trade", value: Format.money(p.worstTrade, currency: currency))
            MetricCard(title: "Max drawdown", value: Format.money(p.maxDrawdown, currency: currency))
            MetricCard(title: "Current win streak", value: p.currentWinStreak.description)
            MetricCard(title: "Current loss streak", value: p.currentLossStreak.description)
            MetricCard(title: "Rule compliance", value: Format.percent(p.compliance))
            MetricCard(title: "Total trades", value: p.count.description, footnote: "\(p.wins)W · \(p.losses)L · \(p.breakevens)BE")
            MetricCard(title: "BE rate", value: Format.percent(p.breakevenRate), footnote: "\(p.breakevens) BE")
            MetricCard(title: "Win rate (excl. BE)", value: p.decidedCount > 0 ? Format.percent(p.decidedWinRate) : "—", footnote: "\(p.wins)W / \(p.decidedCount)")
            MetricCard(title: "Loss rate", value: Format.percent(p.lossRate), footnote: "\(p.losses) L", color: Palette.negative)
            MetricCard(title: "Recovery factor", value: p.recoveryFactor.map { Format.number($0) } ?? "—")
            MetricCard(title: "Realized payoff ratio", value: p.payoffRatio.map { Format.number($0) } ?? "—")
            MetricCard(title: "Average duration", value: p.averageDuration.map { Format.number($0 / 60, digits: 0) + " dk" } ?? "—")
        }
    }
}
