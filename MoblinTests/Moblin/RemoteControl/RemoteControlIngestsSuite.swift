import Foundation
@testable import Moblin
import Testing

private func json(_ text: String) -> RemoteControlJsonValue {
    try! JSONDecoder().decode(RemoteControlJsonValue.self, from: Data(text.utf8))
}

private func makeIngests() -> SettingsIngests {
    let ingests = SettingsIngests()
    let rtmpStream = SettingsRtmpServerStream()
    rtmpStream.name = "Drone"
    rtmpStream.streamKey = "rtmpKey"
    let otherRtmpStream = SettingsRtmpServerStream()
    otherRtmpStream.name = "Action camera"
    otherRtmpStream.streamKey = "otherRtmpKey"
    ingests.rtmpServer.streams = [rtmpStream, otherRtmpStream]
    let srtlaStream = SettingsSrtlaServerStream()
    srtlaStream.streamId = "srtlaId"
    srtlaStream.srtPort = 4001
    ingests.srtlaServer.streams = [srtlaStream]
    let srtStream = SettingsSrtClientStream()
    srtStream.url = "srt://foo.com:4000?streamid=1"
    ingests.srtClient.streams = [srtStream]
    ingests.ristServer.streams = [SettingsRistServerStream()]
    let rtspStream = SettingsRtspClientStream()
    rtspStream.url = "rtsp://user:password@192.168.1.83/stream1"
    ingests.rtspClient.streams = [rtspStream]
    let whipStream = SettingsWhipServerStream()
    whipStream.streamKey = "whipKey"
    ingests.whipServer.streams = [whipStream]
    let whepStream = SettingsWhepClientStream()
    whepStream.url = "https://foo.com/whep"
    ingests.whepClient.streams = [whepStream]
    ingests.mobcamClient.streams = [SettingsMobcamClientStream()]
    return ingests
}

struct IngestsUpdateCase: CustomTestStringConvertible {
    let testDescription: String
    let edit: @Sendable (SettingsIngests) -> Void

    init(_ testDescription: String, _ edit: @escaping @Sendable (SettingsIngests) -> Void) {
        self.testDescription = testDescription
        self.edit = edit
    }
}

private func rtmpStream(_ edit: (SettingsRtmpServerStream) -> Void) -> SettingsRtmpServerStream {
    let stream = SettingsRtmpServerStream()
    stream.name = "New"
    stream.streamKey = "newKey"
    edit(stream)
    return stream
}

private let validCases: [IngestsUpdateCase] = [
    .init("unchanged") { _ in },
    .init("servers enabled") {
        $0.rtmpServer.enabled = true
        $0.srtlaServer.enabled = true
        $0.ristServer.enabled = true
        $0.whipServer.enabled = true
    },
    .init("clients enabled") {
        $0.srtClient.streams[0].enabled = true
        $0.rtspClient.streams[0].enabled = true
        $0.whepClient.streams[0].enabled = true
        $0.mobcamClient.streams[0].enabled = true
    },
    .init("ports") {
        $0.rtmpServer.port = 1936
        $0.srtlaServer.srtPort = 4100
        $0.srtlaServer.srtlaPort = 5100
        $0.ristServer.port = 6600
        $0.whipServer.port = 8311
        $0.srtlaServer.streams[0].srtPort = nil
    },
    .init("swapped names") {
        $0.rtmpServer.streams[0].name = "Action camera"
        $0.rtmpServer.streams[1].name = "Drone"
    },
    .init("new stream") { $0.rtmpServer.streams.append(rtmpStream { _ in }) },
    .init("no streams") { $0.rtmpServer.streams = [] },
    .init("lowest latency") { $0.rtspClient.streams[0].latency = 5 },
    .init("highest latency") { $0.rtspClient.streams[0].latency = 10000 },
]

private let invalidCases: [IngestsUpdateCase] = [
    .init("RTMP port 0") { $0.rtmpServer.port = 0 },
    .init("WHIP port 0") { $0.whipServer.port = 0 },
    .init("RIST port 0") { $0.ristServer.port = 0 },
    .init("SRTLA port without a next port") { $0.srtlaServer.srtlaPort = 65535 },
    .init("SRT port in use by SRTLA") { $0.srtlaServer.srtPort = 5001 },
    .init("RIST port in use by a stream") { $0.ristServer.port = 4001 },
    .init("stream port in use by SRT") { $0.srtlaServer.streams[0].srtPort = 4000 },
    .init("empty name") { $0.rtmpServer.streams[0].name = "" },
    .init("name in use") { $0.rtmpServer.streams[0].name = "Action camera" },
    .init("stream key in use") { $0.rtmpServer.streams[0].streamKey = "otherRtmpKey" },
    .init("id in use") { $0.rtmpServer.streams[0].id = $0.rtmpServer.streams[1].id },
    .init("new stream with a stream key in use") {
        $0.rtmpServer.streams.append(rtmpStream { $0.streamKey = "rtmpKey" })
    },
    .init("bad stream id") { $0.srtlaServer.streams[0].streamId = "a-b" },
    .init("odd virtual port") { $0.ristServer.streams[0].virtualDestinationPort = 3 },
    .init("too low latency") { $0.rtmpServer.streams[0].latency = 4 },
    .init("too high latency") { $0.mobcamClient.streams[0].latency = 10001 },
    .init("SRT URL without port") { $0.srtClient.streams[0].url = "srt://foo.com" },
    .init("RTSP URL with wrong scheme") { $0.rtspClient.streams[0].url = "http://foo.com" },
    .init("empty WHEP URL") { $0.whepClient.streams[0].url = "" },
    .init("mobcam port 0") { $0.mobcamClient.streams[0].port = 0 },
]

