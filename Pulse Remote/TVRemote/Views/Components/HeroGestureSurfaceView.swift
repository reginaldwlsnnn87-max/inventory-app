import SwiftUI
import UIKit

struct HeroGestureSurfaceView: View {
    let usesSwipeMode: Bool
    let isEnabled: Bool
    let showGestureHint: Bool
    let smartPlaybackControlEnabled: Bool
    let playbackLikelyActive: Bool
    let pointerInputMetrics: TVPointerInputMetrics
    let pointerTransportMetrics: TVPointerTransportMetrics
    let onDirection: (TVCommand) -> Void
    let onSelect: () -> Void
    let onPointerDelta: (CGSize, TimeInterval) -> Void
    let onScrubCommand: (TVCommand) -> Void
    let onInputPipelineMetrics: (TVPointerInputMetrics) -> Void
    let cursorProfile: TrackpadCursorProfile
    let showsDeveloperOverlay: Bool
    let onOpenModes: () -> Void
    @State private var isTouchingSwipeSurface = false
    @State private var isScrubbingSwipeSurface = false
    @State private var tapPulse = false
    @State private var cursorDebugSnapshot = TrackpadCursorEngine.DebugSnapshot.empty

    var body: some View {
        ZStack(alignment: .top) {
            Group {
                if usesSwipeMode {
                    swipeSurface
                } else {
                    actionRing
                }
            }

            if showGestureHint && usesSwipeMode && !isScrubbingSwipeSurface {
                Text("Swipe to navigate  •  Tap to select")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(RemoteTheme.textPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(
                        Capsule(style: .continuous)
                            .fill(Color.black.opacity(0.52))
                            .overlay(
                                Capsule(style: .continuous)
                                    .strokeBorder(RemoteTheme.stroke, lineWidth: 1)
                            )
                    )
                    .padding(.top, 10)
                    .transition(.opacity)
                    .allowsHitTesting(false)
            }

            if !isEnabled {
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(Color.black.opacity(0.44))
                    .overlay {
                        Label("Reconnect to control", systemImage: "lock.fill")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(RemoteTheme.textPrimary)
                    }
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(usesSwipeMode ? "Swipe surface" : "Action ring")
        .accessibilityHint(
            usesSwipeMode
                ? "Swipe to move cursor, tap to select, and press and hold to scrub playback."
                : "Long press to switch control modes."
        )
    }

    private var swipeSurface: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(RemoteTheme.cardStrong.opacity(0.93))

            HeroSwipePadSurface(
                onPointerDelta: { delta, timestamp in
                    guard isEnabled else { return }
                    onPointerDelta(delta, timestamp)
                },
                onSelect: {
                    guard isEnabled else { return }
                    Haptics.tap()
                    withAnimation(.easeOut(duration: 0.16)) {
                        tapPulse = true
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
                        tapPulse = false
                    }
                    onSelect()
                },
                onTouchDown: {
                    guard isEnabled else { return }
                    Haptics.tap()
                },
                onTouchStateChanged: { isTouching in
                    guard isEnabled else { return }
                    withAnimation(.easeOut(duration: 0.12)) {
                        isTouchingSwipeSurface = isTouching
                    }
                },
                onScrubStateChanged: { isScrubbing in
                    guard isEnabled else { return }
                    if isScrubbing {
                        Haptics.repeatStarted()
                    }
                    withAnimation(.easeOut(duration: 0.14)) {
                        isScrubbingSwipeSurface = isScrubbing
                    }
                },
                onScrubCommand: { command in
                    guard isEnabled else { return }
                    onScrubCommand(command)
                },
                smartPlaybackControlEnabled: smartPlaybackControlEnabled,
                playbackLikelyActive: playbackLikelyActive,
                cursorProfile: cursorProfile,
                onInputPipelineMetrics: onInputPipelineMetrics,
                onCursorDebugSnapshot: { snapshot in
                    cursorDebugSnapshot = snapshot
                },
                onTwoFingerScroll: { command in
                    guard isEnabled else { return }
                    onDirection(command)
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))

            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(Color.white.opacity(isTouchingSwipeSurface ? 0.055 : 0))
                .allowsHitTesting(false)

            if tapPulse {
                Circle()
                    .fill(Color.white.opacity(0.11))
                    .frame(width: 104, height: 104)
                    .blur(radius: 1.5)
                    .transition(.opacity.combined(with: .scale))
                    .allowsHitTesting(false)
            }

            Circle()
                .strokeBorder(Color.white.opacity(0.17), lineWidth: 1)
                .frame(width: 56, height: 56)
                .overlay(
                    Circle()
                        .fill(Color.white.opacity(0.06))
                        .frame(width: 38, height: 38)
                )
                .allowsHitTesting(false)

            if isScrubbingSwipeSurface {
                VStack {
                    Spacer()
                    Text("Scrub Mode")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(RemoteTheme.textPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            Capsule(style: .continuous)
                                .fill(Color.black.opacity(0.45))
                        )
                        .padding(.bottom, 12)
                        .allowsHitTesting(false)
                }
            }

            #if DEBUG
            if showsDeveloperOverlay {
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        debugHUD
                    }
                    .padding(12)
                }
                .allowsHitTesting(false)
            }
            #endif
        }
        .frame(height: 272)
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .strokeBorder(RemoteTheme.stroke, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.22), radius: 12, x: 0, y: 7)
    }

    #if DEBUG
    private var debugHUD: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Mode \(smartPlaybackControlEnabled ? "Smart" : "Normal")")
            Text("Move \(pointerInputMetrics.moveInputPerSecond, specifier: "%.0f") → \(pointerInputMetrics.moveOutputPerSecond, specifier: "%.0f")/s")
            Text("Scrub \(pointerInputMetrics.scrubOutputPerSecond, specifier: "%.0f")/s")
            Text("Vel \(cursorDebugSnapshot.smoothedSpeed, specifier: "%.0f") px/s")
            Text("Smooth α \(cursorDebugSnapshot.smoothingAlpha, specifier: "%.2f")")
            Text("Δeff \(cursorDebugSnapshot.effectiveDeltaMagnitude, specifier: "%.2f")")
            Text("Socket \(pointerTransportMetrics.sendPerSecond, specifier: "%.0f")/s · \(pointerTransportMetrics.averageDelayMs, specifier: "%.0f")ms")
        }
        .font(.system(size: 10, weight: .bold, design: .rounded))
        .foregroundStyle(Color.white.opacity(0.9))
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.black.opacity(pointerInputMetrics.isEventStorming || pointerTransportMetrics.isEventStorming ? 0.82 : 0.66))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
        )
    }
    #endif

    private var actionRing: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width - 28, proxy.size.height - 28)
            let ringSize = max(210, side)
            let offset = ringSize * 0.33
            let directionSize = ringSize * 0.28
            let centerSize = ringSize * 0.34

            ZStack {
                Circle()
                    .fill(Color.white.opacity(0.05))
                    .frame(width: ringSize, height: ringSize)
                Circle()
                    .strokeBorder(Color.white.opacity(0.17), lineWidth: 1)
                    .frame(width: ringSize, height: ringSize)

                directionButton(symbol: "chevron.up", size: directionSize) {
                    onDirection(.up)
                }
                .offset(y: -offset)

                directionButton(symbol: "chevron.left", size: directionSize) {
                    onDirection(.left)
                }
                .offset(x: -offset)

                directionButton(symbol: "chevron.right", size: directionSize) {
                    onDirection(.right)
                }
                .offset(x: offset)

                directionButton(symbol: "chevron.down", size: directionSize) {
                    onDirection(.down)
                }
                .offset(y: offset)

                Button {
                    guard isEnabled else { return }
                    Haptics.tap()
                    onSelect()
                } label: {
                    Image(systemName: "checkmark")
                        .font(.system(size: centerSize * 0.34, weight: .heavy))
                        .foregroundStyle(.white)
                        .frame(width: centerSize, height: centerSize)
                }
                .buttonStyle(HeroCenterButtonStyle())
                .accessibilityLabel("Select")
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(height: 330)
        .padding(.horizontal, 10)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(RemoteTheme.cardStrong.opacity(0.93))
                .overlay(
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .strokeBorder(RemoteTheme.stroke, lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.22), radius: 12, x: 0, y: 7)
        )
        .onLongPressGesture(minimumDuration: 0.45) {
            guard isEnabled else { return }
            Haptics.tap()
            onOpenModes()
        }
    }

    private func directionButton(symbol: String, size: CGFloat, action: @escaping () -> Void) -> some View {
        RepeatingCommandButton(action: {
            guard isEnabled else { return }
            Haptics.tap()
            action()
        }) {
            Image(systemName: symbol)
                .font(.system(size: size * 0.30, weight: .bold))
                .foregroundStyle(Color.white)
                .frame(width: size, height: size)
        }
        .buttonStyle(HeroDirectionButtonStyle())
    }
}

