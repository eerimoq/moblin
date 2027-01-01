import Foundation

class RemoteControlIngests: Codable {
    var rtmpServer: SettingsRtmpServer = .init()
    var srtlaServer: SettingsSrtlaServer = .init()
    var srtClient: SettingsSrtClient = .init()
    var ristServer: SettingsRistServer = .init()
    var rtspClient: SettingsRtspClient = .init()
    var whipServer: SettingsWhipServer = .init()
    var whepClient: SettingsWhepClient = .init()
    var mobcamClient: SettingsMobcamClient?
    var softwareVideoDecoding: Bool = false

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
        mobcamClient = container.decode(.mobcamClient, SettingsMobcamClient?.self, nil)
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

    func keepSecrets(from old: RemoteControlIngests) {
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

    func cleanChanges(old: RemoteControlIngests) {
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

    func fillInNewStreams(old: RemoteControlIngests) {
        for stream in rtmpServer.streams where findItem(old.rtmpServer.streams, stream.id) == nil {
            stream.streamKey = filledIn(stream.streamKey)
            stream.name = filledIn(stream.name, rtmpServer.streams)
        }
        for stream in srtlaServer.streams where findItem(old.srtlaServer.streams, stream.id) == nil {
            stream.streamId = filledIn(stream.streamId)
            stream.name = filledIn(stream.name, srtlaServer.streams)
        }
        for stream in whipServer.streams where findItem(old.whipServer.streams, stream.id) == nil {
            stream.streamKey = filledIn(stream.streamKey)
            stream.name = filledIn(stream.name, whipServer.streams)
        }
        for stream in ristServer.streams where findItem(old.ristServer.streams, stream.id) == nil {
            stream.name = filledIn(stream.name, ristServer.streams)
        }
        for stream in srtClient.streams where findItem(old.srtClient.streams, stream.id) == nil {
            stream.name = filledIn(stream.name, srtClient.streams)
        }
        for stream in rtspClient.streams where findItem(old.rtspClient.streams, stream.id) == nil {
            stream.name = filledIn(stream.name, rtspClient.streams)
        }
        for stream in whepClient.streams where findItem(old.whepClient.streams, stream.id) == nil {
            stream.name = filledIn(stream.name, whepClient.streams)
        }
        if let mobcamClient {
            let oldStreams = old.mobcamClient?.streams ?? []
            for stream in mobcamClient.streams where findItem(oldStreams, stream.id) == nil {
                stream.name = filledIn(stream.name, mobcamClient.streams)
            }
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

    private func filledIn(_ name: String, _ streams: [some Named]) -> String {
        name.isEmpty ? makeUniqueName(name: String(localized: "My stream"), existingNames: streams) : name
    }

    private func findItem<T: Identifiable>(_ items: [T], _ id: UUID) -> T? where T.ID == UUID {
        items.first { $0.id == id }
    }
}
