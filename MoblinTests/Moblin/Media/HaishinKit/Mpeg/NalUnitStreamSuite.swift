import Foundation
@testable import Moblin
import Testing

struct LengthPrefixedNalUnitStartCodesCase: CustomTestStringConvertible {
    let testDescription: String
    let data: Data
    let offset: Int
    let expected: Data?
}

struct NalUnitStreamSuite {
    @Test(arguments: [
        LengthPrefixedNalUnitStartCodesCase(
            testDescription: "four bytes start codes",
            data: Data([
                0x17, 0x01, 0x00, 0x00, 0x00,
                0x00, 0x00, 0x00, 0x0D,
                0x00, 0x00, 0x00, 0x01, 0x09, 0x10,
                0x00, 0x00, 0x00, 0x01, 0x65, 0xAA, 0xBB,
            ]),
            offset: 5,
            expected: Data([
                0x00, 0x00, 0x00, 0x02, 0x09, 0x10,
                0x00, 0x00, 0x00, 0x03, 0x65, 0xAA, 0xBB,
            ])
        ),
        LengthPrefixedNalUnitStartCodesCase(
            testDescription: "three bytes start codes",
            data: Data([
                0x00, 0x00, 0x00, 0x0B,
                0x00, 0x00, 0x01, 0x09, 0x10,
                0x00, 0x00, 0x01, 0x65, 0xAA, 0xBB,
            ]),
            offset: 0,
            expected: Data([
                0x00, 0x00, 0x00, 0x02, 0x09, 0x10,
                0x00, 0x00, 0x00, 0x03, 0x65, 0xAA, 0xBB,
            ])
        ),
        LengthPrefixedNalUnitStartCodesCase(
            testDescription: "length prefixed NAL units",
            data: Data([
                0x17, 0x01, 0x00, 0x00, 0x00,
                0x00, 0x00, 0x00, 0x02, 0x09, 0x10,
                0x00, 0x00, 0x00, 0x03, 0x65, 0xAA, 0xBB,
            ]),
            offset: 5,
            expected: nil
        ),
        LengthPrefixedNalUnitStartCodesCase(
            testDescription: "too short",
            data: Data([0x17, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x04, 0x00, 0x00, 0x00, 0x01]),
            offset: 5,
            expected: nil
        ),
    ])
    func removeLengthPrefixedStartCodes(testCase: LengthPrefixedNalUnitStartCodesCase) {
        #expect(removeLengthPrefixedNalUnitStartCodes(data: testCase.data, offset: testCase.offset)
            == testCase.expected)
    }
}
