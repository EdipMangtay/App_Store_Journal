import SwiftUI
import AppKit

/// Journivex 7.0 — Native macOS Design Token System.
/// Neutral graphite dark surfaces and clean paper light surfaces; semantic colors reserved strictly
/// for positive/negative financial results, real risk warnings, and informational context.
enum Palette {
    // MARK: Core Surfaces (Section 5 Specification)
    static let canvas = adaptive(0x151618, 0xFFFFFF)           // Main Background
    static let sidebar = adaptive(0x1C1D20, 0xF2F3F5)          // Sidebar
    static let panel = adaptive(0x202124, 0xF7F8FA)            // Secondary Surface
    static let panelTop = adaptive(0x202124, 0xF7F8FA)         // Flat parity (no artificial gradient gloss)
    static let raised = adaptive(0x27292D, 0xFFFFFF)           // Elevated Surface
    static let field = adaptive(0x191A1D, 0xFFFFFF)            // Text Input / Well Surface
    static let line = adaptive(0x303236, 0xDFE1E5)             // Hairline Border
    static let lineSubtle = adaptive(0x282A2E, 0xEAECEF)       // Inner Table / Divider Hairline
    static let selectedFill = adaptive(0x2B2D32, 0xE6E8EC)     // Neutral Sidebar / Table Selection
    static let hoverFill = adaptive(0x24262A, 0xECEDF0)        // Neutral Hover Tint

    // MARK: Typography Ink
    static let ink = adaptive(0xE6E7EA, 0x191B1F)              // Primary Text
    static let muted = adaptive(0x96989F, 0x646871)            // Secondary Text
    static let tertiary = adaptive(0x6D7078, 0x8A8F99)         // Tertiary / Axis Labels

    // MARK: Primary Interactive Controls (Restrained Neutral / Native Accent)
    static let primaryButton = adaptive(0xE6E7EA, 0x191B1F)    // High-contrast neutral primary CTA
    static let primaryButtonHover = adaptive(0xF4F5F7, 0x2B2E35)
    static let primaryButtonInk = adaptive(0x151618, 0xFFFFFF) // Crisp ink on primary CTA
    static let focusRing = adaptive(0x779BD2, 0x426BA8)        // Calm macOS focus accent

    // MARK: Semantic Financial & Status Tokens (Used strictly for meaning)
    static let positive = adaptive(0x49B68A, 0x21865F)         // Positive P&L / Valid Win
    static let negative = adaptive(0xD9757A, 0xBD4852)         // Negative P&L / Loss / Destructive
    static let warning = adaptive(0xD4AA69, 0x976B27)          // Real Risk / Rule Break Warning
    static let info = adaptive(0x779BD2, 0x426BA8)             // Informational / Neutral Analysis

    // Backward-compatible semantic aliases mapped directly to the new disciplined palette
    static let mint = positive
    static let mintDeep = adaptive(0x3A9C74, 0x1A6F4E)
    static let red = negative
    static let amber = warning
    static let blue = info
    static let cyan = info
    static let specular = adaptive(0xFFFFFF, 0xFFFFFF)

    static var panelGradient: LinearGradient {
        LinearGradient(colors: [panel, panel], startPoint: .top, endPoint: .bottom)
    }

    static func adaptive(_ dark: UInt32, _ light: UInt32) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let hex = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
            return NSColor(
                srgbRed: Double((hex >> 16) & 255) / 255,
                green: Double((hex >> 8) & 255) / 255,
                blue: Double(hex & 255) / 255,
                alpha: 1
            )
        })
    }

    static func outcome(_ number: Double) -> Color {
        number > 0 ? positive : number < 0 ? negative : muted
    }

    static func classification(_ c: Classification) -> Color {
        switch c {
        case .invalidWinner, .invalidLoser: return warning
        case .validWinner: return positive
        case .validLoser: return info
        case .breakeven: return muted
        }
    }
}

/// Clean flat native macOS workspace canvas (zero auroras, zero decorative grid dots, zero idle GPU waste).
struct TerminalBackdrop: View, Equatable {
    static func == (lhs: TerminalBackdrop, rhs: TerminalBackdrop) -> Bool { true }
    var body: some View {
        Palette.canvas
            .ignoresSafeArea()
            .allowsHitTesting(false)
    }
}

