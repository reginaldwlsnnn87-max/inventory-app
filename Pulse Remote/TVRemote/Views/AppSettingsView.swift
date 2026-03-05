import SwiftUI

struct AppSettingsView: View {
    @ObservedObject var viewModel: TVRemoteAppViewModel
    let openDevices: () -> Void

    var body: some View {
        List {
            modeSection
            controlsSection
            connectionSection
            developerSection
            proSection
        }
        .scrollContentBackground(.hidden)
        .background(RemoteTheme.background.ignoresSafeArea())
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var modeSection: some View {
        Section("Experience") {
            Picker("App Mode", selection: Binding(
                get: { viewModel.appMode },
                set: { viewModel.setAppMode($0) }
            )) {
                ForEach(TVAppMode.allCases) { mode in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(mode.title)
                        Text(mode.subtitle)
                    }
                    .tag(mode)
                }
            }
            .pickerStyle(.segmented)

            Text(viewModel.appModeHintText)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(RemoteTheme.textSecondary)
        }
        .listRowBackground(RemoteTheme.cardStrong.opacity(0.95))
    }

    private var controlsSection: some View {
        Section("Controls") {
            Toggle("Phone Buttons for TV Volume", isOn: Binding(
                get: { viewModel.phoneButtonsTVVolumeEnabled },
                set: { viewModel.setPhoneButtonsTVVolumeEnabled($0) }
            ))
            .tint(RemoteTheme.accent)

            Picker("Trackpad Feel", selection: Binding(
                get: { viewModel.selectedTrackpadProfile },
                set: { viewModel.setSelectedTrackpadProfile($0) }
            )) {
                ForEach(viewModel.trackpadProfileOptions) { profile in
                    Text(profile.title).tag(profile)
                }
            }

            Toggle("Caregiver Mode", isOn: Binding(
                get: { viewModel.isCaregiverModeEnabled },
                set: { viewModel.setCaregiverModeEnabled($0) }
            ))
            .tint(RemoteTheme.accent)
        }
        .listRowBackground(RemoteTheme.cardStrong.opacity(0.95))
    }

    private var connectionSection: some View {
        Section("Connection") {
            Button("Manage TVs") {
                Haptics.tap()
                openDevices()
            }
            .foregroundStyle(RemoteTheme.textPrimary)

            Button("Run Fix My TV") {
                Haptics.tap()
                viewModel.runFixMyTVWorkflow()
            }
            .foregroundStyle(RemoteTheme.textPrimary)
        }
        .listRowBackground(RemoteTheme.cardStrong.opacity(0.95))
    }

    private var developerSection: some View {
        Section("Developer") {
            Toggle("Developer Mode", isOn: Binding(
                get: { viewModel.developerModeEnabled },
                set: { viewModel.setDeveloperModeEnabled($0) }
            ))
            .tint(RemoteTheme.accent)

            Text("Shows debug overlays, socket telemetry, and extra diagnostics in Pulse Remote views.")
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(RemoteTheme.textSecondary)
        }
        .listRowBackground(RemoteTheme.cardStrong.opacity(0.95))
    }

    private var proSection: some View {
        Section("Pulse Remote Pro") {
            HStack(spacing: 8) {
                Image(systemName: "crown.fill")
                    .foregroundStyle(RemoteTheme.accentSoft)
                VStack(alignment: .leading, spacing: 2) {
                    Text(viewModel.premiumStatusLabel)
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                    Text(viewModel.premiumInlinePitchText)
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(RemoteTheme.textSecondary)
                }
            }

            Button(viewModel.premiumCTAButtonTitle) {
                Haptics.tap()
                viewModel.presentPremiumPaywall(source: "settings_tab")
            }
            .foregroundStyle(RemoteTheme.accentSoft)
        }
        .listRowBackground(RemoteTheme.cardStrong.opacity(0.95))
    }
}
