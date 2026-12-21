import Foundation
@testable import Moblin
import Testing

private struct PathCase: CustomTestStringConvertible {
    let testDescription: String
    let candidates: [SrtlaPathCandidate]
    let selected: Int?
}

private func candidate(_ score: Int,
                       stalled: Bool = false,
                       avoided: Bool = false) -> SrtlaPathCandidate
{
    SrtlaPathCandidate(score: score, stalled: stalled, avoided: avoided)
}

private func dataPacket(sn: UInt32, retransmitted: Bool) -> Data {
    var packet = Data(count: 16)
    packet.setUInt32Be(value: sn)
    packet.setUInt32Be(value: retransmitted ? 0xE400_0001 : 0xE000_0001, offset: 4)
    return packet
}

struct SrtlaRetransmissionPathsSuite {
    @Test(arguments: [
        PathCase(testDescription: "disabled alternate",
                 candidates: [candidate(80, avoided: true), candidate(-1)],
                 selected: 0),
        PathCase(testDescription: "all disabled", candidates: [candidate(-1), candidate(-1)], selected: nil),
        PathCase(testDescription: "stalled preferred link",
                 candidates: [candidate(900, stalled: true), candidate(50)],
                 selected: 1),
        PathCase(testDescription: "no links", candidates: [], selected: nil),
        PathCase(testDescription: "prefers healthy alternate",
                 candidates: [candidate(900, avoided: true), candidate(600)],
                 selected: 1),
        PathCase(testDescription: "best alternate among several",
                 candidates: [candidate(300), candidate(900, avoided: true), candidate(500)],
                 selected: 2),
        PathCase(testDescription: "alternate too slow",
                 candidates: [candidate(900, avoided: true), candidate(200)],
                 selected: 0),
        PathCase(testDescription: "alternate at quarter of best",
                 candidates: [candidate(800, avoided: true), candidate(200)],
                 selected: 1),
        PathCase(testDescription: "alternate with zero score",
                 candidates: [candidate(5, avoided: true), candidate(0)],
                 selected: 0),
        PathCase(testDescription: "skips stalled alternate",
                 candidates: [candidate(900, avoided: true), candidate(1000, stalled: true)],
                 selected: 0),
        PathCase(testDescription: "only avoided link",
                 candidates: [candidate(100, avoided: true)],
                 selected: 0),
        PathCase(testDescription: "stalled last resort",
                 candidates: [candidate(100, stalled: true), candidate(300, stalled: true, avoided: true)],
                 selected: 1),
        PathCase(testDescription: "nothing avoided keeps best",
                 candidates: [candidate(400), candidate(700)],
                 selected: 1),
    ])
    private func selectsPath(test: PathCase) {
        let selected = selectSrtlaPath(links: Array(test.candidates.indices)) { test.candidates[$0] }
        #expect(selected == test.selected)
    }

    @Test
    func detectsRetransmittedDataPacket() {
        #expect(isSrtRetransmittedDataPacket(packet: dataPacket(sn: 7, retransmitted: true)))
    }

    @Test
    func ignoresOriginalDataPacket() {
        #expect(!isSrtRetransmittedDataPacket(packet: dataPacket(sn: 7, retransmitted: false)))
    }

    @Test
    func ignoresControlPacket() {
        var packet = dataPacket(sn: 0x8003_0000, retransmitted: true)
        packet[0] = 0x80
        #expect(!isSrtRetransmittedDataPacket(packet: packet))
    }

    @Test
    func remembersLostPath() {
        var cache = SrtlaLostPathCache()
        let path = ObjectIdentifier(NSObject.self)
        cache.recordLoss(sn: 1234, path: path)
        #expect(cache.lostPath(sn: 1234) == path)
    }

    @Test
    func forgetsUnknownSequenceNumber() {
        var cache = SrtlaLostPathCache()
        cache.recordLoss(sn: 1234, path: ObjectIdentifier(NSObject.self))
        #expect(cache.lostPath(sn: 1234 + 4096) == nil)
    }

    @Test
    func newerLossReplacesColliding() {
        var cache = SrtlaLostPathCache()
        let path = ObjectIdentifier(NSString.self)
        cache.recordLoss(sn: 1234, path: ObjectIdentifier(NSObject.self))
        cache.recordLoss(sn: 1234 + 4096, path: path)
        #expect(cache.lostPath(sn: 1234 + 4096) == path)
    }

    @Test
    func removingPathClearsOnlyItsLosses() {
        var cache = SrtlaLostPathCache()
        let removed = ObjectIdentifier(NSObject.self)
        let kept = ObjectIdentifier(NSString.self)
        cache.recordLoss(sn: 0x7FFF_FFFF, path: removed)
        cache.recordLoss(sn: 0, path: kept)
        cache.remove(path: removed)
        #expect(cache.lostPath(sn: 0x7FFF_FFFF) == nil)
        #expect(cache.lostPath(sn: 0) == kept)
    }
}
