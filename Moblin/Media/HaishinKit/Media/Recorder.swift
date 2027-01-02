import AVFoundation
import CoreAudio

struct RecorderDataSegment {
    let data: Data
    let startTime: Double
    let duration: Double
}

protocol RecorderDelegate: AnyObject {
    func recorderInitSegment(data: Data)
    func recorderDataSegment(segment: RecorderDataSegment)
    func recorderFinished()
    func recorderFailed()
}

private let maximumAudioPresentationTimeStampOffset = 0.01

private let queue = DispatchQueue(label: "com.eerimoq.recorder")
private let fileWriterQueue = DispatchQueue(label: "com.eerimoq.recorder-file-writer")

private enum RecorderError: Error {
    case appendFailed
}

private protocol WriterInput {
    func append(_ sampleBuffer: CMSampleBuffer) throws -> Bool
}

private final class LegacyWriterInput: WriterInput {
    private let input: AVAssetWriterInput

    init(_ writer: AVAssetWriter, _ input: AVAssetWriterInput) {
        self.input = input
        writer.add(input)
    }

    func append(_ sampleBuffer: CMSampleBuffer) throws -> Bool {
        guard input.isReadyForMoreMediaData else {
            return false
        }
        guard input.append(sampleBuffer) else {
            throw RecorderError.appendFailed
        }
        return true
    }
}

@available(iOS 26, *)
private final class ReceiverWriterInput: WriterInput {
    private let receiver: AVAssetWriterInput.SampleBufferReceiver

    init(_ writer: AVAssetWriter, _ input: AVAssetWriterInput) {
        receiver = writer.inputReceiver(for: input)
    }

    func append(_ sampleBuffer: CMSampleBuffer) throws -> Bool {
        try receiver.appendImmediately(CMReadySampleBuffer(unsafeBuffer: sampleBuffer))
    }
}

final class Recorder: NSObject, @unchecked Sendable {
    private var replay = false
    private var audioOutputSettings: [String: Any] = [:]
    private var videoOutputSettings: [String: Any] = [:]
    private var fileHandle: FileHandle?
    private var closeFileAfterNextSegment = false
    private var initSegment: Data?
    private var outputChannelsMap: [Int: Int] = [0: 0, 1: 1]
    private var writer: AVAssetWriter?
    private var audioWriterInput: (any WriterInput)?
    private var videoWriterInput: (any WriterInput)?
    private var audioConverter: AVAudioConverter?
    private var audioOutputFormat: AVAudioFormat?
    private var audioConverterInputDescription: AudioStreamBasicDescription?
    private var basePresentationTimeStamp: CMTime = .invalid
    private var nextAudioPresentationTimeStamp: CMTime = .invalid
    private var isRecording: Bool = false
    weak var delegate: (any RecorderDelegate)?

    func setAudioChannelsMap(map: [Int: Int]) {
        queue.async {
            self.outputChannelsMap = map
        }
    }

    func startRunning(
        url: URL?,
        replay: Bool,
        audioOutputSettings: [String: Any],
        videoOutputSettings: [String: Any]
    ) {
        nonisolated(unsafe)
        let audioOutputSettings = audioOutputSettings
        nonisolated(unsafe)
        let videoOutputSettings = videoOutputSettings
        queue.async {
            self.startRunningInternal(
                url: url,
                replay: replay,
                audioOutputSettings: audioOutputSettings,
                videoOutputSettings: videoOutputSettings
            )
        }
        processorPipelineQueue.async {
            self.isRecording = true
        }
    }

    func stopRunning() {
        queue.async {
            self.stopRunningInternal()
        }
        processorPipelineQueue.async {
            self.isRecording = false
        }
    }

    func setUrl(url: URL?) {
        fileWriterQueue.async {
            if let url {
                try? Data().write(to: url)
                self.fileHandle = FileHandle(forWritingAtPath: url.path)
                self.closeFileAfterNextSegment = false
                if let initSegment = self.initSegment {
                    self.writeToFile(initSegment)
                }
            } else {
                self.closeFileAfterNextSegment = true
            }
        }
    }

    func setReplayBuffering(enabled: Bool) {
        fileWriterQueue.async {
            self.replay = enabled
            if let initSegment = self.initSegment {
                self.delegate?.recorderInitSegment(data: initSegment)
            }
        }
    }

