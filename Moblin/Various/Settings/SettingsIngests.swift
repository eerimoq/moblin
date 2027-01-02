import Foundation

private let defaultRtmpLatency: Int32 = 2000

class SettingsRtmpServerStream: Codable, Identifiable, ObservableObject, Named {
    static let baseName = String(localized: "My stream")
    var id: UUID = .init()
    @Published var name: String = baseName
    @Published var streamKey: String = ""
    @Published var latency: Int32 = defaultRtmpLatency

    enum CodingKeys: CodingKey {
        case id
        case name
        case streamKey
        case latency
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.name, name)
        try container.encode(.streamKey, streamKey)
        try container.encode(.latency, latency)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        name = container.decode(.name, String.self, Self.baseName)
        streamKey = container.decode(.streamKey, String.self, "")
        latency = container.decode(.latency, Int32.self, defaultRtmpLatency)
    }

    func camera() -> String {
        rtmpCamera(name: name)
    }

    func latencySeconds() -> Double {
        Double(latency) / 1000
    }

    func clone() -> SettingsRtmpServerStream {
        let new = SettingsRtmpServerStream()
        new.id = id
        new.name = name
        new.streamKey = streamKey
        new.latency = latency
        return new
    }
}

class SettingsRtmpServer: Codable, ObservableObject {
    @Published var enabled: Bool = false
    @Published var port: UInt16 = DefaultTcpPorts.rtmpServer
    @Published var streams: [SettingsRtmpServerStream] = []

    enum CodingKeys: CodingKey {
        case enabled
        case port
        case streams
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.enabled, enabled)
        try container.encode(.port, port)
        try container.encode(.streams, streams)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        enabled = container.decode(.enabled, Bool.self, false)
        port = container.decode(.port, UInt16.self, DefaultTcpPorts.rtmpServer)
        streams = container.decode(.streams, [SettingsRtmpServerStream].self, [])
    }

    func clone() -> SettingsRtmpServer {
        let new = SettingsRtmpServer()
        new.enabled = enabled
        new.port = port
        for stream in streams {
            new.streams.append(stream.clone())
        }
        return new
    }
}

class SettingsSrtlaServerStream: Codable, Identifiable, ObservableObject, Named {
    static let baseName = String(localized: "My stream")
    var id: UUID = .init()
    @Published var name: String = baseName
    @Published var streamId: String = ""
    @Published var srtPort: UInt16?

    enum CodingKeys: CodingKey {
        case id
        case name
        case streamId
        case srtPort
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.name, name)
        try container.encode(.streamId, streamId)
        try container.encode(.srtPort, srtPort)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        name = container.decode(.name, String.self, Self.baseName)
        streamId = container.decode(.streamId, String.self, "")
        srtPort = container.decode(.srtPort, UInt16?.self, nil)
    }

    func camera() -> String {
        srtlaCamera(name: name)
    }

    func clone() -> SettingsSrtlaServerStream {
        let new = SettingsSrtlaServerStream()
        new.id = id
        new.name = name
        new.streamId = streamId
        new.srtPort = srtPort
        return new
    }
}

class SettingsSrtlaServer: Codable, ObservableObject {
    @Published var enabled: Bool = false
    @Published var srtPort: UInt16 = DefaultUdpPorts.srtServer
    @Published var srtlaPort: UInt16 = DefaultUdpPorts.srtlaServer
    @Published var streams: [SettingsSrtlaServerStream] = []

    enum CodingKeys: CodingKey {
        case enabled
        case srtPort
        case srtlaPort
        case streams
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.enabled, enabled)
        try container.encode(.srtPort, srtPort)
        try container.encode(.srtlaPort, srtlaPort)
        try container.encode(.streams, streams)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        enabled = container.decode(.enabled, Bool.self, false)
        srtPort = container.decode(.srtPort, UInt16.self, DefaultUdpPorts.srtServer)
        srtlaPort = container.decode(.srtlaPort, UInt16.self, DefaultUdpPorts.srtlaServer)
        streams = container.decode(.streams, [SettingsSrtlaServerStream].self, [])
    }

    func clone() -> SettingsSrtlaServer {
        let new = SettingsSrtlaServer()
        new.enabled = enabled
        new.srtPort = srtPort
        new.srtlaPort = srtlaPort
        for stream in streams {
            new.streams.append(stream.clone())
        }
        return new
    }

    func srtlaSrtPort() -> UInt16 {
        srtlaPort + 1
    }
}

