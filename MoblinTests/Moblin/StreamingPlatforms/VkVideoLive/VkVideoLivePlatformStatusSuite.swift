import Foundation
@testable import Moblin
import Testing

private let endedStream = """
{"id":"1","status":"offline","started_at":1798400000,"counters":{"viewers":0,"views":25}}
"""

private let liveStream = """
{"id":"1","status":"online","started_at":1798400000,"ended_at":0,"counters":{"viewers":12,"views":25}}
"""

private func makeData(_ json: String) -> VkVideoLiveChannelData {
    try! JSONDecoder().decode(VkVideoLiveChannelData.self, from: json.data(using: .utf8)!)
}

struct VkVideoLivePlatformStatusSuite {
    struct StatusCase: CustomTestStringConvertible {
        let testDescription: String
        let json: String
        let expected: PlatformStatus
    }

    @Test(arguments: [
        StatusCase(testDescription: "Online with viewers",
                   json: "{\"channel\":{\"status\":\"online\"},\"stream\":\(liveStream)}",
                   expected: .live(viewerCount: 12)),
        StatusCase(testDescription: "Online without stream",
                   json: "{\"channel\":{\"status\":\"online\"}}",
                   expected: .live(viewerCount: 0)),
        StatusCase(testDescription: "Interrupted stream is still live",
                   json: "{\"channel\":{\"status\":\"wait\"},\"stream\":\(liveStream)}",
                   expected: .live(viewerCount: 12)),
        StatusCase(testDescription: "Offline with previous stream without end time",
                   json: "{\"channel\":{\"status\":\"offline\"},\"stream\":\(endedStream)}",
                   expected: .offline),
        StatusCase(testDescription: "Offline without stream",
                   json: "{\"channel\":{\"status\":\"offline\"}}",
                   expected: .offline),
        StatusCase(testDescription: "No channel",
                   json: "{\"stream\":\(liveStream)}",
                   expected: .unknown),
    ])
    func status(testCase: StatusCase) {
        #expect(makeVkVideoLivePlatformStatus(data: makeData(testCase.json)) == testCase.expected)
    }

    @Test
    func failedRequest() {
        #expect(makeVkVideoLivePlatformStatus(data: nil) == .unknown)
    }
}
