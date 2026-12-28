import SwiftUI

func makeAudioMixerBuiltInMics(mics: [SettingsMicsMic]) -> [SettingsMicsMic] {
    mics.filter { $0.isAudioSession() }
}

func makeAudioMixerBuiltInMic(mics: [SettingsMicsMic]) -> SettingsMicsMic? {
    let builtInMics = makeAudioMixerBuiltInMics(mics: mics)
    return builtInMics.first { $0.connected } ?? builtInMics.first
}

func makeAudioMixerSceneBuiltInMic(mics: [SettingsMicsMic], scene: SettingsScene) -> SettingsMicsMic? {
    guard scene.overrideBuiltInMic, !scene.builtInMicId.isEmpty else {
        return makeAudioMixerBuiltInMic(mics: mics)
    }
    return makeAudioMixerBuiltInMics(mics: mics).first { $0.id == scene.builtInMicId }
}

func moveAudioMixerBuiltInMics(mics: [SettingsMicsMic],
                               fromOffsets: IndexSet,
                               toOffset: Int) -> [SettingsMicsMic]
{
    var builtInMics = makeAudioMixerBuiltInMics(mics: mics)
    builtInMics.move(fromOffsets: fromOffsets, toOffset: toOffset)
    var iterator = builtInMics.makeIterator()
    return mics.map { $0.isAudioSession() ? iterator.next() ?? $0 : $0 }
}

enum AudioMixerMicVideoSource: Equatable {
    case scene
    case widget(name: String)
}

struct AudioMixerMic: Identifiable {
    let mic: SettingsMicsMic
    let mode: SettingsSceneMicMode
    let videoSource: AudioMixerMicVideoSource?

    var id: String {
        mic.id
    }

    var isPlaying: Bool {
        switch mode {
        case .auto:
            mic.isAudioSession() || videoSource != nil
        case .on:
            true
        case .off:
            false
        }
    }

    var isAvailable: Bool {
        mic.connected || !mic.isAudioSession()
    }

    var isAudible: Bool {
        isPlaying && !mic.muted && isAvailable
    }

    var isHiddenByDefault: Bool {
        !mic.isAudioSession() && videoSource == nil && !isPlaying
    }
}

func makeAudioMixerMics(mics: [SettingsMicsMic],
                        builtInMic: SettingsMicsMic?,
                        scene: SettingsScene,
                        resolvedScene: ResolvedScene) -> [AudioMixerMic]
{
    var videoSources: [(SettingsVideoSource, AudioMixerMicVideoSource)] = [(scene.videoSource, .scene)]
    for widget in resolvedScene.localDrawnWidgets().map(\.widget) {
        if let videoSource = widget.getVideoSource() {
            videoSources.append((videoSource, .widget(name: widget.name)))
        }
    }
    return ((builtInMic.map { [$0] } ?? []) + mics.filter { !$0.isAudioSession() }).map { mic in
        AudioMixerMic(mic: mic,
                      mode: scene.getMicMode(mic: mic),
                      videoSource: videoSources.first { mic.isMic(of: $0.0) }?.1)
    }
}

func makeAudioMixerSourceMics(mics: [AudioMixerMic],
                              enabledScenesMics: [AudioMixerMic],
                              isMonitoring: Bool) -> [AudioMixerMic]
{
    let playingMicIds = Set(enabledScenesMics.filter(\.isPlaying).map(\.id))
    return mics.filter {
        ($0.isPlaying && $0.isAvailable)
            || ($0.mic.connected && (isMonitoring || playingMicIds.contains($0.id)))
    }
}

