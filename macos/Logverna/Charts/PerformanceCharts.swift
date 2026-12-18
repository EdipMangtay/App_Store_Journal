import SwiftUI
import Charts

enum CurveMode: String, CaseIterable {
    case dollars = "$", r = "R", percent = "%", drawdown = "Drawdown", rolling = "Rolling WR"
}

enum ChartPresentation { case standard, dashboard }

struct EquityChart: View {
    var points: [CurvePoint]
    var mode: CurveMode = .dollars
    var accountSize: Double = 50000
    var height: CGFloat = 260
    var presentation: ChartPresentation = .standard
    @State private var selectedPointID: Int?
    @Environment(JournalStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.edgeAnimationsEnabled) private var animationsEnabled

    private var animate: Bool { store.preferences.animations && animationsEnabled && !reduceMotion }

    private var color: Color {
        switch mode {
        case .drawdown: return Palette.red
        case .rolling: return Palette.blue
        default: return Palette.outcome(points.last.map(value) ?? 0)
        }
    }

    private var plottedPoints: [CurvePoint] {
        // Fast path: AnalyticsEngine.curve() already outputs points sorted ascending by date & id
        var alreadyOrdered = true
        for i in 0..<points.count {
            if !value(points[i]).isFinite { alreadyOrdered = false; break }
            if i > 0 {
                let prev = points[i - 1], curr = points[i]
                if prev.date > curr.date || (prev.date == curr.date && prev.id > curr.id) {
                    alreadyOrdered = false; break
                }
            }
        }
        if alreadyOrdered { return points }
        return points.filter { value($0).isFinite }.sorted { $0.date == $1.date ? $0.id < $1.id : $0.date < $1.date }
    }

    private func value(_ point: CurvePoint) -> Double {
        switch mode {
        case .dollars: return point.equity
        case .r: return point.r
        case .percent: return accountSize > 0 ? point.equity / accountSize * 100 : 0
        case .drawdown: return point.drawdown
        case .rolling: return point.rollingWinRate
        }
    }

    private func formatted(_ number: Double) -> String {
        switch mode {
        case .dollars, .drawdown: return Format.money(number, currency: store.accountCurrency)
        case .r: return Format.r(number)
        case .percent, .rolling: return Format.percent(number)
        }
    }

    private func formattedDelta(_ delta: Double) -> String {
        let sign = delta > 0 ? "+" : ""
        switch mode {
        case .dollars, .drawdown: return sign + Format.money(delta, currency: store.accountCurrency)
        case .r: return Format.r(delta)
        case .percent, .rolling: return sign + Format.percent(delta)
        }
    }

    private func axisValue(_ number: Double) -> String {
        let numberText = number.formatted(.number.locale(L10n.activeLocale).notation(.compactName).precision(.fractionLength(0...1)))
        switch mode {
        case .r: return numberText + "R"
        case .percent, .rolling: return numberText + "%"
        case .dollars, .drawdown: return numberText
        }
    }

    private func axisDate(_ date: Date, data: [CurvePoint]) -> String {
        let span = data.last?.date.timeIntervalSince(data.first?.date ?? date) ?? 0
        var style = span < 86400 ? Date.FormatStyle().hour().minute() : Date.FormatStyle().day().month(.abbreviated)
        if span > 120 * 86400 { style = Date.FormatStyle().month(.abbreviated).year(.twoDigits) }
        style.locale = L10n.activeLocale
        style.calendar = store.preferences.calendar
        style.timeZone = store.preferences.calendar.timeZone
        return date.formatted(style)
    }

    private func dateDomain(_ data: [CurvePoint]) -> ClosedRange<Date> {
        let first = data.first?.date ?? Date(), last = data.last?.date ?? Date()
        let span = last.timeIntervalSince(first)
        let padding = max(60, span * 0.025)
        return first.addingTimeInterval(-padding)...last.addingTimeInterval(padding)
    }

    private func valueDomain(_ data: [CurvePoint]) -> ClosedRange<Double> {
        if mode == .rolling { return 0...100 }
        var low = 0.0, high = 0.0
        for p in data {
            let v = value(p)
            if v < low { low = v }
            if v > high { high = v }
        }
        let minimumPadding: Double = mode == .r || mode == .percent ? 0.5 : 1
        let padding = max(minimumPadding, (high - low) * 0.14)
        return (low - padding)...(mode == .drawdown ? padding * 0.2 : high + padding)
    }

    private func nearest(to date: Date, in data: [CurvePoint]) -> CurvePoint? {
        guard !data.isEmpty else { return nil }
        // Binary search on ascending dates for O(log N) hover snapping
        var low = 0, high = data.count - 1
        while low < high {
            let mid = (low + high) / 2
            if data[mid].date < date { low = mid + 1 } else { high = mid }
        }
        var best = data[low]
        var bestDist = abs(best.date.timeIntervalSince(date))
        if low > 0 {
            let prev = data[low - 1]
            let d = abs(prev.date.timeIntervalSince(date))
            if d < bestDist { best = prev; bestDist = d }
        }
        if low + 1 < data.count {
            let next = data[low + 1]
            let d = abs(next.date.timeIntervalSince(date))
            if d < bestDist || (d == bestDist && next.id > best.id) { best = next }
        }
        return best
    }

    private struct EquityPlotSample: Identifiable {
        let point: CurvePoint
        let y: Double
        let peak: Double
        var id: Int { point.id }
    }

