import Foundation

struct TradingAccount: Codable, Identifiable, Equatable {
    static let legacyID = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!

    /// Localized name for the primary default account created by the system.
    static var defaultAccountName: String {
        L10n.tr("Ana Hesap", en: "Main Account")
    }

    /// Exact historical system-generated default account names eligible for safe normalization.
    /// User-customized account names are never matched or modified.
    private static let legacySystemDefaultNames: Set<String> = [
        "eski günlük / varsayılan",
        "eski günlük",
        "eski gunluk / varsayilan",
        "eski gunluk",
        "legacy journal / default",
        "legacy journal",
        "default journal",
        "default account",
        "varsayılan hesap",
        "varsayilan hesap"
    ]

    static func isLegacySystemDefaultName(_ name: String) -> Bool {
        legacySystemDefaultNames.contains(name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())
    }

    static func isSystemDefaultName(_ name: String) -> Bool {
        let normalized = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return normalized == "ana hesap" || normalized == "main account" || isLegacySystemDefaultName(name)
    }

    var id = UUID()
    var name = L10n.tr("Yeni Hesap", en: "New Account")
    var currency = "USD"
    var startingBalance = 50000.0
    var category = "Personal"
    var active = true
    var rules = RiskRules()

    /// Displays localized "Ana Hesap" / "Main Account" when the default system account has not been custom-renamed.
    var displayName: String {
        if id == TradingAccount.legacyID && Self.isSystemDefaultName(name) {
            return Self.defaultAccountName
        }
        return name
    }
}

struct RiskRules: Codable, Equatable {
    var profitTarget: Double?
    var dailyLoss: Double?
    var maximumLoss: Double?
    var drawdownMethod = "Static"
    var minimumDays: Int?
    var consistencyPercent: Double?
    var riskPerTrade: Double?
    var dailyTradeCount: Int?
}

struct AccountCashFlow: Codable, Identifiable, Equatable {
    var id = UUID()
    var accountID: UUID
    var date = Date()
    /// `"Deposit"` or `"Withdrawal"`.
    var kind = "Deposit"
    var amount = 0.0
    var note = ""
}

struct ExecutionFill: Codable, Identifiable, Equatable {
    var id = UUID()
    var date = Date()
    var side = "Entry"
    var quantity = 1.0
    var price = 0.0
    var fee = 0.0
    var expectedPrice: Double?
}

struct ChecklistAnswer: Codable, Identifiable, Equatable {
    var id = UUID()
    var label: String
    var phase = "Öncesi"
    var answer: Bool?
}

struct TradeSupplement: Codable, Equatable {
    var fills: [ExecutionFill] = []
    var pointValue = 1.0
    var tickSize = 0.01
    var checklist: [ChecklistAnswer] = []
}

struct ChecklistTemplate: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var setupID: UUID?
    var items: [ChecklistAnswer]
}

struct ResearchPreset: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var query: String
    var facets: [String: String]
    var from: Date?
    var to: Date?
    var filter: TradeFilter {
        TradeFilter(query: query, from: from, to: to, facets: Dictionary(facets.compactMap { key, value in AnalysisDimension(rawValue: key).map { ($0, value) } }, uniquingKeysWith: { first, _ in first }))
    }
    init(name: String, filter: TradeFilter) {
        self.name = name; query = filter.query; from = filter.from; to = filter.to
        facets = Dictionary(filter.facets.map { ($0.key.rawValue, $0.value) }, uniquingKeysWith: { first, _ in first })
    }
}

struct DailyPlan: Codable, Identifiable, Equatable {
    var id = UUID()
    var accountID: UUID
    var date = Date()
    var scenarios = "", instruments = "", liquidity = "", focus = "", limits = "", objectives = ""
    // Backward-compatible Journivex 7.0 user-controlled planning fields
    var tradingRules = ""
    var sessionSchedule = ""
    var plannedBreaks = ""
    var endOfDayReflection = ""
    var checklistItems: [String] = []
    var checklistCompleted: [String: Bool] = [:]

    enum CodingKeys: String, CodingKey {
        case id, accountID, date, scenarios, instruments, liquidity, focus, limits, objectives
        case tradingRules, sessionSchedule, plannedBreaks, endOfDayReflection, checklistItems, checklistCompleted
    }

