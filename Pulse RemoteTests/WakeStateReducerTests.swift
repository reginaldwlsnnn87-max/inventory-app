import XCTest
@testable import Pulse_Remote

final class WakeStateReducerTests: XCTestCase {
    func testWakeStateReducerHappyPath() {
        let reducer = TVWakeStateReducer()
        var state: TVWakeState = .idle

        state = reducer.reduce(state: state, event: .startPreparing)
        XCTAssertEqual(state, .preparing)

        state = reducer.reduce(state: state, event: .startSendingWake)
        XCTAssertEqual(state, .sendingWake)

        state = reducer.reduce(state: state, event: .finishSendingWake)
        XCTAssertEqual(state, .awaitingNetwork)

        state = reducer.reduce(state: state, event: .startProbing)
        XCTAssertEqual(state, .probing)

        state = reducer.reduce(state: state, event: .startReconnecting)
        XCTAssertEqual(state, .reconnecting)

        state = reducer.reduce(state: state, event: .reconnectSucceeded)
        XCTAssertEqual(state, .success)

        state = reducer.reduce(state: state, event: .enterCooldown)
        XCTAssertEqual(state, .cooldown)

        state = reducer.reduce(state: state, event: .reset)
        XCTAssertEqual(state, .idle)
    }
}
