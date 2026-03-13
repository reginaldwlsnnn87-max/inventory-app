import XCTest
import CoreGraphics
@testable import Pulse_Remote

final class TrackpadScrollEngineTests: XCTestCase {
    func testVerticalMovementLocksVerticalAxisAndEmitsDown() {
        var engine = TrackpadScrollEngine()
        engine.beginGesture()

        let result = engine.update(
            delta: CGPoint(x: 2, y: 34),
            velocity: CGPoint(x: 40, y: 420)
        )

        XCTAssertEqual(engine.lockedAxis, .vertical)
        XCTAssertEqual(result.lockedAxis, .vertical)
        XCTAssertEqual(result.axisJustLocked, .vertical)
        XCTAssertEqual(result.commands, [.down])
    }

    func testHorizontalMovementLocksHorizontalAxisAndEmitsLeft() {
        var engine = TrackpadScrollEngine()
        engine.beginGesture()

        let result = engine.update(
            delta: CGPoint(x: -34, y: 4),
            velocity: CGPoint(x: -460, y: 60)
        )

        XCTAssertEqual(engine.lockedAxis, .horizontal)
        XCTAssertEqual(result.lockedAxis, .horizontal)
        XCTAssertEqual(result.axisJustLocked, .horizontal)
        XCTAssertEqual(result.commands, [.left])
    }

    func testAmbiguousDiagonalMovementDoesNotLockAxisEarly() {
        var engine = TrackpadScrollEngine()
        engine.beginGesture()

        let result = engine.update(
            delta: CGPoint(x: 14, y: 13),
            velocity: CGPoint(x: 160, y: 150)
        )

        XCTAssertNil(engine.lockedAxis)
        XCTAssertNil(result.lockedAxis)
        XCTAssertNil(result.axisJustLocked)
        XCTAssertTrue(result.commands.isEmpty)
    }

    func testFastFlickCreatesMomentumCommands() {
        var engine = TrackpadScrollEngine()
        engine.beginGesture()
        _ = engine.update(
            delta: CGPoint(x: 0, y: 22),
            velocity: CGPoint(x: 0, y: 700)
        )

        let result = engine.endGesture(
            velocity: CGPoint(x: 0, y: 1600)
        )

        XCTAssertEqual(result.immediateCommands, [])
        XCTAssertFalse(result.momentumCommands.isEmpty)
        XCTAssertTrue(result.momentumCommands.allSatisfy { $0.command == .down })
    }

    func testSlowEndDoesNotCreateMomentum() {
        var engine = TrackpadScrollEngine()
        engine.beginGesture()
        _ = engine.update(
            delta: CGPoint(x: 0, y: 18),
            velocity: CGPoint(x: 0, y: 220)
        )

        let result = engine.endGesture(
            velocity: CGPoint(x: 0, y: 320)
        )

        XCTAssertTrue(result.momentumCommands.isEmpty)
    }

    func testPlaybackSurfaceRequiresMoreIntentThanGuideSurface() {
        var playback = TrackpadScrollEngine(configuration: TrackpadScrollSurfaceKind.playback.scrollConfiguration)
        var guide = TrackpadScrollEngine(configuration: TrackpadScrollSurfaceKind.guide.scrollConfiguration)
        playback.beginGesture()
        guide.beginGesture()

        let playbackResult = playback.update(
            delta: CGPoint(x: 6, y: 12),
            velocity: CGPoint(x: 80, y: 220)
        )
        let guideResult = guide.update(
            delta: CGPoint(x: 6, y: 12),
            velocity: CGPoint(x: 80, y: 220)
        )

        XCTAssertNil(playbackResult.lockedAxis)
        XCTAssertEqual(guideResult.lockedAxis, .vertical)
    }

    func testGuideSurfaceAllowsMoreMomentumThanPlaybackForSameFlick() {
        var playback = TrackpadScrollEngine(configuration: TrackpadScrollSurfaceKind.playback.scrollConfiguration)
        var guide = TrackpadScrollEngine(configuration: TrackpadScrollSurfaceKind.guide.scrollConfiguration)
        playback.beginGesture()
        guide.beginGesture()

        _ = playback.update(
            delta: CGPoint(x: 0, y: 22),
            velocity: CGPoint(x: 0, y: 700)
        )
        _ = guide.update(
            delta: CGPoint(x: 0, y: 22),
            velocity: CGPoint(x: 0, y: 700)
        )

        let playbackEnd = playback.endGesture(velocity: CGPoint(x: 0, y: 1_200))
        let guideEnd = guide.endGesture(velocity: CGPoint(x: 0, y: 1_200))

        XCTAssertLessThanOrEqual(playbackEnd.momentumCommands.count, guideEnd.momentumCommands.count)
    }
}
