import Foundation

func makeAudioMixerIosMics(mics: [SettingsMicsMic]) -> [SettingsMicsMic] {
    mics.filter { $0.isAudioSession() }
}

func makeAudioMixerIosMic(mics: [SettingsMicsMic], id: String, current: SettingsMicsMic) -> SettingsMicsMic? {
    let iosMics = makeAudioMixerIosMics(mics: mics)
    return iosMics.first { $0.id == id } ?? iosMics.first { $0 == current } ?? iosMics.first
}

func makeAudioMixerMixedMics(mics: [SettingsMicsMic], iosMic: SettingsMicsMic?) -> [SettingsMicsMic] {
    (iosMic.map { [$0] } ?? []) + mics.filter { $0.mixed && !$0.isAudioSession() }
}

func makeAudioMixerOutputFormat(audio: SettingsAudio) -> AudioMixerOutputFormat {
    AudioMixerOutputFormat(sampleRate: Double(audio.mixerSampleRate.rawValue),
                           numberOfChannels: audio.mixerChannels.numberOfChannels())
}

let micDelayRange: ClosedRange<Double> = -0.5 ... 0.5

extension Model {
    func updateAudioMixerEnabled() {
        setAudioChannelsMap(channelsMap: makeAudioEncoderChannelsMap())
        mic.isMixing = database.debug.audioMixer
        updateAudioGain()
        if !database.debug.audioMixer {
            updateMicDelay()
            media.setAudioMixer(settings: nil)
            if !mic.mixedMics.isEmpty {
                mic.mixedMics = []
            }
            updateMacScreenCaptureMics()
        }
    }

    func getAudioMixerIosMic() -> SettingsMicsMic? {
        makeAudioMixerIosMic(mics: database.mics.mics, id: database.mics.mixerIosMicId, current: mic.current)
    }

    func setAudioMixerIosMic(id: String) {
        database.mics.mixerIosMicId = id
        updateAudioMixer()
    }

    func setAudioMixerIosMicMixed(mixed: Bool) {
        database.mics.mixerIosMicMixed = mixed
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
        let iosMic = getAudioMixerIosMic()
        if let iosMic, iosMic != mic.current {
            selectAudioMixerIosMic(mic: iosMic)
        }
        let mixedMics = makeAudioMixerMixedMics(mics: database.mics.mics,
                                                iosMic: database.mics.mixerIosMicMixed ? iosMic : nil)
        if mixedMics != mic.mixedMics {
            mic.mixedMics = mixedMics
        }
        updateMacScreenCaptureMics()
        media.setAudioMixer(settings: AudioMixerSettings(
            sources: mixedMics.compactMap { makeAudioMixerSourceSettings(mic: $0) },
            outputFormat: makeAudioMixerOutputFormat(audio: database.audio)
        ))
    }

    private func selectAudioMixerIosMic(mic: SettingsMicsMic) {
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
                                        channelsMap: makeAudioInputChannelsMap(),
                                        gain: pow(10, mic.gainDb / 20),
                                        delay: mic.delay.clamped(to: micDelayRange))
    }

    private func makeAudioEncoderChannelsMap() -> [Int: Int] {
        if database.debug.audioMixer {
            [0: 0, 1: 1]
        } else {
            makeAudioInputChannelsMap()
        }
    }

    private func makeAudioInputChannelsMap() -> [Int: Int] {
        [
            0: database.audio.outputToInputChannelsMap.channel1,
            1: database.audio.outputToInputChannelsMap.channel2,
        ]
    }
}
