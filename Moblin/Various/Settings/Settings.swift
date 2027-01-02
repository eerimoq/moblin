import AVFoundation
import SwiftUI
import ZipArchive

let defaultStreamUrl = "srt://my_public_ip:4000"
let defaultRtmpStreamUrl = "rtmp://my_public_ip:1935/live/foobar"
let defaultQuickButtonColor = RgbColor(red: 255 / 4, green: 255 / 4, blue: 255 / 4)
let defaultStreamButtonColor = RgbColor(red: 255, green: 59, blue: 48)
let defaultSegmentedPickerSelectedColor = RgbColor(red: 142, green: 142, blue: 147, opacity: 0.6)
let defaultSrtLatency: Int32 = 3000
let minZoomX: Float = 0.5

enum SettingsCameraId {
    case back(id: CameraId)
    case front(id: CameraId)
    case rtmp(id: UUID)
    case srtla(id: UUID)
    case srt(id: UUID)
    case rist(id: UUID)
    case rtsp(id: UUID)
    case whip(id: UUID)
    case whep(id: UUID)
    case mobcam(id: UUID)
    case mediaPlayer(id: UUID)
    case external(id: CameraId, name: String)
    case screenCapture(id: UUID)
    case none
    case backTripleLowEnergy
    case backDualLowEnergy
    case backWideDualLowEnergy
}

enum SettingsColorLutType: String, Codable {
    case bundled
    case disk
    case diskCube
}

class SettingsColorLut: Codable, Identifiable, ObservableObject, @unchecked Sendable {
    var id: UUID = .init()
    @Published var type: SettingsColorLutType = .bundled
    @Published var name: String = ""
    @Published var enabled: Bool = false

    init(type: SettingsColorLutType, name: String) {
        self.type = type
        self.name = name
    }

    enum CodingKeys: CodingKey {
        case id
        case type
        case name
        case enabled
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.type, type)
        try container.encode(.name, name)
        try container.encode(.enabled, enabled)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        type = container.decode(.type, SettingsColorLutType.self, .bundled)
        name = container.decode(.name, String.self, "")
        enabled = container.decode(.enabled, Bool.self, false)
    }

    func clone() -> SettingsColorLut {
        let new = SettingsColorLut(type: type, name: name)
        new.id = id
        new.enabled = enabled
        return new
    }
}

enum SettingsColorSpace: String, Codable, CaseIterable {
    case srgb = "Standard RGB"
    case p3D65 = "P3 D65"
    case hlgBt2020 = "HLG BT2020"
    case appleLog = "Apple Log"
    case appleLog2 = "Apple Log 2"

    func isAppleLog() -> Bool {
        switch self {
        case .appleLog, .appleLog2:
            true
        default:
            false
        }
    }
}

private let allBundledLuts = [
    SettingsColorLut(type: .bundled, name: "Apple Log To Rec 709"),
    SettingsColorLut(type: .bundled, name: "Moblin Meme"),
]

class SettingsColor: Codable, ObservableObject {
    @Published var space: SettingsColorSpace = .srgb
    @Published var lutEnabled: Bool = true
    @Published var lut: UUID = .init()
    var bundledLuts = allBundledLuts
    @Published private var diskLuts: [SettingsColorLut] = []
    @Published var diskLutsPng: [SettingsColorLut] = []
    @Published var diskLutsCube: [SettingsColorLut] = []

    init() {}

    enum CodingKeys: CodingKey {
        case space
        case lutEnabled
        case lut
        case bundledLuts
        case diskLuts
        case diskLutsPng
        case diskLutsCube
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.space, space)
        try container.encode(.lutEnabled, lutEnabled)
        try container.encode(.lut, lut)
        try container.encode(.bundledLuts, bundledLuts)
        try container.encode(.diskLuts, diskLuts)
        try container.encode(.diskLutsPng, diskLutsPng)
        try container.encode(.diskLutsCube, diskLutsCube)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        space = container.decode(.space, SettingsColorSpace.self, .srgb)
        lutEnabled = container.decode(.lutEnabled, Bool.self, true)
        lut = container.decode(.lut, UUID.self, .init())
        bundledLuts = container.decode(.bundledLuts, [SettingsColorLut].self, [])
        diskLuts = container.decode(.diskLuts, [SettingsColorLut].self, [])
        diskLutsPng = container.decode(.diskLutsPng, [SettingsColorLut].self, [])
        diskLutsCube = container.decode(.diskLutsCube, [SettingsColorLut].self, [])
    }

    func allLuts() -> [SettingsColorLut] {
        bundledLuts + diskLutsCube + diskLutsPng
    }
}

class SettingsShow: Codable, ObservableObject {
    @Published var chat: Bool = true
    @Published var viewers: Bool = true
    @Published var uptime: Bool = true
    @Published var stream: Bool = false
    @Published var speed: Bool = true
    @Published var audioLevel: Bool = true
    @Published var zoom: Bool = false
    @Published var zoomPresets: Bool = true
    @Published var zoomSlider: Bool = false
    @Published var microphone: Bool = false
    @Published private var audioBar: Bool = true
    @Published var cameras: Bool = false
    @Published var obsStatus: Bool = true
    @Published var ingests: Bool = true
    @Published var gameController: Bool = true
    @Published var location: Bool = false
    @Published var remoteControl: Bool = true
    @Published var moblinCloud: Bool = true
    @Published var bonding: Bool = true
    @Published var events: Bool = true
    @Published var djiDevices: Bool = true
    @Published var bondingRtts: Bool = false
    @Published var moblink: Bool = true
    @Published var catPrinter: Bool = true
    @Published var workoutDevice: Bool = true
    @Published var systemMonitor: Bool = false

    init() {}

    enum CodingKeys: CodingKey {
        case chat
        case viewers
        case uptime
        case stream
        case speed
        case audioLevel
        case zoom
        case zoomPresets
        case zoomSlider
        case microphone
        case audioBar
        case cameras
        case obsStatus
        case rtmpSpeed
        case gameController
        case location
        case remoteControl
        case moblinCloud
        case bonding
        case events
        case djiDevices
        case bondingRtts
        case moblink
        case catPrinter
        case heartRateDevice
        case cpu
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.chat, chat)
        try container.encode(.viewers, viewers)
        try container.encode(.uptime, uptime)
        try container.encode(.stream, stream)
        try container.encode(.speed, speed)
        try container.encode(.audioLevel, audioLevel)
        try container.encode(.zoom, zoom)
        try container.encode(.zoomPresets, zoomPresets)
        try container.encode(.zoomSlider, zoomSlider)
        try container.encode(.microphone, microphone)
        try container.encode(.audioBar, audioBar)
        try container.encode(.cameras, cameras)
        try container.encode(.obsStatus, obsStatus)
        try container.encode(.rtmpSpeed, ingests)
        try container.encode(.gameController, gameController)
        try container.encode(.location, location)
        try container.encode(.remoteControl, remoteControl)
        try container.encode(.moblinCloud, moblinCloud)
        try container.encode(.bonding, bonding)
        try container.encode(.events, events)
        try container.encode(.djiDevices, djiDevices)
        try container.encode(.bondingRtts, bondingRtts)
        try container.encode(.moblink, moblink)
        try container.encode(.catPrinter, catPrinter)
        try container.encode(.heartRateDevice, workoutDevice)
        try container.encode(.cpu, systemMonitor)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        chat = container.decode(.chat, Bool.self, true)
        viewers = container.decode(.viewers, Bool.self, true)
        uptime = container.decode(.uptime, Bool.self, true)
        stream = container.decode(.stream, Bool.self, false)
        speed = container.decode(.speed, Bool.self, true)
        audioLevel = container.decode(.audioLevel, Bool.self, true)
        zoom = container.decode(.zoom, Bool.self, false)
        zoomPresets = container.decode(.zoomPresets, Bool.self, true)
        zoomSlider = container.decode(.zoomSlider, Bool.self, false)
        microphone = container.decode(.microphone, Bool.self, false)
        audioBar = container.decode(.audioBar, Bool.self, true)
        cameras = container.decode(.cameras, Bool.self, false)
        obsStatus = container.decode(.obsStatus, Bool.self, true)
        ingests = container.decode(.rtmpSpeed, Bool.self, true)
        gameController = container.decode(.gameController, Bool.self, true)
        location = container.decode(.location, Bool.self, false)
        remoteControl = container.decode(.remoteControl, Bool.self, true)
        moblinCloud = container.decode(.moblinCloud, Bool.self, true)
        bonding = container.decode(.bonding, Bool.self, true)
        events = container.decode(.events, Bool.self, true)
        djiDevices = container.decode(.djiDevices, Bool.self, true)
        bondingRtts = container.decode(.bondingRtts, Bool.self, false)
        moblink = container.decode(.moblink, Bool.self, true)
        catPrinter = container.decode(.catPrinter, Bool.self, true)
        workoutDevice = container.decode(.heartRateDevice, Bool.self, true)
        systemMonitor = container.decode(.cpu, Bool.self, false)
    }
}

class SettingsZoomPreset: Codable, Identifiable, Equatable, ObservableObject {
    var id: UUID
    @Published var name: String = ""
    @Published var x: Float = 1.0

    init(id: UUID, name: String, x: Float) {
        self.id = id
        self.name = name
        self.x = x
    }

    static func == (lhs: SettingsZoomPreset, rhs: SettingsZoomPreset) -> Bool {
        lhs.id == rhs.id
    }

    enum CodingKeys: CodingKey {
        case id
        case name
        case x
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.name, name)
        try container.encode(.x, x)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        name = container.decode(.name, String.self, "")
        x = container.decode(.x, Float.self, 1.0)
    }
}

class SettingsZoomSwitchTo: Codable, ObservableObject {
    @Published var level: Float = 1.0
    @Published var x: Float = 1.0
    @Published var enabled: Bool = false

    init() {}

    enum CodingKeys: CodingKey {
        case level
        case x
        case enabled
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.level, level)
        try container.encode(.x, x)
        try container.encode(.enabled, enabled)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        level = container.decode(.level, Float.self, 1.0)
        x = container.decode(.x, Float.self, 1.0)
        enabled = container.decode(.enabled, Bool.self, false)
    }
}

class SettingsZoom: Codable, ObservableObject {
    @Published var back: [SettingsZoomPreset] = []
    @Published var front: [SettingsZoomPreset] = []
    @Published var switchToBack: SettingsZoomSwitchTo = .init()
    @Published var switchToFront: SettingsZoomSwitchTo = .init()
    @Published var speed: Float = 5.0
    var backgroundColor: RgbColor = defaultSegmentedPickerSelectedColor
    @Published var backgroundColorColor: Color = defaultSegmentedPickerSelectedColor.color()

    init() {}

    enum CodingKeys: CodingKey {
        case back
        case front
        case switchToBack
        case switchToFront
        case speed
        case backgroundColor
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.back, back)
        try container.encode(.front, front)
        try container.encode(.switchToBack, switchToBack)
        try container.encode(.switchToFront, switchToFront)
        try container.encode(.speed, speed)
        try container.encode(.backgroundColor, backgroundColor)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        back = container.decode(.back, [SettingsZoomPreset].self, [])
        front = container.decode(.front, [SettingsZoomPreset].self, [])
        switchToBack = container.decode(.switchToBack, SettingsZoomSwitchTo.self, .init())
        switchToFront = container.decode(.switchToFront, SettingsZoomSwitchTo.self, .init())
        speed = container.decode(.speed, Float.self, 5.0)
        backgroundColor = container.decode(
            .backgroundColor,
            RgbColor.self,
            defaultSegmentedPickerSelectedColor
        )
        backgroundColorColor = backgroundColor.color()
    }
}

