import SwiftUI

struct DeviceDetailsSheet: View {
    @ObservedObject var viewModel: TVRemoteAppViewModel
    let startsWithDiagnosticsVisible: Bool

    @Environment(\.dismiss) private var dismiss
    @State private var showsDiagnostics = false

    init(viewModel: TVRemoteAppViewModel, startsWithDiagnosticsVisible: Bool) {
        self.viewModel = viewModel
        self.startsWithDiagnosticsVisible = startsWithDiagnosticsVisible
        _showsDiagnostics = State(initialValue: startsWithDiagnosticsVisible)
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 14) {
                    statusCard
                    actionsCard
                    diagnosticsToggle
                    if showsDiagnostics {
                        diagnosticsCard
                        reliabilityCard
                    }
                }
                .padding(16)
            }
            .background(RemoteTheme.backgroundTop.ignoresSafeArea())
            .navigationTitle("Device Details")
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

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Circle()
                    .fill(viewModel.connectionState.statusColor)
                    .frame(width: 8, height: 8)
                Text(viewModel.statusText)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(RemoteTheme.textPrimary)
                Spacer()
                if let latency = viewModel.diagnosticsSnapshot.commandLatencyTelemetry.lastLatencyMs {
                    Text("RTT \(latency)ms")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(RemoteTheme.textSecondary)
                }
            }

            detailRow("TV", value: viewModel.activeDeviceName)
            detailRow("IP", value: viewModel.activeDevice?.ip ?? "N/A")
            detailRow("State", value: viewModel.connectionState.shortLabel)
            detailRow("Now Playing", value: viewModel.nowPlayingDetail)
            if let hint = viewModel.connectionWhatChangedHint {
                Text("What changed: \(hint)")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(RemoteTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .detailsCard()
    }

    private var actionsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Quick Actions")
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(RemoteTheme.textPrimary)

            HStack(spacing: 8) {
                actionButton("Reconnect") {
                    viewModel.reconnectCurrentTV()
                }
                actionButton("Choose TV") {
                    viewModel.isDevicePickerPresented = true
                }
                actionButton("Fix") {
                    viewModel.runFixMyTVWorkflow()
                }
            }

            HStack(spacing: 8) {
                actionButton("Restart App") {
                    viewModel.restartCurrentApp()
                }
                actionButton("Power On") {
                    viewModel.powerOnTV()
                }
                destructiveButton("Power Off") {
                    viewModel.powerOffTV()
                }
            }
        }
        .detailsCard()
    }

    private var diagnosticsToggle: some View {
        HStack {
            Text("Diagnostics")
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(RemoteTheme.textPrimary)
            Spacer()
            Button(showsDiagnostics ? "Hide" : "Show") {
                Haptics.tap()
                withAnimation(.easeInOut(duration: 0.2)) {
                    showsDiagnostics.toggle()
                }
            }
            .buttonStyle(.borderless)
            .foregroundStyle(RemoteTheme.accentSoft)
        }
        .detailsCard()
    }

    private var diagnosticsCard: some View {
        let snapshot = viewModel.diagnosticsSnapshot
        return VStack(alignment: .leading, spacing: 8) {
            Text("Transport")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(RemoteTheme.textPrimary)
            detailRow("Protocol", value: snapshot.commandTransport)
            detailRow("Reconnect Attempts", value: "\(snapshot.reconnectAttempts)")
            detailRow("Retry Count", value: "\(snapshot.commandRetryCount)")
            detailRow("Ping Failures", value: "\(snapshot.pingFailureCount)")
            detailRow("Discovery Time", value: formatTiming(snapshot.connectionTimingTelemetry.lastDiscoveryMs))
            detailRow("Connect Time", value: formatTiming(snapshot.connectionTimingTelemetry.lastConnectMs))
            detailRow("Reconnect Time", value: formatTiming(snapshot.connectionTimingTelemetry.lastReconnectMs))
            detailRow("Avg Connect", value: formatTiming(snapshot.connectionTimingTelemetry.averageConnectMs))
            detailRow("Connect P50/P95", value: connectPercentiles(snapshot.connectionTimingTelemetry))
            detailRow("Last Error", value: snapshot.lastErrorMessage ?? "None")
            detailRow("Capabilities", value: capabilityLine)
        }
        .detailsCard()
    }

    private var reliabilityCard: some View {
        let snapshot = viewModel.reliabilitySnapshot
        return VStack(alignment: .leading, spacing: 8) {
            Text("Reliability")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(RemoteTheme.textPrimary)
            detailRow("Score", value: "\(snapshot.overallScore ?? 0)% • \(snapshot.overallLabel)")
            detailRow("Commands", value: snapshot.command.successRatePercentText)
            detailRow("Connections", value: snapshot.connection.successRatePercentText)
            detailRow("Discovery", value: snapshot.discovery.successRatePercentText)
            detailRow("Auto Reconnect", value: snapshot.autoReconnect.successRatePercentText)
        }
        .detailsCard()
    }

    private var capabilityLine: String {
        guard let device = viewModel.activeDevice else { return "N/A" }
        if device.capabilities.isEmpty { return "None" }
        return device.capabilities
            .map(\.rawValue)
            .sorted()
            .joined(separator: ", ")
    }

    private func detailRow(_ title: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(RemoteTheme.textSecondary)
                .frame(width: 118, alignment: .leading)
            Text(value)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(RemoteTheme.textPrimary)
                .multilineTextAlignment(.leading)
        }
    }

    private func formatTiming(_ value: Int?) -> String {
        guard let value else { return "N/A" }
        return "\(value)ms"
    }

    private func connectPercentiles(_ telemetry: TVConnectionTimingTelemetry) -> String {
        guard let p50 = telemetry.p50ConnectMs,
              let p95 = telemetry.p95ConnectMs else {
            return "N/A"
        }
        return "\(p50)ms / \(p95)ms (\(telemetry.connectSampleCount))"
    }

    private func actionButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title) {
            Haptics.tap()
            action()
        }
        .font(.system(size: 11, weight: .semibold, design: .rounded))
        .buttonStyle(RemoteButtonStyle(tone: .secondary, cornerRadius: 11))
    }

    private func destructiveButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title) {
            Haptics.tap()
            action()
        }
        .font(.system(size: 11, weight: .semibold, design: .rounded))
        .buttonStyle(RemoteButtonStyle(tone: .primary, cornerRadius: 11))
    }
}

private extension View {
    func detailsCard() -> some View {
        padding(12)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(RemoteTheme.surfaceMuted.opacity(0.74))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(RemoteTheme.strokeSoft, lineWidth: 1)
                    )
            )
    }
}