    private func buildSamples(_ data: [CurvePoint]) -> [EquityPlotSample] {
        var runningPeak = 0.0
        var full: [EquityPlotSample] = []
        full.reserveCapacity(data.count)
        for p in data {
            let v = value(p)
            if v > runningPeak { runningPeak = v }
            full.append(EquityPlotSample(point: p, y: v, peak: runningPeak))
        }
        // Extrema-preserving bucket decimation ONLY for very large datasets (>800 points).
        // Preserves exact start, exact end, and exact local min/max peaks & drawdowns in every bucket.
        let maxPoints = 600
        guard full.count > 800 else { return full }
        let bucketCount = max(1, (maxPoints - 2) / 2)
        let innerCount = full.count - 2
        let step = Double(innerCount) / Double(bucketCount)
        var reduced: [EquityPlotSample] = []
        reduced.reserveCapacity(maxPoints)
        reduced.append(full[0])
        for b in 0..<bucketCount {
            let start = 1 + Int(Double(b) * step)
            let end = min(full.count - 1, 1 + Int(Double(b + 1) * step))
            guard start < end else { continue }
            var minIdx = start
            var maxIdx = start
            for i in start..<end {
                if full[i].y < full[minIdx].y { minIdx = i }
                if full[i].y > full[maxIdx].y { maxIdx = i }
            }
            if minIdx == maxIdx {
                reduced.append(full[minIdx])
            } else if minIdx < maxIdx {
                reduced.append(full[minIdx])
                reduced.append(full[maxIdx])
            } else {
                reduced.append(full[maxIdx])
                reduced.append(full[minIdx])
            }
        }
        reduced.append(full[full.count - 1])
        return reduced
    }

    var body: some View {
        let data = plottedPoints
        let samples = buildSamples(data)
        let selectedIndex = selectedPointID.flatMap { id in data.firstIndex { $0.id == id } }
        let selected = selectedIndex.map { data[$0] }
        let previousValue: Double? = selectedIndex.flatMap { $0 > 0 ? value(data[$0 - 1]) : nil }
        let focus = selected ?? data.last
        let showWatermark = mode != .drawdown && mode != .rolling && samples.count >= 2

        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Circle().fill(color).frame(width: 6, height: 6)
                Text(selected == nil ? L10n.tr("Son değer", en: "Latest") : "\(L10n.tr("İşlem", en: "Trade")) #\(selected?.id ?? 0)")
                    .foregroundStyle(Palette.muted)
                if let focus {
                    Text(formatted(value(focus)))
                        .fontWeight(.semibold)
                        .foregroundStyle(color)
                        .monospacedDigit()
                    if let prev = previousValue {
                        let delta = value(focus) - prev
                        Text("(\(formattedDelta(delta)))")
                            .font(EdgeType.axis)
                            .monospacedDigit()
                            .foregroundStyle(Palette.outcome(delta))
                    }
                    if showWatermark, let lastSample = samples.last, lastSample.peak > 0.01 {
                        Text("\(L10n.tr("Zirve", en: "Peak")) \(formatted(lastSample.peak))")
                            .font(EdgeType.axis)
                            .monospacedDigit()
                            .foregroundStyle(Palette.muted)
                    }
                    Spacer(minLength: 8)
                    Text(Format.date(focus.date, calendar: store.preferences.calendar, time: true))
                        .foregroundStyle(Palette.muted)
                }
            }
            .font(.system(size: 11.5))
            .lineLimit(1)
            .minimumScaleFactor(0.85)