/// Flat, hairline-bordered horizontal KPI strip replacing glowing glass ribbons.
/// Groups related metrics on one calm surface with vertical hairline separators.
struct GlassRibbon<Content: View>: View {
    var accent: Color = Palette.line
    var showAccentGlow: Bool = false
    @ViewBuilder var content: Content
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        content
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.panel, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Palette.line.opacity(contrast == .increased ? 1 : 0.9), lineWidth: 1)
            )
    }
}

/// Clean hairline divider for horizontal metric strips.
struct MetricStripDivider: View {
    var height: CGFloat = 34
    var body: some View {
        Rectangle()
            .fill(Palette.line)
            .frame(width: 1, height: height)
            .padding(.horizontal, 16)
            .accessibilityHidden(true)
    }
}

enum EdgeHaptics {
    @MainActor static func tick() {
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
    }
    @MainActor static func selection() {
        NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
    }
}

/// Flushes uncommitted NSTextField edits on macOS when a SwiftUI Button is clicked without pressing Return.
enum FirstResponder {
    @MainActor static func commitEdits() {
        NSApp.keyWindow?.makeFirstResponder(nil)
    }
}

/// Locale-tolerant live numeric parser & formatter for macOS text inputs (supports both `,` and `.` decimals
/// and allows clearing optional values back to `nil` without SwiftUI formatter snap-back).
enum NumericInput {
    static func format(_ value: Double?) -> String {
        guard let value, value.isFinite else { return "" }
        if value == value.rounded(.towardZero), abs(value) < 1e12 {
            return String(Int64(value))
        }
        return String(format: "%.6g", value)
    }

    static func format(_ value: Int?) -> String {
        value.map(String.init) ?? ""
    }

    static func parseDouble(_ raw: String) -> Double? {
        let cleaned = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "\u{00A0}", with: "")
        guard !cleaned.isEmpty else { return nil }

        let normalized: String
        let hasDot = cleaned.contains(".")
        let hasComma = cleaned.contains(",")
        if hasDot && hasComma {
            if let lastDot = cleaned.lastIndex(of: "."), let lastComma = cleaned.lastIndex(of: ",") {
                if lastComma > lastDot {
                    normalized = cleaned.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
                } else {
                    normalized = cleaned.replacingOccurrences(of: ",", with: "")
                }
            } else {
                normalized = cleaned
            }
        } else if hasComma {
            let commaCount = cleaned.filter { $0 == "," }.count
            normalized = commaCount > 1
                ? cleaned.replacingOccurrences(of: ",", with: "")
                : cleaned.replacingOccurrences(of: ",", with: ".")
        } else if hasDot {
            let dotCount = cleaned.filter { $0 == "." }.count
            normalized = dotCount > 1 ? cleaned.replacingOccurrences(of: ".", with: "") : cleaned
        } else {
            normalized = cleaned
        }
        guard let value = Double(normalized), value.isFinite else { return nil }
        return value
    }

    static func parseInt(_ raw: String) -> Int? {
        let cleaned = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: ".", with: "")
            .replacingOccurrences(of: ",", with: "")
        guard !cleaned.isEmpty else { return nil }
        return Int(cleaned)
    }
}

/// Drop-in live-committing numeric TextField for non-optional `Double` bindings on macOS.
struct LiveDoubleTextField: View {
    var prompt: String
    @Binding var value: Double
    @State private var text: String
    @FocusState private var isFocused: Bool

    init(_ prompt: String, value: Binding<Double>) {
        self.prompt = prompt
        self._value = value
        self._text = State(initialValue: NumericInput.format(value.wrappedValue))
    }

    var body: some View {
        TextField(prompt, text: $text)
            .focused($isFocused)
            .onChange(of: text) { _, newValue in
                if let parsed = NumericInput.parseDouble(newValue) {
                    if abs(parsed - value) > 1e-12 { value = parsed }
                } else if newValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    value = 0
                }
            }
            .onChange(of: value) { _, newVal in
                guard !isFocused else { return }
                let formatted = NumericInput.format(newVal)
                if NumericInput.parseDouble(text) != newVal {
                    text = formatted
                }
            }
            .onChange(of: isFocused) { _, focused in
                if !focused {
                    text = NumericInput.format(value)
                }
            }
    }
}

/// Drop-in live-committing numeric TextField for optional `Double?` bindings on macOS.
struct LiveOptionalDoubleTextField: View {
    var prompt: String
    @Binding var value: Double?
    @State private var text: String
    @FocusState private var isFocused: Bool

    init(_ prompt: String, value: Binding<Double?>) {
        self.prompt = prompt
        self._value = value
        self._text = State(initialValue: NumericInput.format(value.wrappedValue))
    }

