import SwiftUI

private func formatAudioFormat(numberOfChannels: Int, sampleRate: Double) -> String {
    let channels = switch numberOfChannels {
    case 1:
        String(localized: "Mono")
    case 2:
        String(localized: "Stereo")
    default:
        String(localized: "\(numberOfChannels) channels")
    }
    let kiloHertz = (sampleRate / 1000).formatted(.number.precision(.fractionLength(0 ... 2)))
    return "\(channels) · \(kiloHertz) kHz"
}

private struct LevelMeterView: View {
    @ObservedObject var level: AudioLevel
    let active: Bool

    private func color() -> Color {
        if !active {
            .gray
        } else if level.level > redThresholdDb {
            .red
        } else if level.level > yellowThresholdDb {
            .yellow
        } else {
            .green
        }
    }

    private func fraction() -> CGFloat {
        CGFloat((1 - level.level / zeroThresholdDb).clamped(to: 0 ... 1))
    }

    var body: some View {
        GeometryReader { metrics in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(.gray.opacity(0.25))
                Capsule()
                    .fill(color())
                    .frame(width: metrics.size.width * fraction())
            }
        }
        .frame(height: 6)
    }
}

private struct LevelRowView: View {
    let level: AudioLevel
    let active: Bool
    let muted: Bool
    @Binding var showingControls: Bool
    let onToggleMute: () -> Void

    var body: some View {
        HStack {
            LevelMeterView(level: level, active: active)
            Button {
                onToggleMute()
            } label: {
                Image(systemName: muted ? "mic.slash" : "mic")
                    .foregroundStyle(muted ? .red : .blue)
                    .frame(width: 30, height: 24)
            }
            Button {
                showingControls.toggle()
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .foregroundStyle(.blue)
                    .frame(width: 30, height: 24)
            }
        }
        .buttonStyle(.borderless)
    }
}

private struct ValueHeaderView: View {
    let title: LocalizedStringKey
    let value: String
    let isDefault: Bool
    let onReset: () -> Void

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            Text(value)
            Button {
                onReset()
            } label: {
                Image(systemName: "arrow.counterclockwise")
                    .frame(width: 30, height: 24)
            }
            .buttonStyle(.borderless)
            .disabled(isDefault)
        }
    }
}

private struct StepButtonView: View {
    let systemImage: String
    let action: () -> Void

    var body: some View {
        Button {
            action()
        } label: {
            Image(systemName: systemImage)
                .frame(width: 30, height: 24)
        }
        .buttonStyle(.borderless)
    }
}

private let gainRange: ClosedRange<Float> = -24.0 ... 24.0

private struct GainView: View {
    @Binding var gainDb: Float
    let onChange: () -> Void

    private func step(_ steps: Float) {
        gainDb = (gainDb.rounded() + steps).clamped(to: gainRange)
    }

    var body: some View {
        VStack(alignment: .leading) {
            ValueHeaderView(title: "Gain",
                            value: "\(formatOneDecimal(gainDb)) dB",
                            isDefault: gainDb == 0)
            {
                gainDb = 0
            }
            HStack {
                Slider(value: $gainDb, in: gainRange, step: 1.0)
                    .onChange(of: gainDb) { _ in
                        onChange()
                    }
                StepButtonView(systemImage: "minus.circle") {
                    step(-1)
                }
                .disabled(gainDb <= gainRange.lowerBound)
                StepButtonView(systemImage: "plus.circle") {
                    step(1)
                }
                .disabled(gainDb >= gainRange.upperBound)
            }
        }
    }
}

private struct DelayView: View {
    let model: Model
    @ObservedObject var mic: SettingsMicsMic

    private func setDelay(_ delay: Double) {
        mic.delay = delay.clamped(to: micDelayRange)
        model.updateMicDelay()
    }

    private func step(_ steps: Double) {
        setDelay(((mic.delay * 100).rounded() + steps) / 100)
    }

    var body: some View {
        VStack(alignment: .leading) {
            ValueHeaderView(title: "Delay",
                            value: "\(formatTwoDecimals(mic.delay)) s",
                            isDefault: mic.delay == 0)
            {
                setDelay(0)
            }
            HStack {
                Slider(
                    value: $mic.delay,
                    in: micDelayRange,
                    step: 0.01,
                    onEditingChanged: { begin in
                        if !begin {
                            model.updateMicDelay()
                        }
                    }
                )
                StepButtonView(systemImage: "minus.circle") {
                    step(-1)
                }
                .disabled(mic.delay <= micDelayRange.lowerBound)
                StepButtonView(systemImage: "plus.circle") {
                    step(1)
                }
                .disabled(mic.delay >= micDelayRange.upperBound)
            }
        }
    }
}

