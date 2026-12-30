import Foundation
import SwiftUI

enum SettingsQuickButtonType: String, Codable, CaseIterable {
    case unknown = "Unknown"
    case torch = "Torch"
    case mute = "Mute"
    case bitrate = "Bitrate"
    case mic = "Mic"
    case chat = "Chat"
    case blackScreen = "Black screen"
    case record = "Record"
    case image = "Image"
    case movie = "Movie"
    case grayScale = "Gray scale"
    case sepia = "Sepia"
    case triple = "Triple"
    case twin = "Twin"
    case pixellate = "Pixellate"
    case stream = "Stream"
    case grid = "Grid"
    case cameraLevel = "Camera level"
    case obs = "OBS"
    case remote = "Remote"
    case draw = "Draw"
    case localOverlays = "Local overlays"
    case browser = "Browser"
    case cameraPreview = "Camera preview"
    case fourThree = "4:3"
    case crt = "CRT"
    case poll = "Poll"
    case snapshot = "Snapshot"
    case widgets = "Widgets"
    case luts = "LUTs"
    case workout = "Workout"
    case moderation = "Moderation"
    case predefinedMessages = "Predefined messages"
    case skipCurrentTts = "Skip current TTS"
    case streamMarker = "Stream marker"
    case reloadBrowserWidgets = "Reload browser widgets"
    case interactiveChat = "Interactive chat"
    case lockScreen = "Lock screen"
    case djiDevices = "DJI devices"
    case portrait = "Portrait"
    case goPro = "GoPro"
    case replay = "Replay"
    case connectionPriorities = "Connection priorities"
    case instantReplay = "Instant replay"
    case pinch = "Pinch"
    case whirlpool = "Whirlpool"
    case autoSceneSwitcher = "Auto scene switcher"
    case pauseTts = "Pause TTS"
    case live = "Live"
    case navigation = "Navigation"
    case blurFaces = "Blur faces"
    case blurText = "Blur text"
    case privacy = "Privacy"
    case moblinInMouth = "Moblin in mouth"
    case beauty = "Beauty filter"
    case cameraMan = "Camera man"
    case videoPreview = "Video preview"
    case interactiveBrowserWidgets = "Interactive browser widgets"
    case macros = "Macros"
    case gimbalTracking = "Gimbal tracking"
    case previewStream = "Preview stream"
    case photoShoot = "Photo shoot"
    case sceneEditor = "Scene editor"
    case soundBoard = "Sound board"
    case reactions = "Reactions"
    case widgetControls = "Widget controls"

    init(from decoder: any Decoder) throws {
        var value = try decoder.singleValueContainer().decode(RawValue.self)
        if value == "Pause chat" {
            value = "Chat"
        } else if value == "Glasses" {
            value = "Reactions"
        }
        self = SettingsQuickButtonType(rawValue: value) ?? .unknown
    }

