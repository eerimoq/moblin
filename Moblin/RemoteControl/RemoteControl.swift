import AVFoundation
import CoreLocation
import CryptoKit
import Foundation
import WeatherKit

let remoteControlApiVersion = "0.1"
let remoteControlStartStatsFilterAllEnabled = RemoteControlStartStatsFilter(
    weather: true,
    geography: true,
    gForce: true
)

class RemoteControlStartStatusFilter: Codable {
    var topRight: Bool = true
}

struct RemoteControlStartStatsFilter: Codable {
    var weather: Bool?
    var geography: Bool?
    var gForce: Bool?
}

enum RemoteControlRequest: Codable {
    case getStatus
    case getSettings
    case setRecord(on: Bool)
    case setLive(on: Bool)
    case setPreviewStream(on: Bool)
    case setZoom(x: Float)
    case setZoomPreset(id: UUID)
    case setMute(on: Bool)
    case setStealthMode(on: Bool)
    case setTorch(on: Bool, level: Float?)
    case setDebugLogging(on: Bool)
    case setStream(id: UUID)
    case setScene(id: UUID)
    case setAutoSceneSwitcher(id: UUID?)
    case setBitratePreset(id: UUID)
    case setMic(id: String)
    case setTalkbackMic(id: String)
    case setSrtConnectionPriority(id: UUID, priority: Int, enabled: Bool)
    case setSrtConnectionPrioritiesEnabled(enabled: Bool)
    case reloadBrowserWidgets
    case twitchEventSubNotification(message: String)
    case startPreview
    case stopPreview
    case chatMessages(history: Bool, messages: [RemoteControlChatMessage])
    case setRemoteSceneSettings(data: RemoteControlRemoteSceneSettings)
    case setRemoteSceneData(data: RemoteControlRemoteSceneData)
    case instantReplay
    case saveReplay
    case startStatus(interval: Int, filter: RemoteControlStartStatusFilter)
    case stopStatus
    case getScoreboardSports
    case setScoreboardSport(sportId: String)
    case updateScoreboard(config: RemoteControlScoreboardMatchConfig)
    case toggleScoreboardClock
    case setScoreboardDuration(minutes: Int)
    case setScoreboardClock(time: String)
    case whip(url: String, method: String, headers: [SettingsHttpHeader], body: Data)
    case setFilter(filter: RemoteControlFilter, on: Bool)
    case triggerReaction(reaction: RemoteControlReaction)
    case moveToGimbalPreset(id: UUID)
    case setGimbalTracking(on: Bool)
    case setGimbalMovement(x: Float, y: Float)
    case animateGimbal(motion: SettingsGimbalMotion)
    case saveGimbalPreset
    case getGolfScoreboard
    case updateGolfScoreboard(data: RemoteControlGolfScoreboard)
    case importSettings(data: Data)
    case startStats(filter: RemoteControlStartStatsFilter?)
    case stopStats
    case startMacro(id: UUID)
    case stopMacro(id: UUID)
    case sendMessage(name: String?, text: String)
    case music(command: RemoteControlMusicCommand)
    case tip(name: String, message: String, kind: RemoteControlTipKind, requestId: String)
    case getScenes
    case getWidgets(secrets: Bool)
    case createScene(scene: RemoteControlJsonValue)
    case updateScene(scene: RemoteControlJsonValue)
    case patchScene(id: UUID, patch: RemoteControlJsonValue)
    case deleteScene(id: UUID)
    case createWidget(widget: RemoteControlJsonValue, sceneIds: [UUID], secrets: Bool)
    case updateWidget(widget: RemoteControlJsonValue, secrets: Bool)
    case patchWidget(id: UUID, patch: RemoteControlJsonValue, secrets: Bool)
    case deleteWidget(id: UUID)
    case getStream(id: UUID, secrets: Bool)
    case createStream(stream: RemoteControlJsonValue, secrets: Bool)
    case updateStream(stream: RemoteControlJsonValue, secrets: Bool)
    case patchStream(id: UUID, patch: RemoteControlJsonValue, secrets: Bool)
    case deleteStream(id: UUID)
    case getChat(secrets: Bool)
    case updateChat(chat: RemoteControlJsonValue, secrets: Bool)
    case patchChat(patch: RemoteControlJsonValue, secrets: Bool)
    case getMacros
    case createMacro(macro: RemoteControlJsonValue)
    case updateMacro(macro: RemoteControlJsonValue)
    case deleteMacro(id: UUID)
    case setMacrosOrder(ids: [UUID])
    case patchMacro(id: UUID, patch: RemoteControlJsonValue)
    case getAudio
    case updateAudio(audio: RemoteControlJsonValue)
    case patchAudio(patch: RemoteControlJsonValue)
    case getDisplay
    case updateDisplay(display: RemoteControlJsonValue)
    case patchDisplay(patch: RemoteControlJsonValue)
    case getCamera
    case updateCamera(camera: RemoteControlJsonValue)
    case patchCamera(patch: RemoteControlJsonValue)
    case getLocation(secrets: Bool)
    case updateLocation(location: RemoteControlJsonValue, secrets: Bool)
    case patchLocation(patch: RemoteControlJsonValue, secrets: Bool)
    case resetLocationData(split: Bool)
    case getIngests(secrets: Bool)
    case updateIngests(ingests: RemoteControlJsonValue, secrets: Bool)
    case patchIngests(patch: RemoteControlJsonValue, secrets: Bool)
    case getAlertsMediaGallery
    case getVideoSources
    case getEditorOptions
    case setScoreboardPlayers(players: [SettingsWidgetScoreboardPlayer])
    case getVideoSourceSnapshot(id: UUID)
    case setMoblinCloudAlertsWidget(id: UUID?)
    case setMoblinCloudWheelOfLuckWidget(id: UUID?)
    case setTipsAlertsWidget(id: UUID?)
    case setTipsWheelOfLuckWidget(id: UUID?)
    case setTipsMediaShareWidget(id: UUID?)
    case skipMediaShare
    case showTally(message: String, background: RgbColor, foreground: RgbColor)
    case hideTally
    case platformAction(platform: RemoteControlPlatform, action: RemoteControlPlatformAction)
}

enum RemoteControlPlatform: String, Codable {
    case twitch
    case kick
}

