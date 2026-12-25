@testable import Moblin
import Testing

private struct PortCase: CustomTestStringConvertible {
    let value: String
    let error: String?

    var testDescription: String {
        value
    }
}

struct SrtlaServerPortErrorSuite {
    @Test(arguments: [
        PortCase(value: "4002", error: nil),
        PortCase(value: "4000", error: String(localized: "Already in use")),
        PortCase(value: "5001", error: String(localized: "Already in use")),
        PortCase(value: "0", error: String(localized: "Too small")),
        PortCase(value: "65536", error: String(localized: "Too big")),
        PortCase(value: "abc", error: String(localized: "Not a number")),
    ])
    private func portError(testCase: PortCase) {
        #expect(srtlaServerPortError(value: testCase.value, usedPorts: [4000, 5000, 5001]) == testCase.error)
    }
}