    var body: some View {
        TextField(prompt, text: $text)
            .focused($isFocused)
            .onChange(of: text) { _, newValue in
                let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
                if trimmed.isEmpty {
                    value = nil
                } else if let parsed = NumericInput.parseDouble(trimmed) {
                    if value == nil || abs((value ?? 0) - parsed) > 1e-12 { value = parsed }
                }
            }
            .onChange(of: value) { _, newVal in
                guard !isFocused else { return }
                let formatted = NumericInput.format(newVal)
                if text != formatted {
                    text = formatted
                }
            }
            .onChange(of: isFocused) { _, focused in
                if !focused {
                    text = NumericInput.format(value)
                }
            }
    }
}

/// Native AppKit NSAlert confirmation helper.
enum ConfirmDialog {
    @MainActor
    static var testHandler: ((_ title: String, _ confirmTitle: String, _ destructive: Bool) -> Bool)?

    @MainActor
    static func confirm(
        title: String,
        message: String,
        confirmTitle: String,
        cancelTitle: String = "Cancel",
        destructive: Bool = false
    ) -> Bool {
        if let testHandler {
            return testHandler(title, confirmTitle, destructive)
        }
        let alert = NSAlert()
        alert.alertStyle = destructive ? .critical : .warning
        alert.messageText = L10n.text(title)
        alert.informativeText = L10n.text(message)
        let okButton = alert.addButton(withTitle: L10n.text(confirmTitle))
        if destructive { okButton.hasDestructiveAction = true }
        alert.addButton(withTitle: L10n.text(cancelTitle))
        return alert.runModal() == .alertFirstButtonReturn
    }
}

enum UIControlProbe {
    @MainActor static var isTracking = false
    @MainActor static var renderedEdgeButtons = 0
    @MainActor static var renderedDestructiveButtons = 0
    @MainActor static var renderedSidebarButtons = 0
    @MainActor static var renderedSegmentedTabItems = 0
    @MainActor static var renderedChipButtons = 0

    @MainActor static func reset() {
        renderedEdgeButtons = 0
        renderedDestructiveButtons = 0
        renderedSidebarButtons = 0
        renderedSegmentedTabItems = 0
        renderedChipButtons = 0
    }

    @MainActor static var totalControls: Int {
        renderedEdgeButtons + renderedSidebarButtons + renderedSegmentedTabItems + renderedChipButtons
    }
}

