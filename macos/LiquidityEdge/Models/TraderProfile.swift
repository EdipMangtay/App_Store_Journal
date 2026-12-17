import Foundation

enum TradingMethodology: String, Codable, CaseIterable, Identifiable, Hashable {
    case qt = "QT"
    case ict = "ICT"
    case mmxm = "MMXM"
    case po3 = "PO3"
    case crt = "CRT"
    case supplyDemand = "Supply & Demand"
    case elliott = "Elliott Wave"
    case indicator = "İndikatör"
    case custom = "Custom"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .qt: return "QT · Quarterly Theory"
        case .ict: return "ICT · Inner Circle Trader"
        case .mmxm: return "MMXM · Market Maker"
        case .po3: return "PO3 · Power of Three"
        case .crt: return "CRT · Candle Range Theory"
        case .supplyDemand: return "Supply & Demand"
        case .elliott: return "Elliott Wave"
        case .indicator: return L10n.tr("İndikatör / Sistematik", en: "Indicator / Systematic")
        case .custom: return L10n.tr("Özel Strateji", en: "Custom Strategies")
        }
    }

    var shortBadge: String {
        switch self {
        case .qt: return "QT"
        case .ict: return "ICT"
        case .mmxm: return "MMXM"
        case .po3: return "PO3"
        case .crt: return "CRT"
        case .supplyDemand: return "S/D"
        case .elliott: return "EW"
        case .indicator: return L10n.tr("İND", en: "IND")
        case .custom: return L10n.tr("ÖZEL", en: "CUSTOM")
        }
    }

    var tagline: String {
        switch self {
        case .qt: return L10n.tr("AMDX / XAMD, Çeyrek Döngüler (Q1–Q4), True Open (TDO/TSO/T90O) ve SSMT", en: "AMDX / XAMD, Quarterly Cycles (Q1–Q4), True Open (TDO/TSO/T90O), and SSMT")
        case .ict: return L10n.tr("Killzone'lar, FVG / IFVG, Silver Bullet, OTE, Likidite Süpürme ve MSS / CISD", en: "Killzones, FVG / IFVG, Silver Bullet, OTE, Liquidity Sweeps, and MSS / CISD")
        case .mmxm: return L10n.tr("MMBM / MMSM, Likidite Süpürme, Smart Money Reversal, FVG / IFVG / OTE", en: "MMBM / MMSM, Liquidity Sweep, Smart Money Reversal, and FVG / IFVG / OTE")
        case .po3: return L10n.tr("Accumulation → Manipulation (Judas Swing) → Distribution, Açılış Filtresi", en: "Accumulation → Manipulation (Judas Swing) → Distribution, Opening Filter")
        case .crt: return L10n.tr("Yüksek Zaman Dilimi Mum Aralığı, Fitil Süpürme, Aralığa Geri Dönüş ve Kapanış", en: "HTF Candle Range, Wick Sweep, Range Re-Entry, and Opposing Liquidity Draw")
        case .supplyDemand: return L10n.tr("Fresh Arz/Talep Bölgeleri (DBR/RBD), Flip Zone, BOS / CHoCH, Inducement", en: "Fresh Supply/Demand Zones (DBR/RBD), Flip Zone, BOS / CHoCH, Inducement")
        case .elliott: return L10n.tr("İtki (1-2-3-4-5) ve Düzeltme (A-B-C) Dalgaları, Fibonacci Oranları ve Kanal", en: "Impulse (1-2-3-4-5) & Corrective (A-B-C) Waves, Fibonacci Ratios & Channels")
        case .indicator: return L10n.tr("EMA / VWAP Trend Filtresi, RSI / MACD Uyumsuzluğu, ATR / Bollinger ve Hacim", en: "EMA / VWAP Trend Filter, RSI / MACD Divergence, ATR / Bollinger & Volume")
        case .custom: return L10n.tr("Kendi kurulum adını, teyit etiketlerini ve özel işlem kurallarını tanımla", en: "Define your own setup name, confirmation tags, and custom rules")
        }
    }

    var icon: String {
        switch self {
        case .qt: return "clock.arrow.2.circlepath"
        case .ict: return "scope"
        case .mmxm: return "waveform.path.ecg"
        case .po3: return "triangle.lefthalf.filled"
        case .crt: return "chart.bar.doc.horizontal"
        case .supplyDemand: return "square.stack.3d.down.right.fill"
        case .elliott: return "water.waves"
        case .indicator: return "gauge.with.dots.needle.67percent"
        case .custom: return "slider.horizontal.2.square"
        }
    }

    var accentKey: String {
        switch self {
        case .qt, .custom: return "mint"
        case .ict, .mmxm, .elliott: return "cyan"
        case .po3, .crt, .indicator: return "blue"
        case .supplyDemand: return "amber"
        }
    }

    var defaultConfirmations: [String] {
        switch self {
        case .qt:
            return ["True Open", "SSMT", "TSMO", "CISD", "CRT", "PSP", "SMT", "Liquidity Sweep"]
        case .ict:
            return ["FVG", "IFVG", "MSS", "CISD", "OTE", "Killzone", "Silver Bullet", "Order Block", "Breaker", "Liquidity Sweep", "Displacement"]
        case .mmxm:
            return ["CISD", "MSS", "FVG", "IFVG", "OB", "Breaker", "Displacement", "OTE", "Liquidity Sweep", "Turtle Soup", "Premium / Discount"]
        case .po3:
            return ["Opening Price", "Liquidity Sweep", "Displacement", "MSS", "FVG", "Premium / Discount", "Rejection", "True Open"]
        case .crt:
            return ["CRT", "Range High/Low Sweep", "Re-Entry Close", "CISD", "FVG", "Turtle Soup", "HTF Alignment", "Displacement"]
        case .supplyDemand:
            return ["Fresh Zone", "Flip Zone", "BOS", "CHoCH", "Inducement", "Imbalance", "HTF POI", "Order Block", "Liquidity Sweep", "Rejection"]
        case .elliott:
            return ["Wave 2 Retrace", "Wave 3 Breakout", "Wave 4 Pullback", "Wave C Completion", "0.618 Fib", "1.618 Extension", "Channel Touch", "RSI Divergence", "Invalidation Clear"]
        case .indicator:
            return ["EMA Alignment", "VWAP Reclaim", "RSI Divergence", "MACD Cross", "Volume Spike", "BB Squeeze", "ATR Expansion", "SuperTrend Flip", "Mean Reversion"]
        case .custom:
            return ["Key Level", "Breakout & Retest", "Rejection", "Momentum Shift", "Volume Confirmation", "HTF Alignment"]
        }
    }

    var defaultNarratives: [String] {
        switch self {
        case .qt:
            return ["True Open Reversal", "Q2 Sweep → Q3 Distribution", "London Sweep → NY Expansion", "AMDX Cycle Delivery", "XAMD Reversal"]
        case .ict:
            return ["Killzone Liquidity Sweep → FVG", "Silver Bullet Expansion", "ERL → IRL Delivery", "OTE Retracement Continuation", "Displacement MSS Reversal"]
        case .mmxm:
            return ["ERL → IRL", "IRL → ERL", "SMR Reversal", "MMBM Low-Resistance Run", "MMSM Liquidity Draw"]
        case .po3:
            return ["Judas Swing → Distribution", "London Sweep → NY Expansion", "Daily Open Manipulation → Expansion", "Range Expansion"]
        case .crt:
            return ["HTF CRT Manipulation → Opposing End", "Range High Sweep → Low Target", "Range Low Sweep → High Target", "15M CRT Re-Entry"]
        case .supplyDemand:
            return ["HTF Demand → Pro-Trend BOS", "HTF Supply → Distribution", "Inducement Sweep → Fresh POI", "Supply-to-Demand Flip", "Imbalance Fill"]
        case .elliott:
            return ["Wave 2 → Wave 3 Impulse", "Wave 4 → Wave 5 Target", "ABC Correction Complete", "Ending Diagonal Reversal", "Wave C Reversal"]
        case .indicator:
            return ["EMA Trend Pullback", "VWAP Mean Reversion", "RSI/MACD Divergence Reversal", "Volatility Squeeze Breakout", "High-Volume Continuation"]
        case .custom:
            return ["HTF Continuation", "Key Level Reversal", "Range Breakout", "Mean Reversion"]
        }
    }

    var defaultRules: [String] {
        switch self {
        case .qt:
            return ["Wrong QT quarter", "No SSMT", "No TSMO", "Entered before allowed session", "No HTF alignment"]
        case .ict:
            return ["Entered outside killzone", "No liquidity sweep", "No displacement", "No HTF alignment", "Poor location"]
        case .mmxm:
            return ["No liquidity sweep", "No displacement", "No HTF alignment", "Poor location"]
        case .po3:
            return ["Entered before allowed session", "No liquidity sweep", "No displacement", "Poor location"]
        case .crt:
            return ["No range sweep", "Entered before range re-entry", "No displacement", "No HTF alignment"]
        case .supplyDemand:
            return ["Mitigated zone", "No BOS / CHoCH", "Ignored inducement", "No HTF alignment", "Poor location"]
        case .elliott:
            return ["Ambiguous wave count", "Entered before Fib level", "Ignored invalidation", "No HTF alignment"]
        case .indicator:
            return ["Against EMA / VWAP trend", "No momentum signal", "Low volume / choppy ATR", "Chased overextended signal"]
        case .custom:
            return ["No HTF alignment", "Poor location", "Entered before confirmation"]
        }
    }
}

