import SwiftUI

struct TVRemoteAppView: View {
    @StateObject private var viewModel = TVRemoteAppViewModel()
    @Environment(\.scenePhase) private var scenePhase
    @State private var selectedTab: AppRootTab = .remote
    @State private var routePath: [AppRoute] = []

    var body: some View {
        NavigationStack(path: $routePath) {
            TabView(selection: $selectedTab) {
                RemoteControlView(viewModel: viewModel)
                    .tag(AppRootTab.remote)
                    .tabItem {
                        Label(AppRootTab.remote.title, systemImage: AppRootTab.remote.systemImage)
                    }

                EnhanceHubView(
                    viewModel: viewModel,
                    openDevices: {
                        routePath.append(.devices)
                    }
                )
                .tag(AppRootTab.enhance)
                .tabItem {
                    Label(AppRootTab.enhance.title, systemImage: AppRootTab.enhance.systemImage)
                }

                AppSettingsView(
                    viewModel: viewModel,
                    openDevices: {
                        routePath.append(.devices)
                    }
                )
                .tag(AppRootTab.settings)
                .tabItem {
                    Label(AppRootTab.settings.title, systemImage: AppRootTab.settings.systemImage)
                }
            }
            .navigationBarHidden(true)
            .navigationDestination(for: AppRoute.self) { route in
                switch route {
                case .devices:
                    DevicesListView(viewModel: viewModel)
                case .sceneComposer:
                    SmartSceneComposerView(viewModel: viewModel)
                case .premium:
                    PremiumPaywallView(viewModel: viewModel)
                }
            }
        }
        .sheet(isPresented: $viewModel.isDevicePickerPresented) {
            DevicesListView(viewModel: viewModel)
        }
        .sheet(isPresented: $viewModel.isPremiumPaywallPresented) {
            PremiumPaywallView(viewModel: viewModel)
        }
        .sheet(isPresented: $viewModel.isSceneComposerPresented) {
            SmartSceneComposerView(viewModel: viewModel)
        }
        .sheet(isPresented: $viewModel.isFixMyTVGuidePresented) {
            FixMyTVGuideSheet(viewModel: viewModel)
        }
        .task {
            viewModel.startIfNeeded()
            if viewModel.activeDevice == nil {
                viewModel.isDevicePickerPresented = true
            }
        }
        .onChange(of: viewModel.isPremiumPaywallPresented) { _, isPresented in
            viewModel.handlePremiumPaywallPresentationChanged(isPresented: isPresented)
        }
        .onChange(of: scenePhase) { _, newPhase in
            viewModel.handleScenePhase(newPhase)
        }
        .onOpenURL { url in
            viewModel.handleIncomingURL(url)
        }
        .alert(
            "Connection Error",
            isPresented: Binding(
                get: { viewModel.transientErrorMessage != nil },
                set: { newValue in
                    if !newValue {
                        viewModel.clearTransientError()
                    }
                }
            )
        ) {
            Button("OK", role: .cancel) {
                viewModel.clearTransientError()
            }
        } message: {
            Text(viewModel.transientErrorMessage ?? "")
        }
        .alert("Smarter Volume Control", isPresented: $viewModel.isPhoneButtonsTVVolumePromptPresented) {
            Button("Turn On") {
                viewModel.respondToPhoneButtonsTVVolumePrompt(enable: true)
            }
            Button("Maybe Later", role: .cancel) {
                viewModel.respondToPhoneButtonsTVVolumePrompt(enable: false)
            }
        } message: {
            Text("Turn your phone’s volume buttons into TV controls when Pulse Remote is connected.\n\nNo tapping. Just press.")
        }
        .overlay(alignment: .top) {
            if let toast = viewModel.phoneButtonsTVVolumeToastMessage {
                Text(toast)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(
                        Capsule(style: .continuous)
                            .fill(.black.opacity(0.78))
                    )
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.22), value: viewModel.phoneButtonsTVVolumeToastMessage != nil)
        .preferredColorScheme(.dark)
    }
}

struct TVRemoteAppView_Previews: PreviewProvider {
    static var previews: some View {
        TVRemoteAppView()
    }
}

