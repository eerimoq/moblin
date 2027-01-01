import Foundation
@testable import Moblin
import Testing

struct SettingsEnumSuite {
    struct NameCase: CustomTestStringConvertible {
        let type: any SettingsEnum.Type
        let name: String
        let caseName: String

        init<T: SettingsEnum>(_ name: String, _ value: T) {
            type = T.self
            self.name = name
            caseName = value.rawValue
        }

        var testDescription: String {
            "\(type) \(name)"
        }
    }

    struct UnknownCase: CustomTestStringConvertible {
        let type: any SettingsEnum.Type
        let name: String

        init(_ type: any SettingsEnum.Type, _ name: String) {
            self.type = type
            self.name = name
        }

        var testDescription: String {
            "\(type) \(name)"
        }
    }

    private static func upperCased<T: SettingsEnum>(_: T.Type) -> [NameCase] {
        T.allCases.map { NameCase($0.rawValue.uppercased(), $0) }
    }

    private static func caseNames<T: SettingsEnum>(_: T.Type) -> [NameCase] {
        T.allCases.map { NameCase($0.rawValue, $0) }
    }

    @Test(arguments: [
        NameCase("Standard RGB", SettingsColorSpace.srgb),
        NameCase("0.5x", SettingsReplaySpeed.oneHalf),
        NameCase("1x", SettingsReplaySpeed.one),
        NameCase("1080p", SettingsDjiDeviceResolution.r1080p),
        NameCase("720p", SettingsDjiDeviceResolution.r720p),
        NameCase("480p", SettingsDjiDeviceResolution.r480p),
        NameCase("Gimbal pan and tilt", SettingsControllerThumbStickFunction.gimbalPanTilt),
        NameCase("4:3", SettingsControllerFunction.fourThree),
        NameCase("1080p", SettingsGoProLaunchLiveStreamResolution.r1080p),
        NameCase("720p", SettingsGoProLaunchLiveStreamResolution.r720p),
        NameCase("480p", SettingsGoProLaunchLiveStreamResolution.r480p),
        NameCase("Move to gimbal preset", SettingsMacrosActionFunction.gimbalPreset),
        NameCase("If", SettingsMacrosActionFunction.ifCondition),
        NameCase("Stream started", SettingsMacrosEvent.goLive),
        NameCase("Stream stopped", SettingsMacrosEvent.end),
        NameCase("Recording started", SettingsMacrosEvent.startRecording),
        NameCase("Recording stopped", SettingsMacrosEvent.stopRecording),
        NameCase("Scene switched", SettingsMacrosEvent.switchScene),
        NameCase("=", SettingsMacrosActionIfComparison.equal),
        NameCase("!=", SettingsMacrosActionIfComparison.notEqual),
        NameCase("<", SettingsMacrosActionIfComparison.lessThan),
        NameCase("<=", SettingsMacrosActionIfComparison.lessEqual),
        NameCase(">", SettingsMacrosActionIfComparison.greaterThan),
        NameCase(">=", SettingsMacrosActionIfComparison.greaterEqual),
        NameCase("4:3", SettingsQuickButtonType.fourThree),
        NameCase("Beauty filter", SettingsQuickButtonType.beauty),
        NameCase("Pause chat", SettingsQuickButtonType.chat),
        NameCase("Glasses", SettingsQuickButtonType.reactions),
        NameCase("=", SettingsWidgetAlertsCheerBitsAlertOperator.equal),
        NameCase(">=", SettingsWidgetAlertsCheerBitsAlertOperator.greaterEqual),
        NameCase("Blur & zoom", SettingsSceneSwitchTransition.blurAndZoom),
        NameCase("Break", PomodoroPhase.shortBreak),
        NameCase("sun.max", PomodoroFocusIcon.sun),
        NameCase("bolt.circle", PomodoroFocusIcon.bolt),
        NameCase("graduationcap", PomodoroFocusIcon.cap),
        NameCase("text.book.closed", PomodoroFocusIcon.book),
        NameCase("arrowtriangle.right.circle", PomodoroFocusIcon.play),
        NameCase("brain.head.profile", PomodoroFocusIcon.brain),
        NameCase("cup.and.saucer", PomodoroBreakIcon.cup),
        NameCase("figure.dance", PomodoroBreakIcon.dance),
        NameCase("figure.walk", PomodoroBreakIcon.walk),
        NameCase("music.note", PomodoroBreakIcon.music),
        NameCase("gamecontroller", PomodoroBreakIcon.game),
        NameCase("fork.knife", PomodoroBreakIcon.fork),
        NameCase("Back triple", SettingsSceneCameraPosition.backTripleLowEnergy),
        NameCase("Back dual", SettingsSceneCameraPosition.backDualLowEnergy),
        NameCase("Back wide dual", SettingsSceneCameraPosition.backWideDualLowEnergy),
        NameCase("Double", SettingsWidgetPadelScoreboardGameType.doubles),
        NameCase("Single", SettingsWidgetPadelScoreboardGameType.singles),
        NameCase("4032x3024", SettingsStreamResolution.r4032x3024),
        NameCase("3840x2160", SettingsStreamResolution.r3840x2160),
        NameCase("2560x1440", SettingsStreamResolution.r2560x1440),
        NameCase("1920x1440", SettingsStreamResolution.r1920x1440),
        NameCase("1920x1080", SettingsStreamResolution.r1920x1080),
        NameCase("1664x936", SettingsStreamResolution.r1664x936),
        NameCase("1280x720", SettingsStreamResolution.r1280x720),
        NameCase("1024x768", SettingsStreamResolution.r1024x768),
        NameCase("960x540", SettingsStreamResolution.r960x540),
        NameCase("854x480", SettingsStreamResolution.r854x480),
        NameCase("640x360", SettingsStreamResolution.r640x360),
        NameCase("426x240", SettingsStreamResolution.r426x240),
    ])
    func legacyName(nameCase: NameCase) {
        #expect(nameCase.type.init(name: nameCase.name)?.rawValue == nameCase.caseName)
    }

