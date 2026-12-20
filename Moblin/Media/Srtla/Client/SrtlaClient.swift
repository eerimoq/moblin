// SRTLA is a bonding protocol on top of SRT.
// Designed by rationalsa for the BELABOX project.
// https://github.com/BELABOX/srtla

import Foundation
import Network

protocol SrtlaDelegate: AnyObject {
    func srtlaReady(port: UInt16)
    func srtlaError(message: String)
    func srtlaReceivedPacket(packet: Data)
    func moblinkStreamerDestinationAddress(address: String, port: UInt16)
    func moblinkStreamerRestartTunnel(relayId: UUID)
}

private enum State {
    case idle
    case waitForRemoteSocketConnected
    case waitForProbe
    case waitForGroupId
    case waitForRegistered
    case waitForLocalSocketListening
    case running
}

class SrtlaNetworkInterfaces {
    var names: [String: String] = [:]
}

let srtlaClientQueue = DispatchQueue(label: "com.eerimoq.srtla-client")

class SrtlaClient: NSObject, @unchecked Sendable {
    private var remoteConnections: [RemoteConnection] = []
    private var localListener: LocalListener?
    private weak let delegate: (any SrtlaDelegate)?
    private var lostPaths: SrtlaLostPathCache?
    private let passThrough: Bool
    private var connectTimer = SimpleTimer(queue: srtlaClientQueue)
    private var state: State = .idle {
        didSet {
            logger.debug("srtla: State \(oldValue) -> \(state)")
        }
    }

    private let networkPathMonitor = NWPathMonitor()
    private let mpegtsPacketsPerPacket: Int
    private let packetPadding: Bool
    private var host: String = ""
    private var port: Int = 0
    private var groupId: Data?

    private var totalByteCount: Int64 = 0
    private var networkInterfaces: SrtlaNetworkInterfaces
    private var connectionPriorities: [SettingsStreamSrtConnectionPriority]
    private var latestFlushDataPacketsTime = ContinuousClock.now
    private var srtAckDeduplicator = SrtAckDeduplicator()
    private let srtImplementation: SettingsStreamSrtImplementation
    private let srtlaImplementation: SettingsStreamSrtlaImplementation

    init(
        delegate: any SrtlaDelegate,
        passThrough: Bool,
        mpegtsPacketsPerPacket: Int,
        packetPadding: Bool,
        networkInterfaceNames: [SettingsNetworkInterfaceName],
        connectionPriorities: SettingsStreamSrtConnectionPriorities,
        srtImplementation: SettingsStreamSrtImplementation,
        srtlaImplementation: SettingsStreamSrtlaImplementation
    ) {
        self.delegate = delegate
        self.passThrough = passThrough
        self.mpegtsPacketsPerPacket = mpegtsPacketsPerPacket
        self.packetPadding = packetPadding
        networkInterfaces = .init()
        self.connectionPriorities = .init()
        self.srtImplementation = srtImplementation
        self.srtlaImplementation = srtlaImplementation
        super.init()
        setNetworkInterfaceNames(networkInterfaceNames: networkInterfaceNames)
        updateConnectionPriorities(connectionPriorities: connectionPriorities)
        logger.debug("srtla: SRT instead of SRTLA: \(passThrough)")
        if passThrough {
            remoteConnections.append(RemoteConnection(
                type: nil,
                mpegtsPacketsPerPacket: mpegtsPacketsPerPacket,
                packetPadding: packetPadding,
                interface: nil,
                networkInterfaces: networkInterfaces,
                priority: 1.0
            ))
        }
    }

    deinit {
        logger.debug("srtla: srtla deinit")
    }

