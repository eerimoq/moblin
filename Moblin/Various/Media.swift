import AVFoundation
import Network
import SwiftUI
import VideoToolbox

protocol MediaDelegate: AnyObject {
    func mediaOnSrtConnected()
    func mediaOnSrtDisconnected(_ reason: String)
    func mediaOnRtmpConnected()
    func mediaOnRtmpDisconnected(_ reason: RtmpDisconnectReason)
    func mediaOnRtmpDestinationConnected(_ destination: String)
    func mediaOnRtmpDestinationDisconnected(_ destination: String)
    func mediaOnRistConnected()
    func mediaOnRistDisconnected()
    func mediaOnWhipConnected()
    func mediaOnWhipDisconnected(_ reason: String)
    func mediaOnMobcamConnected()
    func mediaOnMobcamDisconnected(_ reason: String)
    func mediaOnWhipPerform(request: URLRequest,
                            queue: DispatchQueue,
                            completion: (@Sendable (Data?, URLResponse?, (any Error)?) -> Void)?)
    func mediaOnAudioBuffer(_ sampleBuffer: CMSampleBuffer)
    func mediaOnLowFpsImage(_ lowFpsImage: Data?, _ frameNumber: UInt64)
    func mediaOnAttachCameraError()
    func mediaOnCaptureSessionError(_ message: String)
    func mediaOnBufferedVideoReady(cameraId: UUID)
    func mediaOnBufferedVideoRemoved(cameraId: UUID)
    func mediaOnBufferedVideoSize(cameraId: UUID, size: CGSize)
    func mediaOnEncoderResolutionChanged(resolution: CGSize)
    func mediaOnRecorderInitSegment(data: Data)
    func mediaOnRecorderDataSegment(segment: RecorderDataSegment)
    func mediaOnRecorderFinished()
    func mediaOnNoTorch()
    func mediaOnPhotoTaken()
    func mediaOnFps(fps: Int)
    func mediaMoblinkStreamerDestinationAddress(address: String, port: UInt16)
    func mediaMoblinkStreamerRestartTunnel(relayId: UUID)
    @MainActor func mediaSetZoomX(x: Float)
    @MainActor func mediaSetExposureBias(bias: Float)
    func mediaSelectedFps(auto: Bool)
    func mediaError(error: any Error)
}

final class Media: NSObject, @unchecked Sendable {
    private var rtmpStreams: [RtmpStream] = []
    private var rtmpStream: RtmpStream? {
        rtmpStreams.first
    }

    private var srtStreamNew: SrtStreamMoblin?
    private var srtStreamOld: SrtStreamOfficial?
    private var ristStream: RistStream?
    private var whipStream: WhipStream?
    private var mobcamStream: MobcamStream?
    private var previewStreamHandler: PreviewStreamHandler?
    private var srtlaClient: SrtlaClient?
    private(set) var processor: Processor?
    private var srtTotalByteCount: Int64 = 0
    private var srtPreviousTotalByteCount: Int64 = 0
    private var srtTransportBitrate: Int64 = 0
    private var currentAudioLevel: Float = defaultAudioLevel
    private var numberOfAudioChannels: Int = 0
    private var audioSampleRate: Double = 0
    private var srtUrl: String = ""
    private var latency: Int32 = 2000
    private var experimental: Bool = false
    private var overheadBandwidth: Int32 = 25
    private var maximumBandwidthFollowInput: Bool = false
    let delegate: any MediaDelegate
    private var adaptiveBitrate: AdaptiveBitrate?
    var srtDroppedPacketsTotal: Int32 = 0
    private var videoEncoderSettings = VideoEncoderSettings()
    private var audioEncoderSettings = AudioEncoderSettings()
    private var multiplier: UInt32 = 0
    private var updateTickCount: UInt64 = 0
    private var belaLinesAndActions: ([String], [String])?
    private var srtConnected = false
    private var srtImplementation: SettingsStreamSrtImplementation = .moblin
    private var canvasSize: CGSize = .init(width: 1920, height: 1080)
    private var limitAdaptiveBitrateByTransportBitrate: Bool = true

    init(delegate: any MediaDelegate) {
        self.delegate = delegate
    }

    func logStatistics() {
        srtlaClient?.logStatistics()
    }

    func srtlaConnectionStatistics() -> [BondingConnection]? {
        srtlaClient?.connectionStatistics()
    }

    func ristBondingStatistics() -> [BondingConnection]? {
        ristStream?.connectionStatistics()
    }

    func setConnectionPriorities(connectionPriorities: SettingsStreamSrtConnectionPriorities) {
        srtlaClient?.setConnectionPriorities(connectionPriorities: connectionPriorities)
    }

    func setAdaptiveBitrateSettings(settings: AdaptiveBitrateSettings) {
        adaptiveBitrate?.setSettings(settings: settings)
    }

    func stopAllNetStreams() {
        srtStopStream()
        rtmpStopStream()
        ristStopStream()
        whipStopStream()
        mobcamStopStream()
        stopPreviewStream()
        rtmpStreams.removeAll()
        srtStreamNew = nil
        srtStreamOld = nil
        ristStream = nil
        whipStream = nil
        mobcamStream = nil
        processor = nil
    }

    func setNetStream(proto: SettingsStreamProtocol,
                      portrait: Bool,
                      timecodesEnabled: Bool,
                      builtinAudioDelay: Double,
                      attachDefaultAudio: Bool,
                      destinations: [SettingsStreamMultiStreamingDestination],
                      srtImplementation: SettingsStreamSrtImplementation,
                      limitAdaptiveBitrateByTransportBitrate: Bool,
                      colorRange: SettingsStreamColorRange)
    {
        self.srtImplementation = srtImplementation
        self.limitAdaptiveBitrateByTransportBitrate = limitAdaptiveBitrateByTransportBitrate
        processor?.stop()
        stopAllNetStreams()
        let processor = Processor(delegate: self, colorRange: colorRange)
        switch proto {
        case .rtmp:
            rtmpStreams = [RtmpStream(name: "Main",
                                      processor: processor,
                                      delegate: self,
                                      queue: processorControlQueue)]
            for destination in destinations where destination.enabled {
                let rtmpStream = RtmpStream(name: destination.name,
                                            processor: processor,
                                            delegate: self,
                                            queue: processorControlQueue)
                rtmpStream.setUrl(destination.url)
                rtmpStreams.append(rtmpStream)
            }
        case .srt:
            switch srtImplementation {
            case .moblin:
                srtStreamNew = SrtStreamMoblin(
                    processor: processor,
                    timecodesEnabled: timecodesEnabled,
                    delegate: self
                )
            case .official:
                srtStreamOld = SrtStreamOfficial(
                    processor: processor,
                    timecodesEnabled: timecodesEnabled,
                    delegate: self
                )
            }
        case .rist:
            ristStream = RistStream(processor: processor, timecodesEnabled: timecodesEnabled, delegate: self)
        case .whip:
            whipStream = WhipStream(delegate: self)
        case .mobcam:
            mobcamStream = MobcamStream(delegate: self)
        }
        self.processor = processor
        processor.setVideoOrientation(value: portrait ? .portrait : .landscapeRight)
        if attachDefaultAudio {
            attachDefaultAudioDevice(builtinDelay: builtinAudioDelay)
        }
    }

