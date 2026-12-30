import AVFoundation
import Foundation
import SwiftUI
import VideoToolbox

private let lowPowerBitrate: UInt32 = 2_000_000

let fffffMessage = String(localized: "😢 FFFFF 😢")
let lowBitrateMessage = String(localized: "Low bitrate")
let lowBatteryMessage = String(localized: "Low battery")

@MainActor
class CreateStreamWizard: ObservableObject {
    var platform: WizardPlatform = .custom
    var networkSetup: WizardNetworkSetup = .direct
    var customProtocol: WizardCustomProtocol = .none
    let twitchStream = SettingsStream(name: "")
    var twitchAccessToken = ""
    var twitchLoggedIn: Bool = false
    let kickStream = SettingsStream(name: "")
    var kickAccessToken = ""
    var kickLoggedIn: Bool = false
    let youTubeStream = SettingsStream(name: "")
    let doinkStream = SettingsStream(name: "")
    @Published var presenting = false
    @Published var presentingSetup = false
    @Published var showTwitchAuth = false
    @Published var showKickAuth = false
    @Published var name = ""
    @Published var backgroundStreaming = false
    @Published var autoGoLive = false
    @Published var goLiveNotificationMoblinWebsite = false
    @Published var twitchChannelName = ""
    @Published var twitchChannelId = ""
    @Published var kickChannelName = ""
    var kickChannelId: String?
    var kickSlug: String?
    var kickChatroomChannelId: String?
    @Published var youTubeHandle = ""
    @Published var soopChannelName = ""
    @Published var soopStreamId = ""
    @Published var obsAddress = ""
    @Published var obsPort = ""
    @Published var obsRemoteControlEnabled = false
    @Published var obsRemoteControlUrl = ""
    @Published var obsRemoteControlPassword = ""
    @Published var obsRemoteControlSourceName = ""
    @Published var obsRemoteControlMainScene = ""
    @Published var obsRemoteControlBrbScene = ""
    @Published var directIngest = ""
    @Published var directStreamKey = ""
    @Published var belaboxUrl = ""
    @Published var customSrtUrl = ""
    @Published var customSrtStreamId = ""
    @Published var customRtmpUrl = ""
    @Published var customRtmpStreamKey = ""
    @Published var customRistUrl = ""
    @Published var customWhipUrl = ""
}

enum StreamState {
    case connecting
    case connected
    case disconnected
}

func failedToConnectMessage(_ name: String) -> String {
    String(localized: "😢 Failed to connect to \(name) 😢")
}

extension Model {
    func startStream(delayed: Bool = false) {
        logger.info("stream: Start")
        guard !isChatPhone(), !streaming else {
            return
        }
        if delayed, !isLive {
            return
        }
        guard stream.url != defaultStreamUrl else {
            makeErrorToast(
                title: String(
                    localized: "Please enter your stream URL in stream settings before going live."
                ),
                subTitle: String(
                    localized: "Configure it in Settings → Streams → \(stream.name) → URL."
                )
            )
            return
        }
        if database.location.resetWhenGoingLive {
            resetLocationData()
        }
        macrosEventOccurred(MacroEvent(event: .goLive))
        setIsLive(value: true)
        if database.moblinCloud.enabled, database.moblinCloud.addPlaceWhenGoingLive {
            moblinCloudCheckIn()
        }
        streaming = true
        streamTotalBytes = 0
        updateScreenAutoOff()
        startNetStream()
        startFetchingYouTubeChatVideoId()
        reloadViewers()
        if stream.recording.autoStartRecording {
            startRecording()
        }
        if stream.obsAutoStartStream {
            obsStartStream()
        }
        if stream.obsAutoStartRecording {
            obsStartRecording()
        }
        streamingHistoryStream = StreamingHistoryStream(settings: stream.clone())
        streamingHistoryStream!
            .updateHighestThermalState(thermalState: ThermalState(from: statusOther.thermalState))
        streamingHistoryStream!.updateLowestBatteryLevel(level: battery.level)
    }

    func stopStream(stopObsStreamIfEnabled: Bool = true, stopObsRecordingIfEnabled: Bool = true) -> Bool {
        setIsLive(value: false)
        updateScreenAutoOff()
        realtimeIrl?.stop()
        stopFetchingYouTubeChatVideoId()
        if !streaming {
            return false
        }
        logger.info("stream: Stop")
        macrosEventOccurred(MacroEvent(event: .end))
        streamTotalBytes += UInt64(media.streamTotal())
        streaming = false
        if stream.recording.autoStopRecording {
            stopRecording()
        }
        if stopObsStreamIfEnabled, stream.obsAutoStopStream {
            obsStopStream()
        }
        if stopObsRecordingIfEnabled, stream.obsAutoStopRecording {
            obsStopRecording()
        }
        stopNetStream()
        makeStreamEndedToast()
        streamState = .disconnected
        if let streamingHistoryStream {
            streamingHistoryStream.stopTime = Date()
            streamingHistoryStream.totalBytes = streamTotalBytes
            streamingHistory.append(stream: streamingHistoryStream)
            streamingHistory.store()
        }
        return true
    }

