// SRTLA is a bonding protocol on top of SRT.
// Designed by rationalsa for the BELABOX project.
// https://github.com/BELABOX/srtla

import Foundation
import Network

private let connectionReceiveBatchSize = 25

private enum State {
    case idle
    case socketConnecting
    case shouldSendRegisterRequest
    case waitForRegisterResponse
    case registered
}

private let windowDefault = 20
private let windowMinimum = 1
private let windowMaximum = 60
private let windowStableMinimum = 10
private let windowStableMaximum = 20
private let windowMultiply = 1000
private let windowDecrement = 100
private let windowIncrement = 30

protocol RemoteConnectionDelegate: AnyObject {
    func remoteConnectionOnSocketConnected(connection: RemoteConnection)
    func remoteConnectionOnRegNgp(connection: RemoteConnection)
    func remoteConnectionOnReg2(groupId: Data)
    func remoteConnectionOnRegistered()
    func remoteConnectionPacketHandler(packet: Data)
    func remoteConnectionOnSrtAck(number: UInt32, sn: UInt32) -> Bool
    func remoteConnectionOnSrtNak(sn: UInt32)
    func remoteConnectionOnSrtlaAck(sn: UInt32)
    func remoteConnectionOnMoblinkReconnect(connection: RemoteConnection)
}

protocol SrtlaConnectTimer {
    func startSingleShot(timeout: Double, handler: @escaping @Sendable () -> Void)
    func stop()
}

extension SimpleTimer: SrtlaConnectTimer {}

struct SrtlaReconnectState {
    let noDataStops: Int
    let deadline: ContinuousClock.Instant?
}

class RemoteConnection: @unchecked Sendable {
    var type: NWInterface.InterfaceType?
    private(set) var connection: NWConnection? {
        didSet {
            oldValue?.stateUpdateHandler = nil
            oldValue?.forceCancel()
        }
    }

    private let connectTimer: any SrtlaConnectTimer
    private var keepaliveTimer = SimpleTimer(queue: srtlaClientQueue)
    private var latestReceivedTime = ContinuousClock.now
    private var pendingReconnect: (deadline: ContinuousClock.Instant, restartTunnel: Bool)?
    private var recovery = SrtlaLinkRecovery()
    private let probeHistoryAge = Duration.seconds(10)
    private var probationProbeSequences: [UInt32: ContinuousClock.Instant] = [:]
    private var packetsInFlight: Set<UInt32> = []
    private var nakedPacketsInFlightCount = 0
    private var windowSize: Int = 0
    private var hasFullGroupId: Bool = false
    private var groupId = Data()
    private var priority: Float
    private var state = State.idle {
        didSet {
            logger.debug("srtla: \(typeString): State \(oldValue) -> \(state)")
        }
    }

    private var keepAliveSendBaseTime = ContinuousClock.now
    var rtt: Int = 0
    let interface: NWInterface?
    private var dataPacketsToSend: [Data] = []
    private var totalDataSentByteCount: UInt64 = 0

    private var nullPacket: Data = {
        var packet = Data(count: MpegTsPacket.size)
        packet
            .setUInt32Be(value: (UInt32(MpegTsPacket.syncByte) << 24) | (UInt32(0x1FFF) << 8) |
                (UInt32(0x1) << 4))
        return packet
    }()

    private(set) var destinationHost: NWEndpoint.Host?
    private(set) var destinationPort: NWEndpoint.Port?
    private let mpegtsPacketsPerPacket: Int
    private let packetPadding: Bool
    var typeString: String {
        switch type {
        case .wifi:
            "WiFi"
        case .wiredEthernet:
            networkInterfaces.names[interface?.name ?? ""] ?? interface?.name ?? "Ethernet"
        case .cellular:
            "Cellular"
        default:
            relayName ?? "Any"
        }
    }

    let relayId: UUID?
    private let relayName: String?

    weak var delegate: (any RemoteConnectionDelegate)?
    private var networkInterfaces: SrtlaNetworkInterfaces

