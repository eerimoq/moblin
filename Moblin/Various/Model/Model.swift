import ActivityKit
import AlertToast
import AVKit
import Collections
import CoreBluetooth
import CoreMotion
import GameController
import HealthKit
import MediaPlayer
import PhotosUI
import StoreKit
import SwiftUI
import TrueTime
import WatchConnectivity
import WebKit

private enum BackgroundRunLevel {
    // Streaming and recording
    case full
    // Moblink and cat printer
    case service(keepChatRunning: Bool, keepBatteryLevelRunning: Bool)
    case off
}

enum ShowingPanel {
    case none
    case settings
    case bitrate
    case mic
    case streamSwitcher
    case luts
    case obs
    case sceneWidgets
    case widgetControls
    case store
    case chat
    case djiDevices
    case sceneSettings
    case goPro
    case connectionPriorities
    case autoSceneSwitcher
    case quickButtonSettings
    case streamingButtonSettings
    case live
    case macros
    case soundBoard
    case reactions

    func buttonsBackgroundColor() -> Color {
        if self == .chat {
            .black
        } else {
            Color(UIColor.secondarySystemBackground)
        }
    }
}

class Browser: Identifiable {
    var id: UUID = .init()
    var name: String
    var browserEffect: BrowserEffect

    init(name: String, browserEffect: BrowserEffect) {
        self.name = name
        self.browserEffect = browserEffect
    }
}

let fallbackStream = SettingsStream(name: "Fallback")
let flameRedMessage = String(localized: "🔥 Flame is red 🔥")
private let flameRedSubMessage = String(localized: "Your device is hot and may overheat.")
let unknownSad = String(localized: "Unknown 😢")
let maxNotLoggedInToastCount = 10

private func randomBuyIconsTitle() -> String {
    [
        String(localized: "👍 Buy Moblin icons if you like the app 👍"),
        String(localized: "🍔 Buy Moblin icons to support the devs 🍔"),
        String(localized: "🙈 Buy Moblin icons to hide this message 🙈"),
        String(localized: "🙏 Buy Moblin icons please =) 🙏"),
    ].randomElement()!
}

func formatWarning(_ message: String) -> String {
    "⚠️ \(message) ⚠️"
}

let noMic = SettingsMicsMic()

struct QuickButtonPair: Identifiable, Equatable {
    static func == (lhs: QuickButtonPair, rhs: QuickButtonPair) -> Bool {
        lhs.id == rhs.id
    }

    var id: UUID
    var first: SettingsQuickButton
    var second: SettingsQuickButton?
}

struct LogEntry: Identifiable {
    var id: Int
    var message: String
}

@MainActor
class DebugOverlayProvider: ObservableObject {
    @Published var debugLines: [String] = []
}

@MainActor
class StreamUptimeProvider: ObservableObject {
    @Published var uptime = noValue
}

@MainActor
class ProgressBar: ObservableObject {
    @Published var progress: Float = 0
    @Published var goal: Float = 1
}

@MainActor
class Banners: ObservableObject {
    @Published var minimized = false
}

class BannerMessage: ObservableObject {
    @Published var text = ""
}

@MainActor
class HypeTrain: ObservableObject {
    @Published var level: Int?
    @Published var progress: ProgressBar?
    let message = BannerMessage()
    var expiresAt: Date?
}

enum RaidState {
    case idle
    case ongoing
    case cancelling
    case completed
}

@MainActor
class Raid: ObservableObject {
    @Published var state: RaidState = .idle
    @Published var channelImage: String = ""
    @Published var channelLogin: String = ""
    @Published var message: String = ""
    @Published var progress = ProgressBar()
}

enum TwitchPollState {
    case idle
    case ongoing
    case completed
}

struct TwitchPollChoice: Identifiable {
    let id: String
    let title: String
    let votes: Int
}

@MainActor
class TwitchPoll: ObservableObject {
    @Published var state: TwitchPollState = .idle
    @Published var title = ""
    @Published var choices: [TwitchPollChoice] = []
    @Published var totalVotes = 0
    let message = BannerMessage()
    var endsAt: Date?
}

enum TwitchPredictionState {
    case idle
    case ongoing
    case locked
    case completed
}

struct TwitchPredictionOutcome: Identifiable {
    let id: String
    let title: String
    let color: String
    let users: Int
    let channelPoints: Int
    let winner: Bool
}

@MainActor
class TwitchPrediction: ObservableObject {
    @Published var state: TwitchPredictionState = .idle
    @Published var title = ""
    @Published var outcomes: [TwitchPredictionOutcome] = []
    @Published var totalChannelPoints = 0
    let message = BannerMessage()
    var locksAt: Date?
}

@MainActor
class Ingests: ObservableObject {
    var rtmp: RtmpServer?
    var srtla: SrtlaServer?
    var srt: [SrtClient] = []
    var rist: RistServer?
    var rtsp: [RtspClient] = []
    var whip: WhipServer?
    var whep: [WhepClient] = []
    var mobcam: [MobcamIngestClient] = []
    @Published var speedAndTotal = noValue
}

@MainActor
class Bitrate: ObservableObject {
    @Published var speedAndTotal = noValue
    @Published var speedMbpsOneDecimal = noValue
    var bitsPerSecond: Int64?
    @Published var statusColor: Color = .white
    @Published var statusIconColor: Color?
}

@MainActor
class Bonding: ObservableObject {
    @Published var statistics = noValue
    @Published var rtts = noValue
    @Published var pieChartPercentages: [BondingPercentage] = []
    var connections: [BondingConnection] = []
    var statisticsFormatter = BondingStatisticsFormatter()
}

@MainActor
class Show: ObservableObject {
    @Published var cameraPreview = false
    @Published var chatPhone = false
}

@MainActor
class Battery: ObservableObject {
    @Published var level = 0.0
    @Published var state: UIDevice.BatteryState = .full
}

@MainActor
class StatusOther: ObservableObject {
    @Published var ipStatuses: [IPMonitor.Status] = []
    @Published var thermalState = ProcessInfo.processInfo.thermalState
    @Published var digitalClock = noValue

    func isConnectedToIpv4WiFi() -> Bool {
        ipStatuses.first(where: { $0.interfaceType == .wifi && $0.ipType == .ipv4 }) != nil
    }
}

enum PlatformStatus: Equatable {
    case live(viewerCount: Int)
    case unknown
    case offline
}

struct StreamingPlatformStatus: Equatable {
    let platform: Platform
    let status: PlatformStatus
}

struct ChatPlatformStatus: Equatable {
    let platform: Platform
    let connected: Bool
}

@MainActor
class StatusTopLeft: ObservableObject {
    @Published var numberOfViewersIconColor: Color = .white
    @Published var numberOfViewersCompact = noValue
    @Published var streamingPlatformStatuses: [StreamingPlatformStatus] = []
    @Published var chatPlatformStatuses: [ChatPlatformStatus] = []
    @Published var statusEventsText = noValue
    @Published var statusChatText = noValue
    @Published var streamText = noValue
    @Published var statusCameraText = noValue
    @Published var statusObsText = noValue
}

@MainActor
class SystemMonitor: ObservableObject {
    @Published var appCpu = 0
    @Published var cpu = 0
    @Published var ram = 0

    func format() -> String {
        "\(appCpu)%/\(cpu)% \(ram) MB"
    }

    func formatShort() -> String {
        String(cpu)
    }
}

@MainActor
class StatusTopRight: ObservableObject {
    @Published var remoteControlOk = false
    @Published var remoteControlStatus = noValue
    @Published var moblinCloudOk = false
    @Published var moblinCloudStatus = noValue
    @Published var djiDevicesStatus = noValue
    @Published var catPrinterStatus = noValue
    @Published var workoutDeviceStatus = noValue
    @Published var fixedHorizonStatus = noValue
    @Published var adsRemainingTimerStatus = noValue
    @Published var blackSharkCoolerPhoneTemp: Int?
    @Published var blackSharkCoolerExhaustTemp: Int?
    @Published var blackSharkCoolerDeviceState: BlackSharkCoolerDeviceState?
    @Published var gameControllersTotal = noValue
    @Published var djiDeviceStreamingState: DjiDeviceState?
    @Published var catPrinterState: CatPrinterState?
    @Published var workoutDeviceState: WorkoutDeviceState?
    @Published var location = noValue
    @Published var isLowPowerMode = false
}

@MainActor
class Toast: ObservableObject {
    @Published var showingToast = false
    @Published var toast = AlertToast(type: .regular, title: "") {
        didSet {
            showingToast.toggle()
        }
    }

    var onTapped: (() -> Void)?
}

@MainActor
class SceneSelector: ObservableObject {
    @Published var sceneIndex = 0
    var selectedSceneId = UUID()
}

@MainActor
class PhotoShootProvider: ObservableObject {
    let timer = MainTimer()
    let flashTimer = MainTimer()
    @Published var photoTaken = false
    @Published var nextPhotoTime: ContinuousClock.Instant?
    var active = false
}

@MainActor
class StreamOverlay: ObservableObject {
    @Published var showMediaPlayerControls = false
    @Published var isFrontCameraSelected = false
    @Published var showingCamera = false
    @Published var showingPinch = false
    @Published var showingReplay = false
    @Published var showingPixellate = false
    @Published var showingWhirlpool = false
    @Published var showingBeauty = false
    @Published var showingVideoPreview = false
    @Published var isTorchOn = false
}

@MainActor
class Store: ObservableObject {
    @Published var myIcons: [Icon] = []
    @Published var iconsInStore: [Icon] = []
    @Published var iconImage: String = plainIcon.id
    var hasBoughtSomething: Bool = true
}

@MainActor
class DrawOnStream: ObservableObject {
    @Published var lines: [DrawOnStreamLine] = []
    @Published var selectedColor: Color = .pink
    @Published var selectedWidth: CGFloat = 4
}

@MainActor
class StealthMode: ObservableObject {
    var hideButtonsTimer = MainTimer()
    @Published var showButtons = true
    @Published var image: UIImage?
}

@MainActor
class ControlBar: ObservableObject {
    @Published var backgroundImage: UIImage?
    @Published var backgroundImageOpacity: Double = 1.0
}

@MainActor
class QuickButtonChat: ObservableObject {
    @Published var showAllChatMessages = true
    @Published var showFirstTimeChatterMessage = true
    @Published var showNewFollowerMessage = true
}

@MainActor
class ExternalDisplay: ObservableObject {
    @Published var chatEnabled = false
}

@MainActor
class GoProState: ObservableObject {
    @Published var launchLiveStreamSelection: UUID?
    @Published var wifiCredentialsSelection: UUID?
    @Published var rtmpUrlSelection: UUID?
}

@MainActor
class QuickButtons: ObservableObject {
    @Published var pairs: [[QuickButtonPair]] = Array(repeating: [], count: controlBarPages)
    @Published var selectedButtonType: SettingsQuickButtonType?
    @Published var scrollToButtonId: SettingsQuickButtonType?
}

class QuickButtonsFilter: ObservableObject {
    @Published var filtering = false
    @Published var filter = ""
    @Published var pairs: [QuickButtonPair] = []
    var presentingDialog = false
}

@MainActor
class QuickButtonsPages: ObservableObject {
    var page = 1
    @Published var activePage: Int? = 1
}

@MainActor
class Snapshot: ObservableObject {
    @Published var countdown = 0
    @Published var currentJob: SnapshotJob?
}

@MainActor
class PanelState: ObservableObject {
    @Published var searching = false
}

@MainActor
class Orientation: ObservableObject {
    @Published var isPortrait: Bool = false
}

@MainActor
class CameraLevel: ObservableObject {
    private var motion = CMMotionManager()
    @Published var angle: Double?

    func start(portrait: Bool) {
        motion.deviceMotionUpdateInterval = 0.05
        motion.startDeviceMotionUpdates(to: .main) { [weak self] data, _ in
            guard let self, let data else {
                return
            }
            let gravity = data.gravity
            let newAngle = calcCameraAngle(gravity: gravity, portrait: portrait)
            if angle == nil {
                angle = newAngle
            } else if let angle, abs(newAngle - angle) > 0.002 {
                self.angle = newAngle
            }
        }
    }

    func stop() {
        motion.stopDeviceMotionUpdates()
    }
}

private let enterForegroundCountStorage = SimpleIntStorage(key: "enterForegroundCount")

@MainActor
final class Model: NSObject, ObservableObject {
    var enterForegroundCount: Int {
        get {
            enterForegroundCountStorage.get()
        }
        set {
            enterForegroundCountStorage.set(newValue)
        }
    }

    @Published var showingPanel: ShowingPanel = .none
    @Published var panelHidden = false
    @Published var showStealthMode = false
    @Published var lockScreen = false
    @Published var isLive = false
    @Published var isRecording = false
    @Published var isPreviewStreaming = false
    @Published var browsers: [Browser] = []
    @Published var interactiveBrowsers: Bool = false
    @Published var showingGrid = false
    @Published var showingCameraLevel = false
    @Published var showingRemoteControl = false
    @Published var portraitVideoOffsetFromTop = 0.0
    @Published var currentStreamId = UUID()
    @Published var showTwitchAuth = false
    @Published var showVkVideoLiveAuth = false
    @Published var showModerationAuth = false
    @Published var presentingModeration = false
    @Published var presentingPredefinedMessages: Bool = false
    var soundBoardPlayer: AudioPlayer?
    @Published var presentingSceneEditor: Bool = false
    @Published var presentingSettingsImportConfirmation = false
    var pendingSettingsImportAction: (() -> Void)?
    @Published var presentingStreamImportCollisionConfirmation = false
    var pendingStreamImportCollisionAction: ((_ replaceExisting: Bool) -> Void)?
    var pendingStreamImportCollisionTitle: String = ""
    @Published var showDrawOnStream = false
    @Published var showLocalOverlays = true
    @Published var showBrowser = false
    @Published var showNavigation = false
    @Published var webBrowserUrl: String = ""
    @Published var quickButtonSettingsButton: SettingsQuickButton?
    @Published var bluetoothAllowed = false
    @Published var sceneSettingsPanelSceneId = 1
    @Published var cameraControlEnabled = false
    @Published var stream: SettingsStream = fallbackStream
    @Published var layout: SettingsWidgetLayout?
    @Published var workoutType: WatchProtocolWorkoutType?
    @Published var photoShootEnabled: Bool = false

    var streamState = StreamState.disconnected {
        didSet {
            logger.info("stream: State \(oldValue) -> \(streamState)")
        }
    }

    var defaultMic = noMic {
        didSet {
            database.mics.defaultMic = defaultMic.id
        }
    }

