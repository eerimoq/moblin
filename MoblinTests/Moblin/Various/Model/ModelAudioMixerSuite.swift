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
    struct BuiltInMicCase: CustomTestStringConvertible {
        let testDescription: String
        let id: String
        let current: SettingsMicsMic
        let expected: SettingsMicsMic?
    }

    struct MixedMicsCase: CustomTestStringConvertible {
        let testDescription: String
        let mics: [SettingsMicsMic]
        let builtInMic: SettingsMicsMic?
        let expected: [SettingsMicsMic]
    }

    @Test
    func builtInMics() {
        #expect(makeAudioMixerBuiltInMics(mics: [srtlaMic, frontMic, usbMic, screenCaptureMic, backMic])
            == [frontMic, usbMic, backMic])
    }

    @Test(arguments: [
        BuiltInMicCase(testDescription: "Chosen mic", id: backMic.id, current: frontMic, expected: backMic),
        BuiltInMicCase(testDescription: "Chosen disconnected mic",
                       id: createDisconnectedMic(usbMic).id,
                       current: frontMic,
                       expected: usbMic),
        BuiltInMicCase(
            testDescription: "Current mic without a chosen mic",
            id: "",
            current: backMic,
            expected: backMic
        ),
        BuiltInMicCase(
            testDescription: "Unknown chosen mic",
            id: "Unknown",
            current: usbMic,
            expected: usbMic
        ),
        BuiltInMicCase(testDescription: "First mic when an ingest is current",
                       id: "",
                       current: srtlaMic,
                       expected: frontMic),
    ])
    func builtInMic(_ testCase: BuiltInMicCase) {
        #expect(makeAudioMixerBuiltInMic(mics: [srtlaMic, frontMic, backMic, createDisconnectedMic(usbMic)],
                                         id: testCase.id,
                                         current: testCase.current) == testCase.expected)
    }

    @Test
    func noBuiltInMic() {
        #expect(makeAudioMixerBuiltInMic(mics: [srtlaMic, mediaPlayerMic], id: "", current: srtlaMic) == nil)
    }

    @Test(arguments: [
        MixedMicsCase(testDescription: "Only mixed mics",
                      mics: [srtlaMic, createMixedMic(mediaPlayerMic), frontMic],
                      builtInMic: nil,
                      expected: [mediaPlayerMic]),
        MixedMicsCase(testDescription: "Disconnected mixed mic",
                      mics: [createMixedMic(srtlaMic), createMixedMic(rtmpMic)],
                      builtInMic: nil,
                      expected: [srtlaMic, rtmpMic]),
        MixedMicsCase(testDescription: "Built-in mic first",
                      mics: [createMixedMic(srtlaMic), frontMic, backMic],
                      builtInMic: backMic,
                      expected: [backMic, srtlaMic]),
        MixedMicsCase(testDescription: "Mixed flag on built-in mics is ignored",
                      mics: [
                          createMixedMic(backMic),
                          createMixedMic(usbMic),
                          createMixedMic(screenCaptureMic),
                      ],
                      builtInMic: frontMic,
                      expected: [frontMic, screenCaptureMic]),
        MixedMicsCase(testDescription: "List order",
                      mics: [
                          createMixedMic(screenCaptureMic),
                          createMixedMic(mediaPlayerMic),
                          createMixedMic(srtlaMic),
                      ],
                      builtInMic: nil,
                      expected: [screenCaptureMic, mediaPlayerMic, srtlaMic]),
    ])
    func mixedMics(_ testCase: MixedMicsCase) {
        #expect(makeAudioMixerMixedMics(mics: testCase.mics, builtInMic: testCase.builtInMic) == testCase
            .expected)
    }

    @Test(arguments: [
        OutputFormatCase(sampleRate: .hz48000, channels: .stereo, expected: .init()),
        OutputFormatCase(sampleRate: .hz44100, channels: .stereo, expected: .init(sampleRate: 44100)),
        OutputFormatCase(sampleRate: .hz48000, channels: .mono, expected: .init(numberOfChannels: 1)),
        OutputFormatCase(sampleRate: .hz44100,
                         channels: .mono,
                         expected: .init(sampleRate: 44100, numberOfChannels: 1)),
        OutputFormatCase(codec: .opus, sampleRate: .hz48000, channels: .stereo, expected: .init()),
        OutputFormatCase(codec: .opus, sampleRate: .hz44100, channels: .stereo, expected: .init()),
    ])
    func outputFormat(_ testCase: OutputFormatCase) {
        let audio = SettingsAudio()
        audio.mixerSampleRate = testCase.sampleRate
        audio.mixerChannels = testCase.channels
        #expect(makeAudioMixerOutputFormat(audio: audio, codec: testCase.codec) == testCase.expected)
    }

    @Test(arguments: [
        PreviewStreamCase(mixer: false, codec: .aac, sampleRate: .hz44100, expected: true),
        PreviewStreamCase(mixer: true, codec: .aac, sampleRate: .hz48000, expected: true),
        PreviewStreamCase(mixer: true, codec: .aac, sampleRate: .hz44100, expected: false),
        PreviewStreamCase(mixer: true, codec: .opus, sampleRate: .hz44100, expected: true),
    ])
    func previewStreamSampleRateSupported(_ testCase: PreviewStreamCase) {
        let debug = SettingsDebug()
        debug.audioMixer = testCase.mixer
        let audio = SettingsAudio()
        audio.mixerSampleRate = testCase.sampleRate
        #expect(isPreviewStreamAudioMixerSampleRateSupported(debug: debug,
                                                             audio: audio,
                                                             codec: testCase.codec) == testCase.expected)
    }

    struct PreviewStreamCase: CustomTestStringConvertible {
        let mixer: Bool
        let codec: SettingsStreamAudioCodec
        let sampleRate: SettingsAudioMixerSampleRate
        let expected: Bool

        var testDescription: String {
            "Mixer \(mixer) \(codec.rawValue) \(sampleRate.rawValue) Hz"
        }
    }

    struct OutputFormatCase: CustomTestStringConvertible {
        var codec: SettingsStreamAudioCodec = .aac
        let sampleRate: SettingsAudioMixerSampleRate
        let channels: SettingsAudioMixerChannels
        let expected: AudioMixerOutputFormat

        var testDescription: String {
            "\(codec.rawValue) \(sampleRate.rawValue) Hz \(channels.rawValue)"
        }
    }
}
