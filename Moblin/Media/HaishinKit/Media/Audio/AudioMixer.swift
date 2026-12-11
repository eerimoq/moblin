import Accelerate
import AVFoundation

let audioMixerFramesPerBlock = 1024
private let minimumLatency: Int64 = 2400

struct AudioMixerSourceSettings {
    let id: String
    let cameraId: UUID?
    let channelsMap: [Int: Int]
    let gain: Float
    let delay: Double
}

struct AudioMixerOutputFormat: Equatable {
    var sampleRate: Double = 48000
    var numberOfChannels: Int = 2
}

struct AudioMixerSettings {
    let sources: [AudioMixerSourceSettings]
    let outputFormat: AudioMixerOutputFormat
}

final class AudioMixerSource {
    let id: String
    let cameraId: UUID?
    private(set) var delay: Int64 = 0
    private(set) var isRemoved = false
    private let startIndex: Int64
    private let sampleRate: Double
    private let channelsMap: [Int: Int]
    private var gain: Float = 0
    private var currentGain: Float = 0
    private var currentDelay: Int64 = 0
    private var numberOfInputChannels = -1
    private var leftChannel = -1
    private var rightChannel = -1
    private var isSilent = true
    private let left = makeAudioMixerSamples(count: audioMixerFramesPerBlock)
    private let right = makeAudioMixerSamples(count: audioMixerFramesPerBlock)
    private let previousLeft = makeAudioMixerSamples(count: audioMixerFadeFrames)
    private let previousRight = makeAudioMixerSamples(count: audioMixerFadeFrames)

    init(settings: AudioMixerSourceSettings, startIndex: Int64, sampleRate: Double) {
        id = settings.id
        cameraId = settings.cameraId
        self.startIndex = startIndex
        self.sampleRate = sampleRate
        channelsMap = settings.channelsMap
        update(settings: settings)
        currentDelay = delay
    }

    deinit {
        left.deallocate()
        right.deallocate()
        previousLeft.deallocate()
        previousRight.deallocate()
    }

    private var isStereo: Bool {
        leftChannel != rightChannel
    }

    func isSame(_ settings: AudioMixerSourceSettings) -> Bool {
        !isRemoved
            && id == settings.id
            && cameraId == settings.cameraId
            && channelsMap == settings.channelsMap
    }

    func update(settings: AudioMixerSourceSettings) {
        gain = settings.gain
        delay = Int64((settings.delay * sampleRate).rounded())
    }

    func remove() {
        isRemoved = true
    }

    func reset() {
        isSilent = true
    }

    func render(_ input: AudioMixerInput, _ blockStart: Int64, _ bus: AudioMixerBus) {
        let startGain = currentGain
        let previousDelay = currentDelay
        currentGain = isRemoved ? 0 : gain
        guard startGain != 0 || currentGain != 0 else {
            isSilent = true
            return
        }
        if input.numberOfChannels != numberOfInputChannels {
            configure(input.numberOfChannels)
        }
        let lookahead = audioMixerFramesPerBlock + audioMixerFadeFrames
        var delay = delay
        if !isSilent, input.writeIndex - (blockStart - delay) < Int64(lookahead) {
            delay = previousDelay
        }
        currentDelay = delay
        let index = blockStart - delay
        let end = Int(min(max(input.writeIndex - index, 0), Int64(lookahead)))
        let isOverwritten = index < input.oldestIndex
        if isOverwritten, !isSilent {
            logger.debug("audio-mixer: Source \(id) input overwritten")
            isSilent = true
        }
        if isSilent {
            guard end == lookahead, !isOverwritten, index >= startIndex else {
                return
            }
            read(input, index, audioMixerFramesPerBlock, left, right)
            if startGain != 0 {
                fadeIn()
            }
            isSilent = false
        } else {
            read(input, index, audioMixerFramesPerBlock, left, right)
            if previousDelay != delay {
                seek(input, blockStart - previousDelay)
            }
            if end < lookahead {
                logger.debug("audio-mixer: Source \(id) stalled")
                fadeOut(min(end, audioMixerFramesPerBlock))
                isSilent = true
            }
        }
        send(to: bus, startGain, currentGain)
    }

    private func configure(_ numberOfInputChannels: Int) {
        self.numberOfInputChannels = numberOfInputChannels
        leftChannel = pickChannel(0, numberOfInputChannels)
        rightChannel = pickChannel(1, numberOfInputChannels)
        isSilent = true
    }

    private func pickChannel(_ outputChannel: Int, _ numberOfInputChannels: Int) -> Int {
        if let inputChannel = channelsMap[outputChannel], inputChannel < numberOfInputChannels {
            inputChannel
        } else {
            min(outputChannel, numberOfInputChannels - 1)
        }
    }