enum MarketFocus: String, Codable, CaseIterable, Identifiable, Hashable {
    case futures = "Endeks Vadeli (Futures)"
    case forex = "Forex & Değerli Metaller"
    case crypto = "Kripto (7/24)"
    case equities = "Hisse & Opsiyon"
    case multiAsset = "Çoklu Piyasa"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .futures: return "chart.line.uptrend.xyaxis"
        case .forex: return "globe"
        case .crypto: return "bitcoinsign.circle"
        case .equities: return "building.2"
        case .multiAsset: return "square.grid.2x2"
        }
    }

    var subtitle: String {
        switch self {
        case .futures: return "NQ, ES, YM, GC, CL"
        case .forex: return "EURUSD, GBPUSD, XAUUSD, USDJPY"
        case .crypto: return "BTCUSDT, ETHUSDT, SOLUSDT"
        case .equities: return "SPY, QQQ, NVDA, AAPL, TSLA"
        case .multiAsset: return "NQ, ES, XAUUSD, EURUSD, BTCUSDT"
        }
    }

    var defaultInstruments: [String] {
        switch self {
        case .futures: return ["NQ", "ES", "YM", "US100", "SP500", "US30", "XAUUSD", "GC", "CL"]
        case .forex: return ["EURUSD", "GBPUSD", "XAUUSD", "USDJPY", "GBPJPY", "AUDUSD", "DXY"]
        case .crypto: return ["BTCUSDT", "ETHUSDT", "SOLUSDT", "BNBUSDT", "XRPUSDT", "NQ"]
        case .equities: return ["SPY", "QQQ", "NVDA", "AAPL", "TSLA", "META", "MSFT"]
        case .multiAsset: return ["NQ", "ES", "XAUUSD", "EURUSD", "GBPUSD", "BTCUSDT", "ETHUSDT", "US30"]
        }
    }

    var defaultSessions: [String] {
        switch self {
        case .crypto:
            return ["Asia", "London", "NY AM", "NY PM", "Weekend / 24/7"]
        case .equities:
            return ["Pre-Market", "NY Open (AM)", "Midday", "Power Hour (PM)"]
        default:
            return Catalog.sessions
        }
    }

    var defaultSessionHours: [String: String] {
        switch self {
        case .crypto:
            return ["Asia": "20:00–00:00", "London": "02:00–05:00", "NY AM": "09:30–12:00", "NY PM": "13:00–16:00", "Weekend / 24/7": "00:00–23:59"]
        case .equities:
            return ["Pre-Market": "04:00–09:30", "NY Open (AM)": "09:30–11:30", "Midday": "11:30–14:00", "Power Hour (PM)": "14:00–16:00"]
        default:
            return ["Asia": "20:00–00:00", "London": "02:00–05:00", "NY AM": "09:30–11:00", "NY Lunch": "11:00–13:00", "NY PM": "13:00–16:00"]
        }
    }
}