enum Format {
    private static let trShortMonths = ["", "Oca", "Şub", "Mar", "Nis", "May", "Haz", "Tem", "Ağu", "Eyl", "Eki", "Kas", "Ara"]
    private static let trWideMonths = ["", "Ocak", "Şubat", "Mart", "Nisan", "Mayıs", "Haziran", "Temmuz", "Ağustos", "Eylül", "Ekim", "Kasım", "Aralık"]
    private static let enShortMonths = ["", "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
    private static let enWideMonths = ["", "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]

    /// Zero-ICU stack-allocated decimal formatter (15–30x faster than `FormatStyle` on Apple Silicon).
    /// Respects active TR (`1.234,56`) vs EN (`1,234.56`) formatting conventions.
    @inline(__always)
    private static func formatDecimalFast(_ value: Double, digits: Int, prefix: StaticString? = nil, isEnglish: Bool) -> String? {
        guard value.isFinite, digits >= 0, digits <= 4 else { return nil }
        let absVal = abs(value)
        guard absVal < 1e13 else { return nil }
        let scaleInt: Int64
        switch digits {
        case 0: scaleInt = 1
        case 1: scaleInt = 10
        case 2: scaleInt = 100
        case 3: scaleInt = 1_000
        default: scaleInt = 10_000
        }
        let rounded = Int64((absVal * Double(scaleInt)).rounded(.toNearestOrEven))
        let isNeg = value < 0 && rounded > 0
        let whole = rounded / scaleInt
        let frac = rounded % scaleInt
        let decSep: UInt8 = isEnglish ? 46 : 44   // '.' vs ','
        let grpSep: UInt8 = isEnglish ? 44 : 46   // ',' vs '.'

        return withUnsafeTemporaryAllocation(of: UInt8.self, capacity: 40) { buf in
            var idx = 40
            if digits > 0 {
                var f = frac
                for _ in 0..<digits {
                    idx -= 1
                    buf[idx] = UInt8(48 &+ Int(f % 10))
                    f /= 10
                }
                idx -= 1
                buf[idx] = decSep
            }
            var w = whole
            var groupCount = 0
            repeat {
                if groupCount == 3 {
                    idx -= 1
                    buf[idx] = grpSep
                    groupCount = 0
                }
                idx -= 1
                buf[idx] = UInt8(48 &+ Int(w % 10))
                w /= 10
                groupCount += 1
            } while w > 0
            if let prefix {
                let pCount = prefix.utf8CodeUnitCount
                prefix.withUTF8Buffer { pBuf in
                    for p in stride(from: pCount - 1, through: 0, by: -1) {
                        idx -= 1
                        buf[idx] = pBuf[p]
                    }
                }
            }
            if isNeg {
                idx -= 1
                buf[idx] = 45 // '-'
            }
            guard let base = buf.baseAddress else { return nil }
            return String(decoding: UnsafeBufferPointer(start: base.advanced(by: idx), count: 40 - idx), as: UTF8.self)
        }
    }

    static func money(_ value: Double, currency: String = "USD") -> String {
        let symbol: StaticString?
        switch currency {
        case "USD": symbol = "$"
        case "EUR": symbol = "€"
        case "TRY": symbol = "₺"
        case "GBP": symbol = "£"
        default: symbol = nil
        }
        if let symbol, let fast = formatDecimalFast(value, digits: 2, prefix: symbol, isEnglish: L10n.isEnglish) {
            return fast
        }
        return value.formatted(.currency(code: currency).locale(L10n.activeLocale).precision(.fractionLength(2)))
    }

    static func number(_ value: Double, digits: Int = 2) -> String {
        if let fast = formatDecimalFast(value, digits: digits, isEnglish: L10n.isEnglish) {
            return fast
        }
        return value.formatted(.number.locale(L10n.activeLocale).precision(.fractionLength(digits)))
    }

    static func r(_ value: Double?) -> String { value.map { ($0 > 0 ? "+" : "") + number($0) + "R" } ?? "—" }
    static func percent(_ value: Double) -> String { number(value, digits: 1) + "%" }
    static func factor(_ p: Performance) -> String { p.profitFactor.map { number($0) } ?? (p.grossProfit > 0 ? "∞" : "—") }

    static func date(_ date: Date, calendar: Calendar, time: Bool = false) -> String {
        if calendar.identifier == .gregorian {
            let comps = calendar.dateComponents(time ? [.year, .month, .day, .hour, .minute] : [.year, .month, .day], from: date)
            if let y = comps.year, let m = comps.month, let d = comps.day, (1...12).contains(m) {
                let monthName = L10n.isEnglish ? enShortMonths[m] : trShortMonths[m]
                if time, let h = comps.hour, let min = comps.minute {
                    let mm = min < 10 ? "0\(min)" : "\(min)"
                    return L10n.isEnglish ? "\(monthName) \(d), \(y) \(h):\(mm)" : "\(d) \(monthName) \(y) \(h):\(mm)"
                }
                return L10n.isEnglish ? "\(monthName) \(d), \(y)" : "\(d) \(monthName) \(y)"
            }
        }
        var style = Date.FormatStyle(date: .abbreviated, time: time ? .shortened : .omitted)
        style.locale = L10n.activeLocale
        style.timeZone = calendar.timeZone
        style.calendar = calendar
        return date.formatted(style)
    }

    static func month(_ date: Date, calendar: Calendar) -> String {
        if calendar.identifier == .gregorian {
            let comps = calendar.dateComponents([.year, .month], from: date)
            if let y = comps.year, let m = comps.month, (1...12).contains(m) {
                let monthName = L10n.isEnglish ? enWideMonths[m] : trWideMonths[m]
                return "\(monthName) \(y)"
            }
        }
        var style = Date.FormatStyle().month(.wide).year()
        style.locale = L10n.activeLocale
        style.timeZone = calendar.timeZone
        style.calendar = calendar
        return date.formatted(style)
    }
}

private struct EdgeAnimationsKey: EnvironmentKey {
    static let defaultValue = true
}
private struct PresentRootSheetKey: EnvironmentKey {
    static let defaultValue: ((RootSheet) -> Void)? = nil
}
extension EnvironmentValues {
    var edgeAnimationsEnabled: Bool {
        get { self[EdgeAnimationsKey.self] }
        set { self[EdgeAnimationsKey.self] = newValue }
    }
    var presentRootSheet: ((RootSheet) -> Void)? {
        get { self[PresentRootSheetKey.self] }
        set { self[PresentRootSheetKey.self] = newValue }
    }
}

/// Journivex 7.0 — Native Apple Typography Hierarchy (Section 6 Specification).
/// Standard San Francisco system fonts; `monospacedDigit()` reserved for tabular numerical alignment.
enum EdgeType {
    static let pageTitle = Font.system(size: 26, weight: .semibold)
    static let sectionTitle = Font.system(size: 16, weight: .semibold)
    static let section = Font.system(size: 15, weight: .semibold)
    static let body = Font.system(size: 13.5, weight: .regular)
    static let table = Font.system(size: 12.5, weight: .regular)
    static let label = Font.system(size: 12, weight: .medium)
    static let caption = Font.system(size: 11.5, weight: .regular)
    static let axis = Font.system(size: 11, weight: .regular)
    static let eyebrow = Font.system(size: 11.5, weight: .medium)
    static let kpiHero = Font.system(size: 26, weight: .semibold)
    static let kpiCompact = Font.system(size: 20, weight: .semibold)
    static let mono = Font.system(size: 12, weight: .medium, design: .monospaced)
}

/// Restrained native macOS button style: crisp geometry, zero neon glow, zero scale bounce.
struct EdgeButtonStyle: ButtonStyle {
    var prominent = true
    var compact = false
    func makeBody(configuration: Configuration) -> some View {
        EdgeButtonBody(configuration: configuration, prominent: prominent, compact: compact)
    }
    private struct EdgeButtonBody: View {
        let configuration: ButtonStyleConfiguration
        let prominent: Bool
        let compact: Bool
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.isFocused) private var isFocused
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @Environment(\.colorSchemeContrast) private var contrast
        @Environment(\.edgeAnimationsEnabled) private var animationsEnabled
        @State private var hovered = false

        private var isDestructive: Bool { configuration.role == .destructive }

        private var fill: Color {
            if !isEnabled { return Palette.raised.opacity(0.5) }
            if isDestructive {
                if prominent { return Palette.negative.opacity(configuration.isPressed ? 0.85 : hovered ? 0.94 : 1.0) }
                return hovered ? Palette.negative.opacity(0.12) : Palette.raised
            }
            if prominent {
                return configuration.isPressed ? Palette.primaryButton.opacity(0.84) : hovered ? Palette.primaryButtonHover : Palette.primaryButton
            }
            return configuration.isPressed ? Palette.selectedFill : hovered ? Palette.hoverFill : Palette.raised
        }

        private var foreground: Color {
            if !isEnabled { return Palette.muted.opacity(0.6) }
            if isDestructive { return prominent ? Color.white : Palette.negative }
            return prominent ? Palette.primaryButtonInk : Palette.ink
        }

        private var stroke: Color {
            if isFocused { return Palette.focusRing }
            if isDestructive { return Palette.negative.opacity(hovered ? 0.5 : 0.28) }
            if prominent { return Color.clear }
            return Palette.line.opacity(contrast == .increased ? 1.0 : hovered ? 1.0 : 0.85)
        }

        var body: some View {
            let _ = {
                if UIControlProbe.isTracking {
                    UIControlProbe.renderedEdgeButtons += 1
                    if isDestructive { UIControlProbe.renderedDestructiveButtons += 1 }
                }
            }()
            let corner: CGFloat = compact ? 6 : 8
            configuration.label
                .font(.system(size: compact ? 12 : 12.5, weight: .medium))
                .padding(.horizontal, compact ? 10 : 14)
                .padding(.vertical, compact ? 5 : 7)
                .frame(minHeight: compact ? 26 : 32)
                .foregroundStyle(foreground)
                .background(RoundedRectangle(cornerRadius: corner, style: .continuous).fill(fill))
                .overlay(
                    RoundedRectangle(cornerRadius: corner, style: .continuous)
                        .strokeBorder(stroke, lineWidth: isFocused ? 2 : 1)
                )
                .contentShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
                .onHover { hovered = $0 }
                .animation(animationsEnabled && !reduceMotion ? .easeOut(duration: 0.1) : nil, value: hovered)
        }
    }
}

/// Neutral sidebar selection button style matching macOS Linear / Finder sidebar discipline.
struct NavigationButtonStyle: ButtonStyle {
    var selected = false
    func makeBody(configuration: Configuration) -> some View {
        NavigationButtonBody(configuration: configuration, selected: selected)
    }
    private struct NavigationButtonBody: View {
        let configuration: ButtonStyleConfiguration
        let selected: Bool
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.isFocused) private var isFocused
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @Environment(\.edgeAnimationsEnabled) private var animationsEnabled
        @State private var hovered = false

