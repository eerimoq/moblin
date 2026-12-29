import Foundation

extension Model {
    func remoteControlGetAudio() -> SettingsAudio {
        database.audio
    }

    func remoteControlPatchAudio(patch: RemoteControlJsonValue) -> Bool {
        guard let patched = remoteControlPatched(database.audio, patch) else {
            return false
        }
        return remoteControlUpdateAudio(audio: patched)
    }

    func remoteControlUpdateAudio(audio new: SettingsAudio) -> Bool {
        let audio = database.audio
        guard isValidRemoteControlAudioUpdate(audio: audio,
                                              new: new,
                                              isLiveOrRecording: isLive || isRecording,
                                              audioMixer: database.debug.audioMixer,
                                              codec: stream.audioCodec)
        else {
            return false
        }
        var gain = ChangeTracker()
        if gain.apply(&audio.gainDb, new.gainDb) {
            updateAudioGain()
        }
        var bluetoothOutputOnly = ChangeTracker()
        if bluetoothOutputOnly.apply(&audio.bluetoothOutputOnly, new.bluetoothOutputOnly) {
            reloadAudioSession()
        }
        var preferStereoMic = ChangeTracker()
        if preferStereoMic.apply(&audio.preferStereoMic, new.preferStereoMic), mic.current.isAudioSession() {
            reloadAudioSession()
            selectMicDefault(mic: mic.current)
        }
        var channels = ChangeTracker()
        channels.apply(&audio.outputToInputChannelsMap.channel1, new.outputToInputChannelsMap.channel1)
        channels.apply(&audio.outputToInputChannelsMap.channel2, new.outputToInputChannelsMap.channel2)
        if channels.changed {
            reloadStreamIfEnabled(stream: stream)
        }
        var mixer = ChangeTracker()
        mixer.apply(&audio.mixerChannels, new.mixerChannels)
        mixer.apply(&audio.mixerSampleRate, new.mixerSampleRate)
        if mixer.changed {
            updateAudioMixer()
        }
        return true
    }
}
