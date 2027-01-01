import Foundation

enum SettingsScreenCaptureType: String, Codable, CaseIterable {
    case display = "Display"
    case application = "Application"
    case window = "Window"

    init(from decoder: any Decoder) throws {
        self = try SettingsScreenCaptureType(rawValue: decoder.singleValueContainer()
            .decode(RawValue.self)) ?? .display
    }

    func toString() -> String {
        switch self {
        case .display:
            String(localized: "Display")
        case .application:
            String(localized: "Application")
        case .window:
            String(localized: "Window")
        }
    }
}

class SettingsScreenCapture: Codable, Identifiable, ObservableObject, Named {
    static let baseName = String(localized: "My screen capture")
    var id: UUID = .init()
    @Published var name: String = baseName
    @Published var type: SettingsScreenCaptureType = .display
    @Published var displayUuid: String = ""
    @Published var bundleIdentifier: String = ""
    @Published var applicationName: String = ""
    @Published var windowId: UInt32 = 0
    @Published var windowTitle: String = ""
    @Published var showCursor: Bool = true

    enum CodingKeys: CodingKey {
        case id
        case name
        case type
        case displayUuid
        case bundleIdentifier
        case applicationName
        case windowId
        case windowTitle
        case showCursor
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.id, id)
        try container.encode(.name, name)
        try container.encode(.type, type)
        try container.encode(.displayUuid, displayUuid)
        try container.encode(.bundleIdentifier, bundleIdentifier)
        try container.encode(.applicationName, applicationName)
        try container.encode(.windowId, windowId)
        try container.encode(.windowTitle, windowTitle)
        try container.encode(.showCursor, showCursor)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        id = container.decode(.id, UUID.self, .init())
        name = container.decode(.name, String.self, Self.baseName)
        type = container.decode(.type, SettingsScreenCaptureType.self, .display)
        displayUuid = container.decode(.displayUuid, String.self, "")
        bundleIdentifier = container.decode(.bundleIdentifier, String.self, "")
        applicationName = container.decode(.applicationName, String.self, "")
        windowId = container.decode(.windowId, UInt32.self, 0)
        windowTitle = container.decode(.windowTitle, String.self, "")
        showCursor = container.decode(.showCursor, Bool.self, true)
    }

    func camera() -> String {
        screenCaptureCamera(name: name)
    }

    func setType(type: SettingsScreenCaptureType) {
        self.type = type
        displayUuid = ""
        bundleIdentifier = ""
        applicationName = ""
        windowId = 0
        windowTitle = ""
    }

    func toTarget() -> MacScreenCaptureTarget? {
        let kind: MacScreenCaptureTargetKind
        switch type {
        case .display:
            guard !displayUuid.isEmpty else {
                return nil
            }
            kind = .display(uuid: displayUuid)
        case .application:
            guard !bundleIdentifier.isEmpty else {
                return nil
            }
            kind = .application(bundleIdentifier: bundleIdentifier)
        case .window:
            guard windowId != 0 else {
                return nil
            }
            kind = .window(bundleIdentifier: bundleIdentifier, id: windowId)
        }
        return MacScreenCaptureTarget(id: id, name: camera(), kind: kind, showCursor: showCursor)
    }
}

class SettingsScreenCaptures: Codable, ObservableObject {
    @Published var captures: [SettingsScreenCapture] = []

    enum CodingKeys: CodingKey {
        case captures
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.captures, captures)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.settingsContainer(keyedBy: CodingKeys.self)
        captures = container.decode(.captures, [SettingsScreenCapture].self, [])
    }
}
