import Foundation

@MainActor
final class AppMacroEngine {
    private var activeTask: Task<Bool, Never>?
    private var activeRunToken: UUID?

    func cancelCurrentMacro() {
        activeTask?.cancel()
        activeTask = nil
        activeRunToken = nil
    }

    func run(
        macro: AppMacro,
        timing: AppMacroTiming,
        sendCommand: @escaping @MainActor (TVCommand) async -> Bool
    ) -> Task<Bool, Never> {
        cancelCurrentMacro()

        let runToken = UUID()
        activeRunToken = runToken

        let task = Task { [weak self] () -> Bool in
            defer {
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    guard self.activeRunToken == runToken else { return }
                    self.activeTask = nil
                    self.activeRunToken = nil
                }
            }

            for index in macro.steps.indices {
                guard !Task.isCancelled else { return false }

                let step = macro.steps[index]
                let sent = await sendCommand(step.command)
                guard sent else { return false }

                if index < macro.steps.count - 1 {
                    let adjusted = max(0, Int((Double(step.delayMS) * timing.delayMultiplier).rounded()))
                    if adjusted > 0 {
                        try? await Task.sleep(nanoseconds: UInt64(adjusted) * 1_000_000)
                    }
                }
            }

            return true
        }

        activeTask = task
        return task
    }
}
