import SwiftUI
import AppKit

// MARK: - Anchor Tracking System (Exact NSWindow Coordinate Matrix · Zero Titlebar/Sidebar/Scroll Offset)

private struct TourPageVisibleKey: EnvironmentKey {
    static let defaultValue: Bool = true
}

extension EnvironmentValues {
    var tourPageIsVisible: Bool {
        get { self[TourPageVisibleKey.self] }
        set { self[TourPageVisibleKey.self] = newValue }
    }
}

enum TourAnchorID: String, Hashable, CaseIterable {
    case dashboardKPIs
    case dashboardEquityCurve
    case journalTable
    case journalInspector
    case newTradeAction
    case calendarGrid
    case analyticsCharts
    case journalInsights
    case strategyStudio
    case accountsRisk
    case strategyPlaybook
    case sidebarLocalStatus
}

struct TourAnchorPreferenceKey: PreferenceKey {
    static var defaultValue: [TourAnchorID: Anchor<CGRect>] = [:]
    static func reduce(value: inout [TourAnchorID: Anchor<CGRect>], nextValue: () -> [TourAnchorID: Anchor<CGRect>]) {
        value.merge(nextValue(), uniquingKeysWith: { _, latest in latest })
    }
}

/// Non-interactive AppKit probe that reads exact `NSWindow` coordinates (`convert(bounds, to: nil)`),
/// staying pixel-exact across `NavigationSplitView`, unified `NSToolbar` insets, `NSScrollView` scrolling,
/// `LazyVStack`, sidebar collapsing, window resizing, and fullscreen transitions.
private final class TourWindowFrameProbeNSView: NSView {
    var onFrameInWindow: ((CGRect) -> Void)?
    var clipToScrollViewport: Bool = true
    private var lastReported: CGRect = .zero
    private var scrollObserver: NSObjectProtocol?
    private var windowResizeObserver: NSObjectProtocol?

    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        if newWindow == nil {
            teardownObservers()
            onFrameInWindow = nil
        }
        super.viewWillMove(toWindow: newWindow)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        teardownObservers()
        guard let win = window else { return }
        windowResizeObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResizeNotification,
            object: win,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.reportIfNeeded()
            }
        }
        if clipToScrollViewport, let clipView = enclosingScrollView?.contentView {
            clipView.postsBoundsChangedNotifications = true
            scrollObserver = NotificationCenter.default.addObserver(
                forName: NSView.boundsDidChangeNotification,
                object: clipView,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.reportIfNeeded()
                }
            }
        }
        DispatchQueue.main.async { [weak self] in
            self?.reportIfNeeded()
        }
    }

    override func layout() {
        super.layout()
        reportIfNeeded()
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        reportIfNeeded()
    }

    func reportIfNeeded() {
        guard window != nil, bounds.width > 1, bounds.height > 1 else { return }
        var rectInWindow = convert(bounds, to: nil)
        if clipToScrollViewport, let clipView = enclosingScrollView?.contentView {
            let clipInWindow = clipView.convert(clipView.bounds, to: nil)
            let clipped = rectInWindow.intersection(clipInWindow)
            if clipped.isNull || clipped.width < 8 || clipped.height < 8 {
                rectInWindow = .zero
            } else {
                rectInWindow = clipped
            }
        }
        guard rectInWindow.origin.x.isFinite, rectInWindow.origin.y.isFinite else { return }
        if abs(lastReported.origin.x - rectInWindow.origin.x) < 0.5,
           abs(lastReported.origin.y - rectInWindow.origin.y) < 0.5,
           abs(lastReported.width - rectInWindow.width) < 0.5,
           abs(lastReported.height - rectInWindow.height) < 0.5 {
            return
        }
        lastReported = rectInWindow
        let callback = onFrameInWindow
        DispatchQueue.main.async {
            callback?(rectInWindow)
        }
    }

    private func teardownObservers() {
        if let obs = scrollObserver { NotificationCenter.default.removeObserver(obs); scrollObserver = nil }
        if let obs = windowResizeObserver { NotificationCenter.default.removeObserver(obs); windowResizeObserver = nil }
    }
}

private struct TourWindowFrameProbe: NSViewRepresentable {
    var clipToScrollViewport: Bool = true
    var onFrameInWindow: (CGRect) -> Void

    func makeNSView(context: Context) -> TourWindowFrameProbeNSView {
        let v = TourWindowFrameProbeNSView()
        v.clipToScrollViewport = clipToScrollViewport
        v.onFrameInWindow = onFrameInWindow
        return v
    }

    func updateNSView(_ nsView: TourWindowFrameProbeNSView, context: Context) {
        nsView.clipToScrollViewport = clipToScrollViewport
        nsView.onFrameInWindow = onFrameInWindow
        DispatchQueue.main.async { [weak nsView] in
            nsView?.reportIfNeeded()
        }
    }
}

/// Reports exact `NSWindow` coordinates for this UI element whenever the Product Tour is active.
private struct TourAnchorModifier: ViewModifier {
    let id: TourAnchorID
    @Environment(ProductTourManager.self) private var tourManager: ProductTourManager?
    @Environment(\.tourPageIsVisible) private var isPageVisible

