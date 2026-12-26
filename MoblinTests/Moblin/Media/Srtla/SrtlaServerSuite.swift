import AVFoundation
import libsrt
@testable import Moblin
import Testing

private final class Delegate: SrtlaServerDelegate {
    let cameraIds = Atomic<[UUID]>([])

    func srtlaServerOnClientStart(cameraId: UUID, name _: String) {
        cameraIds.mutate { $0.append(cameraId) }
    }

    func srtlaServerOnClientStop(cameraId _: UUID, name _: String) {}

    func srtlaServerOnVideoBuffer(cameraId _: UUID, sampleBuffer _: CMSampleBuffer) {}

    func srtlaServerOnAudioBuffer(cameraId _: UUID, sampleBuffer _: CMSampleBuffer) {}
}

private func makeStream(_ name: String, _ streamId: String, _ srtPort: UInt16) -> SettingsSrtlaServerStream {
    let stream = SettingsSrtlaServerStream()
    stream.name = name
    stream.streamId = streamId
    stream.srtPort = srtPort
    return stream
}

private func connectWithoutStreamId(port: UInt16) -> SRTSOCKET? {
    let socket = srt_create_socket()
    var addr = sockaddr_in()
    addr.sin_len = UInt8(MemoryLayout.size(ofValue: addr))
    addr.sin_family = sa_family_t(AF_INET)
    addr.sin_addr.s_addr = inet_addr("127.0.0.1")
    addr.sin_port = in_port_t(bigEndian: port)
    let addrSize = MemoryLayout.size(ofValue: addr)
    let result = withUnsafePointer(to: &addr) {
        $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
            srt_connect(socket, $0, Int32(addrSize))
        }
    }
    guard result != SRT_ERROR else {
        srt_close(socket)
        return nil
    }
    return socket
}

struct SrtlaServerSuite {
    @Test
    func clientsWithoutStreamIdArePickedByPort() {
        let settings = SettingsSrtlaServer()
        settings.srtPort = 24000
        settings.srtlaPort = 25000
        settings.streams = [makeStream("One", "1", 24001), makeStream("Two", "2", 24002)]
        let delegate = Delegate()
        let server = SrtlaServer(settings: settings,
                                 delegate: delegate,
                                 timecodesEnabled: false,
                                 softwareDecoding: false,
                                 colorRange: .limited)
        server.start()
        var sockets: [SRTSOCKET] = []
        var cameraIds: [UUID] = []
        for stream in settings.streams.reversed() {
            cameraIds.append(stream.id)
            #expect(waitUntil(timeout: .seconds(10)) {
                guard let socket = connectWithoutStreamId(port: stream.srtPort!) else {
                    return false
                }
                sockets.append(socket)
                return true
            })
            #expect(waitUntil(timeout: .seconds(10)) { delegate.cameraIds.value == cameraIds })
            #expect(server.isStreamConnected(streamId: stream.streamId))
        }
        sockets.forEach { srt_close($0) }
        server.stop()
    }

    @Test
    func streamWithSrtPortIsNotPickedByStreamId() throws {
        let settings = SettingsSrtlaServer()
        settings.srtPort = 24100
        settings.srtlaPort = 25100
        settings.streams = [makeStream("One", "", 24101)]
        let delegate = Delegate()
        let server = SrtlaServer(settings: settings,
                                 delegate: delegate,
                                 timecodesEnabled: false,
                                 softwareDecoding: false,
                                 colorRange: .limited)
        server.start()
        var socket: SRTSOCKET?
        #expect(waitUntil(timeout: .seconds(10)) {
            socket = connectWithoutStreamId(port: settings.srtPort)
            return socket != nil
        })
        let clientSocket = try #require(socket)
        #expect(waitUntil(timeout: .seconds(10)) { srt_getsockstate(clientSocket) != SRTS_CONNECTED })
        #expect(delegate.cameraIds.value.isEmpty)
        srt_close(clientSocket)
        server.stop()
    }
}
