import AVFoundation
import Collections

private let deltaLimit = 0.03

protocol BufferedAudioSampleBufferDelegate: AnyObject {
    func didOutputBufferedSampleBuffer(cameraId: UUID, sampleBuffer: CMSampleBuffer)
}

class BufferedAudio: @unchecked Sendable {
    private var cameraId: UUID
    private let name: String
    private var sampleRate: Double = 0.0
    private var frameLength: Double = 0.0
    private var sampleBuffers: Deque<CMSampleBuffer> = []
    private var outputTimer = SimpleTimer(queue: processorPipelineQueue)
    private var isInitialized: Bool = false
    private var isOutputting: Bool = false
    private var latestSampleBuffer: CMSampleBuffer?
    private var outputCounter: Int64 = -1
    private var startPresentationTimeStamp: CMTime = .zero
    private let driftTracker: DriftTracker?
    private var isInitialBuffering = true
    private var isSyncingWithOutput = true
    weak var delegate: (any BufferedAudioSampleBufferDelegate)?
    private var hasBufferBeenAppended = false
    let latency: Double
    private var stats = BufferedStats()
    private var manualOutput: Bool

    init(
        cameraId: UUID,
        name: String,
        latency: Double,
        manualOutput: Bool,
        driftTracker: DriftTracker?
    ) {
        self.cameraId = cameraId
        self.name = name
        self.latency = latency
        self.manualOutput = manualOutput
        self.driftTracker = driftTracker
        driftTracker?.addMedia(.audio, targetFillLevel: latency)
    }

    func numberOfBuffers() -> Int {
        sampleBuffers.count
    }

    func appendSampleBuffer(_ sampleBuffer: CMSampleBuffer) {
        sampleBuffers.append(sampleBuffer)
        hasBufferBeenAppended = true
        if !isInitialized {
            isInitialized = true
            initialize(sampleBuffer: sampleBuffer)
        }
        startOutputIfNeeded()
    }

    func setManualOutput(_ manualOutput: Bool) {
        guard manualOutput != self.manualOutput else {
            return
        }
        self.manualOutput = manualOutput
        outputTimer.stop()
        isOutputting = false
        outputCounter = -1
        startPresentationTimeStamp = .zero
        startOutputIfNeeded()
    }

    func getSampleBuffer(_ outputPresentationTimeStamp: Double) -> CMSampleBuffer? {
        if let sampleBuffer = getBufferedSampleBuffer(outputPresentationTimeStamp) {
            return sampleBuffer
        }
        guard let latestSampleBuffer else {
            return nil
        }
        if let (buffer, size) = latestSampleBuffer.dataBuffer?.getDataPointer() {
            buffer.initialize(repeating: 0, count: size)
        }
        return latestSampleBuffer
    }

    func getNextSampleBuffer(before presentationTimeStamp: CMTime) -> CMSampleBuffer? {
        guard isInitialized else {
            return nil
        }
        if startPresentationTimeStamp == .zero
            || (presentationTimeStamp - makePresentationTimeStamp(outputCounter + 1)).seconds > 1
        {
            startPresentationTimeStamp = presentationTimeStamp
            outputCounter = -1
        }
        while makePresentationTimeStamp(outputCounter + 1) < presentationTimeStamp {
            outputCounter += 1
            let outputPresentationTimeStamp = makePresentationTimeStamp(outputCounter)
            if let sampleBuffer = getBufferedSampleBuffer(outputPresentationTimeStamp.seconds)?
                .replacePresentationTimeStamp(outputPresentationTimeStamp)
            {
                return sampleBuffer
            }
        }
        return nil
    }

    private func startOutputIfNeeded() {
        guard isInitialized, !manualOutput, !isOutputting else {
            return
        }
        isOutputting = true
        startOutput()
    }

    private func getBufferedSampleBuffer(_ outputPresentationTimeStamp: Double) -> CMSampleBuffer? {
        var sampleBuffer: CMSampleBuffer?
        var numberOfBuffersConsumed = 0
        let drift = driftTracker?.getDrift() ?? 0.0
        while let nextSampleBuffer = sampleBuffers.first {
            if latestSampleBuffer == nil {
                latestSampleBuffer = nextSampleBuffer
            }
            if sampleBuffers.count > 300 {
                logger.info(
                    """
                    buffered-audio: \(name): Over 300 buffers (\(sampleBuffers.count)) buffered. Dropping \
                    oldest buffer.
                    """
                )
                sampleBuffer = nextSampleBuffer
                consumeBuffer(&numberOfBuffersConsumed)
                continue
            }
            if hasBestBuffer(nextSampleBuffer, sampleBuffer, outputPresentationTimeStamp, drift) {
                break
            }
            sampleBuffer = nextSampleBuffer
            consumeBuffer(&numberOfBuffersConsumed)
            isInitialBuffering = false
        }
        if !isInitialBuffering {
            updateStatsAndLog(outputPresentationTimeStamp,
                              sampleBuffer,
                              drift,
                              numberOfBuffersConsumed)
        }
        if sampleBuffer != nil {
            latestSampleBuffer = sampleBuffer
        }
        if !isInitialBuffering, hasBufferBeenAppended {
            hasBufferBeenAppended = false
            if let driftTracker, let newestSampleBuffer = sampleBuffers.last ?? latestSampleBuffer {
                driftTracker.update(media: .audio,
                                    outputPresentationTimeStamp,
                                    newestSampleBuffer.presentationTimeStamp.seconds)
            }
        }
        return sampleBuffer
    }

    private func consumeBuffer(_ numberOfBuffersConsumed: inout Int) {
        sampleBuffers.removeFirst()
        numberOfBuffersConsumed += 1
    }