    init(
        type: NWInterface.InterfaceType?,
        mpegtsPacketsPerPacket: Int,
        packetPadding: Bool,
        interface: NWInterface?,
        networkInterfaces: SrtlaNetworkInterfaces,
        priority: Float,
        relayId: UUID? = nil,
        relayName: String? = nil,
        connectTimer: any SrtlaConnectTimer = SimpleTimer(queue: srtlaClientQueue)
    ) {
        self.connectTimer = connectTimer
        self.type = type
        self.mpegtsPacketsPerPacket = mpegtsPacketsPerPacket
        self.packetPadding = packetPadding
        self.interface = interface
        self.networkInterfaces = networkInterfaces
        self.priority = priority
        self.relayId = relayId
        self.relayName = relayName
    }

    deinit {
        logger.debug("srtla: \(typeString): deinit remote connection")
    }

    func setPriority(priority: Float) {
        self.priority = priority
    }

    func start(
        host: NWEndpoint.Host,
        port: NWEndpoint.Port,
        reconnectState: SrtlaReconnectState? = nil,
        now: ContinuousClock.Instant = .now
    ) {
        destinationHost = host
        destinationPort = port
        if let reconnectState {
            recovery = SrtlaLinkRecovery(noDataStops: reconnectState.noDataStops)
            if let deadline = reconnectState.deadline, deadline > now {
                scheduleReconnect(deadline: deadline, now: now, restartTunnel: false)
                return
            }
        }
        startInternal()
    }

    func startInternal() {
        guard state == .idle, let destinationHost, let destinationPort else {
            return
        }
        logger.info("srtla: \(typeString): Start with destination \(destinationHost):\(destinationPort)")
        let params = NWParameters(dtls: .none)
        params.prohibitExpensivePaths = false
        params.requiredInterface = interface
        let socket = NWConnection(host: destinationHost, port: destinationPort, using: params)
        connection = socket
        pendingReconnect = nil
        recovery.startSocket()
        probationProbeSequences.removeAll()
        socket.stateUpdateHandler = { [weak self, weak socket] state in
            guard let self, let socket, connection === socket else {
                return
            }
            handleStateUpdate(to: state)
        }
        socket.start(queue: srtlaClientQueue)
        receivePackets()
        state = .socketConnecting
    }

    func stop(reason: String) {
        let sent = sizeFormatter.string(fromByteCount: Int64(totalDataSentByteCount))
        logger.debug("srtla: \(typeString): Stop with reason: \(reason) (\(sent) sent)")
        pendingReconnect = nil
        connection?.forceCancel()
        connection = nil
        dataPacketsToSend.removeAll()
        cancelAllTimers()
        state = .idle
    }

    func resumeReconnect() {
        guard waitingToReconnect, isEnabled() else {
            return
        }
        finishReconnect()
    }

    var waitingToReconnect: Bool {
        pendingReconnect != nil
    }

    var reconnectState: SrtlaReconnectState {
        SrtlaReconnectState(noDataStops: recovery.noDataStops, deadline: pendingReconnect?.deadline)
    }

    var hasDeliveredData: Bool {
        type == nil || recovery.hasDelivered
    }

    func sendProbationProbe(packet: Data, now: ContinuousClock.Instant) {
        guard type != nil, score() >= 0, !hasDeliveredData, recovery.takeProbe(now: now) else {
            return
        }
        sendProbationDataPacket(packet: packet, now: now)
    }

    func sendProbationDataPacket(packet: Data, now: ContinuousClock.Instant) {
        if probationProbeSequences.count >= 512 {
            let cutoff = now - probeHistoryAge
            probationProbeSequences = probationProbeSequences.filter { $0.value >= cutoff }
        }
        probationProbeSequences[getSrtSequenceNumber(packet: packet)] = now
        sendPacket(packet: packet, probationProbe: true)
    }

    func score() -> Int {
        guard state == .registered else {
            return -1
        }
        if type == nil {
            return 1
        } else if priority == 0 {
            return -1
        } else {
            let score = windowSize / (packetsInFlightCount() + 1)
            if windowSize > windowStableMaximum * windowMultiply {
                return Int(Float(score) * priority)
            } else if windowSize > windowStableMinimum * windowMultiply {
                var factor = Float(windowSize - windowStableMinimum * windowMultiply)
                factor /= Float((windowStableMaximum - windowStableMinimum) * windowMultiply)
                let scaledPriority = 1 + (priority - 1) * factor
                return Int(Float(score) * scaledPriority)
            } else {
                return score
            }
        }
    }

    func isEnabled() -> Bool {
        priority > 0
    }

