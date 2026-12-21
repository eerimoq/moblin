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

struct SrtlaRegistrationGrant {
    private(set) var armed = false

    mutating func arm() {
        armed = true
    }

    mutating func revoke() {
        armed = false
    }

    mutating func consume() -> Bool {
        defer {
            armed = false
        }
        return armed
    }
}

struct SrtlaLinkHealth {
    private var lastConfirmation: ContinuousClock.Instant
    private var losses = 0
    private var lastProbe: ContinuousClock.Instant?
    private var lastRefresh: ContinuousClock.Instant?
    private var refreshAttempts = 0
    private var awaitingReply = false
    private(set) var rejected = false

    init(now: ContinuousClock.Instant) {
        lastConfirmation = now
    }

    mutating func confirm(now: ContinuousClock.Instant) {
        lastConfirmation = now
        losses = 0
    }

    mutating func confirmRegistration(now: ContinuousClock.Instant) {
        confirm(now: now)
        awaitingReply = false
        rejected = false
        refreshAttempts = 0
    }

    mutating func rejectRegistration() {
        if awaitingReply {
            awaitingReply = false
            rejected = true
        }
    }

    mutating func shouldRefresh(now: ContinuousClock.Instant, received: ContinuousClock.Instant,
                                rtt: Int, pending: Bool) -> Bool
    {
        let silence = pending ? max(250, 2 * rtt + 50) : max(1500, 1000 + 2 * rtt)
        guard rejected || received.duration(to: now) >= .milliseconds(silence) else {
            return false
        }
        let interval = min(4000, max(300, 2 * rtt) << max(0, refreshAttempts - 1))
        if let lastRefresh, lastRefresh.duration(to: now) < .milliseconds(interval) {
            return false
        }
        awaitingReply = true
        lastRefresh = now
        refreshAttempts = min(5, refreshAttempts + 1)
        return true
    }

    mutating func recordLoss() {
        losses += 1
    }

    mutating func shouldProbe(now: ContinuousClock.Instant) -> Bool {
        if let lastProbe, lastProbe.duration(to: now) < .milliseconds(100) {
            return false
        }
        lastProbe = now
        return true
    }

    func isStalled(now: ContinuousClock.Instant, rtt: Int) -> Bool {
        losses >= 10 && lastConfirmation.duration(to: now) >= .milliseconds(max(100, 2 * rtt))
    }
}

class RemoteConnection: @unchecked Sendable {
    var health: SrtlaLinkHealth?
    var type: NWInterface.InterfaceType?
    private var connection: NWConnection? {
        didSet {
            oldValue?.stateUpdateHandler = nil
            oldValue?.forceCancel()
        }
    }

