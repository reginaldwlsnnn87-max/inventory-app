import SwiftUI
import UIKit

struct HeroGestureSurfaceView: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    let usesSwipeMode: Bool
    let isEnabled: Bool
    let showGestureHint: Bool
    let smartPlaybackControlEnabled: Bool
    let playbackLikelyActive: Bool
    let interactionSurfaceKind: TrackpadScrollSurfaceKind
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
    @State private var isTwoFingerScrolling = false
    @State private var scrollAxis: TrackpadScrollEngine.Axis?
    @State private var tapPulse = false
    @State private var cursorDebugSnapshot = TrackpadCursorEngine.DebugSnapshot.empty

    private var heroHeight: CGFloat {
        horizontalSizeClass == .regular ? 324 : RemoteSizing.heroSurfaceHeight
    }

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
                Text(gestureHintText)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(RemoteTheme.textPrimary)
                    .padding(.horizontal, RemoteSpacing.sm)
                    .padding(.vertical, RemoteSpacing.xs)
                    .background(
                        Capsule(style: .continuous)
                            .fill(RemoteTheme.surfaceMuted.opacity(0.96))
                            .overlay(
                                Capsule(style: .continuous)
                                    .strokeBorder(RemoteTheme.strokeSoft, lineWidth: 1)
                            )
                    )
                    .padding(.top, RemoteSpacing.xs)
                    .transition(.opacity)
                    .allowsHitTesting(false)
            }

            if !isEnabled {
                RoundedRectangle(cornerRadius: RemoteRadius.panel, style: .continuous)
                    .fill(Color.black.opacity(0.44))
                    .overlay {
                        Label("Reconnect to control", systemImage: "lock.fill")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(RemoteTheme.textPrimary)
                    }
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: RemoteRadius.panel, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(usesSwipeMode ? "Swipe surface" : "Action ring")
        .accessibilityHint(
            usesSwipeMode
                ? "One finger moves the cursor, two fingers scroll, and press and hold scrubs playback."
                : "Long press to switch control modes."
        )
    }

    private var gestureHintText: String {
        switch interactionSurfaceKind {
        case .guide:
            return "Move cursor  •  Tap to select  •  Two fingers move through guides"
        case .playback:
            return "Move cursor  •  Tap to select  •  Two fingers scrub lists carefully"
        case .browsing:
            return "Move cursor  •  Tap to select  •  Two fingers browse faster"
        case .navigation:
            return "Move cursor  •  Tap to select  •  Two fingers scroll"
        }
    }

    private var scrollBadgeText: String {
        if let scrollAxis {
            return "\(scrollAxis.label) Scroll"
        }
        return "Scroll"
    }

    private var scrollBadgeSymbol: String {
        switch scrollAxis {
        case .horizontal:
            return "arrow.left.and.right"
        case .vertical:
            return "arrow.up.and.down"
        case nil:
            return "arrow.up.and.down.and.arrow.left.and.right"
        }
    }

    private var swipeSurface: some View {
        ZStack {
            HeroControlFieldBackdrop(isInteractive: isTouchingSwipeSurface, emphasizesCenter: true)

            RoundedRectangle(cornerRadius: RemoteRadius.panel - 2, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.10),
                            Color.white.opacity(0.02),
                            Color.black.opacity(0.12)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
                .padding(1)

            Ellipse()
                .strokeBorder(Color.white.opacity(isTouchingSwipeSurface ? 0.12 : 0.06), lineWidth: 1)
                .frame(width: 204, height: 120)
                .blur(radius: isTouchingSwipeSurface ? 0 : 0.4)
                .animation(RemoteMotion.denseControl, value: isTouchingSwipeSurface)

            Ellipse()
                .fill(
                    RadialGradient(
                        colors: [
                            RemoteTheme.accentGlow.opacity(isTouchingSwipeSurface ? 0.16 : 0.06),
                            RemoteTheme.heroFieldCore.opacity(isTouchingSwipeSurface ? 0.8 : 0.35),
                            .clear
                        ],
                        center: .center,
                        startRadius: 8,
                        endRadius: 170
                    )
                )
                .frame(width: 248, height: 164)
                .blur(radius: isTouchingSwipeSurface ? 4 : 12)
                .animation(RemoteMotion.denseControl, value: isTouchingSwipeSurface)

            PrecisionGuideMarks(isActive: isTouchingSwipeSurface)

            HeroSwipePadSurface(
                onPointerDelta: { delta, timestamp in
                    guard isEnabled else { return }
                    onPointerDelta(delta, timestamp)
                },
                onSelect: {
                    guard isEnabled else { return }
                    Haptics.tap()
                    withAnimation(RemoteMotion.quickTap) {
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
                    withAnimation(RemoteMotion.quickTap) {
                        isTouchingSwipeSurface = isTouching
                    }
                },
                onScrubStateChanged: { isScrubbing in
                    guard isEnabled else { return }
                    if isScrubbing {
                        Haptics.repeatStarted()
                    }
                    withAnimation(RemoteMotion.quickTap) {
                        isScrubbingSwipeSurface = isScrubbing
                    }
                },
                onScrollStateChanged: { isScrolling in
                    guard isEnabled else { return }
                    withAnimation(RemoteMotion.quickTap) {
                        isTwoFingerScrolling = isScrolling
                    }
                },
                onScrubCommand: { command in
                    guard isEnabled else { return }
                    onScrubCommand(command)
                },
                smartPlaybackControlEnabled: smartPlaybackControlEnabled,
                playbackLikelyActive: playbackLikelyActive,
                interactionSurfaceKind: interactionSurfaceKind,
                cursorProfile: cursorProfile,
                onInputPipelineMetrics: onInputPipelineMetrics,
                onCursorDebugSnapshot: { snapshot in
                    cursorDebugSnapshot = snapshot
                },
                onScrollAxisChanged: { axis in
                    guard isEnabled else { return }
                    withAnimation(RemoteMotion.quickTap) {
                        scrollAxis = axis
                    }
                },
                onTwoFingerScroll: { command in
                    guard isEnabled else { return }
                    onDirection(command)
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: RemoteRadius.panel, style: .continuous))

            RoundedRectangle(cornerRadius: RemoteRadius.panel, style: .continuous)
                .fill(Color.white.opacity(isTouchingSwipeSurface ? 0.04 : 0))
                .allowsHitTesting(false)

            if tapPulse {
                Ellipse()
                    .fill(RemoteTheme.accentGlow.opacity(0.22))
                    .frame(width: 128, height: 88)
                    .blur(radius: 10)
                    .transition(.opacity.combined(with: .scale))
                    .allowsHitTesting(false)
            }

            TouchFieldFocusCore(isInteractive: isTouchingSwipeSurface)
                .allowsHitTesting(false)

            if isScrubbingSwipeSurface {
                VStack {
                    Spacer()
                    Label("Scrub Mode", systemImage: "goforward")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(RemoteTheme.textPrimary)
                        .padding(.horizontal, RemoteSpacing.xs)
                        .padding(.vertical, RemoteSpacing.xs)
                        .background(
                            Capsule(style: .continuous)
                                .fill(RemoteTheme.surfaceMuted.opacity(0.95))
                        )
                        .padding(.bottom, RemoteSpacing.sm)
                        .allowsHitTesting(false)
                }
            }

            if isTwoFingerScrolling && !isScrubbingSwipeSurface {
                VStack {
                    Spacer()
                    Label(scrollBadgeText, systemImage: scrollBadgeSymbol)
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(RemoteTheme.textPrimary)
                        .padding(.horizontal, RemoteSpacing.xs)
                        .padding(.vertical, RemoteSpacing.xs)
                        .background(
                            Capsule(style: .continuous)
                                .fill(RemoteTheme.surfaceMuted.opacity(0.95))
                        )
                        .padding(.bottom, RemoteSpacing.sm)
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
                    .padding(RemoteSpacing.sm)
                }
                .allowsHitTesting(false)
            }
            #endif
        }
        .frame(height: heroHeight)
        .clipShape(RoundedRectangle(cornerRadius: RemoteRadius.panel, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: RemoteRadius.panel, style: .continuous)
                .strokeBorder(RemoteTheme.strokeSoft, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.18), radius: 10, x: 0, y: 5)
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
            let side = min(proxy.size.width - 34, proxy.size.height - 34)
            let ringSize = max(216, side)
            let offset = ringSize * 0.285
            let directionWidth = ringSize * 0.31
            let directionHeight = ringSize * 0.20
            let centerSize = ringSize * 0.33

            ZStack {
                HeroControlFieldBackdrop(isInteractive: false, emphasizesCenter: false)
                    .padding(.horizontal, RemoteSpacing.xs)
                    .padding(.vertical, RemoteSpacing.sm)

                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color.white.opacity(0.08),
                                RemoteTheme.heroFieldCore.opacity(0.28),
                                .clear
                            ],
                            center: .center,
                            startRadius: 18,
                            endRadius: ringSize * 0.56
                        )
                    )
                    .frame(width: ringSize, height: ringSize)

                Circle()
                    .fill(
                        LinearGradient(
                            colors: [
                                RemoteTheme.surfaceRaised.opacity(0.92),
                                RemoteTheme.surfaceMuted.opacity(0.68)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: ringSize, height: ringSize)
                    .overlay(
                        Circle()
                            .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                    )
                    .overlay(
                        Circle()
                            .inset(by: ringSize * 0.16)
                            .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
                    )
                    .shadow(color: Color.black.opacity(0.24), radius: 18, x: 0, y: 12)

                Group {
                    Capsule(style: .continuous)
                        .fill(Color.white.opacity(0.04))
                        .frame(width: ringSize * 0.12, height: ringSize * 0.56)
                    Capsule(style: .continuous)
                        .fill(Color.white.opacity(0.04))
                        .frame(width: ringSize * 0.56, height: ringSize * 0.12)
                }

                directionButton(symbol: "chevron.up", width: directionWidth, height: directionHeight, direction: .up) {
                    onDirection(.up)
                }
                .offset(y: -offset)

                directionButton(symbol: "chevron.left", width: directionWidth, height: directionHeight, direction: .left) {
                    onDirection(.left)
                }
                .offset(x: -offset)

                directionButton(symbol: "chevron.right", width: directionWidth, height: directionHeight, direction: .right) {
                    onDirection(.right)
                }
                .offset(x: offset)

                directionButton(symbol: "chevron.down", width: directionWidth, height: directionHeight, direction: .down) {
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
        .frame(height: heroHeight)
        .clipShape(RoundedRectangle(cornerRadius: RemoteRadius.panel, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: RemoteRadius.panel, style: .continuous)
                .strokeBorder(RemoteTheme.strokeSoft, lineWidth: 1)
        )
        .onLongPressGesture(minimumDuration: 0.45) {
            guard isEnabled else { return }
            Haptics.tap()
            onOpenModes()
        }
    }

    private func directionButton(
        symbol: String,
        width: CGFloat,
        height: CGFloat,
        direction: CompassDirection,
        action: @escaping () -> Void
    ) -> some View {
        RepeatingCommandButton(action: {
            guard isEnabled else { return }
            action()
        }) {
            Image(systemName: symbol)
                .font(.system(size: min(width, height) * 0.42, weight: .bold))
                .foregroundStyle(Color.white)
                .frame(width: width, height: height)
        }
        .buttonStyle(HeroDirectionButtonStyle(direction: direction))
    }
}

private struct HeroDirectionButtonStyle: ButtonStyle {
    let direction: CompassDirection

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                RemoteTheme.keySoft.opacity(configuration.isPressed ? 0.98 : 0.92),
                                RemoteTheme.key.opacity(configuration.isPressed ? 0.92 : 0.84)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .strokeBorder(Color.white.opacity(configuration.isPressed ? 0.18 : 0.24), lineWidth: 1)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: directionHighlightColors(for: direction),
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .padding(1.2)
                    )
            )
            .scaleEffect(configuration.isPressed ? 0.965 : 1)
            .brightness(configuration.isPressed ? -0.04 : 0)
            .shadow(color: Color.black.opacity(configuration.isPressed ? 0.14 : 0.20), radius: configuration.isPressed ? 4 : 8, x: 0, y: configuration.isPressed ? 2 : 5)
            .animation(RemoteMotion.denseControl, value: configuration.isPressed)
    }
}

