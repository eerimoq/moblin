import Foundation
@testable import Moblin
import Testing

struct SettingsSuite {
    @Test
    func chatTextToSpeechSharedChatDefaultsOnForExistingSettings() throws {
        let chat = try JSONDecoder().decode(SettingsChat.self, from: Data("{}".utf8))
        #expect(chat.textToSpeechSharedChat)
    }

    @Test
    func chatTextToSpeechSharedChatPersistsWhenDisabled() throws {
        let chat = SettingsChat()
        chat.textToSpeechSharedChat = false
        let decoded = try JSONDecoder().decode(SettingsChat.self, from: JSONEncoder().encode(chat))
        #expect(!decoded.textToSpeechSharedChat)
    }

    @Test
    func streamUrlSchemeSelectsProtocol() {
        let stream = SettingsStream(name: "Test")
        stream.url = "mobcam://localhost:7777"
        #expect(stream.getProtocol() == .mobcam)
        #expect(stream.getDetailedProtocol() == .mobcam)
        #expect(stream.protocolString() == "Mobcam")
        #expect(stream.mobcamPort() == 7777)
        #expect(!stream.isBonding())
        stream.url = "mobcam://localhost"
        #expect(stream.mobcamPort() == DefaultTcpPorts.mobcamStream)
    }