class SettingsSrtClientStream: Codable, Identifiable, ObservableObject, Named {
    static let baseName = String(localized: "My stream")
    var id: UUID = .init()
    @Published var name: String = baseName
    @Published var url: String = ""
    @Published var enabled: Bool = false

    enum CodingKeys: CodingKey {
        case id
        case name
        case url
        case enabled
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.name, name)
        try container.encode(.url, url)
        try container.encode(.enabled, enabled)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        name = container.decode(.name, String.self, Self.baseName)
        url = container.decode(.url, String.self, "")
        enabled = container.decode(.enabled, Bool.self, false)
    }

    func camera() -> String {
        srtClientCamera(name: name)
    }
}

class SettingsSrtClient: Codable, ObservableObject {
    @Published var streams: [SettingsSrtClientStream] = []

    enum CodingKeys: CodingKey {
        case streams
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.streams, streams)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        streams = container.decode(.streams, [SettingsSrtClientStream].self, [])
    }
}

class SettingsRistServerStream: Codable, Identifiable, ObservableObject, Named {
    static let baseName = String(localized: "My stream")
    var id: UUID = .init()
    @Published var name: String = baseName
    @Published var virtualDestinationPort: UInt16 = 2
    @Published var latency: Int32 = 2000
    var connected: Bool = false

    enum CodingKeys: CodingKey {
        case id
        case name
        case virtualDestinationPort
        case latency
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.name, name)
        try container.encode(.virtualDestinationPort, virtualDestinationPort)
        try container.encode(.latency, latency)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        name = container.decode(.name, String.self, Self.baseName)
        virtualDestinationPort = container.decode(.virtualDestinationPort, UInt16.self, 2)
        latency = container.decode(.latency, Int32.self, 2000)
    }

    func latencySeconds() -> Double {
        Double(latency) / 1000
    }

    func clone() -> SettingsRistServerStream {
        let new = SettingsRistServerStream()
        new.id = id
        new.name = name
        new.virtualDestinationPort = virtualDestinationPort
        new.latency = latency
        return new
    }

    func camera() -> String {
        ristCamera(name: name)
    }
}

class SettingsRistServer: Codable, ObservableObject {
    @Published var enabled: Bool = false
    @Published var port: UInt16 = DefaultUdpPorts.ristServer
    @Published var streams: [SettingsRistServerStream] = []

    enum CodingKeys: CodingKey {
        case enabled
        case port
        case streams
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.enabled, enabled)
        try container.encode(.port, port)
        try container.encode(.streams, streams)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        enabled = container.decode(.enabled, Bool.self, false)
        port = container.decode(.port, UInt16.self, DefaultUdpPorts.ristServer)
        streams = container.decode(.streams, [SettingsRistServerStream].self, [])
    }

    func makeUniqueVirtualDestinationPort() -> UInt16 {
        var port: UInt16 = 2
        while streams.contains(where: { $0.virtualDestinationPort == port }) {
            port += 2
        }
        return port
    }
}

enum SettingsRtspTransport: String, Codable, CaseIterable {
    case rtpRtspTcp
    case rtpUdp

    func toString() -> String {
        switch self {
        case .rtpRtspTcp:
            "RTP/RTSP/TCP"
        case .rtpUdp:
            "RTP/UDP"
        }
    }
}

class SettingsRtspClientStream: Codable, Identifiable, ObservableObject, Named {
    static let baseName = String(localized: "My stream")
    var id: UUID = .init()
    @Published var name: String = baseName
    @Published var url: String = ""
    @Published var enabled: Bool = false
    @Published var latency: Int32 = 2000
    @Published var transport: SettingsRtspTransport = .rtpRtspTcp

    enum CodingKeys: CodingKey {
        case id
        case name
        case url
        case enabled
        case latency
        case transport
    }

