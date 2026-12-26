import Accelerate
import AVFoundation

private let minimumLatency: Int64 = 2400

struct AudioMixerSourceSettings: Equatable {
    let id: String
    let cameraId: UUID?
    let gain: Float
    let delay: Double
}

struct AudioMixerOutputFormat: Equatable {
    var sampleRate: Double = 48000
    var numberOfChannels: Int = 2
}

struct AudioMixerSettings: Equatable {
    let sources: [AudioMixerSourceSettings]
    let channelsMap: [Int: Int]
    let outputFormat: AudioMixerOutputFormat
    let isMonitoring: Bool
}

struct AudioMixerStatus {
    var inputs: [String: AudioMixerInputStatus] = [:]
    var outputPeak: Float = 0
}

private final class AudioMixerSourceChannel {
    let inputChannel: Int
    let samples = makeAudioMixerSamples(count: audioMixerFramesPerBlock)
    let previous = makeAudioMixerSamples(count: audioMixerFadeFrames)

    init(inputChannel: Int) {
        self.inputChannel = inputChannel
    }

    deinit {
        samples.deallocate()
        previous.deallocate()
    }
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
    private var channels: [AudioMixerSourceChannel] = []
    private var isSilent = true

    init(settings: AudioMixerSourceSettings,
         channelsMap: [Int: Int],
         startIndex: Int64,
         sampleRate: Double)
    {
        id = settings.id
        cameraId = settings.cameraId
        self.channelsMap = channelsMap
        self.startIndex = startIndex
        self.sampleRate = sampleRate
        update(settings: settings)
        currentDelay = delay
    }

    var isIdle: Bool {
        (isRemoved || gain == 0) && currentGain == 0
    }

