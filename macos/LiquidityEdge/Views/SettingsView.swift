import SwiftUI
import UniformTypeIdentifiers
import AppKit

/// Journivex 7.0 — Native macOS 8-Section Settings Workspace.
/// Works seamlessly inside both the main sidebar Settings destination and the native macOS `Settings` scene (⌘,).
struct SettingsView: View {
    enum Section: String, CaseIterable, Identifiable {
        case general = "General"
        case appearance = "Appearance"
        case trading = "Trading Preferences"
        case accounts = "Accounts"
        case dataBackups = "Data & Backups"
        case shortcuts = "Keyboard Shortcuts"
        case privacy = "Privacy"
        case about = "About"

        var id: String { rawValue }

        var icon: String {
            switch self {
            case .general: return "gearshape"
            case .appearance: return "paintbrush"
            case .trading: return "slider.horizontal.3"
            case .accounts: return "building.columns"
            case .dataBackups: return "externaldrive"
            case .shortcuts: return "keyboard"
            case .privacy: return "hand.raised"
            case .about: return "info.circle"
            }
        }
    }

    @Environment(JournalStore.self) private var store
    @Environment(\.presentRootSheet) private var presentRootSheet
    var openDemo: () -> Void
    var isStandaloneScene: Bool = false

    @State private var selectedSection: Section
    @State private var preferences = JournalPreferences()

    init(openDemo: @escaping () -> Void, isStandaloneScene: Bool = false, initialSection: Section = .general) {
        self.openDemo = openDemo
        self.isStandaloneScene = isStandaloneScene
        _selectedSection = State(initialValue: initialSection)
    }
    @State private var customInstrument = ""
    @State private var customRule = ""
    @State private var customSession = ""
    @State private var message: String?
    @State private var loaded = false
    @AppStorage("journal.menubar.enabled") private var menuBarEnabled = true
    @AppStorage("journal.menubar.compact") private var menuBarCompact = false

    var body: some View {
        HStack(spacing: 0) {
            // Left Native Section Rail
            VStack(alignment: .leading, spacing: 2) {
                ForEach(Section.allCases) { section in
                    let active = selectedSection == section
                    Button {
                        selectedSection = section
                    } label: {
                        HStack(spacing: 9) {
                            Image(systemName: section.icon)
                                .font(.system(size: 13))
                                .foregroundStyle(active ? Palette.ink : Palette.muted)
                                .frame(width: 18)
                            Text(L10n.text(section.rawValue))
                                .font(.system(size: 13, weight: active ? .medium : .regular))
                                .foregroundStyle(active ? Palette.ink : Palette.muted)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(SidebarRowHoverStyle(selected: active))
                }
                Spacer(minLength: 0)
            }
            .padding(12)
            .frame(width: 210)
            .background(Palette.sidebar)
            .overlay(alignment: .trailing) { Rectangle().fill(Palette.line).frame(width: 1) }

            // Right Content Area
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if !isStandaloneScene {
                        PageHeader(
                            title: L10n.text(selectedSection.rawValue),
                            subtitle: sectionSubtitle(selectedSection)
                        )
                    } else {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(L10n.text(selectedSection.rawValue))
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundStyle(Palette.ink)
                            Text(sectionSubtitle(selectedSection))
                                .font(EdgeType.caption)
                                .foregroundStyle(Palette.muted)
                        }
                    }

                    if let message {
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(Palette.positive)
                            Text(L10n.text(message))
                                .font(EdgeType.table)
                                .foregroundStyle(Palette.ink)
                            Spacer()
                            Button { self.message = nil } label: {
                                Image(systemName: "xmark").font(.system(size: 11))
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(Palette.muted)
                        }
                        .padding(12)
                        .background(Palette.positive.opacity(0.08), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Palette.positive.opacity(0.25), lineWidth: 1))
                    }

                    switch selectedSection {
                    case .general: generalSection
                    case .appearance: appearanceSection
                    case .trading: tradingPreferencesSection
                    case .accounts: accountsSection
                    case .dataBackups: dataBackupsSection
                    case .shortcuts: shortcutsSection
                    case .privacy: privacySection
                    case .about: aboutSection
                    }
                }
                .padding(isStandaloneScene ? 22 : 28)
                .frame(maxWidth: 960, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            .background(Palette.canvas)
        }
        .background(Palette.canvas)
        .foregroundStyle(Palette.ink)
        .onAppear {
            if !loaded {
                preferences = store.preferences
                loaded = true
            }
        }
    }

