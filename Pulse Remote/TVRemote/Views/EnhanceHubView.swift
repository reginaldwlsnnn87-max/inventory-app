import SwiftUI

struct EnhanceHubView: View {
    @ObservedObject var viewModel: TVRemoteAppViewModel
    let openDevices: () -> Void

    private let macroColumns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                headerCard
                if viewModel.supportsControls || !viewModel.continueWatchingItems.isEmpty {
                    currentActivityCard
                }
                appAwareCard
                scenesCard
                talkToTVCard
                reliabilityCard
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
        .background(RemoteTheme.background.ignoresSafeArea())
        .navigationTitle("Controls")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(viewModel.isProModeActive ? "Pro Mode Active" : "Simple Mode")
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(RemoteTheme.textPrimary)

            Text(viewModel.appModeHintText)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(RemoteTheme.textSecondary)

            if !viewModel.canUseProMode {
                Text(viewModel.premiumInlinePitchText)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(RemoteTheme.textSecondary)
            }

            HStack(spacing: 8) {
                Button(viewModel.canUseProMode ? (viewModel.isProModeActive ? "Use Simple Mode" : "Enable Pro Mode") : "Upgrade to Pro") {
                    Haptics.tap()
                    if viewModel.canUseProMode {
                        viewModel.setAppMode(viewModel.isProModeActive ? .simple : .pro)
                    } else {
                        viewModel.presentPremiumPaywall(source: "enhance_tab")
                    }
                }
                .buttonStyle(EnhancePrimaryButtonStyle())

                Button("Manage TVs") {
                    Haptics.tap()
                    openDevices()
                }
                .buttonStyle(EnhanceSecondaryButtonStyle())
            }
        }
        .enhanceCard()
    }

    private var appAwareCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("App-Aware Controls")
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(RemoteTheme.textPrimary)

            if !viewModel.featureGate.isEnabled(.appAwareControls) {
                lockedFeatureCopy(
                    "Skip Intro, Guide, and app shortcuts per streaming app.",
                    source: "enhance_app_aware"
                )
            } else if viewModel.appAwareControls.isEmpty {
                Text("Open a streaming app on TV to load contextual controls.")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(RemoteTheme.textSecondary)
            } else {
                LazyVGrid(columns: macroColumns, spacing: 10) {
                    ForEach(Array(viewModel.appAwareControls.prefix(4))) { macro in
                        Button {
                            Haptics.tap()
                            viewModel.runAppProfileMacro(macro)
                        } label: {
                            Label(macro.title, systemImage: macro.iconSystemName)
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .buttonStyle(macro.isAccent ? AnyButtonStyle(EnhancePrimaryButtonStyle()) : AnyButtonStyle(EnhanceSecondaryButtonStyle()))
                        .disabled(!viewModel.supportsControls || viewModel.isRunningAppProfileMacro || !macro.isAvailable)
                        .opacity(macro.isAvailable ? 1 : 0.42)
                    }
                }

                if let summary = viewModel.quickActionAvailabilitySummary {
                    Text(summary)
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundStyle(RemoteTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .enhanceCard()
    }

    private var currentActivityCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Activity")
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(RemoteTheme.textPrimary)

            if viewModel.supportsControls {
                LivePreviewBannerView(preview: viewModel.livePreviewState)
            }

            if !viewModel.continueWatchingItems.isEmpty {
                ContinueWatchingDashboardView(
                    items: viewModel.continueWatchingItems,
                    onResume: { item in
                        viewModel.resumeContinueWatching(item)
                    }
                )
            } else if !viewModel.supportsControls {
                Text("Connect to a TV to restore recent playback shortcuts.")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(RemoteTheme.textSecondary)
            }
        }
        .enhanceCard()
    }

    private var scenesCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Smart Scenes")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(RemoteTheme.textPrimary)
                Spacer()
                Text(viewModel.smartScenesUsageSummary)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(RemoteTheme.textSecondary)
            }

            if !viewModel.featureGate.isEnabled(.smartScenes) {
                lockedFeatureCopy(
                    "Save your routines as one-tap scene buttons.",
                    source: "enhance_scenes"
                )
            } else if viewModel.smartScenes.isEmpty {
                Button("Create First Scene") {
                    Haptics.tap()
                    viewModel.presentSmartSceneComposer()
                }
                .buttonStyle(EnhanceSecondaryButtonStyle())
            } else {
                ForEach(Array(viewModel.smartScenes.prefix(3))) { scene in
                    Button {
                        Haptics.tap()
                        viewModel.runSmartScene(scene)
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: scene.iconSystemName)
                            Text(scene.name)
                                .lineLimit(1)
                            Spacer()
                            Text("Run")
                                .font(.system(size: 10, weight: .semibold, design: .rounded))
                        }
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .frame(maxWidth: .infinity, minHeight: 42)
                    }
                    .buttonStyle(EnhanceSecondaryButtonStyle())
                    .disabled(viewModel.isRunningSmartScene)
                }
            }
        }
        .enhanceCard()
    }

    private var talkToTVCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Talk to TV")
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(RemoteTheme.textPrimary)

            if !viewModel.featureGate.isEnabled(.talkToTV) {
                lockedFeatureCopy(
                    "Dictate text and send it to the active TV text field.",
                    source: "enhance_talk_to_tv"
                )
            } else {
                Text(viewModel.voiceStatusMessage)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(RemoteTheme.textSecondary)

                HStack(spacing: 8) {
                    Button(viewModel.isVoiceListening ? "Stop Listening" : "Start Talk") {
                        Haptics.tap()
                        viewModel.toggleVoiceCapture()
                    }
                    .buttonStyle(viewModel.isVoiceListening ? AnyButtonStyle(EnhancePrimaryButtonStyle()) : AnyButtonStyle(EnhanceSecondaryButtonStyle()))

                    Button("Send") {
                        Haptics.tap()
                        viewModel.sendVoiceTranscriptToTV()
                    }
                    .buttonStyle(EnhanceSecondaryButtonStyle())
                    .disabled(viewModel.voiceTranscript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .enhanceCard()
    }

    private var reliabilityCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Reliability")
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(RemoteTheme.textPrimary)

            Text(viewModel.reliabilityHeadline)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(RemoteTheme.textPrimary)

            Text(viewModel.reliabilityDetail)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(RemoteTheme.textSecondary)

            Button("Open Diagnostics") {
                Haptics.tap()
                openDevices()
            }
            .buttonStyle(EnhanceSecondaryButtonStyle())
        }
        .enhanceCard()
        .opacity(viewModel.featureGate.isEnabled(.reliabilityInsights) ? 1 : 0.75)
        .overlay(alignment: .topTrailing) {
            if !viewModel.featureGate.isEnabled(.reliabilityInsights) {
                lockedPill
            }
        }
    }

    @ViewBuilder
    private func lockedFeatureCopy(_ text: String, source: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(text)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(RemoteTheme.textSecondary)
            Button("Unlock with Pro") {
                Haptics.tap()
                viewModel.presentPremiumPaywall(source: source)
            }
            .buttonStyle(EnhancePrimaryButtonStyle())
        }
    }

    private var lockedPill: some View {
        Text("Pro")
            .font(.system(size: 10, weight: .bold, design: .rounded))
            .foregroundStyle(RemoteTheme.accentSoft)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                Capsule(style: .continuous)
                    .fill(RemoteTheme.accent.opacity(0.20))
            )
            .padding(.top, 10)
            .padding(.trailing, 10)
    }
}