enum TradingStyle: String, Codable, CaseIterable, Identifiable, Hashable {
    case scalper = "Scalping"
    case intraday = "Gün İçi (Intraday)"
    case swing = "Swing"
    case position = "Pozisyon"

    var id: String { rawValue }

    var subtitle: String {
        switch self {
        case .scalper: return "1M – 5M hızlı girişler"
        case .intraday: return "1M – 15M seans içi"
        case .swing: return "15M – 4H çok günlük"
        case .position: return "4H – Haftalık trend"
        }
    }

    var icon: String {
        switch self {
        case .scalper: return "bolt.fill"
        case .intraday: return "sun.max.fill"
        case .swing: return "waveform"
        case .position: return "calendar.badge.clock"
        }
    }

    var entryTimeframes: [String] {
        switch self {
        case .scalper: return ["1M", "3M", "5M", "15M"]
        case .intraday: return ["1M", "3M", "5M", "15M", "1H"]
        case .swing: return ["15M", "1H", "4H", "Daily"]
        case .position: return ["4H", "Daily", "Weekly", "Monthly"]
        }
    }

    var defaultEntryTimeframe: String {
        switch self {
        case .scalper: return "1M"
        case .intraday: return "5M"
        case .swing: return "1H"
        case .position: return "Daily"
        }
    }

    var defaultContextTimeframes: [String] {
        switch self {
        case .scalper: return ["1H", "15M", "5M"]
        case .intraday: return ["Daily", "4H", "1H", "15M"]
        case .swing: return ["Weekly", "Daily", "4H"]
        case .position: return ["Monthly", "Weekly", "Daily"]
        }
    }

    var recommendedWidgets: [String] {
        switch self {
        case .scalper:
            return ["Timing", "Risk & R", "Rolling", "Recent", "Metrics"]
        case .intraday:
            return ["Risk & R", "Timing", "Rolling", "Recent", "Metrics"]
        case .swing:
            return ["Risk & R", "Rolling", "Recent", "Timing", "Metrics"]
        case .position:
            return ["Risk & R", "Metrics", "Rolling", "Recent", "Timing"]
        }
    }
}

enum AccountStyle: String, Codable, CaseIterable, Identifiable, Hashable {
    case propFirm = "Prop Firm / Değerlendirme"
    case funded = "Fonlu Hesap (Funded)"
    case personal = "Kişisel Hesap"

    var id: String { rawValue }

    var accountCategory: String {
        switch self {
        case .propFirm: return "Evaluation"
        case .funded: return "Funded"
        case .personal: return "Personal"
        }
    }

    var subtitle: String {
        switch self {
        case .propFirm: return "Kâr hedefi, günlük kayıp ve maks. DD kurallı"
        case .funded: return "Sermaye koruma ve tutarlılık odaklı"
        case .personal: return "Esnek kişisel sermaye yönetimi"
        }
    }
}

struct TraderProfile: Codable, Equatable, Hashable {
    var onboardingCompleted: Bool = false
    var displayName: String = ""
    var methodologies: [TradingMethodology] = [.qt, .mmxm]
    var primaryMethodology: TradingMethodology = .qt
    var marketFocus: MarketFocus = .futures
    var tradingStyle: TradingStyle = .intraday
    var accountStyle: AccountStyle = .personal
    var customStrategyName: String = ""
    var customConfirmations: [String] = []
    var customModels: [String] = []
    var customRules: [String] = []
    var preferredInstruments: [String] = []
    var preferredTimeframes: [String] = []

