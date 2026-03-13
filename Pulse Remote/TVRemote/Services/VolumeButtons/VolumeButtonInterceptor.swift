import AVFoundation
import MediaPlayer
import UIKit

@MainActor
final class VolumeButtonInterceptor {
    enum Direction {
        case up
        case down
    }

    var onButtonPress: ((Direction) -> Void)?

    private let audioSession: AVAudioSession
    private let baselineVolume: Float
    private let debounceInterval: TimeInterval

    private var observation: NSKeyValueObservation?
    private var hiddenVolumeView: MPVolumeView?
    private weak var volumeSlider: UISlider?
    private var isRunning = false
    private var isResettingVolume = false
    private var lastTriggerAt: Date = .distantPast
    private var pendingResetWorkItem: DispatchWorkItem?

    init(
        audioSession: AVAudioSession = .sharedInstance(),
        baselineVolume: Float = 0.5,
        debounceInterval: TimeInterval = 0.12
    ) {
        self.audioSession = audioSession
        self.baselineVolume = min(max(baselineVolume, 0.05), 0.95)
        self.debounceInterval = max(0.05, debounceInterval)
    }

    deinit {
        pendingResetWorkItem?.cancel()
        observation?.invalidate()
    }

    func start() {
        guard !isRunning else { return }
        isRunning = true

        prepareAudioSession()
        installHiddenVolumeViewIfNeeded()
        observeOutputVolume()
        scheduleVolumeReset(delay: 0)
    }

    func stop() {
        guard isRunning else { return }
        isRunning = false

        pendingResetWorkItem?.cancel()
        pendingResetWorkItem = nil

        observation?.invalidate()
        observation = nil

        isResettingVolume = false
        volumeSlider = nil
        hiddenVolumeView?.removeFromSuperview()
        hiddenVolumeView = nil
    }

    private func prepareAudioSession() {
        do {
            try audioSession.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try audioSession.setActive(true)
        } catch {
            // Best effort: the interceptor should not crash if audio session activation fails.
        }
    }

    private func observeOutputVolume() {
        observation?.invalidate()
        observation = audioSession.observe(\AVAudioSession.outputVolume, options: [.old, .new]) { [weak self] _, change in
            guard let self else { return }
            Task { @MainActor in
                let oldVolume = change.oldValue ?? self.audioSession.outputVolume
                let newVolume = change.newValue ?? self.audioSession.outputVolume
                self.handleVolumeChange(from: oldVolume, to: newVolume)
            }
        }
    }

    private func handleVolumeChange(from oldValue: Float, to newValue: Float) {
        guard isRunning else { return }
        guard !isResettingVolume else { return }

        let delta = newValue - oldValue
        guard abs(delta) > 0.0005 else { return }

        let now = Date()
        guard now.timeIntervalSince(lastTriggerAt) >= debounceInterval else {
            scheduleVolumeReset(delay: 0.03)
            return
        }

        lastTriggerAt = now
        onButtonPress?(delta > 0 ? .up : .down)
        scheduleVolumeReset(delay: 0.03)
    }

    private func scheduleVolumeReset(delay: TimeInterval) {
        pendingResetWorkItem?.cancel()

        let workItem = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.resetSystemVolumeToBaseline()
        }

        pendingResetWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + max(0, delay), execute: workItem)
    }

    private func resetSystemVolumeToBaseline() {
        guard isRunning else { return }

        installHiddenVolumeViewIfNeeded()
        guard let slider = volumeSlider else { return }

        let target = baselineVolume
        guard abs(slider.value - target) > 0.001 else { return }

        isResettingVolume = true
        slider.setValue(target, animated: false)
        slider.sendActions(for: .valueChanged)
        slider.sendActions(for: .touchUpInside)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) { [weak self] in
            self?.isResettingVolume = false
        }
    }

    private func installHiddenVolumeViewIfNeeded() {
        if hiddenVolumeView?.superview != nil, volumeSlider != nil {
            return
        }

        guard let hostView = keyWindow()?.rootViewController?.view ?? keyWindow() else {
            return
        }

        let volumeView = MPVolumeView(frame: CGRect(x: -1000, y: -1000, width: 1, height: 1))
        volumeView.isHidden = false
        volumeView.alpha = 0.01
        volumeView.showsVolumeSlider = true
        hostView.addSubview(volumeView)

        hiddenVolumeView = volumeView
        volumeSlider = findVolumeSlider(in: volumeView)
        if volumeSlider == nil {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in
                guard let self else { return }
                guard self.isRunning else { return }
                if self.volumeSlider == nil {
                    self.volumeSlider = self.findVolumeSlider(in: volumeView)
                }
            }
        }
    }

    private func findVolumeSlider(in view: UIView) -> UISlider? {
        if let slider = view as? UISlider {
            return slider
        }
        for child in view.subviews {
            if let slider = findVolumeSlider(in: child) {
                return slider
            }
        }
        return nil
    }

    private func keyWindow() -> UIWindow? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)
    }
}