    func getAudioLevel() -> Float {
        currentAudioLevel
    }

    func getNumberOfAudioChannels() -> Int {
        numberOfAudioChannels
    }

    func getAudioSampleRate() -> Double {
        audioSampleRate
    }

    func srtStartStream(
        isSrtla: Bool,
        url: String,
        reconnectTime: Double,
        targetBitrate: UInt32,
        adaptiveBitrateAlgorithm: SettingsStreamSrtAdaptiveBitrateAlgorithm?,
        latency: Int32,
        experimental: Bool,
        overheadBandwidth: Int32,
        maximumBandwidthFollowInput: Bool,
        mpegtsPacketsPerPacket: Int,
        packetPadding: Bool,
        networkInterfaceNames: [SettingsNetworkInterfaceName],
        connectionPriorities: SettingsStreamSrtConnectionPriorities,
        dnsLookupStrategy: SettingsDnsLookupStrategy,
        srtlaImplementation: SettingsStreamSrtlaImplementation
    ) {
        srtUrl = url
        srtInitStream(
            isSrtla: isSrtla,
            targetBitrate: targetBitrate,
            adaptiveBitrateAlgorithm: adaptiveBitrateAlgorithm,
            latency: latency,
            experimental: experimental,
            overheadBandwidth: overheadBandwidth,
            maximumBandwidthFollowInput: maximumBandwidthFollowInput,
            mpegtsPacketsPerPacket: mpegtsPacketsPerPacket,
            packetPadding: packetPadding,
            networkInterfaceNames: networkInterfaceNames,
            connectionPriorities: connectionPriorities,
            srtlaImplementation: srtlaImplementation
        )
        srtlaClient!.start(uri: url, timeout: reconnectTime + 1, dnsLookupStrategy: dnsLookupStrategy)
        srtTransportBitrate = Int64(targetBitrate)
    }

    private func srtInitStream(
        isSrtla: Bool,
        targetBitrate: UInt32,
        adaptiveBitrateAlgorithm: SettingsStreamSrtAdaptiveBitrateAlgorithm?,
        latency: Int32,
        experimental: Bool,
        overheadBandwidth: Int32,
        maximumBandwidthFollowInput: Bool,
        mpegtsPacketsPerPacket: Int,
        packetPadding: Bool,
        networkInterfaceNames: [SettingsNetworkInterfaceName],
        connectionPriorities: SettingsStreamSrtConnectionPriorities,
        srtlaImplementation: SettingsStreamSrtlaImplementation
    ) {
        srtConnected = false
        self.latency = latency
        self.experimental = experimental
        self.overheadBandwidth = overheadBandwidth
        self.maximumBandwidthFollowInput = maximumBandwidthFollowInput
        srtTotalByteCount = 0
        srtPreviousTotalByteCount = 0
        srtDroppedPacketsTotal = 0
        srtlaClient?.stop()
        srtlaClient = SrtlaClient(
            delegate: self,
            passThrough: !isSrtla,
            mpegtsPacketsPerPacket: mpegtsPacketsPerPacket,
            packetPadding: packetPadding,
            networkInterfaceNames: networkInterfaceNames,
            connectionPriorities: connectionPriorities,
            srtImplementation: srtImplementation,
            srtlaImplementation: srtlaImplementation
        )
        srtSetAdaptiveBitrateAlgorithm(
            targetBitrate: targetBitrate,
            adaptiveBitrateAlgorithm: adaptiveBitrateAlgorithm
        )
    }

    func srtStopStream() {
        srtStreamNew?.close()
        srtStreamOld?.close()
        srtlaClient?.stop()
        srtlaClient = nil
        adaptiveBitrate = nil
    }

    func addMoblink(endpoint: NWEndpoint, id: UUID, name: String) {
        srtlaClient?.addMoblink(endpoint: endpoint, id: id, name: name)
        ristStream?.addMoblink(endpoint: endpoint, id: id, name: name)
    }

    func removeMoblink(endpoint: NWEndpoint) {
        srtlaClient?.removeMoblink(endpoint: endpoint)
        ristStream?.removeMoblink(endpoint: endpoint)
    }

    func srtSetAdaptiveBitrateAlgorithm(
        targetBitrate: UInt32,
        adaptiveBitrateAlgorithm: SettingsStreamSrtAdaptiveBitrateAlgorithm?
    ) {
        switch adaptiveBitrateAlgorithm {
        case .fastIrl, .slowIrl, .customIrl:
            adaptiveBitrate = AdaptiveBitrateSrtFight(targetBitrate: targetBitrate, delegate: self)
        case .belabox:
            adaptiveBitrate = AdaptiveBitrateSrtBelabox(targetBitrate: targetBitrate, delegate: self)
        case nil:
            adaptiveBitrate = nil
        }
    }

    func setNetworkInterfaceNames(networkInterfaceNames: [SettingsNetworkInterfaceName]) {
        srtlaClient?.setNetworkInterfaceNames(networkInterfaceNames: networkInterfaceNames)
    }

    func getNumberOfDestinations() -> Int {
        if rtmpStream != nil {
            rtmpStreams.count
        } else {
            1
        }
    }

    func updateAdaptiveBitrate(overlay: Bool, relaxed: Bool) -> ([String], [String])? {
        updateTickCount += 1
        let is200MsTick = updateTickCount % 10 == 0
        if isSrtStreamActive() {
            return updateAdaptiveBitrateSrt(overlay: overlay, relaxed: relaxed, is200MsTick: is200MsTick)
        } else if is200MsTick {
            if let rtmpStream {
                return updateAdaptiveBitrateRtmp(overlay: overlay, rtmpStream: rtmpStream)
            } else if let ristStream {
                return updateAdaptiveBitrateRist(overlay: overlay, ristStream: ristStream)
            }
        }
        return nil
    }

