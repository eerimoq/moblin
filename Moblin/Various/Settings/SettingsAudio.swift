import Foundation

enum SettingsMic: String, Codable, CaseIterable {
    case bottom = "Bottom"
    case front = "Front"
    case back = "Back"
    case top = "Top"

    init(from decoder: any Decoder) throws {
        self = try SettingsMic(rawValue: decoder.singleValueContainer().decode(RawValue.self)) ??
            getDefaultMic()
    }
}

let builtInSceneMicId = "builtIn"

class SettingsMicsMic: Codable, Identifiable, Equatable, ObservableObject, @unchecked Sendable {
    static func == (lhs: SettingsMicsMic, rhs: SettingsMicsMic) -> Bool {
        lhs.inputUid == rhs.inputUid && lhs.dataSourceId == rhs.dataSourceId
    }

    var id: String {
        "\(inputUid) \(dataSourceId ?? 0)"
    }

    var name: String = ""
    var inputUid: String = ""
    var dataSourceId: Int?
    var builtInOrientation: SettingsMic?
    @Published var delay: Double = 0.0
    @Published var gainDb: Float = 0.0
    @Published var connected: Bool = false
    @Published var muted: Bool = false

    func sceneMicId() -> String {
        isAudioSession() ? builtInSceneMicId : id
    }

    func isMic(of videoSource: SettingsVideoSource) -> Bool {
        videoSource.getBufferedCameraId()?.uuidString == inputUid
    }

    func isAudioSession() -> Bool {
        isBuiltin() || isExternal()
    }

    func isBuiltin() -> Bool {
        builtInOrientation != nil
    }

    private func isExternal() -> Bool {
        if isBuiltin() {
            return false
        }
        if isRtmpCameraOrMic(camera: name) {
            return false
        }
        if isSrtlaCameraOrMic(camera: name) {
            return false
        }
        if isSrtClientCameraOrMic(camera: name) {
            return false
        }
        if isRistCameraOrMic(camera: name) {
            return false
        }
        if isRtspCameraOrMic(camera: name) {
            return false
        }
        if isWhipCameraOrMic(camera: name) {
            return false
        }
        if isWhepCameraOrMic(camera: name) {
            return false
        }
        if isMobcamCameraOrMic(camera: name) {
            return false
        }
        if isMediaPlayerCameraOrMic(camera: name) {
            return false
        }
        if isScreenCapture() {
            return false
        }
        return true
    }

    func isRtmp() -> Bool {
        isRtmpCameraOrMic(camera: name)
    }

    func isSrtla() -> Bool {
        isSrtlaCameraOrMic(camera: name)
    }

    func isSrtClient() -> Bool {
        isSrtClientCameraOrMic(camera: name)
    }

    func isRist() -> Bool {
        isRistCameraOrMic(camera: name)
    }

    private func isRtsp() -> Bool {
        isRtspCameraOrMic(camera: name)
    }

    func isWhip() -> Bool {
        isWhipCameraOrMic(camera: name)
    }

    func isWhep() -> Bool {
        isWhepCameraOrMic(camera: name)
    }

    func isMobcam() -> Bool {
        isMobcamCameraOrMic(camera: name)
    }

    func isNetwork() -> Bool {
        isRtmp() || isSrtla() || isSrtClient() || isRist() || isRtsp() || isWhip() || isWhep() || isMobcam()
    }

    func isMediaPlayer() -> Bool {
        isMediaPlayerCameraOrMic(camera: name)
    }

    func isScreenCapture() -> Bool {
        inputUid == defaultScreenCaptureCameraId.uuidString || isScreenCaptureCameraOrMic(camera: name)
    }

    enum CodingKeys: CodingKey {
        case name
        case inputUid
        case dataSourceID
        case builtInOrientation
        case delay
        case gainDb
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.name, name)
        try container.encode(.inputUid, inputUid)
        try container.encode(.dataSourceID, dataSourceId)
        try container.encode(.builtInOrientation, builtInOrientation)
        try container.encode(.delay, delay)
        try container.encode(.gainDb, gainDb)
    }

    init() {}

    init(name: String, inputUid: String, connected: Bool) {
        self.name = name
        self.inputUid = inputUid
        self.connected = connected
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        name = container.decode(.name, String.self, "")
        inputUid = container.decode(.inputUid, String.self, "")
        dataSourceId = container.decode(.dataSourceID, Int?.self, nil)
        builtInOrientation = container.decode(.builtInOrientation, SettingsMic?.self, nil)
        delay = container.decode(.delay, Double.self, 0.0)
        gainDb = container.decode(.gainDb, Float.self, 0.0)
    }
}

