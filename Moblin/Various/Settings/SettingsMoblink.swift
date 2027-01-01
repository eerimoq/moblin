import Foundation

class SettingsMoblinkStreamer: Codable, ObservableObject {
    @Published var enabled: Bool = false
    @Published var port: UInt16 = DefaultTcpPorts.moblinkStreamer

    enum CodingKeys: CodingKey {
        case enabled
        case port
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.enabled, enabled)
        try container.encode(.port, port)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        enabled = container.decode(.enabled, Bool.self, false)
        port = container.decode(.port, UInt16.self, DefaultTcpPorts.moblinkStreamer)
    }
}

class SettingsMoblinkRelay: Codable, ObservableObject {
    @Published var enabled: Bool = false
    @Published var name: String = randomName()
    @Published var url: String = ""
    @Published var manual: Bool = false

    enum CodingKeys: CodingKey {
        case enabled
        case name
        case url
        case manual
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.enabled, enabled)
        try container.encode(.name, name)
        try container.encode(.url, url)
        try container.encode(.manual, manual)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        enabled = container.decode(.enabled, Bool.self, false)
        name = container.decode(.name, String.self, randomName())
        url = container.decode(.url, String.self, "") { isValidWebSocketUrl(url: $0) == nil }
        manual = container.decode(.manual, Bool.self, false)
    }
}

class SettingsMoblink: Codable {
    var streamer: SettingsMoblinkStreamer = .init()
    var relay: SettingsMoblinkRelay = .init()
    var password = "1234"

    enum CodingKeys: CodingKey {
        case server
        case client
        case password
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.server, streamer)
        try container.encode(.client, relay)
        try container.encode(.password, password)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        streamer = container.decode(.server, SettingsMoblinkStreamer.self, .init())
        relay = container.decode(.client, SettingsMoblinkRelay.self, .init())
        password = container.decode(.password, String.self, "1234")
    }
}