    private func updateAdaptiveBitrateSrt(overlay: Bool, relaxed: Bool,
                                          is200MsTick: Bool) -> ([String], [String])?
    {
        guard srtConnected else {
            return nil
        }
        if adaptiveBitrate is AdaptiveBitrateSrtBelabox {
            return updateAdaptiveBitrateSrtBela(overlay: overlay, relaxed: relaxed, is200MsTick: is200MsTick)
        } else if is200MsTick {
            return updateAdaptiveBitrateSrtFight(overlay: overlay)
        } else {
            return nil
        }
    }

    private func getSrtStats() -> SrtPerformanceData? {
        srtStreamNew?.getPerformanceData() ?? srtStreamOld?.getPerformanceData()
    }

    private func isSrtStreamActive() -> Bool {
        srtStreamNew != nil || srtStreamOld != nil
    }

    private func updateAdaptiveBitrateSrtBela(overlay: Bool,
                                              relaxed: Bool,
                                              is200MsTick: Bool) -> ([String], [String])?
    {
        guard let stats = getSrtStats() else {
            return nil
        }
        srtDroppedPacketsTotal = stats.pktSndDropTotal
        guard let adaptiveBitrate else {
            return nil
        }
        let sndData: Int32? = if let srtStreamOld {
            // This one blocks if srt_connect() has not returned.
            srtStreamOld.getSndData()
        } else {
            stats.pktFlightSize
        }
        guard let sndData else {
            return nil
        }
        adaptiveBitrate.update(stats: StreamStats(
            rttMs: stats.msRtt,
            packetsInFlight: Double(sndData),
            transportBitrate: streamTransportBitrate(),
            latency: latency,
            mbpsSendRate: stats.mbpsSendRate,
            relaxed: relaxed
        ))
        if overlay {
            if is200MsTick {
                belaLinesAndActions = ([
                    """
                    R: \(stats.pktRetransTotal) N: \(stats.pktRecvNakTotal) \
                    D: \(stats.pktSndDropTotal) E: \(numberOfFailedEncodings)
                    """,
                    "msRTT: \(stats.msRtt)",
                    "sndData: \(sndData)",
                    "B: \(adaptiveBitrate.getCurrentBitrateInKbps())",
                    "Bt: \(srtTransportBitrate / 1000)",
                ], adaptiveBitrate.getActionsTaken())
            }
        } else {
            belaLinesAndActions = nil
        }
        return belaLinesAndActions
    }

    private func updateAdaptiveBitrateSrtFight(overlay: Bool) -> ([String], [String])? {
        guard let stats = getSrtStats() else {
            return nil
        }
        srtDroppedPacketsTotal = stats.pktSndDropTotal
        adaptiveBitrate?.update(stats: StreamStats(
            rttMs: stats.msRtt,
            packetsInFlight: Double(stats.pktFlightSize),
            transportBitrate: streamTransportBitrate(),
            latency: latency,
            mbpsSendRate: stats.mbpsSendRate,
            relaxed: false
        ))
        guard overlay else {
            return nil
        }
        if let adaptiveBitrate {
            return ([
                """
                R: \(stats.pktRetransTotal) N: \(stats.pktRecvNakTotal) \
                D: \(stats.pktSndDropTotal) E: \(numberOfFailedEncodings)
                """,
                "msRTT: \(stats.msRtt)",
                """
                pktFlightSize: \(stats.pktFlightSize)   \
                \(adaptiveBitrate.getFastPif())   \
                \(adaptiveBitrate.getSmoothPif())
                """,
                """
                B: \(adaptiveBitrate.getCurrentBitrateInKbps()) /  \
                \(adaptiveBitrate.getCurrentMaximumBitrateInKbps())
                """,
                "Bt: \(srtTransportBitrate / 1000)",
            ], adaptiveBitrate.getActionsTaken())
        } else {
            return ([
                "pktRetransTotal: \(stats.pktRetransTotal)",
                "pktRecvNAKTotal: \(stats.pktRecvNakTotal)",
                "pktSndDropTotal: \(stats.pktSndDropTotal)",
                "msRTT: \(stats.msRtt)",
                "pktFlightSize: \(stats.pktFlightSize)",
                "pktSndBuf: \(stats.pktSndBuf)",
                "Bt: \(srtTransportBitrate / 1000)",
            ], [])
        }
    }

    private func updateAdaptiveBitrateRtmp(overlay: Bool, rtmpStream: RtmpStream) -> ([String], [String])? {
        let stats = rtmpStream.info.stats.value
        adaptiveBitrate?.update(stats: StreamStats(
            rttMs: stats.rttMs,
            packetsInFlight: Double(stats.packetsInFlight),
            transportBitrate: streamTransportBitrate(),
            latency: nil,
            mbpsSendRate: nil,
            relaxed: nil
        ))
        guard overlay else {
            return nil
        }
        if let adaptiveBitrate {
            return ([
                "rttMs: \(stats.rttMs)",
                """
                packetsInFlight: \(stats.packetsInFlight)   \
                \(adaptiveBitrate.getFastPif())   \
                \(adaptiveBitrate.getSmoothPif())
                """,
                """
                B: \(adaptiveBitrate.getCurrentBitrateInKbps()) /  \
                \(adaptiveBitrate.getCurrentMaximumBitrateInKbps())
                """,
            ], adaptiveBitrate.getActionsTaken())
        } else {
            return ([
                "rttMs: \(stats.rttMs)",
                "packetsInFlight: \(stats.packetsInFlight)",
            ], [])
        }
    }

    private func updateAdaptiveBitrateRist(overlay: Bool, ristStream: RistStream) -> ([String], [String])? {
        let stats = ristStream.getStats()
        var rtt = 1000.0
        for stat in stats {
            rtt = min(rtt, Double(stat.rtt))
        }
        adaptiveBitrate?.update(stats: StreamStats(
            rttMs: rtt,
            packetsInFlight: 10,
            transportBitrate: nil,
            latency: nil,
            mbpsSendRate: nil,
            relaxed: false
        ))
        ristStream.updateConnectionsWeights()
        guard overlay else {
            return nil
        }
        if let adaptiveBitrate {
            return ([
                "rttMs: \(rtt)",
                """
                \(adaptiveBitrate.getFastPif())   \
                \(adaptiveBitrate.getSmoothPif())
                """,
                """
                B: \(adaptiveBitrate.getCurrentBitrateInKbps()) /  \
                \(adaptiveBitrate.getCurrentMaximumBitrateInKbps())
                """,
            ], adaptiveBitrate.getActionsTaken())
        } else {
            return ([
                "rttMs: \(rtt)",
            ], [])
        }
    }