    func latencySeconds() -> Double {
        Double(latency) / 1000
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.name, name)
        try container.encode(.url, url)
        try container.encode(.enabled, enabled)
        try container.encode(.latency, latency)
        try container.encode(.transport, transport)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        name = container.decode(.name, String.self, Self.baseName)
        url = container.decode(.url, String.self, "")
        enabled = container.decode(.enabled, Bool.self, false)
        latency = container.decode(.latency, Int32.self, 2000)
        transport = container.decode(.transport, SettingsRtspTransport.self, .rtpRtspTcp)
    }

    func camera() -> String {
        rtspCamera(name: name)
    }
}

class SettingsRtspClient: Codable, ObservableObject {
    @Published var streams: [SettingsRtspClientStream] = []

    enum CodingKeys: CodingKey {
        case streams
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.streams, streams)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        streams = container.decode(.streams, [SettingsRtspClientStream].self, [])
    }
}

class SettingsWhipServerStream: Codable, Identifiable, ObservableObject, Named {
    static let baseName = String(localized: "My stream")
    var id: UUID = .init()
    @Published var name: String = baseName
    @Published var streamKey: String = ""
    @Published var latency: Int32 = 100
    @Published var syncTimestamps: Bool = true

    enum CodingKeys: CodingKey {
        case id
        case name
        case streamKey
        case latency
        case syncTimestamps
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.name, name)
        try container.encode(.streamKey, streamKey)
        try container.encode(.latency, latency)
        try container.encode(.syncTimestamps, syncTimestamps)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        name = container.decode(.name, String.self, Self.baseName)
        streamKey = container.decode(.streamKey, String.self, "")
        latency = container.decode(.latency, Int32.self, 100)
        syncTimestamps = container.decode(.syncTimestamps, Bool.self, true)
    }

    func camera() -> String {
        whipCamera(name: name)
    }

    func latencySeconds() -> Double {
        Double(latency) / 1000
    }

    func clone() -> SettingsWhipServerStream {
        let new = SettingsWhipServerStream()
        new.id = id
        new.name = name
        new.streamKey = streamKey
        new.latency = latency
        new.syncTimestamps = syncTimestamps
        return new
    }
}

class SettingsWhipServer: Codable, ObservableObject {
    @Published var enabled: Bool = false
    @Published var port: UInt16 = DefaultTcpPorts.whipServer
    @Published var streams: [SettingsWhipServerStream] = []

    enum CodingKeys: CodingKey {
        case enabled
        case port
        case streams
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.enabled, enabled)
        try container.encode(.port, port)
        try container.encode(.streams, streams)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        enabled = container.decode(.enabled, Bool.self, false)
        port = container.decode(.port, UInt16.self, DefaultTcpPorts.whipServer)
        streams = container.decode(.streams, [SettingsWhipServerStream].self, [])
    }

    func clone() -> SettingsWhipServer {
        let new = SettingsWhipServer()
        new.enabled = enabled
        new.port = port
        for stream in streams {
            new.streams.append(stream.clone())
        }
        return new
    }
}

class SettingsWhepClientStream: Codable, Identifiable, ObservableObject, Named {
    static let baseName = String(localized: "My stream")
    var id: UUID = .init()
    @Published var name: String = baseName
    @Published var url: String = ""
    @Published var enabled: Bool = false
    @Published var latency: Int32 = 100
    @Published var syncTimestamps: Bool = true

    enum CodingKeys: CodingKey {
        case id
        case name
        case url
        case enabled
        case latency
        case syncTimestamps
    }

    func latencySeconds() -> Double {
        Double(latency) / 1000
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.name, name)
        try container.encode(.url, url)
        try container.encode(.enabled, enabled)
        try container.encode(.latency, latency)
        try container.encode(.syncTimestamps, syncTimestamps)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        name = container.decode(.name, String.self, Self.baseName)
        url = container.decode(.url, String.self, "")
        enabled = container.decode(.enabled, Bool.self, false)
        latency = container.decode(.latency, Int32.self, 100)
        syncTimestamps = container.decode(.syncTimestamps, Bool.self, true)
    }

    func camera() -> String {
        whepCamera(name: name)
    }
}

class SettingsWhepClient: Codable, ObservableObject {
    @Published var streams: [SettingsWhepClientStream] = []

    enum CodingKeys: CodingKey {
        case streams
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.streams, streams)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        streams = container.decode(.streams, [SettingsWhepClientStream].self, [])
    }
}

