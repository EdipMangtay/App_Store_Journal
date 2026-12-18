import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct TradeRows: View {
    @Environment(JournalStore.self) private var store
    var trades: [TradeRecord]
    var openTrade: (TradeRecord) -> Void

    var body: some View {
        LazyVStack(spacing: 0) {
            HStack(spacing: 12) {
                Text(L10n.text("Instrument")).frame(width: 92, alignment: .leading)
                Text(L10n.text("Direction")).frame(width: 68, alignment: .leading)
                Text(L10n.text("Setup")).frame(maxWidth: .infinity, alignment: .leading)
                Text(L10n.text("Classification")).frame(width: 132, alignment: .leading)
                Text(L10n.text("Net P&L")).frame(width: 104, alignment: .trailing)
                Text("R").frame(width: 68, alignment: .trailing)
            }
            .font(.system(size: 11.5, weight: .medium))
            .foregroundStyle(Palette.tertiary)
            .padding(.horizontal, 12)
            .padding(.bottom, 10)

            Rectangle().fill(Palette.lineSubtle).frame(height: 1)

            ForEach(Array(trades.enumerated()), id: \.element.id) { index, trade in
                let isLong = trade.direction == "Long"
                Button { openTrade(trade) } label: {
                    HStack(spacing: 12) {
                        Text(verbatim: trade.instrument)
                            .font(.system(size: 13, weight: .semibold, design: .monospaced))
                            .foregroundStyle(Palette.ink)
                            .frame(width: 92, alignment: .leading)
                        Text(L10n.text(trade.direction))
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(isLong ? Palette.positive : Palette.negative)
                            .frame(width: 68, alignment: .leading)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(trade.setupID == nil ? L10n.text(trade.setupName) : trade.setupName)
                                .font(EdgeType.table)
                                .foregroundStyle(Palette.ink)
                                .lineLimit(1)
                            Text("\(Format.date(trade.date, calendar: store.preferences.calendar))\(trade.session.isEmpty ? "" : " · " + L10n.text(trade.session))")
                                .font(EdgeType.axis)
                                .foregroundStyle(Palette.muted)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Badge(text: trade.classification.rawValue, color: Palette.classification(trade.classification))
                            .frame(width: 132, alignment: .leading)
                        Text(Format.money(trade.netPnL, currency: store.currency(for: trade.id)))
                            .font(.system(size: 13, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(trade.isBreakevenOutcome ? Palette.muted : Palette.outcome(trade.netPnL))
                            .frame(width: 104, alignment: .trailing)
                        Text(trade.isBreakevenOutcome ? "BE" : Format.r(trade.rMultiple))
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(trade.isBreakevenOutcome ? Palette.muted : Palette.outcome(trade.rMultiple ?? 0))
                            .frame(width: 68, alignment: .trailing)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .contentShape(Rectangle())
                }
                .buttonStyle(TradeRowButtonStyle())
                .contextMenu {
                    Button { openTrade(trade) } label: { Label(L10n.text("Open trade"), systemImage: "doc.text.magnifyingglass") }
                    Button {
                        if ConfirmDialog.confirm(
                            title: L10n.tr("İşlem çoğaltılsın mı?", en: "Duplicate this trade?"),
                            message: L10n.tr("\(trade.instrument) işleminin kopyası yeni bir kayıt olarak günlüğe eklenecek.", en: "A copy of this \(trade.instrument) trade will be added as a new journal record."),
                            confirmTitle: L10n.text("Duplicate Trade")
                        ) {
                            _ = try? store.duplicateTrade(trade)
                        }
                    } label: { Label(L10n.text("Duplicate Trade"), systemImage: "plus.square.on.square") }
                    Divider()
                    Button(role: .destructive) { _ = Self.performDeleteTrade(trade, in: store) } label: { Label(L10n.text("Delete trade"), systemImage: "trash") }
                }
                if index < trades.count - 1 {
                    Rectangle().fill(Palette.lineSubtle).frame(height: 1)
                }
            }
        }
    }

    @MainActor @discardableResult
    static func performDeleteTrade(_ trade: TradeRecord, in store: JournalStore) -> Bool {
        if ConfirmDialog.confirm(
            title: "Delete this trade and its screenshots?",
            message: L10n.tr(
                "\(trade.instrument) (\(Format.money(trade.netPnL, currency: store.currency(for: trade.id)))) kaydı silinecek. Silme öncesi otomatik yerel yedek oluşturulur.",
                en: "\(trade.instrument) (\(Format.money(trade.netPnL, currency: store.currency(for: trade.id)))) will be deleted. An automatic local recovery snapshot is created first."
            ),
            confirmTitle: "Delete trade",
            destructive: true
        ) {
            do { try store.deleteTrade(trade.id); return true } catch { store.report(error) }
        }
        return false
    }
}

struct FilterBar: View {
    var allTrades: [TradeRecord]
    var calendar: Calendar
    @Binding var filter: TradeFilter
    @State private var advanced = false
    @State private var dateEnabled = false
    @State private var cachedFacetKey = ""
    @State private var cachedFacetOptions: [AnalysisDimension: [String]] = [:]
    @FocusState private var searching: Bool

    private var facetCacheKey: String {
        "\(allTrades.count)-\(allTrades.first?.id.uuidString ?? "")-\(allTrades.last?.id.uuidString ?? "")-\(calendar.timeZone.identifier)"
    }

    private func computeFacetOptions() -> [AnalysisDimension: [String]] {
        let weekdays = calendar.weekdaySymbols
        var sets: [AnalysisDimension: Set<String>] = [:]
        sets.reserveCapacity(AnalysisDimension.allCases.count)
        for dim in AnalysisDimension.allCases { sets[dim] = [] }
        for t in allTrades {
            for dim in AnalysisDimension.allCases {
                if let single = dim.singleKey(t, calendar: calendar, weekdays: weekdays) {
                    sets[dim]?.insert(single)
                } else {
                    for k in dim.keys(t, calendar: calendar) { sets[dim]?.insert(k) }
                }
            }
        }
        return sets.mapValues { $0.sorted() }
    }

    var body: some View {
        let key = facetCacheKey
        let facetMap: [AnalysisDimension: [String]] = (advanced && cachedFacetKey == key) ? cachedFacetOptions : (advanced ? computeFacetOptions() : [:])
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 13))
                        .foregroundStyle(searching ? Palette.ink : Palette.muted)
                    TextField(L10n.text("Search instrument, model, emotion, notes…"), text: $filter.query)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13))
                        .focused($searching)
                    if !filter.query.isEmpty {
                        Button { filter.query = "" } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 12))
                                .foregroundStyle(Palette.muted)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 11)
                .frame(minHeight: 34)
                .background(Palette.field, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(searching ? Palette.focusRing : Palette.line, lineWidth: searching ? 1.5 : 1))

                Button { advanced.toggle() } label: {
                    Label(
                        L10n.text("Filters") + (activeFilterCount > 0 ? " (\(activeFilterCount))" : ""),
                        systemImage: "line.3.horizontal.decrease"
                    )
                }
                .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))

                if !filter.isEmpty {
                    Button { filter = TradeFilter(); dateEnabled = false } label: {
                        Label(L10n.text("Reset"), systemImage: "arrow.counterclockwise")
                    }
                    .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                }
            }

            if advanced {
                Rectangle().fill(Palette.lineSubtle).frame(height: 1)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .leading), count: 3), alignment: .leading, spacing: 12) {
                    ForEach(AnalysisDimension.allCases) { dimension in
                        VStack(alignment: .leading, spacing: 5) {
                            Text(L10n.text(dimension.rawValue)).font(EdgeType.axis).foregroundStyle(Palette.muted)
                            Picker(L10n.text(dimension.rawValue), selection: Binding(get: { filter.facets[dimension] ?? "" }, set: { filter.facets[dimension] = $0 })) {
                                Text(L10n.text("All")).tag("")
                                ForEach(facetMap[dimension] ?? [], id: \.self) { Text(L10n.text($0)).tag($0) }
                            }
                            .pickerStyle(.menu)
                            .labelsHidden()
                            .frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
                        }
                    }
                }
                HStack(spacing: 14) {
                    Toggle(L10n.text("Date range"), isOn: $dateEnabled).toggleStyle(.switch).font(EdgeType.table)
                        .onChange(of: dateEnabled) { _, enabled in
                            filter.from = enabled ? calendar.date(byAdding: .month, value: -1, to: Date()) : nil
                            filter.to = enabled ? Date() : nil
                        }
                    if dateEnabled {
                        DatePicker(L10n.text("From"), selection: Binding(get: { filter.from ?? Date() }, set: { filter.from = $0 }), displayedComponents: .date)
                        DatePicker(L10n.text("Through"), selection: Binding(get: { filter.to ?? Date() }, set: { filter.to = $0 }), displayedComponents: .date)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
        .padding(14)
        .background(Palette.panel, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Palette.line, lineWidth: 1))
        .onAppear { dateEnabled = filter.from != nil || filter.to != nil }
        .onChange(of: filter.from) { _, _ in dateEnabled = filter.from != nil || filter.to != nil }
        .onChange(of: filter.to) { _, _ in dateEnabled = filter.from != nil || filter.to != nil }
        .task(id: "\(advanced)-\(key)") {
            guard advanced, cachedFacetKey != key else { return }
            cachedFacetOptions = computeFacetOptions()
            cachedFacetKey = key
        }
    }

    private var activeFilterCount: Int {
        filter.facets.values.filter { !$0.isEmpty }.count + ((filter.from != nil || filter.to != nil) ? 1 : 0)
    }
}