    func isGoLiveNotificationConfigured() -> Bool {
        isGoLiveNotificationDiscordConfigured() || stream.goLiveNotificationMoblinWebsite
    }

    private func isGoLiveNotificationDiscordConfigured() -> Bool {
        guard !stream.goLiveNotificationDiscordMessage.isEmpty,
              !stream.goLiveNotificationDiscordWebhookUrl.isEmpty
        else {
            return false
        }
        return true
    }

    func sendGoLiveNotification(onCompleted: (@MainActor () -> Void)? = nil) {
        let sendToDiscord = isGoLiveNotificationDiscordConfigured()
        var pending = 1
        let completeOne: @MainActor () -> Void = {
            pending -= 1
            if pending == 0 {
                onCompleted?()
            }
        }
        if sendToDiscord, let discordUrl = URL(string: stream.goLiveNotificationDiscordWebhookUrl) {
            pending += 1
            media.takeSnapshot(age: 0.0) { image, _, _ in
                guard let imageJpeg = image.jpegData(compressionQuality: 0.9) else {
                    completeOne()
                    return
                }
                self.tryUploadGoLiveNotificationToDiscord(imageJpeg, discordUrl, onCompleted: completeOne)
            }
        }
        sendLiveToMoblinWebsite(onCompleted: completeOne)
    }

    private func tryUploadGoLiveNotificationToDiscord(_ image: Data,
                                                      _ url: URL,
                                                      onCompleted: @escaping @MainActor () -> Void)
    {
        uploadImage(url: url,
                    paramName: "snapshot",
                    fileName: "snapshot.jpg",
                    image: image,
                    message: stream.goLiveNotificationDiscordMessage,
                    onCompleted: { _ in
                        onCompleted()
                    })
    }

    func startNetStream() {
        streamState = .connecting
        latestLowBitrateTime = .now
        moblink.streamer?.stopTunnels()
        switch stream.getProtocol() {
        case .rtmp:
            startNetStreamRtmp()
        case .srt:
            startNetStreamSrt()
        case .rist:
            startNetStreamRist()
        case .whip:
            startNetStreamWhip()
        case .mobcam:
            startNetStreamMobcam()
        }
        updateSpeed(now: .now)
        streamBecameBrokenTime = nil
    }

    private func startNetStreamRtmp() {
        let rtmp = stream.rtmp
        media.rtmpStartStream(url: stream.url,
                              targetBitrate: getBitrate(),
                              adaptiveBitrate: rtmp.adaptiveBitrateEnabled)
        updateAdaptiveBitrateRtmpIfEnabled()
    }

    private func startNetStreamSrt() {
        let srt = stream.srt
        payloadSize = srt.mpegtsPacketsPerPacket() * MpegTsPacket.size
        previousSrtDroppedPacketsTotal = 0
        media.srtStartStream(
            isSrtla: stream.isSrtla(),
            url: stream.url,
            reconnectTime: 5,
            targetBitrate: getBitrate(),
            adaptiveBitrateAlgorithm: srt.adaptiveBitrateEnabled
                ? srt.adaptiveBitrate.algorithm
                : nil,
            latency: srt.latency,
            experimental: database.debug.enhancedMoblinSrt,
            overheadBandwidth: srt.overheadBandwidth,
            maximumBandwidthFollowInput: srt.maximumBandwidthFollowInput,
            mpegtsPacketsPerPacket: srt.mpegtsPacketsPerPacket(),
            packetPadding: database.debug.packetPadding,
            networkInterfaceNames: database.display.networkInterfaceNames,
            connectionPriorities: srt.connectionPriorities,
            dnsLookupStrategy: srt.dnsLookupStrategy,
            srtlaImplementation: srt.srtlaImplementation
        )
        updateAdaptiveBitrateSrt(srt: srt)
    }

    private func startNetStreamRist() {
        let rist = stream.rist
        media.ristStartStream(url: stream.url,
                              bonding: rist.bonding,
                              targetBitrate: getBitrate(),
                              adaptiveBitrate: rist.adaptiveBitrateEnabled)
        updateAdaptiveBitrateRistIfEnabled()
    }

    private func startNetStreamWhip() {
        media.whipStartStream(url: stream.url,
                              headers: stream.whip.headers,
                              videoCodec: stream.codec,
                              audioCodec: stream.audioCodec,
                              videoBitrate: Double(stream.bitrate))
    }

    private func startNetStreamMobcam() {
        media.mobcamStartStream(port: stream.mobcamPort(), deviceName: UIDevice.current.name)
    }

