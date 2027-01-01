import Foundation
import SwiftUI

private func isSameUsername(_ first: String?, _ second: String) -> Bool {
    first?.caseInsensitiveCompare(second) == .orderedSame
}

class SettingsChatFilter: Identifiable, Codable, ObservableObject {
    var id = UUID()
    @Published var enabled: Bool = false
    @Published var user: String = ""
    @Published var messageStart: String = ""
    var messageStartWords: [String] = []
    @Published var showInChat: Bool = true
    @Published var showInActivityFeed: Bool = false
    @Published var textToSpeech: Bool = true
    @Published var chatBot: Bool = true
    @Published var poll: Bool = true
    @Published var print: Bool = true

    func isMatching(user: String?, segments: [ChatPostSegment]) -> Bool {
        guard enabled else {
            return false
        }
        if self.user.count > 0, !isSameUsername(user, self.user) {
            return false
        }
        var segmentsIterator = segments.makeIterator()
        for (index, messageWord) in messageStartWords.enumerated() {
            if let text = firstText(segmentsIterator: &segmentsIterator) {
                if index == messageStartWords.count - 1 {
                    if !text.starts(with: messageWord) {
                        return false
                    }
                } else {
                    if text != messageWord {
                        return false
                    }
                }
            } else {
                return false
            }
        }
        return true
    }

    func username() -> String {
        if user.isEmpty {
            String(localized: "-- Any --")
        } else {
            user
        }
    }

    func message() -> String {
        if messageStart.isEmpty {
            String(localized: "-- Any --")
        } else {
            messageStart
        }
    }

    private func firstText(segmentsIterator: inout IndexingIterator<[ChatPostSegment]>) -> String? {
        while let segment = segmentsIterator.next() {
            if let text = segment.text, !text.isEmpty {
                return text
            }
        }
        return nil
    }

    enum CodingKeys: CodingKey {
        case id
        case enabled
        case value
        case messageWords
        case showOnScreen
        case showInActivityFeed
        case textToSpeech
        case chatBot
        case poll
        case print
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.enabled, enabled)
        try container.encode(.value, user)
        try container.encode(.messageWords, messageStartWords)
        try container.encode(.showOnScreen, showInChat)
        try container.encode(.showInActivityFeed, showInActivityFeed)
        try container.encode(.textToSpeech, textToSpeech)
        try container.encode(.chatBot, chatBot)
        try container.encode(.poll, poll)
        try container.encode(.print, print)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        enabled = container.decode(.enabled, Bool.self, true)
        user = container.decode(.value, String.self, "")
        messageStartWords = container.decode(.messageWords, [String].self, [])
        messageStart = messageStartWords.joined(separator: " ")
        showInChat = container.decode(.showOnScreen, Bool.self, true)
        showInActivityFeed = container.decode(.showInActivityFeed, Bool.self, false)
        textToSpeech = container.decode(.textToSpeech, Bool.self, true)
        chatBot = container.decode(.chatBot, Bool.self, true)
        poll = container.decode(.poll, Bool.self, true)
        print = container.decode(.print, Bool.self, true)
    }
}

class SettingsChatBotPermissionsCommand: Codable, ObservableObject, @unchecked Sendable {
    @Published var moderatorsEnabled: Bool = true
    @Published var subscribersEnabled: Bool = false
    @Published var minimumSubscriberTier: Int = 1
    @Published var othersEnabled: Bool = false
    @Published var sendChatMessages: Bool = false
    @Published var cooldown: Int?
    var latestExecutionTime: ContinuousClock.Instant?

    enum CodingKeys: CodingKey {
        case moderatorsEnabled
        case subscribersEnabled
        case minimumSubscriberTier
        case othersEnabled
        case sendChatMessages
        case cooldown
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.moderatorsEnabled, moderatorsEnabled)
        try container.encode(.subscribersEnabled, subscribersEnabled)
        try container.encode(.minimumSubscriberTier, minimumSubscriberTier)
        try container.encode(.othersEnabled, othersEnabled)
        try container.encode(.sendChatMessages, sendChatMessages)
        try container.encode(.cooldown, cooldown)
    }

    init(moderatorsEnabled: Bool = true) {
        self.moderatorsEnabled = moderatorsEnabled
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        moderatorsEnabled = container.decode(.moderatorsEnabled, Bool.self, true)
        subscribersEnabled = container.decode(.subscribersEnabled, Bool.self, false)
        minimumSubscriberTier = container.decode(.minimumSubscriberTier, Int.self, 1)
        othersEnabled = container.decode(.othersEnabled, Bool.self, false)
        sendChatMessages = container.decode(.sendChatMessages, Bool.self, false)
        cooldown = container.decode(.cooldown, Int?.self, nil)
    }
}

