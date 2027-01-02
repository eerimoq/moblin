import Foundation
@testable import Moblin
import Testing

private func json(_ text: String) -> RemoteControlJsonValue {
    try! JSONDecoder().decode(RemoteControlJsonValue.self, from: Data(text.utf8))
}

private func copy(_ audio: SettingsAudio) -> SettingsAudio {
    try! JSONDecoder().decode(SettingsAudio.self, from: JSONEncoder().encode(audio))
}

private func isValid(live: Bool = false,
                     mixer: Bool = true,
                     codec: SettingsStreamAudioCodec = .aac,
                     _ edit: (SettingsAudio) -> Void) -> Bool
{
    let audio = SettingsAudio()
    let new = copy(audio)
    edit(new)
    return isValidRemoteControlAudioUpdate(audio: audio,
                                           new: new,
                                           isLiveOrRecording: live,
                                           audioMixer: mixer,
                                           codec: codec)
}

struct RemoteControlAudioConfigValidationSuite {
    @Test
    func unchangedIsValid() {
        #expect(isValid(live: true) { _ in })
    }

    @Test
    func gainInRange() {
        #expect(isValid { $0.gainDb = 24 })
        #expect(!isValid { $0.gainDb = 25 })
        #expect(!isValid { $0.gainDb = -1 })
    }

    @Test
    func togglesWhileLive() {
        #expect(isValid(live: true) { $0.preferStereoMic = true })
        #expect(isValid(live: true) { $0.bluetoothOutputOnly = false })
    }

    @Test
    func outputChannels() {
        #expect(isValid { $0.outputToInputChannelsMap.channel1 = -1 })
        #expect(isValid { $0.outputToInputChannelsMap.channel2 = 5 })
        #expect(!isValid { $0.outputToInputChannelsMap.channel1 = -2 })
        #expect(!isValid(live: true) { $0.outputToInputChannelsMap.channel1 = 1 })
        #expect(!isValid(live: true) { $0.outputToInputChannelsMap.channel2 = 0 })
    }

    @Test
    func mixerFormat() {
        #expect(isValid { $0.mixerChannels = .stereo })
        #expect(isValid { $0.mixerSampleRate = .hz44100 })
        #expect(!isValid(codec: .opus) { $0.mixerSampleRate = .hz44100 })
        #expect(!isValid(live: true) { $0.mixerChannels = .stereo })
        #expect(!isValid(mixer: false) { $0.mixerChannels = .stereo })
        #expect(!isValid(mixer: false) { $0.mixerSampleRate = .hz44100 })
    }

    @Test
    func patchKeepsTheRest() throws {
        let audio = SettingsAudio()
        audio.preferStereoMic = true
        let patch = json(#"{"gainDb":6,"audioOutputToInputChannelsMap":{"channel2":-1}}"#)
        let patched = try #require(try remoteControlPatched(audio, patch))
        #expect(patched.gainDb == 6)
        #expect(patched.preferStereoMic)
        #expect(patched.outputToInputChannelsMap.channel1 == 0)
        #expect(patched.outputToInputChannelsMap.channel2 == -1)
    }

    @Test
    func requestsDecode() throws {
        func decoded(_ text: String) throws -> RemoteControlRequest {
            try JSONDecoder().decode(RemoteControlRequest.self, from: Data(text.utf8))
        }
        guard case .getAudio = try decoded(#"{"getAudio":{}}"#) else {
            Issue.record("Not getAudio")
            return
        }
        guard case let .updateAudio(audio: value) = try decoded(#"{"updateAudio":{"audio":{"gainDb":3}}}"#)
        else {
            Issue.record("Not updateAudio")
            return
        }
        let audio = try #require(try remoteControlDecoded(SettingsAudio.self, value))
        #expect(audio.gainDb == 3)
        #expect(audio.bluetoothOutputOnly)
        guard case let .patchAudio(patch: patch) = try decoded(#"{"patchAudio":{"patch":{"gainDb":3}}}"#)
        else {
            Issue.record("Not patchAudio")
            return
        }
        #expect(patch == json(#"{"gainDb":3}"#))
    }
}