    func startPreviewStream() {
        guard !isPreviewStreaming else {
            return
        }
        guard !stream.previewStream.url.isEmpty else {
            makeErrorToast(title: String(localized: "Preview stream not configured"))
            return
        }
        media.startPreviewStream(url: stream.previewStream.url,
                                 resolution: stream.previewStream.resolution,
                                 bitrate: stream.previewStream.bitrate)
        setIsPreviewStreaming(value: true)
        if !isPreviewStreamAudioMixerSampleRateSupported(debug: database.debug,
                                                         audio: database.audio,
                                                         codec: stream.audioCodec)
        {
            makeErrorToast(title: String(localized: "Preview stream audio does not support 44.1 kHz"),
                           subTitle: String(localized: "Select 48 kHz mixer output in Audio settings."))
        }
    }

    func stopPreviewStream() {
        guard isPreviewStreaming else {
            return
        }
        media.stopPreviewStream()
        setIsPreviewStreaming(value: false)
    }

    func togglePreviewStream() {
        if isPreviewStreaming {
            stopPreviewStream()
        } else {
            startPreviewStream()
        }
    }

    private func setIsPreviewStreaming(value: Bool) {
        isPreviewStreaming = value
        setQuickButton(type: .previewStream, isOn: value)
        remoteControlStateChanged(state: .init(previewStream: value))
    }

    func stopNetStream() {
        moblink.streamer?.stopTunnels()
        reconnectTimer.stop()
        media.rtmpStopStream()
        media.srtStopStream()
        media.ristStopStream()
        media.whipStopStream()
        media.mobcamStopStream()
        streamStartTime = nil
        updateStreamUptime(now: .now)
        updateSpeed(now: .now)
        updateAudioLevel()
        bonding.statistics = noValue
    }

    func setCurrentStream(stream: SettingsStream) {
        self.stream = stream
        stream.enabled = true
        for ostream in database.streams where ostream.id != stream.id {
            ostream.enabled = false
        }
        currentStreamId = stream.id
        updateIsPortrait()
        updateOrientationLock()
        updateStatusStreamText()
        reloadCameraLevel()
    }

    func setCurrentStream(streamId: UUID) -> Bool {
        guard let stream = findStream(id: streamId) else {
            return false
        }
        setCurrentStream(stream: stream)
        return true
    }

    func setCurrentStream() {
        setCurrentStream(stream: database.streams.first(where: { $0.enabled }) ?? fallbackStream)
    }

    func findStream(id: UUID) -> SettingsStream? {
        database.streams.first { stream in
            stream.id == id
        }
    }

    func reloadStream() {
        cameraPosition = nil
        stopRecorderIfNeeded(forceStop: true)
        _ = stopStream()
        setColorRange()
        setNetStream()
        setStreamResolution()
        setStreamFps()
        setColorSpace()
        setStreamCodec()
        setStreamAdaptiveResolution()
        setStreamKeyFrameInterval()
        setStreamBitrate(stream: stream)
        setStreamRateControl(stream: stream)
        setGraphicsImplementation()
        setAudioStreamBitrate(stream: stream)
        setAudioStreamFormat(format: stream.audioCodec.toEncoder())
        reloadAudio()
        startRecorderIfNeeded()
        reloadConnections()
        resetChat()
        reloadLocation()
        reloadIngests()
        updateStatusStreamText()
        updateKickChannelInfoIfNeeded()
        updatePictureInPicture()
    }

    func reloadAudio() {
        guard !database.debug.audioMixer else {
            startAudioMixer()
            return
        }
        stopAudioMixer()
        setAudioChannelsMap(channelsMap: makeAudioInputChannelsMap())
        updateAudioGain()
        updateMicDelay()
        updateMacScreenCaptureMics()
    }

    func streamPortraitChanged(stream: SettingsStream) {
        setCurrentStream(stream: stream)
        reloadStream()
        resetSelectedScene(changeScene: false)
        updateOrientation()
        updateOrientationLock()
    }

    func reloadStreamIfEnabled(stream: SettingsStream) {
        if stream.enabled {
            reloadStream()
            resetSelectedScene(changeScene: false)
            updateOrientation()
        }
    }

    private func setNetStream() {
        cameraPreviewView.setDevices(ids: [])
        media.setNetStream(
            proto: stream.getProtocol(),
            portrait: stream.portrait,
            timecodesEnabled: isTimecodesEnabled(),
            builtinAudioDelay: database.debug.builtinAudioAndVideoDelay,
            attachDefaultAudio: !isChatPhone(),
            destinations: stream.multiStreaming.destinations,
            srtImplementation: stream.srt.implementation,
            limitAdaptiveBitrateByTransportBitrate: stream.rateControl != .cbr,
            colorRange: stream.colorRange
        )
        updateTorch()
        updateMute()
        attachStream()
        setLowFpsImage()
        setSceneSwitchTransition()
        setCleanSnapshots()
        setCleanRecordings()
        setCleanExternalDisplay()
        updateCameraControls()
        updateTalkback()
    }

