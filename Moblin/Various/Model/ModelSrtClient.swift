import CoreMedia
import Foundation

extension Model {
    func updateSrtClientVideoSources() {
        videoSources.srtClient = database.ingests.srtClient.streams.map { stream in
            Camera(id: stream.id.uuidString, name: stream.camera())
        }
    }

    func updateSrtClientVideoSourcesAndMics() {
        updateSrtClientVideoSources()
        updateSrtClientMics()
    }

    func getSrtClientStream(id: UUID) -> SettingsSrtClientStream? {
        database.ingests.srtClient.streams.first { stream in
            stream.id == id
        }
    }

    func getSrtClientStream(idString: String) -> SettingsSrtClientStream? {
        database.ingests.srtClient.streams.first { stream in
            stream.id.uuidString == idString
        }
    }

    func reloadSrtClient() {
        stopSrtClient()
        for stream in database.ingests.srtClient.streams where stream.enabled {
            guard let url = URL(string: stream.url) else {
                continue
            }
            let client = SrtClient(cameraId: stream.id,
                                   url: url,
                                   softwareDecoding: database.ingests.softwareVideoDecoding,
                                   colorRange: self.stream.colorRange,
                                   delegate: self)
            client.start()
            ingests.srt.append(client)
        }
    }

    func stopSrtClient() {
        for client in ingests.srt {
            client.stop()
        }
        ingests.srt = []
    }

    private func srtClientConnectedInternal(cameraId: UUID) {
        guard let stream = getSrtClientStream(id: cameraId) else {
            return
        }
        let camera = stream.camera()
        makeToast(title: String(localized: "\(camera) connected"))
        media.addBufferedVideo(cameraId: cameraId, name: camera, latency: srtClientLatency)
        media.addBufferedAudio(cameraId: cameraId, name: camera, latency: srtClientLatency)
    }

    private func srtClientDisconnectedInternal(cameraId: UUID) {
        media.removeBufferedVideo(cameraId: cameraId)
        media.removeBufferedAudio(cameraId: cameraId)
        guard let stream = getSrtClientStream(id: cameraId) else {
            return
        }
        makeToast(title: String(localized: "\(stream.camera()) disconnected"))
    }
}

extension Model: SrtClientDelegate {
    nonisolated func srtClientConnected(cameraId: UUID) {
        DispatchQueue.main.async {
            self.srtClientConnectedInternal(cameraId: cameraId)
        }
    }

    nonisolated func srtClientDisconnected(cameraId: UUID) {
        DispatchQueue.main.async {
            self.srtClientDisconnectedInternal(cameraId: cameraId)
        }
    }

    nonisolated func srtClientOnVideoBuffer(cameraId: UUID, _ sampleBuffer: CMSampleBuffer) {
        media.appendBufferedVideoSampleBuffer(cameraId: cameraId, sampleBuffer: sampleBuffer)
    }

    nonisolated func srtClientOnAudioBuffer(cameraId: UUID, _ sampleBuffer: CMSampleBuffer) {
        media.appendBufferedAudioSampleBuffer(cameraId: cameraId, sampleBuffer: sampleBuffer)
    }
}