/// Journivex 7.0 — Native Desktop Trading Journal Table + Toggleable Right-Side Inspector + Screenshot Gallery + Missed Trades.
struct TradesView: View {
    enum ViewMode: String, CaseIterable, Identifiable {
        case table = "Trades"
        case screenshots = "Screenshots"
        case missed = "Missed Trades"
        var id: String { rawValue }
    }

    enum OptionalColumn: String, CaseIterable, Identifiable {
        case session = "Session"
        case classification = "Classification"
        case grade = "Grade"
        case fees = "Fees"
        var id: String { rawValue }
    }

    @Environment(JournalStore.self) private var store
    @Environment(ProductTourManager.self) private var tourManager: ProductTourManager?
    @Environment(\.presentRootSheet) private var presentRootSheet
    var initialQuery: String
    var openTrade: (TradeRecord) -> Void
    var newTrade: () -> Void
    var initialInspectorOpen: Bool = false

    @State private var viewMode: ViewMode = .table
    @State private var filter = TradeFilter()
    @State private var debouncedQuery = ""
    @State private var outcome = "All"
    @State private var selection: Set<TradeRecord.ID> = []
    @State private var showInspector: Bool
    @State private var visibleColumns: Set<OptionalColumn> = [.session, .classification]
    @State private var sortOrder: [KeyPathComparator<TradeRecord>] = [
        KeyPathComparator(\TradeRecord.date, order: .reverse)
    ]
    @State private var statusBanner: String?
    @State private var showBatchTagPopover = false
    @State private var batchTagText = ""
    @State private var cachedResultKey = ""
    @State private var cachedRows: [TradeRecord] = []
    @State private var cachedPerf = Performance()

    init(
        initialQuery: String = "",
        openTrade: @escaping (TradeRecord) -> Void,
        newTrade: @escaping () -> Void,
        initialInspectorOpen: Bool = false
    ) {
        self.initialQuery = initialQuery
        self.openTrade = openTrade
        self.newTrade = newTrade
        _showInspector = State(initialValue: initialInspectorOpen)
    }

