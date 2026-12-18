import SwiftUI

/// User-controlled Daily Trading Planner, Reusable Plan Templates, Checklist Templates,
/// Deterministic Process & Discipline Tracker, and Behavior & Reflection Journal.
/// Zero AI generation, zero auto-populated financial risk percentages or trade direction suggestions.
struct PlanningView: View {
    @Environment(JournalStore.self) private var store
    @Environment(\.presentRootSheet) private var presentRootSheet

    @State private var selectedDate = Date()
    @State private var activeTab = "Daily Plan"
    @State private var currentPlan = DailyPlan(accountID: TradingAccount.legacyID)
    @State private var newChecklistItem = ""
    @State private var newTemplateName = ""
    @State private var saveMessage: String?

    // Process Tracker custom rule state
    @State private var newProcessRuleTitle = ""

    // Reflection Journal form state
    @State private var reflEmotion = "Calm"
    @State private var reflFocus = 7
    @State private var reflStress = 3
    @State private var reflConfidence = 7
    @State private var reflTrackSleep = false
    @State private var reflSleep = 7
    @State private var reflNotes = ""
    @State private var reflObservations = ""
    @State private var reflMistakesText = ""

    init(initialTab: String = "Daily Plan") {
        _activeTab = State(initialValue: initialTab)
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) {
                headerView

                SegmentedTabs(
                    options: ["Daily Plan", "Process Tracker", "Reflections", "Checklist Templates"],
                    selection: $activeTab,
                    title: { tabLabel($0) }
                )

                switch activeTab {
                case "Daily Plan":
                    dailyPlanSection
                case "Process Tracker":
                    processTrackerSection
                case "Reflections":
                    reflectionsSection
                case "Checklist Templates":
                    checklistTemplatesSection
                default:
                    EmptyView()
                }

                Text(AppAttribution.scopeNotice)
                    .font(.caption)
                    .foregroundStyle(Palette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .pagePadding()
        }
        .background(Palette.canvas)
        .onAppear(perform: loadPlan)
        .onChange(of: selectedDate) { _, _ in loadPlan() }
        .onChange(of: store.selectedAccount.id) { _, _ in loadPlan() }
    }

    private func tabLabel(_ key: String) -> String {
        switch key {
        case "Daily Plan": return L10n.tr("Günlük Planlayıcı", en: "Daily Planner")
        case "Process Tracker": return L10n.tr("Süreç ve Disiplin Takibi", en: "Process Tracker")
        case "Reflections": return L10n.tr("Davranış ve Yansıma", en: "Behavior & Reflection")
        case "Checklist Templates": return L10n.tr("Kontrol Şablonları", en: "Checklist Templates")
        default: return key
        }
    }

    // MARK: - Header

