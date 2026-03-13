import Foundation
import Network
import Darwin

protocol WakePacketSending: AnyObject {
    func resolveEndpoints(for profile: TVWakeProfile, policy: TVWakeRetryPolicy) -> [TVWakeEndpoint]
    func sendWakeBurst(
        macAddress: String,
        endpoints: [TVWakeEndpoint],
        policy: TVWakeRetryPolicy,
        attemptID: UUID,
        diagnostics: @escaping (TVWakeDiagnosticEntry) async -> Void
    ) async throws -> Int
}

final class WakePacketSender: WakePacketSending {
    func resolveEndpoints(for profile: TVWakeProfile, policy: TVWakeRetryPolicy) -> [TVWakeEndpoint] {
        var hosts: [String] = []
        var seenHosts = Set<String>()

        func appendHost(_ rawHost: String?) {
            guard let rawHost else { return }
            let host = rawHost.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !host.isEmpty else { return }
            guard seenHosts.insert(host).inserted else { return }
            hosts.append(host)
        }

        appendHost(profile.lastKnownBroadcastAddress)
        appendHost(TVLocalIPv4Resolver.current()?.broadcastAddress)
        appendHost(Self.directedBroadcastAddress(for: profile.lastKnownIP, subnetMask: profile.lastKnownSubnetMask))
        appendHost(Self.legacyDirectedBroadcastAddress(for: profile.lastKnownIP))
        appendHost("255.255.255.255")

        return hosts.flatMap { host in
            policy.ports.map { port in
                TVWakeEndpoint(host: host, port: port)
            }
        }
    }

    func sendWakeBurst(
        macAddress: String,
        endpoints: [TVWakeEndpoint],
        policy: TVWakeRetryPolicy,
        attemptID: UUID,
        diagnostics: @escaping (TVWakeDiagnosticEntry) async -> Void
    ) async throws -> Int {
        guard let normalizedMAC = WakeOnLANService.normalizedMACAddress(macAddress),
              let packet = Self.magicPacketData(for: normalizedMAC) else {
            throw TVControllerError.invalidWakeMACAddress
        }

        var successfulSends = 0
        var lastError: Error?
        var previousMoment = 0

        for moment in policy.sendMomentsMs {
            let delayMs = max(0, moment - previousMoment)
            if delayMs > 0 {
                try? await Task.sleep(nanoseconds: UInt64(delayMs) * 1_000_000)
            }
            previousMoment = moment

            for endpoint in endpoints {
                do {
                    try await Self.send(packet: packet, endpoint: endpoint)
                    successfulSends += 1
                    await diagnostics(
                        TVWakeDiagnosticEntry(
                            attemptID: attemptID,
                            deviceID: "",
                            timestamp: Date(),
                            event: "wake_packet_sent",
                            metadata: [
                                "host": endpoint.host,
                                "port": String(endpoint.port),
                                "moment_ms": String(moment)
                            ]
                        )
                    )
                } catch {
                    lastError = error
                    await diagnostics(
                        TVWakeDiagnosticEntry(
                            attemptID: attemptID,
                            deviceID: "",
                            timestamp: Date(),
                            event: "wake_packet_failed",
                            metadata: [
                                "host": endpoint.host,
                                "port": String(endpoint.port),
                                "moment_ms": String(moment),
                                "error": String(describing: error)
                            ]
                        )
                    )
                }
            }
        }

        guard successfulSends > 0 else {
            let reason = (lastError as NSError?)?.localizedDescription ?? "Wake packet failed to send."
            throw TVControllerError.networkFailure(reason)
        }

        return successfulSends
    }

    private static func magicPacketData(for normalizedMAC: String) -> Data? {
        let components = normalizedMAC.split(separator: ":")
        guard components.count == 6 else { return nil }

        var macBytes: [UInt8] = []
        macBytes.reserveCapacity(6)
        for part in components {
            guard let byte = UInt8(part, radix: 16) else { return nil }
            macBytes.append(byte)
        }

        var packet = Data(repeating: 0xFF, count: 6)
        for _ in 0..<16 {
            packet.append(contentsOf: macBytes)
        }
        return packet
    }

