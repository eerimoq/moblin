import AVFoundation
import Foundation

@MainActor
class RecordingProvider: ObservableObject {
    @Published var length = noValue
}

struct RecorderRestartBackoff {
    private var delay = 1.0
    private var restartTime: ContinuousClock.Instant?

    mutating func nextDelay(now: ContinuousClock.Instant) -> Double {
        if let restartTime, restartTime.duration(to: now) < .seconds(60) {
            delay = min(2 * delay, 60)
        } else {
            delay = 1
        }
        restartTime = now + .seconds(delay)
        return delay
    }
}

extension Model {
    func startRecording() {
        guard !isChatPhone() else {
            return
        }
        setIsRecording(value: true)
        recorderRestartBackoff = RecorderRestartBackoff()
        if !resumeRecording() {
            if stream.recording.isDefaultRecordingPath() {
                makeErrorToast(title: String(localized: "Failed to start recording"))
            } else {
                makeErrorToast(title: String(localized: "Failed to start recording"),
                               subTitle: String(localized: "Is the disk connected?"))
            }
            setIsRecording(value: false)
            return
        }
        macrosEventOccurred(MacroEvent(event: .startRecording))
    }

    func stopRecording(toastTitle: String? = nil, toastSubTitle: String? = nil) {
        guard isRecording else {
            return
        }
        macrosEventOccurred(MacroEvent(event: .stopRecording))
        setIsRecording(value: false)
        if let toastTitle {
            makeToast(title: toastTitle, subTitle: toastSubTitle)
        }
        media.setRecordUrl(url: nil)
        suspendRecording()
    }

    func resumeRecording() -> Bool {
        currentRecording = recordingsStorage.createRecording(recording: stream.recording.clone())
        if currentRecording == nil {
            return false
        }
        media.setRecordUrl(url: currentRecording?.url())
        startRecorderIfNeeded()
        return true
    }

    func suspendRecording() {
        stopRecorderIfNeeded()
        updateRecordingLength(now: Date())
        currentRecording = nil
    }

    func startRecorderIfNeeded() {
        guard !isRecorderRecording, isRecording || stream.replay.enabled else {
            return
        }
        isRecorderRecording = true
        let bitrate = Int(stream.recording.videoBitrate)
        let keyFrameInterval = Int(stream.recording.maxKeyFrameInterval)
        let audioBitrate = Int(stream.recording.audioBitrate)
        media.startRecording(
            url: isRecording ? currentRecording?.url() : nil,
            replay: stream.replay.enabled,
            videoCodec: stream.recording.videoCodec,
            videoBitrate: bitrate != 0 ? bitrate : nil,
            keyFrameInterval: keyFrameInterval != 0 ? keyFrameInterval : nil,
            audioBitrate: audioBitrate != 0 ? audioBitrate : nil,
            audioSampleRate: database.debug.audioMixer ? database.audio
                .effectiveMixerSampleRate(codec: stream.audioCodec).rawValue : 48000,
            hdr: database.camera.color.space == .hlgBt2020
        )
    }

    func stopRecorderIfNeeded(forceStop: Bool = false) {
        guard isRecorderRecording else {
            return
        }
        if forceStop || (!isRecording && !stream.replay.enabled) {
            media.stopRecording()
            isRecorderRecording = false
        }
    }

    func handleRecorderFailed() {
        let delay = Int(recorderRestartBackoff.nextDelay(now: .now))
        if isRecording {
            makeErrorToast(
                title: String(localized: "Recording failed"),
                subTitle: String(localized: "Restarting in \(formatShortDuration(seconds: delay))")
            )
            suspendRecording()
        }
        stopRecorderIfNeeded(forceStop: true)
        recorderRestartTimer.startSingleShot(timeout: Double(delay)) {
            self.restartRecorderAfterFailure()
        }
    }

    private func restartRecorderAfterFailure() {
        if isRecording, currentRecording == nil, !resumeRecording() {
            handleRecorderFailed()
        } else {
            startRecorderIfNeeded()
        }
    }

    func updateRecordingLength(now: Date) {
        if let currentRecording {
            let elapsed = uptimeFormatter.string(from: now.timeIntervalSince(currentRecording.startTime))!
            let size = currentRecording.url()?.fileSize.formatBytes() ?? "-"
            recording.length = "\(elapsed) (\(size))"
            if isWatchLocal() {
                sendRecordingLengthToWatch(recordingLength: recording.length)
            }
        } else if recording.length != noValue {
            recording.length = noValue
            if isWatchLocal() {
                sendRecordingLengthToWatch(recordingLength: recording.length)
            }
        }
    }

    func toggleRecording() {
        if isRecording {
            stopRecording()
        } else {
            startRecording()
        }
    }

    func setIsRecording(value: Bool) {
        isRecording = value
        updateLiveActivity()
        updateMacStatusItem()
        setQuickButton(type: .record, isOn: value)
        updatePictureInPicture()
        if isWatchLocal() {
            sendIsRecordingToWatch(isRecording: isRecording)
        }
        remoteControlStateChanged(state: RemoteControlState(recording: isRecording))
    }

    func setCleanRecordings() {
        media.setCleanRecordings(enabled: stream.recording.cleanRecordings)
    }

    func isShowingStatusRecording() -> Bool {
        isRecording
    }
}