    private func attachStream() {
        guard let processor = media.getProcessor() else {
            processor = nil
            return
        }
        processorControlQueue.async {
            processor.setDrawable(drawable: self.streamPreviewView)
            processor.setExternalDisplayDrawable(drawable: self.externalDisplayStreamPreviewView)
            DispatchQueue.main.async {
                self.processor = processor
            }
            processor.startRunning()
        }
    }

    private func setStreamResolution() {
        let resolution: SettingsStreamResolution = if stream.recording.overrideStream {
            if stream.recording.resolution > stream.resolution {
                stream.recording.resolution
            } else {
                stream.resolution
            }
        } else {
            stream.resolution
        }
        let captureSize: CGSize = switch resolution {
        case .r4032x3024:
            .init(width: 4032, height: 3024)
        case .r3840x2160:
            .init(width: 3840, height: 2160)
        case .r2560x1440:
            // Use 4K camera and downscale to 1440p.
            .init(width: 3840, height: 2160)
        case .r1920x1440:
            .init(width: 1920, height: 1440)
        case .r1920x1080:
            .init(width: 1920, height: 1080)
        case .r1664x936:
            // Use 1080p camera and downscale to 936p.
            .init(width: 1920, height: 1080)
        case .r1024x768:
            .init(width: 1024, height: 768)
        case .r1280x720:
            .init(width: 1280, height: 720)
        case .r960x540:
            .init(width: 960, height: 540)
        case .r854x480:
            // Use 540p camera and downscale to 480p.
            .init(width: 960, height: 540)
        case .r640x360:
            // Use 540p camera and downscale to 360p.
            .init(width: 960, height: 540)
        case .r426x240:
            // Use 540p camera and downscale to 240p.
            .init(width: 960, height: 540)
        }
        media.setVideoSize(capture: captureSize,
                           canvas: resolution.dimensions(portrait: stream.portrait).toSize(),
                           stream: stream.resolution.dimensions(portrait: stream.portrait))
    }

    private func setStreamCodec() {
        switch stream.codec {
        case .h264avc:
            switch stream.h264Profile {
            case .baseline:
                media.setVideoProfile(profile: kVTProfileLevel_H264_Baseline_AutoLevel)
            case .main:
                media.setVideoProfile(profile: kVTProfileLevel_H264_Main_AutoLevel)
            case .high:
                media.setVideoProfile(profile: kVTProfileLevel_H264_High_AutoLevel)
            }
        case .h265hevc:
            if database.camera.color.space == .hlgBt2020 {
                media.setVideoProfile(profile: kVTProfileLevel_HEVC_Main10_AutoLevel)
            } else {
                media.setVideoProfile(profile: kVTProfileLevel_HEVC_Main_AutoLevel)
            }
        }
        media.setAllowFrameReordering(value: stream.bFrames)
    }

    private func setStreamAdaptiveResolution() {
        media.setStreamAdaptiveResolution(value: stream.adaptiveEncoderResolution,
                                          thresholdsFactor: stream.adaptiveEncoderResolutionThreashold)
    }

    private func setStreamKeyFrameInterval() {
        media.setStreamKeyFrameInterval(seconds: stream.maxKeyFrameInterval)
    }

    func isStreamConfigured() -> Bool {
        stream != fallbackStream
    }

    func isStreamConnected() -> Bool {
        streamState == .connected
    }

    func isStreaming() -> Bool {
        streaming
    }

    func updateStreamUptime(now: ContinuousClock.Instant) {
        if let streamStartTime, isStreamConnected() {
            let elapsed = now - streamStartTime
            streamUptime.uptime = uptimeFormatter.string(from: Double(elapsed.components.seconds))!
        } else if streamUptime.uptime != noValue {
            streamUptime.uptime = noValue
        }
    }

    private func makeYouAreLiveToast() {
        makeToast(title: String(localized: "🎉 You are LIVE at \(stream.name) 🎉"))
    }

    func makeStreamEndedToast(subTitle: String? = nil, onTapped: (() -> Void)? = nil) {
        makeToast(title: String(localized: "🤟 Stream ended 🤟"), subTitle: subTitle, onTapped: onTapped)
    }

    func makeNotLoggedInToToast(platform: Platform) {
        makeErrorToast(
            title: String(localized: "Not logged in to \(platform.name())"),
            subTitle: String(localized: "Please login again")
        )
    }

    private func makeConnectFailureToast(subTitle: String) {
        makeErrorToast(title: failedToConnectMessage(stream.name),
                       subTitle: subTitle,
                       vibrate: true)
    }

    private func makeFffffToast(subTitle: String) {
        makeErrorToast(
            title: fffffMessage,
            font: .system(size: 64).bold(),
            subTitle: subTitle,
            vibrate: true
        )
    }

    private func onConnected() {
        makeYouAreLiveToast()
        streamStartTime = .now
        streamState = .connected
        updateStreamUptime(now: .now)
    }