    func appendAudio(_ sampleBuffer: CMSampleBuffer, _ presentationTimeStamp: CMTime) {
        guard isRecording else {
            return
        }
        queue.async {
            self.appendAudioInternal(sampleBuffer, presentationTimeStamp)
        }
    }

    func appendVideo(_ sampleBuffer: CMSampleBuffer) {
        guard isRecording else {
            return
        }
        queue.async {
            self.appendVideoInternal(sampleBuffer)
        }
    }

    private func appendAudioInternal(_ sampleBuffer: CMSampleBuffer, _ presentationTimeStamp: CMTime) {
        guard let writer,
              let convertedSampleBuffer = convertAudio(sampleBuffer, presentationTimeStamp),
              let input = getAudioWriterInput(sampleBuffer: convertedSampleBuffer),
              let duration = makeAudioDuration(numberOfFrames: convertedSampleBuffer.numSamples),
              isReadyForStartWriting(writer: writer),
              basePresentationTimeStamp.isValid
        else {
            return
        }
        let presentationTimeStamp = presentationTimeStamp - basePresentationTimeStamp
        guard presentationTimeStamp >= .zero else {
            return
        }
        if !nextAudioPresentationTimeStamp.isValid {
            nextAudioPresentationTimeStamp = .zero
        }
        let offset = (presentationTimeStamp - nextAudioPresentationTimeStamp).seconds
        if offset < -maximumAudioPresentationTimeStampOffset {
            return
        }
        if offset > maximumAudioPresentationTimeStampOffset, offset < 10 {
            guard appendAudioSilence(writer, input, nextAudioPresentationTimeStamp, presentationTimeStamp)
            else {
                return
            }
            nextAudioPresentationTimeStamp = presentationTimeStamp
        }
        guard let sampleBuffer = convertedSampleBuffer.replacePresentationTimeStamp(presentationTimeStamp),
              appendAudioSampleBuffer(
                  writer,
                  input,
                  sampleBuffer
              )
        else {
            return
        }
        nextAudioPresentationTimeStamp = presentationTimeStamp + duration
    }

    private func makeAudioDuration(numberOfFrames: Int) -> CMTime? {
        guard let outputFormat = audioConverter?.outputFormat else {
            return nil
        }
        return CMTime(value: CMTimeValue(numberOfFrames), timescale: CMTimeScale(outputFormat.sampleRate))
    }

    private func appendAudioSilence(_ writer: AVAssetWriter,
                                    _ input: any WriterInput,
                                    _ from: CMTime,
                                    _ to: CMTime) -> Bool
    {
        guard let outputFormat = audioConverter?.outputFormat else {
            return false
        }
        let numberOfFrames = UInt32(((to - from).seconds * outputFormat.sampleRate).rounded())
        guard numberOfFrames > 0,
              let buffer = AVAudioPCMBuffer(pcmFormat: outputFormat, frameCapacity: numberOfFrames)
        else {
            return false
        }
        buffer.frameLength = numberOfFrames
        for audioBuffer in UnsafeMutableAudioBufferListPointer(buffer.mutableAudioBufferList) {
            guard let data = audioBuffer.mData else {
                continue
            }
            memset(data, 0, Int(audioBuffer.mDataByteSize))
        }
        guard let sampleBuffer = buffer.makeSampleBuffer(from) else {
            return false
        }
        logger.info("""
        recorder: audio: Inserting \(formatThreeDecimals((to - from).seconds)) seconds of silence at \
        \(formatThreeDecimals(from.seconds))
        """)
        return appendAudioSampleBuffer(writer, input, sampleBuffer)
    }

    private func appendAudioSampleBuffer(_ writer: AVAssetWriter,
                                         _ input: any WriterInput,
                                         _ sampleBuffer: CMSampleBuffer) -> Bool
    {
        do {
            return try input.append(sampleBuffer)
        } catch {
            logger.info("""
            recorder: audio: Append failed with \(writer.error?.localizedDescription ?? "") \
            (status: \(writer.status))
            """)
            stopRunningInternal()
            delegate?.recorderFailed()
            return false
        }
    }

