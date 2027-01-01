import AppAuthCore
import AVFoundation

enum SettingsStreamCodec: String, Codable, CaseIterable {
    case h265hevc = "H.265/HEVC"
    case h264avc = "H.264/AVC"

    init(from decoder: any Decoder) throws {
        self = try SettingsStreamCodec(rawValue: decoder.singleValueContainer().decode(RawValue.self)) ??
            .h264avc
    }

    func shortString() -> String {
        switch self {
        case .h265hevc:
            "H.265"
        case .h264avc:
            "H.264"
        }
    }
}

enum SettingsStreamH264Profile: String, Codable, CaseIterable {
    case baseline = "Baseline"
    case main = "Main"
    case high = "High"
}

enum SettingsStreamColorRange: String, Codable, CaseIterable {
    case full = "Full"
    case limited = "Limited"

    func toString() -> String {
        switch self {
        case .full:
            String(localized: "Full")
        case .limited:
            String(localized: "Limited")
        }
    }

    func pixelFormatType() -> OSType {
        switch self {
        case .full:
            kCVPixelFormatType_420YpCbCr8BiPlanarFullRange
        case .limited:
            kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
        }
    }
}

enum SettingsStreamRateControl: String, Codable, CaseIterable {
    case abr = "ABR"
    case cbr = "CBR"
    case vbr = "VBR"

    func toString() -> String {
        switch self {
        case .abr:
            String(localized: "ABR (Average)")
        case .cbr:
            String(localized: "CBR (Constant)")
        case .vbr:
            String(localized: "VBR (Variable)")
        }
    }

    func shortString() -> String {
        switch self {
        case .abr:
            String(localized: "ABR")
        case .cbr:
            String(localized: "CBR")
        case .vbr:
            String(localized: "VBR")
        }
    }

    static func cases() -> [SettingsStreamRateControl] {
        var cases: [SettingsStreamRateControl] = [
            .abr,
            .cbr,
        ]
        if #available(iOS 26, *) {
            cases.append(.vbr)
        }
        return cases
    }

    static func makeValid(value: SettingsStreamRateControl) -> SettingsStreamRateControl {
        if #available(iOS 26, *) {
            value
        } else {
            switch value {
            case .vbr:
                .abr
            default:
                value
            }
        }
    }
}

enum SettingsStreamResolution: String, Codable, CaseIterable {
    case r4032x3024 = "4032x3024"
    case r3840x2160 = "3840x2160"
    case r2560x1440 = "2560x1440"
    case r1920x1440 = "1920x1440"
    case r1920x1080 = "1920x1080"
    case r1664x936 = "1664x936"
    case r1280x720 = "1280x720"
    case r1024x768 = "1024x768"
    case r960x540 = "960x540"
    case r854x480 = "854x480"
    case r640x360 = "640x360"
    case r426x240 = "426x240"

    static func > (lhs: SettingsStreamResolution, rhs: SettingsStreamResolution) -> Bool {
        lhs.dimensions(portrait: false).width > rhs.dimensions(portrait: false).width
    }

    func shortString() -> String {
        switch self {
        case .r4032x3024:
            "3024p (4:3)"
        case .r3840x2160:
            "4K"
        case .r2560x1440:
            "1440p"
        case .r1920x1440:
            "1440p (4:3)"
        case .r1920x1080:
            "1080p"
        case .r1664x936:
            "936p"
        case .r1024x768:
            "768p (4:3)"
        case .r1280x720:
            "720p"
        case .r960x540:
            "540p"
        case .r854x480:
            "480p"
        case .r640x360:
            "360p"
        case .r426x240:
            "240p"
        }
    }

    func dimensions(portrait: Bool) -> CMVideoDimensions {
        var size: CMVideoDimensions = switch self {
        case .r4032x3024:
            .init(width: 4032, height: 3024)
        case .r3840x2160:
            .init(width: 3840, height: 2160)
        case .r2560x1440:
            .init(width: 2560, height: 1440)
        case .r1920x1440:
            .init(width: 1920, height: 1440)
        case .r1920x1080:
            .init(width: 1920, height: 1080)
        case .r1664x936:
            .init(width: 1664, height: 936)
        case .r1024x768:
            .init(width: 1024, height: 768)
        case .r1280x720:
            .init(width: 1280, height: 720)
        case .r960x540:
            .init(width: 960, height: 540)
        case .r854x480:
            .init(width: 854, height: 480)
        case .r640x360:
            .init(width: 640, height: 360)
        case .r426x240:
            .init(width: 426, height: 240)
        }
        if portrait {
            size = .init(width: size.height, height: size.width)
        }
        return size
    }
}

let fpss = [120, 100, 60, 50, 30, 25, 15]

enum SettingsStreamSrtImplementation: String, Codable, CaseIterable {
    case moblin = "Moblin"
    case official = "Official"

    func toString() -> String {
        switch self {
        case .moblin:
            String(localized: "Moblin")
        case .official:
            String(localized: "Official")
        }
    }
}

enum SettingsStreamSrtlaImplementation: String, Codable, CaseIterable {
    case classic = "Classic"
    case experimental = "Experimental"

    func toString() -> String {
        switch self {
        case .classic:
            String(localized: "Classic")
        case .experimental:
            String(localized: "Experimental")
        }
    }
}

enum SettingsStreamAudioCodec: String, Codable, CaseIterable {
    case aac = "AAC"
    case opus = "OPUS"

    func toEncoder() -> AudioEncoderSettings.Format {
        switch self {
        case .aac:
            .aac
        case .opus:
            .opus
        }
    }

    func toString() -> String {
        switch self {
        case .aac:
            "AAC"
        case .opus:
            "Opus"
        }
    }

    func mixerSampleRates() -> [SettingsAudioMixerSampleRate] {
        switch self {
        case .aac:
            SettingsAudioMixerSampleRate.allCases
        case .opus:
            [.hz48000]
        }
    }
}

enum SettingsStreamProtocol: String, Codable {
    case rtmp = "RTMP"
    case srt = "SRT"
    case rist = "RIST"
    case whip = "WHIP"
    case mobcam = "Mobcam"

    init(from decoder: any Decoder) throws {
        self = try SettingsStreamProtocol(rawValue: decoder.singleValueContainer().decode(RawValue.self)) ??
            .rtmp
    }
}

enum SettingsStreamDetailedProtocol {
    case rtmp
    case rtmps
    case srt
    case srtla
    case rist
    case whip
    case whips
    case mobcam
}

class SettingsStreamSrtConnectionPriority: Codable, Identifiable {
    var id: UUID = .init()
    var name: String
    var priority: Int = 1
    var enabled: Bool = true
    var relayId: UUID?

    init(name: String) {
        self.name = name
    }

    enum CodingKeys: CodingKey {
        case id
        case name
        case priority
        case enabled
        case relayId
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.name, name)
        try container.encode(.priority, priority)
        try container.encode(.enabled, enabled)
        try container.encode(.relayId, relayId)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        name = container.decode(.name, String.self, "")
        priority = container.decode(.priority, Int.self, 1)
        enabled = container.decode(.enabled, Bool.self, true)
        relayId = container.decode(.relayId, UUID?.self, nil)
    }

    func clone() -> SettingsStreamSrtConnectionPriority {
        let new = SettingsStreamSrtConnectionPriority(name: name)
        new.priority = priority
        new.enabled = enabled
        new.relayId = relayId
        return new
    }
}

class SettingsStreamSrtConnectionPriorities: Codable, @unchecked Sendable {
    var enabled: Bool = false
    var priorities: [SettingsStreamSrtConnectionPriority] = [
        SettingsStreamSrtConnectionPriority(name: "Cellular"),
        SettingsStreamSrtConnectionPriority(name: "WiFi"),
    ]

    func clone() -> SettingsStreamSrtConnectionPriorities {
        let new = SettingsStreamSrtConnectionPriorities()
        new.enabled = enabled
        new.priorities.removeAll()
        for priority in priorities {
            new.priorities.append(priority.clone())
        }
        return new
    }
}

enum SettingsStreamSrtAdaptiveBitrateAlgorithm: Codable, CaseIterable {
    case belabox
    case fastIrl
    case slowIrl
    case customIrl

    init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        if container.contains(CodingKeys.belabox) {
            self = .belabox
        } else if container.contains(CodingKeys.fastIrl) {
            self = .fastIrl
        } else if container.contains(CodingKeys.slowIrl) {
            self = .slowIrl
        } else if container.contains(CodingKeys.customIrl) {
            self = .customIrl
        } else {
            self = .belabox
        }
    }

    func toString() -> String {
        switch self {
        case .belabox:
            String(localized: "BELABOX")
        case .fastIrl:
            String(localized: "Fast IRL")
        case .slowIrl:
            String(localized: "Slow IRL")
        case .customIrl:
            String(localized: "Custom IRL")
        }
    }
}

class SettingsStreamSrtAdaptiveBitrateFastIrlSettings: Codable {
    var packetsInFlight: Int32 = 200
    var minimumBitrate: Float = 250

    init() {}

    enum CodingKeys: CodingKey {
        case packetsInFlight
        case minimumBitrate
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.packetsInFlight, packetsInFlight)
        try container.encode(.minimumBitrate, minimumBitrate)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        packetsInFlight = container.decode(.packetsInFlight, Int32.self, 200)
        minimumBitrate = container.decode(.minimumBitrate, Float.self, 250)
    }

    func clone() -> SettingsStreamSrtAdaptiveBitrateFastIrlSettings {
        let new = SettingsStreamSrtAdaptiveBitrateFastIrlSettings()
        new.packetsInFlight = packetsInFlight
        new.minimumBitrate = minimumBitrate
        return new
    }
}