            if data.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "chart.xyaxis.line").font(.system(size: 24, weight: .regular)).foregroundStyle(Palette.muted)
                    Text(L10n.tr("Grafik için henüz veri yok", en: "No data to plot yet")).font(EdgeType.caption).foregroundStyle(Palette.muted)
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Chart {
                    RuleMark(y: .value("Başlangıç", 0))
                        .foregroundStyle(Palette.line)
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 4]))

                    ForEach(samples) { sample in
                        if mode == .drawdown {
                            AreaMark(
                                x: .value("Tarih", sample.point.date),
                                yStart: .value("Taban", 0),
                                yEnd: .value("Tavan", sample.y),
                                series: .value("Alan", "Main")
                            )
                            .foregroundStyle(Palette.negative.opacity(0.08))
                            .interpolationMethod(.linear)
                        }

                        // Crisp single precision stroke on flat canvas (zero stained areas, zero halo, true linear values)
                        LineMark(
                            x: .value("Tarih", sample.point.date),
                            y: .value("Performans", sample.y),
                            series: .value("Katman", "Core")
                        )
                        .foregroundStyle(color)
                        .lineStyle(StrokeStyle(lineWidth: 1.85, lineCap: .round, lineJoin: .round))
                        .interpolationMethod(.linear)
                    }

                    if let focus {
                        if selected != nil {
                            RuleMark(x: .value("Seçilen tarih", focus.date))
                                .foregroundStyle(Palette.muted.opacity(0.45))
                                .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                            RuleMark(y: .value("Seçilen değer", value(focus)))
                                .foregroundStyle(Palette.muted.opacity(0.28))
                                .lineStyle(StrokeStyle(lineWidth: 0.8, dash: [2, 4]))
                        }

                        PointMark(x: .value("Tarih", focus.date), y: .value("Performans", value(focus)))
                            .foregroundStyle(color)
                            .symbolSize(selected == nil ? 28 : 48)
                            .annotation(
                                position: .top,
                                spacing: 10,
                                overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))
                            ) {
                                if selected != nil {
                                    hudTooltip(focus: focus, previousValue: previousValue)
                                }
                            }
                    }
                }
                .chartXScale(domain: dateDomain(data))
                .chartYScale(domain: valueDomain(data))
                .chartPlotStyle { plot in
                    plot.background(Color.clear).clipped()
                }
                .chartYAxis {
                    AxisMarks(position: .trailing, values: .automatic(desiredCount: height < 200 ? 3 : 5)) { axis in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5)).foregroundStyle(Palette.lineSubtle)
                        AxisValueLabel {
                            if let number = axis.as(Double.self) {
                                Text(axisValue(number))
                                    .font(EdgeType.axis)
                                    .monospacedDigit()
                                    .foregroundStyle(Palette.tertiary)
                                    .padding(.leading, 8)
                            }
                        }
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: height < 200 ? 3 : 5)) { axis in
                        AxisTick(length: 4).foregroundStyle(Palette.line)
                        AxisValueLabel {
                            if let date = axis.as(Date.self) {
                                Text(axisDate(date, data: data))
                                    .font(EdgeType.axis)
                                    .foregroundStyle(Palette.tertiary)
                                    .padding(.top, 5)
                            }
                        }
                    }
                }
                .chartOverlay { proxy in
                    GeometryReader { geometry in
                        Color.clear.contentShape(Rectangle()).onContinuousHover { phase in
                            switch phase {
                            case .active(let location):
                                guard let plotFrame = proxy.plotFrame else { return }
                                let frame = geometry[plotFrame]
                                guard frame.contains(location) else {
                                    if selectedPointID != nil { selectedPointID = nil }
                                    return
                                }
                                if let hoveredDate = proxy.value(atX: location.x - frame.minX, as: Date.self),
                                   let snapped = nearest(to: hoveredDate, in: data),
                                   snapped.id != selectedPointID {
                                    selectedPointID = snapped.id
                                }
                            case .ended:
                                if selectedPointID != nil { selectedPointID = nil }
                            }
                        }
                    }
                }
                .padding(.top, 3)
                .accessibilityLabel(L10n.text("\(mode.rawValue) performance curve, \(max(0, points.count - (points.first?.id == 0 ? 1 : 0))) trades"))
                .accessibilityValue(focus.map { formatted(value($0)) } ?? "")
            }
        }
        .padding(presentation == .dashboard ? 4 : 2)
        .frame(height: height)
        .onChange(of: mode) { _, _ in selectedPointID = nil }
        .onChange(of: points.count) { _, _ in selectedPointID = nil }
    }

    private func hudTooltip(focus: CurvePoint, previousValue: Double?) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Text(formatted(value(focus)))
                    .font(.system(size: 12, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(color)
                if let prev = previousValue {
                    let delta = value(focus) - prev
                    Text(formattedDelta(delta))
                        .font(EdgeType.axis)
                        .monospacedDigit()
                        .foregroundStyle(Palette.outcome(delta))
                }
            }
            HStack(spacing: 8) {
                Text(Format.date(focus.date, calendar: store.preferences.calendar, time: true))
                    .font(EdgeType.axis)
                    .foregroundStyle(Palette.muted)
                if mode != .r && focus.r.isFinite {
                    Text(Format.r(focus.r))
                        .font(EdgeType.axis)
                        .monospacedDigit()
                        .foregroundStyle(Palette.ink)
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(Palette.raised, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(Palette.line, lineWidth: 1))
    }
}

enum GroupMetric: String, CaseIterable {
    case averageR = "Average R", winRate = "Win rate", breakevenRate = "BE rate", pnl = "Net PnL", expectancy = "Expectancy", profitFactor = "Profit factor"
}

struct GroupBarChart: View {
    var groups: [MetricGroup]
    var metric: GroupMetric
    @Environment(JournalStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.edgeAnimationsEnabled) private var animationsEnabled
    @State private var hoveredGroupName: String? = nil
    @State private var barReveal: Double = 1.0

    private var animate: Bool { store.preferences.animations && animationsEnabled && !reduceMotion }

    private func triggerBarGrow() {
        if animate {
            barReveal = 0.05
            withAnimation(.spring(response: 0.56, dampingFraction: 0.80)) {
                barReveal = 1.0
            }
        } else {
            barReveal = 1.0
        }
    }

    private func value(_ performance: Performance) -> Double? {
        switch metric {
        case .averageR: return performance.averageR
        case .winRate: return performance.winRate
        case .breakevenRate: return performance.breakevenRate
        case .pnl: return performance.netPnL
        case .expectancy: return performance.expectancy
        case .profitFactor: return performance.profitFactor
        }
    }
    private func formatted(_ performance: Performance) -> String {
        switch metric {
        case .averageR: return Format.r(performance.averageR)
        case .winRate: return Format.percent(performance.winRate)
        case .breakevenRate: return Format.percent(performance.breakevenRate)
        case .pnl: return Format.money(performance.netPnL, currency: store.accountCurrency)
        case .expectancy: return Format.money(performance.expectancy, currency: store.accountCurrency)
        case .profitFactor: return Format.factor(performance)
        }
    }
    private func domain(_ data: [MetricGroup]) -> ClosedRange<Double> {
        if metric == .winRate || metric == .breakevenRate { return 0...100 }
        let values = data.compactMap { value($0.performance) }
        let low = min(0, values.min() ?? 0), high = max(0, values.max() ?? 0)
        let padding = max(0.25, (high - low) * 0.28)
        return (low < 0 ? low - padding : 0)...max(padding, high + padding)
    }

    private func axisText(_ number: Double) -> String {
        let compact = number.formatted(.number.locale(L10n.locale).notation(.compactName).precision(.fractionLength(0...1)))
        switch metric {
        case .averageR: return compact + "R"
        case .winRate, .breakevenRate: return compact + "%"
        case .pnl, .expectancy: return compact
        case .profitFactor: return compact + "×"
        }
    }

    var body: some View {
        let plotted = groups.filter { value($0.performance)?.isFinite == true }
        let missing = groups.filter { value($0.performance) == nil }
        VStack(alignment: .leading, spacing: 14) {
            if !plotted.isEmpty {
                Chart {
                    RuleMark(x: .value("Sıfır", 0)).foregroundStyle(Palette.muted.opacity(0.35))
                    ForEach(plotted) { group in
                        if let number = value(group.performance) {
                            let isFocused = hoveredGroupName == group.name
                            let dimmed = hoveredGroupName != nil && !isFocused
                            let barColor = metric == .breakevenRate ? Palette.cyan : Palette.outcome(number)
                            BarMark(x: .value(L10n.text(metric.rawValue), number * barReveal), y: .value("Grup", group.name), height: .fixed(isFocused ? 19 : 15))
                                .foregroundStyle(barColor.opacity(isFocused ? 1.0 : dimmed ? 0.30 : 0.86))
                                .cornerRadius(5)
                                .annotation(position: number < 0 ? .leading : .trailing, spacing: 9, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                                    Text(formatted(group.performance))
                                        .font(.system(size: isFocused ? 11 : 10, weight: isFocused ? .bold : .medium, design: .monospaced))
                                        .foregroundStyle(isFocused ? barColor : Palette.ink)
                                }
                                .accessibilityLabel(L10n.text(group.name))
                                .accessibilityValue("\(formatted(group.performance)), \(group.performance.count) işlem")
                        }
                    }
                }
                .chartXScale(domain: domain(plotted))
                .chartYScale(domain: plotted.map(\.name))
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 4)) { axis in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [2, 4])).foregroundStyle(Palette.muted.opacity(0.16))
                        AxisValueLabel { if let number = axis.as(Double.self) { Text(axisText(number)).font(.system(size: 10, design: .monospaced)).foregroundStyle(Palette.muted) } }
                    }
                }
                .chartYAxis {
                    AxisMarks(preset: .aligned, position: .leading) { axis in
                        AxisValueLabel {
                            if let name = axis.as(String.self) {
                                VStack(alignment: .trailing, spacing: 4) {
                                    Text(L10n.text(name))
                                        .font(.system(size: 11, weight: hoveredGroupName == name ? .semibold : .medium))
                                        .foregroundStyle(hoveredGroupName == name ? Palette.mint : Palette.ink)
                                        .lineLimit(2)
                                    if let group = plotted.first(where: { $0.name == name }) {
                                        Text("n = \(group.performance.count)").font(.system(size: 9, design: .monospaced)).foregroundStyle(Palette.muted)
                                    }
                                }.frame(maxWidth: 170, alignment: .trailing).padding(.trailing, 8)
                            }
                        }
                    }
                }
                .chartOverlay { proxy in
                    GeometryReader { geometry in
                        Color.clear.contentShape(Rectangle()).onContinuousHover { phase in
                            switch phase {
                            case .active(let location):
                                guard let plotFrame = proxy.plotFrame else { return }
                                let frame = geometry[plotFrame]
                                guard frame.contains(location) else {
                                    if hoveredGroupName != nil { hoveredGroupName = nil }
                                    return
                                }
                                let hit = proxy.value(atY: location.y - frame.minY, as: String.self)
                                if hit != hoveredGroupName {
                                    hoveredGroupName = hit
                                }
                            case .ended:
                                if hoveredGroupName != nil { hoveredGroupName = nil }
                            }
                        }
                    }
                }
                .chartXAxisLabel(L10n.text(metric.rawValue) + ((metric == .pnl || metric == .expectancy) ? " · " + store.accountCurrency : ""), position: .bottom, alignment: .trailing, spacing: 10)
                .frame(height: max(180, CGFloat(plotted.count) * 50 + 42))
                .padding(.trailing, 10)
                .animation(animate ? .easeOut(duration: 0.18) : nil, value: metric)

                // Live cohort hover telemetry bar (zero backdrop-blur overhead)
                if let name = hoveredGroupName,
                   let focused = plotted.first(where: { $0.name == name }) {
                    let perf = focused.performance
                    let accent = metric == .breakevenRate ? Palette.cyan : Palette.outcome(value(perf) ?? 0)
                    HStack(spacing: 14) {
                        LivePulseDot(color: accent, size: 6)
                        Text(L10n.text(focused.name))
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundStyle(Palette.ink)
                            .lineLimit(1)
                        Spacer(minLength: 6)
                        Text("n=\(perf.count)").foregroundStyle(Palette.muted)
                        Text("WR \(Format.percent(perf.winRate))").foregroundStyle(Palette.ink)
                        Text("BE \(Format.percent(perf.breakevenRate))").foregroundStyle(perf.breakevens > 0 ? Palette.cyan : Palette.muted)
                        Text(Format.r(perf.averageR)).fontWeight(.semibold).foregroundStyle(Palette.outcome(perf.averageR ?? 0))
                        Text(Format.money(perf.netPnL, currency: store.accountCurrency)).fontWeight(.bold).foregroundStyle(Palette.outcome(perf.netPnL))
                        Text("PF \(Format.factor(perf))").foregroundStyle(Palette.blue)
                    }
                    .font(.system(size: 10.5, design: .monospaced))
                    .padding(.horizontal, 13).padding(.vertical, 8.5)
                    .background(Palette.field.opacity(0.94), in: RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(accent.opacity(0.42), lineWidth: 1))
                }
            }
            if !missing.isEmpty {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "info.circle").foregroundStyle(Palette.muted)
                    Text(missing.map { "\(L10n.text($0.name)): \(formatted($0.performance))" }.joined(separator: "  ·  "))
                        .foregroundStyle(Palette.muted).textSelection(.enabled)
                }.font(.caption)
                if metric == .profitFactor {
                    Text("∞: Kaybeden işlem yok. —: Oran hesaplanamıyor.").font(.caption).foregroundStyle(Palette.muted)
                } else if metric == .averageR {
                    Text("Bu gruplarda ortalama R için kayıt bulunmuyor.").font(.caption).foregroundStyle(Palette.muted)
                }
            }
        }
    }
}