struct RemoteControlIngestsSuite {
    @Test(arguments: validCases)
    func validUpdate(testCase: IngestsUpdateCase) throws {
        let ingests = makeIngests()
        let new = try #require(ingests.deepCopy())
        testCase.edit(new)
        #expect(isValidRemoteControlIngestsUpdate(ingests: ingests, new: new, isMac: true))
    }

    @Test(arguments: invalidCases)
    func invalidUpdate(testCase: IngestsUpdateCase) throws {
        let ingests = makeIngests()
        let new = try #require(ingests.deepCopy())
        testCase.edit(new)
        #expect(!isValidRemoteControlIngestsUpdate(ingests: ingests, new: new, isMac: true))
    }

    @Test
    func mobcamChangeIsRefusedWhenNotMac() throws {
        let ingests = makeIngests()
        let new = try #require(ingests.deepCopy())
        new.mobcamClient.streams[0].enabled = true
        #expect(!isValidRemoteControlIngestsUpdate(ingests: ingests, new: new, isMac: false))
    }

    @Test
    func otherChangeIsAcceptedWhenNotMac() throws {
        let ingests = makeIngests()
        let new = try #require(ingests.deepCopy())
        new.rtmpServer.enabled = true
        #expect(isValidRemoteControlIngestsUpdate(ingests: ingests, new: new, isMac: false))
    }

    @Test
    func secretsAreRemoved() {
        let ingests = makeIngests()
        ingests.removeSecrets()
        #expect(ingests.rtmpServer.streams.map(\.streamKey) == ["", ""])
        #expect(ingests.srtlaServer.streams.map(\.streamId) == [""])
        #expect(ingests.whipServer.streams.map(\.streamKey) == [""])
        #expect(ingests.srtClient.streams.map(\.url) == ["srt://"])
        #expect(ingests.rtspClient.streams.map(\.url) == ["rtsp://"])
        #expect(ingests.whepClient.streams.map(\.url) == ["https://"])
        #expect(ingests.rtmpServer.streams.map(\.name) == ["Drone", "Action camera"])
        #expect(ingests.srtlaServer.streams[0].srtPort == 4001)
    }

    @Test
    func secretsAreKept() throws {
        let ingests = makeIngests()
        let new = try #require(ingests.deepCopy())
        new.removeSecrets()
        new.rtmpServer.streams.reverse()
        new.rtspClient.streams[0].url = "rtsp://attacker.com"
        new.keepSecrets(from: ingests)
        #expect(new.rtmpServer.streams.map(\.streamKey) == ["otherRtmpKey", "rtmpKey"])
        #expect(new.srtlaServer.streams.map(\.streamId) == ["srtlaId"])
        #expect(new.whipServer.streams.map(\.streamKey) == ["whipKey"])
        #expect(new.srtClient.streams.map(\.url) == ["srt://foo.com:4000?streamid=1"])
        #expect(new.rtspClient.streams.map(\.url) == ["rtsp://user:password@192.168.1.83/stream1"])
        #expect(new.whepClient.streams.map(\.url) == ["https://foo.com/whep"])
    }

    @Test
    func changesAreCleaned() throws {
        let ingests = makeIngests()
        let new = try #require(ingests.deepCopy())
        new.rtmpServer.streams[0].streamKey = " newRtmpKey "
        new.srtlaServer.streams[0].streamId = " newSrtlaId "
        new.whipServer.streams[0].streamKey = " newWhipKey "
        new.srtClient.streams[0].url = " SRT://foo.com:4001 "
        new.rtspClient.streams[0].url = "RTSP://foo.com/ stream2"
        new.whepClient.streams[0].url = "HTTPS://foo.com/whep2 "
        new.cleanChanges(old: ingests)
        #expect(new.rtmpServer.streams.map(\.streamKey) == ["newRtmpKey", "otherRtmpKey"])
        #expect(new.srtlaServer.streams.map(\.streamId) == ["newSrtlaId"])
        #expect(new.whipServer.streams.map(\.streamKey) == ["newWhipKey"])
        #expect(new.srtClient.streams.map(\.url) == ["srt://foo.com:4001"])
        #expect(new.rtspClient.streams.map(\.url) == ["rtsp://foo.com/stream2"])
        #expect(new.whepClient.streams.map(\.url) == ["https://foo.com/whep2"])
        #expect(isValidRemoteControlIngestsUpdate(ingests: ingests, new: new, isMac: true))
    }