    private func onDisconnected(reason: String, cause: String? = nil) {
        guard streaming else {
            return
        }
        logger.info("stream: Disconnected with reason: \(reason)")
        var subTitle = String(localized: "Attempting again in 5 seconds.")
        if let cause {
            subTitle = "\(cause)\n\(subTitle)"
        }
        if streamState == .connected {
            streamTotalBytes += UInt64(media.streamTotal())
            makeFffffToast(subTitle: subTitle)
        } else if streamState == .connecting {
            makeConnectFailureToast(subTitle: subTitle)
        }
        streamState = .disconnected
        stopNetStream()
        reconnectTimer.startSingleShot(timeout: 5) {
            logger.info("stream: Reconnecting")
            self.startNetStream()
        }
    }

    private func onMobcamDisconnected(reason: String) {
        guard streaming else {
            return
        }
        logger.info("stream: Mobcam disconnected with reason: \(reason)")
        streamState = .connecting
        streamStartTime = nil
        updateStreamUptime(now: .now)
        updateSpeed(now: .now)
    }

    func updateBondingStatistics() {
        if isStreamConnected() {
            if let connections = media.srtlaConnectionStatistics() {
                handleBondingStatistics(connections: connections)
                return
            }
            if let connections = media.ristBondingStatistics() {
                handleBondingStatistics(connections: connections)
                return
            }
        }
        if bonding.statistics != noValue {
            bonding.statistics = noValue
        }
        bonding.connections = []
    }

    private func handleBondingStatistics(connections: [BondingConnection]) {
        bonding.connections = connections
        if let (message, rtts, percentages) = bonding.statisticsFormatter.format(connections) {
            bonding.statistics = message
            bonding.rtts = rtts
            bonding.pieChartPercentages = percentages
        }
    }

    func updateSpeed(now: ContinuousClock.Instant) {
        if isLive {
            let speed = Int64(media.getVideoStreamBitrate(bitrate: stream.bitrate))
            bitrate.bitsPerSecond = speed
            checkLowBitrate(speed: speed, now: now)
            streamingHistoryStream?.updateBitrate(bitrate: speed)
            let speedMbpsOneDecimal = String(format: "%.1f", Double(speed) / 1_000_000)
            if speedMbpsOneDecimal != bitrate.speedMbpsOneDecimal {
                bitrate.speedMbpsOneDecimal = speedMbpsOneDecimal
            }
            let speedString = formatBytesPerSecond(speed: speed)
            let total = sizeFormatter.string(fromByteCount: media.streamTotal())
            let numberOfDestinations = media.getNumberOfDestinations()
            let speedAndTotal = if numberOfDestinations == 1 {
                String(localized: "\(speedString) (\(total))")
            } else {
                String(localized: "\(speedString) x\(numberOfDestinations) (\(total))")
            }
            if speedAndTotal != bitrate.speedAndTotal {
                bitrate.speedAndTotal = speedAndTotal
            }
            let bitrateStatusIconColor: Color? = if speed < stream.bitrate / 5 {
                .red
            } else if speed < stream.bitrate / 2 {
                .orange
            } else {
                nil
            }
            if bitrateStatusIconColor != bitrate.statusIconColor {
                bitrate.statusIconColor = bitrateStatusIconColor
            }
            if isWatchLocal() {
                sendSpeedAndTotalToWatch(speedAndTotal: bitrate.speedAndTotal)
            }
        } else if bitrate.speedAndTotal != noValue {
            bitrate.bitsPerSecond = nil
            bitrate.speedMbpsOneDecimal = noValue
            bitrate.speedAndTotal = noValue
            if isWatchLocal() {
                sendSpeedAndTotalToWatch(speedAndTotal: bitrate.speedAndTotal)
            }
        }
    }

    private func updateCameraControls() {
        media.setCameraControls(enabled: database.camera.controlsEnabled)
    }

    func setCameraControlsEnabled() {
        cameraControlEnabled = database.camera.controlsEnabled
        media.setCameraControls(enabled: database.camera.controlsEnabled)
    }

    func updateSrtlaPriorities() {
        media.setConnectionPriorities(connectionPriorities: stream.srt.connectionPriorities.clone())
    }

    private func checkLowBitrate(speed: Int64, now: ContinuousClock.Instant) {
        guard database.display.lowBitrateWarning, streamState == .connected else {
            return
        }
        if speed < 500_000, now > latestLowBitrateTime + .seconds(15) {
            makeWarningToast(title: lowBitrateMessage, vibrate: true)
            latestLowBitrateTime = now
        }
    }

    private func handleLowFpsImage(image: Data, frameNumber: UInt64) {
        if frameNumber % lowFpsImageFps == 0, isWatchLocal() {
            sendPreviewToWatch(image: image)
        }
        sendPreviewToRemoteControlAssistant(preview: image)
        sendPreviewToRemoteControlWeb(preview: image)
        sendPreviewToMoblinCloud(preview: image)
    }