    var activeBufferedVideoIds: Set<UUID> = []
    var wiFiAwareSenderTask: Task<Void, any Error>?
    var wiFiAwareReceiverTask: Task<Void, any Error>?
    let youTube = YouTube()
    let webBrowserState = WebBrowserState()
    let cameraLevel = CameraLevel()
    let orientation = Orientation()
    private var isDevicePortrait = false
    let snapshot = Snapshot()
    let quickButtons = QuickButtons()
    let quickButtonsFilter = QuickButtonsFilter()
    let quickButtonsPages = QuickButtonsPages()
    let mic = Mic()
    let goPro = GoProState()
    let obsQuickButton = QuickButtonObs()
    let streamingHistory = StreamingHistory()
    let quickButtonChatState = QuickButtonChat()
    let externalDisplay = ExternalDisplay()
    let tesla = Tesla()
    let debugOverlay = DebugOverlayProvider()
    let showTaps = ShowTaps()
    let stealthMode = StealthMode()
    let controlBar = ControlBar()
    var faceBackgroundImage: CIImage?
    let drawOnStream = DrawOnStream()
    let store = Store()
    let show = Show()
    let streamOverlay = StreamOverlay()
    let tally = Tally()
    let sceneEditor = SceneEditor()
    let sceneSelector = SceneSelector()
    let toast = Toast()
    let macUpdate = MacUpdate()
    let panelState = PanelState()
    let statusOther = StatusOther()
    let statusTopLeft = StatusTopLeft()
    let systemMonitor = SystemMonitor()
    let statusTopRight = StatusTopRight()
    let battery = Battery()
    let remoteControl = RemoteControl()
    let createStreamWizard = CreateStreamWizard()
    let createWidgetWizard = CreateWidgetWizard()
    let createSceneWizard = CreateSceneWizard()
    let zoom = Zoom()
    let camera = CameraState()
    let mediaPlayerPlayer = MediaPlayerPlayer()
    let musicPlaylist = MusicPlaylist()
    nonisolated(unsafe) var media: Media!
    let banners = Banners()
    let hypeTrain = HypeTrain()
    let raid = Raid()
    let twitchPoll = TwitchPoll()
    let twitchPrediction = TwitchPrediction()
    let moblink = Moblink()
    let ingests = Ingests()
    let videoSources = VideoSources()
    let bitrate = Bitrate()
    let bonding = Bonding()
    var currentFps: Int?
    var currentResolution: String?
    var lowLightBoost = false
    private var showBackgroundStreamingDisabledToast = false
    private var manualFocusMotionAttitude: CMAttitude?
    var streaming = false
    private var inServiceBackground = false
    var chatPhoneBackgroundAudioPlayer: AVAudioPlayer?
    #if !targetEnvironment(macCatalyst)
    nonisolated(unsafe) var liveActivity: Activity<LiveActivityAttributes>?
    #endif
    #if targetEnvironment(macCatalyst)
    var macStatusItem: MacStatusItem?
    var macGlobalHotkeys: MacGlobalHotkeys?
    #endif
    var streamStartTime: ContinuousClock.Instant?
    var isRecorderRecording = false
    var currentRecording: Recording?
    var recorderRestartBackoff = RecorderRestartBackoff()
    let recorderRestartTimer = MainTimer()
    let recording = RecordingProvider()
    var streamUptime = StreamUptimeProvider()
    let audio = AudioProvider()
    let audioMixerMeters = AudioMixerMeters()
    var inputGainObservation: NSKeyValueObservation?
    var settings = Settings()
    var twitchChat: TwitchChat?
    var twitchEventSub: TwitchEventSub?
    var kickPusher: KickPusher?
    var kickPlatformStatus: KickPlatformStatus?
    var vkVideoLiveChat: VkVideoLiveChat?
    var vkVideoLivePlatformStatus: VkVideoLivePlatformStatus?
    var youTubeLiveChats: [String: YouTubeLiveChat] = [:]
    var soopChat: SoopChat?
    var soopPlatformStatus: SoopPlatformStatus?
    private var openStreamingPlatformChat: OpenStreamingPlatformChat!
    var youTubeFetchVideoIdStartTime: ContinuousClock.Instant?
    var youTubePlatformStatus: PlatformStatus = .unknown
    var youTubeStreamUpdateTimePollDelta: ContinuousClock.Duration = .seconds(15)
    var youTubeStreamUpdateTime = ContinuousClock.now
    var sceneUpdateThrottled = false
    var throttledSceneUpdatePending = false
    var obsWebSocket: ObsWebSocket?
    var chatPostId = 0
    let chat = ChatProvider()
    let chatActivityFeed = ChatProvider()
    let quickButtonChat = ChatProvider()
    let quickButtonChatAlerts = ChatProvider()
    let externalDisplayChat = ChatProvider()
    let chatWidgetChat = ChatProvider()
    private var externalDisplayWindow: UIWindow?
    var chatBotMessages: Deque<ChatBotMessage> = []
    var watchChatPosts: Deque<WatchProtocolChatMessage> = []
    var nextWatchChatPostId = 1
    var previousBitrateStatusColorSrtDroppedPacketsTotal: Int32 = 0
    var previousBitrateStatusNumberOfFailedEncodings = 0
    let streamPreviewView = PreviewView()
    let externalDisplayStreamPreviewView = PreviewView()
    let cameraPreviewView = CameraPreviewUiView()
    let videoPreview = VideoPreviewProvider()
    var pipController: AVPictureInPictureController?
    var textEffects: [UUID: TextEffect] = [:]
    var imageEffects: [UUID: ImageEffect] = [:]
    var browserEffects: [UUID: BrowserEffect] = [:]
    var lutEffects: [UUID: LutEffect] = [:]
    var mapEffects: [UUID: MapEffect] = [:]
    var qrCodeEffects: [UUID: QrCodeEffect] = [:]
    var alertsEffects: [UUID: AlertsEffect] = [:]
    var videoSourceEffects: [UUID: VideoSourceEffect] = [:]
    var enabledAlertsEffects: [AlertsEffect] = []
    var drawOnStreamEffect = DrawOnStreamEffect()
    var lutEffect = LutEffect()
    var scoreboardEffects: [UUID: ScoreboardEffect] = [:]
    var vTuberEffects: [UUID: VTuberEffect] = [:]
    var pngTuberEffects: [UUID: PngTuberEffect] = [:]
    var snapshotEffects: [UUID: SnapshotEffect] = [:]
    var chatEffects: [UUID: ChatEffect] = [:]
    var chatEmoteComboEffects: [UUID: ChatEmoteComboEffect] = [:]
    var slideshowEffects: [UUID: SlideshowEffect] = [:]
    var wheelOfLuckEffects: [UUID: WheelOfLuckEffect] = [:]
    var bingoCardEffects: [UUID: BingoCardEffect] = [:]
    var pomodoroTimerEffects: [UUID: PomodoroTimerEffect] = [:]
    var pomodoroAudioPlayer: AudioPlayer?
    var enabledSnapshotEffects: [SnapshotEffect] = []
    var enabledChatEffects: [ChatEffect] = []
    var enabledChatEmoteComboEffects: [ChatEmoteComboEffect] = []
    var speechToTextAlertMatchOffset = 0
    var log: Deque<LogEntry> = []
    var remoteControlAssistantLog: Deque<LogEntry> = []
    nonisolated let imageStorage = ImageStorage()
    var replayTransitionsStorage = ReplayTransitionsStorage()
    let logsStorage = LogsStorage()
    let mediaStorage = MediaPlayerStorage()
    let alertMediaStorage = AlertMediaStorage()
    let vTuberStorage = VTuberStorage()
    let pngTuberStorage = PngTuberStorage()
    let browserStorage = BrowserStorage()
    let reconnectTimer = MainTimer()
    let haptics = Haptics()
    var logId = 1
    private var serversSpeed: Int64 = 0
    var adsEndDate: Date?
    var heartRates: [String: Int?] = [:]
    var runningMetrics: [String: WorkoutDeviceRunningMetrics] = [:]
    var workoutActiveEnergyBurned: Int?
    var workoutDistance: Int?
    var workoutPower: Int?
    var workoutStepCount: Int?
    private var pollVotes: [Int] = [0, 0, 0]
    var pollEnabled = false
    var mediaPlayers: [UUID: MediaPlayer] = [:]
    var previousSrtDroppedPacketsTotal: Int32 = 0
    var streamBecameBrokenTime: ContinuousClock.Instant?
    var cameraPosition: AVCaptureDevice.Position?
    private let motionManager = CMMotionManager()
    var gForceManager: GForceManager?
    var database: Database {
        settings.database
    }

    var speechToText: SpeechToText?
    let twitchAuth = TwitchAuth()
    var twitchAuthOnComplete: ((_ accessToken: String) -> Void)?
    let doinkAuth = DoinkAuth()
    var kickAuthOnComplete: ((_ accessToken: String) -> Void)?
    let vkVideoLiveAuth = VkVideoLiveAuth()
    var vkVideoLiveAuthOnComplete: ((_ accessToken: String) -> Void)?
    var twitchPlatformStatus: PlatformStatus = .unknown
    let twitchSearchCategoriesTimer = MainTimer()
    let twitchSearchChannelsTimer = MainTimer()
    let kickSearchCategoriesTimer = MainTimer()
    let kickSearchChannelsTimer = MainTimer()
    let vkVideoLiveSearchCategoriesTimer = MainTimer()
    var drawOnStreamSize: CGSize = .zero
    var webBrowser: WKWebView?
    let webBrowserController = WebBrowserController()
    var lowFpsImageFps: UInt64 = 1
    let chatTextToSpeech = ChatTextToSpeech()
    private var lastAttachCompletedTime: ContinuousClock.Instant?
    private var relaxedBitrateStartTime: ContinuousClock.Instant?
    var relaxedBitrate = false
    var remoteControlAssistantStreamerState = RemoteControlState()
    var remoteControlSentState = RemoteControlState()
    var remoteControlStreamer: RemoteControlStreamer?
    var remoteControlHandledRequestIds: [String] = []
    var remoteControlAssistant: RemoteControlAssistant?
    var remoteControlRelay: RemoteControlRelay?
    var remoteControlWeb: RemoteControlWeb?
    var moblinCloud: MoblinCloud?
    let moblinCloudAuth = MoblinCloudAuth()
    let moblinCloudTipEffects = MoblinCloudTipEffects()
    let moblinCloudMediaShare = MoblinCloudMediaShare()
    let moblinCloudPlaces = MoblinCloudPlaces()
    var isRemoteControlAssistantRequestingPreview = false
    var isRemoteControlAssistantRequestingStatus = false
    var isRemoteControlAssistantRequestingStats = false
    var isRemoteControlWebRequestingPreview = false
    var remoteControlAssistantRequestingStatsFilter = RemoteControlStartStatsFilter()
    var remoteControlAssistantPreviewUsers: Set<RemoteControlAssistantPreviewUser> = .init()
    var remoteControlAssistantStatusRequested: Bool = false
    var remoteControlStreamerLatestReceivedChatMessageId = -1
    var useRemoteControlForChatAndEvents = false
    var currentWiFiSsid: String?
    var currentDjiDeviceSettings: SettingsDjiDevice?
    var djiDevices: [UUID: DjiDevice] = [:]
    var goProDevices: [UUID: GoProDevice] = [:]
    let autoSceneSwitcher = AutoSceneSwitcherProvider()
    var currentCatPrinterSettings: SettingsCatPrinter?
    var catPrinters: [UUID: CatPrinter] = [:]
    var cyclingPower = 0
    var cyclingCadence = 0
    var latestCyclingPower: CyclingSampleInfo?
    var latestCyclingCadence: CyclingSampleInfo?
    var cyclingSpeed = 0.0
    var latestSubscriber = ""
    var latestFollower = ""
    private let periodicTimer20ms = MainTimer()
    private let periodicTimer200ms = MainTimer()
    private let periodicTimer1s = MainTimer()
    private let periodicTimer3s = MainTimer()
    private let periodicTimer5s = MainTimer()
    private let periodicTimer10s = MainTimer()
    private let periodicTimerBatteryLevel = MainTimer()
    var currentWorkoutDeviceSettings: SettingsWorkoutDevice?
    var workoutDevices: [UUID: WorkoutDevice] = [:]
    var blackSharkCoolerDevices: [UUID: BlackSharkCoolerDevice] = [:]
    var cameraDevice: AVCaptureDevice?
    var cameraZoomLevelToXScale: Float = 1.0
    var cameraZoomXMinimum: Float = 1.0
    var cameraZoomXMaximum: Float = 1.0
    var latestDebugLines: [String] = []
    var latestDebugActions: [String] = []
    var streamingHistoryStream: StreamingHistoryStream?
    var recordingsStorage = RecordingsStorage()
    var recordingThumbnailsCache: [String: Data] = [:]
    var latestLowBitrateTime = ContinuousClock.now
    // periphery:ignore
    private var bluetoothCentralManger: CBCentralManager?
    var sceneSettingsPanelScene = SettingsScene(name: "")
    var snapshotJobs: Deque<SnapshotJob> = []
    var discordSnapshotUploads: Deque<DiscordSnapshotUpload> = []
    var isUploadingSnapshotToDiscord = false
    var gameControllers: [GCController?] = []
    var moveToGimbalPresetQueue: Deque<UUID> = []
    var moveToGimbalPresetQueueRunning = false
    var gimbalPresetLongPressTimers: [String: MainTimer] = [:]
    var latestKnownLocation: CLLocation?
    var slopePercent = 0.0
    var previousSlopeAltitude: Double? = 0.0
    var previousSlopeDistance = 0.0
    var altitudeReference: Double?
    var averageSpeed = 0.0
    var averageSpeedStartTime: ContinuousClock.Instant = .now
    var averageSpeedStartDistance = 0.0
    let replaysStorage = ReplaysStorage()
    var replaySettings: ReplaySettings?
    var replayFrameExtractor: ReplayFrameExtractor?
    var replayVideo: ReplayBufferFile?
    var replayBuffer = ReplayBuffer()
    let replay = ReplayProvider()
    let sampleBufferReceiver = SampleBufferReceiver()
    let faxReceiver = FaxReceiver()
    var twitchStreamUpdateTime = ContinuousClock.now
    var externalDisplayPreview = false
    var remoteSceneSettings: RemoteControlRemoteSceneSettings?
    var remoteSceneScenes: [SettingsScene] = []
    var remoteSceneWidgets: [SettingsWidget] = []
    var remoteSceneData = RemoteControlRemoteSceneData(textStats: nil, location: nil)
    var remoteSceneSettingsUpdateRequested = false
    var pendingSceneUpdate: PendingSceneUpdate?
    var remoteSceneSettingsUpdating = false
    var builtinCameraIds: [String: UUID] = [:]
    var isAppActive = true
    var initialVolume: Float?
    var latestVolumeChangeSequenceNumber: Int?
    let volumeView = MPVolumeView(frame: .zero)
    var latestSetVolumeTime = ContinuousClock.now
    var isBluetoothAudioOutput = false
    private var appStoreUpdateListenerTask: Task<Void, any Error>?
    var products: [String: Product] = [:]
    var streamTotalBytes: UInt64 = 0
    var fileLog = createFileLog()
    private var ipMonitor = IPMonitor()
    var faceEffect = FaceEffect()
    var movieEffect = MovieEffect()
    var whirlpoolEffect = WhirlpoolEffect(angle: .pi / 2)
    var pinchEffect = PinchEffect(scale: 0.5)
    var fourThreeEffect = FourThreeEffect()
    var crtEffect = CrtEffect()
    var grayScaleEffect = GrayScaleEffect()
    var sepiaEffect = SepiaEffect()
    var tripleEffect = TripleEffect()
    var twinEffect = TwinEffect()
    var pixellateEffect = PixellateEffect(strength: 0.0)
    var cameraManEffect = CameraManEffect(moveVertically: false, speed: 1, alwaysMove: false)
    var pollEffect: PollEffect?
    var fixedHorizonEffect = FixedHorizonEffect()
    let reactionEffect = ReactionEffect()
    var beautyEffect = BeautyEffect(fps: 30)
    var replayEffect: ReplayEffect?
    var locationManager = Location()
    var realtimeIrl: RealtimeIrl?
    var supportsAppleLog: Bool = false
    var supportsAppleLog2: Bool = false
    var supportsHlg: Bool = false
    let weatherManager = WeatherManager()
    let geographyManager = GeographyManager()
    var onDocumentPickerUrl: ((URL) -> Void)?
    var healthStore = HKHealthStore()
    private let resourceUsage = ResourceUsage()
    var speechToTextLatestPosition: Int?
    var speechToTextLatestText: String?
    var speechToTextTextAligners: [String?: TextAligner] = [:]
    var httpProxyServer: HttpProxyServer?
    var httpProxyPort: Network.NWEndpoint.Port?
    let streamDeck = StreamDeck()
    let photoShoot = PhotoShootProvider()

