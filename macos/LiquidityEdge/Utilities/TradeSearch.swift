import Foundation

enum TradeSearch {
    private static let haystackCache: NSCache<NSString, NSString> = {
        let cache = NSCache<NSString, NSString>()
        // Sized above 50,000 trades to avoid LRU cache thrashing on large historical journals.
        cache.countLimit = 65_536
        return cache
    }()

    @inline(__always)
    private static func fnv1aMix(_ hash: inout UInt64, _ string: String) {
        for byte in string.utf8 {
            hash ^= UInt64(byte)
            hash &*= 0x100000001B3
        }
        hash ^= 0xFF
        hash &*= 0x100000001B3
    }

    private static func contentSignature(for trade: TradeRecord) -> String {
        var h: UInt64 = 0xCBF29CE484222325
        fnv1aMix(&h, trade.instrument)
        fnv1aMix(&h, trade.direction)
        fnv1aMix(&h, trade.session)
        fnv1aMix(&h, trade.setupName)
        fnv1aMix(&h, trade.grade)
        fnv1aMix(&h, trade.bias)
        fnv1aMix(&h, trade.biasRelation)
        fnv1aMix(&h, trade.narrative)
        fnv1aMix(&h, trade.newsDriver)
        fnv1aMix(&h, trade.qt.profile)
        fnv1aMix(&h, trade.qt.trueOpenAnchor)
        fnv1aMix(&h, trade.qt.trueOpenLocation)
        fnv1aMix(&h, trade.qt.dailyQuarter)
        fnv1aMix(&h, trade.qt.higherQuarter)
        if trade.supplyDemand.enabled { fnv1aMix(&h, trade.supplyDemand.zoneType); fnv1aMix(&h, trade.supplyDemand.freshness); fnv1aMix(&h, trade.supplyDemand.structure) }
        if trade.elliott.enabled { fnv1aMix(&h, trade.elliott.pattern); fnv1aMix(&h, trade.elliott.wave); fnv1aMix(&h, trade.elliott.fibLevel) }
        if trade.indicator.enabled { fnv1aMix(&h, trade.indicator.primaryIndicator); fnv1aMix(&h, trade.indicator.signalType) }
        if trade.customStrategy.enabled { fnv1aMix(&h, trade.customStrategy.modelName); fnv1aMix(&h, trade.customStrategy.phaseOrTrigger) }
        fnv1aMix(&h, trade.entryTimeframe)
        fnv1aMix(&h, trade.drawOnLiquidity)
        fnv1aMix(&h, trade.notes.thesis)
        fnv1aMix(&h, trade.notes.lesson)
        fnv1aMix(&h, trade.classification.rawValue)
        fnv1aMix(&h, trade.isBreakeven ? "be" : "nb")
        fnv1aMix(&h, L10n.isEnglish ? "en" : "tr")
        for item in trade.tags { fnv1aMix(&h, item) }
        for item in trade.brokenRules { fnv1aMix(&h, item) }
        for item in trade.confirmations { fnv1aMix(&h, item) }
        for item in trade.emotional.emotions { fnv1aMix(&h, item) }
        return "\(trade.id.uuidString)-\(String(h, radix: 16))"
    }