    func toString() -> String {
        switch self {
        case .unknown:
            String(localized: "Unknown")
        case .torch:
            String(localized: "Torch")
        case .mute:
            String(localized: "Mute")
        case .live:
            String(localized: "Stream")
        case .mic:
            String(localized: "Mic")
        case .record:
            String(localized: "Record")
        case .snapshot:
            String(localized: "Snapshot")
        case .widgets:
            String(localized: "Scene widgets")
        case .widgetControls:
            String(localized: "Widget controls")
        case .localOverlays:
            String(localized: "Local overlays")
        case .blackScreen:
            String(localized: "Stealth mode")
        case .chat:
            String(localized: "Chat")
        case .bitrate:
            String(localized: "Bitrate")
        case .browser:
            String(localized: "Browser")
        case .draw:
            String(localized: "Draw")
        case .poll:
            String(localized: "Poll")
        case .pinch:
            String(localized: "Pinch")
        case .whirlpool:
            String(localized: "Whirlpool")
        case .blurFaces:
            String(localized: "Blur faces")
        case .privacy:
            String(localized: "Blur background")
        case .blurText:
            String(localized: "Blur text")
        case .movie:
            String(localized: "Movie")
        case .fourThree:
            String(localized: "4:3")
        case .crt:
            String(localized: "CRT")
        case .pixellate:
            String(localized: "Pixellate")
        case .grayScale:
            String(localized: "Gray scale")
        case .sepia:
            String(localized: "Sepia")
        case .triple:
            String(localized: "Triple")
        case .twin:
            String(localized: "Twin")
        case .moblinInMouth:
            String(localized: "Moblin in mouth")
        case .cameraMan:
            String(localized: "Camera man")
        case .beauty:
            String(localized: "Beauty")
        case .luts:
            String(localized: "LUTs")
        case .obs:
            String(localized: "OBS")
        case .remote:
            String(localized: "Remote")
        case .replay:
            String(localized: "Replay")
        case .instantReplay:
            String(localized: "Instant replay")
        case .djiDevices:
            String(localized: "DJI devices")
        case .goPro:
            String(localized: "GoPro")
        case .interactiveChat:
            String(localized: "Scrollable chat")
        case .autoSceneSwitcher:
            String(localized: "Auto scene switcher")
        case .lockScreen:
            String(localized: "Lock screen")
        case .image:
            String(localized: "Camera")
        case .cameraPreview:
            String(localized: "Camera preview")
        case .stream:
            String(localized: "Switch stream")
        case .grid:
            String(localized: "Grid")
        case .cameraLevel:
            String(localized: "Camera level")
        case .workout:
            String(localized: "Workout")
        case .skipCurrentTts:
            String(localized: "Skip current TTS")
        case .pauseTts:
            String(localized: "Pause TTS")
        case .moderation:
            String(localized: "Moderation")
        case .predefinedMessages:
            String(localized: "Predefined messages")
        case .streamMarker:
            String(localized: "Stream marker")
        case .navigation:
            String(localized: "Navigation")
        case .reloadBrowserWidgets:
            String(localized: "Reload browser widgets")
        case .portrait:
            String(localized: "Portrait")
        case .connectionPriorities:
            String(localized: "Connection priorities")
        case .videoPreview:
            String(localized: "Video preview")
        case .interactiveBrowserWidgets:
            String(localized: "Interactive browser widgets")
        case .macros:
            String(localized: "Macros")
        case .gimbalTracking:
            String(localized: "Gimbal tracking")
        case .previewStream:
            String(localized: "Preview stream")
        case .photoShoot:
            String(localized: "Photo shoot")
        case .sceneEditor:
            String(localized: "Scene editor")
        case .soundBoard:
            String(localized: "Sound board")
        case .reactions:
            String(localized: "Reactions")
        }
    }

    static func filters() -> [SettingsQuickButtonType] {
        [
            .movie,
            .fourThree,
            .crt,
            .grayScale,
            .sepia,
            .triple,
            .twin,
            .pixellate,
            .whirlpool,
            .pinch,
            .blurFaces,
            .privacy,
            .moblinInMouth,
            .beauty,
            .cameraMan,
            .poll,
        ]
    }
}

class SettingsQuickButton: Codable, Identifiable, ObservableObject {
    static func isValidPage(page: Int) -> Bool {
        (1 ... controlBarPages).contains(page)
    }

    var name: String
    var type: SettingsQuickButtonType
    var imageOn: String
    var imageOff: String
    @Published var isOn: Bool
    @Published var enabled: Bool = true
    var backgroundColor: RgbColor = defaultQuickButtonColor
    @Published var color: Color = defaultQuickButtonColor.color()
    @Published var page: Int

    var id: SettingsQuickButtonType {
        type
    }

    init(type: SettingsQuickButtonType,
         imageOn: String,
         imageOff: String? = nil,
         isOn: Bool = false,
         page: Int = 1)
    {
        name = type.toString()
        self.type = type
        self.imageOn = imageOn
        self.imageOff = imageOff ?? imageOn
        self.isOn = isOn
        self.page = page
    }