private struct HeroDirectionButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                Circle()
                    .fill(RemoteTheme.key.opacity(0.90))
                    .overlay(
                        Circle()
                            .strokeBorder(Color.white.opacity(0.24), lineWidth: 1)
                    )
            )
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .brightness(configuration.isPressed ? -0.05 : 0)
            .animation(.spring(response: 0.2, dampingFraction: 0.84), value: configuration.isPressed)
    }
}

private struct HeroCenterButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [RemoteTheme.accentTop.opacity(0.55), RemoteTheme.accentBottom.opacity(0.55)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        Circle()
                            .strokeBorder(Color.white.opacity(0.28), lineWidth: 1)
                    )
            )
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .brightness(configuration.isPressed ? -0.05 : 0)
            .animation(.spring(response: 0.22, dampingFraction: 0.82), value: configuration.isPressed)
    }
}

private struct HeroSwipePadSurface: UIViewRepresentable {
    let onPointerDelta: (CGSize, TimeInterval) -> Void
    let onSelect: () -> Void
    let onTouchDown: () -> Void
    let onTouchStateChanged: (Bool) -> Void
    let onScrubStateChanged: (Bool) -> Void
    let onScrubCommand: (TVCommand) -> Void
    let smartPlaybackControlEnabled: Bool
    let playbackLikelyActive: Bool
    let cursorProfile: TrackpadCursorProfile
    let onInputPipelineMetrics: (TVPointerInputMetrics) -> Void
    let onCursorDebugSnapshot: (TrackpadCursorEngine.DebugSnapshot) -> Void
    let onTwoFingerScroll: (TVCommand) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> UIView {
        let view = UIView(frame: .zero)
        view.backgroundColor = .clear

        let scrubLongPressDuration = CursorInputThresholds().scrubLongPressMs / 1_000.0

        let oneFingerPan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleOneFingerPan(_:)))
        oneFingerPan.minimumNumberOfTouches = 1
        oneFingerPan.maximumNumberOfTouches = 1
        oneFingerPan.delegate = context.coordinator

        let twoFingerPan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTwoFingerPan(_:)))
        twoFingerPan.minimumNumberOfTouches = 2
        twoFingerPan.maximumNumberOfTouches = 2
        twoFingerPan.delegate = context.coordinator

        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        tap.numberOfTapsRequired = 1
        tap.delegate = context.coordinator

        let scrubLongPress = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleScrubLongPress(_:)))
        scrubLongPress.minimumPressDuration = scrubLongPressDuration
        scrubLongPress.allowableMovement = .greatestFiniteMagnitude
        scrubLongPress.numberOfTouchesRequired = 1
        scrubLongPress.delegate = context.coordinator

        let touchDown = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTouchState(_:)))
        touchDown.minimumPressDuration = 0
        touchDown.allowableMovement = .greatestFiniteMagnitude
        touchDown.cancelsTouchesInView = false
        touchDown.delegate = context.coordinator

        tap.require(toFail: oneFingerPan)
        tap.require(toFail: scrubLongPress)

        view.addGestureRecognizer(oneFingerPan)
        view.addGestureRecognizer(twoFingerPan)
        view.addGestureRecognizer(tap)
        view.addGestureRecognizer(scrubLongPress)
        view.addGestureRecognizer(touchDown)
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.refreshPipelineOutputs()
        context.coordinator.updateProfile(cursorProfile)
        context.coordinator.updateSmartPlaybackControlEnabled(smartPlaybackControlEnabled)
        context.coordinator.updatePlaybackLikelyActive(playbackLikelyActive)
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var parent: HeroSwipePadSurface

        private let cursorEngine: TrackpadCursorEngine
        private let inputPipeline: TrackpadInputPipeline
        private var inputEngine: CursorInputEngine
        private var activeProfile: TrackpadCursorProfile
        private var smartPlaybackEnabled: Bool
        private var scrollAccumulator: CGFloat = 0
        private var isTouchActive = false
        private var isOneFingerPanning = false
        private var lastTouchLocation: CGPoint?

        init(parent: HeroSwipePadSurface) {
            self.parent = parent
            activeProfile = parent.cursorProfile
            smartPlaybackEnabled = parent.smartPlaybackControlEnabled
            cursorEngine = TrackpadCursorEngine(tuning: parent.cursorProfile.tuning)
            inputPipeline = TrackpadInputPipeline()
            inputEngine = CursorInputEngine()
            inputEngine.smartPlaybackControlEnabled = parent.smartPlaybackControlEnabled
            inputEngine.playbackLikelyActive = parent.playbackLikelyActive
            super.init()
            refreshPipelineOutputs()
            inputPipeline.setSmartPlaybackEnabled(parent.smartPlaybackControlEnabled)
        }

        deinit {
            inputPipeline.invalidate()
        }

        func updateProfile(_ profile: TrackpadCursorProfile) {
            guard profile != activeProfile else { return }
            activeProfile = profile
            cursorEngine.updateTuning(profile.tuning)
        }

        func updateSmartPlaybackControlEnabled(_ enabled: Bool) {
            smartPlaybackEnabled = enabled
            inputEngine.smartPlaybackControlEnabled = enabled
            inputPipeline.setSmartPlaybackEnabled(enabled)
            if !enabled {
                let outputs = inputEngine.endScrub()
                dispatch(outputs: outputs, timestamp: ProcessInfo.processInfo.systemUptime)
            }
        }

        func updatePlaybackLikelyActive(_ isLikelyActive: Bool) {
            inputEngine.playbackLikelyActive = isLikelyActive
        }

        func refreshPipelineOutputs() {
            inputPipeline.setOutputs(
                pointer: { [weak self] delta, timestamp in
                    self?.parent.onPointerDelta(delta, timestamp)
                },
                tap: { [weak self] in
                    self?.parent.onSelect()
                },
                scrub: { [weak self] command in
                    self?.parent.onScrubCommand(command)
                },
                metrics: { [weak self] metrics in
                    self?.parent.onInputPipelineMetrics(metrics)
                }
            )
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            gestureRecognizer is UILongPressGestureRecognizer || otherGestureRecognizer is UILongPressGestureRecognizer
        }

        @objc func handleTouchState(_ recognizer: UILongPressGestureRecognizer) {
            switch recognizer.state {
            case .began:
                guard !isTouchActive else { return }
                isTouchActive = true
                let now = ProcessInfo.processInfo.systemUptime
                lastTouchLocation = recognizer.location(in: recognizer.view)
                dispatch(outputs: inputEngine.beginTouch(at: now), timestamp: now)
                parent.onTouchDown()
                parent.onTouchStateChanged(true)
            case .changed:
                guard isTouchActive else { return }
                guard !isOneFingerPanning else {
                    lastTouchLocation = recognizer.location(in: recognizer.view)
                    return
                }
                guard let view = recognizer.view else { return }
                let location = recognizer.location(in: view)
                defer { lastTouchLocation = location }
                guard let lastTouchLocation else { return }
                let drift = CGPoint(x: location.x - lastTouchLocation.x, y: location.y - lastTouchLocation.y)
                let now = ProcessInfo.processInfo.systemUptime
                inputEngine.recordTouchDrift(delta: drift, timestamp: now)
            case .ended, .cancelled, .failed:
                if isTouchActive {
                    let now = ProcessInfo.processInfo.systemUptime
                    dispatch(outputs: inputEngine.endTouch(at: now), timestamp: now)
                    isTouchActive = false
                    isOneFingerPanning = false
                    lastTouchLocation = nil
                    parent.onTouchStateChanged(false)
                }
            default:
                break
            }
        }

        @objc func handleTap(_ recognizer: UITapGestureRecognizer) {
            guard recognizer.state == .ended else { return }
            let now = ProcessInfo.processInfo.systemUptime
            dispatch(outputs: inputEngine.registerTap(at: now), timestamp: now)
        }

        @objc func handleOneFingerPan(_ recognizer: UIPanGestureRecognizer) {
            switch recognizer.state {
            case .began:
                isOneFingerPanning = true
                if !isTouchActive {
                    isTouchActive = true
                    let now = ProcessInfo.processInfo.systemUptime
                    dispatch(outputs: inputEngine.beginTouch(at: now), timestamp: now)
                    parent.onTouchDown()
                    parent.onTouchStateChanged(true)
                }
                cursorEngine.reset()
            case .changed:
                let rawDelta = recognizer.translation(in: recognizer.view)
                recognizer.setTranslation(.zero, in: recognizer.view)
                let now = ProcessInfo.processInfo.systemUptime
                let transformedOutput = cursorEngine.transformWithSnapshot(delta: rawDelta, timestamp: now)
                parent.onCursorDebugSnapshot(transformedOutput.debug)
                dispatch(
                    outputs: inputEngine.updateMovement(
                        rawDelta: rawDelta,
                        transformedDelta: transformedOutput.delta,
                        timestamp: now
                    ),
                    timestamp: now
                )
            case .ended, .cancelled, .failed:
                isOneFingerPanning = false
                cursorEngine.reset()
            default:
                break
            }
        }

        @objc func handleScrubLongPress(_ recognizer: UILongPressGestureRecognizer) {
            guard smartPlaybackEnabled else { return }

            let now = ProcessInfo.processInfo.systemUptime
            switch recognizer.state {
            case .began:
                dispatch(outputs: inputEngine.beginScrub(at: now), timestamp: now)
            case .ended, .cancelled, .failed:
                dispatch(outputs: inputEngine.endScrub(), timestamp: now)
            default:
                break
            }
        }

        @objc func handleTwoFingerPan(_ recognizer: UIPanGestureRecognizer) {
            switch recognizer.state {
            case .began:
                scrollAccumulator = 0
            case .changed:
                if inputEngine.state == .scrubbing {
                    return
                }
                let delta = recognizer.translation(in: recognizer.view)
                recognizer.setTranslation(.zero, in: recognizer.view)
                scrollAccumulator += delta.y
                while abs(scrollAccumulator) >= 20 {
                    let command: TVCommand = scrollAccumulator > 0 ? .down : .up
                    parent.onTwoFingerScroll(command)
                    scrollAccumulator += scrollAccumulator > 0 ? -20 : 20
                }
            case .ended, .cancelled, .failed:
                scrollAccumulator = 0
            default:
                break
            }
        }

        private func dispatch(outputs: [CursorInputOutput], timestamp: TimeInterval) {
            guard !outputs.isEmpty else { return }
            for output in outputs {
                switch output {
                case let .pointerMove(delta):
                    inputPipeline.enqueuePointerMove(delta, timestamp: timestamp)
                case .click:
                    inputPipeline.enqueueTap(timestamp: timestamp)
                case let .scrubModeChanged(isActive):
                    parent.onScrubStateChanged(isActive)
                case let .scrubStep(command):
                    inputPipeline.enqueueScrubCommand(command, timestamp: timestamp)
                }
            }
        }
    }
}