    static func cachedHaystack(for trade: TradeRecord) -> String {
        let key = contentSignature(for: trade) as NSString
        if let hit = haystackCache.object(forKey: key) {
            return hit as String
        }
        let aliases = trade.instrument.uppercased() == "XAUUSD" ? "gold altin xauusd" : trade.instrument
        var parts: [String] = []
        parts.reserveCapacity(32 + trade.tags.count + trade.brokenRules.count * 2 + trade.confirmations.count * 2 + trade.emotional.emotions.count * 2)
        parts.append(trade.instrument)
        parts.append(aliases)
        parts.append(trade.direction)
        parts.append(L10n.text(trade.direction))
        parts.append(trade.session)
        parts.append(L10n.text(trade.session))
        parts.append(trade.setupName)
        parts.append(trade.grade)
        parts.append(trade.bias)
        parts.append(trade.biasRelation)
        parts.append(trade.narrative)
        parts.append(trade.newsDriver)
        parts.append(trade.qt.profile)
        parts.append(trade.qt.trueOpenAnchor)
        parts.append(trade.qt.trueOpenLocation)
        parts.append(trade.qt.dailyQuarter)
        parts.append(trade.qt.higherQuarter)
        if trade.supplyDemand.enabled {
            parts.append("supply demand sd \(trade.supplyDemand.zoneType) \(trade.supplyDemand.freshness) \(trade.supplyDemand.structure)")
        }
        if trade.elliott.enabled {
            parts.append("elliott wave \(trade.elliott.pattern) \(trade.elliott.wave) \(trade.elliott.fibLevel) \(trade.elliott.degree)")
        }
        if trade.indicator.enabled {
            parts.append("indicator indikatör \(trade.indicator.primaryIndicator) \(trade.indicator.signalType)")
        }
        if trade.customStrategy.enabled {
            parts.append(trade.customStrategy.modelName)
            parts.append(trade.customStrategy.phaseOrTrigger)
            parts.append(contentsOf: trade.customStrategy.confluences)
        }
        parts.append(trade.entryTimeframe)
        parts.append(trade.drawOnLiquidity)
        parts.append(trade.notes.thesis)
        parts.append(trade.notes.lesson)
        parts.append(trade.classification.rawValue)
        parts.append(L10n.text(trade.classification.rawValue))
        if trade.isBreakevenOutcome { parts.append("breakeven be basabas başabaş") }
        parts.append(contentsOf: trade.tags)
        for item in trade.brokenRules { parts.append(item); parts.append(L10n.text(item)) }
        for item in trade.confirmations { parts.append(item); parts.append(L10n.text(item)) }
        for item in trade.emotional.emotions { parts.append(item); parts.append(L10n.text(item)) }
        let normalized = normalize(parts.joined(separator: " "))
        haystackCache.setObject(normalized as NSString, forKey: key)
        return normalized
    }

    static func prewarm(_ trades: [TradeRecord]) {
        guard !trades.isEmpty else { return }
        if trades.count >= 64 {
            DispatchQueue.concurrentPerform(iterations: trades.count) { i in
                _ = cachedHaystack(for: trades[i])
            }
        } else {
            for t in trades { _ = cachedHaystack(for: t) }
        }
    }

    /// Fast ASCII + Turkish normalizer; avoids heavy ICU diacritic folding on 99% of trade records.
    private static func normalize(_ value: String) -> String {
        var out: [UInt8] = []
        out.reserveCapacity(value.utf8.count)
        for scalar in value.unicodeScalars {
            let v = scalar.value
            if v < 0x80 {
                // Fast ASCII lowercase
                out.append((v >= 65 && v <= 90) ? UInt8(v + 32) : UInt8(v))
            } else {
                switch v {
                case 0x0130, 0x0131: out.append(0x69) // İ, ı -> i
                case 0x011E, 0x011F: out.append(0x67) // Ğ, ğ -> g
                case 0x015E, 0x015F: out.append(0x73) // Ş, ş -> s
                case 0x00D6, 0x00F6: out.append(0x6F) // Ö, ö -> o
                case 0x00DC, 0x00FC: out.append(0x75) // Ü, ü -> u
                case 0x00C7, 0x00E7: out.append(0x63) // Ç, ç -> c
                default:
                    // Fallback to full ICU diacritic folding for any other Unicode script
                    return value.lowercased().replacingOccurrences(of: "ı", with: "i").folding(options: .diacriticInsensitive, locale: L10n.locale)
                }
            }
        }
        return String(decoding: out, as: UTF8.self)
    }

    private struct SpecialPhrase {
        let tokens: [String]
        let predicate: (TradeRecord) -> Bool
    }