    private func read(_ input: AudioMixerInput,
                      _ index: Int64,
                      _ count: Int,
                      _ left: UnsafeMutablePointer<Float>,
                      _ right: UnsafeMutablePointer<Float>)
    {
        input.read(channel: leftChannel, at: index, count: count, into: left)
        if isStereo {
            input.read(channel: rightChannel, at: index, count: count, into: right)
        }
    }

    private func seek(_ input: AudioMixerInput, _ previousIndex: Int64) {
        read(input, previousIndex, audioMixerFadeFrames, previousLeft, previousRight)
        crossfadeAudioMixerSamples(from: previousLeft, to: left, output: previousLeft)
        left.update(from: previousLeft, count: audioMixerFadeFrames)
        if isStereo {
            crossfadeAudioMixerSamples(from: previousRight, to: right, output: previousRight)
            right.update(from: previousRight, count: audioMixerFadeFrames)
        }
    }

    private func fadeIn() {
        fadeInAudioMixerSamples(samples: left, position: 0, count: audioMixerFadeFrames)
        if isStereo {
            fadeInAudioMixerSamples(samples: right, position: 0, count: audioMixerFadeFrames)
        }
    }

    private func fadeOut(_ end: Int) {
        fadeOutBlock(left, end)
        if isStereo {
            fadeOutBlock(right, end)
        }
    }

    private func fadeOutBlock(_ samples: UnsafeMutablePointer<Float>, _ end: Int) {
        guard end >= audioMixerFadeFrames else {
            samples.update(repeating: 0, count: audioMixerFramesPerBlock)
            return
        }
        let fadeStart = end - audioMixerFadeFrames
        fadeOutAudioMixerSamples(samples: samples + fadeStart, position: 0, count: audioMixerFadeFrames)
        (samples + end).update(repeating: 0, count: audioMixerFramesPerBlock - end)
    }

    private func send(to bus: AudioMixerBus, _ startGain: Float, _ endGain: Float) {
        send(left, bus.left, startGain, endGain)
        send(isStereo ? right : left, bus.right, startGain, endGain)
    }

    private func send(_ samples: UnsafeMutablePointer<Float>,
                      _ output: UnsafeMutablePointer<Float>,
                      _ startGain: Float,
                      _ endGain: Float)
    {
        var gain = startGain
        var step = (endGain - startGain) / Float(audioMixerFramesPerBlock)
        vDSP_vrampmuladd(samples, 1, &gain, &step, output, 1, vDSP_Length(audioMixerFramesPerBlock))
    }
}

final class AudioMixerBus {
    let buffer: AVAudioPCMBuffer
    let left: UnsafeMutablePointer<Float>
    let right: UnsafeMutablePointer<Float>
    private var gain: Float = 1
    private var targetGain: Float = 1
    private var isMuted = false

    init(sampleRate: Double) {
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2)!
        let frames = AVAudioFrameCount(audioMixerFramesPerBlock)
        buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames)!
        buffer.frameLength = buffer.frameCapacity
        left = buffer.floatChannelData![0]
        right = buffer.floatChannelData![1]
    }

    func setGain(_ gain: Float) {
        targetGain = gain
    }

    func setMuted(_ muted: Bool) {
        isMuted = muted
    }

    func clear() {
        vDSP_vclr(left, 1, vDSP_Length(audioMixerFramesPerBlock))
        vDSP_vclr(right, 1, vDSP_Length(audioMixerFramesPerBlock))
    }

    func finish() {
        let endGain = isMuted ? 0 : targetGain
        var step = (endGain - gain) / Float(audioMixerFramesPerBlock)
        let frames = vDSP_Length(audioMixerFramesPerBlock)
        vDSP_vrampmul2(left, right, 1, &gain, &step, left, right, 1, frames)
        gain = endGain
        var low: Float = -1
        var high: Float = 1
        vDSP_vclip(left, 1, &low, &high, left, 1, frames)
        vDSP_vclip(right, 1, &low, &high, right, 1, frames)
    }
}

struct AudioMixerBlock {
    let presentationTimeStamp: CMTime
    let buffer: AVAudioPCMBuffer
}

final class AudioMixer {
    let sampleRate: Double
    private(set) var sources: [AudioMixerSource] = []
    private(set) var builtinInput: AudioMixerInput?
    private(set) var bufferedInputs: [UUID: AudioMixerInput] = [:]
    private(set) var latency = minimumLatency
    private let bus: AudioMixerBus
    private var monoBuffer: AVAudioPCMBuffer?
    private var nextBlockStart: Int64?

    init(format: AudioMixerOutputFormat = .init()) {
        sampleRate = format.sampleRate
        bus = AudioMixerBus(sampleRate: sampleRate)
        setNumberOfChannels(format.numberOfChannels)
    }

