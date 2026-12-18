import SwiftUI
import AppKit
import UniformTypeIdentifiers

/// Dedicated Reports & Exports workstation supporting all 7 native PDF report templates,
/// plus JSON full backup/restore and CSV export/import — strictly local, zero external transmission.
struct ReportsExportsView: View {
    @Environment(JournalStore.self) private var store
    @Environment(\.presentRootSheet) private var presentRootSheet

    @State private var selectedTemplate: PDFReportService.ReportTemplate = .monthlyPerformance
    @State private var referenceDate = Date()
    @State private var includeScreenshots = true
    @State private var lastExportURL: URL? = nil
    @State private var statusMessage: String? = nil

    private var reportInterval: DateInterval {
        let cal = store.preferences.calendar
        switch selectedTemplate {
        case .dailyJournal:
            return cal.dateInterval(of: .day, for: referenceDate) ?? DateInterval(start: referenceDate, duration: 86400)
        case .weeklyJournal:
            return cal.dateInterval(of: .weekOfYear, for: referenceDate) ?? DateInterval(start: referenceDate, duration: 7 * 86400)
        case .monthlyPerformance:
            return cal.dateInterval(of: .month, for: referenceDate) ?? DateInterval(start: referenceDate, duration: 30 * 86400)
        case .annualHistoricalSummary:
            return cal.dateInterval(of: .year, for: referenceDate) ?? DateInterval(start: referenceDate, duration: 365 * 86400)
        case .accountHistory, .strategyComparison, .tradeReview:
            let ordered = AnalyticsEngine.ordered(store.scopedTrades)
            if let first = ordered.first?.date, let last = ordered.last?.date {
                return DateInterval(start: first, end: max(first.addingTimeInterval(1), last.addingTimeInterval(1)))
            }
            return DateInterval(start: referenceDate, duration: 86400)
        }
    }

    private var scopedReportTrades: [TradeRecord] {
        switch selectedTemplate {
        case .accountHistory, .strategyComparison, .tradeReview:
            return store.scopedTrades
        default:
            let int = reportInterval
            return store.scopedTrades.filter { $0.date >= int.start && $0.date < int.end }
        }
    }