class SettingsBitratePreset: Codable, Identifiable, ObservableObject {
    var id: UUID
    @Published var bitrate: UInt32 = 5_000_000

    init(id: UUID, bitrate: UInt32) {
        self.id = id
        self.bitrate = bitrate
    }

    enum CodingKeys: CodingKey {
        case id
        case bitrate
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.bitrate, bitrate)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        bitrate = container.decode(.bitrate, UInt32.self, 5_000_000)
    }
}

enum SettingsVideoStabilizationMode: String, Codable, CaseIterable {
    case off = "Off"
    case standard = "Standard"
    case cinematic = "Cinematic"
    case cinematicExtendedEnhanced = "Cinematic extended enhanced"

    func toString() -> String {
        switch self {
        case .off:
            String(localized: "Off")
        case .standard:
            String(localized: "Standard")
        case .cinematic:
            String(localized: "Cinematic")
        case .cinematicExtendedEnhanced:
            String(localized: "Cinematic extended enhanced")
        }
    }
}

enum SettingsMirrorFrontCamera: String, Codable, CaseIterable {
    case streamAndScreen = "Stream and screen"
    case screenOnly = "Screen only"
    case off = "Off"

    func toString() -> String {
        switch self {
        case .streamAndScreen:
            String(localized: "Stream and screen")
        case .screenOnly:
            String(localized: "Screen only")
        case .off:
            String(localized: "Off")
        }
    }
}

let videoStabilizationModes = SettingsVideoStabilizationMode.allCases.filter {
    if #available(iOS 18.0, *) {
        true
    } else {
        $0 != .cinematicExtendedEnhanced
    }
}

class SettingsTesla: Codable, ObservableObject {
    var vin: String = ""
    var privateKey: String = ""
    var enabled: Bool = true
    @Published var bluetoothPeripheralName: String?
    @Published var bluetoothPeripheralId: UUID?

    enum CodingKeys: CodingKey {
        case vin
        case privateKey
        case enabled
        case bluetoothPeripheralName
        case bluetoothPeripheralId
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.vin, vin)
        try container.encode(.privateKey, privateKey)
        try container.encode(.enabled, enabled)
        try container.encode(.bluetoothPeripheralName, bluetoothPeripheralName)
        try container.encode(.bluetoothPeripheralId, bluetoothPeripheralId)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        vin = container.decode(.vin, String.self, "")
        privateKey = container.decode(.privateKey, String.self, "")
        enabled = container.decode(.enabled, Bool.self, true)
        bluetoothPeripheralName = container.decode(.bluetoothPeripheralName, String?.self, nil)
        bluetoothPeripheralId = container.decode(.bluetoothPeripheralId, UUID?.self, nil)
    }
}

enum SettingsDnsLookupStrategy: String, Codable, CaseIterable {
    case system = "System"
    case ipv4 = "IPv4"
    case ipv6 = "IPv6"
    case ipv4AndIpv6 = "IPv4 and IPv6"
}

class SettingsMediaPlayerFile: Codable, Identifiable, ObservableObject {
    var id: UUID = .init()
    @Published var name: String = "My video"

    init() {}

    enum CodingKeys: CodingKey {
        case id
        case name
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.name, name)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        name = container.decode(.name, String.self, "My video")
    }

    func clone() -> SettingsMediaPlayerFile {
        let new = SettingsMediaPlayerFile()
        new.id = id
        new.name = name
        return new
    }
}

class SettingsMediaPlayer: Codable, Identifiable, ObservableObject, Named, @unchecked Sendable {
    static let baseName = String(localized: "My player")
    var id: UUID = .init()
    @Published var name: String = baseName
    @Published var playerId: String = ""
    @Published var autoSelectMic: Bool = true
    @Published var playlist: [SettingsMediaPlayerFile] = []

    enum CodingKeys: CodingKey {
        case id
        case name
        case playerId
        case autoSelectMic
        case playlist
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.name, name)
        try container.encode(.playerId, playerId)
        try container.encode(.autoSelectMic, autoSelectMic)
        try container.encode(.playlist, playlist)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        name = container.decode(.name, String.self, Self.baseName)
        playerId = container.decode(.playerId, String.self, "")
        autoSelectMic = container.decode(.autoSelectMic, Bool.self, true)
        playlist = container.decode(.playlist, [SettingsMediaPlayerFile].self, [])
    }

    func camera() -> String {
        mediaPlayerCamera(name: name)
    }

    func clone() -> SettingsMediaPlayer {
        let new = SettingsMediaPlayer()
        new.id = id
        new.name = name
        new.playerId = playerId
        new.autoSelectMic = autoSelectMic
        for file in playlist {
            new.playlist.append(file.clone())
        }
        return new
    }
}

class SettingsMediaPlayers: Codable, ObservableObject {
    @Published var players: [SettingsMediaPlayer] = []

    enum CodingKeys: CodingKey {
        case players
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.players, players)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        players = container.decode(.players, [SettingsMediaPlayer].self, [])
    }
}

enum SettingsReplaySpeed: String, Codable, CaseIterable {
    case oneHalf = "0.5x"
    case one = "1x"

    func toNumber() -> Double {
        switch self {
        case .oneHalf:
            0.5
        case .one:
            1.0
        }
    }
}

class SettingsReplay: Codable, ObservableObject {
    static let stop: Double = 30.0
    @Published var start: Double = 20.0
    @Published var stop: Double = SettingsReplay.stop
    @Published var speed: SettingsReplaySpeed = .one

    init() {}

    enum CodingKeys: CodingKey {
        case start
        case stop
        case speed
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.start, start)
        try container.encode(.stop, stop)
        try container.encode(.speed, speed)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        start = container.decode(.start, Double.self, 20.0)
        stop = container.decode(.stop, Double.self, SettingsReplay.stop)
        speed = container.decode(.speed, SettingsReplaySpeed.self, .one)
    }
}

class SettingsCyclingPowerDevice: Codable, Identifiable, ObservableObject, Named {
    static let baseName = String(localized: "My device")
    var id: UUID = .init()
    @Published var name: String = ""
    @Published var enabled: Bool = false
    @Published var bluetoothPeripheralName: String?
    @Published var bluetoothPeripheralId: UUID?

    enum CodingKeys: CodingKey {
        case id
        case name
        case enabled
        case bluetoothPeripheralName
        case bluetoothPeripheralId
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.name, name)
        try container.encode(.enabled, enabled)
        try container.encode(.bluetoothPeripheralName, bluetoothPeripheralName)
        try container.encode(.bluetoothPeripheralId, bluetoothPeripheralId)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        name = container.decode(.name, String.self, Self.baseName)
        enabled = container.decode(.enabled, Bool.self, false)
        bluetoothPeripheralName = try? container.decode(String.self, forKey: .bluetoothPeripheralName)
        bluetoothPeripheralId = try? container.decode(UUID.self, forKey: .bluetoothPeripheralId)
    }
}

class SettingsCyclingPowerDevices: Codable, ObservableObject {
    @Published var devices: [SettingsCyclingPowerDevice] = []

    enum CodingKeys: CodingKey {
        case devices
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.devices, devices)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        devices = container.decode(.devices, [SettingsCyclingPowerDevice].self, [])
    }
}

private let defaultWheelCircumference = 2105

class SettingsWorkoutDevice: Codable, Identifiable, ObservableObject, Named {
    static let baseName = String(localized: "My device")
    var id: UUID = .init()
    @Published var name: String = baseName
    @Published var enabled: Bool = false
    @Published var bluetoothPeripheralName: String?
    @Published var bluetoothPeripheralId: UUID?
    @Published var wheelCircumference: Int = defaultWheelCircumference

    enum CodingKeys: CodingKey {
        case id
        case name
        case enabled
        case bluetoothPeripheralName
        case bluetoothPeripheralId
        case wheelCircumference
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.name, name)
        try container.encode(.enabled, enabled)
        try container.encode(.bluetoothPeripheralName, bluetoothPeripheralName)
        try container.encode(.bluetoothPeripheralId, bluetoothPeripheralId)
        try container.encode(.wheelCircumference, wheelCircumference)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        name = container.decode(.name, String.self, Self.baseName)
        enabled = container.decode(.enabled, Bool.self, false)
        bluetoothPeripheralName = try? container.decode(String.self, forKey: .bluetoothPeripheralName)
        bluetoothPeripheralId = try? container.decode(UUID.self, forKey: .bluetoothPeripheralId)
        wheelCircumference = container.decode(.wheelCircumference,
                                              Int.self,
                                              defaultWheelCircumference)
    }
}

class SettingsWorkoutDevices: Codable, ObservableObject {
    @Published var devices: [SettingsWorkoutDevice] = []

    enum CodingKeys: CodingKey {
        case devices
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.devices, devices)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        devices = container.decode(.devices, [SettingsWorkoutDevice].self, [])
    }
}

private let defaultRgbLightColor = RgbColor(red: 0, green: 255, blue: 0)

class SettingsBlackSharkCoolerDevice: Codable, Identifiable, ObservableObject, Named {
    static let baseName = String(localized: "My cooler")
    var id: UUID = .init()
    @Published var name: String = baseName
    @Published var enabled: Bool = false
    @Published var bluetoothPeripheralName: String?
    @Published var bluetoothPeripheralId: UUID?
    @Published var rgbLightEnabled: Bool = false
    var rgbLightColor: RgbColor = defaultRgbLightColor
    @Published var rgbLightColorColor: Color = defaultRgbLightColor.color()
    @Published var rgbLightBrightness: Double = 100.0

    enum CodingKeys: CodingKey {
        case id
        case name
        case enabled
        case bluetoothPeripheralName
        case bluetoothPeripheralId
        case rgbLightEnabled
        case rgbLightColor
        case rgbLightBrightness
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.name, name)
        try container.encode(.enabled, enabled)
        try container.encode(.bluetoothPeripheralName, bluetoothPeripheralName)
        try container.encode(.bluetoothPeripheralId, bluetoothPeripheralId)
        try container.encode(.rgbLightEnabled, rgbLightEnabled)
        try container.encode(.rgbLightColor, rgbLightColor)
        try container.encode(.rgbLightBrightness, rgbLightBrightness)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        name = container.decode(.name, String.self, Self.baseName)
        enabled = container.decode(.enabled, Bool.self, false)
        bluetoothPeripheralName = try? container.decode(String.self, forKey: .bluetoothPeripheralName)
        bluetoothPeripheralId = try? container.decode(UUID.self, forKey: .bluetoothPeripheralId)
        rgbLightEnabled = container.decode(.rgbLightEnabled, Bool.self, false)
        rgbLightColor = container.decode(.rgbLightColor, RgbColor.self, defaultRgbLightColor)
        rgbLightColorColor = rgbLightColor.color()
        rgbLightBrightness = container.decode(.rgbLightBrightness, Double.self, 100.0)
    }
}

class SettingsBlackSharkCoolerDevices: Codable, ObservableObject {
    @Published var devices: [SettingsBlackSharkCoolerDevice] = []

    enum CodingKeys: CodingKey {
        case devices
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.devices, devices)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        devices = container.decode(.devices, [SettingsBlackSharkCoolerDevice].self, [])
    }
}

class SettingsNetworkInterfaceName: Codable, Identifiable, @unchecked Sendable {
    var id: UUID = .init()
    var interfaceName: String = ""
    var name: String = ""

    enum CodingKeys: CodingKey {
        case id
        case interfaceName
        case name
    }

    init() {}

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.interfaceName, interfaceName)
        try container.encode(.name, name)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        interfaceName = container.decode(.interfaceName, String.self, "")
        name = container.decode(.name, String.self, "")
    }
}

enum SettingsExternalDisplayContent: String, Codable, CaseIterable {
    case stream = "Stream"
    case cleanStream = "Clean stream"
    case chat = "Chat"
    case mirror = "Mirror"