enum RemoteControlPlatformAction: Codable {
    case createPoll(title: String, options: [String], duration: Int)
    case createPrediction(title: String, options: [String], duration: Int)
    case raid(channel: String)
    case runCommercial(duration: Int)
    case sendAnnouncement(message: String, color: String)
    case setSlowMode(duration: Int?)
    case setFollowersOnly(duration: Int?)
    case setSubscribersOnly(on: Bool)
    case setEmotesOnly(on: Bool)
    case setShowViewCount(on: Bool)
    case ban(user: String, reason: String?)
    case timeout(user: String, duration: Int)
    case unban(user: String)
    case mod(user: String)
    case unmod(user: String)
    case vip(user: String)
    case unvip(user: String)
}

enum RemoteControlPlatformActionResult: String, Codable {
    case ok
    case notLoggedIn
    case refused

    init(response: NetworkResponse<some Any>) {
        switch response {
        case .success:
            self = .ok
        case .authError:
            self = .notLoggedIn
        case .error:
            self = .refused
        }
    }
}

enum RemoteControlTipKind: Codable {
    case message(amount: String, currency: String)
    case effect(sound: String)
    case wheelOfLuck(count: Int)
    case mediaShare(source: RemoteControlMediaShareSource, duration: Int)
}

enum RemoteControlMediaShareSource: Codable {
    case youTube(videoId: String, start: Int)
    case twitchClip(slug: String)
}

enum RemoteControlResponse: Codable {
    case getStatus(
        general: RemoteControlStatusGeneral?,
        topLeft: RemoteControlStatusTopLeft,
        topRight: RemoteControlStatusTopRight
    )
    case getSettings(data: RemoteControlSettings)
    case getScoreboardSports(names: [String])
    case whip(status: Int, headers: [SettingsHttpHeader], body: Data)
    case getGolfScoreboard(data: RemoteControlGolfScoreboard)
    case music(status: RemoteControlMusicStatus)
    case musicFind(song: RemoteControlMusicFoundSong?)
    case getScenes(scenes: [SettingsScene])
    case getWidgets(widgets: [SettingsWidget])
    case getStream(stream: SettingsStream)
    case getChat(chat: SettingsChat)
    case getMacros(macros: [SettingsMacrosMacro])
    case getAudio(audio: SettingsAudio)
    case getDisplay(display: SettingsDisplay)
    case getCamera(camera: SettingsCamera)
    case getLocation(location: SettingsLocation)
    case getIngests(ingests: RemoteControlIngests)
    case getAlertsMediaGallery(gallery: SettingsAlertsMediaGallery)
    case getVideoSources(videoSources: [RemoteControlVideoSource])
    case getEditorOptions(options: RemoteControlEditorOptions)
    case getVideoSourceSnapshot(image: Data?)
    case platformAction(result: RemoteControlPlatformActionResult)
}

enum RemoteControlEvent: Codable {
    case state(data: RemoteControlState)
    case log(entry: String)
    case status(general: RemoteControlStatusGeneral?,
                topLeft: RemoteControlStatusTopLeft?,
                topRight: RemoteControlStatusTopRight?)
    case scoreboard(config: RemoteControlScoreboardMatchConfig)
    case golfScoreboard(data: RemoteControlGolfScoreboard)
    case stats(data: RemoteControlStats)
    case wheelOfLuck(wheel: RemoteControlWheelOfLuck?)
    case icon(id: String)
    case mediaShare(state: RemoteControlMediaShareState)
    case live(on: Bool)
}

enum RemoteControlStreamerRequest: Codable {
    case getPlaces(offset: Int)
    case createPlace(
        name: String,
        latitude: Double,
        longitude: Double,
        date: String?,
        endDate: String?,
        public: Bool,
        countryCode: String?
    )
    case updatePlace(
        id: String,
        name: String,
        latitude: Double,
        longitude: Double,
        date: String?,
        endDate: String?,
        public: Bool
    )
    case deletePlace(id: String)
}

enum RemoteControlStreamerResponse: Codable {
    case getPlaces(places: [RemoteControlPlace], more: Bool, current: RemoteControlPlace?)
    case error(message: String)
}

struct RemoteControlPlace: Codable, Equatable, Identifiable {
    var id: String
    var name: String
    var latitude: Double
    var longitude: Double
    var date: String?
    var endDate: String?
    var `public`: Bool
}

enum RemoteControlMediaShareState: Codable {
    case unavailable
    case idle(lastEnded: RemoteControlMediaShareEnded?)
    case playing(requestId: String)
}

struct RemoteControlMediaShareEnded: Codable {
    let requestId: String
    let reason: RemoteControlMediaShareEndedReason
}

enum RemoteControlMediaShareEndedReason: Codable {
    case finished
    case skipped
    case failedToStart
    case timedOut
}

struct RemoteControlWheelOfLuckOption: Codable, Equatable {
    var text: String
    var weight: Int
}

struct RemoteControlWheelOfLuck: Codable, Equatable {
    var options: [RemoteControlWheelOfLuckOption]
}

struct RemoteControlStats: Codable {
    var date: Date
    var timeZone: String
    var speed: Double
    var averageSpeed: Double
    var altitude: Double
    var latitude: Double?
    var longitude: Double?
    var distance: Double
    var splitDistance: Double
    var slopePercent: Double
    var altitudeAscent: Double
    var altitudeDescent: Double
    var splitAltitudeAscent: Double
    var splitAltitudeDescent: Double
    var temperature: Double?
    var feelsLikeTemperature: Double?
    var windSpeed: Double?
    var windGust: Double?
    var windDirection: Double?
    var humidity: Double?
    var condition: String?
    var isDaylight: Bool?
    var country: String?
    var countryFlag: String?
    var state: String?
    var area: String?
    var city: String?
    var neighborhood: String?
    var heartRates: [String: Int?]
    var activeEnergyBurned: Int?
    var workoutDistance: Int?
    var power: Int?
    var stepCount: Int?
    var cyclingPower: Int
    var cyclingCadence: Int
    var cyclingSpeed: Double
    var gForce: GForce?
}

struct RemoteControlChatHighlight: Codable {
    let kind: ChatHighlightKind
    let barColor: RgbColor
    let image: String
    let titleSegments: [ChatPostSegment]?
}

struct RemoteControlChatMessage: Codable {
    let id: Int
    let platform: Platform
    let messageId: String?
    let displayName: String?
    let user: String?
    let userId: String?
    let userColor: RgbColor?
    let userBadges: [URL]
    let segments: [ChatPostSegment]
    let timestamp: String
    let isAction: Bool
    let isModerator: Bool
    let isSubscriber: Bool
    let isOwner: Bool
    let bits: String?
    let highlight: RemoteControlChatHighlight?
    let isFromOtherChannel: Bool?
}

