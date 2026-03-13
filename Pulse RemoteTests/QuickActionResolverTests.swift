import XCTest
@testable import Pulse_Remote

final class QuickActionResolverTests: XCTestCase {
    func testYouTubeRailActionsStayHiddenWhenOnlyFocusSensitiveActionsExist() async throws {
        try await MainActor.run {
            let resolver = AppQuickActionResolver()
            let context = QuickActionContext(
                isConnected: true,
                nowPlaying: TVNowPlayingState(
                    appName: "YouTube",
                    appID: "youtube.leanback.v4",
                    title: nil,
                    subtitle: nil,
                    source: .app,
                    confidence: .medium
                ),
                actualFamily: .youtube,
                selectedProfile: .auto
            )

            XCTAssertTrue(
                resolver.railActions(context: context).isEmpty,
                "Focus-sensitive strategies should not advertise fallback actions in the premium rail."
            )
        }
    }

    func testGenericContextsDoNotShowQuickActionRail() async throws {
        try await MainActor.run {
            let resolver = AppQuickActionResolver()
            let context = QuickActionContext(
                isConnected: true,
                nowPlaying: TVNowPlayingState(
                    appName: "LG Channels",
                    appID: "com.webos.app.livetv",
                    title: nil,
                    subtitle: nil,
                    source: .app,
                    confidence: .low
                ),
                actualFamily: .generic,
                selectedProfile: .none
            )

            XCTAssertTrue(
                resolver.railActions(context: context).isEmpty,
                "Generic fallback actions belong in secondary controls, not the premium context rail."
            )
        }
    }

    func testYouTubeFocusActionsResolveUnavailableInsteadOfGuessing() async throws {
        try await MainActor.run {
            let resolver = AppQuickActionResolver()
            let context = QuickActionContext(
                isConnected: true,
                nowPlaying: TVNowPlayingState(
                    appName: "YouTube",
                    appID: "youtube.leanback.v4",
                    title: nil,
                    subtitle: nil,
                    source: .app,
                    confidence: .medium
                ),
                actualFamily: .youtube,
                selectedProfile: .auto
            )

            let actions = resolver.panelActions(context: context)
            let like = try XCTUnwrap(actions.first(where: { $0.semanticID == QuickActionSemanticID.youtubeLike }))
            let subscribe = try XCTUnwrap(actions.first(where: { $0.semanticID == QuickActionSemanticID.youtubeSubscribe }))
            let speed = try XCTUnwrap(actions.first(where: { $0.semanticID == QuickActionSemanticID.youtubeSpeed }))

            XCTAssertEqual(actions.count, 4)
            XCTAssertFalse(like.isAvailable)
            if case .disabled = like.auditState {} else {
                XCTFail("Expected disabled audit state for YouTube Like")
            }
            if case .requiresReliableFocus? = subscribe.availability {} else {
                XCTFail("Expected Subscribe to require reliable focus")
            }
            if case .requiresReliableFocus? = speed.availability {} else {
                XCTFail("Expected Speed to require reliable focus")
            }

            let likeResolution = resolver.resolveExecution(for: like, context: context)
            let subscribeResolution = resolver.resolveExecution(for: subscribe, context: context)
            let speedResolution = resolver.resolveExecution(for: speed, context: context)

            assertUnavailable(
                likeResolution,
                expectedReason: "This action isn't reliable without a verified on-screen focus state.",
                expectedStrategyName: "YouTubeQuickActionStrategy"
            )
            assertUnavailable(
                subscribeResolution,
                expectedReason: "This action isn't reliable without a verified on-screen focus state.",
                expectedStrategyName: "YouTubeQuickActionStrategy"
            )
            assertUnavailable(
                speedResolution,
                expectedReason: "This action isn't reliable without a verified on-screen focus state.",
                expectedStrategyName: "YouTubeQuickActionStrategy"
            )
        }
    }

    func testLiveTVGuideRequiresMatchingFamily() async throws {
        try await MainActor.run {
            let resolver = AppQuickActionResolver()
            let liveTVContext = QuickActionContext(
                isConnected: true,
                nowPlaying: nil,
                actualFamily: .liveTV,
                selectedProfile: .auto
            )
            let mismatchedContext = QuickActionContext(
                isConnected: true,
                nowPlaying: TVNowPlayingState(
                    appName: "Netflix",
                    appID: "netflix",
                    title: nil,
                    subtitle: nil,
                    source: .app,
                    confidence: .medium
                ),
                actualFamily: .netflix,
                selectedProfile: .auto
            )

            let guideAction = try XCTUnwrap(
                resolver.panelActions(context: liveTVContext).first(where: { $0.semanticID == QuickActionSemanticID.liveGuide })
            )

            let resolution = resolver.resolveExecution(for: guideAction, context: mismatchedContext)

            assertUnavailable(
                resolution,
                expectedReason: "This action is for Live TV, but Pulse sees Netflix.",
                expectedStrategyName: "LiveTVQuickActionStrategy"
            )
        }
    }

    func testGenericReopenRequiresKnownAppID() async throws {
        await MainActor.run {
            let resolver = AppQuickActionResolver()
            let missingAppContext = QuickActionContext(
                isConnected: true,
                nowPlaying: TVNowPlayingState(
                    appName: "App",
                    appID: nil,
                    title: nil,
                    subtitle: nil,
                    source: .app,
                    confidence: .low
                ),
                actualFamily: .generic,
                selectedProfile: .auto
            )

            let reopenAction = QuickActionDefinition(
                semanticID: .genericReopenApp,
                family: .generic,
                title: "Reopen App",
                iconSystemName: "arrow.clockwise.circle.fill",
                isAccent: true,
                placement: .rail,
                auditState: .safe
            )

            assertUnavailable(
                resolver.resolveExecution(for: reopenAction, context: missingAppContext),
                expectedReason: "Action unavailable right now.",
                expectedStrategyName: "GenericAppQuickActionStrategy"
            )
        }
    }

    private func assertUnavailable(
        _ resolution: QuickActionResolution,
        expectedReason: String,
        expectedStrategyName: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        guard case let .unavailable(reason, strategyName) = resolution else {
            return XCTFail("Expected unavailable resolution, got \(resolution)", file: file, line: line)
        }
        XCTAssertEqual(strategyName, expectedStrategyName, file: file, line: line)
        XCTAssertEqual(reason.userFacingMessage, expectedReason, file: file, line: line)
    }
}