class SettingsChatBotPermissions: Codable {
    var tts: SettingsChatBotPermissionsCommand = .init()
    var fix: SettingsChatBotPermissionsCommand = .init()
    var map: SettingsChatBotPermissionsCommand = .init()
    var alert: SettingsChatBotPermissionsCommand = .init()
    var fax: SettingsChatBotPermissionsCommand = .init()
    var snapshot: SettingsChatBotPermissionsCommand = .init()
    var filter: SettingsChatBotPermissionsCommand = .init()
    var zoom: SettingsChatBotPermissionsCommand = .init()
    var tesla: SettingsChatBotPermissionsCommand = .init()
    var audio: SettingsChatBotPermissionsCommand = .init()
    var reaction: SettingsChatBotPermissionsCommand = .init()
    var scene: SettingsChatBotPermissionsCommand = .init(moderatorsEnabled: false)
    var stream: SettingsChatBotPermissionsCommand = .init(moderatorsEnabled: false)
    var widget: SettingsChatBotPermissionsCommand = .init()
    var location: SettingsChatBotPermissionsCommand = .init()
    var ai: SettingsChatBotPermissionsCommand = .init()
    var twitch: SettingsChatBotPermissionsCommand = .init()
    var gimbal: SettingsChatBotPermissionsCommand = .init()
    var macro: SettingsChatBotPermissionsCommand = .init(moderatorsEnabled: false)
    var send: SettingsChatBotPermissionsCommand = .init()
    var music: SettingsChatBotPermissionsCommand = .init()
    var torch: SettingsChatBotPermissionsCommand = .init()
    var vibrate: SettingsChatBotPermissionsCommand = .init()

    enum CodingKeys: CodingKey {
        case tts
        case fix
        case map
        case alert
        case fax
        case snapshot
        case filter
        case zoom
        case tesla
        case audio
        case reaction
        case scene
        case stream
        case widget
        case location
        case ai
        case twitch
        case gimbal
        case macro
        case send
        case music
        case torch
        case vibrate
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.tts, tts)
        try container.encode(.fix, fix)
        try container.encode(.map, map)
        try container.encode(.alert, alert)
        try container.encode(.fax, fax)
        try container.encode(.snapshot, snapshot)
        try container.encode(.filter, filter)
        try container.encode(.zoom, zoom)
        try container.encode(.tesla, tesla)
        try container.encode(.audio, audio)
        try container.encode(.reaction, reaction)
        try container.encode(.scene, scene)
        try container.encode(.stream, stream)
        try container.encode(.widget, widget)
        try container.encode(.location, location)
        try container.encode(.ai, ai)
        try container.encode(.twitch, twitch)
        try container.encode(.gimbal, gimbal)
        try container.encode(.macro, macro)
        try container.encode(.send, send)
        try container.encode(.music, music)
        try container.encode(.torch, torch)
        try container.encode(.vibrate, vibrate)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        tts = container.decode(.tts, SettingsChatBotPermissionsCommand.self, .init())
        fix = container.decode(.fix, SettingsChatBotPermissionsCommand.self, .init())
        map = container.decode(.map, SettingsChatBotPermissionsCommand.self, .init())
        alert = container.decode(.alert, SettingsChatBotPermissionsCommand.self, .init())
        fax = container.decode(.fax, SettingsChatBotPermissionsCommand.self, .init())
        snapshot = container.decode(.snapshot, SettingsChatBotPermissionsCommand.self, .init())
        filter = container.decode(.filter, SettingsChatBotPermissionsCommand.self, .init())
        zoom = container.decode(.zoom, SettingsChatBotPermissionsCommand.self, .init())
        tesla = container.decode(.tesla, SettingsChatBotPermissionsCommand.self, .init())
        audio = container.decode(.audio, SettingsChatBotPermissionsCommand.self, .init())
        reaction = container.decode(.reaction, SettingsChatBotPermissionsCommand.self, .init())
        scene = container.decode(.scene, SettingsChatBotPermissionsCommand.self, .init())
        stream = container.decode(.stream, SettingsChatBotPermissionsCommand.self, .init())
        widget = container.decode(.widget, SettingsChatBotPermissionsCommand.self, .init())
        location = container.decode(.location, SettingsChatBotPermissionsCommand.self, .init())
        ai = container.decode(.ai, SettingsChatBotPermissionsCommand.self, .init())
        twitch = container.decode(.twitch, SettingsChatBotPermissionsCommand.self, .init())
        gimbal = container.decode(.gimbal, SettingsChatBotPermissionsCommand.self, .init())
        macro = container.decode(.macro,
                                 SettingsChatBotPermissionsCommand.self,
                                 .init(moderatorsEnabled: false))
        send = container.decode(.send, SettingsChatBotPermissionsCommand.self, .init())
        music = container.decode(.music, SettingsChatBotPermissionsCommand.self, .init())
        torch = container.decode(.torch, SettingsChatBotPermissionsCommand.self, .init())
        vibrate = container.decode(.vibrate, SettingsChatBotPermissionsCommand.self, .init())
    }

    func all() -> [SettingsChatBotPermissionsCommand] {
        Mirror(reflecting: self).children.compactMap { $0.value as? SettingsChatBotPermissionsCommand }
    }
}