class SettingsMobcamClientStream: Codable, Identifiable, ObservableObject, Named {
    static let baseName = String(localized: "My stream")
    var id: UUID = .init()
    @Published var name: String = baseName
    @Published var serial: String = ""
    @Published var port: UInt16 = DefaultTcpPorts.mobcamStream
    @Published var enabled: Bool = false
    @Published var latency: Int32 = 100

    enum CodingKeys: CodingKey {
        case id
        case name
        case serial
        case port
        case enabled
        case latency
    }

    func latencySeconds() -> Double {
        Double(latency) / 1000
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.name, name)
        try container.encode(.serial, serial)
        try container.encode(.port, port)
        try container.encode(.enabled, enabled)
        try container.encode(.latency, latency)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        name = container.decode(.name, String.self, Self.baseName)
        serial = container.decode(.serial, String.self, "")
        port = container.decode(.port, UInt16.self, DefaultTcpPorts.mobcamStream)
        enabled = container.decode(.enabled, Bool.self, false)
        latency = container.decode(.latency, Int32.self, 100)
    }

    func camera() -> String {
        mobcamCamera(name: name)
    }
}

class SettingsMobcamClientDevice: Codable {
    var serial: String = ""
    var name: String = ""

    enum CodingKeys: CodingKey {
        case serial
        case name
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.serial, serial)
        try container.encode(.name, name)
    }

    init(serial: String, name: String) {
        self.serial = serial
        self.name = name
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        serial = container.decode(.serial, String.self, "")
        name = container.decode(.name, String.self, "")
    }
}

class SettingsMobcamClient: Codable, ObservableObject {
    @Published var streams: [SettingsMobcamClientStream] = []
    @Published var knownDevices: [SettingsMobcamClientDevice] = []

    enum CodingKeys: CodingKey {
        case streams
        case knownDevices
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.streams, streams)
        try container.encode(.knownDevices, knownDevices)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        streams = container.decode(.streams, [SettingsMobcamClientStream].self, [])
        knownDevices = container.decode(.knownDevices, [SettingsMobcamClientDevice].self, [])
    }

    func rememberDevice(serial: String, name: String) {
        if let device = knownDevices.first(where: { $0.serial == serial }) {
            guard device.name != name else {
                return
            }
            device.name = name
            objectWillChange.send()
        } else {
            knownDevices.append(SettingsMobcamClientDevice(serial: serial, name: name))
        }
    }

    func deviceName(serial: String) -> String? {
        knownDevices.first(where: { $0.serial == serial })?.name
    }
}

class SettingsIngests: Codable, ObservableObject {
    var rtmpServer: SettingsRtmpServer = .init()
    var srtlaServer: SettingsSrtlaServer = .init()
    var srtClient: SettingsSrtClient = .init()
    var ristServer: SettingsRistServer = .init()
    var rtspClient: SettingsRtspClient = .init()
    var whipServer: SettingsWhipServer = .init()
    var whepClient: SettingsWhepClient = .init()
    var mobcamClient: SettingsMobcamClient = .init()
    @Published var softwareVideoDecoding: Bool = false

