import Foundation
@testable import Moblin
import Testing

struct SettingsSrtlaServerSuite {
    @Test
    func streamWithoutSrtPortIsLoaded() throws {
        let json = #"{"srtPort": 4001, "streams": [{"name": "Camera", "streamId": "abc"}]}"#
        let server = try JSONDecoder().decode(SettingsSrtlaServer.self, from: Data(json.utf8))
        let stream = try #require(server.streams.first)
        #expect(server.srtPort == 4001)
        #expect(stream.name == "Camera")
        #expect(stream.streamId == "abc")
        #expect(stream.srtPort == nil)
    }

    @Test
    func streamSrtPortIsKept() throws {
        let stream = SettingsSrtlaServerStream()
        stream.srtPort = 4010
        let server = SettingsSrtlaServer()
        server.streams = [stream]
        let loaded = try JSONDecoder().decode(SettingsSrtlaServer.self, from: JSONEncoder().encode(server))
        #expect(loaded.clone().streams.map(\.srtPort) == [4010])
    }
}
