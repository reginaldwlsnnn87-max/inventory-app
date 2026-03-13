import SwiftUI

struct MoreControlsSheet: View {
    @ObservedObject var viewModel: TVRemoteAppViewModel
    @Binding var usesSwipePad: Bool
    let openAdvanced: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var showPowerActions = false

    private var isProMode: Bool {
        viewModel.isProModeActive
    }

    private var shortcutColumns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 10), count: horizontalSizeClass == .regular ? 3 : 2)
    }

    private var macroColumns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 10), count: horizontalSizeClass == .regular ? 3 : 2)
    }

    private var voiceColumns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 8), count: horizontalSizeClass == .regular ? 3 : 2)
    }

    private var sectionSpacing: CGFloat {
        horizontalSizeClass == .regular ? 24 : 20
    }

    private var contentHorizontalPadding: CGFloat {
        horizontalSizeClass == .regular ? 22 : 16
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: sectionSpacing) {
                    overviewSection
                    accessSection
                    interactionSection

                    if isProMode {
                        appControlsSection
                        automationSection
                    } else {
                        simpleModeUpgradeSection
                    }

                    supportSection
                }
                .padding(.horizontal, contentHorizontalPadding)
                .padding(.top, 12)
                .padding(.bottom, horizontalSizeClass == .regular ? 34 : 28)
            }
            .background(RemoteTheme.backgroundTop.ignoresSafeArea())
            .navigationTitle("Controls")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.fraction(0.42), .medium, .large])
        .presentationDragIndicator(.visible)
        .confirmationDialog("Power", isPresented: $showPowerActions) {
            if viewModel.canAttemptPowerOn {
                Button("Power On") {
                    Haptics.tap()
                    viewModel.powerOnTV()
                }
            }
            if viewModel.supportsPowerControls {
                Button("Power Off", role: .destructive) {
                    Haptics.tap()
                    viewModel.powerOffTV()
                }
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    private var overviewSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Everything beyond the core remote lives here.")
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(RemoteTheme.textPrimary)

            Text("Keep the main screen clean. Pull up deeper controls only when you need them.")
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(RemoteTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ControlsInfoPill(label: viewModel.activeDeviceDisplayName, systemImage: "tv")
                    ControlsInfoPill(
                        label: viewModel.statusText,
                        systemImage: "dot.radiowaves.left.and.right",
                        tint: viewModel.connectionState.statusColor
                    )
                    ControlsInfoPill(
                        label: usesSwipePad ? "Swipe" : "Ring",
                        systemImage: usesSwipePad ? "hand.draw" : "circle.grid.cross"
                    )
                    ControlsInfoPill(
                        label: viewModel.selectedTrackpadProfileLabel,
                        systemImage: "dial.medium"
                    )
                }
                .padding(.vertical, 2)
            }
        }
        .padding(.horizontal, 2)
    }

    private var accessSection: some View {
        ControlsPanelSection(
            title: "Access",
            subtitle: "Open the things that change what your TV does, not how the remote feels."
        ) {
            LazyVGrid(columns: shortcutColumns, spacing: 10) {
                shortcutTile("Apps", systemImage: "square.grid.2x2.fill") {
                    viewModel.isQuickLaunchSheetPresented = true
                }
                shortcutTile("Inputs", systemImage: "rectangle.connected.to.line.below") {
                    viewModel.presentInputPicker()
                }
                shortcutTile("Scenes", systemImage: "sparkles.tv.fill") {
                    viewModel.presentSmartSceneComposer()
                }
                shortcutTile("TVs", systemImage: "tv") {
                    viewModel.isDevicePickerPresented = true
                }
                shortcutTile("Power", systemImage: "power", accent: true) {
                    showPowerActions = true
                }
                shortcutTile("Advanced", systemImage: "slider.horizontal.3") {
                    dismiss()
                    openAdvanced()
                }
            }
        }
    }

    private var interactionSection: some View {
        ControlsPanelSection(
            title: "Interaction",
            subtitle: "Tune how Pulse behaves in your hand."
        ) {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    sectionMiniHeader("Primary Control")
                    Picker(
                        "Primary Control",
                        selection: Binding(
                            get: { usesSwipePad },
                            set: { usesSwipePad = $0 }
                        )
                    ) {
                        Text("Swipe").tag(true)
                        Text("Ring").tag(false)
                    }
                    .pickerStyle(.segmented)
                }

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        sectionMiniHeader("Trackpad Feel")
                        Spacer(minLength: 0)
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

                VStack(spacing: 0) {
                    toggleRow(
                        title: "Phone Buttons for TV Volume",
                        subtitle: "Use iPhone volume buttons while Pulse is open.",
                        isOn: Binding(
                            get: { viewModel.phoneButtonsTVVolumeEnabled },
                            set: { viewModel.setPhoneButtonsTVVolumeEnabled($0) }
                        )
                    )
                    dividerLine
                    toggleRow(
                        title: "Smart Playback Control",
                        subtitle: "Prefer safer playback-aware cursor behavior.",
                        isOn: Binding(
                            get: { viewModel.smartPlaybackControlEnabled },
                            set: { viewModel.setSmartPlaybackControlEnabled($0) }
                        )
                    )
                    dividerLine
                    toggleRow(
                        title: "App/Input Lock",
                        subtitle: "Prevent accidental app launches and input changes.",
                        isOn: Binding(
                            get: { viewModel.isAppInputLockEnabled },
                            set: { viewModel.setAppInputLockEnabled($0) }
                        )
                    )
                    dividerLine
                    toggleRow(
                        title: "Caregiver Mode",
                        subtitle: "Expose a simpler remote for shared use.",
                        isOn: Binding(
                            get: { viewModel.isCaregiverModeEnabled },
                            set: { viewModel.setCaregiverModeEnabled($0) }
                        )
                    )
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(RemoteTheme.surfaceMuted.opacity(0.24))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(RemoteTheme.strokeSoft.opacity(0.66), lineWidth: 1)
                        )
                )
            }
        }
    }

    private var appControlsSection: some View {
        ControlsPanelSection(
            title: "App Controls",
            subtitle: "Only verified actions stay active. Unsafe shortcuts stay disabled."
        ) {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        sectionMiniHeader("Profile")
                        Spacer(minLength: 0)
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
                    }

                    HStack(spacing: 8) {
                        sectionMiniHeader("Timing")
                        Spacer(minLength: 0)
                        Text(viewModel.selectedAppMacroTimingLabel)
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundStyle(RemoteTheme.textSecondary)
                    }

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
                }

                if viewModel.appAwareControls.isEmpty {
                    mutedMessage("No profile actions are available yet for the current app context.")
                } else {
                    LazyVGrid(columns: macroColumns, spacing: 10) {
                        ForEach(Array(viewModel.appAwareControls.prefix(6))) { macro in
                            Button {
                                Haptics.tap()
                                viewModel.runAppProfileMacro(macro)
                            } label: {
                                VStack(alignment: .leading, spacing: 8) {
                                    Image(systemName: macro.iconSystemName)
                                        .font(.system(size: 15, weight: .semibold))
                                    Text(macro.title)
                                        .font(.system(size: 11, weight: .bold, design: .rounded))
                                        .multilineTextAlignment(.leading)
                                        .lineLimit(2)
                                    Spacer(minLength: 0)
                                }
                                .frame(maxWidth: .infinity, minHeight: 74, alignment: .leading)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                            }
                            .buttonStyle(macro.isAccent ? AnyButtonStyle(PanelAccentButtonStyle()) : AnyButtonStyle(PanelTileStyle()))
                            .disabled(!viewModel.supportsControls || viewModel.isRunningAppProfileMacro || !macro.isAvailable)
                            .opacity(macro.isAvailable ? 1 : 0.42)
                        }
                    }
                }

                if let summary = viewModel.quickActionAvailabilitySummary {
                    mutedMessage(summary)
                }

                if viewModel.isRunningAppProfileMacro {
                    HStack(spacing: 6) {
                        ProgressView()
                            .controlSize(.small)
                        Text("Running app action…")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(RemoteTheme.textSecondary)
                    }
                }
            }
        }
    }

    private var automationSection: some View {
        ControlsPanelSection(
            title: "Scenes & Commands",
            subtitle: "Power tools stay grouped here so the main remote remains calm."
        ) {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        sectionMiniHeader("Scenes")
                        Spacer(minLength: 0)
                        Text(viewModel.smartScenesUsageSummary)
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundStyle(RemoteTheme.textSecondary)
                    }

                    if viewModel.smartScenes.isEmpty {
                        sheetActionButton("Create Scene", systemImage: "plus.circle.fill", accent: true) {
                            viewModel.presentSmartSceneComposer()
                        }
                    } else {
                        ForEach(viewModel.smartScenes.prefix(3)) { scene in
                            Button {
                                Haptics.tap()
                                viewModel.runSmartScene(scene)
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: scene.iconSystemName)
                                        .font(.system(size: 14, weight: .semibold))
                                    Text(scene.name)
                                        .font(.system(size: 12, weight: .bold, design: .rounded))
                                        .lineLimit(1)
                                    Spacer(minLength: 0)
                                    Text("Run")
                                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                                        .foregroundStyle(RemoteTheme.textTertiary)
                                }
                                .frame(maxWidth: .infinity, minHeight: 42)
                                .padding(.horizontal, 12)
                            }
                            .buttonStyle(PanelButtonStyle())
                            .disabled(viewModel.isRunningSmartScene)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    sectionMiniHeader("Voice")
                    LazyVGrid(columns: voiceColumns, spacing: 8) {
                        sheetActionButton(viewModel.isVoiceListening ? "Stop Talk" : "Talk", systemImage: "mic.fill", accent: viewModel.isVoiceListening) {
                            viewModel.toggleVoiceCapture()
                        }
                        sheetActionButton("Send Voice", systemImage: "paperplane") {
                            viewModel.sendVoiceTranscriptToTV()
                        }
                        .disabled(!viewModel.canSendVoiceTranscript)
                        sheetActionButton("Clear", systemImage: "xmark.circle") {
                            viewModel.clearVoiceTranscript()
                        }
                        .disabled(viewModel.voiceTranscript.isEmpty)
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    sectionMiniHeader("Plain-English Command")
                    TextField("Type command: open YouTube TV, volume up...", text: $viewModel.plainCommandText)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(RemoteTheme.surfaceMuted.opacity(0.24))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .strokeBorder(RemoteTheme.strokeSoft.opacity(0.66), lineWidth: 1)
                                )
                        )
                        .foregroundStyle(RemoteTheme.textPrimary)

                    sheetActionButton("Run Command", systemImage: "command", accent: true) {
                        viewModel.runPlainEnglishCommandFromTextField()
                    }
                    .disabled(viewModel.plainCommandText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private var simpleModeUpgradeSection: some View {
        ControlsPanelSection(
            title: "Pro Mode",
            subtitle: viewModel.premiumInlinePitchText
        ) {
            VStack(alignment: .leading, spacing: 10) {
                mutedMessage(viewModel.premiumSimpleModeGuaranteeText)

                HStack(spacing: 8) {
                    sheetActionButton(viewModel.canUseProMode ? "Enable Pro" : "Upgrade", systemImage: "sparkles", accent: true) {
                        if viewModel.canUseProMode {
                            viewModel.setAppMode(.pro)
                        } else {
                            viewModel.presentPremiumPaywall(source: "pro_mode")
                        }
                    }

                    sheetActionButton("Stay Simple", systemImage: "hand.raised") {
                        viewModel.setAppMode(.simple)
                    }
                }
            }
        }
    }

    private var supportSection: some View {
        ControlsPanelSection(
            title: "Support",
            subtitle: "Reconnect, repair, or move deeper only when the TV changes state."
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    sheetActionButton("Reconnect", systemImage: "arrow.clockwise") {
                        viewModel.reconnectCurrentTV()
                    }
                    sheetActionButton("Fix My TV", systemImage: "wrench.and.screwdriver") {
                        viewModel.runFixMyTVWorkflow()
                    }
                    sheetActionButton("Advanced", systemImage: "ellipsis.circle") {
                        dismiss()
                        openAdvanced()
                    }
                }

                mutedMessage(viewModel.connectionState.detailCopy)
            }
        }
    }

    private func shortcutTile(_ title: String, systemImage: String, accent: Bool = false, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: systemImage)
                    .font(.system(size: 16, weight: .semibold))
                Text(title)
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: 68, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
        }
        .buttonStyle(accent ? AnyButtonStyle(PanelAccentButtonStyle()) : AnyButtonStyle(PanelTileStyle()))
    }

    private func sheetActionButton(_ title: String, systemImage: String, accent: Bool = false, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Label(title, systemImage: systemImage)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .frame(maxWidth: .infinity, minHeight: 42)
        }
        .buttonStyle(accent ? AnyButtonStyle(PanelAccentButtonStyle()) : AnyButtonStyle(PanelButtonStyle()))
    }

    private func sectionMiniHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 11, weight: .bold, design: .rounded))
            .foregroundStyle(RemoteTheme.textPrimary)
    }

    private func mutedMessage(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .medium, design: .rounded))
            .foregroundStyle(RemoteTheme.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func toggleRow(title: String, subtitle: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(RemoteTheme.textPrimary)
                Text(subtitle)
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(RemoteTheme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .tint(RemoteTheme.accent)
        .padding(.vertical, 8)
    }

    private var dividerLine: some View {
        Divider()
            .overlay(RemoteTheme.strokeSoft.opacity(0.66))
    }
}

private struct ControlsPanelSection<Content: View>: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    let title: String
    let subtitle: String?
    @ViewBuilder let content: Content

    init(title: String, subtitle: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.subtitle = subtitle
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: horizontalSizeClass == .regular ? 14 : 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(RemoteTheme.textPrimary)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundStyle(RemoteTheme.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            content
        }
        .padding(horizontalSizeClass == .regular ? 16 : 14)
        .background(
            RoundedRectangle(cornerRadius: horizontalSizeClass == .regular ? 22 : 20, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            RemoteTheme.surfaceMuted.opacity(0.14),
                            RemoteTheme.surfaceMuted.opacity(0.07)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(alignment: .top) {
                    RoundedRectangle(cornerRadius: horizontalSizeClass == .regular ? 22 : 20, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.04), .clear],
                                startPoint: .top,
                                endPoint: .center
                            )
                        )
                        .mask(RoundedRectangle(cornerRadius: horizontalSizeClass == .regular ? 22 : 20, style: .continuous))
                }
                .overlay(
                    RoundedRectangle(cornerRadius: horizontalSizeClass == .regular ? 22 : 20, style: .continuous)
                        .strokeBorder(RemoteTheme.strokeSoft.opacity(0.62), lineWidth: 1)
                )
        )
    }
}