    enum CodingKeys: CodingKey {
        case rtmpServer
        case srtlaServer
        case srtClient
        case ristServer
        case rtspClient
        case whipServer
        case whepClient
        case mobcamClient
        case softwareVideoDecoding
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.rtmpServer, rtmpServer)
        try container.encode(.srtlaServer, srtlaServer)
        try container.encode(.srtClient, srtClient)
        try container.encode(.ristServer, ristServer)
        try container.encode(.rtspClient, rtspClient)
        try container.encode(.whipServer, whipServer)
        try container.encode(.whepClient, whepClient)
        try container.encode(.mobcamClient, mobcamClient)
        try container.encode(.softwareVideoDecoding, softwareVideoDecoding)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        rtmpServer = container.decode(.rtmpServer, SettingsRtmpServer.self, .init())
        srtlaServer = container.decode(.srtlaServer, SettingsSrtlaServer.self, .init())
        srtClient = container.decode(.srtClient, SettingsSrtClient.self, .init())
        ristServer = container.decode(.ristServer, SettingsRistServer.self, .init())
        rtspClient = container.decode(.rtspClient, SettingsRtspClient.self, .init())
        whipServer = container.decode(.whipServer, SettingsWhipServer.self, .init())
        whepClient = container.decode(.whepClient, SettingsWhepClient.self, .init())
        mobcamClient = container.decode(.mobcamClient, SettingsMobcamClient.self, .init())
        softwareVideoDecoding = container.decode(.softwareVideoDecoding, Bool.self, false)
    }

    func removeSecrets() {
        for stream in rtmpServer.streams {
            stream.streamKey = ""
        }
        for stream in srtlaServer.streams {
            stream.streamId = ""
        }
        for stream in whipServer.streams {
            stream.streamKey = ""
        }
        for stream in srtClient.streams {
            stream.url = secretsRemoved(url: stream.url)
        }
        for stream in rtspClient.streams {
            stream.url = secretsRemoved(url: stream.url)
        }
        for stream in whepClient.streams {
            stream.url = secretsRemoved(url: stream.url)
        }
    }

    func keepSecrets(from old: SettingsIngests) {
        for stream in rtmpServer.streams {
            stream.streamKey = findItem(old.rtmpServer.streams, stream.id)?.streamKey ?? ""
        }
        for stream in srtlaServer.streams {
            stream.streamId = findItem(old.srtlaServer.streams, stream.id)?.streamId ?? ""
        }
        for stream in whipServer.streams {
            stream.streamKey = findItem(old.whipServer.streams, stream.id)?.streamKey ?? ""
        }
        for stream in srtClient.streams {
            stream.url = findItem(old.srtClient.streams, stream.id)?.url ?? ""
        }
        for stream in rtspClient.streams {
            stream.url = findItem(old.rtspClient.streams, stream.id)?.url ?? ""
        }
        for stream in whepClient.streams {
            stream.url = findItem(old.whepClient.streams, stream.id)?.url ?? ""
        }
    }

    func cleanChanges(old: SettingsIngests) {
        for stream in rtmpServer.streams {
            let oldStream = findItem(old.rtmpServer.streams, stream.id)
            stream.streamKey = trimmed(stream.streamKey, oldStream?.streamKey)
        }
        for stream in srtlaServer.streams {
            let oldStream = findItem(old.srtlaServer.streams, stream.id)
            stream.streamId = trimmed(stream.streamId, oldStream?.streamId)
        }
        for stream in whipServer.streams {
            let oldStream = findItem(old.whipServer.streams, stream.id)
            stream.streamKey = trimmed(stream.streamKey, oldStream?.streamKey)
        }
        for stream in srtClient.streams {
            stream.url = cleaned(stream.url, findItem(old.srtClient.streams, stream.id)?.url)
        }
        for stream in rtspClient.streams {
            stream.url = cleaned(stream.url, findItem(old.rtspClient.streams, stream.id)?.url)
        }
        for stream in whepClient.streams {
            stream.url = cleaned(stream.url, findItem(old.whepClient.streams, stream.id)?.url)
        }
    }

    func makeUpMissingSecrets(old: SettingsIngests) {
        for stream in rtmpServer.streams where findItem(old.rtmpServer.streams, stream.id) == nil {
            stream.streamKey = filledIn(stream.streamKey)
        }
        for stream in srtlaServer.streams where findItem(old.srtlaServer.streams, stream.id) == nil {
            stream.streamId = filledIn(stream.streamId)
        }
        for stream in whipServer.streams where findItem(old.whipServer.streams, stream.id) == nil {
            stream.streamKey = filledIn(stream.streamKey)
        }
    }

    private func secretsRemoved(url: String) -> String {
        guard let range = url.range(of: "://") else {
            return ""
        }
        return String(url[..<range.upperBound])
    }

    private func trimmed(_ secret: String, _ old: String?) -> String {
        secret == old ? secret : secret.trim()
    }

    private func cleaned(_ url: String, _ old: String?) -> String {
        url == old ? url : cleanUrl(url: url)
    }

    private func filledIn(_ secret: String) -> String {
        secret.isEmpty ? randomHumanString() : secret
    }

    private func findItem<T: Identifiable>(_ items: [T], _ id: UUID) -> T? where T.ID == UUID {
        items.first { $0.id == id }
    }
}