    @Test(arguments: [
        NameCase("Interactive chat", SettingsQuickButtonType.interactiveChat),
        NameCase("H.265/HEVC", SettingsStreamCodec.h265hevc),
        NameCase("OPUS", SettingsStreamAudioCodec.opus),
        NameCase("SRT(LA)", SettingsSceneCameraPosition.srtla),
        NameCase("Screen capture", SettingsSceneCameraPosition.screenCapture),
        NameCase("Video source", SettingsWidgetType.videoSource),
        NameCase("PNGTuber", SettingsWidgetType.pngTuber),
        NameCase("QR code", SettingsWidgetType.qrCode),
        NameCase("TopLeft", SettingsAlignment.topLeft),
        NameCase("P3 D65", SettingsColorSpace.p3D65),
        NameCase("Default", SettingsFontDesign.default),
        NameCase("IPv4 and IPv6", SettingsDnsLookupStrategy.ipv4AndIpv6),
        NameCase("Web remote control", SettingsChatBotCommandSnapshotSource.webRemoteControl),
    ])
    func olderName(nameCase: NameCase) {
        #expect(nameCase.type.init(name: nameCase.name)?.rawValue == nameCase.caseName)
    }

    @Test(arguments: [
        caseNames(SettingsColorSpace.self),
        caseNames(SettingsVideoStabilizationMode.self),
        caseNames(SettingsMirrorFrontCamera.self),
        caseNames(SettingsDnsLookupStrategy.self),
        caseNames(SettingsReplaySpeed.self),
        caseNames(SettingsExternalDisplayContent.self),
        caseNames(SettingsZoomAndSceneButtonsLayout.self),
        caseNames(SettingsMic.self),
        caseNames(SettingsAudioMixerChannels.self),
        caseNames(SettingsChatBotCommandSnapshotSource.self),
        caseNames(SettingsLogLevel.self),
        caseNames(SettingsDjiDeviceUrlType.self),
        caseNames(SettingsDjiDeviceResolution.self),
        caseNames(SettingsDjiDeviceVideoCodec.self),
        caseNames(SettingsControllerThumbStickFunction.self),
        caseNames(SettingsControllerFunction.self),
        caseNames(SettingsGoProLaunchLiveStreamResolution.self),
        caseNames(SettingsGoProLens.self),
        caseNames(SettingsMacrosActionFunction.self),
        caseNames(SettingsMacrosEvent.self),
        caseNames(SettingsMacrosActionIfComparison.self),
        caseNames(SettingsQuickButtonType.self),
        caseNames(SettingsMaskBackgroundType.self),
        caseNames(SettingsFontDesign.self),
        caseNames(SettingsFontWeight.self),
        caseNames(SettingsHorizontalAlignment.self),
        caseNames(SettingsVerticalAlignment.self),
        caseNames(SettingsAlignment.self),
        caseNames(SettingsWidgetBrowserSource.self),
        caseNames(SettingsWidgetAlertPositionType.self),
        caseNames(SettingsWidgetAlertsCheerBitsAlertOperator.self),
        caseNames(SettingsWidgetAlertsChatBotCommandImageType.self),
        caseNames(SettingsSceneSwitchTransition.self),
        caseNames(SettingsWidgetVTuberType.self),
        caseNames(PomodoroPhase.self),
        caseNames(PomodoroFocusIcon.self),
        caseNames(PomodoroBreakIcon.self),
        caseNames(SettingsSceneCameraPosition.self),
        caseNames(SettingsWidgetPadelScoreboardGameType.self),
        caseNames(SettingsWidgetType.self),
        caseNames(SettingsSceneMicMode.self),
        caseNames(SettingsScreenCaptureType.self),
        caseNames(SettingsStreamCodec.self),
        caseNames(SettingsStreamH264Profile.self),
        caseNames(SettingsStreamColorRange.self),
        caseNames(SettingsStreamRateControl.self),
        caseNames(SettingsStreamResolution.self),
        caseNames(SettingsStreamSrtImplementation.self),
        caseNames(SettingsStreamSrtlaImplementation.self),
        caseNames(SettingsStreamAudioCodec.self),
        caseNames(SettingsStreamProtocol.self),
    ].flatMap { $0 })
    func caseName(nameCase: NameCase) {
        #expect(nameCase.type.init(name: nameCase.name)?.rawValue == nameCase.caseName)
    }

