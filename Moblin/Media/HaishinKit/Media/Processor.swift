import AVFoundation
import SwiftUI

protocol ProcessorDelegate: AnyObject {
    func streamAudioLevel(audioLevel: Float, numberOfAudioChannels: Int, sampleRate: Double)
    func streamLowFpsImage(lowFpsImage: Data?, frameNumber: UInt64)
    func streamVideoAttachCameraError()
    func streamVideoCaptureSessionError(_ message: String)
    func streamVideoBufferedVideoReady(cameraId: UUID)
    func streamVideoBufferedVideoRemoved(cameraId: UUID)
    func streamVideoBufferedVideoSize(cameraId: UUID, size: CGSize)
    func streamVideoFps(fps: Int)
    func streamVideoEncoderResolution(resolution: CGSize)
    func streamRecorderInitSegment(data: Data)
    func streamRecorderDataSegment(segment: RecorderDataSegment)
    func streamRecorderFinished()
    func streamAudio(sampleBuffer: CMSampleBuffer)
    func streamNoTorch()
    func streamPhotoTaken()
    @MainActor func streamSetZoomX(x: Float)
    @MainActor func streamSetExposureBias(bias: Float)
    func streamSelectedFps(auto: Bool)
}

let processorControlQueue = DispatchQueue(label: "com.haishinkit.HaishinKit.Processor.Control")
let processorPipelineQueue = DispatchQueue(
    label: "com.haishinkit.HaishinKit.Processor.Pipeline",
    qos: .userInteractive
)

private class Stream {
    weak var delegate: (any AudioEncoderDelegate & VideoEncoderDelegate)?

    init(delegate: (any AudioEncoderDelegate & VideoEncoderDelegate)? = nil) {
        self.delegate = delegate
    }
}

final class Processor: @unchecked Sendable {
    let audio = AudioUnit()
    private var audioMixerSettings: AudioMixerSettings?
    let video: VideoUnit
    let recorder = Recorder()
    private var streams: [Stream] = []
    private var driftTrackers: [UUID: DriftTracker] = [:]
    private var macScreenCaptures: [UUID: any MacScreenCapturing] = [:]
    private var sceneMacScreenCaptureTargets: [MacScreenCaptureTarget] = []
    private var micMacScreenCaptureTargets: [MacScreenCaptureTarget] = []
    let delegate: any ProcessorDelegate

    init(delegate: any ProcessorDelegate, colorRange: SettingsStreamColorRange) {
        self.delegate = delegate
        video = VideoUnit(colorRange: colorRange)
        audio.processor = self
        video.processor = self
        recorder.delegate = self
    }

    deinit {
        for capture in macScreenCaptures.values {
            capture.stop()
        }
    }

    func setTorch(value: Bool) {
        processorControlQueue.async {
            self.video.setTorch(value: value)
        }
    }

    func setTorchLevel(value: Float) {
        processorControlQueue.async {
            self.video.setTorchLevel(value: value)
        }
    }

    func setFps(value: Float64, preferAutoFps: Bool) {
        processorControlQueue.async {
            self.video.setFps(fps: value, preferAutoFps: preferAutoFps)
        }
    }

    func getFps() -> Double {
        video.getFps()
    }

    func setColorSpace(colorSpace: AVCaptureColorSpace, onComplete: @escaping @MainActor () -> Void) {
        processorControlQueue.async {
            self.video.setColorSpace(colorSpace: colorSpace)
            DispatchQueue.main.async {
                onComplete()
            }
        }
    }

    func setVideoSize(capture: CGSize, canvas: CGSize) {
        processorControlQueue.async {
            self.video.setSize(capture: capture, canvas: canvas)
        }
    }

    func setVideoOrientation(value: AVCaptureVideoOrientation) {
        processorControlQueue.async {
            self.video.setVideoOrientation(value: value)
        }
    }

    func setGraphicsImplementation(value: SettingsGraphicsImplementation) {
        processorControlQueue.async {
            self.video.setGraphicsImplementation(value: value)
        }
    }

    func setHasAudio(value: Bool) {
        audio.setMuted(muted: !value)
    }

    func setAudioGain(gain: Float) {
        audio.setGain(gain: gain)
    }