    private func sectionSubtitle(_ section: Section) -> String {
        switch section {
        case .general: return L10n.tr("Dil, işlem giriş modu, saat dilimi ve menü çubuğu.", en: "Language, default entry mode, time zone, and menu bar.")
        case .appearance: return L10n.tr("Tema, hareket tercihi ve tablo yoğunluğu.", en: "Theme, motion preference, and table density.")
        case .trading: return L10n.tr("Strateji profili, seanslar, izinli semboller ve özel kurallar.", en: "Strategy profile, sessions, instruments, and custom rules.")
        case .accounts: return L10n.tr("Kayıtlı işlem hesapları ve varsayılan bakiye ayarları.", en: "Configured trading accounts and balance defaults.")
        case .dataBackups: return L10n.tr("Yerel veritabanı, otomatik yedek saklama politikası, JSON/CSV aktarım.", en: "Local store, automatic backup retention, and JSON/CSV portability.")
        case .shortcuts: return L10n.tr("Hızlı kayıt ve klavye ile gezinme kısayolları.", en: "Keyboard shortcuts for fast entry and navigation.")
        case .privacy: return L10n.text(AppAttribution.localFirstPromise)
        case .about: return L10n.tr("Sürüm, yasal bilgilendirme ve bağlantılar.", en: "Version, legal information, and links.")
        }
    }

    // MARK: - 1. General