enum RemoteControlMusicCommand: Codable {
    case status
    case play
    case pause
    case add(title: String, user: String?, requestId: String?)
    case find(title: String)
    case clear
    case remove(id: String)
    case select(id: String)
}

struct RemoteControlMusicSong: Codable {
    var id: String
    var title: String
    var artist: String?
    var duration: Int?
    var user: String?
}

struct RemoteControlMusicFoundSong: Codable {
    var id: String
    var title: String
    var artist: String?
    var duration: Int?
}

struct RemoteControlMusicStatus: Codable {
    var playing: Bool
    var currentSongIndex: Int?
    var songs: [RemoteControlMusicSong]
    var songNotFound: Bool?
}

enum RemoteControlReaction: Codable, CaseIterable {
    case fireworks
    case balloons
    case hearts
    case confetti
    case lasers
    case rain
    case glasses
    case sparkle
    case pope
    case pizzaChef
    case clown
    case poop
    case dragon
    case megaCook
    case swarmIt

    func toSettings() -> SettingsReaction {
        switch self {
        case .fireworks:
            .fireworks
        case .balloons:
            .balloons
        case .hearts:
            .hearts
        case .confetti:
            .confetti
        case .lasers:
            .lasers
        case .rain:
            .rain
        case .glasses:
            .glasses
        case .sparkle:
            .sparkle
        case .pope:
            .pope
        case .pizzaChef:
            .pizzaChef
        case .clown:
            .clown
        case .poop:
            .poop
        case .dragon:
            .dragon
        case .megaCook:
            .megaCook
        case .swarmIt:
            .swarmIt
        }
    }
}

enum RemoteControlFilter: Codable, CaseIterable {
    case pixellate
    case movie
    case grayScale
    case sepia
    case triple
    case twin
    case fourThree
    case crt
    case pinch
    case whirlpool
    case poll
    case blurFaces
    case privacy
    case beauty
    case moblinInMouth
    case cameraMan

    init?(type: SettingsQuickButtonType) {
        switch type {
        case .pixellate:
            self = .pixellate
        case .movie:
            self = .movie
        case .grayScale:
            self = .grayScale
        case .sepia:
            self = .sepia
        case .triple:
            self = .triple
        case .twin:
            self = .twin
        case .fourThree:
            self = .fourThree
        case .crt:
            self = .crt
        case .pinch:
            self = .pinch
        case .whirlpool:
            self = .whirlpool
        case .poll:
            self = .poll
        case .blurFaces:
            self = .blurFaces
        case .privacy:
            self = .privacy
        case .beauty:
            self = .beauty
        case .moblinInMouth:
            self = .moblinInMouth
        case .cameraMan:
            self = .cameraMan
        default:
            return nil
        }
    }

    func toSettings() -> SettingsQuickButtonType {
        switch self {
        case .pixellate:
            .pixellate
        case .movie:
            .movie
        case .grayScale:
            .grayScale
        case .sepia:
            .sepia
        case .triple:
            .triple
        case .twin:
            .twin
        case .fourThree:
            .fourThree
        case .crt:
            .crt
        case .pinch:
            .pinch
        case .whirlpool:
            .whirlpool
        case .poll:
            .poll
        case .blurFaces:
            .blurFaces
        case .privacy:
            .privacy
        case .beauty:
            .beauty
        case .moblinInMouth:
            .moblinInMouth
        case .cameraMan:
            .cameraMan
        }
    }

    func toString() -> String {
        switch self {
        case .pixellate:
            String(localized: "Pixellate")
        case .movie:
            String(localized: "Movie")
        case .grayScale:
            String(localized: "Gray scale")
        case .sepia:
            String(localized: "Sepia")
        case .triple:
            String(localized: "Triple")
        case .twin:
            String(localized: "Twin")
        case .fourThree:
            String(localized: "4:3")
        case .crt:
            String(localized: "CRT")
        case .pinch:
            String(localized: "Pinch")
        case .whirlpool:
            String(localized: "Whirlpool")
        case .poll:
            String(localized: "Poll")
        case .blurFaces:
            String(localized: "Blur faces")
        case .privacy:
            String(localized: "Blur background")
        case .beauty:
            String(localized: "Beauty")
        case .moblinInMouth:
            String(localized: "Moblin in mouth")
        case .cameraMan:
            String(localized: "Camera man")
        }
    }
}

struct RemoteControlRemoteSceneSettings: Codable, Equatable {
    var scenes: [RemoteControlRemoteSceneSettingsScene]
    var widgets: [RemoteControlRemoteSceneSettingsWidget]
    var selectedSceneId: UUID?

    init(scenes: [SettingsScene], widgets: [SettingsWidget], selectedSceneId: UUID?) {
        self.scenes = scenes.map { RemoteControlRemoteSceneSettingsScene(scene: $0) }
        self.widgets = []
        for widget in widgets {
            guard let widget = RemoteControlRemoteSceneSettingsWidget(widget: widget) else {
                continue
            }
            self.widgets.append(widget)
        }
        self.selectedSceneId = selectedSceneId
    }

    func toSettings() -> ([SettingsScene], [SettingsWidget], UUID?) {
        let scenes = scenes.map { $0.toSettings() }
        let widgets = widgets.map { $0.toSettings() }
        return (scenes, widgets, selectedSceneId)
    }
}

struct RemoteControlRemoteSceneSettingsScene: Codable, Equatable {
    var id: UUID
    var widgets: [RemoteControlRemoteSceneSettingsSceneWidget]

    init(scene: SettingsScene) {
        id = scene.id
        widgets = scene.widgets.map { RemoteControlRemoteSceneSettingsSceneWidget(widget: $0) }
    }

    func toSettings() -> SettingsScene {
        let scene = SettingsScene(name: "")
        scene.id = id
        scene.widgets = widgets.map { $0.toSettings() }
        return scene
    }
}

struct RemoteControlRemoteSceneSettingsSceneWidgetLayout: Codable, Equatable {
    let x: Double
    let y: Double
    let size: Double
    let alignment: SettingsAlignment
    var cropX: Double?
    var cropY: Double?
    var cropWidth: Double?
    var cropHeight: Double?
}

struct RemoteControlRemoteSceneSettingsSceneWidget: Codable, Equatable {
    let id: UUID
    let layout: RemoteControlRemoteSceneSettingsSceneWidgetLayout