    func sendSrtPacket(packet: Data) {
        sendPacket(packet: packet)
    }

    func flushDataPackets() {
        if !dataPacketsToSend.isEmpty {
            sendDataPackets()
        }
    }

    func probe() {
        groupId = Data.random(length: 256)
        sendSrtlaReg2()
    }

    func register(groupId: Data) {
        self.groupId = groupId
        hasFullGroupId = true
        if state == .shouldSendRegisterRequest {
            sendSrtlaReg2()
            state = .waitForRegisterResponse
        }
    }

    func sendSrtlaReg1() {
        logger.debug("srtla: \(typeString): Sending reg 1 (create group)")
        groupId = Data.random(length: 256)
        var packet = createSrtlaPacket(type: .reg1, length: srtControlTypeSize + groupId.count)
        packet[srtControlTypeSize...] = groupId
        sendPacket(packet: packet)
    }

    func handleSrtAckSn(sn ackSn: UInt32) {
        packetsInFlight = packetsInFlight.filter { sn in !isSrtSnAcked(sn: sn, ackSn: ackSn) }
        nakedPacketsInFlightCount = 0
    }

    func handleSrtNakSn(sn: UInt32, implementation: SettingsStreamSrtlaImplementation) {
        guard packetsInFlight.remove(sn) != nil else {
            return
        }
        if implementation == .experimental {
            nakedPacketsInFlightCount += 1
        }
        windowSize = max(windowSize - windowDecrement, windowMinimum * windowMultiply)
    }

    func handleSrtlaAckSn(sn: UInt32) {
        if packetsInFlight.remove(sn) != nil, packetsInFlightCount() * windowMultiply > windowSize {
            windowSize += windowIncrement - 1
        }
        windowSize = min(windowSize + 1, windowMaximum * windowMultiply)
    }

    func logStatistics() {
        guard state == .registered else {
            return
        }
        if type != nil {
            logger
                .debug(
                    """
                    srtla: \(typeString): Score: \(score()), In flight: \
                    \(packetsInFlightCount()), Window size: \(windowSize), \
                    Priority: \(priority)
                    """
                )
        }
    }

    func getDataSentDelta() -> UInt64? {
        defer {
            totalDataSentByteCount = 0
        }
        guard state == .registered else {
            return nil
        }
        return totalDataSentByteCount
    }

    private func packetsInFlightCount() -> Int {
        packetsInFlight.count + nakedPacketsInFlightCount
    }

    private func cancelAllTimers() {
        keepaliveTimer.stop()
        connectTimer.stop()
    }

    func handleStateUpdate(to state: NWConnection.State) {
        logger.debug("srtla: \(typeString): State change to \(state)")
        switch state {
        case .ready:
            cancelAllTimers()
            connectTimer.startSingleShot(timeout: 5) {
                self.reconnect(reason: "Connection timeout")
            }
            latestReceivedTime = .now
            packetsInFlight.removeAll()
            nakedPacketsInFlightCount = 0
            totalDataSentByteCount = 0
            windowSize = windowDefault * windowMultiply
            if type == nil {
                self.state = .registered
                connectTimer.stop()
            } else if self.state == .shouldSendRegisterRequest || hasFullGroupId {
                sendSrtlaReg2()
                self.state = .waitForRegisterResponse
            } else {
                self.state = .shouldSendRegisterRequest
            }
            delegate?.remoteConnectionOnSocketConnected(connection: self)
        case .failed:
            reconnect(reason: "Connection failed")
        default:
            break
        }
    }

    private func reconnect(reason: String, delay: Double = 0, now: ContinuousClock.Instant = .now) {
        stop(reason: reason)
        scheduleReconnect(deadline: now + .seconds(delay), now: now, restartTunnel: relayId != nil)
    }

    private func scheduleReconnect(
        deadline: ContinuousClock.Instant,
        now: ContinuousClock.Instant,
        restartTunnel: Bool
    ) {
        pendingReconnect = (deadline, restartTunnel)
        if deadline > now {
            let remaining = now.duration(to: deadline).components
            let timeout = Double(remaining.seconds) + Double(remaining.attoseconds) / 1e18
            connectTimer.startSingleShot(timeout: timeout) { [weak self] in
                self?.finishReconnect()
            }
        } else {
            finishReconnect()
        }
    }