    private var generalSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Panel(title: L10n.tr("Dil ve Bölge", en: "Language & Region")) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L10n.tr("Uygulama Dili", en: "App Language")).font(EdgeType.label)
                            Text(L10n.tr("Türkçe, İngilizce veya macOS sistem dili.", en: "Turkish, English, or macOS system language."))
                                .font(EdgeType.caption).foregroundStyle(Palette.muted)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        .layoutPriority(1)
                        Spacer(minLength: 12)
                        Picker("", selection: $preferences.language) {
                            ForEach(AppLanguage.allCases) { lang in
                                Text(lang.displayName).tag(lang.rawValue)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 180)
                    }

                    Divider().overlay(Palette.lineSubtle)

                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L10n.tr("⌘N Varsayılan Kayıt Modu", en: "Default Entry Mode (⌘N)")).font(EdgeType.label)
                            Text(L10n.tr("Yeni işlem açıldığında Hızlı Kayıt veya Gelişmiş Kayıt ile başla.", en: "Start new trades in Quick Entry or Advanced Entry."))
                                .font(EdgeType.caption).foregroundStyle(Palette.muted)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        .layoutPriority(1)
                        Spacer(minLength: 12)
                        SegmentedTabs(
                            options: ["quick", "advanced"],
                            selection: $preferences.defaultEntryMode,
                            title: { $0 == "quick" ? "Quick Entry" : "Advanced Entry" }
                        )
                        .fixedSize()
                    }

                    Divider().overlay(Palette.lineSubtle)

                    settingsField("Trading time zone") {
                        TextField(L10n.text("Trading time zone"), text: $preferences.timezone)
                    }
                    Text(L10n.text("Use an IANA time zone, such as America/New_York or Europe/Istanbul. Calendar and hour analytics use this zone; timestamps are stored as absolute instants. Currency changes display units and does not convert values."))
                        .font(EdgeType.caption)
                        .foregroundStyle(Palette.muted)
                }
            }

            Panel(title: L10n.tr("Menü Çubuğu Yardımcısı", en: "Menu Bar Assistant")) {
                VStack(alignment: .leading, spacing: 12) {
                    Toggle(L10n.tr("Üst menü çubuğunda canlı seans ve hızlı erişim göster", en: "Show session status and quick actions in the menu bar"), isOn: $menuBarEnabled)
                        .toggleStyle(.switch)
                        .font(EdgeType.body)
                    Toggle(L10n.tr("Kompakt menü çubuğu etiketi", en: "Compact menu bar label"), isOn: $menuBarCompact)
                        .toggleStyle(.switch)
                        .font(EdgeType.body)
                        .disabled(!menuBarEnabled)
                }
            }

            Panel(
                title: L10n.tr("Ürün Turu ve Demo Alanı", en: "Product Tour & Demo Workspace"),
                subtitle: L10n.tr("Etkileşimli rehberi dilediğiniz zaman tekrar başlatın. Demo alanı kişisel kayıtlarınızdan tamamen ayrıdır.", en: "Replay the interactive guide anytime. The Demo Workspace stays completely isolated from your personal journal.")
            ) {
                HStack(spacing: 10) {
                    Button {
                        NotificationCenter.default.post(name: .startProductTour, object: nil)
                    } label: {
                        Label(L10n.tr("Ürün Turunu Göster", en: "Show Product Tour"), systemImage: "play.circle")
                    }
                    .buttonStyle(EdgeButtonStyle(prominent: true, compact: true))

                    Button {
                        NotificationCenter.default.post(name: .replayIntroduction, object: nil)
                    } label: {
                        Label(L10n.tr("Tanıtımı Tekrar Oynat", en: "Replay Introduction"), systemImage: "arrow.counterclockwise")
                    }
                    .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))

                    Button {
                        openDemo()
                    } label: {
                        Label(L10n.tr("Demo Alanını Aç", en: "Open Demo Workspace"), systemImage: "tray.full")
                    }
                    .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                }
            }

            saveBar
        }
    }

    // MARK: - 2. Appearance

    private var appearanceSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Panel(title: L10n.text("Appearance")) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L10n.text("Theme")).font(EdgeType.label)
                            Text(L10n.tr("Koyu, Açık veya macOS Sistem görünümünü kullanın.", en: "Choose Dark, Light, or follow macOS System appearance."))
                                .font(EdgeType.caption).foregroundStyle(Palette.muted)
                        }
                        Spacer()
                        SegmentedTabs(options: ["Dark", "Light", "System"], selection: $preferences.theme, title: { $0 })
                    }

                    Divider().overlay(Palette.lineSubtle)

                    Toggle(isOn: $preferences.animations) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L10n.text("Animations")).font(EdgeType.label)
                            Text(L10n.tr("macOS Hareketi Azalt erişilebilirlik ayarına her zaman uyulur.", en: "Always respects macOS Reduce Motion accessibility settings."))
                                .font(EdgeType.caption).foregroundStyle(Palette.muted)
                        }
                    }
                    .toggleStyle(.switch)
                }
            }
            saveBar
        }
    }

    // MARK: - 3. Trading Preferences

    private var tradingPreferencesSection: some View {
        let prof = store.preferences.traderProfile
        return VStack(alignment: .leading, spacing: 16) {
            Panel(title: L10n.tr("Strateji Profili", en: "Strategy Profile")) {
                HStack(alignment: .center, spacing: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            ForEach(prof.activeMethodologies) { method in
                                let isPrimary = method == prof.primaryMethodology
                                Badge(
                                    text: prof.badgeLabel(for: method),
                                    color: isPrimary ? Palette.ink : Palette.muted
                                )
                            }
                        }
                        Text("\(prof.marketFocus.rawValue) · \(prof.tradingStyle.rawValue) · \(prof.accountStyle.rawValue)")
                            .font(EdgeType.caption)
                            .foregroundStyle(Palette.muted)
                    }
                    Spacer()
                    Button {
                        presentRootSheet?(.traderProfile(UUID()))
                    } label: {
                        Text(L10n.tr("Profili Düzenle", en: "Edit Profile"))
                    }
                    .buttonStyle(EdgeButtonStyle(prominent: false))
                }
            }

            Panel(title: L10n.tr("Varsayılan Hesap ve Risk", en: "Default Account & Risk")) {
                HStack(alignment: .top, spacing: 14) {
                    settingsField("Default account size") { LiveDoubleTextField(L10n.text("Default account size"), value: $preferences.accountSize) }
                    settingsField("Default risk %") { LiveDoubleTextField(L10n.text("Default risk %"), value: $preferences.defaultRiskPercent) }
                    settingsField("Currency") { TextField(L10n.text("Currency"), text: $preferences.currency) }.frame(width: 110)
                }
            }

            Panel(title: L10n.text("TRADING SESSIONS")) {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(preferences.sessions, id: \.self) { session in
                        HStack(spacing: 10) {
                            Text(L10n.text(session))
                                .font(EdgeType.label)
                                .frame(width: 130, alignment: .leading)
                            TextField(
                                L10n.text("Session hours"),
                                text: Binding(
                                    get: { preferences.sessionHours[session] ?? "" },
                                    set: { preferences.sessionHours[session] = $0 }
                                )
                            )
                            .textFieldStyle(EdgeTextFieldStyle(compact: true))
                            Button {
                                preferences.sessions.removeAll { $0 == session }
                                preferences.sessionHours.removeValue(forKey: session)
                            } label: {
                                Image(systemName: "minus.circle")
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(Palette.muted)
                            .disabled(preferences.sessions.count <= 1)
                        }
                    }
                    HStack(spacing: 8) {
                        TextField(L10n.text("Custom session"), text: $customSession)
                            .textFieldStyle(EdgeTextFieldStyle(compact: true))
                            .onSubmit { addSession() }
                        Button(action: addSession) {
                            Label(L10n.text("Add session"), systemImage: "plus")
                        }
                        .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                        .disabled(customSession.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
            }

            Panel(title: L10n.text("ALLOWED INSTRUMENTS")) {
                VStack(alignment: .leading, spacing: 10) {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 116), alignment: .leading)], alignment: .leading, spacing: 8) {
                        ForEach(store.instruments, id: \.id) { instrument in
                            Toggle(
                                instrument.symbol,
                                isOn: Binding(
                                    get: { instrument.enabled },
                                    set: { value in do { try store.commit { instrument.enabled = value } } catch { store.report(error) } }
                                )
                            )
                            .toggleStyle(.checkbox)
                            .font(.system(size: 12.5, weight: .medium, design: .monospaced))
                        }
                    }
                    HStack(spacing: 8) {
                        TextField(L10n.text("Custom symbol"), text: $customInstrument)
                            .textFieldStyle(EdgeTextFieldStyle(compact: true))
                            .onSubmit { addInstrument() }
                        Button(action: addInstrument) {
                            Label(L10n.text("Add instrument"), systemImage: "plus")
                        }
                        .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                        .disabled(customInstrument.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
            }

            Panel(title: L10n.text("CUSTOM RULES")) {
                VStack(alignment: .leading, spacing: 8) {
                    if store.customRules.isEmpty {
                        Text(L10n.tr("Kendi işlem kurallarınızı ekleyin; işlem kaydında ve süreç denetiminde kullanın.", en: "Add personal rules to track compliance in trade reviews."))
                            .font(EdgeType.caption)
                            .foregroundStyle(Palette.muted)
                    }
                    ForEach(store.customRules, id: \.id) { rule in
                        HStack {
                            Text(verbatim: rule.name).font(EdgeType.body)
                            Spacer()
                            Button {
                                do { try store.commit { store.context.delete(rule) } } catch { store.report(error) }
                            } label: {
                                Image(systemName: "trash").foregroundStyle(Palette.muted)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.vertical, 3)
                    }
                    HStack(spacing: 8) {
                        TextField(L10n.text("Rule name"), text: $customRule)
                            .textFieldStyle(EdgeTextFieldStyle(compact: true))
                            .onSubmit { addRule() }
                        Button(action: addRule) {
                            Label(L10n.text("Add rule"), systemImage: "plus")
                        }
                        .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                        .disabled(customRule.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
            }

            saveBar
        }
    }

    // MARK: - 4. Accounts

    private var accountsSection: some View {
        Panel(title: L10n.text("Accounts"), subtitle: L10n.tr("\(store.workspace.accounts.count) kayıtlı hesap", en: "\(store.workspace.accounts.count) configured accounts")) {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(store.workspace.accounts) { account in
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 8) {
                                Text(verbatim: account.displayName).font(.system(size: 13.5, weight: .medium))
                                if account.id == store.selectedAccount.id {
                                    Badge(text: L10n.tr("Aktif", en: "Active"), color: Palette.info)
                                }
                            }
                            Text("\(account.category) · \(account.currency) · \(Format.money(account.startingBalance, currency: account.currency))")
                                .font(EdgeType.caption)
                                .monospacedDigit()
                                .foregroundStyle(Palette.muted)
                        }
                        Spacer()
                        Button(L10n.text("Edit")) {
                            presentRootSheet?(.accountEditor(AccountEditorRoute(account: account)))
                        }
                        .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                    }
                    .padding(.vertical, 6)
                    if account.id != store.workspace.accounts.last?.id {
                        Divider().overlay(Palette.lineSubtle)
                    }
                }
                HStack {
                    Button {
                        presentRootSheet?(.accountEditor(AccountEditorRoute(account: TradingAccount())))
                    } label: {
                        Label(L10n.tr("Yeni Hesap Ekle", en: "Add Account"), systemImage: "plus")
                    }
                    .buttonStyle(EdgeButtonStyle(prominent: false))
                    Spacer()
                }
                .padding(.top, 6)
            }
        }
    }

    // MARK: - 5. Data & Backups

    private var dataBackupsSection: some View {
        let inventory = store.backupInventory()
        return VStack(alignment: .leading, spacing: 16) {
            Panel(title: L10n.tr("Yerel Veritabanı", en: "Local Database")) {
                VStack(alignment: .leading, spacing: 12) {
                    if let url = store.storageURL {
                        Text(url.path)
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundStyle(Palette.muted)
                            .textSelection(.enabled)
                        HStack(spacing: 8) {
                            Button { SandboxFileAccess.revealInFinder(url) } label: {
                                Label(L10n.tr("Finder'da Göster", en: "Reveal in Finder"), systemImage: "folder")
                            }
                            .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                            if let folder = store.backupDirectoryURL {
                                Button { openBackupFolder(folder) } label: {
                                    Label(L10n.tr("Yedek Klasörü", en: "Backup Folder"), systemImage: "externaldrive")
                                }
                                .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                            }
                        }
                    } else {
                        Text(L10n.tr("Demo modu ayrı bellekte çalışır; gerçek verilerinizi etkilemez.", en: "Demo mode runs in isolated memory and never affects your journal."))
                            .font(EdgeType.body)
                            .foregroundStyle(Palette.muted)
                    }
                }
            }

            if !store.isDemo {
                Panel(title: L10n.tr("Otomatik Yedek Saklama Politikası", en: "Automatic Backup Retention")) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(L10n.tr("Otomatik Kurtarma Kopyası Limiti", en: "Automatic Recovery Snapshot Limit"))
                                    .font(EdgeType.label)
                                Text(L10n.tr("Yalnızca otomatik günlük ve silme öncesi yedekler sınırlandırılır. Manuel yedekleriniz asla otomatik silinmez.", en: "Applies only to automatic daily and pre-delete snapshots. Manual backups are never deleted automatically."))
                                    .font(EdgeType.caption)
                                    .foregroundStyle(Palette.muted)
                            }
                            Spacer()
                            Picker("", selection: $preferences.autoBackupRetentionCount) {
                                Text(L10n.tr("Son 10 otomatik", en: "Last 10 automatic")).tag(10)
                                Text(L10n.tr("Son 20 otomatik", en: "Last 20 automatic")).tag(20)
                                Text(L10n.tr("Son 30 otomatik", en: "Last 30 automatic")).tag(30)
                                Text(L10n.tr("Son 60 otomatik", en: "Last 60 automatic")).tag(60)
                                Text(L10n.tr("Sınırsız", en: "Unlimited")).tag(0)
                            }
                            .labelsHidden()
                            .frame(width: 170)
                        }

                        HStack(spacing: 16) {
                            Text(L10n.tr("Otomatik: \(inventory.automaticCount)", en: "Automatic: \(inventory.automaticCount)"))
                            Text(L10n.tr("Manuel: \(inventory.manualCount)", en: "Manual: \(inventory.manualCount)"))
                            Text(L10n.tr("Disk: \(ByteCountFormatter.string(fromByteCount: inventory.totalBytes, countStyle: .file))", en: "Disk: \(ByteCountFormatter.string(fromByteCount: inventory.totalBytes, countStyle: .file))"))
                            if let date = store.lastBackupDate {
                                Text(L10n.tr("Son: \(Format.date(date, calendar: store.preferences.calendar, time: true))", en: "Last: \(Format.date(date, calendar: store.preferences.calendar, time: true))"))
                            }
                        }
                        .font(EdgeType.caption)
                        .monospacedDigit()
                        .foregroundStyle(Palette.muted)

                        HStack(spacing: 10) {
                            Button { createLocalBackup() } label: {
                                Label(L10n.tr("Manuel Yedek Oluştur", en: "Create Manual Backup"), systemImage: "externaldrive.badge.plus")
                            }
                            .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                            saveButtonCompact
                        }
                    }
                }
            }

            Panel(title: L10n.tr("Yedekleme ve Taşıma", en: "Backup & Portability")) {
                VStack(alignment: .leading, spacing: 12) {
                    Text(L10n.text("A JSON backup includes every trade, screenshot, annotation, playbook, review, instrument, custom rule and saved preference."))
                        .font(EdgeType.body)
                        .foregroundStyle(Palette.ink)
                    HStack(spacing: 10) {
                        Button { export(csv: false) } label: { Label(L10n.text("Export JSON backup"), systemImage: "square.and.arrow.up") }
                            .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                        Button { openImportPanel(csv: false) } label: { Label(L10n.text("Restore backup…"), systemImage: "arrow.counterclockwise") }
                            .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                        Button { export(csv: true) } label: { Label(L10n.text("Export CSV"), systemImage: "tablecells") }
                            .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                        Button { openImportPanel(csv: true) } label: { Label(L10n.text("Import CSV…"), systemImage: "square.and.arrow.down") }
                            .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                    }
                    Text(L10n.tr(
                        "Tüm verilerinizi tek bir JSON dosyasıyla yedekleyebilir veya yeni bir kuruluma güvenle taşıyabilirsiniz. Maksimum arşiv boyutu: 512 MB.",
                        en: "Back up all trades, screenshots, playbooks, and settings into a single JSON file or transfer safely to a new installation. Maximum archive size: 512 MB."
                    ))
                    .font(EdgeType.caption)
                    .foregroundStyle(Palette.muted)

                    if !store.isDemo {
                        Divider().overlay(Palette.lineSubtle)
                        Button(L10n.tr("Demo ile İncele", en: "Explore Demo"), action: openDemo)
                            .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                    }
                }
            }
        }
    }

    // MARK: - 6. Keyboard Shortcuts

    private var shortcutsSection: some View {
        let rows: [(key: String, action: String)] = [
            ("⌘N", L10n.tr("Hızlı İşlem Kaydı", en: "Quick Trade Entry")),
            ("⇧⌘N", L10n.tr("Gelişmiş İşlem Kaydı", en: "Advanced Trade Entry")),
            ("⌘S", L10n.tr("Açık işlem formunu kaydet", en: "Save active trade form")),
            ("⌘K", L10n.tr("Arama ve Komut Merkezi", en: "Search & Command Palette")),
            ("⌘,", L10n.tr("Uygulama Ayarları", en: "Open Settings")),
            ("⌥⌘I", L10n.tr("İşlem Günlüğü Denetçi Panelini Aç/Kapat", en: "Toggle Trade Inspector Panel")),
            ("⌘1 – ⌘4", L10n.tr("Çalışma Alanı sayfalarına geç", en: "Jump to Workspace pages")),
            ("⌘5 – ⌘8", L10n.tr("Analiz sayfalarına geç", en: "Jump to Analysis pages")),
            ("⌘9 – ⌘0", L10n.tr("Strateji Defteri ve Hesaplar sayfalarına geç", en: "Jump to Playbook & Accounts"))
        ]
        return Panel(title: L10n.text("Keyboard Shortcuts")) {
            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.offset) { idx, row in
                    HStack {
                        Text(row.action)
                            .font(EdgeType.body)
                            .foregroundStyle(Palette.ink)
                        Spacer()
                        Text(verbatim: row.key)
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                            .foregroundStyle(Palette.muted)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Palette.field, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(Palette.line, lineWidth: 1))
                    }
                    .padding(.vertical, 8)
                    if idx < rows.count - 1 {
                        Divider().overlay(Palette.lineSubtle)
                    }
                }
            }
        }
    }

    // MARK: - 7. Privacy

    private var privacySection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Panel(title: L10n.text(AppAttribution.localFirstPromise)) {
                VStack(alignment: .leading, spacing: 10) {
                    privacyBullet(
                        icon: "internaldrive",
                        title: L10n.tr("%100 Yerel Depolama", en: "100% Local Storage"),
                        detail: L10n.tr("Tüm işlemleriniz, ekran görüntüleriniz, strateji defteriniz ve notlarınız yalnızca Mac'inizde saklanır.", en: "All trades, screenshots, playbooks, and notes stay exclusively on your Mac.")
                    )
                    privacyBullet(
                        icon: "wifi.slash",
                        title: L10n.tr("İzleme, Bulut ve Ağ Erişimi Yok", en: "No Tracking, No Cloud & No Network Entitlement"),
                        detail: L10n.tr("Harici sunucu, kullanıcı hesabı, reklam, kullanım takibi veya arka plan ağ bağlantısı bulunmaz.", en: "No external servers, user accounts, ads, telemetry, or background network requests.")
                    )
                    privacyBullet(
                        icon: "cpu",
                        title: L10n.tr("Deterministik Yerel Analiz", en: "Deterministic On-Device Analytics"),
                        detail: L10n.tr("Tüm performans metrikleri yalnızca kayıtlı geçmiş verilerinizden cihazınızda deterministik olarak hesaplanır; harici servis veya öngörüsel model kullanılmaz.", en: "All historical metrics are calculated deterministically on your Mac from your recorded entries, with no external service or predictive modeling.")
                    )
                    privacyBullet(
                        icon: "envelope",
                        title: L10n.tr("İsteğe Bağlı Destek İletişimi", en: "Voluntary Support Communications"),
                        detail: L10n.tr("Destek e-postaları (\(AppAttribution.supportEmail)) uygulamanın yerel günlük depolamasından tamamen ayrıdır; rutin destek için finansal kayıt veya kişisel yedek dosyası istenmez.", en: "Voluntary support emails (\(AppAttribution.supportEmail)) are completely separate from the app's local journal storage; routine support never requires financial records or personal journal backups.")
                    )
                }
            }
        }
    }

    private func privacyBullet(icon: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 13))
                .foregroundStyle(Palette.info)
                .frame(width: 20)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(EdgeType.label)
                Text(detail).font(EdgeType.caption).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - 8. About

    private static let privacyPolicyURL = AppAttribution.privacyPolicyURL
    private static let supportPageURL = AppAttribution.supportURL
    private static let issuesPageURL = AppAttribution.issuesURL
    private static let supportMailtoURL = AppAttribution.supportMailtoURL
    private static let licenseAgreementURL = AppAttribution.licenseAgreementURL

    private var appIconImage: NSImage {
        if let named = NSImage(named: "AppIcon") {
            return named
        }
        if let url = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
           let icns = NSImage(contentsOf: url) {
            return icns
        }
        return NSApp.applicationIconImage
    }

    private var aboutSection: some View {
        let versionString = (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String)
            .flatMap { $0.isEmpty ? nil : $0 } ?? AppAttribution.version
        let buildString = (Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String)
            .flatMap { $0.isEmpty ? nil : $0 } ?? AppAttribution.buildNumber

        return Panel {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 14) {
                    Image(nsImage: appIconImage)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 56, height: 56)
                        .accessibilityLabel(Text(verbatim: AppAttribution.brandName))

                    VStack(alignment: .leading, spacing: 3) {
                        Text(verbatim: AppAttribution.brandName)
                            .font(.system(size: 19, weight: .semibold))
                            .foregroundStyle(Palette.ink)
                        Text(AppAttribution.tagline)
                            .font(.system(size: 12.5))
                            .foregroundStyle(Palette.muted)
                        Text(L10n.tr("Sürüm \(versionString) (\(buildString))", en: "Version \(versionString) (\(buildString))"))
                            .font(.system(size: 12))
                            .monospacedDigit()
                            .foregroundStyle(Palette.tertiary)
                    }
                    Spacer()
                }

                Divider().overlay(Palette.lineSubtle)

                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.tr(AppAttribution.creditText, en: "Developed by \(AppAttribution.developerName)"))
                        .font(EdgeType.label)
                        .foregroundStyle(Palette.ink)
                    Text(verbatim: AppAttribution.copyrightText)
                        .font(EdgeType.caption)
                        .foregroundStyle(Palette.muted)
                    Text(L10n.text(AppAttribution.localFirstPromise))
                        .font(EdgeType.caption)
                        .foregroundStyle(Palette.muted)
                    Text(AppAttribution.scopeNotice)
                        .font(EdgeType.caption)
                        .foregroundStyle(Palette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 4)
                }

                Divider().overlay(Palette.lineSubtle)

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 14) {
                        aboutExternalLink(
                            title: L10n.tr("Gizlilik Politikası", en: "Privacy Policy"),
                            destination: Self.privacyPolicyURL
                        )
                        aboutExternalLink(
                            title: L10n.tr("Destek", en: "Support"),
                            destination: Self.supportPageURL
                        )
                        aboutExternalLink(
                            title: L10n.tr("Kaynak Deposu", en: "Repository"),
                            destination: AppAttribution.repositoryURL
                        )
                        aboutExternalLink(
                            title: L10n.tr("Hata Bildirimi", en: "GitHub Issues"),
                            destination: Self.issuesPageURL
                        )
                        aboutExternalLink(
                            title: L10n.tr("Lisans (EULA)", en: "Apple EULA"),
                            destination: Self.licenseAgreementURL
                        )
                        Spacer(minLength: 0)
                    }

                    HStack(spacing: 8) {
                        Text(L10n.tr("Destek, Gizlilik ve Güvenlik İletişimi:", en: "Support, Privacy & Security Contact:"))
                            .font(EdgeType.caption)
                            .foregroundStyle(Palette.muted)
                        Link(destination: Self.supportMailtoURL) {
                            HStack(spacing: 4) {
                                Image(systemName: "envelope")
                                    .font(.system(size: 11))
                                Text(verbatim: AppAttribution.supportEmail)
                                    .font(EdgeType.label)
                            }
                            .foregroundStyle(Palette.info)
                        }
                        .help("mailto:\(AppAttribution.supportEmail)")
                        Spacer(minLength: 0)
                    }

                    Text(L10n.tr(
                        "İsteğe bağlı destek yazışmaları uygulamanın yerel günlük depolamasından ayrıdır; rutin destek için finansal kayıt veya kişisel yedek paylaşmanız gerekmez.",
                        en: "Voluntary support communications are separate from the app's local journal storage; routine support does not require sharing financial records or personal journal backups."
                    ))
                    .font(EdgeType.caption)
                    .foregroundStyle(Palette.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func aboutExternalLink(title: String, destination: URL) -> some View {
        Link(destination: destination) {
            HStack(spacing: 4) {
                Text(title)
                    .font(EdgeType.label)
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 10, weight: .semibold))
            }
            .foregroundStyle(Palette.info)
        }
        .help(destination.absoluteString)
    }

    // MARK: - Helpers & Actions

    private var saveBar: some View {
        HStack {
            Button(action: savePreferences) {
                Label(L10n.text("Save preferences"), systemImage: "checkmark")
            }
            .buttonStyle(EdgeButtonStyle())
            Spacer()
        }
    }

    private var saveButtonCompact: some View {
        Button(action: savePreferences) {
            Label(L10n.text("Save preferences"), systemImage: "checkmark")
        }
        .buttonStyle(EdgeButtonStyle(prominent: true, compact: true))
    }

    private func settingsField<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L10n.text(title))
                .font(EdgeType.label)
                .foregroundStyle(Palette.muted)
            content().textFieldStyle(EdgeTextFieldStyle())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func openImportPanel(csv: Bool) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = csv ? [.commaSeparatedText, .plainText] : [.json]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let data: Data = try SandboxFileAccess.withScopedAccess(to: url) {
                let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
                guard size <= BackupService.maxArchiveBytes else { throw JournalError(message: "Import is limited to 512 MB.") }
                return try Data(contentsOf: url)
            }
            if csv {
                guard let text = String(data: data, encoding: .utf8) else { throw JournalError(message: "CSV must use UTF-8 encoding.") }
                let records = try CSVCodec.decode(text)
                for record in records { if let error = record.validationError { throw JournalError(message: error) } }
                if ConfirmDialog.confirm(
                    title: "Import \(records.count) trades into \(store.isDemo ? "the demo workspace" : "your journal")?",
                    message: "Matching IDs will be updated. Other trades remain. Keep a current backup before updating existing records.",
                    confirmTitle: "Import and merge"
                ) {
                    _ = try BackupService.importCSV(text, into: store)
                    message = "Imported \(records.count) trades successfully."
                }
            } else {
                let backup = try BackupService.decode(data)
                if ConfirmDialog.confirm(
                    title: "Import \(backup.trades.count) trades into \(store.isDemo ? "the demo workspace" : "your journal")?",
                    message: "Matching IDs will be updated. Other trades remain. JSON restore also merges playbooks and reviews and applies saved preferences. Keep a current backup before updating existing records.",
                    confirmTitle: "Import and merge"
                ) {
                    try BackupService.restore(backup, into: store)
                    preferences = store.preferences
                    message = "Imported \(backup.trades.count) trades successfully."
                }
            }
        } catch { store.report(error) }
    }

    private func openBackupFolder(_ url: URL) {
        do {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            if !SandboxFileAccess.openInWorkspace(url) { throw JournalError(message: "Yedek klasörü açılamadı.") }
        } catch { store.report(error) }
    }

    private func createLocalBackup() {
        do {
            if let url = try store.createRecoverySnapshot(reason: "manual") {
                message = L10n.tr("Manuel yedek oluşturuldu: \(url.lastPathComponent)", en: "Manual backup created: \(url.lastPathComponent)")
            }
        } catch { store.report(error) }
    }

    private func addSession() {
        let name = customSession.trimmingCharacters(in: .whitespaces)
        if !name.isEmpty && !preferences.sessions.contains(name) {
            preferences.sessions.append(name)
            preferences.sessionHours[name] = ""
            customSession = ""
        }
    }

    private func savePreferences() {
        FirstResponder.commitEdits()
        let original = store.preferences
        preferences.currency = preferences.currency.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        preferences.timezone = preferences.timezone.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            store.preferences = preferences
            try store.savePreferences()
            message = "Preferences saved."
        } catch {
            store.preferences = original
            store.report(error)
        }
    }

    private func addInstrument() {
        let symbol = customInstrument.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !symbol.isEmpty, !store.instruments.contains(where: { $0.symbol == symbol }) else { return }
        do {
            try store.commit { store.context.insert(Instrument(symbol: symbol)) }
            customInstrument = ""
        } catch { store.report(error) }
    }

    private func addRule() {
        let name = customRule.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, !store.customRules.contains(where: { $0.name == name }), !Catalog.rules.contains(name) else { return }
        do {
            try store.commit { store.context.insert(CustomRule(name: name)) }
            customRule = ""
        } catch { store.report(error) }
    }

    private func export(csv: Bool) {
        do {
            let data = csv ? Data(try CSVCodec.export(store.trades).utf8) : try BackupService.encode(BackupService.archive(store))
            let panel = NSSavePanel()
            panel.allowedContentTypes = csv ? [.commaSeparatedText] : [.json]
            panel.nameFieldStringValue = "Journivex-\(Date().formatted(.iso8601.year().month().day().dateSeparator(.dash)))\(csv ? ".csv" : ".json")"
            guard panel.runModal() == .OK, let url = panel.url else { return }
            try SandboxFileAccess.withScopedAccess(to: url) {
                try data.write(to: url, options: .atomic)
            }
            message = "Exported \(store.trades.count) trades to \(url.lastPathComponent)."
        } catch { store.report(error) }
    }
}