    func toString() -> String {
        switch self {
        case .stream:
            String(localized: "Stream")
        case .cleanStream:
            String(localized: "Clean stream")
        case .chat:
            String(localized: "Chat")
        case .mirror:
            String(localized: "Mirror")
        }
    }
}

enum SettingsZoomAndSceneButtonsLayout: String, Codable, CaseIterable {
    case stacked = "Stacked"
    case oneRow = "One row"
    case verticalZoom = "Vertical zoom"
    case verticalScenes = "Vertical scenes"
    case vertical = "Vertical"

    func toString() -> String {
        switch self {
        case .stacked:
            String(localized: "Stacked")
        case .oneRow:
            String(localized: "One row")
        case .verticalZoom:
            String(localized: "Vertical zoom")
        case .verticalScenes:
            String(localized: "Vertical scenes")
        case .vertical:
            String(localized: "Vertical")
        }
    }
}

enum SettingsAppMode: String, Codable, CaseIterable {
    case streaming
    case chatPhone

    func toString() -> String {
        switch self {
        case .streaming:
            String(localized: "Streaming")
        case .chatPhone:
            String(localized: "Chat phone")
        }
    }
}

class WebBrowserBookmarkSettings: Identifiable, Codable, ObservableObject {
    var id: UUID = .init()
    @Published var url: String = "https://google.com"

    enum CodingKeys: CodingKey {
        case url
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.url, url)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        url = container.decode(.url, String.self, "https://google.com")
    }
}

class WebBrowserSettings: Codable, ObservableObject {
    @Published var home: String = "https://google.com"
    @Published var bookmarks: [WebBrowserBookmarkSettings] = []

    enum CodingKeys: CodingKey {
        case home
        case bookmarks
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.home, home)
        try container.encode(.bookmarks, bookmarks)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        home = container.decode(.home, String.self, "https://google.com")
        bookmarks = container.decode(.bookmarks, [WebBrowserBookmarkSettings].self, [])
    }
}

class SettingsAlertsMediaGalleryItem: Codable, Identifiable, ObservableObject {
    var id: UUID = .init()
    @Published var name: String = ""

    enum CodingKeys: CodingKey {
        case id
        case name
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.name, name)
    }

    init(name: String) {
        self.name = name
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        name = container.decode(.name, String.self, "")
    }
}

private nonisolated(unsafe) let allBundledAlertsMediaGalleryImages = [
    SettingsAlertsMediaGalleryItem(name: "Moblin pixels"),
    SettingsAlertsMediaGalleryItem(name: "Moblin party"),
    SettingsAlertsMediaGalleryItem(name: "Moblin trillionaire"),
    SettingsAlertsMediaGalleryItem(name: "White star"),
    SettingsAlertsMediaGalleryItem(name: "Angry"),
    SettingsAlertsMediaGalleryItem(name: "Sunglasses"),
    SettingsAlertsMediaGalleryItem(name: "Salty"),
    SettingsAlertsMediaGalleryItem(name: "-100"),
]

private nonisolated(unsafe) let allBundledAlertsMediaGallerySounds = [
    SettingsAlertsMediaGalleryItem(name: "Notification 2"),
    SettingsAlertsMediaGalleryItem(name: "Boing"),
    SettingsAlertsMediaGalleryItem(name: "Cash register"),
    SettingsAlertsMediaGalleryItem(name: "Dingaling"),
    SettingsAlertsMediaGalleryItem(name: "Level up"),
    SettingsAlertsMediaGalleryItem(name: "Notification"),
    SettingsAlertsMediaGalleryItem(name: "SFX magic"),
    SettingsAlertsMediaGalleryItem(name: "Whoosh"),
    SettingsAlertsMediaGalleryItem(name: "Coin dropping"),
    SettingsAlertsMediaGalleryItem(name: "Fart"),
    SettingsAlertsMediaGalleryItem(name: "Fart 2"),
    SettingsAlertsMediaGalleryItem(name: "Bad chili fart"),
    SettingsAlertsMediaGalleryItem(name: "Perfect fart"),
    SettingsAlertsMediaGalleryItem(name: "Applause"),
    SettingsAlertsMediaGalleryItem(name: "Cheering"),
    SettingsAlertsMediaGalleryItem(name: "Crowd cheer"),
    SettingsAlertsMediaGalleryItem(name: "Crowd gasp"),
    SettingsAlertsMediaGalleryItem(name: "Aww"),
    SettingsAlertsMediaGalleryItem(name: "Boo"),
    SettingsAlertsMediaGalleryItem(name: "Tada"),
    SettingsAlertsMediaGalleryItem(name: "Fanfare"),
    SettingsAlertsMediaGalleryItem(name: "Sad trombone"),
    SettingsAlertsMediaGalleryItem(name: "Drum roll"),
    SettingsAlertsMediaGalleryItem(name: "Rimshot"),
    SettingsAlertsMediaGalleryItem(name: "Airhorn"),
    SettingsAlertsMediaGalleryItem(name: "Referee whistle"),
    SettingsAlertsMediaGalleryItem(name: "Wolf whistle"),
    SettingsAlertsMediaGalleryItem(name: "Boxing bell"),
    SettingsAlertsMediaGalleryItem(name: "Crickets"),
    SettingsAlertsMediaGalleryItem(name: "Heartbeat"),
    SettingsAlertsMediaGalleryItem(name: "Glass shattering"),
    SettingsAlertsMediaGalleryItem(name: "Splash"),
    SettingsAlertsMediaGalleryItem(name: "Burp"),
    SettingsAlertsMediaGalleryItem(name: "Rooster"),
    SettingsAlertsMediaGalleryItem(name: "Cow moo"),
    SettingsAlertsMediaGalleryItem(name: "Sheep"),
]

class SettingsAlertsMediaGallery: Codable, ObservableObject {
    var bundledImages = allBundledAlertsMediaGalleryImages
    @Published var customImages: [SettingsAlertsMediaGalleryItem] = []
    var bundledSounds = allBundledAlertsMediaGallerySounds
    @Published var customSounds: [SettingsAlertsMediaGalleryItem] = []

    init() {}

    enum CodingKeys: CodingKey {
        case bundledImages
        case customImages
        case bundledSounds
        case customSounds
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.bundledImages, bundledImages)
        try container.encode(.customImages, customImages)
        try container.encode(.bundledSounds, bundledSounds)
        try container.encode(.customSounds, customSounds)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        bundledImages = container.decode(.bundledImages,
                                         [SettingsAlertsMediaGalleryItem].self,
                                         allBundledAlertsMediaGalleryImages)
        customImages = container.decode(.customImages, [SettingsAlertsMediaGalleryItem].self, [])
        bundledSounds = container.decode(.bundledSounds,
                                         [SettingsAlertsMediaGalleryItem].self,
                                         allBundledAlertsMediaGallerySounds)
        customSounds = container.decode(.customSounds, [SettingsAlertsMediaGalleryItem].self, [])
    }

    func allImages() -> [SettingsAlertsMediaGalleryItem] {
        bundledImages + customImages
    }

    func allSounds() -> [SettingsAlertsMediaGalleryItem] {
        bundledSounds + customSounds
    }
}

class SettingsDisconnectProtection: Codable, ObservableObject {
    @Published var liveSceneId: UUID?
    @Published var fallbackSceneId: UUID?

    enum CodingKeys: CodingKey {
        case liveSceneId
        case fallbackSceneId
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.liveSceneId, liveSceneId)
        try container.encode(.fallbackSceneId, fallbackSceneId)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        liveSceneId = container.decode(.liveSceneId, UUID?.self, .init())
        fallbackSceneId = container.decode(.fallbackSceneId, UUID?.self, .init())
    }
}

enum SettingsWiFiAwareRole: Codable, CaseIterable {
    case sender
    case receiver

    func toString() -> String {
        switch self {
        case .sender:
            "Sender"
        case .receiver:
            "Receiver"
        }
    }
}

class SettingsWiFiAware: Codable, ObservableObject {
    @Published var enabled: Bool = false
    @Published var role: SettingsWiFiAwareRole = .sender

    enum CodingKeys: CodingKey {
        case enabled
        case role
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.enabled, enabled)
        try container.encode(.role, role)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        enabled = container.decode(.enabled, Bool.self, false)
        role = container.decode(.role, SettingsWiFiAwareRole.self, .sender)
    }
}

enum SettingsFacePrivacyMode: String, Codable, CaseIterable {
    case blur
    case pixellate
    case backgroundImage
    case icon

    func toString() -> LocalizedStringKey {
        switch self {
        case .blur:
            "Blur"
        case .pixellate:
            "Pixellate"
        case .backgroundImage:
            "Background image"
        case .icon:
            "Icon"
        }
    }
}

class SettingsFace: Codable, ObservableObject {
    @Published var blurFaces = false
    @Published var blurText = false
    @Published var blurBackground: Bool = false
    @Published var showMoblin = false
    @Published var privacyMode: SettingsFacePrivacyMode = .blur
    @Published var blurStrength: Float = 0.8
    @Published var pixellateStrength: Float = 0.3

    enum CodingKeys: CodingKey {
        case privacyMode
        case blurStrength
        case pixellateStrength
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.privacyMode, privacyMode)
        try container.encode(.blurStrength, blurStrength)
        try container.encode(.pixellateStrength, pixellateStrength)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        blurFaces = false
        blurText = false
        blurBackground = false
        showMoblin = false
        privacyMode = container.decode(.privacyMode, SettingsFacePrivacyMode.self, .blur)
        blurStrength = container.decode(.blurStrength, Float.self, 0.8)
        pixellateStrength = container.decode(.pixellateStrength, Float.self, 0.3)
    }

    func toEffectSettings(backgroundImage: CIImage?, iconImage: CGImage?) -> FaceEffectSettings {
        let faceEffectPrivacyMode: FaceEffectPrivacyMode = switch privacyMode {
        case .blur:
            .blur(strength: blurStrength)
        case .pixellate:
            .pixellate(strength: pixellateStrength)
        case .backgroundImage:
            .backgroundImage(backgroundImage)
        case .icon:
            .icon(iconImage)
        }
        return FaceEffectSettings(blurFaces: blurFaces,
                                  blurText: blurText,
                                  blurBackground: blurBackground,
                                  showMouth: showMoblin,
                                  privacyMode: faceEffectPrivacyMode)
    }
}

enum SettingsBeautySettings: CaseIterable {
    case smoothness
    case shape

    func toString() -> String {
        switch self {
        case .smoothness:
            String(localized: "Smoothness")
        case .shape:
            String(localized: "Shape")
        }
    }
}

class SettingsBeauty: Codable, ObservableObject {
    @Published var enabled: Bool = false
    @Published var smoothnessRadius: Float = 10.0
    @Published var smoothnessStrength: Float = 0.65
    @Published var shapePosition: Float = 0.5
    @Published var shapeRadius: Float = 0.5
    @Published var shapeStrength: Float = 0.5
    @Published var settings: SettingsBeautySettings = .smoothness

    enum CodingKeys: CodingKey {
        case enabled
        case smoothRadius
        case smoothStrength
        case shapePosition
        case shapeRadius
        case shapeStrength
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.enabled, enabled)
        try container.encode(.smoothRadius, smoothnessRadius)
        try container.encode(.smoothStrength, smoothnessStrength)
        try container.encode(.shapePosition, shapePosition)
        try container.encode(.shapeRadius, shapeRadius)
        try container.encode(.shapeStrength, shapeStrength)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        enabled = container.decode(.enabled, Bool.self, false)
        smoothnessRadius = container.decode(.smoothRadius, Float.self, 10.0)
        smoothnessStrength = container.decode(.smoothStrength, Float.self, 0.65)
        shapePosition = container.decode(.shapePosition, Float.self, 0.5)
        shapeRadius = container.decode(.shapeRadius, Float.self, 0.5)
        shapeStrength = container.decode(.shapeStrength, Float.self, 0.5)
    }
}