struct PerformanceHeatmap: View {
    var trades: [TradeRecord]
    var calendar: Calendar
    var precomputedBuckets: [Int: Performance]? = nil
    @Environment(JournalStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.edgeAnimationsEnabled) private var animationsEnabled
    @State private var hoveredCellKey: Int? = nil
    @State private var localBuckets: [Int: Performance] = [:]
    @State private var localSignature = ""
    private let cellWidth: CGFloat = 48

    private var animate: Bool { store.preferences.animations && animationsEnabled && !reduceMotion }

    private var inputSignature: String {
        "\(trades.count)-\(trades.first?.id.uuidString ?? "")-\(trades.last?.id.uuidString ?? "")-\(calendar.timeZone.identifier)"
    }

    private var resolvedBuckets: [Int: Performance] {
        if let precomputedBuckets { return precomputedBuckets }
        if localSignature == inputSignature { return localBuckets }
        return AnalyticsEngine.heatmapBuckets(trades, calendar: calendar)
    }
    private func slots(_ values: [Int: Performance]) -> ClosedRange<Int> {
        let recorded = values.keys.map { $0 % 100 }
        guard let first = recorded.min(), let last = recorded.max() else { return 18...33 }
        return max(0, first - 1)...min(47, max(first + 7, last + 1))
    }
    private func time(_ slot: Int) -> String { String(format: "%02d:%02d", slot / 2, slot % 2 * 30) }

