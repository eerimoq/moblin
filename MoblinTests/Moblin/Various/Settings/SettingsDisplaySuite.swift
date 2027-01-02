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
    func changesAreWrittenForOlderVersions() throws {
        let database = try JSONDecoder().decode(Database.self, from: Data(olderVersion.utf8))
        let display = database.display
        display.quickButtons.twoColumns = true
        display.buttons[0].page = 3
        display.streamButtonColor = RgbColor(red: 4, green: 5, blue: 6)
        display.show.chat = true
        display.bigAudioLevelMeter = false
        display.zoomAndSceneButtonsLayout = .stacked
        display.zoomAndSceneBigButtons = false
        display.externalDisplayContent = .stream
        display.networkInterfaceNames[0].name = "Modem 2"
        display.lowBitrateWarning = true
        display.startStopRecordingConfirmations = true
        display.vibrate = false
        display.autoRotateToPortrait = false
        display.portrait = false
        display.portraitVideoOffsetFromTop = 0.25
        var written = try #require(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(database)) as? [String: Any]
        )
        written["display"] = nil
        written["displayMigrated"] = nil
        let decoded = try JSONDecoder().decode(
            Database.self,
            from: JSONSerialization.data(withJSONObject: written)
        ).display
        #expect(decoded.quickButtons.twoColumns)
        #expect(decoded.buttons.map(\.page) == [3])
        #expect(decoded.streamButtonColor == RgbColor(red: 4, green: 5, blue: 6))
        #expect(decoded.show.chat)
        #expect(!decoded.bigAudioLevelMeter)
        #expect(decoded.zoomAndSceneButtonsLayout == .stacked)
        #expect(!decoded.zoomAndSceneBigButtons)
        #expect(decoded.externalDisplayContent == .stream)
        #expect(decoded.networkInterfaceNames.map(\.name) == ["Modem 2"])
        #expect(decoded.lowBitrateWarning)
        #expect(decoded.startStopRecordingConfirmations)
        #expect(!decoded.vibrate)
        #expect(!decoded.autoRotateToPortrait)
        #expect(!decoded.portrait)
        #expect(decoded.portraitVideoOffsetFromTop == 0.25)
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