class SettingsWiFi: Codable, Identifiable, ObservableObject {
    var id: String {
        ssid
    }

    var ssid: String = ""
    var password: String = ""

    enum CodingKeys: CodingKey {
        case ssid
        case password
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.ssid, ssid)
        try container.encode(.password, password)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        ssid = container.decode(.ssid, String.self, "")
        password = container.decode(.password, String.self, "")
    }
}

class SettingsMoblinCloud: Codable, ObservableObject {
    @Published var enabled: Bool = false
    @Published var key: String = ""
    @Published var wheelOfLuckWidgetId: UUID?
    @Published var alertsWidgetId: UUID?
    @Published var mediaWidgetId: UUID?
    @Published var url: String = moblinCloudApiUrl
    @Published var addPlaceWhenGoingLive: Bool = false

    init() {}

    enum CodingKeys: CodingKey {
        case enabled
        case key
        case wheelOfLuckWidgetId
        case alertsWidgetId
        case mediaWidgetId
        case url
        case addPlaceWhenGoingLive
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.enabled, enabled)
        try container.encode(.key, key)
        try container.encode(.wheelOfLuckWidgetId, wheelOfLuckWidgetId)
        try container.encode(.alertsWidgetId, alertsWidgetId)
        try container.encode(.mediaWidgetId, mediaWidgetId)
        try container.encode(.url, url)
        try container.encode(.addPlaceWhenGoingLive, addPlaceWhenGoingLive)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        enabled = container.decode(.enabled, Bool.self, false)
        key = container.decode(.key, String.self, "")
        wheelOfLuckWidgetId = container.decode(.wheelOfLuckWidgetId, UUID?.self, nil)
        alertsWidgetId = container.decode(.alertsWidgetId, UUID?.self, nil)
        mediaWidgetId = container.decode(.mediaWidgetId, UUID?.self, nil)
        url = container.decode(.url, String.self, moblinCloudApiUrl)
        addPlaceWhenGoingLive = container.decode(.addPlaceWhenGoingLive, Bool.self, false)
    }
}

private struct RemovedWidget: Decodable {
    let id: UUID
    let type: String
}

class Database: Codable, ObservableObject {
    @Published var streams: [SettingsStream] = []
    @Published var scenes: [SettingsScene] = []
    @Published var widgets: [SettingsWidget] = []
    private var showToBeRemoved: SettingsShow = .init()
    private var zoomToBeRemoved: SettingsZoom = .init()
    private var tapToFocusToBeRemoved: Bool = false
    @Published var bitratePresets: [SettingsBitratePreset] = []
    var iconImage: String = plainIcon.image()
    private var videoStabilizationModeToBeRemoved: SettingsVideoStabilizationMode = .off
    var chat: SettingsChat = .init()
    var display: SettingsDisplay = .init()
    var displayMigrated: Bool = true
    var camera: SettingsCamera = .init()
    var cameraMigrated: Bool = true
    var ingests: SettingsIngests = .init()
    var ingestsMigrated: Bool = true
    var mic: SettingsMic = getDefaultMic()
    var mics: SettingsMics = .init()
    var debug: SettingsDebug = .init()
    private var quickButtonsGeneralToBeRemoved: SettingsQuickButtons = .init()
    private var quickButtonsToBeRemoved: [SettingsQuickButton] = []
    private var rtmpServerToBeRemoved: SettingsRtmpServer = .init()
    private var networkInterfaceNamesToBeRemoved: [SettingsNetworkInterfaceName] = []
    private var lowBitrateWarningToBeRemoved: Bool = true
    private var vibrateToBeRemoved: Bool = false
    var gameControllers: SettingsGameControllers = .init()
    var remoteControl: SettingsRemoteControl = .init()
    var moblinCloud: SettingsMoblinCloud = .init()
    private var startStopRecordingConfirmationsToBeRemoved: Bool = true
    private var colorToBeRemoved: SettingsColor = .init()
    private var mirrorFrontCameraToBeRemoved: SettingsMirrorFrontCamera = .streamAndScreen
    private var streamButtonColorToBeRemoved: RgbColor = defaultStreamButtonColor
    var location: SettingsLocation = .init()
    var watch: WatchSettings = .init()
    var audio: SettingsAudio = .init()
    var macros: SettingsMacros = .init()
    var webBrowser: WebBrowserSettings = .init()
    var deepLinkCreator: DeepLinkCreator = .init()
    private var srtlaServerToBeRemoved: SettingsSrtlaServer = .init()
    var mediaPlayers: SettingsMediaPlayers = .init()
    var screenCaptures: SettingsScreenCaptures = .init()
    private var portraitToBeRemoved: Bool = false
    private var autoRotateToPortraitToBeRemoved: Bool = false
    var djiDevices: SettingsDjiDevices = .init()
    var alertsMediaGallery: SettingsAlertsMediaGallery = .init()
    var catPrinters: SettingsCatPrinters = .init()
    @Published var verboseStatuses: Bool = false
    @Published var scoreboardPlayers: [SettingsWidgetScoreboardPlayer] = .init()
    var keyboard: SettingsKeyboard = .init()
    var tesla: SettingsTesla = .init()
    @Published var pixellateStrength: Float = 0.3
    var moblink: SettingsMoblink = .init()
    @Published var sceneSwitchTransition: SettingsSceneSwitchTransition = .blur
    @Published var forceSceneSwitchTransition: Bool = false
    @Published var sceneEditorSwitchToScene: Bool = true
    private var alwaysAttachCameraPreviewToBeRemoved: Bool = false
    private var alwaysAttachPhotoShootToBeRemoved: Bool = false
    @Published var photoShootFlash: Bool = false
    @Published var photoShootInterval: Int = 1
    private var cameraControlsEnabledToBeRemoved: Bool = false
    private var externalDisplayContentToBeRemoved: SettingsExternalDisplayContent = .stream
    private var cyclingPowerDevices: SettingsCyclingPowerDevices = .init()
    private var cyclingPowerDevicesMigrated: Bool = false
    var workoutDevices: SettingsWorkoutDevices = .init()
    var blackSharkCoolerDevices: SettingsBlackSharkCoolerDevices = .init()
    var remoteSceneId: UUID?
    @Published var savedWifiNetworks: [SettingsWiFi] = []
    var goPro: SettingsGoPro = .init()
    var replay: SettingsReplay = .init()
    private var portraitVideoOffsetFromTopToBeRemoved: Double = 0.0
    var autoSceneSwitchers: SettingsAutoSceneSwitchers = .init()
    private var fixedHorizonToBeRemoved: Bool = false
    @Published var whirlpoolAngle: Float = .pi / 2
    @Published var pinchScale: Float = 0.5
    var selfieStick: SettingsSelfieStick = .init()
    private var bigButtonsToBeRemoved: Bool = false
    private var zoomAndSceneButtonsLayoutToBeRemoved: SettingsZoomAndSceneButtonsLayout = .stacked
    private var bigAudioLevelMeterToBeRemoved: Bool = false
    private var ristServerToBeRemoved: SettingsRistServer = .init()
    var disconnectProtection: SettingsDisconnectProtection = .init()
    private var rtspClientToBeRemoved: SettingsRtspClient = .init()
    private var srtClientToBeRemoved: SettingsSrtClient = .init()
    private var whipServerToBeRemoved: SettingsWhipServer = .init()
    private var whepClientToBeRemoved: SettingsWhepClient = .init()
    private var mobcamClientToBeRemoved: SettingsMobcamClient = .init()
    var navigation: SettingsNavigation = .init()
    var wiFiAware: SettingsWiFiAware = .init()
    var face: SettingsFace = .init()
    var beauty: SettingsBeauty = .init()
    var talkback: SettingsTalkback = .init()
    var gimbal: SettingsGimbal = .init()
    var streamDecks: SettingsStreamDecks = .init()
    @Published var graphicsImplementation: SettingsGraphicsImplementation = .coreImage
    @Published var graphicsHighQualityDownsampling: Bool = false
    private var ingestsSoftwareVideoDecodingToBeRemoved: Bool = false
    @Published var torchLevel: Float = 1.0
    @Published var appMode: SettingsAppMode = .streaming
    var httpProxy: SettingsHttpProxy = .init()

    func getSavedWiFiNetwork(ssid: String) -> SettingsWiFi? {
        savedWifiNetworks.first(where: { $0.ssid == ssid })
    }

    func getHighestBitratePreset() -> UInt32 {
        bitratePresets.sorted { $0.bitrate > $1.bitrate }.first?.bitrate ?? 5_000_000
    }

    @MainActor
    static func fromString(settings: String) throws -> Database {
        let database = try JSONDecoder().decode(
            Database.self,
            from: settings.data(using: .utf8)!
        )
        if database.camera.zoom.back.isEmpty {
            addDefaultBackZoomPresets(database: database)
        }
        if database.camera.zoom.front.isEmpty {
            addDefaultFrontZoomPresets(database: database)
        }
        if database.bitratePresets.isEmpty {
            addDefaultBitratePresets(database: database)
        }
        addMissingQuickButtons(database: database)
        addMissingDeepLinkQuickButtons(database: database)
        addMissingBundledLuts(database: database)
        addMissingGoPro(database: database)
        return database
    }

    func toString() throws -> String {
        try String.fromUtf8(data: JSONEncoder().encode(self))
    }