    private var connectTimer = SimpleTimer(queue: srtlaClientQueue)
    private var refreshTimer: SimpleTimer?
    private var registrationGrant = SrtlaRegistrationGrant()
    private var keepaliveTimer = SimpleTimer(queue: srtlaClientQueue)
    private var latestReceivedTime = ContinuousClock.now
    private var packetsInFlight: Set<UInt32> = []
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
        relayName: String? = nil
    ) {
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

    func start(host: NWEndpoint.Host, port: NWEndpoint.Port) {
        destinationHost = host
        destinationPort = port
        startInternal()
    }

    private func startInternal() {
        guard state == .idle, let destinationHost, let destinationPort else {
            return
        }
        logger.info("srtla: \(typeString): Start with destination \(destinationHost):\(destinationPort)")
        let params = NWParameters(dtls: .none)
        params.prohibitExpensivePaths = false
        params.requiredInterface = interface
        connection = NWConnection(host: destinationHost, port: destinationPort, using: params)
        connection!.stateUpdateHandler = handleStateUpdate(to:)
        connection!.start(queue: srtlaClientQueue)
        receivePackets()
        state = .socketConnecting
    }

    func stop(reason: String) {
        let sent = sizeFormatter.string(fromByteCount: Int64(totalDataSentByteCount))
        logger.debug("srtla: \(typeString): Stop with reason: \(reason) (\(sent) sent)")
        connection?.forceCancel()
        connection = nil
        cancelAllTimers()
        state = .idle
    }

    func score() -> Int {
        guard state == .registered, health?.rejected != true else {
            return -1
        }
        if type == nil {
            return 1
        } else if priority == 0 {
            return -1
        } else {
            let score = windowSize / (packetsInFlight.count + 1)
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

    func probeStalledLink(now: ContinuousClock.Instant) {
        if health?.shouldProbe(now: now) == true {
            sendSrtlaKeepalive()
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
            startRegistration()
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
    }

    func handleSrtNakSn(sn: UInt32) -> Bool {
        if packetsInFlight.remove(sn) == nil {
            return false
        }
        health?.recordLoss()
        windowSize = max(windowSize - windowDecrement, windowMinimum * windowMultiply)
        return true
    }

    func isInFlight(sn: UInt32) -> Bool {
        packetsInFlight.contains(sn)
    }

    func handleSrtlaAckSn(sn: UInt32) {
        if packetsInFlight.remove(sn) != nil, packetsInFlight.count * windowMultiply > windowSize {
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
                    \(packetsInFlight.count), Window size: \(windowSize), \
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

    private func cancelAllTimers() {
        refreshTimer?.stop()
        refreshTimer = nil
        registrationGrant.revoke()
        keepaliveTimer.stop()
        connectTimer.stop()
    }

    private func isMoblink() -> Bool {
        relayId != nil
    }

    private func handleStateUpdate(to state: NWConnection.State) {
        logger.debug("srtla: \(typeString): State change to \(state)")
        switch state {
        case .ready:
            cancelAllTimers()
            connectTimer.startSingleShot(timeout: 5) {
                self.reconnect(reason: "Connection timeout")
            }
            latestReceivedTime = .now
            if health != nil {
                health = SrtlaLinkHealth(now: latestReceivedTime)
                rtt = 0
            }
            packetsInFlight.removeAll()
            totalDataSentByteCount = 0
            windowSize = windowDefault * windowMultiply
            if type == nil {
                self.state = .registered
                connectTimer.stop()
            } else if self.state == .shouldSendRegisterRequest || hasFullGroupId {
                startRegistration()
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

    private func reconnect(reason: String) {
        if isMoblink() {
            delegate?.remoteConnectionOnMoblinkReconnect(connection: self)
        } else {
            stop(reason: reason)
            startInternal()
        }
    }

    private func receivePackets() {
        connection?.batch {
            for index in 0 ..< connectionReceiveBatchSize {
                connection?.receiveMessage { packet, _, _, error in
                    if let packet, !packet.isEmpty {
                        self.handlePacketFromClient(packet: packet)
                    }
                    guard index == connectionReceiveBatchSize - 1 else {
                        return
                    }
                    if let error {
                        logger.info("srtla: \(self.typeString): Receive \(error)")
                        return
                    }
                    self.receivePackets()
                }
            }
        }
    }

    private func sendPacket(packet: Data) {
        if isSrtDataPacket(packet: packet) {
            packetsInFlight.insert(getSrtSequenceNumber(packet: packet))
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

    private func startRegistration() {
        sendSrtlaReg2()
        state = .waitForRegisterResponse
        if health != nil {
            keepaliveTimer.startPeriodic(interval: 0.5) { [weak self] in
                guard let self, state == .waitForRegisterResponse else {
                    return
                }
                sendSrtlaReg2()
            }
        }
    }

    private func sendSrtlaReg2() {
        if hasFullGroupId {
            registrationGrant.arm()
        }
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
        health?.confirm(now: .now)
        let sendTime = packet.getInt64Be(offset: srtControlTypeSize)
        rtt = Int((getKeepAliveTime() - sendTime).clamped(to: 0 ... 10000))
    }

    private func handleSrtlaAck(packet: Data) {
        guard packet.count >= 8, (packet.count % 4) == 0 else {
            return
        }
        health?.confirmRegistration(now: .now)
        for offset in stride(from: 4, to: packet.count, by: 4) {
            delegate?.remoteConnectionOnSrtlaAck(sn: packet.getUInt32Be(offset: offset))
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
        guard registrationGrant.consume() else {
            logger.debug("srtla: \(typeString): Ignoring unsolicited reg 3")
            return
        }
        if state == .registered {
            health?.confirmRegistration(now: .now)
            return
        }
        guard state == .waitForRegisterResponse else {
            return
        }
        state = .registered
        health?.confirmRegistration(now: .now)
        if health != nil {
            refreshTimer = SimpleTimer(queue: srtlaClientQueue)
            refreshTimer?.startPeriodic(interval: 0.25) { [weak self] in
                self?.refreshRegistration()
            }
        }
        delegate?.remoteConnectionOnRegistered()
        connectTimer.stop()
        keepaliveTimer.startPeriodic(interval: 1) {
            let now = ContinuousClock.now
            self.sendSrtlaKeepalive()
            if self.latestReceivedTime < now - .seconds(5) {
                self.reconnect(reason: "No packet received in 5 seconds")
            }
        }
    }

    private func refreshRegistration() {
        guard state == .registered, hasFullGroupId,
              health?.shouldRefresh(now: .now, received: latestReceivedTime, rtt: rtt,
                                    pending: !packetsInFlight.isEmpty) == true
        else {
            return
        }
        sendSrtlaReg2()
    }

    private func handleSrtlaRegErr() {
        registrationGrant.revoke()
        health?.rejectRegistration()
        logger.debug("srtla: \(typeString): Register error")
    }

    private func handleSrtlaRegNgp() {
        registrationGrant.revoke()
        health?.rejectRegistration()
        logger.debug("srtla: \(typeString): Register no group")
        delegate?.remoteConnectionOnRegNgp(connection: self)
    }

    private func handleSrtlaRegNak() {
        registrationGrant.revoke()
        health?.rejectRegistration()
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
