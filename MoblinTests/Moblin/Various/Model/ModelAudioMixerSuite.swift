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

private func useSrtla(_ videoSource: inout SettingsVideoSource) {
    videoSource.cameraPosition = .srtla
    videoSource.srtlaCameraId = UUID(uuidString: srtlaMic.inputUid)!
}

struct ModelAudioMixerSuite {
    struct BuiltInMicCase: CustomTestStringConvertible {
        let testDescription: String
        let id: String
        let current: SettingsMicsMic
        let expected: SettingsMicsMic?
    }

    final class SceneFixture {
        let scene = SettingsScene(name: "Main")
        let nestedScene = SettingsScene(name: "Nested")
        let pictureInPicture = SettingsWidget(name: "PiP")
        let sceneWidget = SettingsWidget(name: "Nested scene")

        init() {
            scene.videoSource.cameraPosition = .none
            pictureInPicture.type = .videoSource
            sceneWidget.type = .scene
            sceneWidget.scene.sceneId = nestedScene.id
        }

        func makeMics() -> [AudioMixerMic] {
            let resolver = SceneResolver(
                scenes: [scene, nestedScene],
                widgets: [pictureInPicture, sceneWidget]
            )
            return makeAudioMixerMics(mics: [srtlaMic, frontMic, rtmpMic, backMic],
                                      builtInMic: backMic,
                                      scene: scene,
                                      resolvedScene: resolver.resolve(scene))
        }
    }

    struct SceneBuiltInMicCase: CustomTestStringConvertible {
        let testDescription: String
        let id: String
        let expected: SettingsMicsMic
    }

    struct SceneMicsCase: CustomTestStringConvertible {
        let testDescription: String
        let expected: [SettingsMicsMic]
        let edit: @Sendable (SceneFixture) -> Void
    }

    struct MicVideoSourceCase: CustomTestStringConvertible {
        let testDescription: String
        let expected: AudioMixerMicVideoSource?
        let edit: @Sendable (SceneFixture) -> Void
    }

    struct SourceMicsCase: CustomTestStringConvertible {
        let testDescription: String
        let mic: SettingsMicsMic
        let mode: SettingsSceneMicMode
        let otherSceneMode: SettingsSceneMicMode
        let isMonitoring: Bool
        let expected: [SettingsMicsMic]
    }

    struct LevelCase: CustomTestStringConvertible {
        let testDescription: String
        let current: Float
        let peak: Float
        let gainDb: Float
        let expected: Float
    }

