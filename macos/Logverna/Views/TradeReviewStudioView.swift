import SwiftUI
import AppKit
import UniformTypeIdentifiers

/// Manual Trade Review Studio — replaces AI Trade Autopsy with a structured retrospective review workflow.
/// Displays actual factual trade fields, retrospective visual timeline from timestamps & user screenshots,
/// a 6-question structured reflection form, manual self-assigned grade, and custom tags.
struct TradeReviewStudioView: View {
    @Environment(JournalStore.self) private var store
    @Environment(\.presentRootSheet) private var presentRootSheet
    var openTrade: (TradeRecord) -> Void

    enum StudioMode: String, CaseIterable, Identifiable {
        case trades = "Trade Review Studio"
        case periods = "Period Reviews"
        var id: String { rawValue }
        var label: String {
            switch self {
            case .trades: return L10n.tr("İşlem İnceleme Stüdyosu", en: "Trade Review Studio")
            case .periods: return L10n.tr("Dönem Değerlendirmeleri", en: "Period Reviews")
            }
        }
    }

    enum QueueFilter: String, CaseIterable, Identifiable {
        case all = "All"
        case unreviewed = "Unreviewed"
        case reviewed = "Reviewed"
        var id: String { rawValue }
        var label: String {
            switch self {
            case .all: return L10n.tr("Tümü", en: "All")
            case .unreviewed: return L10n.tr("İncelenmedi", en: "Unreviewed")
            case .reviewed: return L10n.tr("İncelendi", en: "Reviewed")
            }
        }
    }

    @State private var studioMode: StudioMode = .trades
    @State private var queueFilter: QueueFilter = .all
    @State private var searchText = ""
    @State private var selectedTradeID: UUID? = nil

    // Retrospective form state
    @State private var originalPlan = ""
    @State private var executionSummary = ""
    @State private var completedChecklistText = ""
    @State private var followedRulesText = ""
    @State private var observations = ""
    @State private var futureReferenceNote = ""
    @State private var selfGrade = ""
    @State private var tagsText = ""
    @State private var isCompleted = false
    @State private var statusBanner: String? = nil

    private var allTrades: [TradeRecord] {
        store.scopedTrades.sorted { $0.date > $1.date }
    }

    private func isTradeReviewed(_ t: TradeRecord) -> Bool {
        store.workspace.tradeReviews[t.id]?.isCompleted == true
    }

    private var filteredQueue: [TradeRecord] {
        allTrades.filter { t in
            switch queueFilter {
            case .all: break
            case .unreviewed: if isTradeReviewed(t) { return false }
            case .reviewed: if !isTradeReviewed(t) { return false }
            }
            let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            if q.isEmpty { return true }
            return TradeSearch.matches(t, query: q)
        }
    }

    private var selectedTrade: TradeRecord? {
        if let id = selectedTradeID, let match = allTrades.first(where: { $0.id == id }) {
            return match
        }
        return filteredQueue.first ?? allTrades.first
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                SegmentedTabs(options: StudioMode.allCases, selection: $studioMode, title: { $0.label })
                Spacer()
                let revCount = allTrades.filter(isTradeReviewed).count
                Text("\(L10n.tr("İncelenen", en: "Reviewed")): \(revCount) / \(allTrades.count)")
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(Palette.muted)
            }
            .padding(.horizontal, 28)
            .padding(.top, 14)
            .padding(.bottom, 8)