    enum CodingKeys: CodingKey {
        case id
        case type
        case imageType
        case isOn
        case enabled
        case backgroundColor
        case page
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        if encoder.userInfo[.remoteControl] != nil {
            try container.encode(.id, id)
        }
        try container.encode(.type, type)
        if Self.isOnStored(type: type) {
            try container.encode(.isOn, isOn)
        }
        try container.encode(.enabled, enabled)
        try container.encode(.backgroundColor, backgroundColor)
        try container.encode(.page, page)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        type = container.decode(.type, SettingsQuickButtonType.self, .unknown)
        name = type.toString()
        imageOn = ""
        imageOff = ""
        if Self.isOnStored(type: type) {
            isOn = container.decode(.isOn, Bool.self, false)
        } else {
            isOn = false
        }
        enabled = container.decode(.enabled, Bool.self, true)
        backgroundColor = container.decode(.backgroundColor, RgbColor.self, defaultQuickButtonColor)
        color = backgroundColor.color()
        page = container.decode(.page, Int.self, 1)
    }

    private static func isOnStored(type: SettingsQuickButtonType) -> Bool {
        type == .interactiveChat || type == .cameraPreview || type == .interactiveBrowserWidgets
    }
}

class SettingsQuickButtons: Codable, ObservableObject {
    @Published var twoColumns: Bool = true
    @Published var bigButtons: Bool = false
    @Published var showName: Bool = true
    @Published var enableScroll: Bool = true
    @Published var stealthModeShowChat: Bool = false
    @Published var stealthModeShowStatus: Bool = false
    var backgroundImageCropX: Double = 0.0
    var backgroundImageCropY: Double = 0.0
    var backgroundImageCropWidth: Double = 1.0
    var backgroundImageCropHeight: Double = 1.0
    @Published var backgroundImageOpacity: Double = 1.0

    enum CodingKeys: CodingKey {
        case twoColumns
        case bigButtons
        case showName
        case enableScroll
        case blackScreenShowChat
        case blackScreenShowStatus
        case backgroundImageCropX
        case backgroundImageCropY
        case backgroundImageCropWidth
        case backgroundImageCropHeight
        case backgroundImageOpacity
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.twoColumns, twoColumns)
        try container.encode(.bigButtons, bigButtons)
        try container.encode(.showName, showName)
        try container.encode(.enableScroll, enableScroll)
        try container.encode(.blackScreenShowChat, stealthModeShowChat)
        try container.encode(.blackScreenShowStatus, stealthModeShowStatus)
        try container.encode(.backgroundImageCropX, backgroundImageCropX)
        try container.encode(.backgroundImageCropY, backgroundImageCropY)
        try container.encode(.backgroundImageCropWidth, backgroundImageCropWidth)
        try container.encode(.backgroundImageCropHeight, backgroundImageCropHeight)
        try container.encode(.backgroundImageOpacity, backgroundImageOpacity)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        twoColumns = container.decode(.twoColumns, Bool.self, true)
        bigButtons = container.decode(.bigButtons, Bool.self, false)
        showName = container.decode(.showName, Bool.self, true)
        enableScroll = container.decode(.enableScroll, Bool.self, true)
        stealthModeShowChat = container.decode(.blackScreenShowChat, Bool.self, false)
        stealthModeShowStatus = container.decode(.blackScreenShowStatus, Bool.self, false)
        backgroundImageCropX = container.decode(.backgroundImageCropX, Double.self, 0.0)
        backgroundImageCropY = container.decode(.backgroundImageCropY, Double.self, 0.0)
        backgroundImageCropWidth = container.decode(.backgroundImageCropWidth, Double.self, 1.0)
        backgroundImageCropHeight = container.decode(.backgroundImageCropHeight, Double.self, 1.0)
        backgroundImageOpacity = container.decode(.backgroundImageOpacity, Double.self, 1.0)
    }
}