class SettingsMics: Codable, ObservableObject {
    @Published var mics: [SettingsMicsMic] = []
    @Published var autoSwitch: Bool = true
    var defaultMic: String = ""

    enum CodingKeys: CodingKey {
        case all
        case autoSwitch
        case defaultMic
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.all, mics)
        try container.encode(.autoSwitch, autoSwitch)
        try container.encode(.defaultMic, defaultMic)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        mics = container.decode(.all, [SettingsMicsMic].self, [])
        autoSwitch = container.decode(.autoSwitch, Bool.self, true)
        defaultMic = container.decode(.defaultMic, String.self, "")
    }
}

class SettingsAudioOutputToInputChannelsMap: Codable {
    var channel1: Int = 0
    var channel2: Int = 1
}

enum SettingsAudioMixerSampleRate: Int, Codable, CaseIterable {
    case hz48000 = 48000
    case hz44100 = 44100

    func toString() -> String {
        switch self {
        case .hz48000:
            String(localized: "48 kHz")
        case .hz44100:
            String(localized: "44.1 kHz")
        }
    }
}

enum SettingsAudioMixerChannels: String, Codable, CaseIterable {
    case mono = "Mono"
    case stereo = "Stereo"

    func toString() -> String {
        switch self {
        case .mono:
            String(localized: "Mono")
        case .stereo:
            String(localized: "Stereo")
        }
    }

    func numberOfChannels() -> Int {
        switch self {
        case .mono:
            1
        case .stereo:
            2
        }
    }
}

class SettingsAudio: Codable, ObservableObject {
    var outputToInputChannelsMap: SettingsAudioOutputToInputChannelsMap = .init()
    @Published var gainDb: Float = 0.0
    @Published var preferStereoMic: Bool = false
    @Published var bluetoothOutputOnly: Bool = true
    var bluetoothOutputOnlyMigrated: Bool = true
    @Published var mixerSampleRate: SettingsAudioMixerSampleRate = .hz48000
    @Published var mixerChannels: SettingsAudioMixerChannels = .mono

    init() {}

    func effectiveMixerSampleRate(codec: SettingsStreamAudioCodec) -> SettingsAudioMixerSampleRate {
        codec.mixerSampleRates().contains(mixerSampleRate) ? mixerSampleRate : .hz48000
    }

    enum CodingKeys: CodingKey {
        case audioOutputToInputChannelsMap
        case gainDb
        case preferStereoMic
        case bluetoothOutputOnly
        case bluetoothOutputOnlyMigrated
        case mixerSampleRate
        case mixerChannels
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.audioOutputToInputChannelsMap, outputToInputChannelsMap)
        try container.encode(.gainDb, gainDb)
        try container.encode(.preferStereoMic, preferStereoMic)
        try container.encode(.bluetoothOutputOnly, bluetoothOutputOnly)
        try container.encode(.bluetoothOutputOnlyMigrated, bluetoothOutputOnlyMigrated)
        try container.encode(.mixerSampleRate, mixerSampleRate)
        try container.encode(.mixerChannels, mixerChannels)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        outputToInputChannelsMap = container.decode(.audioOutputToInputChannelsMap,
                                                    SettingsAudioOutputToInputChannelsMap.self,
                                                    .init())
        gainDb = container.decode(.gainDb, Float.self, 0.0)
        preferStereoMic = container.decode(.preferStereoMic, Bool.self, false)
        bluetoothOutputOnlyMigrated = container.decode(.bluetoothOutputOnlyMigrated, Bool.self, false)
        bluetoothOutputOnly = container.decode(.bluetoothOutputOnly, Bool.self, true)
        mixerSampleRate = container.decode(.mixerSampleRate, SettingsAudioMixerSampleRate.self, .hz48000)
        mixerChannels = container.decode(.mixerChannels, SettingsAudioMixerChannels.self, .mono)
    }
}