        var body: some View {
            let _ = { if UIControlProbe.isTracking { UIControlProbe.renderedSidebarButtons += 1 } }()
            configuration.label
                .foregroundStyle(selected ? Palette.ink : Palette.muted)
                .background(
                    selected ? Palette.selectedFill : hovered ? Palette.hoverFill : Color.clear,
                    in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(isFocused ? Palette.focusRing : Color.clear, lineWidth: 1.5)
                )
                .opacity(isEnabled ? (configuration.isPressed ? 0.78 : 1) : 0.45)
                .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                .onHover { hovered = $0 }
                .animation(animationsEnabled && !reduceMotion ? .easeOut(duration: 0.1) : nil, value: hovered)
        }
    }
}

/// Clean native macOS text input style with hairline border and calm focus ring.
struct EdgeTextFieldStyle: TextFieldStyle {
    var compact = false
    func _body(configuration: TextField<_Label>) -> some View {
        EdgeTextInput(compact: compact) { configuration.textFieldStyle(.plain) }
    }
    private struct EdgeTextInput<Content: View>: View {
        var compact: Bool
        @ViewBuilder var content: Content
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @Environment(\.edgeAnimationsEnabled) private var animationsEnabled
        @FocusState private var focused: Bool
        @State private var hovered = false

        var body: some View {
            content
                .font(.system(size: compact ? 12.5 : 13))
                .foregroundStyle(isEnabled ? Palette.ink : Palette.muted)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, compact ? 9 : 11)
                .padding(.vertical, compact ? 5 : 7)
                .frame(minHeight: compact ? 28 : 34)
                .focused($focused)
                .background(Palette.field.opacity(isEnabled ? 1 : 0.5), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(focused ? Palette.focusRing : hovered && isEnabled ? Palette.muted.opacity(0.45) : Palette.line, lineWidth: focused ? 1.5 : 1)
                )
                .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                .onHover { hovered = $0 }
                .animation(animationsEnabled && !reduceMotion ? .easeOut(duration: 0.1) : nil, value: focused)
        }
    }
}