    private func handleEncoderResolutionChanged(resolution: CGSize) {
        let dimension = Int(resolution.minimum())
        if dimension == 2160 {
            currentResolution = "4K"
        } else {
            currentResolution = "\(dimension)p"
        }
        updateStatusStreamText()
    }

    private func handleBufferedVideoReady(cameraId: UUID) {
        activeBufferedVideoIds.insert(cameraId)
        var isNetwork = false
        if getRtmpStream(id: cameraId) != nil {
            isNetwork = true
        } else if getSrtlaStream(id: cameraId) != nil {
            isNetwork = true
        } else if getSrtClientStream(id: cameraId) != nil {
            isNetwork = true
        } else if let stream = getRistStream(id: cameraId) {
            isNetwork = true
            stream.connected = true
        } else if getWhipStream(id: cameraId) != nil {
            isNetwork = true
        } else if getWhepStream(id: cameraId) != nil {
            isNetwork = true
        } else if getMobcamStream(id: cameraId) != nil {
            isNetwork = true
        } else if cameraId == defaultScreenCaptureCameraId, !isMac() {
            isNetwork = true
        }
        if isNetwork {
            markMicAsConnected(id: "\(cameraId) 0")
            switchMicIfNeededAfterNetworkCameraChange()
        }
        updateDisconnectProtectionVideoSourceConnected()
        updateVideoPreviews()
    }

    private func handleBufferedVideoRemoved(cameraId: UUID) {
        activeBufferedVideoIds.remove(cameraId)
        var isNetwork = false
        if getRtmpStream(id: cameraId) != nil {
            isNetwork = true
        } else if getSrtlaStream(id: cameraId) != nil {
            isNetwork = true
        } else if getSrtClientStream(id: cameraId) != nil {
            isNetwork = true
        } else if let stream = getRistStream(id: cameraId) {
            isNetwork = true
            stream.connected = false
        } else if getWhipStream(id: cameraId) != nil {
            isNetwork = true
        } else if getWhepStream(id: cameraId) != nil {
            isNetwork = true
        } else if getMobcamStream(id: cameraId) != nil {
            isNetwork = true
        } else if cameraId == defaultScreenCaptureCameraId, !isMac() {
            isNetwork = true
        }
        if isNetwork {
            markMicAsDisconnected(id: "\(cameraId) 0")
            switchMicIfNeededAfterNetworkCameraChange()
        }
        if isCurrentScenesVideoSourceNetwork(cameraId: cameraId) {
            updateAutoSceneSwitcherVideoSourceDisconnected()
        }
        updateDisconnectProtectionVideoSourceDisconnected()
        updateVideoPreviews()
    }

    private func handleNoTorch() {
        if !streamOverlay.isFrontCameraSelected {
            makeErrorToast(
                title: String(localized: "Torch unavailable in this scene."),
                subTitle: String(localized: "Normally only available for built-in cameras.")
            )
        }
    }

    func startStreamIfAutoGoLive() {
        guard stream.autoGoLive, stream.getProtocol() == .mobcam, !isLive else {
            return
        }
        startStream()
    }

    func toggleStream() {
        if isLive {
            _ = stopStream()
        } else {
            startStream()
        }
    }

    func setIsLive(value: Bool) {
        isLive = value
        moblinCloudSendLive()
        updateLiveActivity()
        updateMacStatusItem()
        updatePictureInPicture()
        if isWatchLocal() {
            sendIsLiveToWatch(isLive: isLive)
        }
        remoteControlStateChanged(state: RemoteControlState(streaming: isLive))
    }

    func setStreamFps(fps: Int? = nil) {
        if isChatPhone() {
            media.setFps(fps: 1, preferAutoFps: false)
        } else {
            media.setFps(fps: fps ?? stream.fps, preferAutoFps: stream.lowLightBoost)
        }
    }

    func setStreamBitrate(stream: SettingsStream) {
        media.setVideoStreamBitrate(bitrate: stream.bitrate)
        updateStatusStreamText()
    }

    private func setStreamRateControl(stream: SettingsStream) {
        media.setVideoStreamRateControl(rateControl: stream.rateControl)
    }

    func setGraphicsImplementation() {
        media.setGraphicsImplementation(database.graphicsImplementation)
    }

    func getBitratePresetByBitrate(bitrate: UInt32) -> SettingsBitratePreset? {
        database.bitratePresets.first(where: { $0.bitrate == bitrate })
    }

    func setBitrate(bitrate: UInt32) {
        if bitrate != stream.bitrate {
            stream.bitrate = bitrate
        }
        if stream.enabled {
            setStreamBitrate(stream: stream)
        }
        guard let preset = getBitratePresetByBitrate(bitrate: bitrate) else {
            return
        }
        remoteControlStateChanged(state: RemoteControlState(bitrate: preset.id))
    }

    private func getBitrate() -> UInt32 {
        statusTopRight.isLowPowerMode ? lowPowerBitrate : stream.bitrate
    }