    var body: some View {
        let values = resolvedBuckets, range = slots(values)
        let weekdays = (0..<7).map { (calendar.firstWeekday - 1 + $0) % 7 + 1 }
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("GÜN").font(.system(size: 9, weight: .semibold)).tracking(1).foregroundStyle(Palette.muted).frame(height: 22)
                    ForEach(weekdays, id: \.self) { day in
                        Text(L10n.text(calendar.shortWeekdaySymbols[day - 1])).font(.system(size: 11, weight: .medium)).foregroundStyle(Palette.muted).frame(height: 46)
                    }
                }.frame(width: 38, alignment: .leading)
                ScrollView(.horizontal) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            ForEach(range, id: \.self) { slot in Text(time(slot)).frame(width: cellWidth) }
                        }.font(.system(size: 9, design: .monospaced)).foregroundStyle(Palette.muted.opacity(0.8)).frame(height: 22)
                        ForEach(weekdays, id: \.self) { day in
                            HStack(spacing: 6) {
                                ForEach(range, id: \.self) { slot in
                                    let key = day * 100 + slot
                                    let performance = values[key]
                                    let dayName = L10n.text(calendar.weekdaySymbols[day - 1])
                                    let timeLabel = time(slot)
                                    HeatmapCell(
                                        performance: performance,
                                        isHovered: hoveredCellKey == key,
                                        cellWidth: cellWidth,
                                        dayName: dayName,
                                        timeLabel: timeLabel,
                                        onHover: { h in
                                            let next = h ? key : (hoveredCellKey == key ? nil : hoveredCellKey)
                                            if next != hoveredCellKey {
                                                hoveredCellKey = next
                                            }
                                        }
                                    )
                                }
                            }
                        }
                    }.padding(.bottom, 8)
                }
            }

            if let key = hoveredCellKey, let perf = values[key] {
                let dayIndex = key / 100
                let slotIndex = key % 100
                HStack(spacing: 14) {
                    LivePulseDot(color: Palette.outcome(perf.averageR ?? perf.netPnL), size: 6.5)
                    Text("\(L10n.text(calendar.weekdaySymbols[max(0, min(6, dayIndex - 1))])) · \(time(slotIndex))")
                        .font(.system(size: 11, weight: .semibold))
                    Spacer()
                    Text("n = \(perf.count)").font(.system(size: 10, design: .monospaced)).foregroundStyle(Palette.muted)
                    Text("WR \(Format.percent(perf.winRate))").font(.system(size: 10, design: .monospaced)).foregroundStyle(Palette.ink)
                    Text(Format.r(perf.averageR)).font(.system(size: 11, weight: .semibold, design: .monospaced)).foregroundStyle(Palette.outcome(perf.averageR ?? 0))
                    Text(Format.money(perf.netPnL, currency: store.accountCurrency)).font(.system(size: 11, weight: .semibold, design: .monospaced)).foregroundStyle(Palette.outcome(perf.netPnL))
                }
                .padding(.horizontal, 12).padding(.vertical, 8.5)
                .background(Palette.field.opacity(0.94), in: RoundedRectangle(cornerRadius: 9))
                .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(Palette.mint.opacity(0.38)))
            }

            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Yarım saatlik giriş aralıkları · \(calendar.timeZone.identifier)")
                    Text("Hücreler ortalama R’yi gösterir · n = işlem sayısı").foregroundStyle(Palette.muted.opacity(0.7))
                }
                Spacer(minLength: 8)
                HStack(spacing: 6) {
                    Text("Negatif")
                    ForEach(0..<7) { index in
                        RoundedRectangle(cornerRadius: 2).fill(index < 3 ? Palette.red.opacity(0.65 - Double(index) * 0.18) : index == 3 ? Palette.raised : Palette.mint.opacity(0.2 + Double(index - 4) * 0.22)).frame(width: 12, height: 8)
                    }
                    Text("Pozitif")
                }
            }.font(.system(size: 9)).foregroundStyle(Palette.muted)
        }
        .animation(animate ? .spring(response: 0.24, dampingFraction: 0.82) : nil, value: hoveredCellKey)
        .onAppear {
            if precomputedBuckets == nil {
                localBuckets = AnalyticsEngine.heatmapBuckets(trades, calendar: calendar)
                localSignature = inputSignature
            }
        }
        .onChange(of: inputSignature) { _, nextSig in
            if precomputedBuckets == nil {
                localBuckets = AnalyticsEngine.heatmapBuckets(trades, calendar: calendar)
                localSignature = nextSig
            }
        }
    }
}

private struct HeatmapCell: View {
    let performance: Performance?
    let isHovered: Bool
    let cellWidth: CGFloat
    let dayName: String
    let timeLabel: String
    let onHover: (Bool) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.edgeAnimationsEnabled) private var animationsEnabled

    private var averageR: Double? { performance?.averageR }

    private var cellText: String {
        averageR.map { Format.number($0, digits: 1) } ?? (performance == nil ? "·" : "—")
    }

    private var cellColor: Color {
        averageR.map(Palette.outcome) ?? Palette.muted.opacity(performance == nil ? 0.25 : 0.8)
    }

    private var cellBackground: Color {
        averageR.map { Palette.outcome($0).opacity(min(0.35, 0.09 + abs($0) * 0.08)) } ?? Palette.canvas.opacity(0.33)
    }

    private var cellBorder: Color {
        isHovered ? Palette.mint : (averageR.map { Palette.outcome($0).opacity(0.22) } ?? Palette.muted.opacity(0.055))
    }

    var body: some View {
        let shouldAnimate = animationsEnabled && !reduceMotion
        VStack(spacing: 4) {
            Text(cellText)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
            if let performance {
                Text("n=\(performance.count)").font(.system(size: 8)).opacity(0.75)
            }
        }
        .foregroundStyle(cellColor)
        .frame(width: cellWidth, height: 46)
        .background(cellBackground, in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(cellBorder, lineWidth: isHovered ? 1.5 : 1))
        .scaleEffect(shouldAnimate && isHovered ? 1.09 : 1.0)
        .zIndex(isHovered ? 10 : 1)
        .onHover(perform: onHover)
        .animation(shouldAnimate ? .spring(response: 0.2, dampingFraction: 0.72) : nil, value: isHovered)
        .help("\(dayName) · \(timeLabel) · n = \(performance?.count ?? 0) · \(Format.r(averageR))")
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(dayName), \(timeLabel), \(performance?.count ?? 0) işlem, \(Format.r(averageR))")
    }
}

// MARK: - Descriptive Historical R-Multiple Distribution Chart

struct RDistributionChart: View {
    var report: HistoricalAnalyticsEngine.HistoricalRDistribution
    var currency: String
    var height: CGFloat = 225