private struct EdgeEditorSurface: ViewModifier {
    @Environment(\.isEnabled) private var isEnabled
    @FocusState private var focused: Bool
    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .font(EdgeType.body)
            .padding(9)
            .focused($focused)
            .background(Palette.field.opacity(isEnabled ? 1 : 0.5), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(focused ? Palette.focusRing : Palette.line, lineWidth: focused ? 1.5 : 1)
            )
    }
}

private struct EdgeSegmentStyle: ButtonStyle {
    let selected: Bool
    func makeBody(configuration: Configuration) -> some View {
        SegmentBody(configuration: configuration, selected: selected)
    }
    private struct SegmentBody: View {
        let configuration: ButtonStyleConfiguration
        let selected: Bool
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.isFocused) private var isFocused
        @State private var hovered = false
        var body: some View {
            let _ = { if UIControlProbe.isTracking { UIControlProbe.renderedChipButtons += 1 } }()
            configuration.label
                .foregroundStyle(selected ? Palette.ink : Palette.muted)
                .background(
                    selected ? Palette.selectedFill : hovered ? Palette.hoverFill : Color.clear,
                    in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(isFocused ? Palette.focusRing : selected ? Palette.line : Palette.lineSubtle, lineWidth: isFocused ? 1.5 : 1)
                )
                .opacity(isEnabled ? (configuration.isPressed ? 0.78 : 1) : 0.45)
                .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .onHover { hovered = $0 }
        }
    }
}

/// Crisp native-feeling macOS segmented control.
struct SegmentedTabs<Value: Hashable>: View {
    let options: [Value]
    @Binding var selection: Value
    var title: (Value) -> String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let _ = { if UIControlProbe.isTracking { UIControlProbe.renderedSegmentedTabItems += options.count } }()
        HStack(spacing: 2) {
            ForEach(options, id: \.self) { value in
                let isSelected = selection == value
                Button {
                    selection = value
                } label: {
                    Text(L10n.text(title(value)))
                        .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? Palette.ink : Palette.muted)
                        .padding(.horizontal, 11)
                        .frame(minHeight: 26)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(Palette.raised)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .strokeBorder(Palette.line, lineWidth: 1)
                                    )
                            }
                        }
                        .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            }
        }
        .padding(3)
        .background(Palette.panel, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(Palette.line, lineWidth: 1)
        )
        .animation(!reduceMotion ? .easeOut(duration: 0.14) : nil, value: selection)
    }
}

