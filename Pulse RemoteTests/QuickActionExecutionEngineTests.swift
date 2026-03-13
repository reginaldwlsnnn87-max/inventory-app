import XCTest
@testable import Pulse_Remote

@MainActor
final class QuickActionExecutionEngineTests: XCTestCase {
    func testRejectsPlansWithDisallowedCommands() async {
        let engine = QuickActionExecutionEngine()
        let action = QuickActionDefinition(
            semanticID: .genericBack,
            family: .generic,
            title: "Back",
            iconSystemName: "arrow.left",
            placement: .rail,
            auditState: .safe
        )
        let plan = ActionExecutionPlan(
            action: action,
            strategyName: "UnsafeTestStrategy",
            preconditions: [.connected],
            steps: [QuickActionCommandStep(command: .powerOff)],
            disallowedCategories: [.power],
            fallbackPolicy: .abort
        )

        let outcome = await engine.execute(plan: plan, timing: .normal) { _ in
            XCTFail("Unsafe plans must not send commands")
            return true
        }

        guard case let .rejected(reason) = outcome else {
            return XCTFail("Expected rejected outcome, got \(outcome)")
        }
        XCTAssertTrue(reason.contains("Unsafe command blocked"))

        let snapshot = await engine.snapshot()
        let lastOutcome = snapshot.lastOutcome
        let lastStrategyName = snapshot.lastStrategyName
        XCTAssertEqual(lastOutcome, "rejected")
        XCTAssertEqual(lastStrategyName, "UnsafeTestStrategy")
    }

    func testSuppressesOverlappingExecution() async {
        let engine = QuickActionExecutionEngine()
        let action = QuickActionDefinition(
            semanticID: .genericHome,
            family: .generic,
            title: "Home",
            iconSystemName: "house.fill",
            placement: .panel,
            auditState: .safe
        )
        let plan = ActionExecutionPlan(
            action: action,
            strategyName: "GenericAppQuickActionStrategy",
            preconditions: [.connected],
            steps: [
                QuickActionCommandStep(command: .home, delayMS: 200),
                QuickActionCommandStep(command: .back, delayMS: 0)
            ],
            disallowedCategories: [.power, .volume, .mute, .keyboard, .launchApp, .input],
            fallbackPolicy: .abort
        )

        async let first = engine.execute(plan: plan, timing: .normal) { _ in
            try? await Task.sleep(nanoseconds: 150_000_000)
            return true
        }
        try? await Task.sleep(nanoseconds: 30_000_000)
        let second = await engine.execute(plan: plan, timing: .normal) { _ in
            XCTFail("Second overlapping action should not execute")
            return true
        }
        let firstOutcome = await first

        guard case let .unavailable(reason) = second else {
            return XCTFail("Expected unavailable overlap result, got \(second)")
        }
        XCTAssertEqual(reason, QuickActionUnavailableReason.executionInProgress)

        guard case .succeeded = firstOutcome else {
            return XCTFail("Expected first execution to succeed, got \(firstOutcome)")
        }

        let snapshot = await engine.snapshot()
        let lastActionTitle = snapshot.lastActionTitle
        let recentEntries = snapshot.recentEntries
        XCTAssertEqual(lastActionTitle, "Home")
        XCTAssertNotNil(recentEntries.first(where: { $0.outcome == "rejected" || $0.outcome == "unavailable" }))
    }
}