    enum CodingKeys: String, CodingKey {
        case onboardingCompleted, displayName, methodologies, primaryMethodology
        case marketFocus, tradingStyle, accountStyle
        case customStrategyName, customConfirmations, customModels, customRules
        case preferredInstruments, preferredTimeframes
    }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        onboardingCompleted = try c.decodeIfPresent(Bool.self, forKey: .onboardingCompleted) ?? false
        displayName = try c.decodeIfPresent(String.self, forKey: .displayName) ?? ""
        let decodedMethods = try c.decodeIfPresent([TradingMethodology].self, forKey: .methodologies) ?? [.qt, .mmxm]
        methodologies = decodedMethods.isEmpty ? [.qt] : decodedMethods
        let decodedPrimary = try c.decodeIfPresent(TradingMethodology.self, forKey: .primaryMethodology)
        if let decodedPrimary, methodologies.contains(decodedPrimary) {
            primaryMethodology = decodedPrimary
        } else {
            primaryMethodology = methodologies.first ?? .qt
        }
        marketFocus = try c.decodeIfPresent(MarketFocus.self, forKey: .marketFocus) ?? .futures
        tradingStyle = try c.decodeIfPresent(TradingStyle.self, forKey: .tradingStyle) ?? .intraday
        accountStyle = try c.decodeIfPresent(AccountStyle.self, forKey: .accountStyle) ?? .personal
        customStrategyName = try c.decodeIfPresent(String.self, forKey: .customStrategyName) ?? ""
        customConfirmations = try c.decodeIfPresent([String].self, forKey: .customConfirmations) ?? []
        customModels = try c.decodeIfPresent([String].self, forKey: .customModels) ?? []
        customRules = try c.decodeIfPresent([String].self, forKey: .customRules) ?? []
        preferredInstruments = try c.decodeIfPresent([String].self, forKey: .preferredInstruments) ?? []
        preferredTimeframes = try c.decodeIfPresent([String].self, forKey: .preferredTimeframes) ?? []
    }

    var activeMethodologies: [TradingMethodology] {
        let base = methodologies.isEmpty ? [.qt] : methodologies
        if base.contains(primaryMethodology) {
            return [primaryMethodology] + base.filter { $0 != primaryMethodology }
        }
        return base
    }

    func uses(_ method: TradingMethodology) -> Bool {
        methodologies.contains(method)
    }

    var resolvedCustomName: String {
        let trimmed = customStrategyName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Özel Strateji" : trimmed
    }

    func badgeLabel(for method: TradingMethodology) -> String {
        if method == .custom {
            let trimmed = customStrategyName.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                return String(trimmed.prefix(14)).uppercased()
            }
        }
        return method.shortBadge
    }

    var combinationTitle: String {
        activeMethodologies.map { badgeLabel(for: $0) }.joined(separator: " × ")
    }

    var deskHeadline: String {
        let name = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !name.isEmpty {
            return "\(name) · \(combinationTitle)"
        }
        return "\(combinationTitle) Performans Masası"
    }

    var usesLiquidityTerminology: Bool {
        uses(.qt) || uses(.ict) || uses(.mmxm) || uses(.po3) || uses(.crt) || uses(.supplyDemand)
    }
}

struct StrategyDashboardCard: Identifiable, Equatable {
    let id: String
    let eyebrow: String
    let title: String
    let value: String
    let subtitle: String
    let accentKey: String
    let sampleCount: Int
    let winRate: Double?
}

struct StarterPlaybookSpec: Equatable {
    let name: String
    let summary: String
    let conditions: String
    let entryRules: String
    let invalidation: String
    let management: String
    let confirmations: [String]
}

enum PersonalizationEngine {
    static let universalBrokenRules = [
        "Chased entry", "Early entry", "Late entry", "Overtrading",
        "Revenge trade", "FOMO", "Oversized risk", "Moved stop",
        "Closed early", "Ignored target"
    ]

    static func curatedConfirmations(for profile: TraderProfile) -> [String] {
        var result: [String] = []
        var seen = Set<String>()
        func appendUnique(_ list: [String]) {
            for item in list {
                let clean = item.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !clean.isEmpty, seen.insert(clean.lowercased()).inserted else { continue }
                result.append(clean)
            }
        }
        if profile.uses(.custom) {
            appendUnique(profile.customConfirmations)
        }
        for method in profile.activeMethodologies {
            appendUnique(method.defaultConfirmations)
        }
        return result.isEmpty ? Catalog.confirmations : result
    }

    static func curatedNarratives(for profile: TraderProfile) -> [String] {
        var result: [String] = []
        var seen = Set<String>()
        func appendUnique(_ list: [String]) {
            for item in list {
                let clean = item.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !clean.isEmpty, seen.insert(clean.lowercased()).inserted else { continue }
                result.append(clean)
            }
        }
        if profile.uses(.custom) {
            appendUnique(profile.customModels)
        }
        for method in profile.activeMethodologies {
            appendUnique(method.defaultNarratives)
        }
        return result.isEmpty ? Catalog.narratives : result
    }

    static func curatedRules(for profile: TraderProfile) -> [String] {
        var result: [String] = []
        var seen = Set<String>()
        func appendUnique(_ list: [String]) {
            for item in list {
                let clean = item.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !clean.isEmpty, seen.insert(clean.lowercased()).inserted else { continue }
                result.append(clean)
            }
        }
        if profile.uses(.custom) {
            appendUnique(profile.customRules)
        }
        for method in profile.activeMethodologies {
            appendUnique(method.defaultRules)
        }
        appendUnique(universalBrokenRules)
        return result
    }

    static func entryTimeframes(for profile: TraderProfile) -> [String] {
        if !profile.preferredTimeframes.isEmpty {
            return profile.preferredTimeframes
        }
        return profile.tradingStyle.entryTimeframes
    }

    static func editorTab2Title(for profile: TraderProfile) -> String {
        switch profile.primaryMethodology {
        case .qt: return L10n.tr("Piyasa Anlatısı & QT", en: "Narrative & QT")
        case .ict: return L10n.tr("Piyasa Anlatısı & ICT", en: "Narrative & ICT")
        case .mmxm: return L10n.tr("Likidite & MMXM", en: "Liquidity & MMXM")
        case .po3: return L10n.tr("Piyasa Anlatısı & PO3", en: "Narrative & PO3")
        case .crt: return L10n.tr("Mum Aralığı & CRT", en: "Candle Range & CRT")
        case .supplyDemand: return L10n.tr("Yapı & S/D", en: "Structure & S/D")
        case .elliott: return L10n.tr("Trend & Dalga", en: "Trend & Wave")
        case .indicator: return L10n.tr("Trend & Bağlam", en: "Trend & Context")
        case .custom: return "\(L10n.tr("Bağlam", en: "Context")) & \(String(profile.resolvedCustomName.prefix(12)))"
        }
    }

