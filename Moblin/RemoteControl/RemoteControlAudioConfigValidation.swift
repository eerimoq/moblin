import Foundation

func isValidRemoteControlAudioUpdate(audio: SettingsAudio,
                                     new: SettingsAudio,
                                     isLiveOrRecording: Bool,
                                     audioMixer: Bool,
                                     codec: SettingsStreamAudioCodec) -> Bool
{
    let channels = audio.outputToInputChannelsMap
    let newChannels = new.outputToInputChannelsMap
    let noMixerFormat = isLiveOrRecording || !audioMixer
    return isValidChange(audio.gainDb, new.gainDb) { (0 ... 24).contains($0) }
        && isValidChange(channels.channel1, newChannels.channel1, disabled: isLiveOrRecording) { $0 >= -1 }
        && isValidChange(channels.channel2, newChannels.channel2, disabled: isLiveOrRecording) { $0 >= -1 }
        && isValidChange(audio.mixerChannels, new.mixerChannels, disabled: noMixerFormat)
        && isValidChange(audio.mixerSampleRate, new.mixerSampleRate, disabled: noMixerFormat) {
            codec.mixerSampleRates().contains($0)
        }
}