    weak var processor: Processor? {
        didSet {
            oldValue?.setDrawable(drawable: nil)
        }
    }

    override init() {
        super.init()
        settings.load()
        streamingHistory.load()
        replaysStorage.load()
        setCurrentStream()
        updateIsPortrait()
        AppDelegate.orientationLock = orientationLock()
    }

    private func isPortraitUi() -> Bool {
        stream.portrait || database.display.portrait || isChatPhone()
    }

    func updateIsPortrait() {
        orientation.isPortrait = isPortraitUi() || (database.display.autoRotateToPortrait && isDevicePortrait)
    }

    private func orientationLock() -> UIInterfaceOrientationMask {
        if isPortraitUi() {
            .portrait
        } else if database.display.autoRotateToPortrait {
            .allButUpsideDown
        } else {
            .landscape
        }
    }

    func isLandscapeStreamAndPortraitUi() -> Bool {
        !stream.portrait && database.display.portrait
    }

    var enabledScenes: [SettingsScene] {
        database.scenes.filter(\.enabled)
    }

    func setAdaptiveBitrateSrtAlgorithm(stream: SettingsStream) {
        media.srtSetAdaptiveBitrateAlgorithm(
            targetBitrate: stream.bitrate,
            adaptiveBitrateAlgorithm: stream.srt.adaptiveBitrate.algorithm
        )
    }

    func updateAdaptiveBitrateSrt(srt: SettingsStreamSrt) {
        switch srt.adaptiveBitrate.algorithm {
        case .fastIrl:
            var settings = adaptiveBitrateFastSettings
            settings.packetsInFlight = Int64(srt.adaptiveBitrate.fastIrlSettings.packetsInFlight)
            settings
                .minimumBitrate = Int64(srt.adaptiveBitrate.fastIrlSettings.minimumBitrate * 1000)
            media.setAdaptiveBitrateSettings(settings: settings)
        case .slowIrl:
            media.setAdaptiveBitrateSettings(settings: adaptiveBitrateSlowSettings)
        case .customIrl:
            let customSettings = srt.adaptiveBitrate.customSettings
            media.setAdaptiveBitrateSettings(settings: AdaptiveBitrateSettings(
                packetsInFlight: Int64(customSettings.packetsInFlight),
                rttDiffHighFactor: Double(customSettings.rttDiffHighDecreaseFactor),
                rttDiffHighAllowedSpike: Double(customSettings.rttDiffHighAllowedSpike),
                rttDiffHighMinDecrease: Int64(customSettings.rttDiffHighMinimumDecrease * 1000),
                pifDiffIncreaseFactor: Int64(customSettings.pifDiffIncreaseFactor * 1000),
                minimumBitrate: Int64(customSettings.minimumBitrate * 1000)
            ))
        case .belabox:
            var settings = adaptiveBitrateBelaboxSettings
            settings
                .minimumBitrate = Int64(srt.adaptiveBitrate.belaboxSettings.minimumBitrate * 1000)
            media.setAdaptiveBitrateSettings(settings: settings)
        }
    }

    func updateAdaptiveBitrateRtmpIfEnabled() {
        var settings = adaptiveBitrateFastSettings
        settings.rttDiffHighAllowedSpike = 500
        media.setAdaptiveBitrateSettings(settings: settings)
    }

    func updateAdaptiveBitrateRistIfEnabled() {
        let settings = adaptiveBitrateRistFastSettings
        media.setAdaptiveBitrateSettings(settings: settings)
    }

    func toggleVerboseStatuses() {
        database.verboseStatuses.toggle()
    }

    private func isShowingPanelQuickButton(type: SettingsQuickButtonType) -> Bool {
        [
            .widgets,
            .widgetControls,
            .luts,
            .chat,
            .mic,
            .bitrate,
            .stream,
            .obs,
            .djiDevices,
            .goPro,
            .connectionPriorities,
            .autoSceneSwitcher,
            .live,
            .macros,
            .soundBoard,
            .reactions,
        ].contains(type)
    }

    func toggleShowingPanel(type: SettingsQuickButtonType?, panel: ShowingPanel) {
        if showingPanel == .quickButtonSettings {
            quickButtons.selectedButtonType = nil
        }
        if showingPanel == panel {
            showingPanel = .none
        } else {
            showingPanel = panel
        }
        panelHidden = false
        for pageButtonPairs in quickButtons.pairs {
            for pair in pageButtonPairs {
                if isShowingPanelQuickButton(type: pair.first.type) {
                    setQuickButton(type: pair.first.type, isOn: false)
                }
                if let second = pair.second, isShowingPanelQuickButton(type: second.type) {
                    setQuickButton(type: second.type, isOn: false)
                }
            }
        }
        if let type {
            setQuickButton(type: type, isOn: showingPanel == panel)
        }
    }

    func setInteractiveBrowserWidgets(on: Bool) {
        interactiveBrowsers = on
        setQuickButton(type: .interactiveBrowserWidgets, isOn: on)
    }

    func setNativeLowLightBoost() {
        nativeLowLightBoost = database.debug.nativeLowLightBoost
    }

    func setExternalCameraVideoRange() {
        externalCameraVideoRange = database.debug.externalCameraVideoRange
    }

    func setPhotosImageQuality() {
        photosImageQuality = database.debug.photosImageQuality
    }

    func setHighQualityDownsampling() {
        highQualityDownsampling = database.graphicsHighQualityDownsampling
    }

    func makeToast(
        title: String,
        subTitle: String? = nil,
        vibrate: Bool = false,
        onTapped: (() -> Void)? = nil
    ) {
        toast.toast = AlertToast(type: .regular,
                                 title: title,
                                 subTitle: subTitle,
                                 style: .style(subTitleFont: .body))
        toast.onTapped = onTapped
        showToast()
        logger.debug("toast: Info: \(title): \(subTitle ?? "-")")
        if vibrate {
            UIDevice.vibrate()
        }
    }

    func makeWarningToast(title: String, subTitle: String? = nil, vibrate: Bool = false) {
        toast.toast = AlertToast(type: .regular,
                                 title: formatWarning(title),
                                 subTitle: subTitle,
                                 style: .style(subTitleFont: .body))
        showToast()
        logger.debug("toast: Warning: \(title): \(subTitle ?? "-")")
        if vibrate {
            UIDevice.vibrate()
        }
    }

    func makeErrorToast(title: String, font: Font? = nil, subTitle: String? = nil, vibrate: Bool = false) {
        toast.toast = AlertToast(
            type: .regular,
            title: title,
            subTitle: subTitle,
            style: .style(titleColor: .red, titleFont: font, subTitleFont: .body)
        )
        showToast()
        logger.debug("toast: Error: \(title): \(subTitle ?? "-")")
        if vibrate {
            UIDevice.vibrate()
        }
    }

    nonisolated func makeErrorToastMain(title: String,
                                        font: Font? = nil,
                                        subTitle: String? = nil,
                                        vibrate: Bool = false)
    {
        DispatchQueue.main.async {
            self.makeErrorToast(title: title, font: font, subTitle: subTitle, vibrate: vibrate)
        }
    }

    private func showToast() {
        toast.showingToast = false
        DispatchQueue.main.async {
            self.toast.showingToast = true
        }
    }

    private func makeBuyIconsToastIfNeeded() -> Bool {
        if store.hasBoughtSomething {
            return false
        }
        if enterForegroundCount < 100 {
            return false
        }
        if enterForegroundCount < 500, (enterForegroundCount % 10) != 0 {
            return false
        }
        makeToast(title: randomBuyIconsTitle(),
                  subTitle: String(localized: "Tap here to open the store."))
        {
            self.toggleShowingPanel(type: nil, panel: .none)
            self.toggleShowingPanel(type: nil, panel: .store)
        }
        return true
    }

    func makePortErrorToast(port: String) {
        makeErrorToast(title: String(localized: "Invalid port \(port.trim())"))
    }

    private func makeQuickButtonPairs(buttons: [SettingsQuickButton]) -> [QuickButtonPair] {
        var pairs: [QuickButtonPair] = []
        for index in stride(from: 0, to: buttons.count, by: 2) {
            if buttons.count - index > 1 {
                pairs.append(QuickButtonPair(
                    id: UUID(),
                    first: buttons[index + 1],
                    second: buttons[index]
                ))
            } else {
                pairs.append(QuickButtonPair(id: UUID(), first: buttons[index]))
            }
        }
        return pairs
    }

    private func enabledQuickButtons(page: Int) -> [SettingsQuickButton] {
        database.display.buttons.filter { button in
            button.enabled && button.page == page && isQuickButtonAllowed(type: button.type)
        }
    }

    func updateQuickButtonPairs() {
        for page in 0 ..< controlBarPages {
            quickButtons.pairs[page] = makeQuickButtonPairs(buttons: enabledQuickButtons(page: page + 1))
        }
        updateFilteredQuickButtonPairs()
    }

    func getQuickButtonPairs(page: Int) -> [QuickButtonPair] {
        guard page > 0, page <= quickButtons.pairs.count else {
            return []
        }
        return quickButtons.pairs[page - 1]
    }

    func updateFilteredQuickButtonPairs() {
        let buttons = (1 ... controlBarPages).flatMap { page in
            enabledQuickButtons(page: page).filter { button in
                quickButtonNameMatchesFilter(name: button.name, filter: quickButtonsFilter.filter)
            }
        }
        quickButtonsFilter.pairs = makeQuickButtonPairs(buttons: buttons)
    }

    func setAllowHapticsAndSystemSoundsDuringRecording() {
        let allow = database.display.vibrate || haptics.isActive
        try? AVAudioSession.sharedInstance().setAllowHapticsAndSystemSoundsDuringRecording(allow)
    }

    private func removeUnusedKeychainItems() {
        let streamIds = database.streams.map(\.id)
        removeUnusedTwitchAccessTokensInKeychain(usedStreamIds: streamIds)
        removeUnusedKickAccessTokensInKeychain(usedStreamIds: streamIds)
        removeUnusedDoinkAccessTokensInKeychain(usedStreamIds: streamIds)
        removeUnusedVkVideoLiveAccessTokensInKeychain(usedStreamIds: streamIds)
        removeUnusedYouTubeAuthStatesInKeychain(usedStreamIds: streamIds)
    }