            if studioMode == .periods {
                ReviewsView()
            } else {
                tradeReviewBody
            }
        }
        .background(Palette.canvas)
        .onAppear {
            if selectedTradeID == nil, let first = allTrades.first {
                selectedTradeID = first.id
                loadForm(for: first)
            }
        }
    }

    @ViewBuilder
    private var tradeReviewBody: some View {
        if allTrades.isEmpty {
            ScrollView {
                Panel {
                    EmptyJournal(
                        title: L10n.tr("İncelenecek işlem yok", en: "No trades to review"),
                        subtitle: L10n.tr("İşlem kaydettikten sonra yapılandırılmış geriye dönük inceleme yapabilirsiniz.", en: "Record trades first to complete structured retrospective trade reviews.")
                    )
                }
                .pagePadding()
            }
        } else {
            HSplitView {
                queueSidebar
                    .frame(minWidth: 250, idealWidth: 280, maxWidth: 340)

                if let trade = selectedTrade {
                    reviewCanvas(for: trade)
                        .frame(minWidth: 520, maxWidth: .infinity)
                } else {
                    Text(L10n.tr("İncelemek için soldan bir işlem seçin.", en: "Select a trade from the list to begin reviewing."))
                        .foregroundStyle(Palette.muted)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
    }

    private var queueSidebar: some View {
        VStack(spacing: 10) {
            TextField(L10n.tr("İşlem ara…", en: "Search trades…"), text: $searchText)
                .textFieldStyle(EdgeTextFieldStyle())
                .padding(.horizontal, 12)
                .padding(.top, 10)

            SegmentedTabs(options: QueueFilter.allCases, selection: $queueFilter, title: { $0.label })
                .padding(.horizontal, 12)

            List(filteredQueue, selection: $selectedTradeID) { t in
                let reviewed = isTradeReviewed(t)
                Button {
                    selectedTradeID = t.id
                    loadForm(for: t)
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: reviewed ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 12))
                            .foregroundStyle(reviewed ? Palette.positive : Palette.muted)
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(verbatim: t.instrument).font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                                Text(t.direction).font(.system(size: 10.5)).foregroundStyle(t.direction == "Long" ? Palette.positive : Palette.negative)
                            }
                            Text("\(Format.date(t.date, calendar: store.preferences.calendar)) · \(t.setupName)")
                                .font(.system(size: 10.5))
                                .foregroundStyle(Palette.muted)
                                .lineLimit(1)
                        }
                        Spacer()
                        Text(Format.money(t.netPnL, currency: store.currency(for: t.id)))
                            .font(.system(size: 11.5, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(Palette.outcome(t.netPnL))
                    }
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .tag(t.id)
            }
            .listStyle(.sidebar)
        }
        .background(Palette.panel)
    }

    private func reviewCanvas(for t: TradeRecord) -> some View {
        let cal = store.preferences.calendar
        let cur = store.currency(for: t.id)
        let shots = (store.model(t.id)?.screenshots ?? []).compactMap { try? ScreenshotDraft($0) }
        let durStr: String = {
            guard let d = t.duration, d >= 0 else { return "—" }
            let mins = Int((d / 60.0).rounded())
            return mins >= 60 ? "\(mins / 60)h \(mins % 60)m" : "\(mins)m"
        }()

        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            Text(verbatim: t.instrument).font(.system(size: 22, weight: .bold, design: .monospaced))
                            Badge(text: t.direction, color: t.direction == "Long" ? Palette.positive : Palette.negative)
                            Badge(text: t.setupName, color: Palette.info)
                            if isCompleted {
                                Badge(text: L10n.tr("İncelendi", en: "Reviewed"), color: Palette.positive)
                            }
                        }
                        Text("\(Format.date(t.date, calendar: cal, time: true)) → \(t.exitDate.map { Format.date($0, calendar: cal, time: true) } ?? L10n.tr("Çıkış kaydı yok", en: "No exit time")) · \(durStr)")
                            .font(EdgeType.caption)
                            .foregroundStyle(Palette.muted)
                    }
                    Spacer()
                    Button { openTrade(t) } label: {
                        Label(L10n.tr("Tam Kayıt", en: "Full Record"), systemImage: "doc.text")
                    }
                    .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))

                    Button { saveReview(for: t) } label: {
                        Label(L10n.tr("İncelemeyi Kaydet", en: "Save Review"), systemImage: "checkmark")
                    }
                    .buttonStyle(EdgeButtonStyle(compact: true))
                }

                if let banner = statusBanner {
                    Text(banner).font(EdgeType.caption).foregroundStyle(Palette.positive)
                }

                // Factual Execution Facts Grid
                Panel(title: L10n.tr("Kayıtlı İşlem Verileri", en: "Recorded Trade Facts")) {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 135), spacing: 10)], spacing: 10) {
                        factCell(L10n.tr("Giriş Fiyatı", en: "Entry Price"), t.entryPrice.map { Format.number($0) } ?? "—")
                        factCell(L10n.tr("Çıkış Fiyatı", en: "Exit Price"), t.exitPrice.map { Format.number($0) } ?? "—")
                        factCell(L10n.tr("Miktar", en: "Quantity"), t.positionSize.map { Format.number($0) } ?? "—")
                        factCell(L10n.tr("Net K/Z", en: "Recorded PnL"), Format.money(t.netPnL, currency: cur), color: Palette.outcome(t.netPnL))
                        factCell(L10n.tr("Komisyon", en: "Commission"), Format.money(t.fees, currency: cur))
                        factCell(L10n.tr("Kayıtlı Risk", en: "Recorded Risk"), t.riskDollars.map { Format.money($0, currency: cur) } ?? "—")
                        factCell(L10n.tr("Gerçekleşen R", en: "Realized R"), Format.r(t.rMultiple), color: Palette.outcome(t.rMultiple ?? 0))
                        factCell(L10n.tr("Tutma Süresi", en: "Holding Duration"), durStr)
                    }
                    if !t.confirmations.isEmpty || !t.brokenRules.isEmpty {
                        HStack(spacing: 16) {
                            if !t.confirmations.isEmpty {
                                Text("\(L10n.tr("Teyitler", en: "Confirmations")): \(t.confirmations.joined(separator: ", "))")
                                    .font(EdgeType.caption).foregroundStyle(Palette.muted)
                            }
                            if !t.brokenRules.isEmpty {
                                Text("\(L10n.tr("Hatalar", en: "Mistakes")): \(t.brokenRules.map(L10n.text).joined(separator: ", "))")
                                    .font(EdgeType.caption).foregroundStyle(Palette.warning)
                            }
                        }
                        .padding(.top, 6)
                    }
                }

                // Retrospective Visual Timeline (Actual Timestamps & User Screenshots Only — Never Fabricated Market Data)
                Panel(
                    title: L10n.tr("Geriye Dönük Görsel Zaman Çizelgesi", en: "Retrospective Visual Timeline"),
                    subtitle: L10n.tr("Yalnızca gerçek işlem zaman damgaları ve sizin eklediğiniz ekran görüntüleri kullanılır.", en: "Built strictly from your recorded trade timestamps and user-attached screenshots.")
                ) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 12) {
                            timelineStep(L10n.tr("Giriş", en: "Entry"), Format.date(t.date, calendar: cal, time: true), t.entryPrice.map { Format.number($0) } ?? "—")
                            Image(systemName: "arrow.right").foregroundStyle(Palette.muted)
                            timelineStep(L10n.tr("Süre", en: "Duration"), durStr, t.session)
                            Image(systemName: "arrow.right").foregroundStyle(Palette.muted)
                            timelineStep(L10n.tr("Çıkış", en: "Exit"), t.exitDate.map { Format.date($0, calendar: cal, time: true) } ?? "—", t.exitPrice.map { Format.number($0) } ?? "—")
                            Spacer()
                            Button { attachScreenshot(to: t, category: "Before Entry") } label: {
                                Label(L10n.tr("İşlem Öncesi Görsel", en: "Before Screenshot"), systemImage: "photo.badge.plus")
                            }
                            .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                            Button { attachScreenshot(to: t, category: "Post Trade Review") } label: {
                                Label(L10n.tr("İşlem Sonrası Görsel", en: "After Screenshot"), systemImage: "photo.badge.plus")
                            }
                            .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                        }

                        if shots.isEmpty {
                            Text(L10n.tr("Bu işlem için henüz ekran görüntüsü eklenmedi.", en: "No screenshots attached to this trade yet."))
                                .font(EdgeType.caption).foregroundStyle(Palette.muted)
                        } else {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 12) {
                                    ForEach(shots) { shot in
                                        Button {
                                            presentRootSheet?(.screenshotViewer(ScreenshotViewerRoute(shot: shot, onSave: { _ in })))
                                        } label: {
                                            VStack(alignment: .leading, spacing: 4) {
                                                ScreenshotThumbnail(data: shot.thumbnailData, cacheKey: "rev-\(shot.id.uuidString)")
                                                    .frame(width: 190, height: 118)
                                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                                Text("\(shot.category) · \(shot.name)")
                                                    .font(.system(size: 10.5))
                                                    .foregroundStyle(Palette.muted)
                                                    .lineLimit(1)
                                            }
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                    }
                }

                // Structured 6-Question Retrospective Review Form
                Panel(
                    title: L10n.tr("Yapılandırılmış Geriye Dönük İnceleme Formu", en: "Structured Retrospective Review Form"),
                    subtitle: L10n.tr("Kendi manuel gözlemleriniz ve öz değerlendirmeniz — otomatik tahmin skoru atanmaz.", en: "Your manual observations and self-evaluation — no predictive scores are assigned automatically.")
                ) {
                    VStack(alignment: .leading, spacing: 14) {
                        reviewField(L10n.tr("1. Başlangıç planım neydi?", en: "1. What was my original plan?"), text: $originalPlan)
                        reviewField(L10n.tr("2. Uygulama sırasında ne oldu?", en: "2. What happened during execution?"), text: $executionSummary)
                        reviewField(L10n.tr("3. Hangi kontrol listesi maddeleri tamamlandı?", en: "3. Which checklist items were completed?"), text: $completedChecklistText)
                        reviewField(L10n.tr("4. Hangi kişisel kurallara uyuldu?", en: "4. Which personal rules were followed?"), text: $followedRulesText)
                        reviewField(L10n.tr("5. Ne gözlemledim?", en: "5. What did I observe?"), text: $observations)
                        reviewField(L10n.tr("6. Gelecekte referans için ne belgelemek isterim?", en: "6. What would I like to document for future reference?"), text: $futureReferenceNote)

                        HStack(spacing: 18) {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(L10n.tr("Kendi Verdiğim Not (Self Grade)", en: "Self-Assigned Review Grade"))
                                    .font(EdgeType.label).foregroundStyle(Palette.muted)
                                HStack(spacing: 6) {
                                    ForEach(["A+", "A", "B", "C", "D", "F"], id: \.self) { g in
                                        Button(g) { selfGrade = (selfGrade == g ? "" : g) }
                                            .buttonStyle(EdgeButtonStyle(prominent: selfGrade == g, compact: true))
                                    }
                                }
                            }
                            VStack(alignment: .leading, spacing: 5) {
                                Text(L10n.tr("Özel Etiketler (virgülle ayırın)", en: "Custom Tags (comma-separated)"))
                                    .font(EdgeType.label).foregroundStyle(Palette.muted)
                                TextField("e.g. A+ Execution, Patience, NY Open", text: $tagsText)
                                    .textFieldStyle(EdgeTextFieldStyle())
                            }
                        }

                        HStack {
                            Toggle(L10n.tr("Bu işlemin incelemesini tamamlandı olarak işaretle", en: "Mark this trade review as completed"), isOn: $isCompleted)
                                .toggleStyle(.checkbox)
                            Spacer()
                            Button { saveReview(for: t) } label: {
                                Label(L10n.tr("Kaydet", en: "Save Review"), systemImage: "checkmark")
                            }
                            .buttonStyle(EdgeButtonStyle())
                        }
                    }
                }
            }
            .padding(24)
        }
    }

    private func factCell(_ label: String, _ value: String, color: Color = Palette.ink) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).font(.system(size: 10, weight: .semibold)).foregroundStyle(Palette.muted)
            Text(verbatim: value).font(.system(size: 13.5, weight: .semibold)).monospacedDigit().foregroundStyle(color)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.field.opacity(0.45), in: RoundedRectangle(cornerRadius: 7))
    }

    private func timelineStep(_ title: String, _ main: String, _ sub: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 10, weight: .semibold)).foregroundStyle(Palette.muted)
            Text(main).font(.system(size: 12, weight: .medium)).monospacedDigit()
            Text(sub).font(.system(size: 10.5, design: .monospaced)).foregroundStyle(Palette.tertiary)
        }
        .padding(9)
        .background(Palette.field.opacity(0.45), in: RoundedRectangle(cornerRadius: 7))
    }

    private func reviewField(_ title: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(EdgeType.label).foregroundStyle(Palette.ink)
            TextEditor(text: text)
                .font(.system(size: 12.5))
                .frame(height: 64)
                .scrollContentBackground(.hidden)
                .padding(8)
                .background(Palette.field.opacity(0.6), in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Palette.line, lineWidth: 1))
        }
    }

    private func loadForm(for t: TradeRecord) {
        statusBanner = nil
        if let rev = store.workspace.tradeReviews[t.id] {
            originalPlan = rev.originalPlan.isEmpty ? t.notes.thesis : rev.originalPlan
            executionSummary = rev.executionSummary.isEmpty ? t.notes.entry : rev.executionSummary
            completedChecklistText = rev.completedChecklistItems.joined(separator: ", ")
            followedRulesText = rev.followedRules.joined(separator: ", ")
            observations = rev.observations
            futureReferenceNote = rev.futureReferenceNote.isEmpty ? t.notes.lesson : rev.futureReferenceNote
            selfGrade = rev.selfGrade.isEmpty ? t.grade : rev.selfGrade
            tagsText = (rev.customTags.isEmpty ? t.tags : rev.customTags).joined(separator: ", ")
            isCompleted = rev.isCompleted
        } else {
            originalPlan = t.notes.thesis
            executionSummary = t.notes.entry
            completedChecklistText = ""
            followedRulesText = ""
            observations = t.notes.correct
            futureReferenceNote = t.notes.lesson
            selfGrade = t.grade
            tagsText = t.tags.joined(separator: ", ")
            isCompleted = false
        }
    }

    private func saveReview(for t: TradeRecord) {
        let checklistItems = completedChecklistText.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        let rules = followedRulesText.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        let tags = tagsText.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        let review = TradeRetrospectiveReview(
            tradeID: t.id,
            originalPlan: originalPlan,
            executionSummary: executionSummary,
            completedChecklistItems: checklistItems,
            followedRules: rules,
            observations: observations,
            futureReferenceNote: futureReferenceNote,
            selfGrade: selfGrade,
            customTags: tags,
            reviewedAt: Date(),
            isCompleted: isCompleted
        )
        do {
            try store.saveTradeReview(review, updateTradeGrade: selfGrade, updateTradeTags: tags)
            statusBanner = L10n.tr("İnceleme yerel olarak kaydedildi.", en: "Review saved locally.")
        } catch {
            store.report(error)
        }
    }

    private func attachScreenshot(to t: TradeRecord, category: String) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let newShot = try ScreenshotService.load(url, category: category)
            let existing = (store.model(t.id)?.screenshots ?? []).compactMap { try? ScreenshotDraft($0) }
            try store.save(t, screenshots: existing + [newShot])
            statusBanner = L10n.tr("Ekran görüntüsü eklendi: \(newShot.name)", en: "Screenshot attached: \(newShot.name)")
        } catch {
            store.report(error)
        }
    }
}