    private func appendVideoInternal(_ sampleBuffer: CMSampleBuffer) {
        guard let writer,
              let input = getVideoWriterInput(sampleBuffer: sampleBuffer),
              isReadyForStartWriting(writer: writer)
        else {
            return
        }
        if !basePresentationTimeStamp.isValid {
            basePresentationTimeStamp = sampleBuffer.presentationTimeStamp
        }
        guard let sampleBuffer = sampleBuffer
            .replacePresentationTimeStamp(sampleBuffer.presentationTimeStamp - basePresentationTimeStamp)
        else {
            return
        }
        do {
            _ = try input.append(sampleBuffer)
        } catch {
            logger.info("""
            recorder: video: Append failed with \(writer.error?.localizedDescription ?? "") \
            (status: \(writer.status))
            """)
            stopRunningInternal()
            delegate?.recorderFailed()
        }
    }

    private func convertAudio(_ sampleBuffer: CMSampleBuffer,
                              _ presentationTimeStamp: CMTime) -> CMSampleBuffer?
    {
        if sampleBuffer.formatDescription?.audioStreamBasicDescription != audioConverterInputDescription {
            makeAudioConverter(sampleBuffer.formatDescription)
        }
        guard let audioConverter else {
            return nil
        }
        let ratio = audioConverter.outputFormat.sampleRate / audioConverter.inputFormat.sampleRate
        guard let outputBuffer = AVAudioPCMBuffer(
            pcmFormat: audioConverter.outputFormat,
            frameCapacity: AVAudioFrameCount((Double(sampleBuffer.numSamples) * ratio).rounded(.up))
        ) else {
            return nil
        }
        return try? sampleBuffer.withAudioBufferList { list, _ in
            guard let inputBuffer = AVAudioPCMBuffer(
                pcmFormat: audioConverter.inputFormat,
                bufferListNoCopy: list.unsafePointer
            ) else {
                logger.info("recorder: Failed to create input buffer")
                return nil
            }
            nonisolated(unsafe) var inputProvided = false
            var error: NSError?
            let status = audioConverter.convert(to: outputBuffer, error: &error) { _, inputStatus in
                if inputProvided {
                    inputStatus.pointee = .noDataNow
                    return nil
                }
                inputProvided = true
                inputStatus.pointee = .haveData
                return inputBuffer
            }
            if status == .error {
                logger.info("recorder: audio: Convert failed with \(error?.localizedDescription ?? "")")
                return nil
            }
            guard outputBuffer.frameLength > 0 else {
                return nil
            }
            return outputBuffer.makeSampleBuffer(presentationTimeStamp)
        }
    }

    private func createAudioWriterInput(sampleBuffer: CMSampleBuffer) -> (any WriterInput)? {
        let sourceFormatHint = sampleBuffer.formatDescription
        var outputSettings: [String: Any] = [:]
        if let sourceFormatHint, let inSourceFormat = sourceFormatHint.audioStreamBasicDescription {
            for (key, value) in audioOutputSettings {
                switch key {
                case AVSampleRateKey:
                    outputSettings[key] = isZero(value) ? inSourceFormat.mSampleRate : value
                case AVNumberOfChannelsKey:
                    outputSettings[key] = isZero(value) ? min(Int(inSourceFormat.mChannelsPerFrame), 2) :
                        value
                default:
                    outputSettings[key] = value
                }
            }
            if let bitrate = outputSettings[AVEncoderBitRateKey] as? Int,
               let outputFormat = AVAudioFormat(settings: outputSettings),
               let converter = AVAudioConverter(
                   from: AVAudioFormat(cmAudioFormatDescription: sourceFormatHint),
                   to: outputFormat
               )
            {
                converter.setBitrate(to: bitrate)
                outputSettings[AVEncoderBitRateKey] = converter.bitRate
            }
        }
        return makeWriterInput(.audio, outputSettings, sampleBuffer)
    }

    private func getAudioWriterInput(sampleBuffer: CMSampleBuffer) -> (any WriterInput)? {
        if audioWriterInput == nil {
            audioWriterInput = createAudioWriterInput(sampleBuffer: sampleBuffer)
        }
        return audioWriterInput
    }

