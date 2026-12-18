// swift-tools-version: 5.9
import PackageDescription
let package = Package(
    name: "LogvernaCore",
    platforms: [.macOS(.v14)],
    products: [.library(name: "LogvernaCore", targets: ["LogvernaCore"])],
    targets: [
        .target(
            name: "LogvernaCore",
            path: "Logverna",
            exclude: [
                "Views",
                "ViewModels",
                "Services",
                "Components",
                "Charts",
                "Extensions",
                "Resources",
                "LogvernaApp.swift",
                "Models/PersistenceModels.swift",
                "Models/JournalSchema.swift",
                "Models/WorkspaceState.swift",
                "Utilities/WorkstationAnalytics.swift",
                "Utilities/HistoricalAnalyticsEngine.swift",
                "Utilities/JournalInsightsEngine.swift",
                "Utilities/ProcessTrackerEngine.swift",
                "Utilities/ImageCache.swift",
                "Utilities/SandboxFileAccess.swift"
            ],
            sources: [
                "Models/TradeRecord.swift",
                "Models/TraderProfile.swift",
                "Utilities/AnalyticsEngine.swift",
                "Utilities/AppAttribution.swift",
                "Utilities/TradeSearch.swift",
                "Utilities/CSVCodec.swift",
                "Utilities/Localization.swift"
            ]
        ),
        .testTarget(
            name: "LogvernaCoreTests",
            dependencies: ["LogvernaCore"],
            path: "Tests",
            exclude: [
                "PersistenceTests.swift",
                "WorkstationTests.swift",
                "ReleaseCertificationTests.swift"
            ]
        )
    ]
)
