import XCTest
import CoreGraphics
@testable import Pulse_Remote

final class TrackpadInputPipelineTests: XCTestCase {
    func testPointerMovesAreCoalescedIntoSingleOutput() {
        let outputExpectation = expectation(description: "pointer output")
        outputExpectation.expectedFulfillmentCount = 1

        let pipeline = TrackpadInputPipeline(
            configuration: .init(
                pointerDispatchInterval: 0.05,
                scrubDispatchInterval: 0.05,
                tapDebounceMs: 140,
                tapAfterMoveSuppressionMs: 58,
                moveInputStormThresholdPerSecond: 250,
                moveOutputStormThresholdPerSecond: 95,
                scrubInputStormThresholdPerSecond: 45
            )
        )

        var received: [CGSize] = []
        pipeline.setOutputs(
            pointer: { delta, _ in
                received.append(delta)
                outputExpectation.fulfill()
            },
            tap: nil,
            scrub: nil,
            metrics: nil
        )

        pipeline.enqueuePointerMove(CGSize(width: 3, height: 2), timestamp: 1.00)
        pipeline.enqueuePointerMove(CGSize(width: 2, height: -1), timestamp: 1.01)
        pipeline.enqueuePointerMove(CGSize(width: -1, height: 4), timestamp: 1.02)

        wait(for: [outputExpectation], timeout: 0.30)
        pipeline.invalidate()

        XCTAssertEqual(received.count, 1)
        guard let first = received.first else {
            XCTFail("Expected a coalesced pointer delta")
            return
        }
        XCTAssertEqual(Double(first.width), 4, accuracy: 0.001)
        XCTAssertEqual(Double(first.height), 5, accuracy: 0.001)
    }

    func testTapIsSuppressedImmediatelyAfterMovement() {
        let invertedTap = expectation(description: "tap suppressed")
        invertedTap.isInverted = true

        let pipeline = TrackpadInputPipeline(
            configuration: .init(
                pointerDispatchInterval: 0.02,
                scrubDispatchInterval: 0.05,
                tapDebounceMs: 140,
                tapAfterMoveSuppressionMs: 100,
                moveInputStormThresholdPerSecond: 250,
                moveOutputStormThresholdPerSecond: 95,
                scrubInputStormThresholdPerSecond: 45
            )
        )

        pipeline.setOutputs(
            pointer: { _, _ in },
            tap: {
                invertedTap.fulfill()
            },
            scrub: nil,
            metrics: nil
        )

        pipeline.enqueuePointerMove(CGSize(width: 5, height: 0), timestamp: 2.00)
        pipeline.enqueueTap(timestamp: 2.03)

        wait(for: [invertedTap], timeout: 0.20)
        pipeline.invalidate()
    }

    func testTapDispatchesWhenStable() {
        let tapExpectation = expectation(description: "tap output")

        let pipeline = TrackpadInputPipeline()
        pipeline.setOutputs(
            pointer: nil,
            tap: {
                tapExpectation.fulfill()
            },
            scrub: nil,
            metrics: nil
        )

        pipeline.enqueueTap(timestamp: 3.00)

        wait(for: [tapExpectation], timeout: 0.20)
        pipeline.invalidate()
    }

    func testPendingScrubCommandKeepsLatestDirection() {
        let scrubExpectation = expectation(description: "scrub output")

        let pipeline = TrackpadInputPipeline(
            configuration: .init(
                pointerDispatchInterval: 1.0 / 60.0,
                scrubDispatchInterval: 0.05,
                tapDebounceMs: 140,
                tapAfterMoveSuppressionMs: 58,
                moveInputStormThresholdPerSecond: 250,
                moveOutputStormThresholdPerSecond: 95,
                scrubInputStormThresholdPerSecond: 45
            )
        )

        var received: [TVCommand] = []
        pipeline.setOutputs(
            pointer: nil,
            tap: nil,
            scrub: { command in
                received.append(command)
                scrubExpectation.fulfill()
            },
            metrics: nil
        )

        pipeline.enqueueScrubCommand(.left, timestamp: 0.00)
        pipeline.enqueueScrubCommand(.right, timestamp: 0.01)

        wait(for: [scrubExpectation], timeout: 0.30)
        pipeline.invalidate()

        XCTAssertEqual(received, [.right])
    }
}