    private func createVideoWriterInput(sampleBuffer: CMSampleBuffer) -> (any WriterInput)? {
        guard let pixelBuffer = sampleBuffer.imageBuffer else {
            return nil
        }
        var outputSettings: [String: Any] = [:]
        for (key, value) in videoOutputSettings {
            switch key {
            case AVVideoHeightKey:
                outputSettings[key] = isZero(value) ? pixelBuffer.height : value
            case AVVideoWidthKey:
                outputSettings[key] = isZero(value) ? pixelBuffer.width : value
            default:
                outputSettings[key] = value
            }
        }
        return makeWriterInput(.video, outputSettings, sampleBuffer)
    }

    private func getVideoWriterInput(sampleBuffer: CMSampleBuffer) -> (any WriterInput)? {
        if videoWriterInput == nil {
            videoWriterInput = createVideoWriterInput(sampleBuffer: sampleBuffer)
        }
        return videoWriterInput
    }

    private func makeWriterInput(_ mediaType: AVMediaType,
                                 _ outputSettings: [String: Any],
                                 _ sampleBuffer: CMSampleBuffer) -> (any WriterInput)?
    {
        guard let writer else {
            return nil
        }
        if let audioStreamBasicDescription = sampleBuffer.formatDescription?.audioStreamBasicDescription {
            logger.debug("""
            recorder: Make writer: Output: \(outputSettings), Input: \(audioStreamBasicDescription)
            """)
        }
        let input = AVAssetWriterInput(
            mediaType: mediaType,
            outputSettings: outputSettings,
            sourceFormatHint: sampleBuffer.formatDescription
        )
        input.expectsMediaDataInRealTime = true
        let writerInput: any WriterInput = if #available(iOS 26, *) {
            ReceiverWriterInput(writer, input)
        } else {
            LegacyWriterInput(writer, input)
        }
        if writer.inputs.count == 2 {
            writer.startWriting()
            writer.startSession(atSourceTime: .zero)
        }
        return writerInput
    }

    private func makeAudioConverter(_ formatDescription: CMFormatDescription?) {
        audioConverter = nil
        audioConverterInputDescription = formatDescription?.audioStreamBasicDescription
        guard var streamBasicDescription = audioConverterInputDescription else {
            return
        }
        logger.debug("recorder: Creating converter from \(streamBasicDescription)")
        guard let inputFormat = makeAudioFormat(&streamBasicDescription) else {
            return
        }
        if audioOutputFormat == nil {
            audioOutputFormat = AVAudioFormat(
                commonFormat: inputFormat.commonFormat,
                sampleRate: inputFormat.sampleRate,
                channels: min(inputFormat.channelCount, 2),
                interleaved: inputFormat.isInterleaved
            )
        }
        guard let audioOutputFormat else {
            return
        }
        logger.debug("recorder: Input: \(inputFormat), output: \(audioOutputFormat)")
        audioConverter = AVAudioConverter(from: inputFormat, to: audioOutputFormat)
        audioConverter?.channelMap = makeChannelMap(
            numberOfInputChannels: Int(inputFormat.channelCount),
            numberOfOutputChannels: Int(audioOutputFormat.channelCount),
            outputToInputChannelsMap: outputChannelsMap
        )
    }

    private func makeChannelLayout(_ numberOfChannels: UInt32) -> AVAudioChannelLayout? {
        guard numberOfChannels > 2 else {
            return nil
        }
        return AVAudioChannelLayout(layoutTag: kAudioChannelLayoutTag_DiscreteInOrder | numberOfChannels)
    }

    private func makeAudioFormat(_ basicDescription: inout AudioStreamBasicDescription) -> AVAudioFormat? {
        if basicDescription.mFormatID == kAudioFormatLinearPCM,
           kLinearPCMFormatFlagIsBigEndian ==
           (basicDescription.mFormatFlags & kLinearPCMFormatFlagIsBigEndian)
        {
            // ReplayKit audioApp.
            guard basicDescription.mBitsPerChannel == 16 else {
                return nil
            }
            if let layout = makeChannelLayout(basicDescription.mChannelsPerFrame) {
                return AVAudioFormat(
                    commonFormat: .pcmFormatInt16,
                    sampleRate: basicDescription.mSampleRate,
                    interleaved: true,
                    channelLayout: layout
                )
            }
            return AVAudioFormat(
                commonFormat: .pcmFormatInt16,
                sampleRate: basicDescription.mSampleRate,
                channels: basicDescription.mChannelsPerFrame,
                interleaved: true
            )
        }
        if let layout = makeChannelLayout(basicDescription.mChannelsPerFrame) {
            return AVAudioFormat(streamDescription: &basicDescription, channelLayout: layout)
        }
        return AVAudioFormat(streamDescription: &basicDescription)
    }

    private func startRunningInternal(
        url: URL?,
        replay: Bool,
        audioOutputSettings: [String: Any],
        videoOutputSettings: [String: Any]
    ) {
        fileWriterQueue.async {
            self.replay = replay
        }
        self.audioOutputSettings = audioOutputSettings
        self.videoOutputSettings = videoOutputSettings
        guard writer == nil else {
            logger.info("recorder: Will not start recording as it is already running or missing URL")
            return
        }
        reset()
        writer = AVAssetWriter(contentType: .mpeg4Movie)
        writer?.shouldOptimizeForNetworkUse = true
        writer?.outputFileTypeProfile = .mpeg4AppleHLS
        writer?.preferredOutputSegmentInterval = CMTime(seconds: 2)
        writer?.delegate = self
        writer?.initialSegmentStartTime = .zero
        setUrl(url: url)
    }

    private func stopRunningInternal() {
        guard let writer else {
            logger.info("recorder: Will not stop recording as it is not running")
            return
        }
        guard writer.status == .writing else {
            logger.info("recorder: Failed to finish writing \(writer.error?.localizedDescription ?? "")")
            reset()
            return
        }
        // mediaplaybackd iOS process leaks threads and uses a lot of CPU when calling
        // finishWriting when audio and video has not been appended.
        if hasAudioAndVideoBeenAppended() {
            let finished = DispatchSemaphore(value: 0)
            writer.finishWriting {
                self.delegate?.recorderFinished()
                finished.signal()
            }
            finished.wait()
        } else {
            writer.cancelWriting()
        }
        reset()
    }

    private func hasAudioAndVideoBeenAppended() -> Bool {
        nextAudioPresentationTimeStamp.seconds > 0
    }

    private func reset() {
        writer = nil
        audioWriterInput = nil
        videoWriterInput = nil
        audioConverter = nil
        audioOutputFormat = nil
        audioConverterInputDescription = nil
        basePresentationTimeStamp = .invalid
        nextAudioPresentationTimeStamp = .invalid
        fileWriterQueue.async {
            self.fileHandle = nil
            self.closeFileAfterNextSegment = false
            self.initSegment = nil
        }
    }

    private func isReadyForStartWriting(writer: AVAssetWriter) -> Bool {
        writer.inputs.count == 2
    }

    private func writeToFile(_ data: Data) {
        do {
            try fileHandle?.write(contentsOf: data)
        } catch {
            logger.info("recorder: File write failed with \(error.localizedDescription)")
            fileHandle = nil
            queue.async {
                self.stopRunningInternal()
                self.delegate?.recorderFailed()
            }
        }
    }
}

extension Recorder: AVAssetWriterDelegate {
    func assetWriter(_: AVAssetWriter,
                     didOutputSegmentData segmentData: Data,
                     segmentType: AVAssetSegmentType,
                     segmentReport: AVAssetSegmentReport?)
    {
        fileWriterQueue.async {
            self.writeToFile(segmentData)
            if segmentType == .initialization {
                self.initSegment = segmentData
            }
            if self.closeFileAfterNextSegment, segmentType == .separable {
                self.fileHandle = nil
                self.closeFileAfterNextSegment = false
            }
            if self.replay {
                switch segmentType {
                case .initialization:
                    self.delegate?.recorderInitSegment(data: segmentData)
                case .separable:
                    if let report = segmentReport?.trackReports.first {
                        self.delegate?.recorderDataSegment(segment: RecorderDataSegment(
                            data: segmentData,
                            startTime: report.earliestPresentationTimeStamp.seconds,
                            duration: report.duration.seconds
                        ))
                    }
                default:
                    break
                }
            }
        }
    }
}