    enum CodingKeys: CodingKey {
        case streams
        case scenes
        case widgets
        case show
        case zoom
        case tapToFocus
        case bitratePresets
        case iconImage
        case videoStabilizationMode
        case chat
        case display
        case displayMigrated
        case camera
        case cameraMigrated
        case ingests
        case ingestsMigrated
        case batteryPercentage
        case mic
        case mics
        case debug
        case quickButtons
        case globalButtons
        case rtmpServer
        case networkInterfaceNames
        case lowBitrateWarning
        case vibrate
        case gameControllers
        case remoteControl
        case moblinCloud
        case startStopRecordingConfirmations
        case color
        case mirrorFrontCameraOnStream
        case mirrorFrontCamera
        case streamButtonColor
        case location
        case watch
        case audio
        case macros
        case webBrowser
        case deepLinkCreator
        case srtlaServer
        case mediaPlayers
        case screenCaptures
        case portrait
        case autoRotateToPortrait
        case djiDevices
        case alertsMediaGallery
        case catPrinters
        case verboseStatuses
        case scoreboardPlayers
        case keyboard
        case tesla
        case pixellateStrength
        case moblink
        case sceneSwitchTransition
        case forceSceneSwitchTransition
        case sceneEditorSwitchToScene
        case alwaysAttachCameraPreview
        case alwaysAttachPhotoShoot
        case photoShootFlash
        case photoShootInterval
        case cameraControlsEnabled
        case externalDisplayContent
        case cyclingPowerDevices
        case cyclingPowerDevicesMigrated
        case heartRateDevices
        case phoneCoolerDevices
        case remoteSceneId
        case goPro
        case replay
        case portraitVideoOffsetFromTop
        case autoSceneSwitchers
        case fixedHorizon
        case whirlpoolAngle
        case pinchScale
        case selfieStick
        case bigButtons
        case verticalButtons
        case zoomAndSceneButtonsLayout
        case bigAudioLevelMeter
        case ristServer
        case disconnectProtection
        case rtspClient
        case srtClient
        case whipServer
        case whepClient
        case mobcamClient
        case navigation
        case wiFiAware
        case face
        case beauty
        case talkBack
        case gimbal
        case savedWifiNetworks
        case streamDecks
        case graphicsImplementation
        case graphicsHighQualityDownsampling
        case ingestsSoftwareVideoDecoding
        case torchLevel
        case appMode
        case httpProxy
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.streams, streams)
        try container.encode(.scenes, scenes)
        try container.encode(.widgets, widgets)
        try container.encode(.show, display.show)
        try container.encode(.zoom, camera.zoom)
        try container.encode(.tapToFocus, camera.tapToFocus)
        try container.encode(.bitratePresets, bitratePresets)
        try container.encode(.iconImage, iconImage)
        try container.encode(.videoStabilizationMode, camera.videoStabilizationMode)
        try container.encode(.chat, chat)
        try container.encode(.display, display)
        try container.encode(.displayMigrated, displayMigrated)
        try container.encode(.camera, camera)
        try container.encode(.cameraMigrated, cameraMigrated)
        try container.encode(.ingests, ingests)
        try container.encode(.ingestsMigrated, ingestsMigrated)
        try container.encode(.mic, mic)
        try container.encode(.mics, mics)
        try container.encode(.debug, debug)
        try container.encode(.quickButtons, display.quickButtons)
        try container.encode(.globalButtons, display.buttons)
        try container.encode(.rtmpServer, ingests.rtmpServer)
        try container.encode(.networkInterfaceNames, display.networkInterfaceNames)
        try container.encode(.lowBitrateWarning, display.lowBitrateWarning)
        try container.encode(.vibrate, display.vibrate)
        try container.encode(.gameControllers, gameControllers.controllers)
        try container.encode(.remoteControl, remoteControl)
        try container.encode(.moblinCloud, moblinCloud)
        try container.encode(.startStopRecordingConfirmations, display.startStopRecordingConfirmations)
        try container.encode(.color, camera.color)
        try container.encode(.mirrorFrontCamera, camera.mirrorFrontCamera)
        try container.encode(.streamButtonColor, display.streamButtonColor)
        try container.encode(.location, location)
        try container.encode(.watch, watch)
        try container.encode(.audio, audio)
        try container.encode(.macros, macros)
        try container.encode(.webBrowser, webBrowser)
        try container.encode(.deepLinkCreator, deepLinkCreator)
        try container.encode(.srtlaServer, ingests.srtlaServer)
        try container.encode(.mediaPlayers, mediaPlayers)
        try container.encode(.screenCaptures, screenCaptures)
        try container.encode(.portrait, display.portrait)
        try container.encode(.autoRotateToPortrait, display.autoRotateToPortrait)
        try container.encode(.djiDevices, djiDevices)
        try container.encode(.alertsMediaGallery, alertsMediaGallery)
        try container.encode(.catPrinters, catPrinters)
        try container.encode(.verboseStatuses, verboseStatuses)
        try container.encode(.scoreboardPlayers, scoreboardPlayers)
        try container.encode(.keyboard, keyboard)
        try container.encode(.tesla, tesla)
        try container.encode(.pixellateStrength, pixellateStrength)
        try container.encode(.moblink, moblink)
        try container.encode(.sceneSwitchTransition, sceneSwitchTransition)
        try container.encode(.forceSceneSwitchTransition, forceSceneSwitchTransition)
        try container.encode(.sceneEditorSwitchToScene, sceneEditorSwitchToScene)
        try container.encode(.alwaysAttachCameraPreview, camera.alwaysAttachCameraPreview)
        try container.encode(.alwaysAttachPhotoShoot, camera.alwaysAttachPhotoShoot)
        try container.encode(.photoShootFlash, photoShootFlash)
        try container.encode(.photoShootInterval, photoShootInterval)
        try container.encode(.cameraControlsEnabled, camera.controlsEnabled)
        try container.encode(.externalDisplayContent, display.externalDisplayContent)
        try container.encode(.cyclingPowerDevices, cyclingPowerDevices)
        try container.encode(.cyclingPowerDevicesMigrated, cyclingPowerDevicesMigrated)
        try container.encode(.heartRateDevices, workoutDevices)
        try container.encode(.phoneCoolerDevices, blackSharkCoolerDevices)
        try container.encode(.remoteSceneId, remoteSceneId)
        try container.encode(.goPro, goPro)
        try container.encode(.replay, replay)
        try container.encode(.portraitVideoOffsetFromTop, display.portraitVideoOffsetFromTop)
        try container.encode(.autoSceneSwitchers, autoSceneSwitchers)
        try container.encode(.fixedHorizon, camera.fixedHorizon)
        try container.encode(.whirlpoolAngle, whirlpoolAngle)
        try container.encode(.pinchScale, pinchScale)
        try container.encode(.selfieStick, selfieStick)
        try container.encode(.bigButtons, display.zoomAndSceneBigButtons)
        try container.encode(.zoomAndSceneButtonsLayout, display.zoomAndSceneButtonsLayout)
        try container.encode(.bigAudioLevelMeter, display.bigAudioLevelMeter)
        try container.encode(.ristServer, ingests.ristServer)
        try container.encode(.disconnectProtection, disconnectProtection)
        try container.encode(.rtspClient, ingests.rtspClient)
        try container.encode(.srtClient, ingests.srtClient)
        try container.encode(.whipServer, ingests.whipServer)
        try container.encode(.whepClient, ingests.whepClient)
        try container.encode(.mobcamClient, ingests.mobcamClient)
        try container.encode(.navigation, navigation)
        try container.encode(.wiFiAware, wiFiAware)
        try container.encode(.face, face)
        try container.encode(.beauty, beauty)
        try container.encode(.talkBack, talkback)
        try container.encode(.gimbal, gimbal)
        try container.encode(.savedWifiNetworks, savedWifiNetworks)
        try container.encode(.streamDecks, streamDecks)
        try container.encode(.graphicsImplementation, graphicsImplementation)
        try container.encode(.graphicsHighQualityDownsampling, graphicsHighQualityDownsampling)
        try container.encode(.ingestsSoftwareVideoDecoding, ingests.softwareVideoDecoding)
        try container.encode(.torchLevel, torchLevel)
        try container.encode(.appMode, appMode)
        try container.encode(.httpProxy, httpProxy)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        streams = container.decode(.streams, [SettingsStream].self, [])
        scenes = container.decode(.scenes, [SettingsScene].self, [])
        widgets = container.decode(.widgets, [SettingsWidget].self, [])
        let removedWidgetIds = container.decode(.widgets, [RemovedWidget].self, [])
            .filter { $0.type == "Crop" }
            .map(\.id)
        widgets.removeAll(where: { removedWidgetIds.contains($0.id) })
        for scene in scenes {
            scene.widgets.removeAll(where: { removedWidgetIds.contains($0.widgetId) })
        }
        showToBeRemoved = container.decode(.show, SettingsShow.self, .init())
        zoomToBeRemoved = container.decode(.zoom, SettingsZoom.self, .init())
        tapToFocusToBeRemoved = container.decode(.tapToFocus, Bool.self, false)
        bitratePresets = container.decode(.bitratePresets, [SettingsBitratePreset].self, [])
        iconImage = container.decode(.iconImage, String.self, plainIcon.image())
        videoStabilizationModeToBeRemoved = container.decode(
            .videoStabilizationMode,
            SettingsVideoStabilizationMode.self,
            .off
        )
        chat = container.decode(.chat, SettingsChat.self, .init())
        display = container.decode(.display, SettingsDisplay.self, .init())
        displayMigrated = container.decode(.displayMigrated, Bool.self, false)
        camera = container.decode(.camera, SettingsCamera.self, .init())
        cameraMigrated = container.decode(.cameraMigrated, Bool.self, false)
        ingests = container.decode(.ingests, SettingsIngests.self, .init())
        ingestsMigrated = container.decode(.ingestsMigrated, Bool.self, false)
        mic = container.decode(.mic, SettingsMic.self, getDefaultMic())
        mics = container.decode(.mics, SettingsMics.self, .init())
        debug = container.decode(.debug, SettingsDebug.self, .init())
        quickButtonsGeneralToBeRemoved = container.decode(.quickButtons, SettingsQuickButtons.self, .init())
        quickButtonsToBeRemoved = container.decode(.globalButtons, [SettingsQuickButton].self, [])
        rtmpServerToBeRemoved = container.decode(.rtmpServer, SettingsRtmpServer.self, .init())
        networkInterfaceNamesToBeRemoved = container.decode(
            .networkInterfaceNames,
            [SettingsNetworkInterfaceName].self,
            []
        )
        lowBitrateWarningToBeRemoved = container.decode(.lowBitrateWarning, Bool.self, true)
        vibrateToBeRemoved = container.decode(.vibrate, Bool.self, false)
        gameControllers.controllers = container.decode(
            .gameControllers,
            [SettingsGameController].self,
            [.init()]
        )
        remoteControl = container.decode(.remoteControl, SettingsRemoteControl.self, .init())
        moblinCloud = container.decode(.moblinCloud, SettingsMoblinCloud.self, .init())
        startStopRecordingConfirmationsToBeRemoved = container.decode(
            .startStopRecordingConfirmations,
            Bool.self,
            true
        )
        colorToBeRemoved = container.decode(.color, SettingsColor.self, .init())
        let mirrorFrontCameraOnStream = container.decode(.mirrorFrontCameraOnStream, Bool.self, true)
        mirrorFrontCameraToBeRemoved = container.decode(
            .mirrorFrontCamera,
            SettingsMirrorFrontCamera.self,
            mirrorFrontCameraOnStream ? .streamAndScreen : .screenOnly
        )
        streamButtonColorToBeRemoved = container.decode(
            .streamButtonColor,
            RgbColor.self,
            defaultStreamButtonColor
        )
        location = container.decode(.location, SettingsLocation.self, .init())
        watch = container.decode(.watch, WatchSettings.self, .init())
        audio = container.decode(.audio, SettingsAudio.self, .init())
        macros = container.decode(.macros, SettingsMacros.self, .init())
        webBrowser = container.decode(.webBrowser, WebBrowserSettings.self, .init())
        deepLinkCreator = container.decode(.deepLinkCreator, DeepLinkCreator.self, .init())
        srtlaServerToBeRemoved = container.decode(.srtlaServer, SettingsSrtlaServer.self, .init())
        mediaPlayers = container.decode(.mediaPlayers, SettingsMediaPlayers.self, .init())
        screenCaptures = container.decode(.screenCaptures, SettingsScreenCaptures.self, .init())
        portraitToBeRemoved = container.decode(.portrait, Bool.self, false)
        autoRotateToPortraitToBeRemoved = container.decode(.autoRotateToPortrait, Bool.self, false)
        djiDevices = container.decode(.djiDevices, SettingsDjiDevices.self, .init())
        alertsMediaGallery = container.decode(.alertsMediaGallery, SettingsAlertsMediaGallery.self, .init())
        catPrinters = container.decode(.catPrinters, SettingsCatPrinters.self, .init())
        verboseStatuses = container.decode(.verboseStatuses, Bool.self, false)
        scoreboardPlayers = container.decode(
            .scoreboardPlayers,
            [SettingsWidgetScoreboardPlayer].self,
            .init()
        )
        keyboard = container.decode(.keyboard, SettingsKeyboard.self, .init())
        tesla = container.decode(.tesla, SettingsTesla.self, .init())
        pixellateStrength = container.decode(.pixellateStrength, Float.self, 0.3)
        moblink = container.decode(.moblink, SettingsMoblink.self, .init())
        sceneSwitchTransition = container.decode(
            .sceneSwitchTransition,
            SettingsSceneSwitchTransition.self,
            .blur
        )
        forceSceneSwitchTransition = container.decode(.forceSceneSwitchTransition, Bool.self, false)
        sceneEditorSwitchToScene = container.decode(.sceneEditorSwitchToScene, Bool.self, true)
        alwaysAttachCameraPreviewToBeRemoved = container.decode(.alwaysAttachCameraPreview, Bool.self, false)
        alwaysAttachPhotoShootToBeRemoved = container.decode(.alwaysAttachPhotoShoot, Bool.self, false)
        photoShootFlash = container.decode(.photoShootFlash, Bool.self, false)
        photoShootInterval = container.decode(.photoShootInterval, Int.self, 1)
        cameraControlsEnabledToBeRemoved = container.decode(.cameraControlsEnabled, Bool.self, false)
        externalDisplayContentToBeRemoved = container.decode(
            .externalDisplayContent,
            SettingsExternalDisplayContent.self,
            .stream
        )
        cyclingPowerDevices = container.decode(
            .cyclingPowerDevices,
            SettingsCyclingPowerDevices.self,
            .init()
        )
        cyclingPowerDevicesMigrated = container.decode(.cyclingPowerDevicesMigrated, Bool.self, false)
        workoutDevices = container.decode(.heartRateDevices, SettingsWorkoutDevices.self, .init())
        if !cyclingPowerDevicesMigrated {
            for cyclingPowerDevice in cyclingPowerDevices.devices
                where !workoutDevices.devices
                .contains(where: { $0.bluetoothPeripheralId == cyclingPowerDevice.bluetoothPeripheralId })
            {
                let workoutDevice = SettingsWorkoutDevice()
                workoutDevice.id = cyclingPowerDevice.id
                workoutDevice.name = cyclingPowerDevice.name
                workoutDevice.enabled = cyclingPowerDevice.enabled
                workoutDevice.bluetoothPeripheralName = cyclingPowerDevice.bluetoothPeripheralName
                workoutDevice.bluetoothPeripheralId = cyclingPowerDevice.bluetoothPeripheralId
                workoutDevices.devices.append(workoutDevice)
            }
            cyclingPowerDevicesMigrated = true
        }
        blackSharkCoolerDevices = container.decode(
            .phoneCoolerDevices,
            SettingsBlackSharkCoolerDevices.self,
            .init()
        )
        remoteSceneId = try? container.decode(UUID?.self, forKey: .remoteSceneId)
        goPro = container.decode(.goPro, SettingsGoPro.self, .init())
        replay = container.decode(.replay, SettingsReplay.self, .init())
        portraitVideoOffsetFromTopToBeRemoved = container.decode(
            .portraitVideoOffsetFromTop,
            Double.self,
            0.0
        )
        autoSceneSwitchers = container.decode(.autoSceneSwitchers, SettingsAutoSceneSwitchers.self, .init())
        fixedHorizonToBeRemoved = container.decode(.fixedHorizon, Bool.self, false)
        whirlpoolAngle = container.decode(.whirlpoolAngle, Float.self, .pi / 2)
        pinchScale = container.decode(.pinchScale, Float.self, 0.5)
        selfieStick = container.decode(.selfieStick, SettingsSelfieStick.self, .init())
        bigButtonsToBeRemoved = container.decode(.bigButtons, Bool.self, false)
        zoomAndSceneButtonsLayoutToBeRemoved = container.decode(
            .zoomAndSceneButtonsLayout,
            SettingsZoomAndSceneButtonsLayout.self,
            container.decode(.verticalButtons, Bool.self, false) ? .vertical : .stacked
        )
        bigAudioLevelMeterToBeRemoved = container.decode(.bigAudioLevelMeter, Bool.self, false)
        ristServerToBeRemoved = container.decode(.ristServer, SettingsRistServer.self, .init())
        disconnectProtection = container.decode(
            .disconnectProtection,
            SettingsDisconnectProtection.self,
            .init()
        )
        rtspClientToBeRemoved = container.decode(.rtspClient, SettingsRtspClient.self, .init())
        srtClientToBeRemoved = container.decode(.srtClient, SettingsSrtClient.self, .init())
        whipServerToBeRemoved = container.decode(.whipServer, SettingsWhipServer.self, .init())
        whepClientToBeRemoved = container.decode(.whepClient, SettingsWhepClient.self, .init())
        mobcamClientToBeRemoved = container.decode(.mobcamClient, SettingsMobcamClient.self, .init())
        navigation = container.decode(.navigation, SettingsNavigation.self, .init())
        wiFiAware = container.decode(.wiFiAware, SettingsWiFiAware.self, .init())
        face = container.decode(.face, SettingsFace.self, .init())
        beauty = container.decode(.beauty, SettingsBeauty.self, .init())
        talkback = container.decode(.talkBack, SettingsTalkback.self, .init())
        gimbal = container.decode(.gimbal, SettingsGimbal.self, .init())
        savedWifiNetworks = container.decode(.savedWifiNetworks, [SettingsWiFi].self, [])
        streamDecks = container.decode(.streamDecks, SettingsStreamDecks.self, .init())
        graphicsImplementation = container.decode(.graphicsImplementation,
                                                  SettingsGraphicsImplementation.self,
                                                  .coreImage)
        graphicsHighQualityDownsampling = container.decode(.graphicsHighQualityDownsampling,
                                                           Bool.self,
                                                           debug.highQualityDownsamplingToBeRemoved)
        ingestsSoftwareVideoDecodingToBeRemoved = container.decode(
            .ingestsSoftwareVideoDecoding,
            Bool.self,
            false
        )
        torchLevel = container.decode(.torchLevel, Float.self, 1.0)
        appMode = container.decode(.appMode, SettingsAppMode.self, .streaming)
        let httpProxyDefault = SettingsHttpProxy()
        httpProxyDefault.enabled = debug.httpProxyToBeRemoved
        httpProxy = container.decode(.httpProxy, SettingsHttpProxy.self, httpProxyDefault)
        migrateShapeEffectCropsToLayouts()
        migrateChatWidgetSizesToLayouts()
        migratePomodoroTimerWidthsToLayouts()
        migrateWheelOfLuckSizesToLayouts()
        migrateDebugAudioSettingsToAudio()
        migrateDisplaySettingsToDisplay()
        migrateCameraSettingsToCamera()
        migrateIngestsSettingsToIngests()
    }

    func findScene(id: UUID) -> SettingsScene? {
        scenes.first { $0.id == id }
    }

    func findWidget(id: UUID) -> SettingsWidget? {
        widgets.first { $0.id == id }
    }

    private func migrationCanvasSize() -> CGSize {
        let stream = streams.first(where: { $0.enabled }) ?? streams.first
        let dimensions = stream?.resolution.dimensions(portrait: stream?.portrait ?? false)
        return CGSize(width: Double(dimensions?.width ?? 1920), height: Double(dimensions?.height ?? 1080))
    }

    func migrateDebugAudioSettingsToAudio() {
        if !audio.bluetoothOutputOnlyMigrated {
            audio.bluetoothOutputOnly = debug.bluetoothOutputOnlyToBeRemoved
            audio.bluetoothOutputOnlyMigrated = true
        }
    }

    func migrateCameraSettingsToCamera() {
        guard !cameraMigrated else {
            return
        }
        camera.zoom = zoomToBeRemoved
        camera.tapToFocus = tapToFocusToBeRemoved
        camera.videoStabilizationMode = videoStabilizationModeToBeRemoved
        camera.color = colorToBeRemoved
        camera.mirrorFrontCamera = mirrorFrontCameraToBeRemoved
        camera.alwaysAttachCameraPreview = alwaysAttachCameraPreviewToBeRemoved
        camera.alwaysAttachPhotoShoot = alwaysAttachPhotoShootToBeRemoved
        camera.controlsEnabled = cameraControlsEnabledToBeRemoved
        camera.fixedHorizon = fixedHorizonToBeRemoved
        cameraMigrated = true
    }

    func migrateIngestsSettingsToIngests() {
        guard !ingestsMigrated else {
            return
        }
        ingests.rtmpServer = rtmpServerToBeRemoved
        ingests.srtlaServer = srtlaServerToBeRemoved
        ingests.srtClient = srtClientToBeRemoved
        ingests.ristServer = ristServerToBeRemoved
        ingests.rtspClient = rtspClientToBeRemoved
        ingests.whipServer = whipServerToBeRemoved
        ingests.whepClient = whepClientToBeRemoved
        ingests.mobcamClient = mobcamClientToBeRemoved
        ingests.softwareVideoDecoding = ingestsSoftwareVideoDecodingToBeRemoved
        ingestsMigrated = true
    }

    func migrateDisplaySettingsToDisplay() {
        guard !displayMigrated else {
            return
        }
        display.quickButtons = quickButtonsGeneralToBeRemoved
        display.buttons = quickButtonsToBeRemoved
        display.streamButtonColor = streamButtonColorToBeRemoved
        display.streamButtonColorColor = streamButtonColorToBeRemoved.color()
        display.show = showToBeRemoved
        display.bigAudioLevelMeter = bigAudioLevelMeterToBeRemoved
        display.zoomAndSceneButtonsLayout = zoomAndSceneButtonsLayoutToBeRemoved
        display.zoomAndSceneBigButtons = bigButtonsToBeRemoved
        display.externalDisplayContent = externalDisplayContentToBeRemoved
        display.networkInterfaceNames = networkInterfaceNamesToBeRemoved
        display.lowBitrateWarning = lowBitrateWarningToBeRemoved
        display.startStopRecordingConfirmations = startStopRecordingConfirmationsToBeRemoved
        display.vibrate = vibrateToBeRemoved
        display.autoRotateToPortrait = autoRotateToPortraitToBeRemoved
        display.portrait = portraitToBeRemoved
        display.portraitVideoOffsetFromTop = portraitVideoOffsetFromTopToBeRemoved
        displayMigrated = true
    }

    func migratePomodoroTimerWidthsToLayouts() {
        let canvasSize = migrationCanvasSize()
        for widget in widgets where widget.type == .pomodoroTimer && !widget.pomodoroTimer.layoutMigrated {
            let pomodoroTimer = widget.pomodoroTimer
            for scene in scenes {
                for sceneWidget in scene.widgets where sceneWidget.widgetId == widget.id {
                    let side = toPixels(sceneWidget.layout.size, canvasSize.minimum())
                    let width = pomodoroTimer.widthToBeMigrated * side
                    let height = SettingsWidgetPomodoroTimer.heightToSideRatio * side
                    sceneWidget.layout.width = (100 * width / canvasSize.width)
                        .clamped(to: widgetLayoutWidthAndHeightRange)
                    sceneWidget.layout.height = (100 * height / canvasSize.height)
                        .clamped(to: widgetLayoutWidthAndHeightRange)
                }
            }
            pomodoroTimer.layoutMigrated = true
        }
    }

    func migrateWheelOfLuckSizesToLayouts() {
        let canvasSize = migrationCanvasSize()
        for widget in widgets where widget.type == .wheelOfLuck && !widget.wheelOfLuck.layoutMigrated {
            for scene in scenes {
                for sceneWidget in scene.widgets where sceneWidget.widgetId == widget.id {
                    let side = 400 * canvasSize.width / 1920
                    sceneWidget.layout.size = (100 * side / canvasSize.minimum()).clamped(to: 1 ... 100)
                }
            }
            widget.wheelOfLuck.layoutMigrated = true
        }
    }

    func migrateChatWidgetSizesToLayouts() {
        let canvasWidth = migrationCanvasSize().width
        for scene in scenes {
            for sceneWidget in scene.widgets where !sceneWidget.widthAndHeightMigrated {
                if let widget = findWidget(id: sceneWidget.widgetId), widget.type == .chat {
                    let chat = widget.chat
                    sceneWidget.layout.width = (2000 * Double(chat.fontSize) / canvasWidth)
                        .clamped(to: widgetLayoutWidthAndHeightRange)
                    sceneWidget.layout.height = (100 * Double(chat.heightToBeMigrated))
                        .clamped(to: widgetLayoutWidthAndHeightRange)
                }
                sceneWidget.widthAndHeightMigrated = true
            }
        }
    }

    func migrateShapeEffectCropsToLayouts() {
        for widget in widgets where widget.hasCrop() {
            var crop = SettingsWidgetLayoutCrop()
            for effect in widget.effects
                where effect.enabled && effect.type == .shape && effect.shape.cropEnabled
            {
                crop = crop.cropped(effect.shape.layoutCrop())
                effect.shape.cropEnabled = false
            }
            guard !crop.isFull() else {
                continue
            }
            if widget.type == .videoSource, widget.videoSource.mirror {
                crop = crop.mirrored()
            }
            for scene in scenes {
                for sceneWidget in scene.widgets where sceneWidget.widgetId == widget.id {
                    sceneWidget.layout.crop = crop
                }
            }
        }
    }
}