class SettingsStreamSrtAdaptiveBitrateCustomSettings: Codable {
    var packetsInFlight: Int32 = 200
    var pifDiffIncreaseFactor: Float = 100
    var rttDiffHighDecreaseFactor: Float = 0.9
    var rttDiffHighAllowedSpike: Float = 50
    var rttDiffHighMinimumDecrease: Float = 250
    var minimumBitrate: Float = 250

    init() {}

    enum CodingKeys: CodingKey {
        case packetsInFlight
        case pifDiffIncreaseFactor
        case rttDiffHighDecreaseFactor
        case rttDiffHighAllowedSpike
        case rttDiffHighMinimumDecrease
        case minimumBitrate
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.packetsInFlight, packetsInFlight)
        try container.encode(.pifDiffIncreaseFactor, pifDiffIncreaseFactor)
        try container.encode(.rttDiffHighDecreaseFactor, rttDiffHighDecreaseFactor)
        try container.encode(.rttDiffHighAllowedSpike, rttDiffHighAllowedSpike)
        try container.encode(.rttDiffHighMinimumDecrease, rttDiffHighMinimumDecrease)
        try container.encode(.minimumBitrate, minimumBitrate)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        packetsInFlight = container.decode(.packetsInFlight, Int32.self, 200)
        pifDiffIncreaseFactor = container.decode(.pifDiffIncreaseFactor, Float.self, 100)
        rttDiffHighDecreaseFactor = container.decode(.rttDiffHighDecreaseFactor, Float.self, 0.9)
        rttDiffHighAllowedSpike = container.decode(.rttDiffHighAllowedSpike, Float.self, 50)
        rttDiffHighMinimumDecrease = container.decode(.rttDiffHighMinimumDecrease, Float.self, 250)
        minimumBitrate = container.decode(.minimumBitrate, Float.self, 250)
    }

    func clone() -> SettingsStreamSrtAdaptiveBitrateCustomSettings {
        let new = SettingsStreamSrtAdaptiveBitrateCustomSettings()
        new.packetsInFlight = packetsInFlight
        new.pifDiffIncreaseFactor = pifDiffIncreaseFactor
        new.rttDiffHighDecreaseFactor = rttDiffHighDecreaseFactor
        new.rttDiffHighAllowedSpike = rttDiffHighAllowedSpike
        new.rttDiffHighMinimumDecrease = rttDiffHighMinimumDecrease
        new.minimumBitrate = minimumBitrate
        return new
    }
}

class SettingsStreamSrtAdaptiveBitrateBelaboxSettings: Codable {
    var minimumBitrate: Float = 250

    init() {}

    enum CodingKeys: CodingKey {
        case minimumBitrate
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.minimumBitrate, minimumBitrate)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        minimumBitrate = container.decode(.minimumBitrate, Float.self, 250)
    }

    func clone() -> SettingsStreamSrtAdaptiveBitrateBelaboxSettings {
        let new = SettingsStreamSrtAdaptiveBitrateBelaboxSettings()
        new.minimumBitrate = minimumBitrate
        return new
    }
}

class SettingsStreamSrtAdaptiveBitrate: Codable, ObservableObject {
    @Published var algorithm: SettingsStreamSrtAdaptiveBitrateAlgorithm = .belabox
    var fastIrlSettings: SettingsStreamSrtAdaptiveBitrateFastIrlSettings = .init()
    var customSettings: SettingsStreamSrtAdaptiveBitrateCustomSettings = .init()
    var belaboxSettings: SettingsStreamSrtAdaptiveBitrateBelaboxSettings = .init()

    init() {}

    enum CodingKeys: CodingKey {
        case algorithm
        case fastIrlSettings
        case customSettings
        case belaboxSettings
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.algorithm, algorithm)
        try container.encode(.fastIrlSettings, fastIrlSettings)
        try container.encode(.customSettings, customSettings)
        try container.encode(.belaboxSettings, belaboxSettings)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        algorithm = container.decode(.algorithm, SettingsStreamSrtAdaptiveBitrateAlgorithm.self, .belabox)
        fastIrlSettings = container.decode(
            .fastIrlSettings,
            SettingsStreamSrtAdaptiveBitrateFastIrlSettings.self,
            .init()
        )
        customSettings = container.decode(
            .customSettings,
            SettingsStreamSrtAdaptiveBitrateCustomSettings.self,
            .init()
        )
        belaboxSettings = container.decode(
            .belaboxSettings,
            SettingsStreamSrtAdaptiveBitrateBelaboxSettings.self,
            .init()
        )
    }

    func clone() -> SettingsStreamSrtAdaptiveBitrate {
        let new = SettingsStreamSrtAdaptiveBitrate()
        new.algorithm = algorithm
        new.fastIrlSettings = fastIrlSettings.clone()
        new.customSettings = customSettings.clone()
        new.belaboxSettings = belaboxSettings.clone()
        return new
    }
}

class SettingsStreamSrt: Codable, ObservableObject {
    static func isValidLatency(latency: Int32) -> Bool {
        (0 ... 65535).contains(latency)
    }

    @Published var latency: Int32 = defaultSrtLatency
    @Published var maximumBandwidthFollowInput: Bool = true
    var overheadBandwidth: Int32 = 25
    @Published var adaptiveBitrateEnabled: Bool = true
    var adaptiveBitrate: SettingsStreamSrtAdaptiveBitrate = .init()
    var connectionPriorities: SettingsStreamSrtConnectionPriorities = .init()
    @Published var dnsLookupStrategy: SettingsDnsLookupStrategy = .system
    @Published var implementation: SettingsStreamSrtImplementation = .moblin
    @Published var srtlaImplementation: SettingsStreamSrtlaImplementation = .classic
    @Published var bigPackets: Bool = true

    init() {}

    enum CodingKeys: CodingKey {
        case latency
        case maximumBandwidthFollowInput
        case overheadBandwidth
        case adaptiveBitrateEnabled
        case adaptiveBitrate
        case connectionPriorities
        case dnsLookupStrategy
        case implementation
        case srtlaImplementation
        case bigPackets
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.latency, latency)
        try container.encode(.maximumBandwidthFollowInput, maximumBandwidthFollowInput)
        try container.encode(.overheadBandwidth, overheadBandwidth)
        try container.encode(.adaptiveBitrateEnabled, adaptiveBitrateEnabled)
        try container.encode(.adaptiveBitrate, adaptiveBitrate)
        try container.encode(.connectionPriorities, connectionPriorities)
        try container.encode(.dnsLookupStrategy, dnsLookupStrategy)
        try container.encode(.implementation, implementation)
        try container.encode(.srtlaImplementation, srtlaImplementation)
        try container.encode(.bigPackets, bigPackets)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        latency = container.decode(.latency, Int32.self, defaultSrtLatency)
        maximumBandwidthFollowInput = container.decode(.maximumBandwidthFollowInput, Bool.self, true)
        overheadBandwidth = container.decode(.overheadBandwidth, Int32.self, 25)
        adaptiveBitrateEnabled = container.decode(.adaptiveBitrateEnabled, Bool.self, true)
        adaptiveBitrate = container.decode(.adaptiveBitrate, SettingsStreamSrtAdaptiveBitrate.self, .init())
        connectionPriorities = container.decode(.connectionPriorities,
                                                SettingsStreamSrtConnectionPriorities.self,
                                                .init())
        dnsLookupStrategy = container.decode(.dnsLookupStrategy, SettingsDnsLookupStrategy.self, .system)
        implementation = container.decode(.implementation, SettingsStreamSrtImplementation.self, .moblin)
        srtlaImplementation = container.decode(.srtlaImplementation,
                                               SettingsStreamSrtlaImplementation.self,
                                               .classic)
        bigPackets = container.decode(.bigPackets, Bool.self, true)
    }

    func mpegtsPacketsPerPacket() -> Int {
        if bigPackets {
            7
        } else {
            6
        }
    }

    func clone() -> SettingsStreamSrt {
        let new = SettingsStreamSrt()
        new.latency = latency
        new.overheadBandwidth = overheadBandwidth
        new.maximumBandwidthFollowInput = maximumBandwidthFollowInput
        new.adaptiveBitrateEnabled = adaptiveBitrateEnabled
        new.adaptiveBitrate = adaptiveBitrate.clone()
        new.connectionPriorities = connectionPriorities.clone()
        new.dnsLookupStrategy = dnsLookupStrategy
        new.implementation = implementation
        new.srtlaImplementation = srtlaImplementation
        new.bigPackets = bigPackets
        return new
    }
}

class SettingsStreamRtmp: Codable {
    var adaptiveBitrateEnabled: Bool = true

    func clone() -> SettingsStreamRtmp {
        let new = SettingsStreamRtmp()
        new.adaptiveBitrateEnabled = adaptiveBitrateEnabled
        return new
    }
}

class SettingsStreamRist: Codable {
    var adaptiveBitrateEnabled: Bool = true
    var bonding: Bool = true

    func clone() -> SettingsStreamRist {
        let new = SettingsStreamRist()
        new.adaptiveBitrateEnabled = adaptiveBitrateEnabled
        new.bonding = bonding
        return new
    }
}

struct SettingsHttpHeader: Codable, Equatable {
    var name: String = ""
    var value: String = ""

    init(name: String = "", value: String = "") {
        self.name = name
        self.value = value
    }

    enum CodingKeys: CodingKey {
        case name
        case value
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.name, name)
        try container.encode(.value, value)
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        name = container.decode(.name, String.self, "")
        value = container.decode(.value, String.self, "")
    }
}

