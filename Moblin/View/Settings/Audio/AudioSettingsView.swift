import SwiftUI

private struct MicView: View {
    let model: Model
    @ObservedObject var mics: SettingsMics
    @ObservedObject var mic: Mic

    var body: some View {
        NavigationLink {
            QuickButtonMicView(model: model, mics: mics, modelMic: mic)
        } label: {
            Label {
                HStack {
                    Text("Mic")
                    Spacer()
                    GrayTextView(text: mic.statusText(isMixing: false))
                }
            } icon: {
                Image(systemName: "music.mic")
            }
        }
    }
}

struct AudioSettingsView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var database: Database
    @ObservedObject var stream: SettingsStream
    @ObservedObject var mic: Mic
    @ObservedObject var debug: SettingsDebug
    @ObservedObject var audio: SettingsAudio
    var showingAudioMixerShortcut = true

    private func isShowingStreamShortcut() -> Bool {
        database.showAllSettings && stream !== fallbackStream
    }

    private func isShowingAudioMixerShortcut() -> Bool {
        debug.audioMixer && showingAudioMixerShortcut
    }

    private func changeOutputChannel(value: String) -> String? {
        if Int(value) != nil {
            nil
        } else {
            String(localized: "Not a number")
        }
    }

    private func submitOutputChannel1(value: String) {
        guard let channel = Int(value) else {
            return
        }
        audio.outputToInputChannelsMap.channel1 = max(channel - 1, -1)
        model.reloadStreamIfEnabled(stream: stream)
    }

    private func submitOutputChannel2(value: String) {
        guard let channel = Int(value) else {
            return
        }
        audio.outputToInputChannelsMap.channel2 = max(channel - 1, -1)
        model.reloadStreamIfEnabled(stream: stream)
    }

    var body: some View {
        Form {
            if isShowingStreamShortcut() || isShowingAudioMixerShortcut() {
                ShortcutSectionView {
                    if isShowingStreamShortcut() {
                        NavigationLink {
                            StreamAudioSettingsView(
                                stream: stream,
                                bitrate: Float(stream.audioBitrate / 1000)
                            )
                        } label: {
                            Label("Audio", systemImage: "dot.radiowaves.left.and.right")
                        }
                    }
                    if isShowingAudioMixerShortcut() {
                        NavigationLink {
                            MicMixerView(model: model,
                                         audio: audio,
                                         mics: database.mics,
                                         sceneSelector: model.sceneSelector,
                                         showingAudioShortcut: false)
                        } label: {
                            Label("Audio mixer", systemImage: "slider.vertical.3")
                        }
                    }
                }
            }
            if debug.audioMixer {
                Section {
                    Picker("Channels", selection: Binding(get: {
                        audio.mixerChannels
                    }, set: {
                        model.setAudioMixerChannels(channels: $0)
                    })) {
                        ForEach(SettingsAudioMixerChannels.allCases, id: \.self) {
                            Text($0.toString())
                        }
                    }
                    .disabled(model.isLive || model.isRecording)
                    Picker("Sample rate", selection: Binding(get: {
                        audio.effectiveMixerSampleRate(codec: stream.audioCodec)
                    }, set: {
                        model.setAudioMixerSampleRate(sampleRate: $0)
                    })) {
                        ForEach(stream.audioCodec.mixerSampleRates(), id: \.self) {
                            Text($0.toString())
                        }
                    }
                    .disabled(model.isLive || model.isRecording)
                } header: {
                    Text("Mixer output")
                } footer: {
                    VStack(alignment: .leading) {
                        if model.isLive || model.isRecording {
                            Text("Channels and sample rate cannot be changed when live or recording.")
                        }
                        if stream.audioCodec == .opus {
                            Text("Opus does not support 44.1 kHz.")
                        }
                    }
                }
            } else {
                Section {
                    MicView(model: model, mics: database.mics, mic: mic)
                    if database.showAllSettings {
                        NavigationLink {
                            MicsDelaySettingsView(model: model, mics: database.mics)
                        } label: {
                            Text("Delays")
                        }
                        NavigationLink {
                            MicsGainSettingsView(model: model, mics: database.mics)
                        } label: {
                            Text("Gains")
                        }
                    }
                }
            }
            if database.showAllSettings {
                Section {
                    HStack {
                        Image(systemName: "speaker.fill")
                        Slider(value: $mic.inputGain, in: 0.0 ... 1.0, step: 0.1)
                        Image(systemName: "speaker.wave.3.fill")
                    }
                    .disabled(mic.current.isAudioSession() && !mic.inputGainSettable)
                    .onChange(of: mic.inputGain) { _ in
                        model.setInputGainIfSupported(inputGain: mic.inputGain)
                    }
                } header: {
                    Text("Input gain")
                } footer: {
                    Text("Typically only supported by external mics.")
                }
                if !debug.audioMixer {
                    Section {
                        HStack {
                            Image(systemName: "speaker.wave.1.fill")
                            Slider(value: $audio.gainDb, in: 0.0 ... 24.0, step: 1.0)
                                .onChange(of: audio.gainDb) { _ in
                                    model.updateAudioGain()
                                }
                            Image(systemName: "speaker.wave.3.fill")
                            Text("\(formatOneDecimal(audio.gainDb)) dB")
                                .frame(width: 65)
                        }
                    } header: {
                        Text("Output gain")
                    } footer: {
                        Text("0.0 dB by default, leaving the input level unchanged.")
                    }
                }
            }
            Section {
                Toggle("Bluetooth output only", isOn: $debug.bluetoothOutputOnly)
                    .onChange(of: debug.bluetoothOutputOnly) { _ in
                        model.reloadAudioSession()
                    }
            } footer: {
                Text("Makes most Bluetooth speakers work better.")
            }
            if database.showAllSettings {
                Section {
                    Toggle("Prefer stereo mic", isOn: $audio.preferStereoMic)
                        .onChange(of: audio.preferStereoMic) { _ in
                            if mic.current.isAudioSession() {
                                model.reloadAudioSession()
                                model.selectMicDefault(mic: mic.current)
                            }
                        }
                    if debug.audioMixer, audio.preferStereoMic, audio.mixerChannels == .mono {
                        Text("⚠️ Mixer output is mono.")
                    }
                } footer: {
                    VStack(alignment: .leading) {
                        Text("Only works when front or back mic is selected.")
                        if !debug.audioMixer {
                            Text("")
                            Text("Switching between mono and stereo mics may not work.")
                        }
                    }
                }
                Section {
                    TextEditNavigationView(
                        title: String(localized: "Output channel 1"),
                        value: String(audio.outputToInputChannelsMap.channel1 + 1),
                        onChange: changeOutputChannel,
                        onSubmit: submitOutputChannel1
                    )
                    .disabled(model.isLive || model.isRecording)
                    TextEditNavigationView(
                        title: String(localized: "Output channel 2"),
                        value: String(audio.outputToInputChannelsMap.channel2 + 1),
                        onChange: changeOutputChannel,
                        onSubmit: submitOutputChannel2
                    )
                    .disabled(model.isLive || model.isRecording)
                } header: {
                    Text("Input to output channel mapping")
                } footer: {
                    Text("Mono audio only uses output channel 1. Stereo audio uses both output channels.")
                }
            }
        }
        .navigationTitle("Audio")
    }
}