    func updateSrtTransportBitrate() {
        srtTotalByteCount = srtlaClient?.getTotalByteCount() ?? 0
        let byteCount = max(srtTotalByteCount - srtPreviousTotalByteCount, 0)
        srtTransportBitrate = Int64(Double(srtTransportBitrate) * 0.7 + Double(8 * byteCount) * 0.3)
        srtPreviousTotalByteCount = srtTotalByteCount
    }

    private func streamTransportBitrate() -> Int64? {
        if !limitAdaptiveBitrateByTransportBitrate {
            nil
        } else if let rtmpStream {
            Int64(8 * rtmpStream.info.bitrateStats.value.latestSpeed)
        } else if isSrtStreamActive() {
            srtTransportBitrate
        } else if ristStream != nil {
            Int64(ristStream?.getSpeed() ?? 0)
        } else if whipStream != nil {
            0
        } else if let mobcamStream {
            Int64(mobcamStream.getSpeed())
        } else {
            0
        }
    }

    func streamTotal() -> Int64 {
        var total: Int64 = 0
        for stream in rtmpStreams {
            total += Int64(stream.info.bitrateStats.value.totalBytes)
        }
        if isSrtStreamActive() {
            return srtTotalByteCount
        }
        if let ristStream {
            return ristStream.getTotalByteCount()
        }
        if let whipStream {
            return whipStream.getTotalByteCount()
        }
        if let mobcamStream {
            return mobcamStream.getTotalByteCount()
        }
        return total
    }

    private func queryContains(queryItems: [URLQueryItem], name: String) -> Bool {
        queryItems.contains(where: { parameter in parameter.name == name })
    }

    private func makeLocalhostSrtUrl(
        url: String,
        port: UInt16,
        latency: Int32,
        overheadBandwidth: Int32,
        maximumBandwidthFollowInput: Bool
    ) -> URL? {
        guard let url = URL(string: url), let localUrl = URL(string: "srt://localhost:\(port)") else {
            return nil
        }
        var urlComponents = URLComponents(url: localUrl, resolvingAgainstBaseURL: false)!
        urlComponents.query = url.query
        var queryItems: [URLQueryItem] = urlComponents.queryItems ?? []
        if !queryContains(queryItems: queryItems, name: "latency") {
            logger.info("Setting SRT latency to \(latency)")
            queryItems.append(URLQueryItem(name: "latency", value: String(latency)))
        }
        if !queryContains(queryItems: queryItems, name: "maxbw"), maximumBandwidthFollowInput {
            logger.info("Setting SRT maxbw to 0 (follows input)")
            queryItems.append(URLQueryItem(name: "maxbw", value: "0"))
        }
        if !queryContains(queryItems: queryItems, name: "oheadbw") {
            logger.info("Setting SRT oheadbw to \(overheadBandwidth)")
            queryItems.append(URLQueryItem(
                name: "oheadbw",
                value: String(overheadBandwidth)
            ))
        }
        urlComponents.queryItems = queryItems
        return urlComponents.url
    }

    func rtmpStartStream(url: String,
                         targetBitrate: UInt32,
                         adaptiveBitrate adaptiveBitrateEnabled: Bool)
    {
        if adaptiveBitrateEnabled {
            adaptiveBitrate = AdaptiveBitrateSrtFight(targetBitrate: targetBitrate,
                                                      delegate: self,
                                                      rttMax: 500,
                                                      pifMax: 100)
        } else {
            adaptiveBitrate = nil
        }
        rtmpStream?.setUrl(url)
        for rtmpStream in rtmpStreams {
            rtmpStream.connect()
        }
    }

    func rtmpStopStream() {
        for rtmpStream in rtmpStreams {
            rtmpStream.disconnect()
        }
        adaptiveBitrate = nil
    }

    func ristStartStream(
        url: String,
        bonding: Bool,
        targetBitrate: UInt32,
        adaptiveBitrate adaptiveBitrateEnabled: Bool
    ) {
        if adaptiveBitrateEnabled {
            adaptiveBitrate = AdaptiveBitrateRistExperiment(
                targetBitrate: targetBitrate,
                delegate: self
            )
        } else {
            adaptiveBitrate = nil
        }
        ristStream?.start(url: url, bonding: bonding)
    }

    func ristStopStream() {
        ristStream?.stop()
    }

    func whipStartStream(url: String,
                         headers: [SettingsHttpHeader],
                         videoCodec: SettingsStreamCodec,
                         audioCodec: SettingsStreamAudioCodec,
                         videoBitrate: Double)
    {
        adaptiveBitrate = nil
        whipStream?.start(url: url,
                          headers: headers,
                          iceServers: [defaultStunServer],
                          videoCodec: videoCodec,
                          audioCodec: audioCodec,
                          videoBitrate: videoBitrate)
    }

    func whipStopStream() {
        whipStream?.stop()
    }

    func mobcamStartStream(port: UInt16, deviceName: String) {
        adaptiveBitrate = nil
        setAllowFrameReordering(value: false)
        mobcamStream?.start(port: port, deviceName: deviceName)
    }

    func mobcamStopStream() {
        mobcamStream?.stop()
    }

    func startPreviewStream(url: String, resolution: SettingsStreamResolution, bitrate: UInt32) {
        previewStreamHandler?.stop()
        previewStreamHandler = PreviewStreamHandler(media: self,
                                                    url: url,
                                                    resolution: resolution,
                                                    bitrate: bitrate)
        previewStreamHandler?.start()
    }

    func stopPreviewStream() {
        previewStreamHandler?.stop()
        previewStreamHandler = nil
    }

    func setTorch(on: Bool) {
        processor?.setTorch(value: on)
    }

    func setTorchLevel(level: Float) {
        processor?.setTorchLevel(value: level)
    }

    func setMute(on: Bool) {
        processor?.setHasAudio(value: !on)
    }

    func setAudioGain(gain: Float) {
        processor?.setAudioGain(gain: gain)
    }

