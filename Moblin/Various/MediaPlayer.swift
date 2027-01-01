@preconcurrency import AVFoundation

protocol MediaPlayerDelegate: AnyObject {
    func mediaPlayerFileLoaded(playerId: UUID, name: String)
    func mediaPlayerFileUnloaded(playerId: UUID)
    func mediaPlayerStateUpdate(playerId: UUID, name: String, playing: Bool, position: Double, time: String)
    func mediaPlayerVideoBuffer(playerId: UUID, sampleBuffer: CMSampleBuffer)
    func mediaPlayerAudioBuffer(playerId: UUID, sampleBuffer: CMSampleBuffer)
}

private let mediaPlayerQueue = DispatchQueue(label: "com.eerimoq.moblin.media-player")
let mediaPlayerLatency = 0.5

class MediaPlayer: @unchecked Sendable {
    private var asset: AVAsset?
    private var reader: AVAssetReader?
    private var videoTrackOutput: AVAssetReaderTrackOutput?
    private var audioTrackOutput: AVAssetReaderTrackOutput?
    private var audioFrames: MediaPlayerAudioFrames?
    private var settings: SettingsMediaPlayer
    private var mediaStorage: MediaPlayerStorage
    private var playing = false
    private var currentFileIndex = 0
    private var assetDuration = 0.0
    private var seeking = false
    private var startTime: CMTime = .zero
    private var pausedPosition: CMTime = .zero
    private var latestVideoTime: CMTime = .zero
    private var latestVideoEnd: CMTime = .zero
    private var outputTimer = SimpleTimer(queue: mediaPlayerQueue)
    private var active = false
    private var filename = ""
    private var colorRange: SettingsStreamColorRange
    var delegate: (any MediaPlayerDelegate)?

    init(
        settings: SettingsMediaPlayer,
        mediaStorage: MediaPlayerStorage,
        colorRange: SettingsStreamColorRange
    ) {
        self.settings = settings.clone()
        self.mediaStorage = mediaStorage
        self.colorRange = colorRange
        mediaPlayerQueue.async {
            self.loadCurrentFile()
        }
    }

    deinit {
        stopOutputTimer()
    }

    func activate() {
        mediaPlayerQueue.async {
            self.activateInternal()
        }
    }

    func deactivate() {
        mediaPlayerQueue.async {
            self.active = false
        }
    }

    func unload() {
        mediaPlayerQueue.async {
            self.stopOutputTimer()
            if let reader = self.reader {
                reader.cancelReading()
                self.delegate?.mediaPlayerFileUnloaded(playerId: self.settings.id)
            }
            self.delegate = nil
            self.reader = nil
            self.asset = nil
            self.videoTrackOutput = nil
            self.audioTrackOutput = nil
        }
    }

    func setPixelFormatType(_ colorRange: SettingsStreamColorRange) {
        mediaPlayerQueue.async {
            self.colorRange = colorRange
        }
    }

    func updateSettings(settings: SettingsMediaPlayer) {
        let settings = settings.clone()
        mediaPlayerQueue.async {
            self.updateSettingsInternal(settings: settings)
        }
    }

    func play() {
        mediaPlayerQueue.async {
            guard !self.playing else {
                return
            }
            self.playing = true
            self.startTime = outputPresentationTimeStamp() - self.pausedPosition
        }
    }

    func pause() {
        mediaPlayerQueue.async {
            guard self.playing else {
                return
            }
            self.pausedPosition = max(outputPresentationTimeStamp() - self.startTime, .zero)
            self.playing = false
        }
    }

    func next() {
        mediaPlayerQueue.async {
            self.nextInternal()
        }
    }

    func previous() {
        mediaPlayerQueue.async {
            self.previousInternal()
        }
    }

    func seek(position: Double) {
        mediaPlayerQueue.async {
            self.seekInternal(position: position)
        }
    }

    func setSeeking(on: Bool) {
        mediaPlayerQueue.async {
            self.seeking = on
        }
    }

