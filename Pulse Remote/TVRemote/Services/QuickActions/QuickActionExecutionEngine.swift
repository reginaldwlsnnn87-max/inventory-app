import Foundation
import OSLog

actor QuickActionExecutionEngine {
    private let logger = Logger(subsystem: "com.reggieboi.pulseremote", category: "QuickActions")
    private let maxEntries = 24

    private var activeActionID: String?
    private var diagnosticsEntries: [QuickActionDiagnosticEntry] = []

    func execute(
        plan: ActionExecutionPlan,
        timing: AppMacroTiming,
        sendCommand: @escaping @Sendable (TVCommand) async -> Bool
    ) async -> QuickActionExecutionOutcome {
        guard activeActionID == nil else {
            await record(
                QuickActionDiagnosticEntry(
                    actionID: plan.action.id,
                    actionTitle: plan.action.title,
                    appFamily: plan.action.family,
                    strategyName: plan.strategyName,
                    planSummary: plan.summary,
                    outcome: "rejected",
                    details: QuickActionUnavailableReason.executionInProgress.userFacingMessage
                )
            )
            return .unavailable(.executionInProgress)
        }

        if let rejection = validate(plan) {
            await record(
                QuickActionDiagnosticEntry(
                    actionID: plan.action.id,
                    actionTitle: plan.action.title,
                    appFamily: plan.action.family,
                    strategyName: plan.strategyName,
                    planSummary: plan.summary,
                    outcome: "rejected",
                    details: rejection
                )
            )
            return .rejected(rejection)
        }

        activeActionID = plan.action.id
        let startedAt = Date()
        defer { activeActionID = nil }

        for index in plan.steps.indices {
            let step = plan.steps[index]
            let sent = await sendCommand(step.command)
            if !sent {
                let reason = "Command failed at step \(index + 1): \(step.command.rateLimitKey)"
                await record(
                    QuickActionDiagnosticEntry(
                        actionID: plan.action.id,
                        actionTitle: plan.action.title,
                        appFamily: plan.action.family,
                        strategyName: plan.strategyName,
                        planSummary: plan.summary,
                        outcome: "failed",
                        details: reason
                    )
                )
                return .failed(stepIndex: index, reason: reason)
            }

            if index < plan.steps.count - 1 {
                let adjusted = max(0, Int((Double(step.delayMS) * timing.delayMultiplier).rounded()))
                if adjusted > 0 {
                    try? await Task.sleep(nanoseconds: UInt64(adjusted) * 1_000_000)
                }
            }
        }

        let latencyMs = max(0, Int(Date().timeIntervalSince(startedAt) * 1000))
        await record(
            QuickActionDiagnosticEntry(
                actionID: plan.action.id,
                actionTitle: plan.action.title,
                appFamily: plan.action.family,
                strategyName: plan.strategyName,
                planSummary: plan.summary,
                outcome: "success",
                details: "\(latencyMs)ms"
            )
        )
        return .succeeded(latencyMs: latencyMs)
    }

    func snapshot() -> QuickActionDiagnosticsSnapshot {
        guard let last = diagnosticsEntries.last else { return .empty }
        return QuickActionDiagnosticsSnapshot(
            lastActionTitle: last.actionTitle,
            lastDetectedAppFamily: last.appFamily,
            lastStrategyName: last.strategyName,
            lastPlanSummary: last.planSummary,
            lastOutcome: last.outcome,
            lastFailureReason: last.outcome == "success" ? nil : last.details,
            lastUpdatedAt: last.timestamp,
            recentEntries: diagnosticsEntries
        )
    }

    func recordUnavailable(
        action: QuickActionDefinition,
        strategyName: String,
        reason: QuickActionUnavailableReason
    ) async {
        await record(
            QuickActionDiagnosticEntry(
                actionID: action.id,
                actionTitle: action.title,
                appFamily: action.family,
                strategyName: strategyName,
                planSummary: "unavailable",
                outcome: "unavailable",
                details: reason.userFacingMessage
            )
        )
    }

    private func validate(_ plan: ActionExecutionPlan) -> String? {
        guard !plan.steps.isEmpty else {
            return "Execution plan is empty."
        }

        for step in plan.steps {
            if plan.disallowedCategories.contains(step.command.quickActionCategory) {
                return "Unsafe command blocked: \(step.command.rateLimitKey)"
            }
        }
        return nil
    }

    private func record(_ entry: QuickActionDiagnosticEntry) {
        diagnosticsEntries.append(entry)
        if diagnosticsEntries.count > maxEntries {
            diagnosticsEntries.removeFirst(diagnosticsEntries.count - maxEntries)
        }

        logger.debug(
            "QuickAction \(entry.actionID, privacy: .public) outcome=\(entry.outcome, privacy: .public) strategy=\(entry.strategyName, privacy: .public) details=\(entry.details ?? "-", privacy: .public)"
        )
    }
}