    func setAudioStreamBitrate(stream: SettingsStream) {
        media.setAudioStreamBitrate(bitrate: stream.audioBitrate)
        updateStatusStreamText()
    }

    func setAudioStreamFormat(format: AudioEncoderSettings.Format) {
        media.setAudioStreamFormat(format: format)
        updateStatusStreamText()
    }

    func setAudioChannelsMap(channelsMap: [Int: Int]) {
        media.setAudioChannelsMap(channelsMap: channelsMap)
    }

    func updateAudioGain() {
        var gainDb = database.audio.gainDb
        if database.debug.audioMixer {
            updateAudioMixer()
        } else {
            gainDb += getMicById(id: mic.current.id)?.gainDb ?? 0
        }
        media.setAudioGain(gain: pow(10, gainDb / 20.0))
    }

    func isShowingStatusStream() -> Bool {
        database.display.show.stream && isStreamConfigured() && !isChatPhone()
    }

    func updateBitrateStatus() {
        defer {
            previousBitrateStatusColorSrtDroppedPacketsTotal = media.srtDroppedPacketsTotal
            previousBitrateStatusNumberOfFailedEncodings = numberOfFailedEncodings
        }
        let newBitrateStatusColor: Color = if media
            .srtDroppedPacketsTotal > previousBitrateStatusColorSrtDroppedPacketsTotal
        {
            .red
        } else if numberOfFailedEncodings > previousBitrateStatusNumberOfFailedEncodings {
            .red
        } else {
            .white
        }
        if newBitrateStatusColor != bitrate.statusColor {
            bitrate.statusColor = newBitrateStatusColor
        }
    }

    func updateAdaptiveBitrate() {
        guard streaming else {
            return
        }
        if let (lines, actions) = media.updateAdaptiveBitrate(
            overlay: database.debug.debugOverlay,
            relaxed: relaxedBitrate
        ) {
            latestDebugLines = lines
            latestDebugActions = actions
        }
    }

    func updateDebugOverlay() {
        if database.debug.debugOverlay {
            debugOverlay.debugLines = latestDebugLines + latestDebugActions
            if logger.debugEnabled, isLive {
                logger.debug(latestDebugLines.joined(separator: ", "))
            }
        } else if !debugOverlay.debugLines.isEmpty {
            debugOverlay.debugLines = []
        }
    }

    private func setColorRange() {
        sampleBufferReceiver.setPixelFormatType(stream.colorRange)
        for mediaPlayer in mediaPlayers.values {
            mediaPlayer.setPixelFormatType(stream.colorRange)
        }
        reloadIngests()
    }
}

extension Model: MediaDelegate {
    nonisolated func mediaOnSrtConnected() {
        DispatchQueue.main.async {
            self.onConnected()
        }
    }

    nonisolated func mediaOnSrtDisconnected(_ reason: String) {
        DispatchQueue.main.async {
            self.onDisconnected(reason: reason)
        }
    }

    nonisolated func mediaOnRtmpConnected() {
        DispatchQueue.main.async {
            self.onConnected()
        }
    }

    nonisolated func mediaOnRtmpDisconnected(_ reason: RtmpDisconnectReason) {
        DispatchQueue.main.async {
            self.onDisconnected(reason: "RTMP disconnected with reason \(reason)", cause: reason.toString())
        }
    }

    nonisolated func mediaOnRtmpDestinationConnected(_ destination: String) {
        DispatchQueue.main.async {
            self.makeToast(title: String(localized: "🎉 You are LIVE at multi stream \(destination) 🎉"))
        }
    }

    nonisolated func mediaOnRtmpDestinationDisconnected(_ destination: String) {
        DispatchQueue.main.async {
            self.makeErrorToast(title: String(localized: "😢 Multi stream \(destination) failed 😢"),
                                subTitle: String(localized: "Attempting again in 5 seconds."))
        }
    }

    nonisolated func mediaOnRistConnected() {
        DispatchQueue.main.async {
            self.onConnected()
        }
    }

    nonisolated func mediaOnRistDisconnected() {
        DispatchQueue.main.async {
            self.onDisconnected(reason: "RIST disconnected")
        }
    }

    nonisolated func mediaOnWhipConnected() {
        DispatchQueue.main.async {
            self.onConnected()
        }
    }

    nonisolated func mediaOnWhipDisconnected(_ reason: String) {
        DispatchQueue.main.async {
            self.onDisconnected(reason: reason)
        }
    }

    nonisolated func mediaOnMobcamConnected() {
        DispatchQueue.main.async {
            self.onConnected()
        }
    }

    nonisolated func mediaOnMobcamDisconnected(_ reason: String) {
        DispatchQueue.main.async {
            self.onMobcamDisconnected(reason: reason)
        }
    }

    nonisolated func mediaOnAudioBuffer(_ sampleBuffer: CMSampleBuffer) {
        DispatchQueue.main.async {
            self.speechToText?.append(sampleBuffer: sampleBuffer)
        }
    }