private struct MicDetailsView: View {
    @ObservedObject var mic: SettingsMicsMic
    @ObservedObject var format: AudioMixerMicFormat
    let mode: SettingsSceneMicMode
    let videoSource: AudioMixerMicVideoSource?

    private func formatText() -> String? {
        guard mic.connected else {
            return String(localized: "Disconnected")
        }
        return format.format.map {
            formatAudioFormat(numberOfChannels: $0.numberOfChannels, sampleRate: $0.sampleRate)
        }
    }

    private func videoSourceText() -> String? {
        guard mode == .auto, !mic.isAudioSession() else {
            return nil
        }
        return switch videoSource {
        case .scene:
            String(localized: "Video source in scene")
        case let .widget(name: name):
            String(localized: "Widget \(name) in scene")
        case nil:
            String(localized: "Video source not in scene")
        }
    }

    var body: some View {
        Text([formatText(), videoSourceText()].compactMap { $0 }.joined(separator: " · "))
            .font(.footnote)
            .foregroundStyle(.secondary)
            .lineLimit(1)
    }
}

private struct MicView: View {
    let model: Model
    let scene: SettingsScene
    @ObservedObject var mic: SettingsMicsMic
    let mode: SettingsSceneMicMode
    let videoSource: AudioMixerMicVideoSource?
    let isPlaying: Bool
    let meter: AudioMixerMicMeter
    @State private var showingControls = false

    private func modes() -> [SettingsSceneMicMode] {
        mic.isAudioSession() ? [.on, .off] : SettingsSceneMicMode.allCases
    }

    private func selectedMode() -> SettingsSceneMicMode {
        mic.isAudioSession() && mode == .auto ? .on : mode
    }

    var body: some View {
        VStack(alignment: .leading) {
            HStack {
                Text(mic.name)
                    .lineLimit(1)
                Spacer()
                Picker("", selection: Binding(get: {
                    selectedMode()
                }, set: {
                    model.setSceneMicMode(scene: scene, mic: mic, mode: $0)
                })) {
                    ForEach(modes(), id: \.self) {
                        Text($0.toString())
                    }
                }
                .labelsHidden()
                .fixedSize()
            }
            .foregroundStyle(isPlaying ? .primary : .secondary)
            LevelRowView(level: meter.level,
                         active: isPlaying && !mic.muted,
                         muted: mic.muted,
                         showingControls: $showingControls)
            {
                model.setMicMuted(mic: mic, muted: !mic.muted)
            }
            if showingControls {
                Text("All scenes")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                GainView(gainDb: $mic.gainDb) {
                    model.updateAudioGain()
                }
                DelayView(model: model, mic: mic)
            }
            MicDetailsView(mic: mic, format: meter.format, mode: mode, videoSource: videoSource)
        }
    }
}

private struct MicOverrideView: View {
    let model: Model
    @ObservedObject var mics: SettingsMics
    @ObservedObject var scene: SettingsScene

    var body: some View {
        let builtInMics = makeAudioMixerBuiltInMics(mics: mics.mics)
        Toggle("Mic override", isOn: $scene.overrideBuiltInMic)
            .onChange(of: scene.overrideBuiltInMic) { _ in
                model.sceneOverrideBuiltInMicChanged(scene: scene)
            }
        if scene.overrideBuiltInMic {
            Picker("Mic", selection: $scene.builtInMicId) {
                if !builtInMics.contains(where: { $0.id == scene.builtInMicId }) {
                    Text("Unknown 😢")
                        .tag(scene.builtInMicId)
                }
                ForEach(builtInMics) { mic in
                    Text(mic.name)
                        .tag(mic.id)
                }
            }
            .onChange(of: scene.builtInMicId) { _ in
                model.updateAudioMixer()
            }
        }
    }
}

private struct SceneView: View {
    let model: Model
    @ObservedObject var mics: SettingsMics
    @ObservedObject var modelMic: Mic
    @ObservedObject var scene: SettingsScene
    @State private var showingHiddenMics = false