    static func editorTab3Title(for profile: TraderProfile) -> String {
        let count = profile.activeMethodologies.count
        if count >= 2 {
            return profile.activeMethodologies.prefix(2).map { profile.badgeLabel(for: $0) }.joined(separator: " × ")
        }
        switch profile.primaryMethodology {
        case .qt: return L10n.tr("SSMT & Teyitler", en: "SSMT & Confirmations")
        case .ict: return L10n.tr("ICT & Teyitler", en: "ICT & Confirmations")
        case .mmxm: return L10n.tr("MMXM & Teyitler", en: "MMXM & Confirmations")
        case .po3: return L10n.tr("PO3 & Teyitler", en: "PO3 & Confirmations")
        case .crt: return L10n.tr("CRT & Teyitler", en: "CRT & Confirmations")
        case .supplyDemand: return L10n.tr("Bölge & Teyitler", en: "Zones & Confirmations")
        case .elliott: return L10n.tr("Elliott & Fib", en: "Elliott & Fib")
        case .indicator: return L10n.tr("İndikatör & Sinyal", en: "Indicators & Signals")
        case .custom: return L10n.tr("Özel Model & Teyit", en: "Custom & Confirmations")
        }
    }

    static func applyDefaults(to record: inout TradeRecord, profile: TraderProfile, enabledInstruments: [String]) {
        if let firstPreferred = profile.preferredInstruments.first, !firstPreferred.isEmpty {
            record.instrument = firstPreferred
        } else if let firstEnabled = enabledInstruments.first, !firstEnabled.isEmpty {
            record.instrument = firstEnabled
        } else if let marketFirst = profile.marketFocus.defaultInstruments.first {
            record.instrument = marketFirst
        }

        record.entryTimeframe = profile.tradingStyle.defaultEntryTimeframe
        record.contextTimeframes = profile.tradingStyle.defaultContextTimeframes
        if let defaultSession = profile.marketFocus.defaultSessions.first(where: { $0.contains("NY") }) ?? profile.marketFocus.defaultSessions.first {
            record.session = defaultSession
        }

        // Pre-arm primary strategy module for frictionless logging
        switch profile.primaryMethodology {
        case .qt:
            record.qt.enabled = true
        case .crt:
            record.crt.enabled = true
        case .supplyDemand:
            record.supplyDemand.enabled = true
        case .elliott:
            record.elliott.enabled = true
        case .indicator:
            record.indicator.enabled = true
        case .custom:
            record.customStrategy.enabled = true
            record.customStrategy.modelName = profile.resolvedCustomName
        case .ict, .mmxm, .po3:
            break
        }
    }