    @Test
    func unchangedValuesAreNotCleaned() throws {
        let ingests = makeIngests()
        ingests.rtmpServer.streams[0].streamKey = " rtmpKey "
        ingests.srtClient.streams[0].url = "SRT://foo.com:4000"
        let new = try #require(ingests.deepCopy())
        new.cleanChanges(old: ingests)
        #expect(new.rtmpServer.streams[0].streamKey == " rtmpKey ")
        #expect(new.srtClient.streams[0].url == "SRT://foo.com:4000")
    }

    @Test
    func missingSecretsOfNewStreamsAreMadeUp() throws {
        let ingests = makeIngests()
        ingests.rtmpServer.streams[0].streamKey = ""
        let new = try #require(ingests.deepCopy())
        new.rtmpServer.streams.append(rtmpStream { $0.streamKey = "" })
        new.makeUpMissingSecrets(old: ingests)
        #expect(new.rtmpServer.streams[0].streamKey.isEmpty)
        #expect(!new.rtmpServer.streams[2].streamKey.isEmpty)
        #expect(isValidRemoteControlIngestsUpdate(ingests: ingests, new: new, isMac: true))
    }

    @Test
    func newStreamWithoutNameIsRefused() throws {
        let ingests = makeIngests()
        let new = try #require(ingests.deepCopy())
        new.rtmpServer.streams.append(rtmpStream { $0.name = "" })
        #expect(!isValidRemoteControlIngestsUpdate(ingests: ingests, new: new, isMac: true))
    }

    @Test
    func patchKeepsWhatItDoesNotName() throws {
        let ingests = makeIngests()
        let ids = ingests.rtmpServer.streams.map(\.id.uuidString)
        let patch = json("""
        {"rtmpServer":{"enabled":true,"streams":[{"id":"\(ids[0])","latency":500},{"id":"\(ids[1])"}]}}
        """)
        let patched = try #require(try remoteControlPatched(ingests, patch))
        #expect(patched.rtmpServer.enabled)
        #expect(patched.rtmpServer.streams.map(\.latency) == [500, 2000])
        #expect(patched.rtmpServer.streams.map(\.streamKey) == ["rtmpKey", "otherRtmpKey"])
        #expect(patched.srtlaServer.streams[0].srtPort == 4001)
        #expect(patched.mobcamClient.streams.count == 1)
    }

    @Test
    func patchClearsAStreamPort() throws {
        let ingests = makeIngests()
        let id = ingests.srtlaServer.streams[0].id.uuidString
        let patch = json(#"{"srtlaServer":{"streams":[{"id":"\#(id)","srtPort":null}]}}"#)
        let patched = try #require(try remoteControlPatched(ingests, patch))
        #expect(patched.srtlaServer.streams[0].srtPort == nil)
        #expect(patched.srtlaServer.streams[0].streamId == "srtlaId")
    }

    @Test
    func patchWithAnInvalidValueIsRefused() {
        let ingests = makeIngests()
        #expect((try? remoteControlPatched(ingests, json(#"{"rtmpServer":{"port":70000}}"#))) == nil)
        #expect((try? remoteControlPatched(ingests, json(#"{"bogus":true}"#))) == nil)
        #expect((try? remoteControlPatched(ingests, json(#"{"rtmpServer":{"enabled":"yes"}}"#))) == nil)
    }

    @Test
    func updateWithAnInvalidValueIsRefused() {
        let ingests = json(#"{"rtmpServer":{"port":70000}}"#)
        #expect((try? remoteControlDecoded(SettingsIngests.self, ingests)) == nil)
    }

    @Test
    func requestsDecode() throws {
        func decoded(_ text: String) throws -> RemoteControlRequest {
            try JSONDecoder().decode(RemoteControlRequest.self, from: Data(text.utf8))
        }
        guard case .getIngests(secrets: true) = try decoded(#"{"getIngests":{"secrets":true}}"#) else {
            Issue.record("Not getIngests")
            return
        }
        #expect(throws: (any Error).self) { try decoded(#"{"getIngests":{}}"#) }
        guard case let .updateIngests(ingests: value, secrets: false) =
            try decoded(#"{"updateIngests":{"ingests":{"rtmpServer":{"enabled":true}},"secrets":false}}"#)
        else {
            Issue.record("Not updateIngests")
            return
        }
        let ingests = try #require(try remoteControlDecoded(SettingsIngests.self, value))
        #expect(ingests.rtmpServer.enabled)
        #expect(ingests.rtmpServer.port == 1935)
        #expect(ingests.mobcamClient.streams.isEmpty)
        guard case let .patchIngests(patch: patch, secrets: true) =
            try decoded(#"{"patchIngests":{"patch":{"softwareVideoDecoding":true},"secrets":true}}"#)
        else {
            Issue.record("Not patchIngests")
            return
        }
        #expect(patch == json(#"{"softwareVideoDecoding":true}"#))
    }
}