enum SettingsStreamWhipHttpTransport: Codable, CaseIterable {
    case standard
    case remoteControl

    func toString() -> String {
        switch self {
        case .standard:
            String(localized: "Standard")
        case .remoteControl:
            String(localized: "Remote control")
        }
    }
}

class SettingsStreamWhip: Codable, ObservableObject {
    @Published var headers: [SettingsHttpHeader] = []
    @Published var httpTransport: SettingsStreamWhipHttpTransport = .standard

    init() {}

    enum CodingKeys: CodingKey {
        case headers
        case httpTransport
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.headers, headers)
        try container.encode(.httpTransport, httpTransport)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        headers = container.decode(.headers, [SettingsHttpHeader].self, [])
        httpTransport = container.decode(.httpTransport, SettingsStreamWhipHttpTransport.self, .standard)
    }

    func clone() -> SettingsStreamWhip {
        let new = SettingsStreamWhip()
        new.headers = headers
        new.httpTransport = httpTransport
        return new
    }
}

class SettingsStreamChat: Codable, @unchecked Sendable {
    var bttvEmotes: Bool = false
    var ffzEmotes: Bool = false
    var seventvEmotes: Bool = false

    func clone() -> SettingsStreamChat {
        let new = SettingsStreamChat()
        new.bttvEmotes = bttvEmotes
        new.ffzEmotes = ffzEmotes
        new.seventvEmotes = seventvEmotes
        return new
    }
}

class SettingsStreamRecording: Codable, ObservableObject {
    @Published var overrideStream: Bool = false
    @Published var resolution: SettingsStreamResolution = SettingsStream.defaultResolution
    @Published var fps: Int = SettingsStream.defaultFps
    @Published var videoCodec: SettingsStreamCodec = .h265hevc
    @Published var videoBitrate: UInt32 = 0
    @Published var maxKeyFrameInterval: Int32 = 0
    @Published var audioBitrate: UInt32 = 128_000
    @Published var autoStartRecording: Bool = false
    @Published var autoStopRecording: Bool = false
    @Published var cleanRecordings: Bool = false
    @Published var cleanSnapshots: Bool = false
    @Published var recordingPath: Data?

    init() {}

    enum CodingKeys: CodingKey {
        case overrideStream
        case resolution
        case fps
        case videoCodec
        case videoBitrate
        case maxKeyFrameInterval
        case audioBitrate
        case autoStartRecording
        case autoStopRecording
        case cleanRecordings
        case cleanSnapshots
        case recordingPath
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.overrideStream, overrideStream)
        try container.encode(.resolution, resolution)
        try container.encode(.fps, fps)
        try container.encode(.videoCodec, videoCodec)
        try container.encode(.videoBitrate, videoBitrate)
        try container.encode(.maxKeyFrameInterval, maxKeyFrameInterval)
        try container.encode(.audioBitrate, audioBitrate)
        try container.encode(.autoStartRecording, autoStartRecording)
        try container.encode(.autoStopRecording, autoStopRecording)
        try container.encode(.cleanRecordings, cleanRecordings)
        try container.encode(.cleanSnapshots, cleanSnapshots)
        try container.encode(.recordingPath, recordingPath)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        overrideStream = container.decode(.overrideStream, Bool.self, false)
        resolution = container.decode(
            .resolution,
            SettingsStreamResolution.self,
            SettingsStream.defaultResolution
        )
        fps = container.decode(.fps, Int.self, SettingsStream.defaultFps)
        videoCodec = container.decode(.videoCodec, SettingsStreamCodec.self, .h265hevc)
        videoBitrate = container.decode(.videoBitrate, UInt32.self, 0)
        maxKeyFrameInterval = container.decode(.maxKeyFrameInterval, Int32.self, 0)
        audioBitrate = container.decode(.audioBitrate, UInt32.self, 128_000)
        autoStartRecording = container.decode(.autoStartRecording, Bool.self, false)
        autoStopRecording = container.decode(.autoStopRecording, Bool.self, false)
        cleanRecordings = container.decode(.cleanRecordings, Bool.self, false)
        cleanSnapshots = container.decode(.cleanSnapshots, Bool.self, false)
        recordingPath = container.decode(.recordingPath, Data?.self, nil)
    }

    func clone() -> SettingsStreamRecording {
        let new = SettingsStreamRecording()
        new.overrideStream = overrideStream
        new.resolution = resolution
        new.fps = fps
        new.videoCodec = videoCodec
        new.videoBitrate = videoBitrate
        new.maxKeyFrameInterval = maxKeyFrameInterval
        new.audioBitrate = audioBitrate
        new.autoStartRecording = autoStartRecording
        new.autoStopRecording = autoStopRecording
        new.cleanRecordings = cleanRecordings
        new.cleanSnapshots = cleanSnapshots
        new.recordingPath = recordingPath
        return new
    }

    func videoBitrateString() -> String {
        if videoBitrate != 0 {
            formatBytesPerSecond(speed: Int64(videoBitrate))
        } else {
            String(localized: "Auto")
        }
    }

    func maxKeyFrameIntervalString() -> String {
        if maxKeyFrameInterval != 0 {
            formatShortDuration(seconds: Int(maxKeyFrameInterval))
        } else {
            String(localized: "Auto")
        }
    }

    func audioBitrateString() -> String {
        if audioBitrate != 0 {
            formatBytesPerSecond(speed: Int64(audioBitrate))
        } else {
            String(localized: "Auto")
        }
    }

    func isDefaultRecordingPath() -> Bool {
        recordingPath == nil
    }
}

class SettingsStreamPreviewStream: Codable, ObservableObject {
    @Published var url: String = ""
    @Published var resolution: SettingsStreamResolution = .r640x360
    @Published var bitrate: UInt32 = 500_000

    init() {}

    enum CodingKeys: CodingKey {
        case url
        case resolution
        case bitrate
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.url, url)
        try container.encode(.resolution, resolution)
        try container.encode(.bitrate, bitrate)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        url = container.decode(.url, String.self, "")
        resolution = container.decode(.resolution, SettingsStreamResolution.self, .r640x360)
        bitrate = container.decode(.bitrate, UInt32.self, 500_000)
    }

    func clone() -> SettingsStreamPreviewStream {
        let new = SettingsStreamPreviewStream()
        new.url = url
        new.resolution = resolution
        new.bitrate = bitrate
        return new
    }
}

enum SettingsStreamReplayTransitionType: String, Codable, CaseIterable {
    case fade
    case stingers
    case none

    init(from decoder: any Decoder) throws {
        self = try SettingsStreamReplayTransitionType(rawValue: decoder.singleValueContainer()
            .decode(RawValue.self)) ??
            .fade
    }

    func toString() -> String {
        switch self {
        case .fade:
            String(localized: "Fade")
        case .stingers:
            String(localized: "Stingers")
        case .none:
            String(localized: "None")
        }
    }
}

struct SettingsStreamReplayStinger: Codable {
    var id: UUID = .init()
    var name: String = ""
    var transitionPoint: Double = 0.5

    func makeFilename() -> String? {
        guard let fileExtension = URL(string: "file:///\(name)")?.pathExtension else {
            return nil
        }
        return "\(id).\(fileExtension)"
    }
}

class SettingsStreamReplay: Codable, ObservableObject {
    @Published var enabled: Bool = false
    @Published var transitionType: SettingsStreamReplayTransitionType = .fade
    @Published var inStinger: SettingsStreamReplayStinger = .init()
    @Published var outStinger: SettingsStreamReplayStinger = .init()
    @Published var postTriggerDelay: Int = 3
    @Published var layout: SettingsWidgetLayout = .init()
    var centerOffsetMigrated: Bool = true
    var enterForegroundCountAtLatestUsage: Int?

    init() {}

    enum CodingKeys: CodingKey {
        case enabled
        case fade
        case transitionType
        case inStinger
        case outStinger
        case postTriggerDelay
        case x
        case y
        case size
        case alignment
        case centerOffsetMigrated
        case enterForegroundCountAtLatestUsage
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.enabled, enabled)
        try container.encode(.transitionType, transitionType)
        try container.encode(.inStinger, inStinger)
        try container.encode(.outStinger, outStinger)
        try container.encode(.postTriggerDelay, postTriggerDelay)
        try container.encode(.x, layout.x)
        try container.encode(.y, layout.y)
        try container.encode(.size, layout.size)
        try container.encode(.alignment, layout.alignment)
        try container.encode(.centerOffsetMigrated, centerOffsetMigrated)
        try container.encode(.enterForegroundCountAtLatestUsage, enterForegroundCountAtLatestUsage)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        enabled = container.decode(.enabled, Bool.self, false)
        if let fade = try? container.decode(Bool.self, forKey: .fade) {
            if fade {
                transitionType = .fade
            } else {
                transitionType = .none
            }
        } else {
            transitionType = container.decode(.transitionType, SettingsStreamReplayTransitionType.self, .fade)
        }
        inStinger = container.decode(.inStinger, SettingsStreamReplayStinger.self, .init())
        outStinger = container.decode(.outStinger, SettingsStreamReplayStinger.self, .init())
        postTriggerDelay = container.decode(.postTriggerDelay, Int.self, 3)
        layout.x = container.decode(.x, Double.self, 0.0)
        layout.y = container.decode(.y, Double.self, 0.0)
        layout.size = container.decode(.size, Double.self, 100.0)
        layout.alignment = container.decode(.alignment, SettingsAlignment.self, .topLeft)
        centerOffsetMigrated = container.decode(.centerOffsetMigrated, Bool.self, false)
        if !centerOffsetMigrated {
            layout.resetCenterOffsets()
            centerOffsetMigrated = true
        }
        enterForegroundCountAtLatestUsage = container.decode(.enterForegroundCountAtLatestUsage,
                                                             Int?.self,
                                                             nil)
    }

    func clone() -> SettingsStreamReplay {
        let new = SettingsStreamReplay()
        new.enabled = enabled
        new.transitionType = transitionType
        new.inStinger = inStinger
        new.outStinger = outStinger
        new.postTriggerDelay = postTriggerDelay
        new.layout = layout
        new.enterForegroundCountAtLatestUsage = enterForegroundCountAtLatestUsage
        return new
    }
}

