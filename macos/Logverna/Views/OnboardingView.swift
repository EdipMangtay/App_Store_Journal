import SwiftUI

struct OnboardingView: View {
    @Environment(JournalStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    /// `true` when presented as a sheet from Dashboard/Settings to edit an existing profile.
    var isEditingExisting: Bool = false
    var onOpenDemo: (() -> Void)? = nil
    var onStartDemoTour: (() -> Void)? = nil
    var onComplete: (() -> Void)? = nil

    @State private var step = 0
    @State private var profile = TraderProfile()
    @State private var accountName = ""
    @State private var currency = "USD"
    @State private var balanceText = "50000"
    @State private var riskPercent = 0.5
    @State private var dailyLossText = ""
    @State private var maxLossText = ""
    @State private var profitTargetText = ""
    @State private var createStarterTemplates = true
    @State private var customConfirmationInput = ""
    @State private var customRuleInput = ""
    @State private var customSymbolInput = ""
    @State private var errorMessage: String?
    @State private var initialized = false

    private let stepTitles = [
        ("1", L10n.tr("İşlem Stratejisi", en: "Trading Strategy")),
        ("2", L10n.tr("Piyasa ve Hesap", en: "Market & Account")),
        ("3", L10n.tr("Çalışma Alanı", en: "Workspace Preferences"))
    ]

    private func accentColor(_ key: String) -> Color {
        switch key {
        case "cyan": return Palette.cyan
        case "blue": return Palette.blue
        case "amber": return Palette.amber
        default: return Palette.mint
        }
    }

    var body: some View {
        ZStack {
            TerminalBackdrop().equatable()

            VStack(spacing: 0) {
                headerBar
                Rectangle().fill(Palette.line.opacity(0.7)).frame(height: 1)

                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        switch step {
                        case 0:
                            strategySelectionStep
                        case 1:
                            marketAndRiskStep
                        default:
                            personalizedPreviewStep
                        }
                    }
                    .padding(28)
                    .frame(maxWidth: 1080, alignment: .leading)
                    .frame(maxWidth: .infinity)
                }

                if let errorMessage {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Palette.amber)
                        Text(errorMessage).font(.system(size: 12)).foregroundStyle(Palette.ink)
                        Spacer()
                    }
                    .padding(.horizontal, 28).padding(.vertical, 10)
                    .background(Palette.amber.opacity(0.12))
                }

