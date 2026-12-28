import AVFoundation
import Network

private let mobcamIngestClientQueue = DispatchQueue(label: "com.eerimoq.moblin.mobcam-ingest-client",
                                                    qos: .userInteractive)

protocol MobcamIngestClientDelegate: AnyObject {
    func mobcamIngestClientConnected(cameraId: UUID, serial: String, deviceName: String)
    func mobcamIngestClientDisconnected(cameraId: UUID)
    func mobcamIngestClientOnVideoBuffer(cameraId: UUID, _ sampleBuffer: CMSampleBuffer)
    func mobcamIngestClientOnAudioBuffer(cameraId: UUID, _ sampleBuffer: CMSampleBuffer)
}

private class MobcamIngestAudioDecoder {
    private let compressedBuffer: AVAudioCompressedBuffer
    private let pcmBuffer: AVAudioPCMBuffer
    private let converter: AVAudioConverter

    init?(config: MobcamStreamAudioConfig) {
        var streamDescription: AudioStreamBasicDescription
        switch config.codec {
        case .aac:
            guard let aacConfig = MpegTsAudioConfig(data: [UInt8](config.configurationRecord)) else {
                return nil
            }
            streamDescription = aacConfig.audioStreamBasicDescription()
        case .opus:
            streamDescription = AudioStreamBasicDescription(
                mSampleRate: Double(config.sampleRate),
                mFormatID: kAudioFormatOpus,
                mFormatFlags: 0,
                mBytesPerPacket: 0,
                mFramesPerPacket: 960,
                mBytesPerFrame: 0,
                mChannelsPerFrame: UInt32(config.channels),
                mBitsPerChannel: 0,
                mReserved: 0
            )
        }
        guard let compressedFormat = AVAudioFormat(streamDescription: &streamDescription),
              let pcmFormat = AVAudioFormat(commonFormat: .pcmFormatInt16,
                                            sampleRate: compressedFormat.sampleRate,
                                            channels: compressedFormat.channelCount,
                                            interleaved: true),
              let pcmBuffer = AVAudioPCMBuffer(pcmFormat: pcmFormat, frameCapacity: 1024),
              let converter = AVAudioConverter(from: compressedFormat, to: pcmFormat)
        else {
            return nil
        }
        compressedBuffer = AVAudioCompressedBuffer(
            format: compressedFormat,
            packetCapacity: 1,
            maximumPacketSize: 4096 * Int(compressedFormat.channelCount)
        )
        self.pcmBuffer = pcmBuffer
        self.converter = converter
    }

    func decode(unit: Data, presentationTimeStamp: CMTime) -> CMSampleBuffer? {
        let length = unit.count
        guard length > 0, length <= compressedBuffer.maximumPacketSize else {
            return nil
        }
        unit.withUnsafeBytes { buffer in
            guard let baseAddress = buffer.baseAddress else {
                return
            }
            compressedBuffer.packetDescriptions?.pointee = AudioStreamPacketDescription(
                mStartOffset: 0,
                mVariableFramesInPacket: 0,
                mDataByteSize: UInt32(length)
            )
            compressedBuffer.packetCount = 1
            compressedBuffer.byteLength = UInt32(length)
            compressedBuffer.data.copyMemory(from: baseAddress, byteCount: length)
        }
        var error: NSError?
        converter.convert(to: pcmBuffer, error: &error) { _, inputStatus in
            inputStatus.pointee = .haveData
            return self.compressedBuffer
        }
        if let error {
            logger.info("mobcam-ingest-client: Audio decode error: \(error)")
            return nil
        }
        return pcmBuffer.makeSampleBuffer(presentationTimeStamp)
    }
}

class MobcamIngestClient: @unchecked Sendable {
    private let cameraId: UUID
    private let serial: String
    private let port: UInt16
    private let latency: Double
    private let softwareDecoding: Bool
    private let colorRange: SettingsStreamColorRange
    private weak let delegate: (any MobcamIngestClientDelegate)?
    private var started = false
    private var usbmux: UsbmuxClient?
    private var connection: NWConnection?
    private var reader = MobcamStreamMessageReader()
    private var connectedSerial: String?
    private var isConnected = false
    private let reconnectTimer = SimpleTimer(queue: mobcamIngestClientQueue)
    private var bitrateStats = BitrateStats()
    private var videoDecoder: VideoDecoder?
    private var videoFormatDescription: CMFormatDescription?
    private var audioDecoder: MobcamIngestAudioDecoder?
    private var basePresentationTimeStamp: Double?
    private var firstReceivedPresentationTimeStamp: UInt64 = 0

    init(cameraId: UUID,
         serial: String,
         port: UInt16,
         latency: Double,
         softwareDecoding: Bool,
         colorRange: SettingsStreamColorRange,
         delegate: any MobcamIngestClientDelegate)
    {
        self.cameraId = cameraId
        self.serial = serial
        self.port = port
        self.latency = latency
        self.softwareDecoding = softwareDecoding
        self.colorRange = colorRange
        self.delegate = delegate
    }