    @State private var hoveredBinID: Int?

    private func binColor(_ bin: HistoricalAnalyticsEngine.RDistributionBin) -> Color {
        if bin.isBreakeven { return Palette.cyan }
        return bin.isPositive ? Palette.mint : Palette.red
    }

    var body: some View {
        let maxCount = max(1, report.bins.map(\.count).max() ?? 1)
        let hovered = hoveredBinID.flatMap { id in report.bins.first { $0.id == id } }

        VStack(alignment: .leading, spacing: 10) {
            Chart {
                ForEach(report.bins) { bin in
                    let col = binColor(bin)
                    let focused = hoveredBinID == bin.id
                    let dimmed = hoveredBinID != nil && !focused
                    BarMark(
                        x: .value("Range", bin.label),
                        y: .value("Trades", bin.count)
                    )
                    .foregroundStyle(col.opacity(focused ? 1.0 : dimmed ? 0.30 : 0.84))
                    .cornerRadius(5)
                    .annotation(position: .top, spacing: 4) {
                        if bin.count > 0 {
                            Text("\(bin.count)")
                                .font(.system(size: 9.5, weight: focused ? .bold : .semibold, design: .monospaced))
                                .foregroundStyle(focused ? col : Palette.muted)
                        }
                    }
                }
            }
            .chartYScale(domain: 0...(Double(maxCount) * 1.22))
            .chartPlotStyle { plot in
                plot.background(Color.clear).clipped()
            }
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { val in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [2, 4])).foregroundStyle(Palette.muted.opacity(0.14))
                    AxisValueLabel {
                        if let n = val.as(Int.self) {
                            Text("\(n)").font(.system(size: 9.5, design: .monospaced)).foregroundStyle(Palette.muted)
                        }
                    }
                }
            }
            .chartXAxis {
                AxisMarks { val in
                    AxisValueLabel {
                        if let label = val.as(String.self) {
                            Text(label)
                                .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                                .foregroundStyle(Palette.muted)
                        }
                    }
                }
            }
            .chartOverlay { proxy in
                GeometryReader { geo in
                    Color.clear.contentShape(Rectangle()).onContinuousHover { phase in
                        switch phase {
                        case .active(let loc):
                            guard let plotFrame = proxy.plotFrame else { return }
                            let frame = geo[plotFrame]
                            guard frame.contains(loc) else {
                                if hoveredBinID != nil { hoveredBinID = nil }
                                return
                            }
                            if let label = proxy.value(atX: loc.x - frame.minX, as: String.self),
                               let hit = report.bins.first(where: { $0.label == label }),
                               hit.id != hoveredBinID {
                                hoveredBinID = hit.id
                            }
                        case .ended:
                            if hoveredBinID != nil { hoveredBinID = nil }
                        }
                    }
                }
            }
            .frame(height: height)

            HStack(spacing: 12) {
                if let bin = hovered {
                    let col = binColor(bin)
                    LivePulseDot(color: col, size: 5.5)
                    Text("\(L10n.tr("Aralık", en: "Bucket")) \(bin.label)").fontWeight(.bold).foregroundStyle(Palette.ink)
                    Spacer(minLength: 4)
                    Text("n=\(bin.count) (\(Format.number(bin.percentage, digits: 1))%)").foregroundStyle(Palette.muted)
                    Text("\(L10n.tr("Ort.", en: "Avg")) \(Format.r(bin.avgR))").foregroundStyle(col).fontWeight(.semibold)
                    Text(Format.money(bin.totalPnL, currency: currency)).foregroundStyle(Palette.outcome(bin.totalPnL)).fontWeight(.bold)
                } else {
                    Text("\(L10n.tr("Ort.", en: "Mean")) \(Format.r(report.meanR)) · \(L10n.tr("Medyan", en: "Median")) \(Format.r(report.medianR))").foregroundStyle(Palette.ink)
                    Spacer(minLength: 4)
                    if let skew = report.skewness {
                        Text("\(L10n.tr("Çarpıklık", en: "Skew")): \(Format.number(skew, digits: 2))")
                            .foregroundStyle(Palette.muted)
                    }
                    Text("P5 \(Format.r(report.empiricalP05R)) · P95 \(Format.r(report.empiricalP95R))")
                        .foregroundStyle(Palette.muted)
                }
            }
            .font(.system(size: 10, design: .monospaced))
            .padding(.horizontal, 11).padding(.vertical, 7)
            .background(Palette.field.opacity(0.85), in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Palette.line.opacity(0.7), lineWidth: 0.9))
        }
    }
}

// MARK: - Multi-Strategy Normalized Historical Cumulative PnL / R Overlay Chart

struct StrategyComparisonCurveChart: View {
    var strategies: [HistoricalAnalyticsEngine.HistoricalStrategyMetrics]
    var useR: Bool = false
    var currency: String
    var height: CGFloat = 250

    var body: some View {
        let allPoints = strategies.flatMap(\.normalizedCurve)
        Chart {
            RuleMark(y: .value("Zero", 0))
                .foregroundStyle(Palette.line)
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 4]))

            ForEach(allPoints) { pt in
                LineMark(
                    x: .value("Progress", pt.progressPct),
                    y: .value("Value", useR ? pt.cumulativeR : pt.cumulativePnL),
                    series: .value("Strategy", pt.strategyName)
                )
                .foregroundStyle(by: .value("Strategy", pt.strategyName))
                .lineStyle(StrokeStyle(lineWidth: 2.0, lineCap: .round, lineJoin: .round))
                .interpolationMethod(.linear)
            }
        }
        .chartXScale(domain: 0...100)
        .chartXAxis {
            AxisMarks(values: [0, 25, 50, 75, 100]) { val in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.4)).foregroundStyle(Palette.muted.opacity(0.10))
                AxisValueLabel {
                    if let p = val.as(Double.self) {
                        Text("\(Int(p))%")
                            .font(.system(size: 9.5, design: .monospaced))
                            .foregroundStyle(Palette.muted)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 5)) { val in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [2, 4])).foregroundStyle(Palette.muted.opacity(0.15))
                AxisValueLabel {
                    if let d = val.as(Double.self) {
                        Text(useR ? Format.r(d) : Format.money(d, currency: currency))
                            .font(.system(size: 9.5, design: .monospaced))
                            .foregroundStyle(Palette.muted)
                    }
                }
            }
        }
        .chartLegend(position: .bottom, alignment: .leading)
        .frame(height: height)
    }
}

