import Foundation

struct TVWakeStateReducer {
    func reduce(state: TVWakeState, event: TVWakeEvent) -> TVWakeState {
        switch (state, event) {
        case (_, .reset):
            return .idle
        case (_, .startPreparing):
            return .preparing
        case (.preparing, .startSendingWake):
            return .sendingWake
        case (.sendingWake, .finishSendingWake):
            return .awaitingNetwork
        case (.awaitingNetwork, .startProbing), (.probing, .startProbing):
            return .probing
        case (.awaitingNetwork, .startReconnecting), (.probing, .startReconnecting), (.reconnecting, .startReconnecting):
            return .reconnecting
        case (.preparing, .reconnectSucceeded),
             (.sendingWake, .reconnectSucceeded),
             (.awaitingNetwork, .reconnectSucceeded),
             (.probing, .reconnectSucceeded),
             (.reconnecting, .reconnectSucceeded),
             (.uncertain(_), .reconnectSucceeded):
            return .success
        case (_, .becomeUncertain(let category)):
            return .uncertain(category)
        case (_, .fail(let category)):
            return .failure(category)
        case (.success, .enterCooldown), (.failure, .enterCooldown), (.uncertain(_), .enterCooldown):
            return .cooldown
        default:
            return state
        }
    }
}
