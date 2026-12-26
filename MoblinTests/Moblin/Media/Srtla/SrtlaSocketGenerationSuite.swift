import Foundation
@testable import Moblin
import Network
import Testing

struct SocketGenerationCase: CustomTestStringConvertible, Sendable {
    let replacements: Int
    let current: Bool

    var testDescription: String {
        "\(replacements) replacements -> \(current ? "current" : "stale")"
    }
}

private final class LoopbackUdpPeer: @unchecked Sendable {
    let socket: Int32
    let port: UInt16
    private var peer = sockaddr_storage()
    private var peerLength = socklen_t(0)

    init() {
        let socket = Darwin.socket(AF_INET, SOCK_DGRAM, 0)
        var address = sockaddr_in()
        address.sin_family = sa_family_t(AF_INET)
        address.sin_addr.s_addr = inet_addr("127.0.0.1")
        var length = socklen_t(MemoryLayout<sockaddr_in>.size)
        _ = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(socket, $0, length) }
        }
        _ = withUnsafeMutablePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { getsockname(socket, $0, &length) }
        }
        self.socket = socket
        port = UInt16(bigEndian: address.sin_port)
    }

    deinit {
        close(socket)
    }

    func receive(timeout: Double) -> (packet: Data, port: UInt16)? {
        let seconds = Int(timeout)
        var value = timeval(tv_sec: seconds, tv_usec: Int32((timeout - Double(seconds)) * 1_000_000))
        setsockopt(socket, SOL_SOCKET, SO_RCVTIMEO, &value, socklen_t(MemoryLayout<timeval>.size))
        var buffer = [UInt8](repeating: 0, count: 2048)
        var source = sockaddr_storage()
        var sourceLength = socklen_t(MemoryLayout<sockaddr_storage>.size)
        let count = withUnsafeMutablePointer(to: &source) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                recvfrom(socket, &buffer, buffer.count, 0, $0, &sourceLength)
            }
        }
        guard count > 0 else {
            return nil
        }
        peer = source
        peerLength = sourceLength
        let sourcePort = withUnsafePointer(to: &source) {
            $0.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { UInt16(bigEndian: $0.pointee.sin_port) }
        }
        return (Data(buffer[0 ..< count]), sourcePort)
    }

    func receiveRegistration(timeout: Double) -> UInt16? {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if let (packet, port) = receive(timeout: 0.2), packet.count == 258, packet[0] == 0x92,
               packet[1] == 0x01
            {
                return port
            }
        }
        return nil
    }

    func reply(_ bytes: [UInt8]) {
        _ = withUnsafePointer(to: &peer) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                sendto(socket, bytes, bytes.count, 0, $0, peerLength)
            }
        }
    }
}

private final class PacketCountingDelegate: RemoteConnectionDelegate, @unchecked Sendable {
    var packets = 0

    func remoteConnectionOnSocketConnected(connection _: RemoteConnection) {}

    func remoteConnectionOnRegNgp(connection _: RemoteConnection) {}

    func remoteConnectionOnReg2(groupId _: Data) {}

    func remoteConnectionOnRegistered() {}

    func remoteConnectionPacketHandler(packet _: Data) {
        packets += 1
    }

    func remoteConnectionOnSrtAck(number _: UInt32, sn _: UInt32) -> Bool {
        true
    }

    func remoteConnectionOnSrtNak(sn _: UInt32) {}

    func remoteConnectionOnSrtlaAck(sn _: UInt32) {}

    func remoteConnectionOnMoblinkReconnect(connection _: RemoteConnection) {}
}

private let srtDataPacket = [UInt8](repeating: 0, count: 32)

private final class SocketFixture: @unchecked Sendable {
    let peer = LoopbackUdpPeer()
    let delegate = PacketCountingDelegate()
    let connection = RemoteConnection(
        type: .wifi,
        mpegtsPacketsPerPacket: 7,
        packetPadding: false,
        interface: nil,
        networkInterfaces: SrtlaNetworkInterfaces(),
        priority: 1
    )

    init() {
        connection.delegate = delegate
        srtlaClientQueue.sync {
            connection.start(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: peer.port)!)
            connection.register(groupId: Data(repeating: 7, count: 256))
        }
    }

    deinit {
        srtlaClientQueue.sync {
            connection.stop(reason: "Test done")
        }
    }

    func packets() -> Int {
        srtlaClientQueue.sync { delegate.packets }
    }

    func settle() {
        Thread.sleep(forTimeInterval: 0.3)
    }
}

private func generation(replacements: Int) -> (SrtlaSocketGeneration, UInt64) {
    var generations = SrtlaSocketGeneration()
    let captured = generations.advance()
    for _ in 0 ..< replacements {
        _ = generations.advance()
    }
    return (generations, captured)
}

struct SrtlaSocketGenerationSuite {
    @Test(arguments: [
        SocketGenerationCase(replacements: 0, current: true),
        SocketGenerationCase(replacements: 1, current: false),
        SocketGenerationCase(replacements: 3, current: false),
    ])
    func callbacksFromReplacedSocketsAreStale(socket: SocketGenerationCase) {
        let (generations, captured) = generation(replacements: socket.replacements)
        #expect(generations.isCurrent(captured) == socket.current)
    }

    @Test
    func packetQueuedForReplacedSocketIsDropped() throws {
        let fixture = SocketFixture()
        let oldPort = try #require(fixture.peer.receiveRegistration(timeout: 3))
        let blocked = DispatchSemaphore(value: 0)
        srtlaClientQueue.async {
            blocked.signal()
            Thread.sleep(forTimeInterval: 0.02)
            fixture.connection.stop(reason: "Test replace")
            fixture.connection.start(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: fixture.peer.port)!)
        }
        blocked.wait()
        fixture.peer.reply(srtDataPacket)
        let newPort = try #require(fixture.peer.receiveRegistration(timeout: 3))
        try #require(newPort != oldPort)
        fixture.settle()
        #expect(fixture.packets() == 0)
    }

    @Test
    func replacedSocketStillDeliversCurrentPackets() throws {
        let fixture = SocketFixture()
        try #require(fixture.peer.receiveRegistration(timeout: 3) != nil)
        srtlaClientQueue.sync {
            fixture.connection.stop(reason: "Test replace")
            fixture.connection.start(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: fixture.peer.port)!)
        }
        try #require(fixture.peer.receiveRegistration(timeout: 3) != nil)
        fixture.peer.reply(srtDataPacket)
        fixture.peer.reply(srtDataPacket)
        fixture.settle()
        #expect(fixture.packets() == 2)
    }
}