    private var effectiveFilter: TradeFilter {
        var f = filter
        f.query = debouncedQuery
        return f
    }

    private var resultCacheKey: String {
        let sortDesc = sortOrder.map { "\($0.keyPath)-\($0.order == .forward ? "a" : "d")" }.joined(separator: ",")
        return "\(store.revision)-\(store.selectedAccount.id.uuidString)-\(effectiveFilter.hashValue)-\(outcome)-\(sortDesc)-\(store.preferences.timezone)"
    }

    private func computeRowsAndPerf() -> ([TradeRecord], Performance) {
        let active = effectiveFilter
        let base = active.isEmpty ? store.scopedTrades : active.apply(store.scopedTrades, calendar: store.preferences.calendar)
        let outcomeFiltered: [TradeRecord]
        switch outcome {
        case "Wins": outcomeFiltered = base.filter(\.isWin)
        case "Losses": outcomeFiltered = base.filter(\.isLoss)
        case "BE": outcomeFiltered = base.filter(\.isBreakevenOutcome)
        case "Compliant": outcomeFiltered = base.filter(\.compliant)
        default: outcomeFiltered = base
        }
        let sorted = outcomeFiltered.sorted(using: sortOrder)
        let perf = (active.isEmpty && outcome == "All") ? store.scopedPerformance : AnalyticsEngine.performance(sorted)
        return (sorted, perf)
    }

    private func inspectedTrade(in rows: [TradeRecord]) -> TradeRecord? {
        if let firstSelected = selection.first, let match = rows.first(where: { $0.id == firstSelected }) {
            return match
        }
        return rows.first
    }

