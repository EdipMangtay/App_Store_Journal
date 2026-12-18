import SwiftUI

/// Deterministic Historical Performance Explorer with all 14 filter dimensions, all 16 historical metrics,
/// cumulative PnL curve, and instant drill-down into underlying recorded trades.
struct PerformanceExplorerView: View {
    @Environment(JournalStore.self) private var store
    @Environment(\.presentRootSheet) private var presentRootSheet
    var openTrade: (TradeRecord) -> Void

    @State private var filter = HistoricalAnalyticsEngine.ExplorerFilter()
    @State private var debouncedQuery = ""
    @State private var useFromDate = false
    @State private var fromDate = Calendar.current.date(byAdding: .month, value: -3, to: Date()) ?? Date()
    @State private var useToDate = false
    @State private var toDate = Date()
    @State private var minDurText = ""
    @State private var maxDurText = ""
    @State private var minRiskText = ""
    @State private var maxRiskText = ""
    @State private var showAllFilters = true
    @State private var cachedDistinctRevision = -1
    @State private var cachedInstruments: [String] = []
    @State private var cachedStrategies: [String] = []
    @State private var cachedSessions: [String] = []
    @State private var cachedTags: [String] = []
    @State private var cachedConfirmations: [String] = []
    @State private var cachedMistakes: [String] = []

    private var activeFilter: HistoricalAnalyticsEngine.ExplorerFilter {
        var f = filter
        f.query = debouncedQuery
        f.fromDate = useFromDate ? fromDate : nil
        f.toDate = useToDate ? toDate : nil
        f.minDurationMinutes = Double(minDurText.replacingOccurrences(of: ",", with: "."))
        f.maxDurationMinutes = Double(maxDurText.replacingOccurrences(of: ",", with: "."))
        f.minRiskDollars = Double(minRiskText.replacingOccurrences(of: ",", with: "."))
        f.maxRiskDollars = Double(maxRiskText.replacingOccurrences(of: ",", with: "."))
        return f
    }

    private var result: HistoricalAnalyticsEngine.ExplorerResult {
        HistoricalAnalyticsEngine.explore(
            trades: store.trades,
            assignments: store.workspace.assignments,
            filter: activeFilter,
            calendar: store.preferences.calendar,
            accounts: store.workspace.accounts
        )
    }

    private func rebuildDistinctListsIfNeeded() {
        guard cachedDistinctRevision != store.revision else { return }
        var inst = Set<String>(), strat = Set<String>(), sess = Set<String>()
        var tags = Set<String>(), conf = Set<String>(), mist = Set<String>()
        for t in store.trades {
            if !t.instrument.isEmpty { inst.insert(t.instrument) }
            if !t.setupName.isEmpty { strat.insert(t.setupName) }
            if !t.session.isEmpty { sess.insert(t.session) }
            for x in t.tags where !x.isEmpty { tags.insert(x) }
            for x in t.confirmations where !x.isEmpty { conf.insert(x) }
            for x in t.brokenRules where !x.isEmpty { mist.insert(x) }
        }
        cachedInstruments = inst.sorted()
        cachedStrategies = strat.sorted()
        cachedSessions = sess.sorted()
        cachedTags = tags.sorted()
        cachedConfirmations = conf.sorted()
        cachedMistakes = mist.sorted()
        cachedDistinctRevision = store.revision
    }

    private var distinctInstruments: [String] { cachedDistinctRevision == store.revision ? cachedInstruments : Array(Set(store.trades.map(\.instrument).filter { !$0.isEmpty })).sorted() }
    private var distinctStrategies: [String] { cachedDistinctRevision == store.revision ? cachedStrategies : Array(Set(store.trades.map(\.setupName).filter { !$0.isEmpty })).sorted() }
    private var distinctSessions: [String] { cachedDistinctRevision == store.revision ? cachedSessions : Array(Set(store.trades.map(\.session).filter { !$0.isEmpty })).sorted() }
    private var distinctTags: [String] { cachedDistinctRevision == store.revision ? cachedTags : Array(Set(store.trades.flatMap(\.tags).filter { !$0.isEmpty })).sorted() }
    private var distinctConfirmations: [String] { cachedDistinctRevision == store.revision ? cachedConfirmations : Array(Set(store.trades.flatMap(\.confirmations).filter { !$0.isEmpty })).sorted() }
    private var distinctMistakes: [String] { cachedDistinctRevision == store.revision ? cachedMistakes : Array(Set(store.trades.flatMap(\.brokenRules).filter { !$0.isEmpty })).sorted() }

