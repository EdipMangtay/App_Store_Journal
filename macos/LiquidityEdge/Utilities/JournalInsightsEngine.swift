import Foundation

/// Pure deterministic Journal Insights engine.
/// Generates grounded factual summary cards and statistical breakdowns strictly from selected records.
/// Zero AI, zero chatbot simulation, zero predictions, zero financial action recommendations.
enum JournalInsightsEngine {

    enum InsightCategory: String, CaseIterable, Identifiable {
        case activity = "Activity"
        case sessions = "Sessions"
        case discipline = "Discipline"
        case timing = "Duration"
        case review = "Review"
        case strategies = "Strategies"
        case costs = "Costs"
        case quality = "Data Quality"

        var id: String { rawValue }
        var displayName: String {
            switch self {
            case .activity: return L10n.tr("Kayıt Özeti", en: "Activity")
            case .sessions: return L10n.tr("Seans Dağılımı", en: "Sessions")
            case .discipline: return L10n.tr("Kural Uyumu", en: "Rule Adherence")
            case .timing: return L10n.tr("Pozisyon Süresi", en: "Holding Duration")
            case .review: return L10n.tr("İnceleme Durumu", en: "Review Completion")
            case .strategies: return L10n.tr("Strateji Kullanımı", en: "Strategies")
            case .costs: return L10n.tr("Komisyon ve Masraflar", en: "Commissions & Fees")
            case .quality: return L10n.tr("Kayıt Kalitesi", en: "Record Quality")
            }
        }
    }

    struct JournalInsightCard: Identifiable, Equatable {
        let id: String
        let category: InsightCategory
        let headline: String
        let detail: String
        let metricBadge: String
        let sampleSize: Int
        let periodLabel: String
        let matchingTradeIDs: [UUID]
    }

    struct TagFrequencyItem: Identifiable, Equatable {
        let id: String
        let tag: String
        let count: Int
        let netPnL: Double
        let winRate: Double
        let tradeIDs: [UUID]
    }

    struct MissingInfoItem: Identifiable, Equatable {
        let id: String
        let label: String
        let count: Int
        let sharePct: Double
        let tradeIDs: [UUID]
    }

    struct RecordQualitySummary: Equatable {
        var totalTrades: Int = 0
        var reviewedCount: Int = 0
        var withNotesCount: Int = 0
        var withRiskCount: Int = 0
        var withExitDateCount: Int = 0
        var withScreenshotsCount: Int = 0
        var completenessPercent: Double = 0
        var formulaDescription: String = ""
        var missingItems: [MissingInfoItem] = []
    }

    struct InsightsReport: Equatable {
        var periodLabel: String = ""
        var sampleSize: Int = 0
        var cards: [JournalInsightCard] = []
        var monthlySummaries: [MonthlyProcess] = []
        var instrumentBreakdown: [MetricGroup] = []
        var strategyBreakdown: [MetricGroup] = []
        var sessionBreakdown: [MetricGroup] = []
        var ruleAdherenceCompliant: Performance = Performance()
        var ruleAdherenceViolated: Performance = Performance()
        var topMistakes: [MetricGroup] = []
        var tagFrequencies: [TagFrequencyItem] = []
        var recordQuality: RecordQualitySummary = RecordQualitySummary()
    }

