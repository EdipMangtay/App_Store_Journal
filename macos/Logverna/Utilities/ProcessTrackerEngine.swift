import Foundation

/// Pure deterministic Process & Discipline Tracker + Behavior & Reflection Summary engine.
/// Computes factual completion percentages with transparent calculation formulas.
/// Never interprets scores as trade quality predictions, profit probabilities, market edge, or psychological diagnoses.
enum ProcessTrackerEngine {

    static let defaultRules: [ProcessRuleDefinition] = [
        ProcessRuleDefinition(id: UUID(uuidString: "10000000-0000-0000-0000-000000000001")!, title: "Completed journal entry", kind: "completed_entry", enabled: true),
        ProcessRuleDefinition(id: UUID(uuidString: "10000000-0000-0000-0000-000000000002")!, title: "Attached screenshot", kind: "attached_screenshot", enabled: true),
        ProcessRuleDefinition(id: UUID(uuidString: "10000000-0000-0000-0000-000000000003")!, title: "Recorded trade rationale", kind: "recorded_rationale", enabled: true),
        ProcessRuleDefinition(id: UUID(uuidString: "10000000-0000-0000-0000-000000000004")!, title: "Completed review", kind: "completed_review", enabled: true),
        ProcessRuleDefinition(id: UUID(uuidString: "10000000-0000-0000-0000-000000000005")!, title: "Followed personal checklist", kind: "followed_checklist", enabled: true),
        ProcessRuleDefinition(id: UUID(uuidString: "10000000-0000-0000-0000-000000000006")!, title: "Recorded emotional state", kind: "recorded_emotion", enabled: true)
    ]

    struct RuleEvaluation: Identifiable, Equatable {
        let id: UUID
        let title: String
        let kind: String
        let passedCount: Int
        let totalCount: Int
        let completionPercent: Double
        let formula: String
    }

    struct ProcessReport: Equatable {
        var totalTrades: Int = 0
        var activeRuleCount: Int = 0
        var totalChecksCompleted: Int = 0
        var totalChecksPossible: Int = 0
        var overallCompletionPercent: Double = 0
        var overallFormula: String = "0 / 0"
        var evaluations: [RuleEvaluation] = []
    }

    static func localizedRuleTitle(_ rule: ProcessRuleDefinition) -> String {
        switch rule.kind {
        case "completed_entry": return L10n.tr("Eksiksiz günlük kaydı (giriş, çıkış, risk)", en: "Completed journal entry (entry, exit, risk)")
        case "attached_screenshot": return L10n.tr("Ekran görüntüsü eklendi", en: "Attached screenshot")
        case "recorded_rationale": return L10n.tr("İşlem gerekçesi (tez/not) kaydedildi", en: "Recorded trade rationale")
        case "completed_review": return L10n.tr("İşlem incelemesi tamamlandı", en: "Completed review")
        case "followed_checklist": return L10n.tr("Kişisel kontrol listesi / plana uyuldu", en: "Followed personal checklist / plan")
        case "recorded_emotion": return L10n.tr("Duygusal durum kaydedildi", en: "Recorded emotional state")
        default: return rule.title
        }
    }

    static func evaluate(
        trades: [TradeRecord],
        rules: [ProcessRuleDefinition],
        supplements: [UUID: TradeSupplement],
        tradeReviews: [UUID: TradeRetrospectiveReview],
        screenshotCounts: [UUID: Int]
    ) -> ProcessReport {
        let activeRules = (rules.isEmpty ? defaultRules : rules).filter(\.enabled)
        guard !trades.isEmpty, !activeRules.isEmpty else {
            return ProcessReport(totalTrades: trades.count, activeRuleCount: activeRules.count)
        }

        var evaluations: [RuleEvaluation] = []
        var totalPassed = 0
        var totalPossible = 0

        for rule in activeRules {
            var passed = 0
            for t in trades {
                if passes(rule: rule, trade: t, supplement: supplements[t.id], review: tradeReviews[t.id], screenshotCount: screenshotCounts[t.id] ?? 0) {
                    passed += 1
                }
            }
            let total = trades.count
            let pct = Double(passed) / Double(total) * 100.0
            let formula = "\(passed) / \(total) × 100 = \(String(format: "%.1f%%", pct))"
            evaluations.append(RuleEvaluation(
                id: rule.id,
                title: localizedRuleTitle(rule),
                kind: rule.kind,
                passedCount: passed,
                totalCount: total,
                completionPercent: pct,
                formula: formula
            ))
            totalPassed += passed
            totalPossible += total
        }

        let overallPct = totalPossible > 0 ? Double(totalPassed) / Double(totalPossible) * 100.0 : 0.0
        return ProcessReport(
            totalTrades: trades.count,
            activeRuleCount: activeRules.count,
            totalChecksCompleted: totalPassed,
            totalChecksPossible: totalPossible,
            overallCompletionPercent: overallPct,
            overallFormula: "\(totalPassed) / \(totalPossible) × 100 = \(String(format: "%.1f%%", overallPct))",
            evaluations: evaluations
        )
    }