    private func finishReconnect() {
        guard let pendingReconnect else {
            return
        }
        self.pendingReconnect = nil
        connectTimer.stop()
        if pendingReconnect.restartTunnel {
            delegate?.remoteConnectionOnMoblinkReconnect(connection: self)
        } else {
            startInternal()
        }
    }

    private func receivePackets() {
        guard let socket = connection else {
            return
        }
        socket.batch {
            for index in 0 ..< connectionReceiveBatchSize {
                socket.receiveMessage { [weak self, weak socket] packet, _, _, error in
                    guard let self, let socket, handleReceivedMessage(packet: packet, from: socket),
                          index == connectionReceiveBatchSize - 1
                    else {
                        return
                    }
                    if let error {
                        logger.info("srtla: \(typeString): Receive \(error)")
                        return
                    }
                    receivePackets()
                }
            }
        }
    }

    func handleReceivedMessage(packet: Data?, from socket: NWConnection) -> Bool {
        guard connection === socket else {
            return false
        }
        if let packet, !packet.isEmpty {
            handlePacketFromClient(packet: packet)
        }
        return true
    }

    private func sendPacket(packet: Data, probationProbe: Bool = false) {
        if isSrtDataPacket(packet: packet) {
            if !probationProbe {
                let sequence = getSrtSequenceNumber(packet: packet)
                packetsInFlight.insert(sequence)
                probationProbeSequences.removeValue(forKey: sequence)
            }
            if type != nil {
                recovery.sent()
            }
            var numberOfMpegTsPackets = (packet.count - 16) / MpegTsPacket.size
            if packetPadding, numberOfMpegTsPackets < mpegtsPacketsPerPacket {
                var paddedPacket = packet
                while numberOfMpegTsPackets < mpegtsPacketsPerPacket {
                    paddedPacket.append(nullPacket)
                    numberOfMpegTsPackets += 1
                }
                sendDataPacketInternal(packet: paddedPacket)
                totalDataSentByteCount += UInt64(paddedPacket.count)
            } else {
                sendDataPacketInternal(packet: packet)
                totalDataSentByteCount += UInt64(packet.count)
            }
        } else {
            sendControlPacketInternal(packet: packet)
        }
    }

    private func sendControlPacketInternal(packet: Data) {
        connection?.send(content: packet, completion: .idempotent)
    }

    private func sendDataPacketInternal(packet: Data) {
        dataPacketsToSend.append(packet)
        if dataPacketsToSend.count > 15 {
            sendDataPackets()
        }
    }

    private func sendDataPackets() {
        connection?.batch {
            for packet in dataPacketsToSend {
                connection?.send(content: packet, completion: .idempotent)
            }
        }
        dataPacketsToSend.removeAll()
    }

    private func sendSrtlaReg2() {
        logger.debug("srtla: \(typeString): Sending reg 2 (register connection)")
        var packet = createSrtlaPacket(type: .reg2, length: srtControlTypeSize + groupId.count)
        packet[srtControlTypeSize...] = groupId
        sendPacket(packet: packet)
    }

    private func sendSrtlaKeepalive() {
        var packet = createSrtlaPacket(type: .keepalive, length: srtControlTypeSize + 8)
        packet.setInt64Be(value: getKeepAliveTime(), offset: srtControlTypeSize)
        sendPacket(packet: packet)
    }

    private func getKeepAliveTime() -> Int64 {
        keepAliveSendBaseTime.duration(to: .now).milliseconds
    }

    private func handleSrtAck(packet: Data) -> Bool {
        guard packet.count >= 20 else {
            return true
        }
        let number = packet.getUInt32Be(offset: 4)
        let sn = packet.getUInt32Be(offset: 16)
        return delegate?.remoteConnectionOnSrtAck(number: number, sn: sn) ?? true
    }

    private func handleSrtNak(packet: Data) {
        processSrtNak(packet: packet) { sn in
            self.delegate?.remoteConnectionOnSrtNak(sn: sn)
        }
    }

    private func handleSrtlaKeepalive(packet: Data) {
        guard packet.count >= 10 else {
            return
        }
        let sendTime = packet.getInt64Be(offset: srtControlTypeSize)
        rtt = Int((getKeepAliveTime() - sendTime).clamped(to: 0 ... 10000))
    }

