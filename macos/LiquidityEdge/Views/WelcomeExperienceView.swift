import SwiftUI
import AppKit

/// Cinematic, restrained native macOS first-launch Welcome Experience.
/// Uses the real application icon, spring-calibrated staged reveal, strict Reduce Motion compliance,
/// keyboard navigation (Return / Escape), and zero neon or visual clutter.
struct WelcomeExperienceView: View {
    @Environment(JournalStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.edgeAnimationsEnabled) private var animationsEnabled

    var onGetStarted: () -> Void
    var onExploreDemoTour: () -> Void
    var onSkip: () -> Void

    @State private var logoVisible = false
    @State private var copyVisible = false
    @State private var pillarsVisible = false
    @State private var actionsVisible = false
    @State private var selectedLanguageCode: String = L10n.isEnglish ? "en" : "tr"

    private var animate: Bool { store.preferences.animations && animationsEnabled && !reduceMotion }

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

    var body: some View {
        ZStack {
            Palette.canvas.ignoresSafeArea()

            VStack(spacing: 0) {
                // Top quiet bar: Brand wordmark + quick EN/TR switcher
                HStack {
                    Text(verbatim: "Journivex")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Palette.muted)
                    Spacer()
                    SegmentedTabs(
                        options: ["tr", "en"],
                        selection: Binding(
                            get: { selectedLanguageCode },
                            set: { code in
                                selectedLanguageCode = code
                                L10n.setLanguage(code)
                                if !store.isDemo {
                                    store.preferences.language = code
                                    try? store.savePreferences()
                                }
                            }
                        ),
                        title: { $0 == "tr" ? "Türkçe" : "English" }
                    )
                    .fixedSize()
                }
                .padding(.horizontal, 28)
                .padding(.top, 20)

                Spacer(minLength: 24)

                // Center cinematic hero stage
                VStack(spacing: 28) {
                    // Real macOS App Icon with controlled scale + opacity reveal
                    Image(nsImage: appIconImage)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 88, height: 88)
                        .shadow(color: Color.black.opacity(0.24), radius: 18, x: 0, y: 10)
                        .scaleEffect(logoVisible || !animate ? 1.0 : 0.88)
                        .opacity(logoVisible ? 1.0 : 0.0)
                        .accessibilityLabel(Text(verbatim: "Journivex"))

                    // Headline & subtitle
                    VStack(spacing: 12) {
                        Text(AppAttribution.tagline)
                            .font(.system(size: 36, weight: .semibold))
                            .tracking(-0.8)
                            .foregroundStyle(Palette.ink)
                            .multilineTextAlignment(.center)
                            .accessibilityAddTraits(.isHeader)

                        Text(L10n.tr(
                            "macOS için yerel, özel ve çevrimdışı işlem günlüğü ve geçmiş performans analizi çalışma alanı.",
                            en: "A native, private, local-first trading journal and historical performance analytics workstation for macOS."
                        ))
                        .font(.system(size: 15.5))
                        .foregroundStyle(Palette.muted)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 540)
                        .lineSpacing(3)
                    }
                    .offset(y: copyVisible || !animate ? 0 : 10)
                    .opacity(copyVisible ? 1.0 : 0.0)

                    // Quiet 3-pillar summary strip (neutral graphite, zero neon clutter)
                    HStack(spacing: 0) {
                        pillarItem(
                            icon: "lock.shield",
                            title: L10n.tr("Yalnızca Mac'inizde", en: "Stored on Your Mac"),
                            detail: L10n.tr("Hesap, bulut, reklam veya izleme yok", en: "No accounts, cloud, ads, or tracking")
                        )
                        MetricStripDivider(height: 36)
                        pillarItem(
                            icon: "chart.xyaxis.line",
                            title: L10n.tr("Tarihsel Analitik", en: "Historical Analytics"),
                            detail: L10n.tr("Şeffaf ve deterministik tarihsel metrikler", en: "Deterministic metrics from your own history")
                        )
                        MetricStripDivider(height: 36)
                        pillarItem(
                            icon: "building.columns",
                            title: L10n.tr("Hesaplar ve İnceleme", en: "Accounts & Review"),
                            detail: L10n.tr("Çoklu hesap takibi, planlama ve PDF raporlar", en: "Multi-account tracking, planning, and PDF reports")
                        )
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 16)
                    .frame(maxWidth: 680)
                    .background(Palette.panel, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Palette.line, lineWidth: 1))
                    .offset(y: pillarsVisible || !animate ? 0 : 10)
                    .opacity(pillarsVisible ? 1.0 : 0.0)

                    // Three primary entry choices
                    VStack(spacing: 12) {
                        HStack(spacing: 12) {
                            Button(action: onGetStarted) {
                                HStack(spacing: 7) {
                                    Text(L10n.tr("Başla", en: "Get Started"))
                                    Image(systemName: "arrow.right")
                                        .font(.system(size: 11.5, weight: .semibold))
                                }
                                .frame(minWidth: 156)
                            }
                            .buttonStyle(EdgeButtonStyle(prominent: true))
                            .keyboardShortcut(.return, modifiers: [])

                            Button(action: onExploreDemoTour) {
                                Label(
                                    L10n.tr("Demo Alanını Keşfet", en: "Explore Demo Workspace"),
                                    systemImage: "play.circle"
                                )
                                .frame(minWidth: 186)
                            }
                            .buttonStyle(EdgeButtonStyle(prominent: false))
                        }

                        Button(action: onSkip) {
                            Text(L10n.tr("Tanıtımı Geç", en: "Skip Introduction"))
                                .font(.system(size: 12.5))
                                .foregroundStyle(Palette.muted)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 5)
                        }
                        .buttonStyle(.plain)
                        .keyboardShortcut(.escape, modifiers: [])
                    }
                    .offset(y: actionsVisible || !animate ? 0 : 8)
                    .opacity(actionsVisible ? 1.0 : 0.0)
                }
                .padding(.horizontal, 36)

                Spacer(minLength: 28)

                // Quiet local-first footer
                Text(L10n.text(AppAttribution.localFirstPromise))
                    .font(EdgeType.caption)
                    .foregroundStyle(Palette.tertiary)
                    .padding(.bottom, 22)
            }
        }
        .foregroundStyle(Palette.ink)
        .onAppear {
            selectedLanguageCode = L10n.isEnglish ? "en" : "tr"
            runEntranceSequence()
        }
    }

    private func runEntranceSequence() {
        guard animate else {
            logoVisible = true
            copyVisible = true
            pillarsVisible = true
            actionsVisible = true
            return
        }
        withAnimation(.spring(response: 0.48, dampingFraction: 0.84)) {
            logoVisible = true
        }
        withAnimation(.spring(response: 0.50, dampingFraction: 0.86).delay(0.10)) {
            copyVisible = true
        }
        withAnimation(.easeOut(duration: 0.34).delay(0.20)) {
            pillarsVisible = true
        }
        withAnimation(.easeOut(duration: 0.32).delay(0.28)) {
            actionsVisible = true
        }
    }

    private func pillarItem(icon: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 13.5, weight: .medium))
                .foregroundStyle(Palette.muted)
                .frame(width: 20)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(Palette.ink)
                    .lineLimit(1)
                Text(detail)
                    .font(.system(size: 11))
                    .foregroundStyle(Palette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