    func start() {
        logger.debug("mobcam-ingest-client: Start")
        mobcamIngestClientQueue.async {
            self.started = true
            self.startInternal()
        }
    }

    func stop() {
        logger.debug("mobcam-ingest-client: Stop")
        mobcamIngestClientQueue.async {
            self.started = false
            self.stopInternal()
        }
    }

    func updateStats() -> BitrateStatsInstant {
        mobcamIngestClientQueue.sync {
            bitrateStats.update()
        }
    }

    private func startInternal() {
        guard started else {
            return
        }
        stopInternal()
        let usbmux = UsbmuxClient(queue: mobcamIngestClientQueue)
        self.usbmux = usbmux
        usbmux.start(onReady: { [weak self] in
            self?.listDevices(usbmux: usbmux)
        }, onFailed: { [weak self] in
            self?.reconnectSoon(usbmux: usbmux)
        })
    }

    private func stopInternal() {
        reconnectTimer.stop()
        usbmux?.cancel()
        usbmux = nil
        connection?.stateUpdateHandler = nil
        connection?.cancel()
        connection = nil
        reader = MobcamStreamMessageReader()
        connectedSerial = nil
        videoDecoder?.stopRunning()
        videoDecoder = nil
        videoFormatDescription = nil
        audioDecoder = nil
        basePresentationTimeStamp = nil
        if isConnected {
            isConnected = false
            delegate?.mobcamIngestClientDisconnected(cameraId: cameraId)
        }
    }

    private func reconnectSoon(usbmux: UsbmuxClient?) {
        guard usbmux === self.usbmux else {
            return
        }
        reconnectSoon()
    }

    private func reconnectSoon() {
        stopInternal()
        reconnectTimer.startSingleShot(timeout: 3) { [weak self] in
            self?.startInternal()
        }
    }

    private func listDevices(usbmux: UsbmuxClient) {
        guard usbmux === self.usbmux else {
            return
        }
        usbmux.request(createUsbmuxRequest(messageType: "ListDevices")) { [weak self] reply in
            self?.handleListDevicesReply(usbmux: usbmux, reply: reply)
        }
    }

    private func handleListDevicesReply(usbmux: UsbmuxClient, reply: [String: Any]) {
        guard usbmux === self.usbmux else {
            return
        }
        usbmux.cancel()
        let device = parseUsbmuxDeviceList(reply: reply).first { device in
            serial.isEmpty || device.serial == serial
        }
        guard let device else {
            reconnectSoon()
            return
        }
        let connectUsbmux = UsbmuxClient(queue: mobcamIngestClientQueue)
        self.usbmux = connectUsbmux
        connectUsbmux.start(onReady: { [weak self] in
            self?.connectToDevice(usbmux: connectUsbmux, device: device)
        }, onFailed: { [weak self] in
            self?.reconnectSoon(usbmux: connectUsbmux)
        })
    }

    private func connectToDevice(usbmux: UsbmuxClient, device: UsbmuxDevice) {
        guard usbmux === self.usbmux else {
            return
        }
        usbmux.request(createUsbmuxConnectRequest(
            deviceId: device.deviceId,
            port: port
        )) { [weak self] reply in
            self?.handleConnectReply(usbmux: usbmux, device: device, reply: reply)
        }
    }

    private func handleConnectReply(usbmux: UsbmuxClient, device: UsbmuxDevice, reply: [String: Any]) {
        guard usbmux === self.usbmux else {
            return
        }
        guard isUsbmuxReplySuccess(reply: reply) else {
            reconnectSoon()
            return
        }
        self.usbmux = nil
        let connection = usbmux.takeConnection()
        self.connection = connection
        connectedSerial = device.serial
        connection.stateUpdateHandler = { [weak self] state in
            switch state {
            case .waiting, .failed:
                self?.reconnectSoon(connection: connection)
            default:
                break
            }
        }
        connection.send(content: packMobcamStreamHostHello(), completion: .idempotent)
        receive(connection: connection)
    }

    private func reconnectSoon(connection: NWConnection) {
        guard connection === self.connection else {
            return
        }
        reconnectSoon()
    }

    private func receive(connection: NWConnection) {
        connection
            .receive(minimumIncompleteLength: 1,
                     maximumLength: 65536)
            { [weak self] data, _, isComplete, error in
                guard let self, connection === self.connection else {
                    return
                }
                if let data, !data.isEmpty {
                    bitrateStats.add(bytesTransferred: data.count)
                    reader.append(data)
                    do {
                        while let (type, payload) = try reader.read() {
                            try handleMessage(type: type, payload: payload)
                        }
                    } catch {
                        logger.info("mobcam-ingest-client: Error: \(error)")
                        reconnectSoon()
                        return
                    }
                }
                if isComplete || error != nil {
                    reconnectSoon()
                    return
                }
                receive(connection: connection)
            }
    }

