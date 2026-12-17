// swift-tools-version: 5.9
import PackageDescription
let package = Package(
    name: "LiquidityEdgeCore",
    platforms: [.macOS(.v14)],
    products: [.library(name: "LiquidityEdgeCore", targets: ["LiquidityEdgeCore"])],
    targets: [
        .target(
            name: "LiquidityEdgeCore",
            path: "LiquidityEdge",
            exclude: [
                "Views",
                "ViewModels",
                "Services",
                "Components",
                "Charts",
                "Extensions",
                "Resources",
                "LiquidityEdgeApp.swift",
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
            name: "LiquidityEdgeCoreTests",
            dependencies: ["LiquidityEdgeCore"],
            path: "Tests",
            exclude: [
                "PersistenceTests.swift",
                "WorkstationTests.swift",
                "ReleaseCertificationTests.swift"
            ]
        )
    ]
)