    func body(content: Content) -> some View {
        content
            .overlay {
                if let manager = tourManager, manager.isActive, isPageVisible {
                    TourWindowFrameProbe(clipToScrollViewport: true) { windowRect in
                        if windowRect.width > 12 && windowRect.height > 12 {
                            manager.updateAnchorWindowFrame(id, rect: windowRect)
                        } else {
                            manager.clearAnchorFrame(id)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .allowsHitTesting(false)
                    .onDisappear { manager.clearAnchorFrame(id) }
                }
            }
    }
}

extension View {
    /// Registers this real UI component as a dynamic Product Tour spotlight target.
    func tourAnchor(_ id: TourAnchorID) -> some View {
        modifier(TourAnchorModifier(id: id))
    }
}

// MARK: - 10-Step Interactive Product Tour Definition

enum ProductTourStep: Int, CaseIterable, Identifiable, Codable {
    case welcome = 0
    case dashboard
    case tradingJournal
    case tradeEntry
    case calendar
    case performanceExplorer
    case journalInsights
    case strategyAndReview
    case accountsAndPlaybook
    case privacyCompletion

    var id: Int { rawValue }
    static let totalCount = allCases.count
    var stepNumber: Int { rawValue + 1 }

    var targetPage: JournalPage {
        switch self {
        case .welcome, .dashboard: return .dashboard
        case .tradingJournal, .tradeEntry: return .trades
        case .calendar: return .calendar
        case .performanceExplorer: return .analytics
        case .journalInsights: return .insights
        case .strategyAndReview: return .strategyStudio
        case .accountsAndPlaybook: return .accounts
        case .privacyCompletion: return .dashboard
        }
    }

    var primaryAnchor: TourAnchorID {
        switch self {
        case .welcome: return .dashboardKPIs
        case .dashboard: return .dashboardEquityCurve
        case .tradingJournal: return .journalInspector
        case .tradeEntry: return .newTradeAction
        case .calendar: return .calendarGrid
        case .performanceExplorer: return .analyticsCharts
        case .journalInsights: return .journalInsights
        case .strategyAndReview: return .strategyStudio
        case .accountsAndPlaybook: return .accountsRisk
        case .privacyCompletion: return .sidebarLocalStatus
        }
    }

    var fallbackAnchor: TourAnchorID? {
        switch self {
        case .welcome, .dashboard: return .dashboardKPIs
        case .tradingJournal, .tradeEntry: return .journalTable
        case .accountsAndPlaybook: return .strategyPlaybook
        default: return nil
        }
    }

    var moduleLabel: String {
        switch self {
        case .welcome: return L10n.tr("Journivex'e Hoş Geldiniz", en: "Welcome to Journivex")
        case .dashboard: return L10n.tr("Genel Bakış", en: "Overview Dashboard")
        case .tradingJournal: return L10n.tr("İşlem Günlüğü", en: "Trading Journal")
        case .tradeEntry: return L10n.tr("İşlem Kaydı", en: "Trade Entry")
        case .calendar: return L10n.tr("İşlem Takvimi", en: "Trading Calendar")
        case .performanceExplorer: return L10n.tr("Performans Gezgini", en: "Historical Performance Explorer")
        case .journalInsights: return L10n.tr("Günlük İçgörüleri", en: "Journal Insights")
        case .strategyAndReview: return L10n.tr("Strateji ve İnceleme", en: "Strategy Comparison & Trade Review")
        case .accountsAndPlaybook: return L10n.tr("Hesaplar ve Strateji Defteri", en: "Accounts & Playbook")
        case .privacyCompletion: return L10n.tr("Gizlilik ve Tamamlama", en: "Privacy & Completion")
        }
    }

    var title: String {
        switch self {
        case .welcome:
            return L10n.tr("Journivex'e hoş geldiniz.", en: "Welcome to Journivex.")
        case .dashboard:
            return L10n.tr("Geçmiş performansınızı net biçimde görün.", en: "Understand your historical performance.")
        case .tradingJournal:
            return L10n.tr("Her kayıtlı işlem bir hikâye anlatır.", en: "Every recorded trade tells a story.")
        case .tradeEntry:
            return L10n.tr("İşlemlerinizi saniyeler içinde kaydedin.", en: "Record your trades effortlessly.")
        case .calendar:
            return L10n.tr("Günlük ve aylık ritminizi takip edin.", en: "See your daily and monthly rhythm.")
        case .performanceExplorer:
            return L10n.tr("14 boyutta tarihsel filtreleme yapın.", en: "Filter your history across 14 dimensions.")
        case .journalInsights:
            return L10n.tr("Gerçek kayıtlara dayalı şeffaf içgörüler.", en: "Factual journal insights from your records.")
        case .strategyAndReview:
            return L10n.tr("Stratejileri karşılaştırın ve işlemleri inceleyin.", en: "Compare strategies and review executions.")
        case .accountsAndPlaybook:
            return L10n.tr("Hesaplarınızı ve strateji defterinizi düzenleyin.", en: "Organize accounts and your playbook.")
        case .privacyCompletion:
            return L10n.tr("İşlemleriniz. Verileriniz. Yalnızca Mac'inizde.", en: "Your trades. Your data. On your Mac.")
        }
    }

    var summary: String {
        switch self {
        case .welcome:
            return L10n.tr(
                "Journivex, macOS için tamamen yerel çalışan işlem günlüğü ve geçmiş performans analizi çalışma alanıdır. Bu tur izole demo verileriyle çalışır ve gerçek kayıtlarınıza dokunmaz.",
                en: "Journivex is a local-first trading journal and historical performance analytics workstation for macOS. This tour runs on isolated demo records and never touches your personal journal."
            )
        case .dashboard:
            return L10n.tr(
                "Gerçekleşen Net K/Z, Kazanma Oranı, Kâr Faktörü, Maksimum Düşüş, komisyonlar ve aylık özet tek bakışta sunulur. Tüm rakamlar gerçek demo kayıtlarından hesaplanır.",
                en: "Realized Net P&L, Win Rate, Profit Factor, Max Drawdown, commissions, and monthly totals appear at a glance — computed live from the demo records."
            )
        case .tradingJournal:
            return L10n.tr(
                "Sıralanabilir tablo ve sağ Denetçi paneli ile giriş/çıkış fiyatları, masraflar, notlar, etiketler ve ekran görüntülerini listeden ayrılmadan inceleyin.",
                en: "Inspect entry/exit prices, fees, notes, tags, and chart screenshots side by side in the sortable desktop table and toggleable Inspector."
            )
        case .tradeEntry:
            return L10n.tr(
                "Hızlı Kayıt (⌘N) ile saniyeler içinde temel işlem bilgilerini ekleyin ya da Gelişmiş Kayıt ile tüm strateji ve süreç detaylarını kaydedin.",
                en: "Capture essential fields in seconds with Quick Entry (⌘N) or switch to Advanced Entry for full strategy and process records."
            )
        case .calendar:
            return L10n.tr(
                "Günlük sonuçları, haftalık toplamları, inceleme tamamlama göstergelerini ve işlem yapılmayan günlere ait kişisel notları tek takvimde yönetin.",
                en: "Track daily results, weekly totals, review completion indicators, and custom notes for both trading and non-trading days."
            )
        case .performanceExplorer:
            return L10n.tr(
                "Tarih, hesap, enstrüman, strateji, seans, yön, süre, risk ve kural uyumuna göre filtreleyin; 16 tarihsel metriği ve kaynak işlemleri anında görün.",
                en: "Filter by date, account, instrument, strategy, session, direction, duration, risk, and rule adherence to inspect 16 historical metrics and source records."
            )
        case .journalInsights:
            return L10n.tr(
                "Günlük İçgörüleri yalnızca seçili geçmiş kayıtlardan deterministik özet kartları üretir. Herhangi bir karta tıklayarak kaynak işlemleri inceleyebilirsiniz.",
                en: "Journal Insights generates deterministic factual cards directly from your selected records. Click any card to drill down into the underlying trades."
            )
        case .strategyAndReview:
            return L10n.tr(
                "Strateji Stüdyosu'nda iki veya daha fazla stratejiyi tarafsız biçimde karşılaştırın; İşlem İnceleme Stüdyosu'nda geriye dönük inceleme notlarınızı ve ekran görüntülerinizi kaydedin.",
                en: "Neutrally compare two or more recorded strategies side by side in Strategy Studio, and complete structured retrospective reviews in Trade Review Studio."
            )
        case .accountsAndPlaybook:
            return L10n.tr(
                "Kişisel, değerlendirme ve fonlu hesap kayıtlarını para yatırma/çekme ve kullanıcı tanımlı kurallarla izleyin; Strateji Defteri'nde kişisel kurallarınızı düzenleyin.",
                en: "Track personal, evaluation, and funded accounts with recorded cash flows and user-configured rules, and organize your personal strategies in Playbook."
            )
        case .privacyCompletion:
            return L10n.tr(
                "Tüm kayıtlarınız yalnızca Mac'inizde saklanır. Bulut sunucusu, hesap zorunluluğu, reklam, telemetri veya yatırım tavsiyesi bulunmaz.",
                en: "Every trade, screenshot, and report stays strictly on your Mac. No cloud server, no account, no telemetry, and no investment advice."
            )
        }
    }

    var icon: String {
        switch self {
        case .welcome: return "hand.wave"
        case .dashboard: return "square.grid.2x2"
        case .tradingJournal: return "tablecells"
        case .tradeEntry: return "plus.square"
        case .calendar: return "calendar"
        case .performanceExplorer: return "slider.horizontal.3"
        case .journalInsights: return "chart.bar.doc.horizontal"
        case .strategyAndReview: return "square.stack.3d.up"
        case .accountsAndPlaybook: return "building.columns"
        case .privacyCompletion: return "lock.shield"
        }
    }

    var nextStep: ProductTourStep? { ProductTourStep(rawValue: rawValue + 1) }
    var previousStep: ProductTourStep? { ProductTourStep(rawValue: rawValue - 1) }
}

// MARK: - ProductTourManager (@Observable State & Persistence Controller)

@MainActor @Observable
final class ProductTourManager {
    static let welcomeSeenKey = "liquidityedge.onboarding.welcomeSeen"
    static let tourCompletedKey = "liquidityedge.tour.completed"
    static let tourSkippedKey = "liquidityedge.tour.skipped"
    static let tourInterruptedStepKey = "liquidityedge.tour.interruptedStep"

    var isActive: Bool = false
    var currentStep: ProductTourStep = .welcome
    var stepAnimationToken: Int = 0
    var navigationDirection: Int = 1
    var showWelcomeOverride: Bool = false
    /// Captured once before `AppRuntime.load(demo: false)` sets `journal.started = true`,
    /// distinguishing a clean first install from an existing user upgrading from an earlier build.
    var wasPreviouslyStartedAtLaunch: Bool = false

    // Interactive step feedback (100% deterministic from demo workspace)
    var sampleTradeInspected: Bool = false
    var trialTradeRecorded: Bool = false
    var demoInsightsHeadline: String? = nil

    /// Live component bounds in AppKit `NSWindow` coordinates (bottom-left origin, points).
    /// Converted mathematically against `overlayWindowFrame` so titlebar/sidebar/scroll offsets are always 0.0px.
    var anchorWindowFrames: [TourAnchorID: CGRect] = [:]

    func updateAnchorWindowFrame(_ id: TourAnchorID, rect: CGRect) {
        guard rect.width > 12, rect.height > 12, rect.origin.x.isFinite, rect.origin.y.isFinite else { return }
        if let existing = anchorWindowFrames[id],
           abs(existing.origin.x - rect.origin.x) < 0.5,
           abs(existing.origin.y - rect.origin.y) < 0.5,
           abs(existing.width - rect.width) < 0.5,
           abs(existing.height - rect.height) < 0.5 {
            return
        }
        anchorWindowFrames[id] = rect
    }

    func clearAnchorFrame(_ id: TourAnchorID) {
        anchorWindowFrames.removeValue(forKey: id)
    }

    var hasCompletedTour: Bool {
        get { UserDefaults.standard.bool(forKey: Self.tourCompletedKey) }
        set { UserDefaults.standard.set(newValue, forKey: Self.tourCompletedKey) }
    }

    var hasSkippedTour: Bool {
        get { UserDefaults.standard.bool(forKey: Self.tourSkippedKey) }
        set { UserDefaults.standard.set(newValue, forKey: Self.tourSkippedKey) }
    }

    var hasSeenWelcome: Bool {
        get { UserDefaults.standard.bool(forKey: Self.welcomeSeenKey) }
        set { UserDefaults.standard.set(newValue, forKey: Self.welcomeSeenKey) }
    }

    /// Cleanly detects whether this is a brand-new install (vs an existing upgrading user with real data).
    func shouldPresentWelcome(for store: JournalStore) -> Bool {
        if showWelcomeOverride { return true }
        guard !store.isDemo else { return false }
        // Existing upgrading users with recorded trades, prior onboarding, or prior launch flag NEVER get forced into welcome/onboarding.
        if !store.trades.isEmpty { return false }
        if store.preferences.traderProfile.onboardingCompleted { return false }
        if store.preferences.hasSeenWelcome || hasSeenWelcome { return false }
        if wasPreviouslyStartedAtLaunch { return false }
        return true
    }

    func markWelcomeSeen(in store: JournalStore? = nil) {
        showWelcomeOverride = false
        hasSeenWelcome = true
        if let store, !store.isDemo {
            store.preferences.hasSeenWelcome = true
            try? store.savePreferences()
        }
    }

    /// Starts the 10-step Interactive Product Tour from Step 1 (caller ensures isolated Demo Workspace is active).
    func startTour(from step: ProductTourStep = .welcome) {
        showWelcomeOverride = false
        hasSeenWelcome = true
        navigationDirection = 1
        currentStep = step
        sampleTradeInspected = false
        trialTradeRecorded = false
        demoInsightsHeadline = nil
        stepAnimationToken += 1
        isActive = true
        UserDefaults.standard.set(step.rawValue, forKey: Self.tourInterruptedStepKey)
    }

    func advance() {
        guard isActive else { return }
        if let next = currentStep.nextStep {
            navigationDirection = 1
            currentStep = next
            stepAnimationToken += 1
            UserDefaults.standard.set(next.rawValue, forKey: Self.tourInterruptedStepKey)
        } else {
            finishTour(completed: true)
        }
    }

    func goBack() {
        guard isActive, let prev = currentStep.previousStep else { return }
        navigationDirection = -1
        currentStep = prev
        stepAnimationToken += 1
        UserDefaults.standard.set(prev.rawValue, forKey: Self.tourInterruptedStepKey)
    }

    func skipTour(in store: JournalStore? = nil) {
        finishTour(completed: false, store: store)
    }

    func finishTour(completed: Bool, store: JournalStore? = nil) {
        demoInsightsHeadline = nil
        sampleTradeInspected = false
        trialTradeRecorded = false
        anchorWindowFrames.removeAll(keepingCapacity: false)
        isActive = false
        if completed {
            hasCompletedTour = true
            hasSkippedTour = false
        } else {
            hasSkippedTour = true
        }
        UserDefaults.standard.removeObject(forKey: Self.tourInterruptedStepKey)
        if let store, !store.isDemo {
            store.preferences.hasSeenWelcome = true
            if completed { store.preferences.productTourCompleted = true }
            else { store.preferences.productTourSkipped = true }
            try? store.savePreferences()
        }
    }

    func replayTour() {
        startTour(from: .welcome)
    }

    /// Computes a real deterministic Journal Insights headline directly from the isolated demo workspace.
    func refreshDemoInsightSummary(store: JournalStore) {
        guard store.isDemo else { return }
        demoInsightsHeadline = store.scopedInsights.cards.first?.headline
    }

    /// Clears any interrupted mid-tour marker safely on clean relaunch so users are never trapped in a half-open overlay.
    func sanitizeInterruptedStateOnLaunch() {
        if UserDefaults.standard.object(forKey: Self.tourInterruptedStepKey) != nil {
            UserDefaults.standard.removeObject(forKey: Self.tourInterruptedStepKey)
        }
        isActive = false
    }
}

// MARK: - TourProgressIndicator (Native Animated Progress Bar)

struct TourProgressIndicator: View {
    let currentIndex: Int
    let total: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var pillNamespace

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<total, id: \.self) { idx in
                let isCurrent = idx == currentIndex
                let isDone = idx < currentIndex
                ZStack {
                    Capsule()
                        .fill(isDone ? Palette.info.opacity(0.65) : Palette.line)
                        .frame(width: isCurrent ? 20 : 6, height: 4)
                    if isCurrent {
                        if reduceMotion {
                            Capsule()
                                .fill(Palette.ink)
                                .frame(width: 20, height: 4)
                        } else {
                            Capsule()
                                .fill(Palette.ink)
                                .frame(width: 20, height: 4)
                                .matchedGeometryEffect(id: "tourActivePill", in: pillNamespace)
                        }
                    }
                }
            }
        }
        .animation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.84), value: currentIndex)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L10n.tr("Adım \(currentIndex + 1) / \(total)", en: "Step \(currentIndex + 1) of \(total)"))
    }
}