class SettingsChatBotAlias: Codable, ObservableObject, Identifiable {
    var id: UUID = .init()
    @Published var alias: String = "!myalias"
    @Published var replacement: String = "!moblin"

    enum CodingKeys: CodingKey {
        case id
        case alias
        case replacement
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.alias, alias)
        try container.encode(.replacement, replacement)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        alias = container.decode(.alias, String.self, "")
        replacement = container.decode(.replacement, String.self, "")
    }
}

class SettingsChatBotCustomCommand: Codable, ObservableObject, Identifiable {
    var id: UUID = .init()
    @Published var name: String = "myCommand"
    @Published var formatString: String = ""
    var permissions: SettingsChatBotPermissionsCommand = .init()
    var needsWeather: Bool = false
    var needsGeography: Bool = false
    var needsGForce: Bool = false

    enum CodingKeys: CodingKey {
        case id
        case name
        case formatString
        case permissions
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.name, name)
        try container.encode(.formatString, formatString)
        try container.encode(.permissions, permissions)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        name = container.decode(.name, String.self, "")
        formatString = container.decode(.formatString, String.self, "")
        permissions = container.decode(.permissions, SettingsChatBotPermissionsCommand.self, .init())
    }
}

enum SettingsChatBotCommandSnapshotSource: String, Codable, CaseIterable {
    case thisDevice = "This device"
    case webRemoteControl = "Web remote control"

    init(from decoder: any Decoder) throws {
        self = try SettingsChatBotCommandSnapshotSource(rawValue: decoder.singleValueContainer()
            .decode(RawValue.self)) ?? .thisDevice
    }

    func toString() -> String {
        switch self {
        case .thisDevice:
            String(localized: "This device")
        case .webRemoteControl:
            String(localized: "Web remote control")
        }
    }
}

enum SettingsChatBotCommandSnapshotWebRemoteControlMode: String, Codable, CaseIterable {
    case fallbackWhenNotLive
    case always

    init(from decoder: any Decoder) throws {
        self = try SettingsChatBotCommandSnapshotWebRemoteControlMode(rawValue: decoder.singleValueContainer()
            .decode(RawValue.self)) ?? .fallbackWhenNotLive
    }

    func toString() -> String {
        switch self {
        case .fallbackWhenNotLive:
            String(localized: "When not live")
        case .always:
            String(localized: "Always")
        }
    }
}

class SettingsChatBotCommandSnapshot: Codable, ObservableObject {
    @Published var source: SettingsChatBotCommandSnapshotSource = .thisDevice
    @Published var webRemoteControlUrl: String = ""
    @Published var webRemoteControlMode: SettingsChatBotCommandSnapshotWebRemoteControlMode =
        .fallbackWhenNotLive

    enum CodingKeys: CodingKey {
        case source
        case webRemoteControlUrl
        case webRemoteControlMode
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.source, source)
        try container.encode(.webRemoteControlUrl, webRemoteControlUrl)
        try container.encode(.webRemoteControlMode, webRemoteControlMode)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        source = container.decode(.source, SettingsChatBotCommandSnapshotSource.self, .thisDevice)
        webRemoteControlUrl = container.decode(.webRemoteControlUrl, String.self, "")
        webRemoteControlMode = container.decode(
            .webRemoteControlMode,
            SettingsChatBotCommandSnapshotWebRemoteControlMode.self,
            .fallbackWhenNotLive
        )
    }

    func effectiveSource(isLive: Bool) -> SettingsChatBotCommandSnapshotSource {
        switch source {
        case .thisDevice:
            .thisDevice
        case .webRemoteControl:
            switch webRemoteControlMode {
            case .fallbackWhenNotLive:
                isLive ? .thisDevice : .webRemoteControl
            case .always:
                .webRemoteControl
            }
        }
    }
}

class SettingsChatPredefinedMessage: Codable, Identifiable, ObservableObject {
    static let tagRed = "🌹"
    static let tagGreen = "🐸"
    static let tagBlue = "🐳"
    static let tagYellow = "🐥"
    static let tagOrange = "🦊"
    var id: UUID = .init()
    @Published var text: String = ""
    @Published var blueTag: Bool = false
    @Published var greenTag: Bool = false
    @Published var yellowTag: Bool = false
    @Published var orangeTag: Bool = false
    @Published var redTag: Bool = false

