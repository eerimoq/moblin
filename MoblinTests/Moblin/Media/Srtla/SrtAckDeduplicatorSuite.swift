import Foundation
@testable import Moblin
import Testing

private struct Ack {
    let number: UInt32
    let sn: UInt32
}

private struct AckCase: CustomTestStringConvertible {
    let testDescription: String
    let earlier: [Ack]
    let ack: Ack

    init(_ testDescription: String, earlier: [Ack], ack: Ack) {
        self.testDescription = testDescription
        self.earlier = earlier
        self.ack = ack
    }
}

private func makeDeduplicator(after acks: [Ack]) -> SrtAckDeduplicator {
    var deduplicator = SrtAckDeduplicator()
    for ack in acks {
        _ = deduplicator.isDuplicate(number: ack.number, sn: ack.sn)
    }
    return deduplicator
}

struct SrtAckDeduplicatorSuite {
    @Test(arguments: [
        AckCase("first full", earlier: [], ack: Ack(number: 1, sn: 100)),
        AckCase("first light", earlier: [], ack: Ack(number: 0, sn: 100)),
        AckCase("newer number", earlier: [Ack(number: 1, sn: 100)], ack: Ack(number: 2, sn: 200)),
        AckCase("number wraps at 32 bits",
                earlier: [Ack(number: 0xFFFF_FFFF, sn: 100)],
                ack: Ack(number: 1, sn: 200)),
        AckCase("number wraps at 31 bits",
                earlier: [Ack(number: 0x7FFF_FFFF, sn: 100)],
                ack: Ack(number: 1, sn: 200)),
        AckCase("light with newer sn", earlier: [Ack(number: 1, sn: 100)], ack: Ack(number: 0, sn: 101)),
        AckCase("light after light with newer sn",
                earlier: [Ack(number: 0, sn: 100)],
                ack: Ack(number: 0, sn: 101)),
        AckCase("light sn wraps", earlier: [Ack(number: 1, sn: 0x7FFF_FFFF)], ack: Ack(number: 0, sn: 3)),
        AckCase("full sn wraps", earlier: [Ack(number: 1, sn: 0x7FFF_FFFF)], ack: Ack(number: 2, sn: 3)),
        AckCase("newer number same sn", earlier: [Ack(number: 1, sn: 100)], ack: Ack(number: 2, sn: 100)),
        AckCase("newer number older sn", earlier: [Ack(number: 1, sn: 100)], ack: Ack(number: 2, sn: 99)),
        AckCase("full after light with same sn",
                earlier: [Ack(number: 1, sn: 100), Ack(number: 0, sn: 150)],
                ack: Ack(number: 2, sn: 150)),
        AckCase("full after light with newer sn",
                earlier: [Ack(number: 1, sn: 100), Ack(number: 0, sn: 150)],
                ack: Ack(number: 2, sn: 120)),
    ])
    private func isNotDuplicate(ackCase: AckCase) {
        var deduplicator = makeDeduplicator(after: ackCase.earlier)
        let duplicate = deduplicator.isDuplicate(number: ackCase.ack.number, sn: ackCase.ack.sn)
        #expect(!duplicate)
    }

    @Test(arguments: [
        AckCase("same number", earlier: [Ack(number: 1, sn: 100)], ack: Ack(number: 1, sn: 100)),
        AckCase("third copy",
                earlier: [Ack(number: 1, sn: 100), Ack(number: 1, sn: 100)],
                ack: Ack(number: 1, sn: 100)),
        AckCase("older number after newer",
                earlier: [Ack(number: 1, sn: 100), Ack(number: 2, sn: 200)],
                ack: Ack(number: 1, sn: 100)),
        AckCase("older number across wrap",
                earlier: [Ack(number: 0xFFFF_FFFF, sn: 100), Ack(number: 1, sn: 200)],
                ack: Ack(number: 0xFFFF_FFFF, sn: 100)),
        AckCase("light with same sn as full",
                earlier: [Ack(number: 1, sn: 100)],
                ack: Ack(number: 0, sn: 100)),
        AckCase("light with older sn", earlier: [Ack(number: 1, sn: 100)], ack: Ack(number: 0, sn: 99)),
        AckCase("same light", earlier: [Ack(number: 0, sn: 100)], ack: Ack(number: 0, sn: 100)),
        AckCase("light with older sn across wrap",
                earlier: [Ack(number: 1, sn: 3)],
                ack: Ack(number: 0, sn: 0x7FFF_FFFF)),
    ])
    private func isDuplicate(ackCase: AckCase) {
        var deduplicator = makeDeduplicator(after: ackCase.earlier)
        let duplicate = deduplicator.isDuplicate(number: ackCase.ack.number, sn: ackCase.ack.sn)
        #expect(duplicate)
    }
}