// MARK: - SpotlightOverlay (Animatable Cutout + Ring Morphing in Pixel Lockstep)

struct SpotlightOverlay: View {
    let spotlightRect: CGRect?
    let containerSize: CGSize
    let reduceMotion: Bool
    @Environment(\.colorScheme) private var colorScheme
    @State private var lastValidRect: CGRect = .zero
    @State private var hasAppearedAtValidRect: Bool = false

    private var scrimOpacity: Double {
        colorScheme == .dark ? 0.54 : 0.32
    }

    private var activeRect: CGRect {
        if let r = spotlightRect, r.width > 12, r.height > 12 { return r }
        return lastValidRect
    }

    private var hasSpotlight: Bool {
        if let r = spotlightRect, r.width > 12, r.height > 12 { return true }
        return false
    }

    private var morphAnimation: Animation {
        reduceMotion
            ? .easeInOut(duration: 0.16)
            : .spring(response: 0.46, dampingFraction: 0.90)
    }

    var body: some View {
        let r = activeRect
        ZStack {
            // Smooth uniform scrim (shown when no spotlight cutout is active, e.g. Step 10)
            Rectangle()
                .fill(Color.black.opacity(scrimOpacity))
                .opacity(hasSpotlight ? 0 : 1)
                .allowsHitTesting(false)

            // Truly Animatable cutout scrim — hole and ring morph together in exact pixel lockstep!
            SpotlightCutoutShape(
                x: r.origin.x,
                y: r.origin.y,
                width: r.size.width,
                height: r.size.height,
                cornerRadius: 12
            )
            .fill(Color.black.opacity(scrimOpacity), style: FillStyle(eoFill: true))
            .opacity(hasSpotlight ? 1 : 0)
            .allowsHitTesting(false)

            // Crisp native highlight border synchronized on the exact same rect & spring
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Palette.info.opacity(0.84), lineWidth: 1.5)
                .frame(width: max(1, r.width), height: max(1, r.height))
                .position(x: r.midX, y: r.midY)
                .opacity(hasSpotlight ? 1 : 0)
                .allowsHitTesting(false)
        }
        .frame(width: containerSize.width, height: containerSize.height)
        // First valid rect appears in-place without flying from (0,0); subsequent step changes morph smoothly!
        .animation(hasAppearedAtValidRect ? morphAnimation : nil, value: r)
        .animation(.easeInOut(duration: 0.24), value: hasSpotlight)
        .onAppear {
            if let initial = spotlightRect, initial.width > 12, initial.height > 12 {
                lastValidRect = initial
                DispatchQueue.main.async { hasAppearedAtValidRect = true }
            }
        }
        .onChange(of: spotlightRect) { _, newRect in
            if let valid = newRect, valid.width > 12, valid.height > 12 {
                lastValidRect = valid
                if !hasAppearedAtValidRect {
                    DispatchQueue.main.async { hasAppearedAtValidRect = true }
                }
            }
        }
    }
}