    private func updateSettingsInternal(settings: SettingsMediaPlayer) {
        self.settings = settings
    }

    private func activateInternal() {
        active = true
        reportState()
    }

    private func reportState() {
        guard active else {
            return
        }
        let time = latestVideoTime.seconds
        delegate?.mediaPlayerStateUpdate(
            playerId: settings.id,
            name: filename,
            playing: playing,
            position: 100 * time / assetDuration,
            time: formatTime(time)
        )
    }

    private func nextInternal() {
        currentFileIndex += 1
        if currentFileIndex >= settings.playlist.count {
            currentFileIndex = 0
        }
        loadCurrentFile()
    }

    private func previousInternal() {
        currentFileIndex -= 1
        if currentFileIndex == -1 {
            currentFileIndex = settings.playlist.count - 1
        }
        loadCurrentFile()
    }

    private func seekInternal(position: Double) {
        guard let currentFile = getCurrentFile() else {
            return
        }
        delegate?.mediaPlayerStateUpdate(playerId: settings.id,
                                         name: currentFile.name,
                                         playing: playing,
                                         position: position,
                                         time: formatTime(Double(position) / 100 * assetDuration))
    }

    private func loadCurrentFile() {
        stopOutputTimer()
        pausedPosition = .zero
        latestVideoTime = .zero
        audioFrames = nil
        latestVideoEnd = .zero
        if reader != nil {
            delegate?.mediaPlayerFileUnloaded(playerId: settings.id)
            reportState()
            reader = nil
        }
        videoTrackOutput = nil
        audioTrackOutput = nil
        asset = nil
        guard let currentFile = getCurrentFile() else {
            return
        }
        filename = currentFile.name
        let url = mediaStorage.makePath(id: currentFile.id)
        asset = AVAsset(url: url)
        guard let asset else {
            logger.info("media-player: No asset \(url)")
            return
        }
        do {
            reader = try AVAssetReader(asset: asset)
        } catch {
            logger.info("media-player: Failed to create reader with error: \(error)")
        }
        assetDuration = max(asset.duration(), 1)
        asset.loadTracks(withMediaType: .video) { tracks, error in
            mediaPlayerQueue.async {
                self.loadVideoTrackCompletion(tracks: tracks, error: error)
            }
        }
    }