    enum CodingKeys: CodingKey {
        case id
        case text
        case blueTag
        case greenTag
        case yellowTag
        case orangeTag
        case redTag
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.text, text)
        try container.encode(.blueTag, blueTag)
        try container.encode(.greenTag, greenTag)
        try container.encode(.yellowTag, yellowTag)
        try container.encode(.orangeTag, orangeTag)
        try container.encode(.redTag, redTag)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        text = container.decode(.text, String.self, "")
        blueTag = container.decode(.blueTag, Bool.self, false)
        greenTag = container.decode(.greenTag, Bool.self, false)
        yellowTag = container.decode(.yellowTag, Bool.self, false)
        orangeTag = container.decode(.orangeTag, Bool.self, false)
        redTag = container.decode(.redTag, Bool.self, false)
    }

    func tagsString() -> String {
        var tags = ""
        if blueTag {
            tags += Self.tagBlue
        }
        if greenTag {
            tags += Self.tagGreen
        }
        if yellowTag {
            tags += Self.tagYellow
        }
        if orangeTag {
            tags += Self.tagOrange
        }
        if redTag {
            tags += Self.tagRed
        }
        return tags
    }
}

class SettingsChatPredefinedMessagesFilter: Codable, ObservableObject {
    @Published var redTag: Bool = false
    @Published var greenTag: Bool = false
    @Published var blueTag: Bool = false
    @Published var yellowTag: Bool = false
    @Published var orangeTag: Bool = false

    enum CodingKeys: CodingKey {
        case redTag
        case greenTag
        case blueTag
        case yellowTag
        case orangeTag
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.redTag, redTag)
        try container.encode(.greenTag, greenTag)
        try container.encode(.blueTag, blueTag)
        try container.encode(.yellowTag, yellowTag)
        try container.encode(.orangeTag, orangeTag)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        redTag = container.decode(.redTag, Bool.self, false)
        greenTag = container.decode(.greenTag, Bool.self, false)
        blueTag = container.decode(.blueTag, Bool.self, false)
        yellowTag = container.decode(.yellowTag, Bool.self, false)
        orangeTag = container.decode(.orangeTag, Bool.self, false)
    }

    func isEnabled() -> Bool {
        redTag || greenTag || blueTag || yellowTag || orangeTag
    }
}

class SettingsChatNickname: Codable, Identifiable, ObservableObject {
    var id: UUID = .init()
    @Published var user: String = ""
    @Published var nickname: String = ""

    enum CodingKeys: CodingKey {
        case id
        case user
        case nickname
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.user, user)
        try container.encode(.nickname, nickname)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        user = container.decode(.user, String.self, "")
        nickname = container.decode(.nickname, String.self, "")
    }

    func isMatching(user: String) -> Bool {
        isSameUsername(user, self.user)
    }
}

class SettingsChatNicknames: Codable, ObservableObject {
    @Published var nicknames: [SettingsChatNickname] = []

    enum CodingKeys: CodingKey {
        case nicknames
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.nicknames, nicknames)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        nicknames = container.decode(.nicknames, [SettingsChatNickname].self, [])
    }

    func getNickname(user: String) -> String? {
        nicknames.first(where: { $0.isMatching(user: user) })?.nickname
    }
}

class SettingsOpenAi: Codable, ObservableObject {
    private static let defaultPersonality = "You give fast and short answers."
    private static let defaultModel = "gemini-3.5-flash-lite"
    @Published var baseUrl: String = "https://generativelanguage.googleapis.com/v1beta/openai"
    @Published var apiKey: String = ""
    @Published var model: String = defaultModel
    @Published var personality: String

    init(personality: String? = nil) {
        self.personality = personality ?? SettingsOpenAi.defaultPersonality
    }

    enum CodingKeys: CodingKey {
        case baseUrl
        case apiKey
        case model
        case role
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.baseUrl, baseUrl)
        try container.encode(.apiKey, apiKey)
        try container.encode(.model, model)
        try container.encode(.role, personality)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        baseUrl = container.decode(
            .baseUrl,
            String.self,
            "https://generativelanguage.googleapis.com/v1beta/openai"
        )
        apiKey = container.decode(.apiKey, String.self, "")
        model = container.decode(.model, String.self, Self.defaultModel)
        personality = container.decode(.role, String.self, SettingsOpenAi.defaultPersonality)
    }

    func clone() -> SettingsOpenAi {
        let new = SettingsOpenAi()
        new.baseUrl = baseUrl
        new.apiKey = apiKey
        new.model = model
        new.personality = personality
        return new
    }

    func isConfigured() -> Bool {
        if isValidHttpUrl(url: baseUrl) != nil {
            return false
        }
        if apiKey.isEmpty {
            return false
        }
        if model.isEmpty {
            return false
        }
        if personality.isEmpty {
            return false
        }
        return true
    }
}

enum SettingsChatDisplayStyle: String, Codable, CaseIterable {
    case internationalName
    case internationalNameAndUsername
    case username

    func toString() -> String {
        switch self {
        case .internationalName:
            String(localized: "International name")
        case .internationalNameAndUsername:
            String(localized: "International name (Username)")
        case .username:
            String(localized: "Username")
        }
    }
}

enum SettingsVoiceType: String, Codable, CaseIterable {
    case apple
    case ttsMonster
    case elevenLabs