private struct HeroCenterButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [RemoteTheme.accentTop.opacity(0.68), RemoteTheme.accentBottom.opacity(0.62)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        Circle()
                            .strokeBorder(Color.white.opacity(0.28), lineWidth: 1)
                    )
            )
            .shadow(color: RemoteTheme.accentGlow.opacity(configuration.isPressed ? 0.18 : 0.28), radius: configuration.isPressed ? 10 : 18, x: 0, y: configuration.isPressed ? 4 : 10)
            .scaleEffect(configuration.isPressed ? 0.958 : 1)
            .brightness(configuration.isPressed ? -0.05 : 0)
            .animation(RemoteMotion.denseControl, value: configuration.isPressed)
    }
}

private enum CompassDirection {
    case up
    case down
    case left
    case right
}

private func directionHighlightColors(for direction: CompassDirection) -> [Color] {
    switch direction {
    case .up:
        return [Color.white.opacity(0.11), .clear, Color.black.opacity(0.08)]
    case .down:
        return [Color.white.opacity(0.04), .clear, Color.black.opacity(0.12)]
    case .left, .right:
        return [Color.white.opacity(0.08), .clear, Color.black.opacity(0.10)]
    }
}

private struct HeroControlFieldBackdrop: View {
    let isInteractive: Bool
    let emphasizesCenter: Bool