private func addDefaultScenes(database: Database) {
    #if targetEnvironment(macCatalyst)
    var scene = SettingsScene(name: String(localized: "Screen"))
    scene.videoSource.cameraPosition = .screenCapture
    database.scenes.append(scene)
    if !bestFrontCameraId.isEmpty {
        scene = SettingsScene(name: String(localized: "Front"))
        scene.videoSource.cameraPosition = .front
        scene.videoSource.frontCameraId = bestFrontCameraId
        database.scenes.append(scene)
    }
    #else
    var scene = SettingsScene(name: String(localized: "Back"))
    scene.videoSource.cameraPosition = defaultBackCameraPosition
    scene.videoSource.backCameraId = bestBackCameraId
    database.scenes.append(scene)
    scene = SettingsScene(name: String(localized: "Front"))
    scene.videoSource.cameraPosition = .front
    scene.videoSource.frontCameraId = bestFrontCameraId
    database.scenes.append(scene)
    let widget = SettingsWidget(name: String(localized: "Front"))
    widget.type = .videoSource
    widget.videoSource.videoSource.cameraPosition = .front
    widget.videoSource.videoSource.frontCameraId = bestFrontCameraId
    database.widgets.append(widget)
    scene = SettingsScene(name: String(localized: "PiP"))
    scene.videoSource.cameraPosition = .back
    scene.videoSource.backCameraId = widestBackCameraId
    scene.widgets.append(SettingsSceneWidget(widget: widget))
    database.scenes.append(scene)
    #endif
}