// MARK: - Strategy Outcome Histogram Chart

struct StrategyOutcomeHistogramChart: View {
    var buckets: [HistoricalAnalyticsEngine.OutcomeHistogramBucket]
    var height: CGFloat = 210

    var body: some View {
        Chart {
            ForEach(buckets) { b in
                BarMark(
                    x: .value("Strategy", b.strategyName),
                    y: .value("Share", b.percentage)
                )
                .foregroundStyle(by: .value("Outcome", b.category))
                .position(by: .value("Outcome", b.category))
                .cornerRadius(4)
            }
        }
        .chartYScale(domain: 0...100)
        .chartYAxis {
            AxisMarks(position: .leading, values: [0, 25, 50, 75, 100]) { val in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [2, 4])).foregroundStyle(Palette.muted.opacity(0.15))
                AxisValueLabel {
                    if let d = val.as(Double.self) {
                        Text("\(Int(d))%")
                            .font(.system(size: 9.5, design: .monospaced))
                            .foregroundStyle(Palette.muted)
                    }
                }
            }
        }
        .chartLegend(position: .bottom, alignment: .leading)
        .frame(height: height)
    }
}

// MARK: - Historical Return Distribution Chart (% of Starting Balance)

struct HistoricalReturnDistributionChart: View {
    var bins: [HistoricalAnalyticsEngine.ReturnBin]
    var height: CGFloat = 200

    var body: some View {
        let maxCount = max(1, bins.map(\.count).max() ?? 1)
        Chart {
            ForEach(bins) { bin in
                BarMark(
                    x: .value("Return", bin.label),
                    y: .value("Count", bin.count)
                )
                .foregroundStyle(bin.label == "0%" ? Palette.muted : (bin.isPositive ? Palette.positive : Palette.negative))
                .cornerRadius(4)
                .annotation(position: .top, spacing: 3) {
                    if bin.count > 0 {
                        Text("\(bin.count)")
                            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(Palette.muted)
                    }
                }
            }
        }
        .chartYScale(domain: 0...(Double(maxCount) * 1.22))
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { val in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [2, 4])).foregroundStyle(Palette.muted.opacity(0.15))
                AxisValueLabel {
                    if let n = val.as(Int.self) {
                        Text("\(n)").font(.system(size: 9.5, design: .monospaced)).foregroundStyle(Palette.muted)
                    }
                }
            }
        }
        .frame(height: height)
    }
}

// MARK: - Interactive Rolling Expectancy Chart

struct RollingExpectancyChart: View {
    var points: [WorkstationAnalytics.RollingPoint]
    var currency: String
    var height: CGFloat = 225

    @Environment(JournalStore.self) private var store
    @State private var selectedID: Int?

    private func nearest(to date: Date) -> WorkstationAnalytics.RollingPoint? {
        guard !points.isEmpty else { return nil }
        return points.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }
    }

    var body: some View {
        let selected = selectedID.flatMap { id in points.first { $0.id == id } }
        let focus = selected ?? points.last
        let accent = Palette.outcome(focus?.expectancy ?? 0)

        Chart {
            ForEach(points) { pt in
                LineMark(x: .value("Tarih", pt.date), y: .value("Beklenti", pt.expectancy), series: .value("Katman", "Core"))
                    .foregroundStyle(accent)
                    .lineStyle(StrokeStyle(lineWidth: 1.85, lineCap: .round, lineJoin: .round))
                    .interpolationMethod(.linear)
            }

            RuleMark(y: .value("Sıfır", 0))
                .foregroundStyle(Palette.line)
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 4]))

            if let focus {
                let focusColor = Palette.outcome(focus.expectancy)
                if selected != nil {
                    RuleMark(x: .value("Tarih", focus.date))
                        .foregroundStyle(Palette.muted.opacity(0.45))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                }

                PointMark(x: .value("Tarih", focus.date), y: .value("Beklenti", focus.expectancy))
                    .foregroundStyle(focusColor)
                    .symbolSize(selected == nil ? 30 : 48)
                    .annotation(position: .top, spacing: 10, overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))) {
                        if selected != nil {
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    Text(Format.money(focus.expectancy, currency: currency))
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .monospacedDigit()
                                        .foregroundStyle(focusColor)
                                    Text("· \(L10n.text("Compliance")) \(Format.percent(focus.compliance))")
                                        .font(EdgeType.axis)
                                        .monospacedDigit()
                                        .foregroundStyle(Palette.muted)
                                }
                                Text("\(Format.date(focus.date, calendar: store.preferences.calendar)) · n=\(focus.count)")
                                    .font(EdgeType.axis)
                                    .foregroundStyle(Palette.muted)
                            }
                            .padding(.horizontal, 10).padding(.vertical, 6)
                            .background(Palette.raised, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(Palette.line, lineWidth: 1))
                        }
                    }
            }
        }
        .chartPlotStyle { plot in
            plot.background(Palette.canvas.opacity(0.2))
        }
        .chartYAxis {
            AxisMarks(position: .leading) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [2, 4])).foregroundStyle(Palette.line)
                AxisValueLabel {
                    if let d = value.as(Double.self) {
                        Text(Format.money(d, currency: currency))
                            .font(.system(size: 9.5, design: .monospaced))
                            .foregroundStyle(Palette.muted)
                    }
                }
            }
        }
        .chartOverlay { proxy in
            GeometryReader { geo in
                Color.clear.contentShape(Rectangle()).onContinuousHover { phase in
                    switch phase {
                    case .active(let loc):
                        guard let plotFrame = proxy.plotFrame else { return }
                        let frame = geo[plotFrame]
                        guard frame.contains(loc) else {
                            if selectedID != nil { selectedID = nil }
                            return
                        }
                        if let hoveredDate = proxy.value(atX: loc.x - frame.minX, as: Date.self),
                           let hit = nearest(to: hoveredDate),
                           hit.id != selectedID {
                            selectedID = hit.id
                        }
                    case .ended:
                        if selectedID != nil { selectedID = nil }
                    }
                }
            }
        }
        .frame(height: height)
        .onChange(of: points.count) { _, _ in selectedID = nil }
    }
}