    var body: some View {
        let audioMixerMics = model.getAudioMixerMics(scene: scene)
        Section {
            MicOverrideView(model: model, mics: mics, scene: scene)
            ForEach(audioMixerMics.filter { showingHiddenMics || !$0.isHiddenByDefault }) { mic in
                MicView(model: model,
                        scene: scene,
                        mic: mic.mic,
                        mode: mic.mode,
                        videoSource: mic.videoSource,
                        isPlaying: mic.isPlaying,
                        meter: model.audioMixerMeters.getMic(id: mic.id))
            }
            if audioMixerMics.contains(where: \.isHiddenByDefault) {
                Button {
                    showingHiddenMics.toggle()
                } label: {
                    HCenter {
                        Text(showingHiddenMics ? "Hide inputs not in scene" : "Show inputs not in scene")
                    }
                }
            }
        } header: {
            Text("Scene: \(scene.name)")
        }
    }
}

private struct OutputFormatView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var audio: SettingsAudio
    @ObservedObject var stream: SettingsStream

    private func isDisabled() -> Bool {
        model.isLive || model.isRecording
    }

    var body: some View {
        Picker("Channels", selection: Binding(get: {
            audio.mixerChannels
        }, set: {
            model.setAudioMixerChannels(channels: $0)
        })) {
            ForEach(SettingsAudioMixerChannels.allCases, id: \.self) {
                Text($0.toString())
            }
        }
        .disabled(isDisabled())
        Picker("Sample rate", selection: Binding(get: {
            audio.effectiveMixerSampleRate(codec: stream.audioCodec)
        }, set: {
            model.setAudioMixerSampleRate(sampleRate: $0)
        })) {
            ForEach(stream.audioCodec.mixerSampleRates(), id: \.self) {
                Text($0.toString())
            }
        }
        .disabled(isDisabled())
    }
}

private struct OutputFooterView: View {
    @EnvironmentObject var model: Model
    @ObservedObject var stream: SettingsStream

    var body: some View {
        VStack(alignment: .leading) {
            if model.isLive || model.isRecording {
                Text("Channels and sample rate cannot be changed when live or recording.")
            }
            if stream.audioCodec == .opus {
                Text("Opus does not support 44.1 kHz.")
            }
        }
    }
}

private struct OutputView: View {
    let model: Model
    @ObservedObject var audio: SettingsAudio
    @ObservedObject var modelAudio: AudioProvider
    @State private var showingControls = false

    var body: some View {
        let format = makeAudioMixerOutputFormat(audio: audio, codec: model.stream.audioCodec)
        Section {
            VStack(alignment: .leading) {
                LevelRowView(level: model.audioMixerMeters.output,
                             active: !modelAudio.muted,
                             muted: modelAudio.muted,
                             showingControls: $showingControls)
                {
                    model.setMuteOn(value: !modelAudio.muted)
                }
                if showingControls {
                    GainView(gainDb: $audio.gainDb) {
                        model.updateAudioGain()
                    }
                }
                Text(formatAudioFormat(numberOfChannels: format.numberOfChannels,
                                       sampleRate: format.sampleRate))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if showingControls {
                OutputFormatView(audio: audio, stream: model.stream)
            }
        } header: {
            Text("Output, all scenes")
        } footer: {
            if showingControls {
                OutputFooterView(stream: model.stream)
            }
        }
    }
}

struct MicMixerView: View {
    let model: Model
    let audio: SettingsAudio
    let mics: SettingsMics
    @ObservedObject var sceneSelector: SceneSelector
    var sceneId: UUID?
    var showingAudioShortcut = true

    var body: some View {
        Form {
            if let scene = model.database.findScene(id: sceneId ?? sceneSelector.selectedSceneId) {
                SceneView(model: model, mics: mics, modelMic: model.mic, scene: scene)
            }
            OutputView(model: model, audio: audio, modelAudio: model.audio)
            BuiltInMicsView(model: model, mics: mics)
            if showingAudioShortcut, model.database.showAllSettings {
                ShortcutSectionView {
                    NavigationLink {
                        AudioSettingsView(database: model.database,
                                          stream: model.stream,
                                          mic: model.mic,
                                          debug: model.database.debug,
                                          audio: audio,
                                          showingAudioMixerShortcut: false)
                    } label: {
                        Label("Audio", systemImage: "waveform")
                    }
                }
            }
        }
        .navigationTitle("Audio mixer")
        .onAppear {
            model.startMonitoringAudioMixer()
        }
        .onDisappear {
            model.stopMonitoringAudioMixer()
        }
    }
}
