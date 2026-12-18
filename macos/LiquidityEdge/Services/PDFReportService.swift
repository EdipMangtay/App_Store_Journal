import Foundation
import CoreGraphics
import PDFKit
import AppKit
import UniformTypeIdentifiers

/// Native local PDFKit report generator (100% vector CoreGraphics + PDFKit, zero cloud/network, zero AI).
/// Supports 7 structured historical report templates with Journivex branding, equity curves,
/// strategy tables, review notes, optional user screenshots, transparent metric definitions,
/// and mandatory historical-data notices in every footer.
enum PDFReportService {
    enum ReportTemplate: String, CaseIterable, Identifiable {
        case dailyJournal = "Daily Journal Report"
        case weeklyJournal = "Weekly Journal Report"
        case monthlyPerformance = "Monthly Performance Report"
        case accountHistory = "Account History Report"
        case strategyComparison = "Strategy Comparison Report"
        case tradeReview = "Trade Review Report"
        case annualHistoricalSummary = "Annual Historical Summary"

        var id: String { rawValue }

        var displayName: String {
            switch self {
            case .dailyJournal: return L10n.tr("Günlük İşlem Raporu", en: "Daily Journal Report")
            case .weeklyJournal: return L10n.tr("Haftalık Günlük Raporu", en: "Weekly Journal Report")
            case .monthlyPerformance: return L10n.tr("Aylık Performans Raporu", en: "Monthly Performance Report")
            case .accountHistory: return L10n.tr("Hesap Geçmişi Raporu", en: "Account History Report")
            case .strategyComparison: return L10n.tr("Strateji Karşılaştırma Raporu", en: "Strategy Comparison Report")
            case .tradeReview: return L10n.tr("İşlem İnceleme Raporu", en: "Trade Review Report")
            case .annualHistoricalSummary: return L10n.tr("Yıllık Tarihsel Özet", en: "Annual Historical Summary")
            }
        }

        var subtitle: String {
            switch self {
            case .dailyJournal: return L10n.tr("Seçili günün kayıtları, net sonuçları ve notları", en: "Single-day recorded trades, net outcomes, and notes")
            case .weeklyJournal: return L10n.tr("Haftalık işlem dağılımı, kural uyumu ve özet", en: "Weekly trade distribution, rule adherence, and summary")
            case .monthlyPerformance: return L10n.tr("Aylık tarihsel metrikler, sermaye eğrisi ve stratejiler", en: "Monthly historical metrics, equity curve, and strategies")
            case .accountHistory: return L10n.tr("Tüm hesap geçmişi, bakiye ve gerçekleşen drawdown", en: "Full account history, balance, and realized drawdown")
            case .strategyComparison: return L10n.tr("Kayıtlı stratejilerin tarafsız yan yana özeti", en: "Neutral side-by-side historical strategy breakdown")
            case .tradeReview: return L10n.tr("Geriye dönük işlem inceleme notları ve ekran görüntüleri", en: "Retrospective trade review notes and user screenshots")
            case .annualHistoricalSummary: return L10n.tr("Yıllık dönem özeti, masraflar ve dağılımlar", en: "Annual historical metrics, commissions, and breakdowns")
            }
        }

        var icon: String {
            switch self {
            case .dailyJournal: return "sun.max"
            case .weeklyJournal: return "calendar.badge.clock"
            case .monthlyPerformance: return "chart.bar.doc.horizontal"
            case .accountHistory: return "building.columns"
            case .strategyComparison: return "square.stack.3d.up"
            case .tradeReview: return "checkmark.rectangle.stack"
            case .annualHistoricalSummary: return "calendar"
            }
        }

        var fileSlug: String {
            switch self {
            case .dailyJournal: return "Daily"
            case .weeklyJournal: return "Weekly"
            case .monthlyPerformance: return "Monthly"
            case .accountHistory: return "AccountHistory"
            case .strategyComparison: return "StrategyComparison"
            case .tradeReview: return "TradeReview"
            case .annualHistoricalSummary: return "AnnualSummary"
            }
        }
    }

    struct ReviewNotesSection: Equatable {
        var period: String
        var worked: String
        var didNot: String
        var repeatNext: String
        var stop: String
        var adjustment: String

        var hasAnyContent: Bool {
            ![worked, didNot, repeatNext, stop, adjustment]
                .allSatisfy { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        }
    }

    struct ReportRequest {
        var template: ReportTemplate = .monthlyPerformance
        var title: String
        var subtitle: String
        var periodLabel: String
        var accountName: String
        var currency: String
        var startingBalance: Double
        var trades: [TradeRecord]
        var allAccountTrades: [TradeRecord]
        var calendar: Calendar
        var reviewNotes: ReviewNotesSection? = nil
        var strategyMetrics: [HistoricalAnalyticsEngine.HistoricalStrategyMetrics] = []
        var tradeReviews: [UUID: TradeRetrospectiveReview] = [:]
        var embeddedScreenshots: [Data] = []
        var generatedAt: Date = Date()
    }

    /// Optional test hook allowing automated tests to verify export wiring without modal NSSavePanel.
    @MainActor
    static var testSaveHandler: ((_ suggestedFileName: String, _ data: Data) -> URL?)?

    // MARK: - A4 Layout Geometry & Palette

    private static let pageWidth: CGFloat = 595.2   // A4 width in points (210 mm)
    private static let pageHeight: CGFloat = 841.8  // A4 height in points (297 mm)
    private static let marginX: CGFloat = 38.0
    private static let contentWidth: CGFloat = pageWidth - marginX * 2

    private static let cHeaderBg = NSColor(srgbRed: 0.043, green: 0.071, blue: 0.125, alpha: 1.0)
    private static let cPaper = NSColor.white
    private static let cCardBg = NSColor(srgbRed: 0.968, green: 0.976, blue: 0.988, alpha: 1.0)
    private static let cCardBorder = NSColor(srgbRed: 0.855, green: 0.886, blue: 0.925, alpha: 1.0)
    private static let cRowAlt = NSColor(srgbRed: 0.978, green: 0.984, blue: 0.992, alpha: 1.0)
    private static let cInk = NSColor(srgbRed: 0.075, green: 0.114, blue: 0.165, alpha: 1.0)
    private static let cMuted = NSColor(srgbRed: 0.355, green: 0.420, blue: 0.502, alpha: 1.0)
    private static let cMint = NSColor(srgbRed: 0.020, green: 0.478, blue: 0.333, alpha: 1.0)
    private static let cMintBright = NSColor(srgbRed: 0.310, green: 0.902, blue: 0.706, alpha: 1.0)
    private static let cRed = NSColor(srgbRed: 0.753, green: 0.165, blue: 0.239, alpha: 1.0)
    private static let cAmber = NSColor(srgbRed: 0.655, green: 0.408, blue: 0.055, alpha: 1.0)
    private static let cBlue = NSColor(srgbRed: 0.157, green: 0.341, blue: 0.659, alpha: 1.0)

    // MARK: - Public API

    static func generateDocument(for request: ReportRequest) throws -> PDFDocument {
        let data = try generatePDFData(for: request)
        guard let document = PDFDocument(data: data) else {
            throw JournalError(message: "PDF belgesi oluşturulamadı.")
        }
        return document
    }

