import SwiftUI

struct MoreControlsSheet: View {
    @ObservedObject var viewModel: TVRemoteAppViewModel
    @Binding var usesSwipePad: Bool
    let openAdvanced: () -> Void

    @Environment(\.dismiss) private var dismiss

    private let macroColumns = [
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8)
    ]

    private var isProMode: Bool {
        viewModel.isProModeActive
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 14) {
                    controlModeCard
                    quickAccessCard
                    if isProMode {
                        appProfileCard
                        scenesCard
                        voiceAndCommandCard
                        reliabilityCard
                    } else {
                        simpleModeUpgradeCard
                    }
                }
                .padding(16)
            }
            .background(RemoteTheme.backgroundMid.ignoresSafeArea())
            .navigationTitle(viewModel.isSimpleModeActive ? "Enhance" : "More Controls")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.fraction(0.44), .medium, .large])
        .presentationDragIndicator(.visible)
    }

    private var simpleModeUpgradeCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .foregroundStyle(RemoteTheme.accentSoft)
                Text("Pro Mode")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(RemoteTheme.textPrimary)
            }

            Text(viewModel.premiumInlinePitchText)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(RemoteTheme.textSecondary)

            Text(viewModel.premiumSimpleModeGuaranteeText)
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundStyle(RemoteTheme.textSecondary.opacity(0.88))

            HStack(spacing: 8) {
                Button(viewModel.canUseProMode ? "Enable Pro Mode" : "Upgrade to Pro") {
                    Haptics.tap()
                    if viewModel.canUseProMode {
                        viewModel.setAppMode(.pro)
                    } else {
                        viewModel.presentPremiumPaywall(source: "pro_mode")
                    }
                }
                .buttonStyle(MoreAccentButtonStyle())

                Button("Stay Simple") {
                    Haptics.tap()
                    viewModel.setAppMode(.simple)
                }
                .buttonStyle(MoreButtonStyle())
            }
        }
        .cardContainer()
    }

    private var controlModeCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Control Mode")
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(RemoteTheme.textPrimary)

            Picker(
                "",
                selection: Binding(
                    get: { usesSwipePad },
                    set: { usesSwipePad = $0 }
                )
            ) {
                Text("Swipe").tag(true)
                Text("Ring").tag(false)
            }
            .pickerStyle(.segmented)

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text("Trackpad Feel")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(RemoteTheme.textPrimary)
                    Spacer()
                    Text(viewModel.selectedTrackpadProfileLabel)
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundStyle(RemoteTheme.textSecondary)
                }

                Picker(
                    "Trackpad Feel",
                    selection: Binding(
                        get: { viewModel.selectedTrackpadProfile },
                        set: { viewModel.setSelectedTrackpadProfile($0) }
                    )
                ) {
                    ForEach(viewModel.trackpadProfileOptions) { profile in
                        Text(profile.title).tag(profile)
                    }
                }
                .pickerStyle(.segmented)
            }

            Toggle("Phone Buttons for TV Volume", isOn: Binding(
                get: { viewModel.phoneButtonsTVVolumeEnabled },
                set: { viewModel.setPhoneButtonsTVVolumeEnabled($0) }
            ))
            .font(.system(size: 12, weight: .semibold, design: .rounded))
            .tint(RemoteTheme.accent)

            Toggle("Smart Playback Control", isOn: Binding(
                get: { viewModel.smartPlaybackControlEnabled },
                set: { viewModel.setSmartPlaybackControlEnabled($0) }
            ))
            .font(.system(size: 12, weight: .semibold, design: .rounded))
            .tint(RemoteTheme.accent)

            Toggle("App/Input Lock", isOn: Binding(
                get: { viewModel.isAppInputLockEnabled },
                set: { viewModel.setAppInputLockEnabled($0) }
            ))
            .font(.system(size: 12, weight: .semibold, design: .rounded))
            .tint(RemoteTheme.accent)

            Toggle("Caregiver Mode", isOn: Binding(
                get: { viewModel.isCaregiverModeEnabled },
                set: { viewModel.setCaregiverModeEnabled($0) }
            ))
            .font(.system(size: 12, weight: .semibold, design: .rounded))
            .tint(RemoteTheme.accent)
        }
        .cardContainer()
    }

    private var appProfileCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text("App Profile")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(RemoteTheme.textPrimary)
                Spacer()
                Text("Timing \(viewModel.selectedAppMacroTimingLabel)")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(RemoteTheme.textSecondary)
            }

            Picker(
                "Profile",
                selection: Binding(
                    get: { viewModel.selectedAppProfile },
                    set: { viewModel.setSelectedAppProfile($0) }
                )
            ) {
                ForEach(viewModel.appProfileSelections) { selection in
                    Text(selection.title).tag(selection)
                }
            }
            .pickerStyle(.menu)
            .tint(RemoteTheme.textPrimary)

            Picker(
                "Timing",
                selection: Binding(
                    get: { viewModel.selectedAppMacroTiming },
                    set: { viewModel.setSelectedAppMacroTiming($0) }
                )
            ) {
                ForEach(viewModel.appMacroTimingOptions) { timing in
                    Text(timing.title).tag(timing)
                }
            }
            .pickerStyle(.segmented)

            if viewModel.appAwareControls.isEmpty {
                Text("No app macro actions available yet.")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(RemoteTheme.textSecondary)
            } else {
                LazyVGrid(columns: macroColumns, spacing: 8) {
                    ForEach(Array(viewModel.appAwareControls.prefix(4))) { macro in
                        Button {
                            Haptics.tap()
                            viewModel.runAppProfileMacro(macro)
                        } label: {
                            Label(macro.title, systemImage: macro.iconSystemName)
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .frame(maxWidth: .infinity, minHeight: 42)
                        }
                        .buttonStyle(macro.isAccent ? AnyButtonStyle(MoreAccentButtonStyle()) : AnyButtonStyle(MoreButtonStyle()))
                        .disabled(!viewModel.supportsControls || viewModel.isRunningAppProfileMacro)
                    }
                }
            }

            if viewModel.isRunningAppProfileMacro {
                HStack(spacing: 6) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Running macro...")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(RemoteTheme.textSecondary)
                }
            }
        }
        .cardContainer()
    }

    private var quickAccessCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Quick Access")
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(RemoteTheme.textPrimary)

            HStack(spacing: 8) {
                smallActionButton("Apps", systemImage: "square.grid.2x2.fill") {
                    viewModel.isQuickLaunchSheetPresented = true
                }
                smallActionButton("Inputs", systemImage: "rectangle.connected.to.line.below") {
                    viewModel.presentInputPicker()
                }
                smallActionButton("Scenes", systemImage: "sparkles.tv.fill") {
                    viewModel.presentSmartSceneComposer()
                }
                smallActionButton("TVs", systemImage: "tv") {
                    viewModel.isDevicePickerPresented = true
                }
            }
        }
        .cardContainer()
    }

    private var scenesCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Smart Scenes")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(RemoteTheme.textPrimary)
                Spacer()
                Text(viewModel.smartScenesUsageSummary)
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(RemoteTheme.textSecondary)
            }

            if viewModel.smartScenes.isEmpty {
                Button {
                    Haptics.tap()
                    viewModel.presentSmartSceneComposer()
                } label: {
                    Label("Create Scene", systemImage: "plus.circle.fill")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(MoreButtonStyle())
            } else {
                ForEach(viewModel.smartScenes.prefix(3)) { scene in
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
                    .buttonStyle(MoreButtonStyle())
                    .disabled(viewModel.isRunningSmartScene)
                }
            }
        }
        .cardContainer()
    }

    private var voiceAndCommandCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Voice & Commands")
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(RemoteTheme.textPrimary)

            HStack(spacing: 8) {
                Button(viewModel.isVoiceListening ? "Stop Talk" : "Talk") {
                    Haptics.tap()
                    viewModel.toggleVoiceCapture()
                }
                .buttonStyle(viewModel.isVoiceListening ? AnyButtonStyle(MoreAccentButtonStyle()) : AnyButtonStyle(MoreButtonStyle()))

                Button("Send Voice") {
                    Haptics.tap()
                    viewModel.sendVoiceTranscriptToTV()
                }
                .buttonStyle(MoreButtonStyle())
                .disabled(!viewModel.canSendVoiceTranscript)

                Button("Clear") {
                    Haptics.tap()
                    viewModel.clearVoiceTranscript()
                }
                .buttonStyle(MoreButtonStyle())
                .disabled(viewModel.voiceTranscript.isEmpty)
            }

            TextField("Type command: open YouTube TV, volume up...", text: $viewModel.plainCommandText)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.black.opacity(0.18))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(RemoteTheme.stroke, lineWidth: 1)
                        )
                )

            Button("Run Command") {
                Haptics.tap()
                viewModel.runPlainEnglishCommandFromTextField()
            }
            .buttonStyle(MoreButtonStyle())
            .disabled(viewModel.plainCommandText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

            HStack(spacing: 8) {
                Button("Reconnect") {
                    Haptics.tap()
                    viewModel.reconnectCurrentTV()
                }
                .buttonStyle(MoreButtonStyle())

                Button("Fix My TV") {
                    Haptics.tap()
                    viewModel.runFixMyTVWorkflow()
                }
                .buttonStyle(MoreButtonStyle())

                Button("Advanced Workspace") {
                    Haptics.tap()
                    dismiss()
                    openAdvanced()
                }
                .buttonStyle(MoreAccentButtonStyle())
            }
        }
        .cardContainer()
    }

    private var reliabilityCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Power & Reliability")
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(RemoteTheme.textPrimary)

            HStack(spacing: 8) {
                Button("Power On") {
                    Haptics.tap()
                    viewModel.powerOnTV()
                }
                .buttonStyle(MoreButtonStyle())
                .disabled(!viewModel.canAttemptPowerOn)

                Button("Power Off") {
                    Haptics.tap()
                    viewModel.powerOffTV()
                }
                .buttonStyle(MoreAccentButtonStyle())
                .disabled(!viewModel.supportsPowerControls)
            }

            Text(viewModel.connectionState.detailCopy)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(RemoteTheme.textSecondary)
                .lineLimit(2)

            if !viewModel.hasMacroShortcutsAccess {
                Button("Upgrade to Pro") {
                    Haptics.tap()
                    viewModel.presentPremiumPaywall(source: "more_controls")
                }
                .buttonStyle(MoreAccentButtonStyle())
            }
        }
        .cardContainer()
    }

    private func smallActionButton(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            VStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(.system(size: 15, weight: .semibold))
                Text(title)
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(MoreButtonStyle())
    }
}