    static func starterPlaybooks(for profile: TraderProfile) -> [StarterPlaybookSpec] {
        var specs: [StarterPlaybookSpec] = []
        for method in profile.activeMethodologies {
            switch method {
            case .qt:
                specs.append(StarterPlaybookSpec(
                    name: "QT AMDX · Q2 Sweep → Q3",
                    summary: "True Open hizasında Q2 manipülasyon sonrası Q3 genişleme modeli",
                    conditions: "HTF Bias net · TDO/TSO/T90O konumuna göre Discount (Long) veya Premium (Short) · Q1 konsolidasyon tamamlandı",
                    entryRules: "Q2 likidite süpürmesi + 90m/22.5m SSMT uyumsuzluğu + giriş zaman diliminde CISD / FVG dönüşü",
                    invalidation: "Q2 manipülasyon uç noktasının gövde kapanışıyla kırılması veya TDO karşı tarafına kalıcı geçiş",
                    management: "İlk kâr alım 2R veya karşıt iç likidite (IRL), kalan pozisyon HTF ERL hedefine iz süren stop ile taşınır",
                    confirmations: ["True Open", "SSMT", "CISD", "Liquidity Sweep"]
                ))
            case .ict:
                specs.append(StarterPlaybookSpec(
                    name: "ICT · Killzone Sweep + FVG",
                    summary: "Seans likiditesi süpürmesi sonrası MSS ve Fair Value Gap dönüş modeli",
                    conditions: "HTF yönü net · London veya NY Killzone aktif · Önemli iç/dış likidite seviyesi yakında",
                    entryRules: "Likidite süpürmesi + güçlü displacement ile MSS/CISD + FVG veya OTE bölgesinden giriş",
                    invalidation: "Süpürme fitilinin ötesinde kapanış veya karşıt FVG ihlali",
                    management: "İlk kâr alım 2R veya karşıt likidite havuzu (BSL/SSL)",
                    confirmations: ["Killzone", "Liquidity Sweep", "MSS", "FVG", "Displacement"]
                ))
            case .crt:
                specs.append(StarterPlaybookSpec(
                    name: "CRT · Range Sweep & Re-Entry",
                    summary: "Yüksek zaman dilimi mum aralığı dışına manipülasyon sonrası karşıt uca hareket",
                    conditions: "HTF referans mumu net · Aralık tepe veya dip likiditesi temizlendi",
                    entryRules: "Fitil süpürmesi sonrası aralığa geri kapanış + LTF CISD / FVG teyidi",
                    invalidation: "Manipülasyon fitilinin gövde kapanışıyla aşılması",
                    management: "Aralığın %50 orta noktası ilk kısmi hedef, karşıt uç ana hedef",
                    confirmations: ["CRT", "Range High/Low Sweep", "Re-Entry Close", "CISD"]
                ))
            case .mmxm:
                specs.append(StarterPlaybookSpec(
                    name: "MMXM · Smart Money Reversal",
                    summary: "Orijinal konsolidasyon sonrası HTF PD Array üzerinden MMBM / MMSM dönüşü",
                    conditions: "HTF önemli likidite alındı · Premium/Discount bölgesi içinde OTE veya FVG teması",
                    entryRules: "Displacement ile MSS/CISD onayı + düşük dirençli likidite koşusunda (LRLR) FVG / Breaker girişi",
                    invalidation: "SMR tepe/dip noktasının kırılması ve karşıt displacement oluşumu",
                    management: "Orijinal konsolidasyon ve karşıt dış likidite (BSL/SSL) kademeli hedeflenir",
                    confirmations: ["CISD", "MSS", "FVG", "Displacement", "OTE"]
                ))
            case .po3:
                specs.append(StarterPlaybookSpec(
                    name: "PO3 · Judas Swing Dağıtım",
                    summary: "Günlük veya seans açılış fiyatında manipülasyon (Judas) sonrası ana yön dağıtımı",
                    conditions: "Açılış fiyatı altında (Long) veya üstünde (Short) sahte kırılım ve likidite alımı",
                    entryRules: "Judas Swing sonrası açılış fiyatının geri kazanılması + güçlü displacement mumu ile giriş",
                    invalidation: "Judas manipülasyon fitilinin ötesinde kalıcı kapanış",
                    management: "Seans genişleme hedefi ve önceki gün yüksek/düşük (PDH/PDL) hedeflenir",
                    confirmations: ["Opening Price", "Liquidity Sweep", "Displacement", "MSS"]
                ))
            case .supplyDemand:
                specs.append(StarterPlaybookSpec(
                    name: "Supply & Demand · Fresh POI + BOS",
                    summary: "Inducement süpürmesi ardından test edilmemiş HTF Arz/Talep bölgesinden yapı yönlü giriş",
                    conditions: "HTF trend yönü net · Fresh (test edilmemiş) DBR/RBD bölgesi + önünde açık imbalance ve inducement",
                    entryRules: "Inducement likiditesi alındıktan sonra Fresh POI içinde LTF CHoCH / BOS onayı ile giriş",
                    invalidation: "POI bölgesinin dış sınırının gövde kapanışıyla ihlali",
                    management: "Son zayıf tepe/dip (Weak High/Low) ana hedef, 1.5R sonrası başabaş koruma",
                    confirmations: ["Fresh Zone", "BOS", "CHoCH", "Inducement", "HTF POI"]
                ))
            case .elliott:
                specs.append(StarterPlaybookSpec(
                    name: "Elliott Wave · 2→3 İtki Dalga Modeli",
                    summary: "Wave 2 Fibonacci düzeltmesi tamamlandığında yüksek ivmeli Wave 3 kırılımı",
                    conditions: "Net 5 dalgalık Wave 1 tamamlandı · Wave 2 düzeltmesi 0.50–0.786 Fib aralığında ve Wave 1 başlangıcını ihlal etmedi",
                    entryRules: "ABC düzeltme kanal kırılımı + momentum artışı ile Wave 3 başlangıcında giriş",
                    invalidation: "Wave 1 başlangıç seviyesinin (sıfır noktası) kırılması",
                    management: "1.618 Fibonacci uzatma ilk ana hedef, 2.618 uzatma izleyen parça hedefi",
                    confirmations: ["Wave 2 Retrace", "Wave 3 Breakout", "0.618 Fib", "1.618 Extension", "Invalidation Clear"]
                ))
            case .indicator:
                specs.append(StarterPlaybookSpec(
                    name: "Sistematik · VWAP + EMA + RSI Konfluens",
                    summary: "Trend filtresi, hacim/VWAP konumlanması ve momentum teyitli mekanik kurulum",
                    conditions: "Fiyat ana EMA trendi ve VWAP ile aynı tarafta · ATR yeterli volatilite aralığında",
                    entryRules: "VWAP / EMA geri çekilmesinde RSI uyumsuzluğu veya MACD kesişimi + hacim artışı ile giriş",
                    invalidation: "1.5× ATR stop veya VWAP / ana EMA ters yönlü kapanış",
                    management: "Sabit 2R–3R hedef veya karşıt momentum sinyali / ATR trailing stop",
                    confirmations: ["EMA Alignment", "VWAP Reclaim", "RSI Divergence", "Volume Spike"]
                ))
            case .custom:
                let title = profile.resolvedCustomName
                let confs = profile.customConfirmations.isEmpty ? method.defaultConfirmations : profile.customConfirmations
                specs.append(StarterPlaybookSpec(
                    name: title,
                    summary: "Kişisel \(title) strateji kurulumu ve disiplin şablonu",
                    conditions: "Piyasa bağlamı ve ana yön teyitli · Risk limiti günlük sınır içinde",
                    entryRules: "Birincil teyitler: \(confs.prefix(4).joined(separator: ", "))",
                    invalidation: "Kurulum tezini geçersiz kılan yapı kırılımı veya planlı stop seviyesi",
                    management: "Planlı R hedefine sadık kal; erken çıkış ve stop kaydırma yasak",
                    confirmations: Array(confs.prefix(5))
                ))
            }
        }
        return specs
    }

#if !SWIFT_PACKAGE
    static func starterChecklist(for profile: TraderProfile) -> ChecklistTemplate {
        var items: [ChecklistAnswer] = [
            ChecklistAnswer(label: "Günlük risk ve kayıp sınırı kontrol edildi", phase: "Öncesi"),
            ChecklistAnswer(label: "Ekonomik takvim / yüksek etkili haber saatleri incelendi", phase: "Öncesi")
        ]
        for method in profile.activeMethodologies {
            switch method {
            case .qt:
                items.append(ChecklistAnswer(label: "QT çeyrek döngüsü (Q1–Q4) ve True Open konumu doğrulandı", phase: "Öncesi"))
            case .ict:
                items.append(ChecklistAnswer(label: "Killzone zamanlaması, likidite süpürmesi ve FVG/MSS teyit edildi", phase: "Öncesi"))
            case .crt:
                items.append(ChecklistAnswer(label: "HTF CRT mum aralığı süpürmesi ve geri giriş kapanışı onaylandı", phase: "Öncesi"))
            case .mmxm:
                items.append(ChecklistAnswer(label: "MMXM fazı, likidite süpürmesi ve displacement onaylandı", phase: "Öncesi"))
            case .po3:
                items.append(ChecklistAnswer(label: "PO3 açılış fiyatı ve Judas manipülasyonu tamamlandı", phase: "Öncesi"))
            case .supplyDemand:
                items.append(ChecklistAnswer(label: "Fresh HTF POI, Inducement ve BOS/CHoCH teyit edildi", phase: "Öncesi"))
            case .elliott:
                items.append(ChecklistAnswer(label: "Dalga sayımı, Fibonacci bölgesi ve geçersiz kılma seviyesi net", phase: "Öncesi"))
            case .indicator:
                items.append(ChecklistAnswer(label: "EMA/VWAP trend filtresi, momentum ve hacim teyidi hizalı", phase: "Öncesi"))
            case .custom:
                items.append(ChecklistAnswer(label: "\(profile.resolvedCustomName) temel giriş şartları eksiksiz sağlandı", phase: "Öncesi"))
            }
        }
        items.append(ChecklistAnswer(label: "Stop-Loss ve hedef (TP) girişten önce sabitlendi", phase: "Öncesi"))
        items.append(ChecklistAnswer(label: "İşlem planına sadık kalındı ve ekran görüntüsü eklendi", phase: "Sonrası"))
        return ChecklistTemplate(name: "\(profile.combinationTitle) Kontrol Listesi", items: items)
    }
#endif