    func setAudioDelay(delay: Double) {
        processor?.setAudioDelay(delay: delay)
    }

    func setAudioMixer(settings: AudioMixerSettings?) {
        processor?.setAudioMixer(settings: settings)
    }

    @MainActor
    func takeAudioMixerStatus() async -> AudioMixerStatus {
        guard let processor else {
            return AudioMixerStatus()
        }
        return await withCheckedContinuation { continuation in
            processor.takeAudioMixerStatus {
                continuation.resume(returning: $0)
            }
        }
    }

    func setMacScreenCaptureMics(targets: [MacScreenCaptureTarget]) {
        processor?.setMacScreenCaptureMics(targets: targets)
    }

    func registerEffect(_ effect: VideoEffect) {
        processor?.registerVideoEffect(effect)
    }

    func registerEffectBack(_ effect: VideoEffect) {
        processor?.registerVideoEffectBack(effect)
    }

    func unregisterEffect(_ effect: VideoEffect) {
        processor?.unregisterVideoEffect(effect)
    }

    func unregisterAllEffects() {
        processor?.unregisterAllVideoEffects()
    }

    func setPendingAfterAttachEffects(effects: [VideoEffect], rotation: Double, mirror: Bool) {
        processor?.setPendingAfterAttachEffects(effects: effects, rotation: rotation, mirror: mirror)
    }

    func usePendingAfterAttachEffects() {
        processor?.usePendingAfterAttachEffects()
    }

    func setScreenPreview(enabled: Bool) {
        processor?.setScreenPreview(enabled: enabled)
    }

    func setShowCameraPreview(_ show: Bool) {
        processor?.setShowCameraPreview(show)
    }

    func setVideoPreviewEnabled(enabled: Bool) {
        processor?.setVideoPreviewEnabled(enabled: enabled)
    }

    func setVideoPreview(cameraId: UUID, drawable: PreviewView) {
        processor?.setVideoPreview(cameraId: cameraId, drawable: drawable)
    }

    func removeAllVideoPreviews() {
        processor?.removeAllVideoPreviews()
    }

    func setLowFpsImage(fps: Float) {
        processor?.setLowFpsImage(fps: fps)
    }

    func setSceneSwitchTransition(sceneSwitchTransition: SceneSwitchTransition) {
        processor?.setSceneSwitchTransition(sceneSwitchTransition: sceneSwitchTransition)
    }

    func setCameraControls(enabled: Bool) {
        processor?.setCameraControls(enabled: enabled)
    }

    func takeSnapshot(age: Float, onComplete: @escaping @MainActor (UIImage, CIImage, CIImage) -> Void) {
        processor?.takeSnapshot(age: age, onComplete: onComplete)
    }

    func takePhoto(flash: Bool) {
        processor?.takePhoto(flash: flash)
    }

    func takeVideoSourceSnapshot(videoSourceId: UUID,
                                 onComplete: @escaping @MainActor (UIImage?) -> Void)
    {
        processor?.takeVideoSourceSnapshot(videoSourceId: videoSourceId, onComplete: onComplete)
    }

    func setCleanRecordings(enabled: Bool) {
        processor?.setCleanRecordings(enabled: enabled)
    }

    func setCleanSnapshots(enabled: Bool) {
        processor?.setCleanSnapshots(enabled: enabled)
    }

    func setCleanExternalDisplay(enabled: Bool) {
        processor?.setCleanExternalDisplay(enabled: enabled)
    }

    func setVideoSize(capture: CGSize, canvas: CGSize, stream: CMVideoDimensions) {
        processor?.setVideoSize(capture: capture, canvas: canvas)
        videoEncoderSettings.videoSize = stream
        commitVideoEncoderSettings()
        canvasSize = canvas
    }

    func getCanvasSize() -> CGSize {
        canvasSize
    }

    func setFps(fps: Int, preferAutoFps: Bool) {
        processor?.setFps(value: Double(fps), preferAutoFps: preferAutoFps)
    }

    func setColorSpace(colorSpace: AVCaptureColorSpace, onComplete: @escaping @MainActor () -> Void) {
        processor?.setColorSpace(colorSpace: colorSpace, onComplete: onComplete)
    }

    private func commitVideoEncoderSettings() {
        processor?.setVideoEncoderSettings(settings: videoEncoderSettings)
    }

    private func commitAudioEncoderSettings() {
        processor?.setAudioEncoderSettings(settings: audioEncoderSettings)
    }

    func updateVideoStreamBitrate(bitrate: UInt32) {
        multiplier ^= 1
        let bitRate = getVideoStreamBitrate(bitrate: bitrate)
        videoEncoderSettings.bitrate = bitRate + multiplier * (bitRate / 10)
        commitVideoEncoderSettings()
    }

    func getVideoStreamBitrate(bitrate: UInt32) -> UInt32 {
        if let adaptiveBitrate {
            adaptiveBitrate.getCurrentBitrate()
        } else {
            bitrate
        }
    }

    func setVideoStreamBitrate(bitrate: UInt32) {
        if let adaptiveBitrate {
            adaptiveBitrate.setTargetBitrate(bitrate: bitrate)
        } else {
            videoEncoderSettings.bitrate = bitrate
            commitVideoEncoderSettings()
        }
    }

    func setVideoStreamRateControl(rateControl: SettingsStreamRateControl) {
        switch rateControl {
        case .abr:
            videoEncoderSettings.rateControl = .abr
        case .cbr:
            videoEncoderSettings.rateControl = .cbr
        case .vbr:
            videoEncoderSettings.rateControl = .vbr
        }
        commitVideoEncoderSettings()
    }

    func setVideoProfile(profile: CFString) {
        videoEncoderSettings.profileLevel = profile as String
        commitVideoEncoderSettings()
    }

    func setAllowFrameReordering(value: Bool) {
        videoEncoderSettings.allowFrameReordering = value
        commitVideoEncoderSettings()
    }

    func setStreamKeyFrameInterval(seconds: Int32) {
        videoEncoderSettings.maxKeyFrameIntervalDuration = seconds
        commitVideoEncoderSettings()
    }

    func setStreamAdaptiveResolution(value: Bool, thresholdsFactor: Double) {
        videoEncoderSettings.adaptiveResolution = value
        videoEncoderSettings.updateAdtaptiveResolutionThresholds(factor: thresholdsFactor)
        commitVideoEncoderSettings()
    }

    func setAudioStreamBitrate(bitrate: Int) {
        audioEncoderSettings.bitrate = bitrate
        commitAudioEncoderSettings()
    }

