import Foundation
@testable import Moblin
import Testing

struct PortsSuite {
    @Test(arguments: [
        ([UInt16(4000)], UdpPortOwner.srt),
        ([4999], .srt),
        ([5001, 5002], .srtla),
        ([6500], .rist),
        ([5002], .rist),
    ])
    func udpPortsNotInUse(ports: [UInt16], owner: UdpPortOwner) {
        #expect(Database().udpPortsInUseError(ports: ports, owner: owner) == nil)
    }

    @Test(arguments: [
        ([UInt16(5000)], UdpPortOwner.srt),
        ([5001], .srt),
        ([6500], .srt),
        ([3999, 4000], .srtla),
        ([6500, 6501], .srtla),
        ([4000], .rist),
        ([5001], .rist),
    ])
    func udpPortsInUse(ports: [UInt16], owner: UdpPortOwner) {
        #expect(Database().udpPortsInUseError(ports: ports, owner: owner) != nil)
    }

    @Test(arguments: [UdpPortOwner.srt, .srtla, .rist, .srtStream(id: UUID())])
    func streamSrtPortIsInUse(owner: UdpPortOwner) {
        let database = Database()
        let stream = SettingsSrtlaServerStream()
        stream.srtPort = 4002
        database.ingests.srtlaServer.streams = [stream]
        #expect(database.udpPortsInUseError(ports: [4002], owner: owner) != nil)
    }

    @Test
    func streamCanKeepItsSrtPort() {
        let database = Database()
        let stream = SettingsSrtlaServerStream()
        stream.srtPort = 4002
        database.ingests.srtlaServer.streams = [stream]
        #expect(database.udpPortsInUseError(ports: [4002], owner: .srtStream(id: stream.id)) == nil)
    }

    @Test
    func uniqueSrtStreamPortSkipsUsedPorts() {
        let database = Database()
        #expect(database.makeUniqueSrtStreamPort() == 4001)
        let stream = SettingsSrtlaServerStream()
        stream.srtPort = 4001
        database.ingests.srtlaServer.streams = [stream]
        database.ingests.ristServer.port = 4002
        #expect(database.makeUniqueSrtStreamPort() == 4003)
    }
}