private struct SpotlightCutoutShape: Shape {
    var x: CGFloat
    var y: CGFloat
    var width: CGFloat
    var height: CGFloat
    var cornerRadius: CGFloat

    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<CGFloat, CGFloat>> {
        get { AnimatablePair(AnimatablePair(x, y), AnimatablePair(width, height)) }
        set {
            x = newValue.first.first
            y = newValue.first.second
            width = newValue.second.first
            height = newValue.second.second
        }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addRect(rect)
        if width > 6 && height > 6 {
            let candidate = CGRect(x: x, y: y, width: width, height: height)
            let clamped = candidate.intersection(rect.insetBy(dx: 2, dy: 2))
            if !clamped.isNull && !clamped.isEmpty {
                path.addRoundedRect(in: clamped, cornerSize: CGSize(width: cornerRadius, height: cornerRadius))
            }
        }
        return path
    }
}

private struct TourPopoverSizeKey: PreferenceKey {
    static var defaultValue: CGSize = .zero
    static func reduce(value: inout CGSize, nextValue: () -> CGSize) {
        let next = nextValue()
        if next.width > 0 && next.height > 0 { value = next }
    }
}

// MARK: - TourPopover (Native Elevated Card Clamped Strictly Within Window Bounds)

struct TourPopover: View {
    let step: ProductTourStep
    let manager: ProductTourManager
    let isDemoStore: Bool
    let onInspectSampleTrade: () -> Void
    let onOpenTrialTradeEntry: () -> Void
    let onStartMyJournal: () -> Void
    let onContinueDemo: () -> Void
    let onReplayTour: () -> Void
    let onSkip: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Top step metadata & progress bar
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: step.icon)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(Palette.info)
                    Text(step.moduleLabel)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(Palette.ink)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Palette.raised, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(Palette.line, lineWidth: 1))

                Spacer(minLength: 8)

                Text("\(step.stepNumber) / \(ProductTourStep.totalCount)")
                    .font(.system(size: 11, weight: .medium))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .foregroundStyle(Palette.muted)
            }

            TourProgressIndicator(currentIndex: step.rawValue, total: ProductTourStep.totalCount)

            // Smooth directional inner content transition (outer card shell stays persistent so position & progress bar glide seamlessly!)
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(step.title)
                        .font(.system(size: 16.5, weight: .semibold))
                        .foregroundStyle(Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)

                    Text(step.summary)
                        .font(.system(size: 12.5))
                        .foregroundStyle(Palette.muted)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                }

                // Step-specific interactive content
                stepInteractiveBlock
            }
            .id(step)
            .transition(
                reduceMotion
                    ? .opacity
                    : .asymmetric(
                        insertion: .opacity.combined(with: .offset(x: CGFloat(manager.navigationDirection) * 10)),
                        removal: .opacity.combined(with: .offset(x: CGFloat(-manager.navigationDirection) * 8))
                    )
            )
            .animation(reduceMotion ? .easeInOut(duration: 0.16) : .easeInOut(duration: 0.24), value: step)

            Divider().overlay(Palette.lineSubtle)

            // Footer navigation or Step 10 completion controls
            if step == .privacyCompletion {
                completionFooter
                    .transition(.opacity)
            } else {
                standardFooter
                    .transition(.opacity)
            }
        }
        .padding(18)
        .frame(width: step == .journalInsights || step == .privacyCompletion ? 428 : 386)
        .background(
            GeometryReader { geo in
                Color.clear.preference(key: TourPopoverSizeKey.self, value: geo.size)
            }
        )
        .background(Palette.panel, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Palette.line, lineWidth: 1))
        .shadow(color: Color.black.opacity(0.28), radius: 22, x: 0, y: 10)
        .animation(reduceMotion ? .easeInOut(duration: 0.16) : .spring(response: 0.44, dampingFraction: 0.90), value: step)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(step.moduleLabel): \(step.title)")
    }

    @ViewBuilder
    private var stepInteractiveBlock: some View {
        switch step {
        case .dashboard:
            HStack(spacing: 8) {
                tourPillTag(L10n.tr("Net K/Z", en: "Net P&L"), tone: Palette.positive)
                tourPillTag(L10n.tr("Kazanma Oranı", en: "Win Rate"), tone: Palette.ink)
                tourPillTag(L10n.tr("Kâr Faktörü", en: "Profit Factor"), tone: Palette.ink)
                tourPillTag(L10n.tr("Düşüş", en: "Drawdown"), tone: Palette.negative)
            }

        case .tradingJournal:
            HStack(spacing: 10) {
                Button(action: onInspectSampleTrade) {
                    Label(
                        L10n.tr("Örnek İşlemi Tam Aç", en: "Open Sample Trade"),
                        systemImage: "doc.text.magnifyingglass"
                    )
                }
                .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))

                if manager.sampleTradeInspected {
                    Label(L10n.tr("İncelendi", en: "Inspected"), systemImage: "checkmark.circle.fill")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(Palette.positive)
                }
            }

        case .tradeEntry:
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    Button(action: onOpenTrialTradeEntry) {
                        Label(
                            L10n.tr("Deneme İşlemi Kaydet (Demo)", en: "Try Recording a Trade (Demo)"),
                            systemImage: "plus.circle"
                        )
                    }
                    .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))

                    if manager.trialTradeRecorded {
                        Label(L10n.tr("Demo'ya kaydedildi", en: "Saved to Demo"), systemImage: "checkmark.circle.fill")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(Palette.positive)
                    }
                }
                Text(L10n.tr("Deneme kaydı yalnızca izole demo alanında tutulur; gerçek veritabanına eklenmez.", en: "Practice entries stay strictly inside the isolated Demo Workspace and never affect your real journal."))
                    .font(.system(size: 11))
                    .foregroundStyle(Palette.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }

        case .calendar:
            HStack(spacing: 12) {
                calendarLegendDot(Palette.positive, L10n.tr("Pozitif Gün", en: "Positive Day"))
                calendarLegendDot(Palette.negative, L10n.tr("Negatif Gün", en: "Negative Day"))
                calendarLegendDot(Palette.muted, L10n.tr("Başabaş (BE)", en: "Breakeven"))
            }

        case .journalInsights:
            VStack(alignment: .leading, spacing: 8) {
                if let headline = manager.demoInsightsHeadline {
                    HStack(spacing: 8) {
                        Image(systemName: "chart.bar.doc.horizontal")
                            .font(.system(size: 12))
                            .foregroundStyle(Palette.info)
                        Text(headline)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(Palette.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Palette.field, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Palette.line, lineWidth: 1))
                }
                Text(L10n.tr(
                    "Tüm özetler yalnızca seçili geçmiş kayıtlardan deterministik olarak hesaplanır; yapay zekâ veya finansal öneri içermez.",
                    en: "Every insight is computed deterministically from your selected historical records — no AI and no financial recommendations."
                ))
                .font(.system(size: 11))
                .foregroundStyle(Palette.muted)
                .fixedSize(horizontal: false, vertical: true)
            }

        case .strategyAndReview:
            HStack(spacing: 8) {
                tourPillTag(L10n.tr("Yan Yana Stratejiler", en: "Side-by-Side Strategies"), tone: Palette.info)
                tourPillTag(L10n.tr("Manuel İşlem İnceleme", en: "Manual Trade Review"), tone: Palette.ink)
            }

        case .privacyCompletion:
            VStack(alignment: .leading, spacing: 7) {
                privacyConfirmRow(L10n.tr("Hesap oluşturma, bulut veya abonelik yok", en: "No account, cloud service, or subscription"))
                privacyConfirmRow(L10n.tr("Bulut, harici API, reklam veya telemetri yok", en: "No cloud, external API, ads, or telemetry"))
                privacyConfirmRow(L10n.tr("Demo kayıtları gerçek günlüğünüze asla taşınmaz", en: "Demo trades never mix into your real journal"))
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.field, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Palette.line, lineWidth: 1))

        default:
            EmptyView()
        }
    }

    private var standardFooter: some View {
        HStack(spacing: 8) {
            Button(L10n.tr("Turu Geç", en: "Skip"), action: onSkip)
                .buttonStyle(.plain)
                .font(.system(size: 12))
                .foregroundStyle(Palette.muted)
                .keyboardShortcut(.escape, modifiers: [])

            Spacer(minLength: 8)

            if step.previousStep != nil {
                Button(action: { manager.goBack() }) {
                    Label(L10n.tr("Geri", en: "Back"), systemImage: "chevron.left")
                }
                .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                .keyboardShortcut(.leftArrow, modifiers: [])
            }

            Button(action: { manager.advance() }) {
                HStack(spacing: 4) {
                    Text(L10n.tr("Devam Et", en: "Continue"))
                    Image(systemName: "chevron.right").font(.system(size: 10.5, weight: .semibold))
                }
            }
            .buttonStyle(EdgeButtonStyle(prominent: true, compact: true))
            .keyboardShortcut(.return, modifiers: [])
        }
    }

    private var completionFooter: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button(action: onStartMyJournal) {
                HStack {
                    Spacer()
                    Label(L10n.tr("Günlüğüme Başla", en: "Start My Journal"), systemImage: "arrow.right.circle.fill")
                    Spacer()
                }
            }
            .buttonStyle(EdgeButtonStyle(prominent: true))
            .keyboardShortcut(.return, modifiers: [])

            HStack(spacing: 8) {
                Button(action: onContinueDemo) {
                    Text(L10n.tr("Demo'yu Keşfetmeye Devam Et", en: "Continue Exploring Demo"))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                .keyboardShortcut(.escape, modifiers: [])

                Button(action: onReplayTour) {
                    Label(L10n.tr("Turu Tekrarla", en: "Replay Tour"), systemImage: "arrow.counterclockwise")
                }
                .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
            }
        }
    }

    private func tourPillTag(_ label: String, tone: Color) -> some View {
        Text(label)
            .font(.system(size: 10.5, weight: .medium))
            .foregroundStyle(tone)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Palette.field, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(Palette.line, lineWidth: 1))
    }

    private func calendarLegendDot(_ color: Color, _ label: String) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(label).font(.system(size: 11)).foregroundStyle(Palette.muted)
        }
    }

    private func privacyConfirmRow(_ text: String) -> some View {
        HStack(spacing: 7) {
            Image(systemName: "checkmark.shield.fill")
                .font(.system(size: 11))
                .foregroundStyle(Palette.positive)
            Text(text)
                .font(.system(size: 11.5))
                .foregroundStyle(Palette.ink)
        }
    }
}