    private func handleMessage(type: MobcamStreamMessageType, payload: Data) throws {
        switch type {
        case .hostHello:
            break
        case .deviceHello:
            try handleDeviceHello(payload: payload)
        case .videoConfig:
            try handleVideoConfig(payload: payload)
        case .videoFrame:
            try handleVideoFrame(payload: payload)
        case .audioConfig:
            try handleAudioConfig(payload: payload)
        case .audioFrame:
            try handleAudioFrame(payload: payload)
        }
    }

    private func handleDeviceHello(payload: Data) throws {
        let info = try unpackMobcamStreamDeviceHello(payload)
        logger.info("mobcam-ingest-client: Connected to \(info.name) (Moblin \(info.version))")
        guard !isConnected, let connectedSerial else {
            return
        }
        isConnected = true
        delegate?.mobcamIngestClientConnected(
            cameraId: cameraId,
            serial: connectedSerial,
            deviceName: info.name
        )
    }

    private func handleVideoConfig(payload: Data) throws {
        let config = try unpackMobcamStreamVideoConfig(payload)
        var formatDescription: CMFormatDescription?
        let status = switch config.codec {
        case .h264:
            MpegTsVideoConfigAvc(avcC: config.configurationRecord).makeFormatDescription(&formatDescription)
        case .hevc:
            MpegTsVideoConfigHevc(hvcC: config.configurationRecord).makeFormatDescription(&formatDescription)
        }
        guard status == noErr, let formatDescription else {
            throw "Video format description error \(status)"
        }
        videoDecoder?.stopRunning()
        let videoDecoder = VideoDecoder(name: "mobcam-ingest-client",
                                        lockQueue: mobcamIngestClientQueue,
                                        softwareDecoding: softwareDecoding,
                                        colorRange: colorRange)
        videoDecoder.delegate = self
        videoDecoder.startRunning(formatDescription: formatDescription)
        self.videoDecoder = videoDecoder
        videoFormatDescription = formatDescription
    }

    private func handleVideoFrame(payload: Data) throws {
        let frame = try unpackMobcamStreamVideoFrame(payload)
        guard isConnected, let videoDecoder, let videoFormatDescription else {
            return
        }
        var timing = CMSampleTimingInfo(
            duration: .invalid,
            presentationTimeStamp: makePresentationTimeStamp(frame.presentationTimeStamp),
            decodeTimeStamp: .invalid
        )
        let blockBuffer = frame.units.makeBlockBuffer()
        var sampleBuffer: CMSampleBuffer?
        var sampleSize = blockBuffer?.dataLength ?? 0
        guard CMSampleBufferCreate(
            allocator: kCFAllocatorDefault,
            dataBuffer: blockBuffer,
            dataReady: true,
            makeDataReadyCallback: nil,
            refcon: nil,
            formatDescription: videoFormatDescription,
            sampleCount: 1,
            sampleTimingEntryCount: 1,
            sampleTimingArray: &timing,
            sampleSizeEntryCount: 1,
            sampleSizeArray: &sampleSize,
            sampleBufferOut: &sampleBuffer
        ) == noErr, let sampleBuffer else {
            return
        }
        sampleBuffer.setIsSync(frame.isSync)
        videoDecoder.decodeSampleBuffer(sampleBuffer)
    }

    private func handleAudioConfig(payload: Data) throws {
        let config = try unpackMobcamStreamAudioConfig(payload)
        audioDecoder = MobcamIngestAudioDecoder(config: config)
        if audioDecoder == nil {
            logger.info("mobcam-ingest-client: Failed to create audio decoder")
        }
    }

    private func handleAudioFrame(payload: Data) throws {
        let frame = try unpackMobcamStreamAudioFrame(payload)
        guard isConnected, let audioDecoder else {
            return
        }
        let presentationTimeStamp = makePresentationTimeStamp(frame.presentationTimeStamp)
        guard let sampleBuffer = audioDecoder.decode(unit: frame.unit,
                                                     presentationTimeStamp: presentationTimeStamp)
        else {
            return
        }
        delegate?.mobcamIngestClientOnAudioBuffer(cameraId: cameraId, sampleBuffer)
    }

    private func makePresentationTimeStamp(_ receivedPresentationTimeStamp: UInt64) -> CMTime {
        if basePresentationTimeStamp == nil {
            basePresentationTimeStamp = currentPresentationTimeStamp().seconds + latency
            firstReceivedPresentationTimeStamp = receivedPresentationTimeStamp
        }
        let offset =
            Double(Int64(bitPattern: receivedPresentationTimeStamp &- firstReceivedPresentationTimeStamp))
        return CMTime(seconds: basePresentationTimeStamp! + offset / 1_000_000)
    }
}

extension MobcamIngestClient: VideoDecoderDelegate {
    func videoDecoderOutputSampleBuffer(_: VideoDecoder, _ sampleBuffer: CMSampleBuffer) {
        delegate?.mobcamIngestClientOnVideoBuffer(cameraId: cameraId, sampleBuffer)
    }
}