    init(widget: SettingsSceneWidget) {
        id = widget.widgetId
        layout = RemoteControlRemoteSceneSettingsSceneWidgetLayout(x: widget.layout.x,
                                                                   y: widget.layout.y,
                                                                   size: widget.layout.size,
                                                                   alignment: widget.layout.alignment,
                                                                   cropX: widget.layout.crop.x,
                                                                   cropY: widget.layout.crop.y,
                                                                   cropWidth: widget.layout.crop.width,
                                                                   cropHeight: widget.layout.crop.height)
    }

    func toSettings() -> SettingsSceneWidget {
        let widget = SettingsSceneWidget(widgetId: id)
        widget.layout.x = layout.x
        widget.layout.y = layout.y
        widget.layout.size = layout.size
        widget.layout.alignment = layout.alignment
        widget.layout.crop = .init(x: layout.cropX ?? 0,
                                   y: layout.cropY ?? 0,
                                   width: layout.cropWidth ?? 1,
                                   height: layout.cropHeight ?? 1)
        return widget
    }
}

struct RemoteControlRemoteSceneSettingsWidget: Codable, Equatable {
    let id: UUID
    let enabled: Bool
    let type: RemoteControlRemoteSceneSettingsWidgetType

    init?(widget: SettingsWidget) {
        id = widget.id
        enabled = widget.enabled
        switch widget.type {
        case .browser:
            guard widget.browser.source == .url else {
                return nil
            }
            type = .browser(data: RemoteControlRemoteSceneSettingsWidgetTypeBrowser(browser: widget.browser))
        case .image:
            return nil
        case .text:
            type = .text(data: RemoteControlRemoteSceneSettingsWidgetTypeText(text: widget.text))
        case .map:
            type = .map(data: RemoteControlRemoteSceneSettingsWidgetTypeMap(map: widget.map))
        case .scene:
            type = .scene(data: RemoteControlRemoteSceneSettingsWidgetTypeScene(scene: widget.scene))
        case .slideshow:
            return nil
        case .qrCode:
            return nil
        case .alerts:
            return nil
        case .videoSource:
            return nil
        case .scoreboard:
            return nil
        case .vTuber:
            return nil
        case .pngTuber:
            return nil
        case .snapshot:
            return nil
        case .chat:
            return nil
        case .chatEmoteCombo:
            return nil
        case .wheelOfLuck:
            return nil
        case .bingoCard:
            return nil
        case .pomodoroTimer:
            return nil
        }
    }

    func toSettings() -> SettingsWidget {
        let widget = SettingsWidget(name: "")
        widget.id = id
        widget.enabled = enabled
        switch type {
        case let .browser(data):
            widget.type = .browser
            widget.browser = data.toSettings()
        case let .text(data):
            widget.type = .text
            widget.text = data.toSettings()
        case let .map(data):
            widget.type = .map
            widget.map = data.toSettings()
        case let .scene(data):
            widget.type = .scene
            widget.scene = data.toSettings()
        }
        return widget
    }
}

enum RemoteControlRemoteSceneSettingsWidgetType: Codable, Equatable {
    case browser(data: RemoteControlRemoteSceneSettingsWidgetTypeBrowser)
    case text(data: RemoteControlRemoteSceneSettingsWidgetTypeText)
    case map(data: RemoteControlRemoteSceneSettingsWidgetTypeMap)
    case scene(data: RemoteControlRemoteSceneSettingsWidgetTypeScene)
}

struct RemoteControlRemoteSceneSettingsWidgetTypeBrowser: Codable, Equatable {
    let url: String
    let width: Int
    let height: Int
    var matchSceneSize: Bool?
    let mode: SettingsWidgetBrowserMode
    let fps: Float
    let styleSheet: String

    init(browser: SettingsWidgetBrowser) {
        url = browser.url
        width = browser.width
        height = browser.height
        matchSceneSize = browser.matchSceneSize
        mode = browser.mode
        fps = browser.baseFps
        styleSheet = browser.styleSheet
    }

    func toSettings() -> SettingsWidgetBrowser {
        let browser = SettingsWidgetBrowser()
        browser.url = url
        browser.width = width
        browser.height = height
        browser.matchSceneSize = matchSceneSize ?? false
        browser.mode = mode
        browser.baseFps = fps
        browser.styleSheet = styleSheet
        return browser
    }
}

struct RemoteControlRemoteSceneSettingsWidgetTypeText: Codable, Equatable {
    let formatString: String
    let backgroundColor: RgbColor
    let clearBackgroundColor: Bool
    let foregroundColor: RgbColor
    let clearForegroundColor: Bool
    let fontSize: Int
    let fontFamily: String?
    let fontStyle: String?
    let fontDesign: SettingsFontDesign
    let fontWeight: SettingsFontWeight
    let fontMonospacedDigits: Bool
    let horizontalAlignment: RemoteControlRemoteSceneSettingsHorizontalAlignment
    let delay: Double

    init(text: SettingsWidgetText) {
        formatString = text.formatString
        backgroundColor = text.backgroundColor
        clearBackgroundColor = text.clearBackgroundColor
        foregroundColor = text.foregroundColor
        clearForegroundColor = text.clearForegroundColor
        fontSize = text.fontSize
        fontFamily = text.font.family
        fontStyle = text.font.style
        fontDesign = text.fontDesign
        fontWeight = text.fontWeight
        fontMonospacedDigits = text.fontMonospacedDigits
        horizontalAlignment = .init(alignment: text.horizontalAlignment)
        delay = text.delay
    }

    func toSettings() -> SettingsWidgetText {
        let text = SettingsWidgetText()
        text.formatString = formatString
        text.backgroundColor = backgroundColor
        text.clearBackgroundColor = clearBackgroundColor
        text.foregroundColor = foregroundColor
        text.clearForegroundColor = clearForegroundColor
        text.fontSize = fontSize
        text.font = SettingsFont(family: fontFamily, style: fontStyle ?? "")
        text.fontDesign = fontDesign
        text.fontWeight = fontWeight
        text.fontMonospacedDigits = fontMonospacedDigits
        text.horizontalAlignment = horizontalAlignment.toSettings()
        text.delay = delay
        return text
    }
}

enum RemoteControlRemoteSceneSettingsHorizontalAlignment: Codable, Equatable {
    case leading
    case trailing
    case center