    private func loadVideoTrackCompletion(tracks: [AVAssetTrack]?, error: (any Error)?) {
        guard error == nil, let videoTrack = tracks?.first, let asset, let reader else {
            return
        }
        let videoOutputSettings: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey: colorRange.pixelFormatType(),
            kCVPixelBufferIOSurfacePropertiesKey: NSDictionary(),
            kCVPixelBufferMetalCompatibilityKey: true,
        ] as [String: Any]
        videoTrackOutput = AVAssetReaderTrackOutput(
            track: videoTrack,
            outputSettings: videoOutputSettings
        )
        reader.add(videoTrackOutput!)
        asset.loadTracks(withMediaType: .audio) { tracks, error in
            mediaPlayerQueue.async {
                self.loadAudioTrackCompletion(tracks: tracks, error: error)
            }
        }
    }

    private func loadAudioTrackCompletion(tracks: [AVAssetTrack]?, error: (any Error)?) {
        guard let audioTrack = tracks?.first else {
            logger.info("media-player: No audio in file.")
            startReading()
            return
        }
        guard error == nil, let reader else {
            logger.info("media-player: Some error 2")
            return
        }
        let audioOutputSettings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: 48000.0,
            AVLinearPCMBitDepthKey: 32,
            AVLinearPCMIsFloatKey: true,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsNonInterleaved: false,
        ] as [String: Any]
        audioTrackOutput = AVAssetReaderTrackOutput(
            track: audioTrack,
            outputSettings: audioOutputSettings
        )
        reader.add(audioTrackOutput!)
        startReading()
    }

    private func startReading() {
        guard let reader, reader.startReading() == true else {
            logger.info("media-player: Start reading failed")
            return
        }
        guard let currentFile = getCurrentFile() else {
            return
        }
        delegate?.mediaPlayerFileLoaded(playerId: settings.id, name: currentFile.name)
        reportState()
        pausedPosition = .zero
        startTime = outputPresentationTimeStamp()
        _ = outputVideoBuffer()
        reportState()
        startOutputTimer()
    }

    private func outputVideoBuffer() -> CMTime? {
        guard let sampleBuffer = videoTrackOutput?.copyNextSampleBuffer() else {
            return nil
        }
        latestVideoTime = sampleBuffer.presentationTimeStamp
        let duration = sampleBuffer.duration
        latestVideoEnd = duration.isNumeric ? latestVideoTime + duration : latestVideoTime
        let presentationTimeStamp = startTime + latestVideoTime
        guard let sampleBuffer = sampleBuffer.replacePresentationTimeStamp(presentationTimeStamp) else {
            return nil
        }
        delegate?.mediaPlayerVideoBuffer(playerId: settings.id, sampleBuffer: sampleBuffer)
        return presentationTimeStamp
    }

    private func outputAudioBuffer() -> CMTime? {
        guard let sampleBuffer = audioTrackOutput?.copyNextSampleBuffer() else {
            return nil
        }
        if audioFrames == nil {
            audioFrames = MediaPlayerAudioFrames(sampleBuffer: sampleBuffer)
            if let silence = audioFrames?.silence(at: currentPresentationTimeStamp()) {
                delegate?.mediaPlayerAudioBuffer(playerId: settings.id, sampleBuffer: silence)
            }
        }
        guard let audioFrames else {
            return nil
        }
        audioFrames.append(sampleBuffer) { buffer, position in
            outputAudioFrame(buffer, at: position)
        }
        return audioFrames.end.isValid ? startTime + audioFrames.end : startTime
    }

    private func outputAudioFrame(_ buffer: AVAudioPCMBuffer, at position: CMTime) {
        guard let sampleBuffer = buffer.makeSampleBuffer(startTime + position) else {
            return
        }
        delegate?.mediaPlayerAudioBuffer(playerId: settings.id, sampleBuffer: sampleBuffer)
    }

    private func startOutputTimer() {
        outputTimer.startPeriodic(interval: 0.3, initial: 0) { [weak self] in
            self?.handleOutputTimer()
        }
    }

    private func stopOutputTimer() {
        outputTimer.stop()
    }

    private func handleOutputTimer() {
        guard playing else {
            return
        }
        let now = outputPresentationTimeStamp()
        while videoTrackOutput != nil, startTime + latestVideoTime < now {
            if outputVideoBuffer() != nil {
                continue
            }
            if audioTrackOutput == nil, audioFrames == nil {
                nextInternal()
                return
            }
            videoTrackOutput = nil
        }
        while audioTrackOutput != nil {
            if let time = outputAudioBuffer() {
                if time >= now {
                    break
                }
            } else {
                audioFrames?.finish { buffer, position in
                    outputAudioFrame(buffer, at: position)
                }
                audioTrackOutput = nil
            }
        }
        if videoTrackOutput == nil, audioTrackOutput == nil,
           currentPresentationTimeStamp() >= startTime + max(latestVideoEnd, audioFrames?.end ?? .zero)
        {
            nextInternal()
        }
        reportState()
    }

    private func formatTime(_ time: Double) -> String {
        let time = Int(time.rounded())
        let seconds = String(format: "%02d", time % 60)
        let minutes = time / 60
        return "\(minutes):\(seconds)"
    }

    private func getCurrentFile() -> SettingsMediaPlayerFile? {
        guard currentFileIndex >= 0, currentFileIndex < settings.playlist.count else {
            logger.info("media-player: File index out of range")
            return nil
        }
        return settings.playlist[currentFileIndex]
    }
}

private func outputPresentationTimeStamp() -> CMTime {
    currentPresentationTimeStamp() + CMTime(seconds: mediaPlayerLatency)
}

