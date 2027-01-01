import Foundation

class SettingsSelfieStick: Codable, ObservableObject {
    @Published var enabled: Bool = false
    @Published var function: SettingsControllerFunction = .switchScene
    @Published var functionData: SettingsControllerFunctionData = .init()

    enum CodingKeys: SettingsControllerFunctionCodingKeys {
        case enabled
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
        try container.encode(.enabled, enabled)
        try container.encode(.function, function)
        try functionData.encode(to: &container, function: function)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        enabled = container.decode(.enabled, Bool.self, false)
        function = container.decode(.function, SettingsControllerFunction.self, .switchScene)
        functionData = .init(from: container, function: function)
    }
}