    func setAudioDelay(delay: Double) {
        audio.setDelay(delay: delay)
    }

    func setAudioMixer(settings: AudioMixerSettings?) {
        guard settings != audioMixerSettings else {
            return
        }
        audioMixerSettings = settings
        audio.setAudioMixer(settings: settings)
    }

    func takeAudioMixerStatus(onCompleted: @escaping @Sendable (AudioMixerStatus) -> Void) {
        audio.takeAudioMixerStatus(onCompleted: onCompleted)
    }

    func setMacScreenCaptureMics(targets: [MacScreenCaptureTarget]) {
        processorControlQueue.async {
            self.micMacScreenCaptureTargets = targets
            self.updateMacScreenCaptures()
        }
    }

    func setAudioEncoderSettings(settings: AudioEncoderSettings) {
        audio.encoder.setSettings(settings: settings)
    }

    func setVideoEncoderSettings(settings: VideoEncoderSettings) {
        video.encoder.settings.mutate { $0 = settings }
    }

    func attachCamera(
        params: VideoUnitAttachParams,
        onError: (@MainActor (_ error: any Error) -> Void)? = nil,
        onSuccess: (@MainActor () -> Void)? = nil
    ) {
        processorControlQueue.async {
            do {
                try self.attachCameraInternal(params: params)
                DispatchQueue.main.async {
                    onSuccess?()
                }
            } catch {
                DispatchQueue.main.async {
                    onError?(error)
                }
            }
        }
    }

    func attachAudio(params: AudioUnitAttachParams,
                     onError: (@MainActor (_ error: any Error) -> Void)? = nil)
    {
        processorControlQueue.async {
            do {
                try self.attachAudioInternal(params: params)
            } catch {
                DispatchQueue.main.async {
                    onError?(error)
                }
            }
        }
    }

    func setCameraControls(enabled: Bool) {
        processorControlQueue.async {
            self.video.setCameraControl(enabled: enabled)
        }
    }

    func addBufferedVideo(cameraId: UUID, name: String, latency: Double) {
        video.addBufferedVideo(cameraId: cameraId, name: name, latency: latency)
    }

    func removeBufferedVideo(cameraId: UUID) {
        video.removeBufferedVideo(cameraId: cameraId)
    }

    func appendBufferedVideoSampleBuffer(cameraId: UUID, _ sampleBuffer: CMSampleBuffer) {
        video.appendBufferedVideoSampleBuffer(cameraId: cameraId, sampleBuffer)
    }

    func addBufferedAudio(cameraId: UUID, name: String, latency: Double) {
        audio.addBufferedAudio(cameraId: cameraId, name: name, latency: latency)
    }

    func removeBufferedAudio(cameraId: UUID) {
        audio.removeBufferedAudio(cameraId: cameraId)
    }

    func appendBufferedAudioSampleBuffer(cameraId: UUID, _ sampleBuffer: CMSampleBuffer) {
        audio.appendBufferedAudioSampleBuffer(cameraId: cameraId, sampleBuffer)
    }

    func registerVideoEffect(_ effect: VideoEffect) {
        video.registerEffect(effect)
    }

    func registerVideoEffectBack(_ effect: VideoEffect) {
        video.registerEffectBack(effect)
    }

    func unregisterVideoEffect(_ effect: VideoEffect) {
        video.unregisterEffect(effect)
    }

    func unregisterAllVideoEffects() {
        video.unregisterAllEffects()
    }

    func setPendingAfterAttachEffects(effects: [VideoEffect], rotation: Double, mirror: Bool) {
        video.setPendingAfterAttachEffects(effects: effects, rotation: rotation, mirror: mirror)
    }

    func usePendingAfterAttachEffects() {
        video.usePendingAfterAttachEffects()
    }

    func setScreenPreview(enabled: Bool) {
        video.setScreenPreview(enabled: enabled)
    }

    func setShowCameraPreview(_ show: Bool) {
        video.setShowCameraPreview(show)
    }

    func setVideoPreviewEnabled(enabled: Bool) {
        video.setVideoPreviewEnabled(enabled: enabled)
    }