    static func generatePDFData(for request: ReportRequest) throws -> Data {
        let ordered = AnalyticsEngine.orderedByRealizedDate(request.trades)
        let performance = AnalyticsEngine.performance(ordered)
        let curve = AnalyticsEngine.curve(ordered)
        let setups = AnalyticsEngine.groups(ordered, by: .setup, calendar: request.calendar)
            .sorted {
                let lhs = $0.performance.averageR ?? ($0.performance.netPnL / max(1, request.startingBalance * 0.01))
                let rhs = $1.performance.averageR ?? ($1.performance.netPnL / max(1, request.startingBalance * 0.01))
                if abs(lhs - rhs) > 1e-6 { return lhs > rhs }
                return $0.performance.count > $1.performance.count
            }
        let sessions = AnalyticsEngine.groups(ordered, by: .session, calendar: request.calendar)
            .sorted { $0.performance.netPnL > $1.performance.netPnL }
        let mistakes = AnalyticsEngine.mistakes(ordered)
        let disciplineGrade = computeDisciplineGrade(performance: performance)

        let rawData = NSMutableData()
        var mediaBox = CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight)
        let auxInfo: [CFString: Any] = [
            kCGPDFContextTitle: request.title,
            kCGPDFContextAuthor: AppAttribution.developerName,
            kCGPDFContextCreator: "Journivex — \(AppAttribution.creditText)",
            kCGPDFContextSubject: "\(request.accountName) · \(request.periodLabel)"
        ]
        guard let consumer = CGDataConsumer(data: rawData as CFMutableData),
              let ctx = CGContext(consumer: consumer, mediaBox: &mediaBox, auxInfo as CFDictionary) else {
            throw JournalError(message: "PDF grafik bağlamı başlatılamadı.")
        }

        let hasSecondPage = (request.reviewNotes?.hasAnyContent == true) || !sessions.isEmpty || !mistakes.isEmpty || !ordered.isEmpty || !request.embeddedScreenshots.isEmpty
        let totalPages = hasSecondPage ? 2 : 1

        // MARK: Page 1 — Executive Summary, Equity Curve, Historical Metric Definitions & Strategy Breakdown
        ctx.beginPDFPage(nil)
        drawPageBackground(ctx)
        var y = pageHeight

        y = drawHeaderBanner(ctx, request: request, grade: disciplineGrade, performance: performance)
        y -= 16
        y = drawKPIGrid(ctx, topY: y, performance: performance, request: request)
        y -= 16
        y = drawEquityCurveSection(ctx, topY: y, curve: curve, performance: performance, request: request)
        y -= 16
        y = drawHistoricalStatsAndDefinitionsSection(ctx, topY: y, performance: performance, request: request)
        y -= 16
        _ = drawSetupsAndDefinitionsSection(ctx, topY: y, setups: setups, currency: request.currency)

        drawFooter(ctx, pageNumber: 1, totalPages: totalPages, request: request)
        ctx.endPDFPage()

        // MARK: Page 2 — Review Notes, Screenshots, Session/Mistake Audit, Recorded Trade Table
        if hasSecondPage {
            ctx.beginPDFPage(nil)
            drawPageBackground(ctx)
            var y2 = drawCompactSubheader(ctx, request: request, subtitle: L10n.tr("SÜREÇ, SEANS DAĞILIMI VE İŞLEM KAYITLARI", en: "PROCESS, SESSION BREAKDOWN & TRADE LEDGER"))
            y2 -= 16

            if let notes = request.reviewNotes, notes.hasAnyContent {
                y2 = drawReviewNotesSection(ctx, topY: y2, notes: notes)
                y2 -= 14
            }

            if !request.embeddedScreenshots.isEmpty {
                y2 = drawScreenshotsStrip(ctx, topY: y2, shots: request.embeddedScreenshots)
                y2 -= 14
            }

            y2 = drawSessionAndMistakesSection(ctx, topY: y2, sessions: sessions, mistakes: mistakes, currency: request.currency)
            y2 -= 14

            if !ordered.isEmpty {
                _ = drawNotableTradesSection(ctx, topY: y2, trades: ordered, request: request)
            }

            drawFooter(ctx, pageNumber: 2, totalPages: totalPages, request: request)
            ctx.endPDFPage()
        }

        ctx.closePDF()

        let finalData = rawData as Data
        guard let pdfDoc = PDFDocument(data: finalData) else {
            throw JournalError(message: "Oluşturulan PDF PDFKit tarafından doğrulanamadı.")
        }
        var attrs = pdfDoc.documentAttributes ?? [:]
        attrs[PDFDocumentAttribute.titleAttribute] = request.title
        attrs[PDFDocumentAttribute.authorAttribute] = AppAttribution.developerName
        attrs[PDFDocumentAttribute.creatorAttribute] = "Journivex — \(AppAttribution.creditText)"
        attrs[PDFDocumentAttribute.subjectAttribute] = "\(request.accountName) — \(request.periodLabel)"
        attrs[PDFDocumentAttribute.creationDateAttribute] = request.generatedAt
        pdfDoc.documentAttributes = attrs
        return pdfDoc.dataRepresentation() ?? finalData
    }

    @MainActor
    static func exportWithSavePanel(request: ReportRequest, suggestedFileName: String) -> Result<URL, Error>? {
        do {
            let data = try generatePDFData(for: request)
            let safeName = suggestedFileName.hasSuffix(".pdf") ? suggestedFileName : "\(suggestedFileName).pdf"
            if let testSaveHandler {
                if let url = testSaveHandler(safeName, data) {
                    return .success(url)
                }
                return nil
            }
            let panel = NSSavePanel()
            panel.allowedContentTypes = [.pdf]
            panel.canCreateDirectories = true
            panel.isExtensionHidden = false
            panel.nameFieldStringValue = safeName
            panel.title = "Kurumsal PDF Performans Karnesi Dışa Aktar"
            panel.message = "Raporun kaydedileceği konumu seçin."
            guard panel.runModal() == .OK, let url = panel.url else { return nil }
            try SandboxFileAccess.withScopedAccess(to: url) {
                try data.write(to: url, options: .atomic)
            }
            return .success(url)
        } catch {
            return .failure(error)
        }
    }

    static func sanitizedFileName(prefix: String, period: String, date: Date = Date()) -> String {
        let stamp = date.formatted(.iso8601.year().month().day().dateSeparator(.dash))
        let cleaned = "\(prefix)-\(period)-\(stamp)"
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
            .replacingOccurrences(of: " ", with: "_")
        return "\(cleaned).pdf"
    }

    // MARK: - Grade Computation

    struct DisciplineGrade {
        let letter: String
        let label: String
        let color: NSColor
    }

    static func computeDisciplineGrade(performance p: Performance) -> DisciplineGrade {
        guard p.count > 0 else {
            return DisciplineGrade(letter: "—", label: "VERİ YOK", color: cMuted)
        }
        let compliancePart = p.compliance * 0.55
        let executionPart = p.executionScore * 0.35
        let expectancyBonus: Double
        if let avgR = p.averageR {
            expectancyBonus = max(0, min(10, (avgR + 0.5) * 6.0))
        } else {
            expectancyBonus = p.netPnL >= 0 ? 7.0 : 3.0
        }
        let total = compliancePart + executionPart + expectancyBonus
        switch total {
        case 90...: return DisciplineGrade(letter: "S+", label: "KURUMSAL DİSİPLİN", color: cMintBright)
        case 80..<90: return DisciplineGrade(letter: "A", label: "YÜKSEK STANDART", color: cMintBright)
        case 68..<80: return DisciplineGrade(letter: "B", label: "KONTROLLÜ SÜREÇ", color: NSColor(srgbRed: 0.43, green: 0.66, blue: 1.0, alpha: 1))
        case 54..<68: return DisciplineGrade(letter: "C", label: "GELİŞTİRME GEREKLİ", color: NSColor(srgbRed: 0.96, green: 0.74, blue: 0.38, alpha: 1))
        default: return DisciplineGrade(letter: "D", label: "SÜREÇ RİSKİ", color: NSColor(srgbRed: 0.97, green: 0.43, blue: 0.49, alpha: 1))
        }
    }