    @Test(arguments: [
        upperCased(SettingsColorSpace.self),
        upperCased(SettingsVideoStabilizationMode.self),
        upperCased(SettingsMirrorFrontCamera.self),
        upperCased(SettingsDnsLookupStrategy.self),
        upperCased(SettingsReplaySpeed.self),
        upperCased(SettingsExternalDisplayContent.self),
        upperCased(SettingsZoomAndSceneButtonsLayout.self),
        upperCased(SettingsMic.self),
        upperCased(SettingsAudioMixerChannels.self),
        upperCased(SettingsChatBotCommandSnapshotSource.self),
        upperCased(SettingsLogLevel.self),
        upperCased(SettingsDjiDeviceUrlType.self),
        upperCased(SettingsDjiDeviceResolution.self),
        upperCased(SettingsDjiDeviceVideoCodec.self),
        upperCased(SettingsControllerThumbStickFunction.self),
        upperCased(SettingsControllerFunction.self),
        upperCased(SettingsGoProLaunchLiveStreamResolution.self),
        upperCased(SettingsGoProLens.self),
        upperCased(SettingsMacrosActionFunction.self),
        upperCased(SettingsMacrosEvent.self),
        upperCased(SettingsMacrosActionIfComparison.self),
        upperCased(SettingsQuickButtonType.self),
        upperCased(SettingsMaskBackgroundType.self),
        upperCased(SettingsFontDesign.self),
        upperCased(SettingsFontWeight.self),
        upperCased(SettingsHorizontalAlignment.self),
        upperCased(SettingsVerticalAlignment.self),
        upperCased(SettingsAlignment.self),
        upperCased(SettingsWidgetBrowserSource.self),
        upperCased(SettingsWidgetAlertPositionType.self),
        upperCased(SettingsWidgetAlertsCheerBitsAlertOperator.self),
        upperCased(SettingsWidgetAlertsChatBotCommandImageType.self),
        upperCased(SettingsSceneSwitchTransition.self),
        upperCased(SettingsWidgetVTuberType.self),
        upperCased(PomodoroPhase.self),
        upperCased(PomodoroFocusIcon.self),
        upperCased(PomodoroBreakIcon.self),
        upperCased(SettingsSceneCameraPosition.self),
        upperCased(SettingsWidgetPadelScoreboardGameType.self),
        upperCased(SettingsWidgetType.self),
        upperCased(SettingsSceneMicMode.self),
        upperCased(SettingsScreenCaptureType.self),
        upperCased(SettingsStreamCodec.self),
        upperCased(SettingsStreamH264Profile.self),
        upperCased(SettingsStreamColorRange.self),
        upperCased(SettingsStreamRateControl.self),
        upperCased(SettingsStreamResolution.self),
        upperCased(SettingsStreamSrtImplementation.self),
        upperCased(SettingsStreamSrtlaImplementation.self),
        upperCased(SettingsStreamAudioCodec.self),
        upperCased(SettingsStreamProtocol.self),
    ].flatMap { $0 })
    func upperCasedCaseName(nameCase: NameCase) {
        #expect(nameCase.type.init(name: nameCase.name)?.rawValue == nameCase.caseName)
    }