    init(
        id: UUID = UUID(),
        accountID: UUID,
        date: Date = Date(),
        scenarios: String = "",
        instruments: String = "",
        liquidity: String = "",
        focus: String = "",
        limits: String = "",
        objectives: String = "",
        tradingRules: String = "",
        sessionSchedule: String = "",
        plannedBreaks: String = "",
        endOfDayReflection: String = "",
        checklistItems: [String] = [],
        checklistCompleted: [String: Bool] = [:]
    ) {
        self.id = id
        self.accountID = accountID
        self.date = date
        self.scenarios = scenarios
        self.instruments = instruments
        self.liquidity = liquidity
        self.focus = focus
        self.limits = limits
        self.objectives = objectives
        self.tradingRules = tradingRules
        self.sessionSchedule = sessionSchedule
        self.plannedBreaks = plannedBreaks
        self.endOfDayReflection = endOfDayReflection
        self.checklistItems = checklistItems
        self.checklistCompleted = checklistCompleted
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        accountID = try c.decodeIfPresent(UUID.self, forKey: .accountID) ?? TradingAccount.legacyID
        date = try c.decodeIfPresent(Date.self, forKey: .date) ?? Date()
        scenarios = try c.decodeIfPresent(String.self, forKey: .scenarios) ?? ""
        instruments = try c.decodeIfPresent(String.self, forKey: .instruments) ?? ""
        liquidity = try c.decodeIfPresent(String.self, forKey: .liquidity) ?? ""
        focus = try c.decodeIfPresent(String.self, forKey: .focus) ?? ""
        limits = try c.decodeIfPresent(String.self, forKey: .limits) ?? ""
        objectives = try c.decodeIfPresent(String.self, forKey: .objectives) ?? ""
        tradingRules = try c.decodeIfPresent(String.self, forKey: .tradingRules) ?? ""
        sessionSchedule = try c.decodeIfPresent(String.self, forKey: .sessionSchedule) ?? ""
        plannedBreaks = try c.decodeIfPresent(String.self, forKey: .plannedBreaks) ?? ""
        endOfDayReflection = try c.decodeIfPresent(String.self, forKey: .endOfDayReflection) ?? ""
        checklistItems = try c.decodeIfPresent([String].self, forKey: .checklistItems) ?? []
        checklistCompleted = try c.decodeIfPresent([String: Bool].self, forKey: .checklistCompleted) ?? [:]
    }
}

struct DailyPlanTemplate: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var objectives = ""
    var tradingRules = ""
    var instruments = ""
    var focus = ""
    var sessionSchedule = ""
    var limits = ""
    var plannedBreaks = ""
    var checklistItems: [String] = []
}

struct BehaviorReflection: Codable, Identifiable, Equatable {
    var id = UUID()
    var date = Date()
    var emotionalState = "Calm"
    var focusLevel = 7
    var stressLevel = 3
    var confidenceLevel = 7
    var sleepQuality: Int? = nil
    var notes = ""
    var observations = ""
    var selfIdentifiedMistakes: [String] = []
}

struct DayJournalNote: Codable, Equatable {
    var dayKey: String
    var note = ""
    var tags: [String] = []
}

struct ProcessRuleDefinition: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    /// Built-in evaluator keys: `"completed_entry"`, `"attached_screenshot"`, `"recorded_rationale"`,
    /// `"completed_review"`, `"followed_checklist"`, `"recorded_emotion"`, `"followed_plan"`, or `"custom"`.
    var kind: String
    var enabled = true
}

struct TradeRetrospectiveReview: Codable, Equatable {
    var tradeID: UUID
    var originalPlan = ""
    var executionSummary = ""
    var completedChecklistItems: [String] = []
    var followedRules: [String] = []
    var observations = ""
    var futureReferenceNote = ""
    var selfGrade = ""
    var customTags: [String] = []
    var reviewedAt: Date? = nil
    var isCompleted = false
}

struct PlaybookRevision: Codable, Identifiable, Equatable {
    var id = UUID()
    var date = Date()
    var summary: String
}

struct PlaybookMetadata: Codable, Equatable {
    var category = "General"
    var checklistItems: [String] = []
    var notes = ""
    var revisions: [PlaybookRevision] = []
}