private extension View {
    func enhanceCard() -> some View {
        self
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(RemoteTheme.cardStrong.opacity(0.95))
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(RemoteTheme.stroke, lineWidth: 1)
                    )
            )
    }
}

private struct EnhanceSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .bold, design: .rounded))
            .foregroundStyle(RemoteTheme.textPrimary)
            .frame(maxWidth: .infinity, minHeight: 42)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(RemoteTheme.key)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(RemoteTheme.stroke, lineWidth: 1)
                    )
            )
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
    }
}

private struct AnyButtonStyle: ButtonStyle {
    private let makeBodyBlock: (Configuration) -> AnyView

    init<S: ButtonStyle>(_ style: S) {
        makeBodyBlock = { configuration in
            AnyView(style.makeBody(configuration: configuration))
        }
    }

    func makeBody(configuration: Configuration) -> some View {
        makeBodyBlock(configuration)
    }
}

private struct EnhancePrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .bold, design: .rounded))
            .foregroundStyle(RemoteTheme.textPrimary)
            .frame(maxWidth: .infinity, minHeight: 42)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [RemoteTheme.accentTop, RemoteTheme.accentBottom],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
                    )
            )
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .shadow(color: RemoteTheme.accentGlow.opacity(0.34), radius: 8, x: 0, y: 4)
    }
}