    init(alignment: SettingsHorizontalAlignment) {
        switch alignment {
        case .leading:
            self = .leading
        case .trailing:
            self = .trailing
        case .center:
            self = .center
        }
    }

    func toSettings() -> SettingsHorizontalAlignment {
        switch self {
        case .leading:
            .leading
        case .trailing:
            .trailing
        case .center:
            .center
        }
    }
}

struct RemoteControlRemoteSceneSettingsWidgetTypeMap: Codable, Equatable {
    let northUp: Bool

    init(map: SettingsWidgetMap) {
        northUp = map.northUp
    }

    func toSettings() -> SettingsWidgetMap {
        let map = SettingsWidgetMap()
        map.northUp = northUp
        return map
    }
}

private let noSceneId = UUID(uuidString: "00000000-0000-0000-0000-000000000000")!

struct RemoteControlRemoteSceneSettingsWidgetTypeScene: Codable, Equatable {
    let sceneId: UUID

    init(scene: SettingsWidgetScene) {
        sceneId = scene.sceneId ?? noSceneId
    }

    func toSettings() -> SettingsWidgetScene {
        let scene = SettingsWidgetScene()
        scene.sceneId = sceneId == noSceneId ? nil : sceneId
        return scene
    }
}

struct RemoteControlRemoteSceneData: Codable {
    var textStats: RemoteControlRemoteSceneDataVariables?
    var location: RemoteControlRemoteSceneDataLocation?
}

struct RemoteControlRemoteSceneDataVariables: Codable {
    let bitrate: String
    let bitrateAndTotal: String
    let bonding: String
    let resolution: String?
    let fps: Int?
    let date: Date
    let debugOverlayLines: [String]
    let speed: Double
    let averageSpeed: Double
    let altitude: Double
    let distance: Double
    let splitDistance: Double
    let altitudeAscent: Double
    let altitudeDescent: Double
    let splitAltitudeAscent: Double
    let splitAltitudeDescent: Double
    let slope: String
    let conditions: String?
    let condition: String?
    let temperature: Measurement<UnitTemperature>?
    let feelsLikeTemperature: Measurement<UnitTemperature>?
    let windSpeed: Measurement<UnitSpeed>?
    let windGust: Measurement<UnitSpeed>?
    let country: String?
    let countryFlag: String?
    let state: String?
    let area: String?
    let city: String?
    let neighborhood: String?
    let muted: Bool
    let heartRates: [String: Int?]
    let activeEnergyBurned: Int?
    let workoutDistance: Int?
    let power: Int?
    let stepCount: Int?
    let teslaBatteryLevel: String
    let teslaDrive: String
    let teslaMedia: String
    let cyclingPower: String
    let cyclingCadence: String
    let cyclingSpeed: Double
    let runningMetrics: [String: WorkoutDeviceRunningMetrics]
    let browserTitle: String
    let gForce: GForce?
    let latestSubscriber: String
    let latestFollower: String
    let systemMonitor: String

    init(variables: Variables) {
        bitrate = variables.bitrate
        bitrateAndTotal = variables.bitrateAndTotal
        bonding = variables.bonding
        resolution = variables.resolution
        fps = variables.fps
        date = variables.date
        debugOverlayLines = variables.debugOverlayLines
        speed = variables.speed
        averageSpeed = variables.averageSpeed
        altitude = variables.altitude
        distance = variables.distance
        splitDistance = variables.splitDistance
        altitudeAscent = variables.altitudeAscent
        altitudeDescent = variables.altitudeDescent
        splitAltitudeAscent = variables.splitAltitudeAscent
        splitAltitudeDescent = variables.splitAltitudeDescent
        slope = variables.slope
        conditions = variables.conditions
        condition = variables.condition?.rawValue
        temperature = variables.temperature
        feelsLikeTemperature = variables.feelsLikeTemperature
        windSpeed = variables.windSpeed
        windGust = variables.windGust
        country = variables.country
        countryFlag = variables.countryFlag
        state = variables.state
        area = variables.area
        city = variables.city
        neighborhood = variables.neighborhood
        muted = variables.muted
        heartRates = variables.heartRates
        activeEnergyBurned = variables.activeEnergyBurned
        workoutDistance = variables.workoutDistance
        power = variables.power
        stepCount = variables.stepCount
        teslaBatteryLevel = variables.teslaBatteryLevel
        teslaDrive = variables.teslaDrive
        teslaMedia = variables.teslaMedia
        cyclingPower = variables.cyclingPower
        cyclingCadence = variables.cyclingCadence
        cyclingSpeed = variables.cyclingSpeed
        runningMetrics = variables.runningMetrics
        browserTitle = variables.browserTitle
        gForce = variables.gForce
        latestSubscriber = variables.latestSubscriber
        latestFollower = variables.latestFollower
        systemMonitor = variables.systemMonitor
    }

    func toVariables() -> Variables {
        Variables(timestamp: .now,
                  bitrate: bitrate,
                  bitrateAndTotal: bitrateAndTotal,
                  bonding: bonding,
                  resolution: resolution,
                  fps: fps,
                  date: date,
                  debugOverlayLines: debugOverlayLines,
                  speed: speed,
                  averageSpeed: averageSpeed,
                  altitude: altitude,
                  distance: distance,
                  splitDistance: splitDistance,
                  altitudeAscent: altitudeAscent,
                  altitudeDescent: altitudeDescent,
                  splitAltitudeAscent: splitAltitudeAscent,
                  splitAltitudeDescent: splitAltitudeDescent,
                  slope: slope,
                  conditions: conditions,
                  condition: condition.flatMap { WeatherCondition(rawValue: $0) },
                  temperature: temperature,
                  feelsLikeTemperature: feelsLikeTemperature,
                  windSpeed: windSpeed,
                  windGust: windGust,
                  country: country,
                  countryFlag: countryFlag,
                  state: state,
                  area: area,
                  city: city,
                  neighborhood: neighborhood,
                  muted: muted,
                  heartRates: heartRates,
                  activeEnergyBurned: activeEnergyBurned,
                  workoutDistance: workoutDistance,
                  power: power,
                  stepCount: stepCount,
                  teslaBatteryLevel: teslaBatteryLevel,
                  teslaDrive: teslaDrive,
                  teslaMedia: teslaMedia,
                  cyclingPower: cyclingPower,
                  cyclingCadence: cyclingCadence,
                  cyclingSpeed: cyclingSpeed,
                  runningMetrics: runningMetrics,
                  browserTitle: browserTitle,
                  gForce: gForce,
                  latestSubscriber: latestSubscriber,
                  latestFollower: latestFollower,
                  systemMonitor: systemMonitor)
    }
}