class SettingsStreamTwitchReward: Codable, Identifiable {
    var id: UUID = .init()
    // periphery:ignore
    var rewardId: String = ""
    var title: String = ""
    var alert: SettingsWidgetAlertsAlert = .init()
}

let maximumNumberOfTwitchRaidChannels = 10

class SettingsStreamTwitchRaidChannel: Codable, Identifiable {
    var id: String {
        channelId
    }

    var channelId: String = ""
    var channelName: String = ""
    var timestamp: Date = .init()

    init(channelId: String, channelName: String) {
        self.channelId = channelId
        self.channelName = channelName
    }

    enum CodingKeys: CodingKey {
        case channelId
        case channelName
        case timestamp
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.channelId, channelId)
        try container.encode(.channelName, channelName)
        try container.encode(.timestamp, timestamp)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        channelId = container.decode(.channelId, String.self, "")
        channelName = container.decode(.channelName, String.self, "")
        timestamp = container.decode(.timestamp, Date.self, .init())
    }

    func clone() -> SettingsStreamTwitchRaidChannel {
        let new = SettingsStreamTwitchRaidChannel(channelId: channelId, channelName: channelName)
        new.timestamp = timestamp
        return new
    }
}

func appendTwitchRaidChannel(_ channels: [SettingsStreamTwitchRaidChannel],
                             channelId: String,
                             channelName: String) -> [SettingsStreamTwitchRaidChannel]
{
    var channels = channels.filter { $0.channelId != channelId }
    channels.insert(.init(channelId: channelId, channelName: channelName), at: 0)
    return Array(channels.prefix(maximumNumberOfTwitchRaidChannels))
}

class SettingsStreamMultiStreamingDestination: Codable, Identifiable, ObservableObject, Named {
    static let baseName = String(localized: "My destination")
    var id: UUID = .init()
    @Published var name: String = baseName
    @Published var url: String = defaultRtmpStreamUrl
    @Published var enabled: Bool = false

    init() {}

    enum CodingKeys: CodingKey {
        case name
        case url
        case enabled
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.name, name)
        try container.encode(.url, url)
        try container.encode(.enabled, enabled)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        name = container.decode(.name, String.self, Self.baseName)
        url = container.decode(.url, String.self, defaultRtmpStreamUrl)
        enabled = container.decode(.enabled, Bool.self, false)
    }

    func clone() -> SettingsStreamMultiStreamingDestination {
        let new = SettingsStreamMultiStreamingDestination()
        new.name = name
        new.url = url
        new.enabled = enabled
        return new
    }
}

class SettingsStreamMultiStreaming: Codable, ObservableObject {
    @Published var destinations: [SettingsStreamMultiStreamingDestination] = []

    init() {}

    enum CodingKeys: CodingKey {
        case destinations
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.destinations, destinations)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        destinations = container.decode(.destinations, [SettingsStreamMultiStreamingDestination].self, [])
    }

    func clone() -> SettingsStreamMultiStreaming {
        let new = SettingsStreamMultiStreaming()
        for destination in destinations {
            new.destinations.append(destination.clone())
        }
        return new
    }
}

class SettingsTwitchAlerts: Codable, ObservableObject {
    @Published var follows: Bool = true
    @Published var subscriptions: Bool = true
    @Published var giftSubscriptions: Bool = true
    @Published var resubscriptions: Bool = true
    @Published var rewards: Bool = true
    @Published var raids: Bool = true
    @Published var cheers: Bool = true
    @Published var minimumCheerBits: Int = 0
    @Published var watchStreaks: Bool = true
    @Published var minimumWatchStreak: Int = 5
    @Published var sharedChat: Bool = false

    init() {}

    enum CodingKeys: CodingKey {
        case follows
        case subscriptions
        case giftSubscriptions
        case resubscriptions
        case rewards
        case raids
        case cheers
        case minimumCheerBits
        case watchStreaks
        case minimumWatchStreak
        case sharedChat
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.follows, follows)
        try container.encode(.subscriptions, subscriptions)
        try container.encode(.giftSubscriptions, giftSubscriptions)
        try container.encode(.resubscriptions, resubscriptions)
        try container.encode(.rewards, rewards)
        try container.encode(.raids, raids)
        try container.encode(.cheers, cheers)
        try container.encode(.minimumCheerBits, minimumCheerBits)
        try container.encode(.watchStreaks, watchStreaks)
        try container.encode(.minimumWatchStreak, minimumWatchStreak)
        try container.encode(.sharedChat, sharedChat)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        follows = container.decode(.follows, Bool.self, true)
        subscriptions = container.decode(.subscriptions, Bool.self, true)
        giftSubscriptions = container.decode(.giftSubscriptions, Bool.self, true)
        resubscriptions = container.decode(.resubscriptions, Bool.self, true)
        rewards = container.decode(.rewards, Bool.self, true)
        raids = container.decode(.raids, Bool.self, true)
        cheers = container.decode(.cheers, Bool.self, true)
        minimumCheerBits = container.decode(.minimumCheerBits, Int.self, 0)
        watchStreaks = container.decode(.watchStreaks, Bool.self, true)
        minimumWatchStreak = container.decode(.minimumWatchStreak, Int.self, 5)
        sharedChat = container.decode(.sharedChat, Bool.self, false)
    }

    func clone() -> SettingsTwitchAlerts {
        let new = SettingsTwitchAlerts()
        new.follows = follows
        new.subscriptions = subscriptions
        new.giftSubscriptions = giftSubscriptions
        new.resubscriptions = resubscriptions
        new.rewards = rewards
        new.raids = raids
        new.cheers = cheers
        new.minimumCheerBits = minimumCheerBits
        new.watchStreaks = watchStreaks
        new.minimumWatchStreak = minimumWatchStreak
        new.sharedChat = sharedChat
        return new
    }

    func isBitsEnabled(amount: Int) -> Bool {
        cheers && amount >= minimumCheerBits
    }

    func isWatchStreakEnabled(count: Int) -> Bool {
        watchStreaks && count >= minimumWatchStreak
    }
}

class SettingsKickAlerts: Codable, ObservableObject {
    @Published var subscriptions: Bool = true
    @Published var giftedSubscriptions: Bool = true
    @Published var rewards: Bool = true
    @Published var hosts: Bool = true
    @Published var bans: Bool = true
    @Published var kicks: Bool = true
    @Published var minimumKicks: Int = 0

    init() {}

    enum CodingKeys: CodingKey {
        case subscriptions
        case giftedSubscriptions
        case rewards
        case hosts
        case bans
        case kicks
        case minimumKicks
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.subscriptions, subscriptions)
        try container.encode(.giftedSubscriptions, giftedSubscriptions)
        try container.encode(.rewards, rewards)
        try container.encode(.hosts, hosts)
        try container.encode(.bans, bans)
        try container.encode(.kicks, kicks)
        try container.encode(.minimumKicks, minimumKicks)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        subscriptions = container.decode(.subscriptions, Bool.self, true)
        giftedSubscriptions = container.decode(.giftedSubscriptions, Bool.self, true)
        rewards = container.decode(.rewards, Bool.self, true)
        hosts = container.decode(.hosts, Bool.self, true)
        bans = container.decode(.bans, Bool.self, true)
        kicks = container.decode(.kicks, Bool.self, true)
        minimumKicks = container.decode(.minimumKicks, Int.self, 0)
    }

    func clone() -> SettingsKickAlerts {
        let new = SettingsKickAlerts()
        new.subscriptions = subscriptions
        new.giftedSubscriptions = giftedSubscriptions
        new.rewards = rewards
        new.hosts = hosts
        new.bans = bans
        new.kicks = kicks
        new.minimumKicks = minimumKicks
        return new
    }

    func isKicksEnabled(amount: Int) -> Bool {
        kicks && amount >= minimumKicks
    }
}

class SettingsVkVideoLiveAlerts: Codable, ObservableObject {
    @Published var follows: Bool = true
    @Published var subscriptions: Bool = true
    @Published var rewards: Bool = true
    @Published var raids: Bool = true

    init() {}

    enum CodingKeys: CodingKey {
        case follows
        case subscriptions
        case rewards
        case raids
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.follows, follows)
        try container.encode(.subscriptions, subscriptions)
        try container.encode(.rewards, rewards)
        try container.encode(.raids, raids)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        follows = container.decode(.follows, Bool.self, true)
        subscriptions = container.decode(.subscriptions, Bool.self, true)
        rewards = container.decode(.rewards, Bool.self, true)
        raids = container.decode(.raids, Bool.self, true)
    }

    func clone() -> SettingsVkVideoLiveAlerts {
        let new = SettingsVkVideoLiveAlerts()
        new.follows = follows
        new.subscriptions = subscriptions
        new.rewards = rewards
        new.raids = raids
        return new
    }
}

class SettingsStream: Codable, Identifiable, Equatable, ObservableObject, Named, @unchecked Sendable {
    static let baseName = String(localized: "My stream")
    static let defaultRealtimeIrlBaseUrl = "https://rtirl.com/api"
    static let defaultResolution: SettingsStreamResolution = .r1920x1080
    static let defaultFps: Int = 30