    var body: some View {
        RoundedRectangle(cornerRadius: RemoteRadius.panel, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [
                        RemoteTheme.heroFieldTop.opacity(isInteractive ? 0.96 : 0.88),
                        RemoteTheme.heroFieldBottom.opacity(0.98)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay(alignment: .top) {
                RoundedRectangle(cornerRadius: RemoteRadius.panel, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.08),
                                .clear
                            ],
                            startPoint: .top,
                            endPoint: .center
                        )
                    )
                    .mask(
                        RoundedRectangle(cornerRadius: RemoteRadius.panel, style: .continuous)
                    )
            }
            .overlay {
                if emphasizesCenter {
                    Ellipse()
                        .fill(
                            RadialGradient(
                                colors: [
                                    Color.white.opacity(isInteractive ? 0.05 : 0.03),
                                    .clear
                                ],
                                center: .center,
                                startRadius: 8,
                                endRadius: 180
                            )
                        )
                        .padding(.horizontal, 40)
                        .padding(.vertical, 28)
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: RemoteRadius.panel, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                RemoteTheme.glassTop.opacity(0.75),
                                Color.white.opacity(0.03),
                                RemoteTheme.glassBottom.opacity(0.9)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
    }
}

private struct PrecisionGuideMarks: View {
    let isActive: Bool

