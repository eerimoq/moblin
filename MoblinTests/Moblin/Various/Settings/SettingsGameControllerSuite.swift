import Foundation
@testable import Moblin
import Testing

struct SettingsGameControllerSuite {
    @Test
    func playSoundButtonSurvivesEncodeAndDecode() throws {
        let soundId = UUID()
        let button = SettingsGameControllerButton()
        button.function = .playSound
        button.functionData.soundId = soundId
        let decoded = try JSONDecoder().decode(SettingsGameControllerButton.self,
                                               from: JSONEncoder().encode(button))
        #expect(decoded.function == .playSound)
        #expect(decoded.functionData.soundId == soundId)
    }

    @Test
    func onlyMembersUsedByFunctionAreEncoded() throws {
        let key = SettingsKeyboardKey()
        key.function = .scene
        key.functionData.sceneId = UUID()
        key.functionData.macroId = UUID()
        let decoded = try JSONDecoder().decode(SettingsKeyboardKey.self, from: JSONEncoder().encode(key))
        #expect(decoded.functionData.sceneId == key.functionData.sceneId)
        #expect(decoded.functionData.macroId == nil)
    }

    @Test
    func onlyMembersUsedByFunctionAreDecoded() throws {
        let sceneId = UUID()
        let key = try JSONDecoder().decode(
            SettingsKeyboardKey.self,
            from: Data(#"{"function":"Scene","sceneId":"\#(sceneId)","macroId":"\#(UUID())"}"#.utf8)
        )
        #expect(key.functionData.sceneId == sceneId)
        #expect(key.functionData.macroId == nil)
    }

    @Test
    func memberOfAnotherFunctionIsRefusedOverRemoteControl() {
        let key = SettingsKeyboardKey()
        key.function = .scene
        let patch = RemoteControlJsonValue.object(["macroId": .string(UUID().uuidString)])
        #expect((try? remoteControlPatched(key, patch)) == nil)
    }

    @Test
    func playSoundButtonDefaultsWhenMissingFromSettings() throws {
        let button = try JSONDecoder().decode(SettingsGameControllerButton.self, from: Data("{}".utf8))
        #expect(button.functionData.soundId == nil)
    }

    @Test
    func playSoundGimbalButtonsSurviveEncodeAndDecode() throws {
        let shutterSoundId = UUID()
        let flipSoundId = UUID()
        let gimbal = SettingsGimbal()
        gimbal.functionShutter = .playSound
        gimbal.functionDataShutter.soundId = shutterSoundId
        gimbal.functionFlip = .playSound
        gimbal.functionDataFlip.soundId = flipSoundId
        let decoded = try JSONDecoder().decode(SettingsGimbal.self, from: JSONEncoder().encode(gimbal))
        #expect(decoded.functionDataShutter.soundId == shutterSoundId)
        #expect(decoded.functionDataFlip.soundId == flipSoundId)
    }
}