    @Test(arguments: [
        UnknownCase(SettingsQuickButtonType.self, "Torhc"),
        UnknownCase(SettingsStreamResolution.self, "1234x5"),
        UnknownCase(SettingsStreamResolution.self, "1920x108"),
        UnknownCase(SettingsStreamCodec.self, "VP8"),
        UnknownCase(SettingsSceneCameraPosition.self, "Back triples"),
        UnknownCase(SettingsMacrosActionIfComparison.self, "=="),
        UnknownCase(SettingsWidgetType.self, ""),
    ])
    func unknownName(unknownCase: UnknownCase) {
        #expect(unknownCase.type.init(name: unknownCase.name) == nil)
    }

    @Test(arguments: [
        NameCase(#""r1920x1080""#, SettingsStreamResolution.r1920x1080),
        NameCase(#""h265hevc""#, SettingsStreamCodec.h265hevc),
        NameCase(#""interactiveChat""#, SettingsQuickButtonType.interactiveChat),
        NameCase(#""greaterEqual""#, SettingsMacrosActionIfComparison.greaterEqual),
        NameCase(#""sun""#, PomodoroFocusIcon.sun),
        NameCase(#""default""#, SettingsFontDesign.default),
    ])
    func encodesCaseName(nameCase: NameCase) throws {
        let value = try #require(nameCase.type.init(name: nameCase.caseName))
        #expect(try String(bytes: JSONEncoder().encode(value), encoding: .utf8) == nameCase.name)
    }

    @Test
    func olderNameDecodes() throws {
        let codecs = try JSONDecoder().decode([SettingsStreamCodec].self,
                                              from: Data(#"["H.265/HEVC","h264avc"]"#.utf8))
        #expect(codecs == [.h265hevc, .h264avc])
    }

    @Test
    func unknownNameDecodesToFallback() throws {
        let types = try JSONDecoder().decode([SettingsQuickButtonType].self, from: Data(#"["Torhc"]"#.utf8))
        #expect(types == [.unknown])
    }

    @Test
    func unknownNameWithoutFallbackThrows() {
        #expect(throws: (any Error).self) {
            try JSONDecoder().decode([SettingsWidgetType].self, from: Data(#"["Hologram"]"#.utf8))
        }
    }
}