private struct FixMyTVGuideSheet: View {
    @ObservedObject var viewModel: TVRemoteAppViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Guided Fix")
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                            .foregroundStyle(RemoteTheme.textPrimary)

                        Text(viewModel.fixMyTVStatusMessage ?? "Ready to run checks.")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(RemoteTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)

                        if let hint = viewModel.fixMyTVWhatChangedHint ?? viewModel.connectionWhatChangedHint {
                            Text("What changed: \(hint)")
                                .font(.system(size: 11, weight: .medium, design: .rounded))
                                .foregroundStyle(RemoteTheme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        ProgressView(
                            value: Double(viewModel.fixMyTVCompletedStepCount),
                            total: Double(max(viewModel.fixMyTVStepCount, 1))
                        )
                        .tint(RemoteTheme.accentSoft)
                    }
                    .padding(14)
                    .background(fixCardBackground)

                    ForEach(viewModel.fixMyTVWorkflowSteps) { step in
                        fixStepRow(step)
                    }

                    VStack(spacing: 10) {
                        Button {
                            Haptics.tap()
                            viewModel.runFixMyTVWorkflow()
                        } label: {
                            Label(
                                viewModel.isFixMyTVWorkflowRunning ? "Running..." : "Run Checks Again",
                                systemImage: "arrow.clockwise"
                            )
                            .frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .buttonStyle(FixPrimaryButtonStyle())
                        .disabled(viewModel.isFixMyTVWorkflowRunning)

                        HStack(spacing: 8) {
                            Button("Choose TV") {
                                Haptics.tap()
                                viewModel.isDevicePickerPresented = true
                            }
                            .buttonStyle(FixSecondaryButtonStyle())

                            Button("Manual IP") {
                                Haptics.tap()
                                viewModel.isDevicePickerPresented = true
                            }
                            .buttonStyle(FixSecondaryButtonStyle())

                            Button("Copy Diagnostics") {
                                Haptics.tap()
                                viewModel.copyDiagnosticsToClipboard()
                            }
                            .buttonStyle(FixSecondaryButtonStyle())
                        }
                    }
                }
                .padding(16)
            }
            .background(RemoteTheme.backgroundMid.ignoresSafeArea())
            .navigationTitle("Fix My TV")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var fixCardBackground: some View {
        RoundedRectangle(cornerRadius: 16, style: .continuous)
            .fill(RemoteTheme.cardStrong.opacity(0.95))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(RemoteTheme.stroke, lineWidth: 1)
            )
    }

    @ViewBuilder
    private func fixStepRow(_ step: TVFixMyTVStepProgress) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Circle()
                .fill(stepTint(step.state))
                .frame(width: 10, height: 10)
                .padding(.top, 4)

            VStack(alignment: .leading, spacing: 4) {
                Text(step.id.title)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(RemoteTheme.textPrimary)
                Text(step.message)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(RemoteTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Text(stepLabel(step.state))
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundStyle(RemoteTheme.textSecondary)
        }
        .padding(12)
        .background(fixCardBackground)
    }

    private func stepTint(_ state: TVFixMyTVStepState) -> Color {
        switch state {
        case .pending:
            return RemoteTheme.textSecondary.opacity(0.5)
        case .running:
            return RemoteTheme.accentSoft
        case .success:
            return .green.opacity(0.8)
        case .failed:
            return .orange.opacity(0.85)
        case .skipped:
            return RemoteTheme.textSecondary.opacity(0.35)
        }
    }

    private func stepLabel(_ state: TVFixMyTVStepState) -> String {
        switch state {
        case .pending:
            return "Pending"
        case .running:
            return "Running"
        case .success:
            return "Done"
        case .failed:
            return "Needs Attention"
        case .skipped:
            return "Skipped"
        }
    }
}

private struct FixPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .bold, design: .rounded))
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
                            .strokeBorder(Color.white.opacity(0.2), lineWidth: 1)
                    )
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.16), value: configuration.isPressed)
    }
}

private struct FixSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .bold, design: .rounded))
            .foregroundStyle(RemoteTheme.textPrimary)
            .padding(.horizontal, 10)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(RemoteTheme.key.opacity(0.95))
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
                    )
            )
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(.easeOut(duration: 0.16), value: configuration.isPressed)
    }
}