    func setVideoPreview(cameraId: UUID, drawable: PreviewView) {
        video.setVideoPreview(cameraId: cameraId, drawable: drawable)
    }

    func removeAllVideoPreviews() {
        video.removeAllVideoPreviews()
    }

    func setLowFpsImage(fps: Float) {
        video.setLowFpsImage(fps: fps)
    }

    func setSceneSwitchTransition(sceneSwitchTransition: SceneSwitchTransition) {
        video.setSceneSwitchTransition(sceneSwitchTransition: sceneSwitchTransition)
    }

    func takeSnapshot(age: Float, onComplete: @escaping @MainActor (UIImage, CIImage, CIImage) -> Void) {
        video.takeSnapshot(age: age, onComplete: onComplete)
    }

    func takePhoto(flash: Bool) {
        video.takePhoto(flash: flash)
    }

    func takeVideoSourceSnapshot(videoSourceId: UUID, onComplete: @escaping @MainActor (UIImage?) -> Void) {
        video.takeVideoSourceSnapshot(videoSourceId: videoSourceId, onComplete: onComplete)
    }

    func setCleanRecordings(enabled: Bool) {
        video.setCleanRecordings(enabled: enabled)
    }

    func setCleanSnapshots(enabled: Bool) {
        video.setCleanSnapshots(enabled: enabled)
    }

    func setCleanExternalDisplay(enabled: Bool) {
        video.setCleanExternalDisplay(enabled: enabled)
    }

    func setAudioChannelsMap(map: [Int: Int]) {
        recorder.setAudioChannelsMap(map: map)
    }

    func setSpeechToText(enabled: Bool) {
        audio.setSpeechToText(enabled: enabled)
    }

    func setTalkback(cameraId: UUID?) {
        audio.setTalkback(cameraId: cameraId)
    }

    func startRecording(url: URL?, replay: Bool, audioSettings: [String: Any], videoSettings: [String: Any]) {
        recorder.startRunning(
            url: url,
            replay: replay,
            audioOutputSettings: audioSettings,
            videoOutputSettings: videoSettings
        )
    }

    func stopRecording() {
        recorder.stopRunning()
    }

    func setUrl(url: URL?) {
        recorder.setUrl(url: url)
    }

    func setReplayBuffering(enabled: Bool) {
        recorder.setReplayBuffering(enabled: enabled)
    }

    func stop() {
        processorControlQueue.async {
            self.stopRunning()
        }
    }

    func startEncoding(_ delegate: any AudioEncoderDelegate & VideoEncoderDelegate) {
        streams.append(Stream(delegate: delegate))
        logger.info("processor: Starting encoding")
        video.startEncoding(self)
        audio.startEncoding(self)
    }

    func stopEncoding(_ delegate: any AudioEncoderDelegate & VideoEncoderDelegate) {
        streams.removeAll(where: { $0.delegate === delegate })
        if streams.isEmpty {
            logger.info("processor: Stopping encoding")
            video.stopEncoding()
            audio.stopEncoding()
        }
    }

    func startPreviewEncoding(_ delegate: any AudioEncoderDelegate & VideoEncoderDelegate,
                              _ videoSettings: VideoEncoderSettings,
                              _ audioSettings: AudioEncoderSettings)
    {
        video.startPreviewEncoding(delegate, settings: videoSettings)
        audio.startPreviewEncoding(delegate, settings: audioSettings)
    }

    func stopPreviewEncoding() {
        video.stopPreviewEncoding()
        audio.stopPreviewEncoding()
    }

    func startRunning() {
        video.startRunning()
        audio.startRunning()
    }

    func stopRunning() {
        video.stopRunning()
        audio.stopRunning()
    }

    func setDrawable(drawable: PreviewView?) {
        video.drawable = drawable
    }

    func setExternalDisplayDrawable(drawable: PreviewView?) {
        video.externalDisplayDrawable = drawable
    }

    func getAudioEncoder() -> AudioEncoder {
        audio.encoder
    }

    func getVideoEncoder() -> VideoEncoder {
        video.encoder
    }