    init(from decoder: any Decoder) throws {
        self = try SettingsVoiceType(rawValue: decoder.singleValueContainer()
            .decode(RawValue.self)) ?? .apple
    }
}

class SettingsVoiceApple: Codable {
    var voice: String = ""
}

class SettingsVoiceTtsMonster: Codable {
    var name: String = ""
    var voiceId: String = ""
}

class SettingsVoiceElevenLabs: Codable {
    var name: String = ""
    var voiceId: String = ""

    init() {}

    enum CodingKeys: CodingKey {
        case name
        case voiceId
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.name, name)
        try container.encode(.voiceId, voiceId)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        name = container.decode(.name, String.self, "")
        voiceId = container.decode(.voiceId, String.self, "")
    }
}

class SettingsVoice: Codable, @unchecked Sendable {
    var type: SettingsVoiceType = .apple
    var apple: SettingsVoiceApple = .init()
    var ttsMonster: SettingsVoiceTtsMonster = .init()
    var elevenLabs: SettingsVoiceElevenLabs = .init()

    init() {}

    enum CodingKeys: CodingKey {
        case type
        case apple
        case ttsMonster
        case elevenLabs
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.type, type)
        try container.encode(.apple, apple)
        try container.encode(.ttsMonster, ttsMonster)
        try container.encode(.elevenLabs, elevenLabs)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        type = container.decode(.type, SettingsVoiceType.self, .apple)
        apple = container.decode(.apple, SettingsVoiceApple.self, .init())
        ttsMonster = container.decode(.ttsMonster, SettingsVoiceTtsMonster.self, .init())
        elevenLabs = container.decode(.elevenLabs, SettingsVoiceElevenLabs.self, .init())
    }
}

class SettingsElevenLabs: Codable, ObservableObject {
    @Published var apiKey: String = ""

    init() {}

    enum CodingKeys: CodingKey {
        case apiKey
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.apiKey, apiKey)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        apiKey = container.decode(.apiKey, String.self, "")
    }
}

class SettingsChat: Codable, ObservableObject {
    private static let defaultBigGifScale: Float = 2.0
    private static let defaultActivityFeedHeight: Double = 0.2
    @Published var fontSize: Float = 19.0
    @Published var font: SettingsFont = .init()
    var usernameColor: RgbColor = .init(red: 255, green: 163, blue: 0)
    @Published var usernameColorColor: Color = RgbColor(red: 255, green: 163, blue: 0).color()
    @Published var sameUsernameColor: Bool = false
    var messageColor: RgbColor = .init(red: 255, green: 255, blue: 255)
    @Published var messageColorColor: Color = RgbColor(red: 255, green: 255, blue: 255).color()
    var backgroundColor: RgbColor = .init(red: 0, green: 0, blue: 0)
    @Published var backgroundColorColor: Color = RgbColor(red: 0, green: 0, blue: 0).color()
    @Published var backgroundColorEnabled: Bool = false
    var shadowColor: RgbColor = .init(red: 0, green: 0, blue: 0)
    @Published var shadowColorColor: Color = RgbColor(red: 0, green: 0, blue: 0).color()
    @Published var shadowColorEnabled: Bool = true
    @Published var boldUsername: Bool = true
    @Published var boldMessage: Bool = true
    @Published var animatedEmotes: Bool = false
    var timestampColor: RgbColor = .init(red: 180, green: 180, blue: 180)
    @Published var timestampColorColor: Color = RgbColor(red: 180, green: 180, blue: 180).color()
    @Published var timestampColorEnabled: Bool = false
    @Published var height: Double = 0.7
    @Published var width: Double = 1.0
    @Published var activityFeedHeight: Double = defaultActivityFeedHeight
    @Published var activityFeed: Bool = true
    @Published var maximumAge: Int = 30
    @Published var maximumAgeEnabled: Bool = false
    @Published var meInUsernameColor: Bool = true
    @Published var enabled: Bool = true
    @Published var filters: [SettingsChatFilter] = []
    var textToSpeechEnabled: Bool = false
    @Published var textToSpeechDefaultLanguage: String?
    @Published var textToSpeechDetectLanguagePerMessage: Bool = false
    @Published var textToSpeechSayUsername: Bool = true
    @Published var textToSpeechSayEmotes: Bool = false
    @Published var textToSpeechRate: Float = 0.4
    @Published var textToSpeechSayVolume: Float = 0.6
    @Published var textToSpeechLanguageVoices: [String: SettingsVoice] = .init()
    @Published var textToSpeechSubscribersOnly: Bool = false
    @Published var textToSpeechSharedChat: Bool = true
    @Published var textToSpeechFilter: Bool = true
    @Published var textToSpeechFilterMentions: Bool = true
    @Published var textToSpeechFilterMentionsOnlyAtStart: Bool = false
    @Published var textToSpeechBluetoothSpeakerOnly: Bool = false
    @Published var ttsMonster: SettingsTtsMonster = .init()
    @Published var elevenLabs: SettingsElevenLabs = .init()
    @Published var mirrored: Bool = false
    @Published var botEnabled: Bool = false
    var botCommandPermissions: SettingsChatBotPermissions = .init()
    var botSendLowBatteryWarning: Bool = false
    var botCommandAi: SettingsOpenAi = .init()
    var botCommandSnapshot: SettingsChatBotCommandSnapshot = .init()
    @Published var badges: Bool = true
    var showFirstTimeChatterMessage: Bool = true
    var showNewFollowerMessage: Bool = true
    @Published var bottomPoints: Double = 80
    @Published var newMessagesAtTop: Bool = false
    @Published var textToSpeechPauseBetweenMessages: Double = 1.0
    @Published var showDeletedMessages: Bool = false
    @Published var aliases: [SettingsChatBotAlias] = []
    @Published var customCommands: [SettingsChatBotCustomCommand] = []
    @Published var predefinedMessages: [SettingsChatPredefinedMessage] = []
    @Published var predefinedMessagesFilter: SettingsChatPredefinedMessagesFilter = .init()
    @Published var nicknames: SettingsChatNicknames = .init()
    @Published var displayStyle: SettingsChatDisplayStyle = .internationalNameAndUsername
    @Published var background: Bool = false
    @Published var sharedChatIcons: Bool = true
    @Published var bigGifScale: Float = defaultBigGifScale
    @Published var compactEvents: Bool = true