private func addDefaultZoomPresets(database: Database) {
    database.camera.zoom = .init()
    addDefaultBackZoomPresets(database: database)
    addDefaultFrontZoomPresets(database: database)
}

private func addDefaultBackZoomPresets(database: Database) {
    if let device = bestBackCameraDevice {
        let hasUltraWideCamera = hasUltraWideBackCamera
        let scale = device.getZoomFactorScale(hasUltraWideCamera: hasUltraWideCamera)
        var xs: [Float] = []
        if hasUltraWideCamera {
            xs.append(0.5)
        } else {
            xs.append(1.0)
        }
        for factor in device.virtualDeviceSwitchOverVideoZoomFactors {
            let x = (Float(truncating: factor) * scale).rounded()
            if let prevX = xs.last, (x / prevX) >= 4 {
                xs.append(2 * prevX)
            }
            xs.append(x)
        }
        xs.append(2 * xs.last!)
        database.camera.zoom.back = []
        for x in xs {
            let nameX = x < 1 ? formatOneDecimal(x) : String(Int(x))
            database.camera.zoom.back.append(SettingsZoomPreset(
                id: UUID(),
                name: "\(nameX)x",
                x: x
            ))
        }
    } else {
        database.camera.zoom.back = [
            SettingsZoomPreset(id: UUID(), name: "0.5x", x: 0.5),
            SettingsZoomPreset(id: UUID(), name: "1x", x: 1.0),
            SettingsZoomPreset(id: UUID(), name: "2x", x: 2.0),
            SettingsZoomPreset(id: UUID(), name: "4x", x: 4.0),
            SettingsZoomPreset(id: UUID(), name: "8x", x: 8.0),
        ]
    }
}

private func addDefaultFrontZoomPresets(database: Database) {
    database.camera.zoom.front = [
        SettingsZoomPreset(id: UUID(), name: "0.5x", x: 0.5),
        SettingsZoomPreset(id: UUID(), name: "1x", x: 1.0),
        SettingsZoomPreset(id: UUID(), name: "2x", x: 2.0),
        SettingsZoomPreset(id: UUID(), name: "4x", x: 4.0),
        SettingsZoomPreset(id: UUID(), name: "8x", x: 8.0),
    ]
}

private func addDefaultBitratePresets(database: Database) {
    database.bitratePresets = [
        SettingsBitratePreset(id: UUID(), bitrate: 15_000_000),
        SettingsBitratePreset(id: UUID(), bitrate: 12_000_000),
        SettingsBitratePreset(id: UUID(), bitrate: 9_000_000),
        SettingsBitratePreset(id: UUID(), bitrate: 7_000_000),
        SettingsBitratePreset(id: UUID(), bitrate: 6_000_000),
        SettingsBitratePreset(id: UUID(), bitrate: 5_000_000),
        SettingsBitratePreset(id: UUID(), bitrate: 4_000_000),
        SettingsBitratePreset(id: UUID(), bitrate: 3_000_000),
        SettingsBitratePreset(id: UUID(), bitrate: 2_000_000),
        SettingsBitratePreset(id: UUID(), bitrate: 1_000_000),
    ]
}

private func updateQuickButton(database: Database, button: SettingsQuickButton) {
    let existingButton = database.display.buttons.first(where: { $0.type == button.type })
    if let existingButton {
        existingButton.name = button.name
        existingButton.imageOn = button.imageOn
        existingButton.imageOff = button.imageOff
    } else {
        database.display.buttons.append(button)
    }
}

private func quickButtonPageOne() -> Int {
    1
}

private func quickButtonPageTwo() -> Int {
    if #available(iOS 17, *) {
        2
    } else {
        1
    }
}

private func quickButtonPageThree() -> Int {
    if #available(iOS 17, *) {
        3
    } else {
        1
    }
}

private func addMissingQuickButtonsPageOne(database: Database) {
    let page = quickButtonPageOne()
    var button = SettingsQuickButton(type: .torch,
                                     imageOn: "flashlight.on.fill",
                                     imageOff: "flashlight.off.fill",
                                     page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .mute,
                                 imageOn: "mic.slash",
                                 imageOff: "mic",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .live,
                                 imageOn: "dot.radiowaves.left.and.right",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .mic,
                                 imageOn: "music.mic",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .record,
                                 imageOn: "record.circle.fill",
                                 imageOff: "record.circle",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .snapshot,
                                 imageOn: "camera.aperture",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .widgets,
                                 imageOn: "photo.on.rectangle.fill",
                                 imageOff: "photo.on.rectangle",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .widgetControls,
                                 imageOn: "slider.horizontal.3",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .sceneEditor,
                                 imageOn: "rectangle.3.group.fill",
                                 imageOff: "rectangle.3.group",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .localOverlays,
                                 imageOn: "square.stack.3d.up.slash.fill",
                                 imageOff: "square.stack.3d.up.slash",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .blackScreen,
                                 imageOn: "sunset.fill",
                                 imageOff: "sunset",
                                 page: page)
    updateQuickButton(database: database, button: button)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .chat,
                                 imageOn: "message.fill",
                                 imageOff: "message",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .bitrate,
                                 imageOn: "speedometer",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .browser,
                                 imageOn: "globe",
                                 page: page)
    updateQuickButton(database: database, button: button)
}

private func addMissingQuickButtonsPageTwo(database: Database) {
    let page = quickButtonPageTwo()
    var button = SettingsQuickButton(type: .draw,
                                     imageOn: "pencil.line",
                                     page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .poll,
                                 imageOn: "chart.bar.xaxis",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .reactions,
                                 imageOn: "face.smiling",
                                 imageOff: "face.smiling.inverse",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .pixellate,
                                 imageOn: "squareshape.split.2x2",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .pinch,
                                 imageOn: "hand.pinch.fill",
                                 imageOff: "hand.pinch",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .whirlpool,
                                 imageOn: "tornado",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .blurFaces,
                                 imageOn: "face.dashed",
                                 imageOff: "face.dashed",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .privacy,
                                 imageOn: "circle.rectangle.dashed",
                                 imageOff: "circle.rectangle.dashed",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .blurText,
                                 imageOn: "text.redaction",
                                 imageOff: "text.redaction",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .movie,
                                 imageOn: "film.fill",
                                 imageOff: "film",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .fourThree,
                                 imageOn: "square.fill",
                                 imageOff: "square",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .crt,
                                 imageOn: "tv",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .grayScale,
                                 imageOn: "moon.fill",
                                 imageOff: "moon",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .sepia,
                                 imageOn: "moonphase.waxing.crescent.inverse",
                                 imageOff: "moonphase.waning.crescent",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .triple,
                                 imageOn: "person.3.fill",
                                 imageOff: "person.3",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .twin,
                                 imageOn: "person.2.fill",
                                 imageOff: "person.2",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .cameraMan,
                                 imageOn: "video.fill",
                                 imageOff: "video",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .beauty,
                                 imageOn: "wand.and.stars",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .moblinInMouth,
                                 imageOn: "mouth",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .luts,
                                 imageOn: "camera.filters",
                                 page: page)
    updateQuickButton(database: database, button: button)
}

private func addMissingQuickButtonsPageThree(database: Database) {
    let page = quickButtonPageThree()
    var button = SettingsQuickButton(type: .obs,
                                     imageOn: "xserve",
                                     page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .remote,
                                 imageOn: "appletvremote.gen1.fill",
                                 imageOff: "appletvremote.gen1",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .replay,
                                 imageOn: "play.fill",
                                 imageOff: "play",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .instantReplay,
                                 imageOn: "memories",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .djiDevices,
                                 imageOn: "appletvremote.gen1.fill",
                                 imageOff: "appletvremote.gen1",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .goPro,
                                 imageOn: "appletvremote.gen1.fill",
                                 imageOff: "appletvremote.gen1",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .interactiveChat,
                                 imageOn: "arrow.up.message.fill",
                                 imageOff: "arrow.up.message",
                                 isOn: true,
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .autoSceneSwitcher,
                                 imageOn: "autostartstop",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .lockScreen,
                                 imageOn: "lock.fill",
                                 imageOff: "lock",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .image,
                                 imageOn: "camera.fill",
                                 imageOff: "camera",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .cameraPreview,
                                 imageOn: "camera.rotate.fill",
                                 imageOff: "camera.rotate",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .stream,
                                 imageOn: "arrow.left.arrow.right",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .grid,
                                 imageOn: "grid",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .cameraLevel,
                                 imageOn: "level.fill",
                                 imageOff: "level",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .workout,
                                 imageOn: "figure.run",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .skipCurrentTts,
                                 imageOn: "waveform.slash",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .pauseTts,
                                 imageOn: "waveform.badge.xmark",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .moderation,
                                 imageOn: "shield",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .predefinedMessages,
                                 imageOn: "list.bullet",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .streamMarker,
                                 imageOn: "bookmark.fill",
                                 imageOff: "bookmark",
                                 page: page)
    updateQuickButton(database: database, button: button)
    if #available(iOS 26, *) {
        button = SettingsQuickButton(type: .navigation,
                                     imageOn: "arrow.trianglehead.turn.up.right.circle",
                                     page: page)
        updateQuickButton(database: database, button: button)
    }
    button = SettingsQuickButton(type: .reloadBrowserWidgets,
                                 imageOn: "arrow.clockwise",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .portrait,
                                 imageOn: "rectangle.portrait.rotate",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .connectionPriorities,
                                 imageOn: "phone.connection.fill",
                                 imageOff: "phone.connection",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .videoPreview,
                                 imageOn: "person.2.crop.square.stack",
                                 imageOff: "person.2.crop.square.stack",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .interactiveBrowserWidgets,
                                 imageOn: "hand.tap.fill",
                                 imageOff: "hand.tap",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .macros,
                                 imageOn: "increase.indent",
                                 imageOff: "increase.indent",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .gimbalTracking,
                                 imageOn: "iphone.dock.motorized.viewfinder",
                                 imageOff: "iphone.dock.motorized.viewfinder",
                                 isOn: true,
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .previewStream,
                                 imageOn: "video.circle.fill",
                                 imageOff: "video.circle",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .photoShoot,
                                 imageOn: "person.crop.square.badge.camera.fill",
                                 imageOff: "person.crop.square.badge.camera",
                                 page: page)
    updateQuickButton(database: database, button: button)
    button = SettingsQuickButton(type: .soundBoard,
                                 imageOn: "speaker.wave.2.bubble",
                                 page: page)
    updateQuickButton(database: database, button: button)
}