struct RemoteControlRemoteSceneDataLocation: Codable {
    let latitude: Double
    let longitude: Double
    let course: Double
    let speed: Double

    init(location: CLLocation) {
        latitude = location.coordinate.latitude
        longitude = location.coordinate.longitude
        course = location.course
        speed = location.speed
    }

    func toLocation() -> CLLocation {
        CLLocation(coordinate: .init(latitude: latitude, longitude: longitude),
                   altitude: 0,
                   horizontalAccuracy: 0,
                   verticalAccuracy: 0,
                   course: course,
                   speed: speed,
                   timestamp: .now)
    }
}

struct RemoteControlStatusItem: Codable, Equatable {
    var message: String
    var ok: Bool = true
}

enum RemoteControlStatusGeneralFlame: String, Codable {
    case white = "White"
    case yellow = "Yellow"
    case red = "Red"

    func toThermalState() -> ProcessInfo.ThermalState {
        switch self {
        case .white:
            .fair
        case .yellow:
            .serious
        case .red:
            .critical
        }
    }
}

enum RemoteControlStatusTopRightAudioLevel: Codable {
    case muted
    case unknown
    case value(Float)

    func toFloat() -> Float {
        switch self {
        case .muted:
            .nan
        case .unknown:
            .infinity
        case let .value(value):
            value
        }
    }
}

struct RemoteControlStatusTopRightAudioInfo: Codable {
    var audioLevel: RemoteControlStatusTopRightAudioLevel
    var numberOfAudioChannels: Int
}

struct RemoteControlStatusGeneral: Codable, Equatable {
    var batteryCharging: Bool?
    var batteryLevel: Int?
    var flame: RemoteControlStatusGeneralFlame?
    var wiFiSsid: String?
    var isLive: Bool?
    var isRecording: Bool?
    var isMuted: Bool?
}

struct RemoteControlStatusTopLeft: Codable, Equatable {
    var stream: RemoteControlStatusItem?
    var camera: RemoteControlStatusItem?
    var mic: RemoteControlStatusItem?
    var zoom: RemoteControlStatusItem?
    var obs: RemoteControlStatusItem?
    var events: RemoteControlStatusItem?
    var chat: RemoteControlStatusItem?
    var viewers: RemoteControlStatusItem?
}

struct RemoteControlStatusTopRightBitrateInfo: Codable {
    var bitsPerSecond: Int64
    var totalBytes: Int64
}

struct RemoteControlStatusTopRightBondingConnection: Codable {
    var name: String
    var bytesPerSecond: UInt64
    var rtt: Int?
}

struct RemoteControlStatusTopRight: Codable {
    var audioInfo: RemoteControlStatusTopRightAudioInfo?
    var audioLevel: RemoteControlStatusItem?
    var bitrateInfo: RemoteControlStatusTopRightBitrateInfo?
    var bondingInfo: [RemoteControlStatusTopRightBondingConnection]?
    var rtmpServer: RemoteControlStatusItem?
    var remoteControl: RemoteControlStatusItem?
    var gameController: RemoteControlStatusItem?
    var bitrate: RemoteControlStatusItem?
    var uptime: RemoteControlStatusItem?
    var location: RemoteControlStatusItem?
    var srtla: RemoteControlStatusItem?
    var srtlaRtts: RemoteControlStatusItem?
    var recording: RemoteControlStatusItem?
    var replay: RemoteControlStatusItem?
    var moblink: RemoteControlStatusItem?
    var djiDevices: RemoteControlStatusItem?
    var systemMonitor: RemoteControlStatusItem?
}

struct RemoteControlSettingsStream: Codable, Identifiable {
    let id: UUID
    let name: String
}

struct RemoteControlSettingsScene: Codable, Identifiable {
    let id: UUID
    let name: String
}

struct RemoteControlSettingsAutoSceneSwitcher: Codable, Identifiable {
    let id: UUID
    let name: String
}

struct RemoteControlSettingsBitratePreset: Codable, Identifiable {
    let id: UUID
    let bitrate: UInt32
}

struct RemoteControlSettingsMic: Codable, Identifiable {
    let id: String
    let name: String
}

struct RemoteControlSettingsSrtConnectionPriority: Codable, Identifiable {
    let id: UUID
    let name: String
    var priority: Int
    var enabled: Bool
}

struct RemoteControlSettingsSrt: Codable {
    let connectionPrioritiesEnabled: Bool
    let connectionPriorities: [RemoteControlSettingsSrtConnectionPriority]
}

struct RemoteControlSettingsGimbalPreset: Codable, Identifiable, Equatable {
    let id: UUID
    let name: String
}

struct RemoteControlVideoSource: Codable {
    let id: String
    let name: String
    let position: SettingsSceneCameraPosition
}

struct RemoteControlSize: Codable {
    let width: Double
    let height: Double
}

struct RemoteControlFontFamily: Codable {
    let family: String
    let styles: [String]
}

struct RemoteControlNamedItem: Codable {
    let id: UUID
    let name: String
}

struct RemoteControlWebRemote: Codable {
    let enabled: Bool
    let port: UInt16
    let deviceName: String
    let addresses: [String]
}

struct RemoteControlAppleVoice: Codable {
    let name: String
    let identifier: String
    let language: String
}

struct RemoteControlAppleVoices: Codable {
    let language: String
    let voices: [RemoteControlAppleVoice]
}

struct RemoteControlEditorOptions: Codable {
    let fonts: [RemoteControlFontFamily]
    let luts: [RemoteControlNamedItem]
    let scoreboardPlayers: [SettingsWidgetScoreboardPlayer]
    let webRemote: RemoteControlWebRemote
    let workoutDevices: [RemoteControlNamedItem]
    let streamDeckLayouts: [RemoteControlNamedItem]
    let djiDevices: [RemoteControlNamedItem]
    let appleVoices: [RemoteControlAppleVoices]
    let showAllSettings: Bool
    let isPhone: Bool
    let forceSceneSwitchTransition: Bool
    let workoutActive: Bool
    let inactiveVideoSourceSceneIds: [UUID]
    let canvasSize: RemoteControlSize
}

struct RemoteControlSettingsTips: Codable {
    let alertsWidgetId: UUID?
    let wheelOfLuckWidgetId: UUID?
    let mediaShareWidgetId: UUID?
}