    private func updateStatsAndLog(_ outputPresentationTimeStamp: Double,
                                   _ sampleBuffer: CMSampleBuffer?,
                                   _ drift: Double,
                                   _ numberOfBuffersConsumed: Int)
    {
        if numberOfBuffersConsumed == 0 {
            stats.incrementDuplicated()
        } else if numberOfBuffersConsumed > 1 {
            stats.incrementDropped(count: numberOfBuffersConsumed - 1)
        }
        if logger.debugEnabled, let (duplicated, dropped) = stats.getStats(outputPresentationTimeStamp) {
            let lastPresentationTimeStamp = sampleBuffers.last?.presentationTimeStamp.seconds ?? 0.0
            let firstPresentationTimeStamp = sampleBuffers.first?.presentationTimeStamp.seconds ?? 0.0
            let fillLevel = lastPresentationTimeStamp - firstPresentationTimeStamp
            logger.debug("""
            buffered-audio: \(name): \(duplicated) duplicated and \(dropped) dropped buffers. \
            Output \(formatThreeDecimals(outputPresentationTimeStamp)), \
            Current \(formatThreeDecimals(sampleBuffer?.presentationTimeStamp.seconds ?? 0.0)), \
            \(formatThreeDecimals(firstPresentationTimeStamp + drift))..\
            \(formatThreeDecimals(lastPresentationTimeStamp + drift)) \
            (\(formatThreeDecimals(fillLevel))), \
            Buffers \(sampleBuffers.count)
            """)
        }
    }

    private func hasBestBuffer(_ nextSampleBuffer: CMSampleBuffer,
                               _ candidateSampleBuffer: CMSampleBuffer?,
                               _ outputPresentationTimeStamp: Double,
                               _ drift: Double) -> Bool
    {
        if isSyncingWithOutput {
            hasBestBufferSynching(nextSampleBuffer,
                                  candidateSampleBuffer,
                                  outputPresentationTimeStamp,
                                  drift)
        } else if let candidateSampleBuffer {
            hasBestBufferNormal(candidateSampleBuffer,
                                outputPresentationTimeStamp,
                                drift)
        } else {
            false
        }
    }

    private func hasBestBufferSynching(_ nextSampleBuffer: CMSampleBuffer,
                                       _ candidateSampleBuffer: CMSampleBuffer?,
                                       _ outputPresentationTimeStamp: Double,
                                       _ drift: Double) -> Bool
    {
        // Find the first frame that is ahead in time.
        let nextPresentationTimeStamp = nextSampleBuffer.presentationTimeStamp.seconds + drift
        let delta = nextPresentationTimeStamp - outputPresentationTimeStamp
        guard delta > 0 else {
            return false
        }
        if candidateSampleBuffer != nil {
            isSyncingWithOutput = false
        }
        return true
    }

    private func hasBestBufferNormal(_ candidateSampleBuffer: CMSampleBuffer,
                                     _ outputPresentationTimeStamp: Double,
                                     _ drift: Double) -> Bool
    {
        // Do not skip any buffers unless very far apart.
        let candidatePresentationTimeStamp = candidateSampleBuffer.presentationTimeStamp.seconds + drift
        let delta = candidatePresentationTimeStamp - outputPresentationTimeStamp
        if abs(delta) > 0.05 {
            isSyncingWithOutput = true
        }
        return true
    }

    private func initialize(sampleBuffer: CMSampleBuffer) {
        frameLength = Double(sampleBuffer.numSamples)
        if let formatDescription = sampleBuffer.formatDescription {
            sampleRate = formatDescription.audioStreamBasicDescription?.mSampleRate ?? 1
        }
    }

    private func startOutput() {
        logger.info("""
        buffered-audio: \(name): Start output with sample rate \(sampleRate) and \
        frame length \(frameLength)
        """)
        outputTimer.startPeriodic(interval: 1 / (sampleRate / frameLength), initial: 0.0) { [weak self] in
            self?.output()
        }
    }

    func stopOutput() {
        logger.info("buffered-audio: \(name): Stopping output.")
        outputTimer.stop()
    }

    private func makePresentationTimeStamp(_ outputCounter: Int64) -> CMTime {
        CMTime(
            value: Int64(frameLength * Double(outputCounter)),
            timescale: CMTimeScale(sampleRate)
        ) + startPresentationTimeStamp
    }

    private func output() {
        outputCounter += 1
        let currentPresentationTimeStamp = currentPresentationTimeStamp()
        if startPresentationTimeStamp == .zero {
            startPresentationTimeStamp = currentPresentationTimeStamp
        }
        var presentationTimeStamp = makePresentationTimeStamp(outputCounter)
        let deltaFromCalculatedToClock = presentationTimeStamp - currentPresentationTimeStamp
        if abs(deltaFromCalculatedToClock.seconds) > deltaLimit {
            if deltaFromCalculatedToClock > .zero {
                logger.info("""
                buffered-audio: Adjust PTS back in time. Calculated is \
                \(presentationTimeStamp.seconds) \
                and clock is \(currentPresentationTimeStamp.seconds)
                """)
                outputCounter -= 1
            } else {
                logger.info("""
                buffered-audio: Adjust PTS forward in time. Calculated is \
                \(presentationTimeStamp.seconds) \
                and clock is \(currentPresentationTimeStamp.seconds)
                """)
                outputCounter += 1
            }
            presentationTimeStamp = makePresentationTimeStamp(outputCounter)
        }
        guard let sampleBuffer = getSampleBuffer(presentationTimeStamp.seconds)?
            .replacePresentationTimeStamp(presentationTimeStamp)
        else {
            return
        }
        delegate?.didOutputBufferedSampleBuffer(cameraId: cameraId, sampleBuffer: sampleBuffer)
    }
}