    var body: some View {
        ZStack {
            ForEach([-1, 1], id: \.self) { sign in
                Capsule(style: .continuous)
                    .fill(Color.white.opacity(isActive ? 0.10 : 0.05))
                    .frame(width: 1.5, height: 44)
                    .offset(x: CGFloat(sign) * 78)

                Capsule(style: .continuous)
                    .fill(Color.white.opacity(isActive ? 0.10 : 0.05))
                    .frame(width: 44, height: 1.5)
                    .offset(y: CGFloat(sign) * 52)
            }

            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color.white.opacity(isActive ? 0.08 : 0.04), lineWidth: 1)
                .frame(width: 172, height: 96)
        }
        .blur(radius: isActive ? 0.2 : 0.6)
        .animation(RemoteMotion.quickTap, value: isActive)
    }
}

private struct TouchFieldFocusCore: View {
    let isInteractive: Bool

    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(Color.white.opacity(isInteractive ? 0.18 : 0.10), lineWidth: 1)
                .frame(width: isInteractive ? 66 : 58, height: isInteractive ? 66 : 58)
            Circle()
                .fill(Color.white.opacity(isInteractive ? 0.08 : 0.04))
                .frame(width: isInteractive ? 40 : 34, height: isInteractive ? 40 : 34)
            Circle()
                .fill(RemoteTheme.accentGlow.opacity(isInteractive ? 0.22 : 0.10))
                .frame(width: isInteractive ? 12 : 8, height: isInteractive ? 12 : 8)
                .blur(radius: isInteractive ? 2 : 0.8)
        }
        .animation(RemoteMotion.denseControl, value: isInteractive)
    }
}