    private static func passes(
        rule: ProcessRuleDefinition,
        trade: TradeRecord,
        supplement: TradeSupplement?,
        review: TradeRetrospectiveReview?,
        screenshotCount: Int
    ) -> Bool {
        switch rule.kind {
        case "completed_entry":
            return !trade.instrument.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                && trade.exitDate != nil
                && ((trade.riskDollars ?? 0) > 0 || trade.rMultiple != nil)
        case "attached_screenshot":
            return screenshotCount > 0
        case "recorded_rationale":
            return !trade.notes.thesis.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                || !(review?.originalPlan.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
        case "completed_review":
            return (review?.isCompleted == true)
                || !trade.notes.lesson.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case "followed_checklist":
            if let list = supplement?.checklist, !list.isEmpty {
                return list.allSatisfy { $0.answer == true }
            }
            if let rev = review, !rev.followedRules.isEmpty {
                return trade.compliant
            }
            return trade.compliant
        case "recorded_emotion":
            return !trade.emotional.emotions.isEmpty
        default:
            // Custom rule: satisfied when logged in review.followedRules or tags, and not in brokenRules
            let key = rule.title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if trade.brokenRules.contains(where: { $0.lowercased() == key }) { return false }
            if let rev = review, rev.followedRules.contains(where: { $0.lowercased() == key }) { return true }
            if let list = supplement?.checklist,
               let match = list.first(where: { $0.label.lowercased() == key }) {
                return match.answer == true
            }
            return trade.tags.contains(where: { $0.lowercased() == key })
        }
    }

    // MARK: - Behavior & Reflection Descriptive Summary (Non-Diagnostic, Non-Causal)

    struct EmotionAssociationRow: Identifiable, Equatable {
        let id: String
        let emotion: String
        let tradeCount: Int
        let winRate: Double
        let netPnL: Double
        let averageR: Double?
    }

    struct ReflectionSummaryReport: Equatable {
        var reflectionCount: Int = 0
        var averageFocus: Double? = nil
        var averageStress: Double? = nil
        var averageConfidence: Double? = nil
        var averageSleep: Double? = nil
        var topEmotionalStates: [(state: String, count: Int)] = []
        var topSelfIdentifiedMistakes: [(mistake: String, count: Int)] = []
        var historicalEmotionAssociations: [EmotionAssociationRow] = []

        static func == (lhs: ReflectionSummaryReport, rhs: ReflectionSummaryReport) -> Bool {
            lhs.reflectionCount == rhs.reflectionCount
                && lhs.averageFocus == rhs.averageFocus
                && lhs.averageStress == rhs.averageStress
                && lhs.averageConfidence == rhs.averageConfidence
                && lhs.averageSleep == rhs.averageSleep
                && lhs.historicalEmotionAssociations == rhs.historicalEmotionAssociations
        }
    }

    static func summarizeReflections(
        reflections: [BehaviorReflection],
        trades: [TradeRecord]
    ) -> ReflectionSummaryReport {
        var report = ReflectionSummaryReport()
        report.reflectionCount = reflections.count

        if !reflections.isEmpty {
            let n = Double(reflections.count)
            report.averageFocus = reflections.map { Double($0.focusLevel) }.reduce(0, +) / n
            report.averageStress = reflections.map { Double($0.stressLevel) }.reduce(0, +) / n
            report.averageConfidence = reflections.map { Double($0.confidenceLevel) }.reduce(0, +) / n
            let sleeps = reflections.compactMap(\.sleepQuality)
            if !sleeps.isEmpty {
                report.averageSleep = sleeps.map(Double.init).reduce(0, +) / Double(sleeps.count)
            }
            var stateCounts: [String: Int] = [:]
            var mistakeCounts: [String: Int] = [:]
            for r in reflections {
                if !r.emotionalState.isEmpty { stateCounts[r.emotionalState, default: 0] += 1 }
                for m in r.selfIdentifiedMistakes where !m.isEmpty { mistakeCounts[m, default: 0] += 1 }
            }
            report.topEmotionalStates = stateCounts.map { ($0.key, $0.value) }.sorted { $0.1 == $1.1 ? $0.0 < $1.0 : $0.1 > $1.1 }
            report.topSelfIdentifiedMistakes = mistakeCounts.map { ($0.key, $0.value) }.sorted { $0.1 == $1.1 ? $0.0 < $1.0 : $0.1 > $1.1 }
        }

        // Historical emotion associations across recorded trades (descriptive only, with sample size)
        var byEmotion: [String: [TradeRecord]] = [:]
        for t in trades {
            for e in Set(t.emotional.emotions) where !e.isEmpty {
                byEmotion[e, default: []].append(t)
            }
        }
        report.historicalEmotionAssociations = byEmotion.map { emotion, list in
            let p = AnalyticsEngine.performance(list)
            return EmotionAssociationRow(id: emotion, emotion: emotion, tradeCount: p.count, winRate: p.winRate, netPnL: p.netPnL, averageR: p.averageR)
        }.sorted { $0.tradeCount == $1.tradeCount ? $0.emotion < $1.emotion : $0.tradeCount > $1.tradeCount }

        return report
    }
}
