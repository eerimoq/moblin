import Foundation

func makeAudioMixerBuiltInMics(mics: [SettingsMicsMic]) -> [SettingsMicsMic] {
    mics.filter { $0.isAudioSession() }
}

func makeAudioMixerBuiltInMic(mics: [SettingsMicsMic], id: String,
                              current: SettingsMicsMic) -> SettingsMicsMic?
{
    let builtInMics = makeAudioMixerBuiltInMics(mics: mics)
    return builtInMics.first { $0.id == id } ?? builtInMics.first { $0 == current } ?? builtInMics.first
}

func makeAudioMixerMixedMics(mics: [SettingsMicsMic], builtInMic: SettingsMicsMic?) -> [SettingsMicsMic] {
    (builtInMic.map { [$0] } ?? []) + mics.filter { $0.mixed && !$0.isAudioSession() }
}

func makeAudioMixerOutputFormat(audio: SettingsAudio,
                                codec: SettingsStreamAudioCodec) -> AudioMixerOutputFormat
{
    AudioMixerOutputFormat(sampleRate: Double(audio.effectiveMixerSampleRate(codec: codec).rawValue),
                           numberOfChannels: audio.mixerChannels.numberOfChannels())
}

func isPreviewStreamAudioMixerSampleRateSupported(debug: SettingsDebug,
                                                  audio: SettingsAudio,
                                                  codec: SettingsStreamAudioCodec) -> Bool
{
    !debug.audioMixer || SettingsStreamAudioCodec.opus.mixerSampleRates()
        .contains(audio.effectiveMixerSampleRate(codec: codec))
}

let micDelayRange: ClosedRange<Double> = -0.5 ... 0.5

extension Model {
    func startAudioMixer() {
        mic.isMixing = true
        setAudioChannelsMap(channelsMap: [0: 0, 1: 1])
        updateAudioGain()
    }

    func stopAudioMixer() {
        mic.isMixing = false
        media.setAudioMixer(settings: nil)
        if !mic.mixedMics.isEmpty {
            mic.mixedMics = []
        }
    }

    func getAudioMixerBuiltInMic() -> SettingsMicsMic? {
        makeAudioMixerBuiltInMic(
            mics: database.mics.mics,
            id: database.mics.mixerBuiltInMicId,
            current: mic.current
        )
    }

    func setAudioMixerBuiltInMic(id: String) {
        database.mics.mixerBuiltInMicId = id
        updateAudioMixer()
    }

    func setAudioMixerBuiltInMicMixed(mixed: Bool) {
        database.mics.mixerBuiltInMicMixed = mixed
        updateAudioMixer()
    }

    func setAudioMixerSampleRate(sampleRate: SettingsAudioMixerSampleRate) {
        database.audio.mixerSampleRate = sampleRate
        updateAudioMixer()
    }

    func setAudioMixerChannels(channels: SettingsAudioMixerChannels) {
        database.audio.mixerChannels = channels
        updateAudioMixer()
    }

    func setMicMixed(mic: SettingsMicsMic, mixed: Bool) {
        mic.mixed = mixed
        updateAudioMixer()
    }

    func updateAudioMixer() {
        guard database.debug.audioMixer, !isChatPhone() else {
            return
        }
        let builtInMic = getAudioMixerBuiltInMic()
        if let builtInMic, builtInMic != mic.current {
            selectAudioMixerBuiltInMic(mic: builtInMic)
        }
        let mixedMics = makeAudioMixerMixedMics(mics: database.mics.mics,
                                                builtInMic: database.mics
                                                    .mixerBuiltInMicMixed ? builtInMic : nil)
        if mixedMics != mic.mixedMics {
            mic.mixedMics = mixedMics
        }
        updateMacScreenCaptureMics()
        media.setAudioMixer(settings: AudioMixerSettings(
            sources: mixedMics.compactMap { makeAudioMixerSourceSettings(mic: $0) },
            channelsMap: makeAudioInputChannelsMap(),
            outputFormat: makeAudioMixerOutputFormat(audio: database.audio, codec: stream.audioCodec)
        ))
    }

    private func selectAudioMixerBuiltInMic(mic: SettingsMicsMic) {
        selectMicDefault(mic: mic)
        self.mic.current = mic
        remoteControlStateChanged(state: RemoteControlState(mic: mic.id))
    }

    private func makeAudioMixerSourceSettings(mic: SettingsMicsMic) -> AudioMixerSourceSettings? {
        let cameraId = getMicCameraId(mic: mic)
        guard cameraId != nil || mic.isAudioSession() else {
            return nil
        }
        return AudioMixerSourceSettings(id: mic.id,
                                        cameraId: cameraId,
                                        gain: pow(10, mic.gainDb / 20),
                                        delay: mic.delay.clamped(to: micDelayRange))
    }

    func makeAudioInputChannelsMap() -> [Int: Int] {
        [
            0: database.audio.outputToInputChannelsMap.channel1,
            1: database.audio.outputToInputChannelsMap.channel2,
        ]
    }
}
