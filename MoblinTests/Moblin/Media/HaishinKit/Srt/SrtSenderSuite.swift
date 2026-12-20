import Foundation
@testable import Moblin
import Testing

private class ModelMock {
    private(set) var connectionCount = 0
    private(set) var packetCount = 0
    private let connected = MessageQueue<Void>()
    private let disconnected = MessageQueue<Void>()
    private let packets = MessageQueue<String>()

    func waitForConnected() async {
        await connected.get()
    }

    func waitForDisconnected() async {
        await disconnected.get()
    }

    func waitForPacket() async -> String {
        await packets.get()
    }
}

extension ModelMock: SrtSenderDelegate {
    func srtSenderConnected() {
        connectionCount += 1
        connected.put(())
    }

    func srtSenderDisconnected() {
        disconnected.put(())
    }

    func srtSenderOutput(packet: Data) {
        packetCount += 1
        packets.put(packet.hexString())
    }
}

struct SrtSenderSuite {
    @Test
    func connectDisconnect() async throws {
        let sender = SrtSender(streamId: "1234", latency: 2000, experimental: false)
        let model = ModelMock()
        sender.delegate = model
        sender.start()
        _ = await checkInductionHandshake(packet: model.waitForPacket())
        try sender.input(packet: createInductionHandshake())
        _ = await checkConclusionHandshake(packet: model.waitForPacket())
        try sender.input(packet: createConclusionHandshake())
        await model.waitForConnected()
        sender.send(now: .now.advanced(by: .seconds(6)))
        await model.waitForDisconnected()
    }

    @Test
    func ignoresLateHandshakeReplies() throws {
        let sender = SrtSender(streamId: "1234", latency: 2000, experimental: false)
        let model = ModelMock()
        sender.delegate = model
        let induction = try createInductionHandshake()
        let conclusion = try createConclusionHandshake()
        sender.start()
        srtlaClientQueue.sync {
            sender.input(packet: induction)
            sender.input(packet: conclusion)
            #expect(model.connectionCount == 1)
            sender.input(packet: induction)
            sender.input(packet: conclusion)
            #expect(model.packetCount == 2)
            #expect(model.connectionCount == 1)
        }
        sender.stop()
        srtlaClientQueue.sync {
            sender.input(packet: induction)
            sender.input(packet: conclusion)
            #expect(model.packetCount == 2)
            #expect(model.connectionCount == 1)
        }
    }

    private func checkInductionHandshake(packet: String) -> (UInt32, UInt32) {
        #expect(packet.count == 128)
        #expect(packet.substring(begin: 0, end: 16) == "8000000000000000")
        let timestamp = UInt32(packet.substring(begin: 16, end: 24), radix: 16)!
        #expect(packet.substring(begin: 24, end: 48) == "000000000000000400000002")
        let sequenceNumber = UInt32(packet.substring(begin: 48, end: 56), radix: 16)!
        #expect(packet.substring(begin: 56, end: 80) == "000005dc0000200000000001")
        #expect(packet.substring(begin: 88, end: 128) == "000000000100007f000000000000000000000000")
        return (timestamp, sequenceNumber)
    }

    private func createInductionHandshake() throws -> Data {
        try Data(hexString: """
        80000000000000000000000000000000000000040000000200000fe6000005dc\
        00002000000000012ab1f77c000000000100007f000000000000000000000000
        """)
    }

    private func checkConclusionHandshake(packet: String) -> (UInt32, UInt32) {
        #expect(packet.count == 176)
        #expect(packet.substring(begin: 0, end: 16) == "8000000000000000")
        let timestamp = UInt32(packet.substring(begin: 16, end: 24), radix: 16)!
        #expect(packet.substring(begin: 24, end: 48) == "000000000000000500000005")
        let sequenceNumber = UInt32(packet.substring(begin: 48, end: 56), radix: 16)!
        #expect(packet
            .substring(begin: 56, end: 176) ==
            """
            000005dc00002000ffffffff2ab1f77c000000000100007f000000000000\
            0000000000000001000300010503000000bf07d007d00005000134333231
            """)
        return (timestamp, sequenceNumber)
    }

    private func createConclusionHandshake() throws -> Data {
        try Data(hexString: """
        800000000000000000000000000000000000000500000005000000000000\
        05dc00002000ffffffff2ab1f77c000000000100007f0000000000000000\
        000000000001000300010503000000bf07d007d00005000134333231
        """)
    }
}