    func setNumberOfChannels(_ numberOfChannels: Int) {
        guard numberOfChannels == 1 else {
            monoBuffer = nil
            return
        }
        guard monoBuffer == nil else {
            return
        }
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        monoBuffer = AVAudioPCMBuffer(
            pcmFormat: format,
            frameCapacity: AVAudioFrameCount(audioMixerFramesPerBlock)
        )
        monoBuffer?.frameLength = AVAudioFrameCount(audioMixerFramesPerBlock)
    }

    func setSources(_ settings: [AudioMixerSourceSettings]) {
        for source in sources where !settings.contains(where: source.isSame) {
            source.remove()
        }
        for setting in settings {
            if let source = sources.first(where: { $0.isSame(setting) }) {
                source.update(settings: setting)
            } else {
                let startIndex = makeStartIndex(setting.cameraId)
                sources.append(AudioMixerSource(
                    settings: setting,
                    startIndex: startIndex,
                    sampleRate: sampleRate
                ))
            }
        }
        updateInputs()
    }

    func setMasterGain(_ gain: Float) {
        bus.setGain(gain)
    }

    func setMasterMuted(_ muted: Bool) {
        bus.setMuted(muted)
    }

    func appendBuiltin(_ sampleBuffer: CMSampleBuffer, _ presentationTimeStamp: CMTime, delay: Double = 0) {
        builtinInput?.append(sampleBuffer, presentationTimeStamp + CMTime(seconds: delay))
    }

    func appendBuffered(cameraId: UUID, _ sampleBuffer: CMSampleBuffer) {
        bufferedInputs[cameraId]?.append(sampleBuffer, sampleBuffer.presentationTimeStamp)
    }

    func renderNextBlock(now: CMTime) -> AudioMixerBlock? {
        var block: AudioMixerBlock?
        _ = renderBlock(now: now, minimumLag: 0) {
            block = $0
        }
        return block
    }

    func renderBlocks(now: CMTime, onBlock: (AudioMixerBlock) -> Void) {
        let frames = Int64(audioMixerFramesPerBlock)
        guard renderBlock(now: now, minimumLag: -frames / 2, onBlock: onBlock) else {
            return
        }
        while renderBlock(now: now, minimumLag: frames, onBlock: onBlock) {}
    }

    private func renderBlock(now: CMTime, minimumLag: Int64, onBlock: (AudioMixerBlock) -> Void) -> Bool {
        let frames = Int64(audioMixerFramesPerBlock)
        let due = makeAudioMixerIndex(now, sampleRate) - latency - frames
        var blockStart = nextBlockStart ?? due
        guard due - blockStart >= minimumLag else {
            return false
        }
        if due - blockStart > Int64(sampleRate) {
            logger.info("audio-mixer: Skipping \(due - blockStart) frames")
            blockStart = due
            for source in sources {
                source.reset()
            }
        }
        render(blockStart)
        nextBlockStart = blockStart + frames
        onBlock(AudioMixerBlock(
            presentationTimeStamp: CMTime(value: blockStart, timescale: CMTimeScale(sampleRate)),
            buffer: makeOutputBuffer()
        ))
        return true
    }

    private func makeOutputBuffer() -> AVAudioPCMBuffer {
        guard let monoBuffer else {
            return bus.buffer
        }
        var half: Float = 0.5
        vDSP_vasm(bus.left,
                  1,
                  bus.right,
                  1,
                  &half,
                  monoBuffer.floatChannelData![0],
                  1,
                  vDSP_Length(audioMixerFramesPerBlock))
        return monoBuffer
    }

    private func render(_ blockStart: Int64) {
        bus.clear()
        for source in sources {
            if let input = input(source.cameraId) {
                source.render(input, blockStart, bus)
            }
        }
        bus.finish()
        if sources.contains(where: \.isRemoved) {
            sources.removeAll { $0.isRemoved }
            updateInputs()
        }
    }

    private func makeStartIndex(_ cameraId: UUID?) -> Int64 {
        guard let nextBlockStart, let input = input(cameraId) else {
            return .min
        }
        return sources
            .filter { $0.isRemoved && $0.cameraId == cameraId }
            .map { nextBlockStart - $0.delay }
            .max() ?? input.writeIndex
    }

    private func input(_ cameraId: UUID?) -> AudioMixerInput? {
        if let cameraId {
            bufferedInputs[cameraId]
        } else {
            builtinInput
        }
    }

    private func updateInputs() {
        if !sources.contains(where: { $0.cameraId == nil }) {
            builtinInput = nil
        } else if builtinInput == nil {
            builtinInput = AudioMixerInput(kind: .builtin, sampleRate: sampleRate)
        }
        bufferedInputs = bufferedInputs.filter { cameraId, _ in
            sources.contains { $0.cameraId == cameraId }
        }
        for case let cameraId? in sources.map(\.cameraId) where bufferedInputs[cameraId] == nil {
            bufferedInputs[cameraId] = AudioMixerInput(kind: .buffered, sampleRate: sampleRate)
        }
        latency = minimumLatency - min(sources.map(\.delay).min() ?? 0, 0)
    }
}