struct RemoteControlSettings: Codable {
    var streams: [RemoteControlSettingsStream]
    var currentStreamId: UUID?
    var scenes: [RemoteControlSettingsScene]
    var autoSceneSwitchers: [RemoteControlSettingsAutoSceneSwitcher]?
    var bitratePresets: [RemoteControlSettingsBitratePreset]
    var mics: [RemoteControlSettingsMic]
    var srt: RemoteControlSettingsSrt
    var moblinCloud: RemoteControlSettingsTips?
    var tips: RemoteControlSettingsTips?
    var zoomPresets: RemoteControlSettingsZoomPresets?
}

struct RemoteControlSettingsZoomPresets: Codable {
    let front: [RemoteControlZoomPreset]
    let back: [RemoteControlZoomPreset]

    func active(camera: RemoteControlZoomCamera) -> [RemoteControlZoomPreset] {
        let presets = switch camera.position {
        case .front:
            front
        case .back:
            back
        case .other:
            [RemoteControlZoomPreset]()
        }
        return presets.filter { $0.x >= camera.minX && $0.x <= camera.maxX }
    }
}

struct RemoteControlStateAutoSceneSwitcher: Codable, Equatable {
    let id: UUID?
}

struct RemoteControlZoomPreset: Codable, Identifiable {
    let id: UUID
    let name: String
    let x: Float
}

enum RemoteControlZoomCameraPosition: String, Codable {
    case front
    case back
    case other
}

struct RemoteControlZoomCamera: Codable, Equatable {
    let position: RemoteControlZoomCameraPosition
    let minX: Float
    let maxX: Float
}

struct RemoteControlMacro: Codable, Identifiable, Equatable {
    let id: UUID
    let name: String
    let running: Bool
}

struct RemoteControlState: Codable, Equatable {
    var scene: UUID?
    var autoSceneSwitcher: RemoteControlStateAutoSceneSwitcher?
    var mic: String?
    var bitrate: UUID?
    var zoom: Float?
    var zoomPreset: UUID?
    var zoomCamera: RemoteControlZoomCamera?
    var debugLogging: Bool?
    var streaming: Bool?
    var recording: Bool?
    var previewStream: Bool?
    var muted: Bool?
    var stealthMode: Bool?
    var torchOn: Bool?
    var torchLevel: Float?
    var batteryCharging: Bool?
    var filters: [RemoteControlFilter: Bool]?
    var gimbalTracking: Bool?
    var gimbalPresets: [RemoteControlSettingsGimbalPreset]?
    var macros: [RemoteControlMacro]?

    mutating func applyChanges(from state: Self) -> Self? {
        var changes = state
        var changed = false
        if let scene = state.scene {
            if scene == self.scene {
                changes.scene = nil
            } else {
                self.scene = scene
                changed = true
            }
        }
        if let autoSceneSwitcher = state.autoSceneSwitcher {
            if autoSceneSwitcher == self.autoSceneSwitcher {
                changes.autoSceneSwitcher = nil
            } else {
                self.autoSceneSwitcher = autoSceneSwitcher
                changed = true
            }
        }
        if let mic = state.mic {
            if mic == self.mic {
                changes.mic = nil
            } else {
                self.mic = mic
                changed = true
            }
        }
        if let bitrate = state.bitrate {
            if bitrate == self.bitrate {
                changes.bitrate = nil
            } else {
                self.bitrate = bitrate
                changed = true
            }
        }
        if let zoom = state.zoom {
            if zoom == self.zoom {
                changes.zoom = nil
            } else {
                self.zoom = zoom
                changed = true
            }
        }
        if let zoomPreset = state.zoomPreset {
            if zoomPreset == self.zoomPreset {
                changes.zoomPreset = nil
            } else {
                self.zoomPreset = zoomPreset
                changed = true
            }
        }
        if let zoomCamera = state.zoomCamera {
            if zoomCamera == self.zoomCamera {
                changes.zoomCamera = nil
            } else {
                self.zoomCamera = zoomCamera
                changed = true
            }
        }
        if let debugLogging = state.debugLogging {
            if debugLogging == self.debugLogging {
                changes.debugLogging = nil
            } else {
                self.debugLogging = debugLogging
                changed = true
            }
        }
        if let streaming = state.streaming {
            if streaming == self.streaming {
                changes.streaming = nil
            } else {
                self.streaming = streaming
                changed = true
            }
        }
        if let recording = state.recording {
            if recording == self.recording {
                changes.recording = nil
            } else {
                self.recording = recording
                changed = true
            }
        }
        if let previewStream = state.previewStream {
            if previewStream == self.previewStream {
                changes.previewStream = nil
            } else {
                self.previewStream = previewStream
                changed = true
            }
        }
        if let muted = state.muted {
            if muted == self.muted {
                changes.muted = nil
            } else {
                self.muted = muted
                changed = true
            }
        }
        if let stealthMode = state.stealthMode {
            if stealthMode == self.stealthMode {
                changes.stealthMode = nil
            } else {
                self.stealthMode = stealthMode
                changed = true
            }
        }
        if let torchOn = state.torchOn {
            if torchOn == self.torchOn {
                changes.torchOn = nil
            } else {
                self.torchOn = torchOn
                changed = true
            }
        }
        if let torchLevel = state.torchLevel {
            if torchLevel == self.torchLevel {
                changes.torchLevel = nil
            } else {
                self.torchLevel = torchLevel
                changed = true
            }
        }
        if let batteryCharging = state.batteryCharging {
            if batteryCharging == self.batteryCharging {
                changes.batteryCharging = nil
            } else {
                self.batteryCharging = batteryCharging
                changed = true
            }
        }
        if let gimbalTracking = state.gimbalTracking {
            if gimbalTracking == self.gimbalTracking {
                changes.gimbalTracking = nil
            } else {
                self.gimbalTracking = gimbalTracking
                changed = true
            }
        }
        if let gimbalPresets = state.gimbalPresets {
            if gimbalPresets == self.gimbalPresets {
                changes.gimbalPresets = nil
            } else {
                self.gimbalPresets = gimbalPresets
                changed = true
            }
        }
        if let macros = state.macros {
            if macros == self.macros {
                changes.macros = nil
            } else {
                self.macros = macros
                changed = true
            }
        }
        if let filters = state.filters {
            let changedFilters = filters.filter { self.filters?[$0.key] != $0.value }
            if changedFilters.isEmpty {
                changes.filters = nil
            } else {
                self.filters = (self.filters ?? [:]).merging(changedFilters) { $1 }
                changes.filters = changedFilters
                changed = true
            }
        }
        return changed ? changes : nil
    }
}

