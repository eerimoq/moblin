import Foundation
@testable import Moblin
import Testing

private let olderVersion = """
{
    "quickButtons": {"twoColumns": false},
    "globalButtons": [{"type": "Torch", "page": 2, "enabled": false}],
    "streamButtonColor": {"red": 1, "green": 2, "blue": 3},
    "show": {"chat": false},
    "bigAudioLevelMeter": true,
    "verticalButtons": true,
    "bigButtons": true,
    "externalDisplayContent": "Chat",
    "networkInterfaceNames": [{"id": "\(UUID())", "interfaceName": "en5", "name": "Modem"}],
    "lowBitrateWarning": false,
    "startStopRecordingConfirmations": false,
    "vibrate": true,
    "autoRotateToPortrait": true,
    "portrait": true,
    "portraitVideoOffsetFromTop": 0.5
}
"""

private func decoded(_ json: String) -> SettingsDisplay {
    try! JSONDecoder().decode(Database.self, from: json.data(using: .utf8)!).display
}

private func keys(_ value: some Encodable) -> Set<String> {
    try! Set((JSONSerialization.jsonObject(with: JSONEncoder().encode(value)) as! [String: Any]).keys)
}

@MainActor
struct SettingsDisplaySuite {
    @Test
    func olderVersionQuickButtons() {
        let display = decoded(olderVersion)
        #expect(!display.quickButtons.twoColumns)
        #expect(display.buttons.map(\.type) == [.torch])
        #expect(display.buttons.map(\.page) == [2])
        #expect(display.buttons.map(\.enabled) == [false])
    }

    @Test
    func olderVersionStreamButtonColor() {
        #expect(decoded(olderVersion).streamButtonColor == RgbColor(red: 1, green: 2, blue: 3))
    }

    @Test
    func olderVersionLocalOverlays() {
        let display = decoded(olderVersion)
        #expect(!display.show.chat)
        #expect(display.bigAudioLevelMeter)
        #expect(display.zoomAndSceneButtonsLayout == .vertical)
        #expect(display.zoomAndSceneBigButtons)
    }

    @Test
    func olderVersionGeneral() {
        let display = decoded(olderVersion)
        #expect(display.externalDisplayContent == .chat)
        #expect(display.networkInterfaceNames.map(\.name) == ["Modem"])
        #expect(!display.lowBitrateWarning)
        #expect(!display.startStopRecordingConfirmations)
        #expect(display.vibrate)
        #expect(display.autoRotateToPortrait)
        #expect(display.portrait)
        #expect(display.portraitVideoOffsetFromTop == 0.5)
    }

    @Test
    func migratedOnce() {
        let display = decoded("""
        {"display": {}, "displayMigrated": true, "vibrate": true, "bigButtons": true}
        """)
        #expect(!display.vibrate)
        #expect(!display.zoomAndSceneBigButtons)
    }

    @Test
    func olderVersionIsNotWritten() throws {
        let database = try JSONDecoder().decode(
            Database.self,
            from: #require(olderVersion.data(using: .utf8))
        )
        #expect(keys(database).isDisjoint(with: keys(database.display).union([
            "globalButtons",
            "bigButtons",
        ])))
    }

    @Test
    func quickButtonIdIsNotEncoded() {
        #expect(!keys(decoded(olderVersion).buttons[0]).contains("id"))
    }

    @Test
    func roundTrip() throws {
        let database = try JSONDecoder().decode(
            Database.self,
            from: #require(olderVersion.data(using: .utf8))
        )
        let display = try JSONDecoder().decode(Database.self, from: JSONEncoder().encode(database)).display
        #expect(display.vibrate)
        #expect(display.zoomAndSceneBigButtons)
        #expect(display.buttons.map(\.type) == [.torch])
    }
}