    static func dashboardStrategyCards(trades: [TradeRecord], profile: TraderProfile) -> [StrategyDashboardCard] {
        var cards: [StrategyDashboardCard] = []

        func makeCard(id: String, eyebrow: String, title: String, subset: [TradeRecord], accentKey: String, emptyHint: String) -> StrategyDashboardCard {
            guard !subset.isEmpty else {
                return StrategyDashboardCard(
                    id: id,
                    eyebrow: eyebrow,
                    title: title,
                    value: "Hazır",
                    subtitle: emptyHint,
                    accentKey: accentKey,
                    sampleCount: 0,
                    winRate: nil
                )
            }
            let p = AnalyticsEngine.performance(subset)
            let avgR = p.averageR.map { String(format: "%+.2fR", $0) } ?? "—"
            return StrategyDashboardCard(
                id: id,
                eyebrow: eyebrow,
                title: title,
                value: String(format: "%.0f%% WR", p.winRate),
                subtitle: "n = \(p.count) · Ort. \(avgR) · Uyum %\(Int(p.compliance.rounded()))",
                accentKey: accentKey,
                sampleCount: p.count,
                winRate: p.winRate
            )
        }

        for method in profile.activeMethodologies.prefix(4) {
            switch method {
            case .qt:
                let matching = trades.filter { $0.hasQT || $0.qt.enabled }
                cards.append(makeCard(
                    id: "strat-qt",
                    eyebrow: "QT · QUARTERLY THEORY",
                    title: L10n.tr("QT Döngü Performansı", en: "QT Cycle Performance"),
                    subset: matching,
                    accentKey: "mint",
                    emptyHint: L10n.tr("QT (AMDX/XAMD ve True Open) ile kaydedilen işlemler burada ölçülür", en: "Trades logged with QT (AMDX/XAMD & True Open) are measured here")
                ))
            case .ict:
                let matching = trades.filter { $0.confirmations.contains("FVG") || $0.confirmations.contains("MSS") || $0.confirmations.contains("Killzone") || $0.sweepValid }
                cards.append(makeCard(
                    id: "strat-ict",
                    eyebrow: "ICT",
                    title: L10n.tr("ICT Kurulum Performansı", en: "ICT Setup Performance"),
                    subset: matching,
                    accentKey: "cyan",
                    emptyHint: L10n.tr("Killzone, FVG ve MSS teyitli işlemleriniz burada ölçülür", en: "Trades with Killzone, FVG, and MSS confirmations are tracked here")
                ))
            case .crt:
                let matching = trades.filter { $0.hasCRT || $0.crt.enabled }
                cards.append(makeCard(
                    id: "strat-crt",
                    eyebrow: "CRT · CANDLE RANGE",
                    title: L10n.tr("CRT Aralık İsabeti", en: "CRT Range Performance"),
                    subset: matching,
                    accentKey: "blue",
                    emptyHint: L10n.tr("CRT aralığı ve geri giriş kayıtları burada ölçülür", en: "Trades logged with CRT range re-entries are measured here")
                ))
            case .mmxm:
                let matching = trades.filter { $0.hasMMXM || $0.mmxm.model != "None" }
                cards.append(makeCard(
                    id: "strat-mmxm",
                    eyebrow: "MMXM · MARKET MAKER",
                    title: "MMXM Model İsabeti",
                    subset: matching,
                    accentKey: "cyan",
                    emptyHint: "MMBM / MMSM kayıtları eklendikçe model başarısı hesaplanır"
                ))
            case .po3:
                let matching = trades.filter { $0.po3.valid || !$0.po3.phase.isEmpty && ($0.confirmations.contains("Opening Price") || $0.po3.valid) }
                cards.append(makeCard(
                    id: "strat-po3",
                    eyebrow: "PO3 · POWER OF THREE",
                    title: "PO3 Dağıtım Kalitesi",
                    subset: matching,
                    accentKey: "blue",
                    emptyHint: "Judas Swing & Distribution kayıtları burada takip edilir"
                ))
            case .supplyDemand:
                let matching = trades.filter { $0.supplyDemand.enabled }
                cards.append(makeCard(
                    id: "strat-sd",
                    eyebrow: "SUPPLY & DEMAND",
                    title: "Fresh POI & Yapı",
                    subset: matching,
                    accentKey: "amber",
                    emptyHint: "DBR/RBD & BOS/CHoCH işlemleriniz burada analiz edilir"
                ))
            case .elliott:
                let matching = trades.filter { $0.elliott.enabled }
                cards.append(makeCard(
                    id: "strat-ew",
                    eyebrow: "ELLIOTT WAVE",
                    title: "Dalga & Fib İsabeti",
                    subset: matching,
                    accentKey: "cyan",
                    emptyHint: "Wave 2/3/5 & ABC dalga kayıtları burada izlenir"
                ))
            case .indicator:
                let matching = trades.filter { $0.indicator.enabled }
                cards.append(makeCard(
                    id: "strat-ind",
                    eyebrow: "İNDİKATÖR / SİSTEMATİK",
                    title: "Konfluens Sinyal Gücü",
                    subset: matching,
                    accentKey: "blue",
                    emptyHint: "EMA / VWAP / RSI / MACD konfluens kayıtları burada ölçülür"
                ))
            case .custom:
                let matching = trades.filter { $0.customStrategy.enabled }
                cards.append(makeCard(
                    id: "strat-custom",
                    eyebrow: "ÖZEL STRATEJİ",
                    title: profile.resolvedCustomName,
                    subset: matching,
                    accentKey: "mint",
                    emptyHint: "\(profile.resolvedCustomName) ile işaretlenen işlemler burada izlenir"
                ))
            }
        }

        // Fill up to 3 balanced cards with Top Confirmation & Discipline Lift when user selected 1–2 frameworks
        if cards.count < 3 {
            let allowed = Set(curatedConfirmations(for: profile))
            var confBuckets: [String: [TradeRecord]] = [:]
            for t in trades {
                for c in t.confirmations where allowed.isEmpty || allowed.contains(c) {
                    confBuckets[c, default: []].append(t)
                }
            }
            if let best = confBuckets
                .map({ (name: $0.key, perf: AnalyticsEngine.performance($0.value)) })
                .filter({ $0.perf.count >= 2 })
                .max(by: { ($0.perf.averageR ?? $0.perf.expectancy) < ($1.perf.averageR ?? $1.perf.expectancy) }) {
                let avgR = best.perf.averageR.map { String(format: "%+.2fR", $0) } ?? "—"
                cards.append(StrategyDashboardCard(
                    id: "strat-top-conf",
                    eyebrow: "EN GÜÇLÜ TEYİT",
                    title: best.name,
                    value: String(format: "%.0f%% WR", best.perf.winRate),
                    subtitle: "n = \(best.perf.count) · Ort. \(avgR)",
                    accentKey: "mint",
                    sampleCount: best.perf.count,
                    winRate: best.perf.winRate
                ))
            } else {
                cards.append(StrategyDashboardCard(
                    id: "strat-top-conf",
                    eyebrow: "KİŞİSEL TEYİT LİSTESİ",
                    title: "\(curatedConfirmations(for: profile).count) Aktif Teyit",
                    value: profile.tradingStyle.defaultEntryTimeframe,
                    subtitle: "\(profile.marketFocus.rawValue) · \(profile.tradingStyle.rawValue)",
                    accentKey: "cyan",
                    sampleCount: 0,
                    winRate: nil
                ))
            }
        }

        if cards.count < 3 {
            let compliant = trades.filter(\.compliant)
            let broken = trades.filter { !$0.compliant }
            if !compliant.isEmpty {
                let cp = AnalyticsEngine.performance(compliant)
                let bp = AnalyticsEngine.performance(broken)
                let delta = cp.winRate - bp.winRate
                cards.append(StrategyDashboardCard(
                    id: "strat-discipline",
                    eyebrow: "PLANA UYUM AVANTAJI",
                    title: "Disiplin Etkisi",
                    value: broken.isEmpty ? String(format: "%.0f%% Uyum", cp.winRate) : String(format: "%+.0f puan WR", delta),
                    subtitle: "Kurallı n = \(cp.count) · İhlal n = \(bp.count)",
                    accentKey: delta >= 0 ? "mint" : "amber",
                    sampleCount: cp.count,
                    winRate: cp.winRate
                ))
            } else {
                cards.append(StrategyDashboardCard(
                    id: "strat-style",
                    eyebrow: "HESAP & RİSK PROFİLİ",
                    title: profile.accountStyle.rawValue,
                    value: profile.tradingStyle.rawValue,
                    subtitle: profile.marketFocus.subtitle,
                    accentKey: "blue",
                    sampleCount: 0,
                    winRate: nil
                ))
            }
        }

        return cards
    }
}