struct MissedMediaRef: Codable, Identifiable, Equatable, Hashable {
    var id = UUID()
    var name: String
    var category = "Entry"
    var thumbnailData: Data
    var annotations: [ImageAnnotation] = []
}

struct MissedOpportunity: Codable, Identifiable, Equatable {
    static let reasons = [
        "Tereddüt / Korku",
        "Geç Kaldım / Kaçırdım",
        "Ekran Başında Değildim",
        "Limit Dolmadı",
        "Kurallara Uymuyordu",
        "Günlük Limit Doldu",
        "Haber Bekledim",
        "Onay Eksikti",
        "Diğer"
    ]
    var id = UUID()
    var date = Date()
    var instrument = "NQ"
    var direction = "Long"
    var session = "NY AM"
    var timeframe = "5M"
    var setupName = ""
    var potentialR: Double? = nil
    var reason = "Tereddüt / Korku"
    var notes = ""
    var tags: [String] = []
    var favorite = false
    var images: [MissedMediaRef] = []
}

struct WorkspaceState: Codable {
    var accounts: [TradingAccount] = []
    var assignments: [UUID: UUID] = [:]
    var supplements: [UUID: TradeSupplement] = [:]
    var templates: [ChecklistTemplate] = []
    var presets: [ResearchPreset] = []
    var plans: [DailyPlan] = []
    var missedOpportunities: [MissedOpportunity] = []
    var selectedAccountID = TradingAccount.legacyID
    var widgets = ["Risk & R", "Rolling", "Timing", "Recent", "Metrics"]
    var hiddenWidgets: [String] = []
    var compactRows = false
    var showProcess = true
    var showR = true

    // Backward-compatible Journivex 7.0 extensions (all decoded via decodeIfPresent)
    var planTemplates: [DailyPlanTemplate] = []
    var reflections: [BehaviorReflection] = []
    var accountCashFlows: [AccountCashFlow] = []
    var dayNotes: [String: DayJournalNote] = [:]
    var processRules: [ProcessRuleDefinition] = []
    var tradeReviews: [UUID: TradeRetrospectiveReview] = [:]
    var playbookMeta: [UUID: PlaybookMetadata] = [:]
    var favoritePages: [String] = []