    private static func send(packet: Data, endpoint: TVWakeEndpoint) async throws {
        guard let nwPort = NWEndpoint.Port(rawValue: endpoint.port) else {
            throw TVControllerError.networkFailure("Invalid Wake-on-LAN port.")
        }

        let connection = NWConnection(
            host: NWEndpoint.Host(endpoint.host),
            port: nwPort,
            using: .udp
        )
        let queue = DispatchQueue(label: "com.reggieboi.tvremote.wake.\(endpoint.host).\(endpoint.port)")
        connection.start(queue: queue)

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            connection.send(content: packet, completion: .contentProcessed { error in
                connection.cancel()
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume()
                }
            })
        }
    }

    static func directedBroadcastAddress(for ip: String?, subnetMask: String?) -> String? {
        guard
            let ip,
            let subnetMask,
            let ipOctets = parseIPv4(ip),
            let maskOctets = parseIPv4(subnetMask)
        else {
            return nil
        }

        let broadcast = zip(ipOctets, maskOctets).map { ipByte, maskByte in
            (ipByte & maskByte) | (~maskByte)
        }
        return broadcast.map(String.init).joined(separator: ".")
    }

    private static func legacyDirectedBroadcastAddress(for ip: String?) -> String? {
        guard let octets = parseIPv4(ip), octets.count == 4 else { return nil }
        return "\(octets[0]).\(octets[1]).\(octets[2]).255"
    }

    private static func parseIPv4(_ value: String?) -> [UInt8]? {
        guard let value else { return nil }
        let parts = value.split(separator: ".")
        guard parts.count == 4 else { return nil }
        let octets = parts.compactMap { UInt8($0) }
        guard octets.count == 4 else { return nil }
        return octets
    }
}

enum TVLocalIPv4Resolver {
    static func current() -> TVLocalIPv4NetworkInfo? {
        var addressList: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&addressList) == 0, let firstAddress = addressList else {
            return nil
        }
        defer { freeifaddrs(addressList) }

        var bestMatch: TVLocalIPv4NetworkInfo?
        var cursor: UnsafeMutablePointer<ifaddrs>? = firstAddress

        while let current = cursor {
            let interface = current.pointee
            defer { cursor = interface.ifa_next }

            guard let addr = interface.ifa_addr, addr.pointee.sa_family == UInt8(AF_INET) else {
                continue
            }

            let flags = Int32(interface.ifa_flags)
            guard (flags & IFF_UP) != 0, (flags & IFF_LOOPBACK) == 0 else {
                continue
            }

            let name = String(cString: interface.ifa_name)
            guard name == "en0" || name == "en1" else {
                continue
            }

            guard
                let ipAddress = stringValue(for: addr),
                let subnetMask = stringValue(for: interface.ifa_netmask),
                let broadcastAddress = WakePacketSender.directedBroadcastAddress(for: ipAddress, subnetMask: subnetMask)
            else {
                continue
            }

            let info = TVLocalIPv4NetworkInfo(
                address: ipAddress,
                subnetMask: subnetMask,
                broadcastAddress: broadcastAddress
            )
            if name == "en0" {
                return info
            }
            bestMatch = info
        }

        return bestMatch
    }

    private static func stringValue(for pointer: UnsafeMutablePointer<sockaddr>?) -> String? {
        guard let pointer else { return nil }
        var hostBuffer = [CChar](repeating: 0, count: Int(NI_MAXHOST))
        let length = socklen_t(pointer.pointee.sa_len)
        let result = getnameinfo(pointer, length, &hostBuffer, socklen_t(hostBuffer.count), nil, 0, NI_NUMERICHOST)
        guard result == 0 else { return nil }
        return String(cString: hostBuffer)
    }
}