final class MediaPlayerAudioFrames {
    private static let blockSize = 1024

    private let buffer: AVAudioPCMBuffer
    private let sampleRate: CMTimeScale
    private let channels: Int
    private var nextSample: CMTimeValue?
    private var pendingSamples = 0

    var end: CMTime {
        nextSample.map { CMTime(value: $0, timescale: sampleRate) } ?? .invalid
    }

    init?(sampleBuffer: CMSampleBuffer) {
        guard let description = sampleBuffer.formatDescription else {
            return nil
        }
        let format = AVAudioFormat(cmAudioFormatDescription: description)
        guard format.commonFormat == .pcmFormatFloat32, format.isInterleaved,
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: UInt32(Self.blockSize))
        else {
            return nil
        }
        self.buffer = buffer
        sampleRate = CMTimeScale(format.sampleRate)
        channels = Int(format.channelCount)
        buffer.frameLength = UInt32(Self.blockSize)
    }

    func append(_ sampleBuffer: CMSampleBuffer, output: (AVAudioPCMBuffer, CMTime) -> Void) {
        let time = sampleBuffer.presentationTimeStamp
        let sampleCount = sampleBuffer.numSamples
        guard time.isNumeric, sampleCount > 0 else {
            return
        }
        let start = time.convertScale(sampleRate, method: .roundHalfAwayFromZero).value
        let byteCount = sampleCount * channels * MemoryLayout<Float>.size
        try? sampleBuffer.withAudioBufferList { buffers, _ in
            guard buffers.count == 1, Int(buffers[0].mNumberChannels) == channels,
                  let data = buffers[0].mData,
                  Int(buffers[0].mDataByteSize) >= byteCount
            else {
                return
            }
            let gap = start - (nextSample ?? start)
            if gap >= Self.blockSize {
                finish(output: output)
                nextSample = start
            } else if gap > 0 {
                appendSamples(nil, count: Int(gap), output: output)
            } else if nextSample == nil {
                nextSample = start
            }
            let skip = Int(min(max(0, -gap), CMTimeValue(sampleCount)))
            let samples = data.assumingMemoryBound(to: Float.self).advanced(by: skip * channels)
            appendSamples(samples, count: sampleCount - skip, output: output)
        }
    }

    func finish(output: (AVAudioPCMBuffer, CMTime) -> Void) {
        if pendingSamples > 0 {
            appendSamples(nil, count: Self.blockSize - pendingSamples, output: output)
        }
    }

    func silence(at time: CMTime) -> CMSampleBuffer? {
        guard let silence = AVAudioPCMBuffer(pcmFormat: buffer.format, frameCapacity: UInt32(Self.blockSize)),
              let samples = silence.floatChannelData?[0]
        else {
            return nil
        }
        silence.frameLength = UInt32(Self.blockSize)
        memset(samples, 0, Self.blockSize * channels * MemoryLayout<Float>.size)
        return silence.makeSampleBuffer(time)
    }

    private func appendSamples(
        _ samples: UnsafePointer<Float>?,
        count: Int,
        output: (AVAudioPCMBuffer, CMTime) -> Void
    ) {
        guard let destination = buffer.floatChannelData?[0], var position = nextSample else {
            return
        }
        var inputOffset = 0
        while inputOffset < count {
            let length = min(count - inputOffset, Self.blockSize - pendingSamples)
            let target = destination.advanced(by: pendingSamples * channels)
            let bytes = length * channels * MemoryLayout<Float>.size
            if let samples {
                memcpy(target, samples.advanced(by: inputOffset * channels), bytes)
            } else {
                memset(target, 0, bytes)
            }
            inputOffset += length
            pendingSamples += length
            position += CMTimeValue(length)
            if pendingSamples == Self.blockSize {
                output(buffer, CMTime(value: position - CMTimeValue(Self.blockSize), timescale: sampleRate))
                pendingSamples = 0
            }
        }
        nextSample = position
    }
}
