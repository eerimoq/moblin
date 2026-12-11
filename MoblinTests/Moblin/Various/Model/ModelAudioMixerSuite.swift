import Foundation
@testable import Moblin
import Testing

private func createBuiltinMic(_ orientation: SettingsMic, _ dataSourceId: Int) -> SettingsMicsMic {
    let mic = SettingsMicsMic(
        name: orientation.rawValue,
        inputUid: "BuiltInMicrophoneDevice",
        connected: true
    )
    mic.dataSourceId = dataSourceId
    mic.builtInOrientation = orientation
    return mic
}

private func createMixedMic(_ mic: SettingsMicsMic) -> SettingsMicsMic {
    let mixedMic = SettingsMicsMic(name: mic.name, inputUid: mic.inputUid, connected: mic.connected)
    mixedMic.dataSourceId = mic.dataSourceId
    mixedMic.builtInOrientation = mic.builtInOrientation
    mixedMic.mixed = true
    return mixedMic
}

private func createDisconnectedMic(_ mic: SettingsMicsMic) -> SettingsMicsMic {
    let disconnectedMic = SettingsMicsMic(name: mic.name, inputUid: mic.inputUid, connected: false)
    disconnectedMic.dataSourceId = mic.dataSourceId
    disconnectedMic.builtInOrientation = mic.builtInOrientation
    return disconnectedMic
}

private let frontMic = createBuiltinMic(.front, 1)
private let backMic = createBuiltinMic(.back, 2)
private let usbMic = SettingsMicsMic(name: "USB Audio", inputUid: "AppleUSBAudioEngine:1", connected: true)
private let srtlaMic = SettingsMicsMic(name: srtlaCamera(name: "Cam 2"),
                                       inputUid: UUID().uuidString,
                                       connected: true)
private let rtmpMic = SettingsMicsMic(name: rtmpCamera(name: "Cam 3"),
                                      inputUid: UUID().uuidString,
                                      connected: false)
private let mediaPlayerMic = SettingsMicsMic(name: mediaPlayerCamera(name: "Music"),
                                             inputUid: UUID().uuidString,
                                             connected: true)
private let screenCaptureMic = SettingsMicsMic(name: screenCaptureCameraName,
                                               inputUid: defaultScreenCaptureCameraId.uuidString,
                                               connected: true)

struct ModelAudioMixerSuite {
    struct IosMicCase: CustomTestStringConvertible {
        let testDescription: String
        let id: String
        let current: SettingsMicsMic
        let expected: SettingsMicsMic?
    }

    struct MixedMicsCase: CustomTestStringConvertible {
        let testDescription: String
        let mics: [SettingsMicsMic]
        let iosMic: SettingsMicsMic?
        let expected: [SettingsMicsMic]
    }

    @Test
    func iosMics() {
        #expect(makeAudioMixerIosMics(mics: [srtlaMic, frontMic, usbMic, screenCaptureMic, backMic])
            == [frontMic, usbMic, backMic])
    }

    @Test(arguments: [
        IosMicCase(testDescription: "Chosen mic", id: backMic.id, current: frontMic, expected: backMic),
        IosMicCase(testDescription: "Chosen disconnected mic",
                   id: createDisconnectedMic(usbMic).id,
                   current: frontMic,
                   expected: usbMic),
        IosMicCase(
            testDescription: "Current mic without a chosen mic",
            id: "",
            current: backMic,
            expected: backMic
        ),
        IosMicCase(testDescription: "Unknown chosen mic", id: "Unknown", current: usbMic, expected: usbMic),
        IosMicCase(testDescription: "First mic when an ingest is current",
                   id: "",
                   current: srtlaMic,
                   expected: frontMic),
    ])
    func iosMic(_ testCase: IosMicCase) {
        #expect(makeAudioMixerIosMic(mics: [srtlaMic, frontMic, backMic, createDisconnectedMic(usbMic)],
                                     id: testCase.id,
                                     current: testCase.current) == testCase.expected)
    }

    @Test
    func noIosMic() {
        #expect(makeAudioMixerIosMic(mics: [srtlaMic, mediaPlayerMic], id: "", current: srtlaMic) == nil)
    }

    @Test(arguments: [
        MixedMicsCase(testDescription: "Only mixed mics",
                      mics: [srtlaMic, createMixedMic(mediaPlayerMic), frontMic],
                      iosMic: nil,
                      expected: [mediaPlayerMic]),
        MixedMicsCase(testDescription: "Disconnected mixed mic",
                      mics: [createMixedMic(srtlaMic), createMixedMic(rtmpMic)],
                      iosMic: nil,
                      expected: [srtlaMic, rtmpMic]),
        MixedMicsCase(testDescription: "iOS mic first",
                      mics: [createMixedMic(srtlaMic), frontMic, backMic],
                      iosMic: backMic,
                      expected: [backMic, srtlaMic]),
        MixedMicsCase(testDescription: "Mixed flag on iOS mics is ignored",
                      mics: [
                          createMixedMic(backMic),
                          createMixedMic(usbMic),
                          createMixedMic(screenCaptureMic),
                      ],
                      iosMic: frontMic,
                      expected: [frontMic, screenCaptureMic]),
        MixedMicsCase(testDescription: "List order",
                      mics: [
                          createMixedMic(screenCaptureMic),
                          createMixedMic(mediaPlayerMic),
                          createMixedMic(srtlaMic),
                      ],
                      iosMic: nil,
                      expected: [screenCaptureMic, mediaPlayerMic, srtlaMic]),
    ])
    func mixedMics(_ testCase: MixedMicsCase) {
        #expect(makeAudioMixerMixedMics(mics: testCase.mics, iosMic: testCase.iosMic) == testCase.expected)
    }

    @Test(arguments: [
        OutputFormatCase(sampleRate: .hz48000, channels: .stereo, expected: .init()),
        OutputFormatCase(sampleRate: .hz44100, channels: .stereo, expected: .init(sampleRate: 44100)),
        OutputFormatCase(sampleRate: .hz48000, channels: .mono, expected: .init(numberOfChannels: 1)),
        OutputFormatCase(sampleRate: .hz44100,
                         channels: .mono,
                         expected: .init(sampleRate: 44100, numberOfChannels: 1)),
    ])
    func outputFormat(_ testCase: OutputFormatCase) {
        let audio = SettingsAudio()
        audio.mixerSampleRate = testCase.sampleRate
        audio.mixerChannels = testCase.channels
        #expect(makeAudioMixerOutputFormat(audio: audio) == testCase.expected)
    }

    struct OutputFormatCase: CustomTestStringConvertible {
        let sampleRate: SettingsAudioMixerSampleRate
        let channels: SettingsAudioMixerChannels
        let expected: AudioMixerOutputFormat

        var testDescription: String {
            "\(sampleRate.rawValue) Hz \(channels.rawValue)"
        }
    }
}