    func start(uri: String, timeout: Double, dnsLookupStrategy: SettingsDnsLookupStrategy) {
        srtlaClientQueue.async {
            guard let url = URL(string: uri), var host = url.host, let port = url.port else {
                logger.info("srtla: Malformed URL")
                return
            }
            if IPv4Address(host) == nil, IPv6Address(host) == nil {
                logger.info("dns: Lookup strategy \(dnsLookupStrategy)")
                switch dnsLookupStrategy {
                case .ipv4:
                    host = performDnsLookup(host: host, family: .ipv4) ?? host
                case .ipv6:
                    host = performDnsLookup(host: host, family: .ipv6) ?? host
                case .ipv4AndIpv6:
                    host = performDnsLookup(host: host, family: .unspec) ?? host
                case .system:
                    break
                }
            }
            if !self.passThrough {
                self.networkPathMonitor.pathUpdateHandler = self.handleNetworkPathUpdate(path:)
                self.networkPathMonitor.start(queue: srtlaClientQueue)
            }
            self.totalByteCount = 0
            self.srtAckDeduplicator = .init()
            self.lostPaths = self.useFailover ? .init() : nil
            self.host = host
            self.port = port
            logger.info("srtla: Using destination address \(host) and port \(port)")
            for connection in self.remoteConnections {
                self.startRemote(connection: connection,
                                 host: NWEndpoint.Host(host),
                                 port: NWEndpoint.Port(integer: port))
            }
            logger.debug("srtla: Setting connect timer to \(timeout) seconds")
            self.connectTimer.startSingleShot(timeout: timeout) {
                logger.debug("srtla: Connect timer expired after \(timeout) seconds")
                self.onDisconnected(message: "connect timer expired")
            }
            self.state = .waitForRemoteSocketConnected
            self.delegate?.moblinkStreamerDestinationAddress(address: host, port: UInt16(clamping: port))
        }
    }

    func stop() {
        srtlaClientQueue.async {
            for connection in self.remoteConnections {
                self.stopRemote(connection: connection)
            }
            self.remoteConnections = []
            self.stopListener()
            self.cancelConnectTimer()
            self.state = .idle
            self.networkPathMonitor.cancel()
        }
    }

    func addMoblink(endpoint: NWEndpoint, id: UUID, name: String) {
        guard case let .hostPort(host, port) = endpoint else {
            return
        }
        srtlaClientQueue.async {
            guard self.state != .idle else {
                return
            }
            let remoteConnection = RemoteConnection(
                type: .other,
                mpegtsPacketsPerPacket: self.mpegtsPacketsPerPacket,
                packetPadding: self.packetPadding,
                interface: nil,
                networkInterfaces: self.networkInterfaces,
                priority: self.getRelayConnectionPriority(relayId: id),
                relayId: id,
                relayName: name
            )
            self.startRemote(connection: remoteConnection, host: host, port: port)
            if let groupId = self.groupId {
                remoteConnection.register(groupId: groupId)
            }
            self.remoteConnections.append(remoteConnection)
        }
    }

    func removeMoblink(endpoint: NWEndpoint) {
        guard case let .hostPort(host, port) = endpoint else {
            return
        }
        srtlaClientQueue.async {
            guard self.state != .idle, let remoteConnection = self.remoteConnections
                .first(where: { $0.destinationHost == host && $0.destinationPort == port })
            else {
                return
            }
            self.stopRemote(connection: remoteConnection)
            self.remoteConnections.removeAll(where: { $0 === remoteConnection })
        }
    }

    func setNetworkInterfaceNames(networkInterfaceNames: [SettingsNetworkInterfaceName]) {
        srtlaClientQueue.async {
            self.networkInterfaces.names.removeAll()
            for interface in networkInterfaceNames {
                self.networkInterfaces.names[interface.interfaceName] = interface.name
            }
        }
    }

    func setConnectionPriorities(connectionPriorities: SettingsStreamSrtConnectionPriorities) {
        srtlaClientQueue.async {
            self.updateConnectionPriorities(connectionPriorities: connectionPriorities)
            for connection in self.remoteConnections {
                if let relayId = connection.relayId {
                    connection.setPriority(priority: self.getRelayConnectionPriority(relayId: relayId))
                } else {
                    let name = interfaceName(type: connection.type, interface: connection.interface)
                    connection.setPriority(priority: self.getConnectionPriority(name: name))
                }
            }
        }
    }

    func connectionStatistics() -> [BondingConnection] {
        var connections: [BondingConnection] = []
        srtlaClientQueue.sync {
            for connection in remoteConnections where connection.isEnabled() {
                guard let byteCount = connection.getDataSentDelta() else {
                    continue
                }
                connections.append(BondingConnection(
                    name: connection.typeString,
                    usage: byteCount,
                    rtt: connection.rtt
                ))
            }
        }
        return connections
    }

    func logStatistics() {
        srtlaClientQueue.async {
            for connection in self.remoteConnections {
                connection.logStatistics()
            }
        }
    }

    func getTotalByteCount() -> Int64 {
        srtlaClientQueue.sync {
            totalByteCount
        }
    }

