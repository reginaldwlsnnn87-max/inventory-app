import XCTest
import CoreGraphics
@testable import Pulse_Remote

final class TrackpadCursorEngineTests: XCTestCase {
    func testSmoothingAlphaStaysWithinZeroAndOne() {
        let alpha = TrackpadCursorEngine.smoothingAlpha(for: 1.0 / 120.0, tau: 0.06)
        XCTAssertGreaterThan(alpha, 0)
        XCTAssertLessThan(alpha, 1)
    }

    func testPrecisionFactorRampsTowardNeutralAtHigherSpeeds() {
        let tuning = TrackpadCursorEngine.Tuning()

        let low = TrackpadCursorEngine.precisionFactor(for: 10, tuning: tuning)
        let high = TrackpadCursorEngine.precisionFactor(for: 1_200, tuning: tuning)

        XCTAssertLessThan(low, 1.0)
        XCTAssertEqual(high, 1.0, accuracy: 0.0001)
    }

    func testAccelerationBoostIncreasesWithSpeed() {
        let tuning = TrackpadCursorEngine.Tuning()

        let low = TrackpadCursorEngine.accelerationBoost(for: 30, tuning: tuning)
        let high = TrackpadCursorEngine.accelerationBoost(for: 1_500, tuning: tuning)

        XCTAssertGreaterThanOrEqual(low, 1.0)
        XCTAssertGreaterThan(high, low)
    }

    func testFastProfileHasHigherAccelerationBoostThanPrecise() {
        let speed: CGFloat = 780
        let preciseBoost = TrackpadCursorEngine.accelerationBoost(for: speed, tuning: TrackpadCursorProfile.precise.tuning)
        let fastBoost = TrackpadCursorEngine.accelerationBoost(for: speed, tuning: TrackpadCursorProfile.fast.tuning)

        XCTAssertGreaterThan(fastBoost, preciseBoost)
    }

    func testNormalizedProgressIsMonotonicAndBounded() {
        let low = TrackpadCursorEngine.normalizedProgress(value: 40, midpoint: 400)
        let high = TrackpadCursorEngine.normalizedProgress(value: 400, midpoint: 400)

        XCTAssertGreaterThanOrEqual(low, 0)
        XCTAssertLessThanOrEqual(low, 1)
        XCTAssertGreaterThan(high, low)
        XCTAssertLessThanOrEqual(high, 1)
    }
}