// MARK: - Interactive Monthly Discipline & Compliance Chart

struct MonthlyComplianceChart: View {
    var months: [MonthlyProcess]
    var calendar: Calendar
    var height: CGFloat = 215

    @Environment(JournalStore.self) private var store
    @State private var selectedMonthID: Date?

    private func nodeColor(_ pct: Double) -> Color {
        pct >= 80 ? Palette.mint : pct >= 50 ? Palette.amber : Palette.red
    }

    private func axisDates() -> [Date] {
        let step = max(1, Int(ceil(Double(months.count) / 6)))
        return months.enumerated().compactMap { idx, m in idx.isMultiple(of: step) || idx == months.count - 1 ? m.date : nil }
    }

    private func axisLabel(_ date: Date) -> String {
        var style = Date.FormatStyle().month(.abbreviated).year(.twoDigits)
        style.locale = L10n.activeLocale
        style.calendar = calendar
        style.timeZone = calendar.timeZone
        return date.formatted(style)
    }

    private func xDomain() -> ClosedRange<Date> {
        let first = months.first?.date ?? Date()
        let last = months.last?.date ?? Date()
        return first.addingTimeInterval(-14 * 86400)...last.addingTimeInterval(14 * 86400)
    }

    var body: some View {
        let domain = xDomain()
        let selected = selectedMonthID.flatMap { id in months.first { $0.id == id } }

        Chart {
            RectangleMark(
                xStart: .value("Start", domain.lowerBound),
                xEnd: .value("End", domain.upperBound),
                yStart: .value("HedefAlt", 80),
                yEnd: .value("HedefUst", 100)
            )
            .foregroundStyle(Palette.mint.opacity(0.055))

            RuleMark(y: .value("Hedef", 80))
                .foregroundStyle(Palette.mint.opacity(0.45))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                .annotation(position: .top, alignment: .leading, spacing: 2) {
                    Text("%80 DİSİPLİN HEDEFİ")
                        .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(Palette.mint.opacity(0.85))
                        .padding(.leading, 4)
                }

            ForEach(months) { month in
                LineMark(x: .value("Ay", month.date), y: .value("Plana uyum", month.performance.compliance), series: .value("Katman", "Core"))
                    .foregroundStyle(Palette.info)
                    .lineStyle(StrokeStyle(lineWidth: 1.85, lineCap: .round, lineJoin: .round))
                    .interpolationMethod(.linear)

                let isSel = selected?.id == month.id
                let col = nodeColor(month.performance.compliance)
                PointMark(x: .value("Ay", month.date), y: .value("Plana uyum", month.performance.compliance))
                    .foregroundStyle(col)
                    .symbolSize(isSel ? 64 : 38)
                    .accessibilityLabel(Format.month(month.date, calendar: calendar))
                    .accessibilityValue("\(Format.percent(month.performance.compliance)), \(month.performance.count) işlem")
            }

            if let selected {
                let col = nodeColor(selected.performance.compliance)
                RuleMark(x: .value("Seçili Ay", selected.date))
                    .foregroundStyle(Palette.muted.opacity(0.45))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                PointMark(x: .value("Ay", selected.date), y: .value("Plana uyum", selected.performance.compliance))
                    .foregroundStyle(col).symbolSize(52)
                    .annotation(position: .top, spacing: 10, overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))) {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(Format.month(selected.date, calendar: calendar))
                                    .font(EdgeType.label)
                                    .foregroundStyle(Palette.ink)
                                Text(Format.percent(selected.performance.compliance))
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(col)
                            }
                            HStack(spacing: 8) {
                                Text("n=\(selected.performance.count)").foregroundStyle(Palette.muted)
                                Text("R \(Format.r(selected.performance.averageR))").foregroundStyle(Palette.outcome(selected.performance.averageR ?? 0))
                                Text(Format.money(selected.performance.netPnL, currency: store.accountCurrency)).foregroundStyle(Palette.outcome(selected.performance.netPnL))
                            }
                            .font(EdgeType.axis)
                            .monospacedDigit()
                        }
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(Palette.raised, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(Palette.line, lineWidth: 1))
                    }
            }
        }
        .chartYScale(domain: 0...100, range: .plotDimension(padding: 10))
        .chartXScale(domain: domain)
        .chartYAxis {
            AxisMarks(position: .trailing, values: [0, 25, 50, 75, 100]) { axis in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [2, 4])).foregroundStyle(Palette.muted.opacity(0.16))
                AxisValueLabel {
                    if let number = axis.as(Double.self) {
                        Text(Format.percent(number))
                            .font(.system(size: 9.5, design: .monospaced))
                            .foregroundStyle(Palette.muted)
                    }
                }
            }
        }
        .chartXAxis {
            AxisMarks(values: axisDates()) { axis in
                AxisValueLabel {
                    if let date = axis.as(Date.self) {
                        Text(axisLabel(date))
                            .font(.system(size: 10))
                            .foregroundStyle(Palette.muted)
                    }
                }
            }
        }
        .chartPlotStyle { plot in
            plot.background(Palette.canvas.opacity(0.24))
        }
        .chartOverlay { proxy in
            GeometryReader { geo in
                Color.clear.contentShape(Rectangle()).onContinuousHover { phase in
                    switch phase {
                    case .active(let loc):
                        guard let plotFrame = proxy.plotFrame else { return }
                        let frame = geo[plotFrame]
                        guard frame.contains(loc) else {
                            if selectedMonthID != nil { selectedMonthID = nil }
                            return
                        }
                        if let hoveredDate = proxy.value(atX: loc.x - frame.minX, as: Date.self),
                           let hit = months.min(by: { abs($0.date.timeIntervalSince(hoveredDate)) < abs($1.date.timeIntervalSince(hoveredDate)) }),
                           hit.id != selectedMonthID {
                            selectedMonthID = hit.id
                        }
                    case .ended:
                        if selectedMonthID != nil { selectedMonthID = nil }
                    }
                }
            }
        }
        .frame(height: height)
        .accessibilityLabel("Aylık işlem planına uyum grafiği")
    }
}