/// Understated flat surface container with hairline border and clean typographic header.
/// Eliminates nested glowing borders, gradient overlays, specular lines, and drop shadow clutter.
struct Panel<Content: View>: View {
    var title: String? = nil
    var subtitle: String? = nil
    var accent: Color? = nil
    @ViewBuilder var content: Content
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let title {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        panelTitle(title)
                        Spacer(minLength: 8)
                        if let subtitle {
                            panelSubtitle(subtitle).multilineTextAlignment(.trailing)
                        }
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        panelTitle(title)
                        if let subtitle { panelSubtitle(subtitle) }
                    }
                }
                .padding(.bottom, 10)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(Palette.lineSubtle).frame(height: 1)
                }
            }
            content
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.panel, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Palette.line.opacity(contrast == .increased ? 1 : 0.9), lineWidth: 1)
        )
    }

    private func panelTitle(_ title: String) -> some View {
        Text(L10n.text(title))
            .font(EdgeType.sectionTitle)
            .foregroundStyle(Palette.ink)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    private func panelSubtitle(_ subtitle: String) -> some View {
        Text(L10n.text(subtitle))
            .font(EdgeType.caption)
            .foregroundStyle(Palette.muted)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Restrained inline status tag — soft tint, subtle border, readable 11pt text (no neon capsules).
struct Badge: View {
    var text: String
    var color: Color = Palette.muted
    var body: some View {
        Text(L10n.text(text))
            .font(.system(size: 11, weight: .medium))
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .foregroundStyle(color)
            .background(color.opacity(0.11), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: true)
    }
}

/// Clean flat metric block for grid layouts — no radial glows, no colored icon boxes, no lift bounce.
struct MetricCard: View {
    var title: String, value: String, footnote: String = ""
    var color: Color = Palette.ink
    @ScaledMetric(relativeTo: .title2) private var valueSize = 24

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L10n.text(title))
                .font(EdgeType.label)
                .foregroundStyle(Palette.muted)
                .lineLimit(1)
            Text(verbatim: value)
                .font(.system(size: valueSize, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
            if !footnote.isEmpty {
                Text(L10n.text(footnote))
                    .font(EdgeType.caption)
                    .foregroundStyle(Palette.muted)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Palette.panel, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Palette.line, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
    }
}

/// Clean Apple-native page header (no neon glowing bars, no uppercase monospace technical eyebrows).
struct PageHeader: View {
    var eyebrow: String = ""
    var title: String
    var subtitle: String = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(L10n.text(title))
                .font(EdgeType.pageTitle)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if !subtitle.isEmpty {
                Text(L10n.text(subtitle))
                    .font(EdgeType.body)
                    .foregroundStyle(Palette.muted)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// Calm, refined empty state without glowing radial halos.
struct EmptyJournal: View {
    var title = "Your edge starts with one trade."
    var subtitle = "Log the setup, record the process, and let your own data tell the story."
    var actionTitle = "New trade"
    var action: (() -> Void)? = nil
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "chart.xyaxis.line")
                .font(.system(size: 28, weight: .regular))
                .foregroundStyle(Palette.muted)
                .frame(width: 52, height: 52)
                .background(Palette.raised, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Palette.line, lineWidth: 1))
                .accessibilityHidden(true)
            Text(L10n.text(title))
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Palette.ink)
            Text(L10n.text(subtitle))
                .font(EdgeType.body)
                .foregroundStyle(Palette.muted)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
            if let action {
                Button(action: action) {
                    Label(L10n.text(actionTitle), systemImage: "plus")
                }
                .buttonStyle(EdgeButtonStyle())
                .padding(.top, 4)
            }
        }
        .padding(.horizontal, 32)
        .padding(.vertical, 44)
        .frame(maxWidth: .infinity)
    }
}

struct ChipSelection: View {
    let options: [String]
    @Binding var selection: [String]
    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 148), alignment: .leading)], alignment: .leading, spacing: 8) {
            ForEach(Array(Set(options)).sorted(), id: \.self) { option in
                let isSelected = selection.contains(option)
                Button {
                    if isSelected { selection.removeAll { $0 == option } }
                    else { selection.append(option) }
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: isSelected ? "checkmark.square.fill" : "square")
                            .font(.system(size: 13))
                            .foregroundStyle(isSelected ? Palette.ink : Palette.muted)
                        Text(L10n.text(option))
                            .font(.system(size: 12))
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .frame(minHeight: 32)
                }
                .buttonStyle(EdgeSegmentStyle(selected: isSelected))
                .accessibilityLabel(L10n.text(option))
                .accessibilityValue(isSelected ? L10n.tr("Seçili", en: "Selected") : L10n.tr("Seçili değil", en: "Not selected"))
                .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            }
        }
    }
}

