import SwiftUI

struct AccountPicker: View {
    @Environment(JournalStore.self) private var store
    var body: some View {
        Picker(L10n.tr("Hesap", en: "Account"), selection: Binding(get: { store.selectedAccount.id }, set: { id in
            do { try store.updateWorkspace { $0.selectedAccountID = id } } catch { store.report(error) }
        })) {
            ForEach(store.workspace.accounts) { account in Text(account.displayName + (account.active ? "" : " · \(L10n.tr("Arşiv", en: "Archived"))")).tag(account.id) }
        }.labelsHidden().frame(maxWidth: 210).help(L10n.tr("Tüm performans ekranları seçili hesaba göre filtrelenir.", en: "All performance screens filter by the selected account."))
    }
}
struct AccountRiskView: View {
    @Environment(JournalStore.self) private var store
    @Environment(\.presentRootSheet) private var presentRootSheet
    @State private var flowKind = "Deposit"
    @State private var flowAmountText = ""
    @State private var flowNote = ""

    var body: some View {
        let account = store.selectedAccount
        let risk = store.scopedRisk
        let accountFlows = store.workspace.accountCashFlows.filter { $0.accountID == account.id }
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 24) {
                HStack {
                    PageHeader(title: L10n.tr("Hesaplar ve Kayıtlar", en: "Accounts & Records"), subtitle: L10n.tr("Başlangıç bakiyesi, gerçekleşen K/Z, para yatırma/çekme, masraflar ve kullanıcı tanımlı limit karşılaştırmaları.", en: "Starting balance, realized PnL, recorded deposits/withdrawals, fees, and user-configured limit comparisons."))
                    Spacer()
                    Button(L10n.tr("Hesap Ekle", en: "Add Account")) { presentRootSheet?(.accountEditor(AccountEditorRoute(account: TradingAccount()))) }.buttonStyle(EdgeButtonStyle())
                }
                HStack {
                    AccountPicker()
                    Badge(text: account.category, color: Palette.blue)
                    Spacer()
                    Button(L10n.tr("Hesabı ve kuralları düzenle", en: "Edit Account & Rules")) { presentRootSheet?(.accountEditor(AccountEditorRoute(account: account))) }.buttonStyle(EdgeButtonStyle(prominent: false))
                }
                GlassRibbon(accent: Palette.outcome(risk.realized)) {
                    HStack(spacing: 0) {
                        TerminalMetric(
                            title: L10n.tr("Kayıtlı Bakiye (Nakit Akışlı)", en: "Recorded Balance (Cash-Flow Adj.)"),
                            value: Format.money(risk.balance, currency: account.currency),
                            subtitle: "\(L10n.tr("İşlem Bakiyesi", en: "Trading Only")) \(Format.money(risk.tradingBalance, currency: account.currency)) · \(L10n.tr("Masraf", en: "Fees")) \(Format.money(risk.totalFees, currency: account.currency))"
                        )
                        riskDivider
                        TerminalMetric(
                            title: L10n.tr("Gerçekleşen İşlem Net", en: "Realized Trading Net"),
                            value: Format.money(risk.realized, currency: account.currency),
                            color: Palette.outcome(risk.realized),
                            subtitle: "\(L10n.tr("Yatırma/Çekme", en: "Dep/Wdr")): +\(Format.money(risk.totalDeposits, currency: account.currency)) / −\(Format.money(risk.totalWithdrawals, currency: account.currency))"
                        )
                        riskDivider
                        TerminalMetric(
                            title: L10n.tr("Kayıp Sınırına Mesafe", en: "Configured Limit Buffer"),
                            value: risk.remaining.map { Format.money($0, currency: account.currency) } ?? L10n.tr("Doğrulanamıyor / Tanımsız", en: "Unavailable / Not set"),
                            color: (risk.remaining ?? 0) < 0 ? Palette.red : Palette.ink,
                            subtitle: "\(account.rules.drawdownMethod) · \(L10n.tr("Yalnızca işlem K/Z", en: "Trading P&L only"))"
                        )
                        riskDivider
                        TerminalMetric(
                            title: L10n.tr("İşlem Günü", en: "Trading Days"),
                            value: "\(risk.days) / \(account.rules.minimumDays.map(String.init) ?? "—")",
                            subtitle: L10n.tr("Bugün \(risk.todayCount) giriş", en: "\(risk.todayCount) entries today")
                        )
                    }
                }
                .edgeEntrance(delay: 0.03)
                .tourAnchor(.accountsRisk)
                if risk.unverified {
                    Label(
                        risk.unverifiedReason ?? L10n.tr("Mevcut tarihsel verilerle doğrulanamıyor: çıkış zamanı eksik veya kural canlı gün içi equity verisi gerektiriyor. Canlı aracı kurum verisi mevcut değildir.", en: "Unverifiable using available historical data: exit timestamp missing or rule requires live intraday equity. Live brokerage equity is unavailable."),
                        systemImage: "exclamationmark.shield"
                    )
                    .foregroundStyle(Palette.amber)
                    .font(.callout)
                }
                if risk.historicalBreach { Label(L10n.tr("Kayıtlı kapanışlarda kullanıcı tanımlı kayıp sınırı aşıldı. Geçmiş ihlal sonraki kazançla silinmez.", en: "Recorded executions breached a user-configured loss limit. Historical breaches are not erased by later profits."), systemImage: "exclamationmark.triangle").foregroundStyle(Palette.red).font(.callout) }
                HStack(alignment: .top, spacing: 24) {
                    Panel(title: L10n.tr("Hesap Performansı", en: "Account Performance"), subtitle: L10n.tr("İşlem kayıtları · Net sonuç", en: "Recorded executions · Net P&L")) {
                        EquityChart(points: store.scopedCurve, height: 295)
                    }
                    Panel(title: L10n.tr("Kural Panosu", en: "Risk Rules")) {
                        VStack(alignment: .leading, spacing: 12) {
                            if let target = account.rules.profitTarget, target > 0 {
                                riskGauge(L10n.tr("Kâr hedefi", en: "Profit target"), value: "\(Format.money(risk.realized, currency: account.currency)) / \(Format.money(target, currency: account.currency))", progress: max(0, min(1, risk.realized / target)), tint: Palette.mint)
                            } else {
                                riskRow(L10n.tr("Kâr hedefi", en: "Profit target"), value: L10n.tr("Tanımlanmadı", en: "Not set"))
                            }
                            if let maxLoss = account.rules.maximumLoss, maxLoss > 0, let rem = risk.remaining {
                                riskGauge(L10n.tr("Kayıp sınırı tamponu", en: "Max loss buffer"), value: Format.money(rem, currency: account.currency), progress: max(0, min(1, rem / maxLoss)), tint: rem < maxLoss * 0.25 ? Palette.red : Palette.mint)
                            }
                            if let dailyCap = account.rules.dailyLoss, dailyCap > 0, let dailyRem = risk.dailyRemaining {
                                riskGauge(L10n.tr("Günlük kalan pay", en: "Daily loss buffer"), value: Format.money(dailyRem, currency: account.currency), progress: max(0, min(1, dailyRem / dailyCap)), tint: dailyRem < dailyCap * 0.25 ? Palette.red : Palette.blue)
                            } else {
                                riskRow(L10n.tr("Günlük kalan pay", en: "Daily loss buffer"), value: L10n.tr("Tanımlanmadı", en: "Not set"))
                            }
                            riskRow(L10n.tr("Bugünkü net sonuç", en: "Today's net P&L"), value: Format.money(risk.today, currency: account.currency), color: Palette.outcome(risk.today))
                            riskRow(L10n.tr("Drawdown yöntemi", en: "Drawdown method"), value: account.rules.drawdownMethod)
                            riskRow(L10n.tr("Bakiye alt sınırı", en: "Balance floor"), value: risk.floor.map { Format.money($0, currency: account.currency) } ?? L10n.tr("Kullanılamıyor", en: "Unavailable"))
                            riskRow(L10n.tr("Bugünkü giriş sayısı", en: "Entries today"), value: "\(risk.todayCount) / \(account.rules.dailyTradeCount.map(String.init) ?? "—")")
                            if let cons = risk.consistency {
                                let cap = account.rules.consistencyPercent ?? 100
                                riskGauge(L10n.tr("En iyi gün / toplam kâr", en: "Best day / total profit"), value: Format.percent(cons) + (account.rules.consistencyPercent.map { cons > $0 ? L10n.tr(" · Aşıldı", en: " · Exceeded") : " / \(Format.percent($0))" } ?? ""), progress: max(0, min(1, cons / max(1, cap))), tint: (account.rules.consistencyPercent.map { cons > $0 } ?? false) ? Palette.amber : Palette.blue)
                            } else {
                                riskRow(L10n.tr("En iyi gün / toplam kâr", en: "Best day / total profit"), value: L10n.tr("Pozitif net kâr gerekli", en: "Requires positive net P&L"))
                            }
                            riskRow(L10n.tr("Risk miktarı sınır aşımı", en: "Oversized risk trades"), value: L10n.tr("\(risk.oversizedTrades) işlem", en: "\(risk.oversizedTrades) trades"), color: risk.oversizedTrades > 0 ? Palette.amber : Palette.ink)
                            riskRow(L10n.tr("Günlük sayı sınır aşımı", en: "Daily count breaches"), value: L10n.tr("\(risk.dailyCountBreaches) gün", en: "\(risk.dailyCountBreaches) days"), color: risk.dailyCountBreaches > 0 ? Palette.amber : Palette.ink)
                        }
                    }.frame(maxWidth: 350)
                }
                Panel(title: L10n.tr("Hesapları Karşılaştır", en: "Compare Accounts"), subtitle: L10n.tr("Para birimleri ayrı tutulur; döviz dönüşümü yapılmaz.", en: "Currencies stay separate; no FX conversion applied.")) {
                    ForEach(store.workspace.accounts) { a in
                        let isSelected = a.id == account.id
                        let p = isSelected ? store.scopedPerformance : (store.scopedAccountPerformances[a.id] ?? Performance())
                        Button { do { try store.updateWorkspace { $0.selectedAccountID = a.id } } catch { store.report(error) } } label: {
                            HStack(spacing: 12) {
                                Circle().fill(isSelected ? Palette.ink : Palette.muted.opacity(0.35)).frame(width: 6, height: 6)
                                Text(a.displayName).fontWeight(isSelected ? .semibold : .medium).foregroundStyle(Palette.ink)
                                Badge(text: a.active ? a.category : L10n.tr("Arşiv", en: "Archived"), color: Palette.muted)
                                Spacer()
                                Text("n = \(p.count)").foregroundStyle(Palette.muted)
                                Text(Format.r(p.averageR)).foregroundStyle(Palette.outcome(p.averageR ?? 0)).frame(width: 85, alignment: .trailing)
                                Text(Format.money(p.netPnL, currency: a.currency)).fontWeight(.semibold).foregroundStyle(Palette.outcome(p.netPnL)).frame(width: 145, alignment: .trailing)
                            }
                            .font(.system(size: 12.5)).monospacedDigit()
                            .padding(.horizontal, 12).padding(.vertical, 10)
                            .background(isSelected ? Palette.selectedFill : Palette.panel, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(isSelected ? Palette.muted.opacity(0.45) : Palette.line, lineWidth: 1))
                            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
                Panel(title: L10n.tr("Kayıtlı Para Yatırma ve Çekmeler", en: "Recorded Deposits & Withdrawals"), subtitle: L10n.tr("Manuel nakit hareketleri yalnızca kayıtlı bakiyeyi günceller; gerçekleşen işlem K/Z hesaplamalarını değiştirmez.", en: "Manual cash flows update recorded balance only and remain separate from realized trading PnL.")) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 10) {
                            Picker("", selection: $flowKind) {
                                Text(L10n.tr("Para Yatırma", en: "Deposit")).tag("Deposit")
                                Text(L10n.tr("Para Çekme", en: "Withdrawal")).tag("Withdrawal")
                            }.labelsHidden().frame(width: 130)
                            TextField(L10n.tr("Tutar", en: "Amount"), text: $flowAmountText).textFieldStyle(EdgeTextFieldStyle()).frame(width: 120)
                            TextField(L10n.tr("Not (isteğe bağlı)", en: "Note (optional)"), text: $flowNote).textFieldStyle(EdgeTextFieldStyle())
                            Button(L10n.tr("Kaydet", en: "Record")) {
                                guard let amt = NumericInput.parseDouble(flowAmountText), amt > 0 else { return }
                                let flow = AccountCashFlow(accountID: account.id, date: Date(), kind: flowKind, amount: amt, note: flowNote.trimmingCharacters(in: .whitespacesAndNewlines))
                                do {
                                    try store.saveCashFlow(flow)
                                    flowAmountText = ""
                                    flowNote = ""
                                } catch { store.report(error) }
                            }
                            .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                        }

                        if !accountFlows.isEmpty {
                            ForEach(accountFlows.prefix(8)) { f in
                                HStack {
                                    Badge(text: f.kind == "Deposit" ? L10n.tr("Yatırma", en: "Deposit") : L10n.tr("Çekme", en: "Withdrawal"), color: f.kind == "Deposit" ? Palette.positive : Palette.warning)
                                    Text(Format.date(f.date, calendar: store.preferences.calendar)).font(.system(size: 11, design: .monospaced)).foregroundStyle(Palette.muted)
                                    if !f.note.isEmpty { Text(f.note).font(.system(size: 11.5)).foregroundStyle(Palette.ink) }
                                    Spacer()
                                    Text((f.kind == "Deposit" ? "+" : "−") + Format.money(f.amount, currency: account.currency))
                                        .font(.system(size: 12, weight: .semibold)).monospacedDigit()
                                        .foregroundStyle(f.kind == "Deposit" ? Palette.positive : Palette.warning)
                                    Button { try? store.deleteCashFlow(f.id) } label: { Image(systemName: "trash").font(.caption).foregroundStyle(Palette.muted) }
                                        .buttonStyle(.plain)
                                }
                                .padding(.horizontal, 10).padding(.vertical, 5)
                                .background(Palette.field.opacity(0.45), in: RoundedRectangle(cornerRadius: 6))
                            }
                        }
                    }
                }
                Text(L10n.tr(
                    "Yöntem ve Bilgilendirme: Kullanıcı tanımlı hesap kuralları yalnızca kaydedilmiş kapanış verileriyle karşılaştırılır; canlı aracı kurum bakiyesi veya gün içi açık equity verisi mevcut değildir ve prop firm kural uyumu garanti edilmez. \(AppAttribution.scopeNoticeTR)",
                    en: "Methodology & Disclosure: User-entered account rules are compared strictly against historical realized journal records. Live brokerage equity is unavailable, live-equity rules are unverifiable, and prop-firm compliance is not guaranteed. \(AppAttribution.scopeNoticeEN)"
                )).font(.caption).foregroundStyle(Palette.muted)
            }.pagePadding()
        }
    }
    private var riskDivider: some View {
        Rectangle().fill(Palette.line.opacity(0.7)).frame(width: 1, height: 40).padding(.horizontal, 16)
    }
    private func riskRow(_ title: String, value: String, color: Color = Palette.ink) -> some View {
        HStack {
            Text(title).foregroundStyle(Palette.muted)
            Spacer(minLength: 8)
            Text(value).fontWeight(.semibold).foregroundStyle(color).monospacedDigit()
        }.font(.system(size: 11)).padding(.vertical, 2)
    }
    private func riskGauge(_ title: String, value: String, progress: Double, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).foregroundStyle(Palette.muted)
                Spacer(minLength: 8)
                Text(value).fontWeight(.semibold).foregroundStyle(tint).monospacedDigit()
            }.font(.system(size: 11))
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Palette.raised)
                    Capsule().fill(tint)
                        .frame(width: max(4, geo.size.width * progress))
                }
            }.frame(height: 5)
        }.padding(.vertical, 2)
    }
}
struct AccountEditor: View {
    @Environment(JournalStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var account: TradingAccount
    @State private var startingBalanceText: String
    @State private var profitTargetText: String
    @State private var dailyLossText: String
    @State private var maximumLossText: String
    @State private var minimumDaysText: String
    @State private var consistencyText: String
    @State private var riskPerTradeText: String
    @State private var dailyTradeCountText: String
    @State private var error: String?

    init(initial: TradingAccount) {
        var prepared = initial
        prepared.name = initial.displayName
        _account = State(initialValue: prepared)
        _startingBalanceText = State(initialValue: NumericInput.format(initial.startingBalance))
        _profitTargetText = State(initialValue: NumericInput.format(initial.rules.profitTarget))
        _dailyLossText = State(initialValue: NumericInput.format(initial.rules.dailyLoss))
        _maximumLossText = State(initialValue: NumericInput.format(initial.rules.maximumLoss))
        _minimumDaysText = State(initialValue: NumericInput.format(initial.rules.minimumDays))
        _consistencyText = State(initialValue: NumericInput.format(initial.rules.consistencyPercent))
        _riskPerTradeText = State(initialValue: NumericInput.format(initial.rules.riskPerTrade))
        _dailyTradeCountText = State(initialValue: NumericInput.format(initial.rules.dailyTradeCount))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text(L10n.tr("Hesap ve Kurallar", en: "Account & Rules")).font(.title2.weight(.semibold))
                Spacer()
                Button(L10n.tr("İptal", en: "Cancel")) { dismiss() }.buttonStyle(EdgeButtonStyle(prominent: false, compact: true)).keyboardShortcut(.cancelAction)
                Button(L10n.tr("Kaydet", en: "Save"), action: save).buttonStyle(EdgeButtonStyle(compact: true)).keyboardShortcut("s", modifiers: .command)
            }
            Form {
                TextField(L10n.tr("Hesap adı", en: "Account name"), text: $account.name)
                TextField(L10n.tr("Para birimi (ISO)", en: "Currency (ISO)"), text: $account.currency)
                TextField(L10n.tr("Başlangıç bakiyesi", en: "Starting balance"), text: $startingBalanceText)
                Picker(L10n.tr("Hesap tipi", en: "Account type"), selection: $account.category) { ForEach(["Personal", "Evaluation", "Funded", "Other"], id: \.self) { Text($0) } }
                Toggle(L10n.tr("Aktif hesap", en: "Active account"), isOn: $account.active)
                Section(L10n.tr("İsteğe bağlı kurallar · boş = tanımlanmamış", en: "Optional user rules · blank = not set")) {
                    TextField(L10n.tr("Kâr hedefi", en: "Profit target"), text: $profitTargetText)
                    TextField(L10n.tr("Günlük kayıp tutarı", en: "Daily loss limit"), text: $dailyLossText)
                    TextField(L10n.tr("Maksimum kayıp tutarı", en: "Maximum loss limit"), text: $maximumLossText)
                    Picker(L10n.tr("Drawdown yöntemi", en: "Drawdown method"), selection: $account.rules.drawdownMethod) { ForEach(["Static", "End of day", "Intraday equity"], id: \.self) { Text($0) } }
                    TextField(L10n.tr("Minimum işlem günü", en: "Minimum trading days"), text: $minimumDaysText)
                    TextField(L10n.tr("En iyi gün / net kâr üst sınırı (%)", en: "Best day / net profit cap (%)"), text: $consistencyText)
                    TextField(L10n.tr("İşlem başına risk tutarı", en: "Per-trade risk cap"), text: $riskPerTradeText)
                    TextField(L10n.tr("Günlük işlem sayısı", en: "Daily trade count cap"), text: $dailyTradeCountText)
                }
            }.formStyle(.grouped)
            Text(L10n.tr("Hesabı pasifleştirmek geçmiş işlemleri korur. Para birimini değiştirmek tutarları dönüştürmez.", en: "Archiving an account preserves past trades. Changing the currency code does not convert amounts.")).font(.caption).foregroundStyle(Palette.muted)
            if let error { Text(error).foregroundStyle(Palette.red).font(.caption) }
        }.padding(24).frame(width: 620, height: 680).background(Palette.canvas).foregroundStyle(Palette.ink).tint(Palette.mint)
    }

    private func parseOptionalDouble(_ raw: String, field: String) throws -> Double? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return nil }
        guard let val = NumericInput.parseDouble(trimmed), val > 0 else {
            throw JournalError(message: "\(field) için pozitif geçerli bir sayı girin.")
        }
        return val
    }

    private func parseOptionalInt(_ raw: String, field: String) throws -> Int? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return nil }
        guard let val = NumericInput.parseInt(trimmed), val > 0 else {
            throw JournalError(message: "\(field) için pozitif tam sayı girin.")
        }
        return val
    }

    private func save() {
        FirstResponder.commitEdits()
        do {
            guard let balance = NumericInput.parseDouble(startingBalanceText), balance > 0 else {
                throw JournalError(message: "Başlangıç bakiyesi pozitif geçerli bir sayı olmalı.")
            }
            var updated = account
            updated.name = updated.name.trimmingCharacters(in: .whitespacesAndNewlines)
            updated.currency = updated.currency.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            updated.startingBalance = balance
            updated.rules.profitTarget = try parseOptionalDouble(profitTargetText, field: "Kâr hedefi")
            updated.rules.dailyLoss = try parseOptionalDouble(dailyLossText, field: "Günlük kayıp tutarı")
            updated.rules.maximumLoss = try parseOptionalDouble(maximumLossText, field: "Maksimum kayıp tutarı")
            updated.rules.minimumDays = try parseOptionalInt(minimumDaysText, field: "Minimum işlem günü")
            updated.rules.consistencyPercent = try parseOptionalDouble(consistencyText, field: "Tutarlılık yüzdesi")
            updated.rules.riskPerTrade = try parseOptionalDouble(riskPerTradeText, field: "İşlem başına risk tutarı")
            updated.rules.dailyTradeCount = try parseOptionalInt(dailyTradeCountText, field: "Günlük işlem sayısı")
            try store.updateWorkspace { state in
                if let index = state.accounts.firstIndex(where: { $0.id == updated.id }) {
                    state.accounts[index] = updated
                } else {
                    state.accounts.append(updated)
                    state.selectedAccountID = updated.id
                }
            }
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}
struct TerminalMetric: View {
    var title: String
    var value: String
    var color: Color = Palette.ink
    var subtitle: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(EdgeType.label)
                .foregroundStyle(Palette.muted)
                .lineLimit(1)
            Text(verbatim: value)
                .font(.system(size: 24, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.68)
            if !subtitle.isEmpty {
                Text(subtitle)
                    .font(EdgeType.caption)
                    .monospacedDigit()
                    .foregroundStyle(Palette.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
