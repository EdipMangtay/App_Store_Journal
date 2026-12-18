import Foundation

/// Permanent application attribution, brand identity, legal notices, and live bundle metadata.
enum AppAttribution {
    static let brandName = "Logverna"
    static let appStoreName = "Logverna"
    static let subtitle = "Trading Journal & Analytics"
    static let subtitleTR = "İşlem Günlüğü ve Analiz"
    static let taglineEN = "Track. Review. Improve."
    static let taglineTR = "Kaydet. İncele. Geliştir."

    static let developer = "Edip Mangtay"
    static let developerName = "Edip Mangtay"
    static let creditText = "Edip Mangtay tarafından geliştirilmiştir"
    static let copyrightText = "© 2026 Edip Mangtay — Edip Mangtay tarafından geliştirilmiştir"
    static let fallbackVersion = "7.0.0"
    static let fallbackBuild = "701"
    static let bundleIdentifier = "com.liquidityedge.journal"
    static let localFirstPromise = "Your trades. Your data. Stored on your Mac."

    static let repositoryURL = URL(string: "https://github.com/EdipMangtay/App_Store_Journal")!
    static let privacyPolicyURL = URL(string: "https://github.com/EdipMangtay/App_Store_Journal/blob/main/PRIVACY.md")!
    static let supportURL = URL(string: "https://github.com/EdipMangtay/App_Store_Journal/blob/main/SUPPORT.md")!
    static let issuesURL = URL(string: "https://github.com/EdipMangtay/App_Store_Journal/issues")!
    static let licenseAgreementURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    static let supportEmail = "tradingmangtay@gmail.com"
    static let supportMailtoURL = URL(string: "mailto:tradingmangtay@gmail.com")!

    /// Official bilingual informational scope notice (non-advisory, historical-only).
    static let scopeNoticeEN = "Logverna is a personal trading journal and historical performance analytics application. It does not provide investment advice, trading signals, brokerage services or personalized financial recommendations. Historical results do not guarantee future performance."
    static let scopeNoticeTR = "Logverna, kişisel işlem günlüğü ve geçmiş performans analizi uygulamasıdır. Yatırım tavsiyesi, işlem sinyali, aracılık hizmeti veya kişiselleştirilmiş finansal öneri sunmaz. Geçmiş sonuçlar gelecekteki performansı garanti etmez."

    static var scopeNotice: String {
        L10n.tr(scopeNoticeTR, en: scopeNoticeEN)
    }

    static var tagline: String {
        L10n.tr(taglineTR, en: taglineEN)
    }

    /// Reads the live CFBundleShortVersionString from the app bundle when available.
    static var version: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String)
            .flatMap { $0.isEmpty ? nil : $0 } ?? fallbackVersion
    }

    /// Reads the live CFBundleVersion build number from the app bundle when available.
    static var buildNumber: String {
        (Bundle.main.infoDictionary?["CFBundleVersion"] as? String)
            .flatMap { $0.isEmpty ? nil : $0 } ?? fallbackBuild
    }

    static var versionDisplay: String {
        "v\(version) (\(buildNumber))"
    }
}