    func handleLocalPacket(packet: Data) {
        let selected = useFailover ? selectFailoverConnection(packet: packet) : selectRemoteConnection()
        guard let connection = selected else {
            return
        }
        connection.sendSrtPacket(packet: packet)
        if isSrtDataPacket(packet: packet) {
            let now = ContinuousClock.now
            if latestFlushDataPacketsTime.duration(to: now) > .milliseconds(15) {
                latestFlushDataPacketsTime = now
                for remoteConnection in remoteConnections {
                    remoteConnection.flushDataPackets()
                }
            }
        }
        totalByteCount += Int64(packet.count)
    }

    private func updateConnectionPriorities(connectionPriorities: SettingsStreamSrtConnectionPriorities) {
        self.connectionPriorities = .init()
        guard connectionPriorities.enabled, let lowestPriority = connectionPriorities.priorities
            .filter({ priority in priority.enabled })
            .min(by: { first, second in
                first.priority < second.priority
            })
        else {
            return
        }
        for connectionPriority in connectionPriorities.priorities {
            let priority = connectionPriority.clone()
            priority.priority -= lowestPriority.priority
            priority.priority += 1
            self.connectionPriorities.append(priority)
        }
    }

    private func getConnectionPriority(name: String) -> Float {
        guard let priority = connectionPriorities.first(where: { $0.name == name }) else {
            return 1
        }
        if priority.enabled {
            return Float(priority.priority)
        } else {
            return 0
        }
    }

    private func getRelayConnectionPriority(relayId: UUID) -> Float {
        guard let priority = connectionPriorities.first(where: { $0.relayId == relayId }) else {
            return 1
        }
        if priority.enabled {
            return Float(priority.priority)
        } else {
            return 0
        }
    }

    private func handleNetworkPathUpdate(path: NWPath) {
        var newRemoteConnections: [RemoteConnection] = []
        for connection in remoteConnections {
            if let interface = connection.interface {
                if path.uniqueAvailableInterfaces().contains(interface) {
                    newRemoteConnections.append(connection)
                } else {
                    stopRemote(connection: connection)
                }
            } else {
                newRemoteConnections.append(connection)
            }
        }
        let interfaceTypes: [NWInterface.InterfaceType] = [.cellular, .wifi, .wiredEthernet]
        for interface in path.uniqueAvailableInterfaces() where interfaceTypes.contains(interface.type) {
            guard !newRemoteConnections.contains(where: { $0.interface == interface }) else {
                continue
            }
            let name = interfaceName(type: interface.type, interface: interface)
            newRemoteConnections.append(RemoteConnection(
                type: interface.type,
                mpegtsPacketsPerPacket: mpegtsPacketsPerPacket,
                packetPadding: self.packetPadding,
                interface: interface,
                networkInterfaces: networkInterfaces,
                priority: getConnectionPriority(name: name)
            ))
            startRemote(connection: newRemoteConnections.last!,
                        host: NWEndpoint.Host(host),
                        port: NWEndpoint.Port(integer: port))
            if let groupId {
                newRemoteConnections.last!.register(groupId: groupId)
            }
        }
        remoteConnections = newRemoteConnections.sorted(by: { first, second in
            if first.type == .cellular {
                true
            } else if second.type == .cellular {
                false
            } else if first.type == .wifi {
                true
            } else if second.type == .wifi {
                false
            } else {
                true
            }
        })
    }

    private func startRemote(connection: RemoteConnection, host: NWEndpoint.Host, port: NWEndpoint.Port) {
        if useFailover {
            connection.health = SrtlaLinkHealth(now: .now)
        }
        connection.delegate = self
        connection.start(host: host, port: port)
    }

    private func stopRemote(connection: RemoteConnection) {
        lostPaths?.remove(path: ObjectIdentifier(connection))
        connection.stop(reason: "Stopping stream")
        connection.delegate = nil
    }

    private func startListener() {
        switch srtImplementation {
        case .moblin:
            startListenerMoblin()
        case .official:
            startListenerOfficial()
        }
    }

    private func startListenerMoblin() {
        state = .running
        delegate?.srtlaReady(port: 0)
        cancelConnectTimer()
    }

    private func startListenerOfficial() {
        guard localListener == nil else {
            return
        }
        localListener = LocalListener()
        localListener!.onReady = handleLocalReady(port:)
        localListener!.onError = handleLocalError
        localListener!.start()
        state = .waitForLocalSocketListening
    }