    nonisolated func mediaOnAudioMixerStatus(status: AudioMixerStatus) {
        DispatchQueue.main.async {
            self.handleAudioMixerStatus(status: status)
        }
    }

    nonisolated func mediaOnLowFpsImage(_ lowFpsImage: Data?, _ frameNumber: UInt64) {
        guard let lowFpsImage else {
            return
        }
        DispatchQueue.main.async {
            self.handleLowFpsImage(image: lowFpsImage, frameNumber: frameNumber)
        }
    }

    nonisolated func mediaOnAttachCameraError() {
        makeErrorToastMain(
            title: String(localized: "Camera capture setup error"),
            subTitle: videoCaptureError()
        )
    }

    nonisolated func mediaOnCaptureSessionError(_ message: String) {
        makeErrorToastMain(title: message, subTitle: videoCaptureError())
    }

    nonisolated func mediaOnBufferedVideoReady(cameraId: UUID) {
        DispatchQueue.main.async {
            self.handleBufferedVideoReady(cameraId: cameraId)
        }
    }

    nonisolated func mediaOnBufferedVideoRemoved(cameraId: UUID) {
        DispatchQueue.main.async {
            self.handleBufferedVideoRemoved(cameraId: cameraId)
            self.sceneEditorVideoSourceSizeChanged(videoSourceId: cameraId, size: nil)
        }
    }

    nonisolated func mediaOnBufferedVideoSize(cameraId: UUID, size: CGSize) {
        DispatchQueue.main.async {
            self.sceneEditorVideoSourceSizeChanged(videoSourceId: cameraId, size: size)
        }
    }

    nonisolated func mediaOnEncoderResolutionChanged(resolution: CGSize) {
        DispatchQueue.main.async {
            self.handleEncoderResolutionChanged(resolution: resolution)
        }
    }

    nonisolated func mediaOnRecorderInitSegment(data: Data) {
        DispatchQueue.main.async {
            self.replayBuffer.setInitSegment(data: data)
        }
    }

    nonisolated func mediaOnRecorderDataSegment(segment: RecorderDataSegment) {
        DispatchQueue.main.async {
            self.replayBuffer.appendDataSegment(segment: segment)
        }
    }

    nonisolated func mediaOnRecorderFailed() {
        DispatchQueue.main.async {
            self.handleRecorderFailed()
        }
    }

    nonisolated func mediaOnNoTorch() {
        DispatchQueue.main.async {
            self.handleNoTorch()
        }
    }

    nonisolated func mediaOnPhotoTaken() {
        DispatchQueue.main.async {
            self.handlePhotoTaken()
        }
    }

    nonisolated func mediaOnFps(fps: Int) {
        DispatchQueue.main.async {
            self.currentFps = fps
            self.updateStatusStreamText()
        }
    }

    nonisolated func mediaMoblinkStreamerDestinationAddress(address: String, port: UInt16) {
        DispatchQueue.main.async {
            self.moblink.streamer?.startTunnels(address: address, port: port)
        }
    }

    nonisolated func mediaMoblinkStreamerRestartTunnel(relayId: UUID) {
        DispatchQueue.main.async {
            self.moblink.streamer?.restartTunnel(relayId: relayId)
        }
    }

    func mediaSetZoomX(x: Float) {
        setZoomX(x: x)
    }

    func mediaSetExposureBias(bias: Float) {
        setExposureBias(bias: bias)
    }

    nonisolated func mediaSelectedFps(auto: Bool) {
        DispatchQueue.main.async {
            self.lowLightBoost = auto
            self.updateStatusStreamText()
        }
    }

    nonisolated func mediaError(error: any Error) {
        makeErrorToastMain(title: error.localizedDescription, subTitle: tryGetToastSubTitle(error: error))
    }

    nonisolated func mediaOnWhipPerform(request: URLRequest,
                                        queue: DispatchQueue,
                                        completion: (@Sendable (Data?, URLResponse?, (any Error)?) -> Void)?)
    {
        DispatchQueue.main.async {
            switch self.stream.whip.httpTransport {
            case .standard:
                httpRequest(request: request, queue: queue, completion: completion)
            case .remoteControl:
                guard let remoteControlAssistant = self.remoteControlAssistant,
                      let url = request.url,
                      let httpMethod = request.httpMethod
                else {
                    queue.async {
                        completion?(nil, nil, "")
                    }
                    return
                }
                let headers = request.allHTTPHeaderFields?.map { name, value in
                    SettingsHttpHeader(name: name, value: value)
                } ?? []
                remoteControlAssistant.whipPerform(
                    url: url.absoluteString,
                    method: httpMethod,
                    headers: headers,
                    body: request.httpBody ?? Data()
                ) { data, response, error in
                    queue.async {
                        completion?(data, response, error)
                    }
                }
            }
        }
    }
}

private func videoCaptureError() -> String {
    String(localized: "Try to use single or low-energy cameras.")
}