private struct ControlsInfoPill: View {
    let label: String
    let systemImage: String
    var tint: Color = RemoteTheme.textSecondary

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(tint)
            Text(label)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundStyle(RemoteTheme.textSecondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            Capsule(style: .continuous)
                .fill(RemoteTheme.surfaceMuted.opacity(0.18))
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(RemoteTheme.strokeSoft.opacity(0.52), lineWidth: 1)
                )
        )
    }
}

private struct PanelTileStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(RemoteTheme.textPrimary)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                RemoteTheme.surfaceMuted.opacity(0.34),
                                RemoteTheme.surfaceMuted.opacity(0.18)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(RemoteTheme.strokeSoft.opacity(0.74), lineWidth: 1)
                    )
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .brightness(configuration.isPressed ? -0.035 : 0)
            .animation(RemoteMotion.pressed, value: configuration.isPressed)
    }
}

private struct PanelButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(RemoteTheme.textPrimary)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(RemoteTheme.surfaceMuted.opacity(0.24))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(RemoteTheme.strokeSoft.opacity(0.68), lineWidth: 1)
                    )
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .brightness(configuration.isPressed ? -0.03 : 0)
            .animation(RemoteMotion.pressed, value: configuration.isPressed)
    }
}

private struct PanelAccentButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(RemoteTheme.textPrimary)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [RemoteTheme.accentTop.opacity(0.58), RemoteTheme.accentBottom.opacity(0.52)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.16), lineWidth: 1)
                    )
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .brightness(configuration.isPressed ? -0.04 : 0)
            .animation(RemoteMotion.pressed, value: configuration.isPressed)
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
