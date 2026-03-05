import XCTest
@testable import Pulse_Remote

final class TVConnectionTimingStatisticsTests: XCTestCase {
    func testBuildReturnsEmptyForNoSamples() {
        let stats = TVConnectionTimingStatistics.build(from: [])
        XCTAssertEqual(stats.sampleCount, 0)
        XCTAssertNil(stats.averageMs)
        XCTAssertNil(stats.p50Ms)
        XCTAssertNil(stats.p95Ms)
    }

    func testBuildComputesAverageAndPercentilesForEvenSamples() {
        let stats = TVConnectionTimingStatistics.build(from: [100, 200, 300, 400])

        XCTAssertEqual(stats.sampleCount, 4)
        XCTAssertEqual(stats.averageMs, 250)
        XCTAssertEqual(stats.p50Ms, 250)
        XCTAssertEqual(stats.p95Ms, 385)
    }

    func testBuildComputesMedianForOddSamples() {
        let stats = TVConnectionTimingStatistics.build(from: [120, 90, 300, 240, 180])

        XCTAssertEqual(stats.sampleCount, 5)
        XCTAssertEqual(stats.p50Ms, 180)
        XCTAssertEqual(stats.p95Ms, 288)
    }
}