    func setup() {
        battery.level = Double(UIDevice.current.batteryLevel)
        bluetoothCentralManger = CBCentralManager(delegate: self, queue: .main)
        deleteTrash()
        removeUnusedKeychainItems()
        media = Media(delegate: self)
        setupAppIntents()
        faxReceiver.delegate = self
        haptics.delegate = self
        fixAlertMediasNoUpdate()
        setNativeLowLightBoost()
        setExternalCameraVideoRange()
        setPhotosImageQuality()
        setHighQualityDownsampling()
        setExternalDisplayContent()
        portraitVideoOffsetFromTop = database.display.portraitVideoOffsetFromTop
        loadTextWidgetStopwatches()
        quickButtonChatState.showFirstTimeChatterMessage = database.chat.showFirstTimeChatterMessage
        quickButtonChatState.showNewFollowerMessage = database.chat.showNewFollowerMessage
        autoSceneSwitcher.currentSwitcherId = database.autoSceneSwitchers.switcherId
        supportsAppleLog = hasAppleLog()
        supportsAppleLog2 = hasAppleLog2()
        supportsHlg = hasHlg()
        chat.interactiveChat = getQuickButton(type: .interactiveChat)?.isOn ?? false
        chatActivityFeed.interactiveChat = chat.interactiveChat
        interactiveBrowsers = getQuickButton(type: .interactiveBrowserWidgets)?.isOn ?? false
        _ = updateShowCameraPreview()
        show.chatPhone = isChatPhone()
        showChatLabelsForAWhile()
        updateScreenAutoOff()
        setDisplayPortrait(portrait: database.display.portrait)
        setBitrateDropFix()
        removeSdWebImageCache()
        UIDevice.current.isBatteryMonitoringEnabled = true
        setupLogging()
        updateVideoSources()
        updateBatteryLevel()
        setupInputGainObserver()
        setupAudioSession()
        if let cameraDevice = preferredCamera(position: .back) {
            (cameraZoomXMinimum, cameraZoomXMaximum) = cameraDevice
                .getUIZoomRange(hasUltraWideCamera: hasUltraWideBackCamera)
            if let preset = zoom.backZoomPresets.first {
                zoom.backPresetId = preset.id
                zoom.backX = preset.x
            } else {
                zoom.backX = cameraZoomXMinimum
            }
            zoom.level.x = zoom.backX
        }
        updateFrontZoomPresets()
        updateBackZoomPresets()
        zoom.frontPresetId = database.camera.zoom.front[0].id
        streamPreviewView.videoGravity = .resizeAspect
        externalDisplayStreamPreviewView.videoGravity = .resizeAspect
        cameraPreviewView.backgroundColor = .black
        updateDigitalClock(now: Date())
        twitchChat = TwitchChat(delegate: self)
        setupSampleBufferReceiver()
        reloadStream()
        resetSelectedScene()
        DispatchQueue.main.async {
            self.setupAudio()
        }
        startPeriodicTimers()
        setupThermalState()
        setupMacStatusItem()
        setupMacGlobalHotkeys()
        setupMacUpdate()
        removeUnusedImages()
        removeUnusedAlertMedias()
        removeUnusedVTubers()
        removeUnusedPngTubers()
        removeUnusedBrowserFiles()
        addObserver(UIDevice.orientationDidChangeNotification, #selector(handleOrientationDidChange))
        store.iconImage = database.iconImage
        Task {
            appStoreUpdateListenerTask = listenForAppStoreTransactions()
            await getProductsFromAppStore()
            await updateProductFromAppStore()
            updateIconImageFromDatabase()
        }
        addObserver(Notification.Name("SystemVolumeDidChange"), #selector(handleSystemVolumeDidChange))
        addObserver(UIApplication.willResignActiveNotification, #selector(handleApplicationDidChangeActive))
        addObserver(UIApplication.didBecomeActiveNotification, #selector(handleApplicationDidChangeActive))
        addObserver(AVAudioSession.routeChangeNotification, #selector(handleAudioRouteChange))
        if #available(iOS 26, *) {
            addObserver(
                AVAudioSession.availableInputsChangeNotification,
                #selector(handleAudioAvailableInputsChange)
            )
        }
        updateIsBluetoothAudioOutput()
        addObserver(
            UIApplication.didEnterBackgroundNotification,
            #selector(handleApplicationDidEnterBackground)
        )
        addObserver(
            UIApplication.willEnterForegroundNotification,
            #selector(handleApplicationWillEnterForeground)
        )
        addObserver(UIApplication.willTerminateNotification, #selector(handleApplicationWillTerminate))
        updateOrientation()
        reloadHttpProxyServer()
        reloadIngests()
        setupPictureInPicture()
        ipMonitor.pathUpdateHandler = handleIpStatusUpdate
        ipMonitor.start()
        addObserver(UIDevice.batteryStateDidChangeNotification, #selector(handleBatteryStateDidChange))
        updateBatteryState()
        addObserver(NSNotification.Name.GCControllerDidConnect, #selector(handleGameControllerDidConnect))
        addObserver(
            NSNotification.Name.GCControllerDidDisconnect,
            #selector(handleGameControllerDidDisconnect)
        )
        GCController.startWirelessControllerDiscovery {}
        reloadLocation()
        currentStreamId = stream.id
        lutUpdated()
        addObserver(AVCaptureDevice.wasConnectedNotification, #selector(handleCaptureDeviceWasConnected))
        addObserver(
            AVCaptureDevice.wasDisconnectedNotification,
            #selector(handleCaptureDeviceWasDisconnected)
        )
        if WCSession.isSupported() {
            let session = WCSession.default
            session.delegate = self
            session.activate()
        } else {
            logger.info("watch: Not supported")
        }
        let chat = database.chat
        chatTextToSpeech.setRate(rate: chat.textToSpeechRate)
        chatTextToSpeech.setVolume(volume: chat.textToSpeechSayVolume)
        chatTextToSpeech.setVoices(voices: chat.textToSpeechLanguageVoices)
        chatTextToSpeech.setSayUsername(value: chat.textToSpeechSayUsername)
        chatTextToSpeech.setDefaultLanguage(value: chat.textToSpeechDefaultLanguage)
        chatTextToSpeech.setDetectLanguagePerMessage(value: chat.textToSpeechDetectLanguagePerMessage)
        chatTextToSpeech.setFilter(value: chat.textToSpeechFilter)
        chatTextToSpeech.setFilterMentions(value: chat.textToSpeechFilterMentions)
        chatTextToSpeech.setFilterMentionsOnlyAtStart(value: chat.textToSpeechFilterMentionsOnlyAtStart)
        chatTextToSpeech.setPauseBetweenMessages(value: chat.textToSpeechPauseBetweenMessages)
        chatTextToSpeech.setTtsMonsterApiToken(apiToken: chat.ttsMonster.apiToken)
        chatTextToSpeech.setElevenLabsApiKey(apiKey: chat.elevenLabs.apiKey)
        setTextToSpeechStreamerMentions()
        updateOrientationLock()
        initMediaPlayers()
        autoStartDjiDevices()
        autoStartGoProDevices()
        autoStartCatPrinters()
        autoStartWorkoutDevices()
        autoStartBlackSharkCoolerDevices()
        twitchAuth.setOnAccessToken(onAccessToken: handleTwitchAccessToken)
        vkVideoLiveAuth.setOnAccessToken(onAccessToken: handleVkVideoLiveAccessToken)
        MoblinShortcuts.updateAppShortcutParameters()
        bonding.statisticsFormatter.setNetworkInterfaceNames(database.display.networkInterfaceNames)
        reloadTeslaVehicle()
        updateQuickButtonPairs()
        setQuickButton(type: .blurFaces, isOn: database.face.blurFaces)
        setQuickButton(type: .blurText, isOn: database.face.blurText)
        setQuickButton(type: .privacy, isOn: database.face.blurBackground)
        setQuickButton(type: .moblinInMouth, isOn: database.face.showMoblin)
        setQuickButton(type: .beauty, isOn: database.beauty.enabled)
        updateLutsButtonState()
        updateAutoSceneSwitcherButtonState()
        reloadNtpClient()
        moblinkRelayLoadRelayId()
        reloadMoblinkRelay()
        reloadMoblinkStreamer()
        setCameraControlsEnabled()
        resetAverageSpeed()
        resetSlope()
        goPro.launchLiveStreamSelection = database.goPro.selectedLaunchLiveStream
        goPro.wifiCredentialsSelection = database.goPro.selectedWifiCredentials
        goPro.rtmpUrlSelection = database.goPro.selectedRtmpUrl
        replay.speed = database.replay.speed
        gForceManager = GForceManager(motionManager: motionManager)
        startTextVariableManagers()
        chatBotCustomCommandsTextChanged()
        macrosTextFormatChanged()
        autoStartMacros()
        loadStealthModeImage()
        loadControlBarBackgroundImage()
        loadFaceBackgroundImage()
        updateKickChannelInfoIfNeeded()
        reloadSpeechToText()
        if #available(iOS 26, *), false {
            #if !targetEnvironment(macCatalyst)
            wiFiAwareUpdated()
            #endif
        }
        updateTalkback()
        if #available(iOS 18.0, *) {
            Gimbal.shared = Gimbal(model: self)
        }
        setGimbalTracking(on: database.gimbal.tracking)
        removeDeadMacrosSettings()
        DispatchQueue.main.async {
            self.writeFileLogToFile()
            self.flushFileLogToFile()
        }
        setupStreamDeck()
        setSelectedStreamDeck()
        startStreamIfAutoGoLive()
    }

    func reloadIngests() {
        reloadRtmpServer()
        reloadSrtlaServer()
        reloadSrtClient()
        reloadRistServer()
        reloadRtspClient()
        reloadWhipServer()
        reloadWhepClient()
        reloadMobcamClient()
    }

    @objc func handleApplicationDidChangeActive(notification: NSNotification) {
        isAppActive = notification.name == UIApplication.didBecomeActiveNotification
        if isAppActive {
            updateShowTaps()
        }
        guard !isMac() else {
            return
        }
        if isAppActive {
            updateOrientation()
            media.setShowCameraPreview(updateShowCameraPreview())
        } else if pictureInPictureEnabled() {
            media.setShowCameraPreview(false)
        }
    }

    func startTextVariableManagers(resolver: SceneResolver? = nil) {
        let drawnWidgets = drawnWidgetsInSelectedAndRemoteScene(resolver: resolver)
        startWeatherManager(drawnWidgets: drawnWidgets)
        startGeographyManager(drawnWidgets: drawnWidgets)
        startGForceManager(drawnWidgets: drawnWidgets)
    }

    private func startGForceManager(drawnWidgets: [SettingsWidget]) {
        if isGForceManagerNeeded(drawnWidgets: drawnWidgets) {
            gForceManager?.start()
        } else {
            gForceManager?.stop()
        }
    }

    private func isGForceManagerNeeded(drawnWidgets: [SettingsWidget]) -> Bool {
        for widget in drawnWidgets {
            switch widget.type {
            case .text:
                if widget.text.needsGForce {
                    return true
                }
            case .slideshow:
                for slide in widget.slideshow.slides
                    where getTextWidget(id: slide.widgetId)?.text.needsGForce == true
                {
                    return true
                }
            default:
                break
            }
        }
        if isChatBotCustomCommandsGForceNeeded() {
            return true
        }
        if isMacrosGForceNeeded() {
            return true
        }
        if isRemoteControlStreamerGForceStatsFilterEnabled() {
            return true
        }
        return false
    }

    func setBitrateDropFix() {
        if database.debug.bitrateDropFix {
            videoEncoderDataRateLimitFactor = Double(database.debug.dataRateLimitFactor)
        } else {
            videoEncoderDataRateLimitFactor = 1.2
        }
    }

    func formatDeviceStatus(name: String,
                            batteryPercentage: Int?,
                            thermalState: MoblinkThermalState?) -> (String, Bool)
    {
        var ok = true
        var status = name
        switch thermalState {
        case .red:
            status += "🔥"
            ok = false
        default:
            break
        }
        if let batteryPercentage {
            if batteryPercentage <= 10 {
                status += "🪫\(batteryPercentage)%"
                ok = false
            } else {
                status += "🔋\(batteryPercentage)%"
            }
        }
        return (status, ok)
    }

    func reloadNtpClient() {
        stopNtpClient()
        if isTimecodesEnabled() {
            logger.debug("Starting NTP client for pool \(stream.ntpPoolAddress)")
            TrueTimeClient.sharedInstance.start(pool: [stream.ntpPoolAddress])
        }
    }

    private func stopNtpClient() {
        logger.debug("Stopping NTP client")
        TrueTimeClient.sharedInstance.pause()
    }

    private func isWeatherNeeded(drawnWidgets: [SettingsWidget]) -> Bool {
        for widget in drawnWidgets {
            switch widget.type {
            case .text:
                if widget.text.needsWeather {
                    return true
                }
            case .slideshow:
                for slide in widget.slideshow.slides
                    where getTextWidget(id: slide.widgetId)?.text.needsWeather == true
                {
                    return true
                }
            default:
                break
            }
        }
        if isChatBotCustomCommandsWeatherNeeded() {
            return true
        }
        if isMacrosWeatherNeeded() {
            return true
        }
        if isRemoteControlStreamerWeatherStatsFilterEnabled() {
            return true
        }
        return false
    }

    private func startWeatherManager(drawnWidgets: [SettingsWidget]) {
        weatherManager.setEnabled(value: isWeatherNeeded(drawnWidgets: drawnWidgets))
        weatherManager.start()
    }

    private func isGeographyNeeded(drawnWidgets: [SettingsWidget]) -> Bool {
        for widget in drawnWidgets {
            switch widget.type {
            case .text:
                if widget.text.needsGeography {
                    return true
                }
            case .slideshow:
                for slide in widget.slideshow.slides
                    where getTextWidget(id: slide.widgetId)?.text.needsGeography == true
                {
                    return true
                }
            default:
                break
            }
        }
        if isChatBotCustomCommandsGeographyNeeded() {
            return true
        }
        if isMacrosGeographyNeeded() {
            return true
        }
        if isRemoteControlStreamerGeographyStatsFilterEnabled() {
            return true
        }
        return false
    }

    private func startGeographyManager(drawnWidgets: [SettingsWidget]) {
        geographyManager.setEnabled(value: isGeographyNeeded(drawnWidgets: drawnWidgets))
        geographyManager.start()
    }

    func setExternalDisplayContent() {
        switch database.display.externalDisplayContent {
        case .stream:
            externalDisplay.chatEnabled = false
        case .cleanStream:
            externalDisplay.chatEnabled = false
        case .chat:
            externalDisplay.chatEnabled = true
        case .mirror:
            externalDisplay.chatEnabled = false
        }
        setCleanExternalDisplay()
        updateExternalMonitorWindow()
    }

    private func setupSampleBufferReceiver() {
        sampleBufferReceiver.delegate = self
        sampleBufferReceiver.setPixelFormatType(stream.colorRange)
        sampleBufferReceiver.start(appGroup: moblinAppGroup)
    }

    func updateFaceFilterSettings() {
        faceEffect.setSettings(settings: database.face.toEffectSettings(
            backgroundImage: faceBackgroundImage,
            iconImage: loadFaceIconImage()
        ))
    }

    private func loadFaceIconImage() -> CGImage? {
        UIImage(named: "\(database.iconImage)NoBackground")?.cgImage
    }

    func updateImageButtonState() {
        var isOn = streamOverlay.showingCamera
        if camera.bias != 0.0 {
            isOn = true
        }
        if camera.isWhiteBalanceLocked {
            isOn = true
        }
        if camera.isExposureAndIsoLocked {
            isOn = true
        }
        if camera.isFocusLocked {
            isOn = true
        }
        if isOn != getQuickButton(type: .image)?.isOn {
            setQuickButton(type: .image, isOn: isOn)
        }
    }

    func updateBeautyButtonState() {
        var isOn = streamOverlay.showingBeauty
        if database.beauty.enabled {
            isOn = true
        }
        if isOn != getQuickButton(type: .beauty)?.isOn {
            setQuickButton(type: .beauty, isOn: isOn)
        }
    }

    private func handleIpStatusUpdate(statuses: [IPMonitor.Status]) {
        statusOther.ipStatuses = statuses
        for status in statuses where status.interfaceType == .wiredEthernet {
            for stream in database.streams
                where !stream.srt.connectionPriorities.priorities.contains(where: { $0.name == status.name })
            {
                stream.srt.connectionPriorities.priorities
                    .append(SettingsStreamSrtConnectionPriority(name: status.name))
            }
            if !database.display.networkInterfaceNames.contains(where: { $0.interfaceName == status.name }) {
                let interface = SettingsNetworkInterfaceName()
                interface.interfaceName = status.name
                interface.name = status.name
                database.display.networkInterfaceNames.append(interface)
            }
        }
        moblinkIpStatusesUpdated()
    }

    @objc nonisolated func handleCaptureDeviceWasConnected(_: Notification) {
        DispatchQueue.main.async {
            self.updateDeviceVideoSources()
        }
    }

    @objc nonisolated func handleCaptureDeviceWasDisconnected(_: Notification) {
        DispatchQueue.main.async {
            self.updateDeviceVideoSources()
        }
    }

    @objc func handleApplicationDidEnterBackground() {
        guard !isMac() else {
            return
        }
        switch backgroundRunLevel() {
        case .full:
            startLiveActivity()
            if !pictureInPictureEnabled() {
                disableScreenPreview()
            }
        case let .service(keepChatRunning, keepBatteryLevelRunning):
            startLiveActivity()
            inServiceBackground = true
            disableScreenPreview()
            stopPeriodicTimers(keepChatRunning: keepChatRunning,
                               keepBatteryLevelRunning: keepBatteryLevelRunning)
            if keepChatRunning {
                startChatPhoneBackgroundAudio()
            }
        case .off:
            storeSettings()
            replaysStorage.store()
            stopAll()
        }
    }

    @objc func handleApplicationWillEnterForeground() {
        stopLiveActivity()
        guard !isMac() else {
            return
        }
        inServiceBackground = false
        stopChatPhoneBackgroundAudio()
        switch backgroundRunLevel() {
        case .full:
            maybeEnableScreenPreview()
        case .service:
            maybeEnableScreenPreview()
            startPeriodicTimers()
        case .off:
            enterForegroundCount += 1
            showChatLabelsForAWhile()
            if !makeBuyIconsToastIfNeeded() {
                makeReplayShouldBeDisabledToastIfNeeded()
            }
            makeNotLoggedInToTwitchToastIfNeeded()
            makeNotLoggedInToKickToastIfNeeded()
            makeNotLoggedInToYouTubeToastIfNeeded()
            clearRemoteSceneSettingsAndData()
            reloadStream()
            sceneUpdated(attachCamera: true, updateRemoteScene: false)
            reloadAudioSession()
            reloadIngests()
            reloadDjiDevices()
            reloadBrowserWidgets()
            chatTextToSpeech.reset(running: true)
            startTextVariableManagers()
            if isRecording {
                _ = resumeRecording()
            }
            reloadSpeechToText()
            reloadTeslaVehicle()
            reloadMoblinkRelay()
            reloadMoblinkStreamer()
            updateOrientation()
            autoStartCatPrinters()
            autoStartWorkoutDevices()
            autoStartBlackSharkCoolerDevices()
            if showBackgroundStreamingDisabledToast {
                makeStreamEndedToast(subTitle: String(
                    localized: "Tap here to enable background streaming."
                )) {
                    self.stream.backgroundStreaming = true
                    self.updatePictureInPicture()
                    self.makeToast(title: String(localized: "Background streaming enabled"))
                }
                showBackgroundStreamingDisabledToast = false
            }
            reloadCameraLevel()
            updateIsStreamDeckDeviceDriverInstalled()
            startStreamIfAutoGoLive()
        }
    }

    @objc func handleApplicationWillTerminate() {
        if isRecording {
            suspendRecording()
        }
        updateSettingsFromTextWidgets()
        storeSettings()
        replaysStorage.store()
        if isMac() {
            stopAll()
        }
        stopLiveActivity()
        stopMacStatusItem()
        stopMacGlobalHotkeys()
        writeFileLogToFile()
        flushFileLogToFile()
    }

    private func stopAll() {
        if isRecording {
            suspendRecording()
        }
        showBackgroundStreamingDisabledToast = stopStream()
        stopPreviewStream()
        stopRtmpServer()
        stopSrtlaServer()
        stopSrtClient()
        stopRistServer()
        stopRtspClient()
        stopWhepClient()
        stopMobcamClient()
        stopWhipServer()
        teardownAudioSession()
        chatTextToSpeech.reset(running: false)
        locationManager.stop()
        weatherManager.stop()
        geographyManager.stop()
        gForceManager?.stop()
        obsWebSocket?.stop()
        media.stopAllNetStreams()
        stopSpeechToText()
        stopWorkout()
        stopTeslaVehicle()
        stopNtpClient()
        stopMoblinkRelay()
        stopMoblinkStreamer()
        stopCatPrinters()
        stopWorkoutDevices()
        stopRemoteControlAssistant()
        stopMoblinCloud()
        stopHttpProxyServer()
        fixedHorizonEffect.stop()
        cameraLevel.stop()
        writeFileLogToFile()
        flushFileLogToFile()
    }

    func externalMonitorConnected(windowScene: UIWindowScene) {
        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = UIHostingController(rootView: ExternalScreenContentView())
        externalDisplayWindow = window
        updateExternalMonitorWindow()
        externalDisplayPreview = true
        attachCamera()
    }

    func disableScreenPreview() {
        media.setScreenPreview(enabled: false)
    }

    func maybeEnableScreenPreview() {
        guard !showStealthMode else {
            return
        }
        media.setScreenPreview(enabled: true)
    }

    func externalMonitorDisconnected() {
        externalDisplayWindow = nil
        externalDisplayPreview = false
        attachCamera()
    }

    private func updateExternalMonitorWindow() {
        guard let externalDisplayWindow else {
            return
        }
        switch database.display.externalDisplayContent {
        case .stream:
            externalDisplayWindow.makeKeyAndVisible()
        case .cleanStream:
            externalDisplayWindow.makeKeyAndVisible()
        case .chat:
            externalDisplayWindow.makeKeyAndVisible()
        case .mirror:
            externalDisplayWindow.resignKey()
            externalDisplayWindow.isHidden = true
        }
    }

    private func backgroundRunLevel() -> BackgroundRunLevel {
        if isLive || isRecording, stream.backgroundStreaming {
            return .full
        }
        if isLive || isRecording {
            return .off
        }
        let keepChatRunning = database.chat.background || database.catPrinters.backgroundPrinting
        if keepChatRunning || database.moblink.relay.enabled {
            return .service(
                keepChatRunning: keepChatRunning,
                keepBatteryLevelRunning: database.moblink.relay.enabled
            )
        }
        return .off
    }

    @objc func handleBatteryStateDidChange() {
        updateBatteryState()
    }

    deinit {
        appStoreUpdateListenerTask?.cancel()
    }

    func updateOrientation() {
        let deviceOrientation = getOrientation()
        switch deviceOrientation {
        case .portrait:
            isDevicePortrait = true
        case .landscapeLeft, .landscapeRight:
            isDevicePortrait = false
        default:
            break
        }
        updateIsPortrait()
        if stream.portrait {
            media.setVideoOrientation(value: .portrait)
        } else {
            switch deviceOrientation {
            case .landscapeLeft:
                media.setVideoOrientation(value: .landscapeRight)
            case .landscapeRight:
                media.setVideoOrientation(value: .landscapeLeft)
            default:
                break
            }
        }
        updateCameraPreviewRotation()
    }

    @objc private func handleOrientationDidChange(animated _: Bool) {
        updateOrientation()
    }

    func startPeriodicTimers() {
        periodicTimer20ms.startPeriodic(interval: 0.02, handler: handle20msTimer)
        periodicTimer200ms.startPeriodic(interval: 0.2, handler: handle200msTimer)
        periodicTimer1s.startPeriodic(interval: 1, handler: handle1sTimer)
        periodicTimer3s.startPeriodic(interval: 3, handler: handle3sTimer)
        periodicTimer5s.startPeriodic(interval: 5, handler: handle5sTimer)
        periodicTimer10s.startPeriodic(interval: 10, handler: handle10sTimer)
        periodicTimerBatteryLevel.startPeriodic(interval: 30, handler: handle30sTimer)
    }

    private func handle20msTimer() {
        updateAdaptiveBitrate()
    }

    private func handle200msTimer() {
        let monotonicNow = ContinuousClock.now
        updateAudioLevel()
        updateChat()
        executeChatBotMessage()
        if isWatchLocal() {
            trySendNextChatPostToWatch()
        }
        if let lastAttachCompletedTime,
           lastAttachCompletedTime.duration(to: monotonicNow) > .seconds(0.5)
        {
            updateTorch()
            self.lastAttachCompletedTime = nil
        }
        if let relaxedBitrateStartTime,
           relaxedBitrateStartTime.duration(to: monotonicNow) > .seconds(3)
        {
            relaxedBitrate = false
            self.relaxedBitrateStartTime = nil
        }
        speechToText?.tick(now: monotonicNow)
    }

    private func handle1sTimer() {
        let now = Date()
        let monotonicNow = ContinuousClock.now
        updateDigitalClock(now: now)
        removeOldChatMessages(now: monotonicNow)
        guard !inServiceBackground else {
            return
        }
        updateStreamUptime(now: monotonicNow)
        updateRecordingLength(now: now)
        media.updateSrtTransportBitrate()
        updateSpeed(now: monotonicNow)
        updateIngestsSpeed()
        updateBondingStatistics()
        updateLocation()
        updateObsSourceScreenshot()
        updateObsAudioVolume()
        logStatus()
        updateDebugOverlay()
        updateDistance()
        updateAltitude()
        updateSlope()
        updateAverageSpeed(now: monotonicNow)
        updateTextEffects(now: now, timestamp: monotonicNow)
        updateMapEffects()
        updateScoreboardEffects()
        updatePoll()
        updateObsSceneSwitcher(now: monotonicNow)
        weatherManager.setLocation(location: latestKnownLocation)
        geographyManager.setLocation(location: latestKnownLocation)
        updateBitrateStatus()
        updateAdsRemainingTimer(now: now)
        if database.display.show.systemMonitor {
            resourceUsage.update(now: monotonicNow)
            systemMonitor.appCpu = resourceUsage.getAppCpuUsage()
            systemMonitor.cpu = resourceUsage.getCpuUsage()
            systemMonitor.ram = resourceUsage.getMemoryUsage()
        }
        updateMoblinkStatus()
        updateStatusEventsText()
        updateStatusChatText()
        updateAutoSceneSwitcher(now: monotonicNow)
        sendPeriodicRemoteControlStreamerStatus()
        sendPeriodicRemoteControlStreamerStats(now: now)
        moblinCloud?.sendPeriodicStatus()
        speechToTextProcess()
        updateTwitchRaid()
        updateTwitchPollCountdown()
        updateTwitchPredictionCountdown()
        updateHypeTrainCountdown()
    }

    private func handle3sTimer() {
        teslaGetDriveState()
    }

    private func handle5sTimer() {
        updateRemoteControlAssistantStatus()
        if isWatchLocal() {
            sendThermalStateToWatch(thermalState: statusOther.thermalState)
        }
        teslaGetMediaState()
    }

    private func handle10sTimer() {
        let monotonicNow = ContinuousClock.now
        media.logStatistics()
        updateObsStatus()
        updateRemoteControlStatus()
        updateMoblinCloudStatus()
        if stream.enabled, database.debug.videoBitrateChange {
            media.updateVideoStreamBitrate(bitrate: stream.bitrate)
        }
        updateViewers()
        updateCurrentSsid()
        teslaGetChargeState()
        moblink.streamer?.updateStatus()
        updateTwitchStream(monotonicNow: monotonicNow)
        updateYouTubeStream(monotonicNow: monotonicNow)
        updateAvailableDiskSpace()
        tryToFetchYouTubeVideoId()
        keepSpeakerAlive(now: monotonicNow)
    }

    private func handle30sTimer() {
        updateDjiDevicesStatus()
        updateBatteryLevel()
        writeFileLogToFile()
    }

    private func stopPeriodicTimers(keepChatRunning: Bool, keepBatteryLevelRunning: Bool) {
        periodicTimer20ms.stop()
        if !keepChatRunning {
            periodicTimer200ms.stop()
            periodicTimer1s.stop()
        }
        periodicTimer3s.stop()
        periodicTimer5s.stop()
        periodicTimer10s.stop()
        if !keepBatteryLevelRunning {
            periodicTimerBatteryLevel.stop()
        }
    }

    private func updateAvailableDiskSpace() {
        guard isRecording, let available = getAvailableDiskSpace() else {
            return
        }
        if available < 1_000_000_000 {
            stopRecording(toastTitle: String(localized: "‼️ Low on disk. Stopping recording. ‼️"),
                          toastSubTitle: String(localized: "Please delete recordings and other big files"))
        } else if available < 2_000_000_000 {
            makeToast(
                title: String(localized: "⚠️ Low on disk ⚠️"),
                subTitle: String(localized: "Please delete recordings and other big files")
            )
        }
    }

    private func updateAdsRemainingTimer(now: Date) {
        guard let adsEndDate else {
            return
        }
        let secondsLeft = adsEndDate.timeIntervalSince(now)
        if secondsLeft < 0 {
            self.adsEndDate = nil
            statusTopRight.adsRemainingTimerStatus = noValue
        } else {
            statusTopRight.adsRemainingTimerStatus = String(Int(secondsLeft))
        }
    }

    private func updateCurrentSsid() {
        fetchCurrentWiFiSsid { ssid in
            self.currentWiFiSsid = ssid
        }
    }

    private func removeSdWebImageCache() {
        let directory = URL.cachesDirectory.appending(component: "com.hackemist.SDImageCache")
        DispatchQueue.global().async {
            try? FileManager.default.removeItem(at: directory)
        }
    }

    private func removeUnusedImages() {
        for id in imageStorage.ids() {
            var used = false
            for widget in database.widgets {
                if widget.type != .image {
                    continue
                }
                if widget.id == id {
                    used = true
                    break
                }
            }
            if database.camera.color.diskLutsPng.contains(where: { $0.id == id }) {
                used = true
            }
            if database.camera.color.diskLutsCube.contains(where: { $0.id == id }) {
                used = true
            }
            if !used {
                logger.info("Removing unused image \(id)")
                imageStorage.remove(id: id)
            }
        }
    }

    private func updateViewers() {
        var newColor: Color = .white
        var newNumberOfViewers = 0
        var hasCount = false
        var streamingPlatformsStatus: [StreamingPlatformStatus] = []
        for streamingPlatformStatus in statusTopLeft.streamingPlatformStatuses {
            let newStreamingPlatformStatus: StreamingPlatformStatus = switch streamingPlatformStatus
                .platform
            {
            case .twitch:
                updateViewersTwitch()
            case .kick:
                updateViewersKick()
            case .vkVideoLive:
                updateViewersVkVideoLive()
            case .youTube:
                updateViewersYouTube()
            case .soop:
                updateViewersSoop()
            default:
                streamingPlatformStatus
            }
            streamingPlatformsStatus.append(newStreamingPlatformStatus)
            switch newStreamingPlatformStatus.status {
            case let .live(viewerCount):
                newNumberOfViewers += viewerCount
                hasCount = true
            case .unknown:
                if newColor != .red {
                    newColor = .orange
                }
            case .offline:
                newColor = .red
            }
        }
        if newColor != statusTopLeft.numberOfViewersIconColor {
            statusTopLeft.numberOfViewersIconColor = newColor
        }
        if streamingPlatformsStatus != statusTopLeft.streamingPlatformStatuses {
            statusTopLeft.streamingPlatformStatuses = streamingPlatformsStatus
        }
        let newNumberOfViewersCompact = updateViewersCompact(newNumberOfViewers, hasCount)
        if newNumberOfViewersCompact != statusTopLeft.numberOfViewersCompact {
            statusTopLeft.numberOfViewersCompact = newNumberOfViewersCompact
            sendViewerCountWatch()
        }
    }

    private func updateViewersCompact(_ newNumberOfViewers: Int, _ hasCount: Bool) -> String {
        if hasCount {
            countFormatter.format(newNumberOfViewers)
        } else {
            noValue
        }
    }

    func fixAlert(alert: SettingsWidgetAlertsAlert) {
        if database.alertsMediaGallery.allImages().first(where: { $0.id == alert.imageId }) == nil {
            alert.imageId = database.alertsMediaGallery.bundledImages[0].id
        }
        if let soundId = alert.soundId,
           !database.alertsMediaGallery.allSounds().contains(where: { $0.id == soundId })
        {
            alert.soundId = database.alertsMediaGallery.bundledSounds[0].id
        }
    }

    func fixAlertMedias() {
        fixAlertMediasNoUpdate()
        updateAlertsSettings()
    }

    private func fixAlertMediasNoUpdate() {
        for widget in database.widgets {
            fixAlert(alert: widget.alerts.twitch.follows)
            fixAlert(alert: widget.alerts.twitch.subscriptions)
            for command in widget.alerts.chatBot.commands {
                fixAlert(alert: command.alert)
            }
        }
    }

    private func removeUnusedAlertMedias() {
        for mediaId in alertMediaStorage.ids() {
            var found = false
            if database.alertsMediaGallery.customImages.contains(where: { $0.id == mediaId }) {
                found = true
            }
            if database.alertsMediaGallery.customSounds.contains(where: { $0.id == mediaId }) {
                found = true
            }
            if !found {
                alertMediaStorage.remove(id: mediaId)
            }
        }
    }

    private func removeUnusedVTubers() {
        for vTuberId in vTuberStorage.ids() {
            var found = false
            for widget in database.widgets where widget.vTuber.id == vTuberId {
                found = true
                break
            }
            if !found {
                vTuberStorage.remove(id: vTuberId)
            }
        }
    }

    private func removeUnusedPngTubers() {
        for pngTuberId in pngTuberStorage.ids() {
            var found = false
            for widget in database.widgets where widget.pngTuber.id == pngTuberId {
                found = true
                break
            }
            if !found {
                pngTuberStorage.remove(id: pngTuberId)
            }
        }
    }

    private func removeUnusedBrowserFiles() {
        for browserId in browserStorage.ids() {
            var found = false
            for widget in database.widgets where widget.browser.id == browserId {
                found = true
                break
            }
            if !found {
                browserStorage.remove(id: browserId)
            }
        }
    }

    func getAlertSoundUrl(soundId: UUID) -> URL? {
        if let bundledSound = database.alertsMediaGallery.bundledSounds.first(where: { $0.id == soundId }) {
            return Bundle.main.url(forResource: "Alerts.bundle/\(bundledSound.name)", withExtension: "mp3")
        }
        return alertMediaStorage.makePath(id: soundId)
    }

    func getAlertsEffect(id: UUID) -> AlertsEffect? {
        for (alertsEffectId, alertsEffect) in alertsEffects where id == alertsEffectId {
            return alertsEffect
        }
        return nil
    }

    private func setPoll(on: Bool) {
        pollEnabled = on
        pollVotes = [0, 0, 0]
        if pollEnabled {
            pollEffect = PollEffect(canvasSize: media.getCanvasSize())
        } else {
            pollEffect = nil
        }
    }

    private func togglePoll() {
        setPoll(on: !pollEnabled)
    }

    func handlePollVote(vote: String?) {
        switch vote {
        case "1":
            pollVotes[0] += 1
        case "2":
            pollVotes[1] += 1
        case "3":
            pollVotes[2] += 1
        default:
            break
        }
    }

    private func updatePoll() {
        guard pollEnabled else {
            return
        }
        let totalVotes = Double(pollVotes.reduce(0, +))
        guard totalVotes > 0 else {
            return
        }
        var votes: [String] = []
        for index in 0 ..< pollVotes.count {
            let percentage = Int((Double(100 * pollVotes[index]) / totalVotes).rounded())
            votes.append("\(index + 1): \(percentage)%")
        }
        pollEffect?.updateText(text: votes.joined(separator: ", "))
    }

    func storeSettings() {
        settings.store()
    }

    func networkInterfaceNamesUpdated() {
        media.setNetworkInterfaceNames(networkInterfaceNames: database.display.networkInterfaceNames)
        bonding.statisticsFormatter.setNetworkInterfaceNames(database.display.networkInterfaceNames)
    }

    func playAlert(alert: AlertsEffectAlert) {
        for alertsEffect in enabledAlertsEffects {
            alertsEffect.play(alert: alert)
        }
    }

    func testAlert(alert: AlertsEffectAlert) {
        playAlert(alert: alert)
    }

    func updateAlertsSettings() {
        for widget in database.widgets where widget.type == .alerts {
            widget.alerts.needsSubtitles = !widget.alerts.speechToText.strings.filter(\.alert.enabled)
                .isEmpty
            getAlertsEffect(id: widget.id)?.setSettings(settings: widget.alerts.clone())
        }
        reloadSpeechToText()
        sceneUpdated()
    }

    func updateOrientationLock() {
        AppDelegate.orientationLock = orientationLock()
        updateCameraPreviewRotation()
    }

    func reloadBrowserWidgets() {
        reloadHttpProxyServer()
        for browser in browsers {
            browser.browserEffect.reload()
        }
    }

    func getQuickButton(type: SettingsQuickButtonType) -> SettingsQuickButton? {
        database.display.buttons.first(where: { $0.type == type })
    }

    func showQuickButtonSettings(type: SettingsQuickButtonType) {
        quickButtonSettingsButton = getQuickButton(type: type)
        toggleShowingPanel(type: nil, panel: .none)
        toggleShowingPanel(type: nil, panel: .quickButtonSettings)
        quickButtons.selectedButtonType = type
    }

    func setQuickButton(type: SettingsQuickButtonType, isOn: Bool) {
        guard let button = getQuickButton(type: type) else {
            return
        }
        button.isOn = isOn
        if let filter = RemoteControlFilter(type: type) {
            remoteControlStateChanged(state: RemoteControlState(filters: [
                filter: button.isOn,
            ]))
        }
    }

    func toggleQuickButton(type: SettingsQuickButtonType) {
        guard let button = getQuickButton(type: type) else {
            return
        }
        setQuickButton(type: type, isOn: !button.isOn)
    }

    func setFilterQuickButton(type: SettingsQuickButtonType, on: Bool) {
        setQuickButton(type: type, isOn: on)
        sceneUpdated(updateRemoteScene: false)
    }

    func toggleFilterQuickButton(type: SettingsQuickButtonType) {
        toggleQuickButton(type: type)
        sceneUpdated(updateRemoteScene: false)
    }

    func setWhirlpoolQuickButton(on: Bool) {
        streamOverlay.showingWhirlpool = on
        setFilterQuickButton(type: .whirlpool, on: on)
    }

    func toggleWhirlpoolQuickButton() {
        setWhirlpoolQuickButton(on: !streamOverlay.showingWhirlpool)
    }

    func setBeautyQuickButton(on: Bool) {
        streamOverlay.showingBeauty = on
        updateBeautyButtonState()
    }

    func toggleBeautyQuickButton() {
        setBeautyQuickButton(on: !streamOverlay.showingBeauty)
    }

    func toggleVideoPreview() {
        streamOverlay.showingVideoPreview.toggle()
        media.setVideoPreviewEnabled(enabled: streamOverlay.showingVideoPreview)
        updateVideoPreviews()
    }

    func setPinchQuickButton(on: Bool) {
        streamOverlay.showingPinch = on
        setFilterQuickButton(type: .pinch, on: on)
    }

    func togglePinchQuickButton() {
        setPinchQuickButton(on: !streamOverlay.showingPinch)
    }

    func setPixellateQuickButton(on: Bool) {
        streamOverlay.showingPixellate = on
        setFilterQuickButton(type: .pixellate, on: on)
    }

    func togglePixellateQuickButton() {
        setPixellateQuickButton(on: !streamOverlay.showingPixellate)
    }

    func setCameraManQuickButton(on: Bool) {
        cameraManEffect = CameraManEffect(moveVertically: database.debug.cameraManMoveVertically,
                                          speed: database.debug.cameraManSpeed,
                                          alwaysMove: database.debug.cameraManAlwaysMove)
        setFilterQuickButton(type: .cameraMan, on: on)
    }

    func toggleCameraManQuickButton() {
        cameraManEffect = CameraManEffect(moveVertically: database.debug.cameraManMoveVertically,
                                          speed: database.debug.cameraManSpeed,
                                          alwaysMove: database.debug.cameraManAlwaysMove)
        toggleFilterQuickButton(type: .cameraMan)
    }

    func setPollQuickButton(on: Bool) {
        setPoll(on: on)
        setFilterQuickButton(type: .poll, on: on)
    }

    func togglePollQuickButton() {
        togglePoll()
        toggleFilterQuickButton(type: .poll)
    }

    func setDisplayPortrait(portrait: Bool) {
        database.display.portrait = portrait
        updateIsPortrait()
        setQuickButton(type: .portrait, isOn: portrait)
        updateOrientationLock()
    }

    func updateAutoRotateToPortrait() {
        updateIsPortrait()
        updateOrientationLock()
    }

    func setIsWorkout(type: WatchProtocolWorkoutType?) {
        workoutType = type
        setQuickButton(type: .workout, isOn: type != nil)
    }

    func setMuteOn(value: Bool) {
        audio.muted = value
        updateMute()
        setQuickButton(type: .mute, isOn: value)
    }

    func setIsMuted(value: Bool) {
        setMuteOn(value: value)
    }

    func updateScreenAutoOff() {
        UIApplication.shared.isIdleTimerDisabled = (showingRemoteControl || isLive || isChatPhone())
    }

    func reloadConnections() {
        useRemoteControlForChatAndEvents = false
        reloadViewers()
        reloadChats()
        reloadTwitchEventSub()
        reloadObsWebSocket()
        reloadRemoteControlStreamer()
        reloadRemoteControlAssistant()
        reloadRemoteControlRelay()
        reloadRemoteControlWeb()
        reloadMoblinCloud()
        reloadKickViewers()
        reloadVkVideoLiveViewers()
        reloadSoopPlatformStatus()
        reloadNtpClient()
    }

    func isTimecodesEnabled() -> Bool {
        stream.timecodesEnabled && !stream.ntpPoolAddress.isEmpty
    }

    func setPixellateStrength(strength: Float) {
        pixellateEffect.setSettings(strength: strength)
    }

    func setWhirlpoolAngle(angle: Float) {
        whirlpoolEffect.setSettings(angle: angle)
    }

    func setPinchScale(scale: Float) {
        pinchEffect.setSettings(scale: scale)
    }

    func setDebugLogging(on: Bool) {
        logger.debugEnabled = on
        remoteControlStateChanged(state: RemoteControlState(debugLogging: on))
    }

    func isEventsConfigured() -> Bool {
        isTwitchEventSubConfigured()
    }

    func isEventsConnected() -> Bool {
        isTwitchEventsConnected()
    }

    func isViewersConfigured() -> Bool {
        isTwitchViewersConfigured() || isKickViewersConfigured() || isVkVideoLiveViewersConfigured() ||
            isYouTubeViewersConfigured() || isSoopViewersConfigured()
    }

    func isOpenStreamingPlatformChatConfigured() -> Bool {
        database.chat.enabled && stream.openStreamingPlatformUrl != "" && stream
            .openStreamingPlatformChannelId != ""
    }

    func isOpenStreamingPlatformChatConnected() -> Bool {
        openStreamingPlatformChat?.isConnected() ?? false
    }

    func hasOpenStreamingPlatformChatEmotes() -> Bool {
        openStreamingPlatformChat?.hasEmotes() ?? false
    }

    func reloadOpenStreamingPlatformChat() {
        openStreamingPlatformChat?.stop()
        openStreamingPlatformChat = nil
        if isOpenStreamingPlatformChatConfigured(),
           !isRemoteControlChatAndEvents(platform: .openStreamingPlatform)
        {
            openStreamingPlatformChat = OpenStreamingPlatformChat(
                model: self,
                url: stream.openStreamingPlatformUrl,
                channelId: stream.openStreamingPlatformChannelId
            )
            openStreamingPlatformChat!.start()
        }
        updateChatMoreThanOneChatConfigured()
    }

    func openStreamingPlatformUrlUpdated() {
        reloadOpenStreamingPlatformChat()
        resetChat()
    }

    func openStreamingPlatformRoomUpdated() {
        reloadOpenStreamingPlatformChat()
        resetChat()
    }

    func bttvEmotesEnabledUpdated() {
        reloadChats()
    }

    func ffzEmotesEnabledUpdated() {
        reloadChats()
    }

    func seventvEmotesEnabledUpdated() {
        reloadChats()
    }

    func reloadViewers() {
        statusTopLeft.numberOfViewersIconColor = .orange
        statusTopLeft.numberOfViewersCompact = noValue
        statusTopLeft.streamingPlatformStatuses.removeAll()
        if isTwitchViewersConfigured() {
            statusTopLeft.streamingPlatformStatuses.append(.init(platform: .twitch, status: .unknown))
        }
        if isKickViewersConfigured() {
            statusTopLeft.streamingPlatformStatuses.append(.init(platform: .kick, status: .unknown))
        }
        if isVkVideoLiveViewersConfigured() {
            statusTopLeft.streamingPlatformStatuses.append(.init(platform: .vkVideoLive, status: .unknown))
        }
        if isYouTubeViewersConfigured() {
            statusTopLeft.streamingPlatformStatuses.append(.init(platform: .youTube, status: .unknown))
        }
        if isSoopViewersConfigured() {
            statusTopLeft.streamingPlatformStatuses.append(.init(platform: .soop, status: .unknown))
        }
        twitchPlatformStatus = .unknown
        twitchStreamUpdateTime = .now.advanced(by: .seconds(15))
        youTubeStreamUpdateTimePollDelta = .seconds(15)
    }

    private func logStatus() {
        if logger.debugEnabled, isLive {
            logger.debug("Status: Bitrate: \(bitrate.speedAndTotal), Uptime: \(streamUptime.uptime)")
        }
    }

    func setLowFpsImage() {
        var fps: Float = 0.0
        if isWatchReachable(), isWatchLocal() {
            fps = 1.0
        }
        if isRemoteControlStreamerPreviewActive() {
            fps = database.remoteControl.streamer.previewFps
        }
        if isRemoteControlWebPreviewActive() {
            fps = max(fps, 1.0)
        }
        if isMoblinCloudPreviewActive() {
            fps = max(fps, 1.0)
        }
        media.setLowFpsImage(fps: fps)
        lowFpsImageFps = UInt64(max(fps, 1))
    }

    func setSceneSwitchTransition() {
        media.setSceneSwitchTransition(sceneSwitchTransition: database.sceneSwitchTransition.toVideoUnit())
    }

    func setCleanExternalDisplay() {
        media.setCleanExternalDisplay(enabled: database.display.externalDisplayContent == .cleanStream)
    }

    func toggleLocalOverlays() {
        showLocalOverlays.toggle()
    }

    func toggleBrowser() {
        showBrowser.toggle()
    }

    func toggleNavigation() {
        showNavigation.toggle()
    }

    func toggleLockScreen() {
        lockScreen.toggle()
        setQuickButton(type: .lockScreen, isOn: lockScreen)
        if lockScreen {
            makeToast(
                title: String(localized: "Screen locked"),
                subTitle: String(localized: "Double tap to unlock")
            )
        } else {
            makeToast(title: String(localized: "Screen unlocked"))
        }
    }

    func findScoreboardPlayer(id: UUID) -> String {
        database.scoreboardPlayers.first(where: { $0.id == id })?.name ?? "🇸🇪 Moblin"
    }

    private func updateDigitalClock(now: Date) {
        let digitalClock = digitalClockFormatter.string(from: now)
        if statusOther.digitalClock != digitalClock {
            statusOther.digitalClock = digitalClock
        }
    }

    private func updateBatteryLevel() {
        let level = Double(UIDevice.current.batteryLevel)
        if level != battery.level {
            battery.level = level
        }
        streamingHistoryStream?.updateLowestBatteryLevel(level: battery.level)
        if battery.level <= 0.07, !isBatteryCharging(), !isMac(), battery.level != -1 {
            makeWarningToast(title: lowBatteryMessage, vibrate: true)
            if database.chat.botEnabled, database.chat.botSendLowBatteryWarning {
                sendChatMessage(message: "Moblin bot: \(lowBatteryMessage)")
            }
        }
    }

    private func updateBatteryState() {
        let state = UIDevice.current.batteryState
        if state != battery.state {
            battery.state = state
            remoteControlStateChanged(state: .init(batteryCharging: isBatteryCharging()))
        }
    }

    func isBatteryCharging() -> Bool {
        battery.state == .charging || battery.state == .full
    }

    private func updateIngestsSpeed() {
        var anyServerEnabled = false
        var speed: UInt64 = 0
        var total: UInt64 = 0
        var numberOfClients = 0
        updateRtmpIngestsSpeed(&anyServerEnabled, &speed, &total, &numberOfClients)
        updateSrtlaIngestsSpeed(&anyServerEnabled, &speed, &total, &numberOfClients)
        updateSrtClientIngestsSpeed(&anyServerEnabled, &speed, &total, &numberOfClients)
        updateRistIngestsSpeed(&anyServerEnabled, &speed, &total, &numberOfClients)
        updateRtspIngestsSpeed(&anyServerEnabled, &speed, &total, &numberOfClients)
        updateWhipIngestsSpeed(&anyServerEnabled, &speed, &total, &numberOfClients)
        updateWhepIngestsSpeed(&anyServerEnabled, &speed, &total, &numberOfClients)
        updateMobcamIngestsSpeed(&anyServerEnabled, &speed, &total, &numberOfClients)
        let message: String
        if anyServerEnabled {
            if numberOfClients > 0 {
                let total = total.formatBytes()
                serversSpeed = Int64(Double(serversSpeed) * 0.7 + Double(speed) * 0.3)
                let speed = formatBytesPerSecond(speed: 8 * serversSpeed)
                message = String(localized: "\(speed) (\(total)) \(numberOfClients)")
            } else {
                message = String(numberOfClients)
            }
        } else {
            message = noValue
        }
        if message != ingests.speedAndTotal {
            ingests.speedAndTotal = message
        }
    }

    private func updateRtmpIngestsSpeed(_ anyServerEnabled: inout Bool,
                                        _ speed: inout UInt64,
                                        _ total: inout UInt64,
                                        _ numberOfClients: inout Int)
    {
        guard let rtmpServer = ingests.rtmp else {
            return
        }
        let stats = rtmpServer.updateStats()
        let numberOfRtmpClients = rtmpServer.getNumberOfClients()
        numberOfClients += numberOfRtmpClients
        if numberOfRtmpClients > 0 {
            total += stats.total
            speed += stats.speed
        }
        anyServerEnabled = true
    }

    private func updateSrtlaIngestsSpeed(_ anyServerEnabled: inout Bool,
                                         _ speed: inout UInt64,
                                         _ total: inout UInt64,
                                         _ numberOfClients: inout Int)
    {
        guard let srtlaServer = ingests.srtla else {
            return
        }
        let stats = srtlaServer.updateStats()
        let numberOfSrtlaClients = srtlaServer.getNumberOfClients()
        numberOfClients += numberOfSrtlaClients
        if numberOfSrtlaClients > 0 {
            total += stats.total
            speed += stats.speed
        }
        anyServerEnabled = true
    }

    private func updateSrtClientIngestsSpeed(_ anyServerEnabled: inout Bool,
                                             _ speed: inout UInt64,
                                             _ total: inout UInt64,
                                             _ numberOfClients: inout Int)
    {
        for client in ingests.srt {
            let stats = client.updateStats()
            total += stats.total
            speed += stats.speed
            numberOfClients += 1
            anyServerEnabled = true
        }
    }

    private func updateRistIngestsSpeed(_ anyServerEnabled: inout Bool,
                                        _ speed: inout UInt64,
                                        _ total: inout UInt64,
                                        _ numberOfClients: inout Int)
    {
        guard let ristServer = ingests.rist else {
            return
        }
        let stats = ristServer.updateStats()
        let numberOfRistClients = ristServer.getNumberOfClients()
        numberOfClients += numberOfRistClients
        if numberOfRistClients > 0 {
            total += stats.total
            speed += stats.speed
        }
        anyServerEnabled = true
    }

    private func updateRtspIngestsSpeed(_ anyServerEnabled: inout Bool,
                                        _ speed: inout UInt64,
                                        _ total: inout UInt64,
                                        _ numberOfClients: inout Int)
    {
        for client in ingests.rtsp {
            let stats = client.updateStats()
            total += stats.total
            speed += stats.speed
            numberOfClients += 1
            anyServerEnabled = true
        }
    }

    private func updateWhipIngestsSpeed(_ anyServerEnabled: inout Bool,
                                        _ speed: inout UInt64,
                                        _ total: inout UInt64,
                                        _ numberOfClients: inout Int)
    {
        guard let whipServer = ingests.whip else {
            return
        }
        let stats = whipServer.updateStats()
        let numberOfWhipClients = whipServer.getNumberOfClients()
        numberOfClients += numberOfWhipClients
        if numberOfWhipClients > 0 {
            total += stats.total
            speed += stats.speed
        }
        anyServerEnabled = true
    }

    private func updateWhepIngestsSpeed(_ anyServerEnabled: inout Bool,
                                        _ speed: inout UInt64,
                                        _ total: inout UInt64,
                                        _ numberOfClients: inout Int)
    {
        for client in ingests.whep {
            let stats = client.updateStats()
            total += stats.total
            speed += stats.speed
            numberOfClients += 1
            anyServerEnabled = true
        }
    }

    private func updateMobcamIngestsSpeed(_ anyServerEnabled: inout Bool,
                                          _ speed: inout UInt64,
                                          _ total: inout UInt64,
                                          _ numberOfClients: inout Int)
    {
        for client in ingests.mobcam {
            let stats = client.updateStats()
            total += stats.total
            speed += stats.speed
            numberOfClients += 1
            anyServerEnabled = true
        }
    }

    func checkPhotoLibraryAuthorization() {
        PHPhotoLibrary
            .requestAuthorization(for: .readWrite) { authorizationStatus in
                switch authorizationStatus {
                case .limited:
                    logger.info("photo-auth: limited authorization granted")
                case .authorized:
                    logger.info("photo-auth: authorization granted")
                default:
                    logger.info("photo-auth: Status \(authorizationStatus)")
                }
            }
    }

    private func addObserver(_ name: Notification.Name, _ selector: Selector) {
        NotificationCenter.default.addObserver(self, selector: selector, name: name, object: nil)
    }

    private func setupThermalState() {
        updateThermalState()
        addObserver(ProcessInfo.thermalStateDidChangeNotification, #selector(handleThermalStateDidChange))
    }

    @objc nonisolated func handleThermalStateDidChange() {
        DispatchQueue.main.async {
            self.updateThermalState()
        }
    }

    private func updateThermalState() {
        let state = ProcessInfo.processInfo.thermalState
        if state != statusOther.thermalState {
            statusOther.thermalState = state
        }
        streamingHistoryStream?.updateHighestThermalState(thermalState: ThermalState(from: state))
        if isWatchLocal() {
            sendThermalStateToWatch(thermalState: state)
        }
        logger.info("Thermal state: \(state.string())")
        if statusOther.thermalState == .critical {
            makeFlameRedToast()
        }
    }

    func detachCamera() {
        let params = VideoUnitAttachParams(devices: CaptureDevices(hasSceneDevice: false, devices: []),
                                           builtinDelay: 0,
                                           cameraPreviewLayers: cameraPreviewView.previewLayers,
                                           attachCameraPreview: false,
                                           showCameraPreview: false,
                                           externalDisplayPreview: false,
                                           bufferedVideo: nil,
                                           preferredVideoStabilizationMode: .off,
                                           ignoreFramesAfterAttachSeconds: 0.0,
                                           fillFrame: false,
                                           isLandscapeStreamAndPortraitUi: isLandscapeStreamAndPortraitUi(),
                                           forceSceneTransition: false,
                                           macScreenCaptures: [],
                                           attachPhotoShoot: false)
        media.attachCamera(params: params)
    }

    func attachCamera() {
        guard let scene = getSelectedScene() else {
            return
        }
        attachSingleLayout(scene: scene, resolver: makeSceneResolver())
    }

    private func updateCameraPreviewRotation() {
        if useLandscapeStreamAndPortraitUi(cameraDevice, isLandscapeStreamAndPortraitUi()) {
            cameraPreviewView.setVideoOrientation(.portrait)
        } else if stream.portrait {
            cameraPreviewView.setVideoOrientation(.portrait)
        } else {
            switch getOrientation() {
            case .landscapeLeft:
                cameraPreviewView.setVideoOrientation(.landscapeRight)
            case .landscapeRight:
                cameraPreviewView.setVideoOrientation(.landscapeLeft)
            default:
                cameraPreviewView.setVideoOrientation(.landscapeRight)
            }
        }
    }

    func getVideoMirroredOnStream(device: AVCaptureDevice) -> Bool {
        if device.position == .front {
            return database.camera.mirrorFrontCamera == .streamAndScreen
        }
        return false
    }

    func isFrontCameraMirroredOnScreenOnly() -> Bool {
        streamOverlay.isFrontCameraSelected && database.camera.mirrorFrontCamera == .screenOnly
    }

    private func getVideoMirroredOnScreen() -> Bool {
        if cameraPosition == .front {
            return database.camera.mirrorFrontCamera == .screenOnly
        }
        return false
    }

    func attachBackTripleLowEnergyCamera(force: Bool = true) {
        attachBackLowEnergyCamera(bestDeviceType: .builtInTripleCamera, force: force) { backX, switchOverX in
            if backX < 1.0 {
                .builtInUltraWideCamera
            } else if backX < switchOverX {
                .builtInWideAngleCamera
            } else {
                .builtInTelephotoCamera
            }
        }
    }

    func attachBackDualLowEnergyCamera(force: Bool = true) {
        attachBackLowEnergyCamera(bestDeviceType: .builtInDualCamera, force: force) { backX, switchOverX in
            if backX < switchOverX {
                .builtInWideAngleCamera
            } else {
                .builtInTelephotoCamera
            }
        }
    }

    func attachBackWideDualLowEnergyCamera(force: Bool = true) {
        attachBackLowEnergyCamera(bestDeviceType: .builtInDualWideCamera,
                                  force: force)
        { backX, switchOverX in
            if backX < switchOverX {
                .builtInUltraWideCamera
            } else {
                .builtInWideAngleCamera
            }
        }
    }

    private func attachBackLowEnergyCamera(
        bestDeviceType: AVCaptureDevice.DeviceType,
        force: Bool,
        getDeviceType: (Float, Float) -> AVCaptureDevice.DeviceType
    ) {
        cameraPosition = .back
        lowEnergyCameraUpdateBackZoom(force: force)
        zoom.level.x = zoom.backX
        guard let bestDevice = AVCaptureDevice.default(bestDeviceType, for: .video, position: .back),
              let lastZoomFactor = bestDevice.virtualDeviceSwitchOverVideoZoomFactors.last
        else {
            return
        }
        let scale = bestDevice.getZoomFactorScale(hasUltraWideCamera: hasUltraWideBackCamera)
        let switchOverX = (Float(truncating: lastZoomFactor) * scale).rounded()
        let deviceType = getDeviceType(zoom.backX, switchOverX)
        guard let device = AVCaptureDevice.default(deviceType, for: .video, position: .back),
              let scene = getSelectedScene()
        else {
            return
        }
        if !force, device == cameraDevice {
            return
        }
        cameraDevice = device
        cameraZoomLevelToXScale = device.getZoomFactorScale(hasUltraWideCamera: hasUltraWideBackCamera)
        (cameraZoomXMinimum, cameraZoomXMaximum) = bestDevice
            .getUIZoomRange(hasUltraWideCamera: hasUltraWideBackCamera)
        attachCameraFinalize(scene: scene, resolver: makeSceneResolver())
    }

    func attachCamera(scene: SettingsScene, position: AVCaptureDevice.Position, resolver: SceneResolver) {
        cameraDevice = preferredCamera(position: position)
        setFocusAfterCameraAttach()
        cameraZoomLevelToXScale = cameraDevice?
            .getZoomFactorScale(hasUltraWideCamera: hasUltraWideCamera(position: position)) ?? 1.0
        (cameraZoomXMinimum, cameraZoomXMaximum) = cameraDevice?
            .getUIZoomRange(hasUltraWideCamera: hasUltraWideCamera(position: position)) ?? (1.0, 1.0)
        cameraPosition = position
        switch position {
        case .back:
            updateBackZoomSwitchTo()
            zoom.level.x = zoom.backX
        case .front:
            updateFrontZoomSwitchTo()
            zoom.level.x = zoom.frontX
        default:
            break
        }
        attachCameraFinalize(scene: scene, resolver: resolver)
    }

    private func attachCameraFinalize(scene: SettingsScene, resolver: SceneResolver) {
        lastAttachCompletedTime = nil
        let isMirrored = getVideoMirroredOnScreen()
        let devices = getBuiltinCameraDevices(scene: scene, sceneDevice: cameraDevice, resolver: resolver)
        let showCameraPreview = updateShowCameraPreview()
        let attachCameraPreview = shouldShowCameraPreview() || database.camera.alwaysAttachCameraPreview
        if attachCameraPreview {
            cameraPreviewView.setDevices(ids: getCameraPreviewDeviceIds(scene: scene,
                                                                        sceneDevice: cameraDevice,
                                                                        resolver: resolver))
        } else {
            cameraPreviewView.setDevices(ids: [])
        }
        let params = VideoUnitAttachParams(
            devices: devices,
            builtinDelay: database.debug.builtinAudioAndVideoDelay,
            cameraPreviewLayers: cameraPreviewView.previewLayers,
            attachCameraPreview: attachCameraPreview,
            showCameraPreview: showCameraPreview,
            externalDisplayPreview: externalDisplayPreview,
            bufferedVideo: nil,
            preferredVideoStabilizationMode: getVideoStabilizationMode(scene: scene),
            ignoreFramesAfterAttachSeconds: getIgnoreFramesAfterAttachSeconds(),
            fillFrame: getFillFrame(scene: scene),
            isLandscapeStreamAndPortraitUi: isLandscapeStreamAndPortraitUi(),
            forceSceneTransition: database.forceSceneSwitchTransition,
            macScreenCaptures: sceneMacScreenCaptures(scene: scene, resolver: resolver),
            attachPhotoShoot: photoShootEnabled || database.camera.alwaysAttachPhotoShoot
        )
        media.attachCamera(
            params: params,
            onSuccess: {
                self.streamPreviewView.isMirrored = isMirrored
                self.externalDisplayStreamPreviewView.isMirrored = isMirrored
                if let x = self.setCameraZoomX(x: self.zoom.level.x) {
                    self.setZoomXWhenInRange(x: x)
                }
                if let device = self.cameraDevice {
                    self.setExposureAndIsoAfterCameraAttach(device: device)
                    self.setWhiteBalanceAfterCameraAttach(device: device)
                    self.updateImageButtonState()
                }
                self.lastAttachCompletedTime = .now
                self.relaxedBitrateStartTime = self.lastAttachCompletedTime
                self.relaxedBitrate = self.database.debug.relaxedBitrate
                self.cameraPreviewView.select(id: devices.getSceneDevice()?.id, isMirrored: isMirrored)
                self.updateCameraPreviewWidgets()
                self.updateCameraPreviewRotation()
                self.updateVideoPreviews()
                self.activatePhotoShoot()
            }
        )
        zoom.xPinch = zoom.level.x
        zoom.hasZoom = true
        updateFrontZoomPresets()
        updateBackZoomPresets()
    }

    private func getIgnoreFramesAfterAttachSeconds() -> Double {
        Double(database.debug.cameraSwitchRemoveBlackish) + database.debug.builtinAudioAndVideoDelay
    }

    private func getIgnoreFramesAfterAttachSecondsReplaceCamera() -> Double {
        if database.forceSceneSwitchTransition {
            Double(database.debug.cameraSwitchRemoveBlackish)
        } else {
            0.0
        }
    }

    func attachBufferedCamera(cameraId: UUID, scene: SettingsScene, resolver: SceneResolver) {
        cameraDevice = nil
        cameraPosition = nil
        streamPreviewView.isMirrored = false
        externalDisplayStreamPreviewView.isMirrored = false
        zoom.hasZoom = false
        cameraPreviewView.setDevices(ids: [])
        media.attachBufferedCamera(
            devices: getBuiltinCameraDevices(scene: scene, sceneDevice: nil, resolver: resolver),
            builtinDelay: database.debug.builtinAudioAndVideoDelay,
            cameraPreviewLayers: cameraPreviewView.previewLayers,
            attachCameraPreview: false,
            showCameraPreview: updateShowCameraPreview(),
            externalDisplayPreview: externalDisplayPreview,
            cameraId: cameraId,
            preferredVideoStabilizationMode: getVideoStabilizationMode(scene: scene),
            ignoreFramesAfterAttachSeconds: getIgnoreFramesAfterAttachSecondsReplaceCamera(),
            fillFrame: getFillFrame(scene: scene),
            isLandscapeStreamAndPortraitUi: isLandscapeStreamAndPortraitUi(),
            forceSceneTransition: database.forceSceneSwitchTransition,
            macScreenCaptures: sceneMacScreenCaptures(scene: scene, resolver: resolver),
            attachPhotoShoot: photoShootEnabled || database.camera.alwaysAttachPhotoShoot,
            onSuccess: {
                self.activatePhotoShoot()
            }
        )
        media.usePendingAfterAttachEffects()
        updateVideoPreviews()
        activeZoomPresetsMayHaveChanged()
    }

    func attachExternalCamera(scene: SettingsScene, resolver: SceneResolver) {
        attachCamera(scene: scene, position: .unspecified, resolver: resolver)
    }

    private func getVideoStabilizationMode(scene: SettingsScene) -> AVCaptureVideoStabilizationMode {
        if scene.overrideVideoStabilizationMode {
            getVideoStabilization(mode: scene.videoStabilizationMode)
        } else {
            getVideoStabilization(mode: database.camera.videoStabilizationMode)
        }
    }

    private func getVideoStabilization(mode: SettingsVideoStabilizationMode)
        -> AVCaptureVideoStabilizationMode
    {
        if #available(iOS 18.0, *) {
            switch mode {
            case .off:
                .off
            case .standard:
                .standard
            case .cinematic:
                .cinematic
            case .cinematicExtendedEnhanced:
                .cinematicExtendedEnhanced
            }
        } else {
            switch mode {
            case .off:
                .off
            case .standard:
                .standard
            case .cinematic:
                .cinematic
            case .cinematicExtendedEnhanced:
                .off
            }
        }
    }

    func setTorch(on: Bool) {
        streamOverlay.isTorchOn = on
        updateTorch()
    }

    func toggleTorch() {
        streamOverlay.isTorchOn.toggle()
        updateTorch()
    }

    func updateTorch() {
        media.setTorchLevel(level: database.torchLevel)
        media.setTorch(on: streamOverlay.isTorchOn)
        remoteControlStateChanged(state: .init(
            torchOn: streamOverlay.isTorchOn,
            torchLevel: database.torchLevel
        ))
    }

    func setTorchLevel(level: Float) {
        media.setTorchLevel(level: level)
        remoteControlStateChanged(state: .init(torchLevel: level))
    }

    func toggleMute() {
        audio.muted.toggle()
        updateMute()
    }

    func setMuted(value: Bool) {
        audio.muted = value
        updateMute()
    }

    func updateMute() {
        media.setMute(on: audio.muted)
        if isWatchLocal() {
            sendIsMutedToWatch(isMuteOn: audio.muted)
        }
        updateTextEffects(now: .now, timestamp: .now)
        forceUpdateTextEffects()
        remoteControlStateChanged(state: .init(muted: audio.muted))
    }

    private func makeFlameRedToast() {
        makeToast(title: flameRedMessage, subTitle: flameRedSubMessage, vibrate: true)
    }

    func startMotionDetection() {
        motionManager.stopDeviceMotionUpdates()
        manualFocusMotionAttitude = nil
        motionManager.deviceMotionUpdateInterval = 0.2
        motionManager.startDeviceMotionUpdates(to: OperationQueue.main) { data, _ in
            guard let data else {
                return
            }
            let attitude = data.attitude
            if self.manualFocusMotionAttitude == nil {
                self.manualFocusMotionAttitude = attitude
            }
            if diffAngles(attitude.pitch, self.manualFocusMotionAttitude!.pitch) > 10 {
                self.setAutoFocus()
            } else if diffAngles(attitude.roll, self.manualFocusMotionAttitude!.roll) > 10 {
                self.setAutoFocus()
            } else if diffAngles(attitude.yaw, self.manualFocusMotionAttitude!.yaw) > 10 {
                self.setAutoFocus()
            }
        }
    }

    func stopMotionDetection() {
        motionManager.stopDeviceMotionUpdates()
    }

    func reloadCameraLevel() {
        if showingCameraLevel {
            cameraLevel.start(portrait: stream.portrait)
        } else {
            cameraLevel.stop()
        }
    }

    func preferredCamera(position: AVCaptureDevice.Position) -> AVCaptureDevice? {
        if let scene = findEnabledScene(id: sceneSelector.selectedSceneId) {
            if position == .back {
                AVCaptureDevice(uniqueID: scene.videoSource.backCameraId)
            } else if position == .front {
                AVCaptureDevice(uniqueID: scene.videoSource.frontCameraId)
            } else {
                AVCaptureDevice(uniqueID: scene.videoSource.externalCameraId)
            }
        } else {
            nil
        }
    }

    func isShowingStatusCamera() -> Bool {
        database.display.show.cameras && !isChatPhone()
    }

    func isShowingStatusMic() -> Bool {
        database.display.show.microphone && !isChatPhone()
    }

    func isShowingStatusAudioLevel() -> Bool {
        database.display.show.audioLevel && !isChatPhone()
    }

    func isShowingStatusEvents() -> Bool {
        database.display.show.events && isEventsConfigured()
    }

    func isShowingStatusViewers() -> Bool {
        database.display.show.viewers && !statusTopLeft.streamingPlatformStatuses.isEmpty
    }

    private func statusStreamText() -> String {
        let proto = stream.protocolString()
        let resolution = currentResolution ?? stream.resolutionString()
        let codec = stream.codecString()
        let rateControl = stream.rateControlString()
        let bitrate = stream.bitrateString()
        let audioCodec = stream.audioCodecString()
        let audioBitrate = stream.audioBitrateString()
        let fps = if lowLightBoost {
            "\(currentFps ?? stream.fps) LLB"
        } else {
            String(currentFps ?? stream.fps)
        }
        return """
        \(stream.name) (\(resolution), \(fps), \(proto), \(codec) \(rateControl) \(bitrate), \
        \(audioCodec) \(audioBitrate))
        """
    }

    func updateStatusStreamText() {
        let status = statusStreamText()
        if status != statusTopLeft.streamText {
            statusTopLeft.streamText = status
        }
    }

    private func updateStatusEventsText() {
        let status = if !isEventsConfigured() {
            String(localized: "Not configured")
        } else if isRemoteControlChatAndEvents(platform: nil) {
            if isRemoteControlStreamerConnected() {
                String(localized: "Connected (remote control)")
            } else {
                String(localized: "Disconnected (remote control)")
            }
        } else {
            if isEventsConnected() {
                String(localized: "Connected")
            } else {
                String(localized: "Disconnected")
            }
        }
        if status != statusTopLeft.statusEventsText {
            statusTopLeft.statusEventsText = status
        }
    }

    func statusViewersText() -> String {
        if isViewersConfigured() {
            statusTopLeft.numberOfViewersCompact
        } else {
            String(localized: "Not configured")
        }
    }

    func isShowingStatusAdsRemainingTimer() -> Bool {
        statusTopRight.adsRemainingTimerStatus != noValue
    }

    func isShowingStatusIngests() -> Bool {
        database.display.show.ingests && isIngestsConfigured()
    }

    func isIngestsConfigured() -> Bool {
        rtmpServerEnabled()
            || srtlaServerEnabled()
            || ristServerEnabled()
            || !ingests.rtsp.isEmpty
            || whipServerEnabled()
            || !ingests.whep.isEmpty
            || !ingests.mobcam.isEmpty
            || !ingests.srt.isEmpty
    }

    func isShowingStatusMoblink() -> Bool {
        database.display.show.moblink && isAnyMoblinkConfigured()
    }

    func isAnyMoblinkConfigured() -> Bool {
        isMoblinkRelayConfigured() || isMoblinkStreamerConfigured()
    }

    func isShowingStatusDjiDevices() -> Bool {
        database.display.show.djiDevices && statusTopRight.djiDevicesStatus != noValue
    }

    func isShowingStatusBitrate() -> Bool {
        database.display.show.speed && isLive
    }

    func isShowingStatusStreamUptime() -> Bool {
        database.display.show.uptime && isLive
    }

    func isShowingStatusBonding() -> Bool {
        database.display.show.bonding && isStatusBondingActive()
    }

    func isStatusBondingActive() -> Bool {
        stream.isBonding() && isLive
    }

    func isShowingStatusBondingRtts() -> Bool {
        database.display.show.bondingRtts && isStatusBondingRttsActive()
    }

    func isStatusBondingRttsActive() -> Bool {
        stream.isBonding() && isLive
    }

    func isShowingStatusReplay() -> Bool {
        stream.replay.enabled && !isChatPhone()
    }

    func isShowingStatusCatPrinter() -> Bool {
        database.display.show.catPrinter && isAnyCatPrinterConfigured()
    }

    func isShowingStatusWorkoutDevice() -> Bool {
        database.display.show.workoutDevice && isAnyWorkoutDeviceConfigured()
    }

    func isShowingStatusFixedHorizon() -> Bool {
        if isChatPhone() {
            false
        } else if let scene = getSelectedScene() {
            isFixedHorizonEnabled(scene: scene)
        } else {
            false
        }
    }

    func isShowingStatusCpu() -> Bool {
        database.display.show.systemMonitor
    }

    func setBlurFaces(on: Bool) {
        database.face.blurFaces = on
        setFilterQuickButton(type: .blurFaces, on: on)
        updateFaceFilterSettings()
        if on {
            makeToastIfNoFaceEffectsVideoSource()
        }
    }

    func toggleBlurFaces() {
        database.face.blurFaces.toggle()
        toggleFilterQuickButton(type: .blurFaces)
        updateFaceFilterSettings()
        if database.face.blurFaces {
            makeToastIfNoFaceEffectsVideoSource()
        }
    }

    func toggleBlurText() {
        database.face.blurText.toggle()
        toggleFilterQuickButton(type: .blurText)
        updateFaceFilterSettings()
        if database.face.blurText {
            makeToastIfNoFaceEffectsVideoSource()
        }
    }

    func setPrivacy(on: Bool) {
        database.face.blurBackground = on
        setFilterQuickButton(type: .privacy, on: on)
        updateFaceFilterSettings()
        if on {
            makeToastIfNoFaceEffectsVideoSource()
        }
    }

    func togglePrivacy() {
        database.face.blurBackground.toggle()
        toggleFilterQuickButton(type: .privacy)
        updateFaceFilterSettings()
        if database.face.blurBackground {
            makeToastIfNoFaceEffectsVideoSource()
        }
    }

    func setMoblinInMouth(on: Bool) {
        database.face.showMoblin = on
        setFilterQuickButton(type: .moblinInMouth, on: on)
        updateFaceFilterSettings()
        if on {
            makeToastIfNoFaceEffectsVideoSource()
        }
    }

    func toggleMoblinInMouth() {
        database.face.showMoblin.toggle()
        toggleFilterQuickButton(type: .moblinInMouth)
        updateFaceFilterSettings()
        if database.face.showMoblin {
            makeToastIfNoFaceEffectsVideoSource()
        }
    }

    func handleWorkout(stats: WatchProtocolWorkoutStats) {
        if let heartRate = stats.heartRate {
            heartRates[""] = heartRate
        }
        if let activeEnergyBurned = stats.activeEnergyBurned {
            workoutActiveEnergyBurned = activeEnergyBurned
        }
        if let distance = stats.distance {
            workoutDistance = distance
        }
        if let stepCount = stats.stepCount {
            workoutStepCount = stepCount
        }
        if let power = stats.power {
            workoutPower = power
        }
        if let cyclingPower = stats.cyclingPower {
            setCyclingPower(cyclingPower, source: .watch)
        }
        if let cyclingCadence = stats.cyclingCadence {
            setCyclingCadence(cyclingCadence, source: .watch)
        }
    }
}

extension Model {
    func toggleDrawOnStream() {
        showDrawOnStream.toggle()
        drawOnStreamUpdateButtonState()
    }

    func drawOnStreamLineComplete() {
        drawOnStreamEffect.updateOverlay(
            videoSize: media.getCanvasSize(),
            size: drawOnStreamSize,
            lines: drawOnStream.lines,
            mirror: isFrontCameraMirroredOnScreenOnly()
        )
        media.registerEffect(drawOnStreamEffect)
        drawOnStreamUpdateButtonState()
    }

    func drawOnStreamWipe() {
        drawOnStream.lines = []
        drawOnStreamEffect.updateOverlay(
            videoSize: media.getCanvasSize(),
            size: drawOnStreamSize,
            lines: drawOnStream.lines,
            mirror: isFrontCameraMirroredOnScreenOnly()
        )
        media.unregisterEffect(drawOnStreamEffect)
        drawOnStreamUpdateButtonState()
    }

    func drawOnStreamUndo() {
        guard !drawOnStream.lines.isEmpty else {
            return
        }
        drawOnStream.lines.removeLast()
        drawOnStreamEffect.updateOverlay(
            videoSize: media.getCanvasSize(),
            size: drawOnStreamSize,
            lines: drawOnStream.lines,
            mirror: isFrontCameraMirroredOnScreenOnly()
        )
        if drawOnStream.lines.isEmpty {
            media.unregisterEffect(drawOnStreamEffect)
        }
        drawOnStreamUpdateButtonState()
    }

    private func drawOnStreamUpdateButtonState() {
        setQuickButton(type: .draw, isOn: showDrawOnStream || !drawOnStream.lines.isEmpty)
    }
}

extension Model: AlertsEffectDelegate {
    nonisolated func alertsMakeErrorToast(title: String) {
        makeErrorToastMain(title: title)
    }

    func alertsMakeTwitchSegments(text: String,
                                  fragments: [TwitchEventSubMessageFragment],
                                  bits: String?) -> [ChatPostSegment]
    {
        makeTwitchAlertSegments(text: text, fragments: fragments, bits: bits)
    }

    func alertsMakeKickSegments(text: String) -> [ChatPostSegment] {
        kickPusher?.makeChatPostSegments(content: text) ?? makeChatPostTextSegments(text: text)
    }

    func alertsTtsMonsterApiToken() -> String {
        database.chat.ttsMonster.apiToken
    }

    func alertsElevenLabsApiKey() -> String {
        database.chat.elevenLabs.apiKey
    }
}

extension Model: UIDocumentPickerDelegate {
    func documentPicker(_: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        guard let url = urls.first else {
            return
        }
        DispatchQueue.main.async {
            self.onDocumentPickerUrl?(url)
        }
    }
}

extension Model: FaxReceiverDelegate {
    func faxReceiverPrint(image: CIImage) {
        printAllCatPrinters(image: image)
    }
}