    func isSame(_ settings: AudioMixerSourceSettings, _ channelsMap: [Int: Int]) -> Bool {
        !isRemoved
            && id == settings.id
            && cameraId == settings.cameraId
            && self.channelsMap == channelsMap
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

    func render(_ input: AudioMixerInput, _ blockStart: Int64, _ outputs: [UnsafeMutablePointer<Float>]) {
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
        if end < lookahead {
            input.startMeasuringLatency()
        }
        let isOverwritten = index < input.oldestIndex
        if isOverwritten, !isSilent {
            logger.debug("audio-mixer: Source \(id) input overwritten")
            isSilent = true
        }
        if isSilent {
            guard end == lookahead, !isOverwritten, index >= startIndex else {
                return
            }
            read(input, index)
            if startGain != 0 {
                fadeIn()
            }
            isSilent = false
        } else {
            read(input, index)
            if previousDelay != delay {
                seek(input, blockStart - previousDelay)
            }
            if end < lookahead {
                logger.debug("audio-mixer: Source \(id) stalled")
                fadeOut(min(end, audioMixerFramesPerBlock))
                isSilent = true
            }
        }
        send(outputs, startGain, currentGain)
    }

    private func configure(_ numberOfInputChannels: Int) {
        self.numberOfInputChannels = numberOfInputChannels
        let left = pickChannel(0, numberOfInputChannels)
        let right = pickChannel(1, numberOfInputChannels)
        channels = (left == right ? [left] : [left, right]).map {
            AudioMixerSourceChannel(inputChannel: $0)
        }
        isSilent = true
    }

    private func pickChannel(_ outputChannel: Int, _ numberOfInputChannels: Int) -> Int {
        if let inputChannel = channelsMap[outputChannel], inputChannel < numberOfInputChannels {
            inputChannel
        } else {
            min(outputChannel, numberOfInputChannels - 1)
        }
    }

    private func read(_ input: AudioMixerInput, _ index: Int64) {
        for channel in channels {
            input.read(channel: channel.inputChannel,
                       at: index,
                       count: audioMixerFramesPerBlock,
                       into: channel.samples)
        }
    }

    private func seek(_ input: AudioMixerInput, _ previousIndex: Int64) {
        for channel in channels {
            input.read(channel: channel.inputChannel,
                       at: previousIndex,
                       count: audioMixerFadeFrames,
                       into: channel.previous)
            crossfadeAudioMixerSamples(from: channel.previous, to: channel.samples, output: channel.previous)
            channel.samples.update(from: channel.previous, count: audioMixerFadeFrames)
        }
    }

    private func fadeIn() {
        for channel in channels {
            fadeInAudioMixerSamples(samples: channel.samples)
        }
    }

    private func fadeOut(_ end: Int) {
        for channel in channels {
            fadeOutBlock(channel.samples, end)
        }
    }

    private func fadeOutBlock(_ samples: UnsafeMutablePointer<Float>, _ end: Int) {
        guard end >= audioMixerFadeFrames else {
            samples.update(repeating: 0, count: audioMixerFramesPerBlock)
            return
        }
        let fadeStart = end - audioMixerFadeFrames
        fadeOutAudioMixerSamples(samples: samples + fadeStart)
        (samples + end).update(repeating: 0, count: audioMixerFramesPerBlock - end)
    }

    private func send(_ outputs: [UnsafeMutablePointer<Float>], _ startGain: Float, _ endGain: Float) {
        if outputs.count == 1 {
            let scale = 1 / Float(channels.count)
            for channel in channels {
                send(channel.samples, outputs[0], scale * startGain, scale * endGain)
            }
        } else {
            for (index, output) in outputs.enumerated() {
                send(channels[min(index, channels.count - 1)].samples, output, startGain, endGain)
            }
        }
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

protocol AudioMixerDelegate: AnyObject {
    func audioMixerGetBufferedSampleBuffer(cameraId: UUID,
                                           before presentationTimeStamp: CMTime) -> CMSampleBuffer?
}

struct AudioMixerBlock {
    let presentationTimeStamp: CMTime
    let buffer: AVAudioPCMBuffer
}

final class AudioMixer {
    let sampleRate: Double
    private(set) var sources: [AudioMixerSource] = []
    private(set) var builtinInput: AudioMixerInput?
    private(set) var bufferedInputs: [UUID: AudioMixerBufferedInput] = [:]
    private(set) var latency = minimumLatency
    private var earliestDelay: Int64 = 0
    private var earliestBuiltinDelay: Int64 = 0
    private var numberOfBuiltinWaits = 0
    private var buffer: AVAudioPCMBuffer
    private var outputs: [UnsafeMutablePointer<Float>]
    private var masterGain: Float = 1
    private var isMasterMuted = false
    private var currentMasterGain: Float = 1
    private var nextBlockStart: Int64?
    private var outputPeak: Float = 0
    private(set) var isMonitoring = false
    weak var delegate: (any AudioMixerDelegate)?

    init(format: AudioMixerOutputFormat = .init()) {
        sampleRate = format.sampleRate
        buffer = makeBlockBuffer(sampleRate, AVAudioChannelCount(format.numberOfChannels))
        outputs = makeOutputs(buffer)
    }

    func update(settings: AudioMixerSettings) {
        setNumberOfChannels(settings.outputFormat.numberOfChannels)
        if settings.isMonitoring != isMonitoring {
            isMonitoring = settings.isMonitoring
            _ = takeStatus()
        }
        setSources(settings.sources, settings.channelsMap)
        updateInputs()
        appendHeldSampleBuffers()
    }

    func setMasterGain(_ gain: Float) {
        masterGain = gain
    }

    func setMasterMuted(_ muted: Bool) {
        isMasterMuted = muted
    }

    func appendBuiltin(_ sampleBuffer: CMSampleBuffer, _ presentationTimeStamp: CMTime, delay: Double = 0) {
        numberOfBuiltinWaits = 0
        builtinInput?.append(
            sampleBuffer,
            presentationTimeStamp + CMTime(seconds: delay),
            measurePeak: isMonitoring
        )
    }

    func measureLatency(now: @autoclosure () -> CMTime) {
        guard let builtinInput, builtinInput.isMeasuringLatency else {
            return
        }
        if builtinInput.measureLatency(now: now()) {
            updateLatency()
        }
    }

    func takeStatus() -> AudioMixerStatus {
        let builtinStatus = builtinInput?.takeStatus()
        let bufferedStatuses = bufferedInputs.compactMapValues { $0.input.takeStatus() }
        var status = AudioMixerStatus(outputPeak: outputPeak)
        for source in sources where !source.isRemoved {
            if let cameraId = source.cameraId {
                status.inputs[source.id] = bufferedStatuses[cameraId]
            } else {
                status.inputs[source.id] = builtinStatus
            }
        }
        outputPeak = 0
        return status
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

    private func setNumberOfChannels(_ numberOfChannels: Int) {
        guard numberOfChannels != outputs.count else {
            return
        }
        buffer = makeBlockBuffer(sampleRate, AVAudioChannelCount(numberOfChannels))
        outputs = makeOutputs(buffer)
    }

    private func setSources(_ settings: [AudioMixerSourceSettings], _ channelsMap: [Int: Int]) {
        for source in sources where !settings.contains(where: { source.isSame($0, channelsMap) }) {
            source.remove()
        }
        for setting in settings {
            if let source = sources.first(where: { $0.isSame(setting, channelsMap) }) {
                source.update(settings: setting)
            } else {
                let startIndex = makeStartIndex(setting.cameraId)
                sources.append(AudioMixerSource(
                    settings: setting,
                    channelsMap: channelsMap,
                    startIndex: startIndex,
                    sampleRate: sampleRate
                ))
            }
        }
    }

    private func renderBlock(now: CMTime, minimumLag: Int64, onBlock: (AudioMixerBlock) -> Void) -> Bool {
        let frames = Int64(audioMixerFramesPerBlock)
        let due = makeAudioMixerIndex(now, sampleRate) - latency - frames
        var blockStart = nextBlockStart ?? due
        guard due - blockStart >= minimumLag else {
            return false
        }
        let isBuiltinWritten = isBuiltinWritten(blockStart)
        if !isBuiltinWritten, shouldWaitForBuiltin() {
            return false
        }
        if due - blockStart > Int64(sampleRate), !isBuiltinWritten {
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
            buffer: buffer
        ))
        return true
    }

    private func render(_ blockStart: Int64) {
        appendBufferedSampleBuffers(blockStart)
        let frames = vDSP_Length(audioMixerFramesPerBlock)
        for output in outputs {
            vDSP_vclr(output, 1, frames)
        }
        for source in sources {
            if let input = input(source.cameraId) {
                source.render(input, blockStart, outputs)
            }
        }
        let endGain = isMasterMuted ? 0 : masterGain
        let step = (endGain - currentMasterGain) / Float(audioMixerFramesPerBlock)
        var low: Float = -1
        var high: Float = 1
        for output in outputs {
            var gain = currentMasterGain
            var step = step
            vDSP_vrampmul(output, 1, &gain, &step, output, 1, frames)
            vDSP_vclip(output, 1, &low, &high, output, 1, frames)
            if isMonitoring {
                outputPeak = max(
                    outputPeak,
                    calcAudioMixerPeak(samples: output, count: audioMixerFramesPerBlock)
                )
            }
        }
        currentMasterGain = endGain
        if sources.contains(where: \.isRemoved) {
            sources.removeAll { $0.isRemoved }
            updateInputs()
        }
    }

    private func isBuiltinWritten(_ blockStart: Int64) -> Bool {
        guard let builtinInput else {
            return false
        }
        let lookahead = Int64(audioMixerFramesPerBlock + audioMixerFadeFrames)
        return builtinInput.writeIndex >= blockStart + lookahead - earliestBuiltinDelay
    }

    private func shouldWaitForBuiltin() -> Bool {
        guard builtinInput != nil, numberOfBuiltinWaits < 10 else {
            return false
        }
        numberOfBuiltinWaits += 1
        return true
    }

    private func appendBufferedSampleBuffers(_ blockStart: Int64) {
        guard let delegate else {
            return
        }
        let lookahead = Int64(audioMixerFramesPerBlock + audioMixerFadeFrames)
        let converterDelay = Int64(audioMixerFadeFrames)
        let end = CMTime(value: blockStart + lookahead + converterDelay - earliestDelay,
                         timescale: CMTimeScale(sampleRate))
        for (cameraId, input) in bufferedInputs {
            let isUsed = isBufferedInputUsed(cameraId)
            while let sampleBuffer = delegate.audioMixerGetBufferedSampleBuffer(cameraId: cameraId,
                                                                                before: end)
            {
                if isUsed {
                    input.append(sampleBuffer, measurePeak: isMonitoring)
                } else {
                    input.hold(sampleBuffer, duration: calcHoldDuration(cameraId))
                }
            }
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
            bufferedInputs[cameraId]?.input
        } else {
            builtinInput
        }
    }

    private func isBufferedInputUsed(_ cameraId: UUID) -> Bool {
        isMonitoring || sources.contains { $0.cameraId == cameraId && !$0.isIdle }
    }

    private func calcHoldDuration(_ cameraId: UUID) -> Double {
        let delay = sources.filter { $0.cameraId == cameraId }.map(\.delay).max() ?? 0
        return Double(latency + max(delay, 0) + 3 * Int64(audioMixerFramesPerBlock)) / sampleRate
    }

    private func appendHeldSampleBuffers() {
        for (cameraId, input) in bufferedInputs where isBufferedInputUsed(cameraId) {
            input.appendHeld(measurePeak: isMonitoring)
        }
    }

    private func updateInputs() {
        if !sources.contains(where: { $0.cameraId == nil }) {
            builtinInput = nil
        } else if builtinInput == nil {
            builtinInput = AudioMixerInput(isBuiltin: true, sampleRate: sampleRate)
        }
        bufferedInputs = bufferedInputs.filter { cameraId, _ in
            sources.contains { $0.cameraId == cameraId }
        }
        for case let cameraId? in sources.map(\.cameraId) where bufferedInputs[cameraId] == nil {
            bufferedInputs[cameraId] = AudioMixerBufferedInput(sampleRate: sampleRate)
        }
        updateLatency()
    }

    private func updateLatency() {
        earliestDelay = min(sources.map(\.delay).min() ?? 0, 0)
        earliestBuiltinDelay = sources.filter { $0.cameraId == nil }.map(\.delay).min() ?? 0
        latency = max(builtinInput?.requiredLatency ?? 0, minimumLatency) - earliestDelay
    }
}

private func makeBlockBuffer(_ sampleRate: Double,
                             _ numberOfChannels: AVAudioChannelCount) -> AVAudioPCMBuffer
{
    let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: numberOfChannels)!
    let buffer = AVAudioPCMBuffer(
        pcmFormat: format,
        frameCapacity: AVAudioFrameCount(audioMixerFramesPerBlock)
    )!
    buffer.frameLength = buffer.frameCapacity
    return buffer
}

private func makeOutputs(_ buffer: AVAudioPCMBuffer) -> [UnsafeMutablePointer<Float>] {
    (0 ..< Int(buffer.format.channelCount)).map { buffer.floatChannelData![$0] }
}
