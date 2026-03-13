import XCTest
import CoreGraphics
@testable import Pulse_Remote

final class CursorInputEngineTests: XCTestCase {
    func testMovingThenTapDoesNotClick() {
        var engine = CursorInputEngine()
        _ = engine.beginTouch(at: 0.0)

        _ = engine.updateMovement(
            rawDelta: CGPoint(x: 16, y: 0),
            transformedDelta: CGPoint(x: 16, y: 0),
            timestamp: 0.01
        )

        let tapOutputs = engine.registerTap(at: 0.02)
        XCTAssertFalse(tapOutputs.contains(.click))
    }

    func testStableThenTapClicks() {
        var engine = CursorInputEngine()
        _ = engine.beginTouch(at: 0.0)

        let tapOutputs = engine.registerTap(at: 0.14)
        XCTAssertTrue(tapOutputs.contains(.click))
    }

    func testLongPressScrubModeSendsDirectionalSeekSteps() {
        var engine = CursorInputEngine()
        _ = engine.beginTouch(at: 0.0)

        let beginOutputs = engine.beginScrub(at: 0.32)
        XCTAssertTrue(beginOutputs.contains(.scrubModeChanged(true)))

        let rightOutputs = engine.updateMovement(
            rawDelta: CGPoint(x: 64, y: 1),
            transformedDelta: CGPoint(x: 64, y: 1),
            timestamp: 0.50
        )
        XCTAssertTrue(rightOutputs.contains { output in
            if case .scrubStep(.right) = output { return true }
            return false
        })
        XCTAssertFalse(rightOutputs.contains { output in
            if case .pointerMove = output { return true }
            return false
        })

        let leftOutputs = engine.updateMovement(
            rawDelta: CGPoint(x: -64, y: 0),
            transformedDelta: CGPoint(x: -64, y: 0),
            timestamp: 0.68
        )
        XCTAssertTrue(leftOutputs.contains { output in
            if case .scrubStep(.left) = output { return true }
            return false
        })

        let endOutputs = engine.endScrub()
        XCTAssertTrue(endOutputs.contains(.scrubModeChanged(false)))
    }

    func testScrubDoesNotActivateAfterMeaningfulMovement() {
        var engine = CursorInputEngine()
        _ = engine.beginTouch(at: 0.0)

        _ = engine.updateMovement(
            rawDelta: CGPoint(x: 12, y: 0),
            transformedDelta: CGPoint(x: 12, y: 0),
            timestamp: 0.05
        )

        let outputs = engine.beginScrub(at: 0.32)
        XCTAssertFalse(outputs.contains(.scrubModeChanged(true)))
        XCTAssertNotEqual(engine.state, .scrubbing)
    }

    func testScrubCanActivateAfterMostlyStationaryHold() {
        var engine = CursorInputEngine()
        _ = engine.beginTouch(at: 0.0)

        engine.recordTouchDrift(delta: CGPoint(x: 2, y: 1), timestamp: 0.06)
        let outputs = engine.beginScrub(at: 0.32)

        XCTAssertTrue(outputs.contains(.scrubModeChanged(true)))
        XCTAssertEqual(engine.state, .scrubbing)
    }

    func testClickDoesNotEmitPointerResetOrWarp() {
        var engine = CursorInputEngine()
        _ = engine.beginTouch(at: 0.0)

        let outputs = engine.registerTap(at: 0.16)
        XCTAssertEqual(outputs, [.click])
    }

    func testPanEndDoesNotAutoClick() {
        var engine = CursorInputEngine()
        _ = engine.beginTouch(at: 0.0)

        _ = engine.updateMovement(
            rawDelta: CGPoint(x: 22, y: 0),
            transformedDelta: CGPoint(x: 22, y: 0),
            timestamp: 0.02
        )

        let outputs = engine.endTouch(at: 0.06)
        XCTAssertFalse(outputs.contains(.click))
    }

    func testTapSuppressedDuringScrubTouchAndRestoredOnNextTouch() {
        var engine = CursorInputEngine()
        _ = engine.beginTouch(at: 0.0)
        _ = engine.beginScrub(at: 0.30)

        let sameTouchTap = engine.registerTap(at: 0.33)
        XCTAssertFalse(sameTouchTap.contains(.click))

        _ = engine.endTouch(at: 0.40)

        _ = engine.beginTouch(at: 1.0)
        let nextTouchTap = engine.registerTap(at: 1.16)
        XCTAssertTrue(nextTouchTap.contains(.click))
    }

    func testTouchDriftBeforePanSuppressesTapClick() {
        var engine = CursorInputEngine()
        _ = engine.beginTouch(at: 0.0)

        engine.recordTouchDrift(delta: CGPoint(x: 7, y: 0.8), timestamp: 0.03)
        let tapOutputs = engine.registerTap(at: 0.05)

        XCTAssertFalse(tapOutputs.contains(.click))
    }

    func testPlaybackLikelyActiveRequiresDwellForTapClick() {
        var engine = CursorInputEngine()
        engine.smartPlaybackControlEnabled = true
        engine.playbackLikelyActive = true

        _ = engine.beginTouch(at: 0.0)
        let quickTap = engine.registerTap(at: 0.04)
        XCTAssertFalse(quickTap.contains(.click))

        _ = engine.beginTouch(at: 1.0)
        let dwellTap = engine.registerTap(at: 1.16)
        XCTAssertTrue(dwellTap.contains(.click))
    }
}