    private var headerView: some View {
        HStack(alignment: .top) {
            PageHeader(
                title: L10n.tr("Günlük İşlem Planlayıcı", en: "Daily Trading Planner"),
                subtitle: L10n.tr(
                    "Tamamen kullanıcı kontrollü günlük hazırlık, kişisel kontrol listeleri, süreç takibi ve yansıma günlüğü.",
                    en: "Fully user-controlled daily preparation, personal checklists, process tracking, and reflection journal."
                )
            )
            Spacer()
            if activeTab == "Daily Plan" {
                HStack(spacing: 8) {
                    Button {
                        copyPreviousManualPlan()
                    } label: {
                        Label(L10n.tr("Önceki Planı Kopyala", en: "Copy Previous Plan"), systemImage: "doc.on.doc")
                    }
                    .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))

                    Button {
                        savePlan()
                    } label: {
                        Label(L10n.tr("Planı Kaydet", en: "Save Plan"), systemImage: "checkmark")
                    }
                    .buttonStyle(EdgeButtonStyle(compact: true))
                }
            }
        }
    }

    // MARK: - 1. User-Controlled Daily Planner (Zero AI Suggestions)

    private var dailyPlanSection: some View {
        let acct = store.selectedAccount
        let rules = acct.rules
        let completedCount = currentPlan.checklistItems.filter { currentPlan.checklistCompleted[$0] == true }.count

        return VStack(alignment: .leading, spacing: 18) {
            // Read-only Account Rules Reference Banner (User-Configured Values Only)
            Panel(
                title: L10n.tr("Kayıtlı Hesap Kuralları (Referans)", en: "Configured Account Limits (Reference Only)"),
                subtitle: L10n.tr("Hesap ayarlarınızda sizin tanımladığınız kurallar — uygulama otomatik risk veya yön önermez.", en: "User-defined rules from your account settings — Journivex never suggests risk percentages, instruments, or direction.")
            ) {
                HStack(spacing: 20) {
                    refChip(L10n.tr("Hesap", en: "Account"), acct.displayName)
                    refChip(L10n.tr("Günlük Kayıp Limiti", en: "Daily Loss Limit"), rules.dailyLoss.map { Format.money($0, currency: acct.currency) } ?? "—")
                    refChip(L10n.tr("Maks. Kayıp Limiti", en: "Max Loss Limit"), rules.maximumLoss.map { Format.money($0, currency: acct.currency) } ?? "—")
                    refChip(L10n.tr("İşlem Başı Risk Limiti", en: "Per-Trade Limit"), rules.riskPerTrade.map { Format.money($0, currency: acct.currency) } ?? "—")
                    refChip(L10n.tr("Günlük İşlem Sınırı", en: "Daily Trade Limit"), rules.dailyTradeCount.map(String.init) ?? "—")
                    Spacer()
                }
            }

            // Date + Account + Reusable Template Controls
            HStack(spacing: 12) {
                DatePicker(L10n.tr("Tarih", en: "Date"), selection: $selectedDate, displayedComponents: .date)
                    .datePickerStyle(.field)
                    .frame(maxWidth: 195)
                AccountPicker()

                if !store.workspace.planTemplates.isEmpty {
                    Menu {
                        ForEach(store.workspace.planTemplates) { tpl in
                            Button(tpl.name) { applyPlanTemplate(tpl) }
                        }
                    } label: {
                        Label(L10n.tr("Şablon Uygula", en: "Apply Template"), systemImage: "doc.badge.plus")
                    }
                }

                Spacer()

                if let msg = saveMessage {
                    Text(msg).font(.caption).foregroundStyle(Palette.positive)
                }
            }
            .padding(12)
            .background(Palette.panel, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Palette.line, lineWidth: 1))

            // Main 2-column User-Controlled Planner Form
            HStack(alignment: .top, spacing: 18) {
                VStack(spacing: 16) {
                    plannerEditor(L10n.tr("Kişisel Günlük Hedefler", en: "Personal Daily Objectives"), text: $currentPlan.objectives, height: 84)
                    plannerEditor(L10n.tr("Kişisel İşlem Kurallarım", en: "Personal Trading Rules"), text: $currentPlan.tradingRules, height: 84)
                    plannerTextField(L10n.tr("İzleyeceğim Enstrümanlar", en: "Instruments I Intend to Observe"), placeholder: L10n.tr("örn. NQ, ES, XAUUSD", en: "e.g. NQ, ES, XAUUSD"), text: $currentPlan.instruments)
                    plannerTextField(L10n.tr("Seans Programım", en: "My Session Schedule"), placeholder: "e.g. London 02:00–05:00, NY AM 09:30–11:00", text: $currentPlan.sessionSchedule)
                    plannerEditor(L10n.tr("Kişisel Notlar ve Gözlemler", en: "Personal Notes & Market Observations"), text: $currentPlan.scenarios, height: 96)
                }

                VStack(spacing: 16) {
                    plannerEditor(L10n.tr("Kişisel Strateji Odağım", en: "Personal Strategy Focus"), text: $currentPlan.focus, height: 84)
                    plannerEditor(L10n.tr("Kişisel Risk Limitlerim", en: "My Personal Risk Limits"), text: $currentPlan.limits, height: 84)
                    plannerTextField(L10n.tr("Planlanan Molalar", en: "Planned Breaks"), placeholder: L10n.tr("örn. 11:30–13:00 ekran molası", en: "e.g. 11:30–13:00 step away from charts"), text: $currentPlan.plannedBreaks)
                    plannerEditor(L10n.tr("Gün Sonu Yansıması", en: "End-of-Day Reflection"), text: $currentPlan.endOfDayReflection, height: 96)
                }
            }

            // Personal Strategy Checklist with Completion Tracking
            Panel(
                title: L10n.tr("Kişisel Günlük Kontrol Listesi", en: "Personal Daily Checklist"),
                subtitle: currentPlan.checklistItems.isEmpty
                    ? L10n.tr("Kendi kontrol maddelerinizi ekleyin.", en: "Add your own personal checklist items.")
                    : L10n.tr("Tamamlanan: \(completedCount) / \(currentPlan.checklistItems.count)", en: "Completed: \(completedCount) of \(currentPlan.checklistItems.count)")
            ) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        TextField(L10n.tr("Yeni kontrol maddesi ekle…", en: "Add a checklist item…"), text: $newChecklistItem)
                            .textFieldStyle(EdgeTextFieldStyle())
                            .onSubmit(addDailyChecklistItem)
                        Button(L10n.tr("Ekle", en: "Add"), action: addDailyChecklistItem)
                            .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                            .disabled(newChecklistItem.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }

                    ForEach(currentPlan.checklistItems, id: \.self) { item in
                        HStack(spacing: 8) {
                            Toggle(isOn: Binding(
                                get: { currentPlan.checklistCompleted[item] ?? false },
                                set: { currentPlan.checklistCompleted[item] = $0 }
                            )) {
                                Text(item).font(.system(size: 12.5))
                            }
                            .toggleStyle(.checkbox)
                            Spacer()
                            Button {
                                currentPlan.checklistItems.removeAll { $0 == item }
                                currentPlan.checklistCompleted[item] = nil
                            } label: {
                                Image(systemName: "trash").font(.caption).foregroundStyle(Palette.muted)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            // Save Current Plan as Reusable Template
            Panel(title: L10n.tr("Yeniden Kullanılabilir Plan Şablonları", en: "Reusable Planning Templates")) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        TextField(L10n.tr("Mevcut planı şablon olarak kaydet (ad)…", en: "Save current plan as template (name)…"), text: $newTemplateName)
                            .textFieldStyle(EdgeTextFieldStyle())
                        Button(L10n.tr("Şablon Kaydet", en: "Save Template")) {
                            saveAsPlanTemplate()
                        }
                        .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                        .disabled(newTemplateName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }

                    if !store.workspace.planTemplates.isEmpty {
                        ForEach(store.workspace.planTemplates) { tpl in
                            HStack {
                                Text(tpl.name).font(.system(size: 12.5, weight: .medium))
                                Spacer()
                                Button(L10n.tr("Uygula", en: "Load")) { applyPlanTemplate(tpl) }
                                    .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                                Button(role: .destructive) {
                                    try? store.deletePlanTemplate(tpl.id)
                                } label: { Image(systemName: "trash").font(.caption) }
                                .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                            }
                            .padding(.horizontal, 10).padding(.vertical, 6)
                            .background(Palette.field.opacity(0.4), in: RoundedRectangle(cornerRadius: 7))
                        }
                    }
                }
            }
        }
    }

    // MARK: - 2. Deterministic Process & Discipline Tracker (Section 13)

    private var processTrackerSection: some View {
        let rep = store.scopedProcessReport
        let activeRules = store.workspace.processRules.isEmpty ? ProcessTrackerEngine.defaultRules : store.workspace.processRules

        return VStack(alignment: .leading, spacing: 18) {
            GlassRibbon {
                HStack(spacing: 0) {
                    TerminalMetric(
                        title: L10n.tr("Toplam Tamamlanma Oranı", en: "Overall Completion Rate"),
                        value: rep.totalChecksPossible > 0 ? Format.percent(rep.overallCompletionPercent) : "—",
                        color: Palette.ink,
                        subtitle: L10n.tr("Tamamlanan: \(rep.totalChecksCompleted) / \(rep.totalChecksPossible)", en: "Completed items: \(rep.totalChecksCompleted) of \(rep.totalChecksPossible)")
                    )
                    MetricStripDivider(height: 38)
                    TerminalMetric(
                        title: L10n.tr("Şeffaf Hesaplama Formülü", en: "Transparent Calculation Formula"),
                        value: rep.overallFormula,
                        color: Palette.info,
                        subtitle: L10n.tr("\(rep.totalTrades) kayıt × \(rep.activeRuleCount) kural", en: "\(rep.totalTrades) trades × \(rep.activeRuleCount) rules")
                    )
                }
            }

            Panel(
                title: L10n.tr("Kural Bazlı Tamamlanma Dökümü", en: "Per-Rule Completion Breakdown"),
                subtitle: L10n.tr("Tamamlanma oranları yalnızca kayıt alışkanlığını ölçer; işlem kalitesi tahmini, kâr olasılığı veya piyasa avantajı değildir.", en: "Completion percentages track factual journaling habits only; they are not trade quality predictions, profit probabilities, or market edge.")
            ) {
                VStack(spacing: 8) {
                    ForEach(rep.evaluations) { ev in
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(ev.title).font(.system(size: 12.5, weight: .medium))
                                Spacer()
                                Text(ev.formula)
                                    .font(.system(size: 11.5, design: .monospaced))
                                    .foregroundStyle(Palette.ink)
                            }
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(Palette.raised)
                                    Capsule().fill(Palette.info)
                                        .frame(width: max(4, geo.size.width * min(1, max(0, ev.completionPercent / 100.0))))
                                }
                            }
                            .frame(height: 5)
                        }
                        .padding(10)
                        .background(Palette.field.opacity(0.45), in: RoundedRectangle(cornerRadius: 8))
                    }
                }
            }

            Panel(
                title: L10n.tr("Kişisel Süreç Kurallarını Yönet", en: "Manage Personal Process Rules"),
                subtitle: L10n.tr("Kuralları açıp kapatabilir veya kendi özel süreç kuralınızı ekleyebilirsiniz.", en: "Toggle built-in rules or define your own custom process rules.")
            ) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        TextField(L10n.tr("Yeni özel kural (örn: Ekonomik takvimi kontrol ettim)", en: "New custom rule (e.g. Checked economic calendar)"), text: $newProcessRuleTitle)
                            .textFieldStyle(EdgeTextFieldStyle())
                            .onSubmit(addCustomProcessRule)
                        Button(L10n.tr("Kural Ekle", en: "Add Rule"), action: addCustomProcessRule)
                            .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                            .disabled(newProcessRuleTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }

                    ForEach(activeRules) { rule in
                        HStack {
                            Toggle(isOn: Binding(
                                get: { rule.enabled },
                                set: { toggleProcessRule(rule.id, enabled: $0) }
                            )) {
                                Text(ProcessTrackerEngine.localizedRuleTitle(rule)).font(.system(size: 12.5))
                            }
                            .toggleStyle(.checkbox)
                            Spacer()
                            if rule.kind == "custom" {
                                Button { deleteProcessRule(rule.id) } label: {
                                    Image(systemName: "trash").font(.caption).foregroundStyle(Palette.negative)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - 3. Behavior & Reflection Journal (Section 14 — Non-Diagnostic, Non-Causal)

    private var reflectionsSection: some View {
        let summary = store.scopedReflectionSummary

        return VStack(alignment: .leading, spacing: 18) {
            Panel(
                title: L10n.tr("Yeni Yansıma Kaydı", en: "New Personal Reflection Entry"),
                subtitle: L10n.tr("Kendi gözlemlerinizi kaydedin. Uygulama psikolojik tanı koymaz veya otomatik psikolojik tavsiye üretmez.", en: "Record your own observations. Journivex does not diagnose psychological conditions or generate automated psychological advice.")
            ) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 16) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(L10n.tr("Duygusal Durum", en: "Emotional State")).font(EdgeType.caption).foregroundStyle(Palette.muted)
                            Picker("", selection: $reflEmotion) {
                                ForEach(Catalog.emotions, id: \.self) { Text(L10n.text($0)).tag($0) }
                            }.labelsHidden().frame(width: 150)
                        }
                        stepperBox(L10n.tr("Odak (1–10)", en: "Focus (1–10)"), value: $reflFocus)
                        stepperBox(L10n.tr("Stres (1–10)", en: "Stress (1–10)"), value: $reflStress)
                        stepperBox(L10n.tr("Özgüven (1–10)", en: "Confidence (1–10)"), value: $reflConfidence)
                        Toggle(L10n.tr("Uyku", en: "Sleep"), isOn: $reflTrackSleep).toggleStyle(.checkbox)
                        if reflTrackSleep {
                            stepperBox(L10n.tr("Uyku (1–10)", en: "Sleep (1–10)"), value: $reflSleep)
                        }
                        Spacer()
                    }

                    HStack(spacing: 14) {
                        plannerEditor(L10n.tr("Notlar", en: "Notes"), text: $reflNotes, height: 64)
                        plannerEditor(L10n.tr("Gözlemler", en: "Observations"), text: $reflObservations, height: 64)
                    }

                    HStack(spacing: 12) {
                        TextField(L10n.tr("Kendi belirlediğim hatalar (virgülle ayırın)", en: "Self-identified mistakes (comma-separated)"), text: $reflMistakesText)
                            .textFieldStyle(EdgeTextFieldStyle())
                        Button { saveNewReflection() } label: {
                            Label(L10n.tr("Yansımayı Kaydet", en: "Save Reflection"), systemImage: "checkmark")
                        }
                        .buttonStyle(EdgeButtonStyle(compact: true))
                    }
                }
            }

            if summary.reflectionCount > 0 {
                Panel(
                    title: L10n.tr("Kayıtlı Yansıma Özeti", en: "Descriptive Summary of Your Reflections"),
                    subtitle: "n = \(summary.reflectionCount)"
                ) {
                    HStack(spacing: 20) {
                        refChip(L10n.tr("Ort. Odak", en: "Avg Focus"), summary.averageFocus.map { Format.number($0, digits: 1) + "/10" } ?? "—")
                        refChip(L10n.tr("Ort. Stres", en: "Avg Stress"), summary.averageStress.map { Format.number($0, digits: 1) + "/10" } ?? "—")
                        refChip(L10n.tr("Ort. Özgüven", en: "Avg Confidence"), summary.averageConfidence.map { Format.number($0, digits: 1) + "/10" } ?? "—")
                        refChip(L10n.tr("Ort. Uyku", en: "Avg Sleep"), summary.averageSleep.map { Format.number($0, digits: 1) + "/10" } ?? "—")
                        Spacer()
                    }
                }
            }

            if !summary.historicalEmotionAssociations.isEmpty {
                Panel(
                    title: L10n.tr("Tarihsel Duygu Etiketi İlişkileri (Nedensel Değildir)", en: "Historical Emotion Tag Associations (Non-Causal)"),
                    subtitle: L10n.tr("Geçmiş kayıtlarda görülen betimleyici istatistikler — duygusal durumların gelecekteki finansal sonuçları öngördüğü iddia edilmez.", en: "Descriptive historical statistics with sample sizes — emotional states are not claimed to predict financial outcomes.")
                ) {
                    VStack(spacing: 6) {
                        ForEach(summary.historicalEmotionAssociations.prefix(8)) { row in
                            HStack {
                                Text(L10n.text(row.emotion)).font(.system(size: 12, weight: .medium))
                                Spacer()
                                Text("n = \(row.tradeCount)").font(.system(size: 11, design: .monospaced)).foregroundStyle(Palette.muted).frame(width: 58, alignment: .trailing)
                                Text("WR \(Format.percent(row.winRate))").font(.system(size: 11, design: .monospaced)).foregroundStyle(Palette.muted).frame(width: 82, alignment: .trailing)
                                Text(Format.money(row.netPnL, currency: store.accountCurrency))
                                    .font(.system(size: 12, weight: .semibold)).monospacedDigit()
                                    .foregroundStyle(Palette.outcome(row.netPnL)).frame(width: 96, alignment: .trailing)
                            }
                            .padding(.horizontal, 10).padding(.vertical, 6)
                            .background(Palette.field.opacity(0.45), in: RoundedRectangle(cornerRadius: 7))
                        }
                    }
                }
            }

            if !store.workspace.reflections.isEmpty {
                Panel(title: L10n.tr("Geçmiş Yansıma Kayıtları", en: "Recorded Reflections")) {
                    VStack(spacing: 8) {
                        ForEach(store.workspace.reflections.prefix(15)) { item in
                            HStack(alignment: .top, spacing: 12) {
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 8) {
                                        Text(Format.date(item.date, calendar: store.preferences.calendar, time: true)).font(.system(size: 11, design: .monospaced)).foregroundStyle(Palette.muted)
                                        Badge(text: L10n.text(item.emotionalState), color: Palette.info)
                                        Text("F:\(item.focusLevel) · S:\(item.stressLevel) · C:\(item.confidenceLevel)").font(.system(size: 10.5, design: .monospaced)).foregroundStyle(Palette.muted)
                                        if let sl = item.sleepQuality {
                                            Text("Sleep:\(sl)").font(.system(size: 10.5, design: .monospaced)).foregroundStyle(Palette.muted)
                                        }
                                    }
                                    if !item.notes.isEmpty {
                                        Text(item.notes).font(.system(size: 12)).foregroundStyle(Palette.ink)
                                    }
                                    if !item.observations.isEmpty {
                                        Text(item.observations).font(.system(size: 11.5)).foregroundStyle(Palette.muted)
                                    }
                                }
                                Spacer()
                                Button { try? store.deleteReflection(item.id) } label: {
                                    Image(systemName: "trash").font(.caption).foregroundStyle(Palette.muted)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(10)
                            .background(Palette.field.opacity(0.45), in: RoundedRectangle(cornerRadius: 8))
                        }
                    }
                }
            }
        }
    }

    // MARK: - 4. Checklist Templates Section

    private var checklistTemplatesSection: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text(L10n.tr("Strateji Kontrol Şablonları", en: "Strategy Checklist Templates")).font(.headline)
                Spacer()
                Button(L10n.tr("Varsayılan Şablonları Ekle", en: "Add Default Templates")) { addDefaultTemplates() }
                    .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                Button(L10n.tr("Yeni Şablon Oluştur", en: "New Template")) {
                    presentRootSheet?(.newChecklistTemplate(UUID()))
                }
                .buttonStyle(EdgeButtonStyle(compact: true))
            }

            if store.workspace.templates.isEmpty {
                Panel {
                    EmptyJournal(
                        title: L10n.tr("Henüz kontrol listesi şablonu yok", en: "No checklist templates yet"),
                        subtitle: L10n.tr("Kendi işlem öncesi ve sonrası adımlarınızı standardize etmek için şablon oluşturun.", en: "Create personal pre-trade and post-trade checklists."),
                        actionTitle: L10n.tr("Varsayılanları Yükle", en: "Load Starter Templates"),
                        action: { addDefaultTemplates() }
                    )
                }
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 340), spacing: 16)], spacing: 16) {
                    ForEach(store.workspace.templates) { template in
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text(template.name).font(.headline)
                                Spacer()
                                Button {
                                    presentRootSheet?(.editChecklistTemplate(ChecklistTemplateRoute(template: template)))
                                } label: { Image(systemName: "pencil").font(.caption) }
                                .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                                Button(role: .destructive) {
                                    _ = Self.performDeleteTemplate(template, in: store)
                                } label: { Image(systemName: "trash").font(.caption) }
                                .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                            }
                            Divider()
                            ForEach(template.items) { item in
                                HStack(spacing: 8) {
                                    Image(systemName: item.phase == "Öncesi" ? "arrow.right.circle" : "checkmark.circle")
                                        .font(.caption).foregroundStyle(Palette.info)
                                    Text(item.label).font(.system(size: 12))
                                    Spacer()
                                    Text(item.phase).font(.system(size: 10)).foregroundStyle(Palette.muted)
                                }
                            }
                        }
                        .padding(14)
                        .background(Palette.panel, in: RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Palette.line))
                    }
                }
            }
        }
    }

    // MARK: - Subcomponents & Actions

    private func refChip(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.system(size: 10, weight: .semibold)).foregroundStyle(Palette.muted)
            Text(verbatim: value).font(.system(size: 13, weight: .semibold)).monospacedDigit()
        }
    }

    private func stepperBox(_ title: String, value: Binding<Int>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(EdgeType.caption).foregroundStyle(Palette.muted)
            Stepper("\(value.wrappedValue)", value: value, in: 1...10).frame(width: 96)
        }
    }

    private func plannerEditor(_ title: String, text: Binding<String>, height: CGFloat) -> some View {
        Panel(title: title) {
            TextEditor(text: text)
                .font(.system(size: 12.5))
                .frame(height: height)
                .scrollContentBackground(.hidden)
                .padding(8)
                .background(Palette.field.opacity(0.6), in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Palette.line, lineWidth: 1))
        }
    }

    private func plannerTextField(_ title: String, placeholder: String, text: Binding<String>) -> some View {
        Panel(title: title) {
            TextField(placeholder, text: text).textFieldStyle(EdgeTextFieldStyle())
        }
    }

    private func loadPlan() {
        let cal = store.preferences.calendar
        let accountID = store.selectedAccount.id
        if let plan = store.workspace.plans.first(where: {
            $0.accountID == accountID && cal.isDate($0.date, inSameDayAs: selectedDate)
        }) {
            currentPlan = plan
        } else {
            currentPlan = DailyPlan(accountID: accountID, date: selectedDate)
        }
    }

    private func savePlan() {
        FirstResponder.commitEdits()
        currentPlan.accountID = store.selectedAccount.id
        currentPlan.date = selectedDate
        do {
            try store.updateWorkspace { ws in
                ws.plans.removeAll { $0.id == currentPlan.id || (store.preferences.calendar.isDate($0.date, inSameDayAs: currentPlan.date) && $0.accountID == currentPlan.accountID) }
                ws.plans.append(currentPlan)
            }
            saveMessage = L10n.tr("Plan kaydedildi.", en: "Plan saved.")
        } catch {
            store.report(error)
        }
    }

    private func copyPreviousManualPlan() {
        let cal = store.preferences.calendar
        let prior = store.workspace.plans
            .filter { $0.accountID == store.selectedAccount.id && !cal.isDate($0.date, inSameDayAs: selectedDate) }
            .sorted { $0.date > $1.date }
            .first
        guard let prior else {
            saveMessage = L10n.tr("Kopyalanacak önceki manuel plan bulunamadı.", en: "No previous manual plan found to copy.")
            return
        }
        var copy = prior
        copy.id = UUID()
        copy.date = selectedDate
        copy.endOfDayReflection = ""
        copy.checklistCompleted = [:]
        currentPlan = copy
        saveMessage = L10n.tr("Önceki manuel planınız kopyalandı.", en: "Copied your previous manual plan.")
    }

    private func addDailyChecklistItem() {
        let clean = newChecklistItem.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, !currentPlan.checklistItems.contains(clean) else { return }
        currentPlan.checklistItems.append(clean)
        currentPlan.checklistCompleted[clean] = false
        newChecklistItem = ""
    }

    private func saveAsPlanTemplate() {
        let clean = newTemplateName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        let tpl = DailyPlanTemplate(
            name: clean,
            objectives: currentPlan.objectives,
            tradingRules: currentPlan.tradingRules,
            instruments: currentPlan.instruments,
            focus: currentPlan.focus,
            sessionSchedule: currentPlan.sessionSchedule,
            limits: currentPlan.limits,
            plannedBreaks: currentPlan.plannedBreaks,
            checklistItems: currentPlan.checklistItems
        )
        do {
            try store.savePlanTemplate(tpl)
            newTemplateName = ""
            saveMessage = L10n.tr("Şablon kaydedildi: \(clean)", en: "Template saved: \(clean)")
        } catch { store.report(error) }
    }

    private func applyPlanTemplate(_ tpl: DailyPlanTemplate) {
        currentPlan.objectives = tpl.objectives
        currentPlan.tradingRules = tpl.tradingRules
        currentPlan.instruments = tpl.instruments
        currentPlan.focus = tpl.focus
        currentPlan.sessionSchedule = tpl.sessionSchedule
        currentPlan.limits = tpl.limits
        currentPlan.plannedBreaks = tpl.plannedBreaks
        currentPlan.checklistItems = tpl.checklistItems
        currentPlan.checklistCompleted = [:]
        saveMessage = L10n.tr("Şablon yüklendi: \(tpl.name)", en: "Template loaded: \(tpl.name)")
    }

    private func addCustomProcessRule() {
        let clean = newProcessRuleTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        var rules = store.workspace.processRules.isEmpty ? ProcessTrackerEngine.defaultRules : store.workspace.processRules
        rules.append(ProcessRuleDefinition(title: clean, kind: "custom", enabled: true))
        do {
            try store.saveProcessRules(rules)
            newProcessRuleTitle = ""
        } catch { store.report(error) }
    }

    private func toggleProcessRule(_ id: UUID, enabled: Bool) {
        var rules = store.workspace.processRules.isEmpty ? ProcessTrackerEngine.defaultRules : store.workspace.processRules
        if let idx = rules.firstIndex(where: { $0.id == id }) {
            rules[idx].enabled = enabled
            try? store.saveProcessRules(rules)
        }
    }

    private func deleteProcessRule(_ id: UUID) {
        var rules = store.workspace.processRules.isEmpty ? ProcessTrackerEngine.defaultRules : store.workspace.processRules
        rules.removeAll { $0.id == id }
        try? store.saveProcessRules(rules)
    }

    private func saveNewReflection() {
        let mistakes = reflMistakesText.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        let entry = BehaviorReflection(
            date: Date(),
            emotionalState: reflEmotion,
            focusLevel: reflFocus,
            stressLevel: reflStress,
            confidenceLevel: reflConfidence,
            sleepQuality: reflTrackSleep ? reflSleep : nil,
            notes: reflNotes.trimmingCharacters(in: .whitespacesAndNewlines),
            observations: reflObservations.trimmingCharacters(in: .whitespacesAndNewlines),
            selfIdentifiedMistakes: mistakes
        )
        do {
            try store.saveReflection(entry)
            reflNotes = ""
            reflObservations = ""
            reflMistakesText = ""
            saveMessage = L10n.tr("Yansıma kaydedildi.", en: "Reflection saved.")
        } catch { store.report(error) }
    }

    private func addDefaultTemplates() {
        Self.performAddDefaultTemplates(into: store)
    }

    @MainActor
    static func performAddDefaultTemplates(into store: JournalStore) {
        let qt = ChecklistTemplate(
            name: "Quarterly Theory (QT) Şablonu",
            items: [
                ChecklistAnswer(label: "HTF Çeyrek Yönü Teyit Edildi", phase: "Öncesi"),
                ChecklistAnswer(label: "Günlük / 90 Dk Çeyrek Fazı Uyumlu", phase: "Öncesi"),
                ChecklistAnswer(label: "True Open (New York 00:00 / 08:30) Saygı Gördü", phase: "Öncesi"),
                ChecklistAnswer(label: "Likidite Hedefi Net Tanımlandı", phase: "Öncesi"),
                ChecklistAnswer(label: "Planlanan Hedefe Kadar Pozisyon Korundu", phase: "Sonrası")
            ]
        )

        let mmxm = ChecklistTemplate(
            name: "Market Maker Modeli (MMXM) Şablonu",
            items: [
                ChecklistAnswer(label: "Orijinal Konsolidasyon Tespit Edildi", phase: "Öncesi"),
                ChecklistAnswer(label: "Manipülasyon / Turtle Soup Gerçekleşti", phase: "Öncesi"),
                ChecklistAnswer(label: "Smart Money Reversal (SMR) Teyit Edildi", phase: "Öncesi"),
                ChecklistAnswer(label: "Karşıt Likiditeye Ulaşıldı", phase: "Sonrası")
            ]
        )

        let crt = ChecklistTemplate(
            name: "Candle Range Theory (CRT) Şablonu",
            items: [
                ChecklistAnswer(label: "Zaman Dilimi CRT Aralığı Çizildi", phase: "Öncesi"),
                ChecklistAnswer(label: "Aralık Sınırı Likiditesi Süpürüldü", phase: "Öncesi"),
                ChecklistAnswer(label: "CISD / İç Yapı Kırılımı Oluştu", phase: "Öncesi"),
                ChecklistAnswer(label: "Stop Loss Aralık Dışına Konuldu", phase: "Öncesi")
            ]
        )

        do {
            try store.updateWorkspace { ws in
                if !ws.templates.contains(where: { $0.name == qt.name }) { ws.templates.append(qt) }
                if !ws.templates.contains(where: { $0.name == mmxm.name }) { ws.templates.append(mmxm) }
                if !ws.templates.contains(where: { $0.name == crt.name }) { ws.templates.append(crt) }
            }
        } catch {
            store.report(error)
        }
    }

    @MainActor @discardableResult
    static func performDeleteTemplate(_ tmpl: ChecklistTemplate, in store: JournalStore) -> Bool {
        if ConfirmDialog.confirm(
            title: "Şablonu sil?",
            message: "'\(tmpl.name)' kontrol listesi şablonu silinecek.",
            confirmTitle: "Sil",
            destructive: true
        ) {
            do {
                try store.updateWorkspace { ws in
                    ws.templates.removeAll { $0.id == tmpl.id }
                }
                return true
            } catch {
                store.report(error)
            }
        }
        return false
    }
}