    private static let specialPhrases: [SpecialPhrase] = [
        SpecialPhrase(tokens: ["kuralsiz", "kazanc"]) { $0.classification == .invalidWinner },
        SpecialPhrase(tokens: ["kuralsiz", "zarar"]) { $0.classification == .invalidLoser },
        SpecialPhrase(tokens: ["kuralli", "kazanc"]) { $0.classification == .validWinner },
        SpecialPhrase(tokens: ["kuralli", "zarar"]) { $0.classification == .validLoser },
        SpecialPhrase(tokens: ["yalniz", "crt"]) { $0.hasCRT && !$0.hasSSMT && !$0.hasTSMO && !$0.hasQT && !$0.hasMMXM },
        SpecialPhrase(tokens: ["ssmt", "yok"]) { !$0.hasSSMT },
        SpecialPhrase(tokens: ["tsmo", "yok"]) { !$0.hasTSMO },
        SpecialPhrase(tokens: ["kuralli"]) { $0.compliant },
        SpecialPhrase(tokens: ["kuralsiz"]) { !$0.compliant },
        SpecialPhrase(tokens: ["breakeven"]) { $0.isBreakevenOutcome },
        SpecialPhrase(tokens: ["basabas"]) { $0.isBreakevenOutcome },
        SpecialPhrase(tokens: ["be"]) { $0.isBreakevenOutcome },
        SpecialPhrase(tokens: ["kazanc"]) { $0.isWin },
        SpecialPhrase(tokens: ["zarar"]) { $0.isLoss },
        SpecialPhrase(tokens: ["invalid", "winner"]) { $0.classification == .invalidWinner },
        SpecialPhrase(tokens: ["invalid", "loser"]) { $0.classification == .invalidLoser },
        SpecialPhrase(tokens: ["valid", "winner"]) { $0.classification == .validWinner },
        SpecialPhrase(tokens: ["valid", "loser"]) { $0.classification == .validLoser },
        SpecialPhrase(tokens: ["crt", "only"]) { $0.hasCRT && !$0.hasSSMT && !$0.hasTSMO && !$0.hasQT && !$0.hasMMXM },
        SpecialPhrase(tokens: ["no", "ssmt"]) { !$0.hasSSMT },
        SpecialPhrase(tokens: ["no", "tsmo"]) { !$0.hasTSMO },
        SpecialPhrase(tokens: ["ssmt"]) { $0.hasSSMT },
        SpecialPhrase(tokens: ["tsmo"]) { $0.hasTSMO },
        SpecialPhrase(tokens: ["crt"]) { $0.hasCRT },
        SpecialPhrase(tokens: ["qt"]) { $0.qt.enabled },
        SpecialPhrase(tokens: ["mmxm"]) { $0.mmxm.model != "None" },
        SpecialPhrase(tokens: ["loser"]) { $0.isLoss },
        SpecialPhrase(tokens: ["winner"]) { $0.isWin }
    ]

    struct PreparedQuery {
        let predicates: [(TradeRecord) -> Bool]
        let remainingTokens: [String]
        let isEmpty: Bool

        init(_ raw: String) {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else {
                predicates = []; remainingTokens = []; isEmpty = true
                return
            }
            var tokens = TradeSearch.normalize(trimmed).split(whereSeparator: { $0.isWhitespace }).map(String.init)
            var matched: [(TradeRecord) -> Bool] = []
            for phrase in TradeSearch.specialPhrases {
                let pCount = phrase.tokens.count
                guard tokens.count >= pCount else { continue }
                for start in 0...(tokens.count - pCount) {
                    var ok = true
                    for offset in 0..<pCount where tokens[start + offset] != phrase.tokens[offset] { ok = false; break }
                    if ok {
                        matched.append(phrase.predicate)
                        tokens.removeSubrange(start..<(start + pCount))
                        break
                    }
                }
            }
            predicates = matched
            remainingTokens = tokens
            isEmpty = false
        }

        func matches(_ trade: TradeRecord) -> Bool {
            guard !isEmpty else { return true }
            for pred in predicates where !pred(trade) { return false }
            guard !remainingTokens.isEmpty else { return true }
            let haystack = TradeSearch.cachedHaystack(for: trade)
            for token in remainingTokens {
                if haystack.range(of: token, options: [.literal]) == nil { return false }
            }
            return true
        }
    }

    /// Fast batch filter for large journals (avoids repeated query preparation).
    static func filter(_ trades: [TradeRecord], query: String) -> [TradeRecord] {
        let prepared = PreparedQuery(query)
        guard !prepared.isEmpty else { return trades }
        return trades.filter { prepared.matches($0) }
    }

    static func matches(_ trade: TradeRecord, query: String) -> Bool {
        PreparedQuery(query).matches(trade)
    }
}
struct TradeFilter: Hashable {
    var query = ""
    var from: Date?, to: Date?
    var facets: [AnalysisDimension: String] = [:]
    var isEmpty: Bool {
        query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && from == nil && to == nil && facets.values.allSatisfy(\.isEmpty)
    }
    func apply(_ trades: [TradeRecord], calendar: Calendar) -> [TradeRecord] {
        let prepared = TradeSearch.PreparedQuery(query)
        let startBound = from.map { calendar.startOfDay(for: $0) }
        let endBound = to.flatMap { calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: $0)) }
        let activeFacets = facets.filter { !$0.value.isEmpty }
        if prepared.isEmpty && startBound == nil && endBound == nil && activeFacets.isEmpty { return trades }
        return trades.filter { t in
            if let startBound, t.date < startBound { return false }
            if let endBound, t.date >= endBound { return false }
            guard prepared.matches(t) else { return false }
            return activeFacets.allSatisfy { dimension, value in dimension.keys(t, calendar: calendar).contains(value) }
        }
    }
}