    func setAudioStreamFormat(format: AudioEncoderSettings.Format) {
        audioEncoderSettings.format = format
        commitAudioEncoderSettings()
    }

    func setAudioChannelsMap(channelsMap: [Int: Int]) {
        audioEncoderSettings.channelsMap = channelsMap
        commitAudioEncoderSettings()
        processor?.setAudioChannelsMap(map: channelsMap)
    }

    func setSpeechToText(enabled: Bool) {
        processor?.setSpeechToText(enabled: enabled)
    }

    func setTalkback(cameraId: UUID?) {
        processor?.setTalkback(cameraId: cameraId)
    }

    func setVideoOrientation(value: AVCaptureVideoOrientation) {
        processor?.setVideoOrientation(value: value)
    }

    func setGraphicsImplementation(_ value: SettingsGraphicsImplementation) {
        processor?.setGraphicsImplementation(value: value)
    }

    func setCameraZoomLevel(device: AVCaptureDevice?, level: Float, rate: Float?) -> Float? {
        guard let device else {
            logger.info("Device not ready to zoom")
            return nil
        }
        let level = level.clamped(to: 1.0 ... Float(device.activeFormat.videoMaxZoomFactor))
        do {
            try device.lockForConfiguration()
            if let rate {
                device.ramp(toVideoZoomFactor: CGFloat(level), withRate: rate)
            } else {
                device.videoZoomFactor = CGFloat(level)
            }
            device.unlockForConfiguration()
        } catch let error as NSError {
            logger.info("While locking device for ramp: \(error)")
        }
        return level
    }

    func stopCameraZoomLevel(device: AVCaptureDevice?) -> Float? {
        guard let device else {
            logger.info("Device not ready to zoom")
            return nil
        }
        do {
            try device.lockForConfiguration()
            device.videoZoomFactor = device.videoZoomFactor
            device.unlockForConfiguration()
        } catch let error as NSError {
            logger.info("While locking device for stop: \(error)")
        }
        return Float(device.videoZoomFactor)
    }

    func attachCamera(params: VideoUnitAttachParams, onSuccess: (@MainActor () -> Void)? = nil) {
        processor?.attachCamera(
            params: params,
            onError: {
                self.delegate.mediaError(error: $0)
            },
            onSuccess: {
                onSuccess?()
            }
        )
    }

    func attachBufferedCamera(
        devices: CaptureDevices,
        builtinDelay: Double,
        cameraPreviewLayers: [AVCaptureVideoPreviewLayer: UUID],
        attachCameraPreview: Bool,
        showCameraPreview: Bool,
        externalDisplayPreview: Bool,
        cameraId: UUID,
        preferredVideoStabilizationMode: AVCaptureVideoStabilizationMode,
        ignoreFramesAfterAttachSeconds: Double,
        fillFrame: Bool,
        isLandscapeStreamAndPortraitUi: Bool,
        forceSceneTransition: Bool,
        macScreenCaptures: [MacScreenCaptureTarget],
        attachPhotoShoot: Bool,
        onSuccess: (@MainActor () -> Void)? = nil
    ) {
        let params = VideoUnitAttachParams(devices: devices,
                                           builtinDelay: builtinDelay,
                                           cameraPreviewLayers: cameraPreviewLayers,
                                           attachCameraPreview: attachCameraPreview,
                                           showCameraPreview: showCameraPreview,
                                           externalDisplayPreview: externalDisplayPreview,
                                           bufferedVideo: cameraId,
                                           preferredVideoStabilizationMode: preferredVideoStabilizationMode,
                                           ignoreFramesAfterAttachSeconds: ignoreFramesAfterAttachSeconds,
                                           fillFrame: fillFrame,
                                           isLandscapeStreamAndPortraitUi: isLandscapeStreamAndPortraitUi,
                                           forceSceneTransition: forceSceneTransition,
                                           macScreenCaptures: macScreenCaptures,
                                           attachPhotoShoot: attachPhotoShoot)
        attachCamera(params: params, onSuccess: onSuccess)
    }

    func attachBufferedAudio(cameraId: UUID?) {
        let params = AudioUnitAttachParams(device: nil,
                                           builtinDelay: 0,
                                           bufferedAudio: cameraId)
        processor?.attachAudio(params: params)
    }

    func addBufferedAudio(cameraId: UUID, name: String, latency: Double) {
        processor?.addBufferedAudio(cameraId: cameraId, name: name, latency: latency)
    }

    func removeBufferedAudio(cameraId: UUID) {
        processor?.removeBufferedAudio(cameraId: cameraId)
    }

    func appendBufferedAudioSampleBuffer(cameraId: UUID, sampleBuffer: CMSampleBuffer) {
        processor?.appendBufferedAudioSampleBuffer(cameraId: cameraId, sampleBuffer)
    }

    func addBufferedVideo(cameraId: UUID, name: String, latency: Double) {
        processor?.addBufferedVideo(cameraId: cameraId, name: name, latency: latency)
    }

    func removeBufferedVideo(cameraId: UUID) {
        processor?.removeBufferedVideo(cameraId: cameraId)
    }

    func appendBufferedVideoSampleBuffer(cameraId: UUID, sampleBuffer: CMSampleBuffer) {
        processor?.appendBufferedVideoSampleBuffer(cameraId: cameraId, sampleBuffer)
    }

    func attachDefaultAudioDevice(builtinDelay: Double) {
        let params = AudioUnitAttachParams(
            device: AVCaptureDevice.default(for: .audio),
            builtinDelay: builtinDelay,
            bufferedAudio: nil
        )
        processor?.attachAudio(params: params) {
            self.delegate.mediaError(error: $0)
        }
    }

    func getProcessor() -> Processor? {
        processor
    }

    func startRecording(
        url: URL?, replay: Bool,
        videoCodec: SettingsStreamCodec,
        videoBitrate: Int?,
        keyFrameInterval: Int?,
        audioBitrate: Int?,
        audioSampleRate: Int,
        hdr: Bool
    ) {
        processor?.startRecording(url: url,
                                  replay: replay,
                                  audioSettings: makeAudioCompressionSettings(audioBitrate: audioBitrate,
                                                                              audioSampleRate: audioSampleRate),
                                  videoSettings: makeVideoCompressionSettings(
                                      videoCodec: videoCodec,
                                      videoBitrate: videoBitrate,
                                      keyFrameInterval: keyFrameInterval,
                                      hdr: hdr
                                  ))
    }