    private func displayCurrency(for res: HistoricalAnalyticsEngine.ExplorerResult) -> String {
        if let accID = activeFilter.accountID,
           let acc = store.workspace.accounts.first(where: { $0.id == accID }) {
            return acc.currency
        }
        if res.distinctCurrencies.count == 1, let only = res.distinctCurrencies.first {
            return only
        }
        return store.accountCurrency
    }

    var body: some View {
        let res = result
        let p = res.performance
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) {
                headerBar(res)
                filtersPanel
                metricsOverviewPanel(p, res: res)

                if res.matchedTrades.isEmpty {
                    Panel {
                        EmptyJournal(
                            title: L10n.tr("Eşleşen tarihsel kayıt yok", en: "No matching historical records"),
                            subtitle: L10n.tr("Filtre koşullarını genişletin veya sıfırlayın.", en: "Broaden or reset your filters to inspect historical records.")
                        )
                    }
                } else {
                    Panel(
                        title: L10n.tr("Seçili Veri Kümesi Birikimli K/Z", en: "Selected Dataset Cumulative PnL"),
                        subtitle: res.sampleNote
                    ) {
                        EquityChart(points: res.curve, height: 240)
                    }

                    Panel(
                        title: L10n.tr("Eşleşen İşlem Kayıtları", en: "Underlying Recorded Trades"),
                        subtitle: "\(res.matchedTrades.count) \(L10n.tr("kayıt · Detay için tıklayın", en: "records · Click any row to inspect"))"
                    ) {
                        TradeRows(trades: Array(res.matchedTrades.reversed().prefix(80)), openTrade: openTrade)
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
        .task(id: store.revision) {
            rebuildDistinctListsIfNeeded()
        }
        .task(id: filter.query) {
            if store.trades.count > 250 && !filter.query.isEmpty {
                try? await Task.sleep(for: .milliseconds(80))
                guard !Task.isCancelled else { return }
            }
            debouncedQuery = filter.query
        }
    }

    private func headerBar(_ res: HistoricalAnalyticsEngine.ExplorerResult) -> some View {
        HStack(alignment: .bottom, spacing: 16) {
            PageHeader(
                title: L10n.tr("Tarihsel Performans Gezgini", en: "Historical Performance Explorer"),
                subtitle: L10n.tr(
                    "14 boyutlu deterministik filtreleme · n = \(res.matchedTrades.count) eşleşen kayıt",
                    en: "14-dimension deterministic filtering · n = \(res.matchedTrades.count) matched records"
                )
            )
            Spacer()
            if !activeFilter.isEmpty {
                Button(L10n.tr("Filtreleri Sıfırla", en: "Reset Filters")) {
                    resetFilters()
                }
                .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
            }
            Button {
                showAllFilters.toggle()
            } label: {
                Label(
                    showAllFilters ? L10n.tr("Filtreleri Gizle", en: "Hide Filters") : L10n.tr("Filtreleri Göster", en: "Show Filters"),
                    systemImage: "line.3.horizontal.decrease.circle"
                )
            }
            .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
        }
    }

    @ViewBuilder
    private var filtersPanel: some View {
        if showAllFilters {
            Panel(
                title: L10n.tr("Çok Boyutlu Filtreler", en: "Multi-Dimensional Filters"),
                subtitle: L10n.tr("Tüm metrikler yalnızca seçilen geçmiş veri kümesinden doğrudan hesaplanır.", en: "All metrics are reproduced directly from the selected historical dataset.")
            ) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        TextField(L10n.tr("Metin, etiket, not veya sembol ara…", en: "Search text, tag, note, or symbol…"), text: $filter.query)
                            .textFieldStyle(EdgeTextFieldStyle())

                        Toggle(L10n.tr("Başlangıç", en: "From"), isOn: $useFromDate).toggleStyle(.checkbox)
                        if useFromDate {
                            DatePicker("", selection: $fromDate, displayedComponents: .date).labelsHidden().frame(width: 118)
                        }
                        Toggle(L10n.tr("Bitiş", en: "To"), isOn: $useToDate).toggleStyle(.checkbox)
                        if useToDate {
                            DatePicker("", selection: $toDate, displayedComponents: .date).labelsHidden().frame(width: 118)
                        }
                    }

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 175), spacing: 10)], spacing: 10) {
                        filterPicker(L10n.tr("Hesap", en: "Account")) {
                            Picker("", selection: $filter.accountID) {
                                Text(L10n.tr("Tüm Hesaplar", en: "All Accounts")).tag(UUID?.none)
                                ForEach(store.workspace.accounts) { acc in
                                    Text(acc.displayName).tag(UUID?.some(acc.id))
                                }
                            }.labelsHidden()
                        }

                        filterPicker(L10n.tr("Enstrüman", en: "Instrument")) {
                            Picker("", selection: $filter.instrument) {
                                Text(L10n.tr("Tümü", en: "All")).tag("")
                                ForEach(distinctInstruments, id: \.self) { Text($0).tag($0) }
                            }.labelsHidden()
                        }

                        filterPicker(L10n.tr("Strateji", en: "Strategy")) {
                            Picker("", selection: $filter.strategy) {
                                Text(L10n.tr("Tümü", en: "All")).tag("")
                                ForEach(distinctStrategies, id: \.self) { Text($0).tag($0) }
                            }.labelsHidden()
                        }

                        filterPicker(L10n.tr("Seans", en: "Session")) {
                            Picker("", selection: $filter.session) {
                                Text(L10n.tr("Tümü", en: "All")).tag("")
                                ForEach(distinctSessions, id: \.self) { Text($0).tag($0) }
                            }.labelsHidden()
                        }

                        filterPicker(L10n.tr("Yön", en: "Direction")) {
                            Picker("", selection: $filter.direction) {
                                Text(L10n.tr("Tümü", en: "All")).tag("")
                                Text("Long").tag("Long")
                                Text("Short").tag("Short")
                            }.labelsHidden()
                        }

                        filterPicker(L10n.tr("Haftanın Günü", en: "Day of Week")) {
                            let syms = store.preferences.calendar.weekdaySymbols
                            Picker("", selection: $filter.weekday) {
                                Text(L10n.tr("Tümü", en: "All")).tag(Int?.none)
                                ForEach(1...7, id: \.self) { wd in
                                    Text(syms[wd - 1]).tag(Int?.some(wd))
                                }
                            }.labelsHidden()
                        }

                        filterPicker(L10n.tr("Sonuç", en: "Outcome")) {
                            Picker("", selection: $filter.outcome) {
                                ForEach(HistoricalAnalyticsEngine.OutcomeFilter.allCases) { opt in
                                    Text(opt.displayName).tag(opt)
                                }
                            }.labelsHidden()
                        }

                        filterPicker(L10n.tr("Kural Uyumu", en: "Rule Adherence")) {
                            Picker("", selection: $filter.adherence) {
                                ForEach(HistoricalAnalyticsEngine.AdherenceFilter.allCases) { opt in
                                    Text(opt.displayName).tag(opt)
                                }
                            }.labelsHidden()
                        }

                        filterPicker(L10n.tr("Etiket", en: "Tag")) {
                            Picker("", selection: $filter.tag) {
                                Text(L10n.tr("Tümü", en: "All")).tag("")
                                ForEach(distinctTags, id: \.self) { Text("#\($0)").tag($0) }
                            }.labelsHidden()
                        }

                        filterPicker(L10n.tr("Teyit Türü", en: "Confirmation")) {
                            Picker("", selection: $filter.confirmation) {
                                Text(L10n.tr("Tümü", en: "All")).tag("")
                                ForEach(distinctConfirmations, id: \.self) { Text($0).tag($0) }
                            }.labelsHidden()
                        }

                        filterPicker(L10n.tr("Hata / İhlal", en: "Mistake")) {
                            Picker("", selection: $filter.mistake) {
                                Text(L10n.tr("Tümü", en: "All")).tag("")
                                ForEach(distinctMistakes, id: \.self) { Text(L10n.text($0)).tag($0) }
                            }.labelsHidden()
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text(L10n.tr("Süre (dk Min–Maks)", en: "Duration (min Min–Max)"))
                                .font(.system(size: 10.5, weight: .medium)).foregroundStyle(Palette.muted)
                            HStack(spacing: 6) {
                                TextField("Min", text: $minDurText).textFieldStyle(EdgeTextFieldStyle())
                                TextField("Max", text: $maxDurText).textFieldStyle(EdgeTextFieldStyle())
                            }
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text(L10n.tr("Kayıtlı Risk (Min–Maks)", en: "Recorded Risk (Min–Max)"))
                                .font(.system(size: 10.5, weight: .medium)).foregroundStyle(Palette.muted)
                            HStack(spacing: 6) {
                                TextField("Min", text: $minRiskText).textFieldStyle(EdgeTextFieldStyle())
                                TextField("Max", text: $maxRiskText).textFieldStyle(EdgeTextFieldStyle())
                            }
                        }
                    }
                }
            }
            .tourAnchor(.analyticsCharts)
        }
    }

    private func filterPicker<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.system(size: 10.5, weight: .medium)).foregroundStyle(Palette.muted)
            content().frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func metricsOverviewPanel(_ p: Performance, res: HistoricalAnalyticsEngine.ExplorerResult) -> some View {
        let cur = displayCurrency(for: res)
        let mixed = res.isMultiCurrencyMixed
        let mixedLabel = L10n.tr("Çoklu para birimi", en: "Multi-currency")
        let avgDurationStr: String = {
            guard let sec = p.averageDuration else { return "—" }
            let mins = Int((sec / 60.0).rounded())
            return mins >= 60 ? "\(mins / 60)h \(mins % 60)m" : "\(mins)m"
        }()

        return Panel(
            title: L10n.tr("Tarihsel İstatistik Özeti (16 Metrik)", en: "Historical Statistical Summary (16 Metrics)"),
            subtitle: res.sampleNote
        ) {
            VStack(alignment: .leading, spacing: 10) {
                if mixed {
                    Label(
                        L10n.tr(
                            "Farklı hesap para birimleri (\(res.distinctCurrencies.joined(separator: ", "))) döviz çevrimi olmadan toplanmaz. Parasal toplamlar için yukarıdan tek bir hesap seçin.",
                            en: "Multiple account currencies (\(res.distinctCurrencies.joined(separator: ", "))) are not summed without FX conversion. Select a single account above for monetary totals."
                        ),
                        systemImage: "exclamationmark.triangle"
                    )
                    .font(.caption)
                    .foregroundStyle(Palette.amber)
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 155), spacing: 10)], spacing: 10) {
                    statBox(L10n.tr("İşlem Sayısı", en: "Trade Count"), "\(p.count)", "\(p.wins)W · \(p.losses)L · \(p.breakevens)BE", Palette.ink)
                    statBox(L10n.tr("Kazanma Oranı", en: "Win Rate"), p.count > 0 ? Format.percent(p.winRate) : "—", "\(L10n.tr("BE hariç", en: "Excl. BE")): \(p.decidedCount > 0 ? Format.percent(p.decidedWinRate) : "—")", Palette.ink)
                    statBox(L10n.tr("Zarar / BE Oranı", en: "Loss / BE Rate"), p.count > 0 ? Format.percent(p.lossRate) : "—", "BE: \(p.count > 0 ? Format.percent(p.breakevenRate) : "—")", Palette.muted)
                    statBox(L10n.tr("Net K/Z", en: "Net PnL"), mixed ? mixedLabel : Format.money(p.netPnL, currency: cur), mixed ? res.distinctCurrencies.joined(separator: " / ") : "\(L10n.tr("Brüt", en: "Gross")) +\(Format.money(p.grossProfit, currency: cur))", mixed ? Palette.amber : Palette.outcome(p.netPnL))
                    statBox(L10n.tr("Ortalama Kazanç", en: "Average Win"), mixed ? mixedLabel : (p.wins > 0 ? Format.money(p.averageWinner, currency: cur) : "—"), "\(p.wins) \(L10n.tr("kazanç", en: "wins"))", mixed ? Palette.muted : Palette.positive)
                    statBox(L10n.tr("Ortalama Zarar", en: "Average Loss"), mixed ? mixedLabel : (p.losses > 0 ? Format.money(p.averageLoser, currency: cur) : "—"), "\(p.losses) \(L10n.tr("zarar", en: "losses"))", mixed ? Palette.muted : Palette.negative)
                    statBox(L10n.tr("Kâr Faktörü", en: "Profit Factor"), mixed ? mixedLabel : Format.factor(p), mixed ? L10n.tr("Tek hesap seçin", en: "Select one account") : (p.profitFactor == nil ? L10n.tr("Tanımsız (zarar yok)", en: "Undefined (no losses)") : L10n.tr("Brüt Kâr / Brüt Zarar", en: "Gross Profit / Gross Loss")), Palette.ink)
                    statBox(L10n.tr("Kazanç / Zarar Oranı", en: "Payoff Ratio"), mixed ? mixedLabel : (p.payoffRatio.map { Format.number($0) } ?? "—"), p.payoffRatio == nil ? L10n.tr("Tanımsız", en: "Undefined") : L10n.tr("Ort. Kazanç / |Ort. Zarar|", en: "Avg Win / |Avg Loss|"), Palette.ink)
                    statBox(L10n.tr("Tarihsel Beklenti", en: "Historical Expectancy"), mixed ? mixedLabel : (p.count > 0 ? Format.money(p.expectancy, currency: cur) : "—"), L10n.tr("İşlem başına net ort.", en: "Mean net PnL / trade"), mixed ? Palette.muted : Palette.outcome(p.expectancy))
                    statBox(L10n.tr("Ortalama R", en: "Average R"), Format.r(p.averageR), "n(R) = \(p.rCount)", Palette.outcome(p.averageR ?? 0))
                    statBox(L10n.tr("Toplam R", en: "Total R"), p.rCount > 0 ? Format.r(p.totalR) : "—", L10n.tr("Kayıtlı R toplamı", en: "Sum of recorded R"), Palette.outcome(p.totalR))
                    statBox(L10n.tr("Maks. Gerçekleşen DD", en: "Max Realized Drawdown"), mixed ? mixedLabel : (p.maxDrawdown > 0 ? "−" + Format.money(p.maxDrawdown, currency: cur) : Format.money(0, currency: cur)), L10n.tr("Kapanan işlemlerden", en: "From closed records"), (!mixed && p.maxDrawdown > 0) ? Palette.negative : Palette.ink)
                    statBox(L10n.tr("Komisyon Maliyeti", en: "Commission Costs"), mixed ? mixedLabel : Format.money(res.totalCommissions, currency: cur), L10n.tr("Toplam kayıtlı masraf", en: "Total recorded fees"), Palette.muted)
                    statBox(L10n.tr("Ort. Tutma Süresi", en: "Avg Holding Time"), avgDurationStr, L10n.tr("Çıkış kaydı olanlar", en: "Trades with exit time"), Palette.ink)
                    statBox(L10n.tr("En Uzun Kazanç Serisi", en: "Longest Win Streak"), "\(p.longestWinStreak)", L10n.tr("Mevcut: \(p.currentWinStreak)", en: "Current: \(p.currentWinStreak)"), Palette.positive)
                    statBox(L10n.tr("En Uzun Zarar Serisi", en: "Longest Loss Streak"), "\(p.longestLossStreak)", L10n.tr("Mevcut: \(p.currentLossStreak)", en: "Current: \(p.currentLossStreak)"), Palette.negative)
                }
            }
        }
    }

    private func statBox(_ title: String, _ value: String, _ sub: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(size: 10, weight: .semibold)).foregroundStyle(Palette.muted).lineLimit(1)
            Text(verbatim: value).font(.system(size: 17, weight: .semibold)).monospacedDigit().foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.72)
            Text(sub).font(.system(size: 10)).foregroundStyle(Palette.tertiary).lineLimit(1)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.field.opacity(0.45), in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Palette.line.opacity(0.6)))
    }

    private func resetFilters() {
        filter = HistoricalAnalyticsEngine.ExplorerFilter()
        useFromDate = false
        useToDate = false
        minDurText = ""
        maxDurText = ""
        minRiskText = ""
        maxRiskText = ""
    }
}