private struct HeroSwipePadSurface: UIViewRepresentable {
    let onPointerDelta: (CGSize, TimeInterval) -> Void
    let onSelect: () -> Void
    let onTouchDown: () -> Void
    let onTouchStateChanged: (Bool) -> Void
    let onScrubStateChanged: (Bool) -> Void
    let onScrollStateChanged: (Bool) -> Void
    let onScrubCommand: (TVCommand) -> Void
    let smartPlaybackControlEnabled: Bool
    let playbackLikelyActive: Bool
    let interactionSurfaceKind: TrackpadScrollSurfaceKind
    let cursorProfile: TrackpadCursorProfile
    let onInputPipelineMetrics: (TVPointerInputMetrics) -> Void
    let onCursorDebugSnapshot: (TrackpadCursorEngine.DebugSnapshot) -> Void
    let onScrollAxisChanged: (TrackpadScrollEngine.Axis?) -> Void
    let onTwoFingerScroll: (TVCommand) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> UIView {
        let view = UIView(frame: .zero)
        view.backgroundColor = .clear

        let cursorThresholds = CursorInputThresholds()
        let scrubLongPressDuration = cursorThresholds.scrubLongPressMs / 1_000.0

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
        scrubLongPress.allowableMovement = cursorThresholds.scrubActivationMovementAllowance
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
        context.coordinator.updateInteractionSurfaceKind(interactionSurfaceKind)
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var parent: HeroSwipePadSurface

        private let cursorEngine: TrackpadCursorEngine
        private let inputPipeline: TrackpadInputPipeline
        private var inputEngine: CursorInputEngine
        private var scrollEngine = TrackpadScrollEngine()
        private var activeProfile: TrackpadCursorProfile
        private var activeSurfaceKind: TrackpadScrollSurfaceKind
        private var smartPlaybackEnabled: Bool
        private var isTouchActive = false
        private var isOneFingerPanning = false
        private var lastTouchLocation: CGPoint?
        private var scheduledScrollMomentum: [DispatchWorkItem] = []
        private var isTwoFingerScrolling = false

        init(parent: HeroSwipePadSurface) {
            self.parent = parent
            activeProfile = parent.cursorProfile
            activeSurfaceKind = parent.interactionSurfaceKind
            smartPlaybackEnabled = parent.smartPlaybackControlEnabled
            cursorEngine = TrackpadCursorEngine(tuning: parent.cursorProfile.tuning)
            inputPipeline = TrackpadInputPipeline()
            inputEngine = CursorInputEngine()
            inputEngine.smartPlaybackControlEnabled = parent.smartPlaybackControlEnabled
            inputEngine.playbackLikelyActive = parent.playbackLikelyActive
            scrollEngine.updateConfiguration(parent.interactionSurfaceKind.scrollConfiguration)
            super.init()
            refreshPipelineOutputs()
            inputPipeline.setSmartPlaybackEnabled(parent.smartPlaybackControlEnabled)
        }

        deinit {
            cancelScrollMomentum()
            inputPipeline.invalidate()
        }

        func updateProfile(_ profile: TrackpadCursorProfile) {
            guard profile != activeProfile else { return }
            activeProfile = profile
            cursorEngine.updateTuning(profile.tuning)
        }

        func updateInteractionSurfaceKind(_ kind: TrackpadScrollSurfaceKind) {
            guard kind != activeSurfaceKind else { return }
            activeSurfaceKind = kind
            scrollEngine.updateConfiguration(kind.scrollConfiguration)
            parent.onScrollAxisChanged(nil)
        }

        func updateSmartPlaybackControlEnabled(_ enabled: Bool) {
            smartPlaybackEnabled = enabled
            inputEngine.smartPlaybackControlEnabled = enabled
            inputPipeline.setSmartPlaybackEnabled(enabled)
            if !enabled {
                cancelScrollMomentum()
                setTwoFingerScrolling(false)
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
            isTouchStateRecognizer(gestureRecognizer) || isTouchStateRecognizer(otherGestureRecognizer)
        }

        private func isTouchStateRecognizer(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let recognizer = gestureRecognizer as? UILongPressGestureRecognizer else { return false }
            return recognizer.minimumPressDuration == 0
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
                cancelScrollMomentum()
                setTwoFingerScrolling(false)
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
            guard !isOneFingerPanning else { return }

            let now = ProcessInfo.processInfo.systemUptime
            switch recognizer.state {
            case .began:
                cancelScrollMomentum()
                setTwoFingerScrolling(false)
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
                cancelScrollMomentum()
                scrollEngine.beginGesture()
                parent.onScrollAxisChanged(nil)
                setTwoFingerScrolling(true)
            case .changed:
                if inputEngine.state == .scrubbing {
                    return
                }
                let delta = recognizer.translation(in: recognizer.view)
                let velocity = recognizer.velocity(in: recognizer.view)
                recognizer.setTranslation(.zero, in: recognizer.view)
                let result = scrollEngine.update(delta: delta, velocity: velocity)
                if let axis = result.axisJustLocked {
                    Haptics.tap()
                    parent.onScrollAxisChanged(axis)
                }
                dispatchScrollCommands(result.commands)
            case .ended, .cancelled, .failed:
                let velocity = recognizer.velocity(in: recognizer.view)
                let result = scrollEngine.endGesture(velocity: velocity)
                dispatchScrollCommands(result.immediateCommands)
                scheduleScrollMomentum(result.momentumCommands)
                parent.onScrollAxisChanged(nil)
                setTwoFingerScrolling(false)
            default:
                break
            }
        }

        private func dispatchScrollCommands(_ commands: [TVCommand]) {
            guard !commands.isEmpty else { return }
            for command in commands {
                parent.onTwoFingerScroll(command)
            }
        }

        private func scheduleScrollMomentum(_ commands: [TrackpadScrollEngine.ScheduledCommand]) {
            guard !commands.isEmpty else { return }

            for scheduled in commands {
                var workItem: DispatchWorkItem?
                workItem = DispatchWorkItem { [weak self] in
                    self?.parent.onTwoFingerScroll(scheduled.command)
                    if let workItem {
                        self?.scheduledScrollMomentum.removeAll { $0 === workItem }
                    }
                }
                guard let workItem else { continue }
                scheduledScrollMomentum.append(workItem)
                DispatchQueue.main.asyncAfter(deadline: .now() + (scheduled.delayMs / 1_000.0), execute: workItem)
            }
        }

        private func cancelScrollMomentum() {
            scheduledScrollMomentum.forEach { $0.cancel() }
            scheduledScrollMomentum.removeAll(keepingCapacity: true)
        }

        private func setTwoFingerScrolling(_ isActive: Bool) {
            guard isTwoFingerScrolling != isActive else { return }
            isTwoFingerScrolling = isActive
            parent.onScrollStateChanged(isActive)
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