    func setRecordUrl(url: URL?) {
        processor?.setUrl(url: url)
    }

    func setReplayBuffering(enabled: Bool) {
        processor?.setReplayBuffering(enabled: enabled)
    }

    private func makeVideoCompressionSettings(videoCodec: SettingsStreamCodec,
                                              videoBitrate: Int?,
                                              keyFrameInterval: Int?,
                                              hdr: Bool) -> [String: Any]
    {
        let codec = switch videoCodec {
        case .h264avc:
            AVVideoCodecType.h264
        case .h265hevc:
            AVVideoCodecType.hevc
        }
        var settings: [String: Any] = [
            AVVideoCodecKey: codec,
            AVVideoWidthKey: 0,
            AVVideoHeightKey: 0,
        ]
        var compressionProperties: [String: Any] = [:]
        if let videoBitrate {
            compressionProperties[AVVideoAverageBitRateKey] = videoBitrate
        }
        if let keyFrameInterval {
            compressionProperties[AVVideoMaxKeyFrameIntervalDurationKey] = keyFrameInterval
        }
        if videoCodec == .h265hevc, hdr {
            compressionProperties[AVVideoProfileLevelKey] = kVTProfileLevel_HEVC_Main10_AutoLevel
        }
        if !compressionProperties.isEmpty {
            settings[AVVideoCompressionPropertiesKey] = compressionProperties
        }
        return settings
    }

    private func makeAudioCompressionSettings(audioBitrate: Int?, audioSampleRate: Int) -> [String: Any] {
        var settings = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: audioSampleRate,
            AVNumberOfChannelsKey: 0,
        ]
        if let audioBitrate {
            settings[AVEncoderBitRateKey] = audioBitrate
        }
        return settings
    }

    func stopRecording() {
        processor?.stopRecording()
    }
}

extension Media: ProcessorDelegate {
    func streamAudioLevel(audioLevel: Float, numberOfAudioChannels: Int, sampleRate: Double) {
        DispatchQueue.main.async {
            self.currentAudioLevel = audioLevel
            self.numberOfAudioChannels = numberOfAudioChannels
            self.audioSampleRate = sampleRate
        }
    }

    func streamLowFpsImage(lowFpsImage: Data?, frameNumber: UInt64) {
        delegate.mediaOnLowFpsImage(lowFpsImage, frameNumber)
    }

    func streamVideoAttachCameraError() {
        delegate.mediaOnAttachCameraError()
    }

    func streamVideoCaptureSessionError(_ message: String) {
        delegate.mediaOnCaptureSessionError(message)
    }

    func streamVideoBufferedVideoReady(cameraId: UUID) {
        delegate.mediaOnBufferedVideoReady(cameraId: cameraId)
    }

    func streamVideoBufferedVideoRemoved(cameraId: UUID) {
        delegate.mediaOnBufferedVideoRemoved(cameraId: cameraId)
    }

    func streamVideoBufferedVideoSize(cameraId: UUID, size: CGSize) {
        delegate.mediaOnBufferedVideoSize(cameraId: cameraId, size: size)
    }

    func streamVideoEncoderResolution(resolution: CGSize) {
        delegate.mediaOnEncoderResolutionChanged(resolution: resolution)
    }

    func streamAudio(sampleBuffer: CMSampleBuffer) {
        delegate.mediaOnAudioBuffer(sampleBuffer)
    }

    func streamRecorderInitSegment(data: Data) {
        delegate.mediaOnRecorderInitSegment(data: data)
    }

    func streamRecorderDataSegment(segment: RecorderDataSegment) {
        delegate.mediaOnRecorderDataSegment(segment: segment)
    }

    func streamRecorderFinished() {
        delegate.mediaOnRecorderFinished()
    }

    func streamNoTorch() {
        delegate.mediaOnNoTorch()
    }

    func streamPhotoTaken() {
        delegate.mediaOnPhotoTaken()
    }

    func streamVideoFps(fps: Int) {
        delegate.mediaOnFps(fps: fps)
    }

    func streamSetZoomX(x: Float) {
        delegate.mediaSetZoomX(x: x)
    }

    func streamSetExposureBias(bias: Float) {
        delegate.mediaSetExposureBias(bias: bias)
    }

    func streamSelectedFps(auto: Bool) {
        delegate.mediaSelectedFps(auto: auto)
    }
}

extension Media: SrtlaDelegate {
    func srtlaReady(port: UInt16) {
        processorControlQueue.async { [self] in
            if srtStreamOld != nil {
                do {
                    try srtStreamOld?.open(makeLocalhostSrtUrl(
                        url: srtUrl,
                        port: port,
                        latency: latency,
                        overheadBandwidth: overheadBandwidth,
                        maximumBandwidthFollowInput: maximumBandwidthFollowInput
                    )) { [weak self] data in
                        guard let self else {
                            return false
                        }
                        if let srtla = srtlaClient {
                            srtlaClientQueue.async {
                                srtla.handleLocalPacket(packet: data)
                            }
                        }
                        return true
                    }
                    DispatchQueue.main.async {
                        self.srtConnected = true
                        self.delegate.mediaOnSrtConnected()
                    }
                } catch {
                    let error = "\(error)"
                    let message = String(localized: "SRT connect failed with: \(error)")
                    DispatchQueue.main.async {
                        self.delegate.mediaOnSrtDisconnected(message)
                    }
                }
            } else {
                srtStreamNew?.open(streamId: extractSrtStreamId(url: srtUrl),
                                   latency: UInt16(clamping: latency),
                                   experimental: experimental)
            }
        }
    }

    func srtlaError(message: String) {
        logger.info("stream: SRT error: \(message)")
        delegate.mediaOnSrtDisconnected(String(localized: "SRT error: \(message)"))
    }

    func srtlaReceivedPacket(packet: Data) {
        srtStreamNew?.inputPacket(packet: packet)
    }

    func moblinkStreamerDestinationAddress(address: String, port: UInt16) {
        delegate.mediaMoblinkStreamerDestinationAddress(address: address, port: port)
    }

    func moblinkStreamerRestartTunnel(relayId: UUID) {
        delegate.mediaMoblinkStreamerRestartTunnel(relayId: relayId)
    }
}

extension Media: AdaptiveBitrateDelegate {
    func adaptiveBitrateSetVideoStreamBitrate(bitrate: UInt32) {
        videoEncoderSettings.bitrate = bitrate
        commitVideoEncoderSettings()
    }
}

