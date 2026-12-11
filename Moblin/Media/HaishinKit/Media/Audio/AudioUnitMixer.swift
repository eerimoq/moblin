import AVFoundation

final class AudioUnitMixer: @unchecked Sendable {
    private var mixer: AudioMixer
    private var gain: Float
    private var muted: Bool
    private var isRunning = false
    private let timer = SimpleTimer(queue: processorPipelineQueue)
    private let onOutput: @Sendable (CMSampleBuffer, CMTime) -> Void

    init(settings: AudioMixerSettings,
         gain: Float,
         muted: Bool,
         onOutput: @escaping @Sendable (CMSampleBuffer, CMTime) -> Void)
    {
        mixer = AudioUnitMixer.makeMixer(settings.outputFormat, gain, muted)
        self.gain = gain
        self.muted = muted
        self.onOutput = onOutput
        setSettings(settings)
    }

    func setSettings(_ settings: AudioMixerSettings) {
        if settings.outputFormat.sampleRate != mixer.sampleRate {
            mixer = AudioUnitMixer.makeMixer(settings.outputFormat, gain, muted)
            updateTimer()
        }
        mixer.setNumberOfChannels(settings.outputFormat.numberOfChannels)
        mixer.setSources(settings.sources)
    }

    func setGain(_ gain: Float) {
        self.gain = gain
        mixer.setMasterGain(gain)
    }

    func setMuted(_ muted: Bool) {
        self.muted = muted
        mixer.setMasterMuted(muted)
    }

    func setRunning(_ isRunning: Bool) {
        self.isRunning = isRunning
        updateTimer()
    }

    func appendBuiltin(_ sampleBuffer: CMSampleBuffer, _ presentationTimeStamp: CMTime, delay: Double) {
        mixer.appendBuiltin(sampleBuffer, presentationTimeStamp, delay: delay)
    }

    func appendBuffered(cameraId: UUID, _ sampleBuffer: CMSampleBuffer) {
        mixer.appendBuffered(cameraId: cameraId, sampleBuffer)
    }

    private static func makeMixer(_ format: AudioMixerOutputFormat, _ gain: Float,
                                  _ muted: Bool) -> AudioMixer
    {
        logger.info("audio-mixer: \(format.sampleRate) Hz")
        let mixer = AudioMixer(format: format)
        mixer.setMasterGain(gain)
        mixer.setMasterMuted(muted)
        return mixer
    }

    private func updateTimer() {
        if isRunning {
            let interval = Double(audioMixerFramesPerBlock) / mixer.sampleRate
            timer.startPeriodic(interval: interval) { [weak self] in
                self?.handleTimer()
            }
        } else {
            timer.stop()
        }
    }

    private func handleTimer() {
        mixer.renderBlocks(now: currentPresentationTimeStamp()) { block in
            let presentationTimeStamp = block.presentationTimeStamp
            if let sampleBuffer = block.buffer.makeSampleBuffer(presentationTimeStamp) {
                onOutput(sampleBuffer, presentationTimeStamp)
            }
        }
    }
}