    static func isValidFps(fps: Int) -> Bool {
        fpss.contains(fps)
    }

    static func isValidBitrate(bitrate: UInt32) -> Bool {
        (50000 ... 50_000_000).contains(bitrate)
    }

    static func isValidMaxKeyFrameInterval(interval: Int32) -> Bool {
        (0 ... 10).contains(interval)
    }

    static func isValidAudioBitrate(bitrate: Int) -> Bool {
        (32000 ... 320_000).contains(bitrate) && bitrate % 32000 == 0
    }

    @Published var name: String
    var id: UUID = .init()
    var enabled: Bool = false
    @Published var url: String = defaultStreamUrl
    @Published var twitchChannelName: String = ""
    var twitchChannelId: String = ""
    private var twitchShowFollows: Bool?
    var twitchChatAlerts: SettingsTwitchAlerts = .init()
    var twitchToastAlerts: SettingsTwitchAlerts = .init()
    var twitchAccessToken: String = ""
    var twitchLoggedIn: Bool = false
    var twitchWantsToBeLoggedIn: Bool = false
    var twitchNotLoggedInCount: Int = 0
    var twitchRewards: [SettingsStreamTwitchReward] = []
    @Published var twitchRaidsSent: [SettingsStreamTwitchRaidChannel] = []
    @Published var twitchRaidsReceived: [SettingsStreamTwitchRaidChannel] = []
    @Published var kickChannelName: String = ""
    @Published var kickChannelId: String?
    @Published var kickChatroomChannelId: String?
    @Published var kickSlug: String?
    var kickAccessToken: String = ""
    @Published var kickLoggedIn: Bool = false
    var kickWantsToBeLoggedIn: Bool = false
    var kickNotLoggedInCount: Int = 0
    var kickChatAlerts: SettingsKickAlerts = .init()
    var kickToastAlerts: SettingsKickAlerts = .init()
    @Published var vkVideoLiveChannelUrl: String = ""
    @Published var vkVideoLiveChannelNick: String = ""
    var vkVideoLiveAccessToken: String = ""
    @Published var vkVideoLiveLoggedIn: Bool = false
    var vkVideoLiveChatAlerts: SettingsVkVideoLiveAlerts = .init()
    var vkVideoLiveToastAlerts: SettingsVkVideoLiveAlerts = .init()
    @Published var youTubeAuthState: OIDAuthState?
    var youTubeWantsToBeLoggedIn: Bool = false
    var youTubeNotLoggedInCount: Int = 0
    @Published var youTubeVideoIds: String = ""
    @Published var youTubeHandle: String = ""
    @Published var youTubeScheduleStreamTitle: String = ""
    @Published var youTubeScheduleStreamVisibility: YouTubeApiLiveBroadcaseVisibility = .public
    @Published var youTubeScheduleStreamAutoStop: Bool = true
    @Published var soopChannelName: String = ""
    var soopStreamId: String = ""
    @Published var doinkAccessToken: String = ""
    @Published var doinkChannelName: String = ""
    var openStreamingPlatformUrl: String = ""
    var openStreamingPlatformChannelId: String = ""
    @Published var obsWebSocketEnabled: Bool = false
    var obsWebSocketUrl: String = ""
    var obsWebSocketPassword: String = ""
    @Published var obsSourceName: String = ""
    var obsMainScene: String = ""
    var obsBrbScene: String = ""
    var obsBrbSceneVideoSourceBroken: Bool = false
    var obsAutoStartStream: Bool = false
    var obsAutoStopStream: Bool = false
    var obsAutoStartRecording: Bool = false
    var obsAutoStopRecording: Bool = false
    @Published var streamingDirectlyToObs: Bool = false
    var discordSnapshotWebhook: String = ""
    var discordChatBotSnapshotWebhook: String = ""
    @Published var discordSnapshotWebhookOnlyWhenLive: Bool = true
    @Published var resolution: SettingsStreamResolution = SettingsStream.defaultResolution
    @Published var fps: Int = SettingsStream.defaultFps
    @Published var lowLightBoost: Bool = false
    @Published var bitrate: UInt32 = 5_000_000
    @Published var rateControl: SettingsStreamRateControl = .abr
    @Published var codec: SettingsStreamCodec = .h265hevc
    @Published var h264Profile: SettingsStreamH264Profile = .main
    @Published var colorRange: SettingsStreamColorRange = .full
    @Published var bFrames: Bool = false
    @Published var adaptiveEncoderResolution: Bool = false
    @Published var adaptiveEncoderResolutionThreashold: Double = 1
    var adaptiveBitrate: Bool = true
    var srt: SettingsStreamSrt = .init()
    var rtmp: SettingsStreamRtmp = .init()
    var rist: SettingsStreamRist = .init()
    var whip: SettingsStreamWhip = .init()
    @Published var maxKeyFrameInterval: Int32 = 2
    @Published var audioCodec: SettingsStreamAudioCodec = .aac
    var audioBitrate: Int = 128_000
    var chat: SettingsStreamChat = .init()
    var recording: SettingsStreamRecording = .init()
    @Published var realtimeIrlEnabled: Bool = false
    @Published var realtimeIrlBaseUrl = defaultRealtimeIrlBaseUrl
    @Published var realtimeIrlPushKey: String = ""
    @Published var portrait: Bool = false
    @Published var backgroundStreaming: Bool = false
    @Published var backgroundStreamingPiP: Bool = true
    @Published var estimatedViewerDelay: Float = 8.0
    @Published var ntpPoolAddress: String = "time.apple.com"
    @Published var timecodesEnabled: Bool = false
    var replay: SettingsStreamReplay = .init()
    @Published var goLiveNotificationDiscordMessage: String = ""
    @Published var goLiveNotificationDiscordWebhookUrl: String = ""
    @Published var goLiveNotificationMoblinWebsite: Bool = false
    @Published var multiStreaming: SettingsStreamMultiStreaming = .init()
    var previewStream: SettingsStreamPreviewStream = .init()
    @Published var autoGoLive: Bool = false

    static func == (lhs: SettingsStream, rhs: SettingsStream) -> Bool {
        lhs.id == rhs.id
    }

    init(name: String) {
        self.name = name
    }