    private func stopListener() {
        localListener?.stop()
        localListener?.onReady = nil
        localListener?.onError = nil
        localListener = nil
    }

    private func handleLocalReady(port: UInt16) {
        guard state == .waitForLocalSocketListening else {
            return
        }
        state = .running
        delegate?.srtlaReady(port: port)
        cancelConnectTimer()
    }

    private func cancelConnectTimer() {
        connectTimer.stop()
    }

    private func handleLocalError(message: String) {
        onDisconnected(message: message)
    }

    private func onDisconnected(message: String) {
        guard state != .idle else {
            return
        }
        stop()
        delegate?.srtlaError(message: message)
        state = .idle
    }

    private func selectRemoteConnection() -> RemoteConnection? {
        var selectedConnection: RemoteConnection?
        var selectedScore = -1
        for connection in remoteConnections {
            let score = connection.score()
            if score > selectedScore {
                selectedConnection = connection
                selectedScore = score
            }
        }
        return selectedConnection
    }

    private var useFailover: Bool {
        srtlaImplementation == .failover && !passThrough
    }

    private func selectFailoverConnection(packet: Data) -> RemoteConnection? {
        let sn = isSrtRetransmittedDataPacket(packet: packet) ? getSrtSequenceNumber(packet: packet) : nil
        let lostPath = sn.flatMap { lostPaths?.lostPath(sn: $0) }
        let now = ContinuousClock.now
        return selectSrtlaPath(links: remoteConnections) { connection in
            let score = connection.score()
            let stalled = score >= 0 && connection.health?.isStalled(now: now, rtt: connection.rtt) == true
            if stalled {
                connection.probeStalledLink(now: now)
            }
            let inFlight = sn.map { connection.isInFlight(sn: $0) } ?? false
            return SrtlaPathCandidate(score: score, stalled: stalled,
                                      avoided: inFlight || lostPath == ObjectIdentifier(connection))
        }
    }
}

extension SrtlaClient: RemoteConnectionDelegate {
    func remoteConnectionOnSocketConnected(connection: RemoteConnection) {
        guard state == .waitForRemoteSocketConnected || state == .waitForProbe else {
            return
        }
        if passThrough {
            startListener()
        } else {
            connection.probe()
            state = .waitForProbe
        }
    }

    func remoteConnectionOnRegNgp(connection: RemoteConnection) {
        guard state == .waitForProbe else {
            return
        }
        connection.sendSrtlaReg1()
        state = .waitForGroupId
    }

    func remoteConnectionOnReg2(groupId: Data) {
        guard state == .waitForGroupId else {
            return
        }
        self.groupId = groupId
        for connection in remoteConnections {
            connection.register(groupId: groupId)
        }
        state = .waitForRegistered
    }

    func remoteConnectionOnRegistered() {
        guard state == .waitForRegistered else {
            return
        }
        startListener()
    }

    func remoteConnectionPacketHandler(packet: Data) {
        switch srtImplementation {
        case .moblin:
            delegate?.srtlaReceivedPacket(packet: packet)
        case .official:
            localListener?.sendPacket(packet: packet)
        }
        totalByteCount += Int64(packet.count)
    }

    func remoteConnectionOnSrtAck(number: UInt32, sn: UInt32) -> Bool {
        if srtlaImplementation == .experimental, srtAckDeduplicator.isDuplicate(number: number, sn: sn) {
            return false
        }
        for connection in remoteConnections {
            connection.handleSrtAckSn(sn: sn)
        }
        return true
    }

    func remoteConnectionOnSrtNak(sn: UInt32) {
        for connection in remoteConnections where connection.handleSrtNakSn(sn: sn) {
            lostPaths?.recordLoss(sn: sn, path: ObjectIdentifier(connection))
        }
    }

    func remoteConnectionOnSrtlaAck(sn: UInt32) {
        for connection in remoteConnections {
            connection.handleSrtlaAckSn(sn: sn)
        }
    }

    func remoteConnectionOnMoblinkReconnect(connection: RemoteConnection) {
        guard let relayId = connection.relayId else {
            return
        }
        delegate?.moblinkStreamerRestartTunnel(relayId: relayId)
    }
}

private func interfaceName(type: NWInterface.InterfaceType?, interface: NWInterface?) -> String {
    switch type {
    case .cellular:
        "Cellular"
    case .wifi:
        "WiFi"
    default:
        interface?.name ?? ""
    }
}