    static func generate(
        trades: [TradeRecord],
        tradeReviews: [UUID: TradeRetrospectiveReview],
        screenshotCountsByTrade: [UUID: Int],
        currency: String,
        calendar: Calendar
    ) -> InsightsReport {
        let ordered = AnalyticsEngine.ordered(trades)
        guard let first = ordered.first, let last = ordered.last else {
            return InsightsReport(
                periodLabel: L10n.tr("Seçili aralıkta kayıt yok", en: "No records in selected period"),
                sampleSize: 0
            )
        }

        let firstDate = first.date
        let lastDate = last.realizedDate
        let fmt = DateFormatter()
        fmt.calendar = calendar
        fmt.timeZone = calendar.timeZone
        fmt.locale = L10n.activeLocale
        fmt.dateStyle = .medium
        fmt.timeStyle = .none
        let periodLabel = "\(fmt.string(from: firstDate)) – \(fmt.string(from: lastDate))"

        let perf = AnalyticsEngine.performance(ordered)
        let monthly = AnalyticsEngine.monthlyProcess(ordered, calendar: calendar)
        let instruments = AnalyticsEngine.groups(ordered, by: .instrument, calendar: calendar)
            .sorted { $0.performance.count == $1.performance.count ? $0.name < $1.name : $0.performance.count > $1.performance.count }
        let strategies = AnalyticsEngine.groups(ordered, by: .setup, calendar: calendar)
            .sorted { $0.performance.count == $1.performance.count ? $0.name < $1.name : $0.performance.count > $1.performance.count }
        let sessions = AnalyticsEngine.groups(ordered, by: .session, calendar: calendar)
            .sorted { $0.performance.count == $1.performance.count ? $0.name < $1.name : $0.performance.count > $1.performance.count }
        let mistakes = AnalyticsEngine.mistakes(ordered)
            .sorted { $0.performance.count == $1.performance.count ? $0.name < $1.name : $0.performance.count > $1.performance.count }

        let compliantTrades = ordered.filter(\.compliant)
        let violatedTrades = ordered.filter { !$0.compliant }
        let compliantPerf = AnalyticsEngine.performance(compliantTrades)
        let violatedPerf = AnalyticsEngine.performance(violatedTrades)

        // Review completion & missing information audit (O(N) set lookup, avoiding quadratic scans on 50k+ journals)
        var reviewedTrades: [TradeRecord] = []
        var unreviewedTrades: [TradeRecord] = []
        reviewedTrades.reserveCapacity(ordered.count)
        unreviewedTrades.reserveCapacity(ordered.count)
        for t in ordered {
            let isRev: Bool
            if let rev = tradeReviews[t.id], rev.isCompleted {
                isRev = true
            } else {
                isRev = !t.notes.lesson.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    && !t.notes.thesis.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            }
            if isRev { reviewedTrades.append(t) } else { unreviewedTrades.append(t) }
        }
        let missingExit = ordered.filter { $0.exitDate == nil }
        let missingRisk = ordered.filter { ($0.riskDollars ?? 0) <= 0 && $0.rMultiple == nil }
        let missingNotes = ordered.filter {
            $0.notes.thesis.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                && $0.notes.lesson.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        let missingShots = ordered.filter { (screenshotCountsByTrade[$0.id] ?? 0) == 0 }

        let totalN = ordered.count
        let withNotes = totalN - missingNotes.count
        let withRisk = totalN - missingRisk.count
        let withExit = totalN - missingExit.count
        let withShots = totalN - missingShots.count

        // Transparent completeness score: average of 5 factual fields across selected trades
        let checksPassed = reviewedTrades.count + withNotes + withRisk + withExit + withShots
        let totalChecks = totalN * 5
        let completenessPct = totalChecks > 0 ? (Double(checksPassed) / Double(totalChecks)) * 100.0 : 0.0

        let missingItems: [MissingInfoItem] = [
            MissingInfoItem(id: "unreviewed", label: L10n.tr("İncelenmemiş işlemler", en: "Unreviewed trades"), count: unreviewedTrades.count, sharePct: Double(unreviewedTrades.count) / Double(totalN) * 100, tradeIDs: unreviewedTrades.map(\.id)),
            MissingInfoItem(id: "no-notes", label: L10n.tr("Not/gerekçe eksik", en: "Missing trade rationale/notes"), count: missingNotes.count, sharePct: Double(missingNotes.count) / Double(totalN) * 100, tradeIDs: missingNotes.map(\.id)),
            MissingInfoItem(id: "no-risk", label: L10n.tr("Risk tutarı veya R eksik", en: "Missing risk amount or R"), count: missingRisk.count, sharePct: Double(missingRisk.count) / Double(totalN) * 100, tradeIDs: missingRisk.map(\.id)),
            MissingInfoItem(id: "no-exit", label: L10n.tr("Çıkış zamanı eksik", en: "Missing exit timestamp"), count: missingExit.count, sharePct: Double(missingExit.count) / Double(totalN) * 100, tradeIDs: missingExit.map(\.id)),
            MissingInfoItem(id: "no-shots", label: L10n.tr("Ekran görüntüsü eklenmemiş", en: "No screenshot attached"), count: missingShots.count, sharePct: Double(missingShots.count) / Double(totalN) * 100, tradeIDs: missingShots.map(\.id))
        ]

        let quality = RecordQualitySummary(
            totalTrades: totalN,
            reviewedCount: reviewedTrades.count,
            withNotesCount: withNotes,
            withRiskCount: withRisk,
            withExitDateCount: withExit,
            withScreenshotsCount: withShots,
            completenessPercent: completenessPct,
            formulaDescription: "\(checksPassed) / \(totalChecks) × 100 = \(String(format: "%.1f%%", completenessPct))",
            missingItems: missingItems
        )

        // Tag frequencies
        var tagBuckets: [String: [TradeRecord]] = [:]
        for t in ordered {
            for tag in Set(t.tags) where !tag.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                tagBuckets[tag, default: []].append(t)
            }
        }
        let tagFrequencies: [TagFrequencyItem] = tagBuckets.map { tag, list in
            let tp = AnalyticsEngine.performance(list)
            return TagFrequencyItem(id: tag, tag: tag, count: list.count, netPnL: tp.netPnL, winRate: tp.winRate, tradeIDs: list.map(\.id))
        }.sorted { $0.count == $1.count ? $0.tag < $1.tag : $0.count > $1.count }

        // Build grounded factual insight cards (each linked directly to exact matchingTradeIDs)
        var cards: [JournalInsightCard] = []

        // 1. Total recorded trades
        cards.append(JournalInsightCard(
            id: "total-trades",
            category: .activity,
            headline: L10n.tr(
                "Seçili dönemde \(totalN) işlem kaydedildi.",
                en: "\(totalN) trades were recorded during the selected period."
            ),
            detail: L10n.tr(
                "\(perf.wins) kazanç, \(perf.losses) zarar, \(perf.breakevens) başabaş · Gerçekleşen net sonuç: \(formatMoney(perf.netPnL, currency: currency)).",
                en: "\(perf.wins) wins, \(perf.losses) losses, \(perf.breakevens) breakeven · Combined realized net result: \(formatMoney(perf.netPnL, currency: currency))."
            ),
            metricBadge: "n = \(totalN)",
            sampleSize: totalN,
            periodLabel: periodLabel,
            matchingTradeIDs: ordered.map(\.id)
        ))

        // 2. Most frequent session share
        if let topSession = sessions.first, topSession.performance.count > 0 {
            let pct = Int((Double(topSession.performance.count) / Double(totalN) * 100.0).rounded())
            let sessionTrades = ordered.filter { ($0.session.isEmpty ? "Unspecified" : $0.session) == topSession.name }
            cards.append(JournalInsightCard(
                id: "top-session",
                category: .sessions,
                headline: L10n.tr(
                    "\(topSession.name) işlemleri seçili günlük kayıtlarının %\(pct)'ini oluşturdu.",
                    en: "\(topSession.name) trades represented \(pct)% of the selected journal records."
                ),
                detail: L10n.tr(
                    "\(topSession.performance.count) / \(totalN) işlem · Kazanma oranı %\(String(format: "%.1f", topSession.performance.winRate)) · Net \(formatMoney(topSession.performance.netPnL, currency: currency)).",
                    en: "\(topSession.performance.count) of \(totalN) trades · Win rate \(String(format: "%.1f", topSession.performance.winRate))% · Net \(formatMoney(topSession.performance.netPnL, currency: currency))."
                ),
                metricBadge: "\(pct)%",
                sampleSize: topSession.performance.count,
                periodLabel: periodLabel,
                matchingTradeIDs: sessionTrades.map(\.id)
            ))
        }

        // 3. Rule violations combined net PnL
        if !violatedTrades.isEmpty {
            cards.append(JournalInsightCard(
                id: "rule-violations",
                category: .discipline,
                headline: L10n.tr(
                    "Kural ihlali olarak etiketlenen \(violatedTrades.count) işlem toplam \(formatMoney(violatedPerf.netPnL, currency: currency)) net sonuç kaydetti.",
                    en: "Trades tagged as rule violations recorded a combined net result of \(formatMoney(violatedPerf.netPnL, currency: currency))."
                ),
                detail: L10n.tr(
                    "\(violatedTrades.count) ihlalli işlem (tüm kayıtların %\(String(format: "%.1f", Double(violatedTrades.count) / Double(totalN) * 100))) · Kurallı \(compliantTrades.count) işlemin net sonucu \(formatMoney(compliantPerf.netPnL, currency: currency)).",
                    en: "\(violatedTrades.count) rule-violation trades (\(String(format: "%.1f", Double(violatedTrades.count) / Double(totalN) * 100))% of records) · \(compliantTrades.count) plan-compliant trades totaled \(formatMoney(compliantPerf.netPnL, currency: currency))."
                ),
                metricBadge: formatMoney(violatedPerf.netPnL, currency: currency),
                sampleSize: violatedTrades.count,
                periodLabel: periodLabel,
                matchingTradeIDs: violatedTrades.map(\.id)
            ))
        }

        // 4. Average holding duration
        let withDuration = ordered.filter { $0.duration != nil && ($0.duration ?? -1) >= 0 }
        if let avgDur = perf.averageDuration, !withDuration.isEmpty {
            let mins = Int((avgDur / 60.0).rounded())
            cards.append(JournalInsightCard(
                id: "avg-duration",
                category: .timing,
                headline: L10n.tr(
                    "Kayıtlı ortalama pozisyon tutma süreniz \(mins) dakika oldu.",
                    en: "Your recorded average holding duration was \(mins) minutes."
                ),
                detail: L10n.tr(
                    "Çıkış zamanı kaydedilen \(withDuration.count) / \(totalN) işlem üzerinden hesaplandı.",
                    en: "Computed from \(withDuration.count) of \(totalN) trades with recorded exit timestamps."
                ),
                metricBadge: L10n.tr("\(mins) dk", en: "\(mins) min"),
                sampleSize: withDuration.count,
                periodLabel: periodLabel,
                matchingTradeIDs: withDuration.map(\.id)
            ))
        }

        // 5. Unreviewed trade count
        if !unreviewedTrades.isEmpty {
            cards.append(JournalInsightCard(
                id: "unreviewed-count",
                category: .review,
                headline: L10n.tr(
                    "\(unreviewedTrades.count) işlem henüz incelenmedi.",
                    en: "\(unreviewedTrades.count) trades have not yet been reviewed."
                ),
                detail: L10n.tr(
                    "İnceleme tamamlanma oranı: %\(String(format: "%.1f", Double(reviewedTrades.count) / Double(totalN) * 100)) (\(reviewedTrades.count) / \(totalN)).",
                    en: "Review completion rate: \(String(format: "%.1f", Double(reviewedTrades.count) / Double(totalN) * 100))% (\(reviewedTrades.count) of \(totalN))."
                ),
                metricBadge: "\(unreviewedTrades.count)",
                sampleSize: unreviewedTrades.count,
                periodLabel: periodLabel,
                matchingTradeIDs: unreviewedTrades.map(\.id)
            ))
        }

        // 6. Most frequently used strategy
        if let topStrategy = strategies.first, topStrategy.performance.count > 0 {
            let matching = ordered.filter { $0.setupName == topStrategy.name }
            cards.append(JournalInsightCard(
                id: "top-strategy",
                category: .strategies,
                headline: L10n.tr(
                    "En sık kullanılan kayıtlı stratejiniz \(topStrategy.name) oldu.",
                    en: "Your most frequently used recorded strategy was \(topStrategy.name)."
                ),
                detail: L10n.tr(
                    "\(topStrategy.performance.count) kayıt · Kazanma oranı %\(String(format: "%.1f", topStrategy.performance.winRate)) · Toplam net \(formatMoney(topStrategy.performance.netPnL, currency: currency)).",
                    en: "\(topStrategy.performance.count) records · Win rate \(String(format: "%.1f", topStrategy.performance.winRate))% · Net \(formatMoney(topStrategy.performance.netPnL, currency: currency))."
                ),
                metricBadge: "n = \(topStrategy.performance.count)",
                sampleSize: topStrategy.performance.count,
                periodLabel: periodLabel,
                matchingTradeIDs: matching.map(\.id)
            ))
        }

        // 7. Total commission & fee costs
        let feeTrades = ordered.filter { $0.fees > 0 }
        cards.append(JournalInsightCard(
            id: "total-commissions",
            category: .costs,
            headline: L10n.tr(
                "Kayıtlı komisyon ve işlem masraflarınız toplam \(formatMoney(perf.totalFees, currency: currency)) tuttu.",
                en: "Your recorded commission costs totaled \(formatMoney(perf.totalFees, currency: currency))."
            ),
            detail: L10n.tr(
                "Masraf kaydedilen \(feeTrades.count) işlem · İşlem başı ortalama \(formatMoney(totalN > 0 ? perf.totalFees / Double(totalN) : 0, currency: currency)).",
                en: "\(feeTrades.count) trades with recorded fees · Average \(formatMoney(totalN > 0 ? perf.totalFees / Double(totalN) : 0, currency: currency)) per trade."
            ),
            metricBadge: formatMoney(perf.totalFees, currency: currency),
            sampleSize: feeTrades.isEmpty ? totalN : feeTrades.count,
            periodLabel: periodLabel,
            matchingTradeIDs: feeTrades.isEmpty ? ordered.map(\.id) : feeTrades.map(\.id)
        ))

        // 8. Record quality summary card
        cards.append(JournalInsightCard(
            id: "record-quality",
            category: .quality,
            headline: L10n.tr(
                "Günlük kayıt bütünlüğü %\(String(format: "%.0f", completenessPct)) düzeyinde (\(checksPassed)/\(totalChecks) alan dolu).",
                en: "Journal record completeness is \(String(format: "%.0f", completenessPct))% (\(checksPassed) of \(totalChecks) factual fields recorded)."
            ),
            detail: L10n.tr(
                "Notlu: \(withNotes) · Riskli: \(withRisk) · Çıkış zamanlı: \(withExit) · Görselli: \(withShots) · İncelenmiş: \(reviewedTrades.count).",
                en: "With notes: \(withNotes) · With risk: \(withRisk) · With exit time: \(withExit) · With screenshots: \(withShots) · Reviewed: \(reviewedTrades.count)."
            ),
            metricBadge: "\(String(format: "%.0f", completenessPct))%",
            sampleSize: totalN,
            periodLabel: periodLabel,
            matchingTradeIDs: ordered.map(\.id)
        ))

        return InsightsReport(
            periodLabel: periodLabel,
            sampleSize: totalN,
            cards: cards,
            monthlySummaries: monthly,
            instrumentBreakdown: instruments,
            strategyBreakdown: strategies,
            sessionBreakdown: sessions,
            ruleAdherenceCompliant: compliantPerf,
            ruleAdherenceViolated: violatedPerf,
            topMistakes: mistakes,
            tagFrequencies: tagFrequencies,
            recordQuality: quality
        )
    }

    private static func formatMoney(_ value: Double, currency: String) -> String {
        let nf = NumberFormatter()
        nf.numberStyle = .currency
        nf.currencyCode = currency
        nf.locale = L10n.activeLocale
        nf.maximumFractionDigits = 2
        return nf.string(from: NSNumber(value: value)) ?? String(format: "%.2f %@", value, currency)
    }
}