    enum CodingKeys: CodingKey {
        case name
        case id
        case enabled
        case url
        case twitchChannelName
        case twitchChannelId
        case twitchShowFollows
        case twitchChatAlerts
        case twitchToastAlerts
        case twitchAccessToken
        case twitchLoggedIn
        case twitchWantsToBeLoggedIn
        case twitchNotLoggedInCount
        case twitchRewards
        case twitchRaidsSent
        case twitchRaidsReceived
        case kickChannelName
        case kickChannelId
        case kickChatroomChannelId
        case kickSlug
        case kickAccessToken
        case kickLoggedIn
        case kickWantsToBeLoggedIn
        case kickNotLoggedInCount
        case kickChatAlerts
        case kickToastAlerts
        case vkVideoLiveChannelUrl
        case vkVideoLiveChannelNick
        case vkVideoLiveAccessToken
        case vkVideoLiveLoggedIn
        case vkVideoLiveChatAlerts
        case vkVideoLiveToastAlerts
        case youTubeVideoId
        case youTubeWantsToBeLoggedIn
        case youTubeNotLoggedInCount
        case youTubeHandle
        case youTubeScheduleStreamTitle
        case youTubeScheduleStreamVisibility
        case youTubeScheduleStreamAutoStop
        case afreecaTvChannelName
        case afreecaTvStreamId
        case doinkChannelName
        case openStreamingPlatformUrl
        case openStreamingPlatformChannelId
        case obsWebSocketEnabled
        case obsWebSocketUrl
        case obsWebSocketPassword
        case obsSourceName
        case obsMainScene
        case obsBrbScene
        case obsBrbSceneVideoSourceBroken
        case obsAutoStartStream
        case obsAutoStopStream
        case obsAutoStartRecording
        case obsAutoStopRecording
        case streamingDirectlyToObs
        case discordSnapshotWebhook
        case discordChatBotSnapshotWebhook
        case discordSnapshotWebhookOnlyWhenLive
        case resolution
        case fps
        case autoFps
        case bitrate
        case bitrateRateControl
        case codec
        case h264Profile
        case colorRange
        case bFrames
        case adaptiveEncoderResolution
        case adaptiveEncoderResolutionThreashold
        case adaptiveBitrate
        case srt
        case rtmp
        case rist
        case whip
        case captureSessionPresetEnabled
        case captureSessionPreset
        case maxKeyFrameInterval
        case audioCodec
        case audioBitrate
        case chat
        case recording
        case realtimeIrlEnabled
        case realtimeIrlBaseUrl
        case realtimeIrlPushKey
        case portrait
        case backgroundStreaming
        case backgroundStreamingPiP
        case estimatedViewerDelay
        case ntpPoolAddress
        case timecodesEnabled
        case replay
        case goLiveNotificationDiscordMessage
        case goLiveNotificationDiscordWebhookUrl
        case goLiveNotificationMoblinWebsite
        case multiStreaming
        case previewStream
        case autoGoLive
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.name, name)
        try container.encode(.id, id)
        try container.encode(.enabled, enabled)
        try container.encode(.url, url)
        try container.encode(.twitchChannelName, twitchChannelName)
        try container.encode(.twitchChannelId, twitchChannelId)
        try container.encode(.twitchShowFollows, twitchShowFollows)
        try container.encode(.twitchAccessToken, twitchAccessToken)
        try container.encode(.twitchLoggedIn, twitchLoggedIn)
        try container.encode(.twitchWantsToBeLoggedIn, twitchWantsToBeLoggedIn)
        try container.encode(.twitchNotLoggedInCount, twitchNotLoggedInCount)
        try container.encode(.twitchRewards, twitchRewards)
        try container.encode(.twitchRaidsSent, twitchRaidsSent)
        try container.encode(.twitchRaidsReceived, twitchRaidsReceived)
        try container.encode(.twitchChatAlerts, twitchChatAlerts)
        try container.encode(.twitchToastAlerts, twitchToastAlerts)
        try container.encode(.kickChannelName, kickChannelName)
        try container.encode(.kickChannelId, kickChannelId)
        try container.encode(.kickChatroomChannelId, kickChatroomChannelId)
        try container.encode(.kickSlug, kickSlug)
        try container.encode(.kickAccessToken, kickAccessToken)
        try container.encode(.kickLoggedIn, kickLoggedIn)
        try container.encode(.kickWantsToBeLoggedIn, kickWantsToBeLoggedIn)
        try container.encode(.kickNotLoggedInCount, kickNotLoggedInCount)
        try container.encode(.kickChatAlerts, kickChatAlerts)
        try container.encode(.kickToastAlerts, kickToastAlerts)
        try container.encode(.vkVideoLiveChannelUrl, vkVideoLiveChannelUrl)
        try container.encode(.vkVideoLiveChannelNick, vkVideoLiveChannelNick)
        try container.encode(.vkVideoLiveAccessToken, vkVideoLiveAccessToken)
        try container.encode(.vkVideoLiveLoggedIn, vkVideoLiveLoggedIn)
        try container.encode(.vkVideoLiveChatAlerts, vkVideoLiveChatAlerts)
        try container.encode(.vkVideoLiveToastAlerts, vkVideoLiveToastAlerts)
        try container.encode(.youTubeVideoId, youTubeVideoIds)
        try container.encode(.youTubeWantsToBeLoggedIn, youTubeWantsToBeLoggedIn)
        try container.encode(.youTubeNotLoggedInCount, youTubeNotLoggedInCount)
        try container.encode(.youTubeHandle, youTubeHandle)
        try container.encode(.youTubeScheduleStreamTitle, youTubeScheduleStreamTitle)
        try container.encode(.youTubeScheduleStreamVisibility, youTubeScheduleStreamVisibility)
        try container.encode(.youTubeScheduleStreamAutoStop, youTubeScheduleStreamAutoStop)
        try container.encode(.afreecaTvChannelName, soopChannelName)
        try container.encode(.afreecaTvStreamId, soopStreamId)
        try container.encode(.doinkChannelName, doinkChannelName)
        try container.encode(.openStreamingPlatformUrl, openStreamingPlatformUrl)
        try container.encode(.openStreamingPlatformChannelId, openStreamingPlatformChannelId)
        try container.encode(.obsWebSocketEnabled, obsWebSocketEnabled)
        try container.encode(.obsWebSocketUrl, obsWebSocketUrl)
        try container.encode(.obsWebSocketPassword, obsWebSocketPassword)
        try container.encode(.obsSourceName, obsSourceName)
        try container.encode(.obsMainScene, obsMainScene)
        try container.encode(.obsBrbScene, obsBrbScene)
        try container.encode(.obsBrbSceneVideoSourceBroken, obsBrbSceneVideoSourceBroken)
        try container.encode(.obsAutoStartStream, obsAutoStartStream)
        try container.encode(.obsAutoStopStream, obsAutoStopStream)
        try container.encode(.obsAutoStartRecording, obsAutoStartRecording)
        try container.encode(.obsAutoStopRecording, obsAutoStopRecording)
        try container.encode(.streamingDirectlyToObs, streamingDirectlyToObs)
        try container.encode(.discordSnapshotWebhook, discordSnapshotWebhook)
        try container.encode(.discordChatBotSnapshotWebhook, discordChatBotSnapshotWebhook)
        try container.encode(.discordSnapshotWebhookOnlyWhenLive, discordSnapshotWebhookOnlyWhenLive)
        try container.encode(.resolution, resolution)
        try container.encode(.fps, fps)
        try container.encode(.autoFps, lowLightBoost)
        try container.encode(.bitrate, bitrate)
        try container.encode(.bitrateRateControl, rateControl)
        try container.encode(.codec, codec)
        try container.encode(.h264Profile, h264Profile)
        try container.encode(.colorRange, colorRange)
        try container.encode(.bFrames, bFrames)
        try container.encode(.adaptiveEncoderResolution, adaptiveEncoderResolution)
        try container.encode(.adaptiveEncoderResolutionThreashold, adaptiveEncoderResolutionThreashold)
        try container.encode(.adaptiveBitrate, adaptiveBitrate)
        try container.encode(.srt, srt)
        try container.encode(.rtmp, rtmp)
        try container.encode(.rist, rist)
        try container.encode(.whip, whip)
        try container.encode(.maxKeyFrameInterval, maxKeyFrameInterval)
        try container.encode(.audioCodec, audioCodec)
        try container.encode(.audioBitrate, audioBitrate)
        try container.encode(.chat, chat)
        try container.encode(.recording, recording)
        try container.encode(.realtimeIrlEnabled, realtimeIrlEnabled)
        try container.encode(.realtimeIrlBaseUrl, realtimeIrlBaseUrl)
        try container.encode(.realtimeIrlPushKey, realtimeIrlPushKey)
        try container.encode(.portrait, portrait)
        try container.encode(.backgroundStreaming, backgroundStreaming)
        try container.encode(.backgroundStreamingPiP, backgroundStreamingPiP)
        try container.encode(.estimatedViewerDelay, estimatedViewerDelay)
        try container.encode(.ntpPoolAddress, ntpPoolAddress)
        try container.encode(.timecodesEnabled, timecodesEnabled)
        try container.encode(.replay, replay)
        try container.encode(.goLiveNotificationDiscordMessage, goLiveNotificationDiscordMessage)
        try container.encode(.goLiveNotificationDiscordWebhookUrl, goLiveNotificationDiscordWebhookUrl)
        try container.encode(.goLiveNotificationMoblinWebsite, goLiveNotificationMoblinWebsite)
        try container.encode(.multiStreaming, multiStreaming)
        try container.encode(.previewStream, previewStream)
        try container.encode(.autoGoLive, autoGoLive)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        name = container.decode(.name, String.self, "My stream")
        id = container.decode(.id, UUID.self, .init())
        enabled = container.decode(.enabled, Bool.self, false)
        url = container.decode(.url, String.self, defaultStreamUrl)
        twitchChannelName = container.decode(.twitchChannelName, String.self, "")
        twitchChannelId = container.decode(.twitchChannelId, String.self, "")
        twitchShowFollows = container.decode(.twitchShowFollows, Bool?.self, nil)
        twitchAccessToken = container.decode(.twitchAccessToken, String.self, "")
        twitchLoggedIn = container.decode(.twitchLoggedIn, Bool.self, false)
        twitchWantsToBeLoggedIn = container.decode(.twitchWantsToBeLoggedIn, Bool.self, twitchLoggedIn)
        twitchNotLoggedInCount = container.decode(.twitchNotLoggedInCount, Int.self, 0)
        twitchRewards = container.decode(.twitchRewards, [SettingsStreamTwitchReward].self, [])
        twitchRaidsSent = container.decode(.twitchRaidsSent, [SettingsStreamTwitchRaidChannel].self, [])
        twitchRaidsReceived = container.decode(.twitchRaidsReceived,
                                               [SettingsStreamTwitchRaidChannel].self,
                                               [])
        twitchChatAlerts = container.decode(.twitchChatAlerts, SettingsTwitchAlerts.self, .init())
        twitchToastAlerts = container.decode(.twitchToastAlerts, SettingsTwitchAlerts.self, .init())
        if let twitchShowFollows {
            twitchChatAlerts.follows = twitchShowFollows
            twitchToastAlerts.follows = twitchShowFollows
        }
        twitchShowFollows = nil
        kickChannelName = container.decode(.kickChannelName, String.self, "")
        kickChannelId = container.decode(.kickChannelId, String?.self, nil)
        kickChatroomChannelId = container.decode(.kickChatroomChannelId, String?.self, nil)
        kickSlug = container.decode(.kickSlug, String?.self, nil)
        kickAccessToken = container.decode(.kickAccessToken, String.self, "")
        kickLoggedIn = container.decode(.kickLoggedIn, Bool.self, false)
        kickWantsToBeLoggedIn = container.decode(.kickWantsToBeLoggedIn, Bool.self, kickLoggedIn)
        kickNotLoggedInCount = container.decode(.kickNotLoggedInCount, Int.self, 0)
        kickChatAlerts = container.decode(.kickChatAlerts, SettingsKickAlerts.self, .init())
        kickToastAlerts = container.decode(.kickToastAlerts, SettingsKickAlerts.self, .init())
        vkVideoLiveChannelUrl = container.decode(.vkVideoLiveChannelUrl, String.self, "")
        vkVideoLiveChannelNick = container.decode(.vkVideoLiveChannelNick, String.self, "")
        vkVideoLiveAccessToken = container.decode(.vkVideoLiveAccessToken, String.self, "")
        vkVideoLiveLoggedIn = container.decode(.vkVideoLiveLoggedIn, Bool.self, false)
        vkVideoLiveChatAlerts = container.decode(.vkVideoLiveChatAlerts,
                                                 SettingsVkVideoLiveAlerts.self,
                                                 .init())
        vkVideoLiveToastAlerts = container.decode(.vkVideoLiveToastAlerts,
                                                  SettingsVkVideoLiveAlerts.self,
                                                  .init())
        youTubeVideoIds = container.decode(.youTubeVideoId, String.self, "")
        youTubeWantsToBeLoggedIn = container.decode(.youTubeWantsToBeLoggedIn, Bool.self, false)
        youTubeNotLoggedInCount = container.decode(.youTubeNotLoggedInCount, Int.self, 0)
        youTubeHandle = container.decode(.youTubeHandle, String.self, "")
        youTubeScheduleStreamTitle = container.decode(.youTubeScheduleStreamTitle, String.self, "")
        youTubeScheduleStreamVisibility = container.decode(.youTubeScheduleStreamVisibility,
                                                           YouTubeApiLiveBroadcaseVisibility.self,
                                                           .public)
        youTubeScheduleStreamAutoStop = container.decode(.youTubeScheduleStreamAutoStop, Bool.self, true)
        soopChannelName = container.decode(.afreecaTvChannelName, String.self, "")
        soopStreamId = container.decode(.afreecaTvStreamId, String.self, "")
        doinkChannelName = container.decode(.doinkChannelName, String.self, "")
        openStreamingPlatformUrl = container.decode(.openStreamingPlatformUrl, String.self, "")
        openStreamingPlatformChannelId = container.decode(.openStreamingPlatformChannelId, String.self, "")
        obsWebSocketEnabled = container.decode(.obsWebSocketEnabled, Bool.self, false)
        obsWebSocketUrl = container.decode(.obsWebSocketUrl, String.self, "")
        obsWebSocketPassword = container.decode(.obsWebSocketPassword, String.self, "")
        obsSourceName = container.decode(.obsSourceName, String.self, "")
        obsMainScene = container.decode(.obsMainScene, String.self, "")
        obsBrbScene = container.decode(.obsBrbScene, String.self, "")
        obsBrbSceneVideoSourceBroken = container.decode(.obsBrbSceneVideoSourceBroken, Bool.self, false)
        obsAutoStartStream = container.decode(.obsAutoStartStream, Bool.self, false)
        obsAutoStopStream = container.decode(.obsAutoStopStream, Bool.self, false)
        obsAutoStartRecording = container.decode(.obsAutoStartRecording, Bool.self, false)
        obsAutoStopRecording = container.decode(.obsAutoStopRecording, Bool.self, false)
        streamingDirectlyToObs = container.decode(.streamingDirectlyToObs, Bool.self, false)
        discordSnapshotWebhook = container.decode(.discordSnapshotWebhook, String.self, "")
        discordChatBotSnapshotWebhook = container.decode(.discordChatBotSnapshotWebhook, String.self, "")
        discordSnapshotWebhookOnlyWhenLive = container.decode(
            .discordSnapshotWebhookOnlyWhenLive,
            Bool.self,
            true
        )
        resolution = container.decode(.resolution, SettingsStreamResolution.self, Self.defaultResolution)
        fps = container.decode(.fps, Int.self, Self.defaultFps)
        lowLightBoost = container.decode(.autoFps, Bool.self, false)
        bitrate = container.decode(.bitrate, UInt32.self, 5_000_000)
        rateControl = SettingsStreamRateControl.makeValid(
            value: container.decode(.bitrateRateControl, SettingsStreamRateControl.self, .abr)
        )
        codec = container.decode(.codec, SettingsStreamCodec.self, .h265hevc)
        h264Profile = container.decode(.h264Profile, SettingsStreamH264Profile.self, .main)
        colorRange = container.decode(.colorRange, SettingsStreamColorRange.self, .full)
        bFrames = container.decode(.bFrames, Bool.self, false)
        adaptiveEncoderResolution = container.decode(.adaptiveEncoderResolution, Bool.self, false)
        adaptiveEncoderResolutionThreashold = container.decode(.adaptiveEncoderResolutionThreashold,
                                                               Double.self,
                                                               1)
        adaptiveBitrate = container.decode(.adaptiveBitrate, Bool.self, true)
        srt = container.decode(.srt, SettingsStreamSrt.self, .init())
        rtmp = container.decode(.rtmp, SettingsStreamRtmp.self, .init())
        rist = container.decode(.rist, SettingsStreamRist.self, .init())
        whip = container.decode(.whip, SettingsStreamWhip.self, .init())
        maxKeyFrameInterval = container.decode(.maxKeyFrameInterval, Int32.self, 2)
        audioCodec = container.decode(.audioCodec, SettingsStreamAudioCodec.self, .aac)
        audioBitrate = container.decode(.audioBitrate, Int.self, 128_000)
        chat = container.decode(.chat, SettingsStreamChat.self, .init())
        recording = container.decode(.recording, SettingsStreamRecording.self, .init())
        realtimeIrlEnabled = container.decode(.realtimeIrlEnabled, Bool.self, false)
        realtimeIrlBaseUrl = container.decode(
            .realtimeIrlBaseUrl,
            String.self,
            Self.defaultRealtimeIrlBaseUrl
        )
        realtimeIrlPushKey = container.decode(.realtimeIrlPushKey, String.self, "")
        portrait = container.decode(.portrait, Bool.self, false)
        backgroundStreaming = container.decode(.backgroundStreaming, Bool.self, false)
        backgroundStreamingPiP = container.decode(.backgroundStreamingPiP, Bool.self, true)
        estimatedViewerDelay = container.decode(.estimatedViewerDelay, Float.self, 8.0)
        ntpPoolAddress = container.decode(.ntpPoolAddress, String.self, "time.apple.com")
        timecodesEnabled = container.decode(.timecodesEnabled, Bool.self, false)
        replay = container.decode(.replay, SettingsStreamReplay.self, .init())
        goLiveNotificationDiscordMessage = container.decode(
            .goLiveNotificationDiscordMessage,
            String.self,
            ""
        )
        goLiveNotificationDiscordWebhookUrl = container.decode(
            .goLiveNotificationDiscordWebhookUrl,
            String.self,
            ""
        )
        goLiveNotificationMoblinWebsite = container.decode(.goLiveNotificationMoblinWebsite, Bool.self, false)
        multiStreaming = container.decode(.multiStreaming, SettingsStreamMultiStreaming.self, .init())
        previewStream = container.decode(.previewStream, SettingsStreamPreviewStream.self, .init())
        autoGoLive = container.decode(.autoGoLive, Bool.self, false)
    }

    func getYouTubeVideoIds() -> [String] {
        youTubeVideoIds.split(separator: ",").map { String($0) }
    }

    func clone() -> SettingsStream {
        let new = SettingsStream(name: name)
        new.url = url
        new.twitchChannelName = twitchChannelName
        new.twitchChannelId = twitchChannelId
        new.twitchShowFollows = twitchShowFollows
        new.twitchRewards = twitchRewards
        new.twitchRaidsSent = twitchRaidsSent.map { $0.clone() }
        new.twitchRaidsReceived = twitchRaidsReceived.map { $0.clone() }
        new.twitchChatAlerts = twitchChatAlerts.clone()
        new.twitchToastAlerts = twitchToastAlerts.clone()
        new.twitchAccessToken = twitchAccessToken
        new.twitchLoggedIn = twitchLoggedIn
        new.twitchWantsToBeLoggedIn = twitchWantsToBeLoggedIn
        new.twitchNotLoggedInCount = twitchNotLoggedInCount
        if twitchLoggedIn {
            storeTwitchAccessTokenInKeychain(streamId: new.id, accessToken: twitchAccessToken)
        }
        new.kickChannelName = kickChannelName
        new.kickChannelId = kickChannelId
        new.kickChatroomChannelId = kickChatroomChannelId
        new.kickSlug = kickSlug
        new.kickAccessToken = kickAccessToken
        new.kickLoggedIn = kickLoggedIn
        new.kickWantsToBeLoggedIn = kickWantsToBeLoggedIn
        new.kickNotLoggedInCount = kickNotLoggedInCount
        if kickLoggedIn {
            storeKickAccessTokenInKeychain(streamId: new.id, accessToken: kickAccessToken)
        }
        new.kickChatAlerts = kickChatAlerts.clone()
        new.kickToastAlerts = kickToastAlerts.clone()
        new.vkVideoLiveChannelUrl = vkVideoLiveChannelUrl
        new.vkVideoLiveChannelNick = vkVideoLiveChannelNick
        new.vkVideoLiveAccessToken = vkVideoLiveAccessToken
        new.vkVideoLiveLoggedIn = vkVideoLiveLoggedIn
        new.vkVideoLiveChatAlerts = vkVideoLiveChatAlerts.clone()
        new.vkVideoLiveToastAlerts = vkVideoLiveToastAlerts.clone()
        if vkVideoLiveLoggedIn {
            storeVkVideoLiveAccessTokenInKeychain(streamId: new.id, accessToken: vkVideoLiveAccessToken)
        }
        new.youTubeAuthState = youTubeAuthState
        new.youTubeWantsToBeLoggedIn = youTubeWantsToBeLoggedIn
        new.youTubeNotLoggedInCount = youTubeNotLoggedInCount
        new.youTubeVideoIds = youTubeVideoIds
        new.youTubeHandle = youTubeHandle
        new.youTubeScheduleStreamTitle = youTubeScheduleStreamTitle
        new.youTubeScheduleStreamVisibility = youTubeScheduleStreamVisibility
        new.youTubeScheduleStreamAutoStop = youTubeScheduleStreamAutoStop
        new.soopChannelName = soopChannelName
        new.soopStreamId = soopStreamId
        new.doinkAccessToken = doinkAccessToken
        new.doinkChannelName = doinkChannelName
        if !doinkAccessToken.isEmpty {
            storeDoinkAccessTokenInKeychain(streamId: new.id, accessToken: doinkAccessToken)
        }
        new.openStreamingPlatformUrl = openStreamingPlatformUrl
        new.openStreamingPlatformChannelId = openStreamingPlatformChannelId
        new.obsWebSocketEnabled = obsWebSocketEnabled
        new.obsWebSocketUrl = obsWebSocketUrl
        new.obsWebSocketPassword = obsWebSocketPassword
        new.obsSourceName = obsSourceName
        new.obsBrbScene = obsBrbScene
        new.obsMainScene = obsMainScene
        new.obsBrbSceneVideoSourceBroken = obsBrbSceneVideoSourceBroken
        new.obsAutoStartStream = obsAutoStartStream
        new.obsAutoStopStream = obsAutoStopStream
        new.obsAutoStartRecording = obsAutoStartRecording
        new.obsAutoStopRecording = obsAutoStopRecording
        new.streamingDirectlyToObs = streamingDirectlyToObs
        new.discordSnapshotWebhook = discordSnapshotWebhook
        new.discordChatBotSnapshotWebhook = discordChatBotSnapshotWebhook
        new.discordSnapshotWebhookOnlyWhenLive = discordSnapshotWebhookOnlyWhenLive
        new.resolution = resolution
        new.fps = fps
        new.lowLightBoost = lowLightBoost
        new.bitrate = bitrate
        new.rateControl = rateControl
        new.codec = codec
        new.h264Profile = h264Profile
        new.colorRange = colorRange
        new.bFrames = bFrames
        new.adaptiveEncoderResolution = adaptiveEncoderResolution
        new.adaptiveEncoderResolutionThreashold = adaptiveEncoderResolutionThreashold
        new.adaptiveBitrate = adaptiveBitrate
        new.srt = srt.clone()
        new.rtmp = rtmp.clone()
        new.rist = rist.clone()
        new.whip = whip.clone()
        new.maxKeyFrameInterval = maxKeyFrameInterval
        new.audioCodec = audioCodec
        new.audioBitrate = audioBitrate
        new.chat = chat.clone()
        new.recording = recording.clone()
        new.realtimeIrlEnabled = realtimeIrlEnabled
        new.realtimeIrlBaseUrl = realtimeIrlBaseUrl
        new.realtimeIrlPushKey = realtimeIrlPushKey
        new.portrait = portrait
        new.backgroundStreaming = backgroundStreaming
        new.backgroundStreamingPiP = backgroundStreamingPiP
        new.estimatedViewerDelay = estimatedViewerDelay
        new.ntpPoolAddress = ntpPoolAddress
        new.timecodesEnabled = timecodesEnabled
        new.replay = replay.clone()
        new.goLiveNotificationDiscordMessage = goLiveNotificationDiscordMessage
        new.goLiveNotificationDiscordWebhookUrl = goLiveNotificationDiscordWebhookUrl
        new.goLiveNotificationMoblinWebsite = goLiveNotificationMoblinWebsite
        new.multiStreaming = multiStreaming.clone()
        new.previewStream = previewStream.clone()
        new.autoGoLive = autoGoLive
        return new
    }

    private func getScheme() -> String? {
        URL(string: url)?.scheme
    }

    func getProtocol() -> SettingsStreamProtocol {
        switch getScheme() {
        case "rtmp":
            .rtmp
        case "rtmps":
            .rtmp
        case "srt":
            .srt
        case "srtla":
            .srt
        case "rist":
            .rist
        case "whip":
            .whip
        case "whips":
            .whip
        case "mobcam":
            .mobcam
        default:
            .rtmp
        }
    }

    func getDetailedProtocol() -> SettingsStreamDetailedProtocol {
        switch getScheme() {
        case "rtmp":
            .rtmp
        case "rtmps":
            .rtmps
        case "srt":
            .srt
        case "srtla":
            .srtla
        case "rist":
            .rist
        case "whip":
            .whip
        case "whips":
            .whips
        case "mobcam":
            .mobcam
        default:
            .rtmp
        }
    }

    func protocolString() -> String {
        if getProtocol() == .srt, isSrtla() {
            "SRTLA"
        } else if getProtocol() == .rtmp, isRtmps() {
            "RTMPS"
        } else {
            getProtocol().rawValue
        }
    }

    func supportsMultiStreaming() -> Bool {
        getProtocol() == .rtmp
    }

    private func isRtmps() -> Bool {
        getScheme() == "rtmps"
    }

    func isSrtla() -> Bool {
        getScheme() == "srtla"
    }

    func mobcamPort() -> UInt16 {
        guard let port = URL(string: url)?.port else {
            return DefaultTcpPorts.mobcamStream
        }
        return UInt16(exactly: port) ?? DefaultTcpPorts.mobcamStream
    }

    func isBonding() -> Bool {
        if isSrtla() {
            return true
        }
        if getProtocol() == .rist, rist.bonding {
            return true
        }
        return false
    }

    func resolutionString() -> String {
        resolution.shortString()
    }

    func dimensions() -> CMVideoDimensions {
        resolution.dimensions(portrait: portrait)
    }

    func codecString() -> String {
        codec.shortString()
    }

    func rateControlString() -> String {
        rateControl.shortString()
    }

    func bitrateString() -> String {
        var bitrate = formatBytesPerSecond(speed: Int64(bitrate))
        if getProtocol() == .srt, srt.adaptiveBitrateEnabled {
            bitrate = "<\(bitrate)"
        } else if getProtocol() == .rtmp, rtmp.adaptiveBitrateEnabled {
            bitrate = "<\(bitrate)"
        }
        return bitrate
    }

    func audioBitrateString() -> String {
        formatBytesPerSecond(speed: Int64(audioBitrate))
    }

    func audioCodecString() -> String {
        audioCodec.toString()
    }

    func maxKeyFrameIntervalString() -> String {
        if maxKeyFrameInterval != 0 {
            formatShortDuration(seconds: Int(maxKeyFrameInterval))
        } else {
            String(localized: "Auto")
        }
    }

    func removeAccessTokens() {
        twitchAccessToken = ""
        kickAccessToken = ""
        doinkAccessToken = ""
        vkVideoLiveAccessToken = ""
    }

    func removeSecrets() {
        url = secretsRemoved(url: url)
        obsWebSocketUrl = ""
        obsWebSocketPassword = ""
        realtimeIrlBaseUrl = ""
        realtimeIrlPushKey = ""
        discordSnapshotWebhook = ""
        discordChatBotSnapshotWebhook = ""
        goLiveNotificationDiscordWebhookUrl = ""
        whip.headers = []
        previewStream.url = secretsRemoved(url: previewStream.url)
        for destination in multiStreaming.destinations {
            destination.url = secretsRemoved(url: destination.url)
        }
        removeAccessTokens()
    }

    func keepSecrets(from old: SettingsStream) {
        url = old.url
        obsWebSocketUrl = old.obsWebSocketUrl
        obsWebSocketPassword = old.obsWebSocketPassword
        realtimeIrlBaseUrl = old.realtimeIrlBaseUrl
        realtimeIrlPushKey = old.realtimeIrlPushKey
        discordSnapshotWebhook = old.discordSnapshotWebhook
        discordChatBotSnapshotWebhook = old.discordChatBotSnapshotWebhook
        goLiveNotificationDiscordWebhookUrl = old.goLiveNotificationDiscordWebhookUrl
        whip.headers = old.whip.headers
        previewStream.url = old.previewStream.url
        let oldDestinations = old.multiStreaming.destinations
        let samePositions = oldDestinations.count == multiStreaming.destinations.count
        for (index, destination) in multiStreaming.destinations.enumerated() {
            let oldDestination = samePositions
                ? oldDestinations[index]
                : oldDestinations.first { $0.name == destination.name }
            destination.url = oldDestination?.url ?? defaultRtmpStreamUrl
        }
        twitchAccessToken = old.twitchAccessToken
        kickAccessToken = old.kickAccessToken
        doinkAccessToken = old.doinkAccessToken
        vkVideoLiveAccessToken = old.vkVideoLiveAccessToken
    }

    private func secretsRemoved(url: String) -> String {
        guard let range = url.range(of: "://") else {
            return ""
        }
        return String(url[..<range.upperBound])
    }

    func isYouTubeAuthorized() -> Bool {
        youTubeAuthState?.isAuthorized == true
    }

    func loadFromKeychain() {
        twitchAccessToken = loadTwitchAccessTokenFromKeychain(streamId: id) ?? ""
        kickAccessToken = loadKickAccessTokenFromKeychain(streamId: id) ?? ""
        doinkAccessToken = loadDoinkAccessTokenFromKeychain(streamId: id) ?? ""
        vkVideoLiveAccessToken = loadVkVideoLiveAccessTokenFromKeychain(streamId: id) ?? ""
        if let encoded = loadYouTubeAuthStateFromKeychain(streamId: id) {
            youTubeAuthState = decodeYouTubeAuthState(encoded: Data(base64Encoded: encoded))
        }
    }

    func storeToKeychain() {
        if let encoded = encodeYouTubeAuthState() {
            storeYouTubeAuthStateInKeychain(streamId: id, authState: encoded.base64EncodedString())
        }
    }

    private func encodeYouTubeAuthState() -> Data? {
        if let youTubeAuthState {
            try? NSKeyedArchiver.archivedData(withRootObject: youTubeAuthState,
                                              requiringSecureCoding: false)
        } else {
            nil
        }
    }

    private func decodeYouTubeAuthState(encoded: Data?) -> OIDAuthState? {
        if let encoded {
            try? NSKeyedUnarchiver.unarchivedObject(ofClass: OIDAuthState.self, from: encoded)
        } else {
            nil
        }
    }
}