    @Test
    func chatFilter() {
        let filter = SettingsChatFilter()
        filter.enabled = true
        filter.user = ""
        filter.messageStartWords = ["!"]
        #expect(filter.isMatching(user: "erik", segments: [.init(id: 0, text: "!moblin")]))
        #expect(filter.isMatching(user: "erik", segments: [.init(id: 0, text: "!")]))
        #expect(!filter.isMatching(user: "erik", segments: [.init(id: 0, text: "@foo")]))
        #expect(!filter.isMatching(user: "erik", segments: [.init(id: 0, text: "@")]))
        filter.messageStartWords = ["hell", "h"]
        #expect(filter.isMatching(user: "erik",
                                  segments: [
                                      .init(id: 0, text: "hell"),
                                      .init(id: 0, text: "hi"),
                                      .init(id: 0, text: "ho"),
                                  ]))
        #expect(!filter.isMatching(user: "erik",
                                   segments: [
                                       .init(id: 0, text: "hello"),
                                       .init(id: 0, text: "hi"),
                                       .init(id: 0, text: "ho"),
                                   ]))
    }

    @Test(arguments: ["erik", "Erik", "ERIK"])
    func chatFilterMatchesUserIgnoringCase(user: String) {
        let filter = SettingsChatFilter()
        filter.enabled = true
        filter.user = "Erik"
        #expect(filter.isMatching(user: user, segments: []))
    }

    @Test(arguments: [nil, "", "eri", "erik2"])
    func chatFilterDoesNotMatchOtherUser(user: String?) {
        let filter = SettingsChatFilter()
        filter.enabled = true
        filter.user = "Erik"
        #expect(!filter.isMatching(user: user, segments: []))
    }

    @Test(arguments: ["erik", "Erik", "ERIK"])
    func chatNicknameMatchesUserIgnoringCase(user: String) {
        let nickname = SettingsChatNickname()
        nickname.user = "Erik"
        nickname.nickname = "Boss"
        let nicknames = SettingsChatNicknames()
        nicknames.nicknames = [nickname]
        #expect(nicknames.getNickname(user: user) == "Boss")
    }

    @Test(arguments: ["", "eri", "erik2"])
    func chatNicknameDoesNotMatchOtherUser(user: String) {
        let nickname = SettingsChatNickname()
        nickname.user = "Erik"
        nickname.nickname = "Boss"
        let nicknames = SettingsChatNicknames()
        nicknames.nicknames = [nickname]
        #expect(nicknames.getNickname(user: user) == nil)
    }

    @Test
    func removedCropWidgetIsDroppedOnDecode() throws {
        let cropId = UUID()
        let textId = UUID()
        let json = """
        {"widgets":[{"id":"\(cropId)","type":"Crop","name":"Crop"},\
        {"id":"\(textId)","type":"Text","name":"Text"}],\
        "scenes":[{"name":"Main","widgets":[{"widgetId":"\(cropId)"},{"widgetId":"\(textId)"}]}]}
        """
        let database = try JSONDecoder().decode(Database.self, from: Data(json.utf8))
        #expect(database.widgets.map(\.id) == [textId])
        #expect(database.scenes[0].widgets.map(\.widgetId) == [textId])
    }

    @Test
    func textToSpeechVoicesWithoutElevenLabsDecode() throws {
        let json = """
        {"textToSpeechLanguageVoices":{"en":{"type":"ttsMonster","apple":{"voice":""},\
        "ttsMonster":{"name":"Axel","voiceId":"abc"}}}}
        """
        let chat = try JSONDecoder().decode(SettingsChat.self, from: Data(json.utf8))
        let voice = try #require(chat.textToSpeechLanguageVoices["en"])
        #expect(voice.type == .ttsMonster)
        #expect(voice.ttsMonster.voiceId == "abc")
        #expect(voice.elevenLabs.voiceId == "")
    }

    @Test
    func textToSpeechElevenLabsVoiceRoundTrips() throws {
        let chat = SettingsChat()
        chat.elevenLabs.apiKey = "key"
        let voice = SettingsVoice()
        voice.type = .elevenLabs
        voice.elevenLabs.name = "Rachel"
        voice.elevenLabs.voiceId = "21m00Tcm4TlvDq8ikWAM"
        chat.textToSpeechLanguageVoices["en"] = voice
        let decoded = try JSONDecoder().decode(SettingsChat.self, from: JSONEncoder().encode(chat))
        #expect(decoded.elevenLabs.apiKey == "key")
        let decodedVoice = try #require(decoded.textToSpeechLanguageVoices["en"])
        #expect(decodedVoice.type == .elevenLabs)
        #expect(decodedVoice.elevenLabs.name == "Rachel")
        #expect(decodedVoice.elevenLabs.voiceId == "21m00Tcm4TlvDq8ikWAM")
    }

    @Test
    func textToSpeechSayEmotesDefaultsToOff() throws {
        let chat = try JSONDecoder().decode(SettingsChat.self, from: Data("{}".utf8))
        #expect(!chat.textToSpeechSayEmotes)
    }

    @Test
    func textToSpeechSayEmotesIsPersisted() throws {
        let chat = SettingsChat()
        chat.textToSpeechSayEmotes = true
        let decoded = try JSONDecoder().decode(SettingsChat.self, from: JSONEncoder().encode(chat))
        #expect(decoded.textToSpeechSayEmotes)
    }

    @Test
    func mobcamClientStreamDefaults() throws {
        let stream = try JSONDecoder().decode(SettingsMobcamClientStream.self, from: Data("{}".utf8))
        #expect(stream.serial == "")
        #expect(stream.port == 7790)
        #expect(stream.latency == 100)
        #expect(!stream.enabled)
    }

    @Test
    func mobcamClientIsPersisted() throws {
        let mobcamClient = SettingsMobcamClient()
        let stream = SettingsMobcamClientStream()
        stream.serial = "00008140-0012345678"
        stream.port = 7791
        stream.latency = 50
        stream.enabled = true
        mobcamClient.streams.append(stream)
        mobcamClient.rememberDevice(serial: "00008140-0012345678", name: "Erik's iPhone")
        let decoded = try JSONDecoder().decode(SettingsMobcamClient.self,
                                               from: JSONEncoder().encode(mobcamClient))
        let decodedStream = try #require(decoded.streams.first)
        #expect(decodedStream.id == stream.id)
        #expect(decodedStream.serial == "00008140-0012345678")
        #expect(decodedStream.port == 7791)
        #expect(decodedStream.latency == 50)
        #expect(decodedStream.enabled)
        #expect(decoded.deviceName(serial: "00008140-0012345678") == "Erik's iPhone")
    }

    @Test
    func mobcamClientRememberDeviceUpdatesName() {
        let mobcamClient = SettingsMobcamClient()
        mobcamClient.rememberDevice(serial: "a", name: "Old")
        mobcamClient.rememberDevice(serial: "a", name: "New")
        #expect(mobcamClient.knownDevices.count == 1)
        #expect(mobcamClient.deviceName(serial: "a") == "New")
    }

    @Test
    func debugAudioMixerDefaultsToOff() throws {
        let debug = try JSONDecoder().decode(SettingsDebug.self, from: Data("{}".utf8))
        #expect(!debug.audioMixer)
    }

    @Test
    func debugAudioMixerIsPersisted() throws {
        let debug = SettingsDebug()
        debug.audioMixer = true
        let decoded = try JSONDecoder().decode(SettingsDebug.self, from: JSONEncoder().encode(debug))
        #expect(decoded.audioMixer)
    }

    @Test
    func sceneMicModesDefaultToAuto() throws {
        let scene = try JSONDecoder().decode(SettingsScene.self, from: Data("{}".utf8))
        #expect(scene.micModes.isEmpty)
        #expect(scene.getMicMode(mic: SettingsMicsMic()) == .auto)
    }

    @Test
    func sceneMicModesArePersisted() throws {
        let scene = SettingsScene(name: "Scene")
        scene.micModes = ["1": .on, "2": .off]
        let decoded = try JSONDecoder().decode(SettingsScene.self, from: JSONEncoder().encode(scene))
        #expect(decoded.micModes == ["1": .on, "2": .off])
    }

    @Test
    func sceneOverrideBuiltInMicIsPersisted() throws {
        let scene = SettingsScene(name: "Scene")
        scene.overrideBuiltInMic = true
        let decoded = try JSONDecoder().decode(SettingsScene.self, from: JSONEncoder().encode(scene))
        #expect(decoded.overrideBuiltInMic)
        #expect(scene.clone().overrideBuiltInMic)
    }

    @Test
    func sceneBuiltInMicIsPersisted() throws {
        let scene = SettingsScene(name: "Scene")
        scene.builtInMicId = "Mic"
        let decoded = try JSONDecoder().decode(SettingsScene.self, from: JSONEncoder().encode(scene))
        #expect(decoded.builtInMicId == "Mic")
        #expect(scene.clone().builtInMicId == "Mic")
    }

    @Test
    func sceneMicModesAreCloned() {
        let scene = SettingsScene(name: "Scene")
        scene.micModes = ["1": .on]
        #expect(scene.clone().micModes == ["1": .on])
    }

    @Test
    func sceneMicModeAutoIsNotStored() {
        let scene = SettingsScene(name: "Scene")
        let mic = SettingsMicsMic()
        scene.setMicMode(mic: mic, mode: .off)
        #expect(scene.getMicMode(mic: mic) == .off)
        scene.setMicMode(mic: mic, mode: .auto)
        #expect(scene.micModes.isEmpty)
    }

    @Test
    func sceneMicModeOnIsNotStoredForLocalMic() {
        let scene = SettingsScene(name: "Scene")
        let mic = SettingsMicsMic()
        mic.builtInOrientation = .bottom
        scene.setMicMode(mic: mic, mode: .on)
        #expect(scene.micModes.isEmpty)
    }

    @Test
    func audioMixerOutput() throws {
        let audio = SettingsAudio()
        var decoded = try JSONDecoder().decode(SettingsAudio.self, from: Data("{}".utf8))
        #expect(decoded.mixerSampleRate == .hz48000)
        #expect(decoded.mixerChannels == .mono)
        decoded = try JSONDecoder().decode(SettingsAudio.self, from: JSONEncoder().encode(audio))
        #expect(decoded.mixerSampleRate == .hz48000)
        #expect(decoded.mixerChannels == .mono)
        audio.mixerSampleRate = .hz44100
        audio.mixerChannels = .stereo
        decoded = try JSONDecoder().decode(SettingsAudio.self, from: JSONEncoder().encode(audio))
        #expect(decoded.mixerSampleRate == .hz44100)
        #expect(decoded.mixerChannels == .stereo)
    }

    @Test
    func widgetSceneId() throws {
        let scene = SettingsWidgetScene()
        #expect(scene.sceneId == nil)
        var decoded = try JSONDecoder().decode(SettingsWidgetScene.self, from: JSONEncoder().encode(scene))
        #expect(decoded.sceneId == nil)
        scene.sceneId = UUID()
        decoded = try JSONDecoder().decode(SettingsWidgetScene.self, from: JSONEncoder().encode(scene))
        #expect(decoded.sceneId == scene.sceneId)
        decoded = try JSONDecoder().decode(SettingsWidgetScene.self, from: Data("{}".utf8))
        #expect(decoded.sceneId == nil)
    }
}