// MARK: - ProductTourOverlay (Fluid Settled-Anchor Tracking + Zero-Teleport Gliding Card)

struct ProductTourOverlay: View {
    let anchors: [TourAnchorID: Anchor<CGRect>]
    let manager: ProductTourManager
    let isDemoStore: Bool
    let isSheetPresented: Bool
    let onInspectSampleTrade: () -> Void
    let onOpenTrialTradeEntry: () -> Void
    let onStartMyJournal: () -> Void
    let onContinueDemo: () -> Void
    let onReplayTour: () -> Void
    let onSkip: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var overlayWindowFrame: CGRect = .zero
    @State private var settledSpotlight: CGRect? = nil
    @State private var hasSettledInitialFrame: Bool = false
    @State private var measuredPopoverSize: CGSize = .zero
    @State private var fallbackAnchorTask: Task<Void, Never>? = nil

    private var glideAnimation: Animation {
        reduceMotion
            ? .easeInOut(duration: 0.16)
            : .spring(response: 0.46, dampingFraction: 0.90)
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let step = manager.currentStep
            let liveSpotlight = resolvedValidSpotlight(for: step, in: proxy)
            let activeSpotlight: CGRect? = {
                if step == .privacyCompletion { return nil }
                if let live = liveSpotlight { return live }
                if hasSettledInitialFrame { return settledSpotlight }
                return nil
            }()
            let popoverWidth: CGFloat = (step == .journalInsights || step == .privacyCompletion) ? 428 : 386
            let effectiveHeight: CGFloat = measuredPopoverSize.height > 80
                ? measuredPopoverSize.height
                : estimatedPopoverHeight(for: step)
            let popoverCenter = computePopoverCenter(
                spotlight: activeSpotlight,
                container: size,
                popoverWidth: popoverWidth,
                popoverHeight: effectiveHeight,
                step: step
            )

            ZStack(alignment: .topLeading) {
                TourWindowFrameProbe(clipToScrollViewport: false) { winFrame in
                    if abs(overlayWindowFrame.origin.x - winFrame.origin.x) > 0.5
                        || abs(overlayWindowFrame.origin.y - winFrame.origin.y) > 0.5
                        || abs(overlayWindowFrame.width - winFrame.width) > 0.5
                        || abs(overlayWindowFrame.height - winFrame.height) > 0.5 {
                        overlayWindowFrame = winFrame
                    }
                }
                .frame(width: size.width, height: size.height)
                .allowsHitTesting(false)

                SpotlightOverlay(
                    spotlightRect: activeSpotlight,
                    containerSize: size,
                    reduceMotion: reduceMotion
                )

                TourPopover(
                    step: step,
                    manager: manager,
                    isDemoStore: isDemoStore,
                    onInspectSampleTrade: onInspectSampleTrade,
                    onOpenTrialTradeEntry: onOpenTrialTradeEntry,
                    onStartMyJournal: onStartMyJournal,
                    onContinueDemo: onContinueDemo,
                    onReplayTour: onReplayTour,
                    onSkip: onSkip
                )
                .onPreferenceChange(TourPopoverSizeKey.self) { newSize in
                    guard newSize.height > 40 else { return }
                    if abs(newSize.height - measuredPopoverSize.height) > 2 || abs(newSize.width - measuredPopoverSize.width) > 2 {
                        measuredPopoverSize = newSize
                    }
                }
                .position(popoverCenter)
                .animation(hasSettledInitialFrame ? glideAnimation : nil, value: popoverCenter)
            }
            .opacity(isSheetPresented ? 0 : 1)
            .allowsHitTesting(!isSheetPresented)
            .animation(.easeInOut(duration: 0.22), value: isSheetPresented)
            .onAppear {
                settledSpotlight = liveSpotlight
                if liveSpotlight != nil {
                    DispatchQueue.main.async { hasSettledInitialFrame = true }
                }
            }
            .onDisappear {
                fallbackAnchorTask?.cancel()
                fallbackAnchorTask = nil
            }
            .onChange(of: step) { _, newStep in
                syncSettledSpotlight(step: newStep, live: resolvedValidSpotlight(for: newStep, in: proxy))
            }
            .onChange(of: liveSpotlight) { _, newLive in
                syncSettledSpotlight(step: step, live: newLive)
                if newLive != nil && !hasSettledInitialFrame {
                    DispatchQueue.main.async { hasSettledInitialFrame = true }
                }
            }
            .onChange(of: size) { _, _ in
                if let live = resolvedValidSpotlight(for: step, in: proxy) {
                    settledSpotlight = live
                }
            }
        }
        .ignoresSafeArea(.container, edges: .bottom)
    }

    private func syncSettledSpotlight(step: ProductTourStep, live: CGRect?) {
        fallbackAnchorTask?.cancel()
        fallbackAnchorTask = nil

        if step == .privacyCompletion {
            settledSpotlight = nil
            return
        }
        if let live {
            settledSpotlight = live
            return
        }
        fallbackAnchorTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(220))
            guard !Task.isCancelled else { return }
            settledSpotlight = nil
        }
    }

    private func resolvedValidSpotlight(for step: ProductTourStep, in proxy: GeometryProxy) -> CGRect? {
        guard step != .privacyCompletion else { return nil }
        guard let raw = resolvedSpotlightRect(for: step, in: proxy) else { return nil }
        let padded = raw.insetBy(dx: -6, dy: -6).intersection(CGRect(origin: .zero, size: proxy.size).insetBy(dx: 8, dy: 8))
        guard !padded.isNull, padded.width > 20, padded.height > 20 else { return nil }
        return padded
    }

    private func localRect(fromWindowFrame targetWin: CGRect) -> CGRect? {
        guard overlayWindowFrame.width > 20, overlayWindowFrame.height > 20 else { return nil }
        // Exact AppKit NSWindow (bottom-left) -> SwiftUI Overlay (top-left) transform:
        let localX = targetWin.minX - overlayWindowFrame.minX
        let localY = overlayWindowFrame.maxY - targetWin.maxY
        return CGRect(x: localX, y: localY, width: targetWin.width, height: targetWin.height)
    }

    private func resolvedSpotlightRect(for step: ProductTourStep, in proxy: GeometryProxy) -> CGRect? {
        let bounds = CGRect(origin: .zero, size: proxy.size)
        if let winRect = manager.anchorWindowFrames[step.primaryAnchor],
           let local = localRect(fromWindowFrame: winRect),
           local.width > 16, local.height > 16, local.intersects(bounds) {
            return local
        }
        if let fallback = step.fallbackAnchor,
           let winRect = manager.anchorWindowFrames[fallback],
           let local = localRect(fromWindowFrame: winRect),
           local.width > 16, local.height > 16, local.intersects(bounds) {
            return local
        }
        return nil
    }

    private func estimatedPopoverHeight(for step: ProductTourStep) -> CGFloat {
        switch step {
        case .journalInsights: return 310
        case .privacyCompletion: return 360
        case .tradeEntry: return 295
        default: return 255
        }
    }

    private func computePopoverCenter(
        spotlight: CGRect?,
        container: CGSize,
        popoverWidth: CGFloat,
        popoverHeight: CGFloat,
        step: ProductTourStep
    ) -> CGPoint {
        let margin: CGFloat = 20
        let topSafe: CGFloat = 68
        let minX = margin + popoverWidth / 2
        let maxX = max(minX, container.width - margin - popoverWidth / 2)
        let minY = topSafe + popoverHeight / 2
        let maxY = max(minY, container.height - margin - popoverHeight / 2)

        func clamp(_ pt: CGPoint) -> CGPoint {
            CGPoint(x: min(max(pt.x, minX), maxX), y: min(max(pt.y, minY), maxY))
        }

        guard let spot = spotlight else {
            return clamp(CGPoint(x: container.width / 2, y: container.height / 2))
        }

        let gap: CGFloat = 18

        // Prefer non-overlapping side placement for Inspector (place left of Inspector)
        if step == .tradingJournal, spot.minX - gap - popoverWidth >= margin {
            return clamp(CGPoint(x: spot.minX - gap - popoverWidth / 2, y: spot.minY + popoverHeight / 2 + 12))
        }

        // Prefer bottom placement if enough room below spotlight
        if spot.maxY + gap + popoverHeight <= container.height - margin {
            return clamp(CGPoint(x: min(max(spot.midX, minX), maxX), y: spot.maxY + gap + popoverHeight / 2))
        }

        // Prefer top placement if enough room above spotlight
        if spot.minY - gap - popoverHeight >= topSafe {
            return clamp(CGPoint(x: min(max(spot.midX, minX), maxX), y: spot.minY - gap - popoverHeight / 2))
        }

        // Prefer right side if room exists
        if spot.maxX + gap + popoverWidth <= container.width - margin {
            return clamp(CGPoint(x: spot.maxX + gap + popoverWidth / 2, y: spot.midY))
        }

        // Prefer left side if room exists
        if spot.minX - gap - popoverWidth >= margin {
            return clamp(CGPoint(x: spot.minX - gap - popoverWidth / 2, y: spot.midY))
        }

        // Clean docked bottom-right fallback on compact 13" / 1024px windows so nothing clips
        return clamp(CGPoint(x: container.width - margin - popoverWidth / 2, y: container.height - margin - popoverHeight / 2))
    }
}