    var body: some View {
        let key = resultCacheKey
        let computed: ([TradeRecord], Performance) = (cachedResultKey == key) ? (cachedRows, cachedPerf) : computeRowsAndPerf()
        let rows = computed.0
        let perf = computed.1

        Color.clear
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
            .overlay(alignment: .topLeading) {
                HStack(spacing: 0) {
                    // Left Primary Table / Gallery Area
                    VStack(alignment: .leading, spacing: 14) {
                        headerRow(rows: rows)

                        if let banner = statusBanner {
                            HStack(spacing: 8) {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.positive)
                                Text(banner).font(EdgeType.table)
                                Spacer()
                                Button { statusBanner = nil } label: { Image(systemName: "xmark").font(.system(size: 11)) }
                                    .buttonStyle(.plain).foregroundStyle(Palette.muted)
                            }
                            .padding(.horizontal, 12).padding(.vertical, 8)
                            .background(Palette.positive.opacity(0.08), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(Palette.positive.opacity(0.25), lineWidth: 1))
                        }

                        if viewMode == .screenshots {
                            Color.clear
                                .frame(minHeight: 0, maxHeight: .infinity)
                                .overlay {
                                    ScreenshotLibraryView(openTrade: openTrade)
                                }
                                .clipped()
                                .layoutPriority(1)
                        } else if viewMode == .missed {
                            Color.clear
                                .frame(minHeight: 0, maxHeight: .infinity)
                                .overlay {
                                    MissedOpportunitiesView()
                                }
                                .clipped()
                                .layoutPriority(1)
                        } else {
                            FilterBar(allTrades: store.scopedTrades, calendar: store.preferences.calendar, filter: $filter)

                            // Outcome quick filter + summary metrics strip + selection actions
                            outcomeAndSummaryBar(rows: rows, perf: perf)

                            if rows.isEmpty {
                                Panel {
                                    EmptyJournal(
                                        title: store.scopedTrades.isEmpty ? "Your journal is ready." : "No matching trades.",
                                        subtitle: store.scopedTrades.isEmpty ? "Start with a quick entry. Add context when you review." : "Change your search or reset the filters.",
                                        actionTitle: store.scopedTrades.isEmpty ? "New Trade" : "Reset",
                                        action: {
                                            if store.scopedTrades.isEmpty { newTrade() }
                                            else { filter = TradeFilter(); outcome = "All" }
                                        }
                                    )
                                }
                                Spacer(minLength: 0)
                            } else {
                                // Strictly bound Table inside Color.clear.overlay so NSTableView never propagates
                                // row-count-dependent minHeight/idealHeight up into NavigationSplitView!
                                Color.clear
                                    .frame(minWidth: 0, maxWidth: .infinity, minHeight: 160, maxHeight: .infinity)
                                    .overlay {
                                        nativeTradeTable(rows)
                                    }
                                    .clipped()
                                    .layoutPriority(1)
                                    .tourAnchor(.journalTable)
                            }
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 20)
                    .padding(.bottom, 16)
                    .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .topLeading)

                    // Right Toggleable Trade Inspector Panel
                    if showInspector && viewMode == .table {
                        Rectangle().fill(Palette.line).frame(width: 1)
                        Color.clear
                            .frame(width: 340)
                            .frame(minHeight: 0, maxHeight: .infinity)
                            .overlay(alignment: .topLeading) {
                                TradeInspectorView(
                                    trade: inspectedTrade(in: rows),
                                    onEdit: { trade in
                                        presentRootSheet?(.tradeEditor(EditorRoute(record: trade, startInAdvanced: true)))
                                    },
                                    onOpenFull: openTrade,
                                    onDuplicate: { trade in
                                        confirmDuplicateTrade(trade)
                                    },
                                    onDelete: { trade in
                                        if TradeRows.performDeleteTrade(trade, in: store) {
                                            selection.remove(trade.id)
                                        }
                                    }
                                )
                            }
                            .background(Palette.panel)
                            .clipped()
                    }
                }
            }
            .background(Palette.canvas)
            .clipped()
        .onAppear {
            if !initialQuery.isEmpty {
                filter.query = initialQuery
                debouncedQuery = initialQuery
            }
            if tourManager?.isActive == true && tourManager?.currentStep == .tradingJournal {
                viewMode = .table
                showInspector = true
            }
            if showInspector && selection.isEmpty, let first = store.scopedTrades.first {
                selection = [first.id]
            }
        }
        .onChange(of: initialQuery) { _, value in
            if !value.isEmpty {
                filter.query = value
                debouncedQuery = value
            }
        }
        .task(id: filter.query) {
            if store.scopedTrades.count > 250 && !filter.query.isEmpty {
                try? await Task.sleep(for: .milliseconds(80))
                guard !Task.isCancelled else { return }
            }
            debouncedQuery = filter.query
        }
        .task(id: key) {
            guard cachedResultKey != key else { return }
            let next = computeRowsAndPerf()
            cachedRows = next.0
            cachedPerf = next.1
            cachedResultKey = key
        }
        .onReceive(NotificationCenter.default.publisher(for: .toggleInspector)) { _ in
            showInspector.toggle()
        }
        .onReceive(NotificationCenter.default.publisher(for: .tourForceInspectorOpen)) { _ in
            viewMode = .table
            showInspector = true
            if selection.isEmpty, let first = store.scopedTrades.first {
                selection = [first.id]
            }
        }
    }

    // MARK: - Header Row & Outcome Summary Bar

    private var tableToolbarControls: some View {
        HStack(spacing: 8) {
            if store.canUndoLastTradeAction {
                Button {
                    do {
                        let restored = try store.undoLastTradeAction()
                        statusBanner = L10n.tr("\(restored) kayıt önceki durumuna geri alındı.", en: "Reverted \(restored) record(s) to previous state.")
                    } catch { store.report(error) }
                } label: {
                    Label(L10n.tr("Geri Al", en: "Undo"), systemImage: "arrow.uturn.backward")
                        .lineLimit(1)
                }
                .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                .fixedSize()
            }

            Menu {
                if !filter.isEmpty {
                    Button {
                        presentRootSheet?(.savePreset(SavePresetRoute(filter: filter)))
                    } label: {
                        Label(L10n.tr("Mevcut Filtreyi Kaydet…", en: "Save Current Filter…"), systemImage: "bookmark.fill")
                    }
                    Divider()
                }
                if store.workspace.presets.isEmpty {
                    Text(L10n.tr("Kayıtlı filtre yok", en: "No saved filters"))
                } else {
                    ForEach(store.workspace.presets) { preset in
                        Button(preset.name) {
                            filter = preset.filter
                        }
                    }
                }
            } label: {
                Label(L10n.tr("Filtreler", en: "Saved"), systemImage: "bookmark")
                    .font(.system(size: 12, weight: .medium))
                    .fixedSize()
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .padding(.horizontal, 10)
            .frame(height: 28)
            .background(Palette.raised, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(Palette.line, lineWidth: 1))

            Menu {
                ForEach(OptionalColumn.allCases) { col in
                    Toggle(
                        L10n.text(col.rawValue),
                        isOn: Binding(
                            get: { visibleColumns.contains(col) },
                            set: { show in
                                if show { visibleColumns.insert(col) } else { visibleColumns.remove(col) }
                            }
                        )
                    )
                }
            } label: {
                Label(L10n.tr("Sütunlar", en: "Columns"), systemImage: "tablecells.badge.ellipsis")
                    .font(.system(size: 12, weight: .medium))
                    .fixedSize()
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .padding(.horizontal, 10)
            .frame(height: 28)
            .background(Palette.raised, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(Palette.line, lineWidth: 1))

            Button {
                presentRootSheet?(.csvImport(UUID()))
            } label: {
                Label(L10n.text("Import CSV"), systemImage: "square.and.arrow.down")
                    .lineLimit(1)
            }
            .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
            .fixedSize()

            Button {
                showInspector.toggle()
            } label: {
                Label(L10n.text("Inspector"), systemImage: "sidebar.right")
                    .lineLimit(1)
            }
            .buttonStyle(EdgeButtonStyle(prominent: showInspector, compact: true))
            .fixedSize()
            .help("\(L10n.text("Inspector")) (⌥⌘I)")
        }
    }

    private var headerControls: some View {
        let modeTabs = SegmentedTabs(options: ViewMode.allCases, selection: $viewMode, title: { $0.rawValue }).fixedSize()
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                modeTabs
                if viewMode == .table {
                    tableToolbarControls
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                modeTabs
                if viewMode == .table {
                    tableToolbarControls
                }
            }
        }
    }

    private func headerRow(rows: [TradeRecord]) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .bottom, spacing: 12) {
                PageHeader(
                    title: L10n.text("Trading Journal"),
                    subtitle: L10n.tr("\(rows.count) işlem · Sırala, filtrele ve denetçi panelinde incele", en: "\(rows.count) trades · Sort, filter, and inspect without leaving the table")
                )
                Spacer(minLength: 12)
                headerControls
            }
            VStack(alignment: .leading, spacing: 10) {
                PageHeader(
                    title: L10n.text("Trading Journal"),
                    subtitle: L10n.tr("\(rows.count) işlem · Sırala, filtrele ve denetçi panelinde incele", en: "\(rows.count) trades · Sort, filter, and inspect without leaving the table")
                )
                headerControls
            }
        }
    }

    @ViewBuilder
    private func outcomeAndSummaryBar(rows: [TradeRecord], perf: Performance) -> some View {
        let outcomeTabs = SegmentedTabs(
            options: ["All", "Wins", "Losses", "BE", "Compliant"],
            selection: $outcome,
            title: { key in
                switch key {
                case "All": return L10n.tr("Tümü", en: "All")
                case "Wins": return L10n.tr("Kazanç", en: "Wins")
                case "Losses": return L10n.tr("Zarar", en: "Losses")
                case "BE": return "BE"
                case "Compliant": return L10n.tr("Kurallı", en: "Compliant")
                default: return key
                }
            }
        ).fixedSize()

        let trailingContent = Group {
            if !selection.isEmpty {
                HStack(spacing: 8) {
                    Text(L10n.tr("\(selection.count) seçili", en: "\(selection.count) selected"))
                        .font(EdgeType.caption)
                        .foregroundStyle(Palette.muted)
                        .fixedSize()
                    Button {
                        showBatchTagPopover.toggle()
                    } label: {
                        Label(L10n.tr("Toplu Etiketle", en: "Batch Tag"), systemImage: "tag")
                            .lineLimit(1)
                    }
                    .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                    .fixedSize()
                    .popover(isPresented: $showBatchTagPopover, arrowEdge: .bottom) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(L10n.tr("Seçili \(selection.count) İşleme Etiket Ekle", en: "Add Tags to \(selection.count) Selected Trades"))
                                .font(EdgeType.label)
                            TextField(L10n.tr("Virgülle ayırın (örn: A+, NY-Open)", en: "Comma-separated (e.g. A+, NY-Open)"), text: $batchTagText)
                                .textFieldStyle(EdgeTextFieldStyle(compact: true))
                                .frame(width: 240)
                                .onSubmit { applyBatchTags() }
                            HStack {
                                Spacer()
                                Button(L10n.text("Cancel")) { showBatchTagPopover = false }
                                    .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                                Button(L10n.tr("Uygula", en: "Apply")) { applyBatchTags() }
                                    .buttonStyle(EdgeButtonStyle(prominent: true, compact: true))
                                    .disabled(batchTagText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                            }
                        }
                        .padding(14)
                    }

                    Button {
                        exportSelectedCSV(rows.filter { selection.contains($0.id) })
                    } label: {
                        Label(L10n.text("Export Selected Trades"), systemImage: "square.and.arrow.up")
                            .lineLimit(1)
                    }
                    .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                    .fixedSize()

                    Button(role: .destructive) {
                        confirmDeleteSelection(selection)
                    } label: {
                        Label(L10n.text("Delete"), systemImage: "trash")
                            .lineLimit(1)
                    }
                    .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                    .fixedSize()
                }
            } else if !rows.isEmpty {
                HStack(spacing: 14) {
                    summaryInline(L10n.text("Net P&L"), Format.money(perf.netPnL, currency: store.accountCurrency), Palette.outcome(perf.netPnL))
                    summaryInline("WR", Format.percent(perf.winRate), Palette.ink)
                    summaryInline(L10n.text("Average R"), Format.r(perf.averageR), Palette.outcome(perf.averageR ?? 0))
                    summaryInline(L10n.text("Compliance"), Format.percent(perf.compliance), perf.compliance >= 80 ? Palette.positive : Palette.warning)
                }
                .fixedSize()
            }
        }

        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                outcomeTabs
                Spacer(minLength: 8)
                trailingContent
            }
            VStack(alignment: .leading, spacing: 8) {
                outcomeTabs
                trailingContent
            }
        }
    }

    private func summaryInline(_ title: String, _ value: String, _ color: Color) -> some View {
        HStack(spacing: 5) {
            Text(title).font(EdgeType.axis).foregroundStyle(Palette.muted)
            Text(verbatim: value)
                .font(.system(size: 12.5, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(color)
        }
    }

    // MARK: - Native SwiftUI macOS Table

    private func nativeTradeTable(_ rows: [TradeRecord]) -> some View {
        Table(rows, selection: $selection, sortOrder: $sortOrder) {
            TableColumn(L10n.tr("Tarih", en: "Date"), value: \.date) { trade in
                Text(Format.date(trade.date, calendar: store.preferences.calendar, time: true))
                    .font(EdgeType.table)
                    .monospacedDigit()
                    .foregroundStyle(Palette.muted)
                    .lineLimit(1)
            }
            .width(min: 112, ideal: 126, max: 155)

            TableColumn(L10n.text("Instrument"), value: \.instrument) { trade in
                Text(verbatim: trade.instrument)
                    .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Palette.ink)
            }
            .width(min: 68, ideal: 80, max: 112)

            TableColumn(L10n.text("Direction"), value: \.direction) { trade in
                Text(L10n.text(trade.direction))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(trade.direction == "Long" ? Palette.positive : Palette.negative)
            }
            .width(min: 52, ideal: 60, max: 82)

            TableColumn(L10n.text("Setup"), value: \.setupName) { trade in
                Text(trade.setupID == nil ? L10n.text(trade.setupName) : trade.setupName)
                    .font(EdgeType.table)
                    .foregroundStyle(Palette.ink)
                    .lineLimit(1)
            }
            .width(min: 105, ideal: 152, max: 280)

            TableColumn(L10n.text("Session"), value: \.session) { trade in
                Text(trade.session.isEmpty ? "—" : L10n.text(trade.session))
                    .font(EdgeType.table)
                    .foregroundStyle(Palette.muted)
                    .lineLimit(1)
            }
            .width(min: visibleColumns.contains(.session) ? 76 : 0, ideal: visibleColumns.contains(.session) ? 94 : 0, max: visibleColumns.contains(.session) ? 140 : 0)

            TableColumn(L10n.text("R multiple"), value: \.sortableR) { trade in
                Text(trade.isBreakevenOutcome ? "BE" : Format.r(trade.rMultiple))
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(trade.isBreakevenOutcome ? Palette.muted : trade.rMultiple.map(Palette.outcome) ?? Palette.muted)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .width(min: 60, ideal: 72, max: 96)

            TableColumn(L10n.text("Net P&L"), value: \.netPnL) { trade in
                Text(verbatim: Format.money(trade.netPnL, currency: store.currency(for: trade.id)))
                    .font(.system(size: 12.5, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(trade.isBreakevenOutcome ? Palette.muted : Palette.outcome(trade.netPnL))
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .width(min: 80, ideal: 96, max: 132)

            TableColumn(L10n.text("Classification"), value: \.classificationRaw) { trade in
                Badge(text: trade.classification.rawValue, color: Palette.classification(trade.classification))
            }
            .width(min: visibleColumns.contains(.classification) ? 106 : 0, ideal: visibleColumns.contains(.classification) ? 124 : 0, max: visibleColumns.contains(.classification) ? 160 : 0)

            TableColumn(L10n.text("Grade"), value: \.grade) { trade in
                Text(trade.grade.isEmpty ? "—" : trade.grade)
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .foregroundStyle(Palette.muted)
            }
            .width(min: visibleColumns.contains(.grade) ? 50 : 0, ideal: visibleColumns.contains(.grade) ? 60 : 0, max: visibleColumns.contains(.grade) ? 80 : 0)

            TableColumn(L10n.text("Fees"), value: \.fees) { trade in
                Text(Format.money(trade.fees, currency: store.currency(for: trade.id)))
                    .font(EdgeType.table)
                    .monospacedDigit()
                    .foregroundStyle(Palette.muted)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .width(min: visibleColumns.contains(.fees) ? 68 : 0, ideal: visibleColumns.contains(.fees) ? 82 : 0, max: visibleColumns.contains(.fees) ? 110 : 0)
        }
        .tableStyle(.inset(alternatesRowBackgrounds: false))
        .scrollContentBackground(.hidden)
        .background(Palette.panel, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Palette.line, lineWidth: 1))
        .contextMenu(forSelectionType: TradeRecord.ID.self) { ids in
            let picked = rows.filter { ids.contains($0.id) }
            if let first = picked.first, picked.count == 1 {
                Button { openTrade(first) } label: { Label(L10n.text("Open trade"), systemImage: "doc.text.magnifyingglass") }
                Button {
                    presentRootSheet?(.tradeEditor(EditorRoute(record: first, startInAdvanced: true)))
                } label: { Label(L10n.text("Edit trade"), systemImage: "pencil") }
                Button {
                    confirmDuplicateTrade(first)
                } label: { Label(L10n.text("Duplicate Trade"), systemImage: "plus.square.on.square") }
                Divider()
            }
            if !picked.isEmpty {
                Button { exportSelectedCSV(picked) } label: { Label(L10n.text("Export Selected Trades"), systemImage: "square.and.arrow.up") }
                Divider()
                Button(role: .destructive) { confirmDeleteSelection(ids) } label: {
                    Label(picked.count == 1 ? L10n.text("Delete trade") : L10n.tr("\(picked.count) İşlemi Sil", en: "Delete \(picked.count) Trades"), systemImage: "trash")
                }
            }
        } primaryAction: { ids in
            if let firstID = ids.first, let trade = rows.first(where: { $0.id == firstID }) {
                openTrade(trade)
            }
        }
    }

    private func confirmDuplicateTrade(_ trade: TradeRecord) {
        if ConfirmDialog.confirm(
            title: L10n.tr("İşlem çoğaltılsın mı?", en: "Duplicate this trade?"),
            message: L10n.tr("\(trade.instrument) işleminin kopyası yeni bir kayıt olarak günlüğe eklenecek.", en: "A copy of this \(trade.instrument) trade will be added as a new journal record."),
            confirmTitle: L10n.text("Duplicate Trade")
        ) {
            do {
                let dup = try store.duplicateTrade(trade)
                selection = [dup.id]
                statusBanner = L10n.tr("\(trade.instrument) işlemi çoğaltıldı.", en: "Duplicated \(trade.instrument) trade.")
            } catch { store.report(error) }
        }
    }

    private func applyBatchTags() {
        let tags = batchTagText
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !tags.isEmpty, !selection.isEmpty else { return }
        do {
            try store.batchAddTags(tags, to: selection)
            statusBanner = L10n.tr("\(selection.count) işleme \(tags.count) etiket eklendi.", en: "Added \(tags.count) tag(s) to \(selection.count) trades.")
            batchTagText = ""
            showBatchTagPopover = false
        } catch { store.report(error) }
    }

    private func confirmDeleteSelection(_ ids: Set<TradeRecord.ID>) {
        guard !ids.isEmpty else { return }
        if ids.count == 1, let onlyID = ids.first, let trade = store.scopedTrades.first(where: { $0.id == onlyID }) {
            if TradeRows.performDeleteTrade(trade, in: store) {
                selection.remove(onlyID)
            }
            return
        }
        if ConfirmDialog.confirm(
            title: L10n.tr("\(ids.count) işlem silinsin mi?", en: "Delete \(ids.count) selected trades?"),
            message: L10n.tr("Seçili işlemler ve ekran görüntüleri silinecek. Silme öncesi otomatik yerel kurtarma yedeği oluşturulur.", en: "Selected trades and screenshots will be permanently removed. An automatic local recovery backup will be created first."),
            confirmTitle: L10n.text("Delete"),
            destructive: true
        ) {
            do {
                try store.deleteTrades(ids)
                selection.subtract(ids)
                statusBanner = L10n.tr("\(ids.count) işlem silindi.", en: "Deleted \(ids.count) trades.")
            } catch { store.report(error) }
        }
    }

    private func exportSelectedCSV(_ selected: [TradeRecord]) {
        guard !selected.isEmpty else { return }
        do {
            let csv = try CSVCodec.export(selected)
            let panel = NSSavePanel()
            panel.allowedContentTypes = [.commaSeparatedText]
            panel.nameFieldStringValue = "Journivex-Selected-\(selected.count).csv"
            guard panel.runModal() == .OK, let url = panel.url else { return }
            try SandboxFileAccess.withScopedAccess(to: url) {
                try Data(csv.utf8).write(to: url, options: .atomic)
            }
            statusBanner = L10n.tr("\(selected.count) işlem \(url.lastPathComponent) dosyasına aktarıldı.", en: "Exported \(selected.count) trades to \(url.lastPathComponent).")
        } catch { store.report(error) }
    }
}

private extension TradeRecord {
    var sortableR: Double { rMultiple ?? -Double.greatestFiniteMagnitude }
    var classificationRaw: String { classification.rawValue }
}

/// Toggleable Right-Side Native Trade Inspector Panel (Section 11 Specification).
struct TradeInspectorView: View {
    @Environment(JournalStore.self) private var store
    @Environment(ProductTourManager.self) private var tourManager: ProductTourManager?
    @Environment(\.presentRootSheet) private var presentRootSheet
    var trade: TradeRecord?
    var onEdit: (TradeRecord) -> Void
    var onOpenFull: (TradeRecord) -> Void
    var onDuplicate: (TradeRecord) -> Void
    var onDelete: (TradeRecord) -> Void

    var body: some View {
        if let trade {
            let currency = store.currency(for: trade.id)
            let review = store.workspace.tradeReviews[trade.id]
            let screenshots = store.model(trade.id)?.screenshots ?? []

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // Header & Financial Outcome
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(verbatim: trade.instrument)
                                .font(.system(size: 18, weight: .semibold, design: .monospaced))
                            Text(L10n.text(trade.direction))
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(trade.direction == "Long" ? Palette.positive : Palette.negative)
                            Spacer()
                            Badge(text: trade.classification.rawValue, color: Palette.classification(trade.classification))
                        }
                        Text(Format.date(trade.date, calendar: store.preferences.calendar, time: true))
                            .font(EdgeType.caption)
                            .foregroundStyle(Palette.muted)

                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Text(verbatim: Format.money(trade.netPnL, currency: currency))
                                .font(.system(size: 24, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(trade.isBreakevenOutcome ? Palette.muted : Palette.outcome(trade.netPnL))
                            Text(trade.isBreakevenOutcome ? "BE" : Format.r(trade.rMultiple))
                                .font(.system(size: 14, weight: .medium, design: .monospaced))
                                .monospacedDigit()
                                .foregroundStyle(trade.isBreakevenOutcome ? Palette.muted : Palette.outcome(trade.rMultiple ?? 0))
                        }

                        HStack(spacing: 6) {
                            Button { onEdit(trade) } label: {
                                Label(L10n.text("Edit"), systemImage: "pencil")
                                    .lineLimit(1)
                            }
                            .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                            .fixedSize(horizontal: true, vertical: false)

                            Button { onOpenFull(trade) } label: {
                                Label(L10n.tr("Detay", en: "Details"), systemImage: "arrow.up.left.and.arrow.down.right")
                                    .lineLimit(1)
                            }
                            .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                            .fixedSize(horizontal: true, vertical: false)

                            Spacer(minLength: 4)
                            Button { onDuplicate(trade) } label: { Image(systemName: "plus.square.on.square") }
                                .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                                .help(L10n.text("Duplicate Trade"))
                            Button(role: .destructive) { onDelete(trade) } label: { Image(systemName: "trash") }
                                .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                                .help(L10n.text("Delete trade"))
                        }
                    }

                    Divider().overlay(Palette.lineSubtle)

                    // Entry, Exit & Risk
                    inspectorSection(L10n.tr("Fiyatlar ve Risk", en: "Execution & Risk")) {
                        inspectorRow(L10n.text("Entry price"), trade.entryPrice.map { Format.number($0, digits: 2) } ?? "—")
                        inspectorRow(L10n.text("Exit price"), trade.exitPrice.map { Format.number($0, digits: 2) } ?? "—")
                        inspectorRow(L10n.text("Stop loss"), trade.stopLoss.map { Format.number($0, digits: 2) } ?? "—")
                        inspectorRow(L10n.text("Take profit"), trade.takeProfit.map { Format.number($0, digits: 2) } ?? "—")
                        inspectorRow(L10n.text("Risk"), trade.riskDollars.map { Format.money($0, currency: currency) } ?? "—")
                        inspectorRow(L10n.text("Fees"), Format.money(trade.fees, currency: currency))
                        inspectorRow(L10n.text("Planned RR"), trade.plannedRR.map { "1:\(Format.number($0, digits: 2))" } ?? "—")
                        inspectorRow(L10n.text("Duration"), trade.duration.map { "\(Int(($0 / 60).rounded())) \(L10n.tr("dk", en: "min"))" } ?? "—")
                    }

                    Divider().overlay(Palette.lineSubtle)

                    // Strategy & Confirmations
                    inspectorSection(L10n.tr("Strateji ve Teyitler", en: "Strategy & Confirmations")) {
                        inspectorRow(L10n.text("Setup"), trade.setupID == nil ? L10n.text(trade.setupName) : trade.setupName)
                        inspectorRow(L10n.text("Session"), trade.session.isEmpty ? "—" : L10n.text(trade.session))
                        inspectorRow(L10n.text("HTF bias"), "\(L10n.text(trade.bias)) · \(trade.biasRelation)")
                        let badges = trade.activeStrategyBadges + trade.confirmations
                        if !badges.isEmpty {
                            FlowWrapBadges(items: Array(badges.prefix(8)))
                                .padding(.top, 4)
                        }
                    }

                    Divider().overlay(Palette.lineSubtle)

                    // Process & Discipline
                    inspectorSection(L10n.tr("Süreç ve Disiplin", en: "Process & Discipline")) {
                        inspectorRow(L10n.text("Overall score"), "\(Format.number(trade.scores.overall, digits: 0)) / 100")
                        inspectorRow(L10n.text("Rule compliance"), trade.compliant ? L10n.tr("Plana uygun", en: "Compliant") : trade.brokenRules.map(L10n.text).joined(separator: ", "))
                        if !trade.grade.isEmpty {
                            inspectorRow(L10n.text("Grade"), trade.grade)
                        }
                    }

                    // Screenshots
                    if !screenshots.isEmpty {
                        Divider().overlay(Palette.lineSubtle)
                        inspectorSection(L10n.text("Screenshots")) {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(screenshots, id: \.id) { shot in
                                        if let img = ImageCache.shared.image(for: shot.thumbnailData, key: "insp-\(shot.id.uuidString)") {
                                            Image(nsImage: img)
                                                .resizable()
                                                .scaledToFill()
                                                .frame(width: 96, height: 64)
                                                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                                                .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(Palette.line, lineWidth: 1))
                                                .onTapGesture {
                                                    if let draft = try? ScreenshotDraft(shot) {
                                                        presentRootSheet?(.screenshotViewer(ScreenshotViewerRoute(shot: draft, onSave: { _ in })))
                                                    }
                                                }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Notes
                    if !trade.notes.thesis.isEmpty || !trade.notes.lesson.isEmpty {
                        Divider().overlay(Palette.lineSubtle)
                        inspectorSection(L10n.tr("Notlar", en: "Notes")) {
                            if !trade.notes.thesis.isEmpty {
                                Text(trade.notes.thesis)
                                    .font(EdgeType.caption)
                                    .foregroundStyle(Palette.ink)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            if !trade.notes.lesson.isEmpty {
                                Text("\(L10n.text("Key lesson")): \(trade.notes.lesson)")
                                    .font(EdgeType.caption)
                                    .foregroundStyle(Palette.muted)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }

                    // Manual Review Status & Tags
                    Divider().overlay(Palette.lineSubtle)
                    inspectorSection(L10n.tr("Geriye Dönük İnceleme", en: "Retrospective Review")) {
                        if let review, review.isCompleted {
                            HStack(spacing: 6) {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.positive)
                                Text(L10n.tr("İnceleme tamamlandı", en: "Review completed"))
                                    .font(.system(size: 12, weight: .semibold))
                            }
                            if !review.observations.isEmpty {
                                Text(review.observations)
                                    .font(EdgeType.caption)
                                    .foregroundStyle(Palette.muted)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            if !review.futureReferenceNote.isEmpty {
                                Text(review.futureReferenceNote)
                                    .font(EdgeType.caption)
                                    .foregroundStyle(Palette.ink)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        } else {
                            Text(L10n.tr("Henüz incelenmedi. İşlem İnceleme Stüdyosu'nda geriye dönük değerlendirme ekleyebilirsiniz.", en: "Not yet reviewed. Open Trade Review Studio to log your structured retrospective review."))
                                .font(EdgeType.caption)
                                .foregroundStyle(Palette.muted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if !trade.tags.isEmpty {
                            FlowWrapBadges(items: trade.tags.map { "#\($0)" })
                                .padding(.top, 4)
                        }
                    }
                }
                .padding(18)
                .tourAnchor(.journalInspector)
            }
        } else {
            VStack(spacing: 8) {
                Image(systemName: "sidebar.right")
                    .font(.system(size: 24))
                    .foregroundStyle(Palette.muted)
                Text(L10n.tr("Bir işlem seçin", en: "Select a trade"))
                    .font(EdgeType.label)
                    .foregroundStyle(Palette.ink)
                Text(L10n.tr("Ayrıntıları, ekran görüntülerini ve tarihsel değerlendirmeyi burada inceleyin.", en: "Inspect execution details, screenshots, and historical evaluation here."))
                    .font(EdgeType.caption)
                    .foregroundStyle(Palette.muted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 240)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(24)
        }
    }

    private func inspectorSection<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(Palette.tertiary)
            content()
        }
    }

    private func inspectorRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(label)
                .font(EdgeType.caption)
                .foregroundStyle(Palette.muted)
            Spacer(minLength: 6)
            Text(verbatim: value)
                .font(EdgeType.caption)
                .monospacedDigit()
                .foregroundStyle(Palette.ink)
                .multilineTextAlignment(.trailing)
        }
    }
}

private struct FlowWrapBadges: View {
    let items: [String]
    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), alignment: .leading)], alignment: .leading, spacing: 6) {
            ForEach(items, id: \.self) { item in
                Badge(text: item, color: Palette.muted)
            }
        }
    }
}

private struct TradeRowButtonStyle: ButtonStyle {
    @State private var hovered = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(hovered ? Palette.hoverFill : Color.clear, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            .opacity(configuration.isPressed ? 0.8 : 1)
            .onHover { hovered = $0 }
    }
}

struct SavePresetSheet: View {
    @Environment(JournalStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let filter: TradeFilter
    @State private var name = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(L10n.tr("Filtre Önayarını Kaydet", en: "Save Filter Preset"))
                .font(EdgeType.sectionTitle)
            Text(L10n.tr("Bu arama ve filtre kombinasyonuna bir ad verin; İşlem Günlüğü araç çubuğundan tek tıkla yeniden uygulayabilirsiniz.", en: "Give this search and filter combination a name to reapply it from the Trading Journal toolbar."))
                .font(EdgeType.caption)
                .foregroundStyle(Palette.muted)
            TextField(L10n.tr("Örn: NY Seansı Kurallı İşlemler", en: "e.g. NY Session Compliant Trades"), text: $name)
                .textFieldStyle(EdgeTextFieldStyle())
                .onSubmit { save() }
            HStack {
                Spacer()
                Button(L10n.text("Cancel")) { dismiss() }
                    .buttonStyle(EdgeButtonStyle(prominent: false))
                    .keyboardShortcut(.cancelAction)
                Button(L10n.text("Save")) { save() }
                    .buttonStyle(EdgeButtonStyle(prominent: true))
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
        .frame(width: 420)
        .background(Palette.canvas)
        .foregroundStyle(Palette.ink)
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        do {
            try store.updateWorkspace { ws in
                ws.presets.append(ResearchPreset(name: trimmed, filter: filter))
            }
            dismiss()
        } catch {
            store.report(error)
        }
    }
}