                Rectangle().fill(Palette.line.opacity(0.7)).frame(height: 1)
                footerBar
            }
        }
        .frame(
            minWidth: isEditingExisting ? 960 : 1020,
            idealWidth: isEditingExisting ? 1060 : nil,
            maxWidth: .infinity,
            minHeight: isEditingExisting ? 680 : 680,
            idealHeight: isEditingExisting ? 760 : nil,
            maxHeight: .infinity
        )
        .foregroundStyle(Palette.ink)
        .tint(Palette.info)
        .onAppear {
            guard !initialized else { return }
            initialized = true
            let existing = store.preferences.traderProfile
            profile = existing
            if profile.methodologies.isEmpty {
                profile.methodologies = [.qt, .mmxm]
                profile.primaryMethodology = .qt
            }
            if profile.preferredInstruments.isEmpty {
                profile.preferredInstruments = profile.marketFocus.defaultInstruments
            }
            let acct = store.selectedAccount
            accountName = TradingAccount.isSystemDefaultName(acct.name) ? TradingAccount.defaultAccountName : acct.name
            currency = acct.currency
            balanceText = NumericInput.format(acct.startingBalance)
            riskPercent = store.preferences.defaultRiskPercent
            dailyLossText = NumericInput.format(acct.rules.dailyLoss)
            maxLossText = NumericInput.format(acct.rules.maximumLoss)
            profitTargetText = NumericInput.format(acct.rules.profitTarget)
            createStarterTemplates = store.setups.isEmpty || !isEditingExisting
        }
    }

    // MARK: - Header & Stepper

    private var headerBar: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: AppAttribution.brandName)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Palette.ink)
                Text(L10n.text(AppAttribution.localFirstPromise))
                    .font(EdgeType.caption)
                    .foregroundStyle(Palette.muted)
            }

            Spacer(minLength: 16)

            HStack(spacing: 6) {
                ForEach(0..<stepTitles.count, id: \.self) { idx in
                    let item = stepTitles[idx]
                    let isActive = step == idx
                    let isDone = step > idx
                    Button {
                        step = idx
                    } label: {
                        HStack(spacing: 7) {
                            ZStack {
                                Circle()
                                    .fill(isDone ? Palette.primaryButton : isActive ? Palette.selectedFill : Palette.field)
                                    .frame(width: 20, height: 20)
                                    .overlay(Circle().strokeBorder(Palette.line, lineWidth: 1))
                                if isDone {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 9.5, weight: .semibold))
                                        .foregroundStyle(Palette.primaryButtonInk)
                                } else {
                                    Text(item.0)
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .monospacedDigit()
                                        .foregroundStyle(isActive ? Palette.ink : Palette.muted)
                                }
                            }
                            Text(item.1)
                                .font(.system(size: 12, weight: isActive ? .semibold : .regular))
                                .foregroundStyle(isActive ? Palette.ink : Palette.muted)
                        }
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(isActive ? Palette.selectedFill : Color.clear, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }

            if isEditingExisting {
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .medium))
                        .frame(width: 26, height: 26)
                }
                .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                .keyboardShortcut(.cancelAction)
            }
        }
        .padding(.horizontal, 28).padding(.vertical, 14)
        .background(Palette.panel)
    }

    // MARK: - Step 1: Trading Strategy

    private var strategySelectionStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            PageHeader(
                title: L10n.tr("Hangi stratejiyi kullanıyorsunuz?", en: "What trading strategy do you use?"),
                subtitle: L10n.tr("Bir veya birden fazla metodoloji seçin. İşlem kayıt formu ve analiz görünümleri seçiminize göre sadeleştirilir. Dilediğiniz zaman Ayarlar'dan değiştirebilirsiniz.", en: "Select one or more frameworks. Trade entry fields and analytics adapt to your selection. You can change this anytime in Settings.")
            )

            // Quick combinations
            HStack(spacing: 6) {
                Text(L10n.tr("Hazır kombinasyonlar:", en: "Presets:"))
                    .font(EdgeType.caption)
                    .foregroundStyle(Palette.muted)
                presetPill("QT × MMXM", methods: [.qt, .mmxm], primary: .qt)
                presetPill("ICT × CRT", methods: [.ict, .crt], primary: .ict)
                presetPill("PO3 × S&D", methods: [.po3, .supplyDemand], primary: .po3)
                presetPill("Elliott × Indicator", methods: [.elliott, .indicator], primary: .elliott)
                presetPill("Supply & Demand", methods: [.supplyDemand], primary: .supplyDemand)
                presetPill(L10n.tr("Özel", en: "Custom"), methods: [.custom], primary: .custom)
                Spacer()
            }

            // Neutral selection grid
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(TradingMethodology.allCases) { method in
                    methodologyCard(method)
                }
            }

            // Active combination summary bar
            GlassRibbon {
                HStack(spacing: 10) {
                    Text(L10n.tr("Seçili strateji:", en: "Active selection:"))
                        .font(EdgeType.label)
                        .foregroundStyle(Palette.muted)
                    ForEach(profile.activeMethodologies) { method in
                        let isPrimary = profile.primaryMethodology == method
                        Button {
                            profile.primaryMethodology = method
                        } label: {
                            HStack(spacing: 5) {
                                if isPrimary {
                                    Image(systemName: "checkmark.seal.fill").font(.system(size: 9))
                                }
                                Text(profile.badgeLabel(for: method))
                                    .font(.system(size: 12, weight: isPrimary ? .semibold : .regular))
                            }
                            .foregroundStyle(isPrimary ? Palette.ink : Palette.muted)
                            .padding(.horizontal, 9).padding(.vertical, 4)
                            .background(isPrimary ? Palette.selectedFill : Palette.field, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(Palette.line, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer()
                    Text(L10n.tr("Birincil için etikete tıklayın", en: "Click to set primary"))
                        .font(EdgeType.caption)
                        .foregroundStyle(Palette.tertiary)
                }
            }

            // Inline Custom Strategy Builder when Custom is selected
            if profile.uses(.custom) {
                Panel(
                    title: "ÖZEL STRATEJİ MİMARI (CUSTOM)",
                    subtitle: "Kendi metodolojinizi adlandırın; işlem kayıt formunda kendi teyit ve kurallarınız yer alsın.",
                    accent: Palette.mint
                ) {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 14) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("STRATEJİ / SİSTEM ADI").font(EdgeType.eyebrow).foregroundStyle(Palette.muted)
                                TextField("Örn: Opening Range Breakout, Wyckoff PA, Orderflow...", text: $profile.customStrategyName)
                                    .textFieldStyle(EdgeTextFieldStyle())
                            }
                            VStack(alignment: .leading, spacing: 6) {
                                Text("ÖZEL GİRİŞ TEYİDİ EKLE").font(EdgeType.eyebrow).foregroundStyle(Palette.muted)
                                HStack(spacing: 8) {
                                    TextField("Örn: VWAP Retest, Delta Spike, Pinbar...", text: $customConfirmationInput)
                                        .textFieldStyle(EdgeTextFieldStyle())
                                        .onSubmit { addCustomConfirmation() }
                                    Button("Ekle", action: addCustomConfirmation)
                                        .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                                        .disabled(customConfirmationInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                                }
                            }
                        }

                        if !profile.customConfirmations.isEmpty {
                            HStack(spacing: 6) {
                                ForEach(profile.customConfirmations, id: \.self) { tag in
                                    HStack(spacing: 5) {
                                        Text(tag).font(.system(size: 11, weight: .semibold))
                                        Button {
                                            profile.customConfirmations.removeAll { $0 == tag }
                                        } label: {
                                            Image(systemName: "xmark.circle.fill").font(.system(size: 11))
                                        }.buttonStyle(.plain)
                                    }
                                    .foregroundStyle(Palette.mint)
                                    .padding(.horizontal, 9).padding(.vertical, 4)
                                    .background(Palette.mint.opacity(0.12), in: Capsule())
                                    .overlay(Capsule().strokeBorder(Palette.mint.opacity(0.35)))
                                }
                            }
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text("ÖZEL DİSİPLİN KURALI EKLE (OPSİYONEL)").font(EdgeType.eyebrow).foregroundStyle(Palette.muted)
                            HStack(spacing: 8) {
                                TextField("Örn: İlk 15dk işlem açma, Haber öncesi pozisyon kapat...", text: $customRuleInput)
                                    .textFieldStyle(EdgeTextFieldStyle())
                                    .onSubmit { addCustomRule() }
                                Button("Kural Ekle", action: addCustomRule)
                                    .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                                    .disabled(customRuleInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                            }
                            if !profile.customRules.isEmpty {
                                HStack(spacing: 6) {
                                    ForEach(profile.customRules, id: \.self) { rule in
                                        HStack(spacing: 5) {
                                            Text(rule).font(.system(size: 11, weight: .medium))
                                            Button {
                                                profile.customRules.removeAll { $0 == rule }
                                            } label: {
                                                Image(systemName: "xmark.circle.fill").font(.system(size: 11))
                                            }.buttonStyle(.plain)
                                        }
                                        .foregroundStyle(Palette.amber)
                                        .padding(.horizontal, 9).padding(.vertical, 4)
                                        .background(Palette.amber.opacity(0.12), in: Capsule())
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func presetPill(_ title: String, methods: [TradingMethodology], primary: TradingMethodology) -> some View {
        let isMatch = Set(profile.methodologies) == Set(methods) && profile.primaryMethodology == primary
        return Button {
            profile.methodologies = methods
            profile.primaryMethodology = primary
        } label: {
            Text(title)
                .font(.system(size: 11.5, weight: isMatch ? .semibold : .regular))
                .foregroundStyle(isMatch ? Palette.ink : Palette.muted)
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(isMatch ? Palette.selectedFill : Palette.panel, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(isMatch ? Palette.muted.opacity(0.6) : Palette.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func methodologyCard(_ method: TradingMethodology) -> some View {
        let selected = profile.uses(method)
        let isPrimary = profile.primaryMethodology == method && selected

        return Button {
            toggleMethodology(method)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    Image(systemName: method.icon)
                        .font(.system(size: 15))
                        .foregroundStyle(selected ? Palette.ink : Palette.muted)
                        .frame(width: 24)

                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 6) {
                            Text(method.displayName)
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(Palette.ink)
                            if isPrimary {
                                Badge(text: L10n.tr("Birincil", en: "Primary"), color: Palette.info)
                            }
                        }
                        Text(method.shortBadge)
                            .font(EdgeType.axis)
                            .foregroundStyle(Palette.muted)
                    }

                    Spacer()

                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 17))
                        .foregroundStyle(selected ? Palette.ink : Palette.line)
                }

                Text(method.tagline)
                    .font(EdgeType.caption)
                    .foregroundStyle(Palette.muted)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(selected ? Palette.raised : Palette.panel, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(selected ? Palette.muted.opacity(0.65) : Palette.line, lineWidth: selected ? 1.2 : 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Step 2: Markets, Trading Style & Account Risk

    private var marketAndRiskStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            PageHeader(
                title: L10n.tr("Piyasanızı ve hesap yapınızı belirleyin", en: "Set your market and account profile"),
                subtitle: L10n.tr("Enstrüman listesi, varsayılan zaman dilimi, seans saatleri ve hesap kuralları bu bilgilere göre hazırlanır.", en: "Instruments, default timeframe, sessions, and risk preferences adapt to these settings.")
            )

            // Market Focus
            Panel(title: L10n.tr("Piyasa Odağı ve Enstrümanlar", en: "Market Focus & Instruments"), subtitle: L10n.tr("İşlem yaptığınız ana piyasayı seçin ve sembollerinizi düzenleyin", en: "Choose your primary market and active symbols")) {
                VStack(alignment: .leading, spacing: 14) {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 185), spacing: 10)], spacing: 10) {
                        ForEach(MarketFocus.allCases) { focus in
                            let active = profile.marketFocus == focus
                            Button {
                                profile.marketFocus = focus
                                profile.preferredInstruments = focus.defaultInstruments
                            } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Image(systemName: focus.icon).foregroundStyle(active ? Palette.cyan : Palette.muted)
                                        Spacer()
                                        if active { Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.cyan).font(.system(size: 13)) }
                                    }
                                    Text(focus.rawValue).font(.system(size: 12, weight: .semibold)).foregroundStyle(Palette.ink)
                                    Text(focus.subtitle).font(.system(size: 10, design: .monospaced)).foregroundStyle(Palette.muted).lineLimit(1)
                                }
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(active ? Palette.cyan.opacity(0.11) : Palette.field.opacity(0.65), in: RoundedRectangle(cornerRadius: 11))
                                .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(active ? Palette.cyan.opacity(0.6) : Palette.line, lineWidth: active ? 1.3 : 1))
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    // Active instruments list + quick add
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("AKTİF ENSTRÜMANLAR").font(EdgeType.eyebrow).foregroundStyle(Palette.muted)
                            Spacer()
                            HStack(spacing: 6) {
                                TextField("Sembol ekle (örn: DAX, XAGUSD)", text: $customSymbolInput)
                                    .textFieldStyle(EdgeTextFieldStyle(compact: true))
                                    .frame(width: 190)
                                    .onSubmit { addCustomSymbol() }
                                Button("+ Ekle", action: addCustomSymbol)
                                    .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                                    .disabled(customSymbolInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                            }
                        }
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 94), spacing: 7)], alignment: .leading, spacing: 7) {
                            ForEach(profile.preferredInstruments, id: \.self) { sym in
                                HStack(spacing: 5) {
                                    Text(sym).font(.system(size: 11, weight: .bold, design: .monospaced))
                                    Spacer(minLength: 2)
                                    if profile.preferredInstruments.count > 1 {
                                        Button {
                                            profile.preferredInstruments.removeAll { $0 == sym }
                                        } label: {
                                            Image(systemName: "xmark").font(.system(size: 9, weight: .bold)).foregroundStyle(Palette.muted)
                                        }.buttonStyle(.plain)
                                    }
                                }
                                .padding(.horizontal, 9).padding(.vertical, 5)
                                .background(Palette.field, in: RoundedRectangle(cornerRadius: 7))
                                .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Palette.line))
                            }
                        }
                    }
                }
            }

            // Trading Style + Desk Handle
            HStack(alignment: .top, spacing: 18) {
                Panel(title: L10n.tr("İşlem Stili ve Zaman Dilimi", en: "Trading Style & Timeframe"), subtitle: L10n.tr("Varsayılan giriş zaman dilimi ve görünüm düzeni", en: "Default entry timeframe and overview layout")) {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                        ForEach(TradingStyle.allCases) { style in
                            let active = profile.tradingStyle == style
                            Button {
                                profile.tradingStyle = style
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: style.icon)
                                        .font(.system(size: 15))
                                        .foregroundStyle(active ? Palette.blue : Palette.muted)
                                        .frame(width: 28, height: 28)
                                        .background((active ? Palette.blue : Palette.muted).opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(style.rawValue).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(Palette.ink)
                                        Text(style.subtitle).font(.system(size: 10)).foregroundStyle(Palette.muted)
                                    }
                                    Spacer()
                                    if active { Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.blue) }
                                }
                                .padding(11)
                                .background(active ? Palette.blue.opacity(0.11) : Palette.field.opacity(0.65), in: RoundedRectangle(cornerRadius: 10))
                                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(active ? Palette.blue.opacity(0.6) : Palette.line))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Panel(title: L10n.tr("Hesap ve Risk Tercihleri", en: "Account & Risk Preferences"), subtitle: L10n.tr("Ana hesap bakiyesi ve risk disiplini", en: "Primary account balance and risk discipline")) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 8) {
                            ForEach(AccountStyle.allCases) { style in
                                let active = profile.accountStyle == style
                                Button {
                                    profile.accountStyle = style
                                } label: {
                                    Text(style.rawValue)
                                        .font(.system(size: 10.5, weight: active ? .bold : .medium))
                                        .foregroundStyle(active ? Palette.primaryButtonInk : Palette.ink)
                                        .padding(.horizontal, 10).padding(.vertical, 6)
                                        .background(active ? Palette.mint : Palette.field, in: Capsule())
                                        .overlay(Capsule().strokeBorder(active ? Palette.mint : Palette.line))
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(L10n.tr("Çalışma Alanı Adı (İsteğe Bağlı)", en: "Workspace Name (Optional)")).font(EdgeType.caption).foregroundStyle(Palette.muted)
                                TextField(L10n.tr("Örn: Ana Masa", en: "e.g. Main Desk"), text: $profile.displayName)
                                    .textFieldStyle(EdgeTextFieldStyle(compact: true))
                            }
                            VStack(alignment: .leading, spacing: 4) {
                                Text(L10n.tr("Para Birimi", en: "Currency")).font(EdgeType.caption).foregroundStyle(Palette.muted)
                                Picker("", selection: $currency) {
                                    ForEach(["USD", "EUR", "TRY", "GBP"], id: \.self) { Text($0).tag($0) }
                                }.labelsHidden().frame(width: 90)
                            }
                        }

                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(L10n.tr("Başlangıç Bakiyesi", en: "Starting Balance")).font(EdgeType.caption).foregroundStyle(Palette.muted)
                                HStack(spacing: 6) {
                                    TextField("50000", text: $balanceText)
                                        .textFieldStyle(EdgeTextFieldStyle(compact: true))
                                        .frame(width: 110)
                                    ForEach([("10K", "10000"), ("50K", "50000"), ("100K", "100000"), ("200K", "200000")], id: \.0) { label, raw in
                                        Button(label) { balanceText = raw }
                                            .buttonStyle(EdgeButtonStyle(prominent: balanceText == raw, compact: true))
                                    }
                                }
                            }
                        }

                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(L10n.tr("Varsayılan İşlem Riski (%)", en: "Default Risk per Trade (%)")).font(EdgeType.caption).foregroundStyle(Palette.muted)
                                HStack(spacing: 6) {
                                    ForEach([0.25, 0.5, 1.0, 1.5, 2.0], id: \.self) { r in
                                        Button("%\(Format.number(r, digits: r == 0.25 ? 2 : 1))") { riskPercent = r }
                                            .buttonStyle(EdgeButtonStyle(prominent: abs(riskPercent - r) < 0.001, compact: true))
                                    }
                                }
                            }
                        }

                        if profile.accountStyle != .personal {
                            HStack(spacing: 10) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("GÜNLÜK KAYIP LİMİTİ").font(EdgeType.eyebrow).foregroundStyle(Palette.muted)
                                    TextField("Örn: 1500", text: $dailyLossText).textFieldStyle(EdgeTextFieldStyle(compact: true))
                                }
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("MAKS. KAYIP (DD)").font(EdgeType.eyebrow).foregroundStyle(Palette.muted)
                                    TextField("Örn: 3000", text: $maxLossText).textFieldStyle(EdgeTextFieldStyle(compact: true))
                                }
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("KÂR HEDEFİ").font(EdgeType.eyebrow).foregroundStyle(Palette.muted)
                                    TextField("Örn: 4000", text: $profitTargetText).textFieldStyle(EdgeTextFieldStyle(compact: true))
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Step 3: Live Personalized Cockpit Blueprint Preview

    private var personalizedPreviewStep: some View {
        let curatedConfs = PersonalizationEngine.curatedConfirmations(for: profile)
        let curatedRules = PersonalizationEngine.curatedRules(for: profile)
        let playbooks = PersonalizationEngine.starterPlaybooks(for: profile)

        return VStack(alignment: .leading, spacing: 20) {
            PageHeader(
                title: L10n.tr("\(profile.deskHeadline) hazır", en: "\(profile.deskHeadline) is ready"),
                subtitle: L10n.tr("Seçtiğiniz stratejiye göre çalışma alanı tercihleri hazırlandı. Dilediğiniz zaman Ayarlar'dan değiştirebilirsiniz.", en: "Workspace preferences are configured for your strategy. You can adjust them anytime in Settings.")
            )

            // Blueprint Grid
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)], spacing: 16) {
                Panel(title: L10n.tr("Genel Bakış Düzeni", en: "Overview Layout"), subtitle: L10n.tr("Seçtiğiniz stratejiye uygun görünüm özeti", en: "Summary layout tailored to your strategy")) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 6) {
                            ForEach(profile.activeMethodologies) { m in
                                Badge(text: profile.badgeLabel(for: m), color: accentColor(m.accentKey))
                            }
                        }
                        Text(L10n.tr("Varsayılan Gösterge Sırası:", en: "Default Widget Order:"))
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(Palette.muted)
                        HStack(spacing: 6) {
                            ForEach(profile.tradingStyle.recommendedWidgets, id: \.self) { w in
                                Text(w)
                                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                    .padding(.horizontal, 8).padding(.vertical, 4)
                                    .background(Palette.field, in: RoundedRectangle(cornerRadius: 6))
                                    .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Palette.line))
                            }
                        }
                        Text("Dashboard üzerinde yalnızca seçtiğiniz stratejilere ait canlı Win Rate, Ort. R ve Plana Uyum kartları öne çıkar.")
                            .font(.system(size: 11)).foregroundStyle(Palette.muted)
                    }
                }

                Panel(title: L10n.tr("İşlem Kayıt Formu", en: "Trade Entry Form"), subtitle: L10n.tr("Seçili stratejiye ait teyit alanları öne çıkar", en: "Relevant confirmation fields stay focused")) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 8) {
                            Badge(text: PersonalizationEngine.editorTab2Title(for: profile), color: Palette.cyan)
                            Badge(text: PersonalizationEngine.editorTab3Title(for: profile), color: Palette.blue)
                        }
                        Text("Aktif Teyit Etiketleri (\(curatedConfs.count)):")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(Palette.muted)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 105), spacing: 6)], alignment: .leading, spacing: 6) {
                            ForEach(curatedConfs.prefix(9), id: \.self) { conf in
                                Text(conf)
                                    .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(Palette.mint)
                                    .padding(.horizontal, 7).padding(.vertical, 3.5)
                                    .background(Palette.mint.opacity(0.1), in: RoundedRectangle(cornerRadius: 6))
                            }
                        }
                    }
                }

                Panel(title: L10n.tr("Piyasa ve Risk Özeti", en: "Market & Risk Summary"), subtitle: "\(profile.marketFocus.rawValue) · \(profile.tradingStyle.rawValue)") {
                    VStack(alignment: .leading, spacing: 9) {
                        HStack {
                            Text(L10n.tr("Hesap ve Bakiye", en: "Account & Balance")).foregroundStyle(Palette.muted)
                            Spacer()
                            Text("\(accountName.isEmpty ? TradingAccount.defaultAccountName : accountName) · \(balanceText) \(currency)")
                                .fontWeight(.semibold).monospacedDigit()
                        }.font(.system(size: 12))
                        HStack {
                            Text("Varsayılan Risk / Giriş TF").foregroundStyle(Palette.muted)
                            Spacer()
                            Text("%\(Format.number(riskPercent, digits: 2)) · \(profile.tradingStyle.defaultEntryTimeframe)")
                                .fontWeight(.semibold).monospacedDigit()
                        }.font(.system(size: 12))
                        HStack {
                            Text("Aktif Enstrümanlar").foregroundStyle(Palette.muted)
                            Spacer()
                            Text(profile.preferredInstruments.prefix(6).joined(separator: ", "))
                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                .foregroundStyle(Palette.cyan)
                        }.font(.system(size: 12))
                        HStack {
                            Text("Kişiselleştirilmiş Kural İhlalleri").foregroundStyle(Palette.muted)
                            Spacer()
                            Text("\(curatedRules.count) kural").fontWeight(.semibold)
                        }.font(.system(size: 12))
                    }
                }

                Panel(title: L10n.tr("Başlangıç Şablonları", en: "Starter Templates"), subtitle: L10n.tr("Mevcut kayıtlarınıza dokunmadan eklenir", en: "Added without altering existing records")) {
                    VStack(alignment: .leading, spacing: 10) {
                        Toggle("Seçtiğim stratejilere göre başlangıç Playbook & Kontrol Listesi oluştur", isOn: $createStarterTemplates)
                            .toggleStyle(.switch)
                            .font(.system(size: 12, weight: .semibold))
                        if createStarterTemplates {
                            ForEach(playbooks.prefix(3), id: \.name) { spec in
                                HStack(spacing: 8) {
                                    Image(systemName: "book.closed.fill").foregroundStyle(Palette.mint).font(.system(size: 11))
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(spec.name).font(.system(size: 11.5, weight: .semibold))
                                        Text(spec.summary).font(.system(size: 10)).foregroundStyle(Palette.muted).lineLimit(1)
                                    }
                                }
                            }
                        } else {
                            Text("Yalnızca çalışma alanı tercihleri ve işlem kayıt formu kişiselleştirilir.")
                                .font(.system(size: 11)).foregroundStyle(Palette.muted)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Footer

    private var footerBar: some View {
        HStack(spacing: 12) {
            if step > 0 {
                Button {
                    withAnimation(.easeOut(duration: 0.16)) { step -= 1 }
                } label: {
                    Label(L10n.tr("Geri", en: "Back"), systemImage: "chevron.left")
                }
                .buttonStyle(EdgeButtonStyle(prominent: false))
            } else if !isEditingExisting, let onOpenDemo {
                Button {
                    onOpenDemo()
                } label: {
                    Label(L10n.tr("Demo Alanını Keşfet", en: "Explore Demo Workspace"), systemImage: "play.circle")
                }
                .buttonStyle(EdgeButtonStyle(prominent: false))
            }

            Spacer()

            if !isEditingExisting {
                Button(store.trades.isEmpty ? L10n.tr("Atla", en: "Skip") : L10n.tr("Mevcut Düzenle Devam Et", en: "Keep Current Setup")) {
                    skipWithCurrentDefaults()
                }
                .buttonStyle(EdgeButtonStyle(prominent: false))
            }

            if step < 2 {
                Button {
                    withAnimation(.easeOut(duration: 0.16)) { step += 1 }
                } label: {
                    HStack(spacing: 6) {
                        Text(L10n.tr("Devam Et", en: "Continue"))
                        Image(systemName: "chevron.right")
                    }
                }
                .buttonStyle(EdgeButtonStyle())
            } else {
                if !isEditingExisting, let onStartDemoTour {
                    Button {
                        completeSetup(launchTourAfter: true, startTour: onStartDemoTour)
                    } label: {
                        Label(L10n.tr("Kaydet ve Ürün Turuna Başla", en: "Save & Start Product Tour"), systemImage: "play.circle")
                    }
                    .buttonStyle(EdgeButtonStyle(prominent: false))
                }
                Button {
                    completeSetup()
                } label: {
                    Label(
                        isEditingExisting
                            ? L10n.tr("Profili Güncelle", en: "Update Profile")
                            : L10n.tr("Günlüğüme Başla", en: "Start My Journal"),
                        systemImage: "checkmark.circle.fill"
                    )
                }
                .buttonStyle(EdgeButtonStyle())
            }
        }
        .padding(.horizontal, 28).padding(.vertical, 16)
        .background(Palette.panel.opacity(0.95))
    }

    // MARK: - Actions

    private func toggleMethodology(_ method: TradingMethodology) {
        if let idx = profile.methodologies.firstIndex(of: method) {
            guard profile.methodologies.count > 1 else { return }
            profile.methodologies.remove(at: idx)
            if profile.primaryMethodology == method {
                profile.primaryMethodology = profile.methodologies[0]
            }
        } else {
            profile.methodologies.append(method)
        }
    }

    private func addCustomConfirmation() {
        let raw = customConfirmationInput.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        for tag in raw where !profile.customConfirmations.contains(where: { $0.caseInsensitiveCompare(tag) == .orderedSame }) {
            profile.customConfirmations.append(tag)
        }
        customConfirmationInput = ""
    }

    private func addCustomRule() {
        let clean = customRuleInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        if !profile.customRules.contains(where: { $0.caseInsensitiveCompare(clean) == .orderedSame }) {
            profile.customRules.append(clean)
        }
        customRuleInput = ""
    }

    private func addCustomSymbol() {
        let clean = customSymbolInput.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !clean.isEmpty else { return }
        if !profile.preferredInstruments.contains(clean) {
            profile.preferredInstruments.append(clean)
        }
        customSymbolInput = ""
    }

    private func skipWithCurrentDefaults() {
        var quick = store.preferences.traderProfile
        quick.onboardingCompleted = true
        do {
            try store.applyTraderProfile(quick, accountSetup: nil, createStarterTemplates: false)
            onComplete?()
            if isEditingExisting { dismiss() }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func completeSetup(launchTourAfter: Bool = false, startTour: (() -> Void)? = nil) {
        FirstResponder.commitEdits()
        errorMessage = nil
        let parsedBalance = NumericInput.parseDouble(balanceText) ?? store.selectedAccount.startingBalance
        guard parsedBalance > 0 else {
            errorMessage = L10n.tr("Başlangıç bakiyesi pozitif bir sayı olmalıdır.", en: "Starting balance must be a positive number.")
            return
        }
        let setup = JournalStore.OnboardingAccountSetup(
            accountName: accountName.isEmpty ? TradingAccount.defaultAccountName : accountName,
            currency: currency,
            startingBalance: parsedBalance,
            defaultRiskPercent: riskPercent,
            accountStyle: profile.accountStyle,
            dailyLossLimit: NumericInput.parseDouble(dailyLossText),
            maximumLossLimit: NumericInput.parseDouble(maxLossText),
            profitTarget: NumericInput.parseDouble(profitTargetText)
        )
        do {
            try store.applyTraderProfile(profile, accountSetup: setup, createStarterTemplates: createStarterTemplates)
            if launchTourAfter, let startTour {
                startTour()
            } else {
                onComplete?()
            }
            if isEditingExisting { dismiss() }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