struct ScoreSlider: View {
    var title: String
    @Binding var value: Double
    var lower = 0.0
    var body: some View {
        HStack(spacing: 12) {
            Text(L10n.text(title))
                .font(EdgeType.label)
                .foregroundStyle(Palette.ink)
                .frame(width: 145, alignment: .leading)
            Slider(value: $value, in: lower...10, step: 1)
                .tint(Palette.info)
                .accessibilityLabel(L10n.text(title))
                .accessibilityValue("\(Int(value)) / 10")
            Text(Int(value).description)
                .font(.system(size: 12, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(Palette.ink)
                .frame(width: 32, height: 26)
                .background(Palette.field, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(Palette.line, lineWidth: 1))
                .accessibilityHidden(true)
        }
    }
}

struct SidebarRowHoverStyle: ButtonStyle {
    var selected = false
    func makeBody(configuration: Configuration) -> some View {
        BodyView(configuration: configuration, selected: selected)
    }
    private struct BodyView: View {
        let configuration: ButtonStyleConfiguration
        let selected: Bool
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @Environment(\.edgeAnimationsEnabled) private var animationsEnabled
        @State private var hovered = false
        var body: some View {
            let _ = { if UIControlProbe.isTracking { UIControlProbe.renderedSidebarButtons += 1 } }()
            configuration.label
                .background(selected ? Palette.selectedFill : hovered ? Palette.hoverFill : .clear, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                .opacity(configuration.isPressed ? 0.8 : 1.0)
                .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                .onHover { hovered = $0 }
                .animation(animationsEnabled && !reduceMotion ? .easeOut(duration: 0.1) : nil, value: hovered)
        }
    }
}

/// Crisp static status dot — zero glow rings, zero shadows, zero CPU usage.
struct LivePulseDot: View {
    var color: Color
    var size: CGFloat = 6

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// Minimalist, precision process-score gauge — crisp circular track, solid semantic stroke, zero comet glow.
struct ExecutionScoreRing: View {
    var score: Double
    var size: CGFloat = 108
    var lineWidth: CGFloat = 7

    private var clamped: Double { min(1, max(0, score / 100)) }
    private var ringColor: Color { score >= 75 ? Palette.positive : score >= 50 ? Palette.info : Palette.warning }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Palette.line, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: clamped)
                .stroke(ringColor, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 1) {
                Text(Format.number(score, digits: 0))
                    .font(.system(size: 28, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(Palette.ink)
                Text("/ 100")
                    .font(EdgeType.caption)
                    .monospacedDigit()
                    .foregroundStyle(Palette.muted)
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L10n.tr("Süreç puanı \(Format.number(score, digits: 0)) / 100", en: "Process score \(Format.number(score, digits: 0)) / 100"))
    }
}

private struct EdgeEntranceModifier: ViewModifier {
    let delay: Double
    func body(content: Content) -> some View {
        content
    }
}

private struct InteractiveCardModifier: ViewModifier {
    var accent: Color
    var cornerRadius: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.edgeAnimationsEnabled) private var animationsEnabled
    @State private var hovering = false

    func body(content: Content) -> some View {
        content
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(hovering ? Palette.muted.opacity(0.45) : Color.clear, lineWidth: 1)
            )
            .onHover { hovering = $0 }
            .animation(animationsEnabled && !reduceMotion ? .easeOut(duration: 0.1) : nil, value: hovering)
    }
}

extension View {
    func edgeEditorSurface() -> some View { modifier(EdgeEditorSurface()) }
    func edgeEntrance(delay: Double = 0) -> some View { modifier(EdgeEntranceModifier(delay: delay)) }
    func edgeInteractiveCard(accent: Color = Palette.line, cornerRadius: CGFloat = 10) -> some View {
        modifier(InteractiveCardModifier(accent: accent, cornerRadius: cornerRadius))
    }
    func pagePadding() -> some View {
        self.padding(.horizontal, 28)
            .padding(.vertical, 22)
            .frame(maxWidth: 1520)
            .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}