func calcAudioMixerLevel(current: Float, peak: Float, gainDb: Float) -> Float {
    let level = peak > 0 ? 20 * log10(peak) + gainDb : zeroThresholdDb
    return max(level, current - 2, zeroThresholdDb)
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

@MainActor
class AudioMixerMicFormat: ObservableObject {
    @Published var format: AudioMixerInputFormat?
}

@MainActor
class AudioMixerMicMeter {
    let level = AudioLevel()
    let format = AudioMixerMicFormat()
}

@MainActor
class AudioMixerMeters {
    let output = AudioLevel()
    var numberOfMonitors = 0
    private(set) var mics: [String: AudioMixerMicMeter] = [:]

    func getMic(id: String) -> AudioMixerMicMeter {
        if let meter = mics[id] {
            return meter
        }
        let meter = AudioMixerMicMeter()
        mics[id] = meter
        return meter
    }
}

extension Model {
    func startAudioMixer() {
        setAudioChannelsMap(channelsMap: [0: 0, 1: 1])
        updateAudioGain()
    }

    func stopAudioMixer() {
        media.setAudioMixer(settings: nil)
        if !mic.mixedMics.isEmpty {
            mic.mixedMics = []
        }
    }

    func sceneOverrideBuiltInMicChanged(scene: SettingsScene) {
        if scene.overrideBuiltInMic, scene.builtInMicId.isEmpty {
            scene.builtInMicId = makeAudioMixerBuiltInMic(mics: database.mics.mics)?.id ?? ""
        }
        updateAudioMixer()
    }

    func moveAudioMixerBuiltInMics(fromOffsets: IndexSet, toOffset: Int) {
        database.mics.mics = Moblin.moveAudioMixerBuiltInMics(mics: database.mics.mics,
                                                              fromOffsets: fromOffsets,
                                                              toOffset: toOffset)
        updateAudioMixer()
    }

    func moveAudioMixerBuiltInMicToTop(mic: SettingsMicsMic) {
        guard let index = makeAudioMixerBuiltInMics(mics: database.mics.mics).firstIndex(of: mic) else {
            return
        }
        moveAudioMixerBuiltInMics(fromOffsets: [index], toOffset: 0)
    }

    func setAudioMixerSampleRate(sampleRate: SettingsAudioMixerSampleRate) {
        database.audio.mixerSampleRate = sampleRate
        updateAudioMixer()
    }

    func setAudioMixerChannels(channels: SettingsAudioMixerChannels) {
        database.audio.mixerChannels = channels
        updateAudioMixer()
    }

    func setMicMuted(mic: SettingsMicsMic, muted: Bool) {
        mic.muted = muted
        updateAudioMixer()
    }

    func setSceneMicMode(scene: SettingsScene, mic: SettingsMicsMic, mode: SettingsSceneMicMode) {
        scene.setMicMode(mic: mic, mode: mode)
        updateAudioMixer()
    }

    func getAudioMixerMics(scene: SettingsScene, resolver: SceneResolver? = nil) -> [AudioMixerMic] {
        makeAudioMixerMics(mics: database.mics.mics,
                           builtInMic: makeAudioMixerSceneBuiltInMic(mics: database.mics.mics, scene: scene),
                           scene: scene,
                           resolvedScene: (resolver ?? makeSceneResolver()).resolve(scene))
    }

    func updateAudioMixer(resolver: SceneResolver? = nil) {
        guard database.debug.audioMixer, !isChatPhone() else {
            return
        }
        let resolver = resolver ?? makeSceneResolver()
        let scene = getSelectedScene()
        let builtInMic = if let scene {
            makeAudioMixerSceneBuiltInMic(mics: database.mics.mics, scene: scene)
        } else {
            makeAudioMixerBuiltInMic(mics: database.mics.mics)
        }
        if let builtInMic {
            if !builtInMic.connected {
                if builtInMic == mic.current {
                    mic.current = noMic
                }
            } else if builtInMic != mic.current {
                selectAudioMixerBuiltInMic(mic: builtInMic)
            }
        }
        let mics = if let scene {
            getAudioMixerMics(scene: scene, resolver: resolver)
        } else {
            (builtInMic.map { [$0] } ?? []).map { AudioMixerMic(mic: $0, mode: .on, videoSource: nil) }
        }
        let mixedMics = mics.filter(\.isAudible).map(\.mic)
        if mixedMics != mic.mixedMics {
            mic.mixedMics = mixedMics
        }
        updateMacScreenCaptureMics()
        let isMonitoring = audioMixerMeters.numberOfMonitors > 0
        let sourceMics = makeAudioMixerSourceMics(
            mics: mics,
            enabledScenesMics: isMonitoring ? [] : enabledScenes.flatMap {
                getAudioMixerMics(scene: $0, resolver: resolver)
            },
            isMonitoring: isMonitoring
        )
        media.setAudioMixer(settings: AudioMixerSettings(
            sources: sourceMics.compactMap { makeAudioMixerSourceSettings(mic: $0) },
            channelsMap: makeAudioInputChannelsMap(),
            outputFormat: makeAudioMixerOutputFormat(audio: database.audio, codec: stream.audioCodec),
            isMonitoring: isMonitoring
        ))
    }

    func startMonitoringAudioMixer() {
        audioMixerMeters.numberOfMonitors += 1
        updateAudioMixer()
    }

    func stopMonitoringAudioMixer() {
        audioMixerMeters.numberOfMonitors -= 1
        updateAudioMixer()
    }

    func handleAudioMixerStatus(status: AudioMixerStatus) {
        updateAudioMixerLevel(level: audioMixerMeters.output, peak: status.outputPeak, gainDb: 0)
        for (id, meter) in audioMixerMeters.mics {
            let input = status.inputs[id]
            if input?.format != meter.format.format {
                meter.format.format = input?.format
            }
            updateAudioMixerLevel(level: meter.level,
                                  peak: input?.peak ?? 0,
                                  gainDb: getMicById(id: id)?.gainDb ?? 0)
        }
    }

    private func updateAudioMixerLevel(level: AudioLevel, peak: Float, gainDb: Float) {
        let newLevel = calcAudioMixerLevel(current: level.level, peak: peak, gainDb: gainDb)
        if newLevel != level.level {
            level.level = newLevel
        }
    }

    private func selectAudioMixerBuiltInMic(mic: SettingsMicsMic) {
        if self.mic.current != noMic {
            makeMicChangeToast(name: mic.name)
        }
        selectMicDefault(mic: mic)
        self.mic.current = mic
    }

    private func makeAudioMixerSourceSettings(mic audioMixerMic: AudioMixerMic) -> AudioMixerSourceSettings? {
        let mic = audioMixerMic.mic
        let cameraId = mic.isAudioSession() ? nil : UUID(uuidString: mic.inputUid)
        guard cameraId != nil || mic.isAudioSession() else {
            return nil
        }
        return AudioMixerSourceSettings(id: mic.id,
                                        cameraId: cameraId,
                                        gain: audioMixerMic.isAudible ? pow(10, mic.gainDb / 20) : 0,
                                        delay: mic.delay.clamped(to: micDelayRange))
    }

    func makeAudioInputChannelsMap() -> [Int: Int] {
        [
            0: database.audio.outputToInputChannelsMap.channel1,
            1: database.audio.outputToInputChannelsMap.channel2,
        ]
    }
}