    @Test
    func builtInMics() {
        #expect(makeAudioMixerBuiltInMics(mics: [srtlaMic, frontMic, usbMic, screenCaptureMic, backMic])
            == [frontMic, usbMic, backMic])
    }

    @Test(arguments: [
        BuiltInMicCase(testDescription: "Chosen mic", id: backMic.id, current: frontMic, expected: backMic),
        BuiltInMicCase(testDescription: "Chosen disconnected mic",
                       id: usbMic.id,
                       current: backMic,
                       expected: backMic),
        BuiltInMicCase(testDescription: "Chosen and current mic disconnected",
                       id: usbMic.id,
                       current: usbMic,
                       expected: frontMic),
        BuiltInMicCase(
            testDescription: "Current mic without a chosen mic",
            id: "",
            current: backMic,
            expected: backMic
        ),
        BuiltInMicCase(
            testDescription: "Unknown chosen mic",
            id: "Unknown",
            current: backMic,
            expected: backMic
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

    @Test(arguments: [
        SceneBuiltInMicCase(testDescription: "Default", id: "", expected: frontMic),
        SceneBuiltInMicCase(testDescription: "Selected mic", id: backMic.id, expected: backMic),
        SceneBuiltInMicCase(testDescription: "Disconnected mic", id: usbMic.id, expected: frontMic),
        SceneBuiltInMicCase(testDescription: "Unknown mic", id: "Unknown", expected: frontMic),
        SceneBuiltInMicCase(testDescription: "Ingest mic", id: srtlaMic.id, expected: frontMic),
    ])
    func sceneBuiltInMic(_ testCase: SceneBuiltInMicCase) {
        let scene = SettingsScene(name: "Scene")
        scene.builtInMicId = testCase.id
        #expect(makeAudioMixerSceneBuiltInMic(
            mics: [srtlaMic, frontMic, backMic, createDisconnectedMic(usbMic)],
            scene: scene,
            defaultMic: frontMic
        ) == testCase.expected)
    }

    @Test
    func builtInMicWhenAllAreDisconnected() {
        #expect(makeAudioMixerBuiltInMic(
            mics: [createDisconnectedMic(frontMic), createDisconnectedMic(usbMic)],
            id: usbMic.id,
            current: frontMic
        ) == usbMic)
    }

    @Test
    func noBuiltInMic() {
        #expect(makeAudioMixerBuiltInMic(mics: [srtlaMic, mediaPlayerMic], id: "", current: srtlaMic) == nil)
    }

    @Test
    func sceneMicsHaveSelectedBuiltInMicFirst() {
        #expect(SceneFixture().makeMics().map(\.mic) == [backMic, srtlaMic, rtmpMic])
    }

    @Test(arguments: [
        SceneMicsCase(testDescription: "No video source", expected: []) { _ in },
        SceneMicsCase(testDescription: "Built-in camera", expected: [backMic]) {
            $0.scene.videoSource.cameraPosition = .back
        },
        SceneMicsCase(testDescription: "External camera", expected: [backMic]) {
            $0.scene.videoSource.cameraPosition = .external
        },
        SceneMicsCase(testDescription: "Ingest camera", expected: [srtlaMic]) {
            useSrtla(&$0.scene.videoSource)
        },
        SceneMicsCase(testDescription: "Built-in camera with ingest widget", expected: [backMic, srtlaMic]) {
            $0.scene.videoSource.cameraPosition = .front
            useSrtla(&$0.pictureInPicture.videoSource.videoSource)
            $0.scene.widgets = [SettingsSceneWidget(widgetId: $0.pictureInPicture.id)]
        },
        SceneMicsCase(testDescription: "Disabled widget", expected: []) {
            useSrtla(&$0.pictureInPicture.videoSource.videoSource)
            $0.pictureInPicture.enabled = false
            $0.scene.widgets = [SettingsSceneWidget(widgetId: $0.pictureInPicture.id)]
        },
        SceneMicsCase(testDescription: "Widget in nested scene", expected: [srtlaMic]) {
            useSrtla(&$0.pictureInPicture.videoSource.videoSource)
            $0.nestedScene.widgets = [SettingsSceneWidget(widgetId: $0.pictureInPicture.id)]
            $0.scene.widgets = [SettingsSceneWidget(widgetId: $0.sceneWidget.id)]
        },
        SceneMicsCase(testDescription: "On without video source", expected: [backMic, rtmpMic]) {
            $0.scene.setMicMode(mic: backMic, mode: .on)
            $0.scene.setMicMode(mic: rtmpMic, mode: .on)
        },
        SceneMicsCase(testDescription: "On for another built-in mic", expected: [backMic]) {
            $0.scene.setMicMode(mic: frontMic, mode: .on)
        },
        SceneMicsCase(testDescription: "Off with video source", expected: []) {
            useSrtla(&$0.scene.videoSource)
            $0.scene.setMicMode(mic: srtlaMic, mode: .off)
        },
    ])
    func playingMics(_ testCase: SceneMicsCase) {
        let fixture = SceneFixture()
        testCase.edit(fixture)
        #expect(fixture.makeMics().filter(\.isPlaying).map(\.mic) == testCase.expected)
    }

    @Test(arguments: [
        SceneMicsCase(testDescription: "No video source", expected: [backMic, srtlaMic, rtmpMic]) { _ in },
        SceneMicsCase(testDescription: "Built-in camera", expected: [srtlaMic, rtmpMic]) {
            $0.scene.videoSource.cameraPosition = .back
        },
        SceneMicsCase(testDescription: "Ingest camera", expected: [backMic, rtmpMic]) {
            useSrtla(&$0.scene.videoSource)
        },
        SceneMicsCase(testDescription: "On without video source", expected: [backMic, srtlaMic]) {
            $0.scene.setMicMode(mic: rtmpMic, mode: .on)
        },
        SceneMicsCase(testDescription: "Off without video source", expected: [backMic, srtlaMic, rtmpMic]) {
            $0.scene.setMicMode(mic: rtmpMic, mode: .off)
        },
        SceneMicsCase(testDescription: "Off with video source", expected: [backMic, rtmpMic]) {
            useSrtla(&$0.scene.videoSource)
            $0.scene.setMicMode(mic: srtlaMic, mode: .off)
        },
    ])
    func hiddenByDefaultMics(_ testCase: SceneMicsCase) {
        let fixture = SceneFixture()
        testCase.edit(fixture)
        #expect(fixture.makeMics().filter(\.isHiddenByDefault).map(\.mic) == testCase.expected)
    }

    @Test(arguments: [
        MicVideoSourceCase(testDescription: "None", expected: nil) { _ in },
        MicVideoSourceCase(testDescription: "Scene", expected: .scene) { useSrtla(&$0.scene.videoSource) },
        MicVideoSourceCase(testDescription: "Widget", expected: .widget(name: "PiP")) {
            useSrtla(&$0.pictureInPicture.videoSource.videoSource)
            $0.scene.widgets = [SettingsSceneWidget(widgetId: $0.pictureInPicture.id)]
        },
    ])
    func micVideoSource(_ testCase: MicVideoSourceCase) {
        let fixture = SceneFixture()
        testCase.edit(fixture)
        #expect(fixture.makeMics().first { $0.mic == srtlaMic }?.videoSource == testCase.expected)
    }

    @Test
    func mutedMicIsPlayingButNotAudible() {
        let mic = SettingsMicsMic(name: "USB", inputUid: "USB", connected: true)
        mic.muted = true
        let audioMixerMic = AudioMixerMic(mic: mic, mode: .on, videoSource: nil)
        #expect(audioMixerMic.isPlaying)
        #expect(!audioMixerMic.isAudible)
    }

    @Test(arguments: [
        SourceMicsCase(testDescription: "Playing in no scene",
                       mic: srtlaMic, mode: .off, otherSceneMode: .off, isMonitoring: false, expected: []),
        SourceMicsCase(testDescription: "Playing in another scene",
                       mic: srtlaMic,
                       mode: .off,
                       otherSceneMode: .on,
                       isMonitoring: false,
                       expected: [srtlaMic]),
        SourceMicsCase(testDescription: "Disconnected and playing in another scene",
                       mic: rtmpMic, mode: .off, otherSceneMode: .on, isMonitoring: false, expected: []),
        SourceMicsCase(testDescription: "Disconnected and playing",
                       mic: rtmpMic,
                       mode: .on,
                       otherSceneMode: .off,
                       isMonitoring: false,
                       expected: [rtmpMic]),
        SourceMicsCase(testDescription: "Monitoring",
                       mic: srtlaMic,
                       mode: .off,
                       otherSceneMode: .off,
                       isMonitoring: true,
                       expected: [srtlaMic]),
    ])
    func sourceMics(_ testCase: SourceMicsCase) {
        #expect(makeAudioMixerSourceMics(
            mics: [AudioMixerMic(mic: testCase.mic, mode: testCase.mode, videoSource: nil)],
            enabledScenesMics: [
                AudioMixerMic(mic: testCase.mic, mode: testCase.otherSceneMode, videoSource: nil),
            ],
            isMonitoring: testCase.isMonitoring
        ).map(\.mic) == testCase.expected)
    }

    @Test(arguments: [
        LevelCase(testDescription: "Full scale", current: -60, peak: 1, gainDb: 0, expected: 0),
        LevelCase(testDescription: "Gain", current: -60, peak: 1, gainDb: -12, expected: -12),
        LevelCase(testDescription: "Decay", current: -10, peak: 0, gainDb: 0, expected: -12),
        LevelCase(testDescription: "Silence", current: -160, peak: 0, gainDb: 24, expected: -60),
    ])
    func level(_ testCase: LevelCase) {
        #expect(calcAudioMixerLevel(current: testCase.current,
                                    peak: testCase.peak,
                                    gainDb: testCase.gainDb) == testCase.expected)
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
