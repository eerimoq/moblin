import SwiftUI

class SettingsDisplay: Codable, ObservableObject {
    var quickButtons: SettingsQuickButtons = .init()
    @Published var buttons: [SettingsQuickButton] = []
    var streamButtonColor: RgbColor = defaultStreamButtonColor
    @Published var streamButtonColorColor: Color = defaultStreamButtonColor.color()
    var show: SettingsShow = .init()
    @Published var bigAudioLevelMeter: Bool = false
    @Published var zoomAndSceneButtonsLayout: SettingsZoomAndSceneButtonsLayout = .stacked
    @Published var zoomAndSceneBigButtons: Bool = false
    @Published var externalDisplayContent: SettingsExternalDisplayContent = .stream
    @Published var networkInterfaceNames: [SettingsNetworkInterfaceName] = []
    @Published var lowBitrateWarning: Bool = true
    @Published var startStopRecordingConfirmations: Bool = true
    @Published var vibrate: Bool = false
    @Published var autoRotateToPortrait: Bool = false
    @Published var portrait: Bool = false
    var portraitVideoOffsetFromTop: Double = 0.0

    init() {}

    enum CodingKeys: CodingKey {
        case quickButtons
        case buttons
        case streamButtonColor
        case show
        case bigAudioLevelMeter
        case zoomAndSceneButtonsLayout
        case zoomAndSceneBigButtons
        case externalDisplayContent
        case networkInterfaceNames
        case lowBitrateWarning
        case startStopRecordingConfirmations
        case vibrate
        case autoRotateToPortrait
        case portrait
        case portraitVideoOffsetFromTop
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.quickButtons, quickButtons)
        try container.encode(.buttons, buttons)
        try container.encode(.streamButtonColor, streamButtonColor)
        try container.encode(.show, show)
        try container.encode(.bigAudioLevelMeter, bigAudioLevelMeter)
        try container.encode(.zoomAndSceneButtonsLayout, zoomAndSceneButtonsLayout)
        try container.encode(.zoomAndSceneBigButtons, zoomAndSceneBigButtons)
        try container.encode(.externalDisplayContent, externalDisplayContent)
        try container.encode(.networkInterfaceNames, networkInterfaceNames)
        try container.encode(.lowBitrateWarning, lowBitrateWarning)
        try container.encode(.startStopRecordingConfirmations, startStopRecordingConfirmations)
        try container.encode(.vibrate, vibrate)
        try container.encode(.autoRotateToPortrait, autoRotateToPortrait)
        try container.encode(.portrait, portrait)
        try container.encode(.portraitVideoOffsetFromTop, portraitVideoOffsetFromTop)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        quickButtons = container.decode(.quickButtons, SettingsQuickButtons.self, .init())
        buttons = container.decode(.buttons, [SettingsQuickButton].self, [])
        streamButtonColor = container.decode(.streamButtonColor, RgbColor.self, defaultStreamButtonColor)
        streamButtonColorColor = streamButtonColor.color()
        show = container.decode(.show, SettingsShow.self, .init())
        bigAudioLevelMeter = container.decode(.bigAudioLevelMeter, Bool.self, false)
        zoomAndSceneButtonsLayout = container.decode(
            .zoomAndSceneButtonsLayout,
            SettingsZoomAndSceneButtonsLayout.self,
            .stacked
        )
        zoomAndSceneBigButtons = container.decode(.zoomAndSceneBigButtons, Bool.self, false)
        externalDisplayContent = container.decode(
            .externalDisplayContent,
            SettingsExternalDisplayContent.self,
            .stream
        )
        networkInterfaceNames = container.decode(
            .networkInterfaceNames,
            [SettingsNetworkInterfaceName].self,
            []
        )
        lowBitrateWarning = container.decode(.lowBitrateWarning, Bool.self, true)
        startStopRecordingConfirmations = container.decode(.startStopRecordingConfirmations, Bool.self, true)
        vibrate = container.decode(.vibrate, Bool.self, false)
        autoRotateToPortrait = container.decode(.autoRotateToPortrait, Bool.self, false)
        portrait = container.decode(.portrait, Bool.self, false)
        portraitVideoOffsetFromTop = container.decode(.portraitVideoOffsetFromTop, Double.self, 0.0)
    }
}
