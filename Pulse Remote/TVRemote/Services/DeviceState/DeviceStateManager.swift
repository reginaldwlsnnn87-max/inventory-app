import Foundation

@MainActor
final class DeviceStateManager {
    func snapshot(
        connectionState: TVConnectionState,
        nowPlaying: TVNowPlayingState?,
        isWiFiReady: Bool
    ) -> DeviceStateSnapshot {
        let networkHealth: DeviceNetworkHealth
        if !isWiFiReady {
            networkHealth = .offline
        } else if connectionState.isConnected {
            networkHealth = .healthy
        } else {
            networkHealth = .degraded
        }

        return DeviceStateSnapshot(
            connectionLabel: connectionState.shortLabel,
            isConnected: connectionState.isConnected,
            networkHealth: networkHealth,
            activeAppName: nowPlaying?.appName,
            activeAppID: nowPlaying?.appID,
            updatedAt: Date()
        )
    }
}