    func driftTracker(cameraId: UUID, name: String) -> DriftTracker {
        if let driftTracker = driftTrackers[cameraId] {
            return driftTracker
        }
        let driftTracker = DriftTracker(name: name)
        driftTrackers[cameraId] = driftTracker
        return driftTracker
    }

    func removeDriftTracker(cameraId: UUID) {
        driftTrackers.removeValue(forKey: cameraId)
    }

    private func attachCameraInternal(params: VideoUnitAttachParams) throws {
        sceneMacScreenCaptureTargets = params.macScreenCaptures
        updateMacScreenCaptures()
        try video.attach(params: params)
    }

    private func updateMacScreenCaptures() {
        #if targetEnvironment(macCatalyst)
        if #available(macCatalyst 18.2, *) {
            var targets = sceneMacScreenCaptureTargets
            for target in micMacScreenCaptureTargets where !targets.contains(where: { $0.id == target.id }) {
                targets.append(target)
            }
            for (id, capture) in macScreenCaptures where !targets.contains(capture.target) {
                capture.stop()
                video.removeBufferedVideo(cameraId: id)
                audio.removeBufferedAudio(cameraId: id)
                macScreenCaptures.removeValue(forKey: id)
            }
            for target in targets where macScreenCaptures[target.id] == nil {
                let capture = MacScreenCapture(target: target, fps: video.getFps(), delegate: self)
                macScreenCaptures[target.id] = capture
                capture.start()
            }
        }
        #endif
    }

    private func attachAudioInternal(params: AudioUnitAttachParams) throws {
        try audio.attach(params: params)
    }
}

extension Processor: AudioEncoderDelegate {
    func audioEncoderOutputFormat(_ format: AVAudioFormat) {
        for stream in streams {
            stream.delegate?.audioEncoderOutputFormat(format)
        }
    }

    func audioEncoderOutputBuffer(_ buffer: AVAudioCompressedBuffer, _ presentationTimeStamp: CMTime) {
        for stream in streams {
            stream.delegate?.audioEncoderOutputBuffer(buffer, presentationTimeStamp)
        }
    }
}

extension Processor: VideoEncoderDelegate {
    func videoEncoderOutputFormat(_ encoder: VideoEncoder, _ formatDescription: CMFormatDescription) {
        for stream in streams {
            stream.delegate?.videoEncoderOutputFormat(encoder, formatDescription)
        }
    }

    func videoEncoderOutputSampleBuffer(_ encoder: VideoEncoder,
                                        _ sampleBuffer: CMSampleBuffer,
                                        _ decodeTimeStampOffset: CMTime)
    {
        for stream in streams {
            stream.delegate?.videoEncoderOutputSampleBuffer(encoder, sampleBuffer, decodeTimeStampOffset)
        }
    }
}

extension Processor: RecorderDelegate {
    func recorderInitSegment(data: Data) {
        delegate.streamRecorderInitSegment(data: data)
    }

    func recorderDataSegment(segment: RecorderDataSegment) {
        delegate.streamRecorderDataSegment(segment: segment)
    }

    func recorderFinished() {
        delegate.streamRecorderFinished()
    }
}

#if targetEnvironment(macCatalyst)
@available(macCatalyst 18.2, *)
extension Processor: MacScreenCaptureDelegate {
    func macScreenCaptureDidStart(cameraId: UUID, name: String, latency: Double) {
        video.addBufferedVideoInternal(cameraId: cameraId, name: name, latency: latency)
        audio.addBufferedAudioInternal(cameraId: cameraId, name: name, latency: latency)
    }

    func macScreenCaptureDidStop(cameraId: UUID) {
        video.removeBufferedVideoInternal(cameraId: cameraId)
        audio.removeBufferedAudioInternal(cameraId: cameraId)
    }

    func macScreenCaptureDidOutputSampleBuffer(cameraId: UUID, _ sampleBuffer: CMSampleBuffer) {
        video.appendBufferedVideoSampleBufferInternal(cameraId: cameraId, sampleBuffer)
    }

    func macScreenCaptureDidOutputAudioSampleBuffer(cameraId: UUID, _ sampleBuffer: CMSampleBuffer) {
        audio.appendBufferedAudioSampleBufferInternal(cameraId: cameraId, sampleBuffer)
    }
}
#endif