    enum CodingKeys: CodingKey {
        case fontSize
        case fontFamily
        case fontStyle
        case usernameColor
        case sameUsernameColor
        case messageColor
        case backgroundColor
        case backgroundColorEnabled
        case shadowColor
        case shadowColorEnabled
        case boldUsername
        case boldMessage
        case animatedEmotes
        case timestampColor
        case timestampColorEnabled
        case height
        case width
        case activityFeed
        case activityFeedHeight
        case maximumAge
        case maximumAgeEnabled
        case meInUsernameColor
        case enabled
        case usernamesToIgnore
        case textToSpeechEnabled
        case textToSpeechDefaultLanguage
        case textToSpeechDetectLanguagePerMessage
        case textToSpeechSayUsername
        case textToSpeechSayEmotes
        case textToSpeechRate
        case textToSpeechSayVolume
        case textToSpeechLanguageVoices
        case textToSpeechSubscribersOnly
        case textToSpeechSharedChat
        case textToSpeechFilter
        case textToSpeechFilterMentions
        case textToSpeechFilterMentionsOnlyAtStart
        case textToSpeechBluetoothSpeakerOnly
        case ttsMonster
        case elevenLabs
        case mirrored
        case botEnabled
        case botCommandPermissions
        case botSendLowBatteryWarning
        case botCommandAi
        case botCommandSnapshot
        case badges
        case showFirstTimeChatterMessage
        case showNewFollowerMessage
        case bottomPoints
        case newMessagesAtTop
        case textToSpeechPauseBetweenMessages
        case showDeletedMessages
        case aliases
        case customCommands
        case predefinedMessages
        case predefinedMessagesFilter
        case sendMessagesTo
        case nicknames
        case displayStyle
        case background
        case sharedChatIcons
        case bigGifScale
        case compactEvents
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.fontSize, fontSize)
        try container.encode(.fontFamily, font.family)
        try container.encode(.fontStyle, font.style)
        try container.encode(.usernameColor, usernameColor)
        try container.encode(.sameUsernameColor, sameUsernameColor)
        try container.encode(.messageColor, messageColor)
        try container.encode(.backgroundColor, backgroundColor)
        try container.encode(.backgroundColorEnabled, backgroundColorEnabled)
        try container.encode(.shadowColor, shadowColor)
        try container.encode(.shadowColorEnabled, shadowColorEnabled)
        try container.encode(.boldUsername, boldUsername)
        try container.encode(.boldMessage, boldMessage)
        try container.encode(.animatedEmotes, animatedEmotes)
        try container.encode(.timestampColor, timestampColor)
        try container.encode(.timestampColorEnabled, timestampColorEnabled)
        try container.encode(.height, height)
        try container.encode(.width, width)
        try container.encode(.activityFeed, activityFeed)
        try container.encode(.activityFeedHeight, activityFeedHeight)
        try container.encode(.maximumAge, maximumAge)
        try container.encode(.maximumAgeEnabled, maximumAgeEnabled)
        try container.encode(.meInUsernameColor, meInUsernameColor)
        try container.encode(.enabled, enabled)
        try container.encode(.usernamesToIgnore, filters)
        try container.encode(.textToSpeechEnabled, textToSpeechEnabled)
        try container.encode(.textToSpeechDefaultLanguage, textToSpeechDefaultLanguage)
        try container.encode(.textToSpeechDetectLanguagePerMessage, textToSpeechDetectLanguagePerMessage)
        try container.encode(.textToSpeechSayUsername, textToSpeechSayUsername)
        try container.encode(.textToSpeechSayEmotes, textToSpeechSayEmotes)
        try container.encode(.textToSpeechRate, textToSpeechRate)
        try container.encode(.textToSpeechSayVolume, textToSpeechSayVolume)
        try container.encode(.textToSpeechLanguageVoices, textToSpeechLanguageVoices)
        try container.encode(.textToSpeechSubscribersOnly, textToSpeechSubscribersOnly)
        try container.encode(.textToSpeechSharedChat, textToSpeechSharedChat)
        try container.encode(.textToSpeechFilter, textToSpeechFilter)
        try container.encode(.textToSpeechFilterMentions, textToSpeechFilterMentions)
        try container.encode(.textToSpeechFilterMentionsOnlyAtStart, textToSpeechFilterMentionsOnlyAtStart)
        try container.encode(.textToSpeechBluetoothSpeakerOnly, textToSpeechBluetoothSpeakerOnly)
        try container.encode(.ttsMonster, ttsMonster)
        try container.encode(.elevenLabs, elevenLabs)
        try container.encode(.mirrored, mirrored)
        try container.encode(.botEnabled, botEnabled)
        try container.encode(.botCommandPermissions, botCommandPermissions)
        try container.encode(.botSendLowBatteryWarning, botSendLowBatteryWarning)
        try container.encode(.botCommandAi, botCommandAi)
        try container.encode(.botCommandSnapshot, botCommandSnapshot)
        try container.encode(.badges, badges)
        try container.encode(.showFirstTimeChatterMessage, showFirstTimeChatterMessage)
        try container.encode(.showNewFollowerMessage, showNewFollowerMessage)
        try container.encode(.bottomPoints, bottomPoints)
        try container.encode(.newMessagesAtTop, newMessagesAtTop)
        try container.encode(.textToSpeechPauseBetweenMessages, textToSpeechPauseBetweenMessages)
        try container.encode(.showDeletedMessages, showDeletedMessages)
        try container.encode(.aliases, aliases)
        try container.encode(.customCommands, customCommands)
        try container.encode(.predefinedMessages, predefinedMessages)
        try container.encode(.predefinedMessagesFilter, predefinedMessagesFilter)
        try container.encode(.nicknames, nicknames)
        try container.encode(.displayStyle, displayStyle)
        try container.encode(.background, background)
        try container.encode(.sharedChatIcons, sharedChatIcons)
        try container.encode(.bigGifScale, bigGifScale)
        try container.encode(.compactEvents, compactEvents)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        fontSize = container.decode(.fontSize, Float.self, 19.0)
        font.family = container.decode(.fontFamily, String?.self, nil)
        font.style = container.decode(.fontStyle, String.self, "")
        usernameColor = container.decode(.usernameColor, RgbColor.self, .init(red: 255, green: 163, blue: 0))
        usernameColorColor = usernameColor.color()
        sameUsernameColor = container.decode(.sameUsernameColor, Bool.self, false)
        messageColor = container.decode(.messageColor, RgbColor.self, .init(red: 255, green: 255, blue: 255))
        messageColorColor = messageColor.color()
        backgroundColor = container.decode(.backgroundColor, RgbColor.self, .init(red: 0, green: 0, blue: 0))
        backgroundColorColor = backgroundColor.color()
        backgroundColorEnabled = container.decode(.backgroundColorEnabled, Bool.self, false)
        shadowColor = container.decode(.shadowColor, RgbColor.self, .init(red: 0, green: 0, blue: 0))
        shadowColorColor = shadowColor.color()
        shadowColorEnabled = container.decode(.shadowColorEnabled, Bool.self, true)
        boldUsername = container.decode(.boldUsername, Bool.self, true)
        boldMessage = container.decode(.boldMessage, Bool.self, true)
        animatedEmotes = container.decode(.animatedEmotes, Bool.self, false)
        timestampColor = container.decode(
            .timestampColor,
            RgbColor.self,
            .init(red: 180, green: 180, blue: 180)
        )
        timestampColorColor = timestampColor.color()
        timestampColorEnabled = container.decode(.timestampColorEnabled, Bool.self, false)
        height = container.decode(.height, Double.self, 0.7)
        width = container.decode(.width, Double.self, 1.0)
        activityFeed = container.decode(.activityFeed, Bool.self, true)
        activityFeedHeight = container.decode(
            .activityFeedHeight,
            Double.self,
            Self.defaultActivityFeedHeight
        )
        maximumAge = container.decode(.maximumAge, Int.self, 30)
        maximumAgeEnabled = container.decode(.maximumAgeEnabled, Bool.self, false)
        meInUsernameColor = container.decode(.meInUsernameColor, Bool.self, true)
        enabled = container.decode(.enabled, Bool.self, true)
        filters = container.decode(.usernamesToIgnore, [SettingsChatFilter].self, [])
        textToSpeechEnabled = container.decode(.textToSpeechEnabled, Bool.self, false)
        textToSpeechDefaultLanguage = container.decode(.textToSpeechDefaultLanguage, String?.self, nil)
        textToSpeechDetectLanguagePerMessage = container.decode(
            .textToSpeechDetectLanguagePerMessage,
            Bool.self,
            false
        )
        textToSpeechSayUsername = container.decode(.textToSpeechSayUsername, Bool.self, true)
        textToSpeechSayEmotes = container.decode(.textToSpeechSayEmotes, Bool.self, false)
        textToSpeechRate = container.decode(.textToSpeechRate, Float.self, 0.4)
        textToSpeechSayVolume = container.decode(.textToSpeechSayVolume, Float.self, 0.6)
        textToSpeechLanguageVoices = container.decode(.textToSpeechLanguageVoices,
                                                      [String: SettingsVoice].self,
                                                      .init())
        for (languageCode, voice) in container.decode(
            .textToSpeechLanguageVoices,
            [String: String].self,
            .init()
        ) {
            let settingsVoice = SettingsVoice()
            settingsVoice.apple.voice = voice
            textToSpeechLanguageVoices[languageCode] = settingsVoice
        }
        textToSpeechSubscribersOnly = container.decode(.textToSpeechSubscribersOnly, Bool.self, false)
        textToSpeechSharedChat = container.decode(.textToSpeechSharedChat, Bool.self, true)
        textToSpeechFilter = container.decode(.textToSpeechFilter, Bool.self, true)
        textToSpeechFilterMentions = container.decode(.textToSpeechFilterMentions, Bool.self, true)
        textToSpeechFilterMentionsOnlyAtStart = container.decode(
            .textToSpeechFilterMentionsOnlyAtStart,
            Bool.self,
            false
        )
        textToSpeechBluetoothSpeakerOnly = container.decode(
            .textToSpeechBluetoothSpeakerOnly,
            Bool.self,
            false
        )
        ttsMonster = container.decode(.ttsMonster, SettingsTtsMonster.self, .init())
        elevenLabs = container.decode(.elevenLabs, SettingsElevenLabs.self, .init())
        mirrored = container.decode(.mirrored, Bool.self, false)
        botEnabled = container.decode(.botEnabled, Bool.self, false)
        botCommandPermissions = container.decode(
            .botCommandPermissions,
            SettingsChatBotPermissions.self,
            .init()
        )
        botSendLowBatteryWarning = container.decode(.botSendLowBatteryWarning, Bool.self, false)
        botCommandAi = container.decode(.botCommandAi, SettingsOpenAi.self, .init())
        botCommandSnapshot = container.decode(
            .botCommandSnapshot,
            SettingsChatBotCommandSnapshot.self,
            .init()
        )
        badges = container.decode(.badges, Bool.self, true)
        showFirstTimeChatterMessage = container.decode(.showFirstTimeChatterMessage, Bool.self, true)
        showNewFollowerMessage = container.decode(.showNewFollowerMessage, Bool.self, true)
        bottomPoints = container.decode(.bottomPoints, Double.self, 80)
        newMessagesAtTop = container.decode(.newMessagesAtTop, Bool.self, false)
        textToSpeechPauseBetweenMessages = container.decode(
            .textToSpeechPauseBetweenMessages,
            Double.self,
            1.0
        )
        showDeletedMessages = container.decode(.showDeletedMessages, Bool.self, false)
        aliases = container.decode(.aliases, [SettingsChatBotAlias].self, [])
        customCommands = container.decode(.customCommands, [SettingsChatBotCustomCommand].self, [])
        predefinedMessages = container.decode(.predefinedMessages, [SettingsChatPredefinedMessage].self, [])
        predefinedMessagesFilter = container.decode(
            .predefinedMessagesFilter,
            SettingsChatPredefinedMessagesFilter.self,
            .init()
        )
        nicknames = container.decode(.nicknames, SettingsChatNicknames.self, .init())
        displayStyle = container.decode(.displayStyle, SettingsChatDisplayStyle.self, .internationalName)
        background = container.decode(.background, Bool.self, false)
        sharedChatIcons = container.decode(.sharedChatIcons, Bool.self, true)
        bigGifScale = container.decode(.bigGifScale, Float.self, Self.defaultBigGifScale)
        compactEvents = container.decode(.compactEvents, Bool.self, true)
    }

    func removeSecrets() {
        ttsMonster.apiToken = ""
        elevenLabs.apiKey = ""
        botCommandAi.baseUrl = ""
        botCommandAi.apiKey = ""
    }

    func keepSecrets(from old: SettingsChat) {
        ttsMonster.apiToken = old.ttsMonster.apiToken
        elevenLabs.apiKey = old.elevenLabs.apiKey
        botCommandAi.baseUrl = old.botCommandAi.baseUrl
        botCommandAi.apiKey = old.botCommandAi.apiKey
    }
}