struct RemoteControlScoreboardControl: Codable {
    var type: String
    var label: String
    var options: [String]?
    var periodReset: Bool?
}

struct RemoteControlScoreboardTeam: Codable {
    var name: String
    var bgColor: String
    var textColor: String = "#ffffff"
    var possession: Bool
    var primaryScore: String = "0"
    var secondaryScore: String = ""
    var secondaryScoreLabel: String? = ""
    var secondaryScore1: String?
    var secondaryScore2: String?
    var secondaryScore3: String?
    var secondaryScore4: String?
    var secondaryScore5: String?
    var stat1: String = ""
    var stat1Label: String = ""
    var stat2: String = ""
    var stat2Label: String = ""
    var stat3: String = ""
    var stat3Label: String = ""
    var stat4: String = ""
    var stat4Label: String = ""
}

struct RemoteControlScoreboardGlobalStats: Codable {
    var title: String
    var timer: String
    var timerDirection: String
    var duration: Int?
    var period: String
    var periodLabel: String
    var infoBoxText: String = ""
    var primaryScoreResetOnPeriod: Bool
    var changePossessionOnScore: Bool
    var scoringMode: String?
    var showTitle: Bool?
    var showStats: Bool?
    var showMoreStats: Bool?
    var showClock: Bool?

    func minutesAndSeconds() -> (Int, Int) {
        clockAsMinutesAndSeconds(clock: timer)
    }
}

struct RemoteControlScoreboardMatchConfig: Codable {
    var sportId: String
    var layout: String
    var team1: RemoteControlScoreboardTeam
    var team2: RemoteControlScoreboardTeam
    var global: RemoteControlScoreboardGlobalStats
    var controls: [String: RemoteControlScoreboardControl]

    func periodFull() -> String {
        switch sportId {
        case "football":
            return ""
        default:
            break
        }
        return "\(global.periodLabel) \(global.period)".trim()
    }

    func infoBoxStats(showClock: Bool) -> [String] {
        if showClock {
            [global.timer, periodFull(), global.infoBoxText].filter { !$0.isEmpty }
        } else {
            [periodFull(), global.infoBoxText].filter { !$0.isEmpty }
        }
    }
}

struct RemoteControlGolfPlayer: Codable {
    let name: String
    let scores: [Int]
    let color: RgbColor
}

struct RemoteControlGolfScoreboard: Codable {
    let title: String
    let numberOfHoles: Int
    let pars: [Int]
    let currentHole: Int
    let players: [RemoteControlGolfPlayer]
    let playerColors: Bool

    enum CodingKeys: CodingKey {
        case title
        case numberOfHoles
        case pars
        case currentHole
        case players
        case playerColors
    }

    init(title: String,
         numberOfHoles: Int,
         pars: [Int], currentHole: Int,
         players: [RemoteControlGolfPlayer],
         playerColors: Bool)
    {
        self.title = title
        self.numberOfHoles = numberOfHoles
        self.pars = pars
        self.currentHole = currentHole
        self.players = players
        self.playerColors = playerColors
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        title = try container.decode(String.self, forKey: .title)
        numberOfHoles = try container.decode(Int.self, forKey: .numberOfHoles)
        pars = try container.decode([Int].self, forKey: .pars)
        currentHole = try container.decode(Int.self, forKey: .currentHole)
        players = try container.decode([RemoteControlGolfPlayer].self, forKey: .players)
        playerColors = try container.decode(Bool.self, forKey: .playerColors)
    }
}

struct RemoteControlAuthentication: Codable {
    let challenge: String
    let salt: String
}

enum RemoteControlResult: Codable {
    case ok
    case wrongPassword
    case unknownRequest
    case notIdentified
    case alreadyIdentified
    case error
}

enum RemoteControlMessageToStreamer: Codable {
    case hello(apiVersion: String, authentication: RemoteControlAuthentication)
    case identified(result: RemoteControlResult)
    case request(id: Int, data: RemoteControlRequest)
    case response(id: Int, result: RemoteControlResult, data: RemoteControlStreamerResponse?)
    case pong

    func toJson() -> String? {
        do {
            return try String(bytes: JSONEncoder().encode(self), encoding: .utf8)
        } catch {
            return nil
        }
    }

    static func fromJson(data: String) throws -> RemoteControlMessageToStreamer {
        guard let data = data.data(using: .utf8) else {
            throw "Not a UTF-8 string"
        }
        return try JSONDecoder().decode(RemoteControlMessageToStreamer.self, from: data)
    }
}

enum RemoteControlMessageToAssistant: Codable {
    case identify(streamerId: String?, authentication: String)
    case response(id: Int, result: RemoteControlResult, data: RemoteControlResponse?)
    case event(data: RemoteControlEvent)
    case request(id: Int, data: RemoteControlStreamerRequest)
    case preview(preview: Data)
    case twitchStart(channelName: String?, channelId: String, accessToken: String)
    case ping

    func toJson() throws -> String {
        guard let encoded = try String(bytes: JSONEncoder().encode(self), encoding: .utf8) else {
            throw "Encode failed"
        }
        return encoded
    }

    static func fromJson(data: String) throws -> RemoteControlMessageToAssistant {
        guard let data = data.data(using: .utf8) else {
            throw "Not a UTF-8 string"
        }
        return try JSONDecoder().decode(RemoteControlMessageToAssistant.self, from: data)
    }
}

func remoteControlHashPassword(challenge: String, salt: String, password: String) -> String {
    var concatenated = "\(password)\(salt)"
    var hash = Data(SHA256.hash(data: Data(concatenated.utf8)))
    concatenated = "\(hash.base64EncodedString())\(challenge)"
    hash = Data(SHA256.hash(data: Data(concatenated.utf8)))
    return hash.base64EncodedString()
}

class RemoteControlEncryption {
    private let key: SymmetricKey

    init(password: String) {
        key = SymmetricKey(data: Data(SHA256.hash(data: password.utf8Data)))
    }

    func encrypt(data: Data) -> Data? {
        try? AES.GCM.seal(data, using: key).combined
    }

    func decrypt(data: Data) -> Data? {
        guard let sealedBox = try? AES.GCM.SealedBox(combined: data) else {
            return nil
        }
        return try? AES.GCM.open(sealedBox, using: key)
    }
}