    private func handleSrtlaAck(packet: Data) {
        guard packet.count >= 8, (packet.count % 4) == 0 else {
            return
        }
        if state == .registered {
            recovery.acknowledge()
        }
        let cutoff = probationProbeSequences.isEmpty ? nil : ContinuousClock.now - probeHistoryAge
        for offset in stride(from: 4, to: packet.count, by: 4) {
            let sequence = packet.getUInt32Be(offset: offset)
            if let cutoff, let probeSentAt = probationProbeSequences[sequence], probeSentAt >= cutoff {
                continue
            }
            delegate?.remoteConnectionOnSrtlaAck(sn: sequence)
        }
    }

    private func handleSrtlaReg2(packet: Data) {
        logger.debug("srtla: \(typeString): Got reg 2 (group created)")
        guard packet.count == 258 else {
            logger.info("srtla: \(typeString): Wrong reg 2 packet length \(packet.count)")
            return
        }
        guard groupId.count == 256 else {
            return
        }
        let groupIdRange = 0 ..< groupId.count / 2
        guard packet.advanced(by: srtControlTypeSize)[groupIdRange] == groupId[groupIdRange] else {
            logger.info("srtla: \(typeString): Wrong group id in reg 2")
            return
        }
        delegate?.remoteConnectionOnReg2(groupId: packet.advanced(by: srtControlTypeSize))
    }

    private func handleSrtlaReg3() {
        logger.debug("srtla: \(typeString): Got reg 3 (connection registered)")
        guard state == .waitForRegisterResponse else {
            return
        }
        state = .registered
        delegate?.remoteConnectionOnRegistered()
        connectTimer.stop()
        keepaliveTimer.startPeriodic(interval: 1) {
            self.handleKeepalive(now: .now)
        }
    }

    func handleKeepalive(now: ContinuousClock.Instant) {
        sendSrtlaKeepalive()
        if latestReceivedTime < now - .seconds(5) {
            let delay = recovery.retryDelay()
            reconnect(reason: "No packet received in 5 seconds", delay: delay, now: now)
        }
    }

    private func handleSrtlaRegErr() {
        logger.debug("srtla: \(typeString): Register error")
    }

    private func handleSrtlaRegNgp() {
        logger.debug("srtla: \(typeString): Register no group")
        delegate?.remoteConnectionOnRegNgp(connection: self)
    }

    private func handleSrtlaRegNak() {
        logger.debug("srtla: \(typeString): Register nak")
    }

    private func handleSrtlaControlPacket(type: SrtlaPacketType, packet: Data) {
        switch type {
        case .keepalive:
            handleSrtlaKeepalive(packet: packet)
        case .ack:
            handleSrtlaAck(packet: packet)
        case .reg1:
            logger.info("srtla: \(typeString): Received register 1 packet")
        case .reg2:
            handleSrtlaReg2(packet: packet)
        case .reg3:
            handleSrtlaReg3()
        case .regErr:
            handleSrtlaRegErr()
        case .regNgp:
            handleSrtlaRegNgp()
        case .regNak:
            handleSrtlaRegNak()
        }
    }

    private func handleSrtControlPacket(type: SrtPacketType, packet: Data) -> Bool {
        guard packet.count >= 16 else {
            return true
        }
        switch type {
        case .ack:
            return handleSrtAck(packet: packet)
        case .nak:
            handleSrtNak(packet: packet)
            return true
        default:
            return true
        }
    }

    private func handleControlPacket(packet: Data) {
        let type = getSrtControlPacketType(packet: packet)
        if let type = SrtlaPacketType(rawValue: type) {
            handleSrtlaControlPacket(type: type, packet: packet)
        } else {
            if let type = SrtPacketType(rawValue: type) {
                guard handleSrtControlPacket(type: type, packet: packet) else {
                    return
                }
            }
            delegate?.remoteConnectionPacketHandler(packet: packet)
        }
    }

    private func handleDataPacket(packet: Data) {
        delegate?.remoteConnectionPacketHandler(packet: packet)
    }

    private func handlePacketFromClient(packet: Data) {
        guard packet.count >= srtControlTypeSize else {
            logger.info("srtla: \(typeString): Packet too short (\(packet.count) bytes.")
            return
        }
        latestReceivedTime = .now
        if isSrtDataPacket(packet: packet) {
            handleDataPacket(packet: packet)
        } else {
            handleControlPacket(packet: packet)
        }
    }
}
