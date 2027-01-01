import Foundation

class SettingsCamera: Codable, ObservableObject {
    var zoom: SettingsZoom = .init()
    @Published var tapToFocus: Bool = false
    @Published var videoStabilizationMode: SettingsVideoStabilizationMode = .off
    var color: SettingsColor = .init()
    @Published var mirrorFrontCamera: SettingsMirrorFrontCamera = .streamAndScreen
    @Published var alwaysAttachCameraPreview: Bool = false
    @Published var alwaysAttachPhotoShoot: Bool = false
    @Published var controlsEnabled: Bool = false
    @Published var fixedHorizon: Bool = false

    init() {}

    enum CodingKeys: CodingKey {
        case zoom
        case tapToFocus
        case videoStabilizationMode
        case color
        case mirrorFrontCamera
        case alwaysAttachCameraPreview
        case alwaysAttachPhotoShoot
        case controlsEnabled
        case fixedHorizon
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.zoom, zoom)
        try container.encode(.tapToFocus, tapToFocus)
        try container.encode(.videoStabilizationMode, videoStabilizationMode)
        try container.encode(.color, color)
        try container.encode(.mirrorFrontCamera, mirrorFrontCamera)
        try container.encode(.alwaysAttachCameraPreview, alwaysAttachCameraPreview)
        try container.encode(.alwaysAttachPhotoShoot, alwaysAttachPhotoShoot)
        try container.encode(.controlsEnabled, controlsEnabled)
        try container.encode(.fixedHorizon, fixedHorizon)
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        zoom = container.decode(.zoom, SettingsZoom.self, .init())
        tapToFocus = container.decode(.tapToFocus, Bool.self, false)
        videoStabilizationMode = container.decode(
            .videoStabilizationMode,
            SettingsVideoStabilizationMode.self,
            .off
        )
        color = container.decode(.color, SettingsColor.self, .init())
        mirrorFrontCamera = container.decode(
            .mirrorFrontCamera,
            SettingsMirrorFrontCamera.self,
            .streamAndScreen
        )
        alwaysAttachCameraPreview = container.decode(.alwaysAttachCameraPreview, Bool.self, false)
        alwaysAttachPhotoShoot = container.decode(.alwaysAttachPhotoShoot, Bool.self, false)
        controlsEnabled = container.decode(.controlsEnabled, Bool.self, false)
        fixedHorizon = container.decode(.fixedHorizon, Bool.self, false)
    }
}
