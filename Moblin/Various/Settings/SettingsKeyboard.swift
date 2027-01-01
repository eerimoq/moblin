import Foundation

class SettingsKeyboardKey: Codable, Identifiable, ObservableObject {
    var id: UUID = .init()
    @Published var key: String = ""
    @Published var global: Bool = false
    @Published var function: SettingsControllerFunction = .unused
    @Published var functionData: SettingsControllerFunctionData = .init()

    init() {}

    enum CodingKeys: SettingsControllerFunctionCodingKeys {
        case id
        case key
        case global
        case function
        case sceneId
        case widgetId
        case gimbalPresetId
        case gimbalMotion
        case macroId
        case streamDeckLayoutId
        case soundId
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.key, key)
        try container.encode(.global, global)
        try container.encode(.function, function)
        try functionData.encode(to: &container, function: function)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        key = container.decode(.key, String.self, "")
        global = container.decode(.global, Bool.self, false)
        function = container.decode(.function, SettingsControllerFunction.self, .unused)
        functionData = .init(from: container, function: function)
    }
}

class SettingsKeyboard: Codable, ObservableObject {
    @Published var keys: [SettingsKeyboardKey] = []
    @Published var globalControl: Bool = true
    @Published var globalOption: Bool = true
    @Published var globalShift: Bool = false
    @Published var globalCommand: Bool = true

    init() {}

    enum CodingKeys: CodingKey {
        case keys
        case globalControl
        case globalOption
        case globalShift
        case globalCommand
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.keys, keys)
        try container.encode(.globalControl, globalControl)
        try container.encode(.globalOption, globalOption)
        try container.encode(.globalShift, globalShift)
        try container.encode(.globalCommand, globalCommand)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        keys = container.decode(.keys, [SettingsKeyboardKey].self, [])
        globalControl = container.decode(.globalControl, Bool.self, true)
        globalOption = container.decode(.globalOption, Bool.self, true)
        globalShift = container.decode(.globalShift, Bool.self, false)
        globalCommand = container.decode(.globalCommand, Bool.self, true)
    }
}