    var body: some View {
        let trades = scopedReportTrades
        let perf = AnalyticsEngine.performance(trades)

        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) {
                PageHeader(
                    title: L10n.tr("Raporlar ve Dışa Aktarma", en: "Reports & Exports"),
                    subtitle: L10n.tr(
                        "7 yerel PDF rapor şablonu, tam JSON yedekleme/geri yükleme ve CSV aktarımı — tamamen cihazınızda.",
                        en: "7 native PDF report templates, full JSON backup/restore, and CSV export/import — strictly on your Mac."
                    )
                )

                if let url = lastExportURL {
                    HStack(spacing: 12) {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.positive)
                        Text(L10n.tr("Rapor kaydedildi: \(url.lastPathComponent)", en: "Report saved: \(url.lastPathComponent)"))
                            .font(.system(size: 12.5, weight: .medium))
                        Spacer()
                        Button { SandboxFileAccess.openInWorkspace(url) } label: { Label(L10n.tr("Aç", en: "Open"), systemImage: "doc.viewfinder") }
                            .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                        Button { SandboxFileAccess.revealInFinder(url) } label: { Label("Finder", systemImage: "folder") }
                            .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                        Button { lastExportURL = nil } label: { Image(systemName: "xmark").font(.caption) }
                            .buttonStyle(.plain).foregroundStyle(Palette.muted)
                    }
                    .padding(12)
                    .background(Palette.positive.opacity(0.08), in: RoundedRectangle(cornerRadius: 9))
                    .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(Palette.positive.opacity(0.28)))
                }

                if let msg = statusMessage {
                    Text(msg).font(EdgeType.caption).foregroundStyle(Palette.info)
                }

                Panel(
                    title: L10n.tr("PDF Rapor Şablonları (7 Şablon)", en: "Native PDF Report Templates (7 Templates)"),
                    subtitle: L10n.tr("Raporlar CoreGraphics / PDFKit ile yerel olarak üretilir ve hiçbir harici servise gönderilmez.", en: "Reports are generated locally via CoreGraphics / PDFKit and are never sent to external services.")
                ) {
                    VStack(alignment: .leading, spacing: 16) {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 10)], spacing: 10) {
                            ForEach(PDFReportService.ReportTemplate.allCases) { tpl in
                                let active = selectedTemplate == tpl
                                Button { selectedTemplate = tpl } label: {
                                    VStack(alignment: .leading, spacing: 6) {
                                        HStack {
                                            Image(systemName: tpl.icon)
                                                .foregroundStyle(active ? Palette.info : Palette.muted)
                                            Spacer()
                                            if active {
                                                Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.info)
                                            }
                                        }
                                        Text(tpl.displayName)
                                            .font(.system(size: 12.5, weight: .semibold))
                                            .foregroundStyle(Palette.ink)
                                        Text(tpl.subtitle)
                                            .font(.system(size: 10.5))
                                            .foregroundStyle(Palette.muted)
                                            .lineLimit(2)
                                    }
                                    .padding(12)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(active ? Palette.selectedFill : Palette.field.opacity(0.45), in: RoundedRectangle(cornerRadius: 9))
                                    .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(active ? Palette.info.opacity(0.6) : Palette.line, lineWidth: active ? 1.2 : 1))
                                    .contentShape(RoundedRectangle(cornerRadius: 9))
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        HStack(spacing: 18) {
                            DatePicker(L10n.tr("Dönem Tarihi", en: "Period Date"), selection: $referenceDate, displayedComponents: .date)
                                .frame(maxWidth: 230)
                            Toggle(L10n.tr("Ekran görüntülerini dahil et", en: "Include user screenshots"), isOn: $includeScreenshots)
                                .toggleStyle(.checkbox)
                            Spacer()
                            Button { exportPDF() } label: {
                                Label(L10n.tr("PDF Raporu Oluştur", en: "Export PDF Report"), systemImage: "doc.richtext")
                            }
                            .buttonStyle(EdgeButtonStyle())
                        }

                        // Preview summary of selected period
                        HStack(spacing: 20) {
                            Text("\(L10n.tr("Hesap", en: "Account")): \(store.selectedAccount.displayName)")
                            Text("\(L10n.tr("Kapsam", en: "Records")): n = \(perf.count)")
                            Text("Net: \(Format.money(perf.netPnL, currency: store.accountCurrency))").foregroundStyle(Palette.outcome(perf.netPnL))
                            Text("WR: \(perf.count > 0 ? Format.percent(perf.winRate) : "—")")
                            Text("PF: \(Format.factor(perf))")
                            Spacer()
                        }
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundStyle(Palette.muted)
                        .padding(10)
                        .background(Palette.field.opacity(0.45), in: RoundedRectangle(cornerRadius: 7))
                    }
                }

                // Data Portability: JSON & CSV
                Panel(
                    title: L10n.tr("JSON Yedekleme ve CSV Veri Aktarımı", en: "JSON Backup & CSV Data Portability"),
                    subtitle: L10n.tr("Tam veri taşınabilirliği için JSON ve CSV yedekleriyle uyumludur; önceki sürüm yedekleri otomatik içe aktarılır.", en: "Full data portability with JSON and CSV backups; previous-version backups import automatically.")
                ) {
                    HStack(spacing: 12) {
                        Button { exportArchive(csv: false) } label: {
                            Label(L10n.tr("JSON Tam Yedek Dışa Aktar", en: "Export Full JSON Backup"), systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(EdgeButtonStyle(prominent: false))

                        Button { exportArchive(csv: true) } label: {
                            Label(L10n.tr("CSV İşlem Tablosu Dışa Aktar", en: "Export Trades CSV"), systemImage: "tablecells")
                        }
                        .buttonStyle(EdgeButtonStyle(prominent: false))

                        Button { presentRootSheet?(.csvImport(UUID())) } label: {
                            Label(L10n.tr("CSV İçe Aktar", en: "Import CSV"), systemImage: "square.and.arrow.down")
                        }
                        .buttonStyle(EdgeButtonStyle(prominent: false))

                        Button {
                            do {
                                if let url = try store.createRecoverySnapshot(reason: "manual") {
                                    statusMessage = L10n.tr("Yerel kurtarma yedeği kaydedildi: \(url.lastPathComponent)", en: "Local recovery backup saved: \(url.lastPathComponent)")
                                }
                            } catch { store.report(error) }
                        } label: {
                            Label(L10n.tr("Hızlı Yerel Yedek Al", en: "Create Local Snapshot"), systemImage: "externaldrive.badge.plus")
                        }
                        .buttonStyle(EdgeButtonStyle(prominent: false))
                    }
                }

                Text(AppAttribution.scopeNotice)
                    .font(.caption)
                    .foregroundStyle(Palette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .pagePadding()
        }
        .background(Palette.canvas)
    }

    private func exportPDF() {
        let cal = store.preferences.calendar
        let interval = reportInterval
        let periodLabel = "\(Format.date(interval.start, calendar: cal)) – \(Format.date(interval.end.addingTimeInterval(-1), calendar: cal))"
        let trades = scopedReportTrades

        var embeddedShots: [Data] = []
        if includeScreenshots {
            for t in trades.reversed() where embeddedShots.count < 4 {
                if let firstShot = store.model(t.id)?.screenshots.first {
                    embeddedShots.append(firstShot.thumbnailData)
                }
            }
        }

        let request = PDFReportService.ReportRequest(
            template: selectedTemplate,
            title: selectedTemplate.displayName,
            subtitle: selectedTemplate.subtitle,
            periodLabel: periodLabel,
            accountName: store.selectedAccount.displayName,
            currency: store.accountCurrency,
            startingBalance: store.selectedAccount.startingBalance,
            trades: trades,
            allAccountTrades: store.scopedTrades,
            calendar: cal,
            strategyMetrics: store.scopedStrategyMetrics,
            tradeReviews: store.workspace.tradeReviews,
            embeddedScreenshots: embeddedShots
        )
        let fileName = PDFReportService.sanitizedFileName(prefix: "Logverna-\(selectedTemplate.fileSlug)", period: selectedTemplate.fileSlug, date: referenceDate)
        switch PDFReportService.exportWithSavePanel(request: request, suggestedFileName: fileName) {
        case .success(let url):
            lastExportURL = url
            statusMessage = nil
        case .failure(let error):
            store.report(error)
        case nil:
            break
        }
    }

    private func exportArchive(csv: Bool) {
        do {
            let data = csv ? Data(try CSVCodec.export(store.trades).utf8) : try BackupService.encode(BackupService.archive(store))
            let panel = NSSavePanel()
            panel.allowedContentTypes = csv ? [.commaSeparatedText] : [.json]
            panel.nameFieldStringValue = "Logverna-\(Date().formatted(.iso8601.year().month().day().dateSeparator(.dash)))\(csv ? ".csv" : ".json")"
            guard panel.runModal() == .OK, let url = panel.url else { return }
            try SandboxFileAccess.withScopedAccess(to: url) {
                try data.write(to: url, options: .atomic)
            }
            lastExportURL = url
        } catch { store.report(error) }
    }
}
