import Foundation

enum DefaultTcpPorts {
    static let remoteControlWeb: UInt16 = 80
    static let rtmpServer: UInt16 = 1935
    static let remoteControlAssistant: UInt16 = 2345
    static let moblinkStreamer: UInt16 = 7777
    static let mobcamStream: UInt16 = 7790
    static let whipServer: UInt16 = 8310
    static let httpProxy: UInt16 = 8450
}

enum DefaultUdpPorts {
    static let srtServer: UInt16 = 4000
    static let srtlaServer: UInt16 = 5000
    static let ristServer: UInt16 = 6500
}

enum UdpPortOwner {
    case srt
    case srtla
    case rist
}

extension Database {
    func udpPortsInUseError(ports: [UInt16], owner: UdpPortOwner) -> String? {
        var usedPorts: [UInt16] = []
        if owner != .srt {
            usedPorts += [srtlaServer.srtPort]
        }
        if owner != .srtla {
            usedPorts += [srtlaServer.srtlaPort, srtlaServer.srtlaSrtPort()]
        }
        if owner != .rist {
            usedPorts.append(ristServer.port)
        }
        guard Set(ports).isDisjoint(with: usedPorts) else {
            return String(localized: "Already in use")
        }
        return nil
    }
}