private struct MoreButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(RemoteTheme.textPrimary)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(RemoteTheme.key.opacity(0.94))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
                    )
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .brightness(configuration.isPressed ? -0.04 : 0)
            .animation(.spring(response: 0.2, dampingFraction: 0.84), value: configuration.isPressed)
    }
}

private struct MoreAccentButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(RemoteTheme.textPrimary)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [RemoteTheme.accentTop.opacity(0.72), RemoteTheme.accentBottom.opacity(0.72)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.22), lineWidth: 1)
                    )
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .brightness(configuration.isPressed ? -0.04 : 0)
            .animation(.spring(response: 0.2, dampingFraction: 0.84), value: configuration.isPressed)
    }
}

private extension View {
    func cardContainer() -> some View {
        padding(14)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(RemoteTheme.cardStrong.opacity(0.92))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(RemoteTheme.stroke, lineWidth: 1)
                    )
            )
    }
}

private struct AnyButtonStyle: ButtonStyle {
    private let makeBodyClosure: (Configuration) -> AnyView

    init<S: ButtonStyle>(_ style: S) {
        makeBodyClosure = { configuration in
            AnyView(style.makeBody(configuration: configuration))
        }
    }

    func makeBody(configuration: Configuration) -> some View {
        makeBodyClosure(configuration)
    }
}