    // MARK: - Section Drawing Helpers

    private static func drawPageBackground(_ ctx: CGContext) {
        ctx.saveGState()
        ctx.setFillColor(cPaper.cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight))
        ctx.restoreGState()
    }

    private static func drawHeaderBanner(_ ctx: CGContext, request: ReportRequest, grade: DisciplineGrade, performance: Performance) -> CGFloat {
        let bannerH: CGFloat = 104
        let bannerY = pageHeight - bannerH
        ctx.saveGState()
        ctx.setFillColor(cHeaderBg.cgColor)
        ctx.fill(CGRect(x: 0, y: bannerY, width: pageWidth, height: bannerH))

        // Mint top accent stripe
        ctx.setFillColor(cMintBright.cgColor)
        ctx.fill(CGRect(x: 0, y: pageHeight - 3.5, width: pageWidth, height: 3.5))
        ctx.restoreGState()

        // Eyebrow
        drawText(
            ctx,
            "JOURNIVEX  //  \(L10n.tr("TARİHSEL PERFORMANS RAPORU", en: "HISTORICAL PERFORMANCE REPORT"))",
            rect: CGRect(x: marginX, y: pageHeight - 28, width: contentWidth - 135, height: 14),
            font: .monospacedSystemFont(ofSize: 8.5, weight: .bold),
            color: cMintBright
        )

        // Main Title
        drawText(
            ctx,
            request.title,
            rect: CGRect(x: marginX, y: pageHeight - 58, width: contentWidth - 140, height: 28),
            font: .systemFont(ofSize: 20, weight: .bold),
            color: .white
        )

        // Subtitle & Period Metadata
        let dateStamp = Format.date(request.generatedAt, calendar: request.calendar, time: true)
        let meta = "\(request.accountName) · \(request.periodLabel) · \(dateStamp)"
        drawText(
            ctx,
            meta,
            rect: CGRect(x: marginX, y: bannerY + 14, width: contentWidth - 134, height: 22),
            font: .systemFont(ofSize: 8.6, weight: .medium),
            color: NSColor(white: 0.80, alpha: 1.0)
        )

        // Right-side Discipline Grade Card
        let badgeW: CGFloat = 122
        let badgeH: CGFloat = 68
        let badgeRect = CGRect(x: pageWidth - marginX - badgeW, y: bannerY + 18, width: badgeW, height: badgeH)
        drawRoundedRect(ctx, rect: badgeRect, radius: 10, fill: NSColor(white: 1.0, alpha: 0.06), stroke: grade.color.withAlphaComponent(0.55), lineWidth: 1.0)

        drawText(
            ctx,
            "DİSİPLİN NOTU",
            rect: CGRect(x: badgeRect.minX + 8, y: badgeRect.maxY - 18, width: badgeW - 16, height: 12),
            font: .monospacedSystemFont(ofSize: 7.5, weight: .bold),
            color: NSColor(white: 0.72, alpha: 1.0),
            alignment: .center
        )
        drawText(
            ctx,
            grade.letter,
            rect: CGRect(x: badgeRect.minX + 8, y: badgeRect.minY + 20, width: badgeW - 16, height: 28),
            font: .systemFont(ofSize: 24, weight: .heavy),
            color: grade.color,
            alignment: .center
        )
        drawText(
            ctx,
            grade.label,
            rect: CGRect(x: badgeRect.minX + 4, y: badgeRect.minY + 6, width: badgeW - 8, height: 12),
            font: .monospacedSystemFont(ofSize: 6.8, weight: .semibold),
            color: NSColor(white: 0.86, alpha: 1.0),
            alignment: .center
        )

        return bannerY
    }

    private static func drawCompactSubheader(_ ctx: CGContext, request: ReportRequest, subtitle: String) -> CGFloat {
        let bannerH: CGFloat = 54
        let bannerY = pageHeight - bannerH
        ctx.saveGState()
        ctx.setFillColor(cHeaderBg.cgColor)
        ctx.fill(CGRect(x: 0, y: bannerY, width: pageWidth, height: bannerH))
        ctx.setFillColor(cMintBright.cgColor)
        ctx.fill(CGRect(x: 0, y: pageHeight - 3.0, width: pageWidth, height: 3.0))
        ctx.restoreGState()

        drawText(
            ctx,
            "JOURNIVEX  //  \(subtitle)",
            rect: CGRect(x: marginX, y: pageHeight - 25, width: contentWidth - 160, height: 14),
            font: .monospacedSystemFont(ofSize: 8.5, weight: .bold),
            color: cMintBright
        )
        drawText(
            ctx,
            "\(request.title)  ·  \(request.periodLabel)",
            rect: CGRect(x: marginX, y: bannerY + 10, width: contentWidth, height: 16),
            font: .systemFont(ofSize: 10.5, weight: .semibold),
            color: .white
        )
        return bannerY
    }

    private static func drawKPIGrid(_ ctx: CGContext, topY: CGFloat, performance p: Performance, request: ReportRequest) -> CGFloat {
        let gap: CGFloat = 10
        let cardW = (contentWidth - gap * 2) / 3
        let cardH: CGFloat = 56
        let ddPct = request.startingBalance > 0 ? (p.maxDrawdown / request.startingBalance) * 100 : 0

        let items: [(String, String, String, NSColor)] = [
            (
                "NET K/Z",
                Format.money(p.netPnL, currency: request.currency),
                "Beklenti: \(Format.money(p.expectancy, currency: request.currency)) / işlem",
                p.netPnL > 0 ? cMint : p.netPnL < 0 ? cRed : cInk
            ),
            (
                "TOPLAM R / ORT. R",
                "\(Format.r(p.totalR))  (\(Format.r(p.averageR)))",
                "R Kayıtlı: \(p.rCount) / \(p.count) işlem",
                p.totalR > 0 ? cMint : p.totalR < 0 ? cRed : cInk
            ),
            (
                "KAZANMA & BE ORANI",
                "\(Format.percent(p.winRate))  ·  BE \(Format.percent(p.breakevenRate))",
                "\(p.wins)W · \(p.losses)L · \(p.breakevens)BE (Hariç WR \(Format.percent(p.decidedWinRate)))",
                p.winRate >= 50 ? cMint : cInk
            ),
            (
                "KÂR FAKTÖRÜ (PF)",
                Format.factor(p),
                "En İyi: \(Format.money(p.bestTrade, currency: request.currency))",
                (p.profitFactor ?? 0) >= 1.5 ? cMint : cBlue
            ),
            (
                "MAKS. DRAWDOWN",
                Format.money(-abs(p.maxDrawdown), currency: request.currency),
                "Başlangıç bakiyesinin %\(String(format: "%.1f", ddPct))'i",
                p.maxDrawdown > 0 ? cAmber : cMint
            ),
            (
                "PLAN UYUMU & SÜREÇ",
                Format.percent(p.compliance),
                "İcra Skoru: \(Format.number(p.executionScore, digits: 0))/100",
                p.compliance >= 80 ? cMint : p.compliance >= 60 ? cAmber : cRed
            )
        ]

        for (index, item) in items.enumerated() {
            let row = index / 3
            let col = index % 3
            let x = marginX + CGFloat(col) * (cardW + gap)
            let y = topY - CGFloat(row + 1) * cardH - CGFloat(row) * gap
            let rect = CGRect(x: x, y: y, width: cardW, height: cardH)
            drawRoundedRect(ctx, rect: rect, radius: 8, fill: cCardBg, stroke: cCardBorder, lineWidth: 0.75)

            // Left vertical accent pill
            drawRoundedRect(ctx, rect: CGRect(x: x + 1, y: y + 10, width: 3, height: cardH - 20), radius: 1.5, fill: item.3, stroke: nil)

            drawText(
                ctx, item.0,
                rect: CGRect(x: x + 12, y: rect.maxY - 17, width: cardW - 18, height: 11),
                font: .monospacedSystemFont(ofSize: 7.2, weight: .bold),
                color: cMuted
            )
            drawText(
                ctx, item.1,
                rect: CGRect(x: x + 12, y: y + 19, width: cardW - 18, height: 20),
                font: .systemFont(ofSize: 13.5, weight: .bold),
                color: item.3
            )
            drawText(
                ctx, item.2,
                rect: CGRect(x: x + 12, y: y + 6, width: cardW - 18, height: 12),
                font: .systemFont(ofSize: 7.8, weight: .regular),
                color: cMuted
            )
        }

        return topY - (cardH * 2 + gap)
    }

    private static func drawEquityCurveSection(_ ctx: CGContext, topY: CGFloat, curve: [CurvePoint], performance: Performance, request: ReportRequest) -> CGFloat {
        let boxH: CGFloat = 156
        let boxY = topY - boxH
        let boxRect = CGRect(x: marginX, y: boxY, width: contentWidth, height: boxH)
        drawRoundedRect(ctx, rect: boxRect, radius: 9, fill: .white, stroke: cCardBorder, lineWidth: 0.8)

        drawText(
            ctx,
            "SERMAYE & KÜMÜLATİF PERFORMANS EĞRİSİ (NET K/Z)",
            rect: CGRect(x: marginX + 14, y: boxRect.maxY - 22, width: 320, height: 14),
            font: .monospacedSystemFont(ofSize: 8.2, weight: .bold),
            color: cInk
        )

        let summaryTag = "Başlangıç: \(Format.money(request.startingBalance, currency: request.currency))  ·  Bitiş: \(Format.money(request.startingBalance + performance.netPnL, currency: request.currency))"
        drawText(
            ctx,
            summaryTag,
            rect: CGRect(x: marginX + 260, y: boxRect.maxY - 22, width: contentWidth - 274, height: 14),
            font: .monospacedSystemFont(ofSize: 7.8, weight: .medium),
            color: cMuted,
            alignment: .right
        )

        let plotRect = CGRect(x: marginX + 54, y: boxY + 20, width: contentWidth - 70, height: boxH - 50)
        guard curve.count >= 2 else {
            drawText(
                ctx,
                "Eğri çizimi için bu dönemde en az 1 tamamlanmış işlem kaydı gerekir.",
                rect: CGRect(x: plotRect.minX, y: plotRect.midY - 8, width: plotRect.width, height: 18),
                font: .systemFont(ofSize: 9.5, weight: .medium),
                color: cMuted,
                alignment: .center
            )
            return boxY
        }

        let values = curve.map(\.equity)
        let rawMin = min(0, values.min() ?? 0)
        let rawMax = max(0, values.max() ?? 0)
        let span = max(1.0, rawMax - rawMin)
        let pad = span * 0.12
        let minV = rawMin - pad
        let maxV = rawMax + pad
        let rangeV = max(1.0, maxV - minV)

        func point(at index: Int, value: Double) -> CGPoint {
            let xRatio = CGFloat(index) / CGFloat(max(1, curve.count - 1))
            let yRatio = CGFloat((value - minV) / rangeV)
            return CGPoint(
                x: plotRect.minX + xRatio * plotRect.width,
                y: plotRect.minY + yRatio * plotRect.height
            )
        }

        // Horizontal gridlines & Y axis labels
        ctx.saveGState()
        for step in 0...3 {
            let frac = CGFloat(step) / 3.0
            let yPos = plotRect.minY + frac * plotRect.height
            let val = minV + Double(frac) * rangeV
            ctx.setStrokeColor(cCardBorder.withAlphaComponent(0.7).cgColor)
            ctx.setLineWidth(0.5)
            ctx.setLineDash(phase: 0, lengths: [2, 3])
            ctx.move(to: CGPoint(x: plotRect.minX, y: yPos))
            ctx.addLine(to: CGPoint(x: plotRect.maxX, y: yPos))
            ctx.strokePath()

            drawText(
                ctx,
                compactMoney(val, currency: request.currency),
                rect: CGRect(x: marginX + 6, y: yPos - 6, width: 44, height: 12),
                font: .monospacedSystemFont(ofSize: 7.0, weight: .regular),
                color: cMuted,
                alignment: .right
            )
        }

        // Zero baseline
        let zeroY = plotRect.minY + CGFloat((0 - minV) / rangeV) * plotRect.height
        ctx.setLineDash(phase: 0, lengths: [])
        ctx.setStrokeColor(cMuted.withAlphaComponent(0.45).cgColor)
        ctx.setLineWidth(0.75)
        ctx.move(to: CGPoint(x: plotRect.minX, y: zeroY))
        ctx.addLine(to: CGPoint(x: plotRect.maxX, y: zeroY))
        ctx.strokePath()

        let strokeColor = (values.last ?? 0) >= 0 ? cMint : cRed

        // Soft area fill between zero line and curve
        let fillPath = CGMutablePath()
        let firstPt = point(at: 0, value: values[0])
        fillPath.move(to: CGPoint(x: firstPt.x, y: zeroY))
        for i in 0..<values.count {
            fillPath.addLine(to: point(at: i, value: values[i]))
        }
        let lastPt = point(at: values.count - 1, value: values[values.count - 1])
        fillPath.addLine(to: CGPoint(x: lastPt.x, y: zeroY))
        fillPath.closeSubpath()
        ctx.addPath(fillPath)
        ctx.setFillColor(strokeColor.withAlphaComponent(0.11).cgColor)
        ctx.fillPath()

        // Main vector equity stroke
        let linePath = CGMutablePath()
        linePath.move(to: firstPt)
        for i in 1..<values.count {
            linePath.addLine(to: point(at: i, value: values[i]))
        }
        ctx.addPath(linePath)
        ctx.setStrokeColor(strokeColor.cgColor)
        ctx.setLineWidth(2.0)
        ctx.setLineJoin(.round)
        ctx.setLineCap(.round)
        ctx.strokePath()

        // Highlight final point marker
        ctx.setFillColor(strokeColor.cgColor)
        ctx.fillEllipse(in: CGRect(x: lastPt.x - 3.2, y: lastPt.y - 3.2, width: 6.4, height: 6.4))
        ctx.restoreGState()

        // Bottom X axis start/end markers
        drawText(
            ctx,
            "İşlem #0",
            rect: CGRect(x: plotRect.minX, y: boxY + 5, width: 80, height: 11),
            font: .monospacedSystemFont(ofSize: 7.0, weight: .regular),
            color: cMuted
        )
        drawText(
            ctx,
            "İşlem #\(max(0, curve.count - 1)) · Son: \(Format.money(values.last ?? 0, currency: request.currency))",
            rect: CGRect(x: plotRect.maxX - 180, y: boxY + 5, width: 180, height: 11),
            font: .monospacedSystemFont(ofSize: 7.0, weight: .semibold),
            color: strokeColor,
            alignment: .right
        )

        return boxY
    }

    private static func drawHistoricalStatsAndDefinitionsSection(_ ctx: CGContext, topY: CGFloat, performance p: Performance, request: ReportRequest) -> CGFloat {
        let headerH: CGFloat = 16
        drawText(
            ctx,
            L10n.tr("DETERMİNİSTİK TARİHSEL METRİK ÖZETİ", en: "DETERMINISTIC HISTORICAL METRICS SUMMARY"),
            rect: CGRect(x: marginX, y: topY - headerH, width: contentWidth, height: 14),
            font: .monospacedSystemFont(ofSize: 8.4, weight: .bold),
            color: cMint
        )

        let cardTop = topY - headerH - 6
        let gap: CGFloat = 10
        let cardW = (contentWidth - gap * 2) / 3
        let cardH: CGFloat = 86
        let cardY = cardTop - cardH

        // Card 1: Payoff & Averages
        let r1 = CGRect(x: marginX, y: cardY, width: cardW, height: cardH)
        drawRoundedRect(ctx, rect: r1, radius: 8, fill: cCardBg, stroke: cCardBorder, lineWidth: 0.85)
        drawText(ctx, L10n.tr("KAZANÇ / ZARAR ORT.", en: "WIN / LOSS AVERAGES"), rect: CGRect(x: r1.minX + 10, y: r1.maxY - 17, width: cardW - 20, height: 11), font: .monospacedSystemFont(ofSize: 7.0, weight: .bold), color: cMuted)
        drawText(ctx, p.payoffRatio.map { "Payoff \(Format.number($0))" } ?? "Payoff —", rect: CGRect(x: r1.minX + 10, y: r1.maxY - 35, width: cardW - 20, height: 16), font: .systemFont(ofSize: 11.5, weight: .bold), color: cInk)
        drawText(ctx, "Avg W: \(Format.money(p.averageWinner, currency: request.currency)) · Avg L: \(Format.money(p.averageLoser, currency: request.currency))", rect: CGRect(x: r1.minX + 10, y: r1.minY + 12, width: cardW - 20, height: 28), font: .systemFont(ofSize: 7.4), color: cMuted)

        // Card 2: Costs & Holding Time
        let r2 = CGRect(x: marginX + cardW + gap, y: cardY, width: cardW, height: cardH)
        drawRoundedRect(ctx, rect: r2, radius: 8, fill: cCardBg, stroke: cCardBorder, lineWidth: 0.85)
        drawText(ctx, L10n.tr("KOMİSYON & SÜRE", en: "COMMISSIONS & DURATION"), rect: CGRect(x: r2.minX + 10, y: r2.maxY - 17, width: cardW - 20, height: 11), font: .monospacedSystemFont(ofSize: 7.0, weight: .bold), color: cMuted)
        drawText(ctx, Format.money(p.totalFees, currency: request.currency), rect: CGRect(x: r2.minX + 10, y: r2.maxY - 35, width: cardW - 20, height: 16), font: .systemFont(ofSize: 11.5, weight: .bold), color: cInk)
        let avgMins = p.averageDuration.map { "\(Int(($0 / 60.0).rounded()))m" } ?? "—"
        drawText(ctx, L10n.tr("Ort. tutma süresi: \(avgMins) · En iyi/kötü seri: \(p.longestWinStreak)W / \(p.longestLossStreak)L", en: "Avg hold time: \(avgMins) · Streaks: \(p.longestWinStreak)W / \(p.longestLossStreak)L"), rect: CGRect(x: r2.minX + 10, y: r2.minY + 12, width: cardW - 20, height: 28), font: .systemFont(ofSize: 7.4), color: cMuted)

        // Card 3: Review & Data Scope
        let r3 = CGRect(x: marginX + (cardW + gap) * 2, y: cardY, width: cardW, height: cardH)
        drawRoundedRect(ctx, rect: r3, radius: 8, fill: cCardBg, stroke: cCardBorder, lineWidth: 0.85)
        drawText(ctx, L10n.tr("ŞEFFAF TANIMLAR", en: "METRIC DEFINITIONS"), rect: CGRect(x: r3.minX + 10, y: r3.maxY - 17, width: cardW - 20, height: 11), font: .monospacedSystemFont(ofSize: 7.0, weight: .bold), color: cMuted)
        drawText(ctx, "n = \(p.count) · R(\(p.rCount))", rect: CGRect(x: r3.minX + 10, y: r3.maxY - 35, width: cardW - 20, height: 16), font: .systemFont(ofSize: 11.5, weight: .bold), color: cBlue)
        let missingExitNote: String = p.missingExitTimestampCount > 0
            ? L10n.tr(" \(p.missingExitTimestampCount) kayıtta çıkış zamanı eksik.", en: " \(p.missingExitTimestampCount) missing exit time(s).")
            : ""
        drawText(ctx, L10n.tr("Net K/Z = Brüt − Masraf. Brüt Kâr/Zarar başabaş masraflarını içerir. DD kapanış sırasına göredir.\(missingExitNote)", en: "Net PnL = Gross − Fees. Gross Profit/Loss includes BE fees. DD follows exit chronology.\(missingExitNote)"), rect: CGRect(x: r3.minX + 10, y: r3.minY + 8, width: cardW - 20, height: 34), font: .systemFont(ofSize: 6.9), color: cMuted)

        return cardY
    }

    private static func drawSetupsAndDefinitionsSection(_ ctx: CGContext, topY: CGFloat, setups: [MetricGroup], currency: String) -> CGFloat {
        drawText(
            ctx,
            L10n.tr("STRATEJİ KIRILIMI (TARİHSEL KAYITLAR)", en: "STRATEGY BREAKDOWN (HISTORICAL RECORDS)"),
            rect: CGRect(x: marginX, y: topY - 15, width: contentWidth, height: 14),
            font: .monospacedSystemFont(ofSize: 8.4, weight: .bold),
            color: cInk
        )

        var y = topY - 22
        let visibleSetups = Array(setups.prefix(6))
        let rowH: CGFloat = 20
        let tableH = CGFloat(max(1, visibleSetups.count) + 1) * rowH
        let tableRect = CGRect(x: marginX, y: y - tableH, width: contentWidth, height: tableH)
        drawRoundedRect(ctx, rect: tableRect, radius: 7, fill: .white, stroke: nil)

        let headerRect = CGRect(x: tableRect.minX, y: tableRect.maxY - rowH, width: tableRect.width, height: rowH)
        ctx.saveGState()
        ctx.addPath(CGPath(roundedRect: tableRect, cornerWidth: 7, cornerHeight: 7, transform: nil))
        ctx.clip()
        ctx.setFillColor(cCardBg.cgColor)
        ctx.fill(headerRect)

        let cols: [(String, CGFloat, CGFloat, NSTextAlignment)] = [
            (L10n.tr("STRATEJİ", en: "STRATEGY"), 12, 166, .left),
            ("N", 180, 38, .right),
            ("WR %", 222, 48, .right),
            ("BE %", 274, 46, .right),
            (L10n.tr("ORT. R", en: "AVG R"), 324, 54, .right),
            (L10n.tr("NET K/Z", en: "NET PNL"), 382, 72, .right),
            (L10n.tr("UYUM %", en: "PLAN %"), 458, 50, .right)
        ]
        for col in cols {
            drawText(ctx, col.0, rect: CGRect(x: tableRect.minX + col.1, y: headerRect.minY + 4, width: col.2, height: 12), font: .monospacedSystemFont(ofSize: 7.2, weight: .bold), color: cMuted, alignment: col.3)
        }

        if visibleSetups.isEmpty {
            drawText(ctx, L10n.tr("Bu dönem için kayıtlı strateji bulunamadı.", en: "No recorded strategies in this period."), rect: CGRect(x: tableRect.minX + 12, y: tableRect.minY + 4, width: tableRect.width - 24, height: 13), font: .systemFont(ofSize: 8.5), color: cMuted)
        } else {
            for (idx, group) in visibleSetups.enumerated() {
                let rowY = tableRect.maxY - CGFloat(idx + 2) * rowH
                if idx.isMultiple(of: 2) {
                    ctx.saveGState()
                    ctx.setFillColor(cRowAlt.cgColor)
                    ctx.fill(CGRect(x: tableRect.minX, y: rowY, width: tableRect.width, height: rowH))
                    ctx.restoreGState()
                }
                let p = group.performance
                drawText(ctx, group.name, rect: CGRect(x: tableRect.minX + 12, y: rowY + 4, width: 166, height: 13), font: .systemFont(ofSize: 8.4, weight: .semibold), color: cInk)
                drawText(ctx, "\(p.count)", rect: CGRect(x: tableRect.minX + 180, y: rowY + 4, width: 38, height: 13), font: .monospacedSystemFont(ofSize: 8.0, weight: .regular), color: cMuted, alignment: .right)
                drawText(ctx, Format.percent(p.winRate), rect: CGRect(x: tableRect.minX + 222, y: rowY + 4, width: 48, height: 13), font: .monospacedSystemFont(ofSize: 8.0, weight: .medium), color: cInk, alignment: .right)
                drawText(ctx, Format.percent(p.breakevenRate), rect: CGRect(x: tableRect.minX + 274, y: rowY + 4, width: 46, height: 13), font: .monospacedSystemFont(ofSize: 8.0, weight: .medium), color: p.breakevens > 0 ? cBlue : cMuted, alignment: .right)
                drawText(ctx, Format.r(p.averageR), rect: CGRect(x: tableRect.minX + 324, y: rowY + 4, width: 54, height: 13), font: .monospacedSystemFont(ofSize: 8.0, weight: .bold), color: (p.averageR ?? 0) >= 0 ? cMint : cRed, alignment: .right)
                drawText(ctx, Format.money(p.netPnL, currency: currency), rect: CGRect(x: tableRect.minX + 382, y: rowY + 4, width: 72, height: 13), font: .monospacedSystemFont(ofSize: 8.0, weight: .semibold), color: p.netPnL >= 0 ? cMint : cRed, alignment: .right)
                drawText(ctx, Format.percent(p.compliance), rect: CGRect(x: tableRect.minX + 458, y: rowY + 4, width: 50, height: 13), font: .monospacedSystemFont(ofSize: 8.0, weight: .regular), color: p.compliance >= 80 ? cMint : cAmber, alignment: .right)
            }
        }
        ctx.restoreGState()
        drawRoundedRect(ctx, rect: tableRect, radius: 7, fill: nil, stroke: cCardBorder, lineWidth: 0.75)

        y = tableRect.minY - 10
        return y
    }

    private static func drawScreenshotsStrip(_ ctx: CGContext, topY: CGFloat, shots: [Data]) -> CGFloat {
        let images: [CGImage] = shots.prefix(4).compactMap { data in
            guard let ns = NSImage(data: data) else { return nil }
            var rect = CGRect(origin: .zero, size: ns.size)
            return ns.cgImage(forProposedRect: &rect, context: nil, hints: nil)
        }
        guard !images.isEmpty else { return topY }
        let stripH: CGFloat = 86
        let boxY = topY - stripH - 18
        drawText(ctx, L10n.tr("SEÇİLİ EKRAN GÖRÜNTÜLERİ", en: "SELECTED TRADE SCREENSHOTS"), rect: CGRect(x: marginX, y: topY - 14, width: contentWidth, height: 12), font: .monospacedSystemFont(ofSize: 8.0, weight: .bold), color: cInk)
        let gap: CGFloat = 8
        let thumbW = (contentWidth - gap * CGFloat(max(0, images.count - 1))) / CGFloat(images.count)
        for (i, cgImg) in images.enumerated() {
            let x = marginX + CGFloat(i) * (thumbW + gap)
            let rect = CGRect(x: x, y: boxY, width: thumbW, height: stripH)
            ctx.saveGState()
            let path = CGPath(roundedRect: rect, cornerWidth: 6, cornerHeight: 6, transform: nil)
            ctx.addPath(path)
            ctx.clip()
            ctx.draw(cgImg, in: rect)
            ctx.restoreGState()
            drawRoundedRect(ctx, rect: rect, radius: 6, fill: nil, stroke: cCardBorder, lineWidth: 0.75)
        }
        return boxY
    }

    // MARK: - Page 2 Sections

    private static func drawReviewNotesSection(_ ctx: CGContext, topY: CGFloat, notes: ReviewNotesSection) -> CGFloat {
        drawText(
            ctx,
            "DÖNEM DEĞERLENDİRMESİ & SONRAKİ DÖNEM EYLEM PLANI (\(notes.period.uppercased()))",
            rect: CGRect(x: marginX, y: topY - 15, width: contentWidth, height: 14),
            font: .monospacedSystemFont(ofSize: 8.4, weight: .bold),
            color: cBlue
        )

        let cards: [(String, String, NSColor)] = [
            ("NELER İŞE YARADI?", notes.worked, cMint),
            ("NELER İŞE YARAMADI?", notes.didNot, cRed),
            ("TEKRAR EDİLECEKLER", notes.repeatNext, cBlue),
            ("BIRAKILACAKLAR", notes.stop, cAmber)
        ]

        let gap: CGFloat = 10
        let colW = (contentWidth - gap) / 2
        let cellH: CGFloat = 68
        var y = topY - 22

        for (i, item) in cards.enumerated() {
            let row = i / 2
            let col = i % 2
            let x = marginX + CGFloat(col) * (colW + gap)
            let cellY = y - CGFloat(row + 1) * cellH - CGFloat(row) * gap
            let rect = CGRect(x: x, y: cellY, width: colW, height: cellH)
            drawRoundedRect(ctx, rect: rect, radius: 8, fill: cCardBg, stroke: item.2.withAlphaComponent(0.35), lineWidth: 0.75)
            drawText(ctx, item.0, rect: CGRect(x: x + 10, y: rect.maxY - 16, width: colW - 20, height: 11), font: .monospacedSystemFont(ofSize: 7.2, weight: .bold), color: item.2)
            let textVal = item.1.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Kayıt girilmedi." : item.1
            drawText(ctx, textVal, rect: CGRect(x: x + 10, y: cellY + 6, width: colW - 20, height: cellH - 25), font: .systemFont(ofSize: 8.0), color: cInk)
        }

        y -= (cellH * 2 + gap + 10)
        let adjH: CGFloat = 52
        let adjRect = CGRect(x: marginX, y: y - adjH, width: contentWidth, height: adjH)
        drawRoundedRect(ctx, rect: adjRect, radius: 8, fill: cBlue.withAlphaComponent(0.06), stroke: cBlue.withAlphaComponent(0.42), lineWidth: 0.9)
        drawText(ctx, "SONRAKİ DÖNEM İÇİN ANA ODAK / DÜZELTME", rect: CGRect(x: adjRect.minX + 12, y: adjRect.maxY - 16, width: contentWidth - 24, height: 11), font: .monospacedSystemFont(ofSize: 7.4, weight: .bold), color: cBlue)
        let adjText = notes.adjustment.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Belirtilmedi." : notes.adjustment
        drawText(ctx, adjText, rect: CGRect(x: adjRect.minX + 12, y: adjRect.minY + 6, width: contentWidth - 24, height: 28), font: .systemFont(ofSize: 8.6, weight: .medium), color: cInk)

        return adjRect.minY
    }

    private static func drawSessionAndMistakesSection(_ ctx: CGContext, topY: CGFloat, sessions: [MetricGroup], mistakes: [MetricGroup], currency: String) -> CGFloat {
        let gap: CGFloat = 12
        let halfW = (contentWidth - gap) / 2
        let boxH: CGFloat = 148
        let boxY = topY - boxH

        // Left: Session Breakdown
        let leftRect = CGRect(x: marginX, y: boxY, width: halfW, height: boxH)
        drawRoundedRect(ctx, rect: leftRect, radius: 8, fill: .white, stroke: cCardBorder, lineWidth: 0.75)
        drawText(ctx, "SEANS PERFORMANS DAĞILIMI", rect: CGRect(x: leftRect.minX + 12, y: leftRect.maxY - 20, width: halfW - 24, height: 12), font: .monospacedSystemFont(ofSize: 7.8, weight: .bold), color: cInk)

        if sessions.isEmpty {
            drawText(ctx, "Seans verisi bulunamadı.", rect: CGRect(x: leftRect.minX + 12, y: leftRect.midY - 8, width: halfW - 24, height: 14), font: .systemFont(ofSize: 8.5), color: cMuted)
        } else {
            for (idx, s) in sessions.prefix(5).enumerated() {
                let rowY = leftRect.maxY - 42 - CGFloat(idx) * 21
                if idx.isMultiple(of: 2) {
                    ctx.saveGState()
                    ctx.setFillColor(cRowAlt.cgColor)
                    ctx.fill(CGRect(x: leftRect.minX + 6, y: rowY - 2, width: halfW - 12, height: 18))
                    ctx.restoreGState()
                }
                drawText(ctx, shortSessionLabel(s.name), rect: CGRect(x: leftRect.minX + 12, y: rowY, width: 102, height: 14), font: .systemFont(ofSize: 8.0, weight: .semibold), color: cInk)
                drawText(ctx, "n=\(s.performance.count) · \(Format.percent(s.performance.winRate))", rect: CGRect(x: leftRect.minX + 114, y: rowY, width: 66, height: 14), font: .monospacedSystemFont(ofSize: 7.2, weight: .regular), color: cMuted)
                drawText(ctx, Format.money(s.performance.netPnL, currency: currency), rect: CGRect(x: leftRect.maxX - 74, y: rowY, width: 62, height: 14), font: .monospacedSystemFont(ofSize: 7.8, weight: .bold), color: s.performance.netPnL >= 0 ? cMint : cRed, alignment: .right)
            }
        }

        // Right: Rule Violation / Process Audit
        let rightRect = CGRect(x: marginX + halfW + gap, y: boxY, width: halfW, height: boxH)
        drawRoundedRect(ctx, rect: rightRect, radius: 8, fill: .white, stroke: cCardBorder, lineWidth: 0.75)
        drawText(ctx, "SÜREÇ DENETİMİ (KURAL İHLAL MALİYETİ)", rect: CGRect(x: rightRect.minX + 12, y: rightRect.maxY - 20, width: halfW - 24, height: 12), font: .monospacedSystemFont(ofSize: 7.8, weight: .bold), color: cAmber)

        if mistakes.isEmpty {
            drawText(ctx, "Kural ihlali kaydedilmedi — tam plan disiplini korundu.", rect: CGRect(x: rightRect.minX + 12, y: rightRect.midY - 8, width: halfW - 24, height: 24), font: .systemFont(ofSize: 8.5, weight: .medium), color: cMint)
        } else {
            for (idx, m) in mistakes.prefix(5).enumerated() {
                let rowY = rightRect.maxY - 42 - CGFloat(idx) * 21
                if idx.isMultiple(of: 2) {
                    ctx.saveGState()
                    ctx.setFillColor(cRowAlt.cgColor)
                    ctx.fill(CGRect(x: rightRect.minX + 6, y: rowY - 2, width: halfW - 12, height: 18))
                    ctx.restoreGState()
                }
                drawText(ctx, L10n.text(m.name), rect: CGRect(x: rightRect.minX + 12, y: rowY, width: 132, height: 14), font: .systemFont(ofSize: 7.3, weight: .semibold), color: cInk)
                drawText(ctx, "\(m.performance.count)x · \(Format.r(m.performance.totalR))", rect: CGRect(x: rightRect.minX + 144, y: rowY, width: 48, height: 14), font: .monospacedSystemFont(ofSize: 7.0, weight: .medium), color: cAmber, alignment: .right)
                drawText(ctx, Format.money(m.performance.netPnL, currency: currency), rect: CGRect(x: rightRect.maxX - 60, y: rowY, width: 50, height: 14), font: .monospacedSystemFont(ofSize: 7.3, weight: .bold), color: m.performance.netPnL >= 0 ? cAmber : cRed, alignment: .right)
            }
        }

        return boxY
    }

    private static func drawNotableTradesSection(_ ctx: CGContext, topY: CGFloat, trades: [TradeRecord], request: ReportRequest) -> CGFloat {
        let minBottomY: CGFloat = 54
        let availableH = topY - minBottomY
        guard availableH >= 80 else { return topY }

        drawText(
            ctx,
            "DÖNEM İŞLEM ÖZETİ (SON İŞLEMLER · TOPLAM \(trades.count))",
            rect: CGRect(x: marginX, y: topY - 15, width: contentWidth, height: 14),
            font: .monospacedSystemFont(ofSize: 8.2, weight: .bold),
            color: cInk
        )

        let rowH: CGFloat = 19
        let maxRows = max(1, min(14, Int((availableH - 26) / rowH) - 1))
        let displayTrades = Array(trades.reversed().prefix(maxRows))
        let tableH = CGFloat(displayTrades.count + 1) * rowH
        let tableRect = CGRect(x: marginX, y: topY - 22 - tableH, width: contentWidth, height: tableH)
        drawRoundedRect(ctx, rect: tableRect, radius: 7, fill: .white, stroke: nil)

        let headerRect = CGRect(x: tableRect.minX, y: tableRect.maxY - rowH, width: tableRect.width, height: rowH)
        ctx.saveGState()
        ctx.addPath(CGPath(roundedRect: tableRect, cornerWidth: 7, cornerHeight: 7, transform: nil))
        ctx.clip()
        ctx.setFillColor(cCardBg.cgColor)
        ctx.fill(headerRect)

        let cols: [(String, CGFloat, CGFloat, NSTextAlignment)] = [
            ("TARİH", 10, 72, .left),
            ("PARİTE", 84, 54, .left),
            ("YÖN", 140, 36, .left),
            ("SEANS", 178, 62, .left),
            ("KURULUM", 242, 114, .left),
            ("R", 358, 44, .right),
            ("NET K/Z", 404, 66, .right),
            ("NOT", 474, 36, .right)
        ]
        for col in cols {
            drawText(ctx, col.0, rect: CGRect(x: tableRect.minX + col.1, y: headerRect.minY + 4, width: col.2, height: 11), font: .monospacedSystemFont(ofSize: 6.9, weight: .bold), color: cMuted, alignment: col.3)
        }

        for (idx, t) in displayTrades.enumerated() {
            let rowY = tableRect.maxY - CGFloat(idx + 2) * rowH
            if idx.isMultiple(of: 2) {
                ctx.saveGState()
                ctx.setFillColor(cRowAlt.cgColor)
                ctx.fill(CGRect(x: tableRect.minX, y: rowY, width: tableRect.width, height: rowH))
                ctx.restoreGState()
            }
            let dateStr = Format.date(t.date, calendar: request.calendar)
            drawText(ctx, dateStr, rect: CGRect(x: tableRect.minX + 10, y: rowY + 3.5, width: 72, height: 12), font: .monospacedSystemFont(ofSize: 7.2, weight: .regular), color: cMuted)
            drawText(ctx, t.instrument, rect: CGRect(x: tableRect.minX + 84, y: rowY + 3.5, width: 54, height: 12), font: .systemFont(ofSize: 7.8, weight: .bold), color: cInk)
            drawText(ctx, t.direction, rect: CGRect(x: tableRect.minX + 140, y: rowY + 3.5, width: 36, height: 12), font: .monospacedSystemFont(ofSize: 7.2, weight: .semibold), color: t.direction == "Long" ? cMint : cRed)
            drawText(ctx, shortSessionLabel(t.session), rect: CGRect(x: tableRect.minX + 178, y: rowY + 3.5, width: 62, height: 12), font: .systemFont(ofSize: 7.4), color: cMuted)
            drawText(ctx, t.setupName, rect: CGRect(x: tableRect.minX + 242, y: rowY + 3.5, width: 114, height: 12), font: .systemFont(ofSize: 7.6), color: cInk)
            drawText(ctx, t.isBreakevenOutcome ? "BE" : Format.r(t.rMultiple), rect: CGRect(x: tableRect.minX + 358, y: rowY + 3.5, width: 44, height: 12), font: .monospacedSystemFont(ofSize: 7.6, weight: .semibold), color: t.isBreakevenOutcome ? cBlue : ((t.rMultiple ?? 0) >= 0 ? cMint : cRed), alignment: .right)
            drawText(ctx, Format.money(t.netPnL, currency: request.currency), rect: CGRect(x: tableRect.minX + 404, y: rowY + 3.5, width: 66, height: 12), font: .monospacedSystemFont(ofSize: 7.6, weight: .bold), color: t.isBreakevenOutcome ? cBlue : (t.netPnL >= 0 ? cMint : cRed), alignment: .right)
            drawText(ctx, t.isBreakevenOutcome ? "BE" : (t.compliant ? (t.grade.isEmpty ? "✓" : t.grade) : "İHLAL"), rect: CGRect(x: tableRect.minX + 474, y: rowY + 3.5, width: 36, height: 12), font: .monospacedSystemFont(ofSize: 7.2, weight: .bold), color: t.isBreakevenOutcome ? cBlue : (t.compliant ? cMint : cAmber), alignment: .right)
        }
        ctx.restoreGState()
        drawRoundedRect(ctx, rect: tableRect, radius: 7, fill: nil, stroke: cCardBorder, lineWidth: 0.75)

        return tableRect.minY
    }

    private static func shortSessionLabel(_ raw: String) -> String {
        switch raw {
        case "NY AM": return "NY AM"
        case "NY PM": return "NY PM"
        case "NY Lunch": return "NY Öğle"
        case "London": return "Londra"
        case "Asia": return "Asya"
        default: return L10n.text(raw)
        }
    }

    private static func drawFooter(_ ctx: CGContext, pageNumber: Int, totalPages: Int, request: ReportRequest) {
        ctx.saveGState()
        ctx.setStrokeColor(cCardBorder.cgColor)
        ctx.setLineWidth(0.6)
        ctx.move(to: CGPoint(x: marginX, y: 38))
        ctx.addLine(to: CGPoint(x: pageWidth - marginX, y: 38))
        ctx.strokePath()
        ctx.restoreGState()

        drawText(
            ctx,
            L10n.tr(
                "JOURNIVEX · \(AppAttribution.creditText) · %100 Yerel Cihaz İçi Rapor",
                en: "JOURNIVEX · Developed by \(AppAttribution.developerName) · 100% On-Device Local Report"
            ),
            rect: CGRect(x: marginX, y: 24, width: contentWidth - 90, height: 11),
            font: .systemFont(ofSize: 7.4),
            color: cMuted
        )
        drawText(
            ctx,
            L10n.tr("Sayfa \(pageNumber) / \(totalPages)", en: "Page \(pageNumber) / \(totalPages)"),
            rect: CGRect(x: pageWidth - marginX - 80, y: 24, width: 80, height: 11),
            font: .monospacedSystemFont(ofSize: 7.4, weight: .semibold),
            color: cMuted,
            alignment: .right
        )
        drawText(
            ctx,
            AppAttribution.scopeNotice,
            rect: CGRect(x: marginX, y: 4, width: contentWidth, height: 19),
            font: .systemFont(ofSize: 6.2),
            color: cMuted
        )
    }

    // MARK: - Low-Level CoreGraphics + NSAttributedString Primitives

    private static func drawRoundedRect(_ ctx: CGContext, rect: CGRect, radius: CGFloat, fill: NSColor?, stroke: NSColor?, lineWidth: CGFloat = 1.0) {
        ctx.saveGState()
        let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
        if let fill {
            ctx.addPath(path)
            ctx.setFillColor(fill.cgColor)
            ctx.fillPath()
        }
        if let stroke {
            ctx.addPath(path)
            ctx.setStrokeColor(stroke.cgColor)
            ctx.setLineWidth(lineWidth)
            ctx.strokePath()
        }
        ctx.restoreGState()
    }

    private static func drawText(_ ctx: CGContext, _ string: String, rect: CGRect, font: NSFont, color: NSColor, alignment: NSTextAlignment = .left) {
        let style = NSMutableParagraphStyle()
        style.alignment = alignment
        style.lineBreakMode = .byWordWrapping
        style.lineSpacing = 1.6
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: style
        ]
        let attrStr = NSAttributedString(string: string, attributes: attrs)
        ctx.saveGState()
        NSGraphicsContext.saveGraphicsState()
        let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: false)
        NSGraphicsContext.current = nsCtx
        attrStr.draw(with: rect, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
        NSGraphicsContext.restoreGraphicsState()
        ctx.restoreGState()
    }

    private static func compactMoney(_ value: Double, currency: String) -> String {
        let sign = value < 0 ? "-" : ""
        let absVal = abs(value)
        let sym = currency == "USD" ? "$" : currency == "EUR" ? "€" : currency == "GBP" ? "£" : "\(currency) "
        if absVal >= 1000 {
            return String(format: "%@%@%.1fk", sign, sym, absVal / 1000.0)
        }
        return String(format: "%@%@%.0f", sign, sym, absVal)
    }
}