struct NewChecklistTemplateSheet: View {
    @Environment(JournalStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var newTemplateName = ""
    @State private var errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text(L10n.tr("Yeni Kontrol Şablonu", en: "New Checklist Template")).font(.title2.weight(.bold))
            TextField(L10n.tr("Şablon Adı (Örn: London Checklist)", en: "Template Name (e.g. London Checklist)"), text: $newTemplateName)
                .textFieldStyle(EdgeTextFieldStyle())
                .onSubmit { createNewTemplate() }

            if let errorMessage {
                Text(errorMessage).font(.caption).foregroundStyle(Palette.red)
            }

            HStack {
                Spacer()
                Button(L10n.tr("İptal", en: "Cancel")) { dismiss() }
                    .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                    .keyboardShortcut(.cancelAction)
                Button(L10n.tr("Oluştur", en: "Create")) { createNewTemplate() }
                    .buttonStyle(EdgeButtonStyle(compact: true))
                    .disabled(newTemplateName.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(24)
        .frame(width: 440)
        .background(Palette.canvas)
        .foregroundStyle(Palette.ink)
        .tint(Palette.mint)
    }

    private func createNewTemplate() {
        FirstResponder.commitEdits()
        let clean = newTemplateName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        let tmpl = ChecklistTemplate(
            name: clean,
            items: [
                ChecklistAnswer(label: "Kurulum teyidi hazır", phase: "Öncesi"),
                ChecklistAnswer(label: "Kişisel risk sınırı kontrol edildi", phase: "Öncesi"),
                ChecklistAnswer(label: "Plana tam uyuldu", phase: "Sonrası")
            ]
        )
        do {
            try store.updateWorkspace { ws in
                ws.templates.append(tmpl)
            }
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

struct ChecklistTemplateEditor: View {
    @State var template: ChecklistTemplate
    var onSave: (ChecklistTemplate) -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var newItemLabel = ""
    @State private var newItemPhase = "Öncesi"

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Text(L10n.tr("Şablonu Düzenle", en: "Edit Template")).font(.title2.weight(.bold))
                Spacer()
                Button(L10n.tr("İptal", en: "Cancel")) { dismiss() }
                    .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                    .keyboardShortcut(.cancelAction)
                Button(L10n.tr("Kaydet", en: "Save")) {
                    let cleanName = template.name.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !cleanName.isEmpty else { return }
                    template.name = cleanName
                    onSave(template)
                    dismiss()
                }
                .buttonStyle(EdgeButtonStyle(compact: true))
                .disabled(template.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .keyboardShortcut("s", modifiers: .command)
            }

            TextField(L10n.tr("Şablon Adı", en: "Template Name"), text: $template.name)
                .textFieldStyle(EdgeTextFieldStyle())

            Divider()

            Text(L10n.tr("Kontrol Maddeleri", en: "Checklist Items")).font(.headline)

            HStack(spacing: 12) {
                TextField(L10n.tr("Yeni madde (örn: Stop Loss belirlendi)", en: "New item (e.g. Invalidation level noted)"), text: $newItemLabel)
                    .textFieldStyle(EdgeTextFieldStyle())
                    .onSubmit { addItem() }
                Picker(L10n.tr("Aşama", en: "Phase"), selection: $newItemPhase) {
                    Text("Öncesi").tag("Öncesi")
                    Text("Sonrası").tag("Sonrası")
                }
                .frame(width: 110)

                Button(L10n.tr("Ekle", en: "Add")) { addItem() }
                    .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                    .disabled(newItemLabel.trimmingCharacters(in: .whitespaces).isEmpty)
            }

            List {
                ForEach(template.items) { item in
                    HStack {
                        Badge(text: item.phase, color: item.phase == "Öncesi" ? Palette.blue : Palette.mint)
                        Text(item.label)
                        Spacer()
                        Button {
                            template.items.removeAll { $0.id == item.id }
                        } label: {
                            Image(systemName: "trash").font(.caption).foregroundStyle(Palette.red)
                                .frame(width: 26, height: 26)
                                .background(Palette.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 6))
                                .contentShape(RoundedRectangle(cornerRadius: 6))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .onDelete { idx in
                    template.items.remove(atOffsets: idx)
                }
            }
            .listStyle(.plain)
            .frame(height: 220)
        }
        .padding(24)
        .frame(width: 550, height: 500)
        .background(Palette.canvas)
        .foregroundStyle(Palette.ink)
        .tint(Palette.mint)
    }

    private func addItem() {
        let clean = newItemLabel.trimmingCharacters(in: .whitespaces)
        guard !clean.isEmpty else { return }
        template.items.append(ChecklistAnswer(label: clean, phase: newItemPhase))
        newItemLabel = ""
    }
}