    enum CodingKeys: String, CodingKey {
        case accounts, assignments, supplements, templates, presets, plans, missedOpportunities
        case selectedAccountID, widgets, hiddenWidgets, compactRows, showProcess, showR
        case planTemplates, reflections, accountCashFlows, dayNotes, processRules, tradeReviews, playbookMeta, favoritePages
    }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        accounts = try c.decodeIfPresent([TradingAccount].self, forKey: .accounts) ?? []
        assignments = try c.decodeIfPresent([UUID: UUID].self, forKey: .assignments) ?? [:]
        supplements = try c.decodeIfPresent([UUID: TradeSupplement].self, forKey: .supplements) ?? [:]
        templates = try c.decodeIfPresent([ChecklistTemplate].self, forKey: .templates) ?? []
        presets = try c.decodeIfPresent([ResearchPreset].self, forKey: .presets) ?? []
        plans = try c.decodeIfPresent([DailyPlan].self, forKey: .plans) ?? []
        missedOpportunities = try c.decodeIfPresent([MissedOpportunity].self, forKey: .missedOpportunities) ?? []
        selectedAccountID = try c.decodeIfPresent(UUID.self, forKey: .selectedAccountID) ?? TradingAccount.legacyID
        widgets = try c.decodeIfPresent([String].self, forKey: .widgets) ?? ["Risk & R", "Rolling", "Timing", "Recent", "Metrics"]
        hiddenWidgets = try c.decodeIfPresent([String].self, forKey: .hiddenWidgets) ?? []
        compactRows = try c.decodeIfPresent(Bool.self, forKey: .compactRows) ?? false
        showProcess = try c.decodeIfPresent(Bool.self, forKey: .showProcess) ?? true
        showR = try c.decodeIfPresent(Bool.self, forKey: .showR) ?? true
        planTemplates = try c.decodeIfPresent([DailyPlanTemplate].self, forKey: .planTemplates) ?? []
        reflections = try c.decodeIfPresent([BehaviorReflection].self, forKey: .reflections) ?? []
        accountCashFlows = try c.decodeIfPresent([AccountCashFlow].self, forKey: .accountCashFlows) ?? []
        dayNotes = try c.decodeIfPresent([String: DayJournalNote].self, forKey: .dayNotes) ?? [:]
        processRules = try c.decodeIfPresent([ProcessRuleDefinition].self, forKey: .processRules) ?? []
        tradeReviews = try c.decodeIfPresent([UUID: TradeRetrospectiveReview].self, forKey: .tradeReviews) ?? [:]
        playbookMeta = try c.decodeIfPresent([UUID: PlaybookMetadata].self, forKey: .playbookMeta) ?? [:]
        favoritePages = try c.decodeIfPresent([String].self, forKey: .favoritePages) ?? []
    }

    func validate(tradeIDs: Set<UUID>? = nil) throws {
        func fail(_ text: String) throws { throw JournalError(message: text) }
        let ids = Set(accounts.map(\.id))
        guard ids.count == accounts.count, ids.contains(TradingAccount.legacyID), ids.contains(selectedAccountID) else { try fail("Hesap kimlikleri geçersiz."); return }
        for a in accounts {
            guard !a.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, a.currency.count == 3, a.currency.allSatisfy({ $0.isASCII && $0.isUppercase }), a.startingBalance.isFinite, a.startingBalance > 0 else { try fail("Hesap adı, para birimi ve başlangıç bakiyesini kontrol edin."); return }
            let r = a.rules
            guard [r.profitTarget, r.dailyLoss, r.maximumLoss, r.riskPerTrade].compactMap({ $0 }).allSatisfy({ $0.isFinite && $0 > 0 }), r.consistencyPercent.map({ $0.isFinite && $0 > 0 && $0 <= 100 }) ?? true, [r.minimumDays, r.dailyTradeCount].compactMap({ $0 }).allSatisfy({ $0 > 0 }), ["Static", "End of day", "Intraday equity"].contains(r.drawdownMethod) else { try fail("Risk sınırları pozitif olmalı; tutarlılık yüzdesi 0–100 aralığında olmalı."); return }
        }
        guard assignments.values.allSatisfy({ ids.contains($0) }), plans.allSatisfy({ ids.contains($0.accountID) }) else { try fail("Kayıt bulunmayan bir hesaba bağlı."); return }
        guard accountCashFlows.allSatisfy({ ids.contains($0.accountID) && $0.amount.isFinite && $0.amount >= 0 && ["Deposit", "Withdrawal"].contains($0.kind) }) else {
            try fail("Para yatırma/çekme kaydı geçersiz.")
            return
        }
        if let tradeIDs {
            guard Set(assignments.keys).isSubset(of: tradeIDs), Set(supplements.keys).isSubset(of: tradeIDs) else { try fail("Ek bilgiler bulunmayan bir işleme bağlı."); return }
        }
        for s in supplements.values {
            guard s.pointValue.isFinite, s.pointValue > 0, s.tickSize.isFinite, s.tickSize > 0, Set(s.fills.map(\.id)).count == s.fills.count, Set(s.checklist.map(\.id)).count == s.checklist.count else { try fail("Kontrat veya kayıt kimliği geçersiz."); return }
            for f in s.fills {
                guard f.quantity.isFinite, f.quantity > 0, f.price.isFinite, f.fee.isFinite, f.fee >= 0, f.expectedPrice?.isFinite ?? true, ["Entry", "Exit"].contains(f.side) else { try fail("Gerçekleşme fiyatı, miktarı veya masrafı geçersiz."); return }
            }
        }
        guard Set(presets.map(\.id)).count == presets.count, Set(templates.map(\.id)).count == templates.count, Set(plans.map(\.id)).count == plans.count, Set(missedOpportunities.map(\.id)).count == missedOpportunities.count, Set(planTemplates.map(\.id)).count == planTemplates.count, Set(reflections.map(\.id)).count == reflections.count, Set(accountCashFlows.map(\.id)).count == accountCashFlows.count, Set(processRules.map(\.id)).count == processRules.count else { try fail("Yinelenen çalışma alanı kaydı."); return }
        for m in missedOpportunities {
            guard m.potentialR?.isFinite ?? true else { try fail("Potansiyel R değeri geçersiz."); return }
        }
    }
}