@MainActor
private func addMissingQuickButtons(database: Database) {
    addMissingQuickButtonsPageOne(database: database)
    addMissingQuickButtonsPageTwo(database: database)
    addMissingQuickButtonsPageThree(database: database)
    database.display.buttons = database.display.buttons.filter { button in
        if button.type == .unknown {
            return false
        }
        if button.type == .workout, !isPhone() {
            return false
        }
        if button.type == .portrait, isMac() {
            return false
        }
        return true
    }
}

private func addMissingDeepLinkQuickButtons(database: Database) {
    let quickButtons = database.deepLinkCreator.quickButtons
    for quickButton in database.display.buttons {
        let button = DeepLinkCreatorQuickButton()
        let buttonExists = quickButtons.buttons.contains(where: { quickButton.type == $0.type })
        if !buttonExists {
            button.type = quickButton.type
            button.page = quickButton.page
            quickButtons.buttons.append(button)
        }
    }
    quickButtons.buttons = quickButtons.buttons.filter { $0.type != .unknown }
}

private func addMissingBundledLuts(database: Database) {
    var bundledLuts: [SettingsColorLut] = []
    for lut in allBundledLuts {
        if let existingLut = database.camera.color.bundledLuts.first(where: { $0.name == lut.name }) {
            bundledLuts.append(existingLut)
        } else {
            bundledLuts.append(lut)
        }
    }
    database.camera.color.bundledLuts = bundledLuts
}

private func addMissingGoPro(database: Database) {
    let goPro = database.goPro
    if goPro.launchLiveStream.isEmpty {
        goPro.launchLiveStream = [.init()]
        goPro.selectedLaunchLiveStream = goPro.launchLiveStream.first?.id
    }
}

private func updateBundledAlertsMediaGallery(database: Database) {
    var bundledImages: [SettingsAlertsMediaGalleryItem] = []
    for image in allBundledAlertsMediaGalleryImages {
        if let existingImage = database.alertsMediaGallery.bundledImages
            .first(where: { $0.name == image.name })
        {
            bundledImages.append(existingImage)
        } else {
            bundledImages.append(image)
        }
    }
    database.alertsMediaGallery.bundledImages = bundledImages
    if let silence = database.alertsMediaGallery.bundledSounds.first(where: { $0.name == "Silence" }) {
        for widget in database.widgets {
            for alert in remoteControlAllAlerts(widget.alerts) where alert.soundId == silence.id {
                alert.soundId = nil
            }
            if widget.pomodoroTimer.focusToBreakSoundId == silence.id {
                widget.pomodoroTimer.focusToBreakSoundId = nil
            }
            if widget.pomodoroTimer.breakToFocusSoundId == silence.id {
                widget.pomodoroTimer.breakToFocusSoundId = nil
            }
        }
    }
    var bundledSounds: [SettingsAlertsMediaGalleryItem] = []
    for sound in allBundledAlertsMediaGallerySounds {
        if let existingSound = database.alertsMediaGallery.bundledSounds
            .first(where: { $0.name == sound.name })
        {
            bundledSounds.append(existingSound)
        } else {
            bundledSounds.append(sound)
        }
    }
    database.alertsMediaGallery.bundledSounds = bundledSounds
}

private func addScenesToGameController(database: Database) {
    var button = database.gameControllers.controllers[0].buttons[0]
    button.function = .scene
    button.functionData.sceneId = database.scenes[0].id
    if database.scenes.count > 1 {
        button = database.gameControllers.controllers[0].buttons[1]
        button.function = .scene
        button.functionData.sceneId = database.scenes[1].id
    }
}

func getDefaultMic() -> SettingsMic {
    if isMac() {
        return .bottom
    }
    let session = AVAudioSession.sharedInstance()
    for inputPort in session.availableInputs ?? [] {
        if inputPort.portType != .builtInMic {
            continue
        }
        if let dataSources = inputPort.dataSources, !dataSources.isEmpty {
            for dataSource in dataSources {
                if dataSource.orientation == .bottom {
                    return .bottom
                } else if dataSource.orientation == .top {
                    return .top
                }
            }
        }
    }
    return .bottom
}

@MainActor
private func createDefault() -> Database {
    let database = Database()
    addDefaultScenes(database: database)
    addDefaultZoomPresets(database: database)
    addDefaultBitratePresets(database: database)
    addMissingQuickButtons(database: database)
    addMissingDeepLinkQuickButtons(database: database)
    addScenesToGameController(database: database)
    addMissingBundledLuts(database: database)
    return database
}

private let settingsJsonName = "settings.json"
private let exportDirectories = [
    mediaPlayerStorageDirectory,
    pngTuberStorageDirectory,
    imagesStorageDirectory,
    alertsStorageDirectory,
    vTuberStorageDirectory,
    replayTransitionsStorageDirectory,
    browserStorageDirectory,
]
private let exportFiles = [
    stealthModeImagePath,
    faceBackgroundImagePath,
    controlBarBackgroundImagePath,
]

private func removeExportFiles() {
    for file in exportFiles {
        file.remove()
    }
}

private func recreateExportDirectories() {
    for directory in exportDirectories {
        try? FileManager.default.removeItem(at: URL.documentsDirectory.appending(component: directory))
        _ = createAndGetDirectory(name: directory)
    }
    _ = createAlertVideosDirectory()
}

private func extractArchive(url: URL) throws -> [UInt8]? {
    try ZipArchiveReader.withFile(url.path) { reader in
        let entries = try reader.readDirectory()
        guard let settingsEntry = entries.first(where: { $0.filename.string == settingsJsonName }) else {
            return nil
        }
        removeExportFiles()
        recreateExportDirectories()
        try reader.extract(to: .init(URL.documentsDirectory.path()))
        URL.documentsDirectory.appending(component: settingsJsonName).remove()
        return try reader.readFile(settingsEntry)
    }
}

private let storage = SimpleStringStorage(key: "settings")

@MainActor
final class Settings {
    private var realDatabase = Database()
    var database: Database {
        realDatabase
    }

    func load() {
        do {
            try tryLoadAndMigrate(settings: storage.get())
        } catch {
            logger.info("settings: Failed to load with error \(error). Using default.")
            realDatabase = createDefault()
        }
    }

    private func tryLoadAndMigrate(settings: String) throws {
        realDatabase = try Database.fromString(settings: settings)
        addSensitiveData(database: realDatabase)
        migrateFromOlderVersions()
    }

    func store() {
        for stream in realDatabase.streams {
            stream.storeToKeychain()
        }
        do {
            let database = extractSensitiveData(fromDatabase: realDatabase)
            try storage.set(realDatabase.toString())
            insertSensitiveData(toDatabase: realDatabase, fromDatabase: database)
        } catch {
            logger.info("settings: Failed to store.")
        }
    }

    func reset() {
        removeExportFiles()
        realDatabase = createDefault()
        store()
    }

    func importFromFile(url: URL, onCompleted: @MainActor @escaping (String?) -> Void) {
        DispatchQueue.global().async {
            let settings = Result { try extractArchive(url: url) }
            DispatchQueue.main.async {
                do {
                    guard let settings = try settings.get() else {
                        onCompleted(String(localized: "Settings file not found in archive"))
                        return
                    }
                    try self.tryLoadAndMigrate(settings: String(bytes: settings, encoding: .utf8) ?? "")
                    self.store()
                    onCompleted(nil)
                } catch {
                    onCompleted(error.localizedDescription)
                }
            }
        }
    }

    func importFromClipboard(settings: String, onCompleted: @escaping (String?) -> Void) {
        removeExportFiles()
        do {
            try tryLoadAndMigrate(settings: settings)
            store()
            onCompleted(nil)
        } catch {
            onCompleted(error.localizedDescription)
        }
    }

    func exportToFile(onCompleted: @MainActor @escaping (URL?) -> Void) {
        store()
        let settingsJson = [UInt8](storage.get().utf8)
        let name = UIDevice.current.name
        DispatchQueue.global().async {
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("\(name)_\(formatFilenameDateAndTime())")
                .appendingPathExtension("moblinSettings")
            try? FileManager.default.removeItem(at: url)
            do {
                try ZipArchiveWriter.withFile(
                    url.path,
                    options: .create,
                    configuration: .init(compression: .noCompression)
                ) { writer in
                    try writer.writeFile(filename: settingsJsonName, contents: settingsJson)
                    for fileUrl in exportFiles where fileUrl.exists() {
                        try writer.writeFile(filename: fileUrl.lastPathComponent, sourceFile: fileUrl.path)
                    }
                    for directory in exportDirectories {
                        guard let enumerator = FileManager.default.enumerator(
                            at: URL.documentsDirectory.appending(component: directory),
                            includingPropertiesForKeys: [.isRegularFileKey],
                            options: [.producesRelativePathURLs]
                        ) else {
                            continue
                        }
                        for case let fileUrl as URL in enumerator
                            where (try? fileUrl.resourceValues(forKeys: [.isRegularFileKey]))?
                            .isRegularFile == true
                        {
                            try writer.writeFile(
                                filename: "\(directory)/\(fileUrl.relativePath)",
                                sourceFile: fileUrl.path
                            )
                        }
                    }
                }
                DispatchQueue.main.async {
                    onCompleted(url)
                }
            } catch {
                DispatchQueue.main.async {
                    onCompleted(nil)
                }
            }
        }
    }

    private func addSensitiveData(database: Database) {
        for stream in database.streams {
            stream.loadFromKeychain()
        }
    }

    private func extractSensitiveData(fromDatabase: Database) -> Database {
        let toDatabase = Database()
        for fromStream in fromDatabase.streams {
            let toStream = SettingsStream(name: "")
            toStream.twitchAccessToken = fromStream.twitchAccessToken
            fromStream.twitchAccessToken = ""
            toStream.kickAccessToken = fromStream.kickAccessToken
            fromStream.kickAccessToken = ""
            toDatabase.streams.append(toStream)
        }
        return toDatabase
    }

    private func insertSensitiveData(toDatabase: Database, fromDatabase: Database) {
        for (index, fromStream) in fromDatabase.streams.enumerated() where index < toDatabase.streams.count {
            toDatabase.streams[index].twitchAccessToken = fromStream.twitchAccessToken
            toDatabase.streams[index].kickAccessToken = fromStream.kickAccessToken
        }
    }

    private func migrateFromOlderVersions() {
        updateBundledAlertsMediaGallery(database: realDatabase)
    }
}