extension Media: RistStreamDelegate {
    func ristStreamOnConnected() {
        delegate.mediaOnRistConnected()
    }

    func ristStreamOnDisconnected() {
        delegate.mediaOnRistDisconnected()
    }

    func ristStreamRelayDestinationAddress(address: String, port: UInt16) {
        delegate.mediaMoblinkStreamerDestinationAddress(address: address, port: port)
    }
}

extension Media: SrtStreamMoblinDelegate {
    func srtStreamMoblinConnected() {
        DispatchQueue.main.async {
            self.srtConnected = true
            self.delegate.mediaOnSrtConnected()
        }
    }

    func srtStreamMoblinDisconnected() {
        DispatchQueue.main.async {
            self.srtConnected = false
        }
        srtlaError(message: String(localized: "SRT disconnected"))
    }

    func srtStreamMoblinOutput(packet: Data) {
        srtlaClient?.handleLocalPacket(packet: packet)
    }
}

extension Media: SrtStreamOfficialDelegate {
    func srtStreamOfficialError() {
        DispatchQueue.main.async {
            self.srtConnected = false
        }
        srtlaError(message: String(localized: "SRT disconnected"))
    }
}

extension Media: RtmpStreamDelegate {
    func rtmpStreamDisconnected(_ rtmpStream: RtmpStream, reason: RtmpDisconnectReason) {
        DispatchQueue.main.async {
            if rtmpStream === self.rtmpStream {
                self.delegate.mediaOnRtmpDisconnected(reason)
            } else {
                self.delegate.mediaOnRtmpDestinationDisconnected(rtmpStream.name)
                rtmpStream.reconnectSoon()
            }
        }
    }

    func rtmpStreamConnected(_ rtmpStream: RtmpStream) {
        DispatchQueue.main.async {
            if rtmpStream === self.rtmpStream {
                self.delegate.mediaOnRtmpConnected()
            } else {
                self.delegate.mediaOnRtmpDestinationConnected(rtmpStream.name)
            }
        }
    }
}

extension Media: WhipStreamDelegate {
    func whipStreamOnConnected() {
        delegate.mediaOnWhipConnected()
    }

    func whipStreamOnDisconnected(reason: String) {
        delegate.mediaOnWhipDisconnected(reason)
    }

    func whipStreamPerform(request: URLRequest,
                           queue: DispatchQueue,
                           completion: (@Sendable (Data?, URLResponse?, (any Error)?) -> Void)?)
    {
        delegate.mediaOnWhipPerform(request: request, queue: queue, completion: completion)
    }

    func whipStreamStartEncoding(_ delegate: any AudioEncoderDelegate & VideoEncoderDelegate) {
        nonisolated(unsafe) let delegate = delegate
        processorPipelineQueue.async {
            self.processor?.startEncoding(delegate)
        }
    }

    func whipStreamStopEncoding(_ delegate: any AudioEncoderDelegate & VideoEncoderDelegate) {
        nonisolated(unsafe) let delegate = delegate
        processorPipelineQueue.async {
            self.processor?.stopEncoding(delegate)
        }
    }
}

extension Media: MobcamStreamDelegate {
    func mobcamStreamOnConnected() {
        delegate.mediaOnMobcamConnected()
    }

    func mobcamStreamOnDisconnected(reason: String) {
        delegate.mediaOnMobcamDisconnected(reason)
    }

    func mobcamStreamStartEncoding(_ delegate: any AudioEncoderDelegate & VideoEncoderDelegate) {
        nonisolated(unsafe) let delegate = delegate
        processorPipelineQueue.async {
            self.processor?.startEncoding(delegate)
        }
    }

    func mobcamStreamStopEncoding(_ delegate: any AudioEncoderDelegate & VideoEncoderDelegate) {
        nonisolated(unsafe) let delegate = delegate
        processorPipelineQueue.async {
            self.processor?.stopEncoding(delegate)
        }
    }
}

private final class PreviewStreamHandler: @unchecked Sendable {
    private let media: Media
    private let url: String
    private let resolution: SettingsStreamResolution
    private let bitrate: UInt32
    private var previewStream: WhipStream?
    private let reconnectTimer = SimpleTimer(queue: .main)

    init(media: Media, url: String, resolution: SettingsStreamResolution, bitrate: UInt32) {
        self.media = media
        self.url = url
        self.resolution = resolution
        self.bitrate = bitrate
    }

    func start() {
        stop()
        previewStream = WhipStream(delegate: self)
        previewStream?.start(
            url: url,
            headers: [],
            iceServers: [defaultStunServer],
            videoCodec: .h264avc,
            audioCodec: .opus,
            videoBitrate: Double(bitrate)
        )
    }

    func stop() {
        reconnectTimer.stop()
        previewStream?.stop()
        previewStream = nil
    }

    private func reconnectSoon(reason: String) {
        reconnectTimer.startSingleShot(timeout: 5) { [weak self] in
            guard let self else {
                return
            }
            logger.info("preview-stream: Reconnecting due to: \(reason)")
            start()
        }
    }
}

extension PreviewStreamHandler: WhipStreamDelegate {
    func whipStreamOnConnected() {}

    func whipStreamOnDisconnected(reason: String) {
        DispatchQueue.main.async {
            self.reconnectSoon(reason: reason)
        }
    }

    func whipStreamPerform(request: URLRequest,
                           queue: DispatchQueue,
                           completion: (@Sendable (Data?, URLResponse?, (any Error)?) -> Void)?)
    {
        media.delegate.mediaOnWhipPerform(request: request, queue: queue, completion: completion)
    }

    func whipStreamStartEncoding(_ delegate: any AudioEncoderDelegate & VideoEncoderDelegate) {
        var videoSettings = VideoEncoderSettings()
        videoSettings.videoSize = resolution.dimensions(portrait: false)
        videoSettings.bitrate = bitrate
        videoSettings.profileLevel = kVTProfileLevel_H264_Baseline_AutoLevel as String
        var audioSettings = AudioEncoderSettings()
        audioSettings.bitrate = 64000
        audioSettings.format = .opus
        media.processor?.startPreviewEncoding(delegate, videoSettings, audioSettings)
    }

    func whipStreamStopEncoding(_: any AudioEncoderDelegate & VideoEncoderDelegate) {
        media.processor?.stopPreviewEncoding()
    }
}
