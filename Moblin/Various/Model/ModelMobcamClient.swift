import CoreMedia
import Foundation

extension Model {
    func supportedMobcamStreams() -> [SettingsMobcamClientStream] {
        guard isMac() else {
            return []
        }
        return database.ingests.mobcamClient.streams
    }

    func updateMobcamVideoSources() {
        videoSources.mobcam = supportedMobcamStreams().map { stream in
            Camera(id: stream.id.uuidString, name: stream.camera())
        }
    }

    func updateMobcamVideoSourcesAndMics() {
        updateMobcamVideoSources()
        updateMobcamMics()
    }

    func getMobcamStream(id: UUID) -> SettingsMobcamClientStream? {
        database.ingests.mobcamClient.streams.first { stream in
            stream.id == id
        }
    }

    func getMobcamStream(idString: String) -> SettingsMobcamClientStream? {
        database.ingests.mobcamClient.streams.first { stream in
            idString == stream.id.uuidString
        }
    }

    func reloadMobcamClient() {
        stopMobcamClient()
        for stream in supportedMobcamStreams() where stream.enabled {
            let client = MobcamIngestClient(cameraId: stream.id,
                                            serial: stream.serial,
                                            port: stream.port,
                                            latency: stream.latencySeconds(),
                                            softwareDecoding: database.ingests.softwareVideoDecoding,
                                            colorRange: self.stream.colorRange,
                                            delegate: self)
            client.start()
            ingests.mobcam.append(client)
        }
    }

    func stopMobcamClient() {
        for client in ingests.mobcam {
            client.stop()
        }
        ingests.mobcam = []
    }

    private func mobcamClientConnectedInternal(cameraId: UUID, serial: String, deviceName: String) {
        guard let stream = getMobcamStream(id: cameraId) else {
            return
        }
        database.ingests.mobcamClient.rememberDevice(serial: serial, name: deviceName)
        let camera = stream.camera()
        makeToast(title: String(localized: "\(camera) connected"))
        media.addBufferedVideo(cameraId: cameraId, name: camera, latency: stream.latencySeconds())
        media.addBufferedAudio(cameraId: cameraId, name: camera, latency: stream.latencySeconds())
    }

    private func mobcamClientDisconnectedInternal(cameraId: UUID) {
        media.removeBufferedVideo(cameraId: cameraId)
        media.removeBufferedAudio(cameraId: cameraId)
        guard let stream = getMobcamStream(id: cameraId) else {
            return
        }
        makeToast(title: String(localized: "\(stream.camera()) disconnected"))
    }
}

extension Model: MobcamIngestClientDelegate {
    nonisolated func mobcamIngestClientConnected(cameraId: UUID, serial: String, deviceName: String) {
        DispatchQueue.main.async {
            self.mobcamClientConnectedInternal(cameraId: cameraId, serial: serial, deviceName: deviceName)
        }
    }

    nonisolated func mobcamIngestClientDisconnected(cameraId: UUID) {
        DispatchQueue.main.async {
            self.mobcamClientDisconnectedInternal(cameraId: cameraId)
        }
    }

    nonisolated func mobcamIngestClientOnVideoBuffer(cameraId: UUID, _ sampleBuffer: CMSampleBuffer) {
        media.appendBufferedVideoSampleBuffer(cameraId: cameraId, sampleBuffer: sampleBuffer)
    }

    nonisolated func mobcamIngestClientOnAudioBuffer(cameraId: UUID, _ sampleBuffer: CMSampleBuffer) {
        media.appendBufferedAudioSampleBuffer(cameraId: cameraId, sampleBuffer: sampleBuffer)
    }
}
